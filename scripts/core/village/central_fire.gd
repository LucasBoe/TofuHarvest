@tool
class_name CentralFire
extends Node3D
## The big fire on the central cell: a ring of stones round charred logs
## on an ash bed, its flames, sparks, embers and smoke, its glow in the
## night air and the soot round it (their look: FireLook), and a flickering
## warm light. Its light matters most at night: set `night`
## (0 = day, 1 = night) from the day/night cycle to boost it. build()'s
## `size` makes a smaller one (a campfire).

const STONE := "res://meshes/foliage/rocks/2_rock.glb"

## 0 = full day, 1 = deep night (set by DayNightCycle).
var night := 0.0
## Whether it casts shadows at night (the dearest thing in a frame: of
## several settlements' fires only the nearest does, Chapter1).
var shadows := true
## 0 = burning, 1 = down to embers (Hearth: no wood): less light, small flames.
var low := 0.0
var _low_shown := 0.0
## Its light as it burns out (burn_out): 1 burning, 0 out.
var _glow := 1.0
## The fire's shadows fade in from this `night` value, full at SHADOW_FULL.
const SHADOW_FROM := 0.15
const SHADOW_FULL := 0.5

var _light: OmniLight3D
var _flicker := FastNoiseLite.new()
# (Its own place in the flicker: fires lit at once must not pulse as one.)
var _t := randf() * 200.0
## The flipbooks' frames, the logs settling (FireLook.Beat); its smoke
## (lit by night: FireLook.smoke_night) and its logs' and bed's char
## (cooling as it burns out).
var _beat := FireLook.Beat.new()
var _smoke: CPUParticles3D
var _chars: Array[ShaderMaterial] = []
var _halo: MeshInstance3D
## A burning building's heat, glowing far round it (FireLook.heat).
var _heat: MeshInstance3D
var _drift: CPUParticles3D
## A burning building's roof frame, beside this node (RoofFrame): its light
## jumps by FRAME_FLASH (by day, by night) as a rafter comes down.
var _frame: RoofFrame
const FRAME_FLASH := Vector2(1.6, 4.0)
## The flipbooks' size step shown (FireLook.step); a burning building's
## scale they were fitted to (being put out, it shrinks: Village.ruins).
var _book_step := 1.0
var _blazing := false
var _fit_scale := 1.0

## A burning building (build's `area`): flames in BLAZE_CLUMPS clumps of
## BLAZE_CLUMP particles at random spots on the ash - the beams still
## burning - and low ones licking over BLAZE_SHARE of it, BLAZE_LOW of them;
## sparks off all of it; smoke darker and thicker than a fire pit's.
const BLAZE_CLUMPS := 5
const BLAZE_CLUMP := 46
const BLAZE_SHARE := 0.8
const BLAZE_LOW := 90
## A burning building is a disaster, a fire pit is home (the user: the fires
## to put out must not look like the one to keep): its flames redder, their
## tips going to soot; dark billows of smoke (FireLook.blaze_smoke); a red
## light.
const BLAZE_FLAMES := [[0.0, Color(1.0, 0.74, 0.32, 1.0)], [0.18, Color(0.98, 0.42, 0.08, 1.0)],
	[0.45, Color(0.78, 0.16, 0.04, 0.95)], [0.72, Color(0.3, 0.07, 0.03, 0.8)], [1.0, Color(0.06, 0.05, 0.05, 0.0)]]
const BLAZE_LIGHT := Color(1.0, 0.4, 0.16)


## `bare`: flames, embers and light only - the stones and logs are a
## building's (the campfire's model, BuildingGen). `area` (m, footprint
## across x / z, turned `yaw`): a burning building instead (Village.ruined):
## no stones, logs or round bed, the fire spread over the ruin (_blaze).
func build(gen: LandGenerator, cell_id: int, at: Vector2, size := 1.0, bare := false,
		area := Vector2.ZERO, yaw := 0.0) -> void:
	for c in get_children():
		c.queue_free()
	_light = null
	_beat = FireLook.Beat.new()
	_smoke = null
	_chars.clear()
	_halo = null
	_heat = null
	_drift = null
	if is_instance_valid(_frame):
		_frame.queue_free()
	_frame = null
	_book_step = 1.0
	_blazing = area != Vector2.ZERO
	_fit_scale = 1.0
	if cell_id < 0:
		return
	var s := gen.settings
	var c := gen.cells[cell_id]
	var k := s.cell_size / 9.8 * size # sized for the default cell
	position = Vector3(at.x, gen.surface_at(at), at.y)
	var rng := RandomNumberGenerator.new()
	rng.seed = s.world_seed + 777
	if area != Vector2.ZERO:
		rng.seed = hash(at)
		_blaze(k, area, yaw, rng)
		_add_light(s, size, k)
		_light.light_color = BLAZE_LIGHT
		return

	# Stone ring.
	var stone_mesh := Vegetation.model_mesh(STONE)
	var stones := 0 if bare else 11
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

	# Charred logs, a low star of them.
	if not bare:
		var wood := FireLook.wood(k)
		_chars.append(wood)
		for mi in FireLook.logs(k, wood):
			add_child(mi)

	# The ash bed, red embers in it.
	var bed := MeshInstance3D.new()
	var disc := CylinderMesh.new()
	disc.top_radius = 0.9 * k
	disc.bottom_radius = 0.95 * k
	disc.height = 0.12
	disc.radial_segments = 12
	bed.mesh = disc
	bed.position.y = 0.02
	var ash := FireLook.ash(k, bed.position.y)
	_chars.append(ash)
	bed.material_override = ash
	bed.name = "Embers"
	add_child(bed)

	# The soft flames, the flipbooks over them, sparks, a log settling now
	# and then, smoke.
	var flames := _flames(k)
	FireLook.slim(flames)
	add_child(flames)
	var book := FireLook.pit_flames(k)
	add_child(book)
	_beat.sprites.assign(book.get_children())
	add_child(FireLook.sparks(k))
	_beat.pops = FireLook.sparks(k, true)
	add_child(_beat.pops)
	_smoke = FireLook.smoke(k)
	add_child(_smoke)
	_drift = FireLook.drift(int(34 * k), 0.35 * k, clampf(sqrt(k), 0.5, 1.2))
	_drift.position.y = 1.7 * k
	add_child(_drift)
	_halo = FireLook.halo(5.5 * k, 1.0 * k)
	add_child(_halo)
	add_child(FireLook.scorch(gen, at, FireLook.SCORCH_PIT * k, 0.78))
	_add_light(s, size, k)


## A burning building's roof frame still over it, or null.
func roof_frame() -> RoofFrame:
	return _frame if is_instance_valid(_frame) else null


func _add_light(s: LandSettings, size: float, k: float) -> void:
	_light = OmniLight3D.new()
	_light.name = "FireLight"
	_light.light_color = Color(1.0, 0.58, 0.24)
	# Reaches the adjacent cells (about 1.5 cells from the center), no further.
	_light.omni_range = s.cell_size * (0.5 + s.heat_rings) * 1.05 * sqrt(size)
	_light.omni_attenuation = 0.9
	# Shadows from the buildings and people only (not the terrain, trees and
	# rocks: Land.LAYER_*), and only toward night (_process) - a cube
	# shadow is six passes of draw calls, the priciest thing in the frame.
	_light.shadow_enabled = true
	_light.shadow_caster_mask = 0xFFFFFFFF & ~(Land.LAYER_TERRAIN | Land.LAYER_PROPS)
	_light.position = Vector3(0, 2.2 * k, 0)
	add_child(_light)
	_flicker.seed = s.world_seed
	_flicker.frequency = 2.5


func _process(delta: float) -> void:
	if _light == null:
		return
	_t += delta
	_beat.update(delta, low < 0.5 and _glow >= 1.0)
	var f := 0.85 + 0.15 * _flicker.get_noise_1d(_t * 10.0) + 0.06 * sin(_t * 23.0)
	f *= 1.0 + FireLook.POP_FLARE * _beat.flare
	f *= lerpf(1.0, 0.22, low) * _glow
	var flash := 0.0
	if is_instance_valid(_frame):
		_frame.burn = scale.x
		flash = _frame.flash
	# Barely noticeable by day, the main light source at night.
	_light.light_energy = lerpf(0.9, 4.0, night) * f + lerpf(FRAME_FLASH.x, FRAME_FLASH.y, night) * flash
	# (Many halos on one spot: their dither adds up to a checkerboard.)
	FireLook.glow(_halo, night, (f + flash) * (FireLook.share(_heat, 0.8) if _heat else 1.0))
	if _heat:
		FireLook.heat_glow(_heat, night, f + flash * 0.3)
	_drift.emitting = low < 0.5 and _glow >= 1.0 and scale.x > 0.6
	if _smoke:
		# (A burning building's black smoke is not dimmed: it is lit by the
		# fire, fully.)
		FireLook.smoke_night(_smoke, night, 1.0 if _blazing else FireLook.HAZE_GLOW, not _blazing)
	if absf(low - _low_shown) > 0.01 or (low == 0.0 and _low_shown != 0.0):
		_low_shown = low
		# (Embers: the flames, their flipbooks and the sparks shrink and stay
		# low; the soft flames go out (FireLook.SOFT_FROM), the flipbooks'
		# small licks are left.)
		var k := lerpf(1.0, 0.3, low)
		for n: String in ["Flames", "Sparks"]:
			var p := get_node_or_null(n) as CPUParticles3D
			if p:
				if not p.has_meta("base"):
					p.set_meta("base", Vector4(p.scale_amount_min, p.scale_amount_max,
						p.initial_velocity_min, p.initial_velocity_max))
				var b: Vector4 = p.get_meta("base")
				p.scale_amount_min = b.x * k
				p.scale_amount_max = b.y * k
				p.initial_velocity_min = b.z * k
				p.initial_velocity_max = b.w * k
				if n == "Flames":
					p.emitting = 1.0 - low >= FireLook.SOFT_FROM
		var st := FireLook.step(1.0 - low)
		if st != _book_step:
			_book_step = st
			for sp in _beat.sprites:
				FireLook.fit(sp, st)
	if _blazing and absf(scale.x - _fit_scale) > 0.01:
		# (Being put out: smaller frames, the texels kept the view's; gone
		# before the last of it.)
		_fit_scale = scale.x
		var st := FireLook.step(scale.x)
		for sp in _beat.sprites:
			FireLook.fit(sp, st, scale.x)
			sp.visible = scale.x >= 0.2
	# By day the sun's shadows rule and the fire's are lost in them: fade them
	# in with the evening, off (no shadow passes at all) in daylight.
	_light.shadow_opacity = smoothstep(SHADOW_FROM, SHADOW_FULL, night)
	_light.shadow_enabled = shadows and night > SHADOW_FROM
	_light.position.x = _flicker.get_noise_1d(_t * 6.0 + 50.0) * 0.12


## Burns out on its own (a campfire the morning after): down to embers at
## once; `after` s on the last flames and sparks die, then the embers go
## dark and the smoke thins out over `secs` s; then it is gone (a bare
## fire's stones and logs are a building's: they stay, cold).
func burn_out(after: float, secs: float) -> void:
	low = 1.0
	var tw := create_tween()
	tw.tween_interval(after)
	tw.tween_callback(func() -> void:
		for n: String in ["Flames", "Sparks"]:
			var p := get_node_or_null(n) as CPUParticles3D
			if p:
				p.emitting = false
		var book := get_node_or_null("FlameBook") as Node3D
		if book:
			var out := create_tween()
			out.tween_property(book, "scale", Vector3.ONE * 0.01, 0.8)
			out.tween_callback(book.hide))
	tw.tween_property(self, "_glow", 0.0, secs)
	for m in _chars:
		tw.parallel().tween_property(m, "shader_parameter/strength", 0.0, secs)
	tw.tween_callback(func() -> void:
		var smoke := get_node_or_null("Smoke") as CPUParticles3D
		if smoke:
			smoke.emitting = false)
	# (The last of the smoke drifts off, the soot goes with it.)
	tw.tween_interval(5.0)
	var soot := get_node_or_null("Scorch") as MeshInstance3D
	if soot:
		tw.parallel().tween_method(func(v: float) -> void: FireLook.scorch_fade(soot, v), 1.0, 0.0, 5.0)
	tw.tween_callback(queue_free)


## A burning building over `area` (turned `yaw`): clumps of flame where
## the beams burn, low flames over the ash between, sparks, embers, a dark
## column of smoke - all on a turned holder, the ruin's way; its roof frame
## over them (the soot round it is the ruin's: Village._build_ruins).
func _blaze(k: float, area: Vector2, yaw: float, rng: RandomNumberGenerator) -> void:
	var holder := Node3D.new()
	holder.name = "Blaze"
	holder.rotation.y = yaw
	add_child(holder)
	var half := Vector3(area.x, 0.0, area.y) * 0.5 * BLAZE_SHARE
	var low := _flames(k * 0.5)
	low.name = "LowFlames"
	low.amount = BLAZE_LOW
	low.lifetime = 0.7
	low.color_ramp = _ramp(BLAZE_FLAMES)
	low.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	low.emission_box_extents = half + Vector3(0.0, 0.05, 0.0)
	low.position.y = 0.08
	FireLook.lick(low)
	holder.add_child(low)
	for i in BLAZE_CLUMPS:
		var c := _flames(k * rng.randf_range(0.55, 0.85))
		c.name = "Clump%d" % i
		c.amount = BLAZE_CLUMP
		c.lifetime = rng.randf_range(0.8, 1.15)
		c.emission_sphere_radius = 0.25 * k
		c.position = Vector3(rng.randf_range(-half.x, half.x), 0.15 * k, rng.randf_range(-half.z, half.z))
		c.color_ramp = _ramp(BLAZE_FLAMES)
		FireLook.lick(c)
		holder.add_child(c)
	_beat.sprites = FireLook.blaze_flames(holder, rng)
	var sp := _sparks(k)
	FireLook.restyle_sparks(sp)
	sp.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	sp.emission_box_extents = half + Vector3(0.0, 0.2, 0.0)
	holder.add_child(sp)
	_smoke = FireLook.blaze_smoke(k * 1.2, half * 0.7 + Vector3(0.0, 0.2, 0.0), 1.6 * k)
	holder.add_child(_smoke)
	_drift = FireLook.drift(40, 0.0)
	_drift.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	_drift.emission_box_extents = Vector3(area.x * 0.4, 0.3, area.y * 0.4)
	_drift.position.y = 1.0 * k
	holder.add_child(_drift)
	_halo = FireLook.halo(maxf(area.x, area.y) * 1.5 + 3.0, 1.0 * k, FireLook.HALO_BLAZE)
	add_child(_halo)
	_heat = FireLook.heat(maxf(area.x, area.y) * 3.6 + 16.0, 1.4 * k)
	add_child(_heat)
	_frame = RoofFrame.new()
	_frame.name = "RoofFrame"
	add_sibling(_frame)
	_frame.build(self, area, yaw, k)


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
