class_name Trebuchets
extends Node3D
## Trebuchets on wheels: something between a catapult and a trebuchet (the
## user, 2026-12-30: "Can we do something that is a mix of both?"). Four
## soldiers push one along, slower than a ram; before it throws they set it up
## where it stands (its props out, its wheels off the ground's give), and before
## it rolls again they fold it up. It throws far past any bow, over walls, but
## nothing close by.
##
## Its stones hurt whatever is where they come down, whoever's it is (the
## user: "Everything, slow and dodgeable"): walls, buildings, nests, men and
## beasts. It is only ever aimed at what stands still; a stone is long in the
## air, its shadow on the ground shows where it falls.
##
## Its crew are Spearmen with `haul` set to it, as a ram's bearers are (Rams):
## it moves them. Manned, it is one thing to select and command, as a ship is
## (the user, 2026-12-30): whoever picks one of them picks all (Spearmen
## .select_many), and orders go to it. Is one of them lost, the rest go on,
## slower, down to LEAST; it throws only with all of them ("shooting only with 4
## people"). Others are sent to it to fill the places. Left, it stays standing
## as it is, set up or not. The weapon workshop makes it (Villagers
## .BENCH "trebuchets"); Chapter1 makes this node, the clicks are MapControls'.

enum St { IDLE, CALLED, MANNED }
## What a manned one is at.
enum Do { REST, ROLL, SET_UP, FOLD, AIM, WIND, LOAD, THROW }

const MEN := 4
## Fewer than these don't get it to move.
const LEAST := 2
const SPEED := 1.25
const TURN := 0.8
## Turned farther off its way than this it turns where it stands.
const ROUND := 0.45
## Seconds: to set it up, to fold it up; to wind the weight up, to lay a stone
## in the sling, to let the arm come to rest after a throw.
const SET := 4.5
const FOLD := 3.0
const WIND := 5.0
const LAY := 1.8
const SWING := 0.55
const SETTLE := 1.6
## How far it throws, and how near nothing can be hit (m).
const RANGE := 24.0
const NEAR := 8.0
## It is brought this much nearer than it needs to be.
const EASE := 1.5
## A stone: its pace over the ground, the least time in the air, how high it
## goes (a share of the way), how far off it may fall (a share of the way).
const FLIGHT := 9.0
const FLIGHT_LEAST := 1.7
const ARC := 0.42
const OFF := 0.035
const STONE := 0.23
## What one does: to a building (BuildingDamage: 30 stands a small one, 45 a big
## one), to each piece of wall within WALL_WIDE (Palisades: a stake 18, stone
## 90), to a nest (Nests.HEALTH 140), to who is right under it (a soldier has
## 20) and to who is at the edge of BURST.
const BLOW := 16.0
const WALL_BLOW := 45.0
const WALL_WIDE := 0.95
const NEST_BLOW := 50.0
const NEST_WIDE := 1.4
const HIT := 24.0
const GRAZE := 6.0
const BURST := 1.35

## Its build (m; +z: the way it throws and rolls). Big beside the men, so that
## it reads as an engine from afar. All of it is drawn SIZE times that large
## (stand_on; the user, 2026-12-30: "Can we make it a bit larger"); where its men
## stand and what is measured on the map is multiplied by it too.
const SIZE := 1.3
const LONG := 2.6
const WIDE := 0.54
const BEAM_Y := 0.52
const WHEEL := 0.46
const AXLES := 0.36
const PIVOT := 2.4
const ARM := 2.75
const SHORT := 0.8
const SLING := 0.62
## The weight's box: its hanger, how high and how wide it is.
const HANGER := 0.2
const BOX := 0.74
const BOX_WIDE := 0.8
## The arm's angles: wound (its long end down behind), at rest (up, the weight
## down), and where the stone leaves the sling.
const WOUND := -0.78
const UP := 1.75
const LETS_GO := 1.35
const HINGE := 1.35
const PROP := 1.62
## The winch's axle, [up, along], and how often it turns while the arm comes down.
const WINCH := [BEAM_Y + 0.2, -1.0]
const TURNS := 7.0
## Pulls at the winch in a second: the arm comes down by jerks.
const PULLS := 1.2
## Where the men stand, [across, along]: pushing; at the winch and the sling.
const PUSH := [[0.34, -1.72], [-0.34, -1.72], [1.02, -0.7], [-1.02, -0.7]]
const POSTS := [[1.08, -1.0], [-1.08, -1.0], [0.72, -2.2], [-1.18, 0.4]]
## Who lays the stone in, and the pile he takes it from (they set it down
## beside the engine as they set it up).
const LOADER := 2
const PILE := [1.65, -2.6]
const HEAP := [[0.0, 0.0, 0.0], [0.4, 0.0, 0.1], [0.14, 0.0, 0.38], [-0.3, 0.0, 0.3], [0.14, 0.27, 0.15]]
## Its reach on the ground while its crew is selected: the edge of RANGE, that of
## NEAR, and round what it throws at (half as wide as drawn, how strong).
const EDGE := Color(1.0, 0.9, 0.62)
const EDGE_WIDE := 0.09
const EDGE_ALPHA := 0.55
const NEAR_ALPHA := 0.3
## A stone that hit the bare ground lies there this long, then sinks in (s).
const LIES := 14.0
const SINKS := 3.0
const AT_PLACE := 0.4
const SQUEEZE := 7.0
const NEAR_IT := 6.0
## Its wheels are heard once in so many metres.
const CREAK := 1.6
const TREAD := 2.6
const ROCK: Array[String] = ["8d877a", "a29b8b", "746f65", "5f5b54"]
const EARTH: Array[String] = ["5e4b34", "6e5a3e", "4a3b2a", "8d877a"]

## A stone fell at map point `at`.
signal landed(at: Vector2)

var map: Land
var rams: Rams
var all: Array[Thrower] = []
var chips: RamChips
var _air: Array[Shot] = []
## Stones lying where they fell, [node, seconds].
var _lying: Array = []
var _reach: MeshInstance3D
var _reach_key := ""
static var _wood: ShaderMaterial
static var _bare: ShaderMaterial
static var _meshes := {}
static var _shadow_tex: Texture2D


class Thrower:
	var node: Node3D
	## Where words about it hang (MapControls' prompts).
	var mark: Node3D
	var pos := Vector2.ZERO
	var dir := Vector2.RIGHT
	var state: int = St.IDLE
	var doing: int = Do.REST
	var men: Array = []
	## The place of each of them (PUSH, POSTS); those still on their way to one
	## that got free.
	var slots: Array[int] = []
	var late: Array = []
	## 0: folded up, 1: set up.
	var up := 0.0
	## The arm wound down (0..1); a stone in the sling.
	var wound := 0.0
	var laid := false
	var t := 0.0
	var path := PackedVector2Array()
	var path_i := 0
	## What it throws at: a building, a nest or a place in the wall (INF: none).
	var work: PlacedBuilding
	var nest: Nests.Nest
	var wall := Vector2.INF
	var goal := Vector2.INF
	var tries := 0
	var moving := false
	var tread := 0.0
	var rolled := 0.0
	## Its wheels were last heard creaking there (of `rolled`).
	var creaked := -INF
	var angle := UP
	## The pull at the winch that is under way (it is heard once).
	var pull := -1
	## The stone in the loader's hands.
	var carried: Node3D
	## By night: stuck on it (Rams._torch).
	var torch: Node3D

	## How many are at it.
	func hands() -> int:
		return men.size() - late.size()

	## Its pace, and that of all their work at it (1: all are there).
	func share() -> float:
		return maxf(hands(), 1.0) / MEN

	func aims() -> bool:
		return work != null or nest != null or wall.is_finite()


class Shot:
	var node: Node3D
	var shade: Sprite3D
	var from := Vector3.ZERO
	var to := Vector3.ZERO
	var start := Vector2.ZERO
	var t := 0.0
	var span := 1.0
	var high := 0.0


func setup(p_map: Land, p_rams: Rams) -> void:
	map = p_map
	rams = p_rams
	process_priority = rams.process_priority
	chips = RamChips.new()
	chips.name = "Chips"
	chips.ground = map.generator.walk_at
	add_child(chips)
	_reach = MeshInstance3D.new()
	_reach.name = "Reach"
	_reach.material_override = GridOverlay._flat_mat(Color.WHITE)
	_reach.material_override.render_priority = 1
	_reach.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_reach.visible = false
	add_child(_reach)


func clear() -> void:
	chips.clear()
	for s in _air:
		s.node.queue_free()
		s.shade.queue_free()
	_air.clear()
	for l: Array in _lying:
		l[0].queue_free()
	_lying.clear()
	for e in all:
		_free(e)
		e.node.queue_free()
		e.carried.queue_free()
		e.mark.queue_free()
	all.clear()


## One standing folded up at `at`, its front to `dir`, nobody by it.
func add(at: Vector2, dir := Vector2.RIGHT) -> Thrower:
	var e := Thrower.new()
	e.pos = at
	e.dir = dir.normalized()
	e.node = build()
	add_child(e.node)
	e.torch = e.node.get_node("Torch")
	e.carried = _stone(true)
	e.carried.visible = false
	add_child(e.carried)
	e.mark = Node3D.new()
	add_child(e.mark)
	all.append(e)
	_place(e, 0.0)
	return e


# ---------------------------------------------------------------------------
# Orders
# ---------------------------------------------------------------------------

## The nearest of the men `indices` go and take `e` over, or the free places at
## it. False: too few, or it has all it needs.
func take(e: Thrower, indices: Array) -> bool:
	var men := rams.free_men(indices)
	if men.is_empty() or e.men.size() >= MEN or e.men.size() + men.size() < LEAST:
		return false
	men.sort_custom(func(a: Spearmen.Spearman, b: Spearmen.Spearman) -> bool:
		return a.pos.distance_to(e.pos) < b.pos.distance_to(e.pos))
	men = men.slice(0, MEN - e.men.size())
	for m: Spearmen.Spearman in men:
		e.men.append(m)
		map.spearmen().hitch(m, e)
		m.goal = Vector2.INF
		if e.state == St.MANNED:
			e.late.append(m)
	_spread(e)
	if e.state == St.IDLE:
		e.state = St.CALLED
		e.doing = Do.REST
		e.t = 0.0
	return true


## Each to the place nearest him (they don't cross each other), the first
## places first.
func _spread(e: Thrower) -> void:
	var left := e.men.duplicate()
	e.men = []
	e.slots = []
	for i in left.size():
		var at := place(e, i)
		var best: Spearmen.Spearman = left[0]
		for m: Spearmen.Spearman in left:
			if m.pos.distance_to(at) < best.pos.distance_to(at):
				best = m
		left.erase(best)
		e.men.append(best)
		e.slots.append(i)


## `m` can't go on, or is called away: the rest go on without him.
func lose(e: Thrower, m: Spearmen.Spearman) -> void:
	if e.men.size() - 1 < LEAST:
		leave(e)
		return
	e.men.erase(m)
	e.late.erase(m)
	rams.release(m)
	_spread(e)


## Let go of, every man free again, standing there. It stays as it is.
func leave(e: Thrower) -> void:
	if e.state == St.IDLE:
		return
	_free(e)
	e.state = St.IDLE
	e.doing = Do.REST
	e.moving = false
	_aim(e, null, null, Vector2.INF)


## The engines the men `indices` are at (or on their way to).
func of(indices: Array) -> Array[Thrower]:
	var out: Array[Thrower] = []
	for i: int in indices:
		var s := map.spearmen().man(i)
		if s != null and s.haul is Thrower and not out.has(s.haul):
			out.append(s.haul)
	return out


## Rolled to `to`, nothing to throw at there.
func go(e: Thrower, to: Vector2) -> void:
	_aim(e, null, null, Vector2.INF)
	e.goal = to


func throw_at_building(e: Thrower, b: PlacedBuilding) -> void:
	_aim(e, b, null, Vector2.INF)


func throw_at_nest(e: Thrower, n: Nests.Nest) -> void:
	_aim(e, null, n, Vector2.INF)


func throw_at_wall(e: Thrower, at: Vector2) -> void:
	_aim(e, null, null, at)


func _aim(e: Thrower, b: PlacedBuilding, n: Nests.Nest, wall: Vector2) -> void:
	e.work = b
	e.nest = n
	e.wall = wall
	e.goal = Vector2.INF
	e.path = PackedVector2Array()
	e.path_i = 0
	e.tries = 0
	# (What is under way is ended first: a throw, setting it up.)


## Shows on the ground how far `e` throws and what it throws at (null: nothing
## shown); not while it rolls.
func show_reach(e: Thrower) -> void:
	_reach.visible = e != null and e.state == St.MANNED and e.doing != Do.ROLL
	if not _reach.visible:
		return
	var at := _mark(e)
	var key := "%s %s" % [e.pos.snapped(Vector2.ONE * 0.1), at.snapped(Vector2.ONE * 0.1) if at.is_finite() else at]
	if key == _reach_key:
		return
	_reach_key = key
	var st := GridOverlay._Ribbons.new()
	var ring := func(mid: Vector2, far: float, alpha: float) -> void:
		var line := PackedVector2Array()
		for i in 96:
			line.append(mid + Vector2.from_angle(TAU * i / 96.0) * far)
		st.loop(map.generator, line, EDGE_WIDE, Color(EDGE, alpha))
	ring.call(e.pos, RANGE, EDGE_ALPHA)
	ring.call(e.pos, NEAR, NEAR_ALPHA)
	if at.is_finite():
		ring.call(at, BURST, EDGE_ALPHA)
	_reach.mesh = st.commit()


## What `e` has to do first to throw at `at` ("": nothing).
func first(e: Thrower, at: Vector2) -> String:
	var d := e.pos.distance_to(at)
	return "closer" if d > RANGE else "back" if d < NEAR else ""


## The point it is to throw at now (INF: nothing left).
func _mark(e: Thrower) -> Vector2:
	if e.nest != null and e.nest.alive:
		return e.nest.pos
	if e.work != null and rams.can_ram(e.work):
		return Vector2(e.work.node.global_position.x, e.work.node.global_position.z)
	if e.wall.is_finite() and map.village().palisades.stake_near(e.wall, Rams.GAP) != null:
		return e.wall
	return Vector2.INF


# ---------------------------------------------------------------------------
# At it
# ---------------------------------------------------------------------------

## Where man `i` stands now.
func place(e: Thrower, i: int) -> Vector2:
	var a: Array = PUSH[i]
	var b: Array = POSTS[i]
	var p := Vector2(a[0], a[1]).lerp(Vector2(b[0], b[1]), smoothstep(0.0, 0.35, e.up))
	if i == LOADER and e.doing == Do.LOAD and e.state == St.MANNED:
		# To the pile and back to the sling, the stone in his hands.
		var k := e.t / LAY
		p = p.lerp(Vector2(PILE[0], PILE[1]), sin(clampf(k / 0.62, 0.0, 1.0) * PI))
	return e.pos + (e.dir * p.y + e.dir.orthogonal() * p.x) * SIZE


func _process(delta: float) -> void:
	if map == null:
		return
	for e in all:
		e.moving = false
		for m: Spearmen.Spearman in e.men.duplicate():
			if e.men.has(m) and not rams._fit(m):
				lose(e, m)
		match e.state:
			St.CALLED:
				_gather(e, delta)
			St.MANNED:
				_work(e, delta)
		_place(e, delta)
		_picture(e)
	for s: Shot in _air.duplicate():
		_fly(s, delta)
	for l: Array in _lying.duplicate():
		l[1] += delta
		if l[1] > LIES:
			(l[0] as Node3D).position.y -= STONE * SIZE * 1.6 * delta / SINKS
		if l[1] > LIES + SINKS:
			l[0].queue_free()
			_lying.erase(l)


func _free(e: Thrower) -> void:
	var men := e.men
	e.men = []
	e.slots = []
	e.late = []
	for m: Spearmen.Spearman in men:
		rams.release(m)


## Each to his place at it.
func _gather(e: Thrower, delta: float) -> void:
	var there := true
	var sp := map.spearmen()
	e.t += delta
	for i in e.men.size():
		var m: Spearmen.Spearman = e.men[i]
		var at := place(e, e.slots[i])
		m.moving = false
		if m.pos.distance_to(at) <= AT_PLACE:
			sp._face(m, e.dir)
			continue
		var done := sp.haul_walk(m, map.player_paths.walkable_position(at), delta)
		if (done and m.pos.distance_to(at) < 1.6) or (e.t > SQUEEZE and m.pos.distance_to(at) < NEAR_IT):
			sp.haul_put(m, m.pos.move_toward(at, 2.0 * delta))
		there = false
	if there:
		e.state = St.MANNED
		e.doing = Do.REST
	elif e.t > 60.0:
		leave(e) # (one can't get to it)


func _start(e: Thrower, what: int) -> void:
	e.doing = what
	e.t = 0.0
	if what == Do.SET_UP or what == Do.FOLD:
		map.spearmen().struck.emit("props", e.pos)


func _work(e: Thrower, delta: float) -> void:
	e.t += delta
	match e.doing:
		Do.REST:
			_next(e)
		Do.ROLL:
			_roll(e, delta)
		Do.SET_UP:
			e.up = move_toward(e.up, 1.0, delta * e.share() / SET)
			if e.up >= 1.0:
				_start(e, Do.REST)
		Do.FOLD:
			e.up = move_toward(e.up, 0.0, delta * e.share() / FOLD)
			if e.up <= 0.0:
				_start(e, Do.REST)
		Do.AIM:
			# (Heaved round on its props, a hand's breadth at a time.)
			var at := _mark(e)
			if not at.is_finite():
				_start(e, Do.REST)
			else:
				var way := at - e.pos
				var turn := TURN * 0.6 * e.share() * delta
				e.dir = e.dir.rotated(clampf(e.dir.angle_to(way), -turn, turn))
				e.moving = absf(e.dir.angle_to(way)) > 0.01
				if not e.moving:
					_start(e, Do.REST)
		Do.WIND, Do.LOAD when e.hands() < MEN:
			_start(e, Do.REST) # (one is gone: it stays as far as they got)
		Do.WIND:
			e.wound = move_toward(e.wound, 1.0, delta / WIND)
			var pull := int(e.wound * WIND * PULLS)
			if pull != e.pull: # (its pawl clacks)
				e.pull = pull
				map.spearmen().struck.emit("winch", e.pos)
			if e.wound >= 1.0:
				_start(e, Do.LOAD)
		Do.LOAD:
			if e.t >= LAY:
				e.laid = true
				map.spearmen().struck.emit("load", e.pos)
				_start(e, Do.REST)
		Do.THROW:
			var k := e.t / SWING
			# (The weight falls: slow at first, then all at once.)
			e.angle = lerpf(WOUND, UP, minf(k * k, 1.0))
			if e.laid and e.angle >= LETS_GO:
				_let_fly(e)
			if k >= 1.0:
				e.wound = 0.0
				var s := e.t - SWING
				e.angle = UP + sin(s * 7.0) * 0.16 * exp(-3.0 * s)
				if s >= SETTLE:
					_start(e, Do.REST)
	_hold(e, delta)


## What it does next: rolled where it is sent, or nearer to its mark (folded up
## first); near enough, set up, turned to it, wound, loaded and thrown.
func _next(e: Thrower) -> void:
	var at := _mark(e)
	if e.aims() and not at.is_finite():
		_aim(e, null, null, Vector2.INF) # (nothing left of it)
		return
	if at.is_finite():
		var d := e.pos.distance_to(at)
		if d >= NEAR and d <= RANGE:
			if e.up < 1.0:
				# (Rolled a little nearer than it must be, if it is on its way.)
				_start(e, Do.SET_UP)
			elif absf(e.dir.angle_to(at - e.pos)) > 0.02:
				_start(e, Do.AIM)
			elif e.hands() < MEN:
				pass # (it takes all of them: they wait for one to come)
			elif e.wound < 1.0:
				_start(e, Do.WIND)
			elif not e.laid:
				_start(e, Do.LOAD)
			else:
				_start(e, Do.THROW)
				map.spearmen().struck.emit("throw", e.pos)
			return
		e.tries += 1
		if e.tries > 3:
			_aim(e, null, null, Vector2.INF) # (no way to where it could throw from)
			return
	elif not e.goal.is_finite():
		return
	if e.up > 0.0:
		_start(e, Do.FOLD)
		if at.is_finite():
			e.tries -= 1
		return
	_set_out(e, at)


## On its way: to its goal, or to where it can throw at `at` from.
func _set_out(e: Thrower, at: Vector2) -> void:
	var paths := map.player_paths
	var way := _way_to_throw(e, at) if at.is_finite() else paths.path(e.pos, paths.walkable_position(e.goal))
	e.goal = Vector2.INF
	e.path = rams._square_on(e.pos, way)
	e.path_i = 1 if e.path.size() > 1 and e.path[0].distance_to(e.pos) < 0.5 else 0
	if e.path_i < e.path.size():
		_start(e, Do.ROLL)


## The shortest way to a place round `at` it can throw at it from, the
## straight one first (empty: there is none).
func _way_to_throw(e: Thrower, at: Vector2) -> PackedVector2Array:
	var paths := map.player_paths
	var off := (e.pos - at).normalized() if e.pos.distance_to(at) > 0.1 else -e.dir
	var far := RANGE - EASE if e.pos.distance_to(at) > RANGE else NEAR + EASE
	var best := PackedVector2Array()
	var least := INF
	for turn: float in [0.0, 0.5, -0.5, 1.0, -1.0, 1.6, -1.6, 2.3, -2.3, PI]:
		var way := paths.path(e.pos, paths.walkable_position(at + off.rotated(turn) * far))
		if way.is_empty():
			continue
		var d := way[way.size() - 1].distance_to(at)
		if d < NEAR or d > RANGE:
			continue
		var cost := WalkPaths.distance_along(e.pos, way, 0, way[way.size() - 1]) + absf(turn)
		if cost < least:
			least = cost
			best = way
	return best


func _roll(e: Thrower, delta: float) -> void:
	var at := _mark(e)
	if e.goal.is_finite() or (e.aims() and not at.is_finite()):
		_start(e, Do.REST) # (sent elsewhere, or it is gone already)
		return
	if at.is_finite():
		var d := e.pos.distance_to(at)
		if d >= NEAR + EASE and d <= RANGE - EASE:
			_start(e, Do.REST)
			return
	while e.path_i < e.path.size() and e.pos.distance_to(e.path[e.path_i]) < 0.15:
		e.path_i += 1
	if e.path_i >= e.path.size():
		_start(e, Do.REST)
		return
	var way := e.path[e.path_i] - e.pos
	var off := e.dir.angle_to(way)
	var turn := TURN * e.share() * delta
	e.dir = e.dir.rotated(clampf(off, -turn, turn))
	e.moving = true
	if absf(off) > ROUND:
		return
	var step := minf(SPEED * e.share() * map.overlay.walk_factor(e.pos) * delta * (1.0 - absf(off) / ROUND * 0.6), way.length())
	e.pos += way.normalized() * step
	e.rolled += step
	if e.rolled - e.creaked > CREAK:
		e.creaked = e.rolled
		map.spearmen().struck.emit("roll", e.pos)


## The men at their places.
func _hold(e: Thrower, delta: float) -> void:
	var sp := map.spearmen()
	for i in e.men.size():
		var m: Spearmen.Spearman = e.men[i]
		var to := place(e, e.slots[i])
		if e.late.has(m):
			if rams.come_up(m, to, delta):
				e.late.erase(m)
			continue
		var there := m.pos.distance_to(to)
		sp.haul_put(m, m.pos.move_toward(to, 3.0 * delta if there < 1.0 else 6.0 * delta))
		m.moving = e.moving or there > 0.05
		sp._face(m, e.dir if e.up < 0.3 else e.pos - m.pos)
	if e.moving:
		e.tread = fposmod(e.tread + SPEED * e.share() * delta * TREAD, 4.0)


# ---------------------------------------------------------------------------
# The stone
# ---------------------------------------------------------------------------

func _let_fly(e: Thrower) -> void:
	e.laid = false
	var at := _mark(e)
	if not at.is_finite():
		at = e.pos + e.dir * RANGE * 0.7 # (it came down meanwhile: it goes all the same)
	var way := e.pos.distance_to(at)
	at += Vector2.from_angle(randf() * TAU) * sqrt(randf()) * way * OFF
	var s := Shot.new()
	s.start = e.pos
	s.from = (e.node.get_node("Arm/Sling/Stone") as Node3D).global_position
	s.to = Vector3(at.x, map.generator.walk_at(at), at.y)
	s.span = maxf(way / FLIGHT, FLIGHT_LEAST)
	s.high = way * ARC
	_send_up(s)
	map.spearmen().struck.emit("loose", e.pos)


## Stone `s` is in the air (a saved game: again).
func _send_up(s: Shot) -> void:
	s.node = _stone(true)
	add_child(s.node)
	s.shade = Sprite3D.new()
	s.shade.texture = _shadow()
	s.shade.axis = Vector3.AXIS_Y
	s.shade.pixel_size = 0.09
	s.shade.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	s.shade.modulate = Color(1, 1, 1, 0.0)
	add_child(s.shade)
	_air.append(s)
	s.node.position = s.from


func _fly(s: Shot, delta: float) -> void:
	s.t = minf(s.t + delta / s.span, 1.0)
	var p := s.from.lerp(s.to, s.t)
	p.y += s.high * 4.0 * s.t * (1.0 - s.t)
	s.node.position = p
	s.node.rotation += Vector3(4.0, 1.3, 0.6) * delta
	# (Its shadow lies where it will fall, darker the nearer it is.)
	s.shade.position = s.to + Vector3(0, 0.06, 0)
	s.shade.modulate.a = lerpf(0.12, 0.55, s.t)
	s.shade.scale = Vector3.ONE * lerpf(1.7, 1.0, s.t)
	if s.t < 1.0:
		return
	_air.erase(s)
	s.node.queue_free()
	s.shade.queue_free()
	_land(s)


## It comes down: all that is there is hit.
func _land(s: Shot) -> void:
	var at := Vector2(s.to.x, s.to.z)
	var sp := map.spearmen()
	var way := (at - s.start).normalized()
	var bare := true # (on nothing but the ground)
	if map.heat().night <= map.damage.DARK: # (by night a pale cloud would glow)
		map.town_of(null).construction.thud_puff(at)
	for k in 6: # (a ring of dust and earth)
		var out := Vector2.from_angle(k * TAU / 6.0)
		sp.fx.dust(s.to + Vector3(out.x, 0.1, out.y) * 0.45)
		chips.burst(s.to + Vector3.UP * 0.1, out, 2, EARTH, 2.6, 0.25)
	for b: PlacedBuilding in map.village().buildings.duplicate():
		if not rams.can_ram(b):
			continue
		if Geometry2D.is_point_in_polygon(at, b.footprint) or map.damage.wall_point(b, at).distance_to(at) < 0.45:
			var of: String = map.damage.material_of(b.def_id)
			chips.burst(s.to + Vector3.UP * 0.9, -way, 8, RamChips.REED if of == "reed" else RamChips.WOOD, 2.2, 0.8)
			map.damage.strike(b, BLOW, s.start, true)
			bare = false
	if _break_wall(at, way, s.start):
		bare = false
	for n: Nests.Nest in map.nests()._nests.duplicate():
		if n.alive and n.pos.distance_to(at) < NEST_WIDE:
			chips.burst(s.to + Vector3.UP * 0.5, -way, 8, RamChips.SLIME, 2.4)
			map.nests().poke(n, n.pos + (s.start - n.pos).normalized(), NEST_BLOW)
			bare = false
	if bare and map.generator.surface_at(at) <= map.generator.walk_at(at) + 0.05: # (dry ground: it stays, half in it)
		var left := _stone(true)
		left.position = s.to + Vector3.UP * STONE * SIZE * 0.25
		left.rotation = Vector3(randf() * TAU, randf() * TAU, 0.0)
		add_child(left)
		_lying.append([left, 0.0])
	else: # (it breaks on what it hit)
		chips.burst(s.to + Vector3.UP * 0.3, -way, 7, ROCK, 2.4, 0.4)
		chips.burst(s.to + Vector3.UP * 0.3, way, 4, ROCK, 2.0, 0.4)
	_hurt(at)
	sp.struck.emit("stone" if bare else "crash", at)
	landed.emit(at)


## Every piece of a wall round `at` takes a blow, each once. False: none there.
func _break_wall(at: Vector2, way: Vector2, from: Vector2) -> bool:
	var walls := map.village().palisades
	if walls.stake_near(at, WALL_WIDE) == null:
		return false
	walls.jar(at, way)
	var hit := {}
	for r: float in [0.0, 0.3, 0.6, WALL_WIDE]:
		for k in 12:
			var s := walls.stake_near(at + Vector2.from_angle(k * TAU / 12.0) * r, 0.25)
			if s == null or hit.has(s) or s.p.distance_to(at) > WALL_WIDE:
				continue
			hit[s] = true
			walls.butt(s.p, WALL_BLOW, from)
	walls.rammed = at
	walls.rammed_at = walls._clock
	chips.burst(Vector3(at.x, map.generator.walk_at(at) + 0.5, at.y), way, 6, RamChips.WOOD, 2.4, 0.6)
	return true


## Who stands there, friend or foe: right under it hard, at the edge a graze.
func _hurt(at: Vector2) -> void:
	var by := func(d: float) -> float: return lerpf(HIT, GRAZE, clampf(d / BURST, 0.0, 1.0))
	var beasts := map.beasts()
	var people: Dictionary = beasts.people()
	for who: Object in people:
		var d := (people[who] as Vector2).distance_to(at)
		if d < BURST:
			beasts.harm(who, by.call(d), at)
	for kind: Node in beasts._kinds:
		# (All there are, not only those attacking.)
		var list: Array = []
		for of: String in ["_all", "_grubs", "_worms"]:
			if of in kind:
				list = (kind.get(of) as Array).duplicate()
		for o: Object in list:
			if not bool(kind.call("alive", o)):
				continue
			var d := maxf(beasts.ground(o, at).distance_to(at) - beasts.girth(o), 0.0)
			if d < BURST:
				beasts.hurt(o, by.call(d), at)


# ---------------------------------------------------------------------------
# Picking, drawing
# ---------------------------------------------------------------------------

## The engine under screen point `p` (null: none).
func pick(p: Vector2, cam: Camera3D) -> Thrower:
	for e in all:
		if not e.node.visible:
			continue
		var at := e.node.global_position
		var a := cam.unproject_position(at + Vector3(0, BEAM_Y, 0) * SIZE + Rams._v(e.dir) * LONG * SIZE * 0.5)
		var b := cam.unproject_position(at + Vector3(0, BEAM_Y, 0) * SIZE - Rams._v(e.dir) * LONG * SIZE * 0.5)
		var foot := cam.unproject_position(at + Vector3(0, 0.2, 0))
		var top := cam.unproject_position(at + Vector3(0, PIVOT * SIZE, 0))
		var wide := cam.unproject_position(at + cam.global_basis.x * WIDE * SIZE).distance_to(cam.unproject_position(at))
		if minf(Geometry2D.get_closest_point_to_segment(p, a, b).distance_to(p),
				Geometry2D.get_closest_point_to_segment(p, foot, top).distance_to(p)) <= maxf(wide, 6.0):
			return e
	return null


## How it stands on uneven ground, drawn SIZE times as large as it is built.
static func stand_on(gen: LandGenerator, at: Vector2, dir: Vector2) -> Transform3D:
	var side := dir.orthogonal()
	var f := at + dir * LONG * SIZE * 0.4
	var b := at - dir * LONG * SIZE * 0.4
	var l := at + side * WIDE * SIZE
	var r := at - side * WIDE * SIZE
	var front := Vector3(f.x, gen.walk_at(f), f.y)
	var back := Vector3(b.x, gen.walk_at(b), b.y)
	var across := Vector3(l.x, gen.walk_at(l), l.y) - Vector3(r.x, gen.walk_at(r), r.y)
	var z := (front - back).normalized()
	var y := z.cross(across).normalized()
	if y.y < 0.0:
		y = -y
	var x := y.cross(z).normalized()
	return Transform3D(Basis(x, y, z).scaled_local(Vector3.ONE * SIZE), (front + back) * 0.5)


func _place(e: Thrower, delta: float) -> void:
	e.node.transform = stand_on(map.generator, e.pos, e.dir)
	e.mark.position = e.node.position + Vector3(0, PIVOT * SIZE * 0.7, 0)
	if e.doing == Do.ROLL and e.moving: # (it rocks along)
		e.node.rotate_object_local(Vector3.BACK, sin(e.rolled * 3.1) * 0.018)
	elif e.doing == Do.THROW and e.t > SWING * 0.6: # (it bucks as the weight drops)
		var s := e.t - SWING * 0.6
		e.node.rotate_object_local(Vector3.RIGHT, sin(s * 17.0) * 0.06 * exp(-3.5 * s))
	if e.doing != Do.THROW:
		var to := lerpf(UP, WOUND, pulled(e.wound))
		e.angle = to if e.wound > 0.0 else move_toward(e.angle, to, delta)
	var thrown := e.t if e.doing == Do.THROW else INF
	pose(e.node, e.angle, e.up, e.laid or (e.doing == Do.LOAD and e.t > LAY * 0.62), thrown)
	for w: Node3D in e.node.get_node("Wheels").get_children():
		w.rotation.x = e.rolled / (WHEEL * SIZE)


## How far down the arm is with `wound` (0..1) of the work done: a jerk with
## every pull at the winch, held by its pawl between them.
static func pulled(wound: float) -> float:
	var n := WIND * PULLS
	var k := wound * n
	return minf((floorf(k) + smoothstep(0.1, 0.65, k - floorf(k))) / n, 1.0)


## Its moving parts: the arm at `angle`, its props `up` (0..1), a stone in the
## sling; `t`: seconds since it was let go.
static func pose(n: Node3D, angle: float, up: float, stone: bool, t := INF) -> void:
	var arm := n.get_node("Arm") as Node3D
	arm.rotation.x = angle
	# (The box hangs straight down; dropped, it swings to and fro.)
	var sway := 0.0
	if t < 60.0 and t > SWING * 0.7:
		var s := t - SWING * 0.7
		sway = sin(s * 5.5) * 0.4 * exp(-1.7 * s)
	(arm.get_node("Weight") as Node3D).rotation.x = -angle + sway
	var sling := arm.get_node("Sling") as Node3D
	# Straight down from the arm's end; let go, it trails behind the swing.
	var lag := 0.0
	if t < SWING:
		lag = 1.1 * sin(clampf(t / SWING, 0.0, 1.0) * PI)
	elif t < 60.0: # (flung out empty, it flaps down)
		lag = -1.6 * exp(-3.0 * (t - SWING)) * cos((t - SWING) * 8.0)
	# (Wound down its end is near the ground: the sling lies out behind it.)
	var low := clampf((0.0 - angle) / -WOUND, 0.0, 1.0)
	sling.rotation.x = -angle + lag + low * 1.15
	(sling.get_node("Stone") as Node3D).visible = stone
	# The winch, and the rope from it that holds the arm down.
	var winch := n.get_node("Winch") as Node3D
	winch.rotation.x = -(UP - angle) / (UP - WOUND) * TAU * TURNS if t > 60.0 else 0.0
	var rope := n.get_node("Rope") as Node3D
	rope.visible = winch.visible and t > 60.0 and angle < UP - 0.01
	if rope.visible:
		var from := Vector3(0.0, WINCH[0], WINCH[1])
		var end := Vector3(0.0, PIVOT + ARM * 0.9 * sin(angle), -ARM * 0.9 * cos(angle))
		var d := end - from
		rope.transform = Transform3D(Basis(Quaternion(Vector3.UP, d.normalized())) * Basis.from_scale(Vector3(1.0, d.length(), 1.0)), from)
	for s: float in [-1.0, 1.0]:
		var prop := n.get_node("PropR" if s > 0.0 else "PropL") as Node3D
		var folded := Vector3(0.0, -0.66, -0.75).normalized()
		var out := Vector3(0.574 * s, -0.819, 0.0).normalized()
		var d := folded.slerp(out, smoothstep(0.0, 1.0, up))
		prop.basis = Basis(Quaternion(Vector3.DOWN, d))
	var heap := n.get_node("Heap")
	for k in heap.get_child_count(): # (set down one by one)
		(heap.get_child(k) as Node3D).visible = up * (heap.get_child_count() + 1) >= k + 1


## Their hands on it: pushing, or at the winch (RamPoses, over their own
## pictures of this frame).
func _picture(e: Thrower) -> void:
	var cam := get_viewport().get_camera_3d()
	e.torch.visible = false
	e.carried.visible = false
	if cam == null or e.state != St.MANNED:
		return
	var right := Vector2(cam.global_basis.x.x, cam.global_basis.x.z)
	for i in e.men.size():
		var m: Spearmen.Spearman = e.men[i]
		if e.late.has(m):
			continue # (on his way to it)
		var frame := -1
		var at := e.slots[i]
		_torch(e, m, cam)
		if e.doing == Do.ROLL or e.doing == Do.AIM:
			frame = (int(e.tread) + i) % 4 if e.moving else 0
		elif e.doing in [Do.SET_UP, Do.FOLD]:
			# (Bent to the props, heaving.)
			frame = Spearmen.FRAMES + (RamPoses.Act.STOOP if fmod(e.t + i * 0.3, 1.1) < 0.6 else RamPoses.Act.RISE)
		elif e.doing == Do.WIND and at < 2:
			# (The two at the winch, by turns: hanging back, bending forward.)
			frame = Spearmen.FRAMES + (RamPoses.Act.BACK if fmod(e.wound * WIND * PULLS + i * 0.5, 1.0) < 0.5 else RamPoses.Act.THRUST)
		elif e.doing == Do.LOAD and at == LOADER:
			var k := e.t / LAY
			frame = Spearmen.FRAMES + RamPoses.Act.STOOP if (k > 0.25 and k < 0.4) or k > 0.62 else int(e.t * 7.0) % 4
			if k > 0.31 and k < 0.62: # (held before him)
				e.carried.visible = true
				var ahead := (e.pos - e.dir * 2.4 * SIZE - m.pos).normalized() * 0.2
				e.carried.position = Vector3(m.pos.x + ahead.x, map.generator.walk_at(m.pos) + lerpf(0.35, 0.8, smoothstep(0.31, 0.42, k)), m.pos.y + ahead.y) + cam.global_basis.z * 0.25
		if frame < 0:
			continue
		var way := e.dir if e.doing == Do.ROLL else e.pos - m.pos
		m.sprite.flip_h = way.dot(right) < 0.0
		m.sprite.texture = rams._sheet_of(m)
		m.sprite.frame = RamPoses.DOWN * Spearmen.FRAMES + frame


## Their hands are full: one torch for all four, on the engine.
func _torch(e: Thrower, m: Object, cam: Camera3D) -> void:
	var flame: CPUParticles3D = m.flame
	if flame == null or not flame.visible:
		return
	if e.torch.visible:
		flame.visible = false
		flame.emitting = false
		m.light.visible = false
		return
	e.torch.visible = true
	flame.position = e.torch.global_position + Vector3.UP * Rams.TORCH_H * 0.5 + cam.global_basis.z * 0.08
	# (Its glow lower than the flame, before the engine: it is to reach the men.)
	m.light.position = e.node.position + Vector3(0.0, 1.7, 0.0) + cam.global_basis.z * 1.5
	m.light.light_energy *= 1.8 # (one for four)


## Its card, while it is selected (Spearmen.describe).
func card(e: Thrower) -> Dictionary:
	return {"name": "Trebuchet", "job": "%d of %d men" % [e.men.size(), MEN], "text": line(e)}


## What it is doing.
func line(e: Thrower) -> String:
	if e.state == St.CALLED:
		return "Its crew is on the way."
	match e.doing:
		Do.ROLL:
			return "Pushing the trebuchet."
		Do.SET_UP:
			return "Setting the trebuchet up."
		Do.FOLD:
			return "Folding the trebuchet up."
		Do.WIND:
			return "Winding up the weight."
		Do.LOAD:
			return "Laying a stone in the sling."
		Do.AIM, Do.THROW:
			return "Throwing stones!"
	if e.men.size() < MEN:
		return "Slower with %d men, and it takes %d to throw. Select soldiers and right-click it to send them." % [e.men.size(), MEN]
	if e.hands() < MEN:
		return "Waiting for the rest of its crew."
	return "Right-click a building, a wall or a nest to throw at it, the trebuchet to leave it."


# ---------------------------------------------------------------------------
# Its build
# ---------------------------------------------------------------------------

## The parts it is put together from while it is made, in this order (the
## names of its child nodes; CraftSteps): the frame's beams, the wheels, the
## posts, the arm, the weight's box.
const PARTS := [["Beam0", "Beam1", "Beam2", "Beam3"], ["Wheels/W0", "Wheels/W1", "Wheels/W2", "Wheels/W3"],
	["Posts0", "Posts1"], ["Arm/Pole"], ["Arm/Weight"]]
## The share of the work each of them is done by.
const DONE := [0.32, 0.52, 0.7, 0.86, 1.0]
## The box is nailed up on the ground before the frame, and hung from here on.
const HUNG := 0.95
const BOX_AT := Vector3(0.0, 0.0, LONG * 0.5 + 0.95)


## Which group of PARTS and which of it is worked at, at `share` of the work.
static func part_at(share: float) -> Vector2i:
	var from := 0.0
	for g in DONE.size():
		if share < float(DONE[g]) or g == DONE.size() - 1:
			var n: int = PARTS[g].size()
			return Vector2i(g, clampi(int((share - from) / (float(DONE[g]) - from) * n), 0, n - 1))
		from = DONE[g]
	return Vector2i.ZERO


## Where that part is worked at (its own space): within reach from the ground.
static func work_point(part: Vector2i, share := 0.0) -> Vector3:
	if share >= HUNG: # (pegged fast where it hangs, from the front)
		return Vector3(0.2, BEAM_Y, LONG * 0.46)
	match part.x:
		0:
			return [Vector3(WIDE, BEAM_Y, 0.5), Vector3(-WIDE, BEAM_Y, 0.5), Vector3(0.2, BEAM_Y, LONG * 0.46), Vector3(0.2, BEAM_Y, -LONG * 0.46)][part.y]
		1:
			var s := 1.0 if part.y % 2 == 0 else -1.0
			return Vector3((WIDE + 0.1) * s, WHEEL, LONG * AXLES * (1.0 if part.y < 2 else -1.0))
		2:
			return Vector3(WIDE * (1.0 if part.y == 0 else -1.0), BEAM_Y + 0.15, 0.3)
		3:
			return Vector3(0.0, 0.85, -1.6) # (its long end, wound down)
	return BOX_AT + Vector3(0.0, 0.5, 0.0)


## One being made, `share` of the work done.
static func show_making(n: Node3D, share: float) -> void:
	var now := part_at(share)
	for g in PARTS.size():
		for k: int in PARTS[g].size():
			(n.get_node(PARTS[g][k]) as Node3D).visible = g < now.x or (g == now.x and k <= now.y)
	(n.get_node("Arm/Weight") as Node3D).visible = share >= HUNG
	var box := n.get_node_or_null("Box") as Node3D
	if box == null:
		box = (n.get_node("Arm/Weight") as Node3D).duplicate() as Node3D
		box.name = "Box"
		n.add_child(box)
	box.transform = Transform3D(Basis.IDENTITY, BOX_AT + Vector3(0, HANGER + BOX, 0))
	box.visible = now.x == 4 and share < HUNG
	(n.get_node("Arm/Sling") as Node3D).visible = share >= HUNG
	for p: String in ["PropL", "PropR", "Winch", "Flag"]:
		(n.get_node(p) as Node3D).visible = share >= 0.7
	# (The arm lies down behind while it is shaped, then its weight is hung.)
	pose(n, lerpf(WOUND, UP, smoothstep(HUNG, HUNG + 0.02, share)), 0.0, false)


## The whole engine, folded up, the arm at rest. `in_parts`: its frame in the
## pieces it is made from (PARTS), else drawn as one.
static func build(in_parts := false) -> Node3D:
	var n := Node3D.new()
	var beams := [[Vector3(WIDE, BEAM_Y, -LONG * 0.5), Vector3(WIDE, BEAM_Y, LONG * 0.5)],
		[Vector3(-WIDE, BEAM_Y, -LONG * 0.5), Vector3(-WIDE, BEAM_Y, LONG * 0.5)],
		[Vector3(-WIDE - 0.16, BEAM_Y + 0.03, LONG * 0.45), Vector3(WIDE + 0.16, BEAM_Y + 0.03, LONG * 0.45)],
		[Vector3(-WIDE - 0.16, BEAM_Y + 0.03, -LONG * 0.45), Vector3(WIDE + 0.16, BEAM_Y + 0.03, -LONG * 0.45)]]
	if in_parts:
		for k in 4:
			_part(n, "Beam%d" % k, "beam%d" % k, func(b: BuildingGen._B) -> void: _frame_beam(b, beams, k))
		for k in 2:
			_part(n, "Posts%d" % k, "posts%d" % k, func(b: BuildingGen._B) -> void: _posts(b, 1.0 if k == 0 else -1.0))
	else:
		_part(n, "Frame", "frame", func(b: BuildingGen._B) -> void:
			for k in 4:
				_frame_beam(b, beams, k)
			_posts(b, 1.0)
			_posts(b, -1.0))
	var wheels := Node3D.new()
	wheels.name = "Wheels"
	n.add_child(wheels)
	for k in 4:
		var w := _part(wheels, "W%d" % k, "wheel", _wheel)
		w.position = Vector3((WIDE + 0.19) * (1.0 if k % 2 == 0 else -1.0), WHEEL, LONG * AXLES * (1.0 if k < 2 else -1.0))
	var winch := _part(n, "Winch", "winch", _winch)
	winch.position = Vector3(0.0, WINCH[0], WINCH[1])
	# The arm: long behind (-z), short before, the weight's box under its end.
	var arm := Node3D.new()
	arm.name = "Arm"
	arm.position.y = PIVOT
	n.add_child(arm)
	_part(arm, "Pole", "pole", _pole)
	_part(arm, "Weight", "weight", _weight).position.z = SHORT
	var sling := _part(arm, "Sling", "sling", _sling)
	sling.position.z = -ARM + 0.05
	var stone := _stone()
	stone.name = "Stone"
	stone.position.y = -SLING + STONE * 0.5
	sling.add_child(stone)
	_part(n, "Rope", "rope", func(b: BuildingGen._B) -> void: _rope(b, Vector3.ZERO, Vector3.UP, 0.05))
	for s: float in [-1.0, 1.0]:
		_part(n, "PropR" if s > 0.0 else "PropL", "prop", _prop).position = Vector3((WIDE + 0.12) * s, HINGE, 0)
	_part(n, "Flag", "flag", _flag).position = Vector3(WIDE * 0.86, PIVOT + 0.16, 0.0)
	var heap := Node3D.new()
	heap.name = "Heap"
	heap.position = Vector3(PILE[0], 0.0, PILE[1])
	n.add_child(heap)
	for p: Array in HEAP:
		var st := _stone()
		st.position = Vector3(p[0], p[1] + STONE * 0.7, p[2])
		st.rotation = Vector3(p[0] * 9.0, p[2] * 7.0, 0.0)
		heap.add_child(st)
	# (By night one torch, stuck on top, seen from all sides: their hands are full.)
	var torch := MeshInstance3D.new()
	torch.name = "Torch"
	var stick := BoxMesh.new()
	stick.size = Vector3(0.07, Rams.TORCH_H, 0.07)
	torch.mesh = stick
	torch.material_override = Rams._plain(Spearmen.STICK)
	torch.position = Vector3(-WIDE * 0.86, PIVOT + 0.36, 0.0)
	torch.visible = false
	n.add_child(torch)
	pose(n, UP, 0.0, false)
	return n


## The buildings' wood, fresh and pale (as the ox cart's), with their dark
## outline; `bare`: without it (ropes).
static func material(bare := false) -> ShaderMaterial:
	if _wood == null:
		_bare = BuildingGen.plain_material().duplicate() as ShaderMaterial
		_bare.next_pass = null
		_bare.set_shader_parameter("timber", Color(0.62, 0.45, 0.285))
		_bare.set_shader_parameter("planks", Color(0.6, 0.45, 0.3))
		_bare.set_shader_parameter("log_end", Color(0.76, 0.6, 0.41))
		_bare.set_shader_parameter("cloth", Color(0.8, 0.71, 0.53))
		_bare.set_shader_parameter("rock", Color(0.43, 0.42, 0.39))
		_bare.set_shader_parameter("metal", Color(0.36, 0.36, 0.4))
		_bare.set_shader_parameter("foot_shade", 1.0)
		_bare.set_shader_parameter("wrap", 0.9)
		_wood = _bare.duplicate() as ShaderMaterial
		_wood.next_pass = BuildingGen.plain_material().next_pass
	return _bare if bare else _wood


static func _part(to: Node3D, called: String, key: String, draw: Callable) -> MeshInstance3D:
	if not _meshes.has(key):
		var b := BuildingGen._B.new()
		b.rng.seed = hash(key)
		draw.call(b)
		_meshes[key] = b.commit(material(key in ["rope", "sling"]))
	var mi := MeshInstance3D.new()
	mi.name = called
	mi.mesh = _meshes[key]
	to.add_child(mi)
	return mi


## A squared beam `thick` through from `a` to `e`, its ends sawn pale.
static func _beam(b: BuildingGen._B, a: Vector3, e: Vector3, thick: float, mat := BuildingGen.Mat.TIMBER, shade := 1.0) -> void:
	b.tint = Color(shade, shade, shade)
	b.beam(a, e, thick * 0.7071, 4, mat, BuildingGen.Mat.SAWN if mat == BuildingGen.Mat.TIMBER else -1)
	b.tint = Color.WHITE


static func _rope(b: BuildingGen._B, a: Vector3, e: Vector3, thick: float) -> void:
	b.beam(a, e, thick * 0.6, 4, BuildingGen.Mat.CLOTH)


## Beam `k` of the frame; the cross ones darker, lashed on.
static func _frame_beam(b: BuildingGen._B, beams: Array, k: int) -> void:
	_beam(b, beams[k][0], beams[k][1], 0.2 if k < 2 else 0.17, BuildingGen.Mat.TIMBER, 0.58 if k < 2 else 0.45)
	if k >= 2:
		for x: float in [-WIDE, WIDE]:
			var z: float = beams[k][0].z
			_rope(b, Vector3(x - 0.13, BEAM_Y + 0.13, z), Vector3(x + 0.13, BEAM_Y + 0.13, z), 0.12)


## Two posts on side `s` leaning together to where the arm turns, a bar across.
static func _posts(b: BuildingGen._B, s: float) -> void:
	var x := WIDE * s
	for z: float in [-0.8, 0.8]:
		_beam(b, Vector3(x, BEAM_Y, z), Vector3(x * 0.88, PIVOT + 0.12, z * 0.05), 0.17, BuildingGen.Mat.TIMBER, 0.7)
	_beam(b, Vector3(x * 0.96, 1.25, -0.52), Vector3(x * 0.96, 1.25, 0.52), 0.12, BuildingGen.Mat.TIMBER, 0.45)
	_beam(b, Vector3(x * 1.1, PIVOT, 0.0), Vector3(x * 0.3, PIVOT, 0.0), 0.15, BuildingGen.Mat.METAL)


## A disc of boards, a ledge across it (seen turning) and the hub.
static func _wheel(b: BuildingGen._B) -> void:
	var x := Vector3(0.055, 0, 0)
	b.tint = Color(0.62, 0.62, 0.62)
	b.beam(-x, x, WHEEL, 12, BuildingGen.Mat.TIMBER, BuildingGen.Mat.PLANKS)
	b.tint = Color.WHITE
	for s: float in [-1.0, 1.0]:
		_beam(b, Vector3(0.07 * s, -WHEEL * 0.82, 0), Vector3(0.07 * s, WHEEL * 0.82, 0), 0.1, BuildingGen.Mat.TIMBER, 0.55)
	b.beam(-x * 2.4, x * 2.4, 0.11, 6, BuildingGen.Mat.METAL)


## The winch across the back, rope on it, a cross of spokes at either end.
static func _winch(b: BuildingGen._B) -> void:
	var out := WIDE + 0.24
	_beam(b, Vector3(-out, 0, 0), Vector3(out, 0, 0), 0.15)
	_rope(b, Vector3(-0.22, 0, 0), Vector3(0.22, 0, 0), 0.24)
	for s: float in [-1.0, 1.0]:
		for d: Vector3 in [Vector3(0, 0.4, 0), Vector3(0, 0, 0.4)]:
			_beam(b, Vector3(out * s, 0, 0) - d, Vector3(out * s, 0, 0) + d, 0.09, BuildingGen.Mat.TIMBER, 0.7)


static func _pole(b: BuildingGen._B) -> void:
	_beam(b, Vector3(0, 0, SHORT + 0.12), Vector3(0, 0, -ARM * 0.5), 0.22)
	_beam(b, Vector3(0, 0, -ARM * 0.48), Vector3(0, 0, -ARM), 0.15)
	for z: float in [0.3, -0.22, -ARM * 0.47]: # (bound with rope)
		_rope(b, Vector3(0, 0, z), Vector3(0, 0, z - 0.15), 0.3)


## The box full of stones on its hanger, hooped with iron.
static func _weight(b: BuildingGen._B) -> void:
	for x: float in [-0.24, 0.24]:
		_beam(b, Vector3(x, 0.05, 0), Vector3(x, -HANGER - 0.05, 0), 0.08, BuildingGen.Mat.METAL)
	_beam(b, Vector3(-0.32, 0, 0), Vector3(0.32, 0, 0), 0.1, BuildingGen.Mat.METAL)
	b.tint = Color(0.56, 0.5, 0.46) # (the darkest of it, its stones the palest)
	b.beam(Vector3(0, -HANGER - BOX, 0), Vector3(0, -HANGER, 0), BOX_WIDE * 0.7071, 4, BuildingGen.Mat.PLANKS, BuildingGen.Mat.DARK)
	b.tint = Color.WHITE
	for y: float in [0.1, BOX - 0.2]:
		b.beam(Vector3(0, -HANGER - BOX + y, 0), Vector3(0, -HANGER - BOX + y + 0.1, 0), (BOX_WIDE + 0.05) * 0.7071, 4, BuildingGen.Mat.METAL)
	for p: Vector2 in [Vector2(-0.18, 0.16), Vector2(0.2, 0.12), Vector2(0.0, -0.18), Vector2(-0.24, -0.16), Vector2(0.24, -0.2)]:
		_rock(b, Vector3(p.x, -HANGER + 0.03, p.y), 0.17)


static func _sling(b: BuildingGen._B) -> void:
	for x: float in [-0.12, 0.12]:
		_rope(b, Vector3.ZERO, Vector3(x, -SLING, 0), 0.06)
	_beam(b, Vector3(-0.17, -SLING, 0), Vector3(0.17, -SLING, 0), 0.1, BuildingGen.Mat.HIDE, 0.6)


## A prop it is set up on: from its hinge down, a foot at its end.
static func _prop(b: BuildingGen._B) -> void:
	_beam(b, Vector3.ZERO, Vector3(0, -PROP, 0), 0.12, BuildingGen.Mat.TIMBER, 0.6)
	_beam(b, Vector3(0, -PROP + 0.09, 0), Vector3(0, -PROP - 0.04, 0), 0.26, BuildingGen.Mat.TIMBER, 0.45)


## The lord's red, a pennon on its post.
static func _flag(b: BuildingGen._B) -> void:
	_beam(b, Vector3.ZERO, Vector3(0, 0.62, 0), 0.07, BuildingGen.Mat.TIMBER, 0.6)
	for s: float in [-1.0, 1.0]:
		b.tri(Vector3(0, 0.62, 0), Vector3(0, 0.3, 0), Vector3(0, 0.44, -0.62), Vector2(0, 0.4), Vector2(0, 0.1), Vector2(0.6, 0.2),
			Vector3(s, 0, 0), Vector2(0.6, 0.4), BuildingGen.Mat.HIDE)


## A rough round stone.
static func _rock(b: BuildingGen._B, at: Vector3, r: float) -> void:
	b.beam(at - Vector3(0, r * 0.75, 0), at + Vector3(0, r * 0.3, 0), r, 6, BuildingGen.Mat.ROCK)
	b.beam(at + Vector3(0, r * 0.25, 0), at + Vector3(0, r * 0.8, 0), r * 0.68, 6, BuildingGen.Mat.ROCK)


## (`loose`: not a part of the engine, which is scaled as a whole.)
static func _stone(loose := false) -> MeshInstance3D:
	if not _meshes.has("stone"):
		var b := BuildingGen._B.new()
		_rock(b, Vector3.ZERO, STONE)
		_meshes["stone"] = b.commit(material())
	var mi := MeshInstance3D.new()
	mi.mesh = _meshes["stone"]
	mi.scale = Vector3.ONE * (SIZE if loose else 1.0)
	return mi


## A round shadow, a few hard pixels wide.
static func _shadow() -> Texture2D:
	if _shadow_tex == null:
		var img := Image.create_empty(11, 7, false, Image.FORMAT_RGBA8)
		for y in 7:
			for x in 11:
				if Vector2((x - 5) / 5.4, (y - 3) / 3.4).length() <= 1.0:
					img.set_pixel(x, y, Color(0.05, 0.05, 0.08, 1.0))
		_shadow_tex = ImageTexture.create_from_image(img)
	return _shadow_tex
