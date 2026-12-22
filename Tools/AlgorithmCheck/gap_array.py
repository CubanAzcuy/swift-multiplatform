# Model of Swift GapArray<T>: same moveGap/ensureGap/insert/remove logic.
class GapArray:
    def __init__(s): s.st = []; s.gs = 0; s.ge = 0
    def gap(s): return s.ge - s.gs
    def __len__(s): return len(s.st) - s.gap()
    def phys(s, i): return i if i < s.gs else i + s.gap()
    def __getitem__(s, i): return s.st[s.phys(i)]
    def __setitem__(s, i, v): s.st[s.phys(i)] = v
    def move_gap(s, i):
        g = s.gap()
        if g == 0: s.gs = s.ge = i; return   # empty gap: nothing to shift (copy-then-clear would erase)
        if i < s.gs:
            for k in range(s.gs - 1, i - 1, -1): s.st[k + g] = s.st[k]; s.st[k] = None
        elif i > s.gs:
            for k in range(s.ge, i + g): s.st[k - g] = s.st[k]; s.st[k] = None
        s.gs = i; s.ge = i + g
    def ensure_gap(s, n):
        if s.gap() >= n: return
        cnt = len(s); cap = max(len(s.st) * 2, cnt + n, 16)
        new = s.st[:s.gs] + [None] * (cap - cnt) + s.st[s.ge:]
        s.ge = s.gs + (cap - cnt); s.st = new
    def insert(s, i, v): s.insert_many(i, [v])
    def insert_many(s, i, vs):
        if not vs: return
        s.move_gap(i); s.ensure_gap(len(vs))
        for k, v in enumerate(vs): s.st[s.gs + k] = v
        s.gs += len(vs)
    def remove_range(s, lo, hi):
        if hi <= lo: return
        s.move_gap(lo)
        for k in range(s.ge, s.ge + (hi - lo)): s.st[k] = None
        s.ge += hi - lo
    def to_list(s): return [s[i] for i in range(len(s))]

import random
random.seed(5)
for trial in range(400):
    g = GapArray(); ref = []
    for _ in range(300):
        op = random.random()
        if op < 0.45:
            i = random.randint(0, len(ref)); vs = [random.randint(0, 999) for _ in range(random.randint(1, 4))]
            g.insert_many(i, vs); ref[i:i] = vs
        elif op < 0.75 and ref:
            lo = random.randint(0, len(ref) - 1); hi = random.randint(lo, min(len(ref), lo + 5))
            g.remove_range(lo, hi); del ref[lo:hi]
        elif ref:
            i = random.randrange(len(ref)); v = random.randint(0, 999); g[i] = v; ref[i] = v
        assert g.to_list() == ref
print("GapArray model matches Array semantics: 400 trials x 300 ops")
