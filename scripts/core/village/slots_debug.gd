extends Node3D
## Dev: every candidate building spot on the map, coloured by what the slot
## search makes of it (console `slots`, the user 2026-12-21: "shows building
## slots as well discarded slots color coded"). Candidates are a grid over
## every cell, tested with a hut's footprint the way Village._fits tests a
## slot (its area, the cliff and stone feet, the buildings, water, holes);
## a spot that fits there is then judged by the game's own answer for its cell
## (Zones.options: range, ground, room, builder). The cells' real slots
## (Village._slots) stand bigger: offered or taken. Explored or not, all of it.
## A legend lists the colours with their counts.

const GRID := 1.6
const MARGIN := 0.35
const DOT := Vector3(0.32, 0.12, 0.32)
const SLOT := Vector3(0.9, 0.5, 0.9)
const LIFT := 0.12

## [key, label, colour] in legend order.
const KINDS := [
	["offered", "Free spot", Color(1.0, 1.0, 1.0)],
	["slot_taken", "Taken", Color(0.25, 0.45, 1.0)],
	["slot_closed", "Spot, not offered", Color(1.0, 0.55, 0.85)],
	["fits", "Hut fits", Color(0.2, 0.95, 0.3)],
	["over_deco", "Over a prop", Color(0.75, 1.0, 0.2)],
	["range", "Out of range", Color(1.0, 0.6, 0.1)],
	["ground", "Wrong ground (rock)", Color(0.65, 0.45, 0.2)],
	["room", "No room", Color(1.0, 0.3, 0.3)],
	["builder", "No carpenter", Color(0.85, 0.85, 0.4)],
	["other", "Other reason", Color(0.6, 0.6, 0.6)],
	["track", "Slope trail", Color(0.95, 0.2, 0.95)],
	["edge", "Edge / cliff", Color(0.35, 0.35, 0.4)],
	["stones", "Stones / tents", Color(0.55, 0.3, 0.15)],
	["taken", "Building there", Color(0.15, 0.25, 0.75)],
	["wet", "Water", Color(0.2, 0.75, 1.0)],
	["holes", "Hole", Color(0.1, 0.1, 0.1)],
	["closed_cell", "Can't be ordered", Color(0.45, 0.1, 0.1)],
	["fire_cell", "Fire's cell", Color(1.0, 0.85, 0.2)],
]

var zones: Zones
var _multi: MultiMeshInstance3D
var _legend: CanvasLayer


func setup(p_zones: Zones) -> void:
	zones = p_zones


func show_them() -> String:
	var v := zones.village
	var gen := zones.gen
	var counts := {}
	for k: Array in KINDS:
		counts[k[0]] = 0
	var dots: Array = [] # [Vector2, kind, big]
	var path: String = v._variants_by_size("hut", false)[0]
	var sc: float = gen.settings.cell_size / 6.0 * Village.SCALE * v._style_scale("hut")
	var st: Resource = BuildingGen.style("hut")
	var yaw: float = Village.FRONT_YAW + (st.yaw if st else 0.0)
	var placed_all: Array = v._placed_shapes()
	var was := zones.town() # (Zones.options takes each cell's settlement in hand)
	for c: Cell in gen.cells:
		if c.outline.size() < 3:
			continue
		var verdict := _verdict(c)
		var area: PackedVector2Array = v.build_area(c) if c.playable and not c.land.is_empty() else PackedVector2Array()
		var feet: Array = gen.cliff_footprints.get(c.id, [])
		var ramp := LandGenerator.HIGHLAND_CLIFFS.on_ramp(gen, c.id)
		var box := Rect2(c.outline[0], Vector2.ZERO)
		for q in c.outline:
			box = box.expand(q)
		var y := box.position.y + GRID * 0.5
		while y < box.end.y:
			var x := box.position.x + GRID * 0.5
			while x < box.end.x:
				var p := Vector2(x, y)
				x += GRID
				if not Geometry2D.is_point_in_polygon(p, c.outline):
					continue
				var kind := _kind(v, c, verdict, area, feet, ramp, placed_all, path, p, sc, yaw)
				counts[kind] += 1
				dots.append([p, kind, false])
			y += GRID
		# The real slots.
		if verdict != "closed_cell" and verdict != "fire_cell" and area.size() >= 3:
			var type := c.cell_type if c.cell_type != Buildings.CellType.NONE else Buildings.CellType.SETTLEMENT
			if Buildings.slots(type) > 0 and v.slots_ready(c, type, 0):
				var free := v.free_slots(c, type)
				for s: Vector3 in v._slots(c, type):
					var is_free := false
					for f: Vector3 in free:
						if f.is_equal_approx(s):
							is_free = true
					var k := "slot_taken" if not is_free else ("offered" if verdict == "fits" else "slot_closed")
					counts[k] += 1
					dots.append([Vector2(s.x, s.y), k, true])
	if was:
		zones.take(gen.cell_at(was.fire_pos))
	_draw(dots)
	_show_legend(counts)
	return "slots: %d spots tested, %d real slots shown" % [dots.size() - counts.offered - counts.slot_taken - counts.slot_closed,
		counts.offered + counts.slot_taken + counts.slot_closed]


func hide_them() -> void:
	if _multi:
		_multi.queue_free()
		_multi = null
	if _legend:
		_legend.queue_free()
		_legend = null


func shown() -> bool:
	return _multi != null


## What the build bar says of a hut in cell c, as a kind.
func _verdict(c: Cell) -> String:
	var v := zones.village
	if c.id == v.hearth_cell:
		return "fire_cell"
	if not zones.orderable(c.id):
		return "closed_cell"
	var hut: Array = zones.options(c.id).filter(func(o: Dictionary) -> bool: return o.id == "hut")
	if hut.is_empty():
		return "other"
	if hut[0].ok:
		return "fits"
	var r: String = hut[0].reason
	if r.begins_with("Too far"):
		return "range"
	if r.begins_with("Needs") or r.begins_with("This is a") or r.begins_with("Cannot build"):
		return "ground"
	if r.begins_with("No room") or r.begins_with("All slots"):
		return "room"
	if r == Zones.NO_BUILDER or r.contains("carpenter") or r.contains("master"):
		return "builder"
	return "other"


func _kind(v: Village, c: Cell, verdict: String, area: PackedVector2Array, feet: Array, ramp: bool,
		placed_all: Array, path: String, p: Vector2, sc: float, yaw: float) -> String:
	if verdict == "closed_cell" or verdict == "fire_cell":
		return verdict
	var shape: PackedVector2Array = v._shape(path, p, sc, yaw, 0.0)
	var rect: PackedVector2Array = v._shape(path, p, sc, yaw, MARGIN)
	if area.size() < 3 or not Village._inside(area, shape):
		return "edge"
	if not Village._free_poly(rect, v._way_feet(c)):
		return "track"
	if not Village._free_poly(rect, feet):
		return "stones"
	if not Village._free_poly(rect, placed_all):
		return "taken"
	if not v._dry(rect):
		return "wet"
	for h in c.land_holes:
		if not Geometry2D.intersect_polygons(rect, h).is_empty():
			return "holes"
	if verdict != "fits":
		return verdict
	if not Village._free_poly(shape, v.deco_footprints):
		return "over_deco"
	return "fits"


func _draw(dots: Array) -> void:
	hide_them()
	var colors := {}
	for k: Array in KINDS:
		colors[k[0]] = k[2]
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.vertex_color_use_as_albedo = true
	mat.no_depth_test = false
	var box := BoxMesh.new()
	box.size = Vector3.ONE
	box.material = mat
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = box
	mm.instance_count = dots.size()
	var gen := zones.gen
	for i in dots.size():
		var p: Vector2 = dots[i][0]
		var size: Vector3 = SLOT if dots[i][2] else DOT
		var at := Vector3(p.x, gen.surface_at(p) + LIFT + size.y * 0.5, p.y)
		mm.set_instance_transform(i, Transform3D(Basis.from_scale(size), at))
		mm.set_instance_color(i, colors[dots[i][1]])
	_multi = MultiMeshInstance3D.new()
	_multi.multimesh = mm
	_multi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_multi)


func _show_legend(counts: Dictionary) -> void:
	_legend = CanvasLayer.new()
	_legend.layer = 90
	var panel := PanelContainer.new()
	panel.position = Vector2(8, 120)
	var bg := StyleBoxFlat.new()
	bg.bg_color = Color(0.07, 0.06, 0.05)
	bg.border_color = Color(0.35, 0.3, 0.22)
	bg.set_border_width_all(1)
	bg.set_content_margin_all(6)
	panel.add_theme_stylebox_override("panel", bg)
	var list := VBoxContainer.new()
	list.add_theme_constant_override("separation", 2)
	panel.add_child(list)
	for k: Array in KINDS:
		if counts[k[0]] == 0:
			continue
		var row := HBoxContainer.new()
		var sw := ColorRect.new()
		sw.color = k[2]
		sw.custom_minimum_size = Vector2(8, 8)
		sw.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_theme_constant_override("separation", 5)
		row.add_child(sw)
		var l := Label.new()
		l.text = "%s  %d" % [k[1], counts[k[0]]]
		row.add_child(l)
		list.add_child(row)
	_legend.add_child(panel)
	add_child(_legend)
