extends "res://scripts/net/net_session.gd"
## Test: another player (or host) inside the same program, without a map: the
## real Net's code with a MultiplayerAPI of its own (tools/tests/net_*.gd).
## make() puts one into the tree; what it hears is kept in `log_`.

var log_ := [] # [ms, what, more]
var quiet := false # (does not say hello by itself)
var tells := {} # kind -> how many


static func make(tree: SceneTree, who: String, p_port: int, p_quiet := false) -> Node:
	var room := Node.new()
	room.name = "Fake_%d" % randi()
	tree.root.add_child(room)
	var api := MultiplayerAPI.create_default_interface()
	tree.set_multiplayer(api, room.get_path())
	var f: Node = load("res://tools/tests/net_fake.gd").new()
	f.name = "Net"
	f.my_name = who
	f.port = p_port
	f.quiet = p_quiet
	room.add_child(f)
	return f


func note(what: String, more: Variant = null) -> void:
	log_.append([Time.get_ticks_msec(), what, more])


func _ready() -> void:
	process_mode = PROCESS_MODE_ALWAYS
	multiplayer.peer_connected.connect(_on_peer)
	multiplayer.peer_disconnected.connect(_on_peer_gone)
	multiplayer.connected_to_server.connect(func() -> void:
		note("connected")
		if not quiet:
			_hello.rpc_id(1, VERSION, my_name))
	multiplayer.connection_failed.connect(func() -> void: _end("No answer from that address."))
	multiplayer.server_disconnected.connect(func() -> void: _end("The host has left the game."))
	joined.connect(func() -> void: note("joined", my_slot))
	closed.connect(func(why: String) -> void: note("closed", why))
	left.connect(func(slot: int, who: String) -> void: note("left", [slot, who]))
	starting.connect(func() -> void: note("starting", my_slot))
	go.connect(func() -> void: note("go"))
	told.connect(func(_s: int, kind: StringName, _d: Array) -> void: tells[kind] = int(tells.get(kind, 0)) + 1)


@rpc("authority", "call_local", "reliable")
func _start(p_seed: int, all: Dictionary) -> void:
	players = all
	for s: int in all:
		if all[s].peer == multiplayer.get_unique_id():
			my_slot = s
	starts = all.size()
	seed_ = p_seed
	playing = true
	running = false
	_ready_slots.clear()
	starting.emit()


func heard(what: String) -> Variant:
	for l: Array in log_:
		if l[1] == what:
			return l
	return null


func gone() -> void:
	leave()
	get_parent().queue_free()
