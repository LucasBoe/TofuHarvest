class_name SiteLabels
extends Control
## A tag over every building site (Construction.sites): what is being built
## there - its name - and, while the cursor is on the site (its footprint,
## flag or tag), how far along it is under it: a thin bar (the units
## hammered in, gold; set down and still to hammer in, brown) and what it is
## waiting on ("Needs 2 wood", "Waiting for a carpenter", ...). It hangs
## LIFT m over the site and follows it as the camera moves; hidden while the
## site is behind the camera, in a cutscene or a talk, and while the build
## ring is open (it would sit on it).
##   SiteLabels.add_to(level)   # (the level has `construction`)

const LIFT := 2.6
## The bar under the name (px, its ink rim included): gold with a lighter
## top row hammered in, brown set down and still to hammer in.
const BAR_W := 32
const BAR_H := 6
const BUILT := Color("d9a032")
const BUILT_TOP := Color("f5d77a")
const DELIVERED := Color("7a5634")
## The cursor counts as on a site this near its tag, and this near the line
## from the tag down to its foot (px).
const HOVER_PAD := 4.0
const HOVER_POLE := 8.0

var level: Level
var _tags := {} # PlacedBuilding -> Tag


class Tag:
	var box: VBoxContainer
	var bar: TextureRect
	var status: Label
	## The bar as drawn: [built px, delivered px].
	var drawn := Vector2i(-1, -1)


static func add_to(p_level: Level) -> SiteLabels:
	var s := SiteLabels.new()
	s.name = "SiteLabels"
	s.level = p_level
	p_level.ui.add_child(s)
	return s


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	# After the pixel view has snapped its camera: no lag behind the image.
	process_priority = level.pixel_view.process_priority + 5


func _process(_delta: float) -> void:
	var c := level.get("construction") as Construction
	var sites: Array[PlacedBuilding] = c.sites() if c else ([] as Array[PlacedBuilding])
	for b: PlacedBuilding in _tags.keys():
		if not sites.has(b) or not is_instance_valid(b.node):
			(_tags[b] as Tag).box.queue_free()
			_tags.erase(b)
	var cam := level.rig.camera if level.rig else null
	if cam == null:
		return
	var ring: ZoneRing = (level.world_input as MapControls).zone_ring if level.world_input is MapControls else null
	var talking := level.controls != null and level.controls.talk != null and level.controls.talk.active
	var hide := level.in_cutscene or talking or (ring != null and ring.is_open())
	var mouse := get_viewport().get_mouse_position()
	var live := level.controls != null and level.controls.enabled and get_viewport().get_visible_rect().has_point(mouse)
	var ray_o := cam.project_ray_origin(mouse)
	var ray_d := cam.project_ray_normal(mouse)
	for b in sites:
		if not is_instance_valid(b.node):
			continue
		var t: Tag = _tags.get(b)
		if t == null:
			t = _make(b)
			_tags[b] = t
		var at := b.node.global_position + Vector3.UP * LIFT
		t.box.visible = not hide and not cam.is_position_behind(at)
		if not t.box.visible:
			continue
		var top := cam.unproject_position(at)
		var foot := cam.unproject_position(b.node.global_position)
		var tag := Rect2(t.box.position, t.box.size).grow(HOVER_PAD)
		var on := live and (tag.has_point(mouse) or b.ray_distance(ray_o, ray_d) >= 0.0 \
				or (absf(mouse.x - foot.x) <= HOVER_POLE and mouse.y >= top.y and mouse.y <= foot.y + HOVER_PAD))
		t.bar.visible = on
		t.status.visible = on
		var info := c.site_info(b)
		var total := maxi(int(info.get("total", 0)), 1)
		var fill := BAR_W - 2
		var built := roundi(fill * float(info.get("built", 0)) / total)
		var set_down := roundi(fill * float(info.get("delivered", 0)) / total)
		var drawn := Vector2i(built, maxi(set_down - built, 0))
		if drawn != t.drawn:
			t.drawn = drawn
			t.bar.texture = _bar(drawn.x, drawn.y)
		if on:
			t.status.text = _status(info)
		t.box.reset_size()
		var size := t.box.get_combined_minimum_size()
		# (The name keeps its place: the bar hangs under it when shown.)
		var name_h := (t.box.get_child(0) as Control).get_combined_minimum_size().y
		t.box.position = (top - Vector2(size.x * 0.5, name_h)).round()


func _make(b: PlacedBuilding) -> Tag:
	var t := Tag.new()
	t.box = VBoxContainer.new()
	t.box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	t.box.add_theme_constant_override("separation", 1)
	t.box.alignment = BoxContainer.ALIGNMENT_CENTER
	var name_label := HudGlyphs.text_label(Buildings.building_name(b.def_id))
	name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	t.box.add_child(name_label)
	t.bar = TextureRect.new()
	t.bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	t.bar.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	t.bar.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	t.bar.visible = false
	t.box.add_child(t.bar)
	t.status = HudGlyphs.text_label()
	t.status.add_theme_color_override("font_color", UIPalette.TEXT_DIM)
	t.status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	t.status.visible = false
	t.box.add_child(t.status)
	add_child(t.box)
	return t


## What site `info` (Construction.site_info) is waiting on, in a few words.
func _status(info: Dictionary) -> String:
	if int(info.get("trees", 0)) > 0:
		return "Clearing trees"
	if int(info.get("taken", 0)) > 0 or info.get("kept", false):
		return "Being built" # (kept: a story's own crew builds it - no carpenter waited for)
	var built := int(info.get("built", 0))
	var delivered := int(info.get("delivered", 0))
	if delivered > built:
		return "Waiting for a carpenter"
	var todo: Array = info.get("todo", [])
	var land := level.get("map") as Land
	var economy: Economy = land.economy if land else null
	var short := {}
	for r: String in todo:
		if economy == null or economy.amount(r) <= 0:
			short[r] = int(short.get(r, 0)) + 1
	if not short.is_empty():
		var r: String = short.keys()[0]
		return "Needs %d %s - none in store" % [short[r], r]
	# Counted in the store but none to pick up yet (in a hauler's hands).
	var construction := level.get("construction") as Construction
	if construction:
		for r: String in todo:
			if not construction.in_stock(economy, r):
				return "Waiting for %s" % r
	if delivered + todo.size() < int(info.get("total", 0)):
		return "Materials on the way"
	# (Helpers and idle carpenters alike carry: all of them busy, or night.)
	return "Waiting for free hands" if not todo.is_empty() else "Waiting"


static var _bars := {}

## The bar: an ink rim round a slot, `built` px gold (its top row lighter)
## then `set_down` px brown from the left.
static func _bar(built: int, set_down: int) -> Texture2D:
	var key := Vector2i(built, set_down)
	if not _bars.has(key):
		var img := Image.create(BAR_W, BAR_H, false, Image.FORMAT_RGBA8)
		img.fill(UIPalette.INK)
		for x in BAR_W - 2:
			for y in range(1, BAR_H - 1):
				var col := UIPalette.SLOT
				if x < built:
					col = BUILT_TOP if y == 1 else BUILT
				elif x < built + set_down:
					col = DELIVERED
				img.set_pixel(x + 1, y, col)
		_bars[key] = ImageTexture.create_from_image(img)
	return _bars[key]
