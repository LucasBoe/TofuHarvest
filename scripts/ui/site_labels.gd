class_name SiteLabels
extends Control
## A tag over every building site (Construction.sites): what is being built
## there - its name - or mended (a palisade's breach, a building beasts have
## damaged) and, while the cursor is on the site (its footprint,
## flag or tag), how far along it is under it: a thin bar (the units
## hammered in, gold; set down and still to hammer in, brown) and what it is
## waiting on ("Needs 2 wood", "Waiting for a carpenter", ...). It hangs
## LIFT m over the site (a damaged building's over its health bar) and
## follows it as the camera moves. A site that can't be finished because the
## store has none of something it still needs (and none is on the way) says so
## unasked, over its name: a red popup with the material's icon, "No reed" (the
## user, 2026-12-22: "strong visible popups"). What the helpers fetch by hand
## anyway (Villagers.by_hand: reed, mud) only gets a quiet line, "Needs reed"
## (the user, 2026-12-30: the red was "too aggressive visually"). Hidden while the
## site is behind the camera, in a cutscene or a talk, and while the build
## ring is open (it would sit on it). The site put first
## (Construction.put_first) - a mend too - wears a small gold mark before its
## name; a left click on a tag picks its site (site_at: a palisade's has no
## building to click - its stretch in the middle picks it too).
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
## The red popup: shown once a material has been missing this long (s, so a
## store that dips to none for a moment doesn't flash it), hopping HOP px
## every HOP_EVERY s.
const SHORT_AFTER := 1.5
const HOP := 3.0
const HOP_EVERY := 1.6
const HOP_TIME := 0.35
const SHORT_BG := Color("a8322c")
const SHORT_RIM := Color("f0a03c")

var level: Level
var _tags := {} # PlacedBuilding -> Tag


class Tag:
	var box: VBoxContainer
	var bar: TextureRect
	var status: Label
	## The bar as drawn: [built px, delivered px].
	var drawn := Vector2i(-1, -1)
	var broken := false # (badly damaged when it was made)
	var first := false # (put first when it was made)
	var down := false # (being taken down when it was made)
	var popup: PanelContainer # what the store has none of (red)
	var short_said := "" # the materials the popup names
	var calm := false # the popup is only a quiet line (no box, no hopping)
	var short_since := -1.0 # missing since (s; -1: nothing is)


static func add_to(p_level: Level) -> SiteLabels:
	var s := SiteLabels.new()
	s.name = "SiteLabels"
	s.level = p_level
	p_level.ui.add_child(s)
	return s


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	if level.world_input is MapControls:
		(level.world_input as MapControls).site_tags = self
	# After the pixel view has snapped its camera: no lag behind the image.
	process_priority = level.pixel_view.process_priority + 5


func _process(_delta: float) -> void:
	var sites: Array[PlacedBuilding] = []
	if level.map:
		for town: Settlement in level.map.settlements:
			if town.construction:
				sites.append_array(town.construction.sites())
				sites.append_array(town.construction.repairs())
				for u in town.construction.upgrades():
					if not sites.has(u): # (being mended too: that first)
						sites.append(u)
				sites.append_array(town.construction.takedowns())
	for b: PlacedBuilding in _tags.keys():
		if not sites.has(b) or not is_instance_valid(b.node):
			(_tags[b] as Tag).box.queue_free()
			_tags.erase(b)
	var cam := level.rig.camera if level.rig else null
	if cam == null:
		return
	var placing: bool = level.world_input is MapControls and (level.world_input as MapControls).placing()
	var talking := level.controls != null and level.controls.talk != null and level.controls.talk.active
	var hide := level.in_cutscene or talking or placing
	var mouse := get_viewport().get_mouse_position()
	var live := level.controls != null and level.controls.enabled and get_viewport().get_visible_rect().has_point(mouse)
	var ray_o := cam.project_ray_origin(mouse)
	var ray_d := cam.project_ray_normal(mouse)
	for b in sites:
		if not is_instance_valid(b.node):
			continue
		var t: Tag = _tags.get(b)
		var broken: bool = level.map.damage.broken(b)
		var first: bool = level.map.town_of(b).construction.is_first(b)
		var down: bool = level.map.town_of(b).construction.coming_down(b)
		if t != null and (t.broken != broken or t.first != first or t.down != down): # (worse now: another name; put first or not; taken down instead of mended)
			t.box.queue_free()
			t = null
		if t == null:
			t = _make(b)
			t.broken = broken
			t.first = first
			t.down = down
			_tags[b] = t
		var at := b.node.global_position + Vector3.UP * LIFT
		var over: Vector3 = level.map.damage.bar_top(b) # (a damaged one's: over its health bar)
		if over != Vector3.INF:
			at = over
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
		var town: Settlement = level.map.town_of(b)
		var info: Dictionary = town.construction.site_info(b)
		if info.is_empty(): # (a damaged building's mending)
			info = town.construction.repair_info(b)
		if info.is_empty():
			info = town.construction.upgrade_info(b)
		if down:
			info = town.construction.takedown_info(b)
		var total := maxi(int(info.get("total", 0)), 1)
		var fill := BAR_W - 2
		var built := roundi(fill * float(info.get("built", 0)) / total)
		var set_down := roundi(fill * float(info.get("delivered", 0)) / total)
		var drawn := Vector2i(built, maxi(set_down - built, 0))
		if drawn != t.drawn:
			t.drawn = drawn
			t.bar.texture = _bar(drawn.x, drawn.y)
		if on:
			t.status.text = status(info, town)
		var short := short_of(info, town) # (a damaged one too: the user, 2026-12-22)
		var stuck := stuck_of(short, town)
		_show_short(t, short if stuck.is_empty() else stuck, stuck.is_empty())
		t.box.reset_size()
		var size := t.box.get_combined_minimum_size()
		# (The name keeps its place: the bar hangs under it, the popup sits over
		# it when shown.)
		var name_h := (t.box.get_child(1) as Control).get_combined_minimum_size().y
		if t.popup.visible:
			name_h += t.popup.get_combined_minimum_size().y + t.box.get_theme_constant("separation")
			var hop := fmod(Time.get_ticks_msec() / 1000.0, HOP_EVERY) / HOP_TIME
			name_h += roundf(sin(hop * PI) * HOP) if hop < 1.0 and not t.calm else 0.0
		t.box.position = (top - Vector2(size.x * 0.5, name_h)).round()


func _make(b: PlacedBuilding) -> Tag:
	var t := Tag.new()
	t.box = VBoxContainer.new()
	t.box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	t.box.add_theme_constant_override("separation", 1)
	t.box.alignment = BoxContainer.ALIGNMENT_CENTER
	t.popup = PanelContainer.new()
	t.popup.mouse_filter = Control.MOUSE_FILTER_IGNORE
	t.popup.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	t.popup.visible = false
	t.box.add_child(t.popup)
	var work: Construction = level.map.town_of(b).construction
	var title := Buildings.building_name(b.def_id)
	if work.coming_down(b):
		title = "Taking down " + b.display_name()
	elif work.repairs().has(b):
		title = ("Broken " if level.map.damage.broken(b) else "Damaged ") + b.display_name()
	elif work.site_info(b).get("mends", false):
		title = "Broken " + title
	elif not work.upgrade_info(b).is_empty():
		title = String(Buildings.UPGRADES[b.def_id].name)
	var name_label := HudGlyphs.text_label(title)
	name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	if work.is_first(b):
		# (Put first: a small gold mark before the name.)
		var row := HBoxContainer.new()
		row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_theme_constant_override("separation", 2)
		row.alignment = BoxContainer.ALIGNMENT_CENTER
		var mark := TextureRect.new()
		mark.texture = HudGlyphs.ahead()
		mark.mouse_filter = Control.MOUSE_FILTER_IGNORE
		mark.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(mark)
		row.add_child(name_label)
		t.box.add_child(row)
	else:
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


## The popup's red box.
static func _short_box() -> StyleBoxFlat:
	var back := StyleBoxFlat.new()
	back.bg_color = SHORT_BG
	back.border_color = SHORT_RIM
	back.set_border_width_all(1)
	back.set_content_margin_all(2)
	back.content_margin_left = 4
	back.content_margin_right = 4
	back.anti_aliasing = false
	return back


## The popup of tag `t` for the materials in `short` (short_of; {}: gone).
## `calm`: the helpers see to them all, a quiet line will do.
func _show_short(t: Tag, short: Dictionary, calm: bool) -> void:
	var now := Time.get_ticks_msec() / 1000.0
	if short.is_empty():
		t.short_since = -1.0
		t.popup.visible = false
		return
	if t.short_since < 0.0:
		t.short_since = now
	t.popup.visible = now - t.short_since >= SHORT_AFTER
	var said := ",".join(short.keys())
	if said == t.short_said and calm == t.calm:
		return
	t.short_said = said
	t.calm = calm
	t.popup.add_theme_stylebox_override("panel", StyleBoxEmpty.new() if calm else _short_box())
	for c in t.popup.get_children():
		t.popup.remove_child(c)
		c.queue_free()
	var row := HBoxContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_theme_constant_override("separation", 3)
	for r: String in short:
		var tex := UIPalette.icon(ResourceBar.ICON_DIR % ResourceBar.ICON_FILE.get(r, r))
		if tex != null:
			var icon := TextureRect.new()
			icon.texture = tex
			icon.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
			icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
			row.add_child(icon)
		var label := HudGlyphs.text_label(("Needs %s" if calm else "No %s") % Economy.NAMES.get(r, r))
		if calm:
			label.add_theme_color_override("font_color", UIPalette.TEXT_DIM)
		row.add_child(label)
	t.popup.add_child(row)


## The building site whose tag is under `screen` (viewport px), null if
## none (the tags of buildings damaged or taken down are left out: they stand). A
## palisade's site (a breach's too) also by its stakes at its mark.
func site_at(screen: Vector2) -> PlacedBuilding:
	var cam := level.rig.camera if level.rig else null
	for b: PlacedBuilding in _tags:
		var t: Tag = _tags[b]
		if not t.box.visible or not is_instance_valid(b.node) or level.map.town_of(b).construction.repairs().has(b) \
				or level.map.town_of(b).construction.coming_down(b):
			continue
		if Rect2(t.box.position, t.box.size).grow(HOVER_PAD).has_point(screen):
			return b
		if cam and Zones.is_palisade(b.def_id) \
				and b.ray_distance(cam.project_ray_origin(screen), cam.project_ray_normal(screen)) >= 0.0:
			return b
	return null


## What site `info` still needs that settlement `town` has none of, and
## nobody is carrying there: material -> how many.
static func short_of(info: Dictionary, town: Settlement) -> Dictionary:
	var short := {}
	if info.get("kept", false):
		return short # (a story's own crew brings its own)
	for r: String in info.get("todo", []): # (what is on its way is no longer in it)
		if r == "wood" and info.get("hand_built", false):
			continue # (cut by hand then: Construction.by_hand)
		if town.economy == null or town.economy.amount(r) <= 0:
			short[r] = int(short.get(r, 0)) + 1
	return short


## Of `short` (short_of) what nobody in `town` fetches by hand: the site
## stands still for it.
static func stuck_of(short: Dictionary, town: Settlement) -> Dictionary:
	var stuck := {}
	for r: String in short:
		if town.villagers == null or not town.villagers.by_hand(r):
			stuck[r] = short[r]
	return stuck


## What site `info` (Construction.site_info) of settlement `town` is waiting
## on, in a few words.
static func status(info: Dictionary, town: Settlement) -> String:
	if info.get("strip", false): # (Construction.takedown_info)
		if info.busy:
			return "Being taken down"
		if info.get("no_shop", false):
			return Zones.NO_SHOP
		return "No carpenter left" if town.villagers != null and town.villagers.carpenter_count() == 0 else "Waiting for a carpenter"
	if int(info.get("trees", 0)) > 0:
		return "Clearing trees"
	if int(info.get("taken", 0)) > 0 or info.get("kept", false):
		return "Being mended" if info.get("mends", false) else "Being built" # (kept: a story's own crew builds it - no carpenter waited for)
	var built := int(info.get("built", 0))
	var delivered := int(info.get("delivered", 0))
	if delivered > built:
		var ready: bool = info.get("ready", true) # (all it takes lies there)
		if info.get("mends", false):
			if ready:
				return "Waiting for free hands" # (the helpers mend: no carpenter waited for)
		else:
			var vg := town.villagers
			var trade: String = info.get("trade", "carpenter")
			if trade == Buildings.ANYONE:
				if ready:
					return "Waiting for free hands"
			elif trade != "carpenter":
				var who := Buildings.craft_name(trade).to_lower()
				if vg != null and not vg.has_master(trade):
					return "Needs a " + who
				if ready:
					return "Waiting for the " + who
			else:
				if vg != null and vg.carpenter_count() == 0 and vg.bowyer_count() == 0:
					return "No carpenter left" # (the folk say it too: carpenter_calls.gd)
				if info.get("no_shop", false):
					return Zones.NO_SHOP
				if ready:
					return "Waiting for a carpenter"
	var todo: Array = info.get("todo", [])
	var economy := town.economy
	var short := short_of(info, town)
	if not short.is_empty():
		var stuck := stuck_of(short, town)
		var r: String = short.keys()[0] if stuck.is_empty() else stuck.keys()[0]
		return "Needs %d %s - %s" % [short[r], r, "gathered by hand" if stuck.is_empty() else "none in store"]
	if info.get("hand_built", false) and delivered < int(info.get("total", 0)) and economy.amount("wood") <= 0:
		return "Cutting the wood by hand"
	# Counted in the store but none to pick up yet (in a hauler's hands).
	var construction := town.construction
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
