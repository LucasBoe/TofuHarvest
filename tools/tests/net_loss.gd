extends SceneTree
## Test: only the network layer, no game: how late words come over a line that
## is slow and loses packets (each way, random). Per line three ways:
##   as it is    - ENet's own settings: after losses it sends less at a time
##   no throttle - ENetPacketPeer.throttle_configure(5000, 2, 0)
##   apart       - no throttle, and the pictures on a channel of their own
##   Godot --headless --path . --script res://tools/tests/net_loss.gd
## Pairs of host and guest: a word each way every 0.2 s, a stream of 1200 bytes
## every 0.1 s, four pictures of 20 KB at second 2 and 12 (as when figures of a
## new look come into sight).

const PAIRS := 8
const SECS := 40.0
var pairs := []
var t0 := 0


class Pair:
	var line := []
	var way := ""
	var api := [SceneMultiplayer.new(), SceneMultiplayer.new()]
	var other := [0, 0]
	var a_in := PacketPeerUDP.new()
	var a_out := PacketPeerUDP.new()
	var guest := ["", 0]
	var under := [] # [when, to the host?, packet]
	var late := []
	var sent := 0


func _init() -> void:
	var port := 29300
	for line: Array in [[50, 20, 2], [150, 50, 10], [300, 100, 20]]:
		for way: String in ["as it is", "no throttle", "apart"]:
			for n in PAIRS:
				var p := Pair.new()
				p.line = line
				p.way = way
				var h := ENetMultiplayerPeer.new()
				h.create_server(port, 3)
				p.api[0].multiplayer_peer = h
				p.a_in.bind(port + 1, "127.0.0.1")
				p.a_out.connect_to_host("127.0.0.1", port)
				var g := ENetMultiplayerPeer.new()
				g.create_client("127.0.0.1", port + 1)
				p.api[1].multiplayer_peer = g
				for i in 2:
					p.api[i].root_path = ^"/root"
					p.api[i].peer_connected.connect(func(id: int) -> void:
						p.other[i] = id
						var e := (p.api[i].multiplayer_peer as ENetMultiplayerPeer).get_peer(id)
						e.set_timeout(0, 60000, 60000)
						if way != "as it is":
							e.throttle_configure(5000, 2, 0))
					p.api[i].peer_packet.connect(func(_id: int, d: PackedByteArray) -> void:
						if d.size() == 8:
							p.late.append(now() - d.decode_double(0)))
				pairs.append(p)
				port += 3
	t0 = Time.get_ticks_msec()


func now() -> float:
	return (Time.get_ticks_msec() - t0) / 1000.0


var _all_here := false
var _next_word := 1.0
var _next_stream := 1.0
var _next_look := 2.0


func _process(_d: float) -> bool:
	OS.delay_msec(4)
	if not _all_here:
		_all_here = pairs.all(func(p: Pair) -> bool: return p.other[0] != 0 and p.other[1] != 0)
		t0 = Time.get_ticks_msec()
	var t := now()
	var real := Time.get_ticks_msec()
	var word := t > _next_word and t < SECS
	var stream := t > _next_stream
	var look := t > _next_look and t < SECS
	if word:
		_next_word += 0.2
	if stream:
		_next_stream += 0.1
	if look:
		_next_look += 10.0 if _next_look < 5.0 else 1e6
	var big := PackedByteArray()
	big.resize(1200)
	var sheet := PackedByteArray()
	sheet.resize(20000)
	for p: Pair in pairs:
		for i in 2:
			p.api[i].poll()
			if p.other[i] == 0:
				continue
			if look:
				for n in 4:
					p.api[i].send_bytes(sheet, p.other[i], MultiplayerPeer.TRANSFER_MODE_RELIABLE, 3 if p.way == "apart" else 1)
			if word:
				var b := PackedByteArray()
				b.resize(8)
				b.encode_double(0, t)
				p.api[i].send_bytes(b, p.other[i], MultiplayerPeer.TRANSFER_MODE_RELIABLE, 1)
				p.sent += 1
			if stream:
				p.api[i].send_bytes(big, p.other[i], MultiplayerPeer.TRANSFER_MODE_UNRELIABLE, 2)
		for way: int in 2:
			var from := p.a_in if way == 0 else p.a_out
			while from.get_available_packet_count() > 0:
				var x := from.get_packet()
				if way == 0:
					p.guest = [from.get_packet_ip(), from.get_packet_port()]
				if randf() * 100.0 >= p.line[2]:
					p.under.append([real + (p.line[0] + randf_range(-p.line[1], p.line[1])) / 2.0, way, x])
		var still := []
		for u: Array in p.under:
			if u[0] > real:
				still.append(u)
			elif u[1] == 0:
				p.a_out.put_packet(u[2])
			elif p.guest[1] > 0:
				p.a_in.set_dest_address(p.guest[0], p.guest[1])
				p.a_in.put_packet(u[2])
		p.under = still
	if t < SECS + 10.0:
		return false
	for i in range(0, pairs.size(), PAIRS):
		var late := []
		var sent := 0
		for n in PAIRS:
			late.append_array(pairs[i + n].late)
			sent += pairs[i + n].sent
		late.sort()
		var s: int = late.size()
		print("E %d ms, %d %% lost, %s: words %d, never there %d, late median %.2f s, 90%% %.2f, 99%% %.2f, worst %.2f; later than 1 s: %.0f %%" % [
			pairs[i].line[0], pairs[i].line[2], pairs[i].way, sent, sent - s, late[s / 2], late[s * 9 / 10], late[s * 99 / 100], late[s - 1],
			100.0 * (sent - late.filter(func(x: float) -> bool: return x <= 1.0).size()) / sent])
	return true
