class_name PlayerRider
extends Node3D
## The player: the lord on horseback (pixel sprite, 1 texel = 1 world texel so
## it stays pixel-perfect). Click on the ground to ride there: rides an A*
## path (WorldMap.player_paths) around rivers, ponds, forests and buildings,
## or as close as he can get. Faces the way it rides and bobs while moving.
## Carries a torch: a small flame and a flickering light. Plays the horse loop
## while riding.

const SPRITE := "res://sprites/characters/player.png"
const HORSE := "res://audio/horse_loop.wav"
## Where the torch hand is in the sprite (pixels from the bottom-left).
const TORCH_PX := Vector2(7, 17)

@export var speed: float = 7.0

var gen: WorldGenerator
## Path grid (set by Main); without one he rides straight.
var paths: WorldPaths
## Ground speed factor at a map point (lush forest, swamp slow him down).
var slow: Callable
var _path := PackedVector2Array()
var _path_i := 0
var _target := Vector2.ZERO
var _moving := false
var _walk_t := 0.0
var _sprite: Sprite3D
var _light: OmniLight3D
## 0 = day, 1 = night: the torch burns brighter and wider in the dark.
var night := 0.0
var _horse: AudioStreamPlayer3D
var _flicker := FastNoiseLite.new()
var _t := 0.0


func setup(p_gen: WorldGenerator, start: Vector2) -> void:
	gen = p_gen
	if _sprite == null:
		_build()
	teleport(start)


func _build() -> void:
	var texel := CameraController.SPRITE_PIXEL
	_sprite = Sprite3D.new()
	_sprite.name = "Sprite"
	_sprite.texture = load(SPRITE)
	_sprite.pixel_size = texel
	_sprite.centered = false
	var w := _sprite.texture.get_width()
	_sprite.offset = Vector2(-w * 0.5, 0)
	_sprite.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_sprite.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	_sprite.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
	_sprite.shaded = true
	_sprite.double_sided = true
	_sprite.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	add_child(_sprite)
	add_child(WorldVillagers.blob_shadow(2.4))

	# Torch flame + light at the hand (in sprite space, so it follows flips).
	var hand := Node3D.new()
	hand.name = "Torch"
	_sprite.add_child(hand)
	hand.position = Vector3((TORCH_PX.x - w * 0.5) * texel, TORCH_PX.y * texel, 0.02)
	hand.add_child(_flame())
	_light = OmniLight3D.new()
	_light.name = "TorchLight"
	_light.light_color = Color(1.0, 0.62, 0.28)
	_light.omni_range = 12.0
	_light.omni_attenuation = 0.35
	_light.position = Vector3(0, 1.0, 0)
	hand.add_child(_light)
	_flicker.frequency = 3.0

	# Positional: heard where he rides (Main registers it with the AudioManager).
	_horse = AudioStreamPlayer3D.new()
	_horse.name = "Horse"
	_horse.stream = load(HORSE)
	_horse.volume_db = -8.0
	add_child(_horse)


func teleport(p: Vector2) -> void:
	_target = p
	_moving = false
	_path = PackedVector2Array()
	position = Vector3(p.x, gen.surface_at(p), p.y)


## Ride to map point p - around obstacles, or as close as he can get.
func walk_to(p: Vector2) -> void:
	if gen == null:
		return
	_path = paths.path(map_position(), p) if paths else PackedVector2Array([p])
	_path_i = 0
	_moving = not _path.is_empty()
	if _moving:
		_target = _path[_path.size() - 1]


func is_moving() -> bool:
	return _moving


func horse_player() -> AudioStreamPlayer3D:
	return _horse


func map_position() -> Vector2:
	return Vector2(position.x, position.z)


func _process(delta: float) -> void:
	if gen == null:
		return
	_t += delta
	var here := map_position()
	if _moving:
		var step := speed * delta * (slow.call(here) as float if slow.is_valid() else 1.0)
		while _path_i < _path.size():
			var to := _path[_path_i] - here
			var d := to.length()
			if d > step:
				here += to / d * step
				_face(to)
				break
			here = _path[_path_i]
			step -= d
			_path_i += 1
		if _path_i >= _path.size():
			_moving = false
		_walk_t += delta * 10.0
	position = Vector3(here.x, gen.surface_at(here) + 0.05, here.y)
	# Trot: small bob, snapped to whole texels so the sprite stays crisp.
	var texel := CameraController.SPRITE_PIXEL
	var bob := absf(sin(_walk_t)) * 2.0 if _moving else 0.0
	_sprite.position.y = roundf(bob) * texel
	_light.light_energy = lerpf(1.4, 3.4, night) + 0.35 * _flicker.get_noise_1d(_t * 12.0)
	_light.omni_range = lerpf(12.0, 16.0, night)
	# Horse sound while riding.
	if _moving and not _horse.playing:
		_horse.play()
	elif not _moving and _horse.playing:
		_horse.stop()


## Flip the sprite so it faces the screen direction it rides in.
func _face(dir: Vector2) -> void:
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return
	var right := cam.global_basis.x
	var sx := dir.x * right.x + dir.y * right.z
	if absf(sx) > 0.05:
		_sprite.flip_h = sx < 0.0 # sprite art faces right


func _flame() -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.amount = 14
	p.lifetime = 0.35
	p.local_coords = true
	var q := QuadMesh.new()
	q.size = Vector2.ONE * CameraController.SPRITE_PIXEL * 2.0
	q.material = WorldFire._particle_mat(false)
	p.mesh = q
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	p.emission_sphere_radius = 0.06
	p.direction = Vector3.UP
	p.spread = 15.0
	p.gravity = Vector3(0, 1.5, 0)
	p.initial_velocity_min = 0.3
	p.initial_velocity_max = 0.7
	p.color_ramp = WorldFire._ramp([[0.0, Color(1.0, 0.88, 0.45, 1.0)], [0.4, Color(1.0, 0.55, 0.12, 1.0)],
		[1.0, Color(0.6, 0.12, 0.03, 0.0)]])
	return p
