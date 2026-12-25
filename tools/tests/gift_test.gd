extends Node
## Dev: gifts between players, counted on both sides.
##   tools/mplab.py --players 3 --time 170 --seed 11 --script tools/tests/gift_test.gd --grep "GIFT|Stock count"
## Player 1 (Bo) gives, 0 and 2 receive (2 gives too in "two givers"; 2 quits
## in "receiver leaves", 0 at the very end). A line for each case:
##   GIFT ok|WRONG <case>: packed .. received .. still on the horse ..
## --gift-only=<case,case>: just those. --gift-wait=<s>: so much longer before
## it is counted (a bad line brings the words late, not never).

const GOODS := ["wood", "planks", "reed", "stone", "turf", "mud", "ore", "tools", "bows", "shields", "battle_axes", "food"]

var level: MultiplayerLevel
var args := Level.user_args()
var patience := float(args.get("gift-wait", 0.0))
var _on := false
var _got := {} # received since the case began
var _answer: Variant = null
var _said: Array[String] = []


func _ready() -> void:
	process_mode = PROCESS_MODE_ALWAYS
	var t0 := Time.get_ticks_msec()
	var note := func(what: String) -> void: print("GIFT note: %s after %.1f s, %d players" % [what, (Time.get_ticks_msec() - t0) / 1000.0, Net.players.size()])
	Net.joined.connect(func() -> void: note.call("joined"))
	Net.starting.connect(func() -> void: note.call("starting"))
	Net.go.connect(func() -> void: note.call("go"))
	Net.closed.connect(func(why: String) -> void: note.call("closed (%s)" % why))


func _process(_d: float) -> void:
	if _on:
		return
	var l := get_tree().current_scene as MultiplayerLevel
	if l == null or not Net.running or l.neighbours == null:
		return
	level = l
	_on = true
	level.map.fog_of_war().polo = true
	level.map.economy.flowed.connect(func(r: String, n: int, _act: String, _site: bool) -> void:
		if level.neighbours._applying and n > 0:
			_got[r] = int(_got.get(r, 0)) + n)
	level.neighbours.noticed.connect(func(t: String) -> void: _said.append(t))
	Net.told.connect(_told)
	Net.left.connect(func(slot: int, who: String) -> void: print("GIFT note: %s (%d) left" % [who, slot]))
	if Net.my_slot == 1:
		_all()


func _told(slot: int, kind: StringName, d: Array) -> void:
	match kind:
		&"t_begin":
			_got = {}
		&"t_ask":
			Net.tell_one(slot, &"t_sum", [_got, level.map.economy.stock.duplicate(), _said.duplicate()])
		&"t_sum":
			_answer = d
		&"t_do":
			_do(d[0])


## What the others are asked to do for a case.
func _do(what: String) -> void:
	var map := level.map
	var t := map.settlements[0]
	match what:
		"full":
			var home := map.village().hearth_cell
			for id: int in [home] + Array(map.generator.cells[home].neighbors):
				if level.construction.start(id, "storage"):
					level.construction.finish_now(id)
					break
			for b in t.storage.storages():
				if b.def_id == "storage":
					t.storage.deposit("wood", t.storage.room(b), Storage.door(b), b)
			print("GIFT note: storages %s" % [t.storage.storages().map(func(b: PlacedBuilding) -> String: return "%s %d/%d" % [b.def_id, t.storage.stored(b), Storage.CAPACITY])])
		"break":
			var hall: PlacedBuilding = map.village().starts[Net.my_slot].buildings[0]
			for i in 80:
				map.damage.strike(hall, 30.0, Vector2(hall.node.position.x + 5.0, hall.node.position.z), true)
			for b in t.storage.storages():
				for i in 80:
					map.damage.strike(b, 30.0, Vector2(b.node.position.x + 5.0, b.node.position.z), true)
			print("GIFT note: hall broken %s, storages broken %s" % [map.damage.broken(hall), t.storage.storages().map(func(b: PlacedBuilding) -> bool: return map.damage.broken(b))])
		"give":
			_pack({"wood": 3, "food": 2})
			_stand(0)
			_order(0)
		"quit":
			get_tree().quit()


func _hall(slot: int) -> PlacedBuilding:
	return level.map.village().starts[slot].buildings[0]


func _pack(c: Dictionary) -> void:
	var lord := level.player
	while lord.carried() > 0:
		lord.unpack(lord.cargo.keys()[0])
	for r: String in c:
		lord.carry(r, c[r])


## The lord at the door of player `slot`'s hall, or `off` m from it.
func _stand(slot: int, off := 0.0) -> void:
	var at := Storage.door(_hall(slot))
	if off > 0.0:
		at = level.map.player_paths.walkable_position(at + Vector2(off, 0))
	level.player.teleport(at)


## A right click on player `slot`'s hall, with the lord selected.
func _click(slot: int) -> bool:
	var hall := _hall(slot)
	var c := hall.node.global_position
	level.rig.follow(null)
	level.rig.set_view(Vector3(c.x, 0.0, c.z), deg_to_rad(30.0), 26.0)
	await get_tree().process_frame
	await get_tree().process_frame
	var mid := c + Vector3.UP * hall.local_box.get_center().y * hall.node.scale.y
	return level.neighbours.ride_to(level.rig.camera.unproject_position(mid))


## The same without the click (as mp_bot).
func _order(slot: int) -> void:
	level.player.walk_to(Storage.door(_hall(slot)))
	level.neighbours._errand = {"slot": slot, "wb": _hall(slot)}
	level.neighbours._orders = level.player.walk_orders


func _wait(real: float) -> void:
	await get_tree().create_timer(real, true, false, true).timeout


func _begin(slot: int) -> void:
	_said.clear()
	Net.tell_one(slot, &"t_begin")
	await _wait(0.4)


func _check(what: String, slot: int, packed: Dictionary, more := "", back := {}) -> void:
	await _wait(1.6 / maxf(minf(Engine.time_scale, 1.0), 0.5) + patience)
	_answer = null
	Net.tell_one(slot, &"t_ask")
	for i in 30 + int(patience * 10.0):
		if _answer != null:
			break
		await _wait(0.1)
	var got: Dictionary = _answer[0] if _answer != null else {}
	var left := level.player.cargo.duplicate()
	var ok := _answer != null
	for r: String in GOODS:
		if int(packed.get(r, 0)) != int(got.get(r, 0)) + int(left.get(r, 0)) + int(back.get(r, 0)):
			ok = false
	print("GIFT %s %s: packed %s, received %s, still on the horse %s%s | giver reads %s | receiver reads %s" % ["ok" if ok else "WRONG", what, packed, got, left,
		more, _said, (_answer[2] as Array).slice(-2) if _answer != null else "-"])


func _is_on(what: String) -> bool:
	return not args.has("gift-only") or String(args["gift-only"]).split(",").has(what)


func _all() -> void:
	await _wait(2.0)
	if _is_on("click"):
		await _begin(0)
		_pack({"wood": 5})
		_stand(0, 12.0)
		var hit: bool = await _click(0)
		await _wait(6.0)
		await _check("click", 0, {"wood": 5}, ", clicked %s" % hit)
	if _is_on("goods"):
		for r: String in GOODS:
			await _begin(0)
			_pack({r: 5})
			_stand(0)
			_order(0)
			await _check("goods", 0, {r: 5})
	if _is_on("mixed"):
		await _begin(0)
		_pack({"wood": 2, "food": 2, "tools": 1})
		_stand(0)
		_order(0)
		await _check("mixed", 0, {"wood": 2, "food": 2, "tools": 1})
	if _is_on("small"):
		await _begin(0)
		_stand(0)
		for i in 30:
			level.player.carry("reed", 1)
			_order(0)
			await _wait(0.75)
		await _check("small", 0, {"reed": 30})
	if _is_on("twice"):
		await _begin(0)
		_pack({"wood": 5})
		_stand(0)
		await _click(0)
		await _wait(0.3)
		await _click(0)
		await _check("twice (a second click 0.3 s later)", 0, {"wood": 5})
	if _is_on("paused"):
		await _begin(0)
		_pack({"wood": 5})
		_stand(0)
		level.set_game_speed(0.0)
		await _wait(0.3)
		for i in 5:
			await _click(0)
			await _wait(0.3)
		level.set_game_speed(1.0)
		await _check("paused (five clicks while the game is paused)", 0, {"wood": 5})
	if _is_on("putback"):
		await _begin(0)
		_pack({"wood": 5})
		_stand(0)
		var own := level.map.economy.amount("wood")
		_order(0)
		await _wait(0.1)
		for i in 5:
			level.storage_visit.put_back("wood")
		await _wait(1.0)
		await _check("putback (set down by the clicks on the pack right after)", 0, {"wood": 5}, ", back in the own stock %d" % (level.map.economy.amount("wood") - own),
			{"wood": level.map.economy.amount("wood") - own})
	if _is_on("full"):
		Net.tell_one(0, &"t_do", ["full"])
		await _wait(1.0)
		await _begin(0)
		_pack({"wood": 5})
		_stand(0)
		_order(0)
		await _check("full storage", 0, {"wood": 5})
	if _is_on("two"):
		await _begin(0)
		_pack({"wood": 5})
		Net.tell_one(2, &"t_do", ["give"])
		_stand(0)
		_order(0)
		await _check("two givers (the other's 3 wood and 2 food too)", 0, {"wood": 8, "food": 2})
	if _is_on("struck"):
		await _begin(0)
		_pack({"wood": 5})
		_stand(0, 25.0)
		_order(0)
		await _wait(1.0)
		level.player.hurt(1000.0)
		await _check("struck down on the way", 0, {"wood": 5}, ", errand %s" % level.neighbours._errand)
	if _is_on("leaver"):
		await _begin(2)
		_pack({"wood": 5})
		_stand(2, 25.0)
		_order(2)
		await _wait(0.7)
		Net.tell_one(2, &"t_do", ["quit"])
		await _wait(8.0)
		print("GIFT %s receiver leaves on the way: still on the horse %s | giver reads %s" % ["ok" if int(level.player.cargo.get("wood", 0)) == 5 else "WRONG", level.player.cargo, _said])
		_said.clear()
		await _click(2)
		await _wait(3.0)
		print("GIFT note: clicked on the hall of one who left: on the horse %s, reads %s" % [level.player.cargo, _said])
	if _is_on("struck"): # (his people have struck one of ours just now)
		level.neighbours._struck(level.neighbours._apart[0], level.player.map_position(), level.player.map_position())
		await _begin(0)
		_pack({"wood": 5})
		_stand(0)
		_order(0)
		await _check("they have struck us", 0, {"wood": 5}, ", %d at us" % level.neighbours.attackers(0))
	if _is_on("broken"):
		Net.tell_one(0, &"t_do", ["break"])
		await _wait(1.0)
		await _begin(0)
		_pack({"wood": 3, "food": 2})
		_stand(0)
		_order(0)
		await _check("hall and storages broken", 0, {"wood": 3, "food": 2}, ", hall broken here %s" % level.map.damage.broken(_hall(0)))
	await _wait(11.0) # (the stock check of both: warnings if a count is off)
	if _is_on("host"):
		_pack({"wood": 5})
		_stand(0, 25.0)
		_order(0)
		await _wait(0.7)
		Net.tell_one(0, &"t_do", ["quit"])
		await _wait(8.0)
		print("GIFT %s host leaves on the way: still on the horse %s | giver reads %s" % ["ok" if int(level.player.cargo.get("wood", 0)) == 5 else "WRONG", level.player.cargo, _said])
	print("GIFT done")
