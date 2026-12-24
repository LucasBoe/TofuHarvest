extends SceneTree
## Test: only the network layer, no game. How late does news come over a line
## that loses packets - as the game sends it today, and when the game says its
## news again itself, every 0.1 s, until the other side has confirmed it?
##   Godot --headless --path . --script res://tools/tests/net_resend.gd -- <seed> <line>
## <line>: 0 = 50 ms, 2 % lost | 1 = 80 ms, 5 % | 2 = 150 ms, 10 %. Takes about
## 80 s. PAIRS connections for each way; both sides fall silent for MAP seconds
## first, as while they make their maps. "S {json}": words, how many are missing,
## the share later than 1 s and 3 s, the worst delay of each connection (s).
const PAIRS := 12
const MAP := 6.0
const SECS := 40.0
## The first byte of the news said again: 77, what we have (u32), how many, then
## each one's number (u32) and time (f64).
const NEWS := 77
static var LINES := [[[50, 20, 2], [80, 30, 5], [150, 50, 10]][int(OS.get_cmdline_user_args()[1])]]
const WAYS := ["as it is", "own resend"]
var pairs := []
var phase := 0
var t_phase := 0
var next_word := 0.0
var next_stream := 0.0
var longest := 0.0
var was := 0.0
var refused := 0

class Pair:
	var line := []
	var way := 0
	var api := [SceneMultiplayer.new(), SceneMultiplayer.new()]
	var other := [0, 0]
	var a_in := PacketPeerUDP.new()
	var a_out := PacketPeerUDP.new()
	var guest := ["", 0]
	var under := []
	var late := [] # [when sent (s into the game), late]
	var sent := 0
	var rto := []
	var look_at := [2.0, 12.0]
	var out := [[], []] # (own resend: words not confirmed yet, each way)
	var seq := [0, 0]
	var expect := [0, 0]
	var next_own := 0.0

func _init() -> void:
	seed(int(OS.get_cmdline_user_args()[0]) if OS.get_cmdline_user_args().size() > 0 else 1)
	var port := 31000 + 200 * (int(OS.get_cmdline_user_args()[0]) * 3 + int(OS.get_cmdline_user_args()[1]))
	for line: Array in LINES:
		for way in WAYS.size():
			for n in PAIRS:
				var p := Pair.new()
				p.line = line
				p.way = way
				var h := ENetMultiplayerPeer.new()
				h.create_server(port, 3)
				p.api[0].multiplayer_peer = h
				p.a_in.bind(port + 1, "127.0.0.1", 1 << 22) # (roomy: the line itself drops nothing by overflow)
				p.a_out.bind(port + 2, "127.0.0.1", 1 << 22)
				p.a_out.set_dest_address("127.0.0.1", port)
				var g := ENetMultiplayerPeer.new()
				g.create_client("127.0.0.1", port + 1)
				p.api[1].multiplayer_peer = g
				for i in 2:
					p.api[i].root_path = ^"/root"
					p.api[i].peer_connected.connect(func(id: int) -> void:
						p.other[i] = id
						var e := (p.api[i].multiplayer_peer as ENetMultiplayerPeer).get_peer(id)
						e.set_timeout(0, 60000, 60000)
						if way == 1:
							e.throttle_configure(5000, 2, 0))
					p.api[i].peer_packet.connect(func(_id: int, d: PackedByteArray) -> void:
						if p.way == 1 and d.size() < 1200 and d.size() >= 6 and d[0] == NEWS:
							var ack := d.decode_u32(1)
							while not p.out[i].is_empty() and int(p.out[i][0][0]) < ack: p.out[i].pop_front()
							for k in d[5]:
								var id := d.decode_u32(6 + k * 12)
								if id == p.expect[i]:
									p.expect[i] += 1
									var at0 := d.decode_double(10 + k * 12)
									p.late.append([at0, now() - at0])
							return
						if d.size() == 8 and phase == 4:
							var at := d.decode_double(0)
							p.late.append([at, now() - at]))
				p.look_at = [1.0 + 7.0 * randf(), 12.0 + 7.0 * randf()]
				pairs.append(p)
				port += 3
	t_phase = Time.get_ticks_msec()

func now() -> float:
	return (Time.get_ticks_msec() - t_phase) / 1000.0

func go(n: int) -> void:
	phase = n
	t_phase = Time.get_ticks_msec()
	next_word = 0.0
	next_stream = 0.0

func peer(p: Pair, i: int) -> ENetPacketPeer:
	return (p.api[i].multiplayer_peer as ENetMultiplayerPeer).get_peer(p.other[i])

func _process(_d: float) -> bool:
	OS.delay_msec(3)
	var t := now()
	var real := Time.get_ticks_msec()
	match phase:
		0:
			if pairs.all(func(p: Pair) -> bool: return p.other[0] != 0 and p.other[1] != 0):
				go(1)
			elif t > 40.0:
				print("not all connected"); return true
		1: # the lobby
			if t > 3.0:
				go(2)
				for p: Pair in pairs: # "start", and a few words more
					for k in 3:
						p.api[0].send_bytes(PackedByteArray([1, 2, 3]), p.other[0], MultiplayerPeer.TRANSFER_MODE_RELIABLE, 1)
					p.api[0].poll()
		2: # both make their maps
			if t > MAP + 0.6:
				for p: Pair in pairs:
					for i in 2:
						p.api[i].poll()
				go(3)
		3: # a moment before the start
			if t > 0.8:
				for p: Pair in pairs:
					for i in 2:
						p.rto.append(peer(p, i).get_statistic(ENetPacketPeer.PEER_ROUND_TRIP_TIME) + 4.0 * peer(p, i).get_statistic(ENetPacketPeer.PEER_ROUND_TRIP_TIME_VARIANCE))
				go(4)
		4:
			if t > SECS + 25.0:
				report()
				return true
	t = now()
	var word := (phase == 1 or phase == 4) and t > next_word and t < SECS
	var stream := (phase == 1 or phase == 4) and t > next_stream
	if word: next_word += 0.2
	if stream: next_stream += 0.1
	var big := PackedByteArray(); big.resize(1200)
	var sheet := PackedByteArray(); sheet.resize(20000)
	var b := PackedByteArray(); b.resize(8); b.encode_double(0, t)
	if phase == 4:
		longest = maxf(longest, t - was)
	was = t
	for p: Pair in pairs:
		var look: bool = phase == 4 and not p.look_at.is_empty() and t > p.look_at[0]
		if look: p.look_at.pop_front()
		for i in 2:
			# (the host is back after MAP s, the guest a little later)
			if phase == 2 and t < (MAP if i == 0 else MAP + 0.5) and t > (0.0 if i == 0 else 0.15):
				continue
			p.api[i].poll()
			if p.other[i] == 0:
				continue
			if look:
				for n in 4:
					p.api[i].send_bytes(sheet, p.other[i], MultiplayerPeer.TRANSFER_MODE_RELIABLE, 4 if p.way == 1 else 1)
			if word and p.way == 1 and phase == 4:
				p.out[i].append([p.seq[i], t])
				p.seq[i] += 1
				p.sent += 1
			elif word:
				p.api[i].send_bytes(b, p.other[i], MultiplayerPeer.TRANSFER_MODE_RELIABLE, 1)
				if phase == 4: p.sent += 1
			if p.way == 1 and phase == 4 and (t > p.next_own or word):
				var o := PackedByteArray()
				var many: int = mini(p.out[i].size(), 80)
				o.resize(6 + many * 12)
				o[0] = NEWS
				o.encode_u32(1, p.expect[i])
				o[5] = many
				for k in many:
					o.encode_u32(6 + k * 12, p.out[i][k][0])
					o.encode_double(10 + k * 12, p.out[i][k][1])
				p.api[i].send_bytes(o, p.other[i], MultiplayerPeer.TRANSFER_MODE_UNRELIABLE, 5)
				if i == 1: p.next_own = t + 0.1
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
		if not p.under.is_empty():
			var still := []
			for u: Array in p.under:
				if u[0] > real:
					still.append(u)
				elif u[1] == 0:
					if p.a_out.put_packet(u[2]) != OK: refused += 1
				elif p.guest[1] > 0:
					p.a_in.set_dest_address(p.guest[0], p.guest[1])
					if p.a_in.put_packet(u[2]) != OK: refused += 1
			p.under = still
	return false

func report() -> void:
	print("T longest frame %.0f ms, packets refused %d" % [longest * 1000.0, refused])
	for i in range(0, pairs.size(), PAIRS):
		var first := []; var rest := []; var worst := []; var sent := 0; var rto := []
		for n in PAIRS:
			var p: Pair = pairs[i + n]
			sent += p.sent
			rto.append_array(p.rto)
			var w := 0.0
			for l: Array in p.late:
				(first if l[0] < 10.0 else rest).append(l[1])
				w = maxf(w, l[1])
			worst.append(snappedf(w, 0.1))
		worst.sort(); rto.sort()
		var over := func(a: Array, s: float) -> float: return 100.0 * a.filter(func(x: float) -> bool: return x > s).size() / maxf(a.size(), 1)
		print("S ", JSON.stringify({"line": "%d ms %d %%" % [pairs[i].line[0], pairs[i].line[2]], "way": WAYS[pairs[i].way], "words": sent, "missing": sent - first.size() - rest.size(),
			"resend_after_s": snappedf(rto[rto.size() / 2] / 1000.0, 0.01), "first10_over1s": snappedf(over.call(first, 1.0), 0.1), "first10_over3s": snappedf(over.call(first, 3.0), 0.1),
			"rest_over1s": snappedf(over.call(rest, 1.0), 0.1), "rest_over3s": snappedf(over.call(rest, 3.0), 0.1), "worst": worst}))
