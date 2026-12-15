class_name SmokePlume
extends Node3D
## A tall trail of smoke over a camp's fires (Village.add_camp), seen from
## far off by day and by night - a landmark: grey puffs rising some HEIGHT m,
## widening and leaning off with the wind; by night paler than the dark land
## and lit warm from below by the fires (Glow). It is drawn over the fog of
## war (FogOfWarShade: the same render priority, sorted after it), so it
## shows above land nobody has seen yet.
## `strength`: 2 the full trail, 1 a thin one (the fires burning low), 0
## none - set_strength(); puffs already up drift on and thin out.

## The full trail: puffs this big (m) at first, rising this fast (m/s),
## slowing (damping), pushed off sideways by the wind (m/s², x z), lasting
## LIFE s - up some HEIGHT m.
const PUFF := 2.2
const RISE := Vector2(2.3, 2.9)
const DAMP := 0.055
const WIND := Vector2(0.05, -0.02)
const LIFE := 24.0
const HEIGHT := 45.0
## Drawn after the fog of war (GeometryInstance3D.sorting_offset).
const OVER_FOG := 100000.0
## Smoke's tint by night (unshaded: it stays a little paler than the dark).
const DAY_TINT := Color(1.0, 1.0, 1.0)
const NIGHT_TINT := Color(0.62, 0.62, 0.7)

## 0 = day, 1 = deep night (Village.set_outpost_night).
var night := 0.0:
	set(v):
		night = v
		_tint()
var strength := 2
var _thick: CPUParticles3D
var _thin: CPUParticles3D
var _glow: CPUParticles3D


## Starts the trail at `at` (world space: over the fires).
func build(at: Vector3) -> void:
	for c in get_children():
		c.queue_free()
	position = at
	_thick = _column(48, PUFF, LIFE, Color(0.36, 0.34, 0.33), Color(0.6, 0.59, 0.58))
	_thick.name = "Trail"
	add_child(_thick)
	_thin = _column(20, PUFF * 0.6, LIFE * 0.75, Color(0.4, 0.38, 0.37), Color(0.62, 0.61, 0.6))
	_thin.name = "Wisp"
	add_child(_thin)
	_glow = _make_glow()
	add_child(_glow)
	set_strength(strength)
	_tint()


## 2: the full trail, 1: a thin wisp, 0: none (the puffs up drift on).
func set_strength(s: int) -> void:
	strength = clampi(s, 0, 2)
	if _thick == null:
		return
	_thick.emitting = strength >= 2
	_thin.emitting = strength >= 1
	_glow.emitting = strength >= 1


func _tint() -> void:
	if _thick == null:
		return
	var t := DAY_TINT.lerp(NIGHT_TINT, clampf(night, 0.0, 1.0))
	_thick.color = t
	_thin.color = t
	# The fires' glow on the smoke's underside: only in the dark.
	_glow.color = Color(1, 1, 1, clampf((night - 0.2) / 0.6, 0.0, 1.0))


## A rising column of `amount` puffs `size` m big lasting `life` s, dark
## (`low`) at its foot and paler (`high`) as it spreads.
func _column(amount: int, size: float, life: float, low: Color, high: Color) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.amount = amount
	p.lifetime = life
	p.preprocess = life
	p.local_coords = false
	var q := QuadMesh.new()
	q.size = Vector2(size, size)
	q.material = _mat(false)
	p.mesh = q
	p.sorting_offset = OVER_FOG
	p.sorting_use_aabb_center = false
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	p.emission_sphere_radius = 0.6
	p.direction = Vector3.UP
	p.spread = 6.0
	p.initial_velocity_min = RISE.x
	p.initial_velocity_max = RISE.y
	p.damping_min = DAMP * 0.8
	p.damping_max = DAMP * 1.2
	p.gravity = Vector3(WIND.x, 0.0, WIND.y)
	var curve := Curve.new()
	curve.max_value = 4.0
	curve.add_point(Vector2(0.0, 0.35))
	curve.add_point(Vector2(0.25, 1.2))
	curve.add_point(Vector2(1.0, 3.2))
	p.scale_amount_curve = curve
	p.scale_amount_min = 0.8
	p.scale_amount_max = 1.25
	p.color_ramp = CentralFire._ramp([[0.0, Color(low, 0.0)], [0.05, Color(low, 0.55)],
		[0.3, Color(low.lerp(high, 0.6), 0.45)], [0.7, Color(high, 0.28)], [1.0, Color(high, 0.0)]])
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return p


## The fires' warm light on the smoke's foot, by night (added light).
func _make_glow() -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.name = "Glow"
	p.amount = 12
	p.lifetime = 5.0
	p.preprocess = 5.0
	p.local_coords = false
	var q := QuadMesh.new()
	q.size = Vector2(PUFF * 1.3, PUFF * 1.3)
	q.material = _mat(true)
	p.mesh = q
	p.sorting_offset = OVER_FOG + 1.0
	p.sorting_use_aabb_center = false
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	p.emission_sphere_radius = 0.8
	p.direction = Vector3.UP
	p.spread = 8.0
	p.initial_velocity_min = RISE.x
	p.initial_velocity_max = RISE.y
	p.damping_min = DAMP
	p.damping_max = DAMP
	var curve := Curve.new()
	curve.max_value = 4.0
	curve.add_point(Vector2(0.0, 0.5))
	curve.add_point(Vector2(1.0, 1.8))
	p.scale_amount_curve = curve
	p.color_ramp = CentralFire._ramp([[0.0, Color(1.0, 0.5, 0.15, 0.0)], [0.1, Color(1.0, 0.48, 0.14, 0.32)],
		[0.5, Color(0.8, 0.3, 0.1, 0.14)], [1.0, Color(0.5, 0.18, 0.08, 0.0)]])
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return p


## The smoke's material: CentralFire's square unshaded particles, drawn
## last of all (with the fog of war) - see the top.
static func _mat(add: bool) -> StandardMaterial3D:
	var m := CentralFire._particle_mat(add)
	m.render_priority = Material.RENDER_PRIORITY_MAX
	m.disable_fog = true
	return m
