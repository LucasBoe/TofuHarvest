extends Node
## Test: real games of several programs, watched while one of them goes, dies
## or freezes, or while the line is bad (tools/mplab.py --lag ...).
##   tools/mplab.py --players 2 --time 60 --script tools/tests/net_watch.gd --grep '^W ' -- --drop=1 --how=kill --at=8 --secs=30
##   --drop=<slot>     that player ...
##   --how=menu        leaves by the Esc menu's Chronicle
##         quit        quits by the menu, close: the window is closed
##         kill        is killed (SIGKILL)
##         freeze:40   stands still for 40 s (SIGSTOP, SIGCONT)
##         slow:40     the same, but by a main thread that does nothing (a long
##                     load; the program itself is not stopped)
##   --when=load       ... while the map is being made (--at: s after the start;
##                     slow: with --at=0 before it is made, a slow computer)
##   --at=8            ... so many seconds after the game has begun
##   --raid            player 1's soldiers are at player 0's hall, two of his
##                     own stand there
##   --sites           everyone puts up a building every 3 s, walls and a road
##   --secs=30         quits that long after the game has begun (or the drop)
## Each second a line "W <s since the lab's day> <name> ...". Words go to and
## fro all the while (kind "watch"): how late they are is said at the end.

var args := Level.user_args()
var me: String = args.get("name", "?")
var level: MultiplayerLevel
var _began := 0
var _start := 0
var _dropped := false
var _next := 0
var _next_word := 0
var _last := ""
var _late := {} # slot -> [ms ...]
var _late_at := {} # slot -> [worst ms, when]
var _seen_word := {} # slot -> last number
var _missing := 0
var _stream_at := {}
var _stream_gap := {}
var _word := 0
var _made := 0
var _frame_at := 0
var _hung := 0
var _heard_now := {} # kind -> how many, this frame


func _ready() -> void:
	if get_parent() != get_node("/root/Net"):
		return
	process_mode = PROCESS_MODE_ALWAYS
	Net.starting.connect(func() -> void:
		_start = Time.get_ticks_msec()
		out("starting as slot %d, seed %d" % [Net.my_slot, Net.seed_])
		if args.get("when", "") == "load" and mine():
			_dropped = true
			drop(float(args.get("at", "1"))))
	Net.go.connect(func() -> void:
		_began = Time.get_ticks_msec()
		out("GO after %.1f s, paused %s" % [(_began - _start) / 1000.0, get_tree().paused]))
	Net.closed.connect(func(why: String) -> void: out("CLOSED '%s'" % why))
	Net.left.connect(func(slot: int, who: String) -> void: out("LEFT %d %s" % [slot, who]))
	Net.told.connect(_told)
	Net.streamed.connect(func(slot: int, _k: int, _d: PackedByteArray) -> void:
		var now := Time.get_ticks_msec()
		if _stream_at.has(slot):
			_stream_gap[slot] = maxi(int(_stream_gap.get(slot, 0)), now - int(_stream_at[slot]))
		_stream_at[slot] = now)


func out(t: String) -> void:
	print("W %s %s %s" % [clock(), me, t])


func clock() -> String:
	return "%.1f" % fmod(Time.get_unix_time_from_system(), 1000.0)


func mine() -> bool:
	return args.has("drop") and int(args.drop) == Net.my_slot


func _told(slot: int, kind: StringName, d: Array) -> void:
	if kind != &"watch":
		_heard_now[kind] = int(_heard_now.get(kind, 0)) + 1
		return
	var late := roundi((Time.get_unix_time_from_system() - float(d[1])) * 1000.0)
	if not _late.has(slot):
		_late[slot] = []
		_late_at[slot] = [0, ""]
	_late[slot].append(late)
	if late > _late_at[slot][0]:
		_late_at[slot] = [late, clock()]
	if int(d[0]) != int(_seen_word.get(slot, int(d[0]) - 1)) + 1:
		_missing += 1
	_seen_word[slot] = int(d[0])


func _process(_d: float) -> void:
	var now := Time.get_ticks_msec()
	if _frame_at > 0 and now - _frame_at > (1500 if _began == 0 else 400):
		out("(stood still for %.1f s; heard in it %s)" % [(now - _frame_at) / 1000.0, _heard_now])
		_hung += now - _frame_at
	_frame_at = now
	_heard_now = {}
	var l := get_tree().current_scene as MultiplayerLevel
	if l and l != level and l.neighbours:
		level = l
		out("has the map after %.1f s; active %s slot %d starts %d paused %s" % [(now - _start) / 1000.0, Net.active(), Net.my_slot, Net.starts, get_tree().paused])
	if _start == 0:
		return
	if Net.running and now > _next_word:
		_next_word = now + 200
		_word += 1
		Net.tell(&"watch", [_word, Time.get_unix_time_from_system()])
	if _began > 0 and is_instance_valid(level):
		_play(now - _began)
		if not _dropped and mine() and now - _began > float(args.get("at", "8")) * 1000.0:
			_dropped = true
			drop(0.0)
	if now > _next:
		_next = now + 1000
		var s := status()
		if s != _last:
			_last = s
			out(s)
	var from := _began if _began > 0 else _start + 40000 if args.get("when", "") == "load" else 0
	if from > 0 and now - from > float(args.get("secs", "30")) * 1000.0:
		_end()


func _end() -> void:
	for slot: int in _late:
		var all: Array = _late[slot]
		all.sort()
		out("words from %d: %d, late median %d ms, 95%% %d, worst %d (at %s); longest gap in the stream %d ms" % [slot, all.size(), all[all.size() / 2],
			all[all.size() * 95 / 100], _late_at[slot][0], _late_at[slot][1], _stream_gap.get(slot, 0)])
	out("words missing or out of order: %d" % _missing)
	if is_instance_valid(level):
		var v := level.map.village()
		out("OWN %s" % JSON.stringify({"slot": Net.my_slot if Net.my_slot >= 0 else -1, "sites": level.neighbours._site_keys.values().size(),
			"walls": level.map.palisades().cells().size(), "roads": level.map.generator.roads.size(), "looks": level.neighbours._look_hash.size()}))
		for a in level.neighbours._others():
			out("SEEN %s" % JSON.stringify({"slot": a.slot, "sites": a.mirrors.size(), "done": a.mirrors.values().filter(func(m: Neighbours.Mirror) -> bool: return m.done).size(),
				"looks": a.looks.size(), "walls": v.gen.cells.size() * 0 + level.map.palisades().cells().size(), "roads": level.map.generator.roads.size()}))
	out("END")
	get_tree().quit()


func status() -> String:
	if not is_instance_valid(level):
		var s := get_tree().current_scene
		return "at %s, active %s, speed %s, paused %s" % [s.name if s else "-", Net.active(), Engine.time_scale, get_tree().paused]
	var map := level.map
	var says := level.game_hud._lines.get_children().map(func(p: Node) -> String: return (p.get_child(0) as Label).text)
	var sp := map.spearmen()
	return "players %s%s | time %.2f x%s%s | stingers %d%s | people %d lord %d men %s | others %s | hall harm %.2f | says %s" % [Net.players.keys(),
		"" if Net.running else " (not running)", level.day_night.time_of_day, Engine.time_scale, " PAUSED" if get_tree().paused else "",
		map.monsters().count(), " mirrored" if map.monsters().mirror else "", map.villagers().population(), roundi(level.player.health),
		range(sp.count()).filter(func(i: int) -> bool: return not sp.man(i).companion).map(func(i: int) -> String:
			var m := sp.man(i)
			return "%d%s" % [roundi(m.health), "w" if m.work else "f" if m.prey else ""]),
		level.neighbours._others().map(func(a: Neighbours.Apart) -> String: return "%d:%dfig%s" % [a.slot, a.puppets.size(), " %d at us" % level.neighbours.attackers(a.slot) if level.neighbours.attackers(a.slot) > 0 else ""]),
		map.damage.hurt(map.village().starts[0].buildings[0]), says]


func _play(t: int) -> void:
	var map := level.map
	var sp := map.spearmen()
	if args.has("raid"):
		var hall: PlacedBuilding = map.village().starts[0].buildings[0]
		var at: Vector2 = map.village().starts[0].center
		if _made == 0 and t > 1500:
			_made = 1
			if Net.my_slot == 1:
				for arm: String in ["shield", "axe", "spear", "spear"]:
					sp.post(map.player_paths.walkable_position(at + Vector2(9, randf() * 4.0)), arm)
			elif Net.my_slot == 0:
				for i in 2:
					sp.post(map.player_paths.walkable_position(at + Vector2(-5, 2 + i)), "spear")
		elif _made == 1 and t > 3500:
			_made = 2
			if Net.my_slot == 1:
				sp.batter(range(sp.count()).filter(func(i: int) -> bool: return not sp.man(i).companion), hall)
	if args.has("sites") and _made < 6 and t > 2000 + _made * 3000 and Net.running:
		_made += 1
		var t_0 := Time.get_ticks_msec()
		var home := map.village().hearth_cell
		var kinds := ["hut", "storage", "farm", "woodcamp", "hut", "reedcamp"]
		if _made == 3:
			map.palisades().add_cell(home, 0)
		if _made == 4:
			var c := map.generator.cells[home].centroid
			map.set_road_tool(true)
			map.road_hover(Vector3(c.x + 4.0, 0, c.y))
			map.road_click(false)
			map.road_hover(Vector3(c.x + 20.0, 0, c.y))
			map.road_click(false)
			map.set_road_tool(false)
		for id: int in [home] + Array(map.generator.cells[home].neighbors):
			var t1 := Time.get_ticks_msec()
			if level.construction.start(id, kinds[_made - 1]):
				var t2 := Time.get_ticks_msec()
				if _made % 2 == 1:
					level.construction.finish_now(id)
				out("built %s: before it (wall, road) %d ms, start %d ms, finish %d ms" % [kinds[_made - 1], t1 - t_0, t2 - t1, Time.get_ticks_msec() - t2])
				break


func drop(after: float) -> void:
	var how: String = args.get("how", "kill")
	out("DROP: %s in %.1f s" % [how, after])
	var pid := OS.get_process_id()
	if how == "kill":
		OS.create_process("/bin/sh", ["-c", "sleep %f; kill -9 %d" % [after + 0.05, pid]])
	elif how.begins_with("freeze:"):
		var s := float(how.trim_prefix("freeze:"))
		OS.create_process("/bin/sh", ["-c", "sleep %f; kill -STOP %d; sleep %f; kill -CONT %d" % [after + 0.05, pid, s, pid]])
	elif how.begins_with("slow:"):
		if after > 0.0:
			await get_tree().create_timer(after, true, false, true).timeout
		OS.delay_msec(int(float(how.trim_prefix("slow:")) * 1000.0))
	elif how == "menu" or how == "quit" or how == "close":
		if after > 0.0:
			await get_tree().create_timer(after, true, false, true).timeout
		if is_instance_valid(level):
			level.pause_menu.open()
		if how == "menu":
			Campaign.open_book()
		elif how == "quit":
			get_tree().quit()
		else:
			get_tree().root.propagate_notification(NOTIFICATION_WM_CLOSE_REQUEST)
			get_tree().quit()
