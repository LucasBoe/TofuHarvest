extends SceneTree
## Test: only the network layer, no game: how Godot's ENet gets over a time in
## which one side stands still (it reads nothing, what comes in waits in the
## system) or the line is dead, with the game's patience (Net.PATIENCE, 60 s).
##   Godot --headless --path . --script res://tools/tests/net_enet.gd
## Pairs of host and guest, a word each way every 0.2 s and a stream of 1200
## bytes every 0.1 s, as in a game. Prints when each side gave the other up and
## how long after the end of the standstill the words were in time again.

const PATIENCE := 60000
const BEFORE := 4.0
var pairs := []
var t0 := 0


class Pair:
	var how := ""
	var secs := 0.0
	var api := [SceneMultiplayer.new(), SceneMultiplayer.new()]
	var other := [0, 0]
	var a_in := PacketPeerUDP.new() # the line
	var a_out := PacketPeerUDP.new()
	var guest := ["", 0]
	var got := [0, 0]
	var sent := [0, 0]
	var gone := [-1.0, -1.0]
	var worst := [0.0, 0.0]
	var well := [-1.0, -1.0] # since when all came in time
	var last := [0.0, 0.0]


func _init() -> void:
	var port := 29100
	for how: String in ["host still", "guest still", "line dead"]:
		for s: float in [5.0, 10.0, 20.0, 30.0, 40.0, 50.0, 57.0, 70.0]:
			var p := Pair.new()
			p.how = how
			p.secs = s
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
					(p.api[i].multiplayer_peer as ENetMultiplayerPeer).get_peer(id).set_timeout(0, PATIENCE, PATIENCE))
				p.api[i].peer_disconnected.connect(func(_id: int) -> void:
					p.gone[i] = now()
					p.other[i] = 0)
				p.api[i].peer_packet.connect(heard.bind(p, i))
			pairs.append(p)
			port += 3
	t0 = Time.get_ticks_msec()


func now() -> float:
	return (Time.get_ticks_msec() - t0) / 1000.0


func heard(_id: int, d: PackedByteArray, p: Pair, i: int) -> void:
	if d.size() > 100:
		return
	var late := now() - d.decode_double(0)
	p.got[i] += 1
	p.last[i] = now()
	p.worst[i] = maxf(p.worst[i], late)
	if late > 0.5:
		p.well[i] = -1.0
	elif p.well[i] < 0.0:
		p.well[i] = now()


var _all_here := false
var _next_word := 1.0
var _next_stream := 1.0


func _process(_d: float) -> bool:
	OS.delay_msec(4)
	if not _all_here:
		_all_here = pairs.all(func(p: Pair) -> bool: return p.other[0] != 0 and p.other[1] != 0)
		t0 = Time.get_ticks_msec()
	var t := now()
	var word := t > _next_word
	var stream := t > _next_stream
	if word:
		_next_word += 0.2
	if stream:
		_next_stream += 0.1
	var big := PackedByteArray()
	big.resize(1200)
	for p: Pair in pairs:
		var off := t > BEFORE and t < BEFORE + p.secs
		for i in 2:
			if off and p.how == ["host still", "guest still"][i]:
				continue
			p.api[i].poll()
			if p.other[i] == 0:
				continue
			if word and t < BEFORE + p.secs + 60.0:
				var b := PackedByteArray()
				b.resize(8)
				b.encode_double(0, t)
				p.api[i].send_bytes(b, p.other[i], MultiplayerPeer.TRANSFER_MODE_RELIABLE, 1)
				p.sent[i] += 1
			if stream:
				p.api[i].send_bytes(big, p.other[i], MultiplayerPeer.TRANSFER_MODE_UNRELIABLE, 2)
		var dead: bool = off and p.how == "line dead"
		while p.a_in.get_available_packet_count() > 0:
			var x := p.a_in.get_packet()
			p.guest = [p.a_in.get_packet_ip(), p.a_in.get_packet_port()]
			if not dead:
				p.a_out.put_packet(x)
		while p.a_out.get_available_packet_count() > 0:
			var x := p.a_out.get_packet()
			if not dead and p.guest[1] > 0:
				p.a_in.set_dest_address(p.guest[0], p.guest[1])
				p.a_in.put_packet(x)
	if t < 150.0:
		return false
	for p: Pair in pairs:
		var until := BEFORE + p.secs
		var says := PackedStringArray()
		for i in 2:
			says.append("%s: %s, words %d of %d, latest by %.1f s, in time again %s" % [["host", "guest"][i],
				"kept the other" if p.gone[i] < 0.0 else "gave the other up %.1f s after the standstill began" % (p.gone[i] - BEFORE),
				p.got[i], p.sent[1 - i], p.worst[i], "never" if p.well[i] < 0.0 else "%.1f s after it ended" % (p.well[i] - until)])
		print("E %s %.0f s | %s" % [p.how, p.secs, " | ".join(says)])
	return true
