#!/usr/bin/env python3
"""What the runs of tools/tests/mp_night.gd say, in numbers.
  tools/tests/mp_night.py sum <run folder>...    host against joined players, a night
  tools/tests/mp_night.py kinds <run folder>...  what the Stingers dived at, how it ended
  tools/tests/mp_night.py look <run folder>...   (--nt-look) the same Stingers everywhere?
"""
import bisect, glob, json, math, re, sys


def rows(path, tag):
    for l in open(path, errors="replace"):
        if l.startswith(tag + " "):
            try:
                yield json.loads(l[len(tag) + 1:])
            except ValueError:
                pass


def mean(x):
    return sum(x) / len(x) if x else float("nan")


def summary(dirs):
    keys = ["dives", "near", "stings", "harm", "on_lord", "on_man", "on_folk", "men_down", "folk_down", "lord_down", "pile"]
    got = {}
    per_run = []
    for d in dirs:
        boss = [r for r in rows(d + "/p0.log", "NT")]
        for p in sorted(glob.glob(d + "/p*.log")):
            for r in rows(p, "NT"):
                b = next((x for x in boss if x["night"] == r["night"]), {})
                r = {**r, "dives": b.get("dives_%d" % r["slot"], 0), "near": b.get("near_%d" % r["slot"], 0)}
                who = "host" if r["slot"] == 0 else "joined"
                for g in (who, "p%d" % r["slot"]):
                    for k in keys:
                        got.setdefault(g, {}).setdefault(k, []).append(r.get(k, 0))
        by = {}
        for p in sorted(glob.glob(d + "/p*.log")):
            for r in rows(p, "NT"):
                by.setdefault(r["slot"], []).append(r.get("stings", 0))
        per_run.append((d.rstrip("/").split("/")[-1], {k: "%.1f x%d" % (mean(v), len(v)) for k, v in by.items()},
                        "most out %s" % [b.get("most") for b in boss], "left out at dawn %s" % [b.get("left_out") for b in boss],
                        "bursts %d told %d" % (sum(b.get("bursts", 0) for b in boss), sum(b.get("told_spear", 0) for b in boss))))
    print("mean a night (+- standard error)")
    print("%-8s %5s " % ("", "n") + " ".join("%13s" % k for k in keys))
    for g in sorted(got):
        n = len(got[g]["stings"])
        out = []
        for k in keys:
            v = got[g][k]
            m = mean(v)
            se = math.sqrt(sum((x - m) ** 2 for x in v) / max(n - 1, 1) / n)
            out.append("%7.1f+-%4.1f" % (m, se))
        print("%-8s %5d " % (g, n) + " ".join("%13s" % x for x in out))
    for r in per_run:
        print("  ", *r)


def look(dirs):
    for d in dirs:
        host = list(rows(d + "/p0.log", "NL"))
        for p in sorted(glob.glob(d + "/p[1-9].log")):
            ts = [h["t"] for h in host]
            n = miss = extra = states = 0
            off, late, counts = [], [], 0
            nests = 0
            for r in rows(p, "NL"):
                if not r["mirror"] or not ts:
                    continue
                i = bisect.bisect(ts, r["t"])
                h = min((host[j] for j in (i - 1, i) if 0 <= j < len(ts)), key=lambda x: abs(x["t"] - r["t"]), default=None)
                if h is None or abs(h["t"] - r["t"]) > 0.35:
                    continue
                a = {m[0]: m for m in h["n"]}
                b = {m[0]: m for m in r["n"]}
                n += 1
                late.append(abs(h["t"] - r["t"]))
                miss += len(set(a) - set(b))
                extra += len(set(b) - set(a))
                counts += len(a)
                nests += sum(1 for x, y in zip(h["nests"], r["nests"]) if (x < 0) != (y < 0))
                for k in set(a) & set(b):
                    off.append(math.dist(a[k][2:4], b[k][2:4]))
                    states += a[k][1] != b[k][1]
            off.sort()
            q = lambda f: off[min(int(len(off) * f), len(off) - 1)] if off else float("nan")
            print("%s %s: %d looks, %d Stingers seen by the host; missing here %d, here only %d, another state %d; "
                  "place off by (m) middle %.2f, 95%% %.2f, most %.2f; nests standing here only or there only %d"
                  % (d.rstrip("/").split("/")[-1], p[-6:-4], n, counts, miss, extra, states, q(.5), q(.95), q(1), nests))


def kinds(dirs):
    """How the dives came about and ended, by whose people: a night's mean."""
    got, n = {}, 0
    for d in dirs:
        for r in rows(d + "/p0.log", "NT"):
            n += 1
            for k, v in r.items():
                if k.startswith(("kind_", "end_")):
                    got[k] = got.get(k, 0) + v
    for k in sorted(got):
        print("  %-28s %6.1f" % (k, got[k] / n))


{"sum": summary, "look": look, "kinds": kinds}[sys.argv[1]](sys.argv[2:])
