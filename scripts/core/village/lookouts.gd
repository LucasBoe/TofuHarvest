extends Node
## Who keeps watch up on the lookouts (Buildings "lookout"): anyone can climb
## one, and it sees farther while somebody is up there (FogOfWar.SIGHT_MANNED;
## the user, 2026-12-29: "increased range when manned, anyone can climb it").
## Room for one: whoever is sent last goes up, the one before comes down.
## Soldiers go up by themselves (Spearmen, HugeRock.ladder); this sends the
## villagers and the lord. A villager keeps the watch by day until called down
## and sleeps at home; struck, they go home to heal first, then up again. The lord
## leaves his horse at the foot (PlayerRider.climb) and comes down with his next
## order. What stands there to climb: StoneTowers. On every map (Chapter1).

const ROCK := preload("res://scripts/core/land/huge_rock.gd")
## Up and down the ladder (m/s).
const CLIMB := 1.5
const CLIMB_DOWN := 2.2
## Frames of the walk per metre climbed.
const STEPS := 4.0
## So near its foot the lord gets off his horse (m).
const AT_FOOT := 1.3
## So long one up there looks the same way (s).
const LOOK := Vector2(3.0, 8.0)
## One who can't come now is asked again after this (s).
const AGAIN := 3.0

enum Step { WALK, CLIMB, REST }


## Somebody (a Villagers.Worker or the PlayerRider) sent up `rock`.
class Watch:
	var who: Object
	var rock: ROCK
	var step := Step.WALK
	## How far up the ladder (m), and whether on the way down - for good
	## (`off`), or to come again (REST).
	var at := 0.0
	var down := false
	var off := false
	var wait := 0.0
	var order := 0 # (the lord's: PlayerRider.walk_orders when he set out)


var map: Land
var player: PlayerRider
var towers: Node
var _watches: Array[Watch] = []


func setup(p_map: Land, p_player: PlayerRider, p_towers: Node) -> void:
	map = p_map
	player = p_player
	towers = p_towers
	ROCK.aloft.clear()


## Sends `who` up `rock` to keep watch there. False: they can't.
func send(who: Object, rock: ROCK) -> bool:
	if rock == null or not rock.ladder or rock.ways.is_empty() or not _can(who):
		return false
	var mine := _of(who)
	if mine != null and mine.rock == rock and not mine.off:
		return true
	# Whoever has it now makes room: a soldier guards it from its foot.
	var sp := map.spearmen()
	for i in sp.count():
		if sp.man(i).charge == rock:
			var b: PlacedBuilding = towers.building_of(rock)
			if b != null:
				sp.assign(i, b, true)
	for x in _watches:
		if x.rock == rock or x.who == who:
			_call_off(x)
	_watches = _watches.filter(func(x: Watch) -> bool: return x.at > 0.0 or not x.off)
	var w := Watch.new()
	w.who = who
	w.rock = rock
	_watches.append(w)
	_set_out(w)
	return true


## `who` gives the watch up (comes down first).
func call_off(who: Object) -> void:
	for x in _watches:
		if x.who == who:
			_call_off(x)


## Everyone off lookout `b`: villager, lord or soldier.
func clear(b: PlacedBuilding) -> void:
	var rock: ROCK = towers.climb_of(b)
	if rock == null:
		return
	for x in _watches:
		if x.rock == rock:
			_call_off(x)
	var sp := map.spearmen()
	for i in sp.count():
		if sp.man(i).charge == rock:
			sp.assign(i, b, true)


## Whether `who` has a watch to keep.
func keeps(who: Object) -> bool:
	return _of(who) != null


## Who has the watch on `b` (a Worker, a Spearman, the PlayerRider; null:
## nobody).
func keeper(b: PlacedBuilding) -> Object:
	var rock: ROCK = towers.climb_of(b)
	if rock == null:
		return null
	for x in _watches:
		if x.rock == rock and not x.off:
			return x.who
	var s := _soldier(rock)
	return s


## Whether somebody stands up on `b` now.
func manned(b: PlacedBuilding) -> bool:
	var rock: ROCK = towers.climb_of(b)
	if rock == null:
		return false
	for x in _watches:
		if x.rock == rock and x.step == Step.CLIMB and x.at >= _length(rock):
			return true
	var s := _soldier(rock)
	return s != null and s.perch == rock and map.spearmen().on_top(s)


func _soldier(rock: ROCK) -> Spearmen.Spearman:
	var sp := map.spearmen()
	for i in sp.count():
		var s := sp.man(i)
		if s.charge == rock and s.slot < rock.ways.size():
			return s
	return null


func _of(who: Object) -> Watch:
	for x in _watches:
		if x.who == who and not x.off:
			return x
	return null


func _can(who: Object) -> bool:
	if who == player:
		return not player.carries_person() and player.foot_sheet() == null
	var w := who as Villagers.Worker
	return w != null and w.folk.has_worker(w) and not _busy(w)


## Somewhere they can't be called from: a boat, the ox, a story's errand, down
## or by one who is.
func _busy(w: Villagers.Worker) -> bool:
	return w.aboard or w.cart != null or (w.trip != null and w.trip_step != Villagers.TRIP_WALK) \
		or w.state in [Villagers.St.DOWN, Villagers.St.CARRIED, Villagers.St.FETCH, Villagers.St.BRING] \
		or (w.state in [Villagers.St.TO_STORY, Villagers.St.STORY] and not keeps(w))


func _set_out(x: Watch) -> void:
	var foot := _foot(x.rock)
	x.step = Step.WALK
	x.at = 0.0
	x.down = false
	if x.who == player:
		player.walk_to(foot)
		x.order = player.walk_orders
		return
	var w := x.who as Villagers.Worker
	if not _able(w) or not w.folk.story_send(w.folk.index_of_worker(w), foot, x.rock.pos, false, false):
		x.step = Step.REST
		x.wait = AGAIN
		return
	w.story_line = "Off to the lookout to keep watch."


## By day, and whole.
func _able(w: Villagers.Worker) -> bool:
	return w.folk._working_hours(w) and w.health >= Villagers.MAX_HEALTH and not w.fleeing and not w.resting \
		and not _busy(w)


func _call_off(x: Watch) -> void:
	x.off = true
	x.down = true
	if x.at > 0.0:
		return
	if x.who is Villagers.Worker and x.step == Step.WALK:
		var w := x.who as Villagers.Worker
		if w.folk.has_worker(w):
			w.folk.story_release(w.folk.index_of_worker(w))


func _process(delta: float) -> void:
	if map == null:
		return
	ROCK.aloft.clear()
	for x: Watch in _watches.duplicate():
		if x.off and x.at <= 0.0 or not is_instance_valid(x.who):
			_watches.erase(x)
			continue
		if x.rock.ways.is_empty(): # (broken, taken down or gone)
			_call_off(x)
		if x.who == player:
			_lord(x)
		else:
			_villager(x, delta)
	var sp := map.spearmen()
	for r: ROCK in towers.ladders():
		r.taken = _watches.any(func(x: Watch) -> bool: return x.rock == r and x.at > 0.0)
		# A soldier sent there since has it now.
		if _soldier(r) != null:
			for x in _watches:
				if x.rock == r and not x.off:
					_call_off(x)
	for i in sp.count():
		var s := sp.man(i)
		if s.perch != null and s.perch.ladder and s.perch.ways.is_empty():
			s.leaving = true


## The ladder is free of everyone but `x`.
func _free(x: Watch) -> bool:
	for o in _watches:
		if o != x and o.rock == x.rock and o.at > 0.0:
			return false
	var sp := map.spearmen()
	for i in sp.count():
		if sp.man(i).perch == x.rock:
			return false
	return true


func _lord(x: Watch) -> void:
	if x.at <= 0.0 and not player.aloft:
		if player.walk_orders != x.order or player.follow_target != null or player.riding or player.carries_person():
			x.off = true # (sent somewhere else)
		elif not player.is_moving() and not player.is_striking():
			if player.map_position().distance_to(_foot(x.rock)) > AT_FOOT:
				x.off = true # (no way there)
			elif _free(x):
				player.climb(x.rock.ways[0])
				x.step = Step.CLIMB
				x.at = 0.01
		return
	if not player.aloft: # (down again, or carried off elsewhere)
		x.at = 0.0
		x.off = true
		return
	if x.down:
		player.climb_down()
	elif player.coming_down():
		x.off = true
		x.down = true
	x.at = maxf(player.ladder_at(), 0.01)
	ROCK.aloft[player] = _foot(x.rock)


func _villager(x: Watch, delta: float) -> void:
	var w := x.who as Villagers.Worker
	if not w.folk.has_worker(w):
		_watches.erase(x)
		return
	var here := w.state in [Villagers.St.TO_STORY, Villagers.St.STORY]
	if x.step != Step.REST and not here: # (struck down, or taken by a story or a raid)
		x.at = 0.0
		x.step = Step.REST
		x.wait = AGAIN
	match x.step:
		Step.REST:
			x.wait -= delta
			if x.wait <= 0.0:
				x.wait = AGAIN
				if _able(w):
					_set_out(x)
		Step.WALK:
			if w.health < Villagers.MAX_HEALTH or not w.folk._working_hours(w):
				_home(x, w)
			elif w.state == Villagers.St.STORY and _free(x):
				x.step = Step.CLIMB
				x.at = 0.01
		Step.CLIMB:
			_climb(x, w, delta)


func _climb(x: Watch, w: Villagers.Worker, delta: float) -> void:
	if w.health < Villagers.MAX_HEALTH or not w.folk._working_hours(w):
		x.down = true
	var way := x.rock.ways[0] if not x.rock.ways.is_empty() else x.rock.last_way
	var full := ROCK.length(way)
	var was := x.at
	x.at = move_toward(x.at, 0.0 if x.down else full, (CLIMB_DOWN if x.down else CLIMB) * delta)
	if x.down and x.at <= 0.0:
		_home(x, w)
		return
	var at := ROCK.along(way, x.at)
	var cam := get_viewport().get_camera_3d()
	w.sprite.position = at + Vector3.UP * 0.03 + (cam.global_basis.z * Spearmen.TOP_CLEAR if cam else Vector3.ZERO)
	ROCK.aloft[w] = Vector2(way[0].x, way[0].z)
	var moving := was != x.at
	w.story_pose = 3 if moving else 0
	w.anim += absf(x.at - was) * STEPS
	w.story_line = "Climbing down from the lookout." if x.down else ("Climbing the lookout." if moving else "Keeping watch from the lookout.")
	if moving:
		w.face = x.rock.pos
		return
	x.wait -= delta
	if x.wait <= 0.0:
		x.wait = randf_range(LOOK.x, LOOK.y)
		w.face = w.pos + Vector2.from_angle(randf() * TAU) * 10.0


## Down on the ground: back to work, or home - to heal, or for the night.
func _home(x: Watch, w: Villagers.Worker) -> void:
	var foot := _foot(x.rock) if x.rock.ways.size() > 0 else Vector2(x.rock.last_way[0].x, x.rock.last_way[0].z)
	if x.step == Step.CLIMB:
		w.folk._place(w, w.folk._paths.walkable_position(foot))
	w.story_pose = 0
	x.at = 0.0
	x.down = false
	x.step = Step.REST
	x.wait = AGAIN
	w.folk.story_release(w.folk.index_of_worker(w))
	if w.health < Villagers.MAX_HEALTH:
		w.folk.flee_home(w)
	if x.off:
		_watches.erase(x)


func _foot(rock: ROCK) -> Vector2:
	var p: Vector3 = (rock.ways[0] if not rock.ways.is_empty() else rock.last_way)[0]
	return Vector2(p.x, p.z)


func _length(rock: ROCK) -> float:
	return ROCK.length(rock.ways[0]) if not rock.ways.is_empty() else INF
