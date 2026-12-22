import random, sys
import os; sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from composer_v2 import *
texts = lambda r: [c.text for c in r.children]

class Obs:
    rem = 0; forg = 0
    def __init__(s, i): s.i = i
    def on_remembered(s): Obs.rem += 1
    def on_forgotten(s): Obs.forg += 1

def test_skip_and_invalidation():
    root = TNode('r'); comp = Composition(root); a = State(0); b = State(0); runs = {'a':0,'b':0,'fixed':0}
    def content():
        def A(): runs['a'] += 1; Leaf(f"a{a.value}", 10)
        def B(): runs['b'] += 1; Leaf(f"b{b.value}", 11)
        restartable(1, [], A); restartable(2, [], B)
        def F(): runs['fixed'] += 1; Leaf("fixed", 12)
        restartable(3, ["fixed"], F)
    comp.set_content(content)
    a.value = 1; comp.frame()
    assert runs == {'a':2,'b':1,'fixed':1}, runs
    assert texts(root) == ['a1','b0','fixed']

def test_keyed_moves_random():
    random.seed(7)
    for trial in range(300):
        root = TNode('r'); comp = Composition(root)
        items = State(list(range(random.randint(0, 8))))
        objs = {}; Obs.rem = Obs.forg = 0
        def content():
            for i in items.value:
                def body(i=i):
                    o = remember(20, lambda: Obs(i))
                    assert o.i == i
                    if i % 2: Leaf(f"{i}", 21)
                    else:
                        Leaf(f"{i}", 22); Leaf(f"{i}b", 23)
                    def inner(): Leaf(f"in{i}", 24)
                    restartable(25, [i], inner)
                key_group(i, 30, body)
        comp.set_content(content)
        alive = set(items.value)
        for step in range(6):
            new = list(range(12)); random.shuffle(new); new = new[:random.randint(0, 9)]
            items.value = new; comp.frame()
            exp = []
            for i in new:
                exp += [f"{i}"] if i % 2 else [f"{i}", f"{i}b"]
                exp.append(f"in{i}")
            assert texts(root) == exp, (trial, step, texts(root), exp)
            removed = alive - set(new); alive = set(new)
        assert Obs.rem - Obs.forg == len(items.value), (Obs.rem, Obs.forg, items.value)

def test_conditional_and_nested_scope():
    root = TNode('r'); comp = Composition(root); show = State(True); inner = State(0); outer_runs = [0]
    Obs.rem = Obs.forg = 0
    def content():
        if show.value:
            remember(40, lambda: Obs(1)); Leaf("shown", 41)
        def outer():
            outer_runs[0] += 1
            def inn(): Leaf(f"inner {inner.value}", 42)
            restartable(43, [], inn)
        restartable(44, ["stable"], outer)
        Leaf("always", 45)
    comp.set_content(content)
    inner.value = 1; comp.frame()
    assert outer_runs[0] == 1 and texts(root) == ['shown', 'inner 1', 'always']
    show.value = False; comp.frame()
    assert texts(root) == ['inner 1', 'always'] and Obs.forg == 1
    show.value = True; comp.frame()
    assert texts(root) == ['shown', 'inner 1', 'always'] and Obs.rem == 2
    inner.value = 2; comp.frame()
    assert texts(root) == ['shown', 'inner 2', 'always'] and outer_runs[0] == 1

def test_reuse():
    root = TNode('r'); comp = Composition(root); Obs.rem = Obs.forg = 0
    def item(name): return lambda: (remember(50, lambda: Obs(name), keys=[name]), Leaf(name, 51))
    comp.set_content(item("x")); node = root.children[0]
    comp.deactivate(); assert Obs.forg == 1
    comp.set_content(item("y"), reuse=True)
    assert root.children[0] is node and texts(root) == ['y'] and Obs.rem == 2
    comp.table.validate()

def test_locals():
    root = TNode('r'); comp = Composition(root); v = State("one")
    def content():
        c = C(); c.start_providers(60, {'L': v.value})
        def reader(): Leaf(C().frames[-1].locals.get('L'), 61)
        restartable(62, [], reader); c.end_group()
    comp.set_content(content); assert texts(root) == ['one']
    v.value = 'two'; comp.frame(); assert texts(root) == ['two']

def test_nested_nodes_and_recompose_inside_node():
    root = TNode('r'); comp = Composition(root); n = State(1)
    def content():
        c = C(); col = c.start_node(70, lambda: TNode('col'))
        def rows():
            for i in range(n.value): key_group(i, 71, lambda i=i: Leaf(f"row{i}", 72))
        restartable(73, [], rows)
        c.end_group(); Leaf("after", 74)
    comp.set_content(content)
    for k in [3, 0, 5, 2]:
        n.value = k; comp.frame()
        col = root.children[0]
        assert [x.text for x in col.children] == [f"row{i}" for i in range(k)] and root.children[1].text == "after"

def snapshot(comp):
    t = comp.table
    return (list(t.keys), list(t.okeys), list(t.sizes), list(t.datasizes), list(t.nodecounts), len(t.slots), [a.location for a in t.anchors])

def test_deferred_abandon_leaves_everything_untouched():
    random.seed(11)
    for trial in range(200):
        root = TNode('r'); comp = Composition(root)
        items = State(list(range(random.randint(0, 6)))); Obs.rem = Obs.forg = 0; Obs.ab = 0
        def on_ab(self): Obs.ab += 1
        Obs.on_abandoned = on_ab
        def make(vals):
            def content():
                for i in vals:
                    def body(i=i):
                        remember(80, lambda: Obs(i))
                        Leaf(f"{i}", 81)
                        restartable(82, [i], lambda: Leaf(f"in{i}", 83))
                    key_group(i, 84, body)
            return content
        comp.set_content(make(items.value))
        before = snapshot(comp); before_texts = texts(root); rem0, forg0 = Obs.rem, Obs.forg
        new = list(range(9)); random.shuffle(new); new = new[:random.randint(0, 7)]
        p = comp.precompose(make(new))
        assert snapshot(comp) == before and texts(root) == before_texts, "composer mutated the table"
        p.abandon()
        assert snapshot(comp) == before and texts(root) == before_texts
        assert (Obs.rem, Obs.forg) == (rem0, forg0)
        assert Obs.ab == len([i for i in new if i not in items.value])
        comp.set_content(make(new)); comp.table.validate()
        exp = []
        for i in new: exp += [f"{i}", f"in{i}"]
        assert texts(root) == exp, (texts(root), exp)

def test_deep_random_trees():
    # Nested keyed groups with nested restart scopes; random structural edits and targeted invalidations.
    random.seed(3)
    for trial in range(150):
        root = TNode('r'); comp = Composition(root)
        data = State({i: list(range(random.randint(0, 3))) for i in range(random.randint(0, 5))})
        inner = {}
        def content():
            for i in sorted(data.value):
                def outer(i=i):
                    st = inner.setdefault(i, State(0))
                    remember(90, lambda: Obs(i))
                    Leaf(f"o{i}", 91)
                    def inside():
                        Leaf(f"v{i}:{st.value}", 92)
                        for j in data.value.get(i, []):
                            key_group(j, 93, lambda j=j: (remember(94, lambda: Obs(j)), Leaf(f"c{i}.{j}", 95)))
                    restartable(96, [i], inside)
                key_group(i, 97, outer)
        Obs.rem = Obs.forg = 0
        comp.set_content(content)
        for step in range(8):
            if random.random() < 0.5:
                d = {i: random.sample(range(5), random.randint(0, 4)) for i in random.sample(range(7), random.randint(0, 6))}
                data.value = d
            else:
                for i in list(inner):
                    if random.random() < 0.5: inner[i].value = inner[i]._v + 1
            comp.frame()
            exp = []
            for i in sorted(data.value):
                exp.append(f"o{i}"); exp.append(f"v{i}:{inner[i]._v}")
                exp += [f"c{i}.{j}" for j in data.value.get(i, [])]
            assert texts(root) == exp, (trial, step, texts(root), exp)
        alive = sum(1 + len(v) for v in data.value.values())
        assert Obs.rem - Obs.forg == alive, (Obs.rem, Obs.forg, alive)

def test_movable_content_moves_state():
    """movableContentOf: the content's remembered state and nodes follow it between parents,
    whether the new location comes before or after the old one in the traversal, and also out of a
    removed parent. Content dropped for good is forgotten; the fresh copy composed at the new
    location is abandoned (never remembered)."""
    random.seed(21)
    class MObs:
        rem = {}; forg = {}; ab = {}
        def __init__(s, m): s.m = m
        def on_remembered(s): MObs.rem[s.m] = MObs.rem.get(s.m, 0) + 1
        def on_forgotten(s): MObs.forg[s.m] = MObs.forg.get(s.m, 0) + 1
        def on_abandoned(s): MObs.ab[s.m] = MObs.ab.get(s.m, 0) + 1
    for trial in range(400):
        root = TNode('r'); comp = Composition(root)
        movs = [MovableContent(None) for _ in range(3)]
        place = State({})            # movable index -> (container, slot)
        wrap = State(True)           # container B sits inside a removable wrapper
        MObs.rem, MObs.forg, MObs.ab = {}, {}, {}
        def body_for(m):
            def body(label):
                remember(300, lambda: MObs(m))
                Leaf(f"m{m}:{label}", 301)
                restartable(302, [label], lambda: Leaf(f"in{m}:{label}", 303))
            return body
        for m, mc in enumerate(movs): mc.content = body_for(m)
        def container(name, site):
            c = C(); c.start_node(site, lambda: TNode(name))
            here = sorted((slot, m) for m, (cn, slot) in place.value.items() if cn == name)
            for slot, m in here:
                key_group(m, site + 1, lambda m=m: movable(movs[m], 310, f"{name}{slot}"))
            c.end_group()
        def content():
            container('A', 200)
            if wrap.value:
                key_group('w', 220, lambda: container('B', 230))
            Leaf("end", 240)
        comp.set_content(content)
        visible = set()
        for step in range(10):
            rem_before = dict(MObs.rem)
            newp = {}
            for m in range(3):
                if random.random() < 0.75: newp[m] = (random.choice('AB'), random.randrange(4))
            place.value = newp
            if random.random() < 0.3: wrap.value = not wrap.value
            comp.frame()
            now = {m for m, (cn, _) in newp.items() if cn == 'A' or wrap._v}
            def exp(name): return sum(([f"m{m}:{name}{sl}", f"in{m}:{name}{sl}"]
                                       for sl, m in sorted((sl, m) for m, (cn, sl) in newp.items() if cn == name)), [])
            assert [x.text for x in root.children[0].children] == exp('A'), (trial, step, 'A')
            if wrap._v:
                assert [x.text for x in root.children[1].children] == exp('B'), (trial, step, 'B')
                assert root.children[2].text == "end"
            else:
                assert len(root.children) == 2 and root.children[1].text == "end"
            comp.table.validate()
            for m in now & visible:          # was shown and still is: same remembered object
                assert MObs.rem.get(m, 0) == rem_before.get(m, 0), (trial, step, m, 'state lost on move')
            for m in range(3):
                live = MObs.rem.get(m, 0) - MObs.forg.get(m, 0)
                assert live == (1 if m in now else 0), (trial, step, m, live)
            visible = now

for name, fn in list(globals().items()):
    if name.startswith('test_'): fn(); print('PASS', name)
