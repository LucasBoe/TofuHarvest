extends RefCounted
## Huge rocks standing in some of the Splintered Bog's meadows, woods and swamps
## (Cell.rock): each blocks one of its cell's building slots,
## so the cell holds one settlement building less, never its only farm or
## woodcamp. Placed once the village is planned; cut from the cliffs' stone.

const HIGHLAND_ROCKS := preload("res://scripts/core/land/highland_rocks.gd")
const HUGE_ROCK := preload("res://scripts/core/land/huge_rock.gd")
const CLIFFS := preload("res://scripts/core/land/highland_cliffs.gd")
## Share of the cells of each ground that get one, the fewest and the most there are.
const SHARE := {"meadow": 0.75, "wood": 0.20, "swamp": 0.16}
const FEWEST := 2
const MOST := 5
## Tried from large to small, in metres across, until exactly one slot goes.
const WIDTHS := [5.5, 5.0, 4.5]
## How far off the middle of its cell it stands, in cells.
const ASIDE := [0.18, 0.23, 0.28]
## Two rock cells lie at least this far apart, in cells.
const APART := {"meadow": 2.5, "wood": 2.5, "swamp": 2.5}
## Slot searches per width (each takes some ms).
const MOST_SEARCHES := 5
## It keeps this far inside its cell's border, in metres.
const BORDER := 0.45
## Trees keep this far off a rock, and off the view to it from the camera.
const CLEAR := 1.0
const VIEW := 6.0


static func build(parent: Node3D, gen: LandGenerator, village: Village) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = gen.settings.world_seed + 90121
	var grounds := {"meadow": [], "wood": [], "swamp": []}
	for c in gen.cells:
		c.rock = false
		var kind := _kind(c)
		if kind != "" and _open(c, gen, village):
			grounds[kind].append(c)
	var taken := PackedVector2Array()
	var placed: Array[HIGHLAND_ROCKS.Ledge] = []
	for kind: String in grounds:
		var cells: Array = grounds[kind]
		for i in range(cells.size() - 1, 0, -1): # (shuffled on our own dice)
			var j := rng.randi_range(0, i)
			var swap: Cell = cells[i]
			cells[i] = cells[j]
			cells[j] = swap
		var left := clampi(roundi(cells.size() * SHARE[kind]), FEWEST, MOST)
		for c: Cell in cells:
			if left == 0:
				break
			var apart := true
			for p in taken:
				apart = apart and p.distance_to(c.centroid) >= APART[kind] * gen.settings.cell_size
			if apart and _place(parent, gen, village, c, kind, rng, placed):
				taken.append(c.centroid)
				left -= 1
	HIGHLAND_ROCKS._reserve_road_edges(gen, placed)


static func _kind(c: Cell) -> String:
	match c.terrain:
		Cell.Terrain.MEADOW, Cell.Terrain.FLOWERS:
			return "meadow"
		Cell.Terrain.FOREST, Cell.Terrain.LUSH_FOREST:
			return "wood"
		Cell.Terrain.SWAMP:
			return "swamp"
	return ""


static func _open(c: Cell, gen: LandGenerator, village: Village) -> bool:
	for o in gen.settings.clearings:
		if c.centroid.distance_to(Vector2(o.x, o.y) * gen.settings.cell_size) < o.z * gen.settings.cell_size:
			return false
	return c.playable and not c.rim and not c.has_river and c.land_share > 0.9 \
		and c.cell_type == Buildings.CellType.NONE and c.buildings.is_empty() \
		and not village.cells.has(c.id) and not village.hamlet_ids.has(c.id) and not village.ruin_ids.has(c.id) \
		and not gen.cliff_footprints.has(c.id) and not CLIFFS.on_ramp(gen, c.id)


## A rock to one side of the cell, where it blocks exactly one slot.
static func _place(parent: Node3D, gen: LandGenerator, village: Village, c: Cell, kind: String,
		rng: RandomNumberGenerator, placed: Array[HIGHLAND_ROCKS.Ledge]) -> bool:
	var settlement := Buildings.CellType.SETTLEMENT
	var slots := village.slot_capacity(c, settlement)
	if slots < 2:
		return false
	var quick := SlotCount.new(gen, village, c, settlement)
	var quick_wood := SlotCount.new(gen, village, c, Buildings.CellType.WOODLAND)
	var quick_farm := SlotCount.new(gen, village, c, Buildings.CellType.AGRICULTURE)
	var unit := gen.settings.cell_size / 9.8
	var none: Array[HIGHLAND_ROCKS.Ledge] = []
	# The far side from the camera first: there the rock hides no house.
	var spots := []
	var turn := rng.randf() * TAU
	for k in 8:
		var dir := Vector2.from_angle(turn + k * TAU / 8.0)
		for aside: float in ASIDE:
			spots.append([dir.dot(CLIFFS.TO_CAMERA) + rng.randf() * 0.8, c.centroid + dir * aside * gen.settings.cell_size])
	spots.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	for width: float in WIDTHS:
		var searches := 0
		for spot: Array in spots:
			var parts := _shapes(gen, spot[1], width * unit, rng)
			var whole: HIGHLAND_ROCKS.Ledge = parts[0]
			if _hides_village(gen, village, spot[1]) or not _inside(whole.footprint, c.outline) or not HIGHLAND_ROCKS._fits_ledge(whole, gen, {}, none):
				continue
			if quick.with_rock(whole.footprint) != slots - 1 or quick_farm.with_rock(whole.footprint) == 0 \
					or quick_wood.with_rock(whole.footprint) == 0:
				searches += 1
				if searches >= MOST_SEARCHES:
					break
				continue
			gen.cliff_footprints[c.id] = [whole.footprint]
			village.forget_slots(c)
			# (The slots left must really take a building, not just count.)
			if village.slot_capacity(c, settlement) == slots - 1 \
					and village.free_slots(c, settlement).size() == slots - 1 \
					and village.slot_capacity(c, Buildings.CellType.WOODLAND) > 0 \
					and village.slot_capacity(c, Buildings.CellType.AGRICULTURE) > 0:
				c.rock = true
				placed.append(whole)
				_raise(parent, gen, c, kind, parts)
				return true
			gen.cliff_footprints.erase(c.id)
			village.forget_slots(c)
			searches += 1
			if searches >= MOST_SEARCHES:
				break
	return false


## How many slots of a kind a cell keeps beside a rock, many times over: the
## village's own search (Village._slots, _spot_search), but the ground each
## try would take is worked out once for all the rocks, and looked at closely
## only where nothing stands in its way. Only sorts out the rocks not worth
## asking the village about; its answer is what counts.
class SlotCount:
	const OUT := 2
	var gen: LandGenerator
	var village: Village
	var c: Cell
	var type := 0
	var area: PackedVector2Array
	## `area` a hair wider: what sticks out of it fits nowhere.
	var rough := PackedVector2Array()
	var base := 0.0
	var builds: Array[String] = []
	## Vector2i(building, dice thrown before it) -> its first 48 tries.
	var known: Dictionary[Vector2i, Spots] = {}
	## Building -> its tries on the sweep round the cell (no dice in those).
	var sweeps: Dictionary[String, Spots] = {}

	## Some of a building's tries that stay inside the cell, in order.
	class Spots:
		var path := ""
		var scale := 1.0
		## The ground it takes by itself, and with its margin.
		var outline := PackedVector2Array()
		var grown := PackedVector2Array()
		var margin := 0.0
		var shapes: Array[PackedVector2Array] = []
		var at := PackedVector2Array()
		var yaws := PackedFloat64Array()
		## Which of the 240 tries it belongs to; 0 not looked at yet, 1 fits, OUT.
		var tries := PackedInt32Array()
		var state := PackedByteArray()

	func _init(p_gen: LandGenerator, p_village: Village, p_c: Cell, p_type: int) -> void:
		gen = p_gen
		village = p_village
		c = p_c
		type = p_type
		area = village.build_area(c)
		var wider := Geometry2D.offset_polygon(area, 0.02)
		rough = wider[0] if wider.size() == 1 else PackedVector2Array()
		base = village._slot_base(c, false)
		builds = Village._slot_set(type)

	func with_rock(rock: PackedVector2Array) -> int:
		var placed: Array[PackedVector2Array] = [rock]
		var thrown := 0
		for i in builds.size():
			var spots := _first_tries(i, thrown)
			var found := _find(spots, placed)
			thrown += 48 if found < 0 else spots.tries[found] + 1
			if found < 0:
				spots = _sweep(i)
				found = _find(spots, placed)
			if found < 0:
				return i
			placed.append(spots.shapes[found])
		return builds.size()

	## The first try that fits beside `placed`, -1 if none does.
	func _find(s: Spots, placed: Array[PackedVector2Array]) -> int:
		for k in s.shapes.size():
			if s.state[k] == OUT:
				continue
			var free := true
			for other in placed:
				if not Geometry2D.intersect_polygons(s.shapes[k], other).is_empty():
					free = false
					break
			if not free:
				continue
			if s.state[k] == 0:
				s.state[k] = 1 if village._fits(c, area, s.path, s.at[k], s.scale, s.yaws[k], s.margin, []) else OUT
			if s.state[k] == 1:
				return k
		return -1

	func _first_tries(i: int, thrown: int) -> Spots:
		var key := Vector2i(i, thrown)
		if known.has(key):
			return known[key]
		var s := _spots(i, 0.35)
		known[key] = s
		var size := gen.settings.cell_size
		var rng := RandomNumberGenerator.new()
		rng.seed = hash(Vector2i(gen.settings.world_seed, c.id * 16 + type))
		for k in thrown:
			rng.randf_range(-0.12, 0.12)
		var facing := _facing(i)
		for n in 48:
			var dist := 0.0 if builds.size() == 1 and n < 6 else size * (0.12 + 0.03 * (n % 12))
			var a := base + TAU * i / builds.size() + (n / 12) * 0.35 * (1.0 if n % 2 == 0 else -1.0)
			var yaw := Village.FRONT_YAW + facing + rng.randf_range(-0.12, 0.12)
			_add(s, c.land_center + Vector2(cos(a), sin(a)) * dist, yaw, [0.0, 0.35, -0.35, PI * 0.5, -PI * 0.5], n)
		return s

	func _sweep(i: int) -> Spots:
		if sweeps.has(builds[i]):
			return sweeps[builds[i]]
		var s := _spots(i, 0.2)
		sweeps[builds[i]] = s
		var yaw := Village.FRONT_YAW + _facing(i)
		for n in Village.SPOT_TRIES - 48:
			var a := TAU * (n % 24) / 24.0
			_add(s, c.land_center + Vector2(cos(a), sin(a)) * gen.settings.cell_size * (0.05 + 0.05 * (n / 24)), yaw,
				[0.0, 0.4, -0.4, 0.8, -0.8, PI * 0.5, -PI * 0.5], 48)
		return s

	func _facing(i: int) -> float:
		var style: Resource = BuildingGen.style(builds[i])
		return style.yaw if style else 0.0

	func _spots(i: int, margin: float) -> Spots:
		var s := Spots.new()
		var b := builds[i]
		s.path = Village._variants_by_size(b, village._platform_hut(c, b))[0]
		s.scale = gen.settings.cell_size / 6.0 * Village.SCALE * Village._style_scale(b)
		s.margin = margin
		s.outline = village._shape(s.path, Vector2.ZERO, s.scale, 0.0, 0.0)
		s.grown = village._shape(s.path, Vector2.ZERO, s.scale, 0.0, margin)
		return s

	func _add(s: Spots, at: Vector2, yaw: float, turns: Array, n: int) -> void:
		for turn: float in turns:
			var xf := Transform2D(-yaw - turn, at)
			var out := false
			if not rough.is_empty():
				for q in xf * s.outline:
					if not Geometry2D.is_point_in_polygon(q, rough):
						out = true
						break
			if out:
				continue
			s.shapes.append(xf * s.grown)
			s.at.append(at)
			s.yaws.append(yaw + turn)
			s.tries.append(n)
			s.state.append(0)


## Would a rock at p stand between the viewer and the village (or the town)?
static func _hides_village(gen: LandGenerator, village: Village, p: Vector2) -> bool:
	for back: float in [3.0, 6.0, 9.0]:
		var id := gen.cell_at(p - CLIFFS.TO_CAMERA * back)
		if id >= 0 and (village.cells.has(id) or village.hamlet_ids.has(id)):
			return true
	return false


static func _inside(shape: PackedVector2Array, outline: PackedVector2Array) -> bool:
	for p in shape:
		if not Geometry2D.is_point_in_polygon(p, outline):
			return false
	for q in outline: # (rocks are convex: the border's own points tell)
		for k in shape.size():
			if q.distance_to(Geometry2D.get_closest_point_to_segment(q, shape[k], shape[(k + 1) % shape.size()])) < BORDER:
				return false
	return true


# --- Shapes ---

## The pieces of one rock; the first carries the footprint of them all.
static func _shapes(gen: LandGenerator, p: Vector2, width: float, rng: RandomNumberGenerator) -> Array:
	var parts := []
	var yaw := rng.randf() * TAU
	var dir := Vector2.from_angle(yaw)
	var side := dir.orthogonal() * (1.0 if rng.randf() < 0.5 else -1.0)
	match rng.randi_range(0, 2):
		0: # one massive block, lower shelves grown onto its flanks
			parts.append(_body(gen, p + dir * width * 0.06, yaw, Vector3(width * 0.88, width * 0.80, width * 0.78), dir * 0.06, rng))
			parts.append(_body(gen, p - dir * width * 0.24, yaw + 0.4, Vector3(width * 0.56, width * 0.50, width * 0.72), dir * -0.05, rng))
			parts.append(_body(gen, p + dir * width * 0.12 + side * width * 0.24, yaw - 0.5, Vector3(width * 0.46, width * 0.30, width * 0.42), side * 0.08, rng))
		1: # split by frost: two halves of one boulder, a crack between them
			parts.append(_body(gen, p + dir * width * 0.22, yaw, Vector3(width * 0.54, width * 0.84, width * 0.94), dir * 0.10, rng))
			parts.append(_body(gen, p - dir * width * 0.24, yaw, Vector3(width * 0.50, width * 0.60, width * 0.86), dir * -0.10, rng))
			parts.append(_body(gen, p + dir * width * 0.20 + side * width * 0.26, yaw + 0.6, Vector3(width * 0.34, width * 0.34, width * 0.36), side * 0.10, rng))
		2: # a slab tipped over against a broad low block
			parts.append(_body(gen, p + dir * width * 0.14, yaw, Vector3(width * 0.60, width * 0.92, width * 0.86), dir * -0.24, rng))
			parts.append(_body(gen, p - dir * width * 0.20, yaw + 0.3, Vector3(width * 0.66, width * 0.46, width * 0.80), dir * 0.04, rng))
	# What has broken off lies round its foot.
	for i in rng.randi_range(2, 4):
		var a := rng.randf() * TAU
		var w := width * lerpf(0.10, 0.24, rng.randf())
		parts.append(_body(gen, p + Vector2.from_angle(a) * width * rng.randf_range(0.46, 0.54), a,
			Vector3(w, w * 0.62, w * 0.85), Vector2.ZERO, rng))
	var outline := PackedVector2Array()
	for part in parts:
		outline.append_array(part.footprint)
	HIGHLAND_ROCKS._set_footprint(parts[0], outline, gen)
	return parts


## One faceted stone as rings from the ground to its crown. size: along yaw,
## height, across; lean: how far its top hangs over, as a share of its height.
static func _body(gen: LandGenerator, p: Vector2, yaw: float, size: Vector3, lean: Vector2, rng: RandomNumberGenerator) -> HIGHLAND_ROCKS.Ledge:
	var rock := HIGHLAND_ROCKS.Ledge.new()
	var ground := gen.surface_at(p)
	rock.origin = Vector3(p.x, ground, p.y)
	rock.width = size.x
	rock.crest = size.y
	var corners := 7 if size.x > 2.0 else 6
	var tilt := Vector2(rng.randf_range(-0.34, 0.34), rng.randf_range(-0.34, 0.34))
	var spokes := []
	for i in corners:
		var a := (i + rng.randf_range(-0.26, 0.26)) * TAU / corners
		spokes.append(Vector2(cos(a) * size.x, sin(a) * size.z) * 0.5 * rng.randf_range(0.86, 1.10))
	# [height, reach] of each ring: sheer below, broken off at the shoulder.
	for level: Array in [[-0.10, 1.0], [0.34, rng.randf_range(0.95, 1.03)], [0.74, rng.randf_range(0.90, 0.99)], [1.0, rng.randf_range(0.66, 0.82)]]:
		var ring := PackedVector3Array()
		for i in corners:
			var h: float = level[0]
			if h > 0.0:
				h += (rng.randf_range(-0.07, 0.07) if h < 1.0 else 0.0) + (spokes[i] as Vector2).dot(tilt) / size.x * h
			var out: Vector2 = (spokes[i] as Vector2) * level[1] * rng.randf_range(0.95, 1.05)
			out = out.rotated(yaw) + lean * maxf(h, 0.0) * size.y
			var y := h * size.y
			if level[0] < 0.0: # (sunk into the ground all round)
				y = gen.surface_at(p + out) - ground - 0.25
			ring.append(Vector3(out.x, y, out.y))
			if level[0] < 0.5:
				rock.footprint.append(p + out)
		match level[0]:
			-0.10: rock.base = ring
			0.34: rock.shoulder = ring
			0.74: rock.set_meta(&"brow", ring)
			_: rock.crown = ring
	return rock


## UV.x: how mossy (shaders/highland_rock.gdshader); UV.y: 1 in the wet.
static func _raise(parent: Node3D, gen: LandGenerator, c: Cell, kind: String, parts: Array) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_material(HIGHLAND_ROCKS.stone_material())
	st.set_uv(Vector2({"meadow": 0.04, "wood": 0.22, "swamp": 0.12}[kind], 1.0 if kind == "swamp" else 0.0))
	var at: Vector3 = parts[0].origin
	for part: HIGHLAND_ROCKS.Ledge in parts:
		var shift := part.origin - at
		var rings := []
		for ring: PackedVector3Array in [part.base, part.shoulder, part.get_meta(&"brow"), part.crown]:
			for i in ring.size():
				ring[i] += shift
			rings.append(ring)
		for k in 3:
			HIGHLAND_ROCKS._join_rings(st, rings[k], rings[k + 1])
		var top: PackedVector3Array = rings[3]
		for i in range(1, top.size() - 1):
			HIGHLAND_ROCKS._triangle(st, top[0], top[i], top[i + 1])
	var mi := MeshInstance3D.new()
	mi.name = "HugeRock_%d" % c.id
	mi.mesh = st.commit()
	mi.position = at
	mi.layers = Land.LAYER_TERRAIN
	parent.add_child(mi)
	gen.cliff_solids.append(parts[0].footprint)
	gen.huge_rocks.append(parts[0].footprint)
	var rock := HUGE_ROCK.new()
	rock.setup(gen, c.id, parts[0].footprint, mi)
	gen.rocks.append(rock)


## Trees and bushes stay off the rocks and out of the view to them.
static func hides(gen: LandGenerator, p: Vector2) -> bool:
	for shape: PackedVector2Array in gen.huge_rocks:
		if shape[0].distance_squared_to(p) > 400.0:
			continue
		for back: float in [0.0, VIEW * 0.33, VIEW * 0.67, VIEW]:
			var q := p - CLIFFS.TO_CAMERA * back
			if Geometry2D.is_point_in_polygon(q, shape):
				return true
			for k in shape.size():
				if q.distance_to(Geometry2D.get_closest_point_to_segment(q, shape[k], shape[(k + 1) % shape.size()])) < CLEAR:
					return true
	return false
