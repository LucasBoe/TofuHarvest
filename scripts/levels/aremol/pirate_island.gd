extends Node3D
## The pirates' island in Aremol's lake (Chapter II, economic route): the lake
## town's old shipbuilding yard, taken by outlaws and made their stronghold.
## The place only - no story, no battle of its own. Its men: pirates.gd.
##
## A child of the Land, laid out like Splintered Bog's places: with the map
## (group "old_walls": lay_out) it shapes the ground - slipways and beaches cut
## into the banks, level yards, jetties as real decks (LandGenerator.deck_at,
## so people walk and boats land on them), trodden ways. Once the map is made
## (Land.generated: build) it stands up: one mesh for all that is timber, a
## few fires, the boats.
##
## Everything is counted from HEART on the screen: right, down (m).

const THINGS := preload("res://scripts/levels/aremol/pirate_things.gd")
const LIFE := preload("res://scripts/core/village/town_life.gd")
const FLAME := Color(1.0, 0.6, 0.26)
const HEART := Vector2(-5.5, -29.0)
const VIEW := deg_to_rad(30.0)
const RIGHT := Vector2(0.8660254, -0.5)
const DOWN := Vector2(0.5, 0.8660254)
const JETTY_Y := 0.5
## Land's edge kept out of the raster of decks (m round the island).
const REACH := 26.0

## The layout. slips: [from, to] down the bank (its width is SLIP_W). walls: runs [[points], which side is out]; the gaps
## between runs are the ways in. beaches: [at the water's edge, inland, width].
## yards: level ground [at, radius, share levelled]; ways: trodden lines.
## clear: no trees there [at, radius].
const PLAN := {
	"slips": [[Vector2(-0.8, 2.9), Vector2(-7.6, 8.9)], [Vector2(3.0, 8.0), Vector2(-3.4, 14.2)]],
	"hall": [Vector2(2.6, -5.0), 10.0], "tower": [Vector2(12.6, -2.6), -14.0], "shed": [Vector2(6.6, 8.6), -24.0, 0.45],
	"crane": [Vector2(-0.9, 6.9), -48.0], "cage": [Vector2(8.6, 1.2), -18.0], "fires": [[Vector2(2.4, 1.0), 1.25], [Vector2(-7.6, -2.6), 0.7], [Vector2(9.6, 14.6), 0.7]],
	"walls": [[[Vector2(-3.2, -8.4), Vector2(-4.6, -5.8), Vector2(-5.2, -2.7)], -1.0], [[Vector2(-5.4, 0.2), Vector2(-5.6, 2.2), Vector2(-6.6, 4.0)], -1.0],
		[[Vector2(3.0, 13.6), Vector2(5.0, 12.6), Vector2(7.2, 12.5)], -1.0], [[Vector2(10.0, 12.0), Vector2(12.6, 11.4), Vector2(15.2, 9.9)], -1.0]],
	"spikes": [[Vector2(-8.0, -5.0), 70.0], [Vector2(-8.2, 1.7), 105.0], [Vector2(6.4, 15.3), -8.0], [Vector2(13.0, 14.0), 18.0]],
	"jetties": [[Vector2(11.9, 6.3), Vector2(19.6, 6.6), 1.9]],
	"boats": [[Vector2(16.4, 4.2), 92.0], [Vector2(17.0, 8.9), 86.0], [Vector2(-6.6, 14.6), 205.0]],
	"beaches": [[Vector2(-11.6, -1.0), Vector2(-7.6, -1.0), 5.5], [Vector2(11.4, 20.6), Vector2(10.0, 16.2), 6.0]],
	"loot": [[Vector2(-1.6, -1.6), 12.0], [Vector2(10.6, 4.4), -30.0]], "racks": [[Vector2(5.9, -1.7), 0.0], [Vector2(-3.6, -1.9), 60.0]],
	"shelters": [[Vector2(-2.0, -5.0), 35.0], [Vector2(7.4, 4.6), -55.0], [Vector2(8.6, -5.8), -20.0]],
	"stacks": [[Vector2(3.6, 5.2), -40.0, true], [Vector2(-4.3, 2.4), 48.0, false]], "boards": [[Vector2(0.6, 4.4), -48.0]],
	"graves": [[Vector2(9.3, 8.4), -12.0], [Vector2(10.4, 8.2), -8.0], [Vector2(11.5, 8.0), -15.0], [Vector2(12.6, 7.9), -10.0], [Vector2(13.6, 8.0), -4.0]],
	"torches": [Vector2(6.9, -2.0), Vector2(18.9, 5.9), Vector2(-3.9, 4.6), Vector2(2.6, 10.9), Vector2(-10.2, 0.9), Vector2(9.0, 18.0), Vector2(-5.5, -2.2), Vector2(-5.7, -0.4), Vector2(7.6, 12.2), Vector2(9.7, 11.8), Vector2(12.5, 5.0), Vector2(-0.3, -1.9)],
	"yards": [[Vector2(2.4, 0.4), 6.6, 0.8], [Vector2(2.6, -5.0), 5.6, 0.9], [Vector2(6.6, 8.6), 4.0, 0.8], [Vector2(12.6, -2.6), 2.6, 0.9]],
	"ways": [[Vector2(-10.5, -1.0), Vector2(-3.0, -0.6), Vector2(2.4, 1.0)], [Vector2(10.6, 18.6), Vector2(8.7, 12.4), Vector2(6.0, 5.6), Vector2(2.4, 1.0)], [Vector2(2.4, 1.0), Vector2(8.4, 5.0), Vector2(12.2, 6.3)],
		[Vector2(8.4, 5.0), Vector2(11.4, -0.8)], [Vector2(2.4, 1.0), Vector2(-1.6, 3.8)], [Vector2(2.4, 1.0), Vector2(1.7, -2.5)], [Vector2(6.0, 5.6), Vector2(2.6, 8.4)]],
	"clear": [[Vector2(2.4, 0.6), 7.4], [Vector2(-3.8, 5.4), 5.0], [Vector2(0.2, 10.6), 5.0], [Vector2(6.6, 9.4), 4.4], [Vector2(11.6, 5.2), 4.4], [Vector2(12.4, -1.0), 4.6], [Vector2(-7.0, -1.6), 6.0],
		[Vector2(8.8, 13.4), 4.0], [Vector2(10.6, 17.6), 4.4], [Vector2(2.6, -5.0), 5.4], [Vector2(7.8, -4.4), 3.4], [Vector2(14.4, 9.8), 4.2], [Vector2(11.6, 21.6), 4.6], [Vector2(12.4, 14.6), 3.0], [Vector2(16.2, 12.8), 3.6]],
	# Small things lying about [what, at, degrees] (pirate_things.gd).
	"bits": [["skiff", Vector2(-9.2, 1.4), 128.0], ["skiff", Vector2(13.6, 17.4), 40.0], ["fish", Vector2(-9.8, -3.6), 20.0], ["fish", Vector2(12.6, 0.8), -30.0],
		["mark", Vector2(-10.6, -3.4), 20.0], ["mark", Vector2(8.4, 19.0), 0.0], ["cargo", Vector2(15.2, 6.0), 8.0], ["cargo", Vector2(18.6, 7.2), 30.0],
		["block", Vector2(0.4, -1.9), 0.0], ["stumps", Vector2(10.4, 9.6), 0.0], ["stumps", Vector2(5.4, 15.8), 70.0], ["kettle", Vector2(2.4, 1.0), 0.0], ["kettle", Vector2(-7.6, -2.6), 50.0]],
	# Tall grass trodden down, its edge ragged [at, radius].
	"mown": [[Vector2(-7.6, -1.2), 4.6], [Vector2(-10.6, -0.8), 2.8], [Vector2(16.6, 10.6), 2.6], [Vector2(9.6, 15.6), 3.6], [Vector2(10.8, 19.0), 2.6]],
	"wreck": [Vector2(-11.6, 10.6), 62.0],
	"open": [71, 66],
}
const SLIP_W := 3.4

var land: Land
var fires: Array[WatchFire] = []
var plan := PLAN
var _gen: LandGenerator
var _solid: Array[PackedVector2Array] = []
var _kit: THINGS
var _glow: LIFE._Quads
var _glow_mat: ShaderMaterial
## What lights the water: [where, how far, how strong].
var _lamps: Array = []
## The boats at their moorings [node, its place, its own time] and their
## outlines, for other boats to keep clear of.
var _boats: Array = []
var _t := 0.0
var _lamp_map: Texture2D
var moored: Array[PackedVector2Array] = []


func _enter_tree() -> void:
	land = get_parent() as Land
	add_to_group(&"old_walls")
	land.generated.connect(func(_s: Dictionary) -> void: build())


static func spot(q: Vector2) -> Vector2:
	return HEART + RIGHT * q.x + DOWN * q.y


## The turn that faces a thing `degrees` left of the camera.
static func turn(degrees: float) -> float:
	return VIEW + deg_to_rad(degrees)


# ---------------------------------------------------------------------------
# With the map: the ground
# ---------------------------------------------------------------------------

func lay_out(to: Land) -> void:
	if to != land:
		return
	_gen = land.generator
	for id: int in plan.open:
		_gen.cells[id].terrain = Cell.Terrain.MEADOW
	for id: int in plan.open:
		_gen.update_type_borders(id)
	for y: Array in plan.yards:
		_level(spot(y[0]), y[1], y[2])
	for s: Array in plan.slips:
		_ramp(spot(s[0]), spot(s[1]), SLIP_W, -0.75)
	for s: Array in plan.beaches:
		_ramp(spot(s[1]), spot(s[0]), s[2], 0.12)
	_lay_jetties()
	for w: Array in plan.ways:
		for i in w.size() - 1:
			_gen.trodden.append(spot(w[i]))
			_gen.trodden.append(spot(w[i + 1]))
	for y: Array in plan.yards.slice(0, 3):
		var c := spot(y[0])
		_gen.trodden_yards.append(Vector3(c.x, c.y, float(y[1]) * 0.85))


## Every raster point of the terrain within `box`: its height becomes what
## `shape` (point, height) says.
func _shape(box: Rect2, shape: Callable) -> void:
	var o := _gen.terrain_origin
	var st := _gen.terrain_step
	for z in range(maxi(0, floori((box.position.y - o.y) / st)), mini(_gen.terrain_side, ceili((box.end.y - o.y) / st) + 1)):
		for x in range(maxi(0, floori((box.position.x - o.x) / st)), mini(_gen.terrain_side, ceili((box.end.x - o.x) / st) + 1)):
			var i := z * _gen.terrain_side + x
			_gen.terrain_heights[i] = shape.call(o + Vector2(x, z) * st, _gen.terrain_heights[i])


## Level ground round `at` (its own height), only where it is dry.
func _level(at: Vector2, r: float, share: float) -> void:
	var y := _gen.surface_at(at)
	var dry := _gen.settings.water_level + 0.8
	_shape(Rect2(at, Vector2.ZERO).grow(r * 1.3), func(p: Vector2, h: float) -> float:
		return h if h < dry else lerpf(h, y, share * (1.0 - smoothstep(r * 0.7, r * 1.3, p.distance_to(at)))))


## The bank cut to a slope from `top` down to `low` over the water at `foot`.
## Only ever lower than it was, its sides easing up.
func _ramp(top: Vector2, foot: Vector2, w: float, low: float) -> void:
	var y0 := _gen.surface_at(top)
	var y1 := _gen.settings.water_level + low
	var l := top.distance_to(foot)
	var dir := (foot - top) / l
	_shape(Rect2(top, Vector2.ZERO).expand(foot).grow(w + 2.0), func(p: Vector2, h: float) -> float:
		var t := (p - top).dot(dir)
		if t < -0.2 or t > l + 2.5:
			return h
		var off := absf((p - top).cross(dir)) - w * 0.5
		var y := lerpf(y0, y1, minf(t / l, 1.15)) + smoothstep(0.0, 1.9, off) * 3.0
		return minf(h, y))


## The jetties join the raster of town decks (made to reach them): dry to
## boats and walkers alike.
func _lay_jetties() -> void:
	var st := LandGenerator.DECK_STEP
	var old := _gen._deck_h
	var ow := _gen._deck_w
	var oh := _gen._deck_hgt
	var from := _gen._deck_origin
	if old.is_empty():
		return
	var lo := from.min(HEART - Vector2.ONE * REACH)
	var hi := (from + Vector2(ow, oh) * st).max(HEART + Vector2.ONE * REACH)
	var shift := Vector2i(((from - lo) / st).ceil())
	lo = from - Vector2(shift) * st # (the town's own raster keeps its points)
	var w := ceili((hi.x - lo.x) / st)
	var t := ceili((hi.y - lo.y) / st)
	var data := PackedFloat32Array()
	data.resize(w * t)
	data.fill(-INF)
	for z in oh:
		for x in ow:
			data[(z + shift.y) * w + x + shift.x] = old[z * ow + x]
	for j: Array in plan.jetties:
		var a := spot(j[0])
		var e := spot(j[1])
		var dir := (e - a).normalized()
		var l := a.distance_to(e)
		var half := float(j[2]) * 0.5
		var box := Rect2(a, Vector2.ZERO).expand(e).grow(half + st)
		for z in range(floori((box.position.y - lo.y) / st), ceili((box.end.y - lo.y) / st)):
			for x in range(floori((box.position.x - lo.x) / st), ceili((box.end.x - lo.x) / st)):
				var p := lo + (Vector2(x, z) + Vector2(0.5, 0.5)) * st
				var at := (p - a).dot(dir)
				if at >= 0.0 and at <= l and absf((p - a).cross(dir)) <= half:
					data[z * w + x] = _gen.settings.water_level + JETTY_Y
	_gen._deck_origin = lo
	_gen._deck_w = w
	_gen._deck_hgt = t
	_gen._deck_h = data


# ---------------------------------------------------------------------------
# Stood up once the map is made
# ---------------------------------------------------------------------------

func build() -> void:
	if _gen == null:
		return
	for c in get_children():
		remove_child(c)
		c.queue_free()
	fires.clear()
	_boats.clear()
	moored.clear()
	_solid.clear()
	_glow = LIFE._Quads.new()
	_lamps.clear()
	# (Several meshes: one takes the light of eight fires and torches at most.)
	for part: Callable in [_yard, _hold, _walls, _camp]:
		_kit = THINGS.new(4417 + get_child_count())
		part.call()
		_kit.done()
		var mi := MeshInstance3D.new()
		mi.name = String(part.get_method()).trim_prefix("_").capitalize()
		mi.mesh = _kit.b.commit(_material())
		add_child(mi)
	for f: Array in plan.fires:
		_fire(spot(f[0]), f[1])
	for q: Vector2 in plan.torches:
		_flame(_on(spot(q)) + Vector3(0, THINGS.TORCH_Y, 0))
	for bt: Array in plan.boats:
		_boat(spot(bt[0]), turn(bt[1]))
	_indoors()
	_light_up()
	_settle_in()
	_lamp_map = null
	var band := preload("res://scripts/levels/aremol/pirates.gd").new()
	band.name = "Pirates"
	band.island = self
	add_child(band)


static var _mat: ShaderMaterial

## The buildings' material without the dark foot at y = 0 (one mesh for things
## standing at many heights).
static func _material() -> ShaderMaterial:
	if _mat == null:
		_mat = BuildingGen.material().duplicate() as ShaderMaterial
		_mat.set_shader_parameter("foot_shade", 1.0)
	return _mat


func _on(p: Vector2) -> Vector3:
	return Vector3(p.x, _gen.surface_at(p), p.y)


func _put(q: Vector2, degrees := 0.0) -> Vector2:
	var p := spot(q)
	_kit.put(_on(p), turn(degrees))
	return p


## A solid box `size` (across, deep) round `p`, turned as the thing there is.
func _block(p: Vector2, degrees: float, size: Vector2) -> void:
	var out := PackedVector2Array()
	for c: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
		out.append(p + Village._turned(c * size * 0.5, turn(degrees)))
	_solid.append(out)


func _yard() -> void:
	var tone := THINGS.OLD
	for i in plan.slips.size():
		_slip(i, tone)
	var c: Array = plan.crane
	_block(_put(c[0], c[1]), c[1], Vector2(3.0, 0.8))
	_kit.crane(tone)
	var s: Array = plan.shed
	_block(_put(s[0], s[1]), s[1], Vector2(6.8, 3.2))
	_kit.shed(6.5, 3.4, s[2], tone)
	for t: Array in plan.stacks:
		_block(_put(t[0], t[1]), t[1], Vector2(3.8, 1.8))
		_kit.stack(3.6, 3, tone, bool(t[2]))
	for t: Array in plan.boards:
		_block(_put(t[0], t[1]), t[1], Vector2(3.0, 1.3))
		_kit.boards(3.0, tone)
	for i in plan.graves.size():
		_put(plan.graves[i][0], plan.graves[i][1])
		_kit.grave(i)


## A slipway and the hull on it: the first one half built, the other burnt out
## to its ribs.
func _slip(i: int, tone: Color) -> void:
	var a := spot(plan.slips[i][0])
	var e := spot(plan.slips[i][1])
	var l := a.distance_to(e)
	var dir := (e - a) / l
	# Along X, down the bank toward +X.
	var yaw := atan2(-dir.y, dir.x)
	var wl := _gen.settings.water_level
	_kit.put(Vector3(a.x, 0, a.y), yaw)
	var ground := func(x: float) -> float: return maxf(_gen.surface_at(a + dir * x), wl - 0.7)
	_kit.slip(0.2, l, ground, true)
	var hl := 7.6 if i == 0 else 7.0
	var mid := l * 0.43
	var y0: float = ground.call(mid - hl * 0.4)
	var y1: float = ground.call(mid + hl * 0.4)
	var c := a + dir * mid
	var burnt := i == 1
	var lie := Basis(Vector3.UP, yaw) * Basis(Vector3.BACK, atan2(y1 - y0, hl * 0.8))
	if burnt:
		lie = lie * Basis(Vector3.RIGHT, 0.2)
	_kit.b.xf = Transform3D(lie, Vector3(c.x, (y0 + y1) * 0.5 + 0.42, c.y))
	var r := RandomNumberGenerator.new()
	r.seed = 91 + i
	if burnt:
		_kit.hull(hl, 2.7, 1.55, 9, func(k: int, j: int, _s: float) -> bool: return k < 3 and r.randf() < 0.75 - absf(j - 6.0) * 0.03 - k * 0.2, 0.95, THINGS.CHAR, THINGS.CHAR)
	else:
		# (Boards gone again from the side toward the camp: they patch with them.)
		_kit.hull(hl, 2.7, 1.55, 10, func(k: int, j: int, s: float) -> bool: return k < 2 or (k == 2 and j < 7) or (k == 3 and s < 0.0 and j < 4), 1.14, tone, THINGS.FRESH)
	_kit.cradle(hl, 2.7, 1.55, tone)
	var side := dir.orthogonal() * 1.5
	_solid.append(PackedVector2Array([c - dir * hl * 0.52 - side, c + dir * hl * 0.52 - side, c + dir * hl * 0.52 + side, c - dir * hl * 0.52 + side]))


func _hold() -> void:
	var h: Array = plan.hall
	_block(_put(h[0], h[1]), h[1], Vector2(9.2, 4.2))
	_kit.hall()
	var t: Array = plan.tower
	_block(_put(t[0], t[1]), t[1], Vector2(3.4, 3.4))
	_kit.tower()
	var c: Array = plan.cage
	_block(_put(c[0], c[1]), c[1], Vector2(2.7, 2.1))
	_kit.cage()


func _walls() -> void:
	for w: Array in plan.walls:
		var line := PackedVector3Array()
		var flat := PackedVector2Array()
		for q: Vector2 in w[0]:
			line.append(_on(spot(q)))
			flat.append(spot(q))
		_kit.wall(line, w[1])
		for poly in Geometry2D.offset_polyline(flat, 0.4, Geometry2D.JOIN_SQUARE, Geometry2D.END_BUTT):
			_solid.append(poly)
	for s: Array in plan.spikes:
		_block(_put(s[0], s[1]), s[1], Vector2(2.2, 1.0))
		_kit.spikes()


func _camp() -> void:
	for s: Array in plan.loot:
		_block(_put(s[0], s[1]), s[1], Vector2(2.4, 1.6))
		_kit.loot()
	for s: Array in plan.racks:
		_put(s[0], s[1])
		_kit.rack()
	for s: Array in plan.shelters:
		_block(_put(s[0], s[1]), s[1], Vector2(3.0, 1.2))
		_kit.shelter()
	for f: Array in plan.fires:
		_solid.append(Village._circle(_put(f[0]), 0.8))
		_kit.hearth()
	for q: Vector2 in plan.torches:
		_put(q)
		_kit.torch()
	for t: Array in plan.bits:
		var p := _put(t[1], t[2])
		if t[0] == "skiff":
			_block(p, t[2], Vector2(3.0, 1.1))
		_kit.call(t[0])
	var k: Array = plan.wreck
	var at := spot(k[0])
	_kit.put(Vector3(at.x, _gen.settings.water_level, at.y), turn(k[1]))
	_kit.wreck()
	moored.append(PackedVector2Array([at + Village._turned(Vector2(-3.6, -1.2), turn(k[1])), at + Village._turned(Vector2(3.6, -1.2), turn(k[1])),
		at + Village._turned(Vector2(3.6, 1.2), turn(k[1])), at + Village._turned(Vector2(-3.6, 1.2), turn(k[1]))]))
	for j: Array in plan.jetties:
		var a := spot(j[0])
		var e := spot(j[1])
		_kit.put(Vector3(a.x, _gen.settings.water_level, a.y), atan2(-(e - a).y, (e - a).x))
		_kit.jetty(0.0, a.distance_to(e), j[2], JETTY_Y)


func _fire(p: Vector2, size: float) -> void:
	var f := WatchFire.new()
	add_child(f)
	f.build(_on(p), size, hash(p), _gen)
	fires.append(f)
	# Not on the ground: that is one mesh for the whole map and takes eight
	# lights at most, the villages' own. The pools light it here.
	var lamp := f.get_node("FireLight") as OmniLight3D
	lamp.light_cull_mask &= ~Land.LAYER_TERRAIN
	lamp.omni_range *= 1.5
	_lamps.append([p, 8.0 + 4.0 * size, size])
	_glow.halo(_on(p) + Vector3(0, 0.7 * size, 0), 2.6 * size, FLAME)
	_pool(p, 5.0 * size, FLAME * 0.75)
	_pool(p, 9.5 * size, FLAME * 0.5)


## A torch's flame at `at`, its glow in the night air and on what lies below.
func _flame(at: Vector3, big := 1.0) -> void:
	var f := Villagers.torch_flame()
	add_child(f)
	f.position = at
	f.scale = Vector3.ONE * 2.0 * big
	f.emitting = true
	var c := Color(FLAME.r * big, FLAME.g * big, FLAME.b * big, 1.0)
	_glow.halo(at, 0.2, c * 2.0)
	_glow.halo(at, 1.5 * big, c)
	var p := Vector2(at.x, at.z)
	_pool(p, 3.0 * big, c)
	_lamps.append([p, 7.0 * big, 0.9 * big])


## A pool of light laid over the ground (or the jetty) round `p`, none on the
## water: that has its own (_light_water).
func _pool(p: Vector2, r: float, c: Color) -> void:
	const STEP := 0.5
	var n := ceili(r / STEP)
	for z in range(-n, n):
		for x in range(-n, n):
			var a := Vector2(x, z) * STEP
			if (a + Vector2.ONE * STEP * 0.5).length() > r or _gen.is_water(p + a + Vector2.ONE * STEP * 0.5, 0.0):
				continue
			var at := []
			var uv := []
			for k: Vector2 in [Vector2.ZERO, Vector2(STEP, 0), Vector2(STEP, STEP), Vector2(0, STEP)]:
				at.append(_on(p + a + k) + Vector3(0, 0.05, 0))
				uv.append((a + k) / r)
			_glow.quad(at, uv, 2.0, 0.0, c)


## By night: the fire inside the hall seen through its door, over the ground
## before it and on the sail over it; a basket burning up on the tower.
func _indoors() -> void:
	var h: Array = plan.hall
	var xf := Transform3D(Basis(Vector3.UP, turn(h[1])), _on(spot(h[0])))
	var z := THINGS.hall_front()
	var q := [Vector3(-1.55, 0.05, z), Vector3(-0.25, 0.05, z), Vector3(-0.3, 1.4, z), Vector3(-1.5, 1.4, z)]
	_glow.quad(q.map(func(v: Vector3) -> Vector3: return xf * v), [Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)], 0.0, 0.0, FLAME * 0.42)
	var out := xf * Vector3(-0.9, 0, z + 1.2)
	_pool(Vector2(out.x, out.z), 3.0, FLAME)
	_glow.halo(xf * Vector3(-0.9, 0.9, z + 0.3), 1.9, FLAME * 0.8)
	var t: Array = plan.tower
	var up := Transform3D(Basis(Vector3.UP, turn(t[1])), _on(spot(t[0]))) * THINGS.TOWER_FIRE
	_flame(up, 1.1)


func _light_up() -> void:
	_glow_mat = ShaderMaterial.new()
	_glow_mat.shader = LIFE.SHADER
	_glow_mat.set_shader_parameter("halo", 0.55)
	_glow_mat.set_shader_parameter("pool", 0.5)
	var mi: MeshInstance3D = _glow.instance("Glow", _glow_mat)
	if mi:
		add_child(mi)


## The island's fires on the lake: the town's lamp map (TownLife._paint_water)
## made to reach them, drawn into as it draws its lanterns.
func _light_water() -> void:
	var water := land._water.material_override as ShaderMaterial
	if water == null or _lamps.is_empty():
		return
	var step: float = LIFE.LAMP_STEP
	var lo := HEART - Vector2.ONE * REACH
	var hi := HEART + Vector2.ONE * REACH
	var old: Texture2D = water.get_shader_parameter("lamp_map")
	var from := Vector2.ZERO
	if old:
		from = water.get_shader_parameter("lamp_origin")
		lo = from - ((from - lo.min(from)) / step).ceil() * step
		hi = hi.max(from + old.get_size() * step)
	var size := Vector2i(((hi - lo) / step).ceil())
	var img := Image.create_empty(size.x, size.y, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	if old:
		img.blit_rect(old.get_image(), Rect2i(Vector2i.ZERO, Vector2i(old.get_size())), Vector2i(((from - lo) / step).round()))
	for l: Array in _lamps:
		var c: Vector2 = l[0]
		var r: float = l[1]
		var a := Vector2i(((c - Vector2.ONE * r - lo) / step).floor())
		var e := Vector2i(((c + Vector2.ONE * r - lo) / step).ceil())
		for y in range(maxi(0, a.y), mini(size.y, e.y)):
			for x in range(maxi(0, a.x), mini(size.x, e.x)):
				var d := (lo + Vector2(x + 0.5, y + 0.5) * step).distance_to(c)
				if d > r:
					continue
				var was := img.get_pixel(x, y)
				was.b = minf(1.0, was.b + (1.0 - d / r) * 0.6 * float(l[2]))
				if d < LIFE.POINT * 1.4:
					was.r = 1.0
				img.set_pixel(x, y, was)
	_lamp_map = ImageTexture.create_from_image(img)
	water.set_shader_parameter("lamp_map", _lamp_map)
	water.set_shader_parameter("lamp_origin", lo)
	water.set_shader_parameter("lamp_size", Vector2(size) * step)


static var _tarred: Array[ShaderMaterial] = []

## BoatGen's materials, the reed soaked in tar.
static func tarred() -> Array[ShaderMaterial]:
	if _tarred.is_empty():
		for m: ShaderMaterial in [BoatGen.material(), BoatGen.detail_material()]:
			var d := m.duplicate() as ShaderMaterial
			d.set_shader_parameter("thatch", Color(0.2, 0.17, 0.155))
			_tarred.append(d)
	return _tarred


func _boat(p: Vector2, yaw: float) -> void:
	var mi := MeshInstance3D.new()
	mi.mesh = BoatGen.build(&"war", 0)
	for i in mi.mesh.get_surface_count():
		mi.set_surface_override_material(i, tarred()[i])
	var sc := _gen.settings.cell_size / 6.0 * Village.SCALE * 0.7
	mi.transform = Transform3D(Basis(Vector3.UP, yaw).scaled(Vector3.ONE * sc), Vector3(p.x, _gen.settings.water_level, p.y))
	add_child(mi)
	var k := THINGS.new(int(p.x * 10.0))
	k.rig()
	var rig := MeshInstance3D.new()
	rig.mesh = k.b.commit(_material())
	mi.add_child(rig)
	_flame(mi.transform * THINGS.BASKET, 1.15)
	_boats.append([mi, mi.transform, randf() * TAU])
	var half := Vector2(1.0, 2.6) * sc
	var hull := PackedVector2Array()
	for c: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
		hull.append(p + Village._turned(c * half, yaw))
	moored.append(hull)


## Trees and grass off it, the walkers' ways round what stands there.
func _settle_in() -> void:
	var village := land.village()
	village.deco_footprints.append_array(_solid)
	var spots: Array = []
	for c: Array in plan.clear:
		spots.append([spot(c[0]), float(c[1])])
	village.clear_spots.append_array(spots)
	var box := Rect2(HEART, Vector2.ZERO).grow(REACH)
	Vegetation.hide_instances(land._props, box, func(q: Vector2) -> bool:
		return spots.any(func(s: Array) -> bool: return q.distance_to(s[0]) < s[1]))
	Vegetation.hide_instances(land._grass, box, func(q: Vector2) -> bool:
		for m: Array in plan.mown:
			if q.distance_to(spot(m[0])) < float(m[1]) * (0.75 + 0.4 * absf(sin(q.x * 12.9 + q.y * 78.2))):
				return true
		return _solid.any(func(s: PackedVector2Array) -> bool: return Geometry2D.is_point_in_polygon(q, s)))
	land._refresh_paths(box)


func _process(_delta: float) -> void:
	if land == null or land.heat() == null:
		return
	for f in fires:
		f.night = land.heat().night
	_t += _delta
	for b: Array in _boats:
		var at: Transform3D = b[1]
		var a := _t * 0.9 + float(b[2])
		b[0].transform = Transform3D(at.basis * Basis(Vector3.BACK, sin(a) * 0.022), at.origin + Vector3(0, sin(a * 0.73) * 0.03, 0))
	# (Whenever the town has painted its own lights anew: ours into them.)
	var water := land._water.material_override as ShaderMaterial if land._water else null
	if water and (_lamp_map == null or water.get_shader_parameter("lamp_map") != _lamp_map):
		_light_water()
	if _glow_mat:
		_glow_mat.set_shader_parameter("night", LIFE.lit_at(land.villagers().time_of_day))
