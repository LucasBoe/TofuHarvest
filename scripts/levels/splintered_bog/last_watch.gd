extends Node3D
## The Last Watch on Splintered Bog (Chapter II): some old stones where the
## ways from the south, the north-west and the east meet, at the foot of the
## hill, and a small fire people fell back to. No village: nobody lives here,
## a few hold it.
##
## In the ground lie old flagstones; after dark one great sign shows in them
## that nobody sees by day (last_watch_signs.gd). At its edge every beast is
## thrown back, as if it hurt (Land.ward), by day or night - but it closes only
## the middle of the way up: SIGN is how far it reaches. Why is told nowhere.
##
## A child of the Land. Land lays it out with the map (group "old_walls":
## lay_out), so its stones are solid ground like a cliff's ledge: walkers go
## round them, nothing grows or is built there. Then (Land.generated) it
## stands up.
##
## In the middle stands the great stone with the hole: when the sign wakes, it
## lights up too. Round it lesser stones, low walls toward the edge.
##
## Everything is counted from HEART on the screen: right, down (m).

const WALLS := preload("res://scripts/levels/splintered_bog/last_watch_walls.gd")
const SIGNS := preload("res://scripts/levels/splintered_bog/last_watch_signs.gd")
const THINGS := preload("res://scripts/levels/splintered_bog/place_things.gd")
const STONE := preload("res://shaders/watch_stone.gdshader")
const MARK := preload("res://shaders/watch_mark.gdshader")
const UNIT := 9.8 / 6.0 * 1.1
const VIEW := deg_to_rad(30.0)
const RIGHT := Vector2(0.8660254, -0.5)
const DOWN := Vector2(0.5, 0.8660254)

## The middle of the place, and how far the sign in the ground (and what it
## does to beasts) reaches from it (the user, 2026-12-21: smaller than the 16 m
## it had, so beasts slip past more widely on either side).
const HEART := Vector2(-18.3, 33.8)
const SIGN := 12.0
## The stones, walls and things below were laid for a sign LAID_FOR wide; what
## lies beyond KEEP from the middle is drawn in with it (spot), so the walls
## still stand by its edge. (Those in the west lie farther out: drawn in they
## would stand on the road from the coast, the one in the north on the way up.)
const LAID_FOR := 16.0
const KEEP := 6.0

## Four ways meet here and stay open: from the coast (left, then down), from the
## Quarry (left, then up), up the hill (behind the fire, then right) and the
## trail to the mire (down to the right).
##
## The fire [right, down]; and what the people holding out have about it:
## [kind, right, down, turn, size, solid].
const FIRE := Vector2(3.2, 3.2)
const TRACES := [
	["leanto", 6.8, 0.7, -52, 1.0, 0.9], ["bedroll", 5.4, 4.6, 235, 1.0, 0.0], ["bedroll_furs", 3.4, 5.7, 190, 1.0, 0.0], ["firewood", 6.2, 2.9, 70, 1.0, 0.5],
	["bundle", 4.8, 1.0, 20, 0.9, 0.0], ["spears", -2.2, 3.2, 0, 1.0, 0.3],
	["spikes", -9.4, 11.0, -30, 1.0, 0.9], ["spikes", 0.8, 12.8, 2, 1.0, 0.9], ["spikes", 12.9, 5.2, 60, 1.0, 0.9], ["spikes", -11.2, -9.4, 215, 1.0, 0.9],
]
## Where those on watch stand: to the south, the north-west and the east.
const POSTS := [Vector2(-5.6, 6.6), Vector2(-6.8, -6.2), Vector2(8.6, 5.6)]
## Open ground before the fire, where he talks with those who hold the place.
const TALK := Vector2(-0.5, 5.6)
## The great stone: wide, thick, high; its hole (how high, half wide, half high).
const GREAT := Vector3(4.3, 1.45, 10.4)
const HOLE := Vector3(7.35, 0.98, 1.55)
## The lesser stones: [right, down, wide, high, turn], the two by it first.
const STONES := [[3.5, -1.0, 2.0, 4.4, -0.15], [-2.9, 1.2, 1.5, 2.7, 0.25], [-9.8, -7.2, 1.5, 3.2, 0.5], [13.9, 1.2, 1.5, 2.9, -0.5],
	[12.2, 8.2, 1.3, 1.7, -1.0], [-17.3, -2.7, 1.4, 2.6, 1.2], [3.8, 9.0, 1.3, 1.5, -0.2]]
## Low walls, what is left of them: [from, to, how high along it, windows
## (WALLS.wall)].
const LOW_WALLS := [[Vector2(8.6, -3.6), Vector2(13.2, -2.0), [1.4, 3.4, 3.7, 2.5, 1.0], [[1.9, 0.6, 1.1, 2.9]]], [Vector2(6.8, 11.3), Vector2(10.4, 9.8), [0.8, 1.5, 1.5, 1.0], []],
	[Vector2(-4.8, 10.2), Vector2(-8.2, 8.8), [1.0, 1.5, 1.4, 0.6], []], [Vector2(-18.7, 1.1), Vector2(-17.7, 5.9), [1.0, 2.0, 1.6, 0.8], []],
	[Vector2(-7.8, -9.6), Vector2(-2.6, -10.8), [1.0, 2.9, 3.9, 3.9, 2.4], [[3.2, 0.65, 1.1, 3.1]]], [Vector2(4.6, -18.1), Vector2(9.4, -16.1), [0.9, 1.9, 2.0, 1.0], []]]
## Blocks lying about: [right, down, how many, how wide strewn].
const RUBBLE := [[-1.3, 1.5, 2, 0.4], [1.9, 1.3, 2, 0.4], [7.2, -1.8, 3, 0.9], [9.4, 11.6, 3, 1.0], [-15.8, 7.5, 3, 0.9], [-5.2, -11.8, 4, 1.2], [-7.4, 10.4, 3, 0.9], [11.4, 1.2, 3, 0.8]]

var land: Land
## Where things are (map): the fire, the open ground to talk on, and the posts
## {at, out} to the south, the north-west and the east.
var fire_at := Vector2.ZERO
var talk_at := Vector2.ZERO
var posts: Array[Dictionary] = []
var _gen: LandGenerator
var _kit: WALLS
var _solid: Array[PackedVector2Array] = []
var _mark: ShaderMaterial
var _sign: SIGNS
var _fire: WatchFire
## The home fire (rules only, unseen) it shows from the handover on.
var _follows: CentralFire
var _low_shown := -1
## How awake the signs are at night (0: dead stone .. 1). The chapter's opening
## (opening.gd) holds them dead until its first night.
var awake := 1.0


func _enter_tree() -> void:
	land = get_parent() as Land
	add_to_group(&"old_walls")
	land.generated.connect(func(_s: Dictionary) -> void: build())


static func spot(q: Vector2) -> Vector2:
	var d := q.length()
	if d > KEEP:
		q *= (KEEP + (d - KEEP) * (SIGN - KEEP) / (LAID_FOR - KEEP)) / d
	return HEART + RIGHT * q.x + DOWN * q.y


# ---------------------------------------------------------------------------
# Laid out with the map
# ---------------------------------------------------------------------------

func lay_out(to: Land) -> void:
	if to != land:
		return
	_gen = land.generator
	_solid.clear()
	land.ward.lay(HEART, SIGN)
	fire_at = spot(FIRE)
	talk_at = spot(TALK)
	posts.clear()
	for q: Vector2 in POSTS:
		posts.append({"at": spot(q), "out": (spot(q) - HEART).normalized()})
	_kit = WALLS.new()
	_kit.rng.seed = 1207
	_stand()
	for r: Array in RUBBLE:
		for i in int(r[2]):
			var q := spot(Vector2(r[0], r[1])) + Vector2.from_angle(_kit.rng.randf() * TAU) * float(r[3]) * sqrt(_kit.rng.randf())
			_kit.fallen(q, _ground(q), Vector3(_kit.rng.randf_range(0.55, 1.15), _kit.rng.randf_range(0.4, 0.65), _kit.rng.randf_range(0.45, 0.8)))
	_solid.append(Village._circle(fire_at, 0.9))
	for th: Array in TRACES:
		if float(th[5]) > 0.0:
			_solid.append(Village._circle(spot(Vector2(th[1], th[2])), th[5]))
	for s in _solid:
		_gen.cliff_solids.append(s)
		var ids := {}
		for q in s:
			ids[_gen.cell_at(q)] = true
		for id: int in ids:
			_gen.cliff_footprints.get_or_add(id, []).append(s)


func _ground(p: Vector2) -> float:
	return _gen.surface_at(p)


func _box_solid(a: Vector2, b: Vector2, t: float) -> void:
	var s := (b - a).normalized().orthogonal() * t * 0.5
	_solid.append(PackedVector2Array([a - s, b - s, b + s, a + s]))


# --- its stones --------------------------------------------------------------

func _stand() -> void:
	_kit.holed(HEART, RIGHT.rotated(0.04), GREAT.x, GREAT.y, _ground(HEART) - 0.15, GREAT.z, HOLE)
	_box_solid(HEART - RIGHT * GREAT.x * 0.52, HEART + RIGHT * GREAT.x * 0.52, GREAT.y + 0.3)
	for s: Array in STONES:
		_standing(Vector2(s[0], s[1]), s[2], 1.0, s[3], s[4])
	_lying(Vector2(-1.6, 10.8), Vector3(3.0, 0.9, 1.2), 0.35)
	_kit.ivy = 0.08
	for l: Array in LOW_WALLS:
		_kit.wall(spot(l[0]), spot(l[1]), 0.85, l[2], l[3], _ground)
		_box_solid(spot(l[0]), spot(l[1]), 1.25)
	_kit.ivy = 0.0


## A standing stone `h` high, facing the view but for `turn`, leaning a little.
func _standing(q: Vector2, w: float, t: float, h: float, turn: float) -> void:
	var at := spot(q)
	var lean := Vector2(_kit.rng.randf_range(-0.08, 0.08), _kit.rng.randf_range(-0.08, 0.08))
	_kit.stone(at, RIGHT.rotated(turn), w, t, _ground(at) - 0.1, h, lean, 7, 0.6, WALLS.Face.PALE)
	_solid.append(Village._circle(at, maxf(w, t) * 0.5 + 0.15))


## One stone lying where it fell.
func _lying(q: Vector2, size: Vector3, turn: float) -> void:
	var at := spot(q)
	var b := Basis(Vector3.UP, VIEW + turn) * Basis(Vector3.BACK, 0.07)
	_kit.box(Transform3D(b, Vector3(at.x, _ground(at) + size.y * 0.25, at.y)), size, _ground(at) - 0.2, WALLS.Face.PALE)
	var d := RIGHT.rotated(-turn) * size.x * 0.5
	_box_solid(at - d, at + d, size.z)


# ---------------------------------------------------------------------------
# Stood up once the map is made
# ---------------------------------------------------------------------------

func build() -> void:
	if _gen == null:
		return
	for c in get_children():
		remove_child(c)
		c.queue_free()
	_sign = SIGNS.new()
	add_child(_sign.lay(HEART, SIGN, _ground))
	# The grass gives way to its stones; thinner between them too, or the bare
	# lines would tell by day.
	var near := func(q: Vector2) -> bool: return _solid.any(func(s: PackedVector2Array) -> bool: return Geometry2D.is_point_in_polygon(q, s))
	Vegetation.hide_instances(land._grass, Rect2(HEART, Vector2.ZERO).grow(SIGN + 1.0), func(q: Vector2) -> bool:
		return q.distance_to(HEART) < SIGN + 1.0 and (hash(Vector2i(q * 50.0)) % 20 < (19 if _sign.has(q) else 11) or q.distance_to(fire_at) < 2.2 or near.call(q)))
	Vegetation.hide_instances(land._props, Rect2(HEART, Vector2.ZERO).grow(SIGN), func(q: Vector2) -> bool: return q.distance_to(HEART) < SIGN - 2.0)
	var m := ShaderMaterial.new()
	m.shader = STONE
	m.set_shader_parameter("slate_dark", Color(0.35, 0.375, 0.385))
	m.set_shader_parameter("slate", Color(0.52, 0.545, 0.54))
	var mi := MeshInstance3D.new()
	mi.name = "Stones"
	mi.mesh = _kit.stones()
	mi.material_override = m
	add_child(mi)
	_mark = ShaderMaterial.new()
	_mark.shader = MARK
	_mark.set_shader_parameter("drawn", WALLS.marks(GREAT.x, GREAT.z, HOLE))
	mi = MeshInstance3D.new()
	mi.name = "StoneLight"
	mi.mesh = _kit.lit()
	mi.material_override = _mark
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	var seed_ := 5
	for th: Array in TRACES:
		seed_ += 7
		_thing(th, seed_)
	_light_fire()
	_mist()


func _light_fire() -> void:
	var at := Vector3(fire_at.x, _ground(fire_at), fire_at.y)
	var stones := MeshInstance3D.new()
	stones.name = "FireStones" # (the story outlines it: "Light the fire")
	stones.mesh = BuildingGen.mesh("campfire")
	stones.material_override = BuildingGen.material()
	stones.scale = Vector3.ONE * 1.5
	stones.position = at
	add_child(stones)
	_fire = WatchFire.new()
	_fire.name = "Fire"
	add_child(_fire)
	_fire.build(at, 1.15, 3, _gen)
	# (Small as it is, it lights the stones round it.)
	_fire._light.omni_range = 17.0
	_fire._light.position.y += 1.2


## From now on the fire shows how `cf` burns: low on embers when its wood
## runs out, full again when fed (called at the handover).
func follow(cf: CentralFire) -> void:
	_follows = cf
	_low_shown = -1


func _thing(th: Array, seed_: int) -> void:
	var p := spot(Vector2(th[1], th[2]))
	var yaw := VIEW + deg_to_rad(float(th[3]))
	var xf := Transform3D(Basis(Vector3.UP, yaw).scaled(Vector3.ONE * UNIT * float(th[4])), Vector3(p.x, _ground(p) - 0.02, p.y))
	var mesh: ArrayMesh
	if th[0] in ["spikes", "spears"]:
		var b := BuildingGen._B.new()
		b.rng.seed = seed_
		call("_make_" + String(th[0]), b)
		mesh = b.commit(BuildingGen.material())
	else:
		mesh = THINGS.make(th[0], seed_)
	var mi := MeshInstance3D.new()
	mi.name = String(th[0]).to_pascal_case()
	mi.mesh = land.village()._drape(mesh, xf)
	mi.material_override = BuildingGen.material()
	mi.transform = xf
	add_child(mi)


## Sharpened poles lashed over a beam, pointing out (+Z): all the wall there is.
func _make_spikes(b: BuildingGen._B) -> void:
	var r := b.rng
	b.beam(Vector3(-0.62, 0.24, 0.0), Vector3(0.64, 0.27, 0.02), 0.032, 5, BuildingGen.Mat.TIMBER, BuildingGen.Mat.LOG_END)
	for i in 6:
		var x := -0.52 + i * 0.21 + r.randf_range(-0.03, 0.03)
		var foot := Vector3(x + r.randf_range(-0.08, 0.08), -0.03, -0.32)
		var tip := Vector3(x + r.randf_range(-0.05, 0.05), r.randf_range(0.56, 0.72), r.randf_range(0.34, 0.46))
		b.beam(foot, tip, 0.026, 5, BuildingGen.Mat.TIMBER)
		b.beam(tip, tip + (tip - foot).normalized() * 0.14, 0.013, 4, BuildingGen.Mat.LOG_END)
		if i % 3 == 1:
			b.beam(Vector3(x, 0, 0.3), Vector3(x + 0.03, 0.36, -0.12), 0.022, 4, BuildingGen.Mat.TIMBER)


## Three spears leaning together, a shield at their foot.
func _make_spears(b: BuildingGen._B) -> void:
	for i in 3:
		var a := TAU * i / 3.0 + 0.4
		var foot := Vector3(cos(a), 0, sin(a)) * 0.2
		var top := Vector3(-cos(a) * 0.07, 1.12, -sin(a) * 0.07)
		b.beam(foot, top, 0.012, 4, BuildingGen.Mat.TIMBER)
		b.beam(top, top + (top - foot).normalized() * 0.13, 0.022, 4, BuildingGen.Mat.METAL)
	b.xf = Transform3D(Basis(Vector3.RIGHT, 1.25), Vector3(0.1, 0.17, 0.24))
	b.tint = Color(0.72, 0.3, 0.24)
	b.prism(Vector3.ZERO, 0.17, 0.025, 9, BuildingGen.Mat.PLANKS)
	b.xf = Transform3D.IDENTITY
	b.tint = Color.WHITE


## Mist that lies among the stones by day too: the swamp's fog, thinner, on
## ground of its own.
func _mist() -> void:
	var fog := land.ground_fog()
	var old := fog.get_node_or_null("WatchMist")
	if old:
		fog.remove_child(old)
		old.queue_free()
	var like := fog.get_node_or_null("SwampFog") as FogEmitter
	if like == null:
		return
	var e := like.duplicate() as FogEmitter
	e.name = "WatchMist"
	e.mesh = like.mesh.duplicate()
	(e.mesh as PrimitiveMesh).material = like.fog_material().duplicate()
	e.amount = 95
	var c := Curve.new()
	for q: Vector2 in [Vector2(0, 0.35), Vector2(0.25, 1.0), Vector2(0.45, 0.9), Vector2(0.65, 0.7), Vector2(0.8, 0.5), Vector2(1, 0.35)]:
		c.add_point(q)
	e.amount_curve = c
	var r := RandomNumberGenerator.new()
	r.seed = 9
	var pts := PackedVector3Array()
	for i in 90:
		# Behind the stones and along the edge, thin about the fire.
		var a := r.randf() * TAU
		var p := HEART + Vector2.from_angle(a) * r.randf_range(8.0, 24.0)
		pts.append(Vector3(p.x, _ground(p), p.y))
	fog.add_child(e)
	e.set_ground_points(pts, r)


func _process(_delta: float) -> void:
	if _mark:
		_mark.set_shader_parameter("dark", land._night * awake)
	if _sign:
		_sign.mat.set_shader_parameter("dark", land._night * awake)
	if _fire:
		_fire.night = land._night
		if is_instance_valid(_follows):
			var low := 1 if _follows.low > 0.5 else 0
			if low != _low_shown:
				_low_shown = low
				if low == 1:
					_fire.burn_low()
				else:
					_fire.kindle()
