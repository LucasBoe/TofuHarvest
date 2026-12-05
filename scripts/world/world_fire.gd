@tool
class_name WorldFire
extends Node3D
## The big fire on the central cell: a ring of stones with crossed logs,
## particle flames, sparks and smoke, and a flickering warm light. Its light
## matters most at night: set `night` (0 = day, 1 = night) from the day/night
## cycle to boost it.

const STONE := "res://meshes/foliage/rocks/2_rock.glb"
const LOG := "res://meshes/decoration/1_plank.glb"

## 0 = full day, 1 = deep night (set by DayNightCycle).
var night := 0.0
## The fire's shadows fade in from this `night` value, full at SHADOW_FULL.
const SHADOW_FROM := 0.15
const SHADOW_FULL := 0.5

var _light: OmniLight3D
var _flicker := FastNoiseLite.new()
var _t := 0.0


func build(gen: WorldGenerator, cell_id: int, at: Vector2) -> void:
	for c in get_children():
		c.queue_free()
	_light = null
	if cell_id < 0:
		return
	var s := gen.settings
	var c := gen.cells[cell_id]
	var k := s.cell_size / 9.8 # sized for the default cell
	position = Vector3(at.x, gen.surface_at(at), at.y)
	var rng := RandomNumberGenerator.new()
	rng.seed = s.world_seed + 777

	# Stone ring.
	var stone_mesh := WorldProps.model_mesh(STONE)
	var stones := 11
	for i in stones:
		var a := TAU * i / stones + rng.randf_range(-0.1, 0.1)
		var r := 1.35 * k
		var p := Vector2(cos(a), sin(a)) * r
		var mi := MeshInstance3D.new()
		mi.mesh = stone_mesh
		var sc := rng.randf_range(0.55, 0.8) * k
		var y := gen.surface_at(at + p) - position.y - 0.05
		mi.transform = Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(sc, sc * 1.2, sc)), Vector3(p.x, y, p.y))
		add_child(mi)

	# Crossed logs (a small tipi).
	var log_mesh := WorldProps.model_mesh(LOG)
	for i in 5:
		var a := TAU * i / 5.0 + rng.randf() * 0.3
		var mi := MeshInstance3D.new()
		mi.mesh = log_mesh
		var b := Basis(Vector3.UP, a) * Basis(Vector3.FORWARD, deg_to_rad(55)) * Basis.from_scale(Vector3(1.0, 1.0, 1.0) * 1.1 * k)
		mi.transform = Transform3D(b, Vector3(cos(a), 0.0, sin(a)) * 0.35 * k + Vector3(0, 0.15, 0))
		add_child(mi)

	# Glowing embers bed.
	var bed := MeshInstance3D.new()
	var disc := CylinderMesh.new()
	disc.top_radius = 0.9 * k
	disc.bottom_radius = 0.95 * k
	disc.height = 0.12
	disc.radial_segments = 12
	bed.mesh = disc
	var bed_mat := StandardMaterial3D.new()
	bed_mat.albedo_color = Color(0.25, 0.08, 0.02)
	bed_mat.emission_enabled = true
	bed_mat.emission = Color(1.0, 0.35, 0.08)
	bed_mat.emission_energy_multiplier = 1.5
	bed.mesh.surface_set_material(0, bed_mat)
	bed.position.y = 0.02
	add_child(bed)

	add_child(_flames(k))
	add_child(_sparks(k))
	add_child(_smoke(k))

	_light = OmniLight3D.new()
	_light.name = "FireLight"
	_light.light_color = Color(1.0, 0.58, 0.24)
	# Reaches the adjacent cells (about 1.5 cells from the center), no further.
	_light.omni_range = s.cell_size * (0.5 + s.heat_rings) * 1.05
	_light.omni_attenuation = 0.9
	# Shadows from the buildings and people only (not the terrain, trees and
	# rocks: WorldMap.LAYER_*), and only toward night (_process) - a cube
	# shadow is six passes of draw calls, the priciest thing in the frame.
	_light.shadow_enabled = true
	_light.shadow_caster_mask = 0xFFFFFFFF & ~(WorldMap.LAYER_TERRAIN | WorldMap.LAYER_PROPS)
	_light.position = Vector3(0, 2.2 * k, 0)
	add_child(_light)
	_flicker.seed = s.world_seed
	_flicker.frequency = 2.5


func _process(delta: float) -> void:
	if _light == null:
		return
	_t += delta
	var f := 0.85 + 0.15 * _flicker.get_noise_1d(_t * 10.0) + 0.06 * sin(_t * 23.0)
	# Barely noticeable by day, the main light source at night.
	_light.light_energy = lerpf(0.9, 4.0, night) * f
	# By day the sun's shadows rule and the fire's are lost in them: fade them
	# in with the evening, off (no shadow passes at all) in daylight.
	_light.shadow_opacity = smoothstep(SHADOW_FROM, SHADOW_FULL, night)
	_light.shadow_enabled = night > SHADOW_FROM
	_light.position.x = _flicker.get_noise_1d(_t * 6.0 + 50.0) * 0.12


## Square, unshaded particles - they read as chunky pixels in the low-res view.
static func _particle_mat(blend_add: bool) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.vertex_color_use_as_albedo = true
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD if blend_add else BaseMaterial3D.BLEND_MODE_MIX
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m.disable_receive_shadows = true
	return m


static func _ramp(stops: Array) -> Gradient:
	var offs := PackedFloat32Array()
	var cols := PackedColorArray()
	for st in stops:
		offs.append(st[0])
		cols.append(st[1])
	var g := Gradient.new()
	g.offsets = offs
	g.colors = cols
	return g


func _flames(k: float) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.name = "Flames"
	p.amount = 140
	p.lifetime = 0.95
	p.preprocess = 1.0
	var q := QuadMesh.new()
	q.size = Vector2(0.55, 0.55) * k
	# Mix (not additive): overlapping flame particles keep their colors
	# instead of saturating into a white blob.
	q.material = _particle_mat(false)
	p.mesh = q
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	p.emission_sphere_radius = 0.6 * k
	p.direction = Vector3.UP
	p.spread = 12.0
	p.gravity = Vector3(0, 2.5, 0) * k
	p.initial_velocity_min = 1.2 * k
	p.initial_velocity_max = 2.6 * k
	p.scale_amount_min = 0.7
	p.scale_amount_max = 1.4
	var curve := Curve.new()
	curve.add_point(Vector2(0, 1.0))
	curve.add_point(Vector2(1, 0.15))
	p.scale_amount_curve = curve
	p.color_ramp = _ramp([[0.0, Color(1.0, 0.88, 0.45, 1.0)], [0.2, Color(1.0, 0.62, 0.15, 1.0)],
		[0.55, Color(0.92, 0.3, 0.06, 0.9)], [0.85, Color(0.6, 0.12, 0.03, 0.6)], [1.0, Color(0.3, 0.05, 0.02, 0.0)]])
	p.position.y = 0.3 * k
	return p


func _sparks(k: float) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.name = "Sparks"
	p.amount = 40
	p.lifetime = 2.4
	p.preprocess = 2.0
	var q := QuadMesh.new()
	q.size = Vector2(0.12, 0.12)
	q.material = _particle_mat(true)
	p.mesh = q
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	p.emission_sphere_radius = 0.5 * k
	p.direction = Vector3.UP
	p.spread = 25.0
	p.gravity = Vector3(0.6, 1.2, 0.2)
	p.initial_velocity_min = 2.5 * k
	p.initial_velocity_max = 5.0 * k
	p.damping_min = 0.5
	p.damping_max = 1.5
	p.color_ramp = _ramp([[0.0, Color(1.0, 0.85, 0.4, 1.0)], [0.7, Color(1.0, 0.45, 0.1, 0.9)],
		[1.0, Color(0.8, 0.2, 0.05, 0.0)]])
	p.position.y = 0.8 * k
	return p


func _smoke(k: float) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.name = "Smoke"
	p.amount = 28
	p.lifetime = 5.0
	p.preprocess = 5.0
	var q := QuadMesh.new()
	q.size = Vector2(1.2, 1.2) * k
	q.material = _particle_mat(false)
	p.mesh = q
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	p.emission_sphere_radius = 0.4 * k
	p.direction = Vector3.UP
	p.spread = 15.0
	p.gravity = Vector3(0.5, 0.6, 0.15)
	p.initial_velocity_min = 1.0 * k
	p.initial_velocity_max = 1.8 * k
	var curve := Curve.new()
	curve.add_point(Vector2(0, 0.5))
	curve.add_point(Vector2(1, 2.2))
	p.scale_amount_curve = curve
	p.color_ramp = _ramp([[0.0, Color(0.3, 0.27, 0.25, 0.0)], [0.15, Color(0.32, 0.29, 0.27, 0.28)],
		[1.0, Color(0.45, 0.44, 0.44, 0.0)]])
	p.position.y = 2.2 * k
	return p
