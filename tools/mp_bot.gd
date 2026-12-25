extends Node
## Dev: a player who plays by itself, for long test games
## (tools/mplab.py --script tools/mp_bot.gd -- --bot=war ...). It builds as a
## player would - on the pegs and with the choices the ring offers - what its
## people lack: food, beds, reed, mud, wood, a training camp, a palisade; and
##   --bot=peace   lives in peace, brings the others gifts
##   --bot=war     trains soldiers and goes for the others now and then: their
##                 soldiers first, then their hall, by hand or with a ram
##   --bot=idle    does nothing (people only)
##   --bot-speed=n the game's speed, set by the host (1)
##   --bot-days=n  quits after so many in-game days
##   --bot-cheer   goods for free now and then: a rich settlement, soon big
## Every --bot-every (20) real seconds a line "BOT {json}": how things stand.

const THINK := 6.0 # game seconds
const ARMS := ["spear", "shield", "axe", "spear", "bow"]

var level: MultiplayerLevel
var args := Level.user_args()
var how: String = args.get("bot", "peace")
var _on := false
var _t := 0.0 # game seconds
var _days := 0.0
var _tod := -1.0
var _think := 0.0
var _said := 0
var _began := 0
var _not_yet := {} # building -> game second to try again
var _war_at := 0.0
var _enemy := -1
var _raids := 0
var _gifts := 0
var _slowest := 0.0
var _frames := 0
var _born := 0
var _lost := 0
var _people := -1
var _trained := 0
var _soldiers := -1
var _men_lost := 0


func _ready() -> void:
	process_mode = PROCESS_MODE_ALWAYS


func _process(d: float) -> void:
	if not _on:
		var l := get_tree().current_scene as MultiplayerLevel
		if l == null or not Net.running or l.neighbours == null:
			return
		level = l
		_on = true
		_began = Time.get_ticks_msec()
		_war_at = 240.0 * float(args.get("bot-war-day", "2.0"))
		if Net.hosting() and args.has("bot-speed"):
			level.set_game_speed(float(args["bot-speed"]))
		level.map.villagers().trained.connect(func(_who: String, _at: Vector2, _camp: PlacedBuilding, _arm: String) -> void:
			_trained += 1
			_lost -= 1) # (a soldier now, not lost)
	if not is_instance_valid(level) or get_tree().paused:
		return
	_t += d
	_frames += 1
	_slowest = maxf(_slowest, Performance.get_monitor(Performance.TIME_PROCESS))
	var tod: float = level.day_night.time_of_day
	if _tod >= 0.0:
		var step := wrapf(tod - _tod, -0.5, 0.5)
		_days += step
	_tod = tod
	var n: int = level.map.villagers().villager_count()
	if _people >= 0:
		_born += maxi(n - _people, 0)
		_lost += maxi(_people - n, 0)
	_people = n
	var sp := level.map.spearmen()
	if _soldiers >= 0 and sp.count() < _soldiers:
		_men_lost += _soldiers - sp.count()
		var at_us: int = level.neighbours._others().reduce(func(n: int, a: Variant) -> int: return n + level.neighbours.attackers(a.slot), 0)
		print("MEN LOST %d (%d left), day %.2f, time %.2f, %d attackers" % [_soldiers - sp.count(), sp.count(), _days, tod, at_us])
	_soldiers = sp.count()
	if _t > _think and how != "idle" and not _busy:
		_think = _t + THINK
		_plan()
		if how == "war":
			_fight()
		elif int(_days) > _gifts and tod > 0.35 and tod < 0.6:
			_gifts += 1
			_gift()
	var now := Time.get_ticks_msec()
	if now > _said:
		_said = now + int(float(args.get("bot-every", "20")) * 1000.0)
		_tell()
	if args.has("bot-days") and _days >= float(args["bot-days"]):
		_tell()
		print("BOT done")
		get_tree().quit()


# --- building -----------------------------------------------------------

var _busy := false


func _plan() -> void:
	_busy = true
	await _settle()
	_busy = false


func _own(def: String) -> Array:
	return level.map.village().buildings.filter(func(b: PlacedBuilding) -> bool: return b.def_id == def)


func _sites(def := "") -> int:
	return level.construction.sites().filter(func(b: PlacedBuilding) -> bool: return def == "" or b.def_id == def).size()


func _count(def: String) -> int:
	return _own(def).size() + _sites(def)


func _settle() -> void:
	var map := level.map
	var v := map.villagers()
	var e := map.economy
	if args.has("bot-cheer"):
		for res: String in ["wood", "reed", "mud", "food"]:
			if e.amount(res) < 40:
				var t := map.settlements[0]
				t.storage.deposit(res, 20, t.spawn_pos)
	if _sites() >= 2:
		return
	var n := v.population()
	var beds := v.housing()
	var want: Array[String] = []
	var no_shop := _own("carpenter").is_empty()
	var makers := _count("gatherers") + _count("farm") * 2 + _count("fishers")
	if _count("woodcamp") == 0:
		want.append("woodcamp")
	if _count("gatherers") == 0:
		want.append("gatherers")
	if _count("reedcamp") == 0:
		want.append("reedcamp")
	if _count("digpit") == 0:
		want.append("digpit")
	if makers < ceili((n + v.guard_count()) / 5.0):
		want.append_array(["farm", "fishers", "gatherers"] if _count("farm") <= _count("fishers") else ["fishers", "farm", "gatherers"])
	if beds - n <= 2 and _sites("hut") == 0:
		want.append("hut")
	if _count("storage") == 0 or (_t > 900.0 and _count("storage") < 1 + n / 15):
		want.append("storage")
	if n >= 8 and _count("food_storage") == 0:
		want.append("food_storage")
	if how == "war" and n >= 7 and _count("training_camp") == 0:
		want.push_front("training_camp")
	if n >= 14 and _count("woodcamp") < 2:
		want.append("woodcamp")
	if n >= 14 and _count("reedcamp") < 2:
		want.append("reedcamp")
	if n >= 20 and _count("carpenter") < 2:
		want.append("carpenter")
	if no_shop:
		want = ["carpenter"]
		if _count("carpenter") > 0:
			return
	for b in want:
		if _t < float(_not_yet.get(b, 0.0)):
			continue
		if await _order(b):
			return
		_not_yet[b] = _t + 60.0
	if n >= 10 and map.palisades().cells().filter(func(id: int) -> bool: return int(map.palisades()._cells[id]) >= 0).is_empty() \
			and _t > float(_not_yet.get("walls", 0.0)):
		_not_yet["walls"] = _t + 200.0
		level.zones.plan(map.village().hearth_cell, Zones.PALISADE)


## The cells by how far they are from home (in steps).
func _near(steps: int) -> Array[int]:
	var gen := level.map.generator
	var out: Array[int] = [level.map.village().hearth_cell]
	var from := 0
	for k in steps:
		var to := out.size()
		for i in range(from, to):
			for id: int in gen.cells[out[i]].neighbors:
				if not out.has(id):
					out.append(id)
		from = to
	return out


## As a player: a peg that is offered, a choice of its ring that is open.
## (A cell a frame: working out its pegs takes a while the first time.)
func _order(b: String) -> bool:
	for id in _near(4):
		if not level.zones.orderable(id) or (not Buildings.is_storage(b) and level.zones.ground_reason(id, b) != ""):
			continue
		await get_tree().process_frame
		if not is_instance_valid(level):
			return false
		for s: Vector3 in level.spots.free_spots(id):
			if not level.spots._offered(id, s):
				continue
			for o: Dictionary in level.zones.options_at(id, s):
				if o.id == b and o.ok:
					var was := _sites()
					level.zones.plan(id, b, s)
					if _sites() > was:
						return true
			break # (the ring is alike at every peg of a cell, nearly)
	return false


# --- the others ---------------------------------------------------------

func _others() -> Array:
	return range(Net.starts).filter(func(s: int) -> bool: return s != Net.my_slot and Net.players.has(s))


func _hall(slot: int) -> PlacedBuilding:
	return level.map.village().starts[slot].buildings[0]


func _gift() -> void:
	var to := _others()
	if to.is_empty() or level.player.is_moving() or level.map.economy.amount("wood") < 20:
		return
	var slot: int = to[_gifts % to.size()]
	var lord := level.player
	if lord.carried() == 0 and level.map.villagers()._take_one("wood", level.map.village().center, ""):
		lord.carry("wood", 1)
	lord.walk_to(Storage.door(_hall(slot)))
	level.neighbours._errand = {"slot": slot, "wb": _hall(slot)}
	level.neighbours._orders = lord.walk_orders


func _men() -> Array:
	var sp := level.map.spearmen()
	return range(sp.count()).filter(func(i: int) -> bool:
		return not sp.man(i).companion and not sp.man(i).down and sp.man(i).haul == null)


func _fight() -> void:
	var map := level.map
	var v := map.villagers()
	var sp := map.spearmen()
	var home: Vector2 = map.village().center
	var camps := _own("training_camp")
	if not camps.is_empty() and v.population() >= 8 and v.guard_count() < 3 + v.population() / 3:
		var busy := 0
		for a: String in ["spear", "shield", "axe", "bow"]:
			busy += v._queued(camps[0], a)
		if busy == 0:
			v.queue_training(camps[0], 1, ARMS[v.guard_count() % ARMS.size()])
			if v._queued(camps[0], "spear") == 0:
				v.queue_training(camps[0], 1, "spear")
		# (Recruits drill only while a veteran of their arm stands at the camp.)
		var all := range(sp.count())
		if not all.any(func(i: int) -> bool: return sp.man(i).charge == camps[0] and not sp.man(i).down):
			for i: int in all:
				if sp.man(i).companion and sp.man(i).veteran and not sp.man(i).down:
					sp.assign(i, camps[0], true)
					break
	var men := _men()
	if _enemy >= 0 and (men.size() < 2 or not Net.players.has(_enemy) or _t > _war_at + 240.0):
		_enemy = -1 # (enough: home)
		_war_at = _t + 240.0 * 1.5
		if not men.is_empty():
			sp.send(men, home + Vector2(6, 0))
		return
	if _enemy < 0:
		var to := _others()
		var tod: float = level.day_night.time_of_day
		if _t < _war_at or men.size() < 4 or to.is_empty() or tod < 0.24 or tod > 0.42:
			return # (out in the morning, not into the night)
		_enemy = to[_raids % to.size()]
		_raids += 1
		_war_at = _t
		sp.send(men, _hall(_enemy).node.position.x * Vector2.RIGHT + _hall(_enemy).node.position.z * Vector2.DOWN)
		return
	var hall := _hall(_enemy)
	var there := Vector2(hall.node.position.x, hall.node.position.z)
	var foes := level.outlaws._all.filter(func(o: Outlaws.Outlaw) -> bool:
		return o.far and o.slot == _enemy and o.soldier and level.outlaws.targetable(o) and o.pos.distance_to(there) < 25.0)
	var close := men.filter(func(i: int) -> bool: return sp.man(i).pos.distance_to(there) < 30.0)
	if close.is_empty():
		if men.all(func(i: int) -> bool: return sp.man(i).prey == null and sp.man(i).pos.distance_to(home) < 12.0):
			sp.send(men, there)
		return
	var idle := close.filter(func(i: int) -> bool: return sp.man(i).prey == null and sp.man(i).work == null)
	if idle.is_empty():
		return
	if not foes.is_empty():
		for k in idle.size():
			sp.attack(idle[k], foes[k % foes.size()])
	elif not map.damage.broken(hall):
		sp.batter(idle, hall)
	else:
		_enemy = -1
		_war_at = _t + 240.0 * 1.5
		sp.send(men, home + Vector2(6, 0))


# --- how it stands ------------------------------------------------------

func _tell() -> void:
	var map := level.map
	var v := map.villagers()
	var e := map.economy
	var built := {}
	for b: PlacedBuilding in map.village().buildings:
		built[b.def_id] = int(built.get(b.def_id, 0)) + 1
	var seen := []
	for a in level.neighbours._others():
		seen.append({"slot": a.slot, "figures": a.puppets.size(), "sites": a.mirrors.size(),
			"done": a.mirrors.values().filter(func(m: Neighbours.Mirror) -> bool: return m.done).size(),
			"attackers": level.neighbours.attackers(a.slot), "hall_harm": snappedf(map.damage.hurt(_hall(a.slot)), 0.01)})
	print("BOT ", JSON.stringify({"who": Net.my_name, "slot": Net.my_slot, "real": (Time.get_ticks_msec() - _began) / 1000,
		"day": snappedf(_days, 0.01), "tod": snappedf(level.day_night.time_of_day, 0.003), "speed": Engine.time_scale,
		"fps": Engine.get_frames_per_second(), "slowest_ms": snappedf(_slowest * 1000.0, 0.1),
		"people": v.population(), "beds": v.housing(), "soldiers": v.guard_count(), "came": _born, "lost": _lost, "trained": _trained, "men_lost": _men_lost, "hungry": v.hungry,
		"food": e.amount("food"), "wood": e.amount("wood"), "reed": e.amount("reed"), "mud": e.amount("mud"), "tools": e.amount("tools"),
		"built": built, "sites": _sites(), "lord": roundi(level.player.health), "raids": _raids,
		"stingers": map.monsters().count(), "seen": seen,
		"nodes": int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT)), "objects": int(Performance.get_monitor(Performance.OBJECT_COUNT)),
		"orphans": int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT)),
		"mem_mb": roundi(Performance.get_monitor(Performance.MEMORY_STATIC) / 1048576.0)}))
	_slowest = 0.0
