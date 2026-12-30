class_name Nests
extends Node3D
## Monster nests in the swamps: a swamp area (swamp cells joined edge to
## edge) is split into territories of about TERRITORY cells, each with a nest
## near its middle on a cell the player can reach; swamps smaller than
## MIN_AREA are fed by the nearest nest. Round the village a map can keep
## them off (LandSettings.nest_clear) and leave the swamp nearest its fire
## to none (nest_quiet). A nest feeds its swamp: the
## monsters rising there at dusk and hiding there at daybreak are its own
## (Monsters). Spearmen sent at a nest (Spearmen; right-click it)
## poke it with their spears, by day as by night. Poked, it turns angry: its
## monsters come out of it shrieking and go for whoever is about - more of
## them for as long as it stays angry (Monsters). Poked to pieces it
## collapses in a burst of slime: its monsters burst too, and no monster
## rises or hides in that swamp again. Left in peace for a while, it mends.
## Each also keeps a few guards that never stray from it (Monsters: nest
## guards) - the ground right round a nest is the dangerous part of a swamp.
##
## Drawn like the monsters: a pixel billboard of sprites/characters/
## monster_hive.png (a horizontal strip of FRAMES frames, played at HIVE_FPS),
## its yellow eye pixels glowing in the dark (an unshaded copy of them drawn
## over it, as Monsters does), a blob shadow under it.

## A poke hit it (`pos`: the nest).
signal damaged(pos: Vector2)
## Poked to pieces.
signal destroyed(nest: Nest)

const HEALTH := 140.0
## Swamp cells per nest (a big swamp gets several); smaller swamps than
## MIN_AREA cells get none of their own.
const TERRITORY := 12
const MIN_AREA := 3
## Angry for CALM seconds after the last poke; then it mends, slowly: from
## nothing back to whole in MEND_TIME seconds (an in-game day at 1x).
const CALM := 10.0
const MEND_TIME := 240.0
const HIVE := preload("res://sprites/characters/monster_hive.png")
const FRAMES := 3
const HIVE_FPS := 3.0
## Size (world units): footprint radius and height (the art's, 18 px).
## Spearmen stand around it at RADIUS + STAND; a thrust from within RADIUS +
## REACH hits.
const HEIGHT_PX := 18.0
const HEIGHT := HEIGHT_PX * CameraController.SPRITE_PIXEL
const RADIUS := 1.0
const STAND := 0.55
const REACH := 1.25
## Kept clear of trees, bushes and grass around it (radius).
const CLEAR := RADIUS + 1.2
## The health bar's bottom above its top (art pixels).
const BAR_LIFT_PX := 3.0
## The slime it bursts into.
const SLIME := Color(0.42, 0.62, 0.2)


class Nest:
	var cells := PackedInt32Array()
	var pos := Vector2.ZERO
	var health := HEALTH
	var alive := true
	var node: Node3D
	var body: Sprite3D
	## The glowing eye pixels, over the body (its child).
	var eyes: Sprite3D
	var shadow: MeshInstance3D
	var bar: Sprite3D
	## Game seconds of the last poke.
	var poked_at := -INF
	var wobble: Tween
	var anim_t := 0.0


## Another machine has the nests (Monsters.mirror): pokes are passed on.
var mirror := false
signal asked(index: int, from: Vector2, damage: float)
var gen: LandGenerator
var _nests: Array[Nest] = []
## Swamp cell id -> its nest (alive or not).
var _by_cell := {}
var _clock := 0.0
var _rng := RandomNumberGenerator.new()
## The village's fire (INF: none) and how far nests keep from it, and the
## swamp fed by none round it (world units; LandSettings).
var _hearth := Vector2.INF
var _clear := 0.0
var _quiet := 0.0


func build(p_gen: LandGenerator, village: Village) -> void:
	gen = p_gen
	for c in get_children():
		c.queue_free()
	_nests.clear()
	_by_cell.clear()
	_rng.seed = gen.settings.world_seed + 4242
	_hearth = gen.cells[village.hearth_cell].centroid if village and village.hearth_cell >= 0 else Vector2.INF
	_clear = gen.settings.nest_clear * gen.settings.cell_size
	_quiet = gen.settings.nest_quiet * gen.settings.cell_size
	var seen := {}
	var small: Array[PackedInt32Array] = []
	for c in gen.cells:
		if c.terrain != Cell.Terrain.SWAMP or seen.has(c.id):
			continue
		var area := _fed(_area(c.id, seen))
		if area.is_empty():
			continue
		if area.size() < MIN_AREA:
			small.append(area)
		else:
			_split(area, village)
	for area in small:
		var near := nearest(gen.cells[area[0]].centroid)
		if near == null:
			_split(area, village) # (only small swamps here)
			continue
		near.cells.append_array(area)
		for id in area:
			_by_cell[id] = near


func list() -> Array[Nest]:
	return _nests


## `area` without its cells nearer the village's fire than _quiet and the
## small swamps laid by hand (LandSettings.small_swamps): fed by no nest.
func _fed(area: PackedInt32Array) -> PackedInt32Array:
	var near := _quiet > 0.0 and _hearth != Vector2.INF
	if not near and gen.settings.small_swamps.is_empty():
		return area
	var out := PackedInt32Array()
	for id in area:
		var at := gen.cells[id].centroid
		if not (near and at.distance_to(_hearth) < _quiet) and not gen.in_small_swamp(at / gen.settings.cell_size):
			out.append(id)
	return out


## The nest feeding swamp cell `id` (null if none; also once destroyed).
func at_cell(id: int) -> Nest:
	var n: Nest = _by_cell.get(id)
	return n if n and n.alive else null


## Every nest's health and whether it is angry, for the other machines.
func snapshot() -> PackedByteArray:
	var out := PackedByteArray()
	for n in _nests:
		out.append(clampi(ceili(n.health / HEALTH * 127.0), 1, 127) + (128 if angry(n) else 0) if n.alive else 0)
	return out


func apply(data: PackedByteArray) -> void:
	for i in mini(data.size(), _nests.size()):
		var n := _nests[i]
		if not n.alive:
			continue
		if data[i] == 0:
			_collapse(n)
			continue
		n.health = (data[i] & 127) / 127.0 * HEALTH
		if data[i] & 128:
			n.poked_at = maxf(n.poked_at, _clock - CALM + 1.5)


func alive_at(id: int) -> bool:
	return at_cell(id) != null


## Poked within the last CALM seconds (and still standing)?
func angry(n: Nest) -> bool:
	return n != null and n.alive and _clock - n.poked_at < CALM


## Its top (world space), over which its monsters climb out.
func top(n: Nest) -> Vector3:
	return Vector3(n.pos.x, _ground(n.pos) + HEIGHT, n.pos.y)


## Where a spear aims at it (world space): the middle of its side.
func body_point(n: Nest) -> Vector3:
	return Vector3(n.pos.x, _ground(n.pos) + HEIGHT * 0.4, n.pos.y)


## Stirs it up as a poke would, without harm: angry (again) - its monsters
## come out to defend it (Monsters), by day too.
func rouse(n: Nest) -> void:
	if n != null and n.alive:
		n.poked_at = _clock


## A spear thrust from `from` (map position) hits it for `damage`: angry
## (again), it shudders; at no health left it collapses (`destroyed`).
func poke(n: Nest, from: Vector2, damage := 1.0) -> void:
	if n == null or not n.alive or from.distance_to(n.pos) > RADIUS + REACH:
		return
	if mirror:
		asked.emit(_nests.find(n), from, damage)
	n.poked_at = _clock
	n.health -= damage
	damaged.emit(n.pos)
	if mirror:
		n.health = maxf(n.health, 1.0) # (whether it falls, the other machine says)
	if n.health <= 0.0:
		_collapse(n)
		return
	if n.wobble:
		n.wobble.kill()
	n.body.scale = Vector3(1.1, 0.88, 1.0)
	n.wobble = n.body.create_tween()
	n.wobble.tween_property(n.body, "scale", Vector3.ONE, 0.2).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


## The nest under a ray (world space), nearest to the camera, or null.
func pick(origin: Vector3, dir: Vector3) -> Nest:
	var best: Nest = null
	var best_t := INF
	for n in _nests:
		if not n.alive:
			continue
		var c := body_point(n)
		var t := (c - origin).dot(dir)
		if t > 0.0 and t < best_t and ((c - origin) - dir * t).length() < RADIUS * 1.1:
			best = n
			best_t = t
	return best


## A nest set down by a story at `pos` (e.g. round Chapter I's outlaws'
## camp: Land.add_nest), after the swamps' own: it keeps its guards as any
## (Monsters) and feeds `cells` - none of the swamps' (their monsters stay
## their own nests'), unless given.
func add(pos: Vector2, cells := PackedInt32Array()) -> Nest:
	var n := Nest.new()
	n.pos = pos
	n.cells = cells
	_add_node(n)
	for id in cells:
		_by_cell[id] = n
	_nests.append(n)
	return n


## Sets `n` down at `pos` instead (a story wants it there): it feeds the same
## swamp.
func move(n: Nest, pos: Vector2) -> void:
	n.pos = pos
	n.node.position = Vector3(pos.x, _ground(pos), pos.y)


## Takes `n` off the map at once - no burst, no sound (a story wants no
## nest there): its swamp feeds no monsters from now on. Its monsters go
## with it (Monsters.nest_destroyed, the caller's: Land wires the signal
## only for a nest poked to pieces).
func remove(n: Nest) -> void:
	if n == null or not n.alive:
		return
	n.alive = false
	n.health = 0.0
	if n.wobble:
		n.wobble.kill()
	n.node.visible = false


## The standing nest nearest to `p` (null if none).
func nearest(p: Vector2) -> Nest:
	var best: Nest = null
	for n in _nests:
		if n.alive and (best == null or n.pos.distance_to(p) < best.pos.distance_to(p)):
			best = n
	return best


func _process(delta: float) -> void:
	_clock += delta
	var cam := get_viewport().get_camera_3d()
	var px := CameraController.SPRITE_PIXEL
	for n in _nests:
		if not n.alive:
			continue
		n.anim_t += delta
		n.body.frame = int(n.anim_t * HIVE_FPS) % FRAMES
		n.eyes.frame = n.body.frame
		if cam:
			# Eyes just in front of the body (toward the camera), so the depth
			# test keeps them on top; the bar over its top on screen.
			n.eyes.position = cam.global_basis.z * 0.05
			n.bar.position = cam.global_basis.y * (HEIGHT_PX + BAR_LIFT_PX) * px
		if n.health < HEALTH and not angry(n):
			n.health = minf(HEALTH, n.health + HEALTH / MEND_TIME * delta)
		n.bar.visible = n.health < HEALTH
		if n.bar.visible:
			n.bar.texture = Villagers.health_bar_texture(n.health, HEALTH, true)


# ---------------------------------------------------------------------------
# Placement
# ---------------------------------------------------------------------------

## The swamp area around cell `start`: every swamp cell reachable edge to
## edge (marked in `seen`).
func _area(start: int, seen: Dictionary) -> PackedInt32Array:
	var out := PackedInt32Array()
	var todo := [start]
	seen[start] = true
	while not todo.is_empty():
		var id: int = todo.pop_back()
		out.append(id)
		for nb in gen.cells[id].neighbors:
			if not seen.has(nb) and gen.cells[nb].terrain == Cell.Terrain.SWAMP:
				seen[nb] = true
				todo.append(nb)
	return out


## Nests for a swamp area: one per TERRITORY cells, spread out over the
## cells the player can reach (playable, not settlement) - each cell fed by
## the nearest. None if it can't be reached at all (then it feeds no
## monsters).
func _split(area: PackedInt32Array, village: Village) -> void:
	var cands := PackedInt32Array()
	for id in area:
		if gen.cells[id].playable and not gen.cells[id].rock and not (village and village.cells.has(id)) \
				and (_hearth == Vector2.INF or gen.cells[id].centroid.distance_to(_hearth) >= _clear) \
				and not (village and village.near_craft_village(gen.cells[id].centroid)):
			cands.append(id)
	if cands.is_empty():
		return
	var k := clampi(roundi(area.size() / float(TERRITORY)), 1, cands.size())
	# Spread out: the most inward cell first, then each time the one farthest
	# from those taken; then twice moved to the middle of what they feed.
	var sites := PackedInt32Array([_site(area, cands)])
	while sites.size() < k:
		var best := -1
		var best_d := -1.0
		for id in cands:
			var d := INF
			for st in sites:
				d = minf(d, gen.cells[id].centroid.distance_to(gen.cells[st].centroid))
			if d > best_d:
				best = id
				best_d = d
		sites.append(best)
	for it in 2:
		var groups := _territories(area, sites)
		for i in sites.size():
			var mid := Vector2.ZERO
			for id in groups[i]:
				mid += gen.cells[id].centroid
			mid /= groups[i].size()
			var to := sites[i]
			for id in cands:
				if gen.cells[id].centroid.distance_to(mid) < gen.cells[to].centroid.distance_to(mid) \
						and not sites.has(id):
					to = id
			sites[i] = to
	var groups := _territories(area, sites)
	for i in sites.size():
		var n := Nest.new()
		n.cells = groups[i]
		var cell := gen.cells[sites[i]]
		n.pos = cell.land_center if cell.land_share < 0.99 else cell.centroid
		_add_node(n)
		for id in n.cells:
			_by_cell[id] = n
		_nests.append(n)


## The area's cells by nearest site (one list per site; a site's own cell is
## always its own).
func _territories(area: PackedInt32Array, sites: PackedInt32Array) -> Array[PackedInt32Array]:
	var out: Array[PackedInt32Array] = []
	for st in sites:
		out.append(PackedInt32Array())
	for id in area:
		var best := 0
		for i in sites.size():
			if gen.cells[id].centroid.distance_squared_to(gen.cells[sites[i]].centroid) \
					< gen.cells[id].centroid.distance_squared_to(gen.cells[sites[best]].centroid):
				best = i
		out[best].append(id)
	return out


## The most inward of `cands` (cells of `area`): the one with the most swamp
## around it; of equals, the one nearest the area's middle.
func _site(area: PackedInt32Array, cands: PackedInt32Array) -> int:
	var mid := Vector2.ZERO
	for id in area:
		mid += gen.cells[id].centroid
	mid /= area.size()
	var best := -1
	var best_k := -INF
	for id in cands:
		var c := gen.cells[id]
		var swampy := 0
		for nb in c.neighbors:
			if gen.cells[nb].terrain == Cell.Terrain.SWAMP:
				swampy += 1
		var k := swampy * 1000.0 - c.centroid.distance_to(mid)
		if k > best_k:
			best = id
			best_k = k
	return best


func _ground(p: Vector2) -> float:
	return maxf(gen.surface_at(p), gen.settings.water_level)


# ---------------------------------------------------------------------------
# Looks
# ---------------------------------------------------------------------------

func _add_node(n: Nest) -> void:
	n.node = Node3D.new()
	n.node.position = Vector3(n.pos.x, _ground(n.pos), n.pos.y)
	add_child(n.node)
	n.anim_t = _rng.randf() * FRAMES / HIVE_FPS
	n.shadow = Villagers.blob_shadow(RADIUS * 2.2)
	n.node.add_child(n.shadow)
	n.body = _sprite(HIVE, true)
	n.body.position.y = 0.03
	n.node.add_child(n.body)
	if _eyes == null:
		_eyes = Monsters.eye_layer(HIVE)
	n.eyes = _sprite(_eyes, false)
	n.body.add_child(n.eyes)
	n.bar = Villagers.health_bar()
	n.bar.position = Vector3(0.0, HEIGHT + BAR_LIFT_PX * CameraController.SPRITE_PIXEL, 0.0)
	n.bar.visible = false
	n.node.add_child(n.bar)


var _eyes: Texture2D


## A frame of the strip, its bottom center on the ground, facing the camera.
func _sprite(tex: Texture2D, shaded: bool) -> Sprite3D:
	var s := Sprite3D.new()
	s.texture = tex
	s.hframes = FRAMES
	s.pixel_size = CameraController.SPRITE_PIXEL
	s.centered = false
	s.offset = Vector2(-floorf(tex.get_width() / FRAMES * 0.5), 0.0)
	s.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	s.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	s.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
	s.shaded = shaded
	s.double_sided = true
	s.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if shaded:
		Villagers.lit(s)
	return s


## Poked to pieces: it bursts into slime and slumps flat into the swamp;
## that swamp is free of monsters from now on.
func _collapse(n: Nest) -> void:
	n.alive = false
	n.health = 0.0
	n.bar.visible = false
	n.eyes.visible = false
	if n.wobble:
		n.wobble.kill()
	var t := n.body.create_tween()
	t.tween_property(n.body, "scale", Vector3(1.25, 0.0, 1.0), 0.45).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_IN)
	t.tween_callback(func() -> void:
		n.body.visible = false
		n.shadow.visible = false)
	n.node.add_child(_slime_burst())
	destroyed.emit(n)


## Green slime flying up and out (a one-shot; frees itself).
func _slime_burst() -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.position = Vector3(0.0, HEIGHT * 0.6, 0.0)
	p.amount = 48
	p.lifetime = 1.0
	p.one_shot = true
	p.explosiveness = 0.95
	p.direction = Vector3.UP
	p.spread = 70.0
	p.initial_velocity_min = 2.5
	p.initial_velocity_max = 5.0
	p.gravity = Vector3(0.0, -12.0, 0.0)
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	p.emission_sphere_radius = RADIUS * 0.6
	var q := QuadMesh.new()
	q.size = Vector2.ONE * CameraController.SPRITE_PIXEL * 1.5
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	m.albedo_color = SLIME
	q.material = m
	p.mesh = q
	p.emitting = true
	p.finished.connect(p.queue_free)
	return p
