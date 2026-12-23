extends Node3D
## The men on the pirates' island: one band of Outlaws (its rules are theirs:
## they stand guard by day, most sleep by night, and go for armed men who come
## in sight). This only gives them their places and something to do while all
## is quiet: guards at the gaps in the walls and on the jetty, a lookout up on
## the tower, two carrying loot to the boats, one splitting the yard's wood,
## the rest sitting round the fires.

## [spot (right, down), what he does, awake all night]. The first is the
## leader. sit: by a fire; chop; load: from LOOT to the boats and back.
const MEN := [
	[Vector2(1.0, -1.2), "", false],
	[Vector2(12.2, -0.4), "tower", true],
	[Vector2(-6.4, -1.9), "", true],
	[Vector2(8.2, 13.3), "", true],
	[Vector2(18.2, 6.6), "", true],
	[Vector2(-6.6, 0.4), "", false],
	[Vector2(10.4, 13.1), "", false],
	[Vector2(0.6, 1.9), "sit", false],
	[Vector2(3.9, -0.3), "sit", false],
	[Vector2(3.4, 2.7), "sit", false],
	[Vector2(-0.5, -2.4), "chop", false],
	[Vector2(9.4, 5.2), "load", false],
	[Vector2(16.4, 6.5), "load", false],
	[Vector2(-8.9, -1.7), "sit", false],
	[Vector2(8.2, 15.3), "sit", false],
]
## Their cloth [tunic, hair]: rust red and pale sailcloth among the dark, so
## each stands out from the timber and from the player's men.
const LOOKS := [[Color("8c3a26"), Color("221e1a")], [Color("7d6c52"), Color("3a2a1e")], [Color("4a4238"), Color("6a4a2a")],
	[Color("8a6a3a"), Color("1e1a16")], [Color("6e5a42"), Color("221e1a")]]
const CAPTAIN := [Color("a02c1c"), Color("8a847a")]
## Where they sleep: in the shelters, round the fires.
const BEDS := [Vector2(0.2, -1.2), Vector2(-1.6, -3.6), Vector2(-2.6, -4.0), Vector2(7.2, 3.4), Vector2(6.4, 5.0), Vector2(8.6, -4.6), Vector2(7.6, -4.4),
	Vector2(0.4, 2.6), Vector2(4.6, 0.6), Vector2(3.6, 2.9), Vector2(-9.2, -2.0), Vector2(-7.2, -4.2), Vector2(8.0, 15.6), Vector2(11.2, 15.4), Vector2(4.4, -1.4)]
## The loaders' way: the heap of loot, beside the boats; seconds at each end.
const LOOT := Vector2(9.4, 5.2)
const BOATS := Vector2(16.6, 6.5)
const PAUSE := 3.5
## The lookout: up on the tower's floor, down the ladder in CLIMB s.
const CLIMB := 1.6

var island: Node3D
var band: Outlaws.Band
var _out: Outlaws
var _lvl: Chapter1
## Per man, by his place in MEN: seconds waited, up on the tower (0..1), his
## load.
var _wait := {}
var _up := 1.0
var _crates := {}
var _t := 0.0


func _ready() -> void:
	# After the outlaws' own turn: the poses here are the last word.
	process_priority = 50
	_lvl = _level()
	if _lvl == null:
		return
	# (The level makes its outlaws, and clears them for a new map, after the
	# land is made.)
	while _lvl.outlaws == null or not _lvl.is_node_ready():
		await get_tree().process_frame
		if not is_inside_tree():
			return
	await get_tree().process_frame
	if not is_inside_tree() or is_queued_for_deletion():
		return
	_out = _lvl.outlaws
	_man_it()
	_keep_boats_off()


func _level() -> Chapter1:
	var n: Node = self
	while n and not n is Chapter1:
		n = n.get_parent()
	return n as Chapter1


func _man_it() -> void:
	var posts: Array = MEN.map(func(m: Array) -> Vector2: return island.spot(m[0]))
	if _lvl.day_night:
		_out.time_of_day = _lvl.day_night.time_of_day
	band = _out.spawn_band(MEN.size(), posts[0], posts.slice(1), BEDS.map(func(q: Vector2) -> Vector2: return island.spot(q)))
	var fires: Array = island.plan.fires.map(func(f: Array) -> Vector2: return island.spot(f[0]))
	for i in MEN.size():
		var o := band.men[i]
		o.name = "Pirate" if i > 0 else "Pirate captain"
		if o.sentry != bool(MEN[i][2]):
			o.sentry = MEN[i][2]
			var sleeps := _out._bedtime() and not o.sentry
			o.pos = o.bed if sleeps else o.home
			o.state = Outlaws.St.SLEEP if sleeps else Outlaws.St.GUARD
		var cloth: Array = CAPTAIN if i == 0 else LOOKS[i % LOOKS.size()]
		var sheet := _out._sheet(cloth[0], cloth[1])
		o.sprite.set_meta("sheet", sheet)
		o.sprite.texture = sheet[0]
		# Guards look out over the water, the rest at their fire.
		var near: Vector2 = fires[0]
		for f: Vector2 in fires:
			if f.distance_to(o.home) < near.distance_to(o.home):
				near = f
		o.look = near - o.home if MEN[i][1] == "sit" else (o.home - island.spot(Vector2(2.4, 1.0)))
		if MEN[i][1] == "load":
			_wait[i] = i * 1.7
			_crates[i] = _crate()


## Other boats sail round theirs.
func _keep_boats_off() -> void:
	var boats: Boats = _lvl.map.boat_folk().boats
	if boats == null:
		return
	var was := boats.obstacles
	var here: WeakRef = weakref(island)
	boats.obstacles = func() -> Array[PackedVector2Array]:
		var out: Array[PackedVector2Array] = []
		if was.is_valid():
			out.append_array(was.call())
		var isl: Node3D = here.get_ref()
		if isl:
			out.append_array(isl.moored)
		return out


static var _crate_mesh: Mesh

func _crate() -> MeshInstance3D:
	if _crate_mesh == null:
		var kit: RefCounted = preload("res://scripts/levels/aremol/pirate_things.gd").new(7)
		kit.b.tint = Color(0.92, 0.82, 0.68)
		kit.b.box(Vector3.ZERO, Vector3(0.5, 0.36, 0.38), BuildingGen.Mat.PLANKS)
		_crate_mesh = kit.b.commit(island._material())
	var mi := MeshInstance3D.new()
	mi.mesh = _crate_mesh
	mi.visible = false
	add_child(mi)
	return mi


func _process(delta: float) -> void:
	if band == null or _out == null:
		return
	_t += delta
	for i in MEN.size():
		var o := band.men[i]
		var quiet := o.state == Outlaws.St.GUARD and not band.alarm and not band.broken
		var there := quiet and not o.moving and o.pos.distance_to(o.home) < 0.6
		match MEN[i][1]:
			"sit":
				if there and _day(o):
					o.sprite.frame = Villagers.ROW_PUT * Villagers.FRAMES + 1
			"chop":
				if there and _day(o):
					var f: int = _lvl.map.villagers().work_frame_at("axe", _t)[0]
					if f >= 0:
						o.sprite.frame = f
			"load":
				_load(i, o, quiet, there, delta)
			"tower":
				_lookout(o, quiet, there, delta)


func _day(o: Outlaws.Outlaw) -> bool:
	return o.sentry or not _out._bedtime()


## To and fro between the loot and the boats, a crate on his shoulder on the
## way out.
func _load(i: int, o: Outlaws.Outlaw, quiet: bool, there: bool, delta: float) -> void:
	var out := o.home.distance_to(island.spot(BOATS)) < 1.5
	var crate: MeshInstance3D = _crates[i]
	crate.visible = quiet and out and _day(o) and o.moving and o.sprite.visible
	if crate.visible:
		crate.position = o.sprite.position + Vector3(0, 1.55, 0)
	if there and _day(o):
		_wait[i] += delta
		if _wait[i] < 0.8:
			o.sprite.frame = Villagers.ROW_PUT * Villagers.FRAMES + mini(int(_wait[i] * 5.0), Villagers.FRAMES - 1)
		if _wait[i] > PAUSE:
			_wait[i] = 0.0
			var to: Vector2 = LOOT if out else BOATS
			# (Each his own spot, so they never stand in one another.)
			o.home = _out.paths.walkable_position(island.spot(to + Vector2(0.0, 0.7 * (i % 2) - 0.35)))


## On the tower while all is quiet; the ladder down, then he fights like any.
func _lookout(o: Outlaws.Outlaw, quiet: bool, there: bool, delta: float) -> void:
	_up = move_toward(_up, 1.0 if quiet and there else 0.0, delta / CLIMB)
	if _up <= 0.0:
		return
	var t: Array = island.plan.tower
	var at: Vector2 = island.spot(t[0])
	var top := Vector3(at.x, island._on(at).y + island.THINGS.TOWER_Y + 0.1, at.y)
	var foot := o.sprite.position
	o.sprite.position = Vector3(foot.x, lerpf(foot.y, top.y, minf(_up * 1.25, 1.0)), foot.z).lerp(top, smoothstep(0.75, 1.0, _up))
	o.sprite.flip_h = sin(_t * 0.35) > 0.2
