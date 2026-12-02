class_name AudioManager
extends Node
## Ambience and UI / world sounds (res://audio):
##   - meadow and forest ambience loops, crossfaded by how much forest is in
##     view (fade with zoom: quieter far out)
##   - hover tick, click plop, building-placed sound
##   - positional (3D) world sounds: woodcutters' axe strokes at each worker,
##     the rider's horse. The listener stands on the ground at the camera's
##     focus point, turned with the camera (screen left = left ear); range and
##     falloff follow the zoom, so zoomed in you hear only what is near.

const DIR := "res://audio/"

var map: WorldMap
var cam_rig: CameraController

var _meadow: AudioStreamPlayer
var _forest: AudioStreamPlayer
var _sfx := {}
var _listener: AudioListener3D
## Pool of positional chop players (several woodcutters at once).
var _chops: Array[AudioStreamPlayer3D] = []
## All positional players whose range follows the zoom.
var _spatial: Array[AudioStreamPlayer3D] = []
var _forest_mix := 0.0


func setup(p_map: WorldMap, p_rig: CameraController) -> void:
	map = p_map
	cam_rig = p_rig
	_meadow = _player("ambient_meadow_loop", -60.0)
	_forest = _player("ambient_forest_loop", -60.0)
	_meadow.play()
	_forest.play()
	for n in ["hover", "plop_high", "builder_placing"]:
		_sfx[n] = _player(n, 0.0)
	_sfx.hover.volume_db = -20.0
	_sfx.plop_high.volume_db = -8.0
	_sfx.builder_placing.volume_db = -6.0
	_listener = AudioListener3D.new()
	_listener.name = "Listener"
	map.add_child(_listener)
	_listener.make_current()
	for i in 4:
		var p := AudioStreamPlayer3D.new()
		p.stream = load(DIR + "tree-chop.wav")
		p.volume_db = -2.0
		map.add_child(p)
		register_3d(p)
		_chops.append(p)
	map.villagers().chop.connect(_on_chop)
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


func _process(delta: float) -> void:
	if map == null or map.overlay.biome_texture == null:
		return
	var center := Vector2(cam_rig.global_position.x, cam_rig.global_position.z)
	_update_listener(center)
	# Forest share around the view center (a few samples).
	var r := cam_rig.camera.size * 0.35
	var f := 0.0
	for o in [Vector2.ZERO, Vector2(r, 0), Vector2(-r, 0), Vector2(0, r), Vector2(0, -r)]:
		f += map.overlay.sample_biome(center + o).r
	f /= 5.0
	_forest_mix = lerpf(_forest_mix, f, 1.0 - exp(-1.5 * delta))
	# Zoomed far out -> quieter ambience.
	var near := clampf(inverse_lerp(cam_rig.zoom_max, cam_rig.zoom_min, cam_rig.camera.size), 0.0, 1.0)
	var amb := lerpf(0.35, 0.8, near)
	_meadow.volume_db = linear_to_db(maxf(amb * (1.0 - _forest_mix), 0.0001)) - 6.0
	_forest.volume_db = linear_to_db(maxf(amb * _forest_mix, 0.0001)) - 6.0


## Listener on the ground at the view's focus, facing like the camera.
func _update_listener(center: Vector2) -> void:
	var y := map.generator.surface_at(center) + 2.0
	_listener.global_transform = Transform3D(Basis(Vector3.UP, cam_rig.global_rotation.y), Vector3(center.x, y, center.y))
	# Hearing range ~ the visible area: full volume near the focus, silent
	# beyond about one screen.
	var size := cam_rig.camera.size
	for p in _spatial:
		if is_instance_valid(p):
			p.unit_size = size * 0.22
			p.max_distance = size * 1.3


## A woodcutter's axe stroke at `pos`: played there (positional).
func _on_chop(pos: Vector2) -> void:
	for p in _chops:
		if not p.playing:
			p.global_position = Vector3(pos.x, map.generator.surface_at(pos) + 0.5, pos.y)
			p.pitch_scale = randf_range(0.92, 1.08)
			p.play()
			return
