#!/usr/bin/env python3
"""How fair the starts are (tools/tests/mp_maps.gd --maps-fair=<file>):
  tools/tests/mp_maps_starts.py <file.jsonl> ...
"""
import collections, json, math, sys
import numpy as np

CS = 9.8
KINDS = ["hut", "farm", "gatherers", "fishers", "woodcamp", "reedcamp", "digpit", "training_camp"]


def land(d, at, reach, foreign=True):
    c = collections.Counter()
    for id_, x, y, ter, tags, closed, hearth, river in d["cells"]:
        if math.hypot(x - at[0], y - at[1]) > reach * CS or hearth or (closed and foreign):
            continue
        c["cells"] += 1
        for t in tags:
            c[t] += 1
        if not tags:
            c["other"] += 1
        c["river"] += river
    return c


def pct(a):
    a = np.array(a, float)
    return f"least {a.min():.1f}  10% {np.percentile(a, 10):.1f}  middle {np.median(a):.1f}  90% {np.percentile(a, 90):.1f}  most {a.max():.1f}"


maps = collections.defaultdict(dict)
for f in sys.argv[1:]:
    for l in open(f):
        d = json.loads(l)
        maps[(d["players"], d["seed"])][d["slot"]] = d
for n in (2, 3, 4):
    ms = {s: m for (p, s), m in maps.items() if p == n and len(m) == n}
    if not ms:
        continue
    al = [d for m in ms.values() for d in m.values()]
    print(f"\n===== {n} players: {len(ms)} maps, {len(al)} starts")
    pairs = [(o["cells"], s, d["slot"], o["slot"]) for s, m in ms.items() for d in m.values() for o in d["others"] if o["slot"] > d["slot"]]
    print("homes apart (cells):", pct([p[0] for p in pairs]), " closest:", [f"{p[0]:.1f} seed {p[1]}" for p in sorted(pairs)[:4]])
    print("  to the nearest other, spread within a map:", pct([max(min(o["cells"] for o in d["others"]) for d in m.values()) - min(min(o["cells"] for o in d["others"]) for d in m.values()) for m in ms.values()]))
    off = [(s, d["slot"], o["slot"], round(o["ends_off"], 1)) for s, m in ms.items() for d in m.values() for o in d["others"] if o["ends_off"] > 2 and o["slot"] > d["slot"]]
    print(f"cannot walk to each other: {len(off)} of {len(pairs)} pairs, in {len({x[0] for x in off})} maps", off[:12])
    det = [o["walk"] / o["cells"] for d in al for o in d["others"] if o["ends_off"] <= 2]
    print("way on foot / straight line:", pct(det))
    print("nearest nest (cells):", pct([d["nests"][0] if d["nests"] else 99 for d in al]), " nests within 3:", pct([sum(x <= 3 for x in d["nests"]) for d in al]),
          " none on the map:", sum(not d["nests"] for d in al))
    bad = [(s, d["slot"], d["bad"]) for s, m in ms.items() for d in m.values() if d["bad"]]
    print("unsound:", len(bad), bad[:10], " people stuck:", [(s, d["slot"], d["stuck"]) for s, m in ms.items() for d in m.values() if d["stuck"]][:10],
          " people:", dict(collections.Counter(d["people"] for d in al)))
    print("hall's ground, highest less lowest (m):", pct([d.get("hall_slope", 0) for d in al]))
    shop = {id(d): d["shop"][:2] if "shop" in d else d["home"] for d in al}
    print("-- land within 3 cells of the first workshop (cells)")
    for t in ("cells", "meadow", "forest", "swamp", "shore"):
        v = {id(d): land(d, shop[id(d)], 3.0)[t] for d in al}
        sp = [max(v[id(d)] for d in m.values()) - min(v[id(d)] for d in m.values()) for m in ms.values()]
        none = [(s, d["slot"]) for s, m in ms.items() for d in m.values() if v[id(d)] == 0]
        print(f"  {t:8} {pct(list(v.values()))} | best-worst in a map: {pct(sp)} | none: {len(none)} {none[:8]}")
    print("-- buildings of a kind that fit in its range (each kind alone)")
    for k in KINDS:
        v = {id(d): d.get("fits", {}).get(k, 0) for d in al}
        sp = [max(v[id(d)] for d in m.values()) - min(v[id(d)] for d in m.values()) for m in ms.values()]
        none = [(s, d["slot"]) for s, m in ms.items() for d in m.values() if v[id(d)] == 0]
        unfair = [s for s, m in ms.items() if min(v[id(d)] for d in m.values()) == 0 < max(v[id(d)] for d in m.values())]
        print(f"  {k:13} {pct(list(v.values()))} | best-worst: {pct(sp)} | starts with none: {len(none)} ({100 * len(none) / len(al):.0f}%), maps where one has none and another has: {len(unfair)} {none[:8]}")
    pegs = {id(d): d.get("pegs", 0) for d in al}
    print("pegs in range:", pct(list(pegs.values())), "| worst share of the best in a map:", pct([min(pegs[id(d)] for d in m.values()) / max(1, max(pegs[id(d)] for d in m.values())) for m in ms.values()]),
          "| fewest:", sorted((pegs[id(d)], s, d["slot"]) for s, m in ms.items() for d in m.values())[:6])
    print("by slot, pegs (middle):", [round(float(np.median([pegs[id(m[k])] for m in ms.values()]))) for k in range(n)],
          " meadow:", [round(float(np.mean([land(m[k], shop[id(m[k])], 3)["meadow"] for m in ms.values()])), 1) for k in range(n)],
          " forest:", [round(float(np.mean([land(m[k], shop[id(m[k])], 3)["forest"] for m in ms.values()])), 1) for k in range(n)],
          " swamp:", [round(float(np.mean([land(m[k], shop[id(m[k])], 3)["swamp"] for m in ms.values()])), 1) for k in range(n)],
          " farms:", [round(float(np.mean([m[k].get("fits", {}).get("farm", 0) for m in ms.values()])), 1) for k in range(n)])
    if any("grow_done" in d for d in al):
        done = [(d["grow_of"] - d["grow_done"], s, d["slot"], d["grow_no"]) for s, m in ms.items() for d in m.values() if "grow_done" in d]
        miss = collections.Counter(k for x in done for k in x[3])
        print(f"-- the {al[0].get('grow_of')} buildings for 40 people in the first workshop's range: all fit in {sum(x[0] == 0 for x in done)} of {len(done)} starts; not placed (starts): {dict(miss)}")
        print("   no place at all left for:", sorted(done, key=lambda x: -x[0])[:6])
    # Ranges: two workshops 3 cells each reach into each other under 6 cells.
    over = [math.dist(shop[id(a)], shop[id(b)]) / CS for m in ms.values() for a in m.values() for b in m.values() if a["slot"] < b["slot"]]
    print(f"first workshops' ranges overlap: {sum(x < 6 for x in over)} of {len(over)} pairs; apart (cells) {pct(over)}")
