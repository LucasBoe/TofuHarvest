extends "res://tools/tests/growth_bot.gd"
## Dev: what a player sends, and what a long game costs.
##   tools/mplab.py --players 2 --time 700 --script tools/tests/traffic_bot.gd -- --bot=war --bot-cheer --bot-speed=8
## Every 10 real seconds a line "NET {json}": bytes a second by kind (what goes
## into Net.stream / Net.tell, counted once, not for each receiver), packets a
## second, ENet's own count of what left and came in at this machine (with its
## headers, all receivers), people, soldiers, and the time of a frame.
## --traffic-people=n: n villagers and --traffic-army=n soldiers at once.

const STREAMS := {1: "figures", 2: "monsters", 3: "boats", 4: "clock", 5: "nests", 6: "rams"}

var _sum := {}
var _n := {}
var _peak := 0 # the most bytes ENet sent in one second
var _sec := 0
var _sent := 0.0
var _recv := 0.0
var _secs := 0
var _next_line := 0
var _frame_t := 0.0
var _frame_n := 0
var _ready_people := false
var _by_person := 0


func _process(d: float) -> void:
	super(d)
	if not _on or not is_instance_valid(level) or not Net.running:
		return
	if not _ready_people and Time.get_ticks_msec() - _began > 4000:
		_ready_people = true
		_people_now()
	_frame_t += Performance.get_monitor(Performance.TIME_PROCESS)
	_frame_n += 1
	var now := Time.get_ticks_msec()
	if now - _sec >= 1000:
		_sec = now
		var h: ENetConnection = (multiplayer.multiplayer_peer as ENetMultiplayerPeer).host if multiplayer.multiplayer_peer is ENetMultiplayerPeer else null
		if h:
			var out := h.pop_statistic(ENetConnection.HOST_TOTAL_SENT_DATA)
			_sent += out
			_recv += h.pop_statistic(ENetConnection.HOST_TOTAL_RECEIVED_DATA)
			_peak = maxi(_peak, int(out))
			_secs += 1
	if now > _next_line and _secs > 0:
		_next_line = now + 10000
		var v := level.map.villagers()
		var out := 0
		for i in v.villager_count():
			out += int(v.worker(i).sprite.is_visible_in_tree())
		print("NET ", JSON.stringify({"real": (now - _began) / 1000, "day": snappedf(_days, 0.01), "tod": snappedf(level.day_night.time_of_day, 0.01), "people": v.population(),
			"outdoors": out, "soldiers": v.guard_count(), "sent_s": roundi(_sent / _secs), "recv_s": roundi(_recv / _secs), "peak_s": _peak,
			"looks_out": level.neighbours._look_hash.size(), "ids": level.neighbours._ids.size(),
			"frame_ms": snappedf(_frame_t / _frame_n * 1000.0, 0.01), "fps": Engine.get_frames_per_second()}))
		_sent = 0.0
		_recv = 0.0
		_secs = 0
		_peak = 0
		_frame_t = 0.0
		_frame_n = 0


func _people_now() -> void:
	var v := level.map.villagers()
	var at := level.map.village().center
	for i in int(args.get("traffic-people", "0")) - v.population():
		v.dev_spawn(level.map.player_paths.walkable_position(at + Vector2.from_angle(randf() * TAU) * randf_range(3.0, 9.0)))
	for i in int(args.get("traffic-army", "0")):
		level.map.spearmen().post(level.map.player_paths.walkable_position(at + Vector2.from_angle(randf() * TAU) * randf_range(4.0, 9.0)), ARMS[i % ARMS.size()])
