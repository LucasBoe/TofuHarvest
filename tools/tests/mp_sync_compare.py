#!/usr/bin/env python3
"""Lines up the SYNC lines (tools/tests/mp_sync.gd) of one game's logs and says
what differs between a player's own truth and what the others show of it.

  tools/tests/mp_sync_compare.py <run folder> [--slack 3] [--show 12] [--until s]

A difference counts once it is there in more than --slack looks in a row (a
look every 2 s; what is under way gets that long to arrive)."""
import collections, glob, json, os, sys

args = sys.argv[1:]
def opt(name, d):
    return type(d)(args[args.index(name) + 1]) if name in args else d
SLACK, SHOW = opt("--slack", 3), opt("--show", 12)
folder = args[0]
looks = collections.defaultdict(dict)
for f in sorted(glob.glob(os.path.join(folder, "p*.log"))):
    for l in open(f, errors="replace"):
        if l.startswith("SYNC "):
            try:
                d = json.loads(l[5:])
            except ValueError:
                continue
            looks[d["t"]][d["slot"]] = d
slots = sorted({s for v in looks.values() for s in v})
ts = [t for t in sorted(looks) if len(looks[t]) == len(slots)]
if not ts:
    sys.exit("no looks in common")

run, worst, first, last, ex, at_end = {}, {}, {}, {}, {}, set()
gone = set()

def far(a, b):
    return ((a[0] - b[0]) ** 2 + (a[1] - b[1]) ** 2) ** 0.5

def diffs(t):
    now, out = looks[t], {}
    sp = {s: now[s]["speed"] for s in slots}
    if len(set(sp.values())) > 1:
        out["speed"] = sp
    fast = max(max(sp.values()), 1.0)
    base = now[slots[0]]
    for s in slots[1:]:
        d = abs((now[s]["tod"] - base["tod"] + .5) % 1 - .5)
        if d > 0.004 * max(fast, 1) / 2 + 0.003:
            out[f"clock {s}"] = (base["tod"], now[s]["tod"])
        for k in ("roads", "wallcells"):
            if now[s][k] != base[k]:
                a, b = set(base[k]), set(now[s][k])
                out[f"{k} {s} vs 0"] = {"only 0": sorted(a - b)[:20], f"only {s}": sorted(b - a)[:20]}
        if [n > 0 for n in now[s]["nests"]] != [n > 0 for n in base["nests"]]:
            out[f"nests {s}"] = (base["nests"], now[s]["nests"])
        a, b = base["mon"], now[s]["mon"]
        if set(a) != set(b):
            for i in set(a) ^ set(b):
                out[f"stinger {i} only on {'0' if i in a else s} (looked at by {s})"] = 1
        for i in set(a) & set(b):
            if far(a[i], b[i]) > 3.0 * max(1, fast / 2):
                out[f"stinger {i} place {s}"] = (a[i], b[i])
        for k in ("tree", "mushroom"):
            if k + "_gone" in now[s] and k + "_gone" in base:
                if now[s][k + "_first"] == base[k + "_first"]:
                    a, b = set(base[k + "_gone"]), set(now[s][k + "_gone"])
                    for x in a - b:
                        out[f"{k} {x} stands on {s}, gone on 0"] = 1
                    for x in b - a:
                        out[f"{k} {x} stands on 0, gone on {s}"] = 1
                else:
                    out[f"{k}s first list {s}"] = (base[k + "s"], now[s][k + "s"])
                a, b = set(base[k + "_new"]), set(now[s][k + "_new"])
                if a != b:
                    out[f"{k}s new {s}"] = (len(a - b), len(b - a), sorted(a ^ b)[:4])
        if "stakes" in now[s] and "stakes" in base:
            for what, pick in (("places", lambda q: True), ("standing", lambda q: q[2]), ("gate posts", lambda q: q[4]), ("beaten down", lambda q: q[3])):
                a = {(round(q[0], 1), round(q[1], 1)) for q in base["stakes"] if pick(q)}
                b = {(round(q[0], 1), round(q[1], 1)) for q in now[s]["stakes"] if pick(q)}
                near = lambda q, z: any(abs(q[0] - x) < .16 and abs(q[1] - y) < .16 for x, y in z)
                m = [q for q in a if not near(q, b)]
                n = [q for q in b if not near(q, a)]
                if len(m) + len(n) > 0:
                    out[f"stakes {what} {s} vs 0"] = f"{len(a)} on 0, {len(b)} on {s}; {len(m)} only on 0, {len(n)} only on {s}"
        elif "stakes" in run:
            pass
    for o in slots:
        for w in slots:
            if o == w:
                continue
            own, seen = now[o]["own"], now[w]["seen"].get(str(o))
            tag = f"{o} on {w}"
            if seen is None:
                continue
            for k, name in (("b", "building"), ("p", "person"), ("f", "field"), ("s", "boat"), ("r", "ram")):
                a, b = own[k], seen[k]
                for i in set(a) - set(b):
                    out[f"{name} {i} of {tag}: missing"] = a[i]
                for i in set(b) - set(a):
                    out[f"{name} {i} of {tag}: too many"] = b[i]
                for i in set(a) & set(b):
                    x, y = a[i], b[i]
                    if k == "b":
                        for j, n in ((0, "kind"), (1, "cell"), (5, "done"), (8, "broken")):
                            if x[j] != y[j]:
                                out[f"building {i} of {tag}: {n}"] = (x, y)
                        if far(x[2:4], y[2:4]) > 0.05 or abs((x[4] - y[4] + 3.1416) % 6.2832 - 3.1416) > 0.03 and x[7] == 0:
                            out[f"building {i} of {tag}: place"] = (x, y)
                        if abs(x[6] - y[6]) > 0.02:
                            out[f"building {i} of {tag}: progress"] = (x, y)
                        if abs(x[7] - y[7]) > 0.02:
                            out[f"building {i} of {tag}: harm"] = (x, y)
                    elif k == "p":
                        if far(x, y) > 1.5 * max(1, fast):
                            out[f"person {i} of {tag}: place"] = (x, y)
                        if abs(x[2] - y[2]) > 8:
                            out[f"person {i} of {tag}: health"] = (x, y)
                        if x[3] != y[3]:
                            out[f"person {i} of {tag}: arms"] = (x, y)
                        if x[4] != y[4]:
                            out[f"person {i} of {tag}: look"] = (x, y)
                    elif k == "f":
                        if x[0] != y[0] or abs(x[1] - y[1]) > 0.1 or x[2:] != y[2:]:
                            out[f"field {i} of {tag}"] = (x, y)
                    elif k == "s":
                        if x[0] != y[0] or far(x[1:], y[1:]) > 2 * max(1, fast):
                            out[f"boat {i} of {tag}"] = (x, y)
                    elif far(x, y) > 1.5 * max(1, fast):
                        out[f"ram {i} of {tag}: place"] = (x, y)
            if (w in own["war"]) != seen["war"] and o < w:
                out[f"war {o} and {w}"] = (own["war"], seen["war"])
    return out

prev_full = {}
start = ts[0]
sizes = collections.Counter()
for n, t in enumerate(ts):
    d = diffs(t)
    full = any("stakes" in looks[t][s] for s in slots) and all("stakes" in looks[t][s] for s in slots)
    for k in list(run):
        slow = k.startswith(("stakes", "tree", "mushroom"))
        if k not in d and (full or not slow):
            del run[k]
    for k, v in d.items():
        run[k] = run.get(k, 0) + 1
        if run[k] > worst.get(k, 0):
            worst[k] = run[k]
            first.setdefault(k, t)
            ex[k] = v
        last[k] = t
    at_end = set(d)
import re
kinds = collections.defaultdict(list)
for k, n in worst.items():
    need = 2 if k.startswith(("stakes", "tree", "mushroom")) else SLACK + 1
    if n >= need:
        kinds[re.sub(r"-?\d+(\.\d+)?(,-?\d+\.\d+)?", "#", k)].append((n, k))
span = ts[-1] - ts[0]
missing = len([t for t in looks if ts[0] <= t <= ts[-1]]) - len(ts)
print(f"{folder}: {len(slots)} players, {len(ts)} looks in common ({missing} not), slots {slots}")
e = looks[ts[-1]]
for s in slots:
    x = e[s]
    b = x["own"]["b"]
    print(f"  p{s}: speed {x['speed']}, tod {x['tod']}, days {x['days']} (clock {x['cdays']}, tools {x['tooldays']}), set back {x['back']}x, noons {x['noons']}, dawns {x['dawns']}, nights {x['night_no']}; "
          f"{len(b)} buildings ({sum(1 for q in b.values() if not q[5])} sites, {sum(1 for q in b.values() if q[7] > 0)} hurt), {len(x['own']['p'])} people out, {len(x['own']['f'])} fields, "
          f"{len(x['own']['s'])} boats, {len(x['wallours'])} walled cells, {len(x['roads'])} roads, war {x['own']['war']}, {len(x['mon'])} stingers, {x['dead']} dead")
m = max((abs((looks[t][s]['tod'] - looks[t][slots[0]]['tod'] + .5) % 1 - .5) for t in ts for s in slots), default=0)
print(f"  the clocks' greatest gap: {m:.4f} days")
if not kinds:
    print("  CLEAN: nothing differed for longer than", SLACK, "looks")
for kind, v in sorted(kinds.items(), key=lambda q: -len(q[1])):
    v.sort(reverse=True)
    end = sum(1 for _, k in v if k in at_end)
    print(f"  {len(v)}x {kind}  (longest {v[0][0]} looks, {end} still at the end)")
    for n, k in v[:SHOW if SHOW < 5 else 3]:
        print(f"      {k}: {n} looks from +{first[k] - ts[0]}: {json.dumps(ex[k])[:230]}")
