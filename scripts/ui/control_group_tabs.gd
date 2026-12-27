class_name ControlGroupTabs
extends HBoxContainer
## The control groups in use (ControlGroups), bottom right beside the compass
## (the user's pick, 2026-12-27): a small card each, with its number, how many
## it holds, the face of who leads it (the lord, else the first man) and their
## commonest arms over the corner, as on the selection cards (PlayerPortrait).
## Gold while exactly that group is selected; dim while everyone in it is down.
## A left click does what its number key does: selects it, a second one takes
## the camera there. Comes and goes with the compass (cutscenes, talks).
## At the UI's native 1x, whole pixels.

## Between the cards and the compass's box.
const GAP := 4

var groups: ControlGroups
var spearmen: Spearmen
var compass: Compass
## Called with a group's number (MapControls.recall_group).
var recall: Callable

## number -> its Tab, made on first use.
var _tabs := {}


class Tab extends Control:
	const FACE := Vector2(24, 24)
	## The strip over the face: the number, the head count.
	const HEAD := 8
	const MAX_ARMS := 2

	var number := 0
	var face: Texture2D
	var count := 0
	## The arms shown, commonest first.
	var arms := []
	var on := false

	signal clicked

	func _init() -> void:
		mouse_filter = MOUSE_FILTER_STOP
		mouse_default_cursor_shape = CURSOR_POINTING_HAND
		custom_minimum_size = FACE + Vector2(2, HEAD + 2)

	## Takes what to show; redrawn only if any of it changed.
	func put(p_face: Texture2D, p_count: int, p_arms: Array, p_on: bool) -> void:
		if p_face == face and p_count == count and p_arms == arms and p_on == on:
			return
		face = p_face
		count = p_count
		arms = p_arms
		on = p_on
		modulate.a = 1.0 if count > 0 else 0.5
		tooltip_text = "Group %d - click: select, twice: go there\nCtrl+%d: set it to those selected, Shift+%d: add them" \
			% [number, number, number]
		queue_redraw()

	func _text(at: Vector2, s: String, col: Color) -> void:
		for c in s:
			at.x += TinyFont.draw_char(self, at, c, 1.0, col)

	func _draw() -> void:
		var s := custom_minimum_size
		var rim := UIPalette.GOLD if on else UIPalette.FRAME_DARK
		draw_rect(Rect2(Vector2.ZERO, s), UIPalette.INK)
		draw_rect(Rect2(Vector2.ONE, s - Vector2(2, 2)), rim)
		draw_rect(Rect2(Vector2(2, HEAD + 1), s - Vector2(4, HEAD + 3)), UIPalette.SLOT)
		if face:
			draw_texture_rect_region(face, Rect2(Vector2(1, HEAD + 1), FACE), Rect2(Vector2.ZERO, FACE))
		for k in range(arms.size() - 1, -1, -1):
			var icon: Texture2D = PlayerPortrait.ARM_ICON[arms[k]]
			var at := s - icon.get_size() + Vector2(1, 1 - 10 * k)
			for d: Vector2 in [Vector2.LEFT, Vector2.RIGHT, Vector2.UP, Vector2.DOWN]:
				draw_texture(icon, at + d, UIPalette.INK)
			draw_texture(icon, at)
		draw_rect(Rect2(1, 1, s.x - 2, HEAD), rim) # (over an icon's top)
		_text(Vector2(3, 2), str(number), UIPalette.INK if on else UIPalette.TEXT)
		if count > 1:
			var t := "x%d" % count
			_text(Vector2(s.x - 2 - TinyFont.width(t), 2), t, UIPalette.INK if on else UIPalette.TEXT)

	func _gui_input(event: InputEvent) -> void:
		var mb := event as InputEventMouseButton
		if mb and mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT:
			clicked.emit()
			accept_event()


func _ready() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	add_theme_constant_override("separation", 3)


func _process(_delta: float) -> void:
	var used := groups.numbers()
	for n: int in _tabs:
		(_tabs[n] as Tab).visible = used.has(n)
	for n: int in used:
		if not _tabs.has(n):
			_tabs[n] = _make_tab(n)
		_fill(_tabs[n], n)
	visible = compass.visible and not used.is_empty()
	modulate.a = compass.modulate.a
	if visible:
		reset_size()
		position = (compass.position + Vector2(-GAP, compass.size.y) - size).floor()


## Card `n`, put in its place among the others by number.
func _make_tab(n: int) -> Tab:
	var t := Tab.new()
	t.name = "Group%d" % n
	t.number = n
	t.clicked.connect(func() -> void: recall.call(n))
	add_child(t)
	var before := 0
	for k: int in _tabs:
		if k < n:
			before += 1
	move_child(t, before)
	return t


func _fill(tab: Tab, n: int) -> void:
	var men := groups.men(n)
	var lord := groups.has_lord(n)
	var by_arm := {}
	for i in men:
		var arm := PlayerPortrait._arm_of(spearmen.man(i))
		by_arm[arm] = int(by_arm.get(arm, 0)) + 1
	var arms := PlayerPortrait.ARMS.filter(func(a: String) -> bool: return by_arm.has(a))
	arms.sort_custom(func(a: String, b: String) -> bool:
		return by_arm[a] > by_arm[b] or (by_arm[a] == by_arm[b] and PlayerPortrait.ARMS.find(a) < PlayerPortrait.ARMS.find(b)))
	var face := PlayerPortrait.PORTRAIT if lord else spearmen.face_of(groups.first(n))
	tab.put(face, men.size() + int(lord), arms.slice(0, Tab.MAX_ARMS), groups.is_selected(n))
