@tool
class_name StoneSkipping
extends Node3D
## A few flat pebbles on a pond's shore: clicked (PlayerControls `units`,
## so it gets the hover outline), the player skips one across the water -
## it hops on in ever shorter arcs, a splash and a ring at every touch,
## and sinks. The node stands on the shore at the water's height; the
## stones go off along `direction` (degrees on the map: 0 = +x, 90 = +z).

## Every throw: how many times it skipped.
signal skipped(count: int)

@export var direction := 0.0
## The first hop's length (metres); each next one is HOP_SHRINK of it.
@export var first_hop := 2.4

const HOP_SHRINK := 0.72
const ARC_SHRINK := 0.55
const STONE_SPEED := 7.0
const HAND_HEIGHT := 1.3
const STONE_COLOR := Color(0.55, 0.53, 0.5)
## The chances of 0..7 skips (a flat sink to a lucky seven).
const SKIP_WEIGHTS := [0.06, 0.12, 0.2, 0.22, 0.18, 0.12, 0.07, 0.03]
const PLOP := preload("res://audio/plop_high.wav")

var throwing := false

var _sprite: Sprite3D
var _plop: AudioStreamPlayer
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	_rng.randomize()
	_sprite = Sprite3D.new()
	_sprite.name = "Pebbles"
	_sprite.texture = ImageTexture.create_from_image(_pebbles())
	_sprite.pixel_size = CameraController.SPRITE_PIXEL
	_sprite.centered = false
	_sprite.offset = Vector2(-5, -1)
	_sprite.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_sprite.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	_sprite.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
	_sprite.shaded = true
	WorldVillagers.lit(_sprite)
	add_child(_sprite)
	if Engine.is_editor_hint():
		return
	_plop = AudioStreamPlayer.new()
	_plop.stream = PLOP
	_plop.volume_db = -10.0
	add_child(_plop)


func sprite() -> Sprite3D:
	return _sprite


func map_position() -> Vector2:
	return Vector2(global_position.x, global_position.z)


## Skips a stone from `hand` (where it leaves the hand): resolves to the
## number of skips once it has sunk.
func throw(hand: Vector3) -> int:
	throwing = true
	var count := _skips()
	var dir := Vector3(cos(deg_to_rad(direction)), 0.0, sin(deg_to_rad(direction)))
	var water := global_position.y
	var stone := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = Vector3(0.16, 0.07, 0.16)
	var mat := StandardMaterial3D.new()
	mat.albedo_color = STONE_COLOR
	box.material = mat
	stone.mesh = box
	get_parent().add_child(stone)
	var at := hand
	var hop := first_hop
	var arc := 0.7
	for k in count + 1:
		var to := Vector3(at.x, water, at.z) + dir * hop
		await _arc(stone, at, to, arc, hop / STONE_SPEED)
		_splash(to, k == count)
		_plop.pitch_scale = (0.75 if k == count else 1.3 - k * 0.06) * _rng.randf_range(0.95, 1.05)
		_plop.play()
		at = to
		hop *= HOP_SHRINK
		arc *= ARC_SHRINK
	stone.queue_free()
	throwing = false
	skipped.emit(count)
	return count


func _skips() -> int:
	var r := _rng.randf()
	for i in SKIP_WEIGHTS.size():
		r -= SKIP_WEIGHTS[i]
		if r <= 0.0:
			return i
	return SKIP_WEIGHTS.size() - 1


## Flies the stone from a to b over `secs`, `height` over the line between.
func _arc(stone: Node3D, a: Vector3, b: Vector3, height: float, secs: float) -> void:
	var t := 0.0
	while t < secs:
		t += get_process_delta_time()
		var u := minf(t / secs, 1.0)
		stone.global_position = a.lerp(b, u) + Vector3.UP * height * 4.0 * u * (1.0 - u)
		stone.rotate_y(0.6)
		await get_tree().process_frame


## A ring spreading on the water and a few drops (bigger where it sinks).
func _splash(at: Vector3, sink: bool) -> void:
	var ring := MeshInstance3D.new()
	var torus := TorusMesh.new()
	torus.inner_radius = 0.16
	torus.outer_radius = 0.22
	torus.rings = 24
	torus.ring_segments = 4
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_color = Color(0.85, 0.92, 1.0, 0.8)
	torus.material = mat
	ring.mesh = torus
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	get_parent().add_child(ring)
	ring.global_position = at + Vector3.UP * 0.02
	ring.scale = Vector3(1.0, 0.15, 1.0)
	var grow := 5.0 if sink else 3.5
	var t := ring.create_tween().set_parallel()
	t.tween_property(ring, "scale", Vector3(grow, 0.15, grow), 1.1).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
	t.tween_property(mat, "albedo_color:a", 0.0, 1.1)
	t.chain().tween_callback(ring.queue_free)
	var drops := CPUParticles3D.new()
	drops.one_shot = true
	drops.emitting = true
	drops.amount = 10 if sink else 6
	drops.lifetime = 0.5
	drops.explosiveness = 1.0
	drops.direction = Vector3.UP
	drops.spread = 35.0
	drops.initial_velocity_min = 1.2
	drops.initial_velocity_max = 2.2 if sink else 1.6
	drops.gravity = Vector3(0, -9.0, 0)
	var quad := QuadMesh.new()
	quad.size = Vector2(0.06, 0.06)
	var dm := StandardMaterial3D.new()
	dm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	dm.albedo_color = Color(0.9, 0.95, 1.0)
	dm.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	quad.material = dm
	drops.mesh = quad
	get_parent().add_child(drops)
	drops.global_position = at
	get_tree().create_timer(1.0).timeout.connect(drops.queue_free)


## Three flat pebbles, in the world's pixels, with the dark outline.
static func _pebbles() -> Image:
	var rows := [
		"..........",
		"....##....",
		"...#oo#...",
		".##oxxo#..",
		"#oo#oo##o#",
		"#xxo##oxx#",
		".########.",
	]
	var img := Image.create_empty(10, rows.size(), false, Image.FORMAT_RGBA8)
	var cols := {"#": Color(0.13, 0.11, 0.12), "o": Color(0.62, 0.6, 0.56), "x": Color(0.45, 0.43, 0.41)}
	for y in rows.size():
		for x in 10:
			var c: String = rows[y][x]
			if cols.has(c):
				img.set_pixel(x, y, cols[c])
	return img
