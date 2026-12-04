class_name AudioManager
extends Node
## Ambience and UI / world sounds (res://audio):
##   - daytime meadow and forest ambience, and a nighttime loop in open land
##     (quieter far out)
##   - wind ambience that fades in with the clouds at the farthest zoom
##   - hover tick, click plop, building-placed sound
##   - positional (3D) world sounds: the central fire, woodcutters' axe strokes,
##     builders' hammer knocks, the rider's horse, and the swamp monsters' wing
##     flaps (players they own). The listener stands on the ground at the camera's
##     focus point, turned with the camera (screen left = left ear); range and
##     falloff follow the zoom, so zoomed in you hear only what is near.

const DIR := "res://audio/"

var map: WorldMap
var cam_rig: CameraController

var _day_night: DayNightCycle
var _meadow: AudioStreamPlayer
var _forest: AudioStreamPlayer
var _open_night: AudioStreamPlayer
var _wind: AudioStreamPlayer
var _sfx := {}
var _listener: AudioListener3D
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
## All positional players whose range follows the zoom.
var _spatial: Array[AudioStreamPlayer3D] = []
var _forest_mix := 0.0


func setup(p_map: WorldMap, p_rig: CameraController, p_day_night: DayNightCycle) -> void:
	map = p_map
	cam_rig = p_rig
	_day_night = p_day_night
	_meadow = _player("ambient_meadow_loop", -60.0)
	_forest = _player("ambient_forest_loop", -60.0)
	_open_night = _player("ambient_open_night_loop", -60.0)
	_wind = _player("ambient_far_wind_loop", -INF)
	_meadow.play()
	_forest.play()
	_open_night.play()
	_wind.play()
	for n in ["hover", "plop_high", "builder_placing"]:
		_sfx[n] = _player(n, 0.0)
	_sfx.hover.volume_db = -20.0
	_sfx.plop_high.volume_db = -8.0
	_sfx.builder_placing.volume_db = -6.0
	_listener = AudioListener3D.new()
	_listener.name = "Listener"
	map.add_child(_listener)
	_listener.make_current()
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
	map.hovered_cell_changed.connect(func(c: WorldCell) -> void:
		if c != null:
			play("hover"))


func _player(n: String, db: float) -> AudioStreamPlayer:
	var p := AudioStreamPlayer.new()
	p.stream = load(DIR + n + ".wav")
	p.volume_db = db
	add_child(p)
	return p


## A positional player whose range should follow the zoom.
func register_3d(p: AudioStreamPlayer3D) -> void:
	p.attenuation_model = AudioStreamPlayer3D.ATTENUATION_INVERSE_DISTANCE
	p.doppler_tracking = AudioStreamPlayer3D.DOPPLER_TRACKING_DISABLED
	p.panning_strength = 1.0
	_spatial.append(p)


func play(n: String) -> void:
	if _sfx.has(n):
		var p: AudioStreamPlayer = _sfx[n]
		p.pitch_scale = randf_range(0.95, 1.05)
		p.play()


func _sync_fire() -> void:
	if map.village().hearth_cell < 0:
		_fire_sound.stop()
		return
	_fire_sound.global_position = map.fire_position() + Vector3.UP
	if not _fire_sound.playing:
		_fire_sound.play()


func _process(delta: float) -> void:
	var now := Time.get_ticks_msec()
	for i in _hammers.size():
		if _hammers[i].playing and now >= _hammer_stop[i]:
			_hammers[i].stop() # only the first knock of the file
	if map == null or map.overlay.biome_texture == null:
		return
	var center := Vector2(cam_rig.global_position.x, cam_rig.global_position.z)
	_update_listener(center)
	# Forest share around the view center (a few samples).
	var r := cam_rig.camera.size * 0.35
	var forest_at_center := map.overlay.sample_biome(center).r
	var f := forest_at_center
	for o in [Vector2(r, 0), Vector2(-r, 0), Vector2(0, r), Vector2(0, -r)]:
		f += map.overlay.sample_biome(center + o).r
	f /= 5.0
	_forest_mix = lerpf(_forest_mix, f, 1.0 - exp(-1.5 * delta))
	# Zoomed far out -> quieter ambience.
	var near := 1.0 - cam_rig.regular_zoom_fraction(cam_rig.camera.size)
	var amb := lerpf(0.35, 0.8, near) * db_to_linear(-6.0)
	var night := _day_night.night
	var day_gain := amb * (1.0 - night)
	# Lush forest interiors reach 0.6 on this mask and dense forests reach 1.0.
	var open_land := 1.0 - smoothstep(0.0, 0.6, forest_at_center)
	_meadow.volume_linear = day_gain * (1.0 - _forest_mix)
	_forest.volume_linear = day_gain * _forest_mix
	_open_night.volume_linear = amb * night * open_land
	var far_zoom := cam_rig.far_zoom_blend()
	_wind.volume_linear = db_to_linear(-15.0) * far_zoom
	var fire_db := lerpf(-13.0, -7.0, map.heat().night)
	_fire_sound.volume_linear = db_to_linear(fire_db) * (1.0 - far_zoom)


## Listener on the ground at the view's focus, facing like the camera.
func _update_listener(center: Vector2) -> void:
	var y := map.generator.surface_at(center) + 2.0
	_listener.global_transform = Transform3D(Basis(Vector3.UP, cam_rig.global_rotation.y), Vector3(center.x, y, center.y))
	# Hearing range ~ the visible area: full volume near the focus, silent
	# beyond about one screen.
	var size := cam_rig.camera.size
	for i in range(_spatial.size() - 1, -1, -1):
		if not is_instance_valid(_spatial[i]):
			_spatial.remove_at(i) # freed with its owner (a burst monster)
			continue
		var p := _spatial[i]
		p.unit_size = size * 0.22
		p.max_distance = size * 1.3
	# Keep the fire local even when a wide view includes much of the map.
	var cell_size := map.settings.cell_size
	_fire_sound.unit_size = minf(_fire_sound.unit_size, cell_size * 0.35)
	_fire_sound.max_distance = minf(_fire_sound.max_distance, cell_size * 2.0)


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
