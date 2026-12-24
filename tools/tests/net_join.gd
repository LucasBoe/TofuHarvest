extends Node
## Test: joining over a poor line, many times, each time a host opened anew
## (nobody left over from the last time). Player 0 hosts; player 1 joins, waits
## for the list of players, leaves, and so on, for --join-secs seconds.
##   tools/mplab.py --players 2 --no-lobby --time 130 --lag 50 --jitter 20 --loss 5 --script tools/tests/net_join.gd --grep '^JOIN' -- --join-secs=100 --join-file=/tmp/again
##   --join-same   the host stays open: who left without being heard stays in
## "JOIN {json}" at the end: tries, those that failed and why, seconds taken
## (median, 95 %, worst). "JOINFAIL": how far a failed try had come.

var args := Level.user_args()
var file := ""


func wait(s: float) -> void:
	await get_tree().create_timer(s, true, false, true).timeout


func _ready() -> void:
	process_mode = PROCESS_MODE_ALWAYS
	file = str(args.get("join-file", "/tmp/again"))
	await wait(1.0)
	if Net.my_name == "Ada":
		_host()
	else:
		_guest()


func _host() -> void:
	DirAccess.remove_absolute(file)
	print("JOIN host: '", Net.host(), "' port ", Net.port)
	multiplayer.peer_connected.connect(func(id: int) -> void: print("JOINHOST ", Time.get_ticks_msec(), " line to ", id))
	multiplayer.peer_disconnected.connect(func(id: int) -> void: print("JOINHOST ", Time.get_ticks_msec(), " gone ", id))
	Net.players_changed.connect(func() -> void: print("JOINHOST ", Time.get_ticks_msec(), " players ", Net.players.values().map(func(p: Dictionary) -> String: return str(p.name))))
	var ends := Time.get_ticks_msec() + int((float(args.get("join-secs", 100)) + 14.0) * 1000.0)
	while Time.get_ticks_msec() < ends:
		await get_tree().process_frame
		if FileAccess.file_exists(file):
			if not args.has("join-same"):
				Net.host()
			DirAccess.remove_absolute(file)
	get_tree().quit()


func _guest() -> void:
	var secs := float(args.get("join-secs", 100))
	await wait(3.0)
	var state := {"why": "", "in": false, "line": 0}
	Net.closed.connect(func(why: String) -> void: state.why = why)
	multiplayer.connected_to_server.connect(func() -> void: state.line = Time.get_ticks_msec())
	Net.players_changed.connect(func() -> void:
		if Net.my_slot > 0:
			state["in"] = true)
	var took: Array[float] = []
	var failed := {}
	var tries := 0
	var from := Time.get_ticks_msec()
	while Time.get_ticks_msec() - from < secs * 1000.0:
		state.why = ""
		state["in"] = false
		state.line = 0
		tries += 1
		var t := Time.get_ticks_msec()
		var said := Net.join("127.0.0.1")
		if said != "":
			state.why = said
		while state.why == "" and not state["in"] and Time.get_ticks_msec() - t < 30000:
			await get_tree().process_frame
		var s := (Time.get_ticks_msec() - t) / 1000.0
		if state["in"]:
			took.append(s)
		else:
			failed[state.why] = int(failed.get(state.why, 0)) + 1
			print("JOINFAIL after ", snappedf(s, 0.1), " s: ", state.why, "; line ", ("never" if state.line == 0 else "after %.1f s" % ((state.line - t) / 1000.0)), "; at ", Time.get_ticks_msec())
		await wait(0.1)
		Net.leave()
		await wait(0.3)
		FileAccess.open(file, FileAccess.WRITE).close()
		var w := Time.get_ticks_msec()
		while FileAccess.file_exists(file) and Time.get_ticks_msec() - w < 5000:
			await get_tree().process_frame
		await wait(0.2)
	took.sort()
	print("JOIN ", JSON.stringify({"tries": tries, "in": took.size(), "failed": failed,
		"med": took[took.size() / 2] if not took.is_empty() else -1.0, "p95": took[took.size() * 95 / 100] if not took.is_empty() else -1.0, "worst": took[-1] if not took.is_empty() else -1.0}))
	await wait(2.0)
	get_tree().quit()
