class_name PlayerPortrait
extends VBoxContainer
## Portraits of whoever is selected, top right under the resource bar, as
## clean cards (the art on a dark rect, no frame): the lord's on the right,
## and to its left one card for the spearmen selected - with more than one,
## cards stacked behind it to the left and their count left of those.
## Spearmen selected without the lord sit at the right edge on their own.
## Under the lord's, while he is selected: his horse's pack, a slot per item
## he can carry (PlayerRider.CARRY_MAX), filled with what he carries.
##
## Pixel-perfect at the UI's native 1x (the project's stretch scales the
## whole view to the window): the portraits and icons are drawn unscaled,
## every size and offset a whole number of pixels.

const PORTRAIT := preload("res://sprites/characters/player_portrait.png")
const SPEARMAN := preload("res://sprites/characters/spearman_portrait.png")
const MARGIN := 6
## A pack slot's art: a resource icon, centered on this square.
const ICON_PX := 12

var player: PlayerRider
var spearmen: WorldSpearmen
var resource_bar: Control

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

	func _init(p_art: Texture2D) -> void:
		mouse_filter = Control.MOUSE_FILTER_STOP
		size_flags_vertical = Control.SIZE_SHRINK_END
		art = p_art

	func _resize() -> void:
		var s := art.get_size() if art else Vector2.ZERO
		custom_minimum_size = s + Vector2(STEP * behind, 0)
		queue_redraw()

	func _draw() -> void:
		if art == null:
			return
		var s := art.get_size()
		for k in range(behind, 0, -1):
			draw_rect(Rect2(Vector2((behind - k) * STEP, 0), s), BACK[k - 1])
		var front := Vector2(behind * STEP, 0)
		draw_rect(Rect2(front, s), FRONT)
		draw_texture_rect(art, Rect2(front, s), false)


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
	_men_count.size_flags_vertical = Control.SIZE_SHRINK_END
	_men_count.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_men.add_child(_men_count)
	# A fixed width, whole pixels, so the count's text never shifts the cards.
	var font := _men_count.get_theme_font("font")
	var w := font.get_string_size("x00", HORIZONTAL_ALIGNMENT_LEFT, -1, _men_count.get_theme_font_size("font_size")).x
	_men_count.custom_minimum_size.x = ceilf(w)
	_men_card = Card.new(SPEARMAN)
	_men_card.name = "Card"
	_men.add_child(_men_card)
	_lord = Card.new(PORTRAIT)
	_lord.name = "Lord"
	_row.add_child(_lord)
	_pack = _build_pack()
	add_child(_pack)
	if player:
		player.selection_changed.connect(_refresh.unbind(1))
		player.cargo_changed.connect(_refresh_pack)
	if spearmen:
		spearmen.selected_changed.connect(_refresh.unbind(1))
	if resource_bar:
		resource_bar.resized.connect(_place)
	get_viewport().size_changed.connect(_place)
	_refresh()


## Shows the lord's card if he is selected, the spearmen's if any are (with
## their count and a card behind per extra man), and the pack with the lord.
func _refresh() -> void:
	var lord := player != null and player.selected
	_lord.visible = lord
	_pack.visible = lord
	var n := spearmen.selection().size() if spearmen else 0
	_men.visible = n > 0
	_men_card.behind = n - 1
	_men_count.visible = n > 1
	_men_count.text = "x%d" % n
	visible = lord or n > 0
	_refresh_pack()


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
		slot.mouse_filter = Control.MOUSE_FILTER_PASS # (its tooltip)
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
## order they pile on the horse (WorldStorage.pack_texture).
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
			UIPalette.icon(WorldStorage.ICON % WorldStorage.ICON_FILE.get(res, res), ICON_PX) if res != "" else null
		_slots[i].tooltip_text = res.capitalize()
	_place.call_deferred() # (once the minimum sizes have caught up)


## Top right under the resource bar, on whole pixels.
func _place() -> void:
	reset_size()
	var top := resource_bar.size.y + MARGIN if resource_bar else 24.0
	position = Vector2(get_parent_area_size().x - size.x - MARGIN, top).floor()
