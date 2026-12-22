"""Draws sprites/characters/miregrub_spritesheet.png (placeholder art; redraw it freely).

Cells of 13x13, 8 across. Three sizes (young, long, full grown) of three rows each:
  row 0  head, jaws shut   - 8 directions: right, away-right, away, away-left, left, near-left, near, near-right
  row 1  head, jaws open   - the same
  row 2  body: 4 variants (columns 0-3), tail: 2 (columns 4-5)
Pixels of exactly GLOW light up at night (shaders/miregrub.gdshader).
"""
import math, os
from PIL import Image
C = 13
GLOW = (200, 240, 106, 255)
BODY = ["2e2a26", "5a5240", "8f8560", "bfb486"]
HEAD = ["2b1718", "57291f", "8a4526", "bd7a3a"]
JAW = "1f1418"
h = lambda s: tuple(int(s[i:i + 2], 16) for i in (0, 2, 4)) + (255,)
img = Image.new("RGBA", (C * 8, C * 9))

def put(ox, oy, x, y, c):
    if 0 <= x < C and 0 <= y < C:
        img.putpixel((ox + x, oy + y), c)

def ball(ox, oy, r, ramp, squash=0.9):
    m = (C - 1) / 2.0
    for y in range(C):
        for x in range(C):
            dx, dy = (x - m) / r, (y - m) / (r * squash)
            d = math.hypot(dx, dy)
            if d > 1.0:
                continue
            lit = -0.45 * dx - 0.8 * dy + 0.25 * (1 - d)
            k = 0 if (d > 0.78 and dy > 0.1) else 3 if lit > 0.52 else 2 if lit > -0.12 else 1
            put(ox, oy, x, y, h(ramp[k]))

for size, r in enumerate((2.3, 2.8, 3.4)):
    for jaw in (0, 1):
        for d in range(8):
            ox, oy = d * C, (size * 3 + jaw) * C
            a = d * math.tau / 8
            v = (math.cos(a), -math.sin(a) * 0.8)
            n = (-v[1], v[0])
            m = (C - 1) / 2.0
            def jaws():
                w = (1.0 + size * 0.35) if not jaw else (1.9 + size * 0.5)
                for s in (-1, 1):
                    for i in range(6 + size):
                        t = -0.6 + i * 0.4
                        bend = w * (1.0 if t < 0.9 else (0.5 if not jaw else 0.85))
                        put(ox, oy, round(m + v[0] * (r + t) + n[0] * s * bend), round(m + v[1] * (r + t) + n[1] * s * bend), h(JAW))
            if v[1] < -0.1: jaws()
            ball(ox, oy, r, HEAD)
            if v[1] >= -0.1:
                jaws()
                if jaw: put(ox, oy, round(m + v[0] * r * 0.7), round(m + v[1] * r * 0.7), h("7a2a30"))
    for d in range(6):
        ox, oy = d * C, (size * 3 + 2) * C
        ball(ox, oy, r if d < 4 else r * 0.72, BODY)
        m = (C - 1) // 2
        if d < 4:
            # its dark back plate, a wart here and there, the spot that glows
            top = m - int(r * 0.45)
            if d in (1, 3): put(ox, oy, m + (1 if d == 1 else -1), top + 1, h(BODY[1]))
            put(ox, oy, m, top, GLOW if d in (0, 2) else h(BODY[1]))
out = os.path.join(os.path.dirname(__file__), "..", "sprites", "characters", "miregrub_spritesheet.png")
img.save(out)
if os.environ.get("PREVIEW"):
    bg = Image.new("RGBA", img.size, (70, 78, 50, 255)); bg.alpha_composite(img)
    bg.resize((C * 8 * 8, C * 9 * 8), 0).save(os.environ["PREVIEW"])
