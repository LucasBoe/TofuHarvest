class_name FireOut
extends RefCounted
## A fire put out (RoadHome: a burning ruin's): a burst of pale smoke over
## it and a long hiss - CrispyFlakes' extinguish smoke and sound. The puffs
## are the cloud sheet the build dust uses (sprites/fx/build_dust.png:
## swell, then break apart, one pass a life), each a random grey from light
## to dark; the hiss is a positional one-shot whose range follows the zoom
## like the level's other sounds (LevelAudio.register_3d).
##   FireOut.play(level, ground_point, radius)

const SHEET := preload("res://sprites/fx/build_dust.png")
const FRAMES := 9
const SOUND := preload("res://audio/fire_extinguish.wav")
## The hiss is a quiet recording (peak -26 dBFS): lifted by DB.
const DB := 10.0
## PUFFS of them, over the fire's footprint (radius, m) RISE m up, each
## living LIFE s, PUFF_PX sprite pixels across (scaled 0.65..1.25).
const PUFFS := 18
const LIFE := 0.85
const RISE := 0.6
const PUFF_PX := 44.0

static var _mat: StandardMaterial3D


static func play(level: Level, at: Vector3, radius: float) -> void:
	_puffs(level, at, radius)
	_hiss(level, at)


## One stroke at a burning fire (earth or a beater on it): a few puffs of
## steam where it lands and a short hiss (the same, cut to BEAT_HISS s and
## BEAT_DB quieter), so the fight sounds like water and earth on flames.
##   FireOut.beat(level, ground_point, radius)
const BEAT_PUFFS := 5
const BEAT_HISS := 0.5
const BEAT_DB := -7.0


static func beat(level: Level, at: Vector3, radius: float) -> void:
	_puffs(level, at, radius, BEAT_PUFFS)
	_hiss(level, at, BEAT_DB, BEAT_HISS)


static func _puffs(level: Level, at: Vector3, radius: float, amount := PUFFS) -> void:
	var p := CPUParticles3D.new()
	p.emitting = false # (only once it stands in place)
	p.one_shot = true
	p.explosiveness = 0.85
	p.amount = amount
	p.lifetime = LIFE
	var q := QuadMesh.new()
	q.size = Vector2.ONE * CameraController.SPRITE_PIXEL * PUFF_PX
	q.material = _material()
	p.mesh = q
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	p.emission_box_extents = Vector3(radius, 0.3, radius)
	p.direction = Vector3.UP
	p.spread = 65.0
	p.initial_velocity_min = 0.9
	p.initial_velocity_max = 3.0
	p.gravity = Vector3(0, 1.2, 0)
	p.scale_amount_min = 0.65
	p.scale_amount_max = 1.25
	p.anim_speed_min = 1.0
	p.anim_speed_max = 1.0
	var greys := Gradient.new()
	greys.offsets = PackedFloat32Array([0.0, 0.55, 1.0])
	greys.colors = PackedColorArray([Color(0.85, 0.85, 0.85, 0.95), Color(0.65, 0.65, 0.65, 0.65),
		Color(0.35, 0.35, 0.35, 0.0)])
	p.color_initial_ramp = greys
	level.add_child(p)
	p.global_position = at + Vector3.UP * RISE
	p.emitting = true
	p.finished.connect(p.queue_free)


static func _hiss(level: Level, at: Vector3, db := 0.0, secs := 0.0) -> void:
	var s := AudioStreamPlayer3D.new()
	s.stream = SOUND
	s.volume_db = DB + db
	s.pitch_scale = randf_range(0.95, 1.05) if secs <= 0.0 else randf_range(1.05, 1.3)
	level.add_child(s)
	s.global_position = at + Vector3.UP
	if level.audio:
		level.audio.register_3d(s)
	s.finished.connect(s.queue_free)
	s.play(0.0 if secs <= 0.0 else randf_range(0.0, 0.3))
	if secs > 0.0:
		# (cut short: faded out, then gone)
		var tw := s.create_tween()
		tw.tween_interval(secs * 0.6)
		tw.tween_property(s, "volume_db", s.volume_db - 30.0, secs * 0.4)
		tw.tween_callback(s.queue_free)


static func _material() -> StandardMaterial3D:
	if _mat == null:
		_mat = StandardMaterial3D.new()
		_mat.albedo_texture = SHEET
		_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
		_mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
		_mat.particles_anim_h_frames = FRAMES
		_mat.particles_anim_v_frames = 1
		_mat.particles_anim_loop = false
		_mat.vertex_color_use_as_albedo = true
	return _mat
