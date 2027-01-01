class_name ForgeFire
extends Node3D
## A smithy's fire (BuildingGen "forge", placed by Village.add_outpost): the
## coals' warm light over the yard (faint by day, the yard's light at
## night: set `night` as the village's fires are), a few embers lifting off
## the coals and a thin haze of smoke out of its chimney. blow(): the bellows
## worked - the coals flare up a moment, thick smoke comes out of the chimney. strike(at): the smith's hammer on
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
## The smoke of its other fires (a weapon smithy has a second furnace).
var _others: Array[CPUParticles3D] = []
## The thick smoke the bellows drive out of the chimney, while they are worked.
var _billow: CPUParticles3D
var _pumped := 0.0
const PUMP_SMOKE := 1.3 ## s it still comes after a push
var _flicker := FastNoiseLite.new()
var _t := 0.0
var _blow := 0.0


## Lays the fire on the coals at `hearth` (its smoke out at `chimney`); `more`:
## other fires of the same smithy, [hearth, chimney] each.
func build(hearth: Vector3, chimney: Vector3, seed_of: int, more: Array = []) -> void:
	_others.clear()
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
	_billow = smoke_column(1.5, 22)
	_billow.name = "Billow"
	_billow.position = chimney - hearth
	_billow.preprocess = 0.0
	_billow.emitting = false
	_billow.initial_velocity_min *= 1.5
	_billow.initial_velocity_max *= 1.5
	add_child(_billow)
	for m: Array in more:
		var e := _make_embers()
		e.position = (m[0] as Vector3) - hearth
		add_child(e)
		var s := smoke_column(0.8, 16)
		s.position = (m[1] as Vector3) - hearth
		add_child(s)
		_others.append(s)
	_sparks = _make_sparks()
	add_child(_sparks)


## The bellows worked: the coals flare up (light, embers) a moment.
func blow() -> void:
	_blow = 1.0
	_pumped = PUMP_SMOKE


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
	for s in _others:
		s.color = _smoke.color
	_pumped = maxf(_pumped - delta, 0.0)
	if _billow.emitting != (_pumped > 0.0):
		_billow.emitting = _pumped > 0.0
	_billow.color = smoke_tint(night).darkened(0.25)


## Smoke's tint by `night` (0 day .. 1 deep night): grey by day, dim and
## dark by night, as the rest of the land goes dark round it.
static func smoke_tint(v: float) -> Color:
	return Color.WHITE.lerp(SMOKE_NIGHT, clampf(v, 0.0, 1.0))


## A thin haze of smoke out of a chimney or a vent, rising and drifting off
## (FireLook.chimney_smoke): `size` m puffs, `amount` of them at a time;
## tint it by night (smoke_tint).
static func smoke_column(size: float, amount: int) -> CPUParticles3D:
	return FireLook.chimney_smoke(size, amount)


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
