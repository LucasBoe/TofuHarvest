class_name SmokePlume
extends Node3D
## A tall trail of smoke over a camp's fires (Village.add_camp), seen from
## far off by day and by night - a landmark: grey billows of dots
## (FireLook's puffs, smoke_puff.gdshader; picked 2026-12-27 from rendered
## trials), solid low down, bending, widening and thinning out as they lean
## off with the wind some HEIGHT m up. By night dimmer, the fires lighting the
## young puffs from below. It is drawn after the fog of war (FogOfWarShade:
## one render priority on), so it shows above land nobody has seen yet.
## `strength`: 2 the full trail, 1 a thin one (the fires burning low), 0
## none - set_strength(); puffs already up drift on and thin out.

## The full trail: puffs this big (m), rising this fast (m/s), slowing
## (damping), pushed off sideways by the wind (m/s², x z), lasting LIFE s -
## up some HEIGHT m; the thin one's (the wisp's) share of size and life.
const PUFF := 2.2
const RISE := Vector2(2.3, 2.9)
const DAMP := 0.055
const WIND := Vector2(0.1, -0.04)
const LIFE := 24.0
const HEIGHT := 45.0
const THIN := Vector2(0.6, 0.75)
## Its tones (lit, middle, shade) and how thick its dots stand.
const TONES := [Color(0.62, 0.62, 0.64), Color(0.47, 0.47, 0.5), Color(0.33, 0.33, 0.36)]
const DENSITY := 0.62
## Smoke's tint by night (unshaded: it stays a little paler than the dark),
## and how strongly the fires light its foot then.
const DAY_TINT := Color(1.0, 1.0, 1.0)
const NIGHT_TINT := Color(0.62, 0.62, 0.7)
const GLOW := 0.8

## 0 = day, 1 = deep night (Village.set_outpost_night).
var night := 0.0:
	set(v):
		night = v
		_tint()
var strength := 2
var _thick: CPUParticles3D
var _thin: CPUParticles3D


## Starts the trail at `at` (world space: over the fires).
func build(at: Vector3) -> void:
	for c in get_children():
		c.queue_free()
	position = at
	_thick = _column(86, PUFF, LIFE)
	_thick.name = "Trail"
	add_child(_thick)
	_thin = _column(36, PUFF * THIN.x, LIFE * THIN.y)
	_thin.name = "Wisp"
	add_child(_thin)
	set_strength(strength)
	_tint()


## 2: the full trail, 1: a thin wisp, 0: none (the puffs up drift on).
func set_strength(s: int) -> void:
	strength = clampi(s, 0, 2)
	if _thick == null:
		return
	_thick.emitting = strength >= 2
	_thin.emitting = strength >= 1


func _tint() -> void:
	if _thick == null:
		return
	var dark := clampf(night, 0.0, 1.0)
	for p: CPUParticles3D in [_thick, _thin]:
		p.color = DAY_TINT.lerp(NIGHT_TINT, dark)
		FireLook.smoke_night(p, dark, GLOW, false)


## A rising column of `amount` puffs `size` m big lasting `life` s.
func _column(amount: int, size: float, life: float) -> CPUParticles3D:
	var m := FireLook._smoke_mat(TONES, DENSITY)
	m.render_priority = Material.RENDER_PRIORITY_MAX # (after the fog of war)
	m.set_shader_parameter("dither", true)
	m.set_shader_parameter("solid_young", 1.7)
	m.set_shader_parameter("solid_age", 0.4)
	m.set_shader_parameter("glow_age", 0.12)
	# The whole trail bends slowly.
	m.set_shader_parameter("sway", 0.8)
	m.set_shader_parameter("sway_speed", 0.5)
	m.set_shader_parameter("sway_freq", 0.22)
	var p := FireLook._smoke_particles(m, size, amount, life)
	p.local_coords = false
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	p.emission_sphere_radius = 0.5
	p.spread = 4.0
	p.initial_velocity_min = RISE.x
	p.initial_velocity_max = RISE.y
	p.damping_min = DAMP * 0.8
	p.damping_max = DAMP * 1.2
	p.gravity = Vector3(WIND.x, 0.0, WIND.y)
	p.scale_amount_curve = FireLook._grow(0.35, 0.25, 1.1, 2.4)
	p.color_ramp = CentralFire._ramp([[0.0, Color(1, 1, 1, 0.0)], [0.04, Color(1, 1, 1, 1.0)],
		[0.4, Color(1, 1, 1, 0.8)], [1.0, Color(1, 1, 1, 0.0)]])
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return p
