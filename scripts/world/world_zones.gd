class_name WorldZones
extends Node3D
## Building orders: the lord picks a building for a cell, the folk build it.
##
## A left click on any eligible cell opens the ring (ZoneRing) with the placeable buildings (Buildings.PLACEABLE); picking
## one orders one building in the cell's next free slot (ordering again fills
## the next slot; a zoned cell only takes buildings of its type).
## Each building's terrain tags decide where it fits.
##
## Shown in the world (the cells in reach around the lord are not marked):
##   preview:  a band in the building's color while its ring button is hovered
##   planned:  the band + outline in the building's color until every
##             building of the plan is built (WorldConstruction puts the sites
##             down, each marked by a flag in this color - make_flag - until
##             building starts; builders build).

signal changed

const LINE_SHADER := preload("res://shaders/grid_lines.gdshader")

## Per placeable building (Buildings.PLACEABLE ids).
const COLORS := {
	"hut": Color("c9a06a"),
	"reedcamp": Color("b8c45a"),
	"farm": Color("e0a83a"),
	"gatherers": Color("93cf4c"),
	"fishers": Color("4aa6cf"),
	"woodcamp": Color("4f9a3a"),
	"digpit": Color("a06a44"),
	"storage": Color("b3a68e"),
	"food_storage": Color("c4a765"),
	"training_camp": Color("c8584a"),
}
## Fallback color (building_color of an unknown id).
const REACH_COLOR := Color(1.0, 0.94, 0.80)

var gen: WorldGenerator
var grid: WorldGridOverlay
var village: WorldVillage
## Puts down / removes the construction sites of a plan (set by Main).
var construction: WorldConstruction
## Planned cells: cell id -> building id (Buildings.PLACEABLE).
var planned: Dictionary = {}
## The cell the lord stands in (-1: none).
var lord_cell := -1
## Nearby cells with zone options (locked or not, or a plan to cancel).
## Opening the ring does not require proximity.
var reach: PackedInt32Array = PackedInt32Array()
## A ring is open (set by Main).
var active := false

var _plan_fill: MeshInstance3D
var _plan_lines: Node3D
var _preview: MeshInstance3D


func setup(p_gen: WorldGenerator, p_grid: WorldGridOverlay, p_village: WorldVillage) -> void:
	gen = p_gen
	grid = p_grid
	village = p_village
	if _plan_fill == null:
		_build_nodes()
	reset()


func _build_nodes() -> void:
	var fill_mat := WorldGridOverlay._flat_mat(Color.WHITE)
	fill_mat.render_priority = 1
	_plan_fill = _instance("PlannedFill", fill_mat)
	_preview = _instance("Preview", fill_mat)
	_plan_lines = Node3D.new()
	_plan_lines.name = "PlannedLines"
	add_child(_plan_lines)


## New map: forget all orders.
func reset() -> void:
	planned.clear()
	lord_cell = -1
	reach = PackedInt32Array()
	active = false
	if _plan_fill:
		_preview.mesh = null
		_rebuild_planned()


## Called every frame with the lord's map position; refreshes the reach when
## he enters another cell.
func set_lord_position(p: Vector2) -> void:
	if gen == null:
		return
	var id := gen.cell_at(p)
	if id == lord_cell:
		return
	lord_cell = id
	_refresh_reach()


func in_reach(id: int) -> bool:
	return id in reach


## The cell can be ordered at all (not the wild rim, a pond or the
## neighbouring hamlet): options() lists its buildings.
func orderable(id: int) -> bool:
	if id < 0 or id >= gen.cells.size():
		return false
	var c := gen.cells[id]
	return c.playable and not c.rim and c.terrain != WorldCell.Terrain.LAKE and not village.hamlet_ids.has(id)


## Building options for a cell: [{id, ok, reason, slots, max_slots}] in ring
## order (`id`: Buildings.PLACEABLE key), or empty if the cell can't be
## ordered at all (wild rim, pond, the neighbouring hamlet). Storage also fits the hall and fields. A planned
## cell offers only to cancel its plan (id "").
func options(id: int) -> Array:
	if not orderable(id):
		return []
	var c := gen.cells[id]
	var zoned := c.cell_type != Buildings.CellType.NONE
	var tags := _terrain_tags(c)
	var used := c.buildings.size() - Buildings.storage_count(c.buildings)
	var out: Array = []
	for b: String in Buildings.PLACEABLE:
		var def: Dictionary = Buildings.PLACEABLE[b]
		var needs: Array = def.needs
		var reason := ""
		if Buildings.is_storage(b):
			if c.has_river:
				reason = "Cannot build storage on a river cell"
		elif id == village.hearth_cell or (zoned and Buildings.slots(c.cell_type) == 0):
			continue
		elif zoned and def.type != c.cell_type:
			reason = "This is a %s cell" % Buildings.type_name(c.cell_type)
		elif not needs.has("any") and not needs.any(func(n: String) -> bool: return tags.has(n)):
			reason = "Needs " + " or ".join(needs.map(func(n: String) -> String: return Buildings.NEED_NAMES.get(n, n)))
		# Building slots that really fit on the cell's dry land (a river
		# through the cell can leave fewer than the type has); each order
		# fills the next free one. Only searched for a building not ruled
		# out already (the search is slow, the shore one very).
		var cap := 0
		var free := 0
		if Buildings.is_storage(b):
			cap = Buildings.slots(Buildings.CellType.SETTLEMENT)
			free = maxi(cap - Buildings.storage_count(c.buildings), 0)
		elif reason == "":
			cap = village.slot_capacity(c, def.type)
			free = maxi(cap - used, 0)
		if reason == "" and b == "fishers" and not village.fits_on_shore(c):
			reason = "Needs open water at the bank"
		if reason == "" and free == 0:
			reason = "All slots taken" if cap > 0 else "No room for buildings"
		out.append({"id": b, "ok": reason == "", "reason": reason,
			"slots": free, "max_slots": cap})
	if construction and construction.has_sites(id):
		out.append({"id": "", "ok": true, "reason": ""})
	return out


## Terrain tags a cell has (see Buildings.PLACEABLE).
func _terrain_tags(c: WorldCell) -> Array:
	var tags: Array = []
	match c.terrain:
		WorldCell.Terrain.MEADOW, WorldCell.Terrain.FLOWERS, WorldCell.Terrain.FIELD:
			tags.append("meadow")
		WorldCell.Terrain.SWAMP:
			tags.append("swamp")
		WorldCell.Terrain.FOREST, WorldCell.Terrain.LUSH_FOREST:
			tags.append("forest")
	var wet := village.wet_share(c)
	if wet >= 0.03 and wet <= 0.55:
		tags.append("shore")
	return tags


## options() for one spot peg (`at`: Vector3(x, z, yaw), WorldSpots): a
## building that would fit the cell but not exactly on this spot is locked.
func options_at(id: int, at: Vector3) -> Array:
	var out := options(id)
	for o: Dictionary in out:
		if o.ok and o.id != "" and not village.fits_at(id, o.id, at):
			o.ok = false
			o.reason = "Does not fit on this spot"
	return out


## Plans a cell for a building; "" cancels its plan.
## Each order puts one construction site right away: exactly on `at` (the
## spot peg it was ordered on), else in the next free slot; cancelling
## removes the cell's unfinished ones.
func plan(id: int, building: String, at := Vector3.INF) -> void:
	if building == "":
		if construction:
			construction.cancel(id)
		planned.erase(id)
	else:
		if construction and not construction.start(id, building, at):
			return # nothing fits after all
		planned[id] = building
	_rebuild_planned()
	_refresh_reach()
	changed.emit()


## All of the cell's buildings are built: the plan (band, pennant) is done.
func finish_cell(id: int) -> void:
	if not planned.has(id):
		return
	planned.erase(id)
	_rebuild_planned()
	_refresh_reach()
	changed.emit()


## Shows the building's color band on the cell while its ring button is
## hovered (building "" or id -1: no preview).
func preview(id: int, building: String) -> void:
	if id < 0 or not COLORS.has(building):
		_preview.mesh = null
		return
	_preview.mesh = _band_mesh([[id, COLORS[building]]], 0.7)


static func building_color(building: String) -> Color:
	return COLORS.get(building, REACH_COLOR)


## Zoned or planned cell type (NONE if neither).
func zone_of(id: int) -> int:
	if planned.has(id):
		return gen.cells[id].cell_type if Buildings.is_storage(planned[id]) else Buildings.PLACEABLE[planned[id]].type
	return gen.cells[id].cell_type


func _refresh_reach() -> void:
	reach = PackedInt32Array()
	if lord_cell >= 0:
		var ids := PackedInt32Array([lord_cell])
		ids.append_array(gen.cells[lord_cell].neighbors)
		for id in ids:
			if orderable(id): # (= options() not empty, without its slot searches)
				reach.append(id)


func _rebuild_planned() -> void:
	var bands: Array = []
	for id: int in planned:
		bands.append([id, COLORS[planned[id]]])
	_plan_fill.mesh = _band_mesh(bands, 0.45) if not bands.is_empty() else null
	for n in _plan_lines.get_children():
		n.queue_free()
	for id: int in planned:
		var col: Color = COLORS[planned[id]]
		var mi := MeshInstance3D.new()
		mi.material_override = _line_mat(col, 5)
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.mesh = WorldGridLines._lines_mesh([id], grid.full_lines)
		_plan_lines.add_child(mi)


## Tinted band along the inside of each cell's edge, fading toward the middle:
## [[cell id, Color], ...], `alpha` at the edge. A full-cell fill would tint the
## ground under the grass and make every (untinted) blade stand out.
const BAND_STEPS := [[0.25, 1.0], [0.55, 0.55], [0.9, 0.25]] # [inset, alpha factor]
const BAND_HALF := 0.17


func _band_mesh(items: Array, alpha: float) -> ArrayMesh:
	var st := WorldGridOverlay._Ribbons.new()
	for it: Array in items:
		var shape: PackedVector2Array = grid.full_shapes.get(it[0], PackedVector2Array())
		if shape.size() < 3:
			continue
		for step: Array in BAND_STEPS:
			var inset := Geometry2D.offset_polygon(shape, -float(step[0]), Geometry2D.JOIN_ROUND)
			if inset.is_empty():
				continue
			st.loop(gen, WorldGridOverlay._ccw(inset[0]), BAND_HALF, Color(it[1], alpha * float(step[1])))
	return st.commit()


## Height of the flag's post.
const FLAG_HEIGHT := 2.6


## A wooden post with a pennant in the zone's color (base at the origin):
## marks where a building is planned.
static func make_flag(col: Color) -> Node3D:
	var root := Node3D.new()
	root.name = "Flag"
	var wood := StandardMaterial3D.new()
	wood.albedo_color = Color("5a3b1e")
	var post := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = Vector3(0.16, FLAG_HEIGHT, 0.16)
	post.mesh = box
	post.material_override = wood
	post.position.y = FLAG_HEIGHT * 0.5
	root.add_child(post)
	# Pennant: a flat triangle off the top of the post, seen from both sides.
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.add_vertex(Vector3(0.08, 2.55, 0.0))
	st.add_vertex(Vector3(0.08, 1.85, 0.0))
	st.add_vertex(Vector3(1.3, 2.2, 0.0))
	st.generate_normals()
	var flag := MeshInstance3D.new()
	flag.mesh = st.commit()
	var cloth := StandardMaterial3D.new()
	cloth.albedo_color = col
	cloth.cull_mode = BaseMaterial3D.CULL_DISABLED
	flag.material_override = cloth
	root.add_child(flag)
	return root


func _line_mat(col: Color, priority: int) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = LINE_SHADER
	m.render_priority = priority
	m.set_shader_parameter("line_color", col)
	m.set_shader_parameter("rest_mode", false)
	return m


func _instance(n: String, m: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = n
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	return mi
