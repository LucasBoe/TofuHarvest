class_name PlayerPortrait
extends VBoxContainer
## Portraits of whoever is selected, top right under the resource bar, as
## clean cards (the art on a dark rect, no frame): the lord's on the right,
## and to its left one card for the spearmen selected - with more than one,
## cards stacked behind it to the left and their count left of those.
## Spearmen selected without the lord sit at the right edge on their own.
## Under each card its health bars: the lord's, one per spearman selected.
## Under the lord's, while he is selected and carries something: his horse's
## pack, a slot per item he can carry (PlayerRider.CARRY_MAX), filled with what
## he carries. Clicking an item puts it back into a storage (pack_item_clicked:
## StorageVisit.put_back).
##
## The camera lock on the lord's card: a padlock in its corner, shut while
## the camera follows him (Space selects him and locks it on him), open once
## it was panned off him. Clicking his card does what Space does. Each time
## the lock is broken by hand, a line under the cards says how to get it
## back - until Space has been used FollowLesson.LEARNED_AFTER times.
##
## Pixel-perfect at the UI's native 1x (the project's stretch scales the
## whole view to the window): the portraits and icons are drawn unscaled,
## every size and offset a whole number of pixels.

const PORTRAIT := preload("res://sprites/characters/player_portrait.png")
const SPEARMAN := preload("res://sprites/characters/spearman_portrait.png")
const MARGIN := 6
## From the top of the view when there is no resource bar.
const TOP_ALONE := 9
const HINT := "Camera unlocked [SEP] [KEY:SPACE] lock onto you"
## How long the line stays (seconds) unless the camera is locked again.
const HINT_TIME := 6.0
## A pack slot's art: a resource icon, centered on this square.
const ICON_PX := 12

## An item in his pack was clicked: put one of `res` back into a storage.
signal pack_item_clicked(res: String)

var player: PlayerRider
var spearmen: Spearmen
var resource_bar: Control
## The lord's portrait art (on foot: the one without his horse).
var lord_art: Texture2D = PORTRAIT
## His horse's pack under his card (not while he goes on foot).
var show_pack := true
## While this returns true nothing shows (cutscenes, talks).
var hide_when: Callable

## The portraits (right-aligned), and the pack under them.
var _row: HBoxContainer
var _lord: Card
## The spearmen's card and their count beside it.
var _men: HBoxContainer
var _men_card: Card
var _men_count: Label
var _pack: PanelContainer
## The pack's slots (IconSlot panel > TextureRect "Icon"), left to right.
var _slots: Array[PanelContainer] = []
## How to lock the camera back on him, under the cards.
var _hint: HBoxContainer
var _hint_left := 0.0
## The level (for its camera rig and controls), found up the tree.
var _level: Level
var _locked := false
## Space went down since the last frame.
var _pressed := false
## The camera is off him while he could take it back (the controls on):
## as last seen.
var _free := false


## A portrait as a clean card: its art on a dark rect the art's size,
## and `behind` more cards stacked behind it, each STEP art pixels left of
## the one in front (darker the further back). The front card is the
## control's right end.
class Card extends Control:
	const STEP := 2
	## The most cards drawn behind.
	const MAX_BEHIND := 2
	const FRONT := Color("#170f13") # the inset slots' dark
	const BACK := [Color("#5c3f30"), Color("#3d2a22")]

	var art: Texture2D:
		set(value):
			art = value
			_resize()
	var behind := 0:
		set(value):
			behind = clampi(value, 0, MAX_BEHIND)
			_resize()
	## Drawn over the front card's bottom left corner, a little past it.
	var badge: Texture2D:
		set(value):
			badge = value
			queue_redraw()
	## Health bars under the front card, one per entry: its filled pixels
	## (0 .. the art's width - 2) - the lord's, or each selected spearman's,
	## weakest first (PlayerPortrait._refresh_health).
	var bars := PackedInt32Array():
		set(value):
			if value != bars:
				bars = value
				queue_redraw()
	## Room kept under the art for this many bars (every card the same, so
	## the portraits stay level side by side).
	var bar_rows := 0:
		set(value):
			if value != bar_rows:
				bar_rows = value
				_resize()
	## The bars: this far under the art (clear of the padlock's overhang),
	## each BAR_ROW rows (its fill, then the ink between), at most MAX_BARS.
	const BAR_GAP := 3
	const BAR_ROW := 3
	const MAX_BARS := 6

	## Left-clicked.
	signal clicked

	func _init(p_art: Texture2D) -> void:
		mouse_filter = Control.MOUSE_FILTER_STOP
		size_flags_vertical = Control.SIZE_SHRINK_END
		art = p_art

	func _resize() -> void:
		var s := art.get_size() if art else Vector2.ZERO
		var under := BAR_GAP + 1 + BAR_ROW * bar_rows if bar_rows > 0 else 0
		custom_minimum_size = s + Vector2(STEP * behind, under)
		queue_redraw()

	## Filled pixels of a bar for a share of health (0..1): one at least
	## while any is left.
	func bar_px(share: float) -> int:
		var full := int(art.get_width()) - 2 if art else 0
		if share <= 0.0 or full <= 0:
			return 0
		return clampi(ceili(share * full), 1, full)

	func _draw() -> void:
		if art == null:
			return
		var s := art.get_size()
		for k in range(behind, 0, -1):
			draw_rect(Rect2(Vector2((behind - k) * STEP, 0), s), BACK[k - 1])
		var front := Vector2(behind * STEP, 0)
		draw_rect(Rect2(front, s), FRONT)
		draw_texture_rect(art, Rect2(front, s), false)
		if not bars.is_empty():
			# As the bars over heads (Villagers.health_bar_texture): an ink
			# rim, green - gold at half, red at a quarter - over the slot.
			var full := int(s.x) - 2
			var top := front + Vector2(0, s.y + BAR_GAP)
			draw_rect(Rect2(top, Vector2(s.x, 1 + BAR_ROW * bars.size())), UIPalette.INK)
			for k in bars.size():
				var at := top + Vector2(1, 1 + BAR_ROW * k)
				var n := clampi(bars[k], 0, full)
				var f := float(n) / maxf(full, 1.0)
				draw_rect(Rect2(at, Vector2(full, 2)), UIPalette.SLOT)
				if n > 0:
					var col := UIPalette.HP if f > 0.5 else (UIPalette.GOLD if f > 0.25 else UIPalette.XP)
					draw_rect(Rect2(at, Vector2(n, 2)), col)
		if badge:
			draw_texture(badge, front + Vector2(-3, s.y - badge.get_height() + 2))

	func _gui_input(event: InputEvent) -> void:
		var mb := event as InputEventMouseButton
		if mb and mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT:
			clicked.emit()
			accept_event()


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_row = HBoxContainer.new()
	_row.name = "Portraits"
	_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_row.size_flags_horizontal = Control.SIZE_SHRINK_END
	add_child(_row)
	_men = HBoxContainer.new()
	_men.name = "Spearmen"
	_men.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_men.size_flags_vertical = Control.SIZE_SHRINK_END
	_row.add_child(_men)
	_men_count = Label.new()
	_men_count.name = "Count"
	_men_count.mouse_filter = Control.MOUSE_FILTER_IGNORE
	# Level with the card's art's foot (the health bars hang under it).
	_men_count.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	_men_count.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	_men_count.custom_minimum_size.y = SPEARMAN.get_height()
	_men_count.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_men.add_child(_men_count)
	# A fixed width, whole pixels, so the count's text never shifts the cards.
	var font := _men_count.get_theme_font("font")
	var w := font.get_string_size("x00", HORIZONTAL_ALIGNMENT_LEFT, -1, _men_count.get_theme_font_size("font_size")).x
	_men_count.custom_minimum_size.x = ceilf(w)
	_men_card = Card.new(SPEARMAN)
	_men_card.name = "Card"
	_men.add_child(_men_card)
	_lord = Card.new(lord_art)
	_lord.name = "Lord"
	_lord.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND # (PixelCursor's hand)
	_lord.clicked.connect(_on_lord_clicked)
	_row.add_child(_lord)
	_pack = _build_pack()
	add_child(_pack)
	_hint = HBoxContainer.new()
	_hint.name = "Hint"
	_hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hint.size_flags_horizontal = Control.SIZE_SHRINK_END
	_hint.add_theme_constant_override("separation", 3)
	HudGlyphs.fill_line(_hint, HINT)
	_hint.visible = false
	add_child(_hint)
	var n := get_parent()
	while n != null and not (n is Level):
		n = n.get_parent()
	_level = n as Level
	_locked = _is_locked()
	_show_lock()
	if player:
		player.selection_changed.connect(_refresh.unbind(1))
		player.cargo_changed.connect(_refresh)
	if spearmen:
		spearmen.selected_changed.connect(_refresh.unbind(1))
	if resource_bar:
		resource_bar.resized.connect(_place)
		resource_bar.visibility_changed.connect(_place)
	get_viewport().size_changed.connect(_place)
	_refresh()


## Shows the lord's card if he is selected, the spearmen's if any are (with
## their count and a card behind per extra man), and the pack with the lord.
func _refresh() -> void:
	var lord := player != null and player.selected
	_lord.visible = lord
	_pack.visible = lord and show_pack and player.carried() > 0
	var n := spearmen.selection().size() if spearmen else 0
	_men.visible = n > 0
	# The first one's own face (Harl, Odo: Spearmen.portrait), else the spearmen's.
	var face := spearmen.portrait(spearmen.selection()[0]) if n > 0 else null
	if (face if face else SPEARMAN) != _men_card.art:
		_men_card.art = face if face else SPEARMAN
	_men_card.behind = n - 1
	_men_count.visible = n > 1
	_men_count.text = "x%d" % n
	_update_shown()
	_refresh_pack()


## Shown with a card in it or the hint, unless hide_when says not now.
func _update_shown() -> void:
	var any := _lord.visible or _men.visible or _hint.visible
	var shown: bool = any and not (hide_when.is_valid() and hide_when.call())
	if shown != visible:
		visible = shown
		_place.call_deferred()


func _input(event: InputEvent) -> void:
	var k := event as InputEventKey
	if k and k.pressed and not k.echo and k.physical_keycode == KEY_SPACE:
		_pressed = true


func _process(delta: float) -> void:
	var locked := _is_locked()
	if locked != _locked:
		if locked and _pressed:
			FollowLesson.used()
		_locked = locked
		_show_lock()
	# The camera came off him - panned away by hand, or left elsewhere by a
	# talk or cutscene as the controls come back: the hint, until learned.
	var free := not locked and _level != null and _level.controls.enabled
	if free and not _free and not FollowLesson.learned():
		_hint_for(HINT_TIME)
	_free = free
	_pressed = false
	if visible:
		_refresh_health()
	if _hint_left > 0.0:
		_hint_left -= delta
		if _hint_left <= 0.0 or locked or FollowLesson.learned():
			_hint_for(0.0)
	_update_shown()


## The camera follows him.
func _is_locked() -> bool:
	return _level != null and _level.rig.following and _level.rig.follow_target == player


## The padlock on his card, and its tooltip, as the lock is now.
func _show_lock() -> void:
	_lord.badge = HudGlyphs.padlock(not _locked)
	_lord.tooltip_text = "The camera follows you" if _locked else "Space or click: the camera follows you"


## Shows the hint line for `secs` (rising in), or hides it (0).
func _hint_for(secs: float) -> void:
	_hint_left = secs
	var on := secs > 0.0
	if on == _hint.visible:
		return
	_hint.visible = on
	if on:
		_hint.modulate.a = 0.0
		create_tween().tween_property(_hint, "modulate:a", 1.0, 0.2)
	_place.call_deferred()


## The health bars under the cards: the lord's, and each selected
## spearman's (weakest first, the first Card.MAX_BARS). Both cards keep room
## for as many as either shows.
func _refresh_health() -> void:
	var lord := PackedInt32Array()
	if _lord.visible and player:
		lord.append(_lord.bar_px(player.health / PlayerRider.MAX_HEALTH))
	var men := PackedInt32Array()
	if _men.visible and spearmen:
		var shares: Array[float] = []
		for i: int in spearmen.selection():
			var m := spearmen.man(i)
			if m:
				shares.append(m.health / m.max_health)
		shares.sort()
		for f: float in shares.slice(0, Card.MAX_BARS):
			men.append(_men_card.bar_px(f))
	_lord.bars = lord
	_men_card.bars = men
	var rows := maxi(lord.size(), men.size())
	if rows != _lord.bar_rows:
		_lord.bar_rows = rows
		_men_card.bar_rows = rows
		_place.call_deferred()


## His card clicked: what Space does - the camera back on him, following.
func _on_lord_clicked() -> void:
	if _level == null:
		return
	if not _locked:
		FollowLesson.used()
	_level.rig.unframe()
	_level.rig.follow(player)
	if _level.controls.enabled and not player.selected:
		_level.controls.select_player()


## The pack strip: CARRY_MAX empty icon slots in the theme's small panel,
## right-aligned under the lord's portrait.
func _build_pack() -> PanelContainer:
	var panel := PanelContainer.new()
	panel.name = "Pack"
	panel.theme_type_variation = "SmallPanel"
	panel.mouse_filter = Control.MOUSE_FILTER_STOP
	panel.size_flags_horizontal = Control.SIZE_SHRINK_END
	var slots := HBoxContainer.new()
	slots.name = "Slots"
	slots.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_child(slots)
	for i in PlayerRider.CARRY_MAX:
		var slot := PanelContainer.new()
		slot.theme_type_variation = "IconSlot"
		slot.mouse_filter = Control.MOUSE_FILTER_STOP # (its tooltip, its click)
		slot.gui_input.connect(_on_slot_input.bind(slot))
		var icon := TextureRect.new()
		icon.name = "Icon"
		icon.custom_minimum_size = Vector2.ONE * ICON_PX
		icon.stretch_mode = TextureRect.STRETCH_KEEP
		icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
		slot.add_child(icon)
		slots.add_child(slot)
		_slots.append(slot)
	return panel


## Fills the pack's slots with what the lord carries, one item each, in the
## order they pile on the horse (Storage.pack_texture).
func _refresh_pack() -> void:
	var items: Array[String] = []
	var cargo: Dictionary = player.cargo if player else {}
	for r: String in Buildings.STORED:
		for k in int(cargo.get(r, 0)):
			items.append(r)
	for r: String in cargo:
		if not Buildings.STORED.has(r):
			for k in int(cargo[r]):
				items.append(r)
	for i in _slots.size():
		var res := items[i] if i < items.size() else ""
		(_slots[i].get_node("Icon") as TextureRect).texture = \
			UIPalette.icon(Storage.ICON % Storage.ICON_FILE.get(res, res), ICON_PX) if res != "" else null
		_slots[i].tooltip_text = "%s - click to put it back into storage" % res.capitalize() if res != "" else ""
		_slots[i].set_meta("res", res)
		_slots[i].mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND if res != "" else Control.CURSOR_ARROW
	_place.call_deferred() # (once the minimum sizes have caught up)


## A left click on a filled slot asks to put that item back into storage.
func _on_slot_input(event: InputEvent, slot: PanelContainer) -> void:
	var mb := event as InputEventMouseButton
	if mb == null or not mb.pressed or mb.button_index != MOUSE_BUTTON_LEFT:
		return
	var res: String = slot.get_meta("res", "")
	if res != "":
		slot.accept_event()
		pack_item_clicked.emit(res)


## Top right under the resource bar, on whole pixels.
func _place() -> void:
	reset_size()
	var top := resource_bar.size.y + MARGIN if resource_bar and resource_bar.visible else float(TOP_ALONE)
	position = Vector2(get_parent_area_size().x - size.x - MARGIN, top).floor()
