#!/usr/bin/env python3
"""Says to a running player what to do (tools/tests/mp_hands.gd, live) and shows
what came of it:  tools/tests/hands.py <folder> Ada 'click btn:Start' 'wait 1' 'shot start'
Several players at once: ... Ada 'shot a' -- Bo 'shot a'
"""
import os, sys, time

folder, rest = sys.argv[1], sys.argv[2:]
jobs, now = [], []
for x in rest + ["--"]:
    if x == "--":
        if now:
            jobs.append(now)
        now = []
    else:
        now.append(x)
waits = []
for who, *lines in jobs:
    n = 1
    while os.path.exists(f"{folder}/{who}_{n}.cmd"):
        n += 1
    with open(f"{folder}/{who}_{n}.new", "w") as f:
        f.write("\n".join(lines) + "\n")
    os.rename(f"{folder}/{who}_{n}.new", f"{folder}/{who}_{n}.cmd")
    waits.append((who, f"{folder}/{who}_{n}.out"))
until = time.time() + 110
for who, out in waits:
    while not os.path.exists(out) and time.time() < until:
        time.sleep(0.05)
    print(f"== {who}")
    print(open(out).read() if os.path.exists(out) else "no answer")
