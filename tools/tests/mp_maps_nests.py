#!/usr/bin/env python3
"""How near the nests lie to each start, from the files of
tools/tests/mp_maps.gd --maps-fair (seen by every player, --maps-slots=all):
the building pegs in the first workshop's range within the guards' reach.

  tools/tests/mp_maps_nests.py fair1.jsonl ...
"""
import collections, json, sys

CELL = 9.8
WAKE, FAR = 6.5, 10.0 # (Monsters.GUARD_WAKE; and with the way there)

rows = [json.loads(l) for f in sys.argv[1:] for l in open(f)]
rows = [r for r in rows if r.get("pegs_to_nest")]


def spread(a):
    a = sorted(a)
    return "least %.1f  10%% %.1f  middle %.1f  90%% %.1f  most %.1f" % tuple(a[round(q * (len(a) - 1))] for q in (0, .1, .5, .9, 1))


def share(r, d):
    return 100.0 * sum(x <= d for x in r["pegs_to_nest"]) / len(r["pegs_to_nest"])


for n in sorted({r["players"] for r in rows}):
    maps = collections.defaultdict(dict)
    for r in rows:
        if r["players"] == n:
            maps[r["seed"]][r["slot"]] = r
    maps = {s: [m[k] for k in sorted(m)] for s, m in maps.items() if len(m) == n}
    all_ = [r for m in maps.values() for r in m]
    if not all_:
        continue
    near = lambda r: r["nests"][0] * CELL
    print(f"===== {n} players: {len(maps)} maps, {len(all_)} starts")
    print("home to the nearest nest (units):", spread(map(near, all_)))
    print("  furthest less nearest in a map:", spread(max(map(near, m)) - min(map(near, m)) for m in maps.values()))
    print("  homes with a nest within 10 units:", sum(near(r) <= 10 for r in all_), " 15:", sum(near(r) <= 15 for r in all_), " 20:", sum(near(r) <= 20 for r in all_))
    print("first workshop to the nearest nest:", spread(r["shop_to_nest"] for r in all_), " within 6.5:", sum(r["shop_to_nest"] <= WAKE for r in all_))
    for d in (WAKE, FAR):
        print(f"-- pegs within {d} of a nest, % of a start's: {spread(share(r, d) for r in all_)}")
        print("   their number:", spread(sum(x <= d for x in r["pegs_to_nest"]) for r in all_), " none at all:", sum(share(r, d) == 0 for r in all_), "starts")
        gap = {s: [round(share(r, d)) for r in m] for s, m in maps.items()}
        print("   worst less best in a map:", spread(max(g) - min(g) for g in gap.values()))
        print("   one has 20 % or more and another 5 % or less:", sum(max(g) >= 20 and min(g) <= 5 for g in gap.values()), "maps")
        print("   worst:", sorted(gap.items(), key=lambda x: min(x[1]) - max(x[1]))[:6])
