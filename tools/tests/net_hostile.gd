extends Node
## Test: what another player's program could send wrongly or on purpose. One
## real game; the other player is a net_fake.gd inside the same program.
##   tools/mplab.py --players 1 --no-lobby --time 200 --script tools/tests/net_hostile.gd --grep '^H ' [-- --as=host|guest] [--only=site,walls]
## --as=host (default): the real one hosts and the fake guest misbehaves;
## --as=guest: the fake one is the host. After each message a line with what
## changed and the slowest frame; the errors stand between them in the log.

const Fake := preload("res://tools/tests/net_fake.gd")
var tree: SceneTree
var args := Level.user_args()
var level: MultiplayerLevel
var f: Node # the other one
var _was := {}
var _slow := 0
var _at := 0
var farm_key := 900


func _ready() -> void:
	if get_parent() != get_node("/root/Net"):
		return
	tree = get_tree()
	process_mode = PROCESS_MODE_ALWAYS
	_guard.start(_watch)
	await wait(0.5)
	f = Fake.make(tree, "Eve", Net.port)
	f.streamed.connect(func(_s: int, _k: int, _d: PackedByteArray) -> void: pass)
	var hosting: bool = args.get("as", "host") == "host"
	var lob := tree.current_scene as Lobby
	if hosting:
		lob._host()
		f.starting.connect(func() -> void: f.loaded(1))
		f.join("127.0.0.1")
		await until(func() -> bool: return f.active() and Net.players.size() == 2)
		Net.start(11)
	else:
		f.host()
		if args.has("early"):
			await early(lob)
			return
		lob._join("127.0.0.1")
		await until(func() -> bool: return f.players.size() == 2)
		f.start(11)
		f.loaded(1)
	if not await until(func() -> bool: return Net.running and tree.current_scene is MultiplayerLevel, 90.0):
		say("no start: active %s running %s, %s" % [Net.active(), Net.running, f.log_])
		tree.quit()
		return
	level = tree.current_scene
	await wait(3.0)
	var map := level.map
	map.palisades().add_cell(map.village().hearth_cell, 0)
	map.palisades().finish_now()
	map.spearmen().post(map.player_paths.walkable_position(map.village().center + Vector2(5, 2)), "spear")
	for id: int in map.generator.cells[map.village().hearth_cell].neighbors:
		if level.construction.start(id, "storage"):
			level.construction.finish_now(id)
			break
	var around := Array(map.generator.cells[map.village().hearth_cell].neighbors)
	var edges := PackedInt32Array()
	for e in 40:
		edges.append(e * 7)
	map.build_road(edges)
	await wait(1.0)
	_was = state()
	say("begin %s" % [_was])
	var cases := all_cases(around, edges)
	cases.append_array([] if hosting else host_cases())
	for c: Array in cases:
		if args.has("skip") and String(c[0]) in String(args.skip).replace("_", " ").split(","):
			continue
		if args.has("only") and not String(c[0]).get_slice(" ", 0) in String(args.only).split(",") \
				and not String(c[0]) in String(args.only).replace("_", " ").split(","):
			continue
		if not await run(c):
			break
	await wait(5.0)
	say("end %s frame %d ms, active %s, fake %s" % [diff(), _slow, Net.active(), f.log_.map(func(l: Array) -> Array: return l.slice(1))])
	say("DONE")
	tree.quit()


## Ends the program before it can fill the computer's memory, or if it hangs
## (the main thread may be the one that does).
var _guard := Thread.new()
var _case := ""


func _watch() -> void:
	while true:
		OS.delay_msec(100)
		var mb := OS.get_static_memory_usage() / 1048576.0
		var still := Time.get_ticks_msec() - _at if _at > 0 else 0
		if mb > 1400.0 or (still > 30000 and _case != ""):
			printerr("H KILLED in '%s': %d MB, main thread still for %.1f s" % [_case, mb, still / 1000.0])
			OS.kill(OS.get_process_id())
			return


func say(t: String) -> void:
	print("H ", t)


func wait(s: float) -> void:
	await tree.create_timer(s, true, false, true).timeout


func until(c: Callable, s := 10.0) -> bool:
	var t := Time.get_ticks_msec()
	while not c.call():
		if Time.get_ticks_msec() - t > s * 1000.0:
			return false
		await tree.process_frame
	return true


func _process(_d: float) -> void:
	var now := Time.get_ticks_msec()
	if _at > 0:
		_slow = maxi(_slow, now - _at)
	_at = now


func run(c: Array) -> bool:
	say(">> %s" % c[0])
	_case = c[0]
	_slow = 0
	var n: int = 0
	if c[1] is Callable:
		c[1].call()
	else:
		for d: Variant in c[2]:
			if c[1] is int:
				f.stream(c[1], d)
			else:
				f.tell_one(Net.my_slot, c[1], d)
			n += 1
	await wait(float(c[3]) if c.size() > 3 else 0.5)
	if not is_instance_valid(level) or tree.current_scene != level:
		say("   %s: THE LEVEL IS GONE" % c[0])
		return false
	say("   %s: %d ms; %s" % [c[0], _slow, diff()])
	if not f.active() or not Net.active():
		say("   (%s: the connection is gone: %s)" % [c[0], f.log_.back()])
		return false
	return true


func state() -> Dictionary:
	var map := level.map
	var stock := {}
	for r: String in map.economy.stock:
		if map.economy.amount(r) > 0:
			stock[r] = map.economy.amount(r)
	var men := map.spearmen()
	var walls := 0
	for id: int in map.palisades().cells():
		walls += int(int(map.palisades()._cells[id]) >= 0)
	return {"stock": stock, "buildings": map.village().buildings.size(), "own_walls": walls,
		"walls": map.palisades().cells().size(), "roads": map.generator.roads.size(), "lord": level.player.health,
		"at_ok": level.player.map_position().is_finite(), "people": map.villagers().population(), "men": range(men.count()).map(func(i: int) -> String: return "%.0f" % men.man(i).health),
		"hall": map.damage.hurt(map.village().starts[Net.my_slot if Net.my_slot >= 0 else 0].buildings[0]),
		"hearth_type": map.generator.cells[map.village().hearth_cell].cell_type,
		"trees": map.vegetation().tree_spots().size(), "nodes": int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT)) / 10 * 10,
		"mb": int(Performance.get_monitor(Performance.MEMORY_STATIC) / 1048576.0) / 10 * 10,
		"puppets": level.neighbours._others()[0].puppets.size(), "sites": level.neighbours._others()[0].mirrors.size(),
		"looks": level.neighbours._others()[0].looks.size(), "speed": Engine.time_scale, "stingers": map.monsters().count(),
		"time": snappedf(level.day_night.time_of_day, 0.05), "applying": level.neighbours._applying, "active": Net.active(), "players": Net.players.size(),
		"bodies": men.fx.lying().size(), "nests": map.nests().list().filter(func(n: Object) -> bool: return n.alive).size()}


func diff() -> String:
	var now := state()
	var out := PackedStringArray()
	for k: String in now:
		if str(now[k]) != str(_was[k]):
			out.append("%s %s -> %s" % [k, _was[k], now[k]])
	_was = now
	return ", ".join(out) if not out.is_empty() else "nothing changed"


func png(w: int, h: int, fmt := Image.FORMAT_RGBA8) -> PackedByteArray:
	return Image.create(w, h, false, fmt).save_png_to_buffer()


func figures(n: int, look := 1, from := 1) -> PackedByteArray:
	var b := PackedByteArray()
	b.resize(20 * n)
	for i in n:
		b.encode_u16(i * 20, from + i)
		b.encode_u16(i * 20 + 2, look)
		b.encode_u16(i * 20 + 4, randi() & 65535)
		b.encode_u8(i * 20 + 6, randi() & 255)
		for k in range(8, 14, 2):
			b.encode_s16(i * 20 + k, randi_range(-32768, 32767))
		b.encode_u8(i * 20 + 18, randi() & 255)
		b.encode_u8(i * 20 + 19, randi() & 255)
	return b


func all_cases(around: Array, edges: PackedInt32Array) -> Array:
	var map := level.map
	var gen := map.generator
	var home := map.village().hearth_cell
	var c := gen.cells[home].centroid
	var kinds := ["look", "boat", "site", "progress", "done", "cancel", "field", "walls", "roads", "fell", "mushroom", "stung", "spear", "provoke", "poke",
		"hit", "rammed", "harm", "butt", "mend", "arrow", "fall", "gift", "speed", "nonsense", ""]
	var wrong := func(d: Array) -> void:
		for k: String in kinds:
			for i in range(0, 8):
				var a := []
				for j in i:
					a.append(d[j % d.size()])
				f.tell(StringName(k), a)
	var nan2 := Vector2(NAN, NAN)
	var inf2 := Vector2(INF, -INF)
	var junk := PackedByteArray()
	for i in 5000:
		junk.append(randi() & 255)
	var free: int = around[0]
	for id: int in range(gen.cells.size()):
		if gen.cells[id].buildings.is_empty() and not id in around and id != home and not map.village().cells.has(id):
			free = id
			break
	var at := gen.cells[free].centroid
	var many := func(n: int, d: Callable) -> Array:
		var out := []
		for i in n:
			out.append(d.call(i))
		return out
	return [
		["types nulls", wrong.bind([null])],
		["types strings", wrong.bind(["x"])],
		["types ints", wrong.bind([-1, 1 << 62])],
		["types mixed", wrong.bind([{"a": 1}, [], 5, 1.5, NAN, "y", &"z", PackedByteArray(), Vector3.INF])],
		["types nested", &"site", [[[[[[]]]]]]],
		["types rpc", func() -> void:
			f.rpc(&"_tell", 5, 6)
			f.rpc(&"_tell", &"site")
			f.rpc(&"_stream", "a", "b")
			f.rpc(&"_loaded", "x")
			f.rpc(&"_loaded", 5)],
		["look bad", &"look", [[1, junk, 1, 1], [1, PackedByteArray(), 1, 1], [1, png(16, 16), 0, 1], [1, png(16, 16), -4, -4]]],
		["look good", &"look", [[1, png(64, 64), 4, 4]]],
		["figures some", 1, [figures(20)]],
		["look frames", &"look", [[2, png(16, 16), 1 << 32, 1 << 32], [3, png(16, 16), 1 << 40, 2], [4, png(1, 1), 1000, 1000]]],
		["figures frames", 1, [figures(5, 2, 100), figures(5, 3, 110), figures(5, 4, 120)]],
		["figures cut", 1, [figures(3).slice(0, 47), PackedByteArray(), junk, junk.slice(0, 19)]],
		["look 4096", &"look", [[5, png(4096, 4096), 1, 1]], 3.0],
		["look bomb", &"look", [[6, png(16384, 16384, Image.FORMAT_L8), 1, 1]], 4.0],
		["figures 2000", 1, many.call(34, func(i: int) -> PackedByteArray: return figures(60, 1, 1000 + i * 60)), 2.0],
		["figures 20000", 1, many.call(334, func(i: int) -> PackedByteArray: return figures(60, 1, 3000 + i * 60)), 4.0],
		["figures stop", 1, [figures(1, 1, 0)], 2.0],
		["boats", &"boat", many.call(100, func(i: int) -> Array: return [i, ["", "small", "big", "nope"][i % 4]])],
		["boats move", 3, [junk, junk.slice(0, 5)]],
		["rams", 6, [junk.slice(0, 3000), rams(100), junk.slice(0, 29)]],
		["site unknown", &"site", [[1, "castle", "gen://hut/0", free, Vector3(at.x, at.y, 0), 1.0], [1, "hut", "gen://hut/0", -1, Vector3.ZERO, 1.0],
			[1, "hut", "gen://hut/0", 1 << 40, Vector3.ZERO, 1.0], [1, "hut", "res://nothing.obj", free, Vector3(at.x, at.y, 0), 1.0]]],
		["site paths", &"site", [[10, "hut", "gen://", free, Vector3(at.x, at.y, 0), 1.0], [11, "hut", "gen://nope/9", free, Vector3(at.x, at.y, 0), 1.0],
			[12, "hut", "gen://hut/x/y", free, Vector3(at.x, at.y, 0), 1.0], [13, "hut", "gen://hut/-5", free, Vector3(at.x, at.y, 0), 1.0]]],
		["site image", &"site", [[14, "hut", "res://icon.png", free, Vector3(at.x, at.y, 0), 1.0]]],
		["site script", &"site", [[15, "hut", "res://scripts/net/lobby.gd", free, Vector3(at.x, at.y, 0), 1.0]]],
		["site scene", &"site", [[16, "hut", "res://scenes/lobby.tscn", free, Vector3(at.x, at.y, 0), 1.0]]],
		["site cancelbad", &"cancel", [[10], [11], [12], [13], [14], [15], [16]]],
		["site nan", &"site", [[20, "hut", "gen://hut/0", free, Vector3(NAN, NAN, NAN), 1.0], [21, "hut", "gen://hut/0", free, Vector3(at.x, at.y, INF), NAN],
			[22, "storage", "gen://storage/0", free, Vector3(INF, 0, 0), 1.0], [23, "digpit", "gen://digpit/0", free, Vector3(NAN, 0, 0), 1.0]]],
		["site nandone", &"done", [[20], [21], [22], [23], [23], [999]]],
		["site far", &"site", [[24, "hut", "gen://hut/0", free, Vector3(1e6, 1e6, 0), 20.0]]],
		["site onhome", &"site", [[30, "hut", "gen://hut/0", home, Vector3(c.x + 3.0, c.y, 0), 1.0]]],
		["site onhomecancel", &"cancel", [[30]]],
		["site good", &"site", [[40, "farm", "gen://farm/0", free, Vector3(at.x, at.y, 0), 1.0]]],
		["site gooddone", &"done", [[40]]],
		["site progress", &"progress", [[40, NAN], [40, INF], [40, -5.0], [41, 1.0]]],
		["site many", &"site", many.call(300, site_at), 6.0],
		["site manycancel", &"cancel", many.call(300, func(i: int) -> Array: return [1000 + i]), 6.0],
		["harm", &"harm", [[40, NAN, nan2], [40, INF, inf2], [-1, 0.5, nan2], [-1, 1e300, inf2], [-100, 1.0, c], [1 << 62, 1.0, c], [-(1 << 62), 1.0, c]]],
		["field onhome", &"field", [[40, home, PackedVector2Array(), 3, 0.5, true]], 1.0],
		["field nan", &"field", [[40, free, PackedVector2Array([nan2, inf2, nan2]), 3, NAN, false], [40, free, PackedVector2Array([c]), 99, 1.0, true]], 1.0],
		["field huge", &"field", [[40, free, big_part(), 3, 1.0, false]], 3.0],
		["walls takeown", &"walls", [[PackedInt32Array(), PackedInt32Array([home])]], 1.5],
		["walls range", &"walls", [[PackedInt32Array([-1, 2147483647, -2147483648]), PackedInt32Array([-1, 2147483647])]]],
		["walls claimhome", &"walls", [[PackedInt32Array([home]), PackedInt32Array()]], 1.0],
		["walls everywhere", &"walls", [[PackedInt32Array(range(gen.cells.size())), PackedInt32Array()]], 5.0],
		["walls nowhere", &"walls", [[PackedInt32Array(), PackedInt32Array(range(gen.cells.size()))]], 5.0],
		["walls million", &"walls", [[PackedInt32Array(range(1000000)), PackedInt32Array(range(1000000))]], 6.0],
		["roads range", &"roads", [[PackedInt32Array([-1, 2147483647]), true], [PackedInt32Array([-1, 2147483647]), false]], 3.0],
		["roads takeall", &"roads", [[PackedInt32Array(range(gen.road_edge_cost.size())), false]], 3.0],
		["roads all", &"roads", [[PackedInt32Array(range(gen.road_edge_cost.size())), true]], 6.0],
		["roads twenty", &"roads", many.call(20, func(i: int) -> Array: return [edges, i & 1 == 0]), 12.0],
		["fell nan", &"fell", [[nan2, nan2], [inf2, inf2], [Vector2(1e30, 1e30), c]]],
		["fell 300", &"fell", many.call(300, func(i: int) -> Array: return [map.vegetation().tree_spots()[i], nan2 if i % 2 else c]), 3.0],
		["mushroom nan", &"mushroom", [[nan2], [inf2]]],
		["poke", &"poke", [[-1, c, 5.0], [1 << 40, c, 5.0], [0, nan2, NAN], [0, map.nests().list()[0].pos, NAN], [0, inf2, INF]]],
		["provoke", &"provoke", [[1, nan2, 5], [1, nan2], [1, c, {}], [1 << 50, c, 0]]],
		["spear all", &"spear", many.call(200, func(i: int) -> Array: return [i, nan2])],
		["hit weird", &"hit", [[-5, 5.0, c, 0], [1 << 40, 5.0, c, 0], [0, -50.0, c, -1]]],
		["hit nan", &"hit", [[0, 1.0, nan2, -1]]],
		["hit lordnan", &"hit", [[0, NAN, c, -1]]],
		["hit all", &"hit", many.call(20, func(i: int) -> Array: return [i, NAN, nan2, i])],
		["rammed weird", &"rammed", [[0, 5.0, c], [99, 5.0, c], [-99, 5.0, c], [1 << 62, 5.0, c]]],
		["rammed nan", &"rammed", [[-1, 5.0, nan2], [-1, NAN, c]]],
		["rammed after", &"rammed", [[-1, 5.0, c]]],
		["butt", &"butt", [[nan2, 5.0, c], [inf2, 50.0, c], [c, NAN, nan2], [Vector2(1e30, 1e30), 5.0, c]]],
		["mend", &"mend", [[nan2], [inf2]]],
		["arrow nan", &"arrow", [[Vector3(c.x, 1, c.y), Vector3(NAN, NAN, NAN)], [Vector3(c.x, 1, c.y), Vector3(INF, 0, 0)], [Vector3(c.x, 1, c.y), Vector3(1e30, 0, 0)], [Vector3(NAN, 0, 0), Vector3.ZERO]], 2.0],
		["arrow 3000", &"arrow", many.call(3000, func(_i: int) -> Array: return [Vector3(c.x, 1, c.y), Vector3(c.x + 9, 1, c.y + randf() * 9.0)]), 4.0],
		["fall nan", &"fall", [[1, 0, Vector3(c.x, 0, c.y), nan2, true, nan2], [1, -1, Vector3.ZERO, c, true, c], [2, 0, Vector3(1e30, 0, 0), inf2, true, inf2], [99, 0, Vector3.ZERO, c, true, c]], 2.0],
		["fall 2000", &"fall", many.call(2000, func(_i: int) -> Array: return [1, 0, Vector3(c.x + randf(), 0, c.y), Vector2.ZERO, false, Vector2.RIGHT]), 5.0],
		["gift weird", &"gift", [["wood", -5], ["wood", 1 << 62], ["gold", 1], ["", 1], ["wood", 0]]],
		["gift free", &"gift", many.call(100, func(_i: int) -> Array: return ["wood", PlayerRider.CARRY_MAX]), 3.0],
		["speed weird", &"speed", [[NAN], [INF], [-1.0], [3.0], [100.0], ["8"], []]],
		["speed flips", &"speed", many.call(200, func(i: int) -> Array: return [[1.0, 2.0, 4.0, 8.0][i % 4]])],
		["speed back", &"speed", [[1.0]]],
		["host words", &"stung", [[0, 50.0], [1, 50.0]]],
		["stream hostkinds", 2, [junk]],
		["stream clock", 4, [PackedByteArray([0, 0, 0, 63])]],
		["stream nests", 5, [PackedByteArray([0, 0, 0, 0, 0, 0, 0, 0])]],
		["stream unknown", 77, [junk]],
		["flood", many_words, null, 3.0],
		["words junk", func() -> void:
			for x: PackedByteArray in [junk, PackedByteArray(), var_to_bytes(5), var_to_bytes([]), var_to_bytes([&"speed"]), var_to_bytes([5, [1.0]]),
					var_to_bytes([&"speed", 1.0]), var_to_bytes([&"speed", [1.0], 3]), var_to_bytes_with_objects([&"speed", [Node2D.new()]]), var_to_bytes([&"speed", [2.0]]).slice(0, 20)]:
				f._line(Net.my_slot).tell(x)],
		["words good", &"speed", [[2.0]]], # (must be heard)
		["pieces junk", func() -> void:
			var to: int = f.players[Net.my_slot].peer
			for x: Array in [[-1, junk.slice(0, 50), -1], [1 << 62, junk.slice(0, 50), 1 << 62], [-(1 << 62), PackedByteArray(), -(1 << 62)], [0, junk, 0], [0, junk.slice(0, 1100), 0]]:
				f._tell.rpc_id(to, x[0], x[1], x[2])
			for i in 2000:
				f._tell.rpc_id(to, 5000000 + i * 1100, junk.slice(0, 1100), 0)],
		["words after", &"speed", [[1.0]]], # (must be heard)
		["huge words", func() -> void: # (30 MB in one: from now on nobody listens to him)
			var big := PackedByteArray()
			big.resize(30000000)
			big.encode_u32(0, big.size() - 4)
			f._line(Net.my_slot)._out.append_array(big), 8.0],
		["words then", &"speed", [[4.0]]], # (must not be heard)
	].map(func(x: Array) -> Array: return [x[0], x[1], null, x[2]] if x[1] is Callable and x.size() == 3 else x)


func site_at(i: int) -> Array:
	var id := i % level.map.generator.cells.size()
	var q := level.map.generator.cells[id].centroid
	return [1000 + i, "hut", "gen://hut/0", id, Vector3(q.x, q.y, 0), 1.0]


func many_words() -> void:
	for i in 20000:
		f.tell(&"mend", [Vector2(i, i)])


func big_part() -> PackedVector2Array:
	var p := PackedVector2Array()
	for i in 100000:
		p.append(Vector2.from_angle(i * 0.01) * 5.0)
	return p


func rams(n: int) -> PackedByteArray:
	var b := PackedByteArray()
	b.resize(30 * n)
	for i in n:
		b.encode_u16(i * 30, i)
		for k in 3:
			b.encode_float(i * 30 + 2 + k * 4, [1e30, NAN, 1.0][(i + k) % 3] if i > 3 else 3.0)
		b.encode_float(i * 30 + 26, 1.0)
	return b


func monsters(n: int, st := 1) -> PackedByteArray:
	var b := PackedByteArray()
	b.resize(Monsters.SNAP * n)
	for i in n:
		b.encode_u16(i * Monsters.SNAP, 100 + i)
		b.encode_u8(i * Monsters.SNAP + 2, st)
		b.encode_u8(i * Monsters.SNAP + 3, randi() & 255)
		b.encode_s16(i * Monsters.SNAP + 4, randi_range(-5000, 5000))
		b.encode_s16(i * Monsters.SNAP + 6, randi_range(-5000, 5000))
	return b


## (What only the host may say.)
func host_cases() -> Array:
	var fl := func(x: float) -> PackedByteArray:
		var b := PackedByteArray()
		b.resize(4)
		b.encode_float(0, x)
		return b
	var all := []
	for st in 12:
		all.append(monsters(10, st))
	return [
		["hclock", 4, [fl.call(NAN), fl.call(INF), fl.call(1e30), fl.call(-1e30), PackedByteArray([1])]],
		["hnests", 5, [PackedByteArray([255, 255, 0]), monsters(100)]],
		["hmonsters states", 2, all, 1.0],
		["hmonsters 3000", 2, [monsters(3000)], 3.0],
		["hmonsters none", 2, [PackedByteArray()], 1.0],
		["hstung nan", &"stung", [[0, NAN], [0, -5.0], [77, 5.0], [1 << 60, NAN]]],
		["hstung all", &"stung", [[1, NAN], [2, NAN], [3, NAN]]],
		["hgo again", func() -> void: f._go.rpc(true), null, 1.0],
		["hroster junk", func() -> void: f._roster.rpc({"x": 5, 3: "y", 1: {"peer": 1}}), null, 1.0],
		["hroster empty", func() -> void: f._roster.rpc({}), null, 1.0],
		["hroster numbers", func() -> void: f._roster.rpc({9: {"peer": Net.multiplayer.get_unique_id(), "name": "me", "slot": 9}, -3: {"peer": 1, "name": 5, "slot": -3}}), null, 1.0],
		["hstart again", func() -> void: f._start.rpc(12, {0: {"peer": 1, "name": "Eve", "slot": 0}, 1: {"peer": Net.multiplayer.get_unique_id(), "name": "me", "slot": 1}}), null, 25.0],
	]


## A host who sends nonsense before the game.
func early(lob: Lobby) -> void:
	f.multiplayer.peer_connected.connect(func(_id: int) -> void: pass)
	for how: Array in [["roster empty", {}], ["roster of others", {0: {"peer": 1, "name": "Eve", "slot": 0}}], ["roster junk", {"a": 1}], ["roster half", {0: {}, 1: {"peer": "x"}}],
			["roster slot 9", {0: {"peer": 1, "name": "Eve", "slot": 0}, 9: {"peer": 0, "name": "me", "slot": 9}}],
			["roster -1", {-1: {"peer": 0, "name": "me", "slot": -1}}], ["roster names", {0: {"peer": 1, "name": "\u202e[b]" + "x".repeat(100000), "slot": 0}, 1: {"peer": 0, "name": {"a": 5}, "slot": 1}}]]:
		say(">> " + how[0])
		lob._join("127.0.0.1")
		await until(func() -> bool: return f.players.size() == 2, 5.0)
		await wait(0.3)
		var all: Dictionary = (how[1] as Dictionary).duplicate(true)
		for k: Variant in all:
			if all[k] is Dictionary and all[k].get("peer") is int and all[k].peer == 0:
				all[k].peer = Net.multiplayer.get_unique_id()
		f._roster.rpc(all)
		await wait(0.5)
		say("   %s: active %s slot %d players %s; page width %d" % [how[0], Net.active(), Net.my_slot, str(Net.players).left(120), lob._pages.get_combined_minimum_size().x])
		Net.leave()
		lob._show_entry()
		await until(func() -> bool: return f.players.size() == 1, 5.0)
	# Starts one who is not in it.
	for how: Array in [["start without him", {0: {"peer": 1, "name": "Eve", "slot": 0}}], ["start empty", {}], ["start with 40", null]]:
		say(">> " + how[0])
		lob = tree.current_scene as Lobby
		lob._join("127.0.0.1")
		await until(func() -> bool: return f.players.size() == 2, 5.0)
		await wait(0.3)
		var all: Variant = how[1]
		if all == null:
			all = {}
			for i in 40:
				all[i] = {"peer": 1 if i != 30 else Net.multiplayer.get_unique_id(), "name": "n%d" % i, "slot": i}
		f._start.rpc(11, all)
		await until(func() -> bool: return tree.current_scene is MultiplayerLevel, 60.0)
		await wait(4.0)
		var l := tree.current_scene as MultiplayerLevel
		say("   %s: in the map %s, active %s slot %d starts %d paused %s, home %s" % [how[0], l != null, Net.active(), Net.my_slot, Net.starts, tree.paused, l.map.village().center if l else null])
		Campaign.open("res://scenes/lobby.tscn")
		await until(func() -> bool: return tree.current_scene is Lobby, 30.0)
		await wait(0.5)
		f.leave()
		f.host()
	say("DONE")
	tree.quit()
