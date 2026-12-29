"""Draws sprites/characters/player_idle.png: the lord's idles on horseback, put
together from the pieces of player.png (its colours only, nothing darkened).

Cells of 40x24: player.png's frame with 8 pixels more on either side, a row
per idle (ROWS). Run it from the project's root; `--preview DIR` also writes
an enlarged still and a looping GIF of every row.
"""
import sys
from PIL import Image

PAD, W, H = 8, 40, 24
COL = {"A": "ffb500", "B": "772e00", "C": "de946a", "D": "f1b47b", "E": "a75502",
       "F": "f9f2e7", "G": "c3a9a9", "H": "842178", "I": "b8296d", "J": "9f879a"}


def part(x, y, *rows):
    return {(x + i, y + j): c for j, r in enumerate(rows) for i, c in enumerate(r) if c != "."}


# --- the horse, standing ---------------------------------------------------
BARREL = part(8, 16,
    "EEEEEEG.",
    "BABEEEGF",
    "BBBBABFF",
    "DFGBBBFF")
TAIL = {
    "down": part(6, 17, ".D", ".D", ".D", ".D", ".D"),
    "out": part(5, 17, "..D", ".DD", ".D.", "D.."),
    "high": part(4, 16, "..DD", "DD.."),
    "under": part(6, 17, ".D", ".D", ".D", "..D", "..D"),
}
HIND = {
    "stand": part(8, 20, "GF", "GF", "GF", ".F"),
    "cocked": part(7, 20, ".GF", "GGF", ".GF", "..F"),  # the far one on its toe
}
FORE = {
    "stand": part(14, 20, "GF", "GF", "GF", ".F"),
}
HEAD = {
    "up": part(13, 11, ".F.F...", ".GFF...", "GGFFF..", ".JGFFFG", ".JGFFGG", "GGF...."),
    "ear": part(13, 11, "...F...", ".GFF...", "GFFFF..", ".JGFFFG", ".JGFFGG", "GGF...."),
    "half": part(13, 14, "...F.F..", "GGGFFF..", "GGFFFFF.", ".FFGFFFG", "..F..FGG"),
    "low": part(13, 15, "GG......", "GGFF.F..", ".FFFFFF.", "...GFFF.", "....GFFF", ".....GFF", "......GG"),
    "graze": part(13, 16, "GG......", ".GFF....", ".FFFF.F.", "...GFFF.", "....GFF.", "....GFFF", ".....GFF", "......GG"),
    "graze2": part(13, 16, "GG......", ".GFF....", ".FFFFF.F", "....GFFF", ".....GFF", ".....GFF", "......GF", ".......G"),
    "chew": part(13, 16, "GG......", ".GFF....", ".FFFF.F.", "...GFFF.", "....GFF.", "....GFFF", "....GFFG", ".....G.."),
}
# --- the rider ----------------------------------------------------------------
RIDER = {
    "up": part(9, 9, "..AAA.", ".BBCD.", ".BCDE.", "..CD..", ".HIIH.", "H.IIH.", "..IHH.", "..HH.H"),
    "breath": part(9, 9, "..AAA.", ".BBCD.", ".BCDE.", ".HCDH.", ".HIIH.", "H.IIH.", "..IHH.", "..HH.H"),
    "back": part(9, 9, ".AAA..", ".DCBB.", ".EDCB.", "..DC..", ".HIIH.", "H.IIH.", "..IHH.", "..HH.H"),
    "nod": part(9, 9, "......", "..AAA.", "..BBCD", "..BCDE", ".HICD.", ".HIIH.", "..IHH.", "..HH.H"),
    "slump": part(9, 9, "......", "......", "...AAA", "..BBCD", ".HIBCD", ".HIIH.", ".HIIHH", "..HH.."),
    "slump2": part(9, 9, "......", "......", "......", "...AAA", ".HIBCD", ".HIBCD", ".HIIHH", "..HH.."),
}
# His torch, stuck in the ground before them (PlayerRider lights it).
TORCH = part(28, 20, "B", "B", "B", "B")
# --- lying horse, sitting lord ------------------------------------------------
LYING = part(6, 17,
    "...........G.....",
    "..EEEEEEFFGFF....",
    ".DBABEEEBFFFF....",
    "DFBBBBABBFFFF....",
    "DGFFBBBBFFFF.....",
    "DGFFGGFFFFFGGFF..",
    ".DGFFFGG.GGGFFFG.")
LY_HEAD = {
    "up": part(16, 12, ".F.F...", ".GFF...", ".GFFF..", ".GGFFFG", ".GGFFGG", ".GF....", ".GF...."),
    "low": part(16, 16, ".GF.F..", ".GFFFF.", ".GFGFFF.", ".FF.GFFF", ".....GGG"),
    "low2": part(16, 17, ".GF.F..", ".GFFFF..", ".FFGFFF.", ".FF.GFFF", ".....GGG"),
}
SIT = {
    "awake": part(-1, 14, "..AAA...", ".BBCD...", ".BCDE...", "..CD....", ".HIIH...", ".HIIDHI.", ".HIIHIHI", ".HHHI..B", "..HH...BB"),
    "doze": part(-1, 14, "........", "..AAA...", "..BBCD..", "..BCDE..", ".HICD...", ".HIIDHI.", ".HIIHIHI", ".HHHI..B", "..HH...BB"),
}


def horse(head, tail="down", hind="stand", fore="stand"):
    return {**TAIL[tail], **BARREL, **HIND[hind], **FORE[fore], **HEAD[head]}


def ridden(rider="up", head="up", tail="down", hind="stand", fore="stand"):
    return {**horse(head, tail, hind, fore), **RIDER[rider]}


def at(p, dx, dy=0):
    return {(x + dx, y + dy): c for (x, y), c in p.items()}


def lain(sit, head="low"):
    """The horse lies, he leans against its side."""
    return {**LYING, **LY_HEAD[head], **at(SIT[sit], 7, 1), **TORCH}


# name: its frames
ROWS = {
    "shift": [ridden("breath"), ridden("breath", hind="cocked"), ridden("up", "ear", hind="cocked")],
    "tail": [ridden(tail="out"), ridden(tail="high"), ridden(tail="under")],
    "look": [ridden("back"), ridden("back", "ear")],
    "graze": [ridden(head="half"), ridden(head="graze"), ridden("breath", "chew"), ridden(head="graze2"),
              ridden(head="graze", tail="out"), ridden(head="chew", tail="high")],
    "saddle": [ridden("nod", "half", "under", "cocked"), ridden("slump", "low", "under", "cocked"),
               ridden("slump2", "low", "under", "cocked")],
    "lain": [lain("awake", "up"), lain("doze"), lain("doze", "low2")],
}


def cell(p, outline=False):
    im = Image.new("RGBA", (W, H + (1 if outline else 0)))
    for (x, y), c in p.items():
        if not (0 <= x + PAD < W and 0 <= y < H):
            raise SystemExit("pixel outside the cell: %s" % ((x, y),))
        h = COL[c]
        im.putpixel((x + PAD, y), tuple(int(h[i:i + 2], 16) for i in (0, 2, 4)) + (255,))
    if outline:  # (as Villagers.outlined does in the game)
        src = im.copy()
        for y in range(im.height):
            for x in range(W):
                if src.getpixel((x, y))[3] == 0 and any(
                        0 <= x + a < W and 0 <= y + b < im.height and src.getpixel((x + a, y + b))[3]
                        for a, b in ((1, 0), (-1, 0), (0, 1), (0, -1))):
                    im.putpixel((x, y), (18, 13, 10, 255))
    return im


def preview(folder, s=8):
    for name, frames in ROWS.items():
        strip = Image.new("RGBA", (len(frames) * W, H + 3), (94, 112, 72, 255))
        for i, f in enumerate(frames):
            strip.alpha_composite(cell(f, True), (i * W, 1))
        strip.resize((strip.width * s, strip.height * s), 0).save(f"{folder}/{name}.png")


if __name__ == "__main__":
    if "--preview" in sys.argv:
        preview(sys.argv[sys.argv.index("--preview") + 1])
    else:
        sheet = Image.new("RGBA", (W * max(len(f) for f in ROWS.values()), H * len(ROWS)))
        for r, frames in enumerate(ROWS.values()):
            for i, f in enumerate(frames):
                sheet.paste(cell(f), (i * W, r * H))
        sheet.save("sprites/characters/player_idle.png")
