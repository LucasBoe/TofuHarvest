class_name MultiplayerLevel
extends Sandbox
## The sandbox with others in it: two to four players on the local network
## (Net), a settlement each on the same map (LandSettings.player_starts).
## Started by Net once the host says so (Lobby). What the others see of each
## other: Neighbours. Differences to playing alone:
##   - everyone waits, paused, until all have the map (Net.go)
##   - the game's speed and the pause are everyone's: whoever changes them
##     changes them for all; the Esc menu does not stop the game
##   - crafts and arms are learned at neutral places (CraftVillages,
##     MercenaryCamps): nobody trains an arm at home without a veteran of it
##   - no new map (N), no rushing the clock (T), no spearman for free (K)

## The map's radius (cells) for so many settlements.
const RADIUS := {1: 7.5, 2: 9.0, 3: 10.5, 4: 11.5}

var neighbours: Neighbours
var craft_villages: CraftVillages
var camps: MercenaryCamps
var game_hud: MultiplayerHud


func _enter_tree() -> void:
	random_start_seed = false
	super()
	var s := ($Land as Land).settings
	s.player_starts = maxi(Net.starts, 1)
	s.player_slot = Net.seat
	s.map_radius = RADIUS[clampi(s.player_starts, 1, 4)]
	s.craft_villages = true


## (The neighbours' land is no "road in", and nobody's hamlet is out there.)
func _level_ready() -> void:
	super()
	pause_menu.pauses = false
	day_night.can_rush = false
	game_hud = MultiplayerHud.new()
	game_hud.name = "MultiplayerHud"
	ui.add_child(game_hud)
	craft_villages = CraftVillages.new()
	craft_villages.name = "CraftVillages"
	map.add_child(craft_villages)
	craft_villages.setup(self)
	camps = MercenaryCamps.new()
	camps.name = "MercenaryCamps"
	map.add_child(camps)
	camps.setup(self)
	map.spearmen().first_alone = false
	neighbours = Neighbours.new()
	neighbours.name = "Neighbours"
	map.add_child(neighbours)
	neighbours.setup(self)
	neighbours.noticed.connect(game_hud.say)
	game_hud.setup(self)
	world_input.elsewhere = neighbours.ride_to
	world_input.others_building = neighbours.building_at
	world_input.others_wall = neighbours.wall_theirs
	Net.told.connect(_on_told)
	Net.left.connect(func(_slot: int, who: String) -> void: game_hud.say("%s has left the game." % who))
	Net.closed.connect(_on_closed)
	Net.go.connect(_on_go)
	if Net.active() and not Net.running:
		get_tree().paused = true
		game_hud.wait(true)
		_say_loaded(fingerprint())
	elif Net.starts > 1 and not Net.active(): # (the host went while this map was loading)
		neighbours.alone()
		_say_gone()
	if OS.get_cmdline_user_args().has("--mp-probe"):
		add_child((load("res://tools/mp_probe.gd") as GDScript).new())
	if Level.user_args().has("mp-partner"):
		add_child((load("res://tools/mp_partner.gd") as GDScript).new())


func _exit_tree() -> void:
	Net.leave()


func _on_go() -> void:
	get_tree().paused = false
	game_hud.wait(false)
	if Net.maps_differ:
		push_warning("Multiplayer: the maps are not alike")
		game_hud.say("Careful: the maps of this game are not quite alike on all computers.")


## The frame after the map's building takes as long as the building did: only
## then is it to be seen, and only then may a game begin.
func _map_runs() -> void:
	for i in 3:
		await get_tree().process_frame


func _say_loaded(the_map: int) -> void:
	await _map_runs()
	Net.loaded(the_map)


func _say_gone() -> void:
	await _map_runs()
	await get_tree().create_timer(1.0, true, false, true).timeout
	_on_closed("The host has left the game.")


func _on_closed(why: String) -> void:
	get_tree().paused = false
	game_hud.wait(false)
	game_hud.say("%s You play on alone." % why)


## A speed just set here holds against the host's for so long (ms): it is
## still on its way there.
const SPEED_HOLDS := 1500
var _speed_set_at := -SPEED_HOLDS


## Alone again, the clock is one's own; else everyone's.
func set_game_speed(s: float) -> void:
	super(s)
	_speed_set_at = Time.get_ticks_msec()
	if Net.running:
		Net.tell(&"speed", [s])


## The host's speed, told with its clock: two changes that crossed on the way
## would leave the machines at different ones for good.
func follow_speed(s: float) -> void:
	if s == Engine.time_scale or Time.get_ticks_msec() - _speed_set_at < SPEED_HOLDS \
			or (s != 0.0 and not GAME_SPEEDS.has(s)):
		return
	super.set_game_speed(s)


func _on_told(slot: int, kind: StringName, d: Array) -> void:
	if kind != &"speed" or d.size() != 1 or typeof(d[0]) != TYPE_FLOAT:
		return
	var s: float = d[0]
	if s != 0.0 and not GAME_SPEEDS.has(s):
		return
	super.set_game_speed(s)
	game_hud.say("%s paused the game." % Net.name_of(slot) if s == 0.0 else "%s set the speed to %dx." % [Net.name_of(slot), int(s)])


func _unhandled_input(event: InputEvent) -> void:
	var k := event as InputEventKey
	if k and k.physical_keycode in [KEY_N, KEY_K]:
		return
	super(event)


## (No places to join by riding there: those are the neighbours'.)
func _arrive() -> void:
	pass


## The map in a number: alike on every machine if all is well. Rounded, so that
## the last digits of another processor's sums do not count.
func fingerprint() -> int:
	var parts := PackedInt32Array()
	for c in map.generator.cells:
		parts.append(int(c.terrain))
		parts.append(roundi(c.centroid.x * 4.0))
		parts.append(roundi(c.centroid.y * 4.0))
		parts.append(c.iron_full)
	for st in map.village().starts:
		parts.append(int(st.cell))
		for b: PlacedBuilding in st.buildings:
			parts.append(roundi(b.node.position.x * 4.0))
			parts.append(roundi(b.node.position.z * 4.0))
	for n in map.nests().list():
		parts.append(roundi(n.pos.x * 4.0))
	parts.append_array(map.village().craft_ids)
	parts.append_array(map.village().camp_ids)
	# (Their walls and gates: laid on the made map, each machine by itself.)
	for id: int in Array(map.village().craft_ids) + Array(map.village().camp_ids):
		for q in map.palisades().region_of(id):
			parts.append(roundi(q.x * 4.0))
			parts.append(roundi(q.y * 4.0))
		var gate: Vector2 = map.palisades().town_gate.get(id, Vector2.ZERO)
		parts.append(roundi(gate.x * 4.0))
		parts.append(roundi(gate.y * 4.0))
	parts.append(map.vegetation().tree_spots().size())
	# (Roads are told by their number in the road graph: numbered otherwise,
	# a neighbour's road would lie somewhere else here.)
	parts.append_array(map.generator.road_edge_a)
	parts.append_array(map.generator.road_edge_b)
	return hash(parts)
