class_name Grass
extends Node3D
## Wild grass on the open land: a few procedural cluster meshes (combined
## blades), scattered by noise into an uneven, untended landscape - dense tall
## stands, scattered tufts and bare gaps. No grass in forests, fields, on rocks,
## water, steep slopes, roads or under buildings; only a little in the village.
## The shader fades every blade into the terrain color at its base.
## Chunked for culling; hidden when zoomed far out (blades would be sub-pixel).

const SHADER := preload("res://shaders/grass.gdshader")
const CHUNK := 40.0
## View size (ortho) above which the grass is hidden.
const MAX_ZOOM := 80.0
## How far (m) reeds stand back from a road on the viewer's side (the bog only).
const REEDS_BACK := 0.6
const STEP := 0.9
## Trodden places the shader holds (grass.gdshader low_spots).
const MAX_LOW := 8

## [name, blades, min height, max height, radius, blade width, seed-head chance]
const CLUSTERS := [
	["tuft", 8, 0.35, 0.6, 0.35, 0.30, 0.0],
	["meadow", 14, 0.5, 0.95, 0.7, 0.30, 0.03],
	["wild", 12, 0.85, 1.5, 0.6, 0.26, 0.15],
	["clump", 20, 0.55, 1.1, 0.55, 0.30, 0.05],
]
enum { TUFT, MEADOW, WILD, CLUMP }

var material: ShaderMaterial
var _meshes: Array[ArrayMesh] = []
var _chunks: Array = [] # [center Vector2, Node3D]
var _rows: Array = []
var _gen: LandGenerator
var _overlay: VegetationMasks
var _village: Village
var _avoid: Array = [] # grown building footprints
## Village cells whose grass is already thinned (see plan_site; the value
## is the site that does it while it is being built).
var _thinned := {}
## Animates the grass the builders trample (set by Land).
var fader: InstanceFader
## Loose stones (Vegetation.stones, set by Land): no grass this close round
## them (Vegetation.STONE_BARE), or it hides them. By BARE_STEP squares.
var stones := PackedVector2Array()
const BARE_STEP := 0.3
var _bare := {}
var _side := 0
var _origin := Vector2.ZERO
var _density := FastNoiseLite.new()
var _kind := FastNoiseLite.new()
var _shown := {}


func _init() -> void:
	material = ShaderMaterial.new()
	material.shader = SHADER


func build(gen: LandGenerator, overlay: VegetationMasks, village: Village) -> void:
	_gen = gen
	_overlay = overlay
	_village = village
	if _meshes.is_empty():
		var rng := RandomNumberGenerator.new()
		rng.seed = 4711
		for c: Array in CLUSTERS:
			_meshes.append(_cluster(rng, c[1], c[2], c[3], c[4], c[5], c[6]))
	show_low()
	_density.seed = gen.settings.world_seed + 31
	_density.frequency = 0.045
	_density.fractal_octaves = 3
	_kind.seed = gen.settings.world_seed + 57
	_kind.frequency = 0.11
	_avoid.clear()
	_thinned = village.cells.duplicate()
	for b in village.buildings:
		var grown := Geometry2D.offset_polygon(b.footprint, 0.5)
		if not grown.is_empty():
			_avoid.append(grown[0])
	for fp in village.deco_footprints:
		var grown := Geometry2D.offset_polygon(fp, 0.15)
		if not grown.is_empty():
			_avoid.append(grown[0])
	_bare.clear()
	var wide := Vegetation.STONE_BARE
	for q in stones:
		for x in range(floori((q.x - wide) / BARE_STEP), floori((q.x + wide) / BARE_STEP) + 1):
			for z in range(floori((q.y - wide) / BARE_STEP), floori((q.y + wide) / BARE_STEP) + 1):
				if ((Vector2(x, z) + Vector2(0.5, 0.5)) * BARE_STEP).distance_to(q) < wide:
					_bare[Vector2i(x, z)] = true
	var r := gen.terrain_radius() * 0.95
	_origin = Vector2(-r, -r)
	_side = int(ceil(r * 2.0 / STEP))
	_rows.clear()
	_rows.resize(_side)
	var task := WorkerThreadPool.add_group_task(_scatter_row, _side)
	WorkerThreadPool.wait_for_group_task_completion(task)

	var chunks := {} # Vector2i -> [ [xforms] per cluster type ]
	for row: Array in _rows:
		for it: Array in row:
			var xf: Transform3D = it[1]
			var key := Vector2i(floori(xf.origin.x / CHUNK), floori(xf.origin.z / CHUNK))
			if not chunks.has(key):
				chunks[key] = [[], [], [], []]
			chunks[key][it[0]].append(xf)
	_rows.clear()
	for c in get_children():
		c.queue_free()
	_chunks.clear()
	_shown.clear()
	for key: Vector2i in chunks:
		var node := Node3D.new()
		node.name = "Grass_%d_%d" % [key.x, key.y]
		add_child(node)
		for t in CLUSTERS.size():
			var xfs: Array = chunks[key][t]
			if xfs.is_empty():
				continue
			var mm := MultiMesh.new()
			mm.transform_format = MultiMesh.TRANSFORM_3D
			mm.mesh = _meshes[t]
			mm.instance_count = xfs.size()
			for i in xfs.size():
				mm.set_instance_transform(i, xfs[i])
			var mmi := MultiMeshInstance3D.new()
			mmi.multimesh = mm
			mmi.material_override = material
			mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			node.add_child(mmi)
		_chunks.append([(Vector2(key) + Vector2(0.5, 0.5)) * CHUNK, node])


## A construction site was laid out (`area`: its cell's bounding box): plans
## the grass its builders trample (InstanceFader) - under its grown
## footprint at once, then as the work goes on, from the site outward, in
## its clear spots and three in four tufts of the cell the first time the
## cell is village ground. The finished building leaves the same grass a
## full build would place.
func plan_site(b: PlacedBuilding, area: Rect2) -> void:
	if _gen == null or fader == null:
		return
	var gen := _gen
	var id := b.cell_id
	var center := Vector2(b.node.global_position.x, b.node.global_position.z)
	var avoid := _grown(b)
	var thin := _village.cells.has(id) and not _thinned.has(id)
	if thin:
		_thinned[id] = b
	var reach := InstanceFader.reach(gen.cells[id].outline, center)
	var spots: Array = _village.clear_spots.filter(func(cs: Array) -> bool: return area.has_point(cs[0]))
	var items := []
	for it: Array in fader.scan(self, area):
		var p: Vector2 = it[2]
		var thr := -1.0
		if not avoid.is_empty() and Geometry2D.is_point_in_polygon(p, avoid):
			thr = 0.0
		else:
			for cs: Array in spots:
				var r: float = cs[1] * 0.6
				if p.distance_to(cs[0]) < r:
					thr = InstanceFader.ring_threshold(p.distance_to(cs[0]) / r, p)
					break
			if thr < 0.0 and thin and gen.cell_at(p) == id and _trampled(p):
				thr = InstanceFader.ring_threshold(p.distance_to(center) / reach, p)
		if thr >= 0.0:
			items.append([it[0], it[1], p, thr])
	fader.plan(b, items, center, InstanceFader.FLATTEN)


## The site was cancelled: if it was thinning its cell, the next one will.
func site_cancelled(b: PlacedBuilding) -> void:
	if is_same(_thinned.get(b.cell_id), b):
		_thinned.erase(b.cell_id)


## A building went up (`area`: its cell's bounding box): tramples what is
## left of the grass a full build would no longer place - under its grown
## footprint, in clear spots, and three in four tufts the first time its cell
## is village ground (normally the site's plan took it all already) -
## without re-scattering the whole map.
func clear_building(b: PlacedBuilding, area: Rect2) -> void:
	if _gen == null:
		return
	var gen := _gen
	var avoid := _grown(b)
	if not avoid.is_empty():
		_avoid.append(avoid)
	var thin := _village.cells.has(b.cell_id) and (not _thinned.has(b.cell_id) or is_same(_thinned[b.cell_id], b))
	if thin:
		_thinned[b.cell_id] = true # (another site still thinning it keeps doing so)
	var id := b.cell_id
	var center := Vector2(b.node.global_position.x, b.node.global_position.z)
	var spots: Array = _village.clear_spots.filter(func(cs: Array) -> bool: return area.has_point(cs[0]))
	var drop := func(p: Vector2) -> bool:
		if not avoid.is_empty() and Geometry2D.is_point_in_polygon(p, avoid):
			return true
		for cs: Array in spots:
			if p.distance_to(cs[0]) < cs[1] * 0.6:
				return true
		return thin and gen.cell_at(p) == id and _trampled(p)
	if fader == null:
		Vegetation.hide_instances(self, area, drop)
		return
	for it: Array in fader.scan(self, area):
		if drop.call(it[2]):
			fader.fade(it[0], it[1], InstanceFader._hash01(it[0], it[1]) * InstanceFader.STAGGER, InstanceFader.FLATTEN, center)


## Tufts in `area` for which `drop(Vector2)` holds are trampled flat,
## staggered (a farm's field spreading over them, see Land).
func clear_where(area: Rect2, drop: Callable, from: Vector2) -> void:
	if fader == null:
		Vegetation.hide_instances(self, area, drop)
		return
	for it: Array in fader.scan(self, area):
		if drop.call(it[2]):
			fader.fade(it[0], it[1], InstanceFader._hash01(it[0], it[1]) * InstanceFader.STAGGER, InstanceFader.FLATTEN, from)


## The ground kept open for a fight (Village.open_spots): the shader treads
## the grass down there.
func show_low() -> void:
	var low := PackedVector4Array()
	for o: Vector4 in _village.open_spots:
		if o.w > 0.0 and low.size() < MAX_LOW:
			low.append(o)
	material.set_shader_parameter("low_count", low.size())
	low.resize(MAX_LOW)
	material.set_shader_parameter("low_spots", low)


## The footprint grown by the grass-free margin around buildings.
static func _grown(b: PlacedBuilding) -> PackedVector2Array:
	var grown := Geometry2D.offset_polygon(b.footprint, 0.5)
	return grown[0] if not grown.is_empty() else PackedVector2Array()


## Trampled village ground keeps a quarter of its grass (stable per position).
static func _trampled(p: Vector2) -> bool:
	return float(hash(Vector2i(roundi(p.x * 64.0), roundi(p.y * 64.0))) & 0xFFFF) / 65535.0 > 0.25


## Shows chunks near the view; everything off when zoomed far out.
func update_lod(center: Vector2, radius: float, zoom: float) -> void:
	var allow := zoom < MAX_ZOOM
	var r := radius + CHUNK
	for i in _chunks.size():
		var ch: Array = _chunks[i]
		var on: bool = allow and (ch[0] as Vector2).distance_to(center) < r
		if _shown.get(i, not on) != on:
			_shown[i] = on
			(ch[1] as Node3D).visible = on


func _scatter_row(zi: int) -> void:
	var gen := _gen
	var s := gen.settings
	var highland := s.map_type == LandSettings.MapType.ROCKY_HIGHLANDS
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(Vector2i(s.world_seed + 9, zi))
	var out := []
	var r2 := pow(_side * STEP * 0.5, 2.0)
	var road_clear := TerrainBuilder.ROAD_TRACK_HALF + 0.2 # up to the slim track
	# On the bog tall reeds stand farther back on the viewer's side, or they
	# hide the old plank road.
	var front := LandGenerator.HIGHLAND_CLIFFS.TO_CAMERA * REEDS_BACK
	# Asked of every tuft, so looked up once (calls and shared lists make the
	# worker threads wait for each other).
	var strip := gen.roads_by_strip(_origin.y + zi * STEP, _origin.y + (zi + 1) * STEP, road_clear + (REEDS_BACK * 2.0 if highland else 0.0))
	var road_boxes: Array[Rect2] = strip[0]
	var road_lines: Array[PackedVector2Array] = strip[1]
	var decked := not gen.deck_cells.is_empty()
	var ledges := gen.cliff_tops
	var lake := s.map_type == LandSettings.MapType.LAKE_TOWN
	var town := _village.cells
	var bare_at := _bare
	var stony := not bare_at.is_empty()
	var spots: Array = []
	for cs: Array in _village.clear_spots:
		# (Typed first: Godot 4.5 can crash when worker threads run sums or
		# comparisons on untyped values, `match` too, for the first time at once.)
		var at: Vector2 = cs[0]
		var wide: float = cs[1]
		var bare := wide * 0.6
		if at.y + bare >= _origin.y + zi * STEP and at.y - bare <= _origin.y + (zi + 1) * STEP:
			spots.append(cs)
	for xi in _side:
		var p := _origin + (Vector2(xi, zi) + Vector2(rng.randf(), rng.randf())) * STEP
		if p.length_squared() > r2:
			continue
		# Wild patches: dense stands where the noise is high, gaps where low.
		var n := _density.get_noise_2dv(p) * 0.5 + 0.5
		var b2 := _overlay.sample_biome2(p)
		if b2.b > 0.45:
			continue # footpath
		# Swamps are thick with reeds, lush forest with undergrowth.
		# Swamps: scattered reed tufts between the pools, not a carpet.
		var d := maxf(smoothstep(0.3, 0.65, n) * (1.0 - b2.g * 0.5), b2.r * 0.7)
		var keep := d * 0.9 + 0.1
		var thin := rng.randf() > keep
		if thin and not lake:
			continue
		if decked and gen.on_deck(p):
			continue # planks (LandGenerator decks)
		var y := gen.surface_at(p)
		# The meadow runs on over the cliffs' ledges.
		var ledge := -INF
		if highland:
			var at := ((p - gen.terrain_origin) / gen.terrain_step).floor()
			if ledges.has(int(at.y) * gen.terrain_side + int(at.x)):
				ledge = gen.cliff_top(p)
		if ledge > -INF:
			y = ledge
		var river := gen.water_at(p)
		var water := maxf(s.water_level, river)
		# The great lake's reed beds: thick stands in patches along its shore,
		# out into the shallows; open bank between them.
		var bed := 0.0
		if lake and river == -INF and y < water + 0.45 and y > water - 0.45:
			if gen.lake_mask(p / s.cell_size) > 0.04: # (the marsh behind keeps its own)
				bed = smoothstep(0.42, 0.6, _kind.get_noise_2d(p.x + 300.0, p.y) * 0.5 + 0.5)
		if thin and bed < 0.35:
			continue
		if (highland and y < water - 0.2) or (not highland and (river > -INF or (y < water - 0.05 and bed < 0.5))):
			continue
		var bank := y < water + (0.32 if highland else 0.15) or bed > 0.35
		if bank and rng.randf() > 0.7 + bed * 0.3:
			continue # sparse reeds along the banks
		var slope := absf(gen.surface_at(p + Vector2(0.5, 0)) - y) + absf(gen.surface_at(p + Vector2(0, 0.5)) - y)
		if ledge > -INF:
			slope = 0.1
		if slope > 0.7:
			continue
		var b := _overlay.sample_biome(p)
		# Dense stands can run up the shoulders of a ledge. Sparse grassy
		# patches stay on the benches, and cliff footprints still reject tufts.
		var turf_slope := lerpf(0.24, 0.39, smoothstep(0.51, 0.67, n))
		var rocky_turf := highland and (bank or (slope < turf_slope and n > 0.47))
		if b.g > 0.3 or (b.a > 0.35 and not rocky_turf):
			continue # fields, rocks
		if b2.r < 0.3 and b.r > 0.15 and rng.randf() < smoothstep(0.15, 0.5, b.r):
			continue # forest floor: only stray clumps at the edges
		var on_road := false
		var reeds := highland and (b2.g > 0.4 or bank)
		for k in road_boxes.size():
			if not on_road and road_boxes[k].has_point(p):
				var line := road_lines[k]
				for j in line.size() - 1:
					if Geometry2D.get_closest_point_to_segment(p, line[j], line[j + 1]).distance_to(p) < road_clear \
							or (reeds and Geometry2D.get_closest_point_to_segment(p - front, line[j], line[j + 1]).distance_to(p - front) < road_clear + REEDS_BACK * 0.6):
						on_road = true
						break
		if on_road:
			continue
		var id := gen.cell_at(p)
		if id >= 0 and town.has(id):
			if rng.randf() > 0.25:
				continue # trampled village ground
			var inside := false
			for poly: PackedVector2Array in _avoid:
				if Geometry2D.is_point_in_polygon(p, poly):
					inside = true
					break
			if inside:
				continue
		var spot := false
		for cs: Array in spots:
			var wide: float = cs[1]
			if p.distance_to(cs[0]) < wide * 0.6:
				spot = true
				break
		if spot:
			continue
		var k := _kind.get_noise_2dv(p) * 0.5 + 0.5
		var t: int
		if b2.g > 0.4 or bank:
			t = WILD # reeds
		elif d < 0.25:
			t = TUFT
		elif d > 0.6 and k > 0.55:
			t = WILD
		elif d > 0.5 and k < 0.35:
			t = CLUMP
		else:
			t = MEADOW if rng.randf() < 0.75 else TUFT
		var sc := lerpf(0.75, 1.3, d) * rng.randf_range(0.8, 1.2)
		if highland and bank:
			sc *= 1.22
		elif rocky_turf and b.a > 0.35:
			sc *= 0.74
		var basis := Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(sc, sc * rng.randf_range(0.85, 1.15), sc))
		if ledge == -INF and gen.cliff_at(p, id):
			continue
		if bed > 0.35 and not (id >= 0 and town.has(id)):
			for j in 2: # (a bed's stands: closer than the raster, taller)
				var q := p + Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(0.25, 0.6)
				var tall := rng.randf_range(0.95, 1.5) * lerpf(0.8, 1.15, bed)
				out.append([WILD, Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(tall * 0.8, tall, tall * 0.8)),
					Vector3(q.x, gen.surface_at(q) - 0.03, q.y))])
		if stony and bare_at.has(Vector2i(floori(p.x / BARE_STEP), floori(p.y / BARE_STEP))):
			continue
		out.append([t, Transform3D(basis, Vector3(p.x, y - 0.03, p.y))])
	_rows[zi] = out


## One cluster: `count` blades around the center, leaning outward, each a
## 3-triangle curved blade (base quad + tip).
static func _cluster(rng: RandomNumberGenerator, count: int, h_min: float, h_max: float,
		radius: float, width: float, seed_chance: float) -> ArrayMesh:
	var v := PackedVector3Array()
	var col := PackedColorArray()
	var nrm := PackedVector3Array()
	var idx := PackedInt32Array()
	for i in count:
		var a := rng.randf() * TAU
		var dist := sqrt(rng.randf()) * radius
		var base := Vector3(cos(a), 0, sin(a)) * dist
		var out_dir := Vector3(cos(a), 0, sin(a)) if dist > 0.01 else Vector3(1, 0, 0)
		# Outer blades lean further out, inner ones stand straighter.
		var lean := deg_to_rad(rng.randf_range(12.0, 25.0) + 30.0 * dist / maxf(radius, 0.01))
		out_dir = out_dir.rotated(Vector3.UP, rng.randf_range(-0.6, 0.6))
		var h := rng.randf_range(h_min, h_max)
		var face := rng.randf() * TAU
		var side := Vector3(cos(face), 0, sin(face)) * width * rng.randf_range(0.8, 1.2) * 0.5
		var w := rng.randf()
		var seed := 1.0 if rng.randf() < seed_chance else 0.0
		# Curve: the lean grows toward the tip.
		var mid := base + out_dir * sin(lean) * h * 0.25 + Vector3.UP * h * 0.55
		var tip := base + out_dir * sin(lean) * h * 0.85 + Vector3.UP * h * cos(lean)
		var o := v.size()
		v.append_array([base - side, base + side, mid - side * 0.6, mid + side * 0.6, tip])
		for f: float in [0.0, 0.0, 0.55, 0.55, 1.0]:
			col.append(Color(f, w, seed if f > 0.9 else 0.0))
			nrm.append(Vector3.UP)
		idx.append_array([o, o + 1, o + 2, o + 1, o + 3, o + 2, o + 2, o + 3, o + 4])
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = v
	arr[Mesh.ARRAY_NORMAL] = nrm
	arr[Mesh.ARRAY_COLOR] = col
	arr[Mesh.ARRAY_INDEX] = idx
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	return mesh
