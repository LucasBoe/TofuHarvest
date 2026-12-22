@tool
extends RefCounted
## Embedded boulders and fallen slabs with a broad face, chipped corners,
## and a beveled top. The shapes share the escarpment's stone material.

const SHADER := preload("res://shaders/highland_rock.gdshader")
const OUTLINE := [
	Vector2(-0.49, -0.30), Vector2(-0.31, -0.48), Vector2(0.31, -0.45),
	Vector2(0.49, -0.26), Vector2(0.44, 0.31), Vector2(0.25, 0.47),
	Vector2(-0.32, 0.37), Vector2(-0.46, 0.23),
]
const CHIP_OUTLINE := [
	Vector2(-0.49, -0.18), Vector2(-0.23, -0.42), Vector2(0.39, -0.26),
	Vector2(0.53, 0.05), Vector2(0.24, 0.37), Vector2(-0.38, 0.30),
]
## Three boulders and two pieces of scree. Width is the unit of scale.
const SIZE := [
	Vector3(1.0, 0.70, 0.80), Vector3(1.0, 0.36, 0.88), Vector3(0.95, 0.58, 1.0),
	Vector3(1.0, 0.4, 0.65), Vector3(0.9, 0.27, 1.0),
]

static var _meshes: Dictionary = {}
static var _material: ShaderMaterial


class Ledge:
	var origin: Vector3
	var front: Vector2
	var width: float
	var depth: float
	var crest: float
	var base := PackedVector3Array()
	var shoulder := PackedVector3Array()
	var crown := PackedVector3Array()
	var footprint := PackedVector2Array()
	var clearance := PackedVector2Array()
	var bounds: Rect2
	var cells := PackedInt32Array()


static func mesh(variant: int) -> ArrayMesh:
	if _meshes.has(variant):
		return _meshes[variant]
	var rng := RandomNumberGenerator.new()
	rng.seed = 7133 + variant
	var size: Vector3 = SIZE[variant]
	var base := PackedVector3Array()
	var shoulder := PackedVector3Array()
	var crown := PackedVector3Array()
	var tilt := Vector2(rng.randf_range(-0.26, 0.26), rng.randf_range(-0.24, 0.24))
	var lean := Vector2(rng.randf_range(-0.13, 0.13), rng.randf_range(-0.10, 0.10))
	for corner: Vector2 in OUTLINE:
		var p := corner + Vector2(rng.randf_range(-0.075, 0.075), rng.randf_range(-0.07, 0.07))
		var top := 0.92 + p.dot(tilt)
		var cap := p * rng.randf_range(0.61, 0.82) + lean
		var side := p * rng.randf_range(0.88, 1.04) + lean * 0.38
		base.append(Vector3(p.x, -0.37, p.y) * size)
		shoulder.append(Vector3(side.x, top - rng.randf_range(0.21, 0.40), side.y) * size)
		crown.append(Vector3(cap.x, top, cap.y) * size)

	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_material(stone_material())
	_join_rings(st, base, shoulder)
	_join_rings(st, shoulder, crown)
	for i in range(1, crown.size() - 1):
		_triangle(st, crown[0], crown[i], crown[i + 1])
		_triangle(st, base[0], base[i + 1], base[i])
	var result := st.commit()
	_meshes[variant] = result
	return result


## Blocks standing out of the cliffs, large and small, with bare wall between
## them. Neighbors share a rim but each has its own projection and facets.
static func build_ledges(parent: Node3D, gen: LandGenerator, reserved: Dictionary, material: ShaderMaterial) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = gen.settings.world_seed + 8171
	var unit := gen.settings.cell_size / 9.8
	var placed: Array[Ledge] = []
	var run_id := 0
	for c in gen.cells:
		if not (c.playable or c.rim) or c.terrain != Cell.Terrain.ROCKY or reserved.has(c.id):
			continue
		if c.cell_type != Buildings.CellType.NONE or c.height < 1.8 * unit or c.centroid.y > 0.0:
			continue
		if gen.cliff_footprints.has(c.id):
			continue
		if rng.randf() < 0.30:
			continue
		var big := rng.randf() < 0.42
		for attempt in 30:
			var p := c.centroid + Vector2(rng.randf_range(-4.3, 4.3), rng.randf_range(-4.3, 4.3)) * unit
			var seed := _ledge_shape(gen, p, (rng.randf_range(9.0, 12.5) if big else rng.randf_range(4.0, 7.6)) * unit, rng)
			if seed == null or not _fits_ledge(seed, gen, reserved, placed):
				continue
			var run: Array[Ledge] = [seed]
			for side: float in [-1.0, 1.0]:
				var tip := _extend_ledge(seed, side, gen, reserved, placed, run, rng)
				if tip != null:
					run.append(tip)
			for i in run.size():
				_add_ledge(parent, run[i], gen, material, run_id, i)
			placed.append_array(run)
			run_id += 1
			break
	if gen.settings.cliff_front != LandSettings.CliffFront.PLAIN:
		_add_front_chunks(parent, gen, reserved, material, placed)
	_reserve_road_edges(gen, placed)
	LandGenerator.HIGHLAND_CLIFFS.dress(parent, gen, material, load("res://scripts/core/land/highland_rocks.gd"))


## Walk along the rim, searching a short ways up and down the slope for a
## slab that meets the previous one at a visible seam.
static func _extend_ledge(tip: Ledge, side: float, gen: LandGenerator, reserved: Dictionary,
		placed: Array[Ledge], run: Array[Ledge], rng: RandomNumberGenerator) -> Ledge:
	var unit := gen.settings.cell_size / 9.8
	var across := Vector2(tip.front.y, -tip.front.x)
	var center := Vector2(tip.origin.x, tip.origin.z)
	for width: float in [rng.randf_range(3.6, 5.7) * unit, rng.randf_range(2.7, 3.9) * unit]:
		var next := center + across * side * (tip.width + width) * 0.41
		for offset: float in [0.0, -0.5, 0.5, -1.0, 1.0, -1.55, 1.55]:
			var slab := _ledge_shape(gen, next + tip.front * offset * unit, width, rng, tip)
			if slab == null or not _fits_ledge(slab, gen, reserved, placed):
				continue
			if Geometry2D.intersect_polygons(tip.footprint, slab.footprint).is_empty():
				continue
			if not _overlaps(run, slab, tip):
				return slab
	return null


## Wedge rising from the apron into the grassy rim. The nose and shoulders
## project independently, giving each slab a chipped, oblique silhouette.
static func _ledge_shape(gen: LandGenerator, p: Vector2, width: float,
		rng: RandomNumberGenerator, neighbor: Ledge = null) -> Ledge:
	var unit := gen.settings.cell_size / 9.8
	var span := 1.4 * unit
	var uphill := Vector2(gen.surface_at(p + Vector2(span, 0.0)) - gen.surface_at(p - Vector2(span, 0.0)),
		gen.surface_at(p + Vector2(0.0, span)) - gen.surface_at(p - Vector2(0.0, span))).normalized()
	# Snap the slab to the steep break, then project its exposed nose downhill.
	# The heel stays tucked under the upper bench.
	var edge := p
	var steepest := 0.0
	var probe := uphill * gen.terrain_step * 0.6
	for offset: float in [0.0, -0.55, 0.55, -1.10, 1.10, -1.65, 1.65]:
		var q := p + uphill * offset * unit
		var rise := gen.surface_at(q + probe) - gen.surface_at(q - probe)
		if rise > steepest:
			steepest = rise
			edge = q
	if steepest < 0.95 * unit:
		return null
	p = edge
	var top := gen.surface_at(p + uphill * 1.7 * unit)
	var foot := gen.surface_at(p - uphill * 1.6 * unit)
	if top - foot < (1.25 if neighbor else 1.65) * unit or foot < gen.settings.water_level + 0.55:
		return null
	var slab := Ledge.new()
	slab.width = width
	slab.front = -uphill
	slab.crest = minf(top + 0.28 * unit, foot + 11.0 * unit)
	var huge := width > 8.5 * unit
	if huge:
		slab.crest += rng.randf_range(0.5, 1.5) * unit
	if neighbor:
		if slab.front.dot(neighbor.front) < 0.45 or absf(slab.crest - neighbor.crest) > 1.65 * unit:
			return null
		slab.front = slab.front.lerp(neighbor.front, 0.66).normalized()
		slab.crest = lerpf(slab.crest, neighbor.crest, 0.36)
	elif slab.front.y < -0.10:
		return null
	slab.front = slab.front.rotated(rng.randf_range(-0.14, 0.14))
	slab.origin = Vector3(p.x, foot, p.y)
	var front := slab.front
	var across := Vector2(front.y, -front.x)
	slab.depth = rng.randf_range(2.6, 3.6) * unit * (1.5 if huge else 1.0)
	if neighbor:
		slab.depth = lerpf(slab.depth, neighbor.depth, 0.54)
	var depth := slab.depth
	var cant := rng.randf_range(-0.88, 0.88) * unit
	var outline := PackedVector2Array()
	var relief := 0.0
	for corner: Vector2 in OUTLINE:
		var x := corner.x + rng.randf_range(-0.058, 0.058)
		var z := corner.y + rng.randf_range(-0.06, 0.06)
		var projection := smoothstep(-0.37, 0.37, z)
		var root := p + across * x * width + front * (z * 0.91 + 0.28 + 0.20 * projection) * depth
		var brow := p + across * (x + 0.06) * width + front * (z + projection * 0.47) * depth
		var rim := p + across * (x * 0.90 - 0.04) * width + front * (z + projection * 0.36) * depth
		var roof := slab.crest + x * cant + rng.randf_range(-0.13, 0.13) * unit
		var ground := gen.surface_at(rim)
		# Bury the heel and taper the ends into the bank. Only the middle
		# of the nose rises into a full cliff face.
		var taper := smoothstep(0.50, 0.62, absf(x))
		var sink := maxf(smoothstep(-0.08, 0.42, -z), taper * 0.92)
		if sink > 0.3 and ground < slab.crest - 2.6 * unit:
			return null # no bench behind it to sink into: it would hang out like a sail
		roof = lerpf(roof, minf(roof, ground - 0.32 * unit), sink)
		relief = maxf(relief, roof - ground)
		var bottom := minf(gen.surface_at(root), roof) - 0.56 * unit
		slab.base.append(Vector3(root.x, bottom, root.y) - slab.origin)
		var shoulder := roof - rng.randf_range(0.26, 0.62) * unit
		shoulder = lerpf(shoulder, minf(shoulder, gen.surface_at(brow)), taper * 0.65)
		slab.shoulder.append(Vector3(brow.x, maxf(shoulder, bottom), brow.y) - slab.origin)
		slab.crown.append(Vector3(rim.x, roof, rim.y) - slab.origin)
		outline.append_array([root, brow, rim])
	if relief < 1.35 * unit:
		return null
	return slab if _set_footprint(slab, outline, gen) else null


static func _set_footprint(slab: Ledge, outline: PackedVector2Array, gen: LandGenerator) -> bool:
	slab.footprint = Geometry2D.convex_hull(outline)
	slab.footprint.remove_at(slab.footprint.size() - 1)
	var margin := Geometry2D.offset_polygon(slab.footprint, gen.settings.road_width * 0.5 + 0.40)
	if margin.is_empty():
		return false
	slab.clearance = margin[0]
	slab.bounds = _bounds(slab.clearance)
	return true


static func _fits_ledge(slab: Ledge, gen: LandGenerator, reserved: Dictionary,
		placed: Array[Ledge], touching: Ledge = null) -> bool:
	if _overlaps(placed, slab, touching):
		return false
	for p in slab.footprint:
		if gen.is_water(p) or LandGenerator.HIGHLAND_CLIFFS.near_ramp(gen, p, 0.6):
			return false
	for e: int in gen.roads:
		if not Geometry2D.intersect_polyline_with_polygon(gen.road_edge_line[e], slab.clearance).is_empty():
			return false
	# Store the same solid against every cell it covers. This lets a run
	# follow the terrain through a cell border while each cell's building
	# and vegetation checks still see the whole slab.
	var center := Vector2(slab.origin.x, slab.origin.z)
	for id in gen.query_sites(center, 3): # (none reaches farther than that)
		var c := gen.cells[id]
		if Geometry2D.intersect_polygons(c.outline, slab.footprint).is_empty():
			continue
		if not (c.playable or c.rim) or c.cell_type != Buildings.CellType.NONE or reserved.has(id):
			return false
		slab.cells.append(id)
	return not slab.cells.is_empty()


static func _overlaps(ledges: Array[Ledge], slab: Ledge, touching: Ledge = null) -> bool:
	for other in ledges:
		if other != touching and slab.bounds.intersects(other.bounds):
			if not Geometry2D.intersect_polygons(slab.footprint, other.footprint).is_empty():
				return true
	return false


static func _add_ledge(parent: Node3D, ledge: Ledge, gen: LandGenerator,
		material: ShaderMaterial, run: int, index: int) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_material(material)
	# Tell the shared terrain shader to shade the mesh's contact with the hillside.
	st.set_uv(Vector2(1.0, 0.0))
	var crest := -INF
	for v in ledge.crown:
		crest = maxf(crest, ledge.origin.y + v.y)
	st.set_uv2(Vector2(crest, 1.0))
	_add_ledge_faces(st, ledge, gen)
	if gen.settings.cliff_relief != LandSettings.CliffRelief.NONE:
		_add_crown_relief(st, ledge, gen, hash(Vector3i(gen.settings.world_seed, run, index)))
	_add_solid(st, parent, ledge, gen, "CliffSlab_%d_%d" % [run, index])


## With `gen`, the backs and the flanks that barely clear the meadow above
## are turf, like the top (terrain.gdshader reads UV.y).
static func _add_ledge_faces(st: SurfaceTool, ledge: Ledge, gen: LandGenerator = null) -> void:
	for rings: Array in [[ledge.base, ledge.shoulder], [ledge.shoulder, ledge.crown]]:
		for i in ledge.base.size():
			var j := (i + 1) % ledge.base.size()
			var quad: Array[Vector3] = [rings[0][i], rings[0][j], rings[1][j], rings[1][i]]
			if gen:
				st.set_uv(Vector2(1.0, 2.0 if _is_turf(quad, ledge, gen) else 0.0))
			_triangle(st, quad[0], quad[1], quad[2])
			_triangle(st, quad[0], quad[2], quad[3])
	if gen:
		st.set_uv(Vector2(1.0, 0.0))
	for i in range(1, ledge.crown.size() - 1):
		_triangle(st, ledge.crown[0], ledge.crown[i], ledge.crown[i + 1])
		_triangle(st, ledge.base[0], ledge.base[i + 1], ledge.base[i])


static func _is_turf(quad: Array[Vector3], ledge: Ledge, gen: LandGenerator) -> bool:
	var normal := (quad[2] - quad[0]).cross(quad[1] - quad[0]).normalized()
	var clear := 1.8 if Vector2(normal.x, normal.z).dot(ledge.front) < -0.25 else 1.0
	for v in quad:
		var at := ledge.origin + v
		if at.y - gen.surface_at(Vector2(at.x, at.z)) > clear:
			return false
	return true


## One loose stone in world space, into a mesh of many.
static func add_loose_rock(st: SurfaceTool, gen: LandGenerator, p: Vector2, yaw: float, size: Vector3,
		lean: float, rng: RandomNumberGenerator) -> void:
	var rock := _front_chunk_shape(gen, Vector3.ZERO, p, Vector2.from_angle(yaw), size, lean, rng)
	_add_ledge_faces(st, rock)


static func _add_solid(st: SurfaceTool, parent: Node3D, ledge: Ledge, gen: LandGenerator, label: String) -> void:
	var slab := MeshInstance3D.new()
	slab.name = label
	slab.mesh = st.commit()
	slab.position = ledge.origin
	slab.layers = Land.LAYER_TERRAIN
	parent.add_child(slab)
	gen.cliff_solids.append(ledge.footprint)
	var roof: Array[PackedVector3Array] = []
	_append_roof_triangles(roof, ledge.crown)
	var top := [ledge.bounds, ledge.origin, roof]
	var first := ((ledge.bounds.position - gen.terrain_origin) / gen.terrain_step).floor()
	var last := ((ledge.bounds.end - gen.terrain_origin) / gen.terrain_step).floor()
	for z in range(int(first.y), int(last.y) + 1):
		for x in range(int(first.x), int(last.x) + 1):
			gen.cliff_tops.get_or_add(z * gen.terrain_side + x, []).append(top)
	for id in ledge.cells:
		gen.cliff_footprints.get_or_add(id, []).append(ledge.footprint)


## Add occasional breaks in the front profile after all ordinary slabs
## have been placed. Only the supporting slab may overlap a rock cluster.
static func _add_front_chunks(parent: Node3D, gen: LandGenerator, reserved: Dictionary,
		material: ShaderMaterial, placed: Array[Ledge]) -> void:
	var mode := gen.settings.cliff_front
	var unit := gen.settings.cell_size / 9.8
	var centers := PackedVector2Array()
	var slab_count := placed.size()
	var rng := RandomNumberGenerator.new()
	for i in slab_count:
		rng.seed = hash(Vector2i(gen.settings.world_seed + 21941, i))
		if rng.randf() > 0.41:
			continue
		var ledge := placed[i]
		var across := Vector2(ledge.front.y, -ledge.front.x)
		var toe := 0.0
		for vertex in ledge.base:
			toe = maxf(toe, Vector2(vertex.x, vertex.z).dot(ledge.front))
		var center := Vector2(ledge.origin.x, ledge.origin.z)
		var p := center + ledge.front * (toe + 0.91 * unit) + across * rng.randf_range(-0.15, 0.15) * ledge.width
		if _front_chunk_near(centers, p, 8.6 * unit) or gen.is_water(p):
			continue
		var origin := Vector3(p.x, gen.surface_at(p), p.y)
		var size := Vector3(2.84, 3.70, 3.28)
		var lean := -0.39
		if mode == LandSettings.CliffFront.FALLEN_BLOCKS:
			size = Vector3(4.30, 2.12, 4.12)
			lean = 0.64
		elif mode == LandSettings.CliffFront.SPLIT_PAIRS:
			size = Vector3(2.92, 3.02, 3.20)
			lean = -0.23
		var scale := unit * rng.randf_range(0.82, 1.16)
		var front := ledge.front.rotated(rng.randf_range(-0.32, 0.32))
		var primary := _front_chunk_shape(gen, origin, p, front, size * scale, lean * unit, rng)
		var parts: Array[Ledge] = [primary]
		var outline := primary.footprint.duplicate()
		if mode == LandSettings.CliffFront.SPLIT_PAIRS:
			var side := rng.randf_range(1.64, 1.89) * (-1.0 if rng.randf() < 0.5 else 1.0)
			var offset := (across * side + ledge.front * 1.13) * scale
			var chip := _front_chunk_shape(gen, origin, p + offset, front.rotated(side * 0.27),
				Vector3(1.98, 1.68, 2.11) * scale, 0.24 * unit, rng)
			parts.append(chip)
			outline.append_array(chip.footprint)
		if not _set_footprint(primary, outline, gen) or not _fits_ledge(primary, gen, reserved, placed, ledge):
			continue
		if Geometry2D.intersect_polygons(ledge.footprint, primary.footprint).is_empty():
			continue
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		st.set_material(material)
		st.set_uv(Vector2(1.0, 0.0))
		for piece in parts:
			_add_ledge_faces(st, piece)
		_add_solid(st, parent, primary, gen, "CliffFront_%d" % i)
		placed.append(primary)
		centers.append(p)


static func _front_chunk_shape(gen: LandGenerator, origin: Vector3, p: Vector2, front: Vector2,
		size: Vector3, lean: float, rng: RandomNumberGenerator) -> Ledge:
	var across := Vector2(front.y, -front.x)
	var tilt := Vector2(rng.randf_range(-0.40, 0.41), rng.randf_range(-0.29, 0.30))
	var rock := Ledge.new()
	rock.origin = origin
	var ground := gen.surface_at(p)
	for corner: Vector2 in OUTLINE:
		var at := corner + Vector2(rng.randf_range(-0.06, 0.06), rng.randf_range(-0.065, 0.065))
		var offset := across * at.x * size.x + front * at.y * size.z
		var base := p + offset
		var bottom := gen.surface_at(base) - 0.24 * size.y
		var top := maxf(ground + size.y * (0.90 + at.dot(tilt)), bottom + 0.32 * size.y)
		var shoulder := p + offset * 0.93 + front * lean * 0.66
		var cap := p + offset * rng.randf_range(0.65, 0.85) + front * lean
		rock.base.append(Vector3(base.x, bottom, base.y) - origin)
		rock.shoulder.append(Vector3(shoulder.x, top - size.y * rng.randf_range(0.16, 0.29), shoulder.y) - origin)
		rock.crown.append(Vector3(cap.x, top, cap.y) - origin)
		rock.footprint.append_array([base, shoulder, cap])
	return rock


static func _front_chunk_near(centers: PackedVector2Array, p: Vector2, radius: float) -> bool:
	for center in centers:
		if center.distance_squared_to(p) < radius * radius:
			return true
	return false


## Fractures and exposed beds along a crown. Each outline fits
## inside one of the original top triangles, with its base below that plane.
static func _add_crown_relief(st: SurfaceTool, ledge: Ledge, gen: LandGenerator, seed: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed
	var unit := gen.settings.cell_size / 9.8
	var placement := gen.settings.cliff_relief
	var extra_splinters := placement in [LandSettings.CliffRelief.SHEETS_SCATTERED,
		LandSettings.CliffRelief.SHEETS_RIM, LandSettings.CliffRelief.SHEETS_CLUSTERED]
	var mode := LandSettings.CliffRelief.SHEETS if extra_splinters else placement
	var roof: Array[PackedVector3Array] = []
	if extra_splinters:
		_append_roof_triangles(roof, ledge.crown)
	var remaining := rng.randi_range(1, 3)
	var spread_range := Vector2(0.49, 0.75)
	var height_range := Vector2(0.13, 0.33)
	var max_span := 2.15 * unit
	match mode:
		LandSettings.CliffRelief.SHEETS:
			remaining = mini(remaining, 2)
			spread_range = Vector2(0.85, 0.96)
			height_range = Vector2(0.22, 0.36)
			max_span = 3.8 * unit
		LandSettings.CliffRelief.RIBS:
			spread_range = Vector2(0.73, 0.91)
			height_range = Vector2(0.58, 0.91)
			max_span = 3.5 * unit
		LandSettings.CliffRelief.STEPS:
			remaining = mini(remaining, 2)
			spread_range = Vector2(0.80, 0.94)
			height_range = Vector2(0.52, 0.80)
			max_span = 3.5 * unit
	var face_count := ledge.crown.size() - 2
	var start := rng.randi_range(0, face_count - 1)
	for offset in face_count:
		var i := 1 + (start + offset) % face_count
		var a := ledge.crown[0]
		var b := ledge.crown[i]
		var c := ledge.crown[i + 1]
		var normal := (c - a).cross(b - a)
		if normal.y < 0.9 * unit * unit or normal.normalized().y < 0.74:
			continue
		var center := (a + b + c) / 3.0
		var world := ledge.origin + center
		if world.y < gen.surface_at(Vector2(world.x, world.z)) + 0.12 * unit:
			continue
		var corners: Array[Vector3] = [a, b, c]
		var edge := 0
		for j in range(1, 3):
			if corners[j].distance_squared_to(corners[(j + 1) % 3]) > corners[edge].distance_squared_to(corners[(edge + 1) % 3]):
				edge = j
		var span := corners[edge].distance_to(corners[(edge + 1) % 3])
		var spread := minf(rng.randf_range(spread_range.x, spread_range.y), max_span / span)
		var height := rng.randf_range(height_range.x, height_range.y) * unit
		var axis_a := center.lerp(corners[edge], spread * 0.90)
		var axis_b := center.lerp(corners[(edge + 1) % 3], spread * 0.90)
		var cap := _add_crown_piece(st, corners, center, axis_a, axis_b, spread, height, unit, mode, rng)
		if extra_splinters:
			_append_roof_triangles(roof, cap)
		remaining -= 1
		if remaining == 0:
			break
	if extra_splinters:
		_scatter_crown_splinters(st, ledge, gen, roof, rng)


static func _add_crown_piece(st: SurfaceTool, corners: Array[Vector3], center: Vector3,
		axis_a: Vector3, axis_b: Vector3, spread: float, height: float, unit: float,
		mode: LandSettings.CliffRelief, rng: RandomNumberGenerator) -> PackedVector3Array:
	var base := PackedVector3Array()
	var cap := PackedVector3Array()
	var shelf := PackedVector3Array()
	var inner := PackedVector3Array()
	for j in corners.size():
		for k in [(j + 2) % 3, (j + 1) % 3]:
			var clipped := corners[j].lerp(corners[k], rng.randf_range(0.18, 0.33))
			var p := center.lerp(clipped, spread)
			var lift := height * rng.randf_range(0.65, 1.16)
			var bevel := 0.18
			match mode:
				LandSettings.CliffRelief.SHEETS:
					bevel = 0.08
					lift = lerpf(lift, height, 0.72)
				LandSettings.CliffRelief.RIBS:
					var spine := Geometry3D.get_closest_point_to_segment(p, axis_a, axis_b)
					p = p.lerp(spine, 0.65)
					bevel = 0.27
					lift *= lerpf(0.56, 1.14, spine.distance_to(axis_a) / axis_a.distance_to(axis_b))
				LandSettings.CliffRelief.STEPS:
					var landing := center.lerp(axis_b, 0.36)
					var rise := Vector3.UP * height * 0.42
					shelf.append(p.lerp(center, 0.08) + rise)
					inner.append(p.lerp(landing, 0.43) + rise)
					cap.append(p.lerp(landing, 0.53) + Vector3.UP * lift)
			base.append(p - Vector3.UP * 0.09 * unit)
			if mode != LandSettings.CliffRelief.STEPS:
				cap.append(p.lerp(center, bevel) + Vector3.UP * lift)
	if mode == LandSettings.CliffRelief.STEPS:
		_join_rings(st, base, shelf)
		_join_rings(st, shelf, inner)
		_join_rings(st, inner, cap)
	else:
		_join_rings(st, base, cap)
	for j in range(1, cap.size() - 1):
		_triangle(st, cap[0], cap[j], cap[j + 1])
	return cap


static func _append_roof_triangles(roof: Array[PackedVector3Array], ring: PackedVector3Array) -> void:
	for i in range(1, ring.size() - 1):
		roof.append(PackedVector3Array([ring[0], ring[i], ring[i + 1]]))


## Scatter chips on the exposed crown and the raised sheets. Sample the
## visible roof at each corner so the chips also sit flush on sloped caps.
static func _scatter_crown_splinters(st: SurfaceTool, ledge: Ledge, gen: LandGenerator,
		roof: Array[PackedVector3Array], rng: RandomNumberGenerator) -> void:
	var mode := gen.settings.cliff_relief
	var clustered := mode == LandSettings.CliffRelief.SHEETS_CLUSTERED
	var unit := gen.settings.cell_size / 9.8
	var count := rng.randi_range(3, 5)
	if clustered:
		if rng.randf() < 0.22:
			return
		count = rng.randi_range(7, 9)
	var across := Vector2(ledge.front.y, -ledge.front.x)
	var crown := PackedVector2Array()
	var ray_y := -INF
	for vertex in ledge.crown:
		var xz := Vector2(vertex.x, vertex.z)
		crown.append(Vector2(xz.dot(across), xz.dot(ledge.front)))
		ray_y = maxf(ray_y, vertex.y)
	ray_y += unit
	var bounds := _bounds(crown)
	# Entries store a local XZ center and the radius reserved for its chip.
	var placed := PackedVector3Array()
	var pocket := Vector2.ZERO
	st.set_uv(Vector2(1.0, 1.0))
	for attempt in count * 14:
		var uv := Vector2(rng.randf(), rng.randf())
		if mode == LandSettings.CliffRelief.SHEETS_RIM:
			uv.y = lerpf(0.54, 1.0, uv.y)
		var box_point := bounds.position + bounds.size * uv
		var p := across * box_point.x + ledge.front * box_point.y
		if clustered and not placed.is_empty():
			p = pocket + Vector2.from_angle(uv.x * TAU) * sqrt(uv.y) * 1.45 * unit
		var y := _crown_height(roof, p, ray_y)
		var world := ledge.origin + Vector3(p.x, y, p.y)
		if y == -INF or world.y < gen.surface_at(Vector2(world.x, world.z)) + 0.11 * unit:
			continue
		var size := rng.randf_range(0.36, 0.87) * unit
		var radius := size * 0.55
		if _splinter_overlaps(placed, p, radius):
			continue
		var angle := rng.randf() * TAU
		var height := rng.randf_range(0.13, 0.32) * unit
		var base := PackedVector3Array()
		var cap := PackedVector3Array()
		for corner: Vector2 in CHIP_OUTLINE:
			var offset := (corner * Vector2(size, size * 0.74)).rotated(angle)
			var at := p + offset
			var bottom := _crown_height(roof, at, ray_y)
			if absf(bottom - y) > 0.24 * unit:
				break
			base.append(Vector3(at.x, bottom - 0.09 * unit, at.y))
			var top := p + offset * 0.78
			cap.append(Vector3(top.x, lerpf(bottom, y, 0.22) + height * rng.randf_range(0.62, 1.12), top.y))
		if base.size() != CHIP_OUTLINE.size():
			continue
		_join_rings(st, base, cap)
		for j in range(1, cap.size() - 1):
			_triangle(st, cap[0], cap[j], cap[j + 1])
		if placed.is_empty():
			pocket = p
		placed.append(Vector3(p.x, radius, p.y))
		if placed.size() == count:
			break


static func _crown_height(roof: Array[PackedVector3Array], p: Vector2, ray_y: float) -> float:
	var ray := Vector3(p.x, ray_y, p.y)
	var highest := -INF
	for triangle in roof:
		var hit: Variant = Geometry3D.ray_intersects_triangle(ray, Vector3.DOWN, triangle[0], triangle[1], triangle[2])
		if hit != null:
			highest = maxf(highest, hit.y)
	return highest


static func _splinter_overlaps(placed: PackedVector3Array, p: Vector2, radius: float) -> bool:
	for chip in placed:
		var clear := chip.y + radius
		if p.distance_squared_to(Vector2(chip.x, chip.z)) < clear * clear:
			return true
	return false


## Roads can use the gaps between runs. Existing crossings were ruled out
## during placement, so only edges for new roads can be closed here.
static func _reserve_road_edges(gen: LandGenerator, ledges: Array[Ledge]) -> void:
	for e in gen.road_edge_line.size():
		if gen.roads.has(e):
			continue
		var line := gen.road_edge_line[e]
		var bounds := _bounds(line)
		for ledge in ledges:
			if not bounds.intersects(ledge.bounds, true):
				continue
			if not Geometry2D.intersect_polyline_with_polygon(line, ledge.clearance).is_empty():
				gen.road_edge_cost[e] = INF
				break


static func _bounds(points: PackedVector2Array) -> Rect2:
	var rect := Rect2(points[0], Vector2.ZERO)
	for p in points:
		rect = rect.expand(p)
	return rect


## Clockwise faces around two rings, with normals flat across each facet.
static func _join_rings(st: SurfaceTool, lower: PackedVector3Array, upper: PackedVector3Array) -> void:
	for i in lower.size():
		var j := (i + 1) % lower.size()
		_triangle(st, lower[i], lower[j], upper[j])
		_triangle(st, lower[i], upper[j], upper[i])


static func stone_material() -> ShaderMaterial:
	if _material == null:
		_material = ShaderMaterial.new()
		_material.shader = SHADER
		_material.set_shader_parameter("fbm_tex", FbmTexture.texture())
	return _material


static func _triangle(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3) -> void:
	st.set_normal((c - a).cross(b - a).normalized())
	st.add_vertex(a)
	st.add_vertex(b)
	st.add_vertex(c)
