extends Node
## Dev: who is stung where, by day and by night, in a game that plays itself
## (tools/mp_bot.gd's players: its options hold too). Every machine tells of
## its own people only:
##   tools/mplab.py --players 2 --script tools/tests/mp_day.gd --grep '^D[SFE]'
##       -- --bot=peace --bot-speed=4 --bot-days=8
## "DB": the start (home, its nearest nests). "DS": a sting: who, at what work,
## how far from home and from the nearest nest, how many of his were near.
## "DF": one of them fell. "DE {json}" on leaving: the sums, and how much time
## (in people x days) was spent within a nest's guards' reach.

var level: MultiplayerLevel
var _sum := {}
var _left := 0.0
var _days := 0.0
var _tod := -1.0
var _mine := 0


func _ready() -> void:
	add_child(load("res://tools/mp_bot.gd").new())
	tree_exiting.connect(_end)


func _process(d: float) -> void:
	if level == null:
		var l := get_tree().current_scene as MultiplayerLevel
		if l == null or not Net.running or l.neighbours == null:
			return
		level = l
		_begin()
		return
	if not is_instance_valid(level):
		return
	var tod: float = level.day_night.time_of_day
	var step := wrapf(tod - _tod, -0.5, 0.5) if _tod >= 0.0 else 0.0
	_tod = tod
	_days += step
	# How long people are within reach of a nest's guards.
	var when := _when()
	for w: Villagers.Worker in level.map.villagers()._workers:
		_add("folk_days_%s" % when, step)
		var n := level.map.nests().nearest(w.pos)
		if n and n.pos.distance_to(w.pos) < Monsters.GUARD_LEASH and w.sprite.visible:
			_add("by_nest_days_%s" % when, step)
	_left -= d
	if _left <= 0.0:
		_left = 60.0
		_say("DE")


func _begin() -> void:
	_mine = Net.my_slot
	var map := level.map
	var home: Vector2 = map.village().center
	var far := map.nests().list().map(func(n: Nests.Nest) -> float: return snappedf(n.pos.distance_to(home), 0.1))
	far.sort()
	print("DB slot %d home %s nests %s" % [_mine, home.snappedf(0.1), far.slice(0, 4)])
	map.monsters().stung.connect(func(who: Object, damage: float) -> void:
		if not who is Monsters.RemotePerson:
			_stung(who, damage))
	Net.told.connect(func(_s: int, kind: StringName, data: Array) -> void:
		if kind == &"stung":
			_stung(level.player if data[0] == 0 else level.neighbours._by_id.get(data[0]), data[1]))
	map.villagers().fell.connect(func(who: String, at: Vector2) -> void: _fell(who, at))
	map.villagers().hunger_changed.connect(func(on: bool) -> void: print("DH slot %d day %.2f hungry %s" % [_mine, _days, on]))


func _when() -> String:
	return "night" if level.map.monsters()._out() else "day"


func _where(at: Vector2) -> String:
	var n := level.map.nests().nearest(at)
	return "at %s, %.1f from home, %.1f from nest %d" % [at.snappedf(0.1), at.distance_to(level.map.village().center),
		at.distance_to(n.pos) if n else -1.0, level.map.nests().list().find(n)]


func _stung(who: Object, damage: float) -> void:
	var at := Vector2.INF
	var what := "?"
	if who is Villagers.Worker:
		var w := who as Villagers.Worker
		at = w.pos
		what = "%s of %s" % [Villagers.St.keys()[w.state], w.workplace.def_id if w.workplace else "nothing"]
	elif who is Spearmen.Spearman:
		at = (who as Spearmen.Spearman).pos
		what = "soldier"
	elif who == level.player:
		at = Vector2(level.player.position.x, level.player.position.z)
		what = "lord"
	var when := _when()
	_add("stings_%s" % when)
	_add("harm_%s" % when, damage)
	if damage >= Monsters.DEFEND_STING:
		_add("guards_%s" % when)
	print("DS slot %d day %.2f %s %.0f harm, %s %s" % [_mine, _days, when, damage, what, _where(at) if at != Vector2.INF else ""])


func _fell(who: String, at: Vector2) -> void:
	_add("fell_%s" % _when())
	print("DF slot %d day %.2f %s %s %s" % [_mine, _days, _when(), who, _where(at)])


func _add(key: String, n := 1.0) -> void:
	_sum[key] = _sum.get(key, 0.0) + n


func _end() -> void:
	if is_instance_valid(level):
		_say("DE")


func _say(tag: String) -> void:
	var out := {"slot": _mine, "days": snappedf(_days, 0.01), "folk": level.map.villagers().villager_count()}
	for k: String in _sum:
		out[k] = snappedf(_sum[k], 0.01)
	print(tag, " ", JSON.stringify(out, "", true))
