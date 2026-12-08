@tool
class_name RuneDais
extends LevelProp
## A round stone dais with a step ring, its top carved with glowing runes
## (rune_circle.gdshader), lighting the court around it with a warm,
## shadow-casting glow. The player can ride up onto it.

@export var radius := 2.6:
	set(v):
		radius = v
		queue_rebuild()
@export var height := 0.34:
	set(v):
		height = v
		queue_rebuild()
@export var step_width := 0.55:
	set(v):
		step_width = v
		queue_rebuild()
@export var step_height := 0.17:
	set(v):
		step_height = v
		queue_rebuild()
@export var glow_color := Color(1.0, 0.78, 0.45):
	set(v):
		glow_color = v
		queue_rebuild()
## Rune glow (emission strength).
@export var glow := 1.0:
	set(v):
		glow = v
		queue_rebuild()
@export var light_energy := 2.4:
	set(v):
		light_energy = v
		queue_rebuild()
@export var light_range := 14.0:
	set(v):
		light_range = v
		queue_rebuild()
@export var light_shadows := true:
	set(v):
		light_shadows = v
		queue_rebuild()
@export var tint := Color.WHITE:
	set(v):
		tint = v
		queue_rebuild()

const SIDES := 32
const RUNES := preload("res://shaders/rune_circle.gdshader")

var _top: MeshInstance3D
var _light: OmniLight3D
var _top_mat: ShaderMaterial


func _build(k: MeshKit) -> void:
	k.tint = tint
	k.prism(Vector3.ZERO, radius + step_width, radius + step_width, step_height, SIDES, MeshKit.MAT_TRIM, MeshKit.MAT_SLAB)
	k.prism(Vector3(0, step_height, 0), radius + 0.06, radius, height - step_height, SIDES, MeshKit.MAT_TRIM, -1, false)
	# The carved top: its own mesh and material. (Children made here are
	# not saved with the scene; after a script reload they are found again.)
	if _top == null:
		_top = get_node_or_null("RuneTop") as MeshInstance3D
		if _top:
			_top_mat = _top.material_override as ShaderMaterial
	if _top == null:
		_top = MeshInstance3D.new()
		_top.name = "RuneTop"
		_top.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(_top)
		_top_mat = ShaderMaterial.new()
		_top_mat.shader = RUNES
		_top.material_override = _top_mat
	var t := MeshKit.new()
	t.disc(Vector3(0, height, 0), radius, SIDES, 0)
	_top.mesh = t.commit()
	_top_mat.set_shader_parameter("radius", radius)
	_top_mat.set_shader_parameter("glow_color", glow_color)
	_top_mat.set_shader_parameter("glow", glow)
	if _light == null:
		_light = get_node_or_null("Glow") as OmniLight3D
	if _light == null:
		_light = OmniLight3D.new()
		_light.name = "Glow"
		add_child(_light)
	_light.position = Vector3(0, height + 2.6, 0)
	_light.light_color = glow_color
	_light.light_energy = light_energy
	_light.omni_range = light_range
	_light.omni_attenuation = 1.2
	_light.shadow_enabled = light_shadows
	# (Dual-paraboloid omni shadows are unsupported in Compatibility.)
	_light.omni_shadow_mode = OmniLight3D.SHADOW_CUBE
	_light.shadow_bias = 0.05
	_light.shadow_normal_bias = 1.0


## The glow's light (a scenario may dim it, pulse it, put it out).
func light() -> OmniLight3D:
	return _light


func set_glow(amount: float) -> void:
	glow = amount


func add_to_ground(g: GridGround) -> void:
	var c := map_point(Vector3.ZERO)
	var base := global_position.y
	g.add_raised_disc(c, radius + step_width, base + step_height)
	g.add_raised_disc(c, radius, base + height)
