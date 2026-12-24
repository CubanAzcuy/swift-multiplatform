"""Line-for-line model of Sources/SwiftMultiplatformRuntime/runtime/SnapshotCore.swift (MVCC snapshots).

Same design as androidx.compose.runtime.snapshots:
  * every state object holds a chain of records (snapshotId, value);
  * a snapshot sees the record with the highest id that is <= its id and not in its invalid set;
  * writes in a snapshot copy the readable record into one tagged with the snapshot's id;
  * apply checks each modified state for concurrent changes (record identity) and merges via policy;
  * nested mutable snapshots apply into their parent by advancing the parent's id;
  * records shadowed for every open snapshot are recycled.

Run: python3 snapshot_mvcc.py   (randomized comparison against a copy-on-write reference model)
"""
import random

INVALID = 0
PREEXISTING = 1


class Record:
    __slots__ = ('snapshot_id', 'value', 'next')

    def __init__(self, sid, value, nxt=None):
        self.snapshot_id = sid
        self.value = value
        self.next = nxt


class State:
    """MutableState with structural equality policy and no custom merge."""

    def __init__(self, engine, value):
        self.engine = engine
        self.head = Record(PREEXISTING, value)

    # policy.merge returns None => conflict unless equivalent
    def merge_records(self, previous, current, applied):
        if current.value == applied.value:
            return current
        return None

    def read(self, snap=None):
        snap = snap or self.engine.current
        r = self.engine.readable(self.head, snap.id, snap.invalid)
        assert r is not None, "no readable record"
        return r.value

    def write(self, value, snap=None):
        snap = snap or self.engine.current
        assert not snap.read_only
        if self.read(snap) == value:          # structural policy: equal write is a no-op
            return
        rec = self.engine.writable_record(self, snap)
        rec.value = value


class Snapshot:
    def __init__(self, engine, sid, invalid, read_only, parent=None):
        self.engine = engine
        self.id = sid
        self.invalid = set(invalid)
        self.read_only = read_only
        self.parent = parent
        self.disposed = False
        self.modified = {}            # id(state) -> state
        self.previous_ids = set()
        self.applied = False

    def pin(self):
        return min(self.invalid | {self.id})


class Engine:
    def __init__(self):
        self.next_id = 2
        self.open = set()
        self.pins = {}                 # snapshot object id -> snapshot (for lowest pin)
        g = self._new_global(set())
        self.global_snap = g
        self.current = g
        self.notifications = []

    # ---- ids / pins
    def _new_global(self, invalid):
        sid = self.next_id; self.next_id += 1
        g = Snapshot(self, sid, invalid, False)
        g.is_global = True
        self.open.add(sid)
        self.pins[id(g)] = g
        return g

    def lowest_pinned(self):
        return min(s.pin() for s in self.pins.values())

    # ---- records
    @staticmethod
    def valid(rid, sid, invalid):
        return rid != INVALID and rid <= sid and rid not in invalid

    def readable(self, head, sid, invalid):
        best = None
        r = head
        while r is not None:
            if self.valid(r.snapshot_id, sid, invalid) and (best is None or r.snapshot_id > best.snapshot_id):
                best = r
            r = r.next
        return best

    def overwritable_record(self, state):
        """A record no open snapshot can read: INVALID, or below the lowest pin and shadowed by a newer
        record that is also below the pin."""
        pinned = self.lowest_pinned()
        newest_below = None
        r = state.head
        while r is not None:
            if r.snapshot_id == INVALID:
                return r
            if r.snapshot_id < pinned and (newest_below is None or r.snapshot_id > newest_below.snapshot_id):
                newest_below = r
            r = r.next
        r = state.head
        while r is not None:
            if r.snapshot_id < pinned and r is not newest_below:
                return r
            r = r.next
        return None

    def new_record(self, state, sid, value):
        rec = self.overwritable_record(state)
        if rec is None:
            rec = Record(sid, value, state.head.next)
            state.head.next = rec
        else:
            rec.snapshot_id = sid
            rec.value = value
        return rec

    def writable_record(self, state, snap):
        r = self.readable(state.head, snap.id, snap.invalid)
        if r.snapshot_id == snap.id:
            return r
        rec = self.new_record(state, snap.id, r.value)
        snap.modified[id(state)] = state
        return rec

    def advance(self, snap):
        """Gives `snap` a fresh id; ids opened meanwhile become invalid for it (Compose's advance())."""
        prev = snap.id
        nid = self.next_id; self.next_id += 1
        snap.previous_ids.add(prev)
        snap.invalid |= set(range(prev + 1, nid))
        self.open.add(nid)
        snap.id = nid

    # ---- snapshot creation
    def advance_global(self):
        """Closes the current global id and opens a new one (applies global writes)."""
        old = self.global_snap
        changed = list(old.modified.values())
        self.open.discard(old.id)
        del self.pins[id(old)]
        g = self._new_global(self.open - set())
        g.invalid = set(self.open) - {g.id}
        g.modified = {}
        self.global_snap = g
        if self.current is old:
            self.current = g
        if changed:
            self.notifications.append(sorted(id(s) for s in changed))
        return changed

    def take_mutable(self, parent=None, read_only=False):
        parent = parent or self.global_snap
        if parent is self.global_snap:
            self.advance_global()
            parent = self.global_snap
            sid = self.next_id; self.next_id += 1
            invalid = set(self.open)            # includes the global id: its later writes are invisible
            self.open.add(sid)
            s = Snapshot(self, sid, invalid, read_only)
            # the global must not see the new snapshot's records
            self.global_snap.invalid.add(sid)
        else:
            assert not parent.disposed and not parent.applied
            sid = self.next_id; self.next_id += 1
            invalid = set(parent.invalid) | set(range(parent.id + 1, sid))
            self.open.add(sid)
            s = Snapshot(self, sid, invalid, read_only, parent)
            self.advance(parent)          # parent's later writes get ids the nested snapshot can't see
        self.pins[id(s)] = s
        return s

    # ---- write in global
    def global_write(self, state, value):
        state.write(value, self.global_snap)

    def send_apply_notifications(self):
        if self.global_snap.modified:
            self.advance_global()

    # ---- apply
    def _own_ids(self, snap):
        return {snap.id} | snap.previous_ids

    def apply(self, snap):
        assert not snap.read_only and not snap.disposed and not snap.applied
        if snap.parent is None:
            return self._apply_to_global(snap)
        return self._apply_to_parent(snap)

    def _conflicts(self, snap, target_id, target_invalid):
        """Returns (ok, actions) where actions are (state, kind, payload)."""
        own = self._own_ids(snap)
        actions = []
        for st in snap.modified.values():
            applied = self.readable(st.head, snap.id, snap.invalid)
            previous = self.readable(st.head, snap.id, snap.invalid | own)
            current = self.readable(st.head, target_id, target_invalid)
            if applied is previous:
                continue
            if current is previous:
                actions.append((st, 'take', applied))
                continue
            merged = st.merge_records(previous, current, applied)
            if merged is None:
                return False, None
            if merged is applied:
                actions.append((st, 'take', applied))
            elif merged is current:
                actions.append((st, 'drop', applied))
            else:
                actions.append((st, 'merged', merged.value))
        return True, actions

    def _release_own_records(self, snap, actions):
        """Every record tagged with one of the snapshot's ids, except a record being taken, becomes
        INVALID: otherwise an older own record would surface once those ids close."""
        own = self._own_ids(snap)
        keep = {id(payload) for st, kind, payload in actions if kind == 'take'}
        for st in snap.modified.values():
            r = st.head
            while r is not None:
                if r.snapshot_id in own and id(r) not in keep:
                    r.snapshot_id = INVALID
                r = r.next

    def _apply_to_global(self, snap):
        changed_global = self.advance_global()
        g = self.global_snap
        ok, actions = self._conflicts(snap, g.id, g.invalid)
        if not ok:
            return False
        own = self._own_ids(snap)
        self._release_own_records(snap, actions)
        for i in own:
            self.open.discard(i)
        del self.pins[id(snap)]
        snap.applied = True
        # new global sees the applied ids
        old = self.global_snap
        self.open.discard(old.id)
        del self.pins[id(old)]
        ng = self._new_global(set())
        ng.invalid = set(self.open) - {ng.id}
        ng.modified = dict(old.modified)
        self.global_snap = ng
        if self.current is old:
            self.current = ng
        for st, kind, payload in actions:
            if kind == 'merged':
                self.new_record(st, ng.id, payload)
        self.notifications.append(sorted(id(s) for s in snap.modified.values()))
        return True

    def _apply_to_parent(self, snap):
        p = snap.parent
        ok, actions = self._conflicts(snap, p.id, p.invalid)
        if not ok:
            return False
        self._release_own_records(snap, actions)
        # advance the parent past the nested id so the nested records become visible to it
        own = self._own_ids(snap)
        self.advance(p)
        p.previous_ids |= own
        p.invalid -= own
        del self.pins[id(snap)]
        snap.applied = True
        for st in snap.modified.values():
            p.modified[id(st)] = st
        for st, kind, payload in actions:
            if kind == 'merged':
                rec = self.writable_record(st, p)
                rec.value = payload
        return True

    def dispose(self, snap):
        if snap.disposed or snap.applied:
            snap.disposed = True
            return
        own = self._own_ids(snap)
        if not snap.read_only:
            for st in snap.modified.values():
                r = st.head
                while r is not None:
                    if r.snapshot_id in own:
                        r.snapshot_id = INVALID
                    r = r.next
        for i in own:
            self.open.discard(i)
        del self.pins[id(snap)]
        snap.disposed = True


# ------------------------------------------------------------------ reference model

class RefSnap:
    def __init__(self, base_vals, base_vers, parent, read_only):
        self.base_vals = dict(base_vals)
        self.base_vers = dict(base_vers)
        self.vals = dict(base_vals)
        self.vers = dict(base_vers)
        self.modified = set()
        self.parent = parent
        self.read_only = read_only


class Ref:
    def __init__(self, n):
        self.vals = {k: 0 for k in range(n)}
        self.vers = {k: 0 for k in range(n)}
        self.counter = 0

    def view(self, s):
        return (self.vals, self.vers) if s is None else (s.vals, s.vers)

    def take(self, parent, read_only):
        v, ver = self.view(parent)
        return RefSnap(v, ver, parent, read_only)

    def write(self, s, k, value):
        v, ver = self.view(s)
        if v[k] == value:
            return
        self.counter += 1
        v[k] = value
        ver[k] = self.counter
        if s is not None:
            s.modified.add(k)

    def apply(self, s):
        tv, tver = self.view(s.parent)
        plan = []
        for k in s.modified:
            if s.vers[k] == s.base_vers[k]:
                continue
            if tver[k] == s.base_vers[k]:
                plan.append((k, 'take'))
            elif tv[k] == s.vals[k]:
                plan.append((k, 'drop'))
            else:
                return False
        for k, kind in plan:
            if kind == 'take':
                self.counter += 1
                tv[k] = s.vals[k]
                tver[k] = self.counter
                if s.parent is not None:
                    s.parent.modified.add(k)
        return True


def run(seed, steps=400, n_states=4):
    rnd = random.Random(seed)
    eng = Engine()
    ref = Ref(n_states)
    states = [State(eng, 0) for _ in range(n_states)]
    live = []        # (engine snapshot, ref snapshot)
    max_chain = 0
    for _ in range(steps):
        op = rnd.random()
        if op < 0.2 and len(live) < 6:
            ro = rnd.random() < 0.2
            if live and rnd.random() < 0.4:
                pe, pr = rnd.choice([x for x in live])
                if pe.read_only:
                    continue
                s = eng.take_mutable(pe, ro); r = ref.take(pr, ro)
            else:
                s = eng.take_mutable(None, ro); r = ref.take(None, ro)
            live.append((s, r))
        elif op < 0.5:
            k = rnd.randrange(n_states); val = rnd.randrange(4)
            if live and rnd.random() < 0.7:
                s, r = rnd.choice(live)
                if s.read_only:
                    continue
                states[k].write(val, s); ref.write(r, k, val)
            else:
                eng.global_write(states[k], val); ref.write(None, k, val)
        elif op < 0.65 and live:
            # apply a snapshot with no live children
            cands = [x for x in live if not x[0].read_only and not any(y[0].parent is x[0] for y in live)]
            if not cands:
                continue
            s, r = rnd.choice(cands)
            ok1 = eng.apply(s); ok2 = ref.apply(r)
            assert ok1 == ok2, (seed, 'apply mismatch', ok1, ok2)
            if not ok1:
                eng.dispose(s)
            live.remove((s, r))
        elif op < 0.75 and live:
            cands = [x for x in live if not any(y[0].parent is x[0] for y in live)]
            s, r = rnd.choice(cands)
            eng.dispose(s); live.remove((s, r))
        elif op < 0.8:
            eng.send_apply_notifications()
        # verify all views
        for k in range(n_states):
            assert states[k].read(eng.global_snap) == ref.vals[k], (seed, 'global', k)
            for s, r in live:
                assert states[k].read(s) == r.vals[k], (seed, 'snap', k)
        for st in states:
            c = 0; x = st.head
            while x: c += 1; x = x.next
            max_chain = max(max_chain, c)
    # teardown: dispose everything and check chains stay bounded after more global writes
    for s, _ in list(live):
        eng.dispose(s)
    live.clear()
    def lengths():
        out = []
        for st in states:
            c = 0; x = st.head
            while x: c += 1; x = x.next
            out.append(c)
        return out
    for k in range(n_states):                       # one write each to settle
        eng.global_write(states[k], 1000 + k); eng.send_apply_notifications()
    before = lengths()
    for i in range(50):
        for k in range(n_states):
            eng.global_write(states[k], rnd.randrange(100)); eng.send_apply_notifications()
            assert states[k].read(eng.global_snap) == states[k].read()
    assert lengths() == before, (seed, 'records not recycled', before, lengths())
    assert max(before) <= max_chain + 1
    return max_chain


if __name__ == '__main__':
    worst = 0
    for seed in range(600):
        worst = max(worst, run(seed))
    print(f"MVCC model matches copy-on-write reference: 600 seeds x 400 ops (max chain {worst})")
