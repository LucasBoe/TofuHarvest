extends Node
## A game of two to four players on the local network (the autoload "Net").
## One machine hosts (ENet, PORT) and is a player too; the others find it by
## calling out on the network (UDP, FIND_PORT) or by its address. Everyone
## waits in the lobby (Lobby, scenes/lobby.tscn) until the host starts: then
## every machine makes the same map from the same seed, says so (loaded), and
## all set off together (go).
##
## Nobody runs the others' people: each machine plays its own settlement and
## tells the others what they would see of it (Neighbours). This node only
## knows who is there and passes things on:
##   Net.active()              a game (or its lobby) is on
##   Net.players               slot -> {peer, name, slot}, the host's slot 0
##   Net.my_slot
##   Net.tell(kind, data)      to all others, in order, never lost
##   Net.tell_one(slot, ..)    to one of them
##   Net.stream(kind, bytes)   to all others, often, the odd one lost
## and the matching signals `told` and `streamed` on the other machines.

## Someone came, left or is called otherwise.
signal players_changed
## In the game: this machine is connected and waits in the lobby.
signal joined
## The game is on: off to the map.
signal starting
## Everyone has the map: the clock may run.
signal go
## The connection is over (`why`, for the player).
signal closed(why: String)
## Someone left a running game.
signal left(slot: int, who: String)
signal told(slot: int, kind: StringName, data: Array)
signal streamed(slot: int, kind: int, data: PackedByteArray)
## A game found on the network: {address, name, players, playing}.
signal found(game: Dictionary)

const PORT := 24570
const FIND_PORT := 24571
const MAX_PLAYERS := 4
## Both sides must play the same: raise it with every change to what is sent.
const VERSION := 5
const LEVEL := "res://scenes/levels/multiplayer.tscn"
const LOBBY := "res://scenes/lobby.tscn"
const CALL := "tofu-harvest?"
const ANSWER := "tofu-harvest!"
const CALL_EVERY := 1.0
const NAME_MAX := 14
## A machine making its map answers nobody for a while: only gone for good
## after this long (ms).
const PATIENCE := 60000
## A guest who has the map says so again and again (ms) until the game begins.
const MAP_AGAIN := 300
## Somebody must be at the address within this (s). Once there is, the answer to
## the first hello may take PATIENCE: a host who begins just then is busy.
const JOIN_TIMEOUT := 8.0
## The settlements' colours by slot, [cloth, its shade]: what a player's
## people wear on the others' screens. One's own stay in the clan's crimson.
const COLOURS := [
	[Color("4a7fb5"), Color("2f5580")],
	[Color("c8962c"), Color("8a5a1c")],
	[Color("5f9148"), Color("3e6433")],
	[Color("d6cbb0"), Color("9a8d74")],
]
const OWN := [Color("b8296d"), Color("842178")]
const SAVE_PATH := "user://multiplayer.cfg"

var players := {}
var my_slot := -1
## What the players of this game are called, also once they have left (slot ->
## name).
var _names := {}
var my_name := ""
var seed_ := 0
## How many settlements the map starts with (those who leave later: too).
var starts := 0
## This player's slot in the game last started, also once it is over.
var seat := 0
## The map is being made or played.
var playing := false
## Everyone has loaded.
var running := false

## Dev (command line): --port=n plays there (and is found at n + 1) instead of
## PORT, for several games on one computer; --net-script=<path> adds that
## script's node here, from the start to the end of the program (tools/mplab.py).
var port := PORT
var _ready_slots := {}
var _my_map := [] # [what loaded() was told]
var _my_map_at := 0
var _lines := {} # slot -> NewsLine
var _finder: PacketPeerUDP # looks for games
var _teller: PacketPeerUDP # answers those who look (the host)
var _call_at := 0
var _join_by := 0
var _seen := {} # address -> true (found, this search)
## The host's address last joined, kept: over a VPN such as Tailscale a call to
## everyone reaches nobody, so that address is called by itself (look).
var last_address := ""
var _asked := PackedStringArray()
var _going_to := ""


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	process_priority = 1000 # (what is told in a frame goes out in it)
	var cfg := ConfigFile.new()
	cfg.load(SAVE_PATH)
	my_name = clean_name(str(cfg.get_value("player", "name", "")))
	if my_name == "":
		my_name = "Player"
	last_address = str(cfg.get_value("player", "address", "")).left(64)
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--port="):
			port = clampi(int(a.trim_prefix("--port=")), 1024, 65000)
		elif a.begins_with("--net-script=") and OS.is_debug_build():
			add_child.call_deferred((load(a.trim_prefix("--net-script=")) as GDScript).new())
	multiplayer.peer_connected.connect(_on_peer)
	multiplayer.peer_disconnected.connect(_on_peer_gone)
	multiplayer.connected_to_server.connect(func() -> void:
		_join_by = Time.get_ticks_msec() + PATIENCE
		_keep_address()
		_hello.rpc_id(1, VERSION, my_name))
	multiplayer.connection_failed.connect(func() -> void: _end("No answer from that address."))
	multiplayer.server_disconnected.connect(func() -> void: _end("The host has left the game."))


func _find_port() -> int:
	return FIND_PORT if port == PORT else port + 1


## This computer's address on Tailscale (100.64.0.0/10), "" if it isn't on it.
static func tailscale_address() -> String:
	for a in my_addresses():
		var n := a.split(".")
		if n.size() == 4 and n[0] == "100" and int(n[1]) >= 64 and int(n[1]) < 128:
			return a
	return ""


func _keep_address() -> void:
	if _going_to == "" or _going_to == "127.0.0.1" or _going_to == last_address:
		return
	last_address = _going_to
	var cfg := ConfigFile.new()
	cfg.load(SAVE_PATH)
	cfg.set_value("player", "address", last_address)
	cfg.save(SAVE_PATH)


func active() -> bool:
	return my_slot >= 0


func hosting() -> bool:
	return my_slot == 0


func set_my_name(n: String) -> void:
	n = clean_name(n)
	if n == "" or n == my_name:
		return
	my_name = n
	var cfg := ConfigFile.new()
	cfg.load(SAVE_PATH)
	cfg.set_value("player", "name", n)
	cfg.save(SAVE_PATH)


static func clean_name(n: String) -> String:
	var out := ""
	for c in n:
		var u := c.unicode_at(0)
		# (Nothing that is not to be seen, or turns the writing round: a name
		# of only that would look like none.)
		if u >= 32 and not (u >= 127 and u < 160) and not (u >= 0x200b and u <= 0x200f) \
				and not (u >= 0x2028 and u <= 0x202e) and not (u >= 0x2060 and u <= 0x206f) and u != 0xfeff:
			out += c
	return out.strip_edges().left(NAME_MAX)


func name_of(slot: int) -> String:
	if players.has(slot):
		return str(players[slot].name)
	return str(_names.get(slot, "Player %d" % (slot + 1)))


## [cloth, shade] of the player in `slot`, as seen on this machine.
func colours_of(slot: int) -> Array:
	return OWN if slot == my_slot else COLOURS[clampi(slot, 0, COLOURS.size() - 1)]


# ---------------------------------------------------------------------------
# Hosting, joining, leaving
# ---------------------------------------------------------------------------

## Opens a game on this machine. "" when done, else what went wrong.
func host() -> String:
	leave()
	var peer := ENetMultiplayerPeer.new()
	if peer.create_server(port, MAX_PLAYERS) != OK: # (one more than can play: to be told that it is full)
		return "Could not open a game. Is one running on this computer already?"
	multiplayer.multiplayer_peer = peer
	my_slot = 0
	players = {0: {"peer": 1, "name": my_name, "slot": 0}}
	_teller = PacketPeerUDP.new()
	if _teller.bind(_find_port()) != OK:
		_teller = null # (it can still be joined by address)
	players_changed.emit()
	return ""


## Goes to the game at `address`. "" when on the way (then `joined` or
## `closed`), else what went wrong.
func join(address: String) -> String:
	leave()
	address = address.strip_edges()
	if address == "":
		return "Type the host's address first."
	var peer := ENetMultiplayerPeer.new()
	if peer.create_client(address, port) != OK:
		return "That is no address."
	multiplayer.multiplayer_peer = peer
	_join_by = Time.get_ticks_msec() + int(JOIN_TIMEOUT * 1000.0)
	_going_to = address
	return ""


## Out of the game, quietly.
func leave() -> void:
	stop_looking()
	if _teller:
		_teller.close()
		_teller = null
	if multiplayer.multiplayer_peer is ENetMultiplayerPeer:
		multiplayer.multiplayer_peer.close()
	multiplayer.multiplayer_peer = OfflineMultiplayerPeer.new()
	players = {}
	my_slot = -1
	playing = false
	_join_by = 0
	_new_game()


## Nothing left of the game before.
func _new_game() -> void:
	running = false
	_ready_slots.clear()
	_my_map.clear()
	_lines.clear()


## (Deferred: not while the connection is being read.)
func _end(why: String) -> void:
	_join_by = 0
	(func() -> void:
		leave()
		closed.emit(why)).call_deferred()


func _patient(id: int) -> void:
	var peer := multiplayer.multiplayer_peer as ENetMultiplayerPeer
	if peer == null:
		return
	var p := peer.get_peer(id)
	if p:
		p.set_timeout(0, PATIENCE, PATIENCE)
		# (Else it sends ever less after a loss or a hitch, and keeps back a part
		# of what may get lost.)
		p.throttle_configure(5000, 2, 0)


func _on_peer(id: int) -> void:
	if multiplayer.is_server() or id == 1:
		_patient(id)


func _on_peer_gone(id: int) -> void:
	for slot: int in players.keys():
		if players[slot].peer != id:
			continue
		var who := name_of(slot)
		players.erase(slot)
		_ready_slots.erase(slot)
		_lines.erase(slot)
		players_changed.emit()
		if playing and slot > 0: # (the host: the whole game is over, _end says so)
			left.emit(slot, who)
			_check_ready()
	if multiplayer.is_server() and not playing:
		_roster.rpc(players)


@rpc("any_peer", "call_remote", "reliable")
func _hello(version: int, who: String) -> void:
	if not multiplayer.is_server():
		return
	var id := multiplayer.get_remote_sender_id()
	if _slot_of(id) >= 0:
		return # (he is here already: one place each)
	var why := ""
	if version != VERSION:
		why = "The host plays another version of the game."
	elif playing:
		why = "That game has begun already."
	var slot := 1
	while players.has(slot):
		slot += 1
	if why == "" and slot >= MAX_PLAYERS:
		why = "That game is full."
	if why != "":
		_refused.rpc_id(id, why)
		return
	who = clean_name(who)
	players[slot] = {"peer": id, "name": _own_name(who if who != "" else "Player"), "slot": slot}
	_roster.rpc(players)
	players_changed.emit()


## `n`, or with a number behind it if someone is called so already.
func _own_name(n: String) -> String:
	var taken := players.values().map(func(p: Dictionary) -> String: return p.name)
	var out := n
	var i := 2
	while taken.has(out):
		out = "%s %d" % [n, i]
		i += 1
	return out


@rpc("authority", "call_remote", "reliable")
func _refused(why: String) -> void:
	_end(why)


@rpc("authority", "call_remote", "reliable")
func _roster(all: Dictionary) -> void:
	var was := my_slot
	players = all
	my_slot = -1
	for slot: int in all:
		if all[slot].peer == multiplayer.get_unique_id():
			my_slot = slot
	if was < 0 and my_slot >= 0:
		_join_by = 0
		joined.emit()
	players_changed.emit()


# ---------------------------------------------------------------------------
# Start
# ---------------------------------------------------------------------------

## The host: off to the map, with everyone who is here.
func start(p_seed := -1) -> void:
	if not hosting() or playing or players.size() < 2:
		return
	# (No gaps left by those who went.)
	var slots := players.keys()
	slots.sort()
	var all := {}
	for s: int in slots:
		var p: Dictionary = players[s]
		p.slot = all.size()
		all[p.slot] = p
	_start.rpc(p_seed if p_seed >= 0 else randi() % 1000000, all)


@rpc("authority", "call_local", "reliable")
func _start(p_seed: int, all: Dictionary) -> void:
	# (It goes to everyone connected, also to one whose hello came too late.)
	if not all.values().any(func(p: Dictionary) -> bool: return p.peer == multiplayer.get_unique_id()):
		_end("That game has begun already.")
		return
	players = all
	_names.clear()
	for s: int in all:
		_names[s] = str(all[s].name)
		if all[s].peer == multiplayer.get_unique_id():
			my_slot = s
			seat = s
	starts = all.size()
	stop_looking()
	seed_ = p_seed
	playing = true
	_new_game()
	starting.emit()
	(func() -> void:
		Level.next_args = Level.user_args().merged({"seed": str(p_seed)}, true)
		LoadingScreen.swap(LEVEL, "Multiplayer")).call_deferred()


## This machine has the map; `fingerprint`: what it looks
## like (Multiplayer.fingerprint), the same everywhere if all is well.
func loaded(fingerprint: int) -> void:
	_my_map = [fingerprint]
	if hosting():
		_got_map(0, fingerprint)


## (Said until the game begins: it may get lost.)
@rpc("any_peer", "call_remote", "unreliable")
func _loaded(fingerprint: int) -> void:
	var slot := _slot_of(multiplayer.get_remote_sender_id())
	if hosting() and slot > 0:
		_got_map(slot, fingerprint)


func _got_map(slot: int, fingerprint: int) -> void:
	_ready_slots[slot] = fingerprint
	_check_ready()


func _check_ready() -> void:
	if not hosting() or not playing or running or not players.keys().all(func(s: int) -> bool: return _ready_slots.has(s)):
		return
	var same := true
	for s: int in _ready_slots:
		same = same and _ready_slots[s] == _ready_slots[0]
	_go.rpc(same)


## The maps were not all alike (another build, another kind of processor).
var maps_differ := false


@rpc("authority", "call_local", "reliable")
func _go(same: bool) -> void:
	maps_differ = not same
	if running and same:
		return # (it was under way already, see _host_plays)
	running = true
	go.emit()


## Something of the game came from the host: they play already. (Their word to
## go was lost, and comes again only after many seconds.)
func _host_plays(slot: int) -> void:
	if slot == 0 and not running and not hosting():
		_go(true)


## Who this machine still waits for before the start (names; only the host
## knows them all).
func waiting_for() -> PackedStringArray:
	var out := PackedStringArray()
	for s: int in players:
		if hosting() and not _ready_slots.has(s):
			out.append(name_of(s))
	return out


# ---------------------------------------------------------------------------
# Passing things on
# ---------------------------------------------------------------------------

func _slot_of(peer: int) -> int:
	for s: int in players:
		if players[s].peer == peer:
			return s
	return -1


## (Nothing goes out before everyone is there: they could not place it.)
func tell(kind: StringName, data: Array = []) -> void:
	if not running or players.size() < 2:
		return
	var message := var_to_bytes([kind, data])
	for slot: int in players:
		if slot != my_slot:
			_line(slot).tell(message)


func tell_one(slot: int, kind: StringName, data: Array = []) -> void:
	if running and slot != my_slot and players.has(slot):
		_line(slot).tell(var_to_bytes([kind, data]))


func stream(kind: int, data: PackedByteArray) -> void:
	if running and players.size() > 1:
		_stream.rpc(kind, data)


func _line(slot: int) -> NewsLine:
	if not _lines.has(slot):
		_lines[slot] = NewsLine.new()
	return _lines[slot]


## A piece of what a player tells (NewsLine).
@rpc("any_peer", "call_remote", "unreliable", 1)
func _tell(at: int, bytes: PackedByteArray, confirmed: int) -> void:
	var slot := _slot_of(multiplayer.get_remote_sender_id())
	if slot < 0 or not playing:
		return
	_host_plays(slot)
	for message in _line(slot).hear(at, bytes, confirmed, Time.get_ticks_msec()):
		var news: Variant = bytes_to_var(message)
		if playing and news is Array and news.size() == 2 and news[0] is StringName and news[1] is Array:
			told.emit(slot, news[0], news[1])


@rpc("any_peer", "call_remote", "unreliable", 2)
func _stream(kind: int, data: PackedByteArray) -> void:
	var slot := _slot_of(multiplayer.get_remote_sender_id())
	if slot >= 0 and playing:
		_host_plays(slot)
		streamed.emit(slot, kind, data)


# ---------------------------------------------------------------------------
# Finding games
# ---------------------------------------------------------------------------

func look() -> void:
	stop_looking()
	_seen.clear()
	_finder = PacketPeerUDP.new()
	if _finder.bind(0) != OK:
		_finder = null
		return
	_finder.set_broadcast_enabled(true)
	_asked.clear()
	if last_address.is_valid_ip_address() and not last_address.contains(":"):
		_asked.append(last_address)
	_call_at = 0


func stop_looking() -> void:
	if _finder:
		_finder.close()
		_finder = null


func _process(_delta: float) -> void:
	var now := Time.get_ticks_msec()
	if _join_by > 0 and now > _join_by:
		_end("No answer from that address.")
	if playing and not running and not hosting() and not _my_map.is_empty() and now >= _my_map_at:
		_my_map_at = now + MAP_AGAIN
		_loaded.rpc_id(1, _my_map[0])
	if running:
		for slot: int in _lines:
			if players.has(slot):
				for piece: Array in _lines[slot].due(now):
					_tell.rpc_id(players[slot].peer, piece[0], piece[1], piece[2])
	if _finder:
		if now >= _call_at:
			_call_at = now + int(CALL_EVERY * 1000.0)
			for a in _everyone() + _asked:
				_finder.set_dest_address(a, _find_port())
				_finder.put_packet(CALL.to_utf8_buffer())
		while _finder and _finder.get_available_packet_count() > 0:
			_heard(_finder.get_packet(), _finder.get_packet_ip())
	if _teller:
		while _teller.get_available_packet_count() > 0:
			var said := _teller.get_packet()
			if said.size() > 64 or said.get_string_from_utf8() != CALL:
				continue
			_teller.set_dest_address(_teller.get_packet_ip(), _teller.get_packet_port())
			_teller.put_packet((ANSWER + JSON.stringify({"name": my_name, "players": players.size(),
				"playing": playing, "version": VERSION})).to_utf8_buffer())


func _heard(packet: PackedByteArray, from: String) -> void:
	if packet.size() > 512:
		return
	var text := packet.get_string_from_utf8()
	if not text.begins_with(ANSWER):
		return
	var d: Variant = JSON.parse_string(text.substr(ANSWER.length()))
	if d is Dictionary and d.get("version") is float and int(d.version) == VERSION:
		found.emit({"address": from, "name": clean_name(str(d.get("name", ""))),
			"players": int(d.get("players", 1)), "playing": bool(d.get("playing", false))})


## The addresses a call goes to: this computer, everyone, and everyone on each
## of its networks (some systems send a call to everyone out of one only).
static func _everyone() -> PackedStringArray:
	var out := PackedStringArray(["127.0.0.1", "255.255.255.255"])
	for a in my_addresses():
		out.append(a.substr(0, a.rfind(".")) + ".255")
	return out


## This computer's addresses on its networks (IPv4; the likely ones first).
static func my_addresses() -> PackedStringArray:
	var out := PackedStringArray()
	for a in IP.get_local_addresses():
		if a.contains(":") or a.begins_with("127.") or a.begins_with("169.254."):
			continue
		if a.begins_with("192.168."):
			out.insert(0, a)
		else:
			out.append(a)
	return out
