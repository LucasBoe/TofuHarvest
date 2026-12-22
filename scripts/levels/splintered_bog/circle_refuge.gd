extends Node
## A night in the circle: from dusk on the lord may have the tower's people
## come down to the Last Watch, where no beast gets at them (Land.ward). Free,
## and never asked for: a right click on the great stone, or the button of the
## old tower (BuildingDetails.more). They put down what they carry, walk
## there together and sit and sleep round the small fire; the men who guard
## their own camp or the tower come along and stand round them. As it gets light
## (or called off) all go back to what they were at.
##
## Nobody is safe on the way: whoever goes late meets the beasts. Those hurt
## and resting, out on a boat or with the ox stay where they are.
##
## For a story: night_offer().

const WATCH := preload("res://scripts/levels/splintered_bog/last_watch.gd")
const SHELTER := preload("res://scripts/levels/splintered_bog/raid_shelter.gd")

signal called
signal called_off

## From when on (time of day) he can call them: before the beasts are out
## (Monsters.RISE_AT) - and when it is over.
const FROM := 0.65
const UNTIL := 0.28
## They set out together: whoever can't come by then (s) stays, nobody goes
## alone through the dark.
const GATHER := 45.0
## One lying fallen is carried home first by someone this near (m).
const FETCH_REACH := 30.0
## They hurry (share of their walk).
const PACE := 1.6
## So long (s) they get to put down what they carry.
const LOAD_TIME := 20.0
## Places round the fire: how far out the first ring and the next ones lie (m),
## how far apart along a ring, how far from the sign's edge at least.
const RING := 2.5
const RINGS := 1.6
const APART := 1.9
const EDGE := 2.5
## The men stand this far from the sign's middle.
const GUARDS_R := 10.5
## They sit down after so long there (s), and lie down to sleep; every so
## manieth stays up, looking into the fire.
const SIT := Vector2(1.0, 4.0)
const SLEEP := Vector2(28.0, 70.0)
const WAKEFUL := 3
## Buildings whose guards are the village's own (any other charge is an order).
const HOME_POSTS := ["training_camp", "clan_hall"]

const ASK := "[RMB] Call the people"
const SEND_HOME := "[RMB] Send them home"
## His call, and how long after it they set out.
const CALL_LINE := "Seek protection!"
const CALL_WAIT := 1.2
var _calling := false
const ON_THE_WAY := ["Off to the old stones, before it gets dark.", "To the old stones for the night. Quickly."]
const THERE := ["Sitting by the fire among the old stones.", "Staying by the old stones until it gets light."]
const ASLEEP := "Asleep by the fire among the old stones."

var map: Land
## Whether they are called (until it gets light).
var on := false
var _level: Level
var _watch: WATCH
var _prompts: WorldPrompts
## Who goes: villager -> [their place, how long they are there (s)].
var _folk := {}
## The men: spearman -> [the spot he holds there, what he guarded].
var _men := {}
var _spots := PackedVector2Array()
var _t := 0.0
var _since := 0.0
## When the night's pack comes, all out of doors run to shelter by themselves.
var shelter: SHELTER


func setup(p_level: Level) -> void:
	_level = p_level
	map = p_level.get("map")
	_controls().circle = self
	var details := _level.ui.get_node_or_null("BuildingDetails") as BuildingDetails
	if details:
		details.more = _tower_rows
		details.more_pressed = func(_what: String) -> void: toggle()
	_prompts = WorldPrompts.new()
	var story: Node = p_level.get("opening")
	_prompts.setup(p_level, story.hud.view_band if story else Callable())
	add_child(_prompts)
	map.generated.connect(func(_s: Dictionary) -> void: _forget())
	shelter = SHELTER.new()
	shelter.name = "RaidShelter"
	add_child(shelter)
	shelter.setup(p_level, self)


## For a story's goals: `offered` - he can call them now (or has); `called`;
## `done` - all who come are in the circle; `inside` of `coming`.
func night_offer() -> Dictionary:
	var there := _folk.keys().filter(_inside).size()
	return {"offered": offered(), "called": on, "done": on and not _folk.is_empty() and there == _folk.size(),
		"inside": there, "coming": _folk.size()}


## Whether there is a night to spend there: dusk or dark, and the village his.
func offered() -> bool:
	var story: Node = _level.get("opening")
	return _late() and _find() != null and map.ward.laid() and map.villagers().villager_count() > 0 \
		and not map.villagers().kept_in and (story == null or story.home)


func toggle() -> void:
	if on:
		call_off()
	else:
		call_in()


## All of the village to the circle: first he calls it out, then they come
## (the user, 2026-12-21: "the lord should say something: "seek protection"
## THEN the people start gathering").
func call_in() -> void:
	if on or _calling or not offered():
		return
	_calling = true
	var talk := _level.get_node_or_null("Talk") as LevelTalk
	if talk == null:
		talk = LevelTalk.add_to(_level)
	talk.bark(_level.player, CALL_LINE, LevelTalk.BARK_HOLD)
	await get_tree().create_timer(CALL_WAIT, false).timeout
	_calling = false
	if on or not offered():
		return
	on = true
	_since = 0.0
	_t = 0.0
	if _spots.is_empty():
		_spots = _places()
	_call_men()
	called.emit()


## Back home (or, by day, to work).
func call_off() -> void:
	if not on:
		return
	on = false
	var vg := map.villagers()
	for w: Villagers.Worker in _folk:
		if not vg.has_worker(w) or w.state not in [Villagers.St.TO_STORY, Villagers.St.STORY]:
			continue
		vg.story_release(vg.index_of_worker(w))
		if not vg._working_hours(w):
			vg._drop_task(w)
			vg._go(w, Villagers.St.TO_HOME, w.home)
	_folk.clear()
	var sp := map.spearmen()
	for s: Spearmen.Spearman in _men:
		var i := sp.index_of(s)
		if i >= 0 and s.charge == _men[s][0] and sp._charge_pos(_men[s][1]) != null: # (no other order since)
			sp.assign(i, _men[s][1])
	_men.clear()
	called_off.emit()


func _forget() -> void:
	on = false
	_folk.clear()
	_men.clear()
	_spots = PackedVector2Array()
	_watch = null


func _late() -> bool:
	var t := _level.day_night.time_of_day as float
	return t >= FROM or t < UNTIL


## The beasts are out.
func _dark() -> bool:
	var t := _level.day_night.time_of_day as float
	return t >= Monsters.RISE_AT + 0.02 or t < UNTIL


func _find() -> WATCH:
	if not is_instance_valid(_watch):
		_watch = map.get_node_or_null("LastWatch") as WATCH
	return _watch


func _controls() -> MapControls:
	return _level.get("world_input") as MapControls


func _inside(w: Villagers.Worker) -> bool:
	return map.ward.has(w.pos)


func _process(delta: float) -> void:
	if map == null or map.villagers() == null:
		return
	if on and not _late():
		call_off()
	_prompt()
	if not on:
		return
	_since += delta
	_t -= delta
	if _t <= 0.0:
		_t = 0.5
		_send()
	_settle(delta)


# ---------------------------------------------------------------------------
# The people
# ---------------------------------------------------------------------------

## Whoever can come and has not set out yet does (for a while: the one just
## back from a boat, or done carrying someone home).
func _send() -> void:
	var vg := map.villagers()
	for w: Villagers.Worker in _folk.keys():
		if not vg.has_worker(w) or w.state not in [Villagers.St.TO_STORY, Villagers.St.STORY]:
			_folk.erase(w) # (fell on the way, or gone)
	if _since > GATHER:
		return
	_fetch_fallen()
	for i in vg.villager_count():
		var w := vg.worker(i)
		if _folk.has(w) or not _can_come(w):
			continue
		if w.carry != "":
			if _since < LOAD_TIME:
				continue
			vg._drop_load(w)
		var at := _place_for(w)
		if not at.is_finite():
			continue # (no way there)
		if vg.story_send(i, at, _watch.fire_at, false, false):
			w.story_pace = PACE
			w.story_line = ON_THE_WAY[w.uid % ON_THE_WAY.size()]
			if shelter:
				shelter._hid.erase(w)
			_folk[w] = [at, 0.0]


## Those lying fallen near the village are not left behind: the nearest on
## their feet, not in the circle yet, carries them to their rest (as
## Villagers._rescues), then comes too.
func _fetch_fallen() -> void:
	var vg := map.villagers()
	for i in vg.villager_count():
		var d := vg.worker(i)
		if d.state != Villagers.St.DOWN or d == vg._lord_ward or vg._bearer(d) != null:
			continue
		var best: Villagers.Worker = null
		for k in vg.villager_count():
			var w := vg.worker(k)
			if (w.state == Villagers.St.TO_STORY or _can_come(w)) and w.carry == "" and not _inside(w) \
					and w.health >= Villagers.MAX_HEALTH * Villagers.RECOVER and w.pos.distance_to(d.pos) < FETCH_REACH \
					and (best == null or w.pos.distance_to(d.pos) < best.pos.distance_to(d.pos)):
				best = w
		if best == null:
			continue
		vg._drop_task(best)
		_folk.erase(best)
		best.ward = d
		best.idle = false
		best.crouch = false
		best.sprite.visible = true
		vg._go(best, Villagers.St.FETCH, vg._paths.walkable_position(vg._beside(d.pos, 0.45, best.pos)), true)


func _can_come(w: Villagers.Worker) -> bool:
	# Under shelter, they stay: only those out in the open come (the user,
	# 2026-12-21: "people should not leave the proection of the tower to seek
	# protection in the circle and die on the way there").
	if shelter and shelter._hid.has(w):
		return false # (in the tower, or hidden indoors from a raid)
	if w.state == Villagers.St.HOME and w.house != null:
		return false # (indoors at home)
	if w.resting or w.aboard or w.cart != null or (w.trip != null and w.trip_step != Villagers.TRIP_WALK):
		return false
	return w.state not in [Villagers.St.DOWN, Villagers.St.CARRIED, Villagers.St.FETCH, Villagers.St.BRING,
		Villagers.St.TO_STORY, Villagers.St.STORY]


## The free place nearest the fire they can walk to (INF: none).
func _place_for(w: Villagers.Worker) -> Vector2:
	for p in _spots:
		if _folk.values().any(func(v: Array) -> bool: return v[0] == p):
			continue
		var way := map.villagers()._paths.path(w.pos, p)
		return p if not way.is_empty() and way[way.size() - 1].distance_to(p) < 1.0 else Vector2.INF
	return Vector2.INF


## Those there: they stand a moment, sit down, sleep.
func _settle(delta: float) -> void:
	var t := _level.day_night.time_of_day as float
	var dawn := t < UNTIL and t > UNTIL - 0.03
	for w: Villagers.Worker in _folk:
		if w.state != Villagers.St.STORY:
			continue
		var v: Array = _folk[w]
		v[1] += delta
		var own := fposmod(float(w.uid) * 0.381, 1.0)
		var pose := 0
		if v[1] > lerpf(SIT.x, SIT.y, own):
			pose = 1
		if v[1] > lerpf(SLEEP.x, SLEEP.y, own) and w.uid % WAKEFUL != 0 and not dawn:
			pose = 2
		w.story_pose = pose
		w.story_line = ASLEEP if pose == 2 else THERE[w.uid % THERE.size()]


## Places round the fire, the nearest first: dry, free ground within the sign,
## not behind the great stone.
func _places() -> PackedVector2Array:
	var out := PackedVector2Array()
	var fire := _watch.fire_at
	var paths := map.villagers()._paths
	var r := RING
	var ring := 0
	while r < WATCH.SIGN * 1.6:
		var n := maxi(int(TAU * r / APART), 1)
		for k in n:
			var p := fire + Vector2.from_angle(TAU * (k + 0.5 * (ring % 2)) / n + ring * 0.37) * r
			if p.distance_to(WATCH.HEART) > WATCH.SIGN - EDGE or _hidden(p) \
					or paths.walkable_position(p).distance_to(p) > 0.25:
				continue
			if _watch.TRACES.any(func(th: Array) -> bool: return _watch.spot(Vector2(th[1], th[2])).distance_to(p) < 0.7):
				continue
			out.append(p)
		ring += 1
		r += RINGS
	return out


## Behind one of the standing stones, as one looks at it, or right at its foot.
func _hidden(p: Vector2) -> bool:
	var stones := [[0.0, 0.0, WATCH.GREAT.x, WATCH.GREAT.z]]
	for st: Array in WATCH.STONES:
		stones.append([st[0], st[1], st[2], st[3]])
	for st: Array in stones:
		var q := p - _watch.spot(Vector2(st[0], st[1]))
		var down := q.dot(WATCH.DOWN)
		if absf(q.dot(WATCH.RIGHT)) < float(st[2]) * 0.5 + 0.7 and down < 1.9 and down > -float(st[3]) * 1.3:
			return true
	return false


# ---------------------------------------------------------------------------
# The men
# ---------------------------------------------------------------------------

func _call_men() -> void:
	var sp := map.spearmen()
	var going: Array[Spearmen.Spearman] = []
	for i in sp.count():
		if _comes_along(sp.man(i)):
			going.append(sp.man(i))
	for k in going.size():
		var post := Spearmen.Post.new()
		# The first by the ways in, the others between.
		var p := _watch.posts[k].at as Vector2 if k < _watch.posts.size() \
			else WATCH.HEART + Vector2.from_angle((k - _watch.posts.size()) * 2.4 + 0.3) * GUARDS_R
		post.at = map.villagers()._paths.walkable_position(p)
		_men[going[k]] = [post, going[k].charge]
		sp.assign(sp.index_of(going[k]), post, true) # (held: inside, chasing nothing out - the user, 2026-12-21)


## One of the village's men, where such a man stands by himself.
func _comes_along(s: Spearmen.Spearman) -> bool:
	if s.folk != map.villagers() or map.spearmen().not_ours.has(s) or s.perch != null or s.state == Spearmen.St.TASK \
			or s.ride.is_valid() or s.down:
		return false
	var b := s.charge as PlacedBuilding
	return b != null and HOME_POSTS.has(b.def_id)


# ---------------------------------------------------------------------------
# The choice
# ---------------------------------------------------------------------------

## The great stone under the cursor, with something to choose there. (Not in
## the dark with them called: one click astray would send all out among the
## beasts. The tower's button still does it.)
func find_at(screen_pos: Vector2) -> bool:
	if not _level.player.selected or not offered() or (on and _dark()):
		return false
	var cam := _level.rig.camera
	var dx := WATCH.RIGHT
	var at := WATCH.HEART
	var here := Transform3D(Basis(Vector3(dx.x, 0, dx.y), Vector3.UP, Vector3(-dx.y, 0, dx.x)),
		Vector3(at.x, map.generator.surface_at(at), at.y)).affine_inverse()
	var g := WATCH.GREAT
	return AABB(Vector3(-g.x * 0.5, 0, -g.y * 0.5), Vector3(g.x, g.z, g.y)).intersects_ray(
		here * cam.project_ray_origin(screen_pos), here.basis * cam.project_ray_normal(screen_pos)) != null


## A right click there: they come (or go home again). He calls from where
## he stands, no walk to the stone (the user, 2026-12-21: "does NOT require
## you to move").
func take_at(screen_pos: Vector2) -> bool:
	if not find_at(screen_pos):
		return false
	if not on or _since > 1.5: # (not by a click too many)
		toggle()
	return true


func _prompt() -> void:
	var show_it := _level.player.selected and offered()
	if show_it and on:
		show_it = find_at(_level.get_viewport().get_mouse_position())
	if not show_it:
		_prompts.remove("circle")
		return
	var at := WATCH.HEART
	_prompts.put("circle", SEND_HOME if on else ASK, Vector3(at.x, map.generator.surface_at(at), at.y), WATCH.GREAT.z + 0.6)


## The old tower's rows (BuildingDetails.more).
func _tower_rows(b: PlacedBuilding) -> Array:
	if b.def_id != "clan_hall" or b.town != map.settlements[0].id or not offered():
		return []
	if not on:
		return [["action", "", "Call the people", "Everyone walks down to the old stones for the night. Nobody is safe on the way.", true, "more:circle"]]
	var n := night_offer()
	return [["row", "At the old stones", str(n.inside), ""],
		["action", "", "Send them home", "It is dark: beasts are about, and nobody is safe on the way." if _dark() else "They walk back home.", true, "more:circle"]]
