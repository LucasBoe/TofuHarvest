@tool
class_name LandGenerator
extends RefCounted
## Generates the world: a continuous terrain with rivers, and the organic cell
## grid that lies on top of it.
##
## Pipeline:
##   1. Terrain: base heightfield (hills, bowl, lakes, cliff ring, crater).
##   2. Rivers (before the grid): cheapest paths on a fine terrain raster from
##      the cliff foot down to a lake or the crater, smoothed and carved into
##      the terrain. Continuous and independent of the cells.
##   3. Grid: Poisson / hex seeds -> Voronoi via half-plane clipping -> partial
##      Lloyd relaxation -> power-diagram area equalization (equal areas while
##      shapes stay irregular) -> deterministic edge wobble.
##   4. Vegetation masks (forest, fields, flowers, rock) -> cell types.
##   5. Road graph along the cell borders; the player builds roads on it, and
##      they are drawn as smooth curves (rounded at every node).

const SQRT3 := 1.7320508075688772
const MOMENTUM := 0.7

var settings: LandSettings
var cells: Array[Cell] = []
var sites := PackedVector2Array()
var pinned := PackedByteArray()
## Power-diagram weights (distance^2). Zero = plain Voronoi.
var weights := PackedFloat32Array()
## Bucket grid for neighbor / picking lookups.
var grid_size: float = 1.0
var grid: Dictionary = {}

## Smoothed river centerlines and their water surface height per point.
var river_paths: Array[PackedVector2Array] = []
var river_surface: Array[PackedFloat32Array] = []
## River and pond water plus its steep bank, as short polygon chunks (map
## space) with their bounding boxes. Cells subtract them to get their land.
var water_polys: Array[PackedVector2Array] = []
var water_boxes: Array[Rect2] = []

## Terrain raster (the rendered surface): heights on a square grid.
var terrain_origin := Vector2.ZERO
var terrain_step := 1.0
var terrain_side := 0
var terrain_heights := PackedFloat32Array()

## Road graph over the cell-border vertices.
var road_nodes := PackedVector2Array()
var road_node_edges: Array[PackedInt32Array] = []
var road_edge_a := PackedInt32Array()
var road_edge_b := PackedInt32Array()
var road_edge_line: Array[PackedVector2Array] = [] # smooth polyline a -> b
var road_edge_cost := PackedFloat32Array()
## Built roads: edge id -> true.
var roads: Dictionary = {}
## Footbridges' walking surface (RoadBoards fills it with the roads' wood):
## each {pts: the rests along it, ys: the boards' top over each rest, half:
## how far to either side of the line someone stands on it}. See walk_at.
var bridge_decks: Array[Dictionary] = []
## Footbridges burned down (Chapter I: the outlaws'), by their middle: the
## road's wood lays charred stumps there and no deck (RoadBoards), and
## nobody walks over (WalkPaths keeps the water there solid) - within
## BURNED_R of one. Taken out again once rebuilt (Land.rebuild_bridge).
var burned_bridges := PackedVector2Array()
const BURNED_R := 3.0
## Bogs a story lays on the map once it is made (Land.add_bog; campaign
## maps): Vector4(x, z, island, r) each - swamp ground (biome2_at's swamp:
## its look, reeds, slow going) out to about r (m) from (x, z), ragged at the
## edge, and firm ground within `island` (a rise in it); fields, flowers and
## rocks drown under it (biome_at). See bog_at. Gone with a new map.
var bogs := PackedVector4Array()
## How far past a bridge's end its boards still lift a walker (m), easing
## down to the bank.
const DECK_RAMP := 0.5

var _w_vel := PackedFloat32Array()
var _offset_cache: Dictionary = {}
var _half := 0.0
var _w_max := 0.0
var _eq_area := PackedFloat32Array()
var _eq_deriv := PackedFloat32Array()
var _cand: Array[PackedInt32Array] = []
var _cand_dist: Array[PackedFloat32Array] = []
var _polys: Array[PackedVector2Array] = []
var _labels: Array[PackedInt32Array] = []
var _boundary_noise := FastNoiseLite.new()
var _elev_noise := FastNoiseLite.new()
var _res_noise := FastNoiseLite.new()
var _res_type_noise := FastNoiseLite.new()
var _ridge_noise := FastNoiseLite.new()
var _meander_noise := FastNoiseLite.new()
var _hill_noise := FastNoiseLite.new()
var _forest_noise := FastNoiseLite.new()
var _field_noise := FastNoiseLite.new()
var _flower_noise := FastNoiseLite.new()
var _swamp_noise := FastNoiseLite.new()
## Trampled footpaths (segment pairs, map space), set by the village plan.
var trodden := PackedVector2Array()
## Trampled yards: Vector3(x, z, radius) per village cell.
var trodden_yards: Array[Vector3] = []
var _rock_noise := FastNoiseLite.new()

## River carving: per raster point the highest the terrain may be ("limit")
## and the water surface there.
var _rv_origin := Vector2.ZERO
var _rv_step := 1.0
var _rv_side := 0
var _rv_limit := PackedFloat32Array()
var _rv_water := PackedFloat32Array()
const RV_NONE := 1.0e4
const BANK_K := 0.3 # steepness of the river valley walls
const POND_K := 0.12 # ponds sit in gentler, shallower bowls
## Steep valley wall beyond the visible water that counts as not buildable.
const BANK_MARGIN := 0.6
## River polygons are cut into chunks of this many centerline points.
const WATER_CHUNK := 12


func generate(p_settings: LandSettings) -> Array[Cell]:
	settings = p_settings
	var rng := RandomNumberGenerator.new()
	rng.seed = settings.world_seed
	_setup_noise()
	_offset_cache.clear()
	# 1-2. Terrain and rivers come first; the grid lies on top of them.
	_build_rivers(rng)
	_build_terrain_raster()
	# 3. Grid.
	_place_sites(rng)
	for i in settings.relax_iterations:
		_compute_voronoi()
		_relax()
	for i in settings.area_equalize_iterations:
		_compute_voronoi()
		_equalize_areas()
	_compute_voronoi()
	_build_cells()
	_symmetrize_neighbors()
	_classify()
	_build_outlines()
	# 4. Classification.
	_assign_elevation()
	_mark_river_cells()
	_build_land()
	_assign_terrain()
	# 5. Roads: graph along the cell borders; the player builds on it.
	_build_road_graph()
	roads.clear()
	burned_bridges.clear()
	bogs.clear()
	return cells


# ---------------------------------------------------------------------------
# Sites
# ---------------------------------------------------------------------------

func _setup_noise() -> void:
	var s := settings.world_seed
	_boundary_noise.seed = s
	_boundary_noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	_boundary_noise.frequency = 0.6
	_boundary_noise.fractal_octaves = 2

	_elev_noise.seed = s + 101
	_elev_noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	_elev_noise.frequency = settings.terrain_frequency
	_elev_noise.fractal_type = FastNoiseLite.FRACTAL_FBM
	_elev_noise.fractal_octaves = 4

	_ridge_noise.seed = s + 404
	_ridge_noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	_ridge_noise.frequency = 0.11
	_ridge_noise.fractal_type = FastNoiseLite.FRACTAL_RIDGED
	_ridge_noise.fractal_octaves = 2

	for pair in [[_hill_noise, 606, 0.24, 2], [_forest_noise, 707, 0.11, 3],
			[_field_noise, 808, 0.16, 1], [_flower_noise, 909, 0.22, 2], [_rock_noise, 1010, 0.2, 2], [_swamp_noise, 1111, 0.18, 2]]:
		var nz: FastNoiseLite = pair[0]
		nz.seed = s + pair[1]
		nz.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
		nz.frequency = pair[2]
		nz.fractal_octaves = pair[3]

	_meander_noise.seed = s + 505
	_meander_noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	_meander_noise.frequency = 0.035
	_meander_noise.fractal_octaves = 2

	_res_noise.seed = s + 202
	_res_noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	_res_noise.frequency = 0.22
	_res_noise.fractal_octaves = 1

	_res_type_noise.seed = s + 303
	_res_type_noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	_res_type_noise.frequency = 0.07
	_res_type_noise.fractal_octaves = 1


func _outer_radius_cells() -> float:
	return settings.map_radius * (1.0 + settings.boundary_wobble) + settings.rim_width + 2.5


func _place_sites(rng: RandomNumberGenerator) -> void:
	sites.clear()
	pinned.clear()
	if settings.seed_pattern == LandSettings.SeedPattern.POISSON:
		_place_sites_poisson(rng)
	else:
		_place_sites_hex(rng)
	_cand.clear()
	_w_vel = PackedFloat32Array()
	weights = PackedFloat32Array()
	weights.resize(sites.size())
	weights.fill(0.0)


## Hex lattice + random offset. Low jitter = near-hexagons.
func _place_sites_hex(rng: RandomNumberGenerator) -> void:
	var s := settings.cell_size
	var row_h := s * SQRT3 * 0.5
	var outer := _outer_radius_cells() * s
	var rows := int(ceil(outer / row_h)) + 1
	var cols := int(ceil(outer / s)) + 1
	for r in range(-rows, rows + 1):
		var x_off := (s * 0.5) if (r & 1) else 0.0
		for c in range(-cols, cols + 1):
			var p := Vector2(c * s + x_off, r * row_h)
			var d := p.length()
			if d > outer:
				continue
			var is_pinned := d > outer - s * 1.1
			if not is_pinned and settings.jitter > 0.0:
				# Uniform in a disk of radius jitter * s/2.
				var a := rng.randf() * TAU
				var rad := sqrt(rng.randf()) * settings.jitter * s * 0.5
				p += Vector2(cos(a), sin(a)) * rad
			sites.append(p)
			pinned.append(1 if is_pinned else 0)


## Bridson Poisson-disk sampling: blue noise with no lattice memory, which gives
## a natural mix of 5/6/7-sided cells. The outer ring stays a pinned hex ring so
## the boundary is stable.
func _place_sites_poisson(rng: RandomNumberGenerator) -> void:
	var s := settings.cell_size
	# Maximal Poisson-disk density is ~0.7 / r^2; one site per hex area -> r ~ 0.73 s (measured).
	var r := s * 0.73
	var outer := _outer_radius_cells() * s
	var inner := outer - s * 1.1
	var cs := r / sqrt(2.0)
	var bg := {}
	var pts := PackedVector2Array()
	var active := PackedInt32Array()
	var r2 := r * r
	var first := Vector2(rng.randf_range(-1, 1), rng.randf_range(-1, 1)) * s
	pts.append(first)
	active.append(0)
	bg[Vector2i(floori(first.x / cs), floori(first.y / cs))] = 0
	while not active.is_empty():
		var ai := rng.randi() % active.size()
		var base := pts[active[ai]]
		var found := false
		for _k in 24:
			var a := rng.randf() * TAU
			var d := r * (1.0 + rng.randf())
			var p := base + Vector2(cos(a), sin(a)) * d
			if p.length() > inner - s * 0.3:
				continue
			var gk := Vector2i(floori(p.x / cs), floori(p.y / cs))
			var ok := true
			for dy in range(-2, 3):
				for dx in range(-2, 3):
					var nk := Vector2i(gk.x + dx, gk.y + dy)
					if bg.has(nk) and pts[bg[nk]].distance_squared_to(p) < r2:
						ok = false
						break
				if not ok:
					break
			if ok:
				bg[gk] = pts.size()
				active.append(pts.size())
				pts.append(p)
				found = true
				break
		if not found:
			active.remove_at(ai)
	for p in pts:
		sites.append(p)
		pinned.append(0)
	# Pinned boundary ring (two staggered rings of points).
	for ring in 2:
		var rad := inner + s * 0.5 + ring * s * 0.87
		var count := int(round(TAU * rad / s))
		for k in count:
			var a := (k + ring * 0.5) * TAU / count
			sites.append(Vector2(cos(a), sin(a)) * rad)
			pinned.append(1)


func _rebuild_grid() -> void:
	grid_size = settings.cell_size
	grid.clear()
	for i in sites.size():
		var key := _grid_key(sites[i])
		var bucket: PackedInt32Array = grid.get(key, PackedInt32Array())
		bucket.append(i)
		grid[key] = bucket


func _grid_key(p: Vector2) -> Vector2i:
	return Vector2i(floori(p.x / grid_size), floori(p.y / grid_size))


## Site indices in buckets within `ring` buckets of p.
func query_sites(p: Vector2, ring: int) -> PackedInt32Array:
	var out := PackedInt32Array()
	var k := _grid_key(p)
	for dy in range(-ring, ring + 1):
		for dx in range(-ring, ring + 1):
			var key := Vector2i(k.x + dx, k.y + dy)
			if grid.has(key):
				out.append_array(grid[key])
	return out


# ---------------------------------------------------------------------------
# Voronoi (half-plane clipping) + Lloyd relaxation
# ---------------------------------------------------------------------------

func _compute_voronoi() -> void:
	if _cand.size() != sites.size():
		_rebuild_candidates()
	_polys.clear()
	_labels.clear()
	_polys.resize(sites.size())
	_labels.resize(sites.size())
	_half = settings.cell_size * 2.0
	_w_max = 0.0
	for w in weights:
		_w_max = maxf(_w_max, w)
	# Every cell is independent -> spread across cores.
	var task := WorkerThreadPool.add_group_task(_voronoi_cell, sites.size())
	WorkerThreadPool.wait_for_group_task_completion(task)


func _voronoi_cell(i: int) -> void:
	var half := _half
	var w_max := _w_max
	if true:
		var si := sites[i]
		var poly := PackedVector2Array([
			si + Vector2(-half, -half), si + Vector2(half, -half),
			si + Vector2(half, half), si + Vector2(-half, half)])
		var labels := PackedInt32Array([-1, -1, -1, -1])
		var max_r := half * sqrt(2.0)
		var wi := weights[i]
		var cand := _cand[i]
		var dists := _cand_dist[i]
		for ci in cand.size():
			var j := cand[ci]
			var d := dists[ci]
			# Candidates are sorted by d, and d/2 + c/(2d) grows with d, so once even
			# the most favorable weight can't reach the polygon, nothing further can.
			if d * 0.5 + (wi - w_max) / (2.0 * d) > max_r:
				break
			# Power bisector: (p - mid).(sj - si) <= (wi - wj) / 2
			var shift := (wi - weights[j]) / (2.0 * d)
			if d * 0.5 + shift > max_r:
				continue # can't cut the current polygon
			var sj := sites[j]
			var mid := (si + sj) * 0.5 + (sj - si) / d * shift
			var res := _clip(poly, labels, mid, sj - si, j)
			poly = res[0]
			labels = res[1]
			if poly.size() < 3:
				break
			var max_r2 := 0.0
			for v in poly:
				max_r2 = maxf(max_r2, si.distance_squared_to(v))
			max_r = sqrt(max_r2)
		_polys[i] = poly
		_labels[i] = labels


## Per-site neighbor candidates sorted by distance. Only depends on site
## positions, so it is reused across all area-equalization passes.
func _rebuild_candidates() -> void:
	_rebuild_grid()
	_cand.clear()
	_cand_dist.clear()
	_cand.resize(sites.size())
	_cand_dist.resize(sites.size())
	for i in sites.size():
		var si := sites[i]
		var by_dist: Array[Vector2] = []
		for j in query_sites(si, 3):
			if j != i:
				by_dist.append(Vector2(si.distance_squared_to(sites[j]), j))
		by_dist.sort()
		var idx := PackedInt32Array()
		var ds := PackedFloat32Array()
		idx.resize(by_dist.size())
		ds.resize(by_dist.size())
		for k in by_dist.size():
			idx[k] = int(by_dist[k].y)
			ds[k] = sqrt(by_dist[k].x)
		_cand[i] = idx
		_cand_dist[i] = ds


## Sutherland-Hodgman clip of a convex polygon against the half-plane
## (p - mid) . nrm <= 0, carrying per-edge neighbor labels.
static func _clip(poly: PackedVector2Array, labels: PackedInt32Array,
		mid: Vector2, nrm: Vector2, label: int) -> Array:
	var op := PackedVector2Array()
	var ol := PackedInt32Array()
	var n := poly.size()
	for k in n:
		var a := poly[k]
		var b := poly[(k + 1) % n]
		var da := (a - mid).dot(nrm)
		var db := (b - mid).dot(nrm)
		if da <= 0.0:
			op.append(a)
			ol.append(labels[k])
			if db > 0.0:
				op.append(a.lerp(b, da / (da - db)))
				ol.append(label)
		elif db <= 0.0:
			op.append(a.lerp(b, da / (da - db)))
			ol.append(labels[k])
	return [op, ol]


static func polygon_area(poly: PackedVector2Array) -> float:
	var a := 0.0
	var n := poly.size()
	for k in n:
		a += poly[k].cross(poly[(k + 1) % n])
	return a * 0.5


static func compactness(poly: PackedVector2Array) -> float:
	var per := 0.0
	for k in poly.size():
		per += poly[k].distance_to(poly[(k + 1) % poly.size()])
	return 4.0 * PI * polygon_area(poly) / maxf(per * per, 1e-9)


static func polygon_centroid(poly: PackedVector2Array) -> Vector2:
	var a := 0.0
	var c := Vector2.ZERO
	var n := poly.size()
	for k in n:
		var p := poly[k]
		var q := poly[(k + 1) % n]
		var cr := p.cross(q)
		a += cr
		c += (p + q) * cr
	if absf(a) < 1e-9:
		return poly[0] if n > 0 else Vector2.ZERO
	return c / (3.0 * a)


func _relax() -> void:
	for i in sites.size():
		if pinned[i]:
			continue
		sites[i] = sites[i].lerp(polygon_centroid(_polys[i]), settings.relax_strength)
	_cand.clear()


## Grow cells that are too small, shrink ones that are too big.
## Raising w_i by dw moves each of i's edges outward by ~dw / (2 d).
func _equalize_areas() -> void:
	# Mean of the free cells: keeps total area consistent with the site count
	# (Poisson sampling doesn't hit the nominal density exactly).
	var target := 0.0
	var n_free := 0
	for i in sites.size():
		if not pinned[i] and _polys[i].size() >= 3:
			target += polygon_area(_polys[i])
			n_free += 1
	target /= maxi(n_free, 1)
	_eq_area.resize(sites.size())
	_eq_deriv.resize(sites.size())
	# Fill the wobble cache serially so the workers below only read it.
	var n_sites := sites.size()
	for i in n_sites:
		for j in _labels[i]:
			if j > i:
				var key := i * n_sites + j
				if not _offset_cache.has(key):
					_offset_cache[key] = _edge_params(i, j)
	var task := WorkerThreadPool.add_group_task(_measure_cell, sites.size())
	WorkerThreadPool.wait_for_group_task_completion(task)
	var dw := PackedFloat32Array()
	dw.resize(sites.size())
	for i in sites.size():
		if pinned[i]:
			continue
		if _polys[i].size() < 3:
			dw[i] = target * 0.1
		elif _eq_deriv[i] > 1e-6:
			# Damped: the neighbors move their shared edges at the same time.
			dw[i] = (target - _eq_area[i]) / _eq_deriv[i] * 0.9
	# Momentum: regions that are uniformly too dense only shrink through their
	# border, which plain steps resolve slowly. Carrying velocity speeds that up.
	if _w_vel.size() != sites.size():
		_w_vel.resize(sites.size())
		_w_vel.fill(0.0)
	for i in sites.size():
		_w_vel[i] = _w_vel[i] * MOMENTUM + dw[i]
		weights[i] += _w_vel[i]


# ---------------------------------------------------------------------------
# Cells
# ---------------------------------------------------------------------------

## Wobbled outline area + Newton derivative dA/dw_i = sum len / (2 d_ij).
## Close neighbors make an edge very sensitive, so a fixed gain would oscillate.
func _measure_cell(i: int) -> void:
	var poly := _polys[i]
	var n := poly.size()
	if pinned[i] or n < 3:
		return
	# Measure the wobbled outline, so the edge noise is compensated too.
	_eq_area[i] = polygon_area(_make_outline(i, poly, _labels[i], false))
	var deriv := 0.0
	for k in n:
		var j := _labels[i][k]
		if j >= 0:
			deriv += poly[k].distance_to(poly[(k + 1) % n]) / (2.0 * sites[i].distance_to(sites[j]))
	_eq_deriv[i] = deriv


func _build_cells() -> void:
	cells.clear()
	cells.resize(sites.size())
	var min_edge := settings.cell_size * 0.01
	for i in sites.size():
		var c := Cell.new()
		c.id = i
		c.site = sites[i]
		# Drop degenerate edges (merging their label into the previous edge).
		var src := _polys[i]
		var lab := _labels[i]
		var poly := PackedVector2Array()
		var labels := PackedInt32Array()
		for k in src.size():
			var a := src[k]
			var b := src[(k + 1) % src.size()]
			if a.distance_to(b) < min_edge:
				continue
			poly.append(a)
			labels.append(lab[k])
		c.polygon = poly
		c.edge_neighbors = labels
		var nb := PackedInt32Array()
		for l in labels:
			if l >= 0 and not nb.has(l):
				nb.append(l)
		c.neighbors = nb
		c.area = polygon_area(poly)
		c.centroid = polygon_centroid(poly)
		c.distance = c.site.length() / settings.cell_size
		cells[i] = c


## Tiny edges dropped on one side only can leave a one-way neighbor link.
func _symmetrize_neighbors() -> void:
	for c in cells:
		for n in c.neighbors:
			if not cells[n].neighbors.has(c.id):
				cells[n].neighbors.append(c.id)


func boundary_radius(angle: float) -> float:
	var n := _boundary_noise.get_noise_2d(cos(angle) * 2.0, sin(angle) * 2.0)
	return settings.map_radius * (1.0 + settings.boundary_wobble * n)


func _classify() -> void:
	for c in cells:
		if pinned[c.id]:
			continue
		var br := boundary_radius(c.site.angle())
		if c.distance <= br:
			c.playable = true
		elif c.distance <= br + settings.rim_width:
			c.rim = true


# ---------------------------------------------------------------------------
# Terrain
# ---------------------------------------------------------------------------

## Landscape before rivers: hills, bowl, frozen lakes, cliff ring, crater.
func base_height(p: Vector2) -> float:
	var s := settings.cell_size
	var q := p / s
	var d := q.length()
	var h := _elev_noise.get_noise_2d(q.x, q.y) * settings.terrain_amplitude
	# Soft mounds on top of the rolling hills.
	var bump := _hill_noise.get_noise_2d(q.x, q.y)
	h += bump * absf(bump) * settings.hill_bumps * 1.6
	# Shallow bowl: land rises gently toward the edge.
	var t := minf(d / settings.map_radius, 1.6)
	h += t * t * settings.basin_lift
	# Wild hills ring the playable area.
	var br := boundary_radius(atan2(q.y, q.x))
	var r := smoothstep(br - 1.0, br + settings.rim_width, d)
	if r > 0.0:
		var ridge := _ridge_noise.get_noise_2d(q.x, q.y) * 0.5 + 0.5
		h += r * settings.rim_height * (0.6 + 0.8 * ridge)
	# Sunken crater floor at the center (the city site).
	if settings.crater_radius > 0.0:
		var m := 1.0 - smoothstep(settings.crater_radius * 0.5, settings.crater_radius * 2.0, d)
		h = lerpf(h, settings.water_level - settings.crater_depth * 0.5, m)
	return h


## Analytic terrain height including the carved river valleys.
func height_at(p: Vector2) -> float:
	return minf(base_height(p), _sample_grid(_rv_limit, _rv_origin, _rv_step, _rv_side, p, RV_NONE))


## Height of the rendered terrain surface at p (exactly matches the mesh
## triangles, so anything placed with it sits flush on the ground).
func surface_at(p: Vector2) -> float:
	if terrain_side < 2:
		return height_at(p)
	var g := (p - terrain_origin) / terrain_step
	var xi := clampi(floori(g.x), 0, terrain_side - 2)
	var zi := clampi(floori(g.y), 0, terrain_side - 2)
	var fx := clampf(g.x - xi, 0.0, 1.0)
	var fz := clampf(g.y - zi, 0.0, 1.0)
	var i := zi * terrain_side + xi
	var h00 := terrain_heights[i]
	var h10 := terrain_heights[i + 1]
	var h01 := terrain_heights[i + terrain_side]
	var h11 := terrain_heights[i + terrain_side + 1]
	# Same diagonal as the mesh: (x+1, z) - (x, z+1).
	if fx + fz <= 1.0:
		return h00 + (h10 - h00) * fx + (h01 - h00) * fz
	return h11 + (h01 - h11) * (1.0 - fx) + (h10 - h11) * (1.0 - fz)


## Where someone walking stands at p: on a footbridge's boards where one
## crosses, else on the ground (surface_at). Walkers use this, not
## surface_at: over a river that is the river bed, and a walker on the bridge
## went through the water under it.
func walk_at(p: Vector2) -> float:
	var g := surface_at(p)
	for d in bridge_decks:
		var pts: PackedVector2Array = d.pts
		var ys: PackedFloat32Array = d.ys
		var half: float = d.half
		var last := pts.size() - 2
		for k in last + 1:
			var a := pts[k]
			var ab := pts[k + 1] - a
			var l := ab.length()
			if l < 1e-4:
				continue
			var dir := ab / l
			var along := (p - a).dot(dir)
			if absf((p - a).cross(dir)) > half:
				continue
			var lo := -DECK_RAMP if k == 0 else 0.0
			var hi := l + (DECK_RAMP if k == last else 0.0)
			if along < lo or along > hi:
				continue
			var h := lerpf(ys[k], ys[k + 1], clampf(along / l, 0.0, 1.0))
			var over := maxf(-along, along - l)
			if over > 0.0:
				h = lerpf(h, g, over / DECK_RAMP)
			g = maxf(g, h)
	return g


## Water at p: a lake (ground below the water level) or a river over the
## ground. `margin` widens it a little (keeps walkers off the very edge).
## The one water test for walking, building and the wet share.
func is_water(p: Vector2, margin := 0.05) -> bool:
	var g := surface_at(p)
	return g < settings.water_level + 0.03 + margin or water_at(p) > g - margin


## River water surface height at p, or -INF if there is no river. The surface
## field reaches past the banks: there is only water where it lies above the
## ground (see is_water).
func water_at(p: Vector2) -> float:
	var w := _sample_grid(_rv_water, _rv_origin, _rv_step, _rv_side, p, -RV_NONE)
	return w if w > -RV_NONE * 0.5 else -INF


static func _sample_grid(data: PackedFloat32Array, origin: Vector2, step: float, side: int,
		p: Vector2, none: float) -> float:
	if side < 2:
		return none
	var g := (p - origin) / step
	var xi := floori(g.x)
	var zi := floori(g.y)
	if xi < 0 or zi < 0 or xi >= side - 1 or zi >= side - 1:
		return none
	var fx := g.x - xi
	var fz := g.y - zi
	var i := zi * side + xi
	var a := lerpf(data[i], data[i + 1], fx)
	var b := lerpf(data[i + side], data[i + side + 1], fx)
	return lerpf(a, b, fz)


## Radius of the rendered terrain (reaches past the cliffs into the fog).
func terrain_radius() -> float:
	return (settings.map_radius * (1.0 + settings.boundary_wobble) + settings.rim_width) \
		* settings.cell_size * 1.6


## Upper bound of the terrain height (for ray marching).
func max_height() -> float:
	return settings.terrain_amplitude + settings.basin_lift * 2.6 + settings.rim_height * 1.35 + 1.0


func _build_terrain_raster() -> void:
	# Resolution scales with the cells so big maps stay affordable.
	terrain_step = settings.terrain_resolution * settings.cell_size / 6.0
	var r := terrain_radius()
	var cnt := int(ceil(r / terrain_step)) + 1
	terrain_side = cnt * 2 + 1
	terrain_origin = Vector2(-cnt, -cnt) * terrain_step
	terrain_heights = PackedFloat32Array()
	terrain_heights.resize(terrain_side * terrain_side)
	_rows.clear()
	_rows.resize(terrain_side)
	var task := WorkerThreadPool.add_group_task(_terrain_row, terrain_side)
	WorkerThreadPool.wait_for_group_task_completion(task)
	for zi in terrain_side:
		for xi in terrain_side:
			terrain_heights[zi * terrain_side + xi] = _rows[zi][xi]
	_rows.clear()


var _rows: Array[PackedFloat32Array] = []


func _terrain_row(zi: int) -> void:
	var row := PackedFloat32Array()
	row.resize(terrain_side)
	for xi in terrain_side:
		row[xi] = height_at(terrain_origin + Vector2(xi, zi) * terrain_step)
	_rows[zi] = row


func _in_crater(p: Vector2) -> bool:
	return settings.crater_radius > 0.0 and p.length() / settings.cell_size <= settings.crater_radius


func _assign_elevation() -> void:
	for c in cells:
		c.height = surface_at(c.centroid)


## Cell types come first: noise sampled at each cell's centroid, so types form
## clusters of whole cells. The painted terrain and all props follow them.
func _assign_terrain() -> void:
	var s := settings.cell_size
	for c in cells:
		if pinned[c.id]:
			continue
		var q := c.centroid / s
		var br := boundary_radius(atan2(q.y, q.x))
		# Outside the playable area the woods close in.
		var edge := smoothstep(br + 0.3, br + 2.5, q.length())
		var rock := _rock_noise.get_noise_2d(q.x, q.y)
		var forest := _forest_noise.get_noise_2d(q.x, q.y) + edge * 0.9
		var field := _field_noise.get_noise_2d(q.x + 40.0, q.y)
		var flowers := _flower_noise.get_noise_2d(q.x, q.y + 40.0)
		if height_at(c.centroid) < settings.water_level:
			c.terrain = Cell.Terrain.LAKE
		elif _cover(rock, settings.rock_amount, 0.0) > 0.5:
			c.terrain = Cell.Terrain.ROCKY
		elif _cover(forest, settings.forest_amount, 0.0) > 0.5:
			c.terrain = Cell.Terrain.FOREST
		elif edge < 0.5 and _cover(field, settings.field_amount, 0.0) > 0.5:
			c.terrain = Cell.Terrain.FIELD
		elif _cover(flowers, settings.flower_amount, 0.0) > 0.5:
			c.terrain = Cell.Terrain.FLOWERS
		else:
			c.terrain = Cell.Terrain.MEADOW
	_assign_wild_biomes()
	_build_type_borders()


## Swampland on low ground and by ponds, lush forest around dark forests,
## and additional swampland in low meadows and along wetland edges.
func _assign_wild_biomes() -> void:
	var open := [Cell.Terrain.MEADOW, Cell.Terrain.FLOWERS, Cell.Terrain.FIELD]
	var s := settings.cell_size
	var lowland_height := settings.water_level + settings.terrain_amplitude * 0.6
	for c in cells:
		if pinned[c.id] or not c.playable or not open.has(c.terrain):
			continue
		var by_pond := false
		for nb in c.neighbors:
			by_pond = by_pond or cells[nb].terrain == Cell.Terrain.LAKE
		var low := height_at(c.centroid) < lowland_height
		var q := c.centroid / s
		if (by_pond or low) and _cover(_swamp_noise.get_noise_2d(q.x, q.y), settings.swamp_amount, 0.0) > 0.5:
			c.terrain = Cell.Terrain.SWAMP
	# Swamps spread one ring into the open cells around them.
	var core_swamp: Array[int] = []
	for c in cells:
		if c.terrain == Cell.Terrain.SWAMP:
			core_swamp.append(c.id)
	for id: int in core_swamp:
		for nb in cells[id].neighbors:
			var o := cells[nb]
			var roll := float(hash(Vector2i(settings.world_seed + 5, nb)) % 1000) / 1000.0
			if not pinned[nb] and o.playable and open.has(o.terrain) and roll < 0.35:
				o.terrain = Cell.Terrain.SWAMP
	# Give water and existing swamps a band of damp ground before converting meadows.
	var wetland_edges := {}
	for c in cells:
		if c.has_river or c.terrain == Cell.Terrain.SWAMP or c.terrain == Cell.Terrain.LAKE:
			wetland_edges[c.id] = true
			for nb in c.neighbors:
				wetland_edges[nb] = true
	var meadow_swamp_amount := 1.0 - pow(1.0 - settings.swamp_amount, 3.0)
	for c in cells:
		if pinned[c.id] or not c.playable or not (open.has(c.terrain)):
			continue
		var by_forest := false
		var near_wetland := wetland_edges.has(c.id)
		for nb in c.neighbors:
			by_forest = by_forest or cells[nb].terrain == Cell.Terrain.FOREST
			near_wetland = near_wetland or wetland_edges.has(nb)
		var roll := float(hash(Vector2i(settings.world_seed, c.id)) % 1000) / 1000.0
		if by_forest and roll < settings.lush_amount:
			c.terrain = Cell.Terrain.LUSH_FOREST
		elif c.terrain == Cell.Terrain.MEADOW and (near_wetland or height_at(c.centroid) < lowland_height):
			var q := c.centroid / s
			if _cover(_swamp_noise.get_noise_2d(q.x, q.y), meadow_swamp_amount, 0.0) > 0.5:
				c.terrain = Cell.Terrain.SWAMP


## The settlement sits on the floor of a broad wetland, with woods on the slopes.
func shape_starting_wetland(hearth: Cell) -> void:
	var s := settings.cell_size
	var radius := 3.0 + settings.swamp_amount * 2.5
	var relief := maxf(settings.terrain_amplitude, 1.0)
	var nearby_heights := PackedFloat32Array()
	for c in cells:
		if c.playable and not c.has_river and c.terrain != Cell.Terrain.LAKE \
				and c.centroid.distance_to(hearth.centroid) <= s * radius * 0.8:
			nearby_heights.append(c.height)
	nearby_heights.sort()
	# Use local relief so a high, flat hearth site still has wooded slopes nearby.
	var upland_height := nearby_heights[floori((nearby_heights.size() - 1) * 0.75)]
	for c in cells:
		if not c.playable or c.terrain == Cell.Terrain.LAKE:
			continue
		var distance := c.centroid.distance_to(hearth.centroid) / s
		if distance > radius + 1.0:
			continue
		var q := c.centroid / s
		var wobble := _swamp_noise.get_noise_2d(q.x, q.y)
		if distance > radius + wobble:
			continue
		var slope := smoothstep(1.0, radius, distance)
		var wetland_height := minf(hearth.height + relief * lerpf(0.27, 0.12, slope), upland_height)
		if c == hearth or c.has_river or c.height <= wetland_height + relief * wobble * 0.1:
			c.terrain = Cell.Terrain.SWAMP
		else:
			c.terrain = Cell.Terrain.FOREST


## Per cell: outline segments that border a cell of another type. Borders
## between cells of the same type are ignored, so neighboring forest cells
## grow into one forest and adjacent field cells into one field.
func _build_type_borders() -> void:
	for c in cells:
		_type_border(c)


## Cell `id` changed terrain: its borders and its neighbours' again.
func update_type_borders(id: int) -> void:
	_type_border(cells[id])
	for nb in cells[id].neighbors:
		_type_border(cells[nb])


func _type_border(c: Cell) -> void:
	var segs := PackedVector2Array()
	var n := c.outline.size()
	for k in n:
		var nb := c.outline_labels[k] if k < c.outline_labels.size() else -1
		if nb >= 0 and not pinned[nb] and cells[nb].terrain == c.terrain:
			continue
		segs.append(c.outline[k])
		segs.append(c.outline[(k + 1) % n])
	c.type_border = segs


# ---------------------------------------------------------------------------
# Vegetation
# ---------------------------------------------------------------------------

## Mask value in [0, 1] for "noise is in the top `amount` share", soft edged.
static func _cover(n: float, amount: float, soft: float) -> float:
	# Simplex noise is roughly symmetric around 0 with most values in +-0.6.
	var threshold := lerpf(0.6, -0.6, clampf(amount, 0.0, 1.0))
	return smoothstep(threshold - soft, threshold + soft, n)


## Vegetation at p as Color(forest, field, flowers, rock): the cell's own
## (_biome_cell), but for a story's bog (bogs): no field, flowers or rock in it.
func biome_at(p: Vector2) -> Color:
	var b := _biome_cell(p)
	if not bogs.is_empty():
		var wet := 1.0 - bog_at(p)
		b.g *= wet
		b.b *= wet
		b.a *= wet
	return b


## A story's bog (bogs) deepens out from its firm rise over BOG_RISE (m)
## and fades to nothing at its edge, ragged by BOG_RAGGED (a share of its
## reach) from the noise.
const BOG_RISE := 3.0
const BOG_RAGGED := 0.3


## How deep in a story's bog (bogs) p is: 0 (none) to 1 (its core).
func bog_at(p: Vector2) -> float:
	var out := 0.0
	var q := p / settings.cell_size
	var wob := _hill_noise.get_noise_2d(q.x * 1.6 + 31.0, q.y * 1.6 - 17.0) \
		+ _hill_noise.get_noise_2d(q.x * 5.0 - 11.0, q.y * 5.0 + 5.0) * 0.35
	for b in bogs:
		var d := p.distance_to(Vector2(b.x, b.y))
		var edge := b.w * (1.0 + wob * BOG_RAGGED)
		var w := 1.0 - smoothstep(edge * 0.55, edge, d)
		if b.z > 0.0:
			w *= smoothstep(b.z, b.z + BOG_RISE, d + wob * 0.8)
		out = maxf(out, w)
	return out


## Vegetation at p as Color(forest, field, flowers, rock), driven by the type
## of the cell under p: each type fills its cell (or its cluster of same-type
## cells) up to an organic, noise-wobbled margin from the border to other types.
func _biome_cell(p: Vector2) -> Color:
	if height_at(p) < settings.water_level + 0.15 or water_at(p) > -INF:
		# River banks and pond shores: pebbles (rock channel), nothing else.
		return Color(0, 0, 0, 0.6 if water_at(p) > -INF else 0.0)
	var id := cell_at(p)
	if id < 0 or pinned[id]:
		return _wild_biome(p)
	var c := cells[id]
	# Distance to the nearest border with a different cell type.
	var d := INF
	var segs := c.type_border
	for k in range(0, segs.size(), 2):
		d = minf(d, p.distance_squared_to(Geometry2D.get_closest_point_to_segment(p, segs[k], segs[k + 1])))
	d = sqrt(d)
	var q := p / settings.cell_size
	var wob := _hill_noise.get_noise_2d(q.x * 1.4, q.y * 1.4) # organic edges
	var sc := settings.cell_size / 6.0
	match c.terrain:
		Cell.Terrain.FOREST:
			return Color(smoothstep(0.1 * sc, 0.9 * sc, d + wob * 0.7 * sc), 0, 0, 0)
		Cell.Terrain.LUSH_FOREST:
			# Looser woods: trees thinned by the props, see biome2_at.
			return Color(0.6 * smoothstep(0.1 * sc, 0.9 * sc, d + wob * 0.7 * sc), 0, 0, 0)
		Cell.Terrain.FIELD:
			# A field being raised spreads out from its deepest ground (from
			# the field next door, if it joins one) as `field_grow` rises.
			var lag := (1.0 - c.field_grow) * 3.4 * sc
			return Color(0, smoothstep(0.75 * sc + lag, 1.05 * sc + lag, d + wob * 0.35 * sc), 0, 0)
		Cell.Terrain.ROCKY:
			# Rock clusters inside the cell, grass between them.
			var patch := smoothstep(-0.3, 0.2, _rock_noise.get_noise_2d(q.x * 3.0, q.y * 3.0))
			return Color(0, 0, 0, smoothstep(0.5 * sc, 1.2 * sc, d + wob * 0.5 * sc) * (0.45 + 0.55 * patch))
		Cell.Terrain.FLOWERS:
			return Color(0, 0, smoothstep(0.4 * sc, 1.2 * sc, d + wob * 0.6 * sc), 0)
		Cell.Terrain.MEADOW:
			# A sprinkle of flowers and the odd bush clump (props) only.
			return Color(0, 0, 0.25 * smoothstep(0.2, 0.6, _flower_noise.get_noise_2d(q.x * 3.0, q.y * 3.0)), 0)
	return Color(0, 0, 0, 0)


## How much of a cleared forest's old dark floor still shows at p (0..1):
## its cell's forest_scar, inside the cell's margin like a forest's, in
## patches that shrink into noisy islands as it fades out.
func scar_at(p: Vector2) -> float:
	var id := cell_at(p)
	if id < 0 or pinned[id]:
		return 0.0
	var c := cells[id]
	if c.forest_scar <= 0.0:
		return 0.0
	var d := INF
	var segs := c.type_border
	for k in range(0, segs.size(), 2):
		d = minf(d, p.distance_squared_to(Geometry2D.get_closest_point_to_segment(p, segs[k], segs[k + 1])))
	d = sqrt(d)
	var q := p / settings.cell_size
	var wob := _hill_noise.get_noise_2d(q.x * 1.4, q.y * 1.4)
	var sc := settings.cell_size / 6.0
	var shape := smoothstep(0.1 * sc, 0.9 * sc, d + wob * 0.7 * sc)
	var n := clampf(_hill_noise.get_noise_2d(q.x * 4.0 + 57.0, q.y * 4.0 - 23.0) * 0.8 + 0.5, 0.0, 1.0)
	return shape * clampf(c.forest_scar * 2.0 - n, 0.0, 1.0)


## Second mask: Color(lush forest, swamp, 0, 0) - the slow ground.
func biome2_at(p: Vector2) -> Color:
	if height_at(p) < settings.water_level + 0.15 or water_at(p) > -INF:
		return Color(0, 0, 0, 1) # a = river bank / shore

	var path := 0.0
	if not trodden.is_empty():
		var q := p / settings.cell_size
		# Wobbly, narrowing footpaths.
		var dw := _hill_noise.get_noise_2d(q.x * 4.0, q.y * 4.0) * 0.35
		var dmin := INF
		for k in range(0, trodden.size(), 2):
			dmin = minf(dmin, p.distance_to(Geometry2D.get_closest_point_to_segment(p, trodden[k], trodden[k + 1])))
		path = 1.0 - smoothstep(0.15, 0.55, dmin + dw)
		for y: Vector3 in trodden_yards:
			var d := p.distance_to(Vector2(y.x, y.y)) + dw * 2.5 \
				+ _hill_noise.get_noise_2d(q.x * 1.6 + 7.0, q.y * 1.6) * y.z * 0.45
			path = maxf(path, 1.0 - smoothstep(y.z * 0.6, y.z, d))
	var base := _biome2_core(p)
	if not bogs.is_empty():
		base.g = maxf(base.g, bog_at(p))
	base.b = path
	return base


func _biome2_core(p: Vector2) -> Color:
	var id := cell_at(p)
	if id < 0 or pinned[id]:
		return Color(0, 0, 0, 0)
	var c := cells[id]
	if c.terrain != Cell.Terrain.LUSH_FOREST and c.terrain != Cell.Terrain.SWAMP:
		return Color(0, 0, 0, 0)
	var d := INF
	var segs := c.type_border
	for k in range(0, segs.size(), 2):
		d = minf(d, p.distance_squared_to(Geometry2D.get_closest_point_to_segment(p, segs[k], segs[k + 1])))
	d = sqrt(d)
	var q := p / settings.cell_size
	var wob := _hill_noise.get_noise_2d(q.x * 1.4, q.y * 1.4)
	var sc := settings.cell_size / 6.0
	if c.terrain == Cell.Terrain.LUSH_FOREST:
		return Color(smoothstep(0.1 * sc, 0.9 * sc, d + wob * 0.7 * sc), 0, 0, 0)
	# Wide ramp: the bog creeps in gradually from the cell border.
	return Color(0, smoothstep(0.0, 2.0 * sc, d + wob * 1.0 * sc), 0, 0)


## Beyond the cells: mostly forest, from noise.
func _wild_biome(p: Vector2) -> Color:
	var q := p / settings.cell_size
	var forest := _cover(_forest_noise.get_noise_2d(q.x, q.y) + 0.9, settings.forest_amount, 0.05)
	return Color(forest, 0, 0, 0)


# ---------------------------------------------------------------------------
# Rivers (generated on the terrain, before the grid)
# ---------------------------------------------------------------------------

## Each river is the cheapest path over a fine terrain raster from a source on
## the cliff foot to a lake, the crater, or an earlier river. Cost favors low
## ground, punishes climbing and gets meander noise. The path is smoothed,
## given a monotonically falling water surface and carved into the terrain.
func _build_rivers(rng: RandomNumberGenerator) -> void:
	river_paths.clear()
	river_surface.clear()
	water_polys.clear()
	water_boxes.clear()
	_rv_step = 1.0
	var r_play := settings.map_radius * (1.0 + settings.boundary_wobble) * settings.cell_size
	var r_rv := terrain_radius()
	var cnt := int(ceil(r_rv / _rv_step)) + 1
	_rv_side = cnt * 2 + 1
	_rv_origin = Vector2(-cnt, -cnt) * _rv_step
	_rv_limit = PackedFloat32Array()
	_rv_limit.resize(_rv_side * _rv_side)
	_rv_limit.fill(RV_NONE)
	_rv_water = PackedFloat32Array()
	_rv_water.resize(_rv_side * _rv_side)
	_rv_water.fill(-RV_NONE)
	if settings.river_count <= 0:
		return

	# Path-finding raster (coarser) over the playable disk.
	var step := 1.5
	var pc := int(ceil(r_play / step)) + 1
	var side := pc * 2 + 1
	var origin := Vector2(-pc, -pc) * step
	var count := side * side
	var h := PackedFloat32Array()
	h.resize(count)
	var inside := PackedByteArray()
	inside.resize(count)
	var sink := PackedByteArray()
	sink.resize(count)
	var h_min := INF
	for zi in side:
		for xi in side:
			var p := origin + Vector2(xi, zi) * step
			var i := zi * side + xi
			var br := boundary_radius(p.angle()) * settings.cell_size
			if p.length() > br:
				continue
			inside[i] = 1
			h[i] = base_height(p)
			h_min = minf(h_min, h[i])
			if h[i] <= settings.water_level + 0.02 or _in_crater(p):
				sink[i] = 1
	# No lake low enough? Then the lowest hollows are where rivers gather
	# (they get a pond carved there).
	var has_sink := false
	for i in count:
		if sink[i]:
			has_sink = true
			break
	if not has_sink:
		for i in count:
			if inside[i] and h[i] <= h_min + 0.35:
				sink[i] = 1
	var amp := maxf(settings.terrain_amplitude + settings.basin_lift, 0.5)
	var phase := rng.randf() * TAU
	var taken := PackedByteArray()
	taken.resize(count)
	for r in settings.river_count:
		var ang := phase + (r + rng.randf_range(-0.25, 0.25)) * TAU / settings.river_count
		var src := Vector2(cos(ang), sin(ang)) * (boundary_radius(ang) - 0.9) * settings.cell_size
		var start := _raster_index(src, origin, step, side)
		if start < 0 or not inside[start] or sink[start]:
			continue
		var path := _raster_path(start, side, origin, step, h, inside, sink, h_min, amp)
		if path.size() < 4:
			continue
		var pts := PackedVector2Array()
		for i in path:
			pts.append(origin + Vector2(i % side, i / side) * step)
			sink[i] = 1 # later rivers can join this one
		# Smooth, meander, then resample evenly.
		pts = _resample(_chaikin(pts, 3), 1.0)
		pts = _meander(pts, float(r) * 97.0)
		pts = _resample(_chaikin(pts, 2), 0.5)
		# Water surface: never rises downstream.
		var surf := PackedFloat32Array()
		var run := INF
		for p in pts:
			run = minf(run, base_height(p))
			surf.append(run - settings.river_depth * 0.25)
		# A river that doesn't reach a lake ends in a pond of its own; the
		# surface eases down to the water level over the last stretch.
		var mouth := pts[pts.size() - 1]
		if base_height(mouth) > settings.water_level:
			var ease_len := mini(24, surf.size())
			for k in ease_len:
				var i := surf.size() - ease_len + k
				var t := float(k + 1) / ease_len
				surf[i] = minf(surf[i], lerpf(surf[i], settings.water_level, t * t))
			_carve_pond(mouth)
		river_paths.append(pts)
		river_surface.append(surf)
		_carve_river(pts, surf)
	for pts in river_paths:
		_add_river_water(pts)


func _raster_index(p: Vector2, origin: Vector2, step: float, side: int) -> int:
	var g := ((p - origin) / step).round()
	if g.x < 0 or g.y < 0 or g.x >= side or g.y >= side:
		return -1
	return int(g.y) * side + int(g.x)


## Dijkstra on the 8-connected raster from `start` to the nearest sink.
func _raster_path(start: int, side: int, origin: Vector2, step: float, h: PackedFloat32Array,
		inside: PackedByteArray, sink: PackedByteArray, h_min: float, amp: float) -> PackedInt32Array:
	var count := side * side
	var dist := PackedFloat32Array()
	dist.resize(count)
	dist.fill(INF)
	var prev := PackedInt32Array()
	prev.resize(count)
	prev.fill(-1)
	var heap := _MinHeap.new()
	dist[start] = 0.0
	heap.push(0.0, start)
	var goal := -1
	var dirs := [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1),
		Vector2i(1, 1), Vector2i(-1, 1), Vector2i(1, -1), Vector2i(-1, -1)]
	var meander := settings.river_meander
	while not heap.is_empty():
		var top := heap.pop()
		var u := top.y
		if top.x > dist[u]:
			continue
		if sink[u] and u != start:
			goal = u
			break
		var ux := u % side
		var uz := u / side
		for d: Vector2i in dirs:
			var vx := ux + d.x
			var vz := uz + d.y
			if vx < 0 or vz < 0 or vx >= side or vz >= side:
				continue
			var v := vz * side + vx
			if not inside[v]:
				continue
			var length := 1.4142 if d.x != 0 and d.y != 0 else 1.0
			var low := (h[v] - h_min) / amp # prefer valleys
			var climb := maxf(h[v] - h[u], 0.0) / amp # punish going uphill
			var p := origin + Vector2(vx, vz) * step
			var wiggle := 1.0 + meander * 3.0 * (_meander_noise.get_noise_2d(p.x * 2.5, p.y * 2.5) * 0.5 + 0.5)
			var cost := length * (1.0 + 2.0 * low) * wiggle + climb * 40.0
			var nd := dist[u] + cost
			if nd < dist[v]:
				dist[v] = nd
				prev[v] = u
				heap.push(nd, v)
	var path := PackedInt32Array()
	if goal < 0:
		return path
	var cur := goal
	while cur >= 0:
		path.append(cur)
		cur = prev[cur]
	path.reverse()
	return path


## Sideways swing along the river (bends), fading out at source and mouth.
func _meander(pts: PackedVector2Array, offset: float) -> PackedVector2Array:
	var amp := settings.river_meander * 6.0
	if amp <= 0.0 or pts.size() < 3:
		return pts
	var total := 0.0
	for k in pts.size() - 1:
		total += pts[k].distance_to(pts[k + 1])
	var out := PackedVector2Array()
	var s := 0.0
	for k in pts.size():
		if k > 0:
			s += pts[k - 1].distance_to(pts[k])
		var t := (pts[mini(k + 1, pts.size() - 1)] - pts[maxi(k - 1, 0)]).normalized()
		var nrm := Vector2(-t.y, t.x)
		var fade := smoothstep(0.0, 12.0, s) * smoothstep(0.0, 12.0, total - s)
		# Two incommensurate waves + noise: bends of varying size, never regular.
		var swing := sin(s * 0.17 + offset) * 0.55 + sin(s * 0.071 + offset * 2.3) * 0.35 \
			+ _meander_noise.get_noise_1d(s * 1.2 + offset * 13.0) * 0.4
		out.append(pts[k] + nrm * swing * amp * fade)
	return out


## Evenly spaced points along a polyline.
static func _resample(pts: PackedVector2Array, spacing: float) -> PackedVector2Array:
	if pts.size() < 2:
		return pts
	var out := PackedVector2Array([pts[0]])
	var carry := 0.0
	for k in pts.size() - 1:
		var a := pts[k]
		var b := pts[k + 1]
		var seg := a.distance_to(b)
		var t := spacing - carry
		while t <= seg:
			out.append(a.lerp(b, t / seg))
			t += spacing
		carry = seg - (t - spacing)
	if out[out.size() - 1].distance_to(pts[pts.size() - 1]) > spacing * 0.3:
		out.append(pts[pts.size() - 1])
	return out


## Writes the valley into the river raster: flat bed of river_width, walls
## rising quadratically, and the water surface over the bed.
func _carve_river(pts: PackedVector2Array, surf: PackedFloat32Array) -> void:
	var half := settings.river_width * 0.5
	var reach := half + 9.0
	var cells_r := int(ceil(reach / _rv_step))
	for k in pts.size():
		var p := pts[k]
		var bed := surf[k] - settings.river_depth
		var g := ((p - _rv_origin) / _rv_step).round()
		for dz in range(-cells_r, cells_r + 1):
			for dx in range(-cells_r, cells_r + 1):
				var xi := int(g.x) + dx
				var zi := int(g.y) + dz
				if xi < 0 or zi < 0 or xi >= _rv_side or zi >= _rv_side:
					continue
				var q := _rv_origin + Vector2(xi, zi) * _rv_step
				var d := q.distance_to(p)
				if d > reach:
					continue
				var i := zi * _rv_side + xi
				var e := maxf(d - half, 0.0)
				_rv_limit[i] = minf(_rv_limit[i], bed + BANK_K * e * e)
				# Water surface reaches past the banks; the water mesh only shows
				# where it is above the carved terrain.
				if d <= half + 4.0:
					_rv_water[i] = maxf(_rv_water[i], surf[k])


## Bowl below the water level around p, so the water plane shows a pond.
func _carve_pond(p: Vector2) -> void:
	var radius := settings.cell_size * 0.55 + settings.river_width * 0.5
	var reach := radius + 10.0
	var cells_r := int(ceil(reach / _rv_step))
	var g := ((p - _rv_origin) / _rv_step).round()
	var bed := settings.water_level - settings.river_depth * 0.6
	for dz in range(-cells_r, cells_r + 1):
		for dx in range(-cells_r, cells_r + 1):
			var xi := int(g.x) + dx
			var zi := int(g.y) + dz
			if xi < 0 or zi < 0 or xi >= _rv_side or zi >= _rv_side:
				continue
			var q := _rv_origin + Vector2(xi, zi) * _rv_step
			# Slightly irregular rim.
			var wob := 1.0 + _meander_noise.get_noise_2d(q.x * 3.0, q.y * 3.0) * 0.25
			var e := maxf(q.distance_to(p) - radius * wob, 0.0)
			var i := zi * _rv_side + xi
			_rv_limit[i] = minf(_rv_limit[i], bed + POND_K * e * e)
	# Water shows where the bowl dips below the water level.
	var shore := sqrt(maxf(settings.water_level - bed, 0.0) / POND_K) + BANK_MARGIN
	var poly := PackedVector2Array()
	for k in 32:
		var dir := Vector2.from_angle(TAU * k / 32.0)
		var q := p + dir * radius
		var wob := 1.0 + _meander_noise.get_noise_2d(q.x * 3.0, q.y * 3.0) * 0.25
		poly.append(p + dir * (radius * wob + shore))
	_add_water_poly(poly)


## The river's water band (and bank) as polygons, in short overlapping
## chunks so each cell only clips against the pieces near it. In the carved
## valley the water reaches as far as the bed stays below the surface
## (bed + BANK_K * e^2 = surface -> e = sqrt(river_depth / BANK_K)); on flat
## low ground it spills wider, so the width is measured along the river.
## Runs after all rivers are carved (later ones reshape earlier valleys).
func _add_river_water(pts: PackedVector2Array) -> void:
	var carved := settings.river_width * 0.5 + sqrt(settings.river_depth / BANK_K)
	var reach := PackedFloat32Array()
	reach.resize(pts.size())
	for k in pts.size():
		var t := (pts[mini(k + 1, pts.size() - 1)] - pts[maxi(k - 1, 0)]).normalized()
		var nrm := Vector2(-t.y, t.x)
		var r := carved
		for side: float in [-1.0, 1.0]:
			var d := carved
			while d < carved + 4.5 and _river_wet(pts[k] + nrm * side * (d + 0.25)):
				d += 0.25
			r = maxf(r, d)
		reach[k] = r
	var k := 0
	while k < pts.size() - 1:
		var last := mini(k + WATER_CHUNK + 1, pts.size())
		var half := 0.0
		for i in range(k, last):
			half = maxf(half, reach[i])
		half += BANK_MARGIN
		for poly in Geometry2D.offset_polyline(pts.slice(k, last), half, Geometry2D.JOIN_ROUND, Geometry2D.END_ROUND):
			if not Geometry2D.is_polygon_clockwise(poly):
				_add_water_poly(poly)
		k += WATER_CHUNK
	# Round caps at source and mouth (offset_polyline ends them flat).
	for i: int in [0, pts.size() - 1]:
		var cap := PackedVector2Array()
		for a in 16:
			cap.append(pts[i] + Vector2.from_angle(TAU * a / 16.0) * (reach[i] + BANK_MARGIN))
		_add_water_poly(cap)


## River water over the (analytic) ground at p; the terrain raster does not
## exist yet while the rivers are laid out.
func _river_wet(p: Vector2) -> bool:
	return water_at(p) > height_at(p) - 0.05


func _add_water_poly(poly: PackedVector2Array) -> void:
	var lo := poly[0]
	var hi := poly[0]
	for q in poly:
		lo = lo.min(q)
		hi = hi.max(q)
	water_polys.append(poly)
	water_boxes.append(Rect2(lo, hi - lo))


## Per cell: its land, the outline minus water and banks. Most cells are all
## land; a river cuts a notch or splits the cell, a pond can leave a hole.
## The cell itself (outline, neighbors, type) stays as it is.
func _build_land() -> void:
	for c in cells:
		c.land = [c.outline] as Array[PackedVector2Array]
		c.land_holes = [] as Array[PackedVector2Array]
		c.land_center = c.centroid
		c.land_share = 1.0
		if c.outline.size() < 3:
			c.land_share = 0.0
			continue
		var full := absf(polygon_area(c.outline))
		var lo := c.outline[0]
		var hi := c.outline[0]
		for q in c.outline:
			lo = lo.min(q)
			hi = hi.max(q)
		var box := Rect2(lo, hi - lo)
		var pieces: Array[PackedVector2Array] = [c.outline]
		var holes: Array[PackedVector2Array] = []
		var touched := false
		for w in water_polys.size():
			if not water_boxes[w].intersects(box):
				continue
			touched = true
			var next: Array[PackedVector2Array] = []
			for piece in pieces:
				for r in Geometry2D.clip_polygons(piece, water_polys[w]):
					if Geometry2D.is_polygon_clockwise(r):
						holes.append(r)
					else:
						next.append(r)
			pieces = next
		if not touched:
			continue
		pieces.sort_custom(func(a: PackedVector2Array, b: PackedVector2Array) -> bool:
			return absf(polygon_area(a)) > absf(polygon_area(b)))
		var area := 0.0
		for piece in pieces:
			area += absf(polygon_area(piece))
		for h in holes:
			area -= absf(polygon_area(h))
		c.land = pieces
		c.land_holes = holes
		c.land_share = clampf(area / maxf(full, 1e-6), 0.0, 1.0)
		if not pieces.is_empty():
			c.land_center = polygon_centroid(pieces[0])


## p lies on the cell's land (not in its water, bank or a pond hole).
func on_land(c: Cell, p: Vector2) -> bool:
	for h in c.land_holes:
		if Geometry2D.is_point_in_polygon(p, h):
			return false
	for piece in c.land:
		if Geometry2D.is_point_in_polygon(p, piece):
			return true
	return false


func _mark_river_cells() -> void:
	for c in cells:
		c.has_river = false
	for path in river_paths:
		for k in range(0, path.size(), 2):
			var id := cell_at(path[k])
			if id >= 0:
				cells[id].has_river = true


# ---------------------------------------------------------------------------
# Cell borders
# ---------------------------------------------------------------------------

func _build_outlines() -> void:
	for c in cells:
		var res := _make_outline_full(c.id, c.polygon, c.edge_neighbors, true)
		c.outline = res[0]
		c.outline_labels = res[1]


# ---------------------------------------------------------------------------
# Roads: graph along the cell borders, built by the player
# ---------------------------------------------------------------------------

static func _vkey(p: Vector2) -> Vector2i:
	return Vector2i(roundi(p.x * 50.0), roundi(p.y * 50.0))


func _build_road_graph() -> void:
	road_nodes = PackedVector2Array()
	road_node_edges.clear()
	road_edge_a = PackedInt32Array()
	road_edge_b = PackedInt32Array()
	road_edge_line.clear()
	road_edge_cost = PackedFloat32Array()
	var index := {}
	for c in cells:
		if not c.playable:
			continue
		var labels := c.outline_labels
		var n := labels.size()
		# Walk each run of outline segments that borders one neighbor.
		for k in n:
			var nb := labels[k]
			if nb < 0 or labels[(k - 1 + n) % n] == nb:
				continue # not the start of a run
			if cells[nb].playable and nb < c.id:
				continue # each shared border once
			var line := PackedVector2Array()
			var j := k
			while labels[j] == nb and line.size() <= n:
				line.append(c.outline[j])
				j = (j + 1) % n
			line.append(c.outline[j])
			var ends: Array[int] = []
			for p: Vector2 in [line[0], line[line.size() - 1]]:
				var key := _vkey(p)
				if not index.has(key):
					index[key] = road_nodes.size()
					road_nodes.append(p)
					road_node_edges.append(PackedInt32Array())
				ends.append(index[key])
			if ends[0] == ends[1]:
				continue
			var e := road_edge_a.size()
			road_edge_a.append(ends[0])
			road_edge_b.append(ends[1])
			var smooth := _chaikin(line, 2)
			road_edge_line.append(smooth)
			# Cost: length, steepness, and a toll for bridging a river.
			var length := 0.0
			var climb := 0.0
			var wet := 0.0
			for q in smooth.size() - 1:
				var a := smooth[q]
				var b := smooth[q + 1]
				length += a.distance_to(b)
				climb += absf(surface_at(b) - surface_at(a))
				if water_at(a) > surface_at(a) - 0.05:
					wet = 1.0
			road_edge_cost.append(length + climb * 3.0 + wet * settings.cell_size)
			road_node_edges[ends[0]].append(e)
			road_node_edges[ends[1]].append(e)


func nearest_road_node(p: Vector2, max_dist: float) -> int:
	var best := -1
	var best_d := max_dist * max_dist
	for i in road_nodes.size():
		var d := road_nodes[i].distance_squared_to(p)
		if d < best_d:
			best_d = d
			best = i
	return best


## Cheapest chain of road edges from node a to node b (edge ids).
func road_path(a: int, b: int) -> PackedInt32Array:
	var out := PackedInt32Array()
	if a < 0 or b < 0 or a == b:
		return out
	var count := road_nodes.size()
	var dist := PackedFloat32Array()
	dist.resize(count)
	dist.fill(INF)
	var via := PackedInt32Array()
	via.resize(count)
	via.fill(-1)
	var heap := _MinHeap.new()
	dist[a] = 0.0
	heap.push(0.0, a)
	while not heap.is_empty():
		var top := heap.pop()
		var u := top.y
		if top.x > dist[u]:
			continue
		if u == b:
			break
		for e in road_node_edges[u]:
			var v := road_edge_b[e] if road_edge_a[e] == u else road_edge_a[e]
			# Existing roads are cheaper to follow.
			var cost := road_edge_cost[e] * (0.3 if roads.has(e) else 1.0)
			if dist[u] + cost < dist[v]:
				dist[v] = dist[u] + cost
				via[v] = e
				heap.push(dist[v], v)
	if via[b] < 0:
		return out
	var cur := b
	while cur != a:
		var e := via[cur]
		out.append(e)
		cur = road_edge_b[e] if road_edge_a[e] == cur else road_edge_a[e]
	out.reverse()
	return out


func build_roads(edges: PackedInt32Array) -> void:
	for e in edges:
		roads[e] = true


func remove_roads(edges: PackedInt32Array) -> void:
	for e in edges:
		roads.erase(e)


## A burned bridge stands within BURNED_R of p (burned_bridges).
func burned_at(p: Vector2) -> bool:
	for q in burned_bridges:
		if p.distance_squared_to(q) < BURNED_R * BURNED_R:
			return true
	return false


## Distance from p to the nearest built road (INF without roads).
func road_distance(p: Vector2) -> float:
	var best := INF
	for e: int in roads:
		var line := road_edge_line[e]
		for k in line.size() - 1:
			best = minf(best, Geometry2D.get_closest_point_to_segment(p, line[k], line[k + 1]).distance_to(p))
	return best


# ---------------------------------------------------------------------------
# Edge wobble
# ---------------------------------------------------------------------------

func _make_outline(id: int, poly: PackedVector2Array, labels: PackedInt32Array,
		use_cache := true) -> PackedVector2Array:
	return _make_outline_full(id, poly, labels, use_cache)[0]


## Raw polygon + deterministic wobble on every shared edge. Both cells sharing
## an edge produce the identical point sequence (reversed), so tiles stay watertight.
## Returns [points, per-segment neighbor labels].
func _make_outline_full(id: int, poly: PackedVector2Array, labels: PackedInt32Array,
		use_cache: bool) -> Array:
	var subdiv := maxi(settings.edge_subdivisions, 1)
	var n := poly.size()
	if settings.edge_noise <= 0.0 or subdiv < 2:
		return [poly, labels]
	var min_len := settings.cell_size * 0.12
	var out := PackedVector2Array()
	var out_l := PackedInt32Array()
	for k in n:
		var a := poly[k]
		var b := poly[(k + 1) % n]
		var nb := labels[k]
		out.append(a)
		out_l.append(nb)
		if nb < 0:
			continue
		var edge_len := a.distance_to(b)
		if edge_len < min_len:
			continue
		var i0 := mini(id, nb)
		var i1 := maxi(id, nb)
		var key := i0 * sites.size() + i1
		var params: PackedFloat32Array
		if _offset_cache.has(key):
			params = _offset_cache[key]
		else:
			params = _edge_params(i0, i1)
			if use_cache: # worker threads only read the cache
				_offset_cache[key] = params
		# Power-diagram edges are perpendicular to the site-to-site direction,
		# so displacing along it is identical from both sides.
		var perp := (sites[i1] - sites[i0]).normalized()
		var canon := Vector2(-perp.y, perp.x)
		var forward := (b - a).dot(canon) > 0.0
		var amp := minf(edge_len, settings.cell_size) * settings.edge_noise
		for j in range(1, subdiv):
			var t := float(j) / subdiv
			var tc := t if forward else 1.0 - t
			out.append(a.lerp(b, t) + perp * wobble(params, tc) * amp)
			out_l.append(nb)
	return [out, out_l]


## Random parameters of the wobble curve on the edge between cells i0 < i1.
func _edge_params(i0: int, i1: int) -> PackedFloat32Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(Vector3i(settings.world_seed, i0, i1))
	return PackedFloat32Array([rng.randf_range(-1.0, 1.0), rng.randf() * TAU, rng.randf() * TAU])


## Smooth wobble along an edge, t in [0, 1] in canonical direction; 0 at both ends.
static func wobble(params: PackedFloat32Array, t: float) -> float:
	var detail := sin(t * TAU * 1.5 + params[1]) * 0.5 + sin(t * TAU * 2.5 + params[2]) * 0.25
	return sin(PI * t) * (params[0] * 0.75 + detail * 0.5)


## Wobble displacement of point p next to raw edge k of cell c. Both cells
## sharing the edge get the identical displacement (same direction, same


static func _chaikin(pts: PackedVector2Array, iterations: int) -> PackedVector2Array:
	var cur := pts
	for _it in iterations:
		if cur.size() < 3:
			return cur
		var out := PackedVector2Array([cur[0]])
		for k in cur.size() - 1:
			out.append(cur[k].lerp(cur[k + 1], 0.25))
			out.append(cur[k].lerp(cur[k + 1], 0.75))
		out.append(cur[cur.size() - 1])
		cur = out
	return cur


# ---------------------------------------------------------------------------
# Shortest paths
# ---------------------------------------------------------------------------

class _MinHeap:
	var keys := PackedFloat32Array()
	var vals := PackedInt32Array()

	func is_empty() -> bool:
		return keys.is_empty()

	func push(k: float, v: int) -> void:
		keys.append(k)
		vals.append(v)
		var i := keys.size() - 1
		while i > 0:
			var p := (i - 1) >> 1
			if keys[p] <= keys[i]:
				break
			_swap(i, p)
			i = p

	## Removes and returns the cheapest entry.
	func pop() -> _HeapItem:
		var out := _HeapItem.new(keys[0], vals[0])
		var last := keys.size() - 1
		_swap(0, last)
		keys.resize(last)
		vals.resize(last)
		var i := 0
		while true:
			var l := i * 2 + 1
			var r := l + 1
			var m := i
			if l < last and keys[l] < keys[m]:
				m = l
			if r < last and keys[r] < keys[m]:
				m = r
			if m == i:
				break
			_swap(i, m)
			i = m
		return out

	func _swap(a: int, b: int) -> void:
		var tk := keys[a]
		keys[a] = keys[b]
		keys[b] = tk
		var tv := vals[a]
		vals[a] = vals[b]
		vals[b] = tv


class _HeapItem:
	var x: float
	var y: int

	func _init(p_x: float, p_y: int) -> void:
		x = p_x
		y = p_y


# ---------------------------------------------------------------------------
# Queries
# ---------------------------------------------------------------------------

## Cell whose outline contains p (map space), or -1.
func cell_at(p: Vector2) -> int:
	var best := -1
	var best_d := INF
	for i in query_sites(p, 1):
		var d := p.distance_squared_to(sites[i]) - weights[i]
		if d < best_d:
			best_d = d
			best = i
	if best < 0:
		return -1
	# The wobble can push the point into a neighbor; check outlines.
	if Geometry2D.is_point_in_polygon(p, cells[best].outline):
		return best
	for n in cells[best].neighbors:
		if Geometry2D.is_point_in_polygon(p, cells[n].outline):
			return n
	return best


## Area statistics over playable cells.
func area_stats() -> Dictionary:
	var areas := PackedFloat32Array()
	for c in cells:
		if c.playable:
			areas.append(polygon_area(c.outline))
	if areas.is_empty():
		return {}
	var mean := 0.0
	var mn := INF
	var mx := 0.0
	for a in areas:
		mean += a
		mn = minf(mn, a)
		mx = maxf(mx, a)
	mean /= areas.size()
	var variance := 0.0
	for a in areas:
		variance += (a - mean) * (a - mean)
	variance /= areas.size()
	var sides := 0.0
	var n_play := 0
	for c in cells:
		if c.playable:
			sides += c.polygon.size()
			n_play += 1
	# Compactness 4*pi*A/P^2 of the raw polygons: circle 1.0, hexagon 0.91.
	var comp_sum := 0.0
	var comp_min := 1.0
	var slivers := 0
	for c in cells:
		if c.playable:
			var q := compactness(c.polygon)
			comp_sum += q
			comp_min = minf(comp_min, q)
			if q < 0.72:
				slivers += 1
	return {
		"compact_avg": comp_sum / n_play,
		"compact_min": comp_min,
		"slivers": slivers,
		"count": areas.size(),
		"mean": mean,
		"cv": sqrt(variance) / mean,
		"min_ratio": mn / mean,
		"max_ratio": mx / mean,
		"avg_sides": sides / n_play,
	}

