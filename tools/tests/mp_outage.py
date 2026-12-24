#!/usr/bin/env python3
"""tools/mplab.py with a line that is dead for CUT seconds each time the host's
tools/tests/mp_outage.gd writes its file. Same options as mplab.py, e.g.
  tools/tests/mp_outage.py --players 2 --time 75 --lag 60 --script res://tools/tests/mp_outage.gd --grep '^OUT' -- [--no-settle]
"""
import os, sys, tempfile, time
sys.path.insert(0, os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
import mplab

CUT = float(os.environ.get("CUT", "0.6"))
FILE = os.path.join(tempfile.mkdtemp(prefix="outage"), "cut")
state = {"read": "", "till": 0.0}


class Random:
    """Asked for each packet: 0 = lost."""

    @staticmethod
    def random():
        try:
            said = open(FILE).read()
        except OSError:
            said = ""
        now = time.monotonic()
        if said and said != state["read"]:
            state["read"], state["till"] = said, now + CUT
        return -1.0 if now < state["till"] else 1.0

    uniform = staticmethod(__import__("random").uniform)


mplab.random = Random
sys.argv += ([] if "--" in sys.argv else ["--"]) + ["--outage-file=" + FILE]
mplab.main()
