class_name ForgeFire
extends Node3D
## A smithy's fire (BuildingGen "forge", placed by Village.add_outpost): the
## coals' warm light over the yard (faint by day, the yard's light at
## night: set `night` as the village's fires are), a few embers lifting off
## the coals and a thin smoke out of its chimney. blow(): the bellows
## worked - the coals flare up a moment. strike(at): the smith's hammer on
## the anvil - a spray of sparks there. Positions are world space.

## The light's reach (m) and strength by day / at night; a blow lifts it by
## BLOW_LIFT, fading over BLOW_FADE s.
const LIGHT_RANGE := 5.5
const LIGHT_DAY := 0.35
const LIGHT_NIGHT := 2.8
const BLOW_LIFT := 0.7
const BLOW_FADE := 0.6
## Smoke is unshaded: it dims toward this by deep night (smoke_tint).
const SMOKE_NIGHT := Color(0.34, 0.33, 0.36)

## 0 = day, 1 = deep night (Village.set_outpost_night).
var night := 0.0
var _light: OmniLight3D
var _embers: CPUParticles3D
var _sparks: CPUParticles3D
var _smoke: CPUParticles3D
var _flicker := FastNoiseLite.new()
var _t := 0.0
var _blow := 0.0


## Lays the fire on the coals at `hearth` (its smoke out at `chimney`).
func build(hearth: Vector3, chimney: Vector3, seed_of: int) -> void:
	for c in get_children():
		c.queue_free()
	position = hearth
	_light = OmniLight3D.new()
	_light.name = "ForgeLight"
	_light.light_color = Color(1.0, 0.55, 0.22)
	_light.omni_range = LIGHT_RANGE
	_light.omni_attenuation = 1.2
	_light.shadow_enabled = false # (a cube shadow is six passes: the camp's fire has the shadows)
	_light.position = Vector3(0, 0.55, 0.35)
	add_child(_light)
	_flicker.seed = seed_of
	_flicker.frequency = 2.5
	_embers = _make_embers()
	add_child(_embers)
	_smoke = smoke_column(0.8, 16)
	_smoke.position = chimney - hearth
	add_child(_smoke)
	_sparks = _make_sparks()
	add_child(_sparks)


## The bellows worked: the coals flare up (light, embers) a moment.
func blow() -> void:
	_blow = 1.0


## The hammer on the anvil at `at`: sparks fly off it.
func strike(at: Vector3) -> void:
	if _sparks == null:
		return
	_sparks.global_position = at
	_sparks.restart()
	_sparks.emitting = true


func _process(delta: float) -> void:
	if _light == null:
		return
	_t += delta
	_blow = maxf(_blow - delta / BLOW_FADE, 0.0)
	var f := 0.86 + 0.14 * _flicker.get_noise_1d(_t * 9.0) + 0.05 * sin(_t * 21.0)
	_light.light_energy = lerpf(LIGHT_DAY, LIGHT_NIGHT, night) * f * (1.0 + BLOW_LIFT * _blow)
	_embers.speed_scale = 1.0 + _blow * 1.5
	_smoke.color = smoke_tint(night)


## Smoke's tint by `night` (0 day .. 1 deep night): grey by day, dim and
## dark by night, as the rest of the land goes dark round it.
static func smoke_tint(v: float) -> Color:
	return Color.WHITE.lerp(SMOKE_NIGHT, clampf(v, 0.0, 1.0))


## A thin column of grey smoke rising and drifting off (a chimney, a
## charcoal clamp's vents): `size` m puffs, `amount` of them at a time.
static func smoke_column(size: float, amount: int) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.name = "Smoke"
	p.amount = amount
	p.lifetime = 5.5
	p.preprocess = 5.5
	var q := QuadMesh.new()
	q.size = Vector2(size, size)
	q.material = CentralFire._particle_mat(false)
	p.mesh = q
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	p.emission_sphere_radius = 0.08
	p.direction = Vector3.UP
	p.spread = 10.0
	p.gravity = Vector3(0.3, 0.25, 0.1)
	p.initial_velocity_min = 0.45
	p.initial_velocity_max = 0.8
	var curve := Curve.new()
	curve.add_point(Vector2(0, 0.35))
	curve.add_point(Vector2(1, 2.0))
	p.scale_amount_curve = curve
	p.color_ramp = CentralFire._ramp([[0.0, Color(0.32, 0.3, 0.28, 0.0)], [0.12, Color(0.36, 0.34, 0.32, 0.34)],
		[0.6, Color(0.44, 0.43, 0.42, 0.2)], [1.0, Color(0.5, 0.5, 0.5, 0.0)]])
	return p


## A few sparks of the coals, lifting and gone.
func _make_embers() -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.name = "Embers"
	p.amount = 10
	p.lifetime = 0.9
	p.preprocess = 1.0
	var q := QuadMesh.new()
	q.size = Vector2.ONE * CameraController.SPRITE_PIXEL
	q.material = CentralFire._particle_mat(true)
	p.mesh = q
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	p.emission_box_extents = Vector3(0.16, 0.02, 0.12)
	p.direction = Vector3.UP
	p.spread = 25.0
	p.gravity = Vector3(0.15, 0.3, 0.0)
	p.initial_velocity_min = 0.25
	p.initial_velocity_max = 0.6
	p.color_ramp = CentralFire._ramp([[0.0, Color(1.0, 0.85, 0.4, 1.0)], [0.6, Color(1.0, 0.45, 0.1, 0.9)],
		[1.0, Color(0.7, 0.15, 0.05, 0.0)]])
	return p


## The spray off the anvil (one shot each strike).
func _make_sparks() -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.name = "Sparks"
	p.emitting = false
	p.one_shot = true
	p.explosiveness = 0.95
	p.amount = 9
	p.lifetime = 0.45
	var q := QuadMesh.new()
	q.size = Vector2.ONE * CameraController.SPRITE_PIXEL
	q.material = CentralFire._particle_mat(true)
	p.mesh = q
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	p.emission_sphere_radius = 0.03
	p.direction = Vector3.UP
	p.spread = 75.0
	p.gravity = Vector3(0, -6.0, 0)
	p.initial_velocity_min = 1.0
	p.initial_velocity_max = 2.2
	p.color_ramp = CentralFire._ramp([[0.0, Color(1.0, 0.95, 0.6, 1.0)], [0.5, Color(1.0, 0.6, 0.15, 1.0)],
		[1.0, Color(0.9, 0.25, 0.05, 0.0)]])
	return p
