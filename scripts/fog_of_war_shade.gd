class_name FogOfWarShade
extends MeshInstance3D
## Screen pass (child of the low-res render camera) that draws the fog of war
## (FogOfWar): never seen - dark, seen but out of sight - dimmed. Drawn after
## every other transparent pass (render_priority), so ground fog, smoke and
## the heat's glow are covered too.

const SHADER := preload("res://shaders/fog_of_war.gdshader")

var fog: FogOfWar
var _mat: ShaderMaterial


func _ready() -> void:
	var q := QuadMesh.new()
	q.size = Vector2(1, 1)
	mesh = q
	_mat = ShaderMaterial.new()
	_mat.shader = SHADER
	_mat.render_priority = Material.RENDER_PRIORITY_MAX
	material_override = _mat
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# Never frustum-culled: it is placed in clip space by the shader.
	custom_aabb = AABB(Vector3(-1e5, -1e5, -1e5), Vector3(2e5, 2e5, 2e5))
	position = Vector3(0, 0, -1)


func _process(_delta: float) -> void:
	visible = fog != null and fog.shading() and fog.tex_now != null
	if not visible:
		return
	_mat.set_shader_parameter("vision_prev", fog.tex_prev)
	_mat.set_shader_parameter("vision_now", fog.tex_now)
	_mat.set_shader_parameter("blend", fog.blend())
	_mat.set_shader_parameter("field_origin", fog.origin)
	_mat.set_shader_parameter("field_size", fog.size)
