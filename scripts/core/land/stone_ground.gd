extends Node3D
## Where the rock comes up to the surface: low boulders on pale grit that runs
## out into light, dry earth. Only there can a quarry be dug (the user,
## 2026-12-30: "how we visualize a spot a pit can be dug"; picked from
## rendered sheets) - each lies exactly where the quarry fits
## (Cell.stone_at, looked at by Zones), some close to every village's fire.
##   spread(gen, village, barred)   finds the places on a new map, clears them
##   build(boulders)                draws them (Vegetation.boulders: walked round)
##   site_started(b)                its builders take the rocks away
##   building_added / _removed(b)   the bare ground goes under it, and is back
## The gatherers' loose stones (Vegetation.STONE) are smaller, and lie anywhere.

const BED_SHADER := preload("res://shaders/stone_ground.gdshader")
const HIGHLAND_ROCKS := preload("res://scripts/core/land/highland_rocks.gd")

## Near each village's fire: this many, within HOME_REACH cells of it (inside
## the first workshops' range, BuildRange) but not among its houses (HOME_OFF),
## HOME_APART cells apart. With none
## that near, the nearest one there is.
const HOME := 2
const HOME_REACH := 2.7
const HOME_OFF := 1.2
const HOME_APART := 1.6
## Out in the land: one for every so many cells it could lie in, and how far
## apart (cells).
const CELLS_PER_SPOT := 11
const APART := 2.6
const GROUND := [Cell.Terrain.MEADOW, Cell.Terrain.FLOWERS, Cell.Terrain.LUSH_FOREST, Cell.Terrain.FOREST]
## Kept clear of trees (m), and the most the ground may rise or fall over it.
const CLEAR := 4.2
## Trees also stand back on the side the camera looks from (yaw 0): this far
## out (m), round a spot this wide.
const VIEW := Vector2(5.0, 4.4)
const STEEP := 0.9
## How wide the bare ground lies (m, about), and over how much its mesh.
const WIDE := 2.7
const SIDE := 6.5
const STEPS := 24
## The rocks round its middle: x, z (m), shape (HIGHLAND_ROCKS.mesh), size, turn.
const ROCKS := [[-1.2, -1.1, 0, 1.3, 0.2], [0.5, -1.3, 1, 1.5, -0.2], [1.5, -0.1, 2, 1.0, 0.9],
	[-0.3, 0.3, 1, 1.1, 1.7], [-1.9, 0.1, 2, 0.8, 0.4]]
const SUNK := 0.12
## A building this close (m) to its middle stands on it.
const UNDER := 2.6
const FADE_TIME := 1.6

var fader: InstanceFader
## [{cell, at: Vector3(x, z, yaw) where the quarry goes, bed: MeshInstance3D}]
var spots: Array[Dictionary] = []
var _gen: LandGenerator
var _barred: Callable
var _none := {} # cells looked at in vain (_lay)
static var _rock_mat: ShaderMaterial


func spread(gen: LandGenerator, village: Village, barred: Callable) -> void:
	_gen = gen
	_barred = barred
	_none.clear()
	spots.clear()
	for c in gen.cells:
		c.stone_at = Vector3.INF
	var open: Array[Cell] = []
	for c in gen.cells:
		if c.playable and not c.rim and not c.deck and not c.kept and not c.rock and GROUND.has(c.terrain) \
				and c.cell_type == Buildings.CellType.NONE and c.buildings.is_empty() \
				and not village.foreign(c.id) and c.id != village.hearth_cell and not barred.call(c.centroid):
			open.append(c)
	var s := gen.settings.cell_size
	var homes := PackedVector2Array([village.fire_pos])
	for pl: Dictionary in village.places:
		homes.append(pl.center)
	for home in homes:
		var near := open.duplicate()
		# (Open ground first; by a river, in a forest or right by the fire only
		# if there is nothing better.)
		var far := func(c: Cell) -> float:
			var d := c.centroid.distance_to(home)
			var dark := c.terrain == Cell.Terrain.FOREST
			return d + (s if c.has_river else 0.0) + (s * 0.6 if dark else 0.0) + (s * 3.0 if d < HOME_OFF * s else 0.0)
		near.sort_custom(func(a: Cell, b: Cell) -> bool: return far.call(a) < far.call(b))
		var n := spots.filter(func(sp: Dictionary) -> bool: return _mid(sp).distance_to(home) < HOME_REACH * s).size()
		for c: Cell in near:
			if n >= HOME:
				break
			var d := c.centroid.distance_to(home)
			if n > 0 and (d > HOME_REACH * s or d < HOME_OFF * s):
				continue
			if _nearest(c.centroid) > HOME_APART * s and _lay(village, c):
				n += 1
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([gen.settings.world_seed, "stone ground"])
	var wild := open.filter(func(c: Cell) -> bool: return not c.has_river)
	for i in roundi(float(wild.size()) / CELLS_PER_SPOT):
		for attempt in 12:
			var c: Cell = wild[rng.randi() % wild.size()]
			if _nearest(c.centroid) > APART * s and _lay(village, c):
				break


## One in cell c where a quarry fits, on fairly level ground clear of what
## else has its own clearing there (a nest, a camp). False: none does.
func _lay(village: Village, c: Cell) -> bool:
	if _none.has(c.id):
		return false
	var known := village.knows_slots(c, Buildings.CellType.SETTLEMENT)
	var got := Vector3.INF
	for free in village.free_slots(c, Buildings.CellType.SETTLEMENT):
		var p := Vector2(free.x, free.y)
		var taken := village.clear_spots.any(func(cs: Array) -> bool:
			return p.distance_to(cs[0]) < float(cs[1]) + 2.4)
		if taken or _barred.call(p) or not _level(p):
			continue
		got = village.fit_near(c.id, "quarry", free)
		if got != Vector3.INF:
			break
	if not known:
		village.forget_slots(c) # (searched again once the map is all there)
	if got == Vector3.INF:
		_none[c.id] = true
		return false
	c.stone_at = got
	spots.append({"cell": c.id, "at": got})
	village.clear_spots.append([Vector2(got.x, got.y), CLEAR])
	village.clear_spots.append([Vector2(got.x, got.y + VIEW.x), VIEW.y])
	return true


func _level(p: Vector2) -> bool:
	var lo := INF
	var hi := -INF
	for k in 8:
		var h := _gen.surface_at(p + Vector2.from_angle(TAU * k / 8.0) * 2.3)
		lo = minf(lo, h)
		hi = maxf(hi, h)
	return hi - lo < STEEP


static func _mid(sp: Dictionary) -> Vector2:
	return Vector2(sp.at.x, sp.at.y)


func _nearest(p: Vector2) -> float:
	var best := INF
	for sp in spots:
		best = minf(best, _mid(sp).distance_to(p))
	return best


func build(boulders: Boulders) -> void:
	for n in get_children():
		remove_child(n)
		n.queue_free()
	var by_shape := {}
	for i in spots.size():
		var sp := spots[i]
		var p := _mid(sp)
		var rng := RandomNumberGenerator.new()
		rng.seed = hash([_gen.settings.world_seed, "rocks", sp.cell])
		var turn := rng.randf_range(-0.5, 0.5)
		var side := -1.0 if rng.randf() < 0.5 else 1.0
		for r: Array in ROCKS:
			var q := p + Vector2(float(r[0]) * side, r[1]).rotated(turn)
			var size: float = r[3] * rng.randf_range(0.88, 1.12)
			(by_shape.get_or_add(r[2], []) as Array).append(Transform3D(
				Basis(Vector3.UP, float(r[4]) * side - turn).scaled_local(Vector3(size, size * 0.95, size)),
				Vector3(q.x, _gen.surface_at(q) - SUNK, q.y)))
		sp.bed = _bed(p, rng.randf())
	for shape: int in by_shape:
		var rocks: Array = by_shape[shape]
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = HIGHLAND_ROCKS.mesh(shape)
		mm.instance_count = rocks.size()
		for i in rocks.size():
			mm.set_instance_transform(i, rocks[i])
		var mmi := MultiMeshInstance3D.new()
		mmi.name = "Rocks_%d" % shape
		mmi.multimesh = mm
		mmi.material_override = _rock_material()
		mmi.layers = Land.LAYER_PROPS
		add_child(mmi)
		boulders.add(mm, rocks)
		if fader != null:
			fader.watched[mm] = true


## The bare ground round p, laid over the terrain. `earthy` 0 .. 1: how far
## the earth comes in over the grit.
func _bed(p: Vector2, earthy: float) -> MeshInstance3D:
	var verts := PackedVector3Array()
	var normals := PackedVector3Array()
	var tris := PackedInt32Array()
	var step := SIDE / STEPS
	for z in STEPS + 1:
		for x in STEPS + 1:
			var q := p + Vector2(x, z) * step - Vector2.ONE * SIDE * 0.5
			verts.append(Vector3(q.x, _gen.surface_at(q) + 0.05, q.y))
			normals.append(Vector3(_gen.surface_at(q - Vector2(step, 0.0)) - _gen.surface_at(q + Vector2(step, 0.0)),
				step * 2.0, _gen.surface_at(q - Vector2(0.0, step)) - _gen.surface_at(q + Vector2(0.0, step))).normalized())
			if x < STEPS and z < STEPS:
				var i := z * (STEPS + 1) + x
				tris.append_array([i, i + 1, i + STEPS + 2, i, i + STEPS + 2, i + STEPS + 1])
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_INDEX] = tris
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	var mat := ShaderMaterial.new()
	mat.shader = BED_SHADER
	mat.set_shader_parameter("fbm_tex", FbmTexture.texture())
	mat.set_shader_parameter("mid", p)
	mat.set_shader_parameter("wide", WIDE)
	mat.set_shader_parameter("earthy", earthy)
	mat.set_shader_parameter("shown", 1.0)
	var mi := MeshInstance3D.new()
	mi.name = "Bed"
	mi.mesh = mesh
	mi.material_override = mat
	mi.layers = Land.LAYER_TERRAIN
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	return mi


static func _rock_material() -> ShaderMaterial:
	if _rock_mat == null:
		_rock_mat = ShaderMaterial.new()
		_rock_mat.shader = Vegetation.STONE_SHADER
		_rock_mat.set_shader_parameter("fbm_tex", FbmTexture.texture())
		_rock_mat.set_shader_parameter("sunk", SUNK)
		_rock_mat.set_shader_parameter("mossy", 0.14)
	return _rock_mat


## The one building b stands on ({}: none).
func _under(b: PlacedBuilding) -> Dictionary:
	var at := Vector2(b.node.global_position.x, b.node.global_position.z)
	for sp in spots:
		if _mid(sp).distance_to(at) < UNDER:
			return sp
	return {}


func site_started(b: PlacedBuilding) -> void:
	if fader == null or b.footprint.size() < 3:
		return
	var from := Vector2(b.node.global_position.x, b.node.global_position.z)
	var on := _under(b)
	var grown := Geometry2D.offset_polygon(b.footprint, 0.9)
	var area := Rect2(from, Vector2.ZERO).grow(CLEAR * 2.0)
	for it: Array in fader.scan(self, area):
		var p: Vector2 = it[2]
		# (All of its rocks for a quarry, else those in the way.)
		if (b.def_id == "quarry" and not on.is_empty() and p.distance_to(_mid(on)) < CLEAR) \
				or (not grown.is_empty() and Geometry2D.is_point_in_polygon(p, grown[0])):
			fader.fade(it[0], it[1], p.distance_to(from) * 0.25, InstanceFader.SINK, from)


func building_added(b: PlacedBuilding) -> void:
	_show_bed(_under(b), 0.0)


func building_removed(b: PlacedBuilding) -> void:
	_show_bed(_under(b), 1.0)


func _show_bed(sp: Dictionary, to: float) -> void:
	if sp.is_empty() or not is_instance_valid(sp.get("bed")):
		return
	var bed: MeshInstance3D = sp.bed
	bed.visible = true
	var t := bed.create_tween()
	t.tween_property(bed.material_override, "shader_parameter/shown", to, FADE_TIME)
	if to <= 0.0:
		t.tween_callback(bed.hide)
