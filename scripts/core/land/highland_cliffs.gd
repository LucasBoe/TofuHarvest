extends RefCounted
## The cliffs of the Splintered Bog (ROCKY_HIGHLANDS): whole cells are lifted,
## so the walls run along the cell borders; a few chains of cells are ways up
## (ramps); rubble lies at the walls' foot.

## From the map toward the viewer (the camera's fixed heading).
const TO_CAMERA := Vector2(0.5, 0.866)
## A climb higher than this takes two cells.
const LONG_CLIMB := 4.0
## A way up reaches this far past its cells, so the roads on their borders climb too.
const RAMP_VERGE := 1.5
## A jump in the lift this high between two raster points is a wall.
const WALL_JUMP := 0.9
## How far its top and foot stand apart, as a share of the raster's own distance.
const WALL_LEAN := 0.15
## The lift is averaged over these, in raster steps (LandGenerator._highland_shelves).
const LIFT_SAMPLES: Array[Vector2] = [Vector2.ZERO, Vector2(0.42, 0.18), Vector2(-0.42, -0.18), Vector2(-0.18, 0.42), Vector2(0.18, -0.42)]


## A way up over whole cells, from the cell below it to the one above it.
class Ramp:
	var cells := PackedInt32Array()
	var from := -1
	var to := -1
	var low := 0.0
	var high := 0.0
	var zone := PackedVector2Array()
	var bounds: Rect2
	## The trail worn into it.
	var line := PackedVector2Array()


# --- Heights ---

## How high each cell is lifted.
static func lift_cells(gen: LandGenerator) -> PackedFloat32Array:
	var levels := PackedInt32Array()
	for c in gen.cells:
		levels.append(level_at(gen, c.centroid))
	levels = _settle(gen, levels)
	var out := PackedFloat32Array()
	for l in levels:
		out.append(_lift(gen, l))
	return out


static func _lift(gen: LandGenerator, level: int) -> float:
	return [0.0, gen.settings.high_lift.x, gen.settings.high_lift.y][level]


## 0 in the lowland, 1 on the plateau, 2 on the higher rock (as laid out).
static func level_at(gen: LandGenerator, p: Vector2) -> int:
	var q := p / gen.settings.cell_size
	for l: int in [2, 1]:
		for shape: PackedVector2Array in (gen.settings.high_rock if l == 2 else gen.settings.high_ground):
			if Geometry2D.is_point_in_polygon(q, shape):
				return l
	return 0


## A cell mostly among others of one level joins them: no lone notches.
static func _settle(gen: LandGenerator, levels: PackedInt32Array) -> PackedInt32Array:
	for pass_i in 2:
		var was := levels.duplicate()
		for c in gen.cells:
			var count := [0, 0, 0]
			for o in c.neighbors:
				count[was[o]] += 1
			for l in 3:
				if l != was[c.id] and count[l] * 3 >= c.neighbors.size() * 2:
					levels[c.id] = l
	return levels


## The lift at p: its cell's, or rising along a way up.
static func lift_at(gen: LandGenerator, p: Vector2) -> float:
	if not gen.lift_known.is_empty():
		var g := ((p - gen.terrain_origin) / gen.terrain_step).round()
		if g.x >= 0.0 and g.y >= 0.0 and g.x < gen.terrain_side and g.y < gen.terrain_side:
			var known := gen.lift_known[int(g.y) * gen.terrain_side + int(g.x)]
			if known >= 0.0:
				return known
			if known == -1.0: # (no way up near: just the cell's)
				var at := (p - gen._cell_origin) / gen._cell_step
				if at.x >= 0.0 and at.y >= 0.0 and at.x < gen._cell_side and at.y < gen._cell_side:
					var sure := gen._cell_raster[int(at.y) * gen._cell_side + int(at.x)]
					if sure >= 0:
						return gen.cell_lift[sure]
				var near := gen.cell_at(p)
				return gen.cell_lift[near] if near >= 0 else _lift(gen, level_at(gen, p))
	var id := gen.cell_at(p)
	if id < 0:
		return _lift(gen, level_at(gen, p))
	for r: Ramp in gen.cliff_ramps:
		if id == r.from or id == r.to or not r.bounds.has_point(p) or not Geometry2D.is_point_in_polygon(p, r.zone):
			continue
		var below := _edge_distance(gen.cells[r.from].outline, p)
		var above := _edge_distance(gen.cells[r.to].outline, p)
		return lerpf(r.low, r.high, below / maxf(below + above, 0.01))
	return gen.cell_lift[id]


## Fills gen.lift_known: the lift by raster point, each standing for the square
## round it, or -1 where a line the lift may change at runs through that
## square (borders between cells of other lifts, the laid-out shapes, and the
## ends of the cells), -2 at a way up. Between them it is the same all over.
static func know_lifts(gen: LandGenerator) -> void:
	gen.lift_known = PackedFloat32Array()
	var side := gen.terrain_side
	var step := gen.terrain_step
	var corner := gen.terrain_origin - Vector2(0.5, 0.5) * step
	var marks := PackedByteArray()
	marks.resize(side * side)
	for c in gen.cells:
		var n := c.outline.size()
		for k in n:
			var o := c.outline_labels[k]
			if o < 0 or gen.cell_lift[o] != gen.cell_lift[c.id]:
				LandGenerator.mark_line(marks, side, (c.outline[k] - corner) / step, (c.outline[(k + 1) % n] - corner) / step)
	var size := gen.settings.cell_size
	for shape: PackedVector2Array in gen.settings.high_ground + gen.settings.high_rock:
		for k in shape.size():
			LandGenerator.mark_line(marks, side, (shape[k] * size - corner) / step, (shape[(k + 1) % shape.size()] * size - corner) / step)
	# Out past the cells cell_at gives up bucket by bucket.
	var inner := gen._outer_radius_cells() * size - size * 2.0
	for key: Vector2i in gen._near_sites:
		var box := Rect2(Vector2(key) * gen.grid_size, Vector2.ONE * gen.grid_size)
		var far := maxf(absf(box.position.x), absf(box.end.x))
		if Vector2(far, maxf(absf(box.position.y), absf(box.end.y))).length() < inner:
			continue
		var a := (box.position - corner) / step
		var b := (box.end - corner) / step
		for line: Array in [[a, Vector2(b.x, a.y)], [a, Vector2(a.x, b.y)], [b, Vector2(b.x, a.y)], [b, Vector2(a.x, b.y)]]:
			LandGenerator.mark_line(marks, side, line[0], line[1])
	for r: Ramp in gen.cliff_ramps:
		var lo := ((r.bounds.position - corner) / step).floor()
		var hi := ((r.bounds.end - corner) / step).floor()
		for z in range(maxi(int(lo.y) - 1, 0), mini(int(hi.y) + 1, side - 1) + 1):
			for x in range(maxi(int(lo.x) - 1, 0), mini(int(hi.x) + 1, side - 1) + 1):
				marks[z * side + x] = 2
	var out := PackedFloat32Array()
	out.resize(side * side)
	for z in side:
		for x in side:
			var i := z * side + x
			if marks[i] != 0:
				out[i] = -marks[i]
			elif x > 0 and marks[i - 1] == 0:
				out[i] = out[i - 1]
			elif z > 0 and marks[i - side] == 0:
				out[i] = out[i - side]
			else:
				out[i] = lift_at(gen, gen.terrain_origin + Vector2(x, z) * step)
	gen.lift_known = out


## Cells whose neighbors all share their lift, away from the ways up.
static func level_cells(gen: LandGenerator) -> PackedByteArray:
	var out := PackedByteArray()
	out.resize(gen.cells.size())
	for c in gen.cells:
		var same := 1
		for o in c.neighbors:
			if not is_equal_approx(gen.cell_lift[o], gen.cell_lift[c.id]) or on_ramp(gen, o):
				same = 0
		out[c.id] = 0 if on_ramp(gen, c.id) else same
	return out


static func is_level(gen: LandGenerator, p: Vector2) -> bool:
	var id := gen.cell_at(p)
	return id >= 0 and gen.cliff_level[id] == 1


static func _edge_distance(shape: PackedVector2Array, p: Vector2) -> float:
	var best := INF
	for k in shape.size():
		best = minf(best, p.distance_squared_to(Geometry2D.get_closest_point_to_segment(p, shape[k], shape[(k + 1) % shape.size()])))
	return sqrt(best)


## Moves the terrain mesh's points beside a wall onto the wall's own line, so
## it runs smooth instead of stepping over the raster.
## drops: how far each point lies below the rim (y: 1 beside a wall). Only the drawn mesh:
## the raster (surface_at, walking) keeps its points.
static func smooth_walls(gen: LandGenerator, verts: PackedVector3Array, drops: PackedVector2Array) -> void:
	var side := gen.terrain_side
	# By rows on the worker threads: [index, point, drop] of each moved one.
	var moved := []
	moved.resize(side)
	var task := WorkerThreadPool.add_group_task(_smooth_row.bind(gen, moved), side)
	WorkerThreadPool.wait_for_group_task_completion(task)
	for row: Array in moved:
		for m: Array in row:
			verts[m[0]] = m[1]
			drops[m[0]] = m[2]


## (The edges of the mesh's triangles.)
const AROUND: Array[Vector2i] = [Vector2i(1, 0), Vector2i(0, 1), Vector2i(-1, 0), Vector2i(0, -1), Vector2i(1, -1), Vector2i(-1, 1)]


static func _smooth_row(z: int, gen: LandGenerator, moved: Array) -> void:
	var out := []
	moved[z] = out
	var side := gen.terrain_side
	if z < 1 or z >= side - 1:
		return
	var h := gen.terrain_heights
	var top := gen.cliff_top_height
	var foot := gen.cliff_foot
	var known := gen.lift_known
	for x in range(1, side - 1):
		var i := z * side + x
		if top[i] - foot[i] < WALL_JUMP:
			continue
		var steep := false
		for o in AROUND:
			steep = steep or absf(h[i + o.y * side + o.x] - h[i]) > WALL_JUMP * 0.15
		if not steep:
			continue
		var p := gen.terrain_origin + Vector2(x, z) * gen.terrain_step
		if known[i] >= 0.0:
			# Level ground all round it (the points next to it may not be).
			var near_wall := false
			for o in AROUND:
				near_wall = near_wall or known[i + o.y * side + o.x] != known[i]
			if not near_wall:
				out.append([i, Vector3(p.x, h[i], p.y), Vector2.ZERO])
				continue
		var lift := known[i] if known[i] >= 0.0 else lift_at(gen, p)
		var line := Vector2.ZERO
		var crossed := 0
		var above := 0.0
		for o in AROUND:
			var q := p + Vector2(o) * gen.terrain_step
			# (Asked at the raster's own point there, as _lift_of did.)
			var there := known[i + o.y * side + o.x]
			if there < 0.0:
				there = lift_at(gen, gen.terrain_origin + Vector2(x + o.x, z + o.y) * gen.terrain_step)
			if absf(there - lift) > WALL_JUMP:
				line += _wall_between(gen, p, q, lift)
				crossed += 1
				above = maxf(above, there - lift)
		# The raster's height here is averaged over the wall: undo that.
		var mean := 0.0
		for o: Vector2 in LIFT_SAMPLES:
			mean += lift_at(gen, p + o * gen.terrain_step) / LIFT_SAMPLES.size()
		var at := p
		var drop := Vector2.ZERO
		if crossed > 0:
			at = (line / crossed).lerp(p, WALL_LEAN)
			# Square to the wall, so the slope keeps the line's smooth run.
			var down := Vector2.ZERO
			for k in 10:
				var v := Vector2.from_angle(k * TAU / 10.0)
				down -= v * lift_at(gen, line / crossed + v * 1.3)
			down = down.normalized()
			at += down * (0.28 if above > 0.0 else -0.44)
			drop = Vector2(above, 1.0)
		out.append([i, Vector3(at.x, h[i] - mean + lift, at.y), drop])


## Where the ground jumps between a (at `lift`) and b.
static func _wall_between(gen: LandGenerator, a: Vector2, b: Vector2, lift: float) -> Vector2:
	for k in 6:
		var mid := (a + b) * 0.5
		if absf(lift_at(gen, mid) - lift) > WALL_JUMP * 0.5:
			b = mid
		else:
			a = mid
	return (a + b) * 0.5


# --- Ways up ---

## A way up near each of the settings' ways_up.
static func plan_ramps(gen: LandGenerator) -> Array[Ramp]:
	var options := _options(gen)
	var ramps: Array[Ramp] = []
	var used := {}
	for at in gen.settings.ways_up:
		var best: Ramp = null
		var best_s := -INF
		for option: Array in options:
			var r: Ramp = option[1]
			var ids := Array(r.cells) + [r.from, r.to]
			if ids.any(func(id: int) -> bool: return used.has(id)):
				continue
			var mid := (gen.cells[r.from].centroid + gen.cells[r.to].centroid) * 0.5
			var s: float = option[0] - mid.distance_to(at * gen.settings.cell_size) / gen.settings.cell_size * 4.0
			if s > best_s:
				best_s = s
				best = r
		if best == null:
			continue
		_finish_ramp(gen, best)
		ramps.append(best)
		for id: int in Array(best.cells) + [best.from, best.to]:
			used[id] = true
	return ramps


static func _open(gen: LandGenerator, id: int) -> bool:
	var c := gen.cells[id]
	return c.playable and gen.height_at(c.centroid) > gen.settings.water_level + 0.5 and not gen.is_water(c.centroid)


## Every way up there could be as [score, Ramp]: the straighter the better.
static func _options(gen: LandGenerator) -> Array:
	var out := []
	for c in gen.cells:
		var top := c.id
		if not _open(gen, top):
			continue
		for step in c.neighbors:
			if not _open(gen, step) or gen.cell_lift[step] >= gen.cell_lift[top]:
				continue
			# The last cell of the climb is cut into the shelf.
			var long := gen.cell_lift[top] - gen.cell_lift[step] > LONG_CLIMB
			for to in c.neighbors:
				if not _open(gen, to) or not is_equal_approx(gen.cell_lift[to], gen.cell_lift[top]) \
						or gen.cells[step].neighbors.has(to):
					continue
				if not long:
					_option(gen, out, step, PackedInt32Array([top]), to)
					continue
				for from in gen.cells[step].neighbors:
					if _open(gen, from) and is_equal_approx(gen.cell_lift[from], gen.cell_lift[step]) \
							and not c.neighbors.has(from):
						_option(gen, out, from, PackedInt32Array([step, top]), to)
	return out


static func _option(gen: LandGenerator, out: Array, from: int, over: PackedInt32Array, to: int) -> void:
	var r := Ramp.new()
	r.from = from
	r.to = to
	r.cells = over
	r.low = gen.cell_lift[from]
	r.high = gen.cell_lift[to]
	var a := gen.cells[from].centroid
	var b := gen.cells[to].centroid
	var walked := 0.0
	var last := a
	for id in over:
		if gen.cells[id].has_river:
			return
		walked += last.distance_to(gen.cells[id].centroid)
		last = gen.cells[id].centroid
	walked += last.distance_to(b)
	out.append([a.distance_to(b) / walked * 6.0, r])


static func _finish_ramp(gen: LandGenerator, r: Ramp) -> void:
	var shape := gen.cells[r.cells[0]].outline
	if r.cells.size() > 1:
		shape = Geometry2D.merge_polygons(shape, gen.cells[r.cells[1]].outline)[0]
	r.zone = Geometry2D.offset_polygon(shape, RAMP_VERGE)[0]
	r.bounds = Rect2(r.zone[0], Vector2.ZERO)
	for p in r.zone:
		r.bounds = r.bounds.expand(p)
	var ids := PackedInt32Array([r.from])
	ids.append_array(r.cells)
	ids.append(r.to)
	for i in ids.size():
		var c := gen.cells[ids[i]]
		r.line.append(c.centroid)
		if i + 1 == ids.size():
			break
		var mid := Vector2.ZERO
		var n := 0
		for k in c.outline.size():
			if c.outline_labels[k] == ids[i + 1]:
				mid += (c.outline[k] + c.outline[(k + 1) % c.outline.size()]) * 0.5
				n += 1
		if n > 0:
			r.line.append(mid / n)


## The trail worn into the ways up, 0..1.
static func trail_at(gen: LandGenerator, p: Vector2, wobble: float) -> float:
	var best := INF
	for r: Ramp in gen.cliff_ramps:
		if not r.bounds.grow(gen.settings.cell_size).has_point(p):
			continue
		for k in r.line.size() - 1:
			best = minf(best, p.distance_to(Geometry2D.get_closest_point_to_segment(p, r.line[k], r.line[k + 1])))
	return 1.0 - smoothstep(0.45, 1.05, best + wobble)


static func on_ramp(gen: LandGenerator, id: int) -> bool:
	for r: Ramp in gen.cliff_ramps:
		if r.cells.has(id):
			return true
	return false


## Within `margin` of a way up or its trail.
static func near_ramp(gen: LandGenerator, p: Vector2, margin: float) -> bool:
	for r: Ramp in gen.cliff_ramps:
		if not r.bounds.grow(gen.settings.cell_size).has_point(p):
			continue
		if Geometry2D.is_point_in_polygon(p, r.zone) or _edge_distance(r.zone, p) < margin:
			return true
		for k in r.line.size() - 1:
			if p.distance_to(Geometry2D.get_closest_point_to_segment(p, r.line[k], r.line[k + 1])) < margin + 1.2:
				return true
	return false


# --- The ground about each point ---

## Lowest and highest ground within 4 and 7 raster points of each point.
static func build_span(gen: LandGenerator) -> void:
	var found := []
	for up: bool in [false, true]:
		var h := gen.terrain_heights
		# (Each pass widens the window: 1, 3, 4 and 7 points.)
		for reach: int in [1, 2, 1, 3]:
			h = _spread(h, gen.terrain_side, reach, up)
			found.append(h)
	gen.cliff_foot = found[2]
	gen.cliff_wide_foot = found[3]
	gen.cliff_top_height = found[6]
	gen.cliff_wide_top = found[7]


static func _spread(src: PackedFloat32Array, side: int, reach: int, up: bool) -> PackedFloat32Array:
	for stride: int in [1, side]:
		var off := reach * stride
		var rows: Array[PackedFloat32Array] = []
		rows.resize(side)
		var row := func(z: int) -> void:
			var from := z * side
			var out := src.slice(from, from + side)
			if z >= reach and z < side - reach:
				if up:
					for x in range(reach, side - reach):
						var i := from + x
						out[x] = maxf(src[i], maxf(src[i - off], src[i + off]))
				else:
					for x in range(reach, side - reach):
						var i := from + x
						out[x] = minf(src[i], minf(src[i - off], src[i + off]))
			rows[z] = out
		var task := WorkerThreadPool.add_group_task(row, side)
		WorkerThreadPool.wait_for_group_task_completion(task)
		var all := PackedFloat32Array()
		for r in rows:
			all.append_array(r)
		src = all
	return src


static func _index(gen: LandGenerator, p: Vector2) -> int:
	var g := ((p - gen.terrain_origin) / gen.terrain_step).round()
	return clampi(int(g.y), 0, gen.terrain_side - 1) * gen.terrain_side + clampi(int(g.x), 0, gen.terrain_side - 1)


static func _at_foot(gen: LandGenerator, p: Vector2) -> bool:
	var i := _index(gen, p)
	return gen.cliff_wide_top[i] - gen.cliff_wide_foot[i] > 1.9 and gen.surface_at(p) - gen.cliff_wide_foot[i] < 1.0


static func span_texture(gen: LandGenerator) -> ImageTexture:
	var data := PackedFloat32Array()
	data.resize(gen.cliff_foot.size() * 2)
	for i in gen.cliff_foot.size():
		data[i * 2] = gen.cliff_foot[i]
		data[i * 2 + 1] = gen.cliff_top_height[i]
	return ImageTexture.create_from_image(Image.create_from_data(gen.terrain_side, gen.terrain_side, false,
		Image.FORMAT_RGF, data.to_byte_array()))


static func set_uniforms(m: ShaderMaterial, gen: LandGenerator, span: Texture2D) -> void:
	m.set_shader_parameter("cliff_span", span)
	m.set_shader_parameter("span_origin", gen.terrain_origin)
	m.set_shader_parameter("span_step", gen.terrain_step)
	m.set_shader_parameter("span_side", float(gen.terrain_side))


# --- What lies at the walls ---

## Called by HighlandRocks once its slabs stand (they are `rocks`' shapes too).
static func dress(parent: Node3D, gen: LandGenerator, material: ShaderMaterial, rocks: GDScript) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = gen.settings.world_seed + 4711
	var reach := gen.settings.map_radius * gen.settings.cell_size * 1.35
	_build_rubble(parent, gen, material, rocks, rng, reach)


static func _build_rubble(parent: Node3D, gen: LandGenerator, material: ShaderMaterial, rocks: GDScript,
		rng: RandomNumberGenerator, reach: float) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_material(material)
	st.set_uv(Vector2(1.0, 0.5)) # bare stone all over (terrain.gdshader)
	var count := 0
	for i in 9000:
		var p := Vector2(rng.randf_range(-reach, reach), rng.randf_range(-reach, reach))
		if gen.rock_noise_at(p * 0.35) < 0.12 or not _at_foot(gen, p) or gen.is_water(p):
			continue
		if near_ramp(gen, p, 0.8) or gen.cliff_at(p, gen.cell_at(p)) or (not gen.roads.is_empty() and gen.road_distance(p) < 2.0):
			continue
		var w := lerpf(0.35, 1.9, pow(rng.randf(), 3.0))
		var size := Vector3(w, w * rng.randf_range(0.6, 0.95), w * rng.randf_range(0.7, 1.1))
		rocks.add_loose_rock(st, gen, p, rng.randf() * TAU, size, rng.randf_range(-0.1, 0.1) * w, rng)
		count += 1
	if count > 0:
		_add(parent, st, "CliffRubble").layers = Land.LAYER_TERRAIN


static func _add(parent: Node3D, st: SurfaceTool, label: String) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = label
	mi.mesh = st.commit()
	parent.add_child(mi)
	return mi
