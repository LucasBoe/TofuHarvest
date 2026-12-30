extends RefCounted
## The slip dug for a boatyard on a small river (the user, 2026-12-29: "Move
## them out and dig out where the boats go!"). Such a yard stands back on the
## bank instead of across the river (Village._fits_yard, meta "slip_water");
## its ground is levelled and its bays are dug down to the river while it is
## built, and the water comes in once it stands. Taken down, called off or
## destroyed, the ground is filled again.

const G := preload("res://scripts/core/village/building_gen.gd")
## Water in the slip (m), and how far its bed reaches past the bays under the
## piers either side.
const DEPTH := 0.75
const WIDER := 0.6
## The channel from the mouth to the river: so far, widening so much each
## side (room for a boat to turn).
const OUT := 3.4
const FLARE := 2.2
## The levelled ground lies this far under the yard's floor.
const UNDER := 0.1
## Dug by this share of the building work.
const DUG_BY := 0.5

var land: Land
## Yard -> {depths (raster index -> [as it was, dug]), k, rect, water
## (river raster index -> as it was)}.
var _digs := {}


func _init(p_land: Land) -> void:
	land = p_land


func clear() -> void:
	_digs.clear()


## Yard `b`'s ground dug as far as the work (`progress` 0..1) has come.
func dig(b: PlacedBuilding, progress: float) -> void:
	if not is_instance_valid(b.node) or not b.node.has_meta("slip_water"):
		return
	if not _digs.has(b):
		_digs[b] = _plan(b)
		_clear_plants(_digs[b])
	var k := clampf(progress / DUG_BY, 0.0, 1.0)
	var d: Dictionary = _digs[b]
	if k < 1.0 and k - float(d.k) < 0.12 or k == float(d.k):
		return
	d.k = k
	var h := land.generator.terrain_heights
	for i: int in d.depths:
		h[i] = lerpf(d.depths[i][0], d.depths[i][1], k)
	land.generator.terrain_heights = h
	land.ground_reshaped(d.rect)


## Yard `b` stands: the river comes in.
func flood(b: PlacedBuilding) -> void:
	dig(b, 1.0)
	if not _digs.has(b) or not (_digs[b].water as Dictionary).is_empty():
		return
	var d: Dictionary = _digs[b]
	d.water = land.generator.raise_water(d.pool, float(b.node.get_meta("slip_water")))
	land.water_reshaped(d.rect)


## Yard `b` is gone: its ground as it was.
func fill(b: PlacedBuilding) -> void:
	if not _digs.has(b):
		return
	var d: Dictionary = _digs[b]
	_digs.erase(b)
	var h := land.generator.terrain_heights
	for i: int in d.depths:
		h[i] = d.depths[i][0]
	land.generator.terrain_heights = h
	land.ground_reshaped(d.rect)
	if not (d.water as Dictionary).is_empty():
		land.generator.restore_water(d.water)
		land.water_reshaped(d.rect)


## What is to be dug for `b`: every raster point under it no higher than its
## floor, those in the slip and its channel down to the bed.
func _plan(b: PlacedBuilding) -> Dictionary:
	var gen := land.generator
	var node := b.node as MeshInstance3D
	var xf := node.global_transform
	var bay: Vector4 = node.mesh.get_meta("basin") # x from, x to, inner z, mouth z
	var sc := xf.basis.get_scale().x
	var at := func(x: float, z: float) -> Vector2:
		var w := xf * Vector3(x, 0.0, z)
		return Vector2(w.x, w.z)
	var wide := WIDER / sc
	var x0 := minf(bay.x, bay.y) - wide
	var x1 := maxf(bay.x, bay.y) + wide
	var out := bay.w - OUT / sc
	var flare := FLARE / sc
	var pool := PackedVector2Array([at.call(x0, bay.z + 0.3 / sc), at.call(x1, bay.z + 0.3 / sc),
		at.call(x1, bay.w), at.call(x1 + flare, out), at.call(x0 - flare, out), at.call(x0, bay.w)])
	var yard: PackedVector2Array = b.footprint
	var grown := Geometry2D.offset_polygon(yard, 0.4)
	if not grown.is_empty():
		yard = grown[0]
	var box := Rect2(pool[0], Vector2.ZERO)
	for q in pool:
		box = box.expand(q)
	for q in yard:
		box = box.expand(q)
	var bed := float(node.get_meta("slip_water")) - DEPTH
	var floor_y := node.global_position.y - UNDER
	var depths := {}
	var step := gen.terrain_step
	var c0 := ((box.position - gen.terrain_origin) / step).floor()
	var c1 := ((box.end - gen.terrain_origin) / step).ceil()
	for z in range(int(c0.y), int(c1.y) + 1):
		for x in range(int(c0.x), int(c1.x) + 1):
			if x < 0 or z < 0 or x >= gen.terrain_side or z >= gen.terrain_side:
				continue
			var p := gen.terrain_origin + Vector2(x, z) * step
			var i := z * gen.terrain_side + x
			var was := gen.terrain_heights[i]
			var to := was
			if Geometry2D.is_point_in_polygon(p, pool):
				to = minf(was, bed)
			elif Geometry2D.is_point_in_polygon(p, yard):
				to = minf(was, floor_y)
			if to < was - 0.005:
				depths[i] = [was, to]
	return {"depths": depths, "k": 0.0, "rect": box.grow(step * 2.0), "pool": pool, "water": {}}


## Grass, reeds and trees off the ground that sinks (they stand at the height
## it had).
func _clear_plants(d: Dictionary) -> void:
	var gen := land.generator
	var depths: Dictionary = d.depths
	land.clear_plants(d.rect, func(p: Vector2) -> bool:
		var g := ((p - gen.terrain_origin) / gen.terrain_step).floor()
		var i := int(g.y) * gen.terrain_side + int(g.x)
		for j: int in [i, i + 1, i + gen.terrain_side, i + gen.terrain_side + 1]:
			if depths.has(j) and float(depths[j][0]) - float(depths[j][1]) > 0.08:
				return true
		return false)
