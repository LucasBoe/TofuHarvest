#!/usr/bin/env python3
"""Two folders of maps (tools/tests/mp_maps.gd --maps-dump) compared part by
part: which differ, by how much, and whether the game's own fingerprint
(MultiplayerLevel.fingerprint) would have told.

  tools/tests/mp_maps_compare.py <folder a> <folder b> [--all]
"""
import collections, glob, json, os, sys
import numpy as np

# How far a number may be off before a player could notice (map units; the
# counts and numbers of cells: not at all).
SAME = {"centres": .25, "borders": .25, "land": .05, "rivers": .25, "river_heights": .1, "heights": .1,
        "road_nodes": .25, "trees": .05, "mushrooms": .05, "nests": .25, "halls": .1, "walk_cost": .02, "pegs": .1}


def load(path):
    with open(path, "rb") as f:
        head = json.loads(f.readline())
        out = {}
        for name, kind, n in head["parts"]:
            w = {"i": 1, "f": 1, "f2": 2, "f3": 3}[kind]
            a = np.frombuffer(f.read(n * w * 4), dtype=np.int32 if kind == "i" else np.float32)
            out[name] = a.reshape(-1, w) if w > 1 else a
        return head["print"], out


def compare(a, b):
    """name -> (how: "size", "much" or "bits"; how many entries off; the most)"""
    out = {}
    for k in a:
        x, y = a[k], b[k]
        if x.shape != y.shape:
            out[k] = ("size", abs(len(x) - len(y)), 0.0)
        elif x.tobytes() != y.tobytes():
            d = np.abs(x.astype(np.float64) - y.astype(np.float64))
            much = d > SAME.get(k, 0.5)
            out[k] = ("much" if much.any() else "bits", int((much if much.any() else d > 0).reshape(len(x), -1).any(1).sum()), float(np.nanmax(d)))
    return out


def main():
    da, db = sys.argv[1:3]
    names = sorted(set(map(os.path.basename, glob.glob(da + "/*.bin"))) & set(map(os.path.basename, glob.glob(db + "/*.bin"))),
                   key=lambda n: [int(x) for x in n[:-4].split("_")])
    kinds = collections.defaultdict(collections.Counter)
    most = collections.Counter()
    told = missed = same = false = 0
    for n in names:
        fa, a = load(f"{da}/{n}")
        fb, b = load(f"{db}/{n}")
        d = compare(a, b)
        real = [k for k in d if d[k][0] != "bits"]
        for k, (how, _, big) in d.items():
            kinds[k][how] += 1
            most[k] = max(most[k], big)
        if not d:
            same += 1
        told += bool(real) and fa != fb
        missed += bool(real) and fa == fb
        false += not real and fa != fb
        if real or fa != fb or "--all" in sys.argv:
            print(f"{n[:-4]:>12} print {'DIFFERS' if fa != fb else 'alike'}: " + ", ".join(f"{k} {d[k][0]} {d[k][1]} ({d[k][2]:.3g})" for k in real))
    print(f"{len(names)} maps: {same} the same to the last bit; differing so that it shows: {told} told by the fingerprint,"
          f" {missed} missed; fingerprint differs although nothing shows: {false}")
    for k, c in kinds.items():
        print(f"  {k:14} {dict(c)}  most {most[k]:.3g}")


main()
