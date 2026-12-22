# Line-for-line model of the Swift runtime's ChangeList composer (SlotReader + ops + SlotWriter).
# The composer never mutates the table during composition; SlotWriter replays ops on apply.
EMPTY = object()
class Holder:
    def __init__(s, v, o): s.value, s.observer = v, o
NODE, RESTART, PROVIDER = 1, 2, 4
MOVABLE = 0x4D0F   # group key of movable content (object key = the MovableContent)

class Anchor:
    def __init__(s, l): s.location = l

class Table:
    def __init__(s):
        s.keys=[]; s.okeys=[]; s.flags=[]; s.sizes=[]; s.nodecounts=[]; s.datacounts=[]; s.datasizes=[]; s.slots=[]; s.anchors=[]
    def count(s): return len(s.keys)
    def anchor(s, g):
        for a in s.anchors:
            if a.location == g: return a
        a = Anchor(g); s.anchors.append(a); return a
    def bind(s, a, g):
        a.location = g; s.anchors.append(a)
    def release(s, a):
        s.anchors = [x for x in s.anchors if x is not a]; a.location = -1
    def insert_group(s, g, key, ok, f):
        for arr, v in ((s.keys,key),(s.okeys,ok),(s.flags,f),(s.sizes,1),(s.nodecounts,0),(s.datacounts,0),(s.datasizes,0)): arr.insert(g, v)
        for a in s.anchors:
            if a.location >= g: a.location += 1
    def remove_groups(s, g, n, ds, d):
        for arr in (s.keys,s.okeys,s.flags,s.sizes,s.nodecounts,s.datacounts,s.datasizes): del arr[g:g+n]
        del s.slots[ds:ds+d]
        kept=[]
        for a in s.anchors:
            if g <= a.location < g+n: a.location = -1
            else:
                if a.location >= g+n: a.location -= n
                kept.append(a)
        s.anchors = kept
    @staticmethod
    def mv(arr, frm, cnt, to):
        chunk = arr[frm:frm+cnt]; del arr[frm:frm+cnt]; arr[to:to] = chunk
    def move_group(s, j, i, dj, di):
        n, d = s.sizes[j], s.datasizes[j]
        for arr in (s.keys,s.okeys,s.flags,s.sizes,s.nodecounts,s.datacounts,s.datasizes): Table.mv(arr, j, n, i)
        Table.mv(s.slots, dj, d, di)
        for a in s.anchors:
            if i <= a.location < j: a.location += n
            elif j <= a.location < j+n: a.location -= (j-i)
    ARRS = ('keys','okeys','flags','sizes','nodecounts','datacounts','datasizes')
    def extract(s, g, n, ds, d):
        sub = {a: getattr(s, a)[g:g+n] for a in Table.ARRS}
        sub['slots'] = s.slots[ds:ds+d]
        sub['anchors'] = [(a, a.location - g) for a in s.anchors if g <= a.location < g+n]
        for a, _ in sub['anchors']: s.anchors.remove(a)
        for arr in Table.ARRS: del getattr(s, arr)[g:g+n]
        del s.slots[ds:ds+d]
        for a in s.anchors:
            if a.location >= g+n: a.location -= n
        return sub
    def insert_subtree(s, g, ds, sub):
        n = len(sub['keys'])
        for a in s.anchors:
            if a.location >= g: a.location += n
        for arr in Table.ARRS: getattr(s, arr)[g:g] = sub[arr]
        s.slots[ds:ds] = sub['slots']
        for a, rel in sub['anchors']: a.location = g + rel; s.anchors.append(a)
    def locate(s, target, root_node):
        """Walks to `target`: (data start, ancestors outermost-first, parent node, node index in it)."""
        g = 0; d = 0; end = s.count(); anc = []; node = root_node; idx = 0
        while g < end:
            if g == target: return d, anc, node, idx
            if g < target < g + s.sizes[g]:
                anc.append(g)
                if s.flags[g] & NODE: node = s.slots[d]; idx = 0
                end = g + s.sizes[g]; d += s.datacounts[g]; g += 1
            else:
                idx += s.nodecounts[g]; d += s.datasizes[g]; g += s.sizes[g]
        raise AssertionError('group not found')
    def top_nodes(s, g, d):
        if s.flags[g] & NODE: return [s.slots[d]]
        out = []; c = g + 1; cd = d + s.datacounts[g]; end = g + s.sizes[g]
        while c < end:
            out += s.top_nodes(c, cd); cd += s.datasizes[c]; c += s.sizes[c]
        return out
    def validate(s):
        def vg(g, d):
            end = g + s.sizes[g]; c = g+1; dd = d + s.datacounts[g]
            while c < end: c, dd = vg(c, dd)
            assert c == end, f"size mismatch {g}"; assert dd-d == s.datasizes[g], f"data mismatch {g}"
            return end, dd
        g = d = 0
        while g < s.count(): g, d = vg(g, d)
        assert d == len(s.slots)
        for k, f in enumerate(s.flags):
            if f & NODE: assert s.nodecounts[k] == 1

class Scope:
    def __init__(s, comp, anchor): s.comp, s.anchor, s.block, s.invalid = comp, anchor, None, False
    def invalidate(s):
        if s.invalid or s.anchor is None or s.anchor.location < 0: return
        s.invalid = True; s.comp.invalid[id(s)] = s
    def release(s):
        s.comp.invalid.pop(id(s), None); s.comp.obs_remove(s)
        if s.anchor: s.comp.table.release(s.anchor)
        s.anchor = None; s.block = None; s.invalid = False

def are_equal(a, b):
    try: return a == b
    except Exception: return a is b

# ---------------------------------------------------------------- SlotWriter (apply side)
class WFrame: pass
class SlotWriter:
    def __init__(s, t):
        s.t = t; f = WFrame(); f.group=-1; f.end=t.count(); f.ownStart=0; f.ownCount=0; f.childrenStarted=True
        f.slotCursor=0; f.nodes=0; s.frames=[f]; s.cursor=0; s.stash = {}
    def shift(s, g, d):
        for f in s.frames: f.end += g
    def finish_own(s):
        f = s.frames[-1]
        if f.childrenStarted: return
        f.childrenStarted = True; f.slotCursor = f.ownStart + f.ownCount
    def push(s, g):
        p = s.frames[-1]; t = s.t; f = WFrame()
        f.group=g; f.end=g+t.sizes[g]; f.ownStart=p.slotCursor; f.ownCount=t.datacounts[g]; f.childrenStarted=False
        f.slotCursor=p.slotCursor; f.nodes=0
        s.frames.append(f); s.cursor=g+1
    def apply(s, ops):
        t = s.t
        for op in ops:
            k = op[0]
            if k == 'enter': s.finish_own(); s.push(s.cursor)
            elif k == 'insert':
                s.finish_own(); _, key, ok, fl, anchor = op
                t.insert_group(s.cursor, key, ok, fl); s.shift(1, 0)
                if anchor is not None: t.bind(anchor, s.cursor)
                s.push(s.cursor)
            elif k == 'move':
                s.finish_own(); rank = op[1]; f = s.frames[-1]
                j = s.cursor; data = f.slotCursor
                for _ in range(rank): data += t.datasizes[j]; j += t.sizes[j]
                t.move_group(j, s.cursor, data, f.slotCursor)
            elif k == 'skip':
                s.finish_own(); f = s.frames[-1]; g = s.cursor
                f.slotCursor += t.datasizes[g]; f.nodes += t.nodecounts[g]; s.cursor += t.sizes[g]
            elif k == 'skipToEnd':
                s.finish_own(); f = s.frames[-1]
                while s.cursor < f.end:
                    g = s.cursor; f.slotCursor += t.datasizes[g]; f.nodes += t.nodecounts[g]; s.cursor += t.sizes[g]
            elif k == 'remove':
                s.finish_own(); f = s.frames[-1]; g = s.cursor
                for rg, rd, key_id in reversed(op[1] if len(op) > 1 else []):
                    ng = g + rg; nn = t.sizes[ng]; nd = t.datasizes[ng]
                    s.stash[key_id] = t.extract(ng, nn, f.slotCursor + rd, nd)
                n = t.sizes[g]; d = t.datasizes[g]
                t.remove_groups(g, n - sum(len(s.stash[x[2]]['keys']) for x in (op[1] if len(op) > 1 else [])),
                                f.slotCursor, d - sum(len(s.stash[x[2]]['slots']) for x in (op[1] if len(op) > 1 else [])))
                s.shift(-n, -d)
            elif k == 'stash':
                # like remove, but the subtree (groups, slots, anchors) is kept for a movable-content swap
                s.finish_own(); f = s.frames[-1]; g = s.cursor; n = t.sizes[g]; d = t.datasizes[g]
                s.stash[op[1]] = t.extract(g, n, f.slotCursor, d); s.shift(-n, -d)
            elif k == 'appendSlot':
                f = s.frames[-1]; t.slots.insert(f.ownStart+f.ownCount, op[1]); t.datacounts[f.group] += 1; f.ownCount += 1
            elif k == 'setSlot':
                f = s.frames[-1]; t.slots[f.ownStart+op[1]] = op[2]
            elif k == 'trimSlots':
                f = s.frames[-1]; keep = op[1]; st = f.ownStart + keep
                del t.slots[st:f.ownStart+f.ownCount]; t.datacounts[f.group] = keep; f.ownCount = keep
            elif k == 'end':
                s.finish_own(); f = s.frames[-1]; g = f.group
                assert s.cursor == f.end, ("writer end mismatch", s.cursor, f.end)
                t.sizes[g] = s.cursor - g; t.datasizes[g] = f.slotCursor - f.ownStart
                t.nodecounts[g] = 1 if t.flags[g] & NODE else f.nodes
                s.frames.pop(); p = s.frames[-1]; p.slotCursor = f.slotCursor; p.nodes += t.nodecounts[g]
            else: raise ValueError(k)
        assert len(s.frames) == 1

# ---------------------------------------------------------------- Composer (reader side)
CURRENT = []
class KeyInfo:
    def __init__(s, key, ok, index, data, nodes, size, dsize):
        s.key, s.ok, s.index, s.data, s.nodes, s.size, s.dsize, s.used = key, ok, index, data, nodes, size, dsize, False
class Frame: pass

class Composer:
    def __init__(s, comp): s.comp = comp; s.reusing = False
    @property
    def t(s): return s.comp.table
    def begin(s, full, reusing):
        s.full, s.reusing = full, reusing
        s.ops, s.changes, s.remembered, s.forgotten = [], [], [], []
        s.releases, s.ran, s.reads, s.undo = [], [], [], []
        s.stashed = {}; s.fresh_movable = []
        f = Frame(); f.group=-1; f.inserting=False; f.end=s.t.count(); f.reader=0; f.ownStart=0; f.ownCount=0; f.ownRead=0
        f.childrenStarted=True; f.slotCursor=0; f.pending=None; f.nodes=0; f.nodeBase=0; f.node=s.comp.root; f.provInvalid=False; f.locals={}
        s.frames=[f]; s.scopes=[]; CURRENT.append(s)
    def end(s):
        if s.full: s.remove_remaining()
        else: s.skip_remaining()
        assert len(s.frames) == 1
        CURRENT.pop(); s.reusing = False
        # Movable content: a stashed group re-inserted elsewhere in this pass is swapped in on apply;
        # one that wasn't is really removed now.
        swaps = []; claimed = set()
        for ok, anchor in s.fresh_movable:
            if id(ok) in s.stashed and id(ok) not in claimed:
                claimed.add(id(ok)); swaps.append((ok, anchor))
        for key_id, (ok, data, dsize) in s.stashed.items():
            if key_id not in claimed:
                for k in range(data, data + dsize): s.forget(s.t.slots[k])
        p = Pending()
        for k in ('ops','changes','remembered','forgotten','releases','ran','reads','undo'): setattr(p, k, getattr(s, k))
        p.swaps = swaps
        return p
    def compose_root(s, reusing):
        s.begin(True, reusing); restartable(0xC0FFEE, [s.comp.gen], s.comp.content); return s.end()
    def recompose(s):
        s.begin(False, False); s.recompose_to_group_end(); return s.end()

    def push_existing(s, g, data):
        p = s.frames[-1]; t = s.t; f = Frame()
        f.group=g; f.inserting=False; f.end=g+t.sizes[g]; f.reader=g+1; f.ownStart=data; f.ownCount=t.datacounts[g]; f.ownRead=0
        f.childrenStarted=False; f.slotCursor=data+t.datacounts[g]; f.pending=None; f.nodes=0; f.nodeBase=p.nodeBase+p.nodes
        f.node=p.node; f.provInvalid=p.provInvalid; f.locals=p.locals; f.flags=t.flags[g]; f.newOwn=t.datacounts[g]
        s.frames.append(f)
    def push_inserted(s, flags):
        p = s.frames[-1]; f = Frame()
        f.group=None; f.inserting=True; f.end=0; f.reader=0; f.ownStart=0; f.ownCount=0; f.ownRead=0; f.childrenStarted=False
        f.slotCursor=0; f.pending=None; f.nodes=0; f.nodeBase=p.nodeBase+p.nodes; f.node=p.node; f.provInvalid=p.provInvalid
        f.locals=p.locals; f.flags=flags; f.newOwn=0
        s.frames.append(f)

    def start_group(s, key, ok=None, flags=0, anchor=None):
        s.finish_own()
        p = s.frames[-1]; t = s.t
        if key == MOVABLE and anchor is None:
            anchor = Anchor(-1)
        if p.inserting:
            s.ops.append(('insert', key, ok, flags, anchor)); s.push_inserted(flags)
            if key == MOVABLE: s.fresh_movable.append((ok, anchor))
            return True
        if p.pending is None and p.reader < p.end and t.keys[p.reader] == key and t.okeys[p.reader] == ok:
            g = p.reader; data = p.slotCursor
            p.reader += t.sizes[g]; p.slotCursor += t.datasizes[g]
            s.ops.append(('enter',)); s.push_existing(g, data); return False
        if p.pending is None: s.build_pending(p)
        rank = 0; nodes_before = 0; hit = None
        for info in p.pending:
            if info.used: continue
            if info.key == key and info.ok == ok: hit = info; break
            rank += 1; nodes_before += info.nodes
        if hit is None:
            s.ops.append(('insert', key, ok, flags, anchor)); s.push_inserted(flags)
            if key == MOVABLE: s.fresh_movable.append((ok, anchor))
            return True
        hit.used = True
        if rank > 0:
            s.ops.append(('move', rank))
            if hit.nodes:
                base = p.nodeBase + p.nodes
                s.changes.append(('move', p.node, base + nodes_before, base, hit.nodes))
        s.ops.append(('enter',)); s.push_existing(hit.index, hit.data); return False

    def build_pending(s, p):
        t = s.t; p.pending = []
        g = p.reader; data = p.slotCursor
        while g < p.end:
            p.pending.append(KeyInfo(t.keys[g], t.okeys[g], g, data, t.nodecounts[g], t.sizes[g], t.datasizes[g]))
            data += t.datasizes[g]; g += t.sizes[g]
        p.reader = p.end; p.slotCursor = data

    def end_group(s):
        s.finish_own()
        s.remove_remaining()
        f = s.frames.pop(); p = s.frames[-1]
        s.ops.append(('end',))
        p.nodes += 1 if f.flags & NODE else f.nodes

    def remove_old(s, f, index, data, size, dsize, nodes):
        if nodes: s.changes.append(('remove', f.node, f.nodeBase + f.nodes, nodes))
        t = s.t
        if t.keys[index] == MOVABLE and id(t.okeys[index]) not in s.stashed:
            ok = t.okeys[index]
            s.stashed[id(ok)] = (ok, data, dsize)       # decided at the end of the pass
            s.ops.append(('stash', id(ok)))
            return
        # Movable content nested in the removed group is stashed too (outermost ones only).
        nested = []
        def scan(g, d, end):
            while g < end:
                if t.keys[g] == MOVABLE and id(t.okeys[g]) not in s.stashed:
                    nested.append((g - index, d - data, id(t.okeys[g])))
                    s.stashed[id(t.okeys[g])] = (t.okeys[g], d, t.datasizes[g])
                else:
                    scan(g + 1, d + t.datacounts[g], g + t.sizes[g])
                d += t.datasizes[g]; g += t.sizes[g]
        scan(index + 1, data + t.datacounts[index], index + size)
        kept = set()
        for rg, rd, key_id in nested:
            _, d0, dl = s.stashed[key_id]; kept.update(range(d0, d0 + dl))
        for k in range(data, data + dsize):
            if k not in kept: s.forget(t.slots[k])
        s.ops.append(('remove', nested))

    def remove_remaining(s):
        f = s.frames[-1]
        if f.inserting: return
        t = s.t
        if f.pending is not None:
            for info in f.pending:
                if not info.used: info.used = True; s.remove_old(f, info.index, info.data, info.size, info.dsize, info.nodes)
        else:
            while f.reader < f.end:
                g = f.reader
                s.remove_old(f, g, f.slotCursor, t.sizes[g], t.datasizes[g], t.nodecounts[g])
                f.slotCursor += t.datasizes[g]; f.reader += t.sizes[g]

    def forget(s, v):
        if isinstance(v, Holder): s.forgotten.append(v.observer)
        elif isinstance(v, Scope): s.releases.append(v)

    def finish_own(s):
        f = s.frames[-1]
        if f.childrenStarted: return
        f.childrenStarted = True
        if not f.inserting and f.ownRead < f.ownCount:
            for k in range(f.ownStart + f.ownRead, f.ownStart + f.ownCount): s.forget(s.t.slots[k])
            s.ops.append(('trimSlots', f.ownRead))
    def next_slot(s):
        f = s.frames[-1]; assert not f.childrenStarted
        i = f.ownRead; f.ownRead += 1
        if not f.inserting and i < f.ownCount: return s.t.slots[f.ownStart + i]
        s.ops.append(('appendSlot', EMPTY)); return EMPTY
    def update_slot(s, v):
        f = s.frames[-1]; i = f.ownRead - 1
        last = s.ops[-1] if s.ops else None
        if last and last[0] == 'appendSlot' and last[1] is EMPTY and (f.inserting or i >= f.ownCount):
            s.ops[-1] = ('appendSlot', v)
        else: s.ops.append(('setSlot', i, v))
    def read_own(s, i):  # used by enter-without-running
        f = s.frames[-1]; return s.t.slots[f.ownStart + i]

    def skip_current(s):
        f = s.frames[-1]; g = f.reader; t = s.t
        f.slotCursor += t.datasizes[g]; f.nodes += t.nodecounts[g]; f.reader += t.sizes[g]
        s.ops.append(('skip',))
    def skip_remaining(s):
        s.finish_own(); f = s.frames[-1]
        if f.inserting: return
        assert f.pending is None
        if f.reader < f.end:
            t = s.t
            while f.reader < f.end:
                g = f.reader; f.slotCursor += t.datasizes[g]; f.nodes += t.nodecounts[g]; f.reader += t.sizes[g]
            s.ops.append(('skipToEnd',))
    def skip_to_group_end(s):
        s.finish_own(); f = s.frames[-1]
        if not f.inserting and s.comp.next_invalid(f.reader, f.end): s.recompose_to_group_end()
        else: s.skip_remaining()
    def recompose_to_group_end(s):
        s.finish_own()
        while True:
            f = s.frames[-1]
            sc = s.comp.next_invalid(f.reader, f.end)
            if sc is None: break
            loc = sc.anchor.location
            while f.reader + s.t.sizes[f.reader] <= loc: s.skip_current()
            if f.reader == loc:
                if sc.block: sc.block()
                else: s.comp.invalid.pop(id(sc), None); s.skip_current()
            else:
                s.enter_without_running(); s.recompose_to_group_end(); s.end_group()
        s.skip_remaining()
    def enter_without_running(s):
        p = s.frames[-1]; g = p.reader; data = p.slotCursor; t = s.t
        p.reader += t.sizes[g]; p.slotCursor += t.datasizes[g]
        s.ops.append(('enter',)); s.push_existing(g, data)
        f = s.frames[-1]; f.ownRead = f.ownCount
        if f.flags & NODE: f.node = t.slots[f.ownStart]; f.nodeBase = 0
        if f.flags & PROVIDER: f.locals = t.slots[f.ownStart]

    def start_restart(s, key):
        s.start_group(key, None, RESTART)
        v = s.next_slot()
        if isinstance(v, Scope): return v
        f = s.frames[-1]
        if f.inserting:
            sc = Scope(s.comp, Anchor(-1)); s.update_slot(sc)
            # bind the anchor when the writer inserts this group
            for idx in range(len(s.ops) - 1, -1, -1):
                if s.ops[idx][0] == 'insert':
                    o = s.ops[idx]; s.ops[idx] = (o[0], o[1], o[2], o[3], sc.anchor); break
        else:
            sc = Scope(s.comp, s.t.anchor(f.group)); s.update_slot(sc)
        return sc
    def changed(s, v):
        old = s.next_slot()
        if s.reusing or old is EMPTY or not are_equal(old, v): s.update_slot(v); return True
        return False
    def can_skip(s, sc):
        f = s.frames[-1]; return not sc.invalid and not s.reusing and not f.provInvalid and not f.inserting
    def run_body(s, sc, content):
        s.ran.append(sc)
        if sc.invalid: s.undo.append(lambda sc=sc: setattr(sc, 'invalid', True))
        sc.invalid = False
        s.scopes.append(sc); content(); s.scopes.pop()
    def end_restart(s, sc, block):
        prev = sc.block; s.undo.append(lambda: setattr(sc, 'block', prev)); sc.block = block; s.end_group()
    def start_node(s, key, factory):
        s.start_group(key, None, NODE)
        p = s.frames[-2]; idx = p.nodeBase + p.nodes
        v = s.next_slot()
        if v is EMPTY: node = factory(); s.update_slot(node); s.changes.append(('insert', p.node, idx, node))
        else: node = v
        s.frames[-1].node = node; s.frames[-1].nodeBase = 0; return node
    def remember(s, key, keys, calc):
        s.start_group(key, None, 0)
        invalid = s.reusing
        for k in keys:
            if s.changed(k): invalid = True
        old = s.next_slot()
        if not invalid and old is not EMPTY:
            s.end_group(); return old.value if isinstance(old, Holder) else old
        if isinstance(old, Holder): s.forgotten.append(old.observer)
        v = calc()
        if hasattr(v, 'on_forgotten'): s.update_slot(Holder(v, v)); s.remembered.append(v)
        else: s.update_slot(v)
        s.end_group(); return v
    def start_providers(s, key, values):
        s.start_group(key, None, PROVIDER)
        f = s.frames[-1]; merged = dict(f.locals); merged.update(values)
        old = s.next_slot()
        ch = s.reusing or f.provInvalid or not isinstance(old, dict) or any(old.get(k, EMPTY) != v for k, v in values.items())
        if ch: s.update_slot(merged); f.provInvalid = True
        f.locals = merged

class Pending: pass

class State:
    def __init__(s, v): s._v = v
    @property
    def value(s):
        c = CURRENT[-1] if CURRENT else None
        if c and c.scopes: c.reads.append((s, c.scopes[-1]))
        return s._v
    @value.setter
    def value(s, v):
        if v == s._v: return
        s._v = v; PENDING.add(s)
PENDING = set()

class TNode:
    def __init__(s, name): s.name, s.text, s.children = name, "", []

class Composition:
    def __init__(s, root):
        s.root = root; s.table = Table(); s.invalid = {}; s.obs = {}; s.gen = 0; s.content = None; s.composer = Composer(s)
    def obs_add(s, st, sc): s.obs.setdefault(id(st), {})[id(sc)] = sc
    def obs_remove(s, sc):
        for m in s.obs.values(): m.pop(id(sc), None)
    def set_content(s, c, reuse=False): s.precompose(c, reuse).apply()
    def precompose(s, c, reuse=False):
        prev = (s.content, s.gen); s.content = c; s.gen += 1
        p = s.composer.compose_root(reuse); p.prev = prev
        p.apply = lambda: s.commit(p); p.abandon = lambda: s.rollback(p); return p
    def commit(s, p):
        w = SlotWriter(s.table); w.apply(p.ops); s._last_stash = w.stash
        for sc in p.releases: sc.release()
        for sc in p.ran: s.obs_remove(sc)
        for st, sc in p.reads:
            if sc.anchor is not None and sc.anchor.location >= 0: s.obs_add(st, sc)
        for sc in p.ran:
            if not sc.invalid: s.invalid.pop(id(sc), None)
        writer_stash = s._last_stash
        for ok, anchor in p.swaps: s.swap_movable(anchor, writer_stash[id(ok)], p)
        s.apply(p.changes, p.remembered, p.forgotten)

    def swap_movable(s, anchor, sub, p):
        """Replaces the freshly composed movable group at `anchor` with the stashed one (state moves)."""
        t = s.table; g = anchor.location
        ds, anc, node, idx = t.locate(g, s.root)
        n = t.sizes[g]; d = t.datasizes[g]; fresh_nodes = t.nodecounts[g]
        for v in t.slots[ds:ds+d]:                      # the fresh copy was never really remembered
            if isinstance(v, Holder):
                p.remembered = [o for o in p.remembered if o is not v.observer]
                if hasattr(v.observer, 'on_abandoned'): v.observer.on_abandoned()
            elif isinstance(v, Scope): v.release()
        t.remove_groups(g, n, ds, d)
        t.insert_subtree(g, ds, sub)
        sn = len(sub['keys']); sd = len(sub['slots']); snodes = sub['nodecounts'][0]
        for a in anc:
            t.sizes[a] += sn - n; t.datasizes[a] += sd - d
        for a in reversed(anc):                         # node counts stop at the nearest node group
            if t.flags[a] & NODE: break
            t.nodecounts[a] += snodes - fresh_nodes
        if fresh_nodes: p.changes.append(('remove', node, idx, fresh_nodes))
        for k, nd in enumerate(t.top_nodes(g, ds)): p.changes.append(('insert', node, idx + k, nd))
        for v in t.slots[ds:ds+sd]:                     # recompose the moved content with current arguments
            if isinstance(v, Scope): v.invalidate()
    def rollback(s, p):
        for f in reversed(p.undo): f()
        for sc in p.ran:
            if sc.invalid: s.invalid[id(sc)] = sc
        s.content, s.gen = p.prev
        for o in p.remembered:
            if hasattr(o, 'on_abandoned'): o.on_abandoned()
    def deactivate(s):
        obs = []
        for k, v in enumerate(s.table.slots):
            if isinstance(v, Holder): obs.append(v.observer); s.table.slots[k] = EMPTY
        for o in reversed(obs): o.on_forgotten()
        s.invalid.clear(); s.obs.clear()
    def next_invalid(s, frm, to):
        best = None; bl = 10**9
        for k, sc in list(s.invalid.items()):
            if not sc.invalid or sc.anchor is None or sc.anchor.location < 0: continue
            l = sc.anchor.location
            if frm <= l < to and l < bl: best, bl = sc, l
        return best
    def frame(s):
        changed = list(PENDING); PENDING.clear()
        for st in changed:
            for sc in list(s.obs.get(id(st), {}).values()): sc.invalidate()
        while s.invalid:
            p = s.composer.recompose(); s.commit(p)
        s.table.validate()
    def apply(s, changes, remembered, forgotten):
        for ch in changes:
            if ch[0] == 'insert': ch[1].children.insert(ch[2], ch[3])
            elif ch[0] == 'remove': del ch[1].children[ch[2]:ch[2]+ch[3]]
            elif ch[0] == 'move':
                p, frm, to, cnt = ch[1:]; chunk = p.children[frm:frm+cnt]; del p.children[frm:frm+cnt]; p.children[to:to] = chunk
            elif ch[0] == 'update': ch[1]()
        rid = {id(o) for o in remembered}; ab = set()
        for o in reversed(forgotten):
            if id(o) in rid: ab.add(id(o)); continue
            o.on_forgotten()
        for o in remembered:
            if id(o) not in ab: o.on_remembered()

def C(): return CURRENT[-1]
def restartable(key, params, content):
    c = C(); sc = c.start_restart(key); ch = False
    for p in params:
        if c.changed(p): ch = True
    if not ch and c.can_skip(sc): c.skip_to_group_end()
    else: c.run_body(sc, content)
    c.end_restart(sc, lambda: restartable(key, params, content))
def Leaf(text, key):
    c = C(); n = c.start_node(key, lambda: TNode("leaf")); c.changes.append(('update', lambda: setattr(n, 'text', text))); c.end_group()
def key_group(k, site, content): c = C(); c.start_group(site, k); content(); c.end_group()
def remember(site, calc, keys=()): return C().remember(site, list(keys), calc)


class MovableContent:
    """movableContentOf: state follows the content when it is invoked somewhere else in the same pass."""
    def __init__(s, content): s.content = content; s.latest = ()

def movable(mc, site, *args):
    c = C(); mc.latest = args
    c.start_group(MOVABLE, mc)
    movable_body(mc, site)
    c.end_group()

def movable_body(mc, site):
    # Restart group whose parameters are always the latest invocation's: after a move the group
    # re-runs from its (stashed) block, which must not carry the arguments captured where it was.
    c = C(); sc = c.start_restart(site); ch = False
    for a in mc.latest:
        if c.changed(a): ch = True
    if not ch and c.can_skip(sc): c.skip_to_group_end()
    else: c.run_body(sc, lambda: mc.content(*mc.latest))
    c.end_restart(sc, lambda: movable_body(mc, site))
