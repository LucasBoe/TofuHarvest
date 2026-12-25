extends Node
## Test: how often a leaver says goodbye (UDP packets after leave()), and what
## the others do if just that is lost. No map; the line is made here.
##   tools/mplab.py --players 1 --no-lobby --time 100 --script tools/tests/net_goodbye.gd --grep '^G '

const Fake := preload("res://tools/tests/net_fake.gd")
var tree: SceneTree
var _in := PacketPeerUDP.new() # what the guest talks to
var _out := PacketPeerUDP.new() # what talks to the host
var _guest := ["", 0]
var _count := [0, 0]
var _drop := false


func _ready() -> void:
	if get_parent() != get_node("/root/Net"):
		return
	tree = get_tree()
	process_mode = PROCESS_MODE_ALWAYS
	await wait(0.5)
	_in.bind(Net.port + 7, "127.0.0.1")
	_out.connect_to_host("127.0.0.1", Net.port)
	var lob := tree.current_scene as Lobby
	for how: String in ["guest", "host"]:
		for lost in [false, true]:
			_drop = false
			lob._host()
			var f: Node = Fake.make(tree, "Eve", Net.port + 7)
			f.join("127.0.0.1")
			await until(func() -> bool: return f.active(), 5.0)
			await wait(1.0)
			_count = [0, 0]
			_drop = lost
			var t := Time.get_ticks_msec()
			if how == "guest":
				f.leave()
			else:
				Net.leave()
			await wait(1.0)
			var sent: int = _count[0] if how == "guest" else _count[1]
			_drop = false
			var ok := await until(func() -> bool: return Net.players.size() == 1 if how == "guest" else not f.active(), 70.0 if args_long() else 15.0)
			print("G the %s leaves%s: %d packet(s) in the next second; the other %s after %.1f s" % [how, ", that second lost" if lost else "", sent,
				"knows" if ok else "still does not know", (Time.get_ticks_msec() - t) / 1000.0])
			Net.leave()
			f.gone()
			await wait(0.3)
	tree.quit()


func args_long() -> bool:
	return Level.user_args().has("long")


func _process(_d: float) -> void:
	while _in.get_available_packet_count() > 0:
		var p := _in.get_packet()
		_guest = [_in.get_packet_ip(), _in.get_packet_port()]
		_count[0] += 1
		if not _drop:
			_out.put_packet(p)
	while _out.get_available_packet_count() > 0:
		var p := _out.get_packet()
		_count[1] += 1
		if not _drop and _guest[1] > 0:
			_in.set_dest_address(_guest[0], _guest[1])
			_in.put_packet(p)


func wait(s: float) -> void:
	await tree.create_timer(s, true, false, true).timeout


func until(c: Callable, s := 10.0) -> bool:
	var t := Time.get_ticks_msec()
	while not c.call():
		if Time.get_ticks_msec() - t > s * 1000.0:
			return false
		await tree.process_frame
	return true
