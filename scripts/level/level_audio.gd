class_name LevelAudio
extends Node
## Sound for a hand-built level: the listener over the view's focus, rising
## toward the camera as the view widens and turned with it (screen left =
## left ear), so positional players fade as you zoom out (register_3d: the
## horse, a level's fire or chant); UI sounds (play); ambience loops (add_loop); background music
## (play_music: Level.music, crossfading to Level.night_music by
## set_music_night). The same listener rules as Chapter I's
## AudioManager, without its biome ambience.

const DIR := "res://audio/"
## The listener's height over the view's focus, along the line to the
## camera: this times the view height (camera.size).
const LISTENER_LIFT := 1.0
## Positional sounds at the view's focus are at full loudness up to this
## view height (world units); wider views fade them, 6 dB per doubling.
const FULL_ZOOM := 16.0

var rig: CameraController
var ground: LevelGround

var _listener: AudioListener3D
var _sfx := {}
var _spatial: Array[AudioStreamPlayer3D] = []
var _music: AudioStreamPlayer
var _night_music: AudioStreamPlayer
var _music_db := 0.0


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


## Background music: `stream` at `db` (looping as its import says), going on
## under the Esc menu. `night_stream`: a track that takes over at night, as
## far as set_music_night says (a level with a day / night cycle).
func play_music(stream: AudioStream, db := 0.0, night_stream: AudioStream = null) -> void:
	_music_db = db
	_music = _music_player("Music", stream)
	_music.volume_db = db
	_music.play()
	if night_stream:
		_night_music = _music_player("NightMusic", night_stream)
		_night_music.volume_linear = 0.0


## How far the music has gone over to the night track: 0 the day's, 1 the
## night's; an equal-power crossfade in between (as loud all the way). A
## track starts from its beginning as it comes in from silence and stops
## once silent.
func set_music_night(f: float) -> void:
	if _music == null or _night_music == null:
		return
	var a := clampf(f, 0.0, 1.0) * PI * 0.5
	_fade_music(_music, cos(a))
	_fade_music(_night_music, sin(a))


func _music_player(n: String, stream: AudioStream) -> AudioStreamPlayer:
	var p := get_node_or_null(n) as AudioStreamPlayer
	if p == null:
		p = AudioStreamPlayer.new()
		p.name = n
		p.process_mode = Node.PROCESS_MODE_ALWAYS
		add_child(p)
	p.stream = stream
	return p


func _fade_music(p: AudioStreamPlayer, gain: float) -> void:
	p.volume_linear = db_to_linear(_music_db) * gain
	if gain > 0.001 and not p.playing:
		p.play()
	elif gain <= 0.001 and p.playing:
		p.stop()


## A positional player, heard by the zoom-following listener (fading as the
## view widens; _process sets its reach).
func register_3d(p: AudioStreamPlayer3D) -> void:
	p.attenuation_model = AudioStreamPlayer3D.ATTENUATION_INVERSE_DISTANCE
	p.doppler_tracking = AudioStreamPlayer3D.DOPPLER_TRACKING_DISABLED
	p.panning_strength = 1.0
	_spatial.append(p)


## One of the UI sounds (setup's), `db` louder or (below 0) softer than its
## usual level.
func play(n: String, db := 0.0) -> void:
	if _sfx.has(n):
		var p: AudioStreamPlayer = _sfx[n]
		if not p.has_meta("base_db"):
			p.set_meta("base_db", p.volume_db)
		p.volume_db = float(p.get_meta("base_db")) + db
		p.pitch_scale = randf_range(0.95, 1.05)
		p.play()


func _process(_delta: float) -> void:
	if rig == null:
		return
	# The listener rises from the view's focus toward the camera as the view
	# widens, facing like the camera (screen left = left ear).
	var center := Vector2(rig.global_position.x, rig.global_position.z)
	var focus := Vector3(center.x, ground.height_at(center), center.y)
	var lift := rig.camera.size * LISTENER_LIFT
	var basis := rig.camera.global_basis
	_listener.global_transform = Transform3D(basis, focus + basis.z * lift)
	# Fixed loudness reach: full (the player's max_db) at the focus up to
	# FULL_ZOOM, then inverse distance - 6 dB quieter per doubling of the view.
	# The cut-off (Godot fades toward max_distance) scales with the view, so
	# sounds at the screen's edge keep the same share at any zoom.
	var radius := _visible_ground_radius()
	var cutoff := 4.0 * Vector2(lift, radius).length()
	for i in range(_spatial.size() - 1, -1, -1):
		var p := _spatial[i]
		if not is_instance_valid(p):
			_spatial.remove_at(i)
			continue
		p.unit_size = FULL_ZOOM * LISTENER_LIFT * db_to_linear(p.max_db)
		p.max_distance = cutoff


func _visible_ground_radius() -> float:
	var camera := rig.camera
	var size := rig.get_viewport().get_visible_rect().size
	var half_height := camera.size * 0.5
	var half_width := half_height * size.x / maxf(size.y, 1.0)
	var ground_depth := half_height / maxf(absf(camera.global_basis.z.y), 0.1)
	return maxf(Vector2(half_width, ground_depth).length(), 1.0)
