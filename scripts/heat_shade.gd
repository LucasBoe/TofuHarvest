class_name HeatShade
extends MeshInstance3D
## Screen pass (child of the low-res render camera) that shows the fire's heat
## as light vs. dark: heated cells keep their brightness, everything else is
## darkened. Deeper contrast while the heat is emphasized (H / hover fire).

const SHADER := preload("res://shaders/heat_shade.gdshader")
const GLOW_SHADER := preload("res://shaders/heat_glow.gdshader")
## Brightness outside the heat (day / night), and extra when emphasized.
const COLD_DAY := 0.96
const COLD_NIGHT := 0.8
const EMPHASIS_FACTOR := 0.85
## Warm glow added inside the heat at night (sRGB, additive).
const GLOW_NIGHT := Color(0.0675, 0.0375, 0.015)
const GLOW_DAY := Color(0.0, 0.0, 0.0)

var heat: FireHeat
## The player's torch: lights its own circle at night (optional).
var torch: Node3D
const TORCH_RADIUS := 9.0
const TORCH_STRENGTH := 0.9
## Workers with torches (optional, Villagers.torch_points).
var villagers: Object
## What the camera looks at: the torches nearest it come first (there is
## room for MAX_TORCHES; unset: in order).
var view: Node3D
const MAX_TORCHES := 48 # (heat_common.gdshaderinc)
## Spearmen with torches (optional, Spearmen.torch_points).
var spearmen: Spearmen
## The rivals' torches in a fight by night (NightFight.torch_points).
var fights: Object
var _mat: ShaderMaterial
var _glow: ShaderMaterial
var _torches := PackedVector4Array()
var _count := 0


func _ready() -> void:
	var q := QuadMesh.new()
	q.size = Vector2(1, 1)
	mesh = q
	_mat = ShaderMaterial.new()
	_mat.shader = SHADER
	_glow = ShaderMaterial.new()
	_glow.shader = GLOW_SHADER
	_mat.next_pass = _glow
	material_override = _mat
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# Never frustum-culled: it is placed in clip space by the shader.
	custom_aabb = AABB(Vector3(-1e5, -1e5, -1e5), Vector3(2e5, 2e5, 2e5))
	position = Vector3(0, 0, -1)


func _process(_delta: float) -> void:
	if heat == null or heat.field_texture == null:
		visible = false
		return
	visible = true
	_torches = PackedVector4Array()
	if is_instance_valid(torch):
		_torches.append(Vector4(torch.global_position.x, torch.global_position.z, TORCH_RADIUS, TORCH_STRENGTH))
	var all: Array = []
	for src: Object in [villagers, spearmen, fights]:
		if is_instance_valid(src):
			for t: Vector4 in src.torch_points():
				all.append(t)
	if is_instance_valid(view) and all.size() + _torches.size() > MAX_TORCHES:
		var mid := Vector2(view.global_position.x, view.global_position.z)
		all.sort_custom(func(a: Vector4, b: Vector4) -> bool:
			return Vector2(a.x, a.y).distance_squared_to(mid) < Vector2(b.x, b.y).distance_squared_to(mid))
	for t: Vector4 in all.slice(0, MAX_TORCHES - _torches.size()):
		_torches.append(t)
	var n := _torches.size()
	_torches.resize(MAX_TORCHES) # the uniform array always gets all its slots
	_count = n
	for m in [_mat, _glow]:
		m.set_shader_parameter("heat_field", heat.field_texture)
		m.set_shader_parameter("field_origin", heat.field_origin)
		m.set_shader_parameter("field_size", heat.field_size)
		m.set_shader_parameter("torches", _torches)
		m.set_shader_parameter("torch_count", _count)
	var e := lerpf(1.0, EMPHASIS_FACTOR, heat.emphasis_strength)
	_mat.set_shader_parameter("cold", lerpf(COLD_DAY, COLD_NIGHT, heat.night) * e)
	var g := GLOW_DAY.lerp(GLOW_NIGHT, heat.night) * lerpf(1.0, 1.4, heat.emphasis_strength)
	_glow.set_shader_parameter("glow", g)
