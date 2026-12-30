class_name CampaignBook
extends Control
## The chronicle: the campaign's overview between its chapters (Campaign),
## a single page of a book listing every chapter in order ("Prologue - The
## End of an Age"). An open one has Begin beside it (Play again, once
## finished); one not yet open is faded, with the padlock. Enter begins the
## chapter the player is at (Campaign.current). At the page's foot, under a
## rule of their own, the free-play maps: always open, with Play. Over them,
## once a game was saved, the last one with Continue (SaveGame.latest).
##
## The game starts here (the main scene). Started with dev options though
## (anything after -- on the command line: the tools' shots, perf runs) it
## steps aside for Chapter I, as the game started before it had a book.
##
## Drawn in code at the UI's native 1x (the project's stretch scales it):
## the cover, the page stack and the parchment are one image (_book_image).

const SIZE := Vector2i(448, 512)
## The page (book pixels): bound at its left, its stack out to the right
## and below.
const PAGE := Rect2i(14, 8, 418, 492)
## The rule under the heading (its y).
const RULE_Y := 66
## The list: its rows' left and width, the first one's top, their height.
const LIST := Rect2i(40, 84, 368, 0)
const ROW := 32
## Free-play rows below their own rule at the foot of the page.
## (one row higher with a game to continue).
const SANDBOX_RULE_Y := 379
const SANDBOX_Y := 388
## The width of a row's button (Begin, Play again, Play).
const BUTTON_W := 88
const FADE := 0.35
## Where dev runs go (OS user args given): Chapter I.
const DEV_START := "res://scenes/levels/chapter_1.tscn"

const P := preload("res://scripts/ui/ui_palette.gd")
const HEADLINE := preload("res://fonts/GrapeSoda.ttf")

const LEATHER := Color("4a2320")
const LEATHER_DARK := Color("2e1514")
const LEATHER_HI := Color("62302a")
const GOLD_DARK := Color("9a6e24")
const PAGE_LIGHT := Color("dccaa0")
const PAGE_SHADE := Color("cdb88a")
const PAGE_DARK := Color("b39b6d")
const PAGE_EDGE := Color("94784e")
const INK_RED := Color("6e2418")
const INK_FADED := Color("a08a62")
## A finished chapter's entry (Campaign.entry): its ink, how far it sits in
## from the row's left, the room under it.
const INK_BROWN := Color("4e3b26")
const ENTRY_INDENT := 8
const ENTRY_PAD := 8

var _book: Control
var _black: ColorRect
var _leaving := false


func _ready() -> void:
	# (Only as the scene the game starts with: opened later, from a level
	# started with dev options, it stays.)
	if Engine.get_process_frames() == 0 and not OS.get_cmdline_user_args().is_empty():
		_leaving = true # (not built: no input in the frame before it goes)
		Campaign.open(DEV_START, false)
		return
	var saved := SaveGame.latest()
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	PixelCursor.setup()
	var bg := ColorRect.new()
	bg.color = Color("0d090a")
	bg.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	bg.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(bg)

	_book = Control.new()
	_book.set_anchors_preset(PRESET_CENTER)
	_book.offset_left = -SIZE.x / 2 # (whole pixels: SIZE is even)
	_book.offset_top = -SIZE.y / 2
	_book.offset_right = SIZE.x / 2
	_book.offset_bottom = SIZE.y / 2
	_book.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(_book)
	var art := TextureRect.new()
	art.texture = ImageTexture.create_from_image(_book_image(SANDBOX_RULE_Y - (0 if saved == "" else ROW)))
	art.mouse_filter = MOUSE_FILTER_IGNORE
	_book.add_child(art)

	var heading := _label(Rect2i(PAGE.position.x, 22, PAGE.size.x, 36), INK_RED, HEADLINE, 32)
	heading.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	heading.text = "Chronicle"
	var y := LIST.position.y
	for i in Campaign.count():
		y = _row(i, y)
	if saved != "":
		_continue_row(saved, SANDBOX_Y - ROW)
	_sandbox_row(Campaign.SANDBOX, SANDBOX_Y)
	_sandbox_row(Campaign.AREMOL, SANDBOX_Y + ROW)
	_sandbox_row(Campaign.FREE_BOG, SANDBOX_Y + ROW * 2)

	var quit := Button.new()
	quit.text = "Quit"
	quit.focus_mode = FOCUS_NONE
	quit.mouse_default_cursor_shape = CURSOR_POINTING_HAND
	quit.set_anchors_and_offsets_preset(PRESET_BOTTOM_RIGHT)
	quit.grow_horizontal = GROW_DIRECTION_BEGIN
	quit.grow_vertical = GROW_DIRECTION_BEGIN
	quit.position -= Vector2(10, 8)
	quit.pressed.connect(func() -> void: get_tree().quit())
	add_child(quit)

	_black = ColorRect.new()
	_black.color = Color.BLACK
	_black.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	_black.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(_black)
	create_tween().tween_property(_black, "modulate:a", 0.0, FADE)


func _unhandled_input(e: InputEvent) -> void:
	if not _leaving and e is InputEventKey and e.pressed and not e.echo \
			and e.physical_keycode in [KEY_ENTER, KEY_KP_ENTER]:
		play(Campaign.current())


## Starts chapter `i` (if it is open), after a fade to black.
func play(i: int) -> void:
	if Campaign.unlocked(i):
		_leave(func() -> void: Campaign.open(Campaign.chapter(i).scene))


## Starts a free-play map after a fade to black.
func play_sandbox(map_entry := Campaign.SANDBOX) -> void:
	_leave(Campaign.open_sandbox.bind(map_entry))


## Fades to black, then calls `go` (once: the first choice made counts).
func _leave(go: Callable) -> void:
	if _leaving:
		return
	_leaving = true
	var t := create_tween()
	t.tween_property(_black, "modulate:a", 1.0, FADE)
	await t.finished
	go.call()


## Chapter `i`'s row at `y`: its full name, and at the right Begin / Play
## again or the padlock (its tooltip says what to finish first); finished,
## its entry under it in brown ink (Campaign.entry: how it went); a faint
## line under. Where the next row goes.
func _row(i: int, y: int) -> int:
	var open := Campaign.unlocked(i)
	var bottom := y + ROW
	var text := Campaign.entry(i) if Campaign.finished(i) else ""
	if text != "":
		var w := LIST.size.x - ENTRY_INDENT
		var e := Label.new()
		e.position = Vector2(LIST.position.x + ENTRY_INDENT, y + ROW - 4)
		e.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		e.text = text
		e.mouse_filter = MOUSE_FILTER_IGNORE
		e.add_theme_color_override("font_color", INK_BROWN)
		e.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0))
		_book.add_child(e)
		e.size = Vector2(w, 0)
		# (Its lines as the label sets them, the theme's spacing included.)
		var h := e.get_line_count() * (e.get_line_height() + e.get_theme_constant("line_spacing"))
		e.size = Vector2(w, h)
		bottom = y + ROW - 4 + h + ENTRY_PAD
	var title := _label(Rect2i(LIST.position.x, y + 7, LIST.size.x - 110, 18),
			INK_RED if open else INK_FADED, HEADLINE, 16)
	title.text = Campaign.full_name(i)
	if open:
		_button("Play again" if Campaign.finished(i) else "Begin", y, play.bind(i))
	else:
		var lock := TextureRect.new()
		lock.texture = HudGlyphs.padlock(false)
		lock.position = Vector2(LIST.end.x - 44 - 5, y + (ROW - 12) / 2)
		lock.tooltip_text = "Finish the %s first." % Campaign.chapter(i - 1).title
		_book.add_child(lock)
	var line := ColorRect.new()
	line.color = PAGE_SHADE
	line.position = Vector2(LIST.position.x, bottom - 1)
	line.size = Vector2(LIST.size.x, 1)
	line.mouse_filter = MOUSE_FILTER_IGNORE
	_book.add_child(line)
	return bottom


## A free-play map's name and Play button.
func _sandbox_row(map_entry: Dictionary, y: int) -> void:
	var title := _label(Rect2i(LIST.position.x, y + 7, LIST.size.x - 110, 18),
			INK_RED, HEADLINE, 16)
	title.text = map_entry.title
	_button("Play", y, play_sandbox.bind(map_entry))


## The game saved last (SaveGame `slot`): its map and day, and Continue.
func _continue_row(slot: String, y: int) -> void:
	var h := SaveGame.head_of(slot)
	var title := _label(Rect2i(LIST.position.x, y + 7, LIST.size.x - 110, 18),
			INK_RED, HEADLINE, 16)
	title.text = "%s, day %d" % [h.title, h.day]
	var b := _button("Continue", y, Callable())
	b.pressed.connect(_leave.bind(func() -> void:
		if SaveGame.open(slot):
			return
		# (The file is damaged: back to the page.)
		title.text = "Could not read the saved game"
		title.add_theme_color_override("font_color", INK_FADED)
		b.queue_free()
		_leaving = false
		create_tween().tween_property(_black, "modulate:a", 0.0, FADE)))


## A row's button at its right (row top `y`), centred in the row.
func _button(text: String, y: int, on_pressed: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.focus_mode = FOCUS_NONE
	b.mouse_default_cursor_shape = CURSOR_POINTING_HAND
	b.custom_minimum_size = Vector2(BUTTON_W, 0)
	if on_pressed.is_valid():
		b.pressed.connect(on_pressed)
	_book.add_child(b)
	b.reset_size()
	b.position = Vector2(LIST.end.x - b.size.x, y + roundi((ROW - b.size.y) / 2.0))
	return b


func _label(r: Rect2i, color: Color, font: Font, size: int) -> Label:
	var l := Label.new()
	l.position = r.position
	l.size = r.size
	l.mouse_filter = MOUSE_FILTER_IGNORE
	l.add_theme_color_override("font_color", color)
	l.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0))
	l.add_theme_font_override("font", font)
	l.add_theme_font_size_override("font_size", size)
	_book.add_child(l)
	return l


# --- the book's art ---------------------------------------------------

## The cover (its binding down the left), the stack of pages under the open
## one, the parchment (shaded toward the binding), the rule under the
## heading and the one over the sandbox (at `sandbox_rule`).
static func _book_image(sandbox_rule: int) -> Image:
	var img := Image.create_empty(SIZE.x, SIZE.y, false, Image.FORMAT_RGBA8)
	var all := Rect2i(Vector2i.ZERO, SIZE)
	img.fill_rect(all, P.INK)
	img.fill_rect(all.grow(-1), LEATHER_DARK)
	img.fill_rect(all.grow(-2), LEATHER)
	# A tooled line round the edge, the binding's fold.
	_outline(img, all.grow(-5), LEATHER_DARK)
	_outline(img, all.grow(-6), LEATHER_HI)
	img.fill_rect(Rect2i(2, 2, 8, SIZE.y - 4), LEATHER_DARK)
	img.fill_rect(Rect2i(10, 2, 1, SIZE.y - 4), LEATHER_HI)
	_corners(img)
	# The pages under the open one, out to the right and below.
	for k in [3, 2, 1]:
		var o: int = k * 2
		var r := Rect2i(PAGE.position + Vector2i(o, o), PAGE.size)
		img.fill_rect(r, PAGE_EDGE)
		img.fill_rect(r.grow(-1), PAGE_DARK if k > 1 else PAGE_SHADE)
	_parchment(img, PAGE)
	_rule(img, RULE_Y)
	_rule(img, sandbox_rule)
	return img


## A rule across the page's middle at `y`, a diamond in its middle.
static func _rule(img: Image, y: int) -> void:
	var cx := PAGE.get_center().x
	for x in range(cx - 84, cx + 85):
		if absi(x - cx) > 5:
			img.set_pixel(x, y, INK_FADED)
	for d in range(-3, 4):
		for e in range(-(3 - absi(d)), 4 - absi(d)):
			img.set_pixel(cx + e, y + d, INK_RED)


## The open page: plain parchment, shaded in steps toward the binding at
## its left; a darker line round its other edges.
static func _parchment(img: Image, r: Rect2i) -> void:
	img.fill_rect(r, PAGE_LIGHT)
	for band: Array in [[16, PAGE_SHADE], [7, PAGE_DARK], [2, PAGE_EDGE]]:
		img.fill_rect(Rect2i(r.position.x, r.position.y, band[0], r.size.y), band[1])
	img.fill_rect(Rect2i(r.position.x, r.position.y, r.size.x, 1), PAGE_EDGE)
	img.fill_rect(Rect2i(r.position.x, r.end.y - 1, r.size.x, 1), PAGE_EDGE)
	img.fill_rect(Rect2i(r.end.x - 1, r.position.y, 1, r.size.y), PAGE_EDGE)


## Gold corner plates on the cover: a triangle with a light edge.
static func _corners(img: Image) -> void:
	var n := 15
	for y in n:
		for x in n - y:
			var c := P.GOLD if x + y == n - 1 or x + y == n - 2 else GOLD_DARK
			if x == 0 or y == 0:
				c = P.INK
			img.set_pixel(x, y, c)
			img.set_pixel(SIZE.x - 1 - x, y, c)
			img.set_pixel(x, SIZE.y - 1 - y, c)
			img.set_pixel(SIZE.x - 1 - x, SIZE.y - 1 - y, c)


static func _outline(img: Image, r: Rect2i, c: Color) -> void:
	img.fill_rect(Rect2i(r.position.x, r.position.y, r.size.x, 1), c)
	img.fill_rect(Rect2i(r.position.x, r.end.y - 1, r.size.x, 1), c)
	img.fill_rect(Rect2i(r.position.x, r.position.y, 1, r.size.y), c)
	img.fill_rect(Rect2i(r.end.x - 1, r.position.y, 1, r.size.y), c)
