class_name BloodPool
extends MeshInstance3D
## A pool of blood on the floor round where it is put (shaders/
## blood_pool.gdshader): spread() grows it to a radius over some seconds,
## fast at first, slowing - and it stays. Its edge moves a world texel at a
## time (pixel art). Lit like the level's stone: a level's mood that lights
## its floors with glows takes `material` too (PrologueMood.add_material).

const SHADER := preload("res://shaders/blood_pool.gdshader")
## Its first splash (m), and above the floor (so it never flickers into it).
const START := 0.12
const LIFT := 0.025

var material: ShaderMaterial
var radius := 0.0:
	set(v):
		radius = v
		material.set_shader_parameter("radius", v)


func _init() -> void:
	material = ShaderMaterial.new()
	material.shader = SHADER
	material.set_shader_parameter("seed", randf() * TAU)
	material_override = material
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


## Drawn but not seen yet (no radius), where it will spread to `to` (m):
## its shader gets built now, under the lights it will be seen in, rather
## than in the frame it first shows (a hitch of some 80 ms). Put it in view
## a while before spread().
func prime(to: float) -> void:
	_mesh_for(to)
	radius = 0.0


## Spreads out to `to` (m) over `secs`, from where it stands now (put it
## on the floor first).
func spread(to: float, secs: float) -> void:
	_mesh_for(to)
	position.y += LIFT
	material.set_shader_parameter("center", Vector2(global_position.x, global_position.z))
	radius = START
	create_tween().set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT) \
		.tween_property(self, "radius", to, secs)


func _mesh_for(to: float) -> void:
	var m := PlaneMesh.new()
	m.size = Vector2.ONE * to * 2.9 # (its lobes reach out past the radius)
	mesh = m
