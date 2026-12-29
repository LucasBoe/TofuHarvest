extends Node
## When the night's Badgehorn pack (NightPack, Badgehorns.raid) comes up the
## hill, everyone of the hill village who is out of doors - by the fire,
## asleep out without a bed, still at work, on the way - runs by themselves
## to the nearest shelter: their own hut if it is whole and near, the old
## tower (in a raid it takes everyone in, beds or not; no beast strikes it),
## or the circle of the Last Watch (no beast gets in). Someone whose hut is
## badly damaged comes out (Villagers.set_broken) and runs on to the tower or
## the circle. They come out again once the pack has gone and none is near.
## (The user, 2026-12-20: Badgehorns go for the fire's people and anyone
## caught outside; the circle, the tower and indoors are safe.)
## The tower takes no more at night than its beds (old_tower.gd, TOWER_BEDS; the user,
## 2026-12-21): those without a bed sleep in the hill's tents or, theirs
## broken, in the circle (hill_tents.gd), and in a raid the rest run for the
## circle once the tower is full. (Before, the tower took everyone in.)
## In a raid they hide in the nearest whole building of the village, the tower
## (while it has room) or the circle, whichever is nearest on foot - not across
## the beasts' way to the stones (the user, 2026-12-21: "Hide in nearest
## building"). And whoever a beast strikes first drops what they carry and runs
## for shelter at once, faster for being hurt ("Drop load and run when the
## first beast hit's you. Damaged people move to safety faster!"); by day they
## come out again a while after, by night in the morning.
## Evenings have two limits (the user, 2026-12-21: "a soft one where they do
## not start the next job (it's getting dark) and a hard one where they stop,
## drop and seek shelter (the bells)" - "I want this to feel natural"): each
## one stops taking up work at their own moment, sooner the farther their bed
## (_end_of); at BELL the old tower's bells ring and whoever is still out drops
## their load where they stand and goes for shelter, each after their own short
## pause and at their own pace - nobody turns in the same moment.
## Made by CircleRefuge; only on Splintered Bog. Seeking protection in the
## circle early (CircleRefuge.call_in) stays the player's own choice.

## The sign: one of the pack this near the hill's fire (m) - up on the hill,
## past the Last Watch - and all run. Or one this near someone: they run.
const ALARM := 40.0
const NEAR := 14.0
## All clear: none of a raid within this of the fire, nor of anyone hidden
## (m), for this long (s).
const CLEAR := 55.0
const CLEAR_FOR := 15.0
## Not into a building with one of them this near its door (m).
const HUT_BEAST := 8.0
## Running (share of their walk).
const PACE := 1.7
## Running hurt (share of their walk).
const HURT_PACE := 2.1
## Nobody new moves in after this; each one's own end of work is _end_of. (Was
## 0.638, with SOFT 0.645 and BELL 0.68: "the workers go to bed VERY
## preemtive", the user, 2026-12-22. The Badgehorns set out at 0.90
## (NightPack.SET_OUT), only the Stingers at 0.70.)
const WORK_END := 0.74
## "It's getting dark": each one's last moment for new work - this, a personal
## spread either way, and earlier the farther their bed (per m), never before
## SOFT_FIRST.
const BH := preload("res://scripts/core/units/badgehorn.gd")
## A Badgehorn going for someone (BH.St).
const AT_SOMEONE := [BH.St.HUNT, BH.St.GORE, BH.St.WINDUP, BH.St.CHARGE, BH.St.BUTT]
const SOFT := 0.75
const SOFT_SPREAD := 0.02
const SOFT_PER_M := 0.0022
const SOFT_FIRST := 0.62
## The bells: from the old tower, after sunset (0.75) - 12 s before
## the Badgehorns set out, time for about 20 m on the hill at a walk.
const BELL := 0.80
## Each one's pause before they go (s), and their pace (share of their walk).
const BELL_PAUSE := Vector2(0.5, 4.5)
const BELL_PACE := Vector2(0.95, 1.6)
const TO_BELL := "The bells: off to shelter."
## Buildings looked at (the nearest as the crow flies, then on foot).
const LOOK_AT := 5
## One who fled a beast by day comes out this long after the last blow (s).
const FLED_FOR := 30.0
const SHOUTS := ["Horns! Inside, quick!", "They're coming up! Into the tower!", "Horns on the hill! Run!"]
const TO_TOWER := "Running for the old tower."
const IN_TOWER := "Hiding in the old tower."
const TO_STONES := "Running for the old stones."
const AT_STONES := "Hiding among the old stones."
const TO_INSIDE := "Running for shelter."
const IN_INSIDE := "Hiding indoors."
const TO_BED := "Off to sleep in the old tower."
const IN_BED := "Asleep in the old tower."

signal alarmed
signal all_clear

var circle: Node
var map: Land
var _level: Level
## Whether the village is hiding now.
var alarm := false
## Who ran where: villager -> "hut" | "tower" | "inside" (another building:
## _in) | "stones"; "night": asleep in
## the tower (not a raid).
var _hid := {}
## For tests and a story: this night's counts.
var night_counts := {"hut": 0, "tower": 0, "inside": 0, "stones": 0}
var _calm := 0.0
## Each one's hut when the alarm went: one whose hut broke and who was given
## a bed elsewhere runs to the tower, not across to the other hut.
var _homes := {}
var _t := 0.0
## Who hides in which building ("inside").
var _in := {}
## Who fled a blow (not in a raid): villager -> time (s, ticks) of the blow.
var _fled := {}
var _vg: Villagers
## Each one's end of work today, fixed once reached (they walk home nearer
## their bed: it must not call them back out).
var _ends := {}
## The bells rung tonight; who goes when (villager -> _clock), and who went.
var _rung := false
var _bell_at := {}
var _belled := {}
var _clock := 0.0
## How long each one hiding has had no raider near (s; the general way out).
var _quiet := {}


func setup(p_level: Level, p_circle: Node) -> void:
	_level = p_level
	circle = p_circle
	map = p_level.get("map")
	map.generated.connect(func(_s: Dictionary) -> void:
		alarm = false
		_hid.clear())


func _process(delta: float) -> void:
	if map == null:
		return
	var vg := map.villagers()
	if vg != null and vg != _vg:
		_vg = vg
		vg.work_end = WORK_END
		vg.work_end_of = _end_of
		vg.damaged.connect(_on_damaged)
	if vg == null or vg.kept_in or vg.villager_count() == 0:
		return
	_clock += delta
	_t -= delta
	if _t > 0.0:
		return
	_t = 0.25
	var raid := _raiders()
	# (The home fire burns in the circle; the people live on the hill: a
	# raid near either counts.)
	var homes: Array[Vector2] = [vg.town.fire_pos, vg.town.center]
	var tower := _tower(vg)
	if tower:
		homes.append(Villagers._door(tower))
	var off := func(b: Object) -> float:
		return homes.map(func(h: Vector2) -> float: return b.pos.distance_to(h)).min()
	if not alarm:
		if raid.any(func(b: Object) -> bool: return off.call(b) < ALARM):
			_raise(vg)
	else:
		var near := raid.any(func(b: Object) -> bool:
			return off.call(b) < CLEAR or _hid.keys().any(func(w: Villagers.Worker) -> bool:
				return b.pos.distance_to(w.pos) < CLEAR))
		_calm = 0.0 if near else _calm + 0.25
		if _calm >= CLEAR_FOR:
			_lower(vg)
			return
	_nightly(vg)
	_settle(vg)
	_bells(vg)
	_check(vg)


## All of a night raid that are still a danger: on their way home (the raid
## called off) only those still at someone - the rest hunt no more, and one
## left in view (it goes only out of sight) must not keep the village hiding.
func _raiders() -> Array:
	var bh := map.get_node_or_null("Badgehorns")
	if bh == null:
		return []
	var out := []
	for s: Object in bh.setts():
		var raid: Object = s.get("raid")
		if raid == null:
			continue
		for b: Object in bh.beasts_of(s):
			if not raid.get("off") or int(b.get("state")) in AT_SOMEONE:
				out.append(b)
	return out


func _raise(vg: Villagers) -> void:
	alarm = true
	_calm = 0.0
	night_counts = {"hut": 0, "tower": 0, "inside": 0, "stones": 0}
	_homes.clear()
	for i in vg.villager_count():
		_homes[vg.worker(i)] = vg.worker(i).house
	# Someone by the fire shouts (the sign; nobody explains more).
	var barks := _level.get_node_or_null("ShortageBarks")
	var best: Villagers.Worker = null
	for i in vg.villager_count():
		var w := vg.worker(i)
		if vg._about(w) and (best == null or w.pos.distance_to(vg.town.fire_pos) < best.pos.distance_to(vg.town.fire_pos)):
			best = w
	if barks and best:
		barks.say(best, SHOUTS[randi() % SHOUTS.size()])
	alarmed.emit()


## Out again: back to their beds (or by day to work).
func _lower(vg: Villagers) -> void:
	alarm = false
	var stay := {}
	for w: Villagers.Worker in _hid:
		if _hid[w] == "night" or _hid[w] == "tower" and not vg._working_hours(w) and _sleeps_in(w):
			stay[w] = "night" # (in the tower anyway: asleep there)
			continue
		if not vg.has_worker(w) or _hid[w] == "hut" or w.state not in [Villagers.St.TO_STORY, Villagers.St.STORY]:
			continue
		w.sprite.visible = true
		vg.story_release(vg.index_of_worker(w))
		if not vg._working_hours(w):
			vg._drop_task(w)
			vg._go(w, Villagers.St.TO_HOME, w.home)
	_hid = stay
	_in.clear()
	_fled.clear()
	_homes.clear()
	all_clear.emit()


## Everyone out of doors (in the alarm, or with one of them near) runs; those
## there hide.
func _check(vg: Villagers) -> void:
	var raid := _raiders() if not alarm else []
	for i in vg.villager_count():
		var w := vg.worker(i)
		var was: String = _hid.get(w, "")
		if was != "":
			if was == "hut" and w.state == Villagers.St.TO_HOME:
				continue
			if was == "hut" and w.state == Villagers.St.HOME and not w.sprite.visible:
				continue # (indoors)
			if was == "inside" and w.state in [Villagers.St.TO_STORY, Villagers.St.STORY] and not _whole(vg, _in.get(w)):
				_out(vg, w) # (broken over them: out, and on to the next shelter)
				was = ""
			elif was != "hut" and w.state in [Villagers.St.TO_STORY, Villagers.St.STORY]:
				if w.state == Villagers.St.STORY:
					_there(w, was)
				continue
			if was != "":
				_hid.erase(w) # (fell, was fetched off, or the hut broke over them)
				_in.erase(w)
				# (Let go by someone else - the story's own release: seen again,
				# unless indoors at home.)
				if not w.sprite.visible and w.state != Villagers.St.HOME and w.state not in [Villagers.St.TO_STORY, Villagers.St.STORY]:
					w.sprite.visible = true
		if circle and circle._folk.has(w) or not vg._about(w) or not _can_run(w):
			continue
		if not alarm and not raid.any(func(b: Object) -> bool: return b.pos.distance_to(w.pos) < NEAR):
			continue
		_run(vg, i, w)


func _can_run(w: Villagers.Worker) -> bool:
	if w.aboard or w.cart != null or (w.trip != null and w.trip_step != Villagers.TRIP_WALK):
		return false
	return w.state not in [Villagers.St.DOWN, Villagers.St.CARRIED, Villagers.St.FETCH, Villagers.St.BRING,
		Villagers.St.TO_STORY, Villagers.St.STORY]


## To the nearest shelter, on foot: a whole building of the village (their
## own hut, out of working hours, as going home), the tower while it has room,
## or the circle.
func _run(vg: Villagers, i: int, w: Villagers.Worker) -> void:
	var tower := _tower(vg)
	var raid := _raiders()
	var free := func(at: Vector2) -> bool:
		return not raid.any(func(b: Object) -> bool: return b.pos.distance_to(at) < HUT_BEAST)
	var best := INF
	var kind := ""
	var at := Vector2.INF
	var into: PlacedBuilding = null
	# (The nearest few as the crow flies, then on foot.)
	var near: Array = vg.town.buildings().filter(func(b: PlacedBuilding) -> bool:
		return b.def_id != "fire" and _whole(vg, b) and (b != tower or _room(vg, tower, w)))
	near.sort_custom(func(a: PlacedBuilding, b: PlacedBuilding) -> bool:
		return Villagers._door(a).distance_squared_to(w.pos) < Villagers._door(b).distance_squared_to(w.pos))
	for b: PlacedBuilding in near.slice(0, LOOK_AT):
		var door := Villagers._door(b)
		if not free.call(door):
			continue
		var d := _walk(vg, w.pos, door)
		if d < best:
			best = d
			at = door
			into = b
			kind = "tower" if b == tower else "inside"
	var stones := _stone_spot(vg, w)
	if stones.is_finite():
		var d := _walk(vg, w.pos, stones)
		if d < best:
			best = d
			at = stones
			into = null
			kind = "stones"
	if kind == "":
		return
	var hurt := w.health < Villagers.MAX_HEALTH
	# Their own hut, out of working hours: home to bed (in working hours home
	# would send them out to work again at once - hidden there instead).
	if into != null and into == w.house and into != tower and not vg._working_hours(w) \
			and _homes.get(w, w.house) == w.house:
		vg._drop_task(w)
		vg._drop_load(w)
		w.sprite.visible = true
		vg._go(w, Villagers.St.TO_HOME, w.home)
		w.running = true
		_hid[w] = "hut"
		night_counts.hut += 1
		return
	if w.carry != "":
		vg._drop_load(w)
	if not vg.story_send(i, at, at + (at - w.pos).normalized() if kind != "stones" else circle._watch.fire_at, false, false):
		return
	w.story_pace = HURT_PACE if hurt else PACE
	w.story_line = {"tower": TO_TOWER, "stones": TO_STONES}.get(kind, TO_INSIDE)
	_hid[w] = kind
	if into != null and kind == "inside":
		_in[w] = into
	night_counts[kind] = int(night_counts.get(kind, 0)) + 1


## `w`'s end of work today (Villagers.work_end_of).
func _end_of(w: Villagers.Worker) -> float:
	if _ends.has(w):
		return float(_ends[w])
	var spread := (float(absi(hash(w.name)) % 1000) / 500.0 - 1.0) * SOFT_SPREAD
	var end := clampf(SOFT + spread - w.pos.distance_to(w.home) * SOFT_PER_M, SOFT_FIRST, SOFT + SOFT_SPREAD)
	var t := _vg.time_of_day if _vg else 0.0
	if t > 0.45 and t >= end:
		_ends[w] = end
	return end


## The bells at BELL: whoever is out goes for shelter, each after their own
## pause; in the morning they come out again.
func _bells(vg: Villagers) -> void:
	var t := vg.time_of_day
	if t < 0.45:
		_ends.clear()
		_rung = false
		_bell_at.clear()
		if not alarm:
			for w: Villagers.Worker in _belled.keys():
				if not vg.has_worker(w) or not _hid.has(w):
					_belled.erase(w)
				elif vg._working_hours(w) and w.state == Villagers.St.STORY:
					_belled.erase(w)
					_out(vg, w)
		return
	if not _rung and t >= BELL:
		_rung = true
		var tower := _tower(vg)
		var au: Object = _level.get("audio")
		var bells = au.get("_bells") if au else null
		# (Full dark falls a moment before BELL: rung then already, by the
		# AudioManager. Started over, the first ring was cut off: the user, 2026-12-22.)
		if bells is AudioStreamPlayer3D and not au.get("_dark") and tower and is_instance_valid(tower.node):
			bells.global_position = tower.node.global_position + Vector3.UP * 3.0
			bells.play()
			au.emit_signal("bells_rang")
			au.set("_dark", true) # (rung: not again at full dark)
		for i in vg.villager_count():
			_bell_at[vg.worker(i)] = _clock + randf_range(BELL_PAUSE.x, BELL_PAUSE.y)
	for w: Villagers.Worker in _bell_at.keys():
		if _clock < float(_bell_at[w]):
			continue
		_bell_at.erase(w)
		if not vg.has_worker(w) or _hid.has(w) or circle and circle._folk.has(w) or not vg._about(w) \
				or not _can_run(w) or w.state == Villagers.St.HOME:
			continue
		vg._drop_load(w)
		_run(vg, vg.index_of_worker(w), w)
		if not _hid.has(w):
			continue
		_belled[w] = true
		if w.state == Villagers.St.TO_STORY:
			w.story_pace = HURT_PACE if w.health < Villagers.MAX_HEALTH else randf_range(BELL_PACE.x, BELL_PACE.y)
			w.story_line = TO_BELL


## Standing and not badly damaged.
func _whole(vg: Villagers, b: Variant) -> bool:
	return b is PlacedBuilding and is_instance_valid(b.node) and not map.damage.broken(b) and not vg.broken.has(b)


## Out of hiding (on their feet again, where they were).
func _out(vg: Villagers, w: Villagers.Worker) -> void:
	_hid.erase(w)
	_in.erase(w)
	_fled.erase(w)
	w.sprite.visible = true
	if vg.has_worker(w):
		vg.story_release(vg.index_of_worker(w))


## A beast's blow: whoever it struck, not hiding yet, drops what they carry and
## runs for shelter at once (hurt: the faster).
func _on_damaged(pos: Vector2) -> void:
	var vg := _vg
	if vg == null:
		return
	for i in vg.villager_count():
		var w := vg.worker(i)
		if w.pos.distance_to(pos) > 0.01:
			continue
		if not _hid.has(w) or _fled.has(w):
			_fled[w] = PauseMenu.play_time()
		if w.state == Villagers.St.TO_STORY:
			w.story_pace = maxf(w.story_pace, HURT_PACE) # (already on the way: the faster)
		if _hid.has(w) or circle and circle._folk.has(w) or not vg._about(w) or not _can_run(w):
			return
		_run(vg, i, w)
		return


## Those who fled a blow (no raid): by day out again a while after the last
## one, by night in the morning.
func _settle(vg: Villagers) -> void:
	if alarm:
		_quiet.clear()
		return
	# Whatever sent them in (a raider near them, a blow, the bells, a start in
	# the middle of the story): by day, with no raid on, none of a raid within
	# CLEAR of them for CLEAR_FOR s - out again (the user, 2026-12-21: "new day
	# but he won't stop hiding").
	var raid := _raiders()
	for w: Villagers.Worker in _hid.keys():
		var kind: String = _hid[w]
		if kind in ["night", "hut"] or not vg.has_worker(w) or w.state != Villagers.St.STORY \
				or not vg._working_hours(w) \
				or raid.any(func(b: Object) -> bool: return b.pos.distance_to(w.pos) < CLEAR):
			_quiet.erase(w)
			continue
		_quiet[w] = float(_quiet.get(w, 0.0)) + 0.25
		if _quiet[w] >= CLEAR_FOR:
			_quiet.erase(w)
			_belled.erase(w)
			_out_well(vg, w)
	var now := PauseMenu.play_time()
	for w: Villagers.Worker in _fled.keys():
		if not _hid.has(w) or not vg.has_worker(w):
			_fled.erase(w)
		elif vg._working_hours(w) and now - float(_fled[w]) > FLED_FOR / maxf(Engine.time_scale, 0.01) \
				and w.state == Villagers.St.STORY:
			_out_well(vg, w)


## Out again, now that it is safe - whoever is still hurt goes home first, to
## heal there (Villagers.flee_home; the user, 2026-12-27).
func _out_well(vg: Villagers, w: Villagers.Worker) -> void:
	_out(vg, w)
	if vg.has_worker(w) and w.health < Villagers.MAX_HEALTH:
		vg.flee_home(w)


## In: in the tower nobody sees them; among the stones they sit.
func _there(w: Villagers.Worker, kind: String) -> void:
	if kind in ["tower", "night", "inside"]:
		w.sprite.visible = false
		w.story_line = {"tower": IN_TOWER, "night": IN_BED}.get(kind, IN_INSIDE)
	else:
		w.story_pose = 1
		w.story_line = AT_STONES


## Those of the tower without a hut: in at night, out at work time.
func _nightly(vg: Villagers) -> void:
	var tower := _tower(vg)
	if tower == null:
		return
	var door := Villagers._door(tower)
	for i in vg.villager_count():
		var w := vg.worker(i)
		var was: String = _hid.get(w, "")
		if was == "night":
			if w.state not in [Villagers.St.TO_STORY, Villagers.St.STORY]:
				_hid.erase(w) # (fetched off, or called to the circle)
			elif vg._working_hours(w) and not alarm:
				_hid.erase(w)
				w.sprite.visible = true
				vg.story_release(i)
			elif w.state == Villagers.St.STORY:
				_there(w, was)
			continue
		if was != "" or not _sleeps_in(w) or vg._working_hours(w) or not _can_run(w) \
				or w.state not in [Villagers.St.HOME, Villagers.St.TO_HOME] or circle and circle._folk.has(w):
			continue
		if vg.story_send(i, door, door + (door - w.pos).normalized(), false, false):
			w.story_line = TO_BED
			_hid[w] = "night"


## One who sleeps in the tower at night: no hut (nor bed in it) of their own,
## no tent nor place in the circle (hill_tents.gd) - and room in the tower.
func _sleeps_in(w: Villagers.Worker) -> bool:
	var tents := _tents()
	if tents and tents.owns(w):
		return false
	var vg := map.villagers()
	var tower := _tower(vg) if vg else null
	return w.house == null and not w.resting and tower != null and _room(vg, tower, w)


## Room for `w` in the tower: their bed is there, or fewer than its beds are
## in (those with a bed there, and those hiding or asleep in it).
func _room(vg: Villagers, tower: PlacedBuilding, w: Villagers.Worker) -> bool:
	if w.house == tower or _hid.get(w, "") in ["tower", "night"]:
		return true
	var n := 0
	for i in vg.villager_count():
		var o := vg.worker(i)
		if o.house == tower or _hid.get(o, "") in ["tower", "night"]:
			n += 1
	return n < Villagers.beds_in(tower)


## The hill's tents (hill_tents.gd), or null.
func _tents() -> Node:
	return map.get_node_or_null("ThreePlaces/HillTents")


func _tower(vg: Villagers) -> PlacedBuilding:
	for b in vg.town.buildings():
		if b.def_id == "clan_hall" and is_instance_valid(b.node):
			return b
	return null


## A free place in the circle (the circle's own, not taken by those it called
## or those hiding there): INF if there is none.
func _stone_spot(_vg: Villagers, _w: Villagers.Worker) -> Vector2:
	if circle == null or circle._find() == null:
		return Vector2.INF
	if circle._spots.is_empty():
		circle._spots = circle._places()
	var taken := []
	for v: Array in circle._folk.values():
		taken.append(v[0])
	for o: Villagers.Worker in _hid:
		if _hid[o] == "stones":
			taken.append(o.target)
	var tents := _tents()
	if tents:
		taken.append_array(tents.taken_spots()) # (those sleeping there, theirs broken)
	for p: Vector2 in circle._spots:
		if not taken.any(func(q: Vector2) -> bool: return q.distance_to(p) < 0.5):
			return p
	return Vector2.INF


## How far on foot (INF: no way).
func _walk(vg: Villagers, a: Vector2, b: Vector2) -> float:
	var way := vg._paths.path(a, b)
	if way.is_empty() or way[way.size() - 1].distance_to(b) > 1.5:
		return INF
	var d := a.distance_to(way[0])
	for k in range(1, way.size()):
		d += way[k].distance_to(way[k - 1])
	return d
