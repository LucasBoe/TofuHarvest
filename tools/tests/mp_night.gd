extends Node
## Dev: nights in a game with others, measured (tools/mplab.py --script
## tools/tests/mp_night.gd -- --nt-nights=3 ...; also alone, with
## --scene res://scenes/levels/sandbox.tscn --players 1). Every machine sets up
## the same settlement and prints a line "NT {json}" at each dawn; the host
## also what its Stingers did, by whose home.
##   --nt-nights=n    quits after so many nights (3); the days are skipped
##   --nt-speed=n     the game's speed (1)
##   --nt-men=n       soldiers posted in the dark round the hall, made up and
##                    healed every evening (4); --nt-arm=spear
##   --nt-out=n       villagers kept out in the dark all night, likewise (0)
##   --nt-lord=out    the lord stands out in the dark too (else by his fire)
##   --nt-home        only what a settlement has by itself
##   --nt-look        a line "NL" every 2 real s: all Stingers here, for
##                    comparing the machines (tools/tests/mp_night.py)
##   --nt-quit=s      goes s real seconds into the first night (a player's own
##                    argument: --p1 "--nt-quit=20"); --nt-kill=s: crashes
##   --nt-freeze=s,n  stands still from s real seconds into it for n s
##   --nt-nest        (a player's own) his men go for the nest nearest to player
##                    2's home, six of them put down beside it
##   --nt-light       once a night, in the dark: the people the Stingers know of, by whose
##                    they are, and which light guards each (told by all)
##   --nt-cmd="s:console command;s:..." says that in the console then

var args := Level.user_args()
var level: Chapter1
var mon: Monsters
var _on := false
var _began := 0
var _clock := 0.0
var _night := false
var _nights := 0
var _night_at := 0 # ms
var _spots: Array[Vector2] = []
var _out: Array = [] # [Worker, place]
var _now := {} # this night's numbers
var _all := {}
var _states := {} # monster id -> last state
var _carried := {}
var _dived := {} # monster id -> whose people it dived at last
var _look_at := 0
var _looked := 0.0
var _done := {}
var _stands := [] # this frame's own stings, for the pile-up
var _frame_stings := 0
var _mine := 0 # our slot (also once the others are gone)


func _ready() -> void:
	process_mode = PROCESS_MODE_ALWAYS
	process_priority = -5


func _process(d: float) -> void:
	if not _on:
		var l := get_tree().current_scene as Chapter1
		if l == null or l.day_night == null or l.map == null or l.world_input == null or (l is MultiplayerLevel and Net.active() and not Net.running):
			return
		level = l
		_on = true
		_began = Time.get_ticks_msec()
		_begin.call_deferred()
		return
	if not is_instance_valid(level):
		_on = false # (another level loaded: the console's reload)
		_night = false
		mon = null
		_spots.clear()
		_out.clear()
		return
	if mon == null:
		return
	_clock += d
	if _frame_stings > 0:
		_now.pile = maxi(int(_now.get("pile", 0)), _frame_stings)
		_frame_stings = 0
	var t: float = level.day_night.time_of_day
	var night := t >= 0.68 or t < 0.32
	for w: Array in _out:
		_keep_out(w)
	if night and not _night:
		_night = true
		_night_at = Time.get_ticks_msec()
		_evening()
	elif not night and _night:
		_night = false
		_dawn()
	if not night and _boss() and _nights > 0 and t > 0.33 and t < 0.6 and not args.has("nt-days"):
		level.day_night.time_of_day = 0.665
	if _night:
		_watch(d)
		_deeds((Time.get_ticks_msec() - _night_at) / 1000.0)
	if args.has("nt-look") and Time.get_ticks_msec() >= _look_at:
		_look_at = Time.get_ticks_msec() + 2000 - Time.get_ticks_msec() % 100
		_look()


func _boss() -> bool:
	return not Net.active() or Net.hosting()


func _slot() -> int:
	return _mine


func _begin() -> void:
	level.process_priority = -10
	_mine = maxi(Net.my_slot, 0)
	mon = level.map.monsters()
	mon.stung.connect(func(who: Object, damage: float) -> void:
		if not who is Monsters.RemotePerson:
			_stung(who, damage))
	mon.asked.connect(func(what: StringName, _d: Array) -> void: _add("asked_%s" % what))
	mon.shrieked.connect(func(_p: Vector2) -> void: _add("shrieks"))
	mon.damaged.connect(func(_p: Vector2) -> void: _add("cries"))
	Net.told.connect(func(_s: int, kind: StringName, data: Array) -> void:
		if kind == &"stung":
			var nb: Neighbours = level.get("neighbours")
			_stung(level.player if data[0] == 0 else nb._by_id.get(data[0]), data[1])
		elif kind == &"spear":
			_add("told_spear"))
	level.map.nests().destroyed.connect(func(n: Nests.Nest) -> void: _event("nest_gone", level.map.nests().list().find(n)))
	Net.closed.connect(func(why: String) -> void: _event("closed", why))
	Net.left.connect(func(s: int, _w: String) -> void: _event("left", s))
	level.map.villagers().fell.connect(func(_n: String, _p: Vector2) -> void: _add("folk_down"))
	level.map.spearmen().felled.connect(func(_i: int) -> void: _add("men_down"))
	level.player.fell.connect(func() -> void: _add("lord_down"))
	if _boss():
		level.set_game_speed(float(args.get("nt-speed", "1")))
		level.day_night.time_of_day = 0.665
	if not args.has("nt-home"):
		_choose_spots(maxi(int(args.get("nt-men", "4")), 0) + maxi(int(args.get("nt-out", "0")), 0))
	_event("begin", {"nests": level.map.nests().list().size(), "home": str(level.map.village().center.snappedf(0.1)),
		"night_count": mon._night_count(), "spots": _spots.map(func(q: Vector2) -> int: return roundi(q.distance_to(level.map.village().center))), "seed": level.map.settings.world_seed,
		"swamp_near": _swamp_near()})


## How many swamp cells lie within 45 m of home, and how far the nearest nest is.
func _swamp_near() -> Array:
	var at := level.map.village().center
	var n := 0
	for c in level.map.generator.cells:
		if c.terrain == Cell.Terrain.SWAMP and c.centroid.distance_to(at) < 45.0:
			n += 1
	var nest := level.map.nests().nearest(at)
	return [n, roundi(nest.pos.distance_to(at)) if nest else -1]


## Places on dry ground out of any fire's light and no nest's guards near, all
## round the hall: the nearest from 17 m off, roughly each way.
func _choose_spots(n: int) -> void:
	var gen := level.map.generator
	var at := level.map.village().center
	for i in n:
		var found := false
		for r in range(17, 46): # (as near as there is room: alike for every player)
			for k in 40:
				var turn := (k + 1) / 2 * 0.15 * (1.0 if k % 2 else -1.0)
				var p := level.map.player_paths.walkable_position(at + Vector2.from_angle(TAU * i / n + turn) * r)
				var c := gen.cells[gen.cell_at(p)]
				var nest := level.map.nests().nearest(p)
				if c.playable and c.heat == FireHeat.Level.COLD and c.terrain != Cell.Terrain.SWAMP and p.distance_to(at) > 15.0 \
						and (nest == null or nest.pos.distance_to(p) > Monsters.GUARD_LEASH + 3.0) \
						and _spots.all(func(q: Vector2) -> bool: return q.distance_to(p) > 4.0):
					_spots.append(p)
					found = true
					break
			if found:
				break


func _evening() -> void:
	_now = {}
	_states.clear()
	var sp := level.map.spearmen()
	if args.has("nt-home"):
		return
	var many := int(args.get("nt-men", "4"))
	for i in mini(many, _spots.size()):
		var s: Spearmen.Spearman = null
		for k in sp.count():
			if sp.man(k).name == "nt%d" % i:
				s = sp.man(k)
		if s == null:
			s = sp.post(_spots[i], String(args.get("nt-arm", "spear")))
			s.name = "nt%d" % i
		s.health = s.max_health
	var v := level.map.villagers()
	_out = _out.filter(func(w: Array) -> bool: return v.has_worker(w[0]) and not v._held_up(w[0]))
	for i in range(many, _spots.size()):
		if not _out.any(func(w: Array) -> bool: return w[1] == _spots[i]):
			v.dev_spawn(_spots[i])
			var w: Villagers.Worker = v._workers.back()
			_out.append([w, _spots[i]])
	for w: Array in _out:
		w[0].health = Villagers.MAX_HEALTH
	if args.get("nt-lord", "") == "out" and not _spots.is_empty():
		var at: Vector2 = level.map.village().center
		level.player.teleport(level.map.player_paths.walkable_position(at + (_spots[0] - at) * 1.25))
	level.player.health = PlayerRider.MAX_HEALTH


## A villager who stays where he is whatever the hour (his day's round would
## take him home).
func _keep_out(o: Array) -> void:
	var w: Villagers.Worker = o[0]
	var v := level.map.villagers()
	if not v.has_worker(w) or v._held_up(w):
		return
	w.state = Villagers.St.STORY
	w.path = PackedVector2Array()
	w.path_i = 0
	w.site = null
	w.sprite.visible = true
	v._place(w, o[1])


func _stung(who: Object, damage: float) -> void:
	_frame_stings += 1
	_add("stings")
	_add("harm", damage)
	_add("on_lord" if who == level.player else "on_man" if who is Spearmen.Spearman else "on_folk" if who is Villagers.Worker else "on_nobody")


## Everyone the Stingers here know of: slot -> [[kind, crowd, reach, in the
## fire's light, how far from that light, taken for in the dark]...], the lights they mind.
func _lights() -> void:
	var out := {}
	mon._torches = mon.lights.call()
	var people: Dictionary = mon.prey.call()
	for who: Object in people:
		var g := mon._guard(people[who])
		var kind := "lord" if Monsters._is_lord(who) else "man" if Monsters._is_soldier(who) else "folk"
		var rows: Array = out.get_or_add(_slot_of(who), [])
		rows.append([kind, int(g.x), snappedf(g.w, 0.1), int(mon._fire_lit(people[who])), snappedf(people[who].distance_to(Vector2(g.y, g.z)), 0.1),
			int(mon._repel(people[who]) == Vector2.ZERO)])
	_event("people", {"mirror": mon.mirror, "by": out, "torches": mon._torches.size(),
		"fires": level.map.village().starts.map(func(st: Dictionary) -> bool: return mon._fire_lit(st.fire))})


func _go_for_nest() -> void:
	var starts := level.map.village().starts
	var n := level.map.nests().nearest(starts[mini(1, starts.size() - 1)].center)
	if n == null:
		return
	var sp := level.map.spearmen()
	for i in 6:
		var s := sp.post(level.map.player_paths.walkable_position(n.pos + Vector2.from_angle(i + _slot() * 0.5) * 4.0), "spear")
		sp.assign(range(sp.count()).filter(func(k: int) -> bool: return sp.man(k) == s)[0], n)
	_event("nest", {"which": level.map.nests().list().find(n), "health": n.health})


func _add(what: String, n := 1.0) -> void:
	_now[what] = float(_now.get(what, 0.0)) + n
	_all[what] = float(_all.get(what, 0.0)) + n


func _slot_of(who: Object) -> int:
	return (who as Monsters.RemotePerson).slot if who is Monsters.RemotePerson else _slot()


## What the Stingers do: how many are out, dives by whom they go for, how long
## they are about whose home (Stinger seconds within 32 m), those bursting.
func _watch(d: float) -> void:
	_looked += d
	var n := 0
	var ids := {}
	for m in mon._monsters:
		ids[m.id] = true
		if ids.size() > 400:
			break
		if m.state == Monsters.St.HIDDEN:
			_states[m.id] = m.state
			continue
		n += int(m.guards == null)
		var was: int = _states.get(m.id, -1)
		if m.state != was:
			if m.state == Monsters.St.DIE:
				_add("bursts")
			if m.state == Monsters.St.ATTACK and m.victim != null:
				_add(("guard_dives_%d" if m.guards else "dives_%d") % _slot_of(m.victim))
				_add("kind_%d_%s_%s" % [_slot_of(m.victim), "lord" if Monsters._is_lord(m.victim) else "man" if Monsters._is_soldier(m.victim)
					else "folk" if not m.victim is Villagers.Worker or _out.any(func(w: Array) -> bool: return w[0] == m.victim) else "other",
					"brave" if m.brave else "guard" if m.guards else "dark"])
			elif was == Monsters.St.ATTACK and _dived.has(m.id):
				# (how it ended: on whom, stung or not, what it does now)
				_add("end_%d_%s_%s" % [_dived[m.id], "stung" if m.struck else "no", Monsters.St.keys()[m.state]])
			if m.state == Monsters.St.ATTACK and m.victim != null:
				_dived[m.id] = _slot_of(m.victim)
			_states[m.id] = m.state
	for w: Villagers.Worker in level.map.villagers()._workers:
		if w.state == Villagers.St.CARRIED and not _carried.has(w):
			_add("carried_home")
		_carried.erase(w)
		if w.state == Villagers.St.CARRIED:
			_carried[w] = true
	_now.most = maxi(int(_now.get("most", 0)), n)
	if _looked >= 0.5:
		var starts := level.map.village().starts
		for m in mon._monsters:
			if m.state == Monsters.St.HIDDEN or m.guards:
				continue # (a joined player does not know the guards: the host's numbers count)
			if starts.is_empty() and m.pos.distance_to(level.map.village().center) < 32.0:
				_add("near_0", _looked)
			for k in starts.size():
				if m.pos.distance_to(starts[k].center) < 32.0:
					_add("near_%d" % k, _looked)
		_looked = 0.0


func _dawn() -> void:
	_nights += 1
	var sp := level.map.spearmen()
	_now.men = range(sp.count()).filter(func(i: int) -> bool: return String(sp.man(i).name).begins_with("nt")).size()
	_now.left_out = mon.count()
	_now.folk = level.map.villagers().villager_count()
	_now.real_s = snappedf((Time.get_ticks_msec() - _night_at) / 1000.0, 0.1)
	for k: String in _now:
		if _now[k] is float:
			_now[k] = snappedf(_now[k], 0.1)
	print("NT ", JSON.stringify({"slot": _slot(), "night": _nights, "boss": _boss()}.merged(_now)))
	if _nights >= int(args.get("nt-nights", "3")):
		_event("end", _all)
		if not _boss() or not Net.active():
			get_tree().quit()
		else:
			await get_tree().create_timer(2.0, true, false, true).timeout
			get_tree().quit()


func _event(what: String, data: Variant = null) -> void:
	print("NE ", JSON.stringify({"slot": _slot(), "t": snappedf(Time.get_unix_time_from_system(), 0.01), "what": what, "data": data,
		"tod": snappedf(level.day_night.time_of_day, 0.001), "out": mon.count() if mon else 0}))


func _look() -> void:
	var rows := []
	for m in mon._monsters:
		if m.state != Monsters.St.HIDDEN:
			var at := m.goal if mon.mirror else m.pos
			rows.append([m.id, m.state, snappedf(at.x, 0.01), snappedf(at.y, 0.01), int(m.root.visible), int(m.guards != null)])
	print("NL ", JSON.stringify({"slot": _slot(), "t": snappedf(Time.get_unix_time_from_system(), 0.001), "tod": snappedf(level.day_night.time_of_day, 0.0001),
		"mirror": mon.mirror, "n": rows, "nests": level.map.nests().list().map(func(x: Nests.Nest) -> int: return roundi(x.health) if x.alive else -1)}))


func _deeds(t: float) -> void:
	for how: String in ["quit", "kill", "freeze"]:
		var a := String(args.get("nt-" + how, ""))
		if a == "" or _done.has(how) or _nights > 0 or t < float(a.get_slice(",", 0)):
			continue
		_done[how] = true
		_event(how)
		match how:
			"quit":
				get_tree().quit()
			"kill":
				OS.execute("/bin/kill", ["-9", str(OS.get_process_id())])
			"freeze":
				OS.create_process("/bin/sh", ["-c", "sleep 0.3; kill -STOP %d; sleep %s; kill -CONT %d" % [OS.get_process_id(), a.get_slice(",", 1), OS.get_process_id()]])
	if args.has("nt-light") and not _done.has(_nights) and (level.day_night.time_of_day > 0.8 or level.day_night.time_of_day < 0.2):
		_done[_nights] = true
		_lights()
	if args.has("nt-nest") and not _done.has("nest") and t > 5.0:
		_done.nest = true
		_go_for_nest()
	for c: String in String(args.get("nt-cmd", "")).split(";", false):
		if not _done.has(c) and t >= float(c.get_slice(":", 0)):
			_done[c] = true
			var con := get_node("/root/Console")
			_event("cmd", c)
			con.call("run", c.substr(c.find(":") + 1))
