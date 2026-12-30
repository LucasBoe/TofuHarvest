class_name HudGlyphs
## Little pixel pieces for a level's HUD, built in code at the UI's native
## 1x and cached: the mouse with one button lit, a key cap (a Control that
## writes its letters on itself), the objective's diamond, a soft dark
## backdrop for a line of text. No panels: they sit straight on the scene.
## Colours from UIPalette.

const MOUSE_LEFT := 0
const MOUSE_RIGHT := 1
const MOUSE_MIDDLE := 2
## A key cap's height (the font's line, 13 px) and its lip below.
const KEY_HEIGHT := 13

static var _cache := {}


## The mouse, 11 x 15: a light body, the left / right button or the wheel
## (middle) lit gold and pressed (darker below).
static func mouse(button: int) -> ImageTexture:
	var id := "mouse%d" % button
	if _cache.has(id):
		return _cache[id]
	# I ink, a/A left button (A its pressed lower row), b/B right, w wheel,
	# c body, d its shade.
	var rows := [
		"..IIIIIII..",
		".IaaaIbbbI.",
		"IaaaaIbbbbI",
		"IaaaaIbbbbI",
		"IaaaaIbbbbI",
		"IAAAAIBBBBI",
		"IIIIIIIIIII",
		"IcccccccccI",
		"IcccccccccI",
		"IcccccccccI",
		"IcccccccccI",
		"IcccccccccI",
		"IdddddddddI",
		".IdddddddI.",
		"..IIIIIII..",
	]
	if button == MOUSE_MIDDLE:
		rows[2] = "IaaaawbbbbI"
		rows[3] = "IaaaawbbbbI"
		rows[4] = "IaaaaWbbbbI"
	var lit := UIPalette.GOLD
	var lit_low := UIPalette.GOLD.darkened(0.35)
	var cols := {
		"I": UIPalette.INK, "c": UIPalette.FRAME_LIGHT, "d": UIPalette.FRAME,
		"a": lit if button == MOUSE_LEFT else UIPalette.FRAME_LIGHT,
		"A": lit_low if button == MOUSE_LEFT else UIPalette.FRAME_LIGHT,
		"b": lit if button == MOUSE_RIGHT else UIPalette.FRAME_LIGHT,
		"B": lit_low if button == MOUSE_RIGHT else UIPalette.FRAME_LIGHT,
		"w": lit, "W": lit_low,
	}
	var tex := _from_rows(rows, cols)
	_cache[id] = tex
	return tex


## A key cap as a Control (for rows of text): `text` on a light cap.
static func key(text: String) -> Control:
	var k := KeyCap.new()
	k.text = text
	return k


## A key cap's art, `w` wide: a light cap with rounded corners and a darker
## lip below, in a dark halo; (w + 2) x (KEY_HEIGHT + 3).
static func key_cap(w: int) -> ImageTexture:
	var id := "key%d" % w
	if _cache.has(id):
		return _cache[id]
	var h := KEY_HEIGHT
	var img := Image.create_empty(w + 2, h + 3, false, Image.FORMAT_RGBA8)
	for y in img.get_height():
		for x in img.get_width():
			if _in_rounded(x, y, img.get_width(), img.get_height(), 3):
				img.set_pixel(x, y, UIPalette.INK)
	for y in h + 1:
		for x in w:
			if _in_rounded(x, y, w, h + 1, 2):
				img.set_pixel(x + 1, y + 1, UIPalette.FRAME if y == h else UIPalette.FRAME_LIGHT)
	var tex := ImageTexture.create_from_image(img)
	_cache[id] = tex
	return tex


## The objective's mark: a gold diamond with a light glint, outlined, 9 x 9.
static func diamond() -> ImageTexture:
	if _cache.has("diamond"):
		return _cache["diamond"]
	var rows := [
		"....I....",
		"...IlI...",
		"..IlggI..",
		".IlgggdI.",
		"IggggggdI",
		".IgggddI.",
		"..IgddI..",
		"...IdI...",
		"....I....",
	]
	var tex := _from_rows(rows, {"I": UIPalette.INK, "l": UIPalette.FRAME_LIGHT,
		"g": UIPalette.GOLD, "d": UIPalette.GOLD.darkened(0.3)})
	_cache["diamond"] = tex
	return tex


## A building site put first (SiteLabels, Construction.put_first): a small
## gold arrow pointing up, outlined, 7 x 7.
static func ahead() -> ImageTexture:
	if _cache.has("ahead"):
		return _cache["ahead"]
	var rows := [
		"...I...",
		"..IlI..",
		".IlgdI.",
		"IlgggdI",
		"IIIgIII",
		"..IgI..",
		"..III..",
	]
	var tex := _from_rows(rows, {"I": UIPalette.INK, "l": UIPalette.FRAME_LIGHT,
		"g": UIPalette.GOLD, "d": UIPalette.GOLD.darkened(0.3)})
	_cache["ahead"] = tex
	return tex


## A goal's fold mark (StoryHud: a click on the goal folds its steps away):
## open, a small triangle pointing down (7 x 5); folded, pointing right
## (5 x 7). Frame colour, ink round it.
static func fold(open: bool) -> ImageTexture:
	var key := "fold_%s" % open
	if _cache.has(key):
		return _cache[key]
	var rows := ["IIIIIII", "IfffffI", ".IfffI.", "..IfI..", "...I..."] if open \
		else ["II...", "IfI..", "IffI.", "IfffI", "IffI.", "IfI..", "II..."]
	var tex := _from_rows(rows, {"I": UIPalette.INK, "f": UIPalette.FRAME})
	_cache[key] = tex
	return tex


## A small separator between parts of a line: a dot of frame colour, 5 x 5.
static func dot() -> ImageTexture:
	if _cache.has("dot"):
		return _cache["dot"]
	var tex := _from_rows(["..I..", ".IfI.", "IfffI", ".IfI.", "..I.."],
		{"I": UIPalette.INK, "f": UIPalette.FRAME})
	_cache["dot"] = tex
	return tex


## A dark backdrop for a line of text, as a nine-patch: solid in the middle
## (stretch it), fading out over `fade` px at both ends and a pixel at top
## and bottom; `h` tall. Use with patch margins left / right = fade.
static func backdrop(h: int, fade: int, strength := 0.72) -> ImageTexture:
	var id := "backdrop%d_%d_%.2f" % [h, fade, strength]
	if _cache.has(id):
		return _cache[id]
	var w := fade * 2 + 1
	var img := Image.create_empty(w, h, false, Image.FORMAT_RGBA8)
	for y in h:
		var vy := 0.55 if y == 0 or y == h - 1 else 1.0
		for x in w:
			var e := mini(x, w - 1 - x)
			var vx := clampf((e + 0.5) / float(fade), 0.0, 1.0)
			vx = vx * vx * (3.0 - 2.0 * vx)
			img.set_pixel(x, y, Color(UIPalette.INK, strength * vx * vy))
	var tex := ImageTexture.create_from_image(img)
	_cache[id] = tex
	return tex


## A rule under a line of text: a light pixel line over a dark one, fading
## out to the right over `fade` px; a nine-patch (left margin 1, right
## `fade`), 2 px tall.
static func rule(fade: int) -> ImageTexture:
	var id := "rule%d" % fade
	if _cache.has(id):
		return _cache[id]
	var w := fade + 2
	var img := Image.create_empty(w, 2, false, Image.FORMAT_RGBA8)
	for x in w:
		var a := 1.0 if x <= 1 else clampf(1.0 - float(x - 1) / fade, 0.0, 1.0)
		img.set_pixel(x, 0, Color(UIPalette.FRAME, a))
		img.set_pixel(x, 1, Color(UIPalette.INK, a * 0.8))
	var tex := ImageTexture.create_from_image(img)
	_cache[id] = tex
	return tex


## A padlock, 9 x 12: shut (the camera locked on someone: a gold body,
## its shackle down in it) or open (the shackle lifted out on one side, the
## body pale).
static func padlock(open: bool) -> ImageTexture:
	var id := "padlock%d" % int(open)
	if _cache.has(id):
		return _cache[id]
	# I ink, s shackle, b body, B its shade (the keyhole is ink).
	var rows := [
		"..IIIII..",
		".IsssssI.",
		".IsIIIsI.",
		".IsI.IsI.",
		".III.IsI.",
		".....IsI.",
		"IIIIIIIII",
		"IbbbbbbbI",
		"IbbbIbbbI",
		"IbbbIbbbI",
		"IBBBBBBBI",
		"IIIIIIIII",
	]
	if not open:
		rows = [".........", "........."] + rows.slice(0, 4) + rows.slice(6)
	var cols := {
		"I": UIPalette.INK, "s": UIPalette.FRAME_LIGHT,
		"b": UIPalette.FRAME_LIGHT if open else UIPalette.GOLD,
		"B": UIPalette.FRAME if open else UIPalette.GOLD.darkened(0.35),
	}
	var tex := _from_rows(rows, cols)
	_cache[id] = tex
	return tex


## Words straight on the scene: light, in a dark pixel outline (`style`:
## a theme label variation, in its own colour).
static func text_label(text := "", style := &"") -> Label:
	var l := Label.new()
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.theme_type_variation = style
	if style == &"":
		l.add_theme_color_override("font_color", UIPalette.TEXT)
	l.add_theme_color_override("font_outline_color", UIPalette.INK)
	l.add_theme_constant_override("outline_size", 2)
	l.text = text
	return l


## Fills `row` (emptied first) with a line: its words, and for the tokens
## in it [LMB] [RMB] [MMB] [WHEEL] the mouse, [KEY:x] a key cap, [SEP] a dot,
## [GOOD:x] a good's icon (sprites/icons), [PIPS:n] n of three pips lit.
static func fill_line(row: HBoxContainer, text: String) -> void:
	for c in row.get_children():
		row.remove_child(c)
		c.queue_free()
	var re := RegEx.create_from_string("\\[([A-Z]+)(?::([^\\]]*))?\\]")
	var at := 0
	for m in re.search_all(text):
		_words(row, text.substr(at, m.get_start() - at))
		match m.get_string(1):
			"LMB": _icon(row, mouse(MOUSE_LEFT))
			"RMB": _icon(row, mouse(MOUSE_RIGHT))
			"MMB", "WHEEL": _icon(row, mouse(MOUSE_MIDDLE))
			"KEY": row.add_child(key(m.get_string(2)))
			"GOOD": _icon(row, UIPalette.icon("res://sprites/icons/icon_%s.png" % m.get_string(2)))
			"PIPS": _icon(row, pips(int(m.get_string(2))))
			"SEP":
				var gap := Control.new()
				gap.custom_minimum_size = Vector2(3, 0)
				row.add_child(gap)
				_icon(row, dot())
				row.add_child(gap.duplicate())
		at = m.get_end()
	_words(row, text.substr(at))


static func _words(row: HBoxContainer, words: String) -> void:
	words = words.strip_edges()
	if words != "":
		row.add_child(text_label(words))


static func _icon(row: HBoxContainer, tex: Texture2D) -> void:
	var r := TextureRect.new()
	r.texture = tex
	r.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(r)


## How much a spot gives: three pips, `n` lit (as on a building's panel,
## BuildingDetails._add_yield).
static func pips(n: int) -> ImageTexture:
	var id := "pips%d" % n
	if not _cache.has(id):
		var line := ""
		for i in 3:
			line += ("####" if i < n else "oooo") + ("." if i < 2 else "")
		_cache[id] = _from_rows([line, line, line, line], {"#": UIPalette.GOLD, "o": Color("7d6a56")})
	return _cache[id]


## A little point under a backdrop, aimed down at what it is about: 9 x 5,
## the backdrop's dark.
static func wedge(strength := 0.72) -> ImageTexture:
	var id := "wedge%.2f" % strength
	if _cache.has(id):
		return _cache[id]
	var tex := _from_rows(["IIIIIIIII", ".IIIIIII.", "..IIIII..", "...III...", "....I...."],
		{"I": Color(UIPalette.INK, strength)})
	_cache[id] = tex
	return tex


## Inside a w x h box whose corners are cut by `r` pixels (x + y < r).
static func _in_rounded(x: int, y: int, w: int, h: int, r: int) -> bool:
	return mini(x, w - 1 - x) + mini(y, h - 1 - y) >= r


## A task's box (StoryHud.tasks): empty, or ticked in gold once done; 9 x 9.
static func tick_box(done: bool) -> ImageTexture:
	var key := "tick_%s" % done
	if _cache.has(key):
		return _cache[key]
	var rows := [
		".IIIIIII.",
		"IfffffffI",
		"IfsssssfI",
		"IfsssssfI",
		"IfsssssfI",
		"IfsssssfI",
		"IfsssssfI",
		"IfffffffI",
		".IIIIIII.",
	]
	if done:
		rows = [
			".IIIIIII.",
			"IfffffIgI",
			"IfsssIggI",
			"IIssIggIf",
			"IgIIggIfI",
			"IgggIIsfI",
			"IfgIsssfI",
			"IfffffffI",
			".IIIIIII.",
		]
	var tex := _from_rows(rows, {"I": UIPalette.INK, "f": UIPalette.FRAME_DARK,
		"s": UIPalette.SLOT, "g": UIPalette.GOLD})
	_cache[key] = tex
	return tex


static func _from_rows(rows: Array, cols: Dictionary) -> ImageTexture:
	var img := Image.create_empty((rows[0] as String).length(), rows.size(), false, Image.FORMAT_RGBA8)
	for y in rows.size():
		var r: String = rows[y]
		for x in r.length():
			if cols.has(r[x]):
				img.set_pixel(x, y, cols[r[x]])
	return ImageTexture.create_from_image(img)


## A key cap that writes its letters on itself; sized to them.
class KeyCap extends Control:
	var text := "":
		set(v):
			text = v
			update_minimum_size()
			queue_redraw()

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _width() -> int:
		var f := get_theme_default_font()
		return int(f.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, get_theme_default_font_size()).x) + 8

	func _get_minimum_size() -> Vector2:
		return Vector2(_width() + 2, HudGlyphs.KEY_HEIGHT + 3)

	func _draw() -> void:
		var cap := HudGlyphs.key_cap(_width())
		var top := floorf((size.y - cap.get_height()) * 0.5)
		draw_texture(cap, Vector2(0, top))
		var f := get_theme_default_font()
		var fs := get_theme_default_font_size()
		draw_string(f, Vector2(5, top + f.get_ascent(fs) - 1.0), text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, UIPalette.TEXT_DARK)
