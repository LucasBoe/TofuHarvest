class_name CraftTown
extends RefCounted
## A dense little town in one cell (the user, 2026-12-30: "visual dense mini
## towns. Stone wall, big houses etc!"), laid on the made map: a stone wall all
## round (Palisades: town_gate) with one arched gate toward the camera and the
## road, tall houses shoulder to shoulder against it along the back and the sides
## (TownHouses: a stone ground storey, clay in timber frames over it), and before
## them a small square, open to the camera, a forge on it. The multiplayer
## craft villages (CraftVillages) are such towns.

## The houses' room to the wall's middle line; a house's width along the wall;
## how deep it reaches in; the deepest share of the town's depth.
const TO_WALL := 0.42
const WIDE := Vector2(2.1, 3.0)
const DEEP := Vector2(2.5, 3.3)
## The square: its middle this far from the town's toward the camera, its half
## size (along the picture, into it).
const SQUARE_OUT := 0.9
const SQUARE := Vector2(2.35, 1.75)
## The street in from the gate.
const STREET := 1.7
## No house where the wall faces the camera more than this.
const FRONT := 0.35


## {cell, center (the square's middle), gate, out (the way out of it), region
## (inside the wall), houses, square, buildings, fires, smokes, node}; {} if the
## cell has no room.
static func lay(v: Village, walls: Palisades, id: int, view_yaw: float) -> Dictionary:
	var gen := v.gen
	var region := walls.region_of(id)
	if region.size() < 3:
		return {}
	var inner := _biggest(Geometry2D.offset_polygon(region, -TO_WALL))
	if inner.size() < 3:
		return {}
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(Vector3i(gen.settings.world_seed, id, 911))
	var to_cam := Vector2(sin(view_yaw), cos(view_yaw))
	var side := Vector2(to_cam.y, -to_cam.x)
	var mid := LandGenerator.polygon_centroid(inner)
	var gate := _gate(v, region, mid, to_cam)
	var out := _outward(region, gate)
	walls.town_gate[id] = gate
	# The square and the street in.
	var heart := mid + to_cam * SQUARE_OUT
	var square := _box(heart, side * SQUARE.x, to_cam * SQUARE.y)
	var along := out.orthogonal() * STREET * 0.5
	var street := PackedVector2Array([gate - along, gate + along, heart + along, heart - along])
	if Geometry2D.is_polygon_clockwise(street):
		street.reverse()
	var occ: Array[PackedVector2Array] = [square, street]
	# The forge at the back of the square, on the side away from the gate.
	var hand := -1.0 if side.dot(gate - mid) > 0.0 else 1.0
	var forge := _forge(v, id, inner, heart, to_cam, side * hand, [street], view_yaw)
	if forge:
		var ground := forge.footprint.duplicate()
		if Geometry2D.is_polygon_clockwise(ground):
			ground.reverse()
		occ.append(_biggest(Geometry2D.offset_polygon(ground, 0.12)))
		# (Nothing before it.)
		var fc := Vector2(forge.node.position.x, forge.node.position.z)
		occ.append(_box(fc + to_cam * 1.6, side * 1.3, to_cam * 1.2))
	var houses := _houses(gen, inner, mid, to_cam, occ, rng)
	var parts := houses.duplicate()
	parts.append_array(_heaps(gen, inner, houses, occ.slice(1), to_cam, mid, rng))
	var node := TownHouses.build(gen, parts, rng.randi())
	if node:
		node.name = "CraftTown%d" % id
		v.add_child(node)
		node.add_child(_lit(node.mesh.get_meta("windows", []), rng, gen.settings.water_level))
	var smokes: Array[CPUParticles3D] = []
	for h in houses:
		var fp := _biggest(Geometry2D.offset_polygon(h.poly, 0.12))
		v.deco_footprints.append(fp if fp.size() >= 3 else h.poly)
		if h.get("tall", false) and smokes.size() < 2:
			var sm := ForgeFire.smoke_column(0.6, 10)
			v.add_child(sm)
			var c := LandGenerator.polygon_centroid(h.poly)
			sm.position = Vector3(c.x, float(h.y) + int(h.storeys) * TownHouses.STOREY + 1.5, c.y)
			smokes.append(sm)
	# The coal clamp outside, for its smoke.
	var clamp_: PlacedBuilding = null
	var path: String = Buildings.DEFS.charcoal.mesh
	var sc := gen.settings.cell_size / 6.0 * Village.SCALE * v._style_scale("charcoal")
	var way := lane(v, region, gate, out)
	var solid: Array = v._placed_shapes() + v._road_strips(gate, 12.0) + [_biggest(Geometry2D.offset_polygon(region, 0.5)),
		_box(gate + out * 2.0, out.orthogonal() * 1.1, out * 2.0)]
	for k in way.size() - 1:
		solid.append_array(Geometry2D.offset_polyline(PackedVector2Array([way[k], way[k + 1]]), 0.8))
	var yaws: Array[float] = [view_yaw]
	for s: float in [1.0, -1.0, 1.7, -1.7, 2.4, -2.4]:
		for far: float in [2.4, 4.4]:
			if clamp_ == null:
				clamp_ = v._place_near(gen.cells[id], v._circle(gate, 11.0), "charcoal", path, sc,
					gate + out * far + out.orthogonal() * 2.6 * s, yaws, 5, solid)
	return {"way": way, "clamp": clamp_, "cell": id, "center": heart, "mid": mid, "gate": gate, "out": out, "region": region, "inner": inner,
		"houses": houses, "square": square, "forge": forge, "smokes": smokes, "node": node}


## Where the wall opens: toward the camera if it can be, as near to a road as
## that goes, where a dry way leads straight to it (lane).
static func _gate(v: Village, region: PackedVector2Array, mid: Vector2, to_cam: Vector2) -> Vector2:
	var best := Vector2.INF
	var best_s := INF
	var line := Palisades._walk(region)
	for i in range(0, line.size(), 5):
		var p := line[i]
		var o := _outward(region, p)
		if _bent(line, i):
			continue
		var way := lane(v, region, p, o)
		if way.is_empty():
			continue
		var long := 0.0
		for k in range(1, way.size() - 1):
			long += way[k].distance_to(way[k + 1])
		var s := long * 0.5 + (1.0 - o.dot(to_cam)) * 14.0 + absf(v.gen.surface_at(way[1]) - v.gen.surface_at(p)) * 4.0
		if s < best_s:
			best_s = s
			best = p
	return best if best.is_finite() else mid + to_cam * 3.0


## The wall turns at its point `i`: no place for a gate, as wide as it is.
static func _bent(line: PackedVector2Array, i: int) -> bool:
	var m := line.size()
	var n := 0
	var far := 0.0
	while far < 1.1 and n < m / 4:
		n += 1
		far = line[(i + n) % m].distance_to(line[i])
	return absf((line[i] - line[posmod(i - n, m)]).angle_to(line[(i + n) % m] - line[i])) > deg_to_rad(35.0)


## The way from a gate at `p`, out by `o`, to a road: [gate, before it, .. the
## road], straight or round the wall; [] if water, a cliff or the map's rim is in
## between. Trees are not: they are cut there (open_lane).
static func lane(v: Village, region: PackedVector2Array, p: Vector2, o: Vector2) -> PackedVector2Array:
	var before := p + o * 1.3
	var reach := v.gen.settings.cell_size
	var road := v._road_point_near(before, reach)
	if road.is_finite():
		var way := PackedVector2Array([p, before, road])
		if _free(v, region, way):
			return way
	# Round it, to where a road comes nearest.
	var grown := Geometry2D.offset_polygon(region, 1.3, Geometry2D.JOIN_ROUND)
	if grown.is_empty():
		return PackedVector2Array()
	var ring := Palisades._walk(_biggest(grown))
	var m := ring.size()
	var at := 0
	for i in m:
		if ring[i].distance_squared_to(before) < ring[at].distance_squared_to(before):
			at = i
	for k in range(5, m / 2, 5): # (the shorter way round first)
		for turn: int in [1, -1]:
			var q := ring[posmod(at + k * turn, m)]
			var to := v._road_point_near(q, 2.5)
			if not to.is_finite():
				continue
			var way := PackedVector2Array([p, before])
			for n in range(5, k + 1, 5):
				way.append(ring[posmod(at + n * turn, m)])
			way.append(to)
			if _free(v, region, way):
				return way
	return PackedVector2Array()


static func _free(v: Village, region: PackedVector2Array, way: PackedVector2Array) -> bool:
	for k in way.size() - 1:
		var n := maxi(1, ceili(way[k].distance_to(way[k + 1]) / 0.4))
		var across := (way[k + 1] - way[k]).orthogonal().normalized() * 0.5
		for i in range(1, n + 1):
			var q := way[k].lerp(way[k + 1], float(i) / n)
			var cell := v.gen.cell_at(q)
			if Geometry2D.is_point_in_polygon(q, region) or cell < 0 or not v.gen.cells[cell].playable:
				return false
			if k == way.size() - 2 and i == n:
				break # (on the road)
			for side: float in [-1.0, 0.0, 1.0]:
				if v._wet(q + across * side) or v.gen.is_terrace_wall(q + across * side):
					return false
	return true


## Cuts the trees on the way from the gate to the road and treads a path there.
static func open_lane(v: Village, way: PackedVector2Array) -> void:
	for k in way.size() - 1:
		var n := maxi(1, ceili(way[k].distance_to(way[k + 1])))
		for i in n + 1:
			v.clear_spots.append([way[k].lerp(way[k + 1], float(i) / n), 1.7])
		v.gen.trodden.append(way[k])
		v.gen.trodden.append(way[k + 1])


## The way out of `region` at its line's point nearest `p`: square to the wall as
## it runs over a gate's width there (not to a kink's short piece).
static func _outward(region: PackedVector2Array, p: Vector2) -> Vector2:
	var line := Palisades._walk(region)
	var m := line.size()
	var at := 0
	for i in m:
		if line[i].distance_squared_to(p) < line[at].distance_squared_to(p):
			at = i
	var n := 1
	while n < m / 4 and line[(at + n) % m].distance_to(line[posmod(at - n, m)]) < 1.6:
		n += 1
	var out := (line[(at + n) % m] - line[posmod(at - n, m)]).orthogonal().normalized()
	return -out if Geometry2D.is_point_in_polygon(line[at] + out * 0.4, region) else out


static func _biggest(polys: Array) -> PackedVector2Array:
	var out := PackedVector2Array()
	var most := 0.0
	for p: PackedVector2Array in polys:
		var a := absf(LandGenerator.polygon_area(p))
		if a > most and not Geometry2D.is_polygon_clockwise(p):
			most = a
			out = p
	return out


static func _box(c: Vector2, u: Vector2, w: Vector2) -> PackedVector2Array:
	var out := PackedVector2Array([c - u - w, c + u - w, c + u + w, c - u + w])
	if Geometry2D.is_polygon_clockwise(out):
		out.reverse()
	return out


static func _forge(v: Village, id: int, inner: PackedVector2Array, heart: Vector2, to_cam: Vector2, side: Vector2,
		placed: Array, yaw: float) -> PlacedBuilding:
	var c := v.gen.cells[id]
	var path: String = Buildings.DEFS.forge.mesh
	var sc := v.gen.settings.cell_size / 6.0 * Village.SCALE * v._style_scale("forge")
	var turn: float = BuildingGen.style("forge").yaw
	var fp := v._footprint(path) * sc
	var yaws: Array[float] = [yaw + turn, yaw - turn, yaw]
	var start := heart - to_cam * (SQUARE.y + fp.y * 0.35) + side * SQUARE.x * 0.45
	var got := v._place_near(c, inner, "forge", path, sc, start, yaws, 9, placed)
	if got == null: # (a tight one: wherever it fits, up to the wall)
		var wide := _biggest(Geometry2D.offset_polygon(inner, 0.15))
		yaws.append_array([yaw + PI * 0.5, yaw - PI * 0.5, yaw + turn * 0.5, yaw - turn * 0.5])
		for s: float in [1.0, -1.0, 0.0]:
			if got == null:
				got = v._place_near(c, wide, "forge", path, sc, heart - to_cam * 1.6 + side * s * 1.6, yaws, 7, placed)
	return got


## House by house along the wall, each cut back to what stands already; the
## widest gaps left over filled with small ones.
static func _houses(gen: LandGenerator, inner: PackedVector2Array, mid: Vector2, to_cam: Vector2,
		occ: Array[PackedVector2Array], rng: RandomNumberGenerator) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var total := 0.0
	for i in inner.size():
		total += inner[i].distance_to(inner[(i + 1) % inner.size()])
	# From the front's one end round the back to the other.
	var start := 0.0
	var most := -INF
	for i in 80:
		var q := TownHouses._along(inner, total * i / 80.0)
		if (q - mid).normalized().dot(to_cam) > most:
			most = (q - mid).normalized().dot(to_cam)
			start = total * i / 80.0
	var s := start
	var k := 0
	while s < start + total - 1.0:
		var w := minf(rng.randf_range(WIDE.x, WIDE.y), start + total - s)
		var p0 := TownHouses._along(inner, s)
		var p1 := TownHouses._along(inner, s + w)
		var c := TownHouses._along(inner, s + w * 0.5)
		s += w
		var ch := (p1 - p0).normalized()
		var nn := ch.orthogonal()
		if nn.dot(mid - c) < 0.0:
			nn = -nn
		var front := (-nn).dot(to_cam)
		if front > FRONT:
			continue
		var line := PackedVector2Array()
		for i in 6:
			line.append(TownHouses._along(inner, s - w + w * i / 5.0) - nn * 0.05)
		var deep := rng.randf_range(DEEP.x, DEEP.y)
		var fp := line.duplicate()
		for i in range(5, -1, -1):
			fp.append(line[i] + nn * (deep - nn.dot(line[i] - c)))
		if Geometry2D.is_polygon_clockwise(fp):
			fp.reverse()
		var shape := TownHouses._fit(fp, inner, occ)
		var area := absf(LandGenerator.polygon_area(shape)) if shape.size() >= 3 else 0.0
		if area < 1.6:
			continue
		occ.append(shape)
		# The tall ones at the back, so that none hides another.
		var back := clampf(-front, 0.0, 1.0)
		var storeys := 2 if area < 3.5 or back < 0.3 else (4 if rng.randf() < 0.3 and area > 5.0 else 3)
		out.append(_one(gen, shape, nn if k % 3 != 2 else ch, storeys, rng, k))
		k += 1
	return out


static func _one(gen: LandGenerator, shape: PackedVector2Array, ridge: Vector2, storeys: int,
		rng: RandomNumberGenerator, k: int) -> Dictionary:
	var y := INF
	for q in shape:
		y = minf(y, gen.surface_at(q))
	return {"poly": shape, "ridge": ridge, "storeys": storeys, "kind": "main", "y": y + 0.04, "thatch": k % 4 == 1,
		"stone": true, "tall": storeys >= 3}


## Barrels, crates and sacks along the houses' feet and the front wall.
static func _heaps(gen: LandGenerator, inner: PackedVector2Array, houses: Array[Dictionary], keep: Array,
		to_cam: Vector2, mid: Vector2, rng: RandomNumberGenerator) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var room := _biggest(Geometry2D.offset_polygon(inner, -0.25))
	for i in 60:
		if out.size() >= 5:
			break
		var p := mid + Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(1.5, 5.0)
		if room.size() < 3 or not Geometry2D.is_point_in_polygon(p, room):
			continue
		var wall := INF
		for e in inner.size():
			wall = minf(wall, Geometry2D.get_closest_point_to_segment(p, inner[e], inner[(e + 1) % inner.size()]).distance_to(p))
		var free := true
		for h in houses:
			var poly: PackedVector2Array = h.poly
			if Geometry2D.is_point_in_polygon(p, poly):
				free = false
			for e in poly.size():
				wall = minf(wall, Geometry2D.get_closest_point_to_segment(p, poly[e], poly[(e + 1) % poly.size()]).distance_to(p))
		for q: PackedVector2Array in keep:
			free = free and not (q.size() >= 3 and Geometry2D.is_point_in_polygon(p, q))
		for o in out:
			free = free and p.distance_to(o.at) > 1.3
		if free and wall > 0.3 and wall < 0.6:
			out.append({"kind": "prop", "at": p, "y": gen.surface_at(p), "heap": [0, 1, 5, 1, 0][out.size()], "yaw": rng.randf() * TAU})
	return out


## Warm panes over two windows in three, shown by night (node "Lit").
static func _lit(windows: Array, rng: RandomNumberGenerator, wl: float) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = "Lit"
	mi.visible = false
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for w: Dictionary in windows:
		if float(w.w) > 0.3 or rng.randf() < 0.33: # (doors, those asleep)
			continue
		var c: Vector3 = w.at + w.n * 0.025 - Vector3(0, wl, 0)
		var u: Vector3 = (w.al as Vector3) * float(w.w) * 0.5
		var h := Vector3(0, float(w.h) * 0.5, 0)
		for q: Vector3 in [c - u - h, c + u - h, c + u + h, c - u - h, c + u + h, c - u + h]:
			st.set_normal(w.n)
			st.add_vertex(q)
	mi.mesh = st.commit()
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = Color(1.0, 0.66, 0.3)
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi
