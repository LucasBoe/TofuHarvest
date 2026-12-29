extends Node
## The land gives way where the player has built: round every building of
## theirs the ground is trodden bare over days and the low plants go - the
## tall grass first, then bushes, last small stones and fallen wood. It
## spreads outward from the walls, and close buildings add up: a lone hut
## gets a small yard, a village becomes one trodden ground.
##
## Trees stay (they are wood). The woodcutters take those that stand in the
## yards first (yard_tree, Villagers) - so they go too, but as wood. Mushrooms
## stay for the gatherers.
##
## Two things, each with its own reach and strength: the bare ground, painted
## into the scar texture's third channel (VegetationMasks.paint_settled, read
## by terrain_color.gdshaderinc: no nodes, no draw calls), and the plants'
## going, kept in its fourth (at). One building at a time is looked at, a
## slice per frame (BUDGET_US), whenever it aged by STEP.
## A building taken away: its ground grows over again just as slowly.
## Other folks' buildings (Village.foreign) keep the land as it is.

const DAY := 240.0
## Days a building's ground takes to be settled all the way.
static var days_full := 6.0
## How far out from its walls it gets (m), and how strong right at them (a
## lone building's): the bare ground, and the plants' going. Both light (the
## user, 2026-12-27, "for now"); medium was (5, 0.8), strong (8, 0.95).
static var ground := Vector2(3.0, 0.6)
static var plants := Vector2(3.0, 0.6)
## Woodcutters take trees standing on ground this settled first (2: never).
static var yard_tree := 0.12
## Days between two looks at a building's ground.
const STEP := 0.2
const BUDGET_US := 400
## The texture goes to the graphics card at most this often (real seconds).
const UPLOAD := 1.0
## These leave less of a mark (a fire in the wild, a barn by its fields).
const LIGHT := {"campfire": 0.5, "farm": 0.75, "stone_tower": 0.75, "bridge": 0.0}
## From how settled ground on each kind goes (from .. to, tuft by tuft), and
## how far below that it comes back.
const GRASS := Vector2(0.14, 0.75)
const BUSHES := Vector2(0.28, 0.55)
const LITTER := Vector2(0.45, 0.8)
const BACK := 0.12
const BLOCK := 8.0

class Yard:
	var b: PlacedBuilding
	var days := 0.0
	## `days` as last painted.
	var shown := -1.0
	var gone := false
	## The texels it reaches (of the masks' raster), and each one's distance
	## from the walls.
	var box := Rect2i()
	var dist := PackedFloat32Array()
	var weight := 1.0
	## This look's reach and strength: the ground's, the plants'.
	var g := Vector2.ZERO
	var p := Vector2.ZERO


var map: Land
var _yards: Array[Yard] = []
var _next := 0
var _look := 0.0
var _upload := 0.0
var _dirty := false
## The yard being painted, the ones reaching into it, and the row (then the
## block of plants) it is at.
var _job: Yard
var _near: Array[Yard] = []
var _row := 0
var _plants_left: Array[Vector2i] = []
## Block -> its low plants: [MultiMesh, index, place, transform, goes at,
## gone, is grass].
var _blocks := {}


## A new map: nothing settled yet.
func setup(p_map: Land) -> void:
	map = p_map
	_yards.clear()
	_blocks.clear()
	_job = null
	_next = 0
	_dirty = false
	map.overlay.settled = self


## The plants grew anew (a road was laid): they go again.
func replant() -> void:
	_blocks.clear()
	for y in _yards:
		y.shown = -1.0


## How far the plants at p have given way (0..1).
func at(p: Vector2) -> float:
	return map.overlay.settled_at(p)


func _process(delta: float) -> void:
	if map == null:
		return
	_look -= delta
	if _look <= 0.0:
		_look = 1.0
		_find_buildings()
	for y in _yards:
		y.days = clampf(y.days + (-delta if y.gone else delta) / DAY, 0.0, days_full)
	_upload -= delta / maxf(Engine.time_scale, 0.01)
	var until := Time.get_ticks_usec() + BUDGET_US
	if _job == null:
		_pick_job()
	while _job != null and Time.get_ticks_usec() < until:
		_work()
	if _dirty and _upload <= 0.0:
		_dirty = false
		_upload = UPLOAD
		map.overlay.show_scars()


func _find_buildings() -> void:
	var v := map.village()
	var known := {}
	for y in _yards:
		known[y.b] = y
		y.gone = not v.buildings.has(y.b)
	for b in v.buildings:
		if not known.has(b) and b.footprint.size() > 2 and b.cell_id >= 0 \
				and not v.foreign(b.cell_id) and float(LIGHT.get(b.def_id, 1.0)) > 0.0:
			_add(b)
			return # (one at a time: finding its plants takes a moment)


func _add(b: PlacedBuilding) -> void:
	var y := Yard.new()
	y.b = b
	y.weight = float(LIGHT.get(b.def_id, 1.0))
	var o := map.overlay
	var area := Rect2(b.footprint[0], Vector2.ZERO)
	for q in b.footprint:
		area = area.expand(q)
	area = area.grow(maxf(ground.x, plants.x))
	var texel := o.biome_size / o._biome_res
	var lo := Vector2i(((area.position - o.biome_origin) / texel).floor()).maxi(0)
	var hi := Vector2i(((area.end - o.biome_origin) / texel).ceil()).mini(o._biome_res - 1)
	y.box = Rect2i(lo, hi - lo + Vector2i.ONE)
	for z in range(lo.y, hi.y + 1):
		for x in range(lo.x, hi.x + 1):
			var p := o.biome_origin + Vector2(x + 0.5, z + 0.5) * texel
			var d := 0.0
			if not Geometry2D.is_point_in_polygon(p, b.footprint):
				d = INF
				for i in b.footprint.size():
					d = minf(d, p.distance_squared_to(Geometry2D.get_closest_point_to_segment(
						p, b.footprint[i], b.footprint[(i + 1) % b.footprint.size()])))
				d = sqrt(d)
			y.dist.append(d)
	_yards.append(y)


## The next building whose ground moved on since it was last painted.
func _pick_job() -> void:
	for _n in _yards.size():
		_next = (_next + 1) % _yards.size()
		var y := _yards[_next]
		if absf(y.days - y.shown) < STEP and not (y.days != y.shown and (y.days == 0.0 or y.days == days_full)):
			if y.gone and y.days == 0.0:
				_yards.remove_at(_next)
				return
			continue
		_job = y
		_row = 0
		y.shown = y.days
		_near = _yards.filter(func(o: Yard) -> bool: return o.box.intersects(y.box))
		for o in _near:
			var part := clampf(o.days / days_full, 0.0, 1.0)
			var grown := Vector2(sqrt(part), o.weight * minf(part * 2.0, 1.0))
			o.g = (ground * grown).max(Vector2(0.01, 0.0))
			o.p = (plants * grown).max(Vector2(0.01, 0.0))
		_plants_left.clear()
		var m := map.overlay
		var texel := m.biome_size / m._biome_res
		var from := Vector2i(((m.biome_origin + Vector2(y.box.position) * texel) / BLOCK).floor())
		var to := Vector2i(((m.biome_origin + Vector2(y.box.end) * texel) / BLOCK).floor())
		var fresh := []
		for bz in range(from.y, to.y + 1):
			for bx in range(from.x, to.x + 1):
				_plants_left.append(Vector2i(bx, bz))
				if not _blocks.has(_plants_left[-1]):
					fresh.append(_plants_left[-1])
		if not fresh.is_empty():
			_find_plants(fresh)
		return


## One row of the job's ground, then one block of its plants.
func _work() -> void:
	if _row < _job.box.size.y:
		var w := _job.box.size.x
		# What nature keeps: of the ground, of the plants.
		var turf := PackedFloat32Array()
		turf.resize(w)
		turf.fill(1.0)
		var green := turf.duplicate()
		var z := _job.box.position.y + _row
		for y in _near:
			if z < y.box.position.y or z >= y.box.end.y:
				continue
			var x0 := maxi(_job.box.position.x, y.box.position.x)
			var x1 := mini(_job.box.end.x, y.box.end.x)
			var i := (z - y.box.position.y) * y.box.size.x + x0 - y.box.position.x
			var j := x0 - _job.box.position.x
			for _x in range(x0, x1):
				var d := y.dist[i]
				if d < y.g.x:
					turf[j] *= 1.0 - y.g.y * (1.0 - smoothstep(0.0, y.g.x, d))
				if d < y.p.x:
					green[j] *= 1.0 - y.p.y * (1.0 - smoothstep(0.0, y.p.x, d))
				i += 1
				j += 1
		map.overlay.paint_settled(_job.box.position.x, z, turf, green)
		_dirty = true
		_row += 1
	elif not _plants_left.is_empty():
		_plants(_plants_left.pop_back())
	else:
		_job = null


# --- plants ------------------------------------------------------------

## Lists the low plants standing in `blocks`.
func _find_plants(blocks: Array) -> void:
	var area := Rect2(Vector2(blocks[0]) * BLOCK, Vector2.ONE * BLOCK)
	for b: Vector2i in blocks:
		_blocks[b] = []
		area = area.merge(Rect2(Vector2(b) * BLOCK, Vector2.ONE * BLOCK))
	for root: Node in [map._grass, map._props]:
		var grass := root == map._grass
		for it: Array in map._fader.scan(root, area):
			var mm: MultiMesh = it[0]
			var i: int = it[1]
			var p: Vector2 = it[2]
			var b := Vector2i((p / BLOCK).floor())
			if not blocks.has(b):
				continue
			var span := GRASS
			if not grass:
				# Not the trees (wood), the mushrooms (food), the herbs, the big boulders.
				if String(mm.get_meta("kind", "")) in ["mushroom", "herb"] or map._fader.watched.has(mm) \
						or InstanceFader.height_of(mm, i) > InstanceFader.TALL:
					continue
				span = BUSHES if _is_bush(mm) else LITTER
			_blocks[b].append([mm, i, p, mm.get_instance_transform(i),
				lerpf(span.x, span.y, InstanceFader._hash01(mm, i)), false, grass])


var _bush_meshes := {}

func _is_bush(mm: MultiMesh) -> bool:
	if _bush_meshes.is_empty():
		for path: String in Vegetation.BUSHES:
			_bush_meshes[Vegetation.model_mesh(path)] = true
	return _bush_meshes.has(mm.mesh)


func _plants(b: Vector2i) -> void:
	for it: Array in _blocks.get(b, []):
		if not is_instance_valid(it[0]):
			continue
		var p: Vector2 = it[2]
		var s := at(p)
		if not it[5] and s > it[4]:
			if map._fader.is_taken(it[0], it[1]):
				continue # (gone already: built over, or worn away)
			it[5] = true
			map._fader.fade(it[0], it[1], randf() * 3.0, InstanceFader.FLATTEN if it[6] else InstanceFader.SINK)
		elif it[5] and s < it[4] - BACK:
			it[5] = false
			# (Not on ground ploughed or trodden meanwhile.)
			if map.overlay.sample_biome(p).g < 0.2 and map.worn.at(p) < 0.12:
				map._fader.restore(it[0], it[1], it[3])
