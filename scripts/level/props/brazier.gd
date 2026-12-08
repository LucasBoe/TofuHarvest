@tool
class_name Brazier
extends LevelProp
## A bronze fire bowl, on a short stone stand or straight on a post or a
## balustrade (stand off): flames and embers (particles) and a warm,
## flickering light (light_energy 0: none - each light costs draws).

@export var stand := true:
	set(v):
		stand = v
		queue_rebuild()
@export var bowl_radius := 0.4:
	set(v):
		bowl_radius = v
		queue_rebuild()
@export var light_energy := 1.6:
	set(v):
		light_energy = v
		queue_rebuild()
@export var light_range := 7.0:
	set(v):
		light_range = v
		queue_rebuild()
@export var fire_color := Color(1.0, 0.58, 0.24):
	set(v):
		fire_color = v
		queue_rebuild()
@export var tint := Color.WHITE:
	set(v):
		tint = v
		queue_rebuild()

const STAND_H := 1.6

var _light: OmniLight3D
var _flicker := FastNoiseLite.new()
var _t := 0.0


func _ready() -> void:
	super._ready()
	_flicker.frequency = 2.5
	_flicker.seed = int(global_position.x * 13.0 + global_position.z * 7.0)
	set_process(not Engine.is_editor_hint())


func _fire_y() -> float:
	return (STAND_H if stand else 0.0) + 0.06 + bowl_radius * 0.62


func _build(k: MeshKit) -> void:
	k.tint = tint
	var y := STAND_H if stand else 0.0
	if stand:
		k.box(Vector3(0, 0.08, 0), Vector3(0.5, 0.16, 0.5), MeshKit.MAT_TRIM, MeshKit.MAT_SLAB)
		k.prism(Vector3(0, 0.16, 0), 0.12, 0.08, y - 0.32, 6, MeshKit.MAT_SHAFT, -1, false)
		k.prism(Vector3(0, y - 0.16, 0), 0.08, 0.24, 0.16, 6, MeshKit.MAT_TRIM, -1, false)
	var r := bowl_radius
	k.prism(Vector3(0, y, 0), r * 0.32, r * 0.42, 0.06, 8, MeshKit.MAT_METAL, -1, false)
	k.prism(Vector3(0, y + 0.06, 0), r * 0.42, r, r * 0.55, 10, MeshKit.MAT_METAL, -1, false)
	k.prism(Vector3(0, y + 0.06 + r * 0.55, 0), r + 0.05, r + 0.05, 0.07, 10, MeshKit.MAT_METAL, MeshKit.MAT_VOID)
	_build_fire()


func _child(n: String, make: Callable) -> Node:
	var c := get_node_or_null(n)
	if c == null:
		c = make.call()
		c.name = n
		add_child(c)
	return c


func _build_fire() -> void:
	var at := Vector3(0, _fire_y(), 0)
	var r := bowl_radius
	var fire := _child("Fire", func() -> Node: return CPUParticles3D.new()) as CPUParticles3D
	fire.position = at
	fire.amount = 64
	fire.lifetime = 0.7
	fire.local_coords = false
	fire.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var q := QuadMesh.new()
	q.size = Vector2.ONE * CameraController.SPRITE_PIXEL * 2.0
	q.material = WorldFire._particle_mat(false)
	fire.mesh = q
	fire.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	fire.emission_sphere_radius = r * 0.6
	fire.direction = Vector3.UP
	fire.spread = 12.0
	fire.gravity = Vector3(0, 2.2, 0)
	fire.initial_velocity_min = 0.4
	fire.initial_velocity_max = 1.0
	fire.scale_amount_min = 1.0
	fire.scale_amount_max = 2.0
	fire.color_ramp = WorldFire._ramp([[0.0, Color(1.0, 0.92, 0.55, 1.0)], [0.3, Color(1.0, 0.6, 0.16, 1.0)],
		[0.7, Color(0.85, 0.24, 0.05, 1.0)], [1.0, Color(0.45, 0.08, 0.02, 0.0)]])
	var embers := _child("Embers", func() -> Node: return CPUParticles3D.new()) as CPUParticles3D
	embers.position = at
	embers.amount = 6
	embers.lifetime = 1.8
	embers.local_coords = false
	embers.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var e := QuadMesh.new()
	e.size = Vector2.ONE * CameraController.SPRITE_PIXEL
	e.material = WorldFire._particle_mat(false)
	embers.mesh = e
	embers.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	embers.emission_sphere_radius = r * 0.4
	embers.direction = Vector3.UP
	embers.spread = 30.0
	embers.gravity = Vector3(0.15, 0.5, 0)
	embers.initial_velocity_min = 0.6
	embers.initial_velocity_max = 1.3
	embers.color_ramp = WorldFire._ramp([[0.0, Color(1.0, 0.8, 0.4, 1.0)], [0.6, Color(1.0, 0.45, 0.1, 1.0)],
		[1.0, Color(0.6, 0.1, 0.02, 0.0)]])
	_light = get_node_or_null("Light") as OmniLight3D
	if light_energy <= 0.0:
		if _light:
			_light.queue_free()
			_light = null
		return
	_light = _child("Light", func() -> Node: return OmniLight3D.new()) as OmniLight3D
	_light.position = at + Vector3.UP * 0.6
	_light.light_color = fire_color
	_light.light_energy = light_energy
	_light.omni_range = light_range
	_light.omni_attenuation = 0.9
	_light.shadow_enabled = false


func _process(delta: float) -> void:
	_t += delta
	if _light:
		_light.light_energy = light_energy * (1.0 + 0.16 * _flicker.get_noise_1d(_t * 9.0))


func add_to_ground(g: GridGround) -> void:
	if stand:
		var st := standing(1.6)
		g.add_solid_circle(map_point(Vector3.ZERO), 0.45, st.x, st.y)
