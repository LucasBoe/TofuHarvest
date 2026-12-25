extends Node
## Dev: a map played alone, watched for errors and for people coming (also in
## versions before multiplayer: loaded by --net-script, or as an autoload).
##   tools/mplab.py --players 1 --time 100 --fps 120 --scene res://scenes/levels/sandbox.tscn
##       --script tools/tests/sp_test.gd -- --sp-speed=16
## --sp-settle: lays out huts, food makers and the rest near the fire, as far
##   as the map's ring offers them; --sp-days=n: quits after so many days;
## --sp-kept: arrivals on, a hut, three beds kept: nobody takes those.
## --no-guards: the nests keep their guards in; also on multiplayer.tscn (alone).
## "NESTS": how far they are from home; "FELL_AT": where someone fell.
## A line "SP {json}" every half day (or 15 s, while the clock stands).

const WANT := ["carpenter", "woodcamp", "gatherers", "reedcamp", "digpit", "farm", "hut", "fishers", "storage", "hut", "food_storage", "gatherers", "hut", "farm", "hut", "hut", "fishers", "hut"]

var args := {}
var level: Node
var _days := 0.0
var _tod := -1.0
var _half := -1
var _said := 0
var _think := 0.0
var _t := 0.0
var _busy := false
var _began := 0
var _came := 0
var _lost := 0
var _people := -1
var _most := {}
var _kept_done := false
var _hooked := false


func _ready() -> void:
	process_mode = PROCESS_MODE_ALWAYS
	for a in OS.get_cmdline_user_args():
		var kv := a.trim_prefix("--").split("=", true, 1)
		args[kv[0]] = kv[1] if kv.size() > 1 else ""


func _process(d: float) -> void:
	if level == null:
		var l := get_tree().current_scene
		if l == null or not ("day_night" in l) and not l.name.to_lower().contains("prologue"):
			return
		level = l
		_began = Time.get_ticks_msec()
		print("SP level %s after %.1f s" % [l.name, _began / 1000.0])
		return
	if not is_instance_valid(level):
		print("SP the level is gone")
		get_tree().quit()
		return
	var now := Time.get_ticks_msec()
	if now - _began > 2000 and Engine.time_scale > 0.0 and args.has("sp-speed"):
		# (Steps no longer than those of 8x at 60 pictures a second.)
		Engine.time_scale = clampf(Engine.get_frames_per_second() * 8.0 / 60.0, 1.0, float(args["sp-speed"]))
	_t += d
	var dn: Node = level.get("day_night")
	if dn == null:
		if now > _said:
			_said = now + 15000
			print("SP {\"real\": %d, \"nodes\": %d}" % [(now - _began) / 1000, int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT))])
		return
	if _tod >= 0.0:
		_days += wrapf(dn.time_of_day - _tod, -0.5, 0.5)
	_tod = dn.time_of_day
	var v: Object = level.map.villagers() if level.get("map") else null
	if v == null:
		return
	if not _hooked and now - _began > 3000:
		_hook(v)
	var n: int = v.villager_count()
	if _people >= 0:
		_came += maxi(n - _people, 0)
		_lost += maxi(_people - n, 0)
	_people = n
	if args.has("sp-kept") and not _kept_done and now - _began > 5000:
		_kept()
	if args.has("sp-settle") and _t > _think and not _busy and now - _began > 4000:
		_think = _t + 8.0
		_settle()
	var half := int(_days * 2.0)
	if half != _half or now > _said:
		_half = half
		_said = now + 15000
		var e: Object = level.map.economy
		print("SP ", JSON.stringify({"real": (now - _began) / 1000, "day": snappedf(_days, 0.01), "people": n, "beds": v.housing(), "free": v.free_beds(), "kept": v.beds_kept,
			"arrivals": v.arrivals, "guards": v.guard_count(), "came": _came, "lost": _lost, "hungry": v.hungry, "food": e.amount("food"), "wood": e.amount("wood"),
			"reed": e.amount("reed"), "mud": e.amount("mud"), "sites": level.construction.sites().size(), "built": level.map.village().buildings.size(),
			"towns": level.map.settlements.map(func(t: Object) -> String: return "%d/%d" % [t.villagers.villager_count(), t.villagers.housing()]) if level.map.get("settlements") else [],
			"nodes": int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT)), "fps": Engine.get_frames_per_second()}))
	if args.has("sp-days") and _days >= float(args["sp-days"]):
		print("SP done")
		get_tree().quit()


func _near(steps: int) -> Array:
	var gen: Object = level.map.generator
	var out: Array = [level.map.village().hearth_cell]
	var from := 0
	for k in steps:
		var to := out.size()
		for i in range(from, to):
			for id: int in gen.cells[out[i]].neighbors:
				if not out.has(id):
					out.append(id)
		from = to
	return out


func _settle() -> void:
	if level.construction.sites().size() >= 3:
		return
	_busy = true
	var have := {}
	for b: Object in level.map.village().buildings + level.construction.sites():
		have[b.def_id] = int(have.get(b.def_id, 0)) + 1
	var need := {}
	for b: String in WANT:
		need[b] = int(need.get(b, 0)) + 1
		if int(have.get(b, 0)) < int(need[b]) and _t > float(_most.get(b, 0.0)):
			if await _order(b):
				break
			_most[b] = _t + 60.0
	_busy = false


func _order(b: String) -> bool:
	for id: int in _near(3):
		if not level.zones.orderable(id):
			continue
		await get_tree().process_frame
		for s: Vector3 in level.spots.free_spots(id):
			for o: Dictionary in level.zones.options_at(id, s):
				if o.id == b and o.ok:
					var was: int = level.construction.sites().size()
					level.zones.plan(id, b, s)
					if level.construction.sites().size() > was:
						return true
			break
	return false


func _kept() -> void:
	_kept_done = true
	var v: Object = level.map.villagers()
	var made := 0
	for id: int in _near(3):
		if made < 1 and level.zones.orderable(id) and level.construction.start(id, "hut"):
			level.construction.finish_now(id)
			made += 1
	v.beds_kept = 3
	v.arrivals = true
	var town: Object = level.map.settlements[0]
	town.storage.deposit("food", 200, town.spawn_pos)
	print("SP kept: %d huts, beds %d, people %d, free %d" % [made, v.housing(), v.villager_count(), v.free_beds()])


func _hook(v: Object) -> void:
	_hooked = true
	var nests: Object = level.map.nests()
	if nests == null:
		return
	if level.map.monsters().get("mirror"):
		level.map.monsters().take_over()
		nests.mirror = false
	if args.has("no-guards"):
		level.map.monsters().guarded = false
	var home: Vector2 = level.map.village().center
	print("NESTS from home: ", nests.list().map(func(n: Object) -> float: return snappedf(n.pos.distance_to(home), 0.1)).filter(func(m: float) -> bool: return m < 60.0))
	v.fell.connect(func(p: String, at: Vector2) -> void:
		var near := INF
		for n: Object in nests.list():
			if n.alive:
				near = minf(near, n.pos.distance_to(at))
		print("FELL_AT %s day %.2f, %.1f m from home, nest %.1f m" % [p, _days, at.distance_to(home), near]))
