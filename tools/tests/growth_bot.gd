extends "res://tools/mp_bot.gd"
## Dev: how a settlement grows (tools/mplab.py --script tools/tests/growth_bot.gd).
## mp_bot's player, also alone (--scene res://scenes/levels/multiplayer.tscn),
## with a log of what held growth back:
##   --grow=bot      builds as mp_bot does (the default)
##   --grow=plan     a player who knows the game: beds and food a step ahead,
##                   three sites at once, more carpenters, storage early, and
##                   nothing within NEST_FAR of a nest (its guards kill by day)
##   --grow-army=n   trains up to n soldiers from day 2 on
##   --grow-safe     no Stingers (to see the economy alone)
## Lines "GROW {json}" every quarter of a day; "GROWN n day" at 10, 20 ...;
## "FELL"/"HUNGER" as they happen.

const NEST_FAR := 17.0

var _solo := false
var _q := -1
var _marks := [10, 20, 30, 40, 50, 60]
var _why := {} # what growth waited for -> game days, since the last line
var _why_band := {} # people (tens) -> the same, for good
var _hungry_days := 0.0
var _fell := {"hungry": 0, "other": 0}
var _was_tod := -1.0
var _flow := {}
var _most_guards := 0


func _process(d: float) -> void:
	if not _on:
		var l := get_tree().current_scene as MultiplayerLevel
		if l == null or l.neighbours == null:
			return
		if not Net.active() and not Net.running:
			_solo = true
			level = l
			_on = true
			_began = Time.get_ticks_msec()
			_war_at = 1e9
			if args.has("bot-speed"):
				level.set_game_speed(float(args["bot-speed"]))
			_hook()
		elif Net.running:
			super(d)
			if _on:
				_hook()
		return
	super(d)
	if _solo and float(args.get("bot-speed", "1")) > 8.0:
		Engine.time_scale = even_speed(float(args["bot-speed"]))
	if is_instance_valid(level) and not get_tree().paused:
		_watch()


## Steps no longer than those of 8x at 60 pictures a second, also when the
## computer is busy (the clock goes slower then, the game stays the same).
static func even_speed(most: float) -> float:
	return clampf(Engine.get_frames_per_second() * 8.0 / 60.0, 1.0, most)


func _hook() -> void:
	var v := level.map.villagers()
	v.fell.connect(func(_p: String, _at: Vector2) -> void: _fell["hungry" if v.hungry else "other"] += 1)
	v.hunger_changed.connect(func(on: bool) -> void: print("HUNGER %s day %.2f people %d" % [on, _days, v.population()]))
	level.map.economy.flowed.connect(func(r: String, n: int, act: String, site: bool) -> void:
		var k := "%s:%s" % [r, "site" if site else act if act != "" else "made"]
		_flow[k] = int(_flow.get(k, 0)) + n)


func _watch() -> void:
	var v := level.map.villagers()
	var tod: float = level.day_night.time_of_day
	var dd := fposmod(tod - _was_tod, 1.0) if _was_tod >= 0.0 else 0.0
	_was_tod = tod
	if dd > 0.5:
		dd = 0.0
	if args.has("grow-safe"):
		for m in level.map.monsters()._monsters.duplicate():
			if level.map.monsters().alive(m):
				level.map.monsters().spear(m, m.pos + Vector2(1, 0))
	if v.hungry:
		_hungry_days += dd
	var why := ""
	if v.free_beds() <= 0:
		why = "no_bed"
	elif v.hungry:
		why = "hungry"
	elif not v.well_fed():
		why = "food_below_3_days"
	elif tod < Villagers.WORK_START or tod > v.work_end:
		why = "night"
	else:
		why = "coming"
	_why[why] = float(_why.get(why, 0.0)) + dd
	var n := v.population()
	var band: Dictionary = _why_band.get_or_add(n / 10 * 10, {})
	band[why] = float(band.get(why, 0.0)) + dd
	_most_guards = maxi(_most_guards, v.guard_count())
	while not _marks.is_empty() and n >= _marks[0]:
		print("GROWN %d day %.2f" % [_marks[0], _days])
		_marks.pop_front()
	var q := int(_days * 4.0)
	if q != _q:
		_q = q
		var e := level.map.economy
		var built := {}
		for b: PlacedBuilding in level.map.village().buildings:
			built[b.def_id] = int(built.get(b.def_id, 0)) + 1
		var waits := {}
		for s: PlacedBuilding in level.construction.sites():
			waits[s.def_id] = int(waits.get(s.def_id, 0)) + 1
		print("GROW ", JSON.stringify({"day": snappedf(_days, 0.01), "people": n, "beds": v.housing(), "free": v.free_beds(),
			"guards": v.guard_count(), "food": e.amount("food"), "wood": e.amount("wood"), "reed": e.amount("reed"), "mud": e.amount("mud"),
			"tools": e.amount("tools"), "hungry_days": snappedf(_hungry_days, 0.01), "fell": _fell, "came": _born, "lost": _lost,
			"carps": v.carpenter_count(), "torches": v.torches_lit, "sites": waits, "built": built, "why": _why, "flow": _flow,
			"stingers": level.map.monsters().count(), "fps": Engine.get_frames_per_second(), "x": snappedf(Engine.time_scale, 0.1)}))
		_why = {}
		_flow = {}
		if args.has("bot-days") and _days >= float(args["bot-days"]) - 0.01:
			print("GROWTH_END ", JSON.stringify({"people": n, "band": _why_band, "hungry_days": _hungry_days, "fell": _fell, "built": built, "guards": _most_guards}))


func _settle() -> void:
	if args.get("grow", "bot") == "plan":
		await _settle_plan()
	else:
		await super()
	if args.has("grow-army") and _days > 1.5:
		_army(int(args["grow-army"]))


## Beds and food a step ahead of the people.
func _settle_plan() -> void:
	var map := level.map
	var v := map.villagers()
	var e := map.economy
	var n := v.population()
	var masters := maxi(v.carpenter_count(), 1)
	if _sites() >= 2 + masters:
		return
	var eaters := v.mouths()
	var beds := v.housing() + _sites("hut") * 6
	var want: Array[String] = []
	if _own("carpenter").is_empty():
		if _count("carpenter") == 0:
			await _try(["carpenter"])
		return
	# (What goods come from, first; two food makers from the start.)
	for b: String in ["woodcamp", "gatherers", "reedcamp", "digpit"]:
		if _count(b) == 0:
			want.append(b)
	var points := _count("gatherers") + _count("farm") * 2 + _count("fishers")
	var soon := maxi(eaters, mini(beds, eaters + 6)) # who will eat before long
	if points < ceili(soon / 5.0) + 1:
		want.append_array(["farm", "fishers", "gatherers"] if _count("farm") <= _count("fishers") else ["fishers", "farm", "gatherers"])
	if beds - n <= 5 and _sites("hut") < 2:
		want.append("hut")
	if _count("storage") < 1 + n / 14 and _t > 200.0:
		want.append("storage")
	if n >= 8 and _count("food_storage") < 1 + n / 25:
		want.append("food_storage")
	if n >= 10 and _count("reedcamp") < 2 or n >= 24 and _count("reedcamp") < 3:
		want.append("reedcamp")
	if n >= 14 and _count("woodcamp") < 2 or n >= 28 and _count("woodcamp") < 3:
		want.append("woodcamp")
	# (Another carpenter: one learns in the workshop, then has one of his own.)
	if n >= 9 and v.carpenter_count() < 1 + n / 12:
		for b: PlacedBuilding in _own("carpenter"):
			v.queue_apprentice(b)
	if v.carpenter_count() > _count("carpenter"):
		want.append("carpenter")
	if args.has("grow-army") and n >= 7 and _count("training_camp") == 0:
		want.append("training_camp")
	await _try(want)


func _try(want: Array) -> void:
	for b: String in want:
		if _t < float(_not_yet.get(b, 0.0)):
			continue
		if await _order(b):
			return
		_not_yet[b] = _t + 45.0


func _army(most: int) -> void:
	var v := level.map.villagers()
	var camps := _own("training_camp")
	if camps.is_empty() or v.guard_count() >= most + 2 or v.population() < 6:
		return
	for a: String in ["spear", "shield", "axe", "bow"]:
		if v._queued(camps[0], a) > 0:
			return
	v.queue_training(camps[0], 1, "spear")


func _near_nest(p: Vector2) -> bool:
	return level.map.nests().list().any(func(n: Nests.Nest) -> bool: return n.alive and n.pos.distance_to(p) < NEST_FAR)


## As mp_bot's, but away from the nests (--grow=plan), and among the pegs of a
## cell each one is tried.
func _order(b: String) -> bool:
	if args.get("grow", "bot") != "plan":
		return await super(b)
	for id in _near(4):
		if not level.zones.orderable(id) or (not Buildings.is_storage(b) and level.zones.ground_reason(id, b) != ""):
			continue
		await get_tree().process_frame
		if not is_instance_valid(level):
			return false
		var tries := 0
		for s: Vector3 in level.spots.free_spots(id):
			if not level.spots._offered(id, s) or _near_nest(Vector2(s.x, s.y)):
				continue
			for o: Dictionary in level.zones.options_at(id, s):
				if o.id == b and o.ok:
					var was := _sites()
					level.zones.plan(id, b, s)
					if _sites() > was:
						return true
			tries += 1
			if tries >= 3:
				break
	print("NO PLACE %s day %.2f people %d" % [b, _days, level.map.villagers().population()])
	return false
