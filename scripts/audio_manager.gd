class_name AudioManager
extends LevelAudio
## Chapter I's sound (res://audio), on top of a level's (LevelAudio: the
## listener, positional range, UI sounds); setup_world() once the day / night
## cycle is up:
##   - daytime meadow and forest ambience, and a nighttime loop in open land
##     (quieter far out)
##   - wind ambience that fades in with the clouds at the farthest zoom
##   - hover tick, click plop, building-placed sound
##   - the music crossfading from the day's track to the night's
##     (Level.music, Level.night_music) by the time of day (music_night)
##   - positional (3D) world sounds: the central fire, woodcutters' axe strokes,
##     builders' hammer knocks, the rider's horse, and the swamp monsters' wing
##     flaps (players they own). They fade as you zoom out: the listener
##     rises from the camera's focus toward the camera (LevelAudio).

var map: Land

var _day_night: DayNightCycle
var _meadow: AudioStreamPlayer
var _forest: AudioStreamPlayer
var _open_night: AudioStreamPlayer
var _wind: AudioStreamPlayer
var _fire_sound: AudioStreamPlayer3D
## Pool of positional chop players (several woodcutters at once).
var _chops: Array[AudioStreamPlayer3D] = []
## Builders' hammer knocks: the first chop of tree-chop.wav (the file holds
## five, ~0.45 s apart), pitched up into a short knock and cut off before the
## next one. Its own pool, with the time each player is cut off (msec).
const HAMMER_POOL := 6
const HAMMER_LEN := 0.22
const HAMMER_DB := -6.0
var _hammers: Array[AudioStreamPlayer3D] = []
var _hammer_stop: Array[int] = []
var _forest_mix := 0.0
## Separate pools keep simultaneous combat hits audible and survive unit deaths.
const DAMAGE_POOL := 6
var _damage_players: Dictionary = {}


## The world's ambience and sounds (after LevelAudio.setup).
func setup_world(p_map: Land, p_day_night: DayNightCycle) -> void:
	map = p_map
	_day_night = p_day_night
	_meadow = add_loop("ambient_meadow_loop", -60.0)
	_forest = add_loop("ambient_forest_loop", -60.0)
	_open_night = add_loop("ambient_open_night_loop", -60.0)
	_wind = add_loop("ambient_far_wind_loop", -INF)
	_sfx.builder_placing = add_loop("builder_placing", -6.0, false)
	_fire_sound = AudioStreamPlayer3D.new()
	_fire_sound.name = "FireSound"
	_fire_sound.stream = load(DIR + "fire_loop.wav")
	_fire_sound.volume_linear = 0.0
	_fire_sound.max_db = 0.0
	map.add_child(_fire_sound)
	register_3d(_fire_sound)
	_sync_fire()
	map.generated.connect(func(_stats: Dictionary) -> void: _sync_fire())
	for i in 4:
		var p := AudioStreamPlayer3D.new()
		p.stream = load(DIR + "tree-chop.wav")
		p.volume_db = -2.0
		map.add_child(p)
		register_3d(p)
		_chops.append(p)
	map.villagers().chop.connect(_on_chop)
	for i in HAMMER_POOL:
		var p := AudioStreamPlayer3D.new()
		p.stream = load(DIR + "tree-chop.wav")
		p.volume_db = HAMMER_DB
		map.add_child(p)
		register_3d(p)
		_hammers.append(p)
		_hammer_stop.append(0)
	map.villagers().hammered.connect(_on_hammer)
	for sound: String in ["npc_hit", "monster_shreak", "monster_hit"]:
		var players: Array[AudioStreamPlayer3D] = []
		for i in DAMAGE_POOL:
			var p := AudioStreamPlayer3D.new()
			p.stream = load(DIR + ("npc_hit" if sound == "monster_hit" else sound) + ".wav")
			p.volume_db = -6.0
			map.add_child(p)
			register_3d(p)
			players.append(p)
		_damage_players[sound] = players
	map.villagers().damaged.connect(func(pos: Vector2) -> void: _on_damage("npc_hit", pos))
	map.spearmen().damaged.connect(func(pos: Vector2) -> void: _on_damage("npc_hit", pos))
	map.monsters().damaged.connect(func(pos: Vector2) -> void:
		_on_damage("monster_shreak", pos)
		_on_damage("monster_hit", pos))
	# Nests: a monster comes out of one shrieking; a poke; one collapsing.
	map.monsters().shrieked.connect(func(pos: Vector2) -> void: _on_damage("monster_shreak", pos))
	map.nests().damaged.connect(func(pos: Vector2) -> void: _on_damage("monster_hit", pos))
	map.nests().destroyed.connect(func(n: Nests.Nest) -> void:
		_on_damage("monster_shreak", n.pos)
		_on_damage("npc_hit", n.pos))
	map.hovered_cell_changed.connect(func(c: Cell) -> void:
		if c != null:
			play("hover"))


func _sync_fire() -> void:
	if map.village().hearth_cell < 0:
		_fire_sound.stop()
		return
	_fire_sound.global_position = map.fire_position() + Vector3.UP
	if not _fire_sound.playing:
		_fire_sound.play()


func _process(delta: float) -> void:
	super._process(delta) # the listener and the positional players' range
	var now := Time.get_ticks_msec()
	for i in _hammers.size():
		if _hammers[i].playing and now >= _hammer_stop[i]:
			_hammers[i].stop() # only the first knock of the file
	if map == null or map.overlay.biome_texture == null:
		return
	var center := Vector2(rig.global_position.x, rig.global_position.z)
	# Forest share around the view center (a few samples).
	var r := rig.camera.size * 0.35
	var forest_at_center := map.overlay.sample_biome(center).r
	var f := forest_at_center
	for o in [Vector2(r, 0), Vector2(-r, 0), Vector2(0, r), Vector2(0, -r)]:
		f += map.overlay.sample_biome(center + o).r
	f /= 5.0
	_forest_mix = lerpf(_forest_mix, f, 1.0 - exp(-1.5 * delta))
	# Zoomed far out -> quieter ambience.
	var near := 1.0 - rig.regular_zoom_fraction(rig.camera.size)
	var amb := lerpf(0.35, 0.8, near) * db_to_linear(-6.0)
	var night := _day_night.night
	var day_gain := amb * (1.0 - night)
	# Lush forest interiors reach 0.6 on this mask and dense forests reach 1.0.
	var open_land := 1.0 - smoothstep(0.0, 0.6, forest_at_center)
	_meadow.volume_linear = day_gain * (1.0 - _forest_mix)
	_forest.volume_linear = day_gain * _forest_mix
	_open_night.volume_linear = amb * night * open_land
	var far_zoom := rig.far_zoom_blend()
	_wind.volume_linear = db_to_linear(-15.0) * far_zoom
	var fire_db := lerpf(-16.0, -10.0, map.heat().night)
	_fire_sound.volume_linear = db_to_linear(fire_db) * (1.0 - far_zoom)
	set_music_night(music_night(_day_night.time_of_day))


## How far the music is over to the night track (0..1) at time of day `t`:
## slowly, by the sun's height - from late afternoon (0.3) until it is
## dark (-0.35), back the same way at dawn. About 20 s each way at the
## clock's normal pace (the night itself is about a minute).
static func music_night(t: float) -> float:
	return 1.0 - smoothstep(-0.35, 0.3, -cos(t * TAU))


## A woodcutter's axe stroke at `pos`: played there (positional).
## A builder's hammer lands at map position pos: one short knock there.
func _on_hammer(pos: Vector2) -> void:
	for i in _hammers.size():
		var p := _hammers[i]
		if p.playing:
			continue
		p.global_position = Vector3(pos.x, map.generator.surface_at(pos) + 0.3, pos.y)
		p.pitch_scale = randf_range(1.45, 1.7)
		p.play()
		_hammer_stop[i] = Time.get_ticks_msec() + int(HAMMER_LEN * 1000.0)
		return


func _on_chop(pos: Vector2) -> void:
	for p in _chops:
		if not p.playing:
			p.global_position = Vector3(pos.x, map.generator.surface_at(pos) + 0.5, pos.y)
			p.pitch_scale = randf_range(0.92, 1.08)
			p.play()
			return


## A damage cry at its unit's position. Reuse a voice if the whole pool is busy.
func _on_damage(sound: String, pos: Vector2) -> void:
	var players: Array = _damage_players.get(sound, [])
	if players.is_empty():
		return
	var chosen: AudioStreamPlayer3D = players[0]
	for p: AudioStreamPlayer3D in players:
		if not p.playing:
			chosen = p
			break
	chosen.global_position = Vector3(pos.x, map.generator.surface_at(pos) + 1.0, pos.y)
	chosen.pitch_scale = randf_range(1.45, 1.55) if sound == "monster_hit" else randf_range(0.95, 1.05)
	chosen.play()
