class_name FogOfWarShade
extends MeshInstance3D
## Screen pass (child of the low-res render camera) that draws the fog of war
## (FogOfWar): never seen - dark, seen but out of sight - dimmed. Drawn after
## every other transparent pass (render_priority), so ground fog, smoke and
## the heat's glow are covered too - but for what shows over land never seen
## (SmokePlume, WalkMarker): that is one priority on. (A sorting_offset at
## the same priority did not get them over it: the camp's smoke never showed.)

const SHADER := preload("res://shaders/fog_of_war.gdshader")

## How much of the crowns over a forest road in sight goes (0..1), so one sees
## the road under them (tree_cards.gdshader).
const WAY_OPEN := 0.9

var fog: FogOfWar
var _mat: ShaderMaterial


func _ready() -> void:
	var q := QuadMesh.new()
	q.size = Vector2(1, 1)
	mesh = q
	_mat = ShaderMaterial.new()
	_mat.shader = SHADER
	_mat.render_priority = Material.RENDER_PRIORITY_MAX - 1
	material_override = _mat
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# Never frustum-culled: it is placed in clip space by the shader.
	custom_aabb = AABB(Vector3(-1e5, -1e5, -1e5), Vector3(2e5, 2e5, 2e5))
	position = Vector3(0, 0, -1)


func _process(_delta: float) -> void:
	visible = fog != null and fog.shading() and fog.tex_now != null
	var crowns := TreeCards.material()
	crowns.set_shader_parameter("way_open", WAY_OPEN if visible else 0.0)
	if not visible:
		return
	crowns.set_shader_parameter("way_mask", fog.tex_way)
	crowns.set_shader_parameter("way_seen_prev", fog.tex_prev)
	crowns.set_shader_parameter("way_seen", fog.tex_now)
	crowns.set_shader_parameter("way_blend", fog.blend())
	crowns.set_shader_parameter("way_origin", fog.origin)
	crowns.set_shader_parameter("way_size", fog.size)
	_mat.set_shader_parameter("vision_prev", fog.tex_prev)
	_mat.set_shader_parameter("vision_now", fog.tex_now)
	_mat.set_shader_parameter("blend", fog.blend())
	_mat.set_shader_parameter("field_origin", fog.origin)
	_mat.set_shader_parameter("field_size", fog.size)


## (The trees' material is shared by every map.)
func _exit_tree() -> void:
	TreeCards.material().set_shader_parameter("way_open", 0.0)
