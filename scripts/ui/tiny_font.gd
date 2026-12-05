class_name TinyFont
extends RefCounted
## A tiny pixel font, 5 pixels tall (3 wide, M N W wider), uppercase and
## digits: small enough to write in the world's own pixels, one letter pixel
## per world pixel (SpeechBubble.pixel_text). Lowercase is written in capitals;
## letters it has no glyph for leave a gap.

const HEIGHT := 5
## Pixels between letters.
const SPACING := 1

const GLYPHS := {
	"A": [".#.", "#.#", "###", "#.#", "#.#"],
	"B": ["##.", "#.#", "##.", "#.#", "##."],
	"C": [".##", "#..", "#..", "#..", ".##"],
	"D": ["##.", "#.#", "#.#", "#.#", "##."],
	"E": ["###", "#..", "##.", "#..", "###"],
	"F": ["###", "#..", "##.", "#..", "#.."],
	"G": [".##", "#..", "#.#", "#.#", ".##"],
	"H": ["#.#", "#.#", "###", "#.#", "#.#"],
	"I": ["###", ".#.", ".#.", ".#.", "###"],
	"J": ["..#", "..#", "..#", "#.#", ".#."],
	"K": ["#.#", "#.#", "##.", "#.#", "#.#"],
	"L": ["#..", "#..", "#..", "#..", "###"],
	"M": ["#...#", "##.##", "#.#.#", "#...#", "#...#"],
	"N": ["#..#", "##.#", "#.##", "#..#", "#..#"],
	"O": [".#.", "#.#", "#.#", "#.#", ".#."],
	"P": ["##.", "#.#", "##.", "#..", "#.."],
	"Q": [".#.", "#.#", "#.#", "##.", ".##"],
	"R": ["##.", "#.#", "##.", "#.#", "#.#"],
	"S": [".##", "#..", ".#.", "..#", "##."],
	"T": ["###", ".#.", ".#.", ".#.", ".#."],
	"U": ["#.#", "#.#", "#.#", "#.#", "###"],
	"V": ["#.#", "#.#", "#.#", "#.#", ".#."],
	"W": ["#...#", "#...#", "#.#.#", "##.##", "#...#"],
	"X": ["#.#", "#.#", ".#.", "#.#", "#.#"],
	"Y": ["#.#", "#.#", ".#.", ".#.", ".#."],
	"Z": ["###", "..#", ".#.", "#..", "###"],
	"0": ["###", "#.#", "#.#", "#.#", "###"],
	"1": [".#.", "##.", ".#.", ".#.", "###"],
	"2": ["##.", "..#", ".#.", "#..", "###"],
	"3": ["##.", "..#", ".#.", "..#", "##."],
	"4": ["#.#", "#.#", "###", "..#", "..#"],
	"5": ["###", "#..", "##.", "..#", "##."],
	"6": [".##", "#..", "###", "#.#", "###"],
	"7": ["###", "..#", ".#.", ".#.", ".#."],
	"8": ["###", "#.#", "###", "#.#", "###"],
	"9": ["###", "#.#", "###", "..#", "##."],
	" ": ["..", "..", "..", "..", ".."],
	".": [".", ".", ".", ".", "#"],
	",": [".", ".", ".", "#", "#"],
	":": [".", "#", ".", "#", "."],
	"!": ["#", "#", "#", ".", "#"],
	"'": ["#", "#", ".", ".", "."],
	"?": ["##.", "..#", ".#.", "...", ".#."],
	"-": ["...", "...", "###", "...", "..."],
	"+": ["...", ".#.", "###", ".#.", "..."],
	"/": ["..#", "..#", ".#.", "#..", "#.."],
}


static func _glyph(c: String) -> Array:
	return GLYPHS.get(c.to_upper(), GLYPHS[" "])


## Pixels from this letter's left to the next one's.
static func advance(c: String) -> int:
	return (_glyph(c)[0] as String).length() + SPACING


## Width of s in pixels (no spacing after the last letter).
static func width(s: String) -> int:
	var w := 0
	for c in s:
		w += advance(c)
	return maxi(w - SPACING, 0)


## Draws letter c on `item` with its top left at `at` (item pixels), each
## letter pixel `unit` item pixels; returns the advance in item pixels.
static func draw_char(item: CanvasItem, at: Vector2, c: String, unit: float, col: Color) -> float:
	var g := _glyph(c)
	for y in g.size():
		var row: String = g[y]
		var x := 0
		while x < row.length():
			if row[x] != "#":
				x += 1
				continue
			var run := 1 # a run of lit pixels in one rect
			while x + run < row.length() and row[x + run] == "#":
				run += 1
			item.draw_rect(Rect2(at + Vector2(x, y) * unit, Vector2(run, 1) * unit), col)
			x += run
	return ((g[0] as String).length() + SPACING) * unit
