extends Node
## The hill village's tents at night (the user, 2026-12-21: "the tower only
## holds as many people at night as the regular clan hall ... the tents ... not
## all at the bottom of the tower but also some closer to the last watch ...
## the badgehorns come and destroy them, for each destroyed tent the people
## come for the circle (someone has to call out "it's safe here!")").
##
## Who has no bed sleeps in their tent (ThreePlaces._pitch, a spot each, as
## Villagers.sleep_spots): from the end of work they go in, unseen and safe
## from every beast, and come out at work time. A tent stands STANDS (as a
## palisade's stake); the night's Badgehorns batter it like a building
## (badgehorn.gd: targets, strike). Broken, it stays down: its people run to
## the circle of the Last Watch (no beast gets in), and from then on they sleep
## there every night, round its small fire, until they have a hut. Someone
## whose hut is broken at night runs there as well (RaidShelter: the tower
## takes only as many as its beds).
##
## Whenever people flee there, a man at the circle calls them in: `caller` (a
## story's: Veit on the first night), else a soldier standing at it, else the
## lord if he is there, else the first of them to get there.
##
## Made by ThreePlaces (set_tents) on Splintered Bog; the Watchtower's alone.

const OLD_TOWER := preload("res://scripts/levels/splintered_bog/old_tower.gd")

## What a tent stands (a Badgehorn's butt: 0.4), and its shape for the
## beasts (half its width, m).
const STANDS := 3.0
const HALF := 1.0
## The bar over a tent, from its foot (m).
const BAR_H := 2.0
## Running (share of their walk), and how long the bar stays after a blow (s).
const PACE := 1.7
## How far inside the edge a runner makes for (m): in is safe.
const INSIDE := 1.2
const BAR_FOR := 20.0
## The call, and not again within CALL_AGAIN s.
const CALLS := ["It's safe by the stones!", "Over here! It's safe!", "To the stones! It's safe here!"]
const CALL_AGAIN := 20.0
## Someone this near the circle's middle is at it (m, over its radius).
const AT_CIRCLE := 3.0
const TO_TENT := "Off to sleep in the tent."
const IN_TENT := "Asleep in the tent."
const RUN := "Running for the old stones."
const TO_STONES := "Off to sleep among the old stones."
const AT_STONES := "Asleep among the old stones."

signal broke(tent: Tent)
signal fled(w: Villagers.Worker, tent: Tent)


class Tent:
	var node: Node3D
	## Where its people sleep (in front of it), its middle, its shape.
	var bed: Vector2
	var mid: Vector2
	var footprint: PackedVector2Array
	var solid: PackedVector2Array
	var health := STANDS
	var down := false
	var bar: Sprite3D
	var bar_t := 0.0


var map: Land
var tents: Array[Tent] = []
## The story's man at the circle: a Spearmen.Spearman, or a Node3D a bark can
## hang on (null: none).
var caller: Object
## While the Watchtower is shut (a story's, ThreePlaces.is_shut) nobody goes
## about by themselves (Villagers.keep_in is lifted, all are on errands): those
## with a bed in the tower stay in it unseen, day and night; the tents' people
## live by their tents at the Last Watch - out by them by day (sitting,
## mending), in them at night, to the circle when one is broken - until they
## come out (ThreePlaces.people_come_out; the user, 2026-12-21: "the tents
## were the refugees hang out in").
const DUSK := 0.72
const DAWN := 0.26
var _shut_out := false # (keep_in lifted by us)
var _held := {} # villager -> true: in the tower while it is shut
var _camp := {} # villager -> their spot by the tent by day
## By day by the tent: sitting or at work, a little to the side of the door.
const BY_DAY := ["Sitting by the tent.", "Mending by the tent."]
## For tests: this night's counts.
var counts := {"in_tents": 0, "broken": 0, "fled": 0, "calls": 0}
var _level: Level
## Who is where: villager -> Tent (going in, or asleep in it); villager -> a
## spot in the circle (going there, or asleep there).
var _in := {}
var _stones := {}
## Those running from a broken tent or hut, until they get there.
var _running := {}
## RaidShelter's runners to the circle a call was due for (this alarm).
var _heard := {}
## A call is due (people are on their way), and when the last one was made.
var _due := false
var _last_call := -INF
var _clock := 0.0
var _t := 0.0
var _speakers := {}


func setup(p_level: Level, p_map: Land) -> void:
	_level = p_level
	map = p_map


## The Watchtower's tents, as ThreePlaces laid them: [node, bed, solid, title].
func set_tents(list: Array) -> void:
	for t in tents:
		if t.bar and is_instance_valid(t.bar):
			t.bar.queue_free()
	tents.clear()
	_in.clear()
	_stones.clear()
	_running.clear()
	for e: Array in list:
		var t := Tent.new()
		t.node = e[0]
		t.bed = e[1]
		t.solid = e[2]
		t.mid = Vector2(t.node.global_position.x, t.node.global_position.z) if t.node.is_inside_tree() \
			else Vector2(t.node.position.x, t.node.position.z)
		for k in 4:
			t.footprint.append(t.mid + Vector2(HALF, 0).rotated(PI * 0.25 + k * PI * 0.5) * sqrt(2.0))
		tents.append(t)


# ---------------------------------------------------------------------------
# For the beasts (badgehorn.gd)
# ---------------------------------------------------------------------------

## Where the tents still standing are (a story aims at them).
func standing() -> Array[Vector2]:
	var out: Array[Vector2] = []
	for t in targets():
		out.append(t.mid)
	return out


## The circle's places taken by ours (RaidShelter leaves them).
func taken_spots() -> Array:
	var out := []
	for w: Villagers.Worker in _stones:
		out.append(_stones[w])
	for w: Villagers.Worker in _running:
		out.append(w.target)
	return out


## Whether the tent `node` stays though nobody needs it now
## (ThreePlaces._strike_tents): someone sleeps in it, or is on the way to it, so
## it is not struck under them when a hut gives them a bed; or it is broken, so
## it stays as a wreck, as the dead stay (the user, 2026-12-21).
func keeps(node: Node) -> bool:
	for t in tents:
		if t.node == node and t.down:
			return true
	for w: Villagers.Worker in _in:
		var t: Tent = _in[w]
		if t.node == node and not t.down:
			return true
	return false


## The tents still standing.
func targets() -> Array[Tent]:
	var out: Array[Tent] = []
	for t in tents:
		if can_strike(t):
			out.append(t)
	return out


func can_strike(t: Tent) -> bool:
	return t != null and not t.down and is_instance_valid(t.node) and _vg() != null and not _vg().kept_in


## A blow from `from`: down at nothing; its people run. False: no blow landed.
func strike(t: Tent, amount: float, from: Vector2) -> bool:
	if not can_strike(t) or amount <= 0.0:
		return false
	t.health = maxf(t.health - amount, 0.0)
	_shake(t, from)
	_bar(t)
	if t.health <= 0.0:
		_break(t)
	return true


# ---------------------------------------------------------------------------
# The night
# ---------------------------------------------------------------------------

func _vg() -> Villagers:
	return map.settlements[0].villagers if map and not map.settlements.is_empty() else null


func _process(delta: float) -> void:
	_clock += delta
	for t in tents:
		if t.bar and t.bar.visible:
			t.bar_t -= delta
			if t.bar_t <= 0.0 or t.down:
				t.bar.visible = false
	_t -= delta
	if _t > 0.0:
		return
	_t = 0.25
	var vg := _vg()
	if vg == null or vg.villager_count() == 0 or tents.is_empty():
		return
	var shut := _is_shut()
	if shut:
		_shut_tend(vg)
	elif _shut_out:
		_shut_out = false # (they came out: as any day and night from now on)
		_held.clear()
		_camp.clear()
	if vg.kept_in:
		return
	for t in tents.duplicate():
		if not is_instance_valid(t.node): # (struck: its sleeper has a bed now)
			tents.erase(t)
	for i in vg.villager_count():
		_tend(vg, i, vg.worker(i), shut)
	_huts_broken(vg)
	if _due:
		_call(vg)


func _is_shut() -> bool:
	var tp := get_parent()
	return tp != null and tp.has_method("is_shut") and tp.is_shut()


func _night(vg: Villagers) -> bool:
	return vg.time_of_day >= DUSK or vg.time_of_day < DAWN


## The shut Watchtower: its beds' people in it, unseen; the tents' people by
## their tents by day, in them at night (_tend: broken ones, the circle).
func _shut_tend(vg: Villagers) -> void:
	if vg.kept_in:
		vg.keep_in(false)
		_shut_out = true
	var night := _night(vg)
	var tower := _tower(vg)
	var door := Villagers._door(tower) if tower else vg.town.fire_pos
	var in_tower := _held.size()
	for i in vg.villager_count():
		var w := vg.worker(i)
		if w.state in [Villagers.St.DOWN, Villagers.St.CARRIED, Villagers.St.FETCH, Villagers.St.BRING]:
			continue
		if _held.has(w):
			w.sprite.visible = false
			continue
		if w.house != null and w.house != tower:
			# A bed in a hut of their own: a night in a tent or in the circle
			# still ours (_tend); else theirs, as any day and night.
			if _in.has(w) or _running.has(w) or _stones.has(w):
				continue
			if _camp.has(w):
				_camp.erase(w)
				vg.story_release(i)
			continue
		var t := tent_of(w)
		if w.house == tower or (t == null and not _stones.has(w) and not _running.has(w) \
				and in_tower < OLD_TOWER.TOWER_BEDS):
			vg.story_send(i, door, door + Vector2(0, 1), true, false)
			w.sprite.visible = false
			w.story_line = "In the old tower."
			_held[w] = true
			in_tower += 1
		elif _running.has(w) or _stones.has(w) and night:
			continue # (_tend has them)
		elif night:
			_camp.erase(w)
			if t != null and not t.down and not _in.has(w):
				vg.story_send(i, t.bed, t.mid, false, false)
				w.story_line = TO_TENT
				_in[w] = t
				counts.in_tents += 1
			elif (t == null or t.down) and not _in.has(w):
				var spot := _spot()
				if spot.is_finite() and vg.story_send(i, spot, _middle(), false, false):
					w.story_line = TO_STONES
					_stones[w] = spot
		elif not _camp.has(w):
			_in.erase(w)
			_stones.erase(w)
			var at := _by_tent(vg, w, t)
			var first := w.state not in [Villagers.St.TO_STORY, Villagers.St.STORY] # (the story's start: there)
			if at.is_finite() and vg.story_send(i, at, t.mid if t else _middle(), first, w.uid % 2 == 1):
				w.story_pose = 1 if w.uid % 2 == 0 else 0
				w.story_line = BY_DAY[w.uid % 2]
				_camp[w] = at


## Where `w` stays by day by their tent (broken or not; none: by the circle).
func _by_tent(vg: Villagers, w: Villagers.Worker, t: Tent) -> Vector2:
	var paths: Variant = map.player_paths
	if t == null:
		var mid := _middle()
		return paths.walkable_position(mid + Vector2.from_angle(w.uid * 2.4) * (map.ward.radius + 2.0)) if mid.is_finite() else Vector2.INF
	var out := (t.bed - t.mid).normalized()
	var side := Vector2(-out.y, out.x) * (1.4 if w.uid % 2 == 0 else -1.4)
	return paths.walkable_position(t.bed + side + out * 0.4)


## The tents' people (the Watchtower's folk who live at the Last Watch): what
## a story may count as the Last Watch's own before the tower is found.
func camp_folk() -> Array:
	var out := []
	var vg := _vg()
	if vg == null:
		return out
	for i in vg.villager_count():
		var w := vg.worker(i)
		if not _held.has(w) and (tent_of(w) != null or _stones.has(w) or _running.has(w) or _camp.has(w)):
			out.append(w)
	return out


func _tower(vg: Villagers) -> PlacedBuilding:
	for b in vg.town.buildings():
		if b.def_id == "clan_hall" and is_instance_valid(b.node):
			return b
	return null


## Where `w` sleeps and what they do about it now (`shut`: the story's night,
## nobody goes anywhere by themselves).
func _tend(vg: Villagers, i: int, w: Villagers.Worker, shut := false) -> void:
	var busy := w.state in [Villagers.St.TO_STORY, Villagers.St.STORY]
	if _running.has(w):
		if not busy:
			_running.erase(w) # (fell, or was fetched off)
		elif w.state == Villagers.St.STORY:
			_running.erase(w) # (in: safe; on to a place to sleep)
			var spot := _spot()
			if not spot.is_finite():
				spot = w.target
			vg.story_send(i, spot, _middle(), false, false)
			w.story_line = AT_STONES
			_stones[w] = spot
			if not _has_caller(vg):
				_say(_villager(w), vg) # (the first there calls the others)
		return
	if _in.has(w):
		var t: Tent = _in[w]
		if not busy or t.down:
			_in.erase(w)
		elif vg._working_hours(w) and not shut:
			_out(vg, i, w)
			_in.erase(w)
		elif w.state == Villagers.St.STORY:
			w.sprite.visible = false
			w.story_pose = 2
			w.story_line = IN_TENT
		return
	if _stones.has(w):
		if not busy:
			_stones.erase(w)
		elif vg._working_hours(w) and not shut:
			_out(vg, i, w)
			_stones.erase(w)
		elif w.state == Villagers.St.STORY:
			w.story_pose = 2
			w.story_line = AT_STONES
		return
	if shut or busy or w.house != null or w.resting or vg._working_hours(w) or not _free(w):
		return
	if w.state not in [Villagers.St.HOME, Villagers.St.TO_HOME]:
		return
	var t := tent_of(w)
	if t != null and not t.down:
		if vg.story_send(i, t.bed, t.mid, false, false):
			w.story_line = TO_TENT
			_in[w] = t
			counts.in_tents += 1
	elif _sleeps_out(w):
		var spot := _spot()
		if spot.is_finite() and vg.story_send(i, spot, _middle(), false, false):
			w.story_line = TO_STONES
			_stones[w] = spot


## Not taken up by a raid's running or the circle's own call.
func _free(w: Villagers.Worker) -> bool:
	var sh := _shelter()
	if sh and sh._hid.has(w):
		return false
	var c := _circle()
	return not (c and c._folk.has(w))


## Their tent: the one whose bed is their sleeping place (none: null).
func tent_of(w: Villagers.Worker) -> Tent:
	if w.house != null:
		return null
	for t in tents:
		if t.bed.distance_to(w.home) < 2.0:
			return t
	return null


## Whether `w` (no bed) sleeps out in the circle: their tent is down or gone.
func _sleeps_out(w: Villagers.Worker) -> bool:
	return w.house == null and (tent_of(w) == null or tent_of(w).down)


## Whether villager `w` is ours tonight (in a tent, in the circle, on the way):
## RaidShelter leaves them to us.
func owns(w: Villagers.Worker) -> bool:
	return _in.has(w) or _stones.has(w) or _running.has(w) \
		or (w.house == null and not w.resting and (tent_of(w) != null or _sleeps_out(w)))


func _out(vg: Villagers, i: int, w: Villagers.Worker) -> void:
	w.sprite.visible = true
	vg.story_release(i)


## A tent goes down: flat on the ground, and its people run.
func _break(t: Tent) -> void:
	t.down = true
	counts.broken += 1
	if t.bar:
		t.bar.visible = false
	if is_instance_valid(t.node):
		# It sags and goes over, then lies as a broken one (ThreePlaces).
		var node := t.node
		var was := node.scale
		var tw := node.create_tween()
		tw.tween_property(node, "scale", Vector3(was.x * 1.12, was.y * 0.3, was.z * 1.08), 0.22) \
			.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		tw.tween_callback(func() -> void:
			node.scale = was
			var tp := get_parent()
			if tp and tp.has_method("break_tent") and node is MeshInstance3D:
				tp.call("break_tent", node))
	var vg := _vg()
	broke.emit(t)
	for w: Villagers.Worker in _in.keys():
		if _in[w] != t:
			continue
		_in.erase(w)
		_flee(vg, w, t)


## `w` runs for the circle (from a broken tent or hut).
func _flee(vg: Villagers, w: Villagers.Worker, t: Tent) -> void:
	var spot := _inside(w.pos)
	w.sprite.visible = true
	if not spot.is_finite() or not vg.story_send(vg.index_of_worker(w), spot, _middle(), false, false):
		vg.story_release(vg.index_of_worker(w))
		return
	w.story_pace = PACE
	w.story_line = RUN
	_running[w] = true
	counts.fled += 1
	_due = true
	fled.emit(w, t)


## Those RaidShelter sent to the circle (their hut broke, the tower full): a
## call for them too.
func _huts_broken(_vg_: Villagers) -> void:
	var sh := _shelter()
	if sh == null or not sh.alarm:
		_heard.clear()
		return
	for w: Villagers.Worker in sh._hid:
		if sh._hid[w] == "stones" and w.state == Villagers.St.TO_STORY and not _heard.has(w):
			_heard[w] = true # (theirs; we only call them in)
			_due = true


# ---------------------------------------------------------------------------
# The call
# ---------------------------------------------------------------------------

func _call(vg: Villagers) -> void:
	var sh := _shelter()
	var coming: bool = not _running.is_empty() or (sh != null and sh._hid.keys().any(func(o: Villagers.Worker) -> bool:
		return sh._hid[o] == "stones" and o.state == Villagers.St.TO_STORY))
	if not coming:
		_due = false
		return
	if _clock - _last_call < CALL_AGAIN:
		return
	var who := _caller(vg)
	if who != null and _say(who, vg):
		_due = false


## Whether there is a man at the circle to call (else the first there does).
func _has_caller(vg: Villagers) -> bool:
	return _caller(vg) != null


func _caller(_vg_: Villagers) -> Node3D:
	if caller is Spearmen.Spearman:
		var m := caller as Spearmen.Spearman
		if m.health > 0.0 and m.sprite and is_instance_valid(m.sprite):
			return _soldier(m)
	elif caller is Node3D and is_instance_valid(caller):
		return caller
	var mid := _middle()
	var r := map.ward.radius + AT_CIRCLE
	if not mid.is_finite():
		return null
	var sp := map.spearmen()
	for k in sp.count():
		var m := sp.man(k)
		if m.health > 0.0 and m.sprite and m.sprite.visible and m.pos.distance_to(mid) < r:
			return _soldier(m)
	var lord: Node3D = _level.player if _level else null
	if lord and is_instance_valid(lord) and Vector2(lord.global_position.x, lord.global_position.z).distance_to(mid) < r:
		return lord
	return null


## `who` calls them in. False: not now (a talk or another shout is up).
func _say(who: Node3D, _vg_: Villagers) -> bool:
	if _clock - _last_call < CALL_AGAIN:
		return false
	var barks := _level.get_node_or_null("ShortageBarks") as ShortageBarks
	var talk := barks._talk() if barks else null
	if talk == null or talk.busy() or talk.shouting():
		return false
	var line: String = CALLS[counts.calls % CALLS.size()]
	talk.bark(who, line, RoadHome.BARK_HOLD + RoadHome.BARK_PER_CHAR * line.length())
	_last_call = _clock
	counts.calls += 1
	print("HillTents: call ", line, " by ", who.name)
	return true


func _soldier(m: Spearmen.Spearman) -> RecruitComplaints.Speaker:
	var s: RecruitComplaints.Speaker = _speakers.get(m)
	if s == null or not is_instance_valid(s):
		s = RecruitComplaints.Speaker.new()
		s.name = "CircleCall" + m.name.replace(" ", "")
		s.process_priority = -10
		s.set_meta("voice", 0.85 + float(absi(m.name.hash()) % 15) / 100.0)
		_level.add_child(s)
		_speakers[m] = s
	s.figure = m.sprite
	return s


func _villager(w: Villagers.Worker) -> RecruitComplaints.Speaker:
	var s: RecruitComplaints.Speaker = _speakers.get(w)
	if s == null or not is_instance_valid(s):
		s = RecruitComplaints.Speaker.new()
		s.name = "CircleCall" + w.name.replace(" ", "")
		s.process_priority = -10
		s.set_meta("voice", 0.95 + float(absi(w.name.hash()) % 20) / 100.0)
		_level.add_child(s)
		_speakers[w] = s
	s.figure = w.sprite
	return s


# ---------------------------------------------------------------------------
# Helpers
# ---------------------------------------------------------------------------

func _shelter() -> Node:
	var c := _circle()
	return c.shelter if c else null


func _circle() -> Node:
	return _level.get_node_or_null("CircleRefuge") if _level else null


## The circle's middle (INF: none laid).
## The nearest point a step inside the circle's edge from `p` (INF: none).
func _inside(p: Vector2) -> Vector2:
	var mid := _middle()
	if not mid.is_finite():
		return Vector2.INF
	var at := mid + (p - mid).normalized() * maxf(map.ward.radius - INSIDE, 0.0)
	var q: Vector2 = map.player_paths.walkable_position(at)
	return q if map.ward.has(q) else at


func _middle() -> Vector2:
	return map.ward.middle if map and map.ward.radius > 0.0 else Vector2.INF


## A free place in the circle (RaidShelter's, so all share them).
func _spot() -> Vector2:
	var sh := _shelter()
	if sh == null:
		return Vector2.INF
	var vg := _vg()
	if not (sh._stone_spot(vg, null) as Vector2).is_finite(): # (also lays the circle's places out)
		return Vector2.INF
	var c := _circle()
	var spots: PackedVector2Array = c._spots if c else PackedVector2Array()
	for q: Vector2 in spots:
		if not _taken(q):
			return q
	return Vector2.INF


func _taken(q: Vector2) -> bool:
	for w: Villagers.Worker in _stones:
		if (_stones[w] as Vector2).distance_to(q) < 0.5:
			return true
	for w: Villagers.Worker in _running:
		if w.target.distance_to(q) < 0.5:
			return true
	var sh := _shelter()
	if sh:
		for o: Villagers.Worker in sh._hid:
			if sh._hid[o] == "stones" and o.target.distance_to(q) < 0.5:
				return true
	var c := _circle()
	if c:
		for v: Array in c._folk.values():
			if (v[0] as Vector2).distance_to(q) < 0.5:
				return true
	return false


func _bar(t: Tent) -> void:
	if t.bar == null or not is_instance_valid(t.bar):
		t.bar = Villagers.health_bar()
		t.bar.name = "TentBar"
		add_child(t.bar)
		t.bar.global_position = Vector3(t.mid.x, map.generator.surface_at(t.mid) + BAR_H, t.mid.y)
	t.bar.texture = Villagers.health_bar_texture(t.health, STANDS)
	t.bar.visible = not t.down
	t.bar_t = BAR_FOR


func _shake(t: Tent, from: Vector2) -> void:
	if not is_instance_valid(t.node):
		return
	var away := (t.mid - from).normalized() * 0.08
	var at := t.node.position
	var tw := t.node.create_tween()
	tw.tween_property(t.node, "position", at + Vector3(away.x, 0, away.y), 0.06)
	tw.tween_property(t.node, "position", at, 0.12)
