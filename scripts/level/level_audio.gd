class_name LevelAudio
extends Node
## Sound for a hand-built level: the listener on the ground at the view's
## focus, turned with the camera (screen left = left ear); positional players
## whose range follows the zoom (register_3d: the horse, a level's fire or
## chant); UI sounds (play); ambience loops (add_loop). The same listener
## rules as the world map's AudioManager, without its biome ambience.

const DIR := "res://audio/"

var rig: CameraController
var ground: LevelGround

var _listener: AudioListener3D
var _sfx := {}
var _spatial: Array[AudioStreamPlayer3D] = []


func setup(p_rig: CameraController, p_ground: LevelGround) -> void:
	rig = p_rig
	ground = p_ground
	for n in ["hover", "plop_high"]:
		_sfx[n] = add_loop(n, 0.0, false)
	_sfx.hover.volume_db = -20.0
	_sfx.plop_high.volume_db = -8.0
	_listener = AudioListener3D.new()
	_listener.name = "Listener"
	add_child(_listener)
	_listener.make_current()


## A non-positional player for res://audio/<n>.wav at `db` (playing at once
## if `start`: an ambience loop).
func add_loop(n: String, db: float, start := true) -> AudioStreamPlayer:
	var p := AudioStreamPlayer.new()
	p.name = n.to_pascal_case()
	p.stream = load(DIR + n + ".wav")
	p.volume_db = db
	add_child(p)
	if start:
		p.play()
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


func _process(_delta: float) -> void:
	if rig == null:
		return
	var center := Vector2(rig.global_position.x, rig.global_position.z)
	var y := ground.height_at(center) + 2.0
	_listener.global_transform = Transform3D(Basis(Vector3.UP, rig.global_rotation.y), Vector3(center.x, y, center.y))
	# Inverse-distance loss starts outside the visible ground, so sounds at
	# the screen's edge stay audible.
	var radius := _visible_ground_radius()
	for i in range(_spatial.size() - 1, -1, -1):
		if not is_instance_valid(_spatial[i]):
			_spatial.remove_at(i)
			continue
		_spatial[i].unit_size = radius * 2.0
		_spatial[i].max_distance = radius * 4.0


func _visible_ground_radius() -> float:
	var camera := rig.camera
	var size := rig.get_viewport().get_visible_rect().size
	var half_height := camera.size * 0.5
	var half_width := half_height * size.x / maxf(size.y, 1.0)
	var ground_depth := half_height / maxf(absf(camera.global_basis.z.y), 0.1)
	return maxf(Vector2(half_width, ground_depth).length(), 1.0)
