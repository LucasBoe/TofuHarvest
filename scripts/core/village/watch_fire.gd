class_name WatchFire
extends Node3D
## A fire kept burning through the night out in the wild (Village.add_camp:
## a camp's fire in its yard and those at its gaps): flames, sparks, embers,
## a thin smoke, a glow in the night air (their look: FireLook) and a warm
## light over the ground round it - faint by day, the
## camp's light at night (set `night` as the village's fires are; no
## shadows: a cube shadow is six passes, the village's fire has them). Its
## stone ring and branches are a building's (BuildingGen campfire).
## go_out(): no more wood on it - the flames sink and die over OUT_TIME s,
## the embers glow on a while (EMBER_TIME s) and a puff of smoke goes up;
## kindle() lights it again. burn_low(): it burns on, small (a camp gone
## quiet). `size` 1 is about the village's campfire.

## Its flipbooks' size (FireLook.pit_flames' k: CentralFire's) at size 1.
const BOOK_K := 0.75
## The smoke (FireLook.smoke's haze) starts in the flames' tips: this high
## at size 1 (m).
const SMOKE_Y := 1.6

## No embers drift up off it burning less than this.
const DRIFT_FROM := 0.6

## The light's reach (m, at size 1), its strength by day / at night.
const LIGHT_RANGE := 8.0
const LIGHT_DAY := 0.4
const LIGHT_NIGHT := 3.4
## Burning low: this share of its flames and light.
const LOW := 0.4
## Going out: the flames gone over OUT_TIME s, the embers' glow (this share
## of the light) fading over EMBER_TIME s more.
const OUT_TIME := 7.0
const EMBER_TIME := 45.0
const EMBER_GLOW := 0.12

## 0 = day, 1 = deep night (Village.set_outpost_night).
var night := 0.0
var size := 1.0
## Burning (or burning low); false once it is going out.
var lit := true
var _want := 1.0
## How much it burns (1 fully, LOW low, 0 out) and how the embers glow.
var _burn := 1.0
var _ember := 0.0
var _light: OmniLight3D
var _flames: CPUParticles3D
var _sparks: CPUParticles3D
var _smoke: CPUParticles3D
var _drift: CPUParticles3D
var _halo: MeshInstance3D
var _book: Node3D
var _book_step := 1.0
var _beat := FireLook.Beat.new()
var _flicker := FastNoiseLite.new()
# (Its own place in the flicker: fires lit at once must not pulse as one.)
var _t := randf() * 200.0


## Lays the fire at `at` (world space), `p_size` big. `gen`: it burns on the
## land, sooty round it; without (one up on a tower): no soot.
func build(at: Vector3, p_size: float, seed_of: int, gen: LandGenerator = null) -> void:
	for c in get_children():
		c.queue_free()
	position = at
	size = p_size
	var k := size
	_light = OmniLight3D.new()
	_light.name = "FireLight"
	_light.light_color = Color(1.0, 0.56, 0.22)
	_light.omni_range = LIGHT_RANGE * sqrt(size)
	_light.omni_attenuation = 1.0
	_light.shadow_enabled = false
	_light.position = Vector3(0, 0.9 * k, 0)
	add_child(_light)
	_flicker.seed = seed_of
	_flicker.frequency = 2.5
	_flames = _make_flames(k)
	FireLook.slim(_flames)
	add_child(_flames)
	_beat = FireLook.Beat.new()
	_book_step = 1.0
	_book = FireLook.pit_flames(BOOK_K * k)
	add_child(_book)
	_beat.sprites.assign(_book.get_children())
	_sparks = _make_sparks(k)
	FireLook.restyle_sparks(_sparks)
	add_child(_sparks)
	_beat.pops = FireLook.sparks(BOOK_K * k, true)
	add_child(_beat.pops)
	_smoke = FireLook.smoke(k, SMOKE_Y)
	add_child(_smoke)
	_drift = FireLook.drift(int(22 * k), 0.25 * k, clampf(sqrt(k), 0.5, 1.2))
	_drift.position.y = 1.2 * k
	add_child(_drift)
	_halo = FireLook.halo(4.2 * k, 0.75 * k)
	add_child(_halo)
	if gen:
		add_child(FireLook.scorch(gen, Vector2(at.x, at.z), FireLook.SCORCH_WATCH * k))
	_apply()


## How far its light keeps the monsters off (m: Monsters.lights' range).
func reach() -> float:
	return LIGHT_RANGE * sqrt(size) * 0.85 * maxf(_burn, 0.0)


## Burning at all (lit, or still dying down)?
func burning() -> bool:
	return _burn > 0.05


## No more wood on it: it dies down (after `delay` s).
func go_out(delay := 0.0) -> void:
	lit = false
	if delay > 0.0:
		await get_tree().create_timer(delay, false).timeout
		if lit:
			return # (lit again meanwhile)
	_want = 0.0


## It burns on, small.
func burn_low() -> void:
	lit = true
	_want = LOW


## Lit (again), fully.
func kindle() -> void:
	lit = true
	_want = 1.0
	_flames.emitting = true
	_sparks.emitting = true
	_smoke.emitting = true


func _process(delta: float) -> void:
	if _light == null:
		return
	_t += delta
	var was := _burn
	if _burn > _want:
		_burn = maxf(_burn - delta / OUT_TIME, _want)
	elif _burn < _want:
		_burn = minf(_burn + delta / 2.0, _want)
	if _want <= 0.0 and was > 0.0 and _burn <= 0.0:
		_ember = 1.0
		_flames.emitting = false
		_sparks.emitting = false
		_smoke.emitting = false
		# (A dying fire smokes: its puff a little thicker than the haze.)
		var puff := FireLook.smoke(size, 0.3, FireLook.HAZE_OPACITY * 2.0)
		puff.amount = 10
		puff.one_shot = true
		puff.explosiveness = 0.4
		puff.preprocess = 0.0
		FireLook.smoke_night(puff, night)
		puff.finished.connect(puff.queue_free)
		add_child(puff)
	if _ember > 0.0:
		_ember = maxf(_ember - delta / EMBER_TIME, 0.0)
	_beat.update(delta, lit and _burn >= 0.9)
	_apply()


func _apply() -> void:
	var f := 0.84 + 0.16 * _flicker.get_noise_1d(_t * 9.0) + 0.05 * sin(_t * 19.0)
	f *= 1.0 + FireLook.POP_FLARE * _beat.flare
	var glow := maxf(_burn, _ember * EMBER_GLOW)
	_light.light_energy = lerpf(LIGHT_DAY, LIGHT_NIGHT, night) * f * glow
	_light.visible = glow > 0.01
	FireLook.glow(_halo, night, f * glow)
	_drift.emitting = _burn >= DRIFT_FROM
	var k := size * clampf(_burn, 0.0, 1.0)
	_flames.scale_amount_min = 0.6 * maxf(_burn, 0.25)
	_flames.scale_amount_max = 1.3 * maxf(_burn, 0.25)
	_flames.initial_velocity_min = 0.9 * maxf(k, 0.2)
	_flames.initial_velocity_max = 2.0 * maxf(k, 0.2)
	# (Burning low or going out: the soft flames go out under
	# FireLook.SOFT_FROM, the flipbooks get smaller in steps.)
	if lit or _burn > 0.0:
		_flames.emitting = _burn >= FireLook.SOFT_FROM
	var st := FireLook.step(_burn)
	if st != _book_step:
		_book_step = st
		for sp in _beat.sprites:
			FireLook.fit(sp, st)
	_book.visible = _burn > 0.02
	FireLook.smoke_night(_smoke, night)


func _make_flames(k: float) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.name = "Flames"
	p.amount = int(48 * k) + 12
	p.lifetime = 0.85
	p.preprocess = 1.0
	var q := QuadMesh.new()
	q.size = Vector2(0.45, 0.45) * k
	q.material = CentralFire._particle_mat(false)
	p.mesh = q
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	p.emission_sphere_radius = 0.4 * k
	p.direction = Vector3.UP
	p.spread = 12.0
	p.gravity = Vector3(0, 2.2, 0) * k
	p.initial_velocity_min = 0.9 * k
	p.initial_velocity_max = 2.0 * k
	var curve := Curve.new()
	curve.add_point(Vector2(0, 1.0))
	curve.add_point(Vector2(1, 0.15))
	p.scale_amount_curve = curve
	p.color_ramp = CentralFire._ramp([[0.0, Color(1.0, 0.88, 0.45, 1.0)], [0.2, Color(1.0, 0.62, 0.15, 1.0)],
		[0.55, Color(0.92, 0.3, 0.06, 0.9)], [0.85, Color(0.6, 0.12, 0.03, 0.6)], [1.0, Color(0.3, 0.05, 0.02, 0.0)]])
	p.position.y = 0.2 * k
	return p


func _make_sparks(k: float) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.name = "Sparks"
	p.amount = int(14 * k) + 4
	p.lifetime = 1.8
	p.preprocess = 1.5
	var q := QuadMesh.new()
	q.size = Vector2.ONE * CameraController.SPRITE_PIXEL * 1.2
	q.material = CentralFire._particle_mat(true)
	p.mesh = q
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	p.emission_sphere_radius = 0.35 * k
	p.direction = Vector3.UP
	p.spread = 25.0
	p.gravity = Vector3(0.5, 1.0, 0.15)
	p.initial_velocity_min = 2.0 * k
	p.initial_velocity_max = 3.8 * k
	p.damping_min = 0.5
	p.damping_max = 1.5
	p.color_ramp = CentralFire._ramp([[0.0, Color(1.0, 0.85, 0.4, 1.0)], [0.7, Color(1.0, 0.45, 0.1, 0.9)],
		[1.0, Color(0.8, 0.2, 0.05, 0.0)]])
	p.position.y = 0.5 * k
	return p
