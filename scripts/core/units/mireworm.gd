extends Node3D
## The Mireworm (Chapter II's beast of the deep mire; a prototype): a huge
## worm under the swamp. All of them are kept here, one node per map.
##
## Where: swamp ground only (on_mire) - never firm ground, the
## ground inside palisades or in the hearth's heat; stakes stop it, cliffs too.
##
## What it does (St):
##   LURK     under the mud, bubbles rising over it (day and night: the sign);
##            now and then it crawls a little way off
##   SCREAM   someone waded within NOTICE: it leaps out of the mud where it
##            lay, screaming, and the view shakes; SCREAM_TIME s to get away
##   LOOM     it stays out and rears over someone in its reach - those who hit
##            it first; where it will strike is fixed AIM_FIXED s before it
##            does (step aside!)
##   STRIKE   its head comes down: BITE damage, BRUISE to those beside him.
##            STRIKES of them one after another, at another one each time
##   SPENT    its head lies in the mud: a moment between two strikes, REST s
##            after the last - the time to hit back. Then the next strikes, on
##            the spot or (MOVE of the time) from another side
##   CHASE    nobody in reach, or changing sides: under the mud, its back
##            breaking the surface, a churned trail behind it
##   CHOKE    a shield-bearer caught the bite: the shield is in its throat.
##            CHOKE_TIME s it does nothing but get rid of it; its next strike
##            is for him, who has no shield now
##   GIVE_UP  nobody left in the mire (or too far): it rears up half way,
##            groans and sinks
##   DIE      HEALTH gone: it thrashes, falls and the mire takes it
## Blows don't drive it off (the user, 2026-12-19): it fights until it is dead
## or they are gone.
## Whatever of it shows out of the mud can be struck, by soldiers, arrows and
## the lord: the trunk, the head when it is down, the back behind it.
##
## Nobody crosses its mire and leaves it be (the user, 2026-12-19): hurt too
## little (_hungry) it feeds - faster than they run, no rest, every strike
## swallowing all in FEAST_R. Firm ground, fire and torches save as ever.
##
## Each arm has its moment (the user, 2026-12-19): an axe bites deep into the
## body, not the head (AXE_BODY); an arrow into the head while it rears
## (ARROW_HEAD); a spear strikes from farther off (long_reach), its man out of
## the way of blows meant for another; a shield catches the bite (CHOKE).
##
## Fire scares it (the user, 2026-12-19): it never goes near a burning fire
## (a hearth, a camp's watch fire, a campfire) - its light on the mire is safe
## ground. A torch alone doesn't stop it (the lord always has one at night),
## but TORCHES of them close together do: it leaves such a group be and sinks
## away from their light. By day no torches burn.
##
## Fought through Land.beasts() (beasts.gd: owns, alive, fighters ...).
##
## Drawn: two bent tubes (mireworm.gdshader; the part that rears up, and the
## back arching out of the mud behind it), a patch of churned mud on the
## terrain's own triangles (mireworm_mud.gdshader) and bubbles. Looks: LOOKS.
##
## One guards a map's reed marsh (guard(): Splintered Bog, the user,
## 2026-12-20): whoever of the lord and his men steps into the mire there, it
## feels, however far off, and it comes under the mud and the lake's arms
## (GUARD_SPEED) to meet them. The marsh alone is its ground (_marsh: the
## map's marsh_shape); it neither hunts nor goes beyond it.
##
## Dev: the console's `mireworm [a|b|c]`, and `mireworm fight [men]`: the lord
## and his men by the mire, a worm in it (--wormfight=n opens a map that way).

## The guard, deep under: how fast, how far ahead of them it makes for (s), how
## much of the marsh's soft edge is its own, its ways' grid (m).
const GUARD_SPEED := 8.0
const GUARD_AHEAD := 2.0
const GUARD_EDGE := 0.5
const GUARD_OFF := 6.0
const GRID := 2.0

enum St { LURK, SCREAM, CHASE, LOOM, STRIKE, SPENT, GIVE_UP, DIE, CHOKE }

## A shield catches a bite at someone this near its bearer.
const CATCH := 2.2
const CHOKE_TIME := 4.0
const AXE_BODY := 2.0
const ARROW_HEAD := 1.5
## Hurt less than PAIN within about PAIN_TIME s, it goes on as if nobody fought
## it: HUNGRY_AFTER s after it came out.
## Nobody sneaks past either while others fight it: who wades on without
## hitting it (_runner: faster than RUNNING) is hunted first. (The user,
## 2026-12-19: meeting it early is an "I'm too weak" moment.)
const RUNNING := 0.7
## The lord, bitten as he rides past, struggles in the mud this long (s): the
## next strike finds him.
const STAGGER := 3.0
## Fewer men than this with him: he says at its scream that they are too weak.
const WEAK := 12
const PAIN := 12.0
const PAIN_TIME := 4.0
const HUNGRY_AFTER := 4.2 # (time to get out, if firm ground is near)
## After a hunt it stays awake this long (s): under the mud it follows people
## within ALERT, along the shore too, and comes out again (a short scream,
## AGAIN_TIME) as soon as one steps into the mire.
const AGAIN_TIME := 0.9
const ALERT_TIME := 25.0
const ALERT := 32.0
const FEAST := 30.0
const FEAST_R := 3.2
const FEAST_SPEED := 6.5
const FEAST_LOOM := 0.95
const FEAST_BETWEEN := 0.45
const FEAST_CHOKE := 1.2
const FEAST_LOSE := 45.0
const FEAST_LEASH := 120.0

## Someone in the mire this near it brings it out (map units).
const NOTICE := 8.0
## A group it hears from farther off, this much for each more of them wading
## together: it crawls up to them under the mud (only its bubbles show).
const NOTICE_MORE := 1.6
const NOTICE_MOST := 22.0
const HEARS := 14.0 # (one alone)
const SCREAM_TIME := 2.5
## The lord wades at about 1.8, a spearman at 2.0 (2.8 running).
const CHASE_SPEED := 6.0
const CRAWL_SPEED := 0.7
const STALK_SPEED := 4.5
## It comes up this far from them, and reaches this far.
const STRIKE_DIST := 4.5
const REACH := 6.6
## Three strikes in a row (LOOM_TIME s before the first, LOOM_NEXT s before
## the others, its head down BETWEEN s after each), then REST s.
const STRIKES := 3
const LOOM_TIME := 1.9
const LOOM_NEXT := 1.7
const BETWEEN := 0.8
const REST_TIME := 2.0
## After a rest: how often it comes at them from another side.
const MOVE := 0.35
## Who hit it within this long (s) is struck first.
const GRUDGE := 5.0
const AIM_FIXED := 0.5
## The wind-up: this long before it strikes it draws back and up, jaws wide,
## shaking, and hangs there (half as long when it feeds).
const WIND := 0.95
const STRIKE_TIME := 0.16
const BITE := 25.0
## ... to the one it means (if he is still there); those beside him: BRUISE.
const BRUISE := 8.0
const BITE_R := 2.6
const GIVE_UP_TIME := 1.8
## It gives up on someone this far off, or this far from its lair, after they
## stood on firm ground this long, or when it got no nearer for STUCK s.
const LOSE := 30.0
const LEASH := 70.0
const FIRM_FOR := 0.5
const STUCK := 2.5
## Between two hunts it lies still this long.
const CALM := 1.0
const HEALTH := 2000.0
## The one that guards a marsh: to be beaten without axemen (the user,
## 2026-12-22: "Battle Axe guys are optional").
const GUARD_HEALTH := 1200.0
const REGEN := 0.25
## A fire keeps it off as far as this share of its light reaches, FIRE_MAX m
## at most; this many torches within TORCH_R m of someone keep it off them.
const FIRE_SHARE := 0.5
const FIRE_MAX := 8.0
const TORCHES := 4
const TORCH_R := 4.0
## Under the mud it shrinks back from such light this fast.
const SHY_SPEED := 1.6
## It crawls off every so often (s), this far round its lair.
const REST := Vector2(9.0, 18.0)
const ROAM := 7.0
## Men in the test fight, unless told (_fight).
const FIGHT_MEN := 6
const MIXED := "2spear,2bow,1axe,1shield"
## How deep in the swamp counts as its ground (biome2's swamp share: the
## ground looks like bog from about there), and its room from a stake.
const DEEP := 0.5
const STAKE_ROOM := 1.3
const DIE_TIME := 6.0

## Its size (1.5: the user wanted it half as big again), its thickness, and
## how high it rears (times SIZE).
const SIZE := 1.5
const THICK := 0.68 * SIZE
const HIGH := 4.7
const POINTS := 12
const RINGS := 46
const ROUND := 14
const SPOTS := 16
const BUBBLES := 22
## It flattens the reeds this far round where it lies, and along its way.
const FLATTEN := 2.5
const FLATTEN_WAY := 1.25
const HISTORY := 0.45 * SIZE
## The view shakes as it leaps out (m), this long (s), less the farther it is.
const SHAKE := 0.8
const SHAKE_TIME := 1.1

const BAR := preload("res://scripts/ui/boss_bar.gd")
## A part of it higher over the ground than this is out of their reach (m).
const TOO_HIGH := 3.2
## Its head section (m from the mouth).
const HEAD_LONG := 1.3 * SIZE

const BODY := preload("res://shaders/mireworm.gdshader")
const MUD := preload("res://shaders/mireworm_mud.gdshader")
const BUBBLE := preload("res://shaders/mireworm_bubble.gdshader")
## Three shapes, all in the Stinger's own colours (sprites/characters/
## monster_fly.png): red and coral, purple between, a brown belly, spikes the
## cream of its wings, white teeth, yellow spots.
## a: slick, a sucker of many small jaws. b: plated, four heavy jaws, spikes.
## c: soft rings, three long petals.
const STINGER_RED := Color("ac3232")
const STINGER_CORAL := Color("d95763")
const STINGER_PURPLE := Color("592d63")
const STINGER_BROWN := Color("8f563b")
const LOOKS := {
	"a": {"look": 0, "petals": 7, "long": 0.75, "spikes": 0, "ring_len": 0.34, "ring_relief": 0.04,
		"back_color": STINGER_PURPLE, "belly_color": STINGER_BROWN, "mark_color": STINGER_RED},
	"b": {"look": 1, "petals": 4, "long": 1.35, "spikes": 11, "ring_len": 0.5, "ring_relief": 0.1,
		"back_color": STINGER_RED, "belly_color": STINGER_BROWN, "mark_color": STINGER_PURPLE},
	"c": {"look": 2, "petals": 3, "long": 1.75, "spikes": 0, "ring_len": 0.42, "ring_relief": 0.13,
		"back_color": STINGER_RED, "belly_color": STINGER_BROWN, "mark_color": STINGER_PURPLE},
}
## The user's pick (2026-12-19).
const DEFAULT_LOOK := "a"

## Is a spot in sight; registers a sound player with the level's audio.
var seen: Callable
var register_sound: Callable

var map: Land
var _worms: Array[Worm] = []
var _rng := RandomNumberGenerator.new()
var _segs := PackedVector2Array() # palisades near, pairs of points
var _segs_t := 0.0
var _level: Node
var _player: Node
var _rig: CameraController
var _bar: Control
var _shake := 0.0 # what is left of it, 1 .. 0
var _shake_by := 0.0
var _fires: Array[Node3D] = [] # every fire burning somewhere (WatchFire, CentralFire)
var _lit := PackedVector3Array() # x, z, how far each keeps it off
var _lit_t := 0.0
var _torches := PackedVector2Array() # this frame's torches, at night
static var _meshes := {}
var _guards := false
## The guard: whether it ever came out at his people, with the lord near, and
## whether it is dead (Splintered Bog's story, refuge_hunt.gd).
var met := false
var met_lord := false
var slain := false
var _ways: AStarGrid2D # under the marsh, mire and water (guard)
var _ways_row := 0


class Worm:
	var state: int = St.LURK
	var t := 0.0
	var pos := Vector2.ZERO # where it is / comes out of the mud
	var lair := Vector2.ZERO
	var to := Vector2.ZERO
	var face := Vector2.DOWN
	var rest := 4.0
	var calm := 1.0
	var whole := HEALTH # (its full health)
	var health := HEALTH
	var pain := 0.0 # hurt lately (PAIN_TIME)
	var out := 0.0 # since it came out
	var feast := false
	var alert := 0.0
	var again := false # this scream is a short one
	var quick := false # after a runner
	var moves := {} # who -> [where, velocity]
	var warned := false
	var guards := false
	var quarry: Object # whom the guard makes for
	var entry := Vector2.INF # where the lord came into its marsh
	var way := PackedVector2Array() # under the marsh to whom it makes for
	var way_t := 0.0
	var mark: Object # who choked it: struck next
	var morsel: Sprite3D # the shield in its throat
	var foes := {} # who hit it -> seconds since
	var struck: Array[Object] = [] # in this row of strikes
	var left := 0 # strikes left in it
	var spot := Vector2.INF # where it comes up next (another side)
	var victim: Object
	var aim := Vector2.ZERO
	var firm := 0.0
	var best_d := INF
	var stuck := 0.0
	var bitten := false
	var wound := false # its wind-up has begun
	var seed := 0.0
	# Its pose, eased toward what the state asks for.
	var rise := 0.0
	var head := Vector3(0, 2, 0) # from pos on the ground
	var look := Vector3.UP # where the head points
	var mouth := 0.0
	var back := 0.0 # how far the back breaks the surface
	var flash := 0.0
	var trail: Array[Vector3] = [] # x, z, age
	var shape := PackedVector4Array() # what shows of it now: x, y, z, thickness
	var track := PackedVector2Array() # newest first, HISTORY apart
	var bubbles: Array[Vector4] = [] # x, z, time, size
	var root: Node3D
	var fore: MeshInstance3D
	var rear: MeshInstance3D
	var mud: MeshInstance3D
	var mud_at := Vector2i(1 << 20, 0)
	var foam: MultiMeshInstance3D
	var splash: CPUParticles3D
	var voice: AudioStreamPlayer3D
	var rumble: AudioStreamPlayer3D
	var pop: AudioStreamPlayer3D
	var cry: AudioStreamPlayer3D # hit
	var thud: AudioStreamPlayer3D


# --- set up -------------------------------------------------------------

## For `level` (Sandbox and the maps on it: _add_beasts). None lives on the
## map until spawned (spawn, or the console's `mireworm`).
func setup(level: Node) -> void:
	map = level.map
	_level = level
	_player = level.player
	_rig = level.rig
	_bar = BAR.new()
	_bar.name = "BossBar"
	level.ui.add_child(_bar)
	tree_exiting.connect(_bar.queue_free)
	_rng.randomize()
	for kind: String in ["WatchFire", "CentralFire"]:
		for n in level.find_children("*", kind, true, false):
			_fires.append(n as Node3D)
	get_tree().node_added.connect(func(n: Node) -> void:
		if n is WatchFire or n is CentralFire:
			_fires.append(n as Node3D))
	seen = map.fog_of_war().seen
	register_sound = func(p: AudioStreamPlayer3D) -> void: level.audio.register_3d(p)
	map.beasts().add(self)
	map.generated.connect(func(_s: Dictionary) -> void:
		clear()
		if _guards:
			guard())
	var con := get_node_or_null("/root/Console") as DevConsole
	if con:
		con.add_command("mireworm", func(a: PackedStringArray) -> String:
			var which := String(a[0]).to_lower() if not a.is_empty() else DEFAULT_LOOK
			if which == "clear":
				clear()
				return "All Mireworms gone."
			if which == "fight":
				return _fight(level, ",".join(a.slice(1)))
			if not LOOKS.has(which):
				return "Looks: a (slick), b (plates and spikes), c (soft rings)."
			var lord: Vector2 = level.player.map_position()
			var at := nearest_mire(lord)
			if not at.is_finite():
				return "No swamp deep enough on this map."
			spawn(at, which)
			return "One lurks %d m from the lord, at %d, %d: look for the bubbles." % [roundi(at.distance_to(lord)), roundi(at.x), roundi(at.y)],
			"Puts a Mireworm in the swamp nearest the lord (looks: a slick, b plates and spikes, c soft rings; clear: all gone; fight: you and your men beside it, 6 unless you say - or of each arm: fight 2spear 2bow 1axe 1shield; fight mixed is just that).",
			"mireworm [a|b|c|clear|fight [men|mixed|2bow 1axe ...]]", Callable(), self)

	if Level.user_args().has("wormfight"):
		var men := str(Level.user_args().wormfight)
		for i in 20:
			await get_tree().process_frame
		_fight(level, men)


## Dev: a test fight by day - one worm in the nearest mire, the lord on firm
## ground near it, whole again, with `who`: so many spearmen, or so many of
## each arm ("2spear,2bow,1axe,1shield"; "mixed": MIXED).
func _fight(level: Node, who: String) -> String:
	clear()
	var at := _arena()
	if not at.is_finite():
		return "No swamp deep enough on this map."
	var from := Vector2.INF
	for d: float in [11.0, 13.0, 15.0, 18.0, 22.0]:
		for i in 24:
			var p := at + Vector2.from_angle(i * TAU / 24.0) * d
			if not from.is_finite() and not on_mire(p) and not map.generator.is_water(p) \
					and map.player_paths.walkable_position(p).distance_to(p) < 0.3 \
					and _way(p, at) < d * 1.3:
				from = p
	if not from.is_finite():
		return "No firm ground near the mire."
	level.day_night.time_of_day = 0.4
	_player.health = PlayerRider.MAX_HEALTH
	_player.teleport(from)
	level.rig.set_view(Vector3(from.x, 0.0, from.y), deg_to_rad(30.0), 26.0)
	level.rig.follow(_player)
	var men := map.spearmen()
	var want := _arms(who)
	var n := 0
	for i in men.count():
		var s := men.man(i)
		if int(want.get(s.arm, 0)) > 0:
			want[s.arm] -= 1
			s.health = s.max_health
			men.put(i, from + Vector2.from_angle(n * 1.1) * 1.6)
			men.assign(i, _player)
			n += 1
	for arm: String in want:
		for i in int(want[arm]):
			men.recruit_arm(_player, from, arm)
			n += 1
	spawn(at)
	return "It lurks %d m off, where the bubbles rise. %d men with you." % [roundi(at.distance_to(from)), n]


## Arm -> how many, out of `who` (_fight).
static func _arms(who: String) -> Dictionary:
	if who.strip_edges().is_valid_int():
		return {"spear": int(who)}
	var out := {}
	for part in (MIXED if who.strip_edges() == "mixed" else who).split(",", false):
		for arm: String in ["spear", "shield", "axe", "bow"]:
			if part.strip_edges().trim_suffix("s").ends_with(arm):
				out[arm] = maxi(int(part.strip_edges().trim_suffix("s").trim_suffix(arm)), 1)
	return out if not out.is_empty() else {"spear": FIGHT_MEN}


func _way(a: Vector2, b: Vector2) -> float:
	var path: PackedVector2Array = map.player_paths.path(a, b)
	if path.is_empty() or path[-1].distance_to(b) > 2.0:
		return INF
	var l := a.distance_to(path[0])
	for i in path.size() - 1:
		l += path[i].distance_to(path[i + 1])
	return l


## The widest open mire within a walk of the lord: few trees, no Stingers'
## nest, no fire, firm ground beside it. (None: the nearest mire.)
func _arena() -> Vector2:
	var lord: Vector2 = _player.map_position()
	var trees: PackedVector2Array = map._props.tree_spots()
	var best := nearest_mire(lord)
	var top := -INF
	for c in map.generator.cells:
		var p := c.centroid
		if c.terrain != Cell.Terrain.SWAMP or not c.playable or p.distance_to(lord) > 90.0 or not _roomy(p):
			continue
		var nest := map.nests().nearest(p) if map.nests() else null
		if nest != null and nest.pos.distance_to(p) < 24.0:
			continue
		var score := p.distance_to(lord) * -0.08
		for d: float in [3.0, 6.0, 9.0]:
			for i in 8:
				score += 1.0 if on_mire(p + Vector2.from_angle(i * TAU / 8.0) * d) else 0.0
		for q in trees:
			if q.distance_to(p) < 8.0:
				score -= 2.0
		if score > top:
			top = score
			best = p
	return best


## One worm guards the map's reed marsh from now on: it lies by the old road
## through it (its middle), or in the middle of the marsh. (null: no marsh.)
func guard() -> Worm:
	_guards = true
	var gen := map.generator
	var cs := gen.settings.cell_size
	var shape := gen.settings.marsh_shape
	if shape.size() < 3:
		return null
	var way := PackedVector2Array()
	for line in gen.settings.old_roads:
		for p in LandGenerator._resample(line, 0.25):
			if _marsh(p * cs):
				way.append(p * cs)
	var box := Rect2(shape[0], Vector2.ZERO)
	var mid := Vector2.ZERO
	for p in shape:
		box = box.expand(p)
		mid += p * cs / shape.size()
	if not way.is_empty():
		mid = way[way.size() / 2]
	var at := Vector2.INF
	for c in gen.cells:
		if c.terrain == Cell.Terrain.SWAMP and _marsh(c.centroid) and _roomy(c.centroid) \
				and (not at.is_finite() or c.centroid.distance_to(mid) < at.distance_to(mid)):
			at = c.centroid
	if not at.is_finite():
		return null
	_ways = AStarGrid2D.new()
	_ways.region = Rect2i(Vector2i((box.position * cs / GRID).floor()), Vector2i((box.size * cs / GRID).ceil()) + Vector2i.ONE)
	_ways.cell_size = Vector2.ONE * GRID
	_ways.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	_ways.update()
	for y in _ways.region.size.y:
		_survey(y)
	var w := spawn(at)
	w.guards = true
	w.whole = GUARD_HEALTH
	w.health = w.whole
	return w


## Whether p is the guard's ground.
func _marsh(p: Vector2) -> bool:
	return map.generator.marsh_mask(p / map.generator.settings.cell_size) > GUARD_EDGE


## Row y of its ways: where it fits under.
func _survey(y: int) -> void:
	for x in _ways.region.size.x:
		var id := _ways.region.position + Vector2i(x, y)
		var p := Vector2(id) * GRID
		_ways.set_point_solid(id, not (_marsh(p) and (map.generator.is_water(p) or on_mire(p))))


## The guard, under the mud: to whom of the lord and his men is in its mire,
## else home. False: it is there (or they are in NOTICE).
func _guard(w: Worm, delta: float) -> bool:
	var to := Vector2.INF
	var whom: Object = null
	var party: Dictionary = map.spearmen().people()
	if _player:
		party[_player] = _player.map_position()
	for who: Object in party:
		var p: Vector2 = party[who]
		if _leaving(w, who):
			continue
		if (whom == null or who == _player or p.distance_to(w.pos) < to.distance_to(w.pos)) and _marsh(p) \
				and (_prey(w, who, p) or who == _player and _passing(w)):
			to = p
			whom = who # (the lord, last of them, before any of his men)
	w.quarry = whom
	if whom != null:
		if to.distance_to(w.pos) <= NOTICE and on_mire(w.pos) and _prey(w, whom, to):
			return false
		if to.distance_to(w.pos) <= GUARD_OFF and on_mire(w.pos):
			w.to = w.pos
			w.t = 0.0
			return true # (he is on a dry strip: it waits beside it)
		# (Not right under him: to the mire beside where he will be.)
		var ahead := to + _going(w, whom) * GUARD_AHEAD
		var best := to
		var top := INF
		for i in 12:
			var p := ahead + Vector2.from_angle(i * TAU / 12.0) * GUARD_OFF
			var d := p.distance_to(w.pos) + (40.0 if p.distance_to(to) < GUARD_OFF else 0.0)
			if d < top and _marsh(p) and on_mire(p):
				top = d
				best = p
		to = best
	elif w.alert > 0.0 or w.pos.distance_to(w.lair) < ROAM + 1.0:
		if on_mire(w.pos):
			return false
		to = w.lair
	else:
		to = w.lair
	w.way_t -= delta
	if w.way_t <= 0.0:
		w.way_t = 0.4
		var a := _open_point(w.pos)
		var b := _open_point(to)
		w.way = _ways.get_point_path(a, b, true) if a.x < 1 << 29 and b.x < 1 << 29 else PackedVector2Array()
		if w.way.size() > 1:
			w.way.remove_at(0) # (the grid's point under it)
	var step := GUARD_SPEED * (1.0 if whom != null else 0.4) * delta
	while step > 0.0 and not w.way.is_empty():
		var d := w.way[0] - w.pos
		if d.length() > 0.05:
			w.face = w.face.slerp(d.normalized(), clampf(delta * 5.0, 0.0, 1.0)).normalized() if absf(w.face.angle_to(d)) < 3.1 else d.normalized()
		w.pos += d.limit_length(step)
		if d.length() > step:
			break
		step -= d.length()
		w.way.remove_at(0)
	if w.track[0].distance_to(w.pos) >= HISTORY:
		w.track.insert(0, w.pos)
		w.track.resize(POINTS)
	w.to = w.pos
	w.t = 0.0
	return true


## The lord rides back to where he came in: the guard drives him out, no more
## (turning back at its scream saves him).
func _leaving(w: Worm, who: Object) -> bool:
	if not w.guards or who != _player or not w.entry.is_finite():
		return false
	var v := _going(w, who)
	return v.length() > 0.3 and v.normalized().dot((w.entry - _player.map_position()).normalized()) > 0.4


## The lord is on his way through the marsh, on a dry strip of it or not,
## and leaves the guard be.
func _passing(w: Worm) -> bool:
	if not w.guards or w.foes.has(_player) or _going(w, _player).length() < RUNNING or _leaving(w, _player):
		return false
	var p: Vector2 = _player.map_position()
	return _marsh(p) and not _by_fire(p).is_finite() and not _by_torches(p).is_finite()


func _open_point(p: Vector2) -> Vector2i:
	var at := Vector2i((p / GRID).round())
	var best := Vector2i(1 << 29, 0)
	var top := INF
	for y in range(-2, 3):
		for x in range(-2, 3):
			var id := at + Vector2i(x, y)
			var d := (Vector2(id) * GRID).distance_to(p)
			if d < top and _ways.region.has_point(id) and not _ways.is_point_solid(id):
				top = d
				best = id
	return best


func clear() -> void:
	for w in _worms:
		w.root.queue_free()
		if is_instance_valid(w.morsel):
			w.morsel.queue_free()
	_worms.clear()


## A worm lurking at `at` (map position, on mire).
func spawn(at: Vector2, which := DEFAULT_LOOK) -> Worm:
	var w := Worm.new()
	w.pos = at
	w.lair = at
	w.to = at
	w.seed = _rng.randf() * 100.0
	w.face = Vector2.from_angle(_rng.randf() * TAU)
	for i in POINTS:
		w.track.append(at - w.face * HISTORY * i)
	w.root = Node3D.new()
	add_child(w.root)
	w.fore = _tube(which, true)
	w.rear = _tube(which, false)
	w.mud = MeshInstance3D.new()
	var mm := ShaderMaterial.new()
	mm.shader = MUD
	w.mud.material_override = mm
	w.mud.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	w.foam = MultiMeshInstance3D.new()
	var ball := SphereMesh.new()
	ball.radius = 1.0
	ball.height = 1.0
	ball.is_hemisphere = true
	ball.radial_segments = 10
	ball.rings = 4
	var bm := ShaderMaterial.new()
	bm.shader = BUBBLE
	ball.material = bm
	w.foam.multimesh = MultiMesh.new()
	w.foam.multimesh.transform_format = MultiMesh.TRANSFORM_3D
	w.foam.multimesh.mesh = ball
	w.foam.multimesh.instance_count = BUBBLES
	w.foam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	w.foam.custom_aabb = AABB(Vector3(-500, -50, -500), Vector3(1000, 100, 1000))
	for i in BUBBLES:
		w.bubbles.append(Vector4(at.x, at.y, -_rng.randf() * 2.5, 0.0))
	w.splash = _splash()
	w.voice = _sound("monster_shreak", 2.0)
	w.rumble = _sound("waves_on_boat_moving", -4.0, true)
	w.pop = _sound("plop_high", -14.0)
	w.cry = _sound("monster_shreak", -9.0)
	w.thud = _sound("npc_hit", -4.0)
	for n: Node in [w.fore, w.rear, w.mud, w.foam, w.splash, w.voice, w.rumble, w.pop, w.cry, w.thud]:
		w.root.add_child(n)
	for p: AudioStreamPlayer3D in [w.voice, w.rumble, w.pop, w.cry, w.thud]:
		if register_sound.is_valid():
			register_sound.call(p)
	_worms.append(w)
	_flatten(at, FLATTEN)
	return w


## The middle of the deepest mire nearest `from` that isn't right at it
## (INF: none).
func nearest_mire(from: Vector2) -> Vector2:
	var best := Vector2.INF
	var best_d := INF
	for c in map.generator.cells:
		if c.terrain != Cell.Terrain.SWAMP:
			continue
		for p: Vector2 in [c.centroid, c.centroid.lerp(c.site, 0.5) + Vector2(1.5, 0), c.centroid - Vector2(1.5, 1.0)]:
			var d := p.distance_to(from)
			if d < best_d and d > NOTICE + 1.0 and _roomy(p):
				best = p
				best_d = d
	return best


# --- its ground ---------------------------------------------------------

## Swamp it can move in: its ground, and no fire burning near.
func on_mire(p: Vector2) -> bool:
	return _bog(p) and not _by_fire(p).is_finite()


## Deep enough, no heat, no palisade round it. (A built road is no help: it
## comes up through that too - the user, 2026-12-19.)
func _bog(p: Vector2) -> bool:
	if map.overlay.sample_biome2(p).g < DEEP or map.ward.has(p):
		return false
	var id := map.generator.cell_at(p)
	if id < 0 or map.generator.cells[id].heat != FireHeat.Level.COLD or map.generator.is_water(p):
		return false
	return not (map.palisades() and map.palisades().stands_round(id)) and not map.generator.is_terrace_wall(p)


## The fire whose light keeps it off `p` (INF: none).
func _by_fire(p: Vector2) -> Vector2:
	for f in _lit:
		if Vector2(f.x, f.y).distance_to(p) < f.z:
			return Vector2(f.x, f.y)
	return Vector2.INF


## The middle of the torches that keep it off `p` (INF: too few).
func _by_torches(p: Vector2) -> Vector2:
	var n := 0
	var mid := Vector2.ZERO
	for q in _torches:
		if q.distance_to(p) < TORCH_R:
			n += 1
			mid += q
	return mid / n if n >= TORCHES else Vector2.INF


func _look_for_fires() -> void:
	_lit.clear()
	for i in range(_fires.size() - 1, -1, -1):
		if not is_instance_valid(_fires[i]):
			_fires.remove_at(i)
			continue
		var f := _fires[i]
		if not f.is_inside_tree() or not f.is_visible_in_tree():
			continue
		var r := 0.0
		if f is WatchFire:
			r = (f as WatchFire).reach()
		else:
			for c in f.get_children():
				if c is OmniLight3D and not c.is_queued_for_deletion() and (c as OmniLight3D).light_energy > 0.05:
					r = (c as OmniLight3D).omni_range * FIRE_SHARE * lerpf(1.0, 0.5, (f as CentralFire).low)
		if r > 0.5:
			_lit.append(Vector3(f.global_position.x, f.global_position.z, minf(r, FIRE_MAX)))


func _look_for_torches() -> void:
	_torches.clear()
	for q: Vector4 in map.torch_points() + map.spearmen().torch_points():
		if q.w > 0.05:
			_torches.append(Vector2(q.x, q.y))
	if _player.night > Villagers.TORCH_ON:
		_torches.append(_player.map_position())


func _roomy(p: Vector2) -> bool:
	for i in 6:
		if not on_mire(p + Vector2.from_angle(i * TAU / 6.0) * 1.9):
			return false
	return on_mire(p)


## A stake wall between the two.
func _walled(a: Vector2, b: Vector2) -> bool:
	for i in range(0, _segs.size(), 2):
		if _segs[i] != _segs[i + 1] and Geometry2D.segment_intersects_segment(a, b, _segs[i], _segs[i + 1]) != null:
			return true
	return false


func _near_stake(p: Vector2) -> bool:
	for i in range(0, _segs.size(), 2):
		if Geometry2D.get_closest_point_to_segment(p, _segs[i], _segs[i + 1]).distance_to(p) < STAKE_ROOM:
			return true
	return false


func _free(from: Vector2, to: Vector2) -> bool:
	# (Caught in a fire's light, one lit near it, it may still crawl out.)
	var fire := _by_fire(to)
	if fire.is_finite() and not (_by_fire(from).is_finite() and fire.distance_to(to) > fire.distance_to(from)):
		return false
	# (The guard keeps to its marsh, out on the hunt too: bog runs on toward
	# Neskon's village.)
	if _guards and _marsh(from) and not _marsh(to):
		return false
	return _bog(to) and not _walled(from, to) \
		and (not _near_stake(to) or _near_stake(from)) \
		and absf(map.generator.surface_at(to) - map.generator.surface_at(from)) < 0.7


## One step toward `to` through the mire, round what is in the way.
func _swim(w: Worm, to: Vector2, speed: float, delta: float) -> void:
	var d := to - w.pos
	if d.length() < 0.05:
		return
	var dir := d.normalized()
	for a: float in [0.0, 0.5, -0.5, 1.0, -1.0, 1.5, -1.5]:
		var way := dir.rotated(a)
		if _free(w.pos, w.pos + way * 0.6):
			w.face = w.face.slerp(way, clampf(delta * 5.0, 0.0, 1.0)).normalized() if absf(w.face.angle_to(way)) < 3.1 else way
			w.pos += way * minf(speed * delta, d.length())
			break
	if w.track[0].distance_to(w.pos) >= HISTORY:
		w.track.insert(0, w.pos)
		w.track.resize(POINTS)


# --- behaviour ----------------------------------------------------------

func _process(delta: float) -> void:
	_process_shake(delta)
	if map == null or _worms.is_empty() or delta <= 0.0:
		return
	var people: Dictionary = map.beasts().people()
	_segs_t -= delta
	if _segs_t <= 0.0 and map.palisades():
		_segs_t = 0.5
		_segs = PackedVector2Array()
		for w in _worms:
			_segs.append_array(map.palisades().blocking_in(Rect2(w.pos, Vector2.ZERO).grow(20.0)))
	_lit_t -= delta
	if _lit_t <= 0.0:
		_lit_t = 0.5
		_look_for_fires()
	_look_for_torches()
	if _ways:
		_ways_row = (_ways_row + 1) % _ways.region.size.y
		_survey(_ways_row) # (palisades, fires)
	_show_bar()
	for w: Worm in _worms.duplicate():
		_think(w, delta, people)
		if _worms.has(w):
			_pose(w, delta)
			_draw(w, delta)


## The bar over the view: the one fighting nearest to the middle of it.
func _show_bar() -> void:
	var best: Worm = null
	var near := 45.0
	for w in _worms:
		var d := Vector2(_rig.position.x, _rig.position.z).distance_to(w.pos)
		if w.state != St.LURK and not (w.state == St.DIE and w.t > 2.5) and w.root.visible and d < near:
			near = d
			best = w
	if best:
		_bar.show_fight("Mireworm", maxf(best.health, 0.0) / best.whole)


## Someone it can go for: wading in its mire, no wall between.
func _in_reach(w: Worm, who: Object, p: Vector2) -> bool:
	return (on_mire(p) or _fought_from(w, who, p)) and not map.spearmen().on_top(who) and not _walled(w.pos, p)


## Firm ground is no shelter to strike it from: who hit it a moment ago and
## stands in its reach is struck there too (not by a fire or in palisades).
func _fought_from(w: Worm, who: Object, p: Vector2) -> bool:
	return w.foes.has(who) and p.distance_to(w.pos) <= REACH and not _by_fire(p).is_finite() \
		and not (map.palisades() and map.palisades().stands_round(map.generator.cell_at(p)))


## ... and who hasn't torches enough round them.
func _prey(w: Worm, who: Object, p: Vector2) -> bool:
	return _in_reach(w, who, p) and not _by_torches(p).is_finite()


## The lord only with none of his men within `r` (the user, 2026-12-22) - but
## the reed marsh's guard is there for him.
func _nearest(w: Worm, people: Dictionary, r: float) -> Object:
	var best: Object = null
	var lord_too := w.guards or not _men_within(w, people, r)
	for who: Object in people:
		var d := w.pos.distance_to(people[who])
		if d < r and (who != _player or lord_too) and _prey(w, who, people[who]):
			best = who
			r = d
	return best


## One of his men within `r` it could go for?
func _men_within(w: Worm, people: Dictionary, r: float) -> bool:
	for who: Object in people:
		if who is Spearmen.Spearman and w.pos.distance_to(people[who]) < r and _prey(w, who, people[who]):
			return true
	return false


func _go(w: Worm, st: int) -> void:
	if w.guards and st == St.SCREAM:
		met = true
		met_lord = met_lord or (_player != null and w.pos.distance_to(_player.map_position()) < ALERT)
	if w.guards and st == St.DIE:
		slain = true
	w.state = st
	w.t = 0.0


func _think(w: Worm, delta: float, people: Dictionary) -> void:
	w.t += delta
	w.calm -= delta
	_hungry(w, delta)
	_watch(w, people, delta)
	if w.mark != null and not people.has(w.mark):
		w.mark = null
	for who: Variant in w.foes.keys():
		w.foes[who] += delta
		if w.foes[who] > GRUDGE or not people.has(who):
			w.foes.erase(who)
	var at: Vector2 = people.get(w.victim, w.aim) if w.victim != null else w.aim
	match w.state:
		St.LURK:
			w.health = minf(w.whole, w.health + REGEN * delta)
			if w.guards and w.calm <= 0.0 and _guard(w, delta):
				return
			if w.calm <= 0.0:
				var who := _nearest(w, people, ALERT if w.alert > 0.0 else _hears(w, people))
				if w.guards and w.quarry != null and people.has(w.quarry):
					who = w.quarry
				elif _leaving(w, who):
					who = null
				if who != null and w.pos.distance_to(people[who]) > NOTICE and w.pos.distance_to(w.lair) < _leash(w):
					_swim(w, people[who], STALK_SPEED, delta)
					w.to = w.pos
					w.t = 0.0
					return
				if who != null:
					w.victim = who
					w.foes.clear()
					w.again = w.alert > 0.0
					w.face = (people[who] - w.pos).normalized()
					_go(w, St.SCREAM)
					_scream(w, 0.45, 6.0)
					_throw(w)
					_shake_view(w, 1.0)
					return
			if w.alert > 0.0 and w.calm <= 0.0 and _follow(w, people, delta):
				return
			var light := _by_fire(w.pos)
			if not light.is_finite():
				light = _by_torches(w.pos)
			if light.is_finite():
				var off := (w.pos - light).normalized() if light.distance_to(w.pos) > 0.05 else w.face
				_swim(w, w.pos + off * 2.0, SHY_SPEED, delta)
				w.to = w.pos
				w.t = 0.0
			elif w.t > w.rest:
				if w.pos.distance_to(w.to) < 0.3 or w.t > w.rest + 12.0:
					var p := w.lair + Vector2.from_angle(_rng.randf() * TAU) * _rng.randf() * ROAM
					if _roomy(p):
						w.to = p
					_flatten(w.pos, FLATTEN) # (where it lies now)
					w.rest = _rng.randf_range(REST.x, REST.y)
					w.t = 0.0
				else:
					_swim(w, w.to, CRAWL_SPEED, delta)
		St.SCREAM:
			if people.has(w.victim):
				w.face = w.face.lerp((at - w.pos).normalized(), clampf(delta * 4.0, 0.0, 1.0)).normalized()
			if w.t >= 0.8:
				_warn(w)
			if w.t >= _scream_time(w):
				_next(w, people)
		St.CHASE:
			if not people.has(w.victim) or not _prey(w, w.victim, at) or _leaving(w, w.victim):
				w.firm += delta
			else:
				w.firm = 0.0
				w.aim = at + _going(w, w.victim) * 0.8
			var goal := w.spot if w.spot.is_finite() else w.aim
			var d := w.pos.distance_to(goal)
			if d < w.best_d - 0.15:
				w.best_d = d
				w.stuck = 0.0
			else:
				w.stuck += delta
			if w.guards and w.firm <= 0.0 and people.has(w.victim) and (w.stuck > 0.4 and d > STRIKE_DIST or w.victim == _player and d > NOTICE * 1.5):
				_settle(w, 0.0) # (no way in the mud: down, and round under the water)
				return
			if w.firm > FIRM_FOR or w.stuck > STUCK or d > _lose(w) or w.pos.distance_to(w.lair) > _leash(w):
				var other := _nearest(w, people, _lose(w) if w.feast else NOTICE)
				if w.spot.is_finite() and w.firm <= FIRM_FOR:
					_chase(w) # (no way round: straight at them)
				elif other != null and other != w.victim and w.pos.distance_to(w.lair) <= _leash(w):
					w.victim = other
					_chase(w)
				else:
					_go(w, St.GIVE_UP)
					w.face = (w.aim - w.pos).normalized() if d > 0.1 else w.face
					_scream(w, 0.36, -3.0)
					_throw(w)
			elif d <= (0.5 if w.spot.is_finite() else STRIKE_DIST) and w.t > (0.3 if w.feast else 0.6) and w.firm <= 0.0:
				_throw(w)
				_scream(w, 0.6, -2.0)
				_shake_view(w, 0.35)
				_row(w, people)
			else:
				_swim(w, goal, (FEAST_SPEED if w.feast else CHASE_SPEED) * smoothstep(0.0, 0.6, w.t), delta)
		St.LOOM:
			var loom := _loom(w)
			if not w.wound and w.t >= loom - _wind(w):
				w.wound = true
				w.cry.pitch_scale = 0.42 # (a low, drawn breath of a cry)
				w.cry.play()
			if w.t < loom - AIM_FIXED and people.has(w.victim) and _in_reach(w, w.victim, at):
				w.aim = at + _lead(w, w.victim) * (AIM_FIXED + STRIKE_TIME) # (where he will be)
				if at.distance_to(w.pos) > REACH + 1.0:
					_chase(w) # (out of its reach: after him)
					return
			if w.aim.distance_to(w.pos) > 0.1:
				w.face = w.face.slerp((w.aim - w.pos).normalized(), clampf(delta * 8.0, 0.0, 1.0)).normalized()
			w.aim = w.pos + (w.aim - w.pos).limit_length(REACH)
			if w.t >= loom:
				_go(w, St.STRIKE)
		St.STRIKE:
			if w.t >= STRIKE_TIME and not w.bitten:
				w.bitten = true
				_throw(w, w.aim)
				if _caught(w, people):
					return
				# (Firm ground saves, even right beside it - but not who fights it.)
				var hit := people.keys().filter(func(who: Object) -> bool:
					return (people[who] as Vector2).distance_to(w.aim) < (FEAST_R if w.feast else BITE_R) and _in_reach(w, who, people[who]) \
						and (w.feast or who == w.victim or Spearmen.arm_of(who) != "spear"))
				for who: Object in hit:
					if who == _player and _runs(w, who):
						_player.stagger = STAGGER
					map.beasts().harm(who, FEAST if w.feast else BITE if who == w.victim or not hit.has(w.victim) else BRUISE, w.pos)
				if w.mark == w.victim:
					w.mark = null
				w.left -= 1
				_shake_view(w, 0.3)
				_go(w, St.SPENT)
		St.SPENT:
			if _passing(w) and w.t >= FEAST_BETWEEN and w.mark == null and not _prey(w, _player, _player.map_position()):
				_settle(w, 0.0) # (after him, under the mud)
				return
			var run := _runner(w, people) if w.t >= FEAST_BETWEEN and w.mark == null else null
			if run != null:
				_after(w, run, people[run])
			elif w.feast and w.t >= FEAST_BETWEEN:
				_next(w, people)
			elif w.left > 0 and w.t >= BETWEEN:
				var who := _target(w, people)
				if who != null:
					_aim_at(w, who, people[who])
				else:
					w.left = 0
					_next(w, people) # (nobody in reach: after them)
			elif w.left <= 0 and w.t >= REST_TIME:
				_next(w, people)
		St.CHOKE:
			_choke(w, people)
		St.GIVE_UP:
			var who := _nearest(w, people, _lose(w))
			if who != null and w.t > 0.2 and not _leaving(w, who) and w.pos.distance_to(w.lair) <= _leash(w):
				_after(w, who, people[who]) # (in the mire again: on)
			elif w.t >= GIVE_UP_TIME:
				_settle(w, 1.0 if w.feast else CALM)
		St.DIE:
			if w.t >= DIE_TIME:
				w.root.queue_free()
				_worms.erase(w)


## The first time it screams at the lord and a few men, he says what that
## means: while there is still time to turn back.
func _warn(w: Worm) -> void:
	if w.warned or _level == null or w.health < w.whole * 0.5 or _player.map_position().distance_to(w.pos) > 25.0:
		return
	var men := map.spearmen().people().values().filter(func(p: Vector2) -> bool:
		return p.distance_to(_player.map_position()) < 20.0).size()
	if men >= WEAK:
		return
	w.warned = true
	var talk := _level.get_node_or_null("Talk") as LevelTalk
	if talk == null:
		talk = LevelTalk.add_to(_level) # (no story here: Sandbox, the test fight)
	talk.bark(_player, "We're too weak for this. Back!" if men > 0 else "I'm too weak for this. Back!", 3.0)


func _scream_time(w: Worm) -> float:
	return AGAIN_TIME if w.again else SCREAM_TIME


## Who goes where (moves).
func _watch(w: Worm, people: Dictionary, delta: float) -> void:
	for who: Variant in w.moves.keys():
		if not people.has(who):
			w.moves.erase(who)
	if delta <= 0.0:
		return
	if w.guards and (not w.entry.is_finite() or not _marsh(_player.map_position())):
		w.entry = _player.map_position()
	for who: Object in people:
		var p: Vector2 = people[who]
		var m: Array = w.moves.get(who, [p, Vector2.ZERO])
		var v: Vector2 = (p - m[0]) / delta
		if v.length() > 12.0:
			v = Vector2.ZERO # (set down somewhere else)
		w.moves[who] = [p, (m[1] as Vector2).lerp(v, 1.0 - exp(-5.0 * delta))]


func _lead(w: Worm, who: Object) -> Vector2:
	return Vector2.ZERO if _leaving(w, who) else _going(w, who)


func _going(w: Worm, who: Object) -> Vector2:
	return w.moves[who][1] if who != null and w.moves.has(who) else Vector2.ZERO


func _runs(w: Worm, who: Object) -> bool:
	if _leaving(w, who):
		return false
	if who != null and who == _player and _player.stagger > 0.0:
		return true # (down in the mud: it does not let go of him)
	return who != null and not w.foes.has(who) and _going(w, who).length() > RUNNING


## The nearest one wading on without fighting it, the lord after his men (the
## guard: before them).
## (null: nobody.)
func _runner(w: Worm, people: Dictionary) -> Object:
	# (The guard doesn't let the lord by, however many of his men keep it busy.)
	if w.guards and people.has(_player) and _runs(w, _player) and _marsh(people[_player]) and _prey(w, _player, people[_player]):
		return _player
	var best: Object = null
	var d := _lose(w)
	var lord_too := w.guards or not _men_within(w, people, d)
	for who: Object in people:
		if (who != _player or lord_too) and _runs(w, who) and w.pos.distance_to(people[who]) < d and _prey(w, who, people[who]):
			d = w.pos.distance_to(people[who])
			best = who
			if w.guards and who == _player:
				break
	return best if w.pos.distance_to(w.lair) <= _leash(w) else null


func _after(w: Worm, who: Object, at: Vector2) -> void:
	if at.distance_to(w.pos) <= REACH - 1.0:
		_aim_at(w, who, at)
		return
	w.victim = who
	w.aim = at
	_chase(w)


## Awake under the mud: it keeps as near to the nearest of them as its mire
## goes. (Whether there is anyone.)
func _follow(w: Worm, people: Dictionary, delta: float) -> bool:
	var best := Vector2.INF
	var d := ALERT
	for who: Object in people:
		var p: Vector2 = people[who]
		if w.pos.distance_to(p) < d:
			d = w.pos.distance_to(p)
			best = p
	if not best.is_finite() or _by_fire(w.pos).is_finite() or _by_torches(w.pos).is_finite() \
			or _by_fire(best).is_finite() or w.pos.distance_to(w.lair) > _leash(w):
		return false
	if d > 4.0:
		_swim(w, best, STALK_SPEED, delta)
	w.to = w.pos
	w.t = 0.0
	return true


## How far off it notices them: many feet shake the mire.
func _hears(w: Worm, people: Dictionary) -> float:
	var n := 0
	for who: Object in people:
		if w.pos.distance_to(people[who]) < NOTICE_MOST and _bog(people[who]):
			n += 1
	return minf(HEARS + NOTICE_MORE * maxi(n - 1, 0), NOTICE_MOST)


## Whether nobody (or next to nobody) fights it: then it feeds.
func _hungry(w: Worm, delta: float) -> void:
	w.pain *= exp(-delta / PAIN_TIME)
	w.alert = ALERT_TIME if w.state not in [St.LURK, St.DIE] else w.alert - delta
	if w.state in [St.LURK, St.DIE]:
		w.out = 0.0
		w.feast = false
		return
	w.out += delta
	if w.state in [St.CHOKE, St.GIVE_UP]:
		return
	var now := w.pain < PAIN and w.out > HUNGRY_AFTER
	if now and not w.feast:
		_scream(w, 0.5, 3.0)
		_shake_view(w, 0.6)
	w.feast = now


func _lose(w: Worm) -> float:
	return FEAST_LOSE if w.feast else LOSE


func _leash(w: Worm) -> float:
	if w.guards:
		return INF if _marsh(w.pos) else 0.0
	return FEAST_LEASH if w.feast else LEASH


func _wind(w: Worm) -> float:
	return WIND * (0.5 if w.feast or w.quick else 1.0)


func _loom(w: Worm) -> float:
	return FEAST_LOOM if w.feast or w.quick else LOOM_TIME if w.left == STRIKES else LOOM_NEXT


## The bite comes down on a shield: its bearer's, or that of one beside whom
## it meant. It swallows it.
func _caught(w: Worm, people: Dictionary) -> bool:
	var best: Spearmen.Spearman = null
	var d := CATCH
	for who: Object in people:
		var s := who as Spearmen.Spearman
		if s == null or not s.shield or not _in_reach(w, s, people[who]):
			continue
		var off: float = 0.0 if s == w.victim else w.aim.distance_to(people[who])
		if off < d:
			d = off
			best = s
	if best == null:
		return false
	var men := map.spearmen()
	men.fx.splinters(best.sprite.position, people[best] - w.pos)
	men.lose_shield(best)
	map.beasts().harm(best, BRUISE, w.pos)
	w.mark = best
	w.left = maxi(w.left - 1, 1)
	w.morsel = Sprite3D.new()
	w.morsel.texture = ImageTexture.create_from_image(Spearmen._shield_image(false))
	w.morsel.pixel_size = CameraController.SPRITE_PIXEL * 1.25
	w.morsel.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	w.morsel.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	w.morsel.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
	w.morsel.visible = false
	add_child(w.morsel)
	_shake_view(w, 0.4)
	_go(w, St.CHOKE)
	return true


## The shield in its throat: it whips its head about, spits it out - and goes
## for who did that to it.
func _choke(w: Worm, people: Dictionary) -> void:
	var long := FEAST_CHOKE if w.feast else CHOKE_TIME
	var at := _base(w) + w.head + w.look.normalized() * 0.7 * SIZE
	if is_instance_valid(w.morsel):
		w.morsel.visible = w.root.visible and w.t > 0.15
		w.morsel.position = at + (_rig.camera.global_basis.z * 1.2 if _rig and _rig.camera else Vector3.ZERO)
	if not w.cry.playing and _rng.randf() < 0.03:
		w.cry.pitch_scale = _rng.randf_range(0.4, 0.5)
		w.cry.play()
	if w.t < long:
		return
	_spit(w, at)
	_scream(w, 0.5, 0.0)
	var who := w.mark
	if who != null and people.has(who) and _prey_marked(w, who, people[who]):
		w.foes[who] = 0.0
		if w.pos.distance_to(people[who]) <= REACH:
			w.struck.erase(who)
			_aim_at(w, who, people[who])
			return
		if _prey(w, who, people[who]) and w.pos.distance_to(people[who]) <= _lose(w):
			w.victim = who
			w.aim = people[who]
			_chase(w)
			return
	w.mark = null
	_next(w, people)


func _prey_marked(w: Worm, who: Object, p: Vector2) -> bool:
	w.foes[who] = 0.0 # (firm ground within its reach is no shelter to him)
	return _prey(w, who, p)


## Out with the shield: it flies, lies in the mud a while and sinks.
func _spit(w: Worm, from: Vector3) -> void:
	var m := w.morsel
	w.morsel = null
	if not is_instance_valid(m):
		return
	var to2 := w.pos + w.face.rotated(_rng.randf_range(-0.9, 0.9)) * _rng.randf_range(6.0, 8.0)
	var to := Vector3(to2.x, map.generator.surface_at(to2) + 0.35, to2.y)
	var tw := m.create_tween()
	tw.tween_method(func(k: float) -> void:
		m.position = from.lerp(to, k) + Vector3.UP * sin(k * PI) * 2.0
		m.rotation.z = k * 9.0, 0.0, 1.0, 0.7)
	tw.tween_interval(5.0)
	tw.tween_property(m, "position", to + Vector3.DOWN * 1.2, 2.0)
	tw.tween_callback(m.queue_free)


## What now, out of the mud and free to choose: strikes at those in reach,
## there or from another side; after the others; or away.
func _next(w: Worm, people: Dictionary) -> void:
	var run := _runner(w, people) if w.mark == null else null
	if run != null:
		_after(w, run, people[run])
		return
	var who := _target(w, people)
	if who != null:
		if w.state == St.SPENT and not w.feast and w.mark == null and _rng.randf() < MOVE:
			w.victim = who
			w.aim = people[who]
			_chase(w)
			for i in 8:
				var p := w.aim + Vector2.from_angle(_rng.randf() * TAU) * STRIKE_DIST * 0.8
				if p.distance_to(w.pos) > 3.0 and _roomy(p) and not _walled(w.pos, p):
					w.spot = p
					break
			if w.spot.is_finite():
				return
		_row(w, people)
		return
	who = w.mark if w.mark != null and _prey(w, w.mark, people[w.mark]) else _nearest(w, people, _lose(w))
	if who != null and w.pos.distance_to(w.lair) <= _leash(w):
		w.victim = who
		w.aim = people[who]
		_chase(w)
	else:
		_go(w, St.GIVE_UP)
		_scream(w, 0.36, -3.0)


## Whom it strikes next: in its reach, not struck yet in this row, those who
## hit it before the rest, the nearest of them. (null: nobody.)
func _target(w: Worm, people: Dictionary) -> Object:
	var best: Object = null
	var top := INF
	var lord_too := w.guards or not _men_within(w, people, REACH)
	for who: Object in people:
		var d := w.pos.distance_to(people[who])
		if d > REACH or (who == _player and not lord_too and who != w.mark) or not _prey(w, who, people[who]):
			continue
		d += (0.0 if w.foes.has(who) else 50.0) + (100.0 if w.struck.has(who) else 0.0) - (1000.0 if who == w.mark else 0.0) \
			- (500.0 if w.guards and who == _player and not w.foes.has(who) else 0.0)
		if d < top:
			top = d
			best = who
	return best


## A row of STRIKES begins.
func _row(w: Worm, people: Dictionary) -> void:
	w.left = STRIKES
	w.struck.clear()
	var who := _target(w, people)
	if who == null:
		who = w.victim
	_aim_at(w, who, people.get(who, w.aim))


func _aim_at(w: Worm, who: Object, at: Vector2) -> void:
	w.victim = who
	w.struck.append(who)
	w.aim = at
	w.bitten = false
	w.wound = false
	w.quick = _runs(w, who)
	_go(w, St.LOOM)


## The view shakes, `by` of SHAKE: less from afar, not at all out of sight.
func _shake_view(w: Worm, by: float) -> void:
	if not seen.is_valid() or seen.call(w.pos):
		var off := Vector2(_rig.position.x, _rig.position.z).distance_to(w.pos)
		by *= clampf(1.5 - off / 30.0, 0.0, 1.0)
		if by >= _shake_by * _shake:
			_shake_by = by
			_shake = 1.0


func _process_shake(delta: float) -> void:
	if _shake <= 0.0 or _rig == null or _rig.camera == null:
		return
	_shake = maxf(_shake - delta / SHAKE_TIME, 0.0)
	var now := Time.get_ticks_msec() * 0.001
	var k := SHAKE * _shake_by * _shake * _shake
	_rig.camera.h_offset = k * sin(now * 71.0)
	_rig.camera.v_offset = k * sin(now * 93.0 + 1.3)


func _chase(w: Worm) -> void:
	w.spot = Vector2.INF
	w.firm = 0.0
	w.stuck = 0.0
	w.best_d = INF
	_go(w, St.CHASE)


## Under again, then home to its lair bit by bit.
func _settle(w: Worm, calm: float) -> void:
	w.victim = null
	w.calm = calm
	w.to = w.lair
	w.rest = 1.0
	_go(w, St.LURK)


# --- the shared beast hook ----------------------------------------------

func owns(b: Object) -> bool:
	return b is Worm and _worms.has(b)


## Some of it out of the mud, where it can be struck.
func alive(b: Object) -> bool:
	return owns(b) and (b as Worm).state not in [St.LURK, St.DIE] and not (b as Worm).shape.is_empty()


func _out(w: Worm) -> bool:
	return w.state in [St.SCREAM, St.LOOM, St.STRIKE, St.SPENT, St.GIVE_UP, St.CHOKE] and w.rise > 0.5


## (Also while it crawls after someone, its back out of the mud.)
func fighters() -> Array:
	return _worms.filter(func(w: Worm) -> bool: return (_out(w) and w.state != St.GIVE_UP) or (w.state == St.CHASE and alive(w)))


## Aimed at the trunk, where it stands out of the mud.
func body_position(b: Object) -> Vector3:
	var w := b as Worm
	return Vector3(w.pos.x, map.generator.surface_at(w.pos) + 1.0 * SIZE, w.pos.y)


func hurt(b: Object, amount: float, from: Vector2, by: Object = null) -> void:
	if not alive(b):
		return
	var w := b as Worm
	var strong := false
	if by is Spearmen.Spearman:
		var arm := Spearmen.arm_of(by)
		if arm == "bow" and _reared(w):
			amount *= ARROW_HEAD
			strong = true
		elif arm == "axe" and _by_body(w, from):
			amount *= AXE_BODY
			strong = true
	w.health -= amount
	w.pain += amount
	w.flash = 2.4 if strong else 1.0
	w.thud.pitch_scale = _rng.randf_range(0.75, 0.9)
	w.thud.play()
	if not w.cry.playing and not w.voice.playing:
		w.cry.pitch_scale = _rng.randf_range(0.55, 0.7) # (the Stingers' scream, slowed)
		w.cry.play()
	if by != null and map.beasts().people().has(by):
		w.foes[by] = 0.0
	if w.health <= 0.0:
		_spit(w, _base(w) + w.head)
		w.victim = null
		if from.distance_to(w.pos) > 0.1:
			w.face = (w.pos - from).normalized()
		_go(w, St.DIE)
		_shake_view(w, 0.6)
		_scream(w, 0.42, 3.0)
		_throw(w)


func _reared(w: Worm) -> bool:
	return w.state in [St.SCREAM, St.LOOM, St.CHOKE] and w.rise > 0.5


## Whether an axe swung at `from` reaches its body, not only its head.
func _by_body(w: Worm, from: Vector2) -> bool:
	var top := _base(w) + w.head
	for q in w.shape:
		if Vector2(q.x, q.z).distance_to(from) <= Spearmen.SWING + THICK \
				and q.y - map.generator.surface_at(Vector2(q.x, q.z)) < TOO_HIGH \
				and (w.rise < 0.5 or Vector3(q.x, q.y, q.z).distance_to(top) > HEAD_LONG):
			return true
	return false


func long_reach(_b: Object) -> bool:
	return true


## Arrows fly at its head while it rears.
func arrow_mark(b: Object) -> Vector3:
	var w := b as Worm
	return _base(w) + w.head * 0.95 if _reared(w) else body_position(b)


## The part of it they can reach that is nearest to `from`.
func part_near(b: Object, from: Vector2) -> Vector3:
	var w := b as Worm
	var best := body_position(b)
	var d := INF
	for q in w.shape:
		var h := q.y - map.generator.surface_at(Vector2(q.x, q.z))
		if h < TOO_HIGH and Vector2(q.x, q.z).distance_to(from) < d:
			d = Vector2(q.x, q.z).distance_to(from)
			best = Vector3(q.x, q.y, q.z)
	return best


func pick(p: Vector2, cam: Camera3D) -> Object:
	for w in _worms:
		if not alive(w) or not w.root.visible:
			continue
		for q4 in w.shape:
			var q := Vector3(q4.x, q4.y, q4.z)
			var at := cam.unproject_position(q)
			if at.distance_to(p) < at.distance_to(cam.unproject_position(q + cam.global_basis.x * q4.w)) + 8.0:
				return w
	return null


## Reached from farther off: a thick trunk.
func girth(_b: Object) -> float:
	return THICK


# --- its pose -----------------------------------------------------------

func _base(w: Worm) -> Vector3:
	return Vector3(w.pos.x, map.generator.surface_at(w.pos), w.pos.y)


func _pose(w: Worm, delta: float) -> void:
	var f := Vector3(w.face.x, 0.0, w.face.y)
	var head := Vector3.UP * HIGH * 0.8
	var look := Vector3.UP
	var mouth := 0.0
	var rise := 0.0
	var back := 0.0
	var quick := 6.0
	var now := Time.get_ticks_msec() * 0.001
	var strike := Vector3(w.aim.x - w.pos.x, 0.0, w.aim.y - w.pos.y)
	strike.y = map.generator.surface_at(w.aim) - map.generator.surface_at(w.pos)
	match w.state:
		St.SCREAM:
			rise = 1.0
			back = 0.8
			var k := smoothstep(0.08, 0.3, w.t) * (1.0 - smoothstep(_scream_time(w) - 0.5, _scream_time(w) - 0.1, w.t))
			mouth = k * (0.92 + sin(now * 38.0) * 0.08)
			head = Vector3.UP * (HIGH - k * 0.25) + f * (0.5 + k * 0.7) + Vector3(sin(now * 31.0), 0, cos(now * 27.0)) * 0.06 * k
			look = f * (0.35 + k * 0.75) + Vector3.UP * 0.5
			# The leap: shoots up past its height, then comes down to scream.
			head += Vector3.UP * 1.5 * (1.0 - smoothstep(0.12, 0.5, w.t))
			quick = 14.0 if w.t < 0.5 else 8.0
		St.CHASE:
			back = 1.0
		St.LOOM:
			rise = 1.0
			back = 0.8
			# Sways over them, low; then draws back and up, and hangs there.
			var left := _loom(w) - w.t
			var k := smoothstep(_wind(w), _wind(w) * 0.35, left)
			var s := f.cross(Vector3.UP)
			head = Vector3.UP * HIGH * lerpf(0.74, 1.08, k) + f * lerpf(1.2, -1.5, k) + s * sin(now * 2.6) * 0.45 * (1.0 - k)
			head += (s * sin(now * 47.0) + Vector3.UP * sin(now * 39.0)) * 0.09 * k
			look = f * 1.0 + Vector3.UP * lerpf(-0.1, 0.15, k)
			mouth = lerpf(0.12, 1.0, k)
			quick = lerpf(5.0, 8.0, k) * (1.6 if w.feast else 1.0)
		St.STRIKE:
			rise = 1.0
			back = 0.8
			head = strike / SIZE + Vector3.UP * 0.75
			look = f * 0.6 - Vector3.UP
			mouth = 1.0
			quick = 20.0
		St.SPENT:
			rise = 1.0
			back = 0.8
			head = strike / SIZE * 0.94 + Vector3.UP * (0.75 + sin(now * 5.0) * 0.06)
			look = f - Vector3.UP * 0.35
			mouth = 0.15 + 0.12 * sin(now * 7.0)
			quick = 10.0
			if w.left <= 0 and w.t > 0.9:
				# Tired: it lifts its head a little, swaying, panting.
				head = head.lerp(Vector3.UP * HIGH * 0.42 + f * 1.5 + f.cross(Vector3.UP) * sin(now * 2.2) * 0.4, 0.8)
				mouth = 0.3 + 0.2 * sin(now * 5.0)
				quick = 3.0
		St.CHOKE:
			# Whips its head about, gagging; the last moment it spits.
			rise = 1.0
			back = 0.8
			var s := f.cross(Vector3.UP)
			var out := smoothstep(0.35, 0.1, (FEAST_CHOKE if w.feast else CHOKE_TIME) - w.t)
			head = Vector3.UP * HIGH * 0.62 + f * (1.0 + out * 1.2) + s * sin(now * 8.0) * 1.1 * (1.0 - out) + Vector3.UP * sin(now * 13.0) * 0.25
			look = f * (0.8 + out) + Vector3.UP * (0.5 - out * 0.4) + s * sin(now * 8.0 + 0.6) * 0.8 * (1.0 - out)
			mouth = lerpf(0.6 + 0.3 * sin(now * 17.0), 1.0, out)
			quick = 11.0
		St.GIVE_UP:
			rise = 1.0 - smoothstep(GIVE_UP_TIME - 0.7, GIVE_UP_TIME, w.t)
			head = Vector3.UP * HIGH * 0.5 + f * 0.7 + f.cross(Vector3.UP) * sin(now * 3.0) * 0.35
			look = f + Vector3.UP * 0.25
			mouth = 0.35 * (1.0 - smoothstep(0.6, 1.2, w.t))
			quick = 4.0
		St.DIE:
			# Thrashes, falls over sideways, the mire takes it.
			rise = 1.0 - smoothstep(3.0, DIE_TIME, w.t) * 0.62
			var k := smoothstep(0.7, 1.5, w.t)
			var s := f.cross(Vector3.UP)
			head = (Vector3.UP * HIGH * 0.9 + s * sin(now * 13.0) * 0.8).lerp(f * 3.2 + s * 0.8 + Vector3.UP * 0.55, k * k)
			look = (Vector3.UP + s * sin(now * 13.0) * 0.5).lerp(f + s * 0.4 - Vector3.UP * 0.1, k)
			mouth = lerpf(0.9, 0.4, k)
			quick = 12.0
	var e := 1.0 - exp(-quick * delta)
	w.rise = lerpf(w.rise, rise, 1.0 - exp(-maxf(quick, 7.0) * delta))
	w.head = w.head.lerp(head * SIZE, e) # (the poses: for SIZE 1)
	w.look = w.look.lerp(look.normalized(), e)
	w.mouth = lerpf(w.mouth, mouth, 1.0 - exp(-14.0 * delta))
	w.back = lerpf(w.back, back, 1.0 - exp(-3.0 * delta))
	w.flash = move_toward(w.flash, 0.0, delta * 6.0)


# --- drawing ------------------------------------------------------------

func _draw(w: Worm, delta: float) -> void:
	w.root.visible = not seen.is_valid() or seen.call(w.pos)
	var night: float = map.heat().night
	var gen := map.generator
	var base := _base(w)
	var now := Time.get_ticks_msec() * 0.001 + w.seed
	for p: AudioStreamPlayer3D in [w.voice, w.rumble, w.pop, w.cry, w.thud]:
		p.position = base
	var out := w.rise > 0.02
	w.fore.visible = out
	w.shape.clear()
	var f := Vector3(w.face.x, 0.0, w.face.y)
	var side := Vector3.UP.cross(f).normalized()
	if out:
		# From deep under, up through the mud, over to the head.
		var down := Vector3.DOWN * (1.0 - w.rise) * (maxf(w.head.y, 1.0) + 1.6 * SIZE)
		var look := w.look.normalized()
		var tall := maxf(w.head.length(), 1.5 * SIZE)
		var a := base + Vector3.DOWN * 2.4 * SIZE - f * 0.9 * SIZE + down
		var d := base + w.head + down
		var b := base + Vector3.UP * tall * 0.55 - f * 0.5 * SIZE + down
		var c := d - look * tall * 0.36
		var pts := PackedVector4Array()
		var length := 0.0
		var last := a
		for i in POINTS:
			var k := i / float(POINTS - 1)
			var p := a.bezier_interpolate(b, c, d, k)
			p += side * sin(now * 2.2 + k * 5.0) * 0.12 * SIZE * k * (1.0 - k) * 4.0
			length += p.distance_to(last)
			last = p
			# A little thicker low down, a neck, a heavy head.
			var r := THICK * (1.08 - 0.3 * smoothstep(0.3, 0.8, k) + 0.2 * smoothstep(0.85, 1.0, k))
			pts.append(Vector4(p.x, p.y, p.z, r * (1.0 + 0.04 * sin(now * 4.0 - k * 9.0))))
		_shows(w, pts)
		_feed(w.fore, w, pts, side, length, base.y, night)
	# The back: along the way it came, arching out of the mud.
	w.rear.visible = w.back > 0.03
	if w.rear.visible:
		var pts := PackedVector4Array()
		var length := 0.0
		var last := Vector3.ZERO
		for i in POINTS:
			var j := POINTS - 1 - i
			var q := w.track[j]
			if j > 0:
				# (Between the points kept, so it glides rather than jumps.)
				q = q.lerp(w.track[j - 1], clampf(w.track[0].distance_to(w.pos) / HISTORY, 0.0, 1.0))
			else:
				q = w.pos
			var s := j * HISTORY / SIZE
			var arch := sin(s * 1.75 - (now * 5.0 if w.state == St.CHASE else now * 0.8))
			var env := smoothstep(0.0, 0.9, s) * (1.0 - smoothstep(3.4, 4.9, s))
			var y := lerpf(-1.3, lerpf(-0.75, 0.12, arch * 0.5 + 0.5), env * w.back)
			var p := Vector3(q.x, gen.surface_at(q) + y * SIZE, q.y)
			length += p.distance_to(last) if i > 0 else 0.0
			last = p
			pts.append(Vector4(p.x, p.y, p.z, THICK * lerpf(0.5, 0.95, 1.0 - s * SIZE / (POINTS * HISTORY))))
		var way := w.track[0] - w.track[POINTS - 1]
		var fw := Vector3(way.x, 0.0, way.y).normalized() if way.length() > 0.2 else f
		_shows(w, pts)
		_feed(w.rear, w, pts, Vector3.UP.cross(fw), length, base.y - 0.45 * SIZE, night)
	_draw_mud(w, delta, out, night)
	_draw_bubbles(w, delta, night)
	# The mud churning as it goes.
	var loud := w.state == St.CHASE and w.root.visible
	if loud and not w.rumble.playing:
		w.rumble.play(_rng.randf() * 2.0)
	elif not loud and w.rumble.playing:
		w.rumble.stop()


## Keeps what of `pts` (its spine) stands out of the mud.
func _shows(w: Worm, pts: PackedVector4Array) -> void:
	for p in pts:
		if p.y + p.w * 0.6 > map.generator.surface_at(Vector2(p.x, p.z)):
			w.shape.append(p)


func _feed(m: MeshInstance3D, w: Worm, pts: PackedVector4Array, side: Vector3, length: float, mud_y: float, night: float) -> void:
	var mat := m.material_override as ShaderMaterial
	mat.set_shader_parameter("spine", pts)
	mat.set_shader_parameter("side", side)
	mat.set_shader_parameter("body_len", snappedf(length, 0.5)) # (steps: the rings don't slide)
	mat.set_shader_parameter("mouth", w.mouth)
	mat.set_shader_parameter("mud_y", mud_y)
	mat.set_shader_parameter("flash", w.flash * 0.2)
	mat.set_shader_parameter("night", night)


## Churned mud: round where it comes out, and a trail fading behind it.
func _draw_mud(w: Worm, delta: float, out: bool, night: float) -> void:
	for i in range(w.trail.size() - 1, -1, -1):
		w.trail[i].z += delta
		if w.trail[i].z > 3.5:
			w.trail.remove_at(i)
	if w.state == St.CHASE and (w.trail.is_empty() or Vector2(w.trail[0].x, w.trail[0].y).distance_to(w.pos) > 0.7):
		w.trail.push_front(Vector3(w.pos.x, w.pos.y, 0.0))
		_flatten(w.pos, FLATTEN_WAY)
		if w.trail.size() > SPOTS - 2:
			w.trail.resize(SPOTS - 2)
	var spots := PackedVector4Array()
	spots.resize(SPOTS)
	var stir := maxf(w.rise, 0.75 if w.state == St.CHASE else (0.8 if w.state == St.LURK else 0.0))
	spots[0] = Vector4(w.pos.x, w.pos.y, 1.5 * SIZE, stir)
	if w.state == St.SPENT:
		spots[1] = Vector4(w.aim.x, w.aim.y, 1.25 * SIZE, maxf(1.0 - w.t / REST_TIME * 0.5, 0.0))
	for i in w.trail.size():
		var p := w.trail[i]
		spots[i + 2] = Vector4(p.x, p.y, 0.95 * SIZE, 1.0 - p.z / 3.5)
	w.mud.visible = not map.generator.is_water(w.pos)
	var mat := w.mud.material_override as ShaderMaterial
	mat.set_shader_parameter("churn", spots)
	mat.set_shader_parameter("ripple", Vector3(w.pos.x, w.pos.y, 0.9 if out or w.state == St.CHASE else 0.7))
	mat.set_shader_parameter("night", night)
	var gen := map.generator
	var at := Vector2i(((w.pos - gen.terrain_origin) / gen.terrain_step).floor())
	if at == w.mud_at:
		return
	w.mud_at = at
	# The terrain's own triangles round it, so it lies flush.
	var n := ceili(8.5 / gen.terrain_step)
	var side := n * 2 + 1
	var verts := PackedVector3Array()
	var norms := PackedVector3Array()
	var idx := PackedInt32Array()
	for z in side:
		for x in side:
			var p := gen.terrain_origin + Vector2(at.x + x - n, at.y + z - n) * gen.terrain_step
			verts.append(Vector3(p.x, gen.surface_at(p), p.y))
			norms.append(Vector3.UP)
	for z in side - 1:
		for x in side - 1:
			var i := z * side + x
			idx.append_array([i, i + 1, i + side, i + 1, i + side + 1, i + side])
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = verts
	arr[Mesh.ARRAY_NORMAL] = norms
	arr[Mesh.ARRAY_INDEX] = idx
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	w.mud.mesh = mesh


## Bubbles swell over where it lies, and burst.
func _draw_bubbles(w: Worm, delta: float, night: float) -> void:
	var mm := w.foam.multimesh
	(mm.mesh.surface_get_material(0) as ShaderMaterial).set_shader_parameter("night", night)
	var busy := w.state != St.DIE or w.t > 2.0
	for i in BUBBLES:
		var b := w.bubbles[i]
		b.z += delta
		var life := 0.8 + b.w * 3.5
		if b.z > life:
			if w.state == St.LURK and w.root.visible and b.w > 0.2 and not w.pop.playing and _rng.randf() < 0.5:
				w.pop.pitch_scale = _rng.randf_range(0.45, 0.75)
				w.pop.play()
			var q := w.pos + Vector2.from_angle(_rng.randf() * TAU) * sqrt(_rng.randf()) * 1.2 * SIZE
			b = Vector4(q.x, q.y, -_rng.randf() * 0.7, (0.24 + 0.46 * pow(_rng.randf(), 2.0)) if busy else 0.0)
		w.bubbles[i] = b
		var s := b.w * smoothstep(0.0, life * 0.8, b.z) * (1.0 + maxf(0.0, b.z / life - 0.9) * 2.5) if b.z > 0.0 else 0.0
		var p := Vector3(b.x, map.generator.surface_at(Vector2(b.x, b.y)) + 0.03, b.y)
		mm.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3.ONE * maxf(s, 0.0001)), p))


## The reeds give way round p.
func _flatten(p: Vector2, r: float) -> void:
	map._grass.clear_where(Rect2(p, Vector2.ZERO).grow(r),
		func(q: Vector2) -> bool: return q.distance_to(p) < r * (0.85 + 0.15 * sin(q.x * 9.0 + q.y * 7.0)), p)


func _scream(w: Worm, pitch: float, db: float) -> void:
	w.voice.pitch_scale = pitch * _rng.randf_range(0.96, 1.04)
	w.voice.volume_db = db
	w.voice.play()


## Mud thrown up (at where it comes out, or its head goes in).
func _throw(w: Worm, at := Vector2.INF) -> void:
	var p := at if at.is_finite() else w.pos
	w.splash.position = Vector3(p.x, map.generator.surface_at(p) + 0.1, p.y)
	w.splash.restart()
	w.splash.emitting = true


func _splash() -> CPUParticles3D:
	var s := CPUParticles3D.new()
	var cube := BoxMesh.new()
	cube.size = Vector3.ONE * 0.16
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.vertex_color_is_srgb = true
	m.roughness = 1.0
	cube.material = m
	s.mesh = cube
	s.emitting = false
	s.one_shot = true
	s.amount = 80
	s.lifetime = 1.0
	s.explosiveness = 0.92
	s.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	s.emission_sphere_radius = 0.6 * SIZE
	s.direction = Vector3.UP
	s.spread = 48.0
	s.initial_velocity_min = 3.0
	s.initial_velocity_max = 8.5
	s.gravity = Vector3(0, -11.0, 0)
	s.scale_amount_min = 0.5
	s.scale_amount_max = 1.5
	var g := Gradient.new()
	g.colors = PackedColorArray([Color("2c2318"), Color("54452d"), Color("3a2f1f")])
	g.offsets = PackedFloat32Array([0.0, 0.5, 1.0])
	s.color_initial_ramp = g
	s.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return s


func _sound(n: String, db: float, loop := false) -> AudioStreamPlayer3D:
	var p := AudioStreamPlayer3D.new()
	var s := load("res://audio/%s.wav" % n) as AudioStreamWAV
	if loop:
		s = s.duplicate()
		s.loop_mode = AudioStreamWAV.LOOP_FORWARD
		s.loop_end = int(s.get_length() * s.mix_rate)
		p.pitch_scale = 0.6
	p.stream = s
	p.volume_db = db
	return p


# --- its mesh -----------------------------------------------------------

func _tube(which: String, head: bool) -> MeshInstance3D:
	var l: Dictionary = LOOKS[which]
	var m := MeshInstance3D.new()
	var key := which + str(head)
	if not _meshes.has(key):
		_meshes[key] = _build(l, head)
	m.mesh = _meshes[key]
	var mat := ShaderMaterial.new()
	mat.shader = BODY
	for k: String in ["look", "ring_relief", "back_color", "belly_color", "mark_color"]:
		mat.set_shader_parameter(k, l[k])
	mat.set_shader_parameter("ring_len", float(l.ring_len) * SIZE)
	m.material_override = mat
	m.custom_aabb = AABB(Vector3(-500, -50, -500), Vector3(1000, 100, 1000))
	return m


## The mesh the shader bends (its vertex() says what each part's numbers are).
static func _build(l: Dictionary, head: bool) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var put := func(v: Vector3, n: Vector3, uv: Vector2, part: int, turn: float, kind: int) -> void:
		st.set_color(Color(kind / 4.0, 0, 0))
		st.set_normal(n)
		st.set_uv(uv)
		st.set_uv2(Vector2(part, turn))
		st.add_vertex(v)
	for i in RINGS:
		for j in ROUND:
			for c: Vector2i in [Vector2i(0, 0), Vector2i(1, 0), Vector2i(0, 1), Vector2i(1, 0), Vector2i(1, 1), Vector2i(0, 1)]:
				put.call(Vector3.ZERO, Vector3.UP, Vector2((i + c.x) / float(RINGS), 0.0), 0, (j + c.y) / float(ROUND), 0)
	# A spike: part 2, out (x), along (y), across (z).
	var spikes: int = l.spikes
	for i in spikes:
		for side: float in [-0.07, 0.07]:
			var t := (i + 1.0) / (spikes + 1.0)
			var h := 0.75 if i % 2 == 0 else 0.5
			var tip := Vector3(h, -0.35, 0)
			var ring := [Vector3(0, 0.2, 0), Vector3(0, 0, 0.16), Vector3(0, -0.22, 0), Vector3(0, 0, -0.16)]
			for k in 4:
				var a: Vector3 = ring[k]
				var b: Vector3 = ring[(k + 1) % 4]
				var n := (b - a).cross(tip - a).normalized()
				for v: Vector3 in [a, b, tip]:
					put.call(v, n, Vector2(t, 0), 2, 0.5 + side, 2)
	if head:
		_head(put, l)
	st.index()
	return st.commit()


## The jaws: petals round the neck's rim - hide outside, flesh inside, teeth
## along both edges and a fang at the tip - and the throat behind them.
static func _head(put: Callable, l: Dictionary) -> void:
	var count: int = l.petals
	var reach: float = l.long
	var wide := PI / count * 1.08
	const N := 6
	for p in count:
		var turn := (p + 0.5) / count
		var edge := func(k: float, s: float, lift: float) -> Vector3:
			# Rounded leaf, curling in toward its tip.
			var half := wide * 0.86 * sqrt(maxf(1.0 - pow(k, 2.2), 0.0)) * (1.0 - 0.15 * k)
			return Vector3(-0.35 * k * k * reach * 0.6 - half * half * s * s * 0.5 + lift, k * reach, half * s)
		for i in N:
			var k0 := i / float(N)
			var k1 := (i + 1) / float(N)
			for s in 4:
				var s0 := s * 0.5 - 1.0
				var s1 := s0 + 0.5
				for layer in 2:
					var lift := 0.0 if layer == 0 else -0.14
					var quad := [edge.call(k0, s0, lift), edge.call(k1, s0, lift), edge.call(k0, s1, lift), edge.call(k1, s1, lift)]
					var n: Vector3 = (quad[2] - quad[0]).cross(quad[3] - quad[0]).normalized()
					if n.x < 0.0:
						n = -n
					if layer == 1:
						n = -n
					for q: int in [0, 1, 2, 1, 3, 2]:
						put.call(quad[q], n, Vector2(quad[q].y, quad[q].z + 3.0), 1, turn, layer)
		# Teeth, pointing in.
		var rows := maxi(2, roundi(reach * 3.0))
		for i in rows:
			for s: float in [-0.8, 0.8]:
				_tooth(put, edge.call((i + 0.6) / (rows + 0.4), s, -0.1), Vector3(-0.3, 0.1, -s * 0.12), 0.09, turn)
		_tooth(put, edge.call(0.93, 0.0, -0.06), Vector3(-0.34, 0.3, 0.0), 0.13, turn)
	# The throat: a dark cup just inside the rim.
	for j in ROUND:
		var a0 := j / float(ROUND)
		var a1 := (j + 1) / float(ROUND)
		put.call(Vector3(0.1, 0.02, 0), Vector3(0, 1, 0), Vector2(0, 0), 1, a0, 1)
		put.call(Vector3(0.1, 0.02, 0), Vector3(0, 1, 0), Vector2(0, 0.4), 1, a1, 1)
		put.call(Vector3(-0.86, -0.55, 0), Vector3(0, 1, 0), Vector2(0.6, 0.2), 1, a0, 1)


static func _tooth(put: Callable, at: Vector3, to: Vector3, r: float, turn: float) -> void:
	var ax := to.normalized()
	var u := ax.cross(Vector3(0.3, 0.2, 1.0)).normalized() * r
	var v := ax.cross(u)
	var ring := [at + u, at + v, at - u, at - v]
	for k in 4:
		var a: Vector3 = ring[k]
		var b: Vector3 = ring[(k + 1) % 4]
		var n := (b - a).cross(at + to - a).normalized()
		if n.dot((a + b) * 0.5 - at) < 0.0:
			n = -n
		for q: Vector3 in [a, b, at + to]:
			put.call(q, n, Vector2(q.y, q.z), 1, turn, 2)
