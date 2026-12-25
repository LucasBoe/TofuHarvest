#!/usr/bin/env python3
"""Games of 1-4 players on this computer, for tests: starts them, waits, says
what went wrong. Several of these can run side by side: each game has a port
of its own, all of them together share SLOTS instances (it waits for free
ones: whoever holds the fewest goes next, SHARE at most for one worktree while
it has some running), and the players' files (names, progress) go to a folder
of the lab, not to the real ones. --queue shows who runs and who waits.

  tools/mplab.py --players 3 --time 40 --script tools/mp_bot.gd -- --bot=war
  tools/mplab.py --players 2 --time 30 --lag 80 --jitter 30 --loss 5 ...
  tools/mplab.py --scene res://scenes/levels/sandbox.tscn --players 1 --time 20

Everything after `--` goes to every player; --p0 "..." to --p3 "..." to one.
Player 0 hosts, the others join and the game starts once all are there
(--no-lobby: nobody hosts or joins by itself, the script does it).
The script (a Node, in every player; path in the project or absolute) lives
beside Net from the program's start to its end. Logs: <out>/p0.log ...
"""
import argparse, collections, fcntl, heapq, json, os, random, re, select, shlex, shutil
import signal, socket, subprocess, sys, threading, time

GODOT = os.environ.get("MPLAB_GODOT", "/Applications/Godot.app/Contents/MacOS/Godot")
LAB = os.environ.get("MPLAB", "/private/tmp/claude-501/mplab")
SLOTS = int(os.environ.get("MPLAB_SLOTS", "14"))
SHARE = int(os.environ.get("MPLAB_SHARE", "5"))
# The first network port tried. (Another lab beside this one, with a folder of
# its own: give it others - a port looks free until the game has loaded.)
PORTS = int(os.environ.get("MPLAB_PORTS", "25000"))
# (Whose runs these are: the worktree this file lies in.)
WHO = os.environ.get("MPLAB_WHO") or os.path.basename(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
NAMES = ["Ada", "Bo", "Cy", "Di"]
INF = float("inf")
# (Seen as players quit; nothing of ours.)
HARMLESS = ("Unable to send packet on channel", "resources still in use at exit",
            "ObjectDB instances leaked", "were leaked", "was leaked", "RID allocations")


def lock(path, wait):
    f = open(path, "w")
    try:
        fcntl.flock(f, fcntl.LOCK_EX | (0 if wait else fcntl.LOCK_NB))
        return f
    except OSError:
        f.close()
        return None


def alive(pid):
    try:
        os.kill(int(pid), 0)
    except ProcessLookupError:
        return False
    except PermissionError:
        pass
    return True


def queue(change):
    """The queue (process id -> its run) read, `change`d and written back,
    with nobody else in between; what `change` returns."""
    with open(f"{LAB}/queue.lock", "w") as gate:
        fcntl.flock(gate, fcntl.LOCK_EX)
        try:
            was = json.load(open(f"{LAB}/queue.json"))
        except (OSError, ValueError):
            was = {}
        q = {p: dict(r) for p, r in was.items() if alive(p)}
        out = change(q)
        if q != was:
            with open(f"{LAB}/queue.json.new", "w") as f:
                json.dump(q, f)
            os.replace(f"{LAB}/queue.json.new", f"{LAB}/queue.json")
    return out


def order(q):
    """Those waiting (process ids), the next one first: whoever already takes
    slots; then by how many its worktree holds and how long it has been waiting,
in one worktree --first and then the oldest.
    Without those whose worktree has its SHARE."""
    held = collections.Counter()
    for r in q.values():
        held[r["who"]] += r["n"] if r["runs"] else 0
    may = [p for p, r in q.items() if not r["runs"] and
           (r["takes"] or not held[r["who"]] or held[r["who"]] + r["n"] <= SHARE)]
    oldest = {}
    for p in may:
        oldest[q[p]["who"]] = min(oldest.get(q[p]["who"], INF), q[p]["since"])

    def key(p):
        r = q[p]
        return (not r["takes"], held[r["who"]], oldest[r["who"]], r["who"], not r["first"], r["since"])
    return sorted(may, key=key)


def take_slots(n, name, first=False):
    """n of the SLOTS, when it is this run's turn (order); let go when this
    program ends."""
    me = str(os.getpid())

    def ask(q):
        q[me] = {"who": WHO, "name": name, "n": n, "first": first, "since": time.time(), "takes": False, "runs": False}

    def my_turn(q):
        if order(q)[:1] == [me]:
            q[me]["takes"] = True
        return q[me]["takes"]

    queue(ask)
    held, said = {}, False
    while not queue(my_turn):
        if not said:
            print("[lab] waiting for its turn (--queue shows who is before it) ...", flush=True)
            said = True
        time.sleep(random.uniform(1.0, 2.0))
    while len(held) < n:
        for i in range(SLOTS):
            if i not in held and len(held) < n:
                f = lock(f"{LAB}/slot{i:02d}.lock", False)
                if f:
                    held[i] = f
        if len(held) < n:
            time.sleep(0.3)
    queue(lambda q: q[me].update(takes=False, runs=True, since=time.time()))
    return held


def show_queue():
    def tell(q):
        for p in sorted((p for p in q if q[p]["runs"]), key=lambda p: (q[p]["who"], q[p]["since"])):
            r = q[p]
            print(f"  runs   {r['who']:28} {r['n']} slots  {(time.time() - r['since']) / 60:5.1f} min  {r['name']} (process {p})")
        up = order(q)
        for p in up + [p for p in q if not q[p]["runs"] and p not in up]:
            r = q[p]
            print(f"  waits  {r['who']:28} {r['n']} slots  {(time.time() - r['since']) / 60:5.1f} min  {r['name']} (process {p})"
                  + ("" if p in up else "  - its worktree has its share"))
    queue(tell)


def take_port():
    for p in range(PORTS, PORTS + 4000, 20):
        f = lock(f"{LAB}/port{p}.lock", False)
        if not f:
            continue
        try:
            for q in (p, p + 1):
                s = socket.socket(socket.AF_INET, socket.SOCK_DGRAM)
                s.bind(("0.0.0.0", q))
                s.close()
            return p, f
        except OSError:
            f.close()
    sys.exit("[lab] no free port")


class Line(threading.Thread):
    """A bad line between one player and the host: late, uneven, lossy."""

    def __init__(self, listen, to, lag, jitter, loss):
        super().__init__(daemon=True)
        self.a = socket.socket(socket.AF_INET, socket.SOCK_DGRAM)
        self.a.bind(("127.0.0.1", listen))
        self.b = socket.socket(socket.AF_INET, socket.SOCK_DGRAM)
        self.b.bind(("127.0.0.1", 0))
        self.to, self.lag, self.jitter, self.loss = ("127.0.0.1", to), lag / 2000, jitter / 2000, loss / 100
        self.client, self.seen, self.lost, self.bytes = None, 0, 0, [0, 0]

    def run(self):
        out, n = [], 0
        while True:
            now = time.monotonic()
            while out and out[0][0] <= now:
                _, _, s, data, where = heapq.heappop(out)
                try:
                    s.sendto(data, where)
                except OSError:
                    pass
            wait = max(0.0, out[0][0] - now) if out else 0.05
            for s in select.select([self.a, self.b], [], [], min(wait, 0.05))[0]:
                try:
                    data, where = s.recvfrom(65535)
                except OSError:
                    continue
                self.seen += 1
                if s is self.a:
                    self.client = where
                    self.bytes[0] += len(data)
                    go = (self.b, self.to)
                else:
                    self.bytes[1] += len(data)
                    go = (self.a, self.client)
                if go[1] is None or random.random() < self.loss:
                    self.lost += 1
                    continue
                n += 1
                late = max(0.0, self.lag + random.uniform(-self.jitter, self.jitter))
                heapq.heappush(out, (time.monotonic() + late, n, go[0], data, go[1]))


def problems(path):
    """The errors and warnings of a log: [(how often, text with where from)]."""
    found, order = collections.Counter(), []
    try:
        lines = open(path, errors="replace").read().splitlines()
    except OSError:
        return []
    for i, l in enumerate(lines):
        if not re.match(r"\s*(SCRIPT ERROR|USER ERROR|ERROR|USER WARNING|WARNING|Parse Error|handle_crash)", l) \
                or any(h in l for h in HARMLESS):
            continue
        at = []
        for m in lines[i + 1:i + 9]:
            if re.match(r"\s*(SCRIPT ERROR|USER |ERROR|WARNING)", m):
                break
            if re.match(r"\s*(at:|\[\d+\])", m):
                at.append(m.strip())
        text = l.strip()[:220] + "".join("\n        " + x[:170] for x in at[:5])
        if text not in found:
            order.append(text)
        found[text] += 1
    return [(found[t], t) for t in order]


def main():
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("--players", type=int, default=2)
    ap.add_argument("--time", type=float, default=30, help="stop after so many seconds (real)")
    ap.add_argument("--name", default="run")
    ap.add_argument("--out", help="folder for the logs (else one of the lab's)")
    ap.add_argument("--script", help="a node's script, in every player")
    ap.add_argument("--seed", type=int)
    ap.add_argument("--scene", default="res://scenes/lobby.tscn")
    ap.add_argument("--project", default=os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
    ap.add_argument("--no-lobby", action="store_true")
    ap.add_argument("--fps", type=int, default=60)
    ap.add_argument("--windowed", nargs="?", const="960x540", help="real windows [WxH] (else headless)")
    ap.add_argument("--window-of", help="only these players have one, e.g. 0,1")
    ap.add_argument("--intel", default="", help="players run as on an Intel Mac, e.g. 1,2")
    ap.add_argument("--lag", type=float, default=0, help="ms there and back, on each player's line to the host")
    ap.add_argument("--jitter", type=float, default=0)
    ap.add_argument("--loss", type=float, default=0, help="percent")
    ap.add_argument("--alone", action="store_true", help="take all slots (measuring speed)")
    ap.add_argument("--slots", type=int, help="count as so many slots (else one per player); two for one that keeps several cores busy")
    ap.add_argument("--first", action="store_true", help="before the other waiting runs of this worktree")
    ap.add_argument("--queue", action="store_true", help="show who runs and who waits, then end")
    ap.add_argument("--tail", type=int, default=0, help="print the last so many lines of each log")
    ap.add_argument("--grep", help="print the log lines with this in them")
    for i in range(4):
        ap.add_argument(f"--p{i}", default="", help=argparse.SUPPRESS)
    argv, rest = sys.argv[1:], []
    if "--" in argv:
        k = argv.index("--")
        argv, rest = argv[:k], argv[k + 1:]
    # (--p1 "--foo": argparse takes that for an option of its own.)
    argv = [x for i, a in enumerate(argv) for x in
            ([f"{a}={argv[i + 1]}"] if re.fullmatch(r"--p\d", a) else [] if i and re.fullmatch(r"--p\d", argv[i - 1]) else [a])]
    o = ap.parse_args(argv)

    os.makedirs(f"{LAB}/runs", exist_ok=True)
    if o.queue:
        return show_queue()
    slots = take_slots(SLOTS if o.alone else o.slots or o.players, o.name, o.first)
    port, port_lock = take_port()
    run = f"{o.name}-{time.strftime('%H%M%S')}-{port}"
    out = o.out or f"{LAB}/runs/{run}"
    os.makedirs(out, exist_ok=True)
    data = f"{LAB}/data/{run}"
    script = o.script
    if script and os.path.exists(script):
        script = os.path.abspath(script)
    bad = o.lag or o.jitter or o.loss
    lines, procs = [], []

    def stop(*_):
        for p in procs:
            if p.poll() is None:
                p.terminate()
        for p in procs:
            try:
                p.wait(4)
            except subprocess.TimeoutExpired:
                p.kill()
        if _:
            sys.exit(1)

    signal.signal(signal.SIGTERM, stop)
    signal.signal(signal.SIGINT, stop)
    intel = [int(x) for x in o.intel.split(",") if x]
    shown = [int(x) for x in o.window_of.split(",")] if o.window_of else list(range(o.players))
    started = time.time()
    for i in range(o.players):
        window = o.windowed and i in shown
        cmd = (["arch", "-x86_64"] if i in intel else []) + [GODOT, "--audio-driver", "Dummy", "--path", o.project,
               "--max-fps", str(o.fps)]
        cmd += ["--windowed", "--resolution", o.windowed] if window else ["--headless"]
        cmd += [o.scene, "--"]
        to = port
        if bad and i > 0:
            to = port + 2 + i
            lines.append(Line(to, port, o.lag, o.jitter, o.loss))
            lines[-1].start()
        cmd += [f"--port={to}", f"--name={NAMES[i]}"]
        if not o.no_lobby and o.scene.endswith("lobby.tscn"):
            cmd += [f"--host={o.players}"] if i == 0 else ["--join"]
        if o.seed is not None:
            cmd += [f"--seed={o.seed}"]
        if script:
            cmd += [f"--net-script={script}"]
        cmd += rest + shlex.split(getattr(o, f"p{i}"))
        # (Windows keep theirs: the shaders are made only once.)
        where = f"{LAB}/windows/p{i}" if window else f"{data}/p{i}"
        os.makedirs(where, exist_ok=True)
        procs.append(subprocess.Popen(cmd, stdout=open(f"{out}/p{i}.log", "w"), stderr=subprocess.STDOUT,
                                      env={**os.environ, "HOME": where, "XDG_DATA_HOME": where}))
        if i == 0 and o.players > 1:
            time.sleep(1.5)
    until, most = time.time() + o.time, [0] * o.players
    while time.time() < until and any(p.poll() is None for p in procs):
        time.sleep(0.5)
        if int(time.time() * 2) % 20 == 0:
            for i, p in enumerate(procs):
                r = subprocess.run(["ps", "-o", "rss=", "-p", str(p.pid)], capture_output=True, text=True).stdout.strip()
                most[i] = max(most[i], int(r or 0) // 1024)
    ended = [p.poll() for p in procs]
    stop()
    shutil.rmtree(data, ignore_errors=True)
    print(f"[lab] {run}: {time.time() - started:.0f} s, logs in {out}")
    for i in range(o.players):
        e = ended[i]
        how = "stopped by the lab" if e is None else "ended by itself" if e == 0 else f"CRASHED or failed ({e})"
        ps = problems(f"{out}/p{i}.log")
        print(f"[lab] p{i} {NAMES[i]}: {how}, up to {most[i]} MB, {sum(n for n, _ in ps)} errors/warnings"
              + (f", line lost {lines[i - 1].lost} of {lines[i - 1].seen}" if bad and i else ""))
        for n, t in ps[:12]:
            print(f"    {n}x {t}")
        if len(ps) > 12:
            print(f"    ... and {len(ps) - 12} more kinds")
    for i in range(o.players):
        text = open(f"{out}/p{i}.log", errors="replace").read().splitlines()
        if o.grep:
            hits = [l for l in text if re.search(o.grep, l)]
            print(f"== p{i}")
            print("\n".join(h[:400] for h in hits[:200]))
        if o.tail:
            print(f"== p{i}")
            print("\n".join(l[:400] for l in text[-o.tail:]))


if __name__ == "__main__":
    main()
