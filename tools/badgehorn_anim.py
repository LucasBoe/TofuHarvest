"""Draws the Badgehorns' sheets from the user's hand-drawn reference,
sprites/characters/badgehorn_new.png (the grown one, facing right):
    badgehorn_small.png  the grown ones, 28 x 24 a frame
    badgehorn_young.png  their young, 18 x 12 a frame (drawn here after the
                         reference: its colours, a big head, one nub of a horn)
Rows as badgehorn.gd's Row: SLEEP, STIR, RISE, WALK, RUN, WINDUP, GORE, DOWN;
6 columns. Each pose is the reference cut into parts (head, tail, body, four
legs) that are moved and turned whole: a turn moves every pixel as it is
(three shears), so no colour is mixed and the eye stays.
    python3 tools/badgehorn_anim.py --overwrite [preview.png]
The sheets may be drawn on by hand afterwards: this would undo that, so it
does nothing without --overwrite.
"""
import os
import sys
from collections import Counter

import numpy as np
from PIL import Image

HERE = os.path.dirname(os.path.abspath(__file__))
CHARS = os.path.join(HERE, "..", "sprites", "characters")
REF = os.path.join(CHARS, "badgehorn_new.png")

# The reference's colours by name (any other colour it gets is kept as it is).
NAMED = {"222031": "K", "38244a": "D", "4f305d": "a", "6c4a78": "L", "5b3d35": "8", "805c44": "1",
         "94423a": "r", "bc6568": "p", "c9a575": "b", "e1c6a4": "h", "f9f277": "e"}
RGB = {v: tuple(int(k[i:i + 2], 16) for i in (0, 2, 4)) for k, v in NAMED.items()}


def load(path):
    a = np.array(Image.open(path).convert("RGBA"))
    g = {}
    for y in range(a.shape[0]):
        for x in range(a.shape[1]):
            if a[y, x, 3] > 127:
                h = "%02x%02x%02x" % tuple(a[y, x, :3])
                if h not in NAMED:
                    c = chr(0x100 + len(RGB))
                    NAMED[h] = c
                    RGB[c] = tuple(a[y, x, :3])
                g[(x, y)] = NAMED[h]
    return g


def grid(rows):
    return {(x, y): c for y, r in enumerate(rows) for x, c in enumerate(r) if c != "."}


def shift(part, dx=0, dy=0):
    return {(x + dx, y + dy): c for (x, y), c in part.items()}


def turn(part, deg, pivot):
    """Turns a part by deg about pivot (positive: clockwise, the nose down)."""
    if not deg:
        return dict(part)
    t = np.deg2rad(deg)
    a, b = -np.tan(t / 2), np.sin(t)
    px, py = pivot
    sx = lambda p, k: {(x + int(np.floor(k * (y - py) + .5)), y): c for (x, y), c in p.items()}
    sy = lambda p, k: {(x, y + int(np.floor(k * (x - px) + .5))): c for (x, y), c in p.items()}
    p = sx(sy(sx(part, a), b), a)
    # (the shears leave a hole here and there: filled from round about)
    out = dict(p)
    xs, ys = [q[0] for q in p], [q[1] for q in p]
    for y in range(min(ys), max(ys) + 1):
        for x in range(min(xs), max(xs) + 1):
            if (x, y) in p:
                continue
            n = [p[q] for q in ((x - 1, y), (x + 1, y), (x, y - 1), (x, y + 1)) if q in p]
            d = [p[q] for q in ((x - 1, y - 1), (x + 1, y - 1), (x - 1, y + 1), (x + 1, y + 1)) if q in p]
            if len(n) >= 3 or (len(n) >= 2 and len(n) + len(d) >= 5):
                out[(x, y)] = Counter(n + d).most_common(1)[0][0]
    return out


class Model:
    """A badgehorn cut into parts. `foot`: the row its feet stand on; the leg
    rows are foot - 1 and foot."""

    def __init__(self, g, is_head, is_tail, legs, neck, tail_base, foot, neck_fill, jaw, mouth, belly, cell, at):
        self.head = {p: c for p, c in g.items() if is_head(*p)}
        self.tail = {p: c for p, c in g.items() if is_tail(*p) and p not in self.head}
        self.legs = {k: {p: c for p, c in g.items() if p[1] >= foot - 1 and f(p[0])} for k, f in legs.items()}
        taken = set(self.head) | set(self.tail) | set().union(*self.legs.values())
        self.body = {p: c for p, c in g.items() if p not in taken}
        for p, c in neck_fill.items():  # (behind the head: a head that moves leaves no hole)
            self.body.setdefault(p, c)
        self.neck, self.tail_base, self.foot = neck, tail_base, foot
        self.jaw, self.mouth, self.belly = jaw, mouth, belly
        self.W, self.H = cell
        self.at = at  # (where the part's pixel 0, 0 goes in the cell)

    def _leg(self, k, body_dy, dx, lift):
        top = [(x, c) for (x, y), c in self.legs[k].items() if y == self.foot - 1]
        bot = [(x, c) for (x, y), c in self.legs[k].items() if y == self.foot]
        o = {}
        for y in range(self.foot - 1 + body_dy, self.foot - lift):
            for x, c in top:
                o[(x + int(round(dx / 2)), y)] = c
        for x, c in bot:
            o[(x + dx, self.foot - lift)] = c
        return o

    def frame(self, body=(0, 0), swell=0, head=(0, 0, 0), shut=False, mouth=False, tail=(0, 0, 0), legs=None, lie=False):
        """body: moved (dx, dy); swell: its back up so many (a breath);
        head: (dx, dy, turn), its eye shut, its mouth open; tail: (dx, dy,
        turn); legs: name -> (dx, lift); lie: no legs (it lies on them)."""
        bx, by = body
        h = {p: ("K" if shut and c == "e" else c) for p, c in self.head.items()}
        if mouth:
            h = {((x, y + 1) if self.jaw(x, y) else (x, y)): c for (x, y), c in h.items()}
            h.update(self.mouth)
        h = shift(turn(h, head[2], self.neck), bx + head[0], by + head[1])
        t = shift(turn(self.tail, tail[2], self.tail_base), bx + tail[0], by + tail[1])
        b = {}
        for (x, y), c in self.body.items():
            if y <= self.belly:
                b[(x, y - swell)] = c
            if y >= self.belly:
                b[(x, y)] = c
            if y == self.belly:
                for k in range(1, swell + 1):
                    b.setdefault((x, y - k), c)
        b = shift(b, bx, by)
        legs = legs or {}
        L = {} if lie else {k: shift(self._leg(k, by, *legs.get(k, (0, 0))), bx, 0) for k in self.legs}
        g = {}
        for part in [L.get("RF", {}), L.get("FF", {}), t, b, L.get("RN", {}), L.get("FN", {}), h]:
            g.update(part)
        im = Image.new("RGBA", (self.W, self.H), (0, 0, 0, 0))
        for (x, y), c in g.items():
            X, Y = x + self.at[0], y + self.at[1]
            if y <= self.foot and 0 <= X < self.W and 0 <= Y < self.H:
                im.putpixel((X, Y), RGB[c] + (255,))
        return im


def grown():
    g = load(REF)
    neck = {(x, y): ("K" if x == 10 and y < 17 else "a") for x in range(10, 14) for y in range(14, 21)}
    return Model(g,
                 is_head=lambda x, y: (x >= 10 and y <= 19) or (x == 9 and y <= 13),
                 is_tail=lambda x, y: x <= 6 and y <= 16,
                 legs={"RN": lambda x: x <= 5, "RF": lambda x: 6 <= x <= 9, "FN": lambda x: 10 <= x <= 13, "FF": lambda x: x >= 14},
                 neck=(11, 18), tail_base=(5, 17), foot=22, neck_fill=neck,
                 jaw=lambda x, y: y >= 18 and x >= 14, mouth={(14, 18): "K", (15, 18): "r", (16, 18): "r", (17, 18): "h"},
                 belly=18, cell=(28, 24), at=(2, 0))


YOUNG = ["..........bh.",
         "......K18bh..",
         ".8...Kar81b..",
         "aa8..Karep8..",
         ".a88Kaarr1881",
         ".KLL8La1111rp",
         ".KaDDaKKaaa..",
         "..81K.81KK...",
         "..81K.81K1..."]


def young():
    neck = {(x, y): "a" for x in (5, 6) for y in range(3, 7)}
    return Model(grid(YOUNG),
                 is_head=lambda x, y: (x >= 5 and y <= 4) or (x >= 6 and y == 5),
                 is_tail=lambda x, y: x <= 2 and y <= 4,
                 legs={"RN": lambda x: x <= 3, "RF": lambda x: 4 <= x <= 5, "FN": lambda x: 6 <= x <= 7, "FF": lambda x: x >= 8},
                 neck=(6, 5), tail_base=(2, 5), foot=8, neck_fill=neck,
                 jaw=lambda x, y: y >= 6 and x >= 8, mouth={(8, 6): "K", (9, 6): "r", (10, 6): "h"},
                 belly=6, cell=(18, 12), at=(2, 2))


def grown_rows(m):
    f = m.frame
    lie = dict(body=(0, 2), lie=True)

    def walk(i):
        a, b = [(1, 0), (0, 1), (-1, 0), (0, 0)][i], [(-1, 0), (0, 0), (1, 0), (0, 1)][i]
        return f(head=(0, [0, 1, 0, 1][i], 0), tail=(0, 0, [4, 0, -4, 0][i]), legs={"RN": a, "FF": a, "RF": b, "FN": b})

    def run(i):
        legs = [{"FN": (2, 0), "FF": (2, 1), "RN": (-2, 0), "RF": (-2, 1)}, {"FN": (0, 1), "FF": (-1, 1), "RN": (1, 1), "RF": (2, 0)},
                {"FN": (-2, 0), "FF": (-1, 0), "RN": (2, 0), "RF": (1, 0)}, {"FN": (1, 1), "FF": (0, 0), "RN": (-1, 1), "RF": (0, 1)}][i]
        return f(body=(0, [0, 0, 1, 0][i]), head=(0, [1, 0, 1, 0][i], 18), tail=(0, 0, [-8, -14, -8, -2][i]), legs=legs)

    low = (0, 1, 24)  # (the horn lowered)
    return [
        [f(head=(0, 2, 4), shut=True, tail=(0, 2, -70), **lie), f(swell=1, head=(0, 2, 4), shut=True, tail=(0, 2, -70), **lie)],
        [f(head=(0, 2, 4), shut=True, tail=(0, 2, -68), **lie), f(head=(0, 2, 0), shut=True, tail=(0, 2, -60), **lie),
         f(head=(0, 1, 0), tail=(0, 1, -40), **lie), f(head=(0, 0, -8), tail=(0, 1, -25), **lie)],
        [f(head=(0, 0, -4), tail=(0, 1, -20), **lie), f(body=(0, 1), head=(0, 1, 0), tail=(0, 0, -10), legs={"FN": (1, 0), "RN": (-1, 0)}),
         f(head=(0, 0, -12), tail=(0, 0, 6)), f(head=(0, 0, -12), mouth=True, tail=(0, 0, 10))],
        [walk(i) for i in range(4)],
        [run(i) for i in range(4)],
        [f(head=low, tail=(0, 0, -6), legs={"FN": (-1, 1)}), f(body=(-1, 0), head=low, tail=(0, 0, -10), legs={"FN": (-2, 0)}),
         f(head=low, tail=(0, 0, -6), legs={"FN": (1, 1)})],
        [f(head=low, tail=(0, 0, -6)), f(body=(1, 0), head=(1, 1, 28), tail=(0, 0, -14), legs={"RN": (-2, 0), "RF": (-2, 0), "FN": (1, 0)}),
         f(body=(1, 0), head=(0, 0, -14), mouth=True, tail=(0, 0, 8), legs={"RN": (-1, 0), "RF": (-1, 0)})],
        [f(body=(-1, 1), head=(0, 0, -16), shut=True, mouth=True, tail=(0, 0, 14), legs={"FN": (1, 0), "FF": (1, 0), "RN": (-1, 0), "RF": (-1, 0)}),
         f(head=(1, 1, 22), shut=True, mouth=True, tail=(0, 2, -75), **lie)],
    ]


def young_rows(m):
    f = m.frame
    lie = dict(body=(0, 2), lie=True)

    def walk(i):
        a, b = [(1, 0), (0, 1), (-1, 0), (0, 0)][i], [(-1, 0), (0, 0), (1, 0), (0, 1)][i]
        return f(head=(0, [0, 1, 0, 1][i], 0), tail=(0, 0, [6, 0, -6, 0][i]), legs={"RN": a, "FF": a, "RF": b, "FN": b})

    def run(i):
        legs = [{"FN": (1, 0), "FF": (1, 1), "RN": (-1, 0), "RF": (-1, 1)}, {"FN": (0, 1), "FF": (0, 1), "RN": (0, 1), "RF": (1, 0)},
                {"FN": (-1, 0), "FF": (-1, 0), "RN": (1, 0), "RF": (1, 0)}, {"FN": (0, 1), "FF": (0, 0), "RN": (0, 1), "RF": (0, 0)}][i]
        return f(body=(0, [0, 0, 1, 0][i]), head=(0, [1, 0, 1, 0][i], 12), tail=(0, 0, [-10, -20, -10, 0][i]), legs=legs)

    runs = [run(i) for i in range(4)]
    return [
        [f(head=(0, 1, 4), shut=True, tail=(0, 2, -70), **lie), f(swell=1, head=(0, 1, 4), shut=True, tail=(0, 2, -70), **lie)],
        [f(head=(0, 1, 4), shut=True, tail=(0, 2, -68), **lie), f(head=(0, 1, 0), shut=True, tail=(0, 2, -60), **lie),
         f(head=(0, 0, 0), tail=(0, 1, -40), **lie), f(head=(0, 0, -8), tail=(0, 1, -25), **lie)],
        [f(head=(0, 0, -4), tail=(0, 1, -20), **lie), f(body=(0, 1), tail=(0, 0, -10)),
         f(head=(0, 0, -12), tail=(0, 0, 8)), f(head=(0, 0, -12), mouth=True, tail=(0, 0, 12))],
        [walk(i) for i in range(4)],
        runs,
        runs[:3],  # (the young never charge nor gore: these rows are not shown)
        runs[:3],
        [f(body=(-1, 1), head=(0, 0, -16), shut=True, mouth=True, tail=(0, 0, 14)),
         f(head=(1, 0, 20), shut=True, mouth=True, tail=(0, 2, -75), **lie)],
    ]


def sheet(m, rows):
    s = Image.new("RGBA", (m.W * 6, m.H * len(rows)), (0, 0, 0, 0))
    for j, r in enumerate(rows):
        for i, im in enumerate(r):
            s.paste(im, (i * m.W, j * m.H))
    return s


if __name__ == "__main__":
    if "--overwrite" not in sys.argv:
        sys.exit("The sheets may be drawn on by hand. --overwrite replaces them all the same.")
    sys.argv.remove("--overwrite")
    out = []
    for name, m, rows in (("badgehorn_small", grown(), grown_rows), ("badgehorn_young", young(), young_rows)):
        s = sheet(m, rows(m))
        s.save(os.path.join(CHARS, name + ".png"))
        out.append(s)
        print(name, s.size)
    if len(sys.argv) > 1:
        bg = Image.new("RGB", (sum(s.width for s in out) + 10, max(s.height for s in out)), (98, 106, 72))
        x = 0
        for s in out:
            bg.paste(s, (x, 0), s)
            x += s.width + 10
        bg.resize((bg.width * 4, bg.height * 4), 0).save(sys.argv[1])
