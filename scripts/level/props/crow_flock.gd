@tool
class_name CrowFlock
extends MultiMeshInstance3D
## Crows perched at `perches` (local positions: on the ground, a rim, a
## bench back): they peck, hop and turn about, and when the player rides
## within `scare_radius` they flap off up and away; a while after, once he
## is gone, they glide back down to their perches. Sprites from
## sprites/level/crows.png (plant_sprite.gdshader, no wind), one draw call.

const ART := preload("res://sprites/level/crows.png")
const SHADER := preload("res://shaders/plant_sprite.gdshader")
const CELL_PX := 16
enum { IDLE, PECK, HOP, WINGS_UP, WINGS_DOWN }
enum State { PERCHED, FLEEING, AWAY, RETURNING }

@export var perches: PackedVector3Array = [Vector3.ZERO]:
	set(v):
		perches = v
		if is_inside_tree():
			_setup()
@export var scare_radius := 3.4
@export var crow_seed := 1

var _crows: Array[Dictionary] = []
var _level: Level


func _validate_property(property: Dictionary) -> void:
	if property.name in [&"multimesh", &"material_override"]:
		property.usage &= ~PROPERTY_USAGE_STORAGE


func _ready() -> void:
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var n: Node = get_parent()
	while n and not n is Level:
		n = n.get_parent()
	_level = n as Level
	_setup()


func _setup() -> void:
	var texel := CameraController.SPRITE_PIXEL
	var q := QuadMesh.new()
	q.size = Vector2.ONE * CELL_PX * texel
	q.center_offset = Vector3(0, CELL_PX * texel * 0.5, 0)
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.mesh = q
	mm.instance_count = perches.size()
	multimesh = mm
	var m := ShaderMaterial.new()
	m.shader = SHADER
	m.set_shader_parameter("atlas", ART)
	m.set_shader_parameter("cells", float(ART.get_width() / CELL_PX))
	m.set_shader_parameter("cell_px", float(CELL_PX))
	m.set_shader_parameter("texel", texel)
	m.set_shader_parameter("wind", 0.0)
	material_override = m
	var rng := RandomNumberGenerator.new()
	rng.seed = crow_seed
	_crows.clear()
	for p in perches:
		_crows.append({
			"perch": p, "pos": p, "vel": Vector3.ZERO, "state": State.PERCHED,
			"frame": IDLE, "flip": rng.randf() < 0.5, "shade": rng.randf(),
			"t": rng.randf_range(0.2, 2.0), "anim": 0.0, "rng": rng.randi(),
		})
	_draw_all()


func _process(delta: float) -> void:
	if Engine.is_editor_hint() or _crows.is_empty():
		return
	var player: Node3D = _level.player if _level else null
	var pl := to_local(player.global_position) if player else Vector3(0, 0, 1e6)
	var cam := get_viewport().get_camera_3d()
	var right := global_basis.inverse() * (cam.global_basis.x if cam else Vector3.RIGHT)
	for c in _crows:
		var rng := RandomNumberGenerator.new()
		rng.seed = c.rng
		c.t -= delta
		match c.state:
			State.PERCHED:
				var d := Vector2(pl.x - c.pos.x, pl.z - c.pos.z)
				if d.length() < scare_radius:
					var away := -Vector3(d.x, 0, d.y).normalized() if d.length() > 0.01 else Vector3.FORWARD
					away = (away + Vector3(rng.randf_range(-0.4, 0.4), 0, rng.randf_range(-0.4, 0.4))).normalized()
					c.vel = away * rng.randf_range(2.6, 3.6) + Vector3.UP * rng.randf_range(2.4, 3.2)
					c.state = State.FLEEING
					c.t = 3.5
				elif c.t <= 0.0:
					_idle_step(c, rng)
			State.FLEEING:
				c.vel += Vector3.UP * 1.2 * delta
				c.pos += c.vel * delta
				_flap(c, delta, right)
				if c.t <= 0.0:
					c.state = State.AWAY
					c.t = rng.randf_range(14.0, 26.0)
			State.AWAY:
				var far := Vector2(pl.x - c.perch.x, pl.z - c.perch.z).length() > scare_radius * 2.6
				if c.t <= 0.0 and far:
					# Glide in from up high, off to one side.
					var a := rng.randf() * TAU
					c.pos = c.perch + Vector3(cos(a) * 7.0, 8.0, sin(a) * 7.0)
					c.state = State.RETURNING
					c.t = 2.6
			State.RETURNING:
				var k := clampf(1.0 - c.t / 2.6, 0.0, 1.0)
				var to: Vector3 = c.perch - c.pos
				c.vel = to / maxf(c.t, 0.05)
				c.pos += c.vel * delta
				_flap(c, delta, right)
				if c.t <= 0.0 or k >= 1.0:
					c.pos = c.perch
					c.state = State.PERCHED
					c.frame = IDLE
					c.t = rng.randf_range(0.5, 2.0)
		c.rng = rng.randi()
	_draw_all()


## Perched: stand, peck, or hop a step and maybe turn round.
func _idle_step(c: Dictionary, rng: RandomNumberGenerator) -> void:
	var r := rng.randf()
	if c.frame != IDLE:
		c.frame = IDLE
		c.t = rng.randf_range(0.6, 2.4)
	elif r < 0.45:
		c.frame = PECK
		c.t = rng.randf_range(0.18, 0.4)
	elif r < 0.7:
		c.frame = HOP
		c.t = 0.14
		if rng.randf() < 0.5:
			c.flip = not c.flip
		var p: Vector3 = c.perch
		var step := Vector3(rng.randf_range(-0.18, 0.18), 0, rng.randf_range(-0.12, 0.12))
		# Hop about the perch, never far (a rim is narrow).
		c.pos = p + (c.pos - p + step).limit_length(0.25)
	else:
		c.flip = not c.flip if rng.randf() < 0.3 else c.flip
		c.t = rng.randf_range(0.6, 2.0)


func _flap(c: Dictionary, delta: float, right: Vector3) -> void:
	c.anim += delta
	c.frame = WINGS_UP if fmod(c.anim, 0.22) < 0.11 else WINGS_DOWN
	var sx: float = c.vel.dot(right)
	if absf(sx) > 0.2:
		c.flip = sx < 0.0


func _draw_all() -> void:
	if multimesh == null:
		return
	for i in _crows.size():
		var c := _crows[i]
		var hidden: bool = c.state == State.AWAY
		var xf := Transform3D(Basis.from_scale(Vector3.ONE * (0.001 if hidden else 1.0)), c.pos)
		multimesh.set_instance_transform(i, xf)
		multimesh.set_instance_custom_data(i, Color(c.frame, c.shade, 0.0, 1.0 if c.flip else 0.0))
