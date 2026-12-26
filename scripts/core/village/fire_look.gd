@tool
class_name FireLook
extends RefCounted
## The fires' look (CentralFire, WatchFire), picked 2026-12-21 from
## rendered trials (the user: "D for details and A for glow and height"):
## a flipbook of a cellular fire - each texel takes the heat of one below,
## drifting sideways and cooling at random, coloured in steps of heat -
## drawn over the old soft particle flames, made slimmer: they glow through
## its gaps and rise on out of its middle; the old light. A pit's foot:
## charred logs and an ash bed with red embers (fire_char.gdshader),
## one-texel sparks that twinkle, now and then a log settling (a pop of
## sparks, the light jumps), a faint haze of smoke over the flames' tips
## (smoke()); by night a glow in the air round it (halo()), soot on the
## ground (scorch()), embers drifting up high (drift()). A burning building
## keeps its own colours, redder, the tips going to soot, dark billows of
## smoke and its roof frame coming down (RoofFrame; the user: a fire to put
## out must not look like the one to keep).

const CHAR_SHADER := preload("res://shaders/fire_char.gdshader")
const SMOKE_SHADER := preload("res://shaders/smoke_puff.gdshader")
const BILLOW_SHADER := preload("res://shaders/smoke_billow.gdshader")
const GLOW_SHADER := preload("res://shaders/fire_glow.gdshader")
const SCORCH_SHADER := preload("res://shaders/fire_scorch.gdshader")
const EMBER_SHADER := preload("res://shaders/fire_ember.gdshader")
const TEXEL := CameraController.TEXEL

## A pit's flipbook colours, hottest to coolest, a little deep (AgX pales
## the brights).
const BANDS := [Color(1.0, 0.86, 0.48), Color(1.0, 0.62, 0.14), Color(0.9, 0.33, 0.05),
	Color(0.64, 0.12, 0.03), Color(0.32, 0.05, 0.03)]
## A burning building's (CentralFire.BLAZE_FLAMES in steps).
const BLAZE_BANDS := [Color(1.0, 0.74, 0.32), Color(0.98, 0.42, 0.08), Color(0.78, 0.16, 0.04),
	Color(0.3, 0.07, 0.03), Color(0.06, 0.05, 0.05)]

## A pit's flipbook at k 1 (CentralFire's k): FLIP_W x FLIP_H texels,
## FLIP_FRAMES of them at FLIP_FPS; the feed along its foot FLIP_HOT hot,
## the heat cooling only FLIP_COOL as often as it might (the flames climb
## near as high as the soft ones under them).
const FLIP_W := 18
const FLIP_H := 44
const FLIP_HOT := 18.0
const FLIP_COOL := 0.55
const FLIP_FRAMES := 48
const FLIP_FPS := 12.0
const FLIP_SEED := 77
## A burning building's: a big one where each clump of flames burns
## (BLAZE_BIG: w, h, heat), BLAZE_SMALLS small ones over the ash between.
const BLAZE_BIG := Vector3(14, 28, 12)
const BLAZE_SMALL := Vector3(7, 9, 5)
const BLAZE_SMALLS := 8

## A pit's logs: a low star of LOGS short ones, their inner ends raised
## LOG_TILT degrees onto the others.
const LOGS := 5
const LOG_LENGTH := 1.0
const LOG_RADIUS := 0.1
const LOG_TILT := 14.0
const LOG_LIFT := 0.16
## A log settling now and then (every POP_GAP s, at random): a pop of
## sparks, the light up POP_FLARE for POP_FADE s.
const POP_GAP := Vector2(2.5, 6.0)
const POP_FLARE := 0.3
const POP_FADE := 0.6
## Burning low (CentralFire.low, a WatchFire burning low or going out): the
## soft flames go out under SOFT_FROM (small and packed close they would be
## a blob; the flipbooks' small licks are left), the flipbooks are made
## smaller in steps (step) - never scaled: their texels stay the view's.
const SOFT_FROM := 0.35

## Frames made so far, by what they were made from (making them takes a
## moment; fires of a size share them).
static var _made := {}


## A pit's flipbooks, `k` big (CentralFire's k): a node of two, the second
## smaller, turned about and a little off to the side.
static func pit_flames(k: float) -> Node3D:
	var book := Node3D.new()
	book.name = "FlameBook"
	for i in 2:
		var s := book_sprite(maxf(FLIP_W * k, 6.0), maxf(FLIP_H * k, 8.0), FLIP_HOT * k, FLIP_SEED, false,
			FLIP_COOL, TEXEL * (1.0 if i == 0 else 0.7), 0.02, i == 1)
		s.name = "Flip%d" % i
		s.position.x = 0.0 if i == 0 else 0.3 * k
		s.position.z = 0.0 if i == 0 else -0.2 * k
		book.add_child(s)
	return book


## A burning building's flipbooks, on its `holder` (CentralFire._blaze):
## a big one at each clump of flames, small ones scattered over the low
## flames' box.
static func blaze_flames(holder: Node3D, rng: RandomNumberGenerator) -> Array[Sprite3D]:
	var spots: Array = [] # [big, where]
	var half := Vector3.ZERO
	for c in holder.get_children():
		var p := c as CPUParticles3D
		if p and p.name.begins_with("Clump"):
			spots.append([true, p.position])
		elif p and p.name == "LowFlames":
			half = p.emission_box_extents
	for i in BLAZE_SMALLS:
		spots.append([false, Vector3(rng.randf_range(-half.x, half.x), 0.0, rng.randf_range(-half.z, half.z))])
	var out: Array[Sprite3D] = []
	for sp: Array in spots:
		var big: bool = sp[0]
		var m := BLAZE_BIG if big else BLAZE_SMALL
		var s := book_sprite(m.x, m.y, m.z, 91 if big else 93, true, FLIP_COOL if big else 1.0, TEXEL, 0.05,
			rng.randf() < 0.5)
		s.name = "Flip%d" % out.size()
		var at: Vector3 = sp[1]
		s.position.x = at.x
		s.position.z = at.z
		holder.add_child(s)
		out.append(s)
	return out


## A flipbook of a fire `w` x `h` texels, `hot` (frames()), `pixel` m a
## texel, standing `foot` m up, facing the camera upright; drawn after the
## soft flames whatever their depth - over them - and still behind the
## logs and people in front. fit() makes it smaller.
static func book_sprite(w: float, h: float, hot: float, seed_of: int, blaze: bool, cool: float,
		pixel: float, foot: float, flip: bool) -> Sprite3D:
	var s := Sprite3D.new()
	s.hframes = FLIP_FRAMES
	s.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
	s.shaded = false
	s.alpha_cut = SpriteBase3D.ALPHA_CUT_DISABLED
	s.render_priority = 1
	s.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	s.flip_h = flip
	s.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	s.set_meta("book", [w, h, hot, seed_of, blaze, cool, pixel, foot])
	fit(s, 1.0)
	return s


## How big the flipbooks of a fire burning `burn` (1 fully .. 0 out) are:
## in steps (each a set of frames).
static func step(burn: float) -> float:
	return 1.0 if burn >= 0.8 else (0.6 if burn >= 0.45 else 0.35)


## Flipbook `s` (book_sprite) `size_step` (step()) as big, on a node scaled
## `node_scale` (a ruin's fire being put out): the frames of a smaller fire,
## its texels still the view's, standing on its foot.
static func fit(s: Sprite3D, size_step: float, node_scale := 1.0) -> void:
	var m: Array = s.get_meta("book")
	var w := maxi(roundi(m[0] * size_step), 4)
	var h := maxi(roundi(m[1] * size_step), 6)
	var bands: Array = BLAZE_BANDS if m[4] else BANDS
	var tex := frames(w, h, m[3], maxf(m[2] * size_step, 4.0), bands, m[5])
	if s.texture != tex:
		s.texture = tex
	s.pixel_size = m[6] / node_scale
	s.position.y = h * s.pixel_size * 0.5 + m[7] / node_scale


## The soft flames under a flipbook (CentralFire._flames, WatchFire's)
## slimmer and finer: inside its outline low down, rising out of its middle.
static func slim(p: CPUParticles3D) -> void:
	p.emission_sphere_radius *= 0.6
	var q := p.mesh as QuadMesh
	q.size *= 0.62
	p.amount = int(p.amount * 1.57)
	p.spread = 6.0


## FLIP_FRAMES frames `w` x `h` side by side, of a cellular fire (each texel
## takes the heat of one below, drifting sideways and cooling at random;
## the feed along the foot `hot`, hottest in the middle), coloured by
## `bands` (hottest first) in steps of heat; `cool_rate` under 1: the heat
## cools that much less often, the flames climbing higher. Made once.
static func frames(w: int, h: int, seed_of: int, hot: float, bands: Array, cool_rate := 1.0) -> ImageTexture:
	var key := "%d %d %d %.3f %.3f %d" % [w, h, seed_of, hot, cool_rate, bands.hash()]
	if _made.has(key):
		return _made[key]
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_of
	var g := PackedInt32Array()
	g.resize(w * h)
	var row := w * FLIP_FRAMES * 4
	var data := PackedByteArray()
	data.resize(row * h)
	var cols := PackedByteArray()
	for c: Color in bands:
		cols.append_array(PackedByteArray([c.r8, c.g8, c.b8, 255]))
	# The heat steps for the colours: at hot 16 these, scaled with it.
	var cuts := PackedInt32Array([14, 11, 7, 4, 2])
	for i in cuts.size():
		cuts[i] = maxi(roundi(cuts[i] * hot / 16.0), cuts.size() - i)
	var side := PackedFloat32Array() # 0 middle .. 1 side
	for x in w:
		side.append(absf((x + 0.5) / w - 0.5) * 2.0)
	var warm := 30
	for step in warm + FLIP_FRAMES:
		for x in w:
			var feed := roundi(hot) - int(side[x] * side[x] * hot * 1.3) - rng.randi_range(0, 2)
			g[(h - 1) * w + x] = maxi(feed, 0)
		for y in range(0, h - 1):
			for x in w:
				var src := g[(y + 1) * w + x]
				var r := rng.randi_range(0, 3)
				var tx := clampi(x - r + 1, 0, w - 1)
				var cool := (r & 1) + (1 if rng.randf() < side[tx] * 0.55 else 0)
				if cool_rate < 1.0 and rng.randf() > cool_rate:
					cool = 0
				g[y * w + tx] = maxi(src - cool, 0)
		if step < warm:
			continue
		var at := (step - warm) * w * 4
		for y in h:
			for x in w:
				var v := g[y * w + x]
				for i in cuts.size():
					if v >= cuts[i]:
						var o := y * row + at + x * 4
						for j in 4:
							data[o + j] = cols[i * 4 + j]
						break
	var tex := ImageTexture.create_from_image(Image.create_from_data(w * FLIP_FRAMES, h, false, Image.FORMAT_RGBA8, data))
	_made[key] = tex
	return tex


# --- a pit's foot ------------------------------------------------------------

## A pit's logs, `k` big, all of material `wood` (char()).
static func logs(k: float, wood: Material) -> Array[MeshInstance3D]:
	var cyl := CylinderMesh.new()
	cyl.top_radius = LOG_RADIUS * k
	cyl.bottom_radius = LOG_RADIUS * 1.15 * k
	cyl.height = LOG_LENGTH * k
	cyl.radial_segments = 6
	cyl.rings = 1
	var rng := RandomNumberGenerator.new()
	rng.seed = 41
	var out: Array[MeshInstance3D] = []
	for i in LOGS:
		var a := TAU * i / LOGS + rng.randf_range(-0.2, 0.2)
		var dir := Vector3(cos(a), 0.0, sin(a))
		var mi := MeshInstance3D.new()
		mi.name = "Log%d" % i
		mi.mesh = cyl
		mi.material_override = wood
		# Lying outward, the inner end up on the others.
		var b := Basis(dir.cross(Vector3.UP).normalized(), deg_to_rad(90.0 - LOG_TILT)) \
			* Basis(Vector3.UP, rng.randf() * TAU)
		mi.transform = Transform3D(b, (dir * LOG_LENGTH * 0.42 + Vector3(0, LOG_LIFT, 0)) * k)
		out.append(mi)
	return out


## The logs' charred wood, `k` big (the glow thins out up them).
static func wood(k: float) -> ShaderMaterial:
	return _char(LOG_LIFT * k, 0.1, 1.6, 0.5 * k)


## The bed's ash (grey-brown, red embers), `k` big, its mesh's origin
## `lift` m over the ground.
static func ash(k: float, lift: float) -> ShaderMaterial:
	var m := _char(lift, 0.22, 1.2, 0.3 * k)
	m.set_shader_parameter("char_color", Color(0.16, 0.12, 0.1))
	m.set_shader_parameter("ember_hot", BANDS[2])
	return m


static func _char(lift: float, share: float, strength: float, fade_h: float) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = CHAR_SHADER
	m.set_shader_parameter("lift", lift)
	m.set_shader_parameter("share", share)
	m.set_shader_parameter("strength", strength)
	m.set_shader_parameter("fade_h", fade_h)
	return m


## One-texel sparks that twinkle on the way up (alpha stripes in steps).
static func twinkle() -> Gradient:
	var y0: Color = BANDS[0]
	var y1: Color = BANDS[1]
	var o: Color = BANDS[2]
	var r: Color = BANDS[3]
	var g := CentralFire._ramp([[0.0, y0], [0.12, y1], [0.2, Color(y1, 0.0)], [0.26, y1], [0.4, o],
		[0.48, Color(o, 0.0)], [0.55, o], [0.7, r], [0.76, Color(r, 0.0)], [0.82, r], [0.92, Color(r, 0.0)]])
	g.interpolation_mode = Gradient.GRADIENT_INTERPOLATE_CONSTANT
	return g


static func _texel_mesh() -> QuadMesh:
	var q := QuadMesh.new()
	q.size = Vector2.ONE * TEXEL
	q.material = CentralFire._particle_mat(false)
	return q


## A pit's sparks, `k` big; `pop`: a one-shot burst (a log settling: Beat).
static func sparks(k: float, pop := false) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.name = "Pops" if pop else "Sparks"
	p.amount = int((14 if pop else 12) * k) + 3
	p.lifetime = 1.6 if pop else 2.2
	p.mesh = _texel_mesh()
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	p.emission_sphere_radius = (0.25 if pop else 0.35) * k
	p.direction = Vector3.UP
	p.spread = 35.0 if pop else 20.0
	p.gravity = Vector3(0.4, 0.4, 0.1)
	p.initial_velocity_min = (2.6 if pop else 1.4) * k
	p.initial_velocity_max = (4.4 if pop else 2.8) * k
	p.damping_min = 0.8
	p.damping_max = 1.6
	if pop:
		p.one_shot = true
		p.explosiveness = 0.9
		p.emitting = false
	else:
		p.preprocess = 2.0
	p.color_ramp = twinkle()
	p.position.y = 0.7 * k
	return p


## A burning building's soft flames as ragged licks (LICK_FRAMES shapes side
## by side, one picked for each particle) instead of plain squares, which
## stood out close up (the user, 2026-12-23).
const LICK_W := 9
const LICK_H := 13
const LICK_FRAMES := 6
static var _licks: ImageTexture


static func lick(p: CPUParticles3D, blend_add := false) -> void:
	if _licks == null:
		var rng := RandomNumberGenerator.new()
		rng.seed = 4711
		var img := Image.create_empty(LICK_W * LICK_FRAMES, LICK_H, false, Image.FORMAT_RGBA8)
		for f in LICK_FRAMES:
			var bend := rng.randf_range(-1.6, 1.6)
			var fork := rng.randf() * TAU
			for y in LICK_H:
				var up := 1.0 - (y + 0.5) / LICK_H # 0 at the foot .. 1 at the tip
				var half := LICK_W * 0.46 * sqrt(maxf(sin(PI * pow(up, 0.55)), 0.0)) * (1.0 - up * 0.55)
				var mid := LICK_W * 0.5 + bend * up * up + sin(up * 7.0 + fork) * 0.7
				for x in LICK_W:
					var d := absf(x + 0.5 - mid) - half + rng.randf_range(-0.7, 0.7)
					if d < 0.0:
						img.set_pixel(f * LICK_W + x, y, Color.WHITE)
		_licks = ImageTexture.create_from_image(img)
	var m := CentralFire._particle_mat(blend_add)
	m.albedo_texture = _licks
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	m.particles_anim_h_frames = LICK_FRAMES
	m.particles_anim_v_frames = 1
	m.particles_anim_loop = false
	var q := p.mesh as QuadMesh
	q.size = Vector2(q.size.x, q.size.x * LICK_H / LICK_W)
	q.material = m
	p.anim_offset_min = 0.0
	p.anim_offset_max = 1.0
	p.angle_min = -14.0 # (upright: licks, not leaves)
	p.angle_max = 14.0
	p.angular_velocity_min = 0.0
	p.angular_velocity_max = 0.0


## Sparks of another shape (a burning building's, a watch fire's) as
## one-texel twinkles.
static func restyle_sparks(p: CPUParticles3D) -> void:
	p.mesh = _texel_mesh()
	p.color_ramp = twinkle()


## A campfire's smoke (a pit's, a watch fire's; picked 2026-12-21 from
## rendered trials - the user on dithered columns: "far too visible, actual
## campfires look different"): a faint see-through haze, pale and bluish,
## barely off what is behind it, wavering, gone within a few metres. Its
## tones, how see-through (`opacity`) and how much the fire lights it by
## night (smoke_night).
const HAZE_TONES := [Color(0.66, 0.68, 0.72), Color(0.6, 0.62, 0.66), Color(0.54, 0.56, 0.6)]
const HAZE_OPACITY := 0.16
const HAZE_GLOW := 0.6
## A burning building's: dark billows, solid low down, dithered away as
## they rise and grey.
const BLAZE_SMOKE_TONES := [Color(0.32, 0.3, 0.3), Color(0.19, 0.18, 0.18), Color(0.09, 0.085, 0.085)]
const BLAZE_SMOKE_OPACITY := 0.665
## Drawn this far behind where it is (m, at k 1): its own flames burn over it.
const BLAZE_SMOKE_PUSH := 1.5
const BLAZE_SMOKE := [[0.0, Color(0.55, 0.55, 0.55, 0.0)], [0.05, Color(0.55, 0.55, 0.55, 1.0)],
	[0.45, Color(0.8, 0.8, 0.8, 0.95)], [1.0, Color(1.0, 1.0, 1.0, 0.0)]]


## A campfire's smoke, `k` big, starting `y` x k m up (in the flames'
## tips; tint it by night: smoke_night).
static func smoke(k: float, y := 2.4, opacity := HAZE_OPACITY) -> CPUParticles3D:
	var m := _smoke_mat(HAZE_TONES, opacity)
	m.set_shader_parameter("steps", 2.0)
	m.set_shader_parameter("sway", 0.3 * k)
	var p := _smoke_particles(m, 0.9 * k, 14, 3.8)
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	p.emission_sphere_radius = 0.3 * k
	p.spread = 6.0
	p.gravity = Vector3(0.12, 0.12, 0.04)
	p.initial_velocity_min = 0.65
	p.initial_velocity_max = 0.9
	p.scale_amount_curve = _grow(0.7, 0.4, 1.4, 2.2)
	p.color_ramp = CentralFire._ramp([[0.0, Color(1, 1, 1, 0.0)], [0.15, Color(1, 1, 1, 1.0)],
		[0.5, Color(1, 1, 1, 0.7)], [1.0, Color(1, 1, 1, 0.0)]])
	p.position.y = y * k
	return p


## A chimney's or a vent's smoke (a forge's, a charcoal clamp's, a
## smouldering ruin's, the old tower's: ForgeFire.smoke_column): the
## campfire's haze, `size` m puffs, `amount` of them, out of a narrow flue
## (set its position; tint it by night: smoke_night, or its color as
## ForgeFire.smoke_tint - it takes no glow, its fire is inside).
static func chimney_smoke(size: float, amount: int) -> CPUParticles3D:
	var p := smoke(size / 0.9, 0.0)
	p.amount = amount
	p.emission_sphere_radius = 0.08
	p.scale_amount_curve = _grow(0.45, 0.4, 1.3, 2.2)
	return p


## A burning building's smoke, `k` big, out of the box `half` (half its
## size; on the ruin's turned holder) from `y` m up.
static func blaze_smoke(k: float, half: Vector3, y: float) -> CPUParticles3D:
	var m := _smoke_mat(BLAZE_SMOKE_TONES, BLAZE_SMOKE_OPACITY)
	m.shader = BILLOW_SHADER
	m.render_priority = -1 # (before every flame: it hides those behind it by depth)
	m.set_shader_parameter("push", BLAZE_SMOKE_PUSH * k)
	m.set_shader_parameter("dither", true)
	m.set_shader_parameter("solid_young", 2.0)
	m.set_shader_parameter("solid_age", 0.5)
	m.set_shader_parameter("glow_age", 0.22)
	var p := _smoke_particles(m, 1.25 * k, 44, 6.5)
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	p.emission_box_extents = half
	p.spread = 10.0
	p.gravity = Vector3(0.35, 0.5, 0.1)
	p.initial_velocity_min = 1.0 * k
	p.initial_velocity_max = 1.8 * k
	p.scale_amount_curve = _grow(0.55, 0.3, 1.4, 2.6)
	p.color_ramp = CentralFire._ramp(BLAZE_SMOKE)
	p.position.y = y
	return p


## A smoke's look by `night` (0 day .. 1 deep night): dimmed as the land
## goes dark (`tint`: ForgeFire.smoke_tint), its young puffs lit from below
## by the fire, `glow` strong.
static func smoke_night(p: CPUParticles3D, night: float, glow := HAZE_GLOW, tint := true) -> void:
	if tint:
		p.color = ForgeFire.smoke_tint(night)
	var m := (p.mesh as QuadMesh).material as ShaderMaterial
	m.set_shader_parameter("glow", glow * clampf((night - 0.2) / 0.6, 0.0, 1.0))


static func _smoke_mat(tones: Array, opacity: float) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = SMOKE_SHADER
	m.set_shader_parameter("lit", tones[0])
	m.set_shader_parameter("mid", tones[1])
	m.set_shader_parameter("shade", tones[2])
	m.set_shader_parameter("opacity", opacity)
	m.set_shader_parameter("texel", TEXEL)
	return m


static func _smoke_particles(m: ShaderMaterial, size: float, amount: int, life: float) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.name = "Smoke"
	p.amount = amount
	p.lifetime = life
	p.preprocess = life
	var q := QuadMesh.new()
	q.size = Vector2.ONE * size
	q.material = m
	p.mesh = q
	p.direction = Vector3.UP
	p.scale_amount_min = 0.85
	p.scale_amount_max = 1.2
	return p


## A puff's size over its life: `a` at first, `b` by `at`, `c` at the end.
static func _grow(a: float, at: float, b: float, c: float) -> Curve:
	var curve := Curve.new()
	curve.max_value = 4.0
	curve.add_point(Vector2(0.0, a))
	curve.add_point(Vector2(at, b))
	curve.add_point(Vector2(1.0, c))
	return curve


# --- round the fire ----------------------------------------------------------

## A fire's glow in the air by night, picked 2026-12-21 from rendered trials
## (the user: "A is cool"): flat dithered bands of its light round the
## flames. How strong at deep night; a pit's and a burning building's colour.
const HALO_STRENGTH := 0.32
const HALO := Color(1.0, 0.5, 0.18)
const HALO_BLAZE := Color(1.0, 0.36, 0.12)
## The soot round it (the user: "too strong / big", then "30% smaller"): how
## far it reaches (m from the middle, at the fire's k 1) round a pit's and a
## watch fire's stones; past a burned building's walls (m).
const SCORCH_PIT := 1.365
const SCORCH_WATCH := 1.05
const SCORCH_OPACITY := 0.68


## The glow of a fire, `width` m across, `y` m over its foot; set it with
## glow().
static func halo(width: float, y: float, color := HALO) -> MeshInstance3D:
	var m := ShaderMaterial.new()
	m.shader = GLOW_SHADER
	m.render_priority = 2
	m.set_shader_parameter("color", color)
	var q := QuadMesh.new()
	q.size = Vector2.ONE * width
	q.material = m
	var mi := MeshInstance3D.new()
	mi.name = "Halo"
	mi.mesh = q
	mi.position.y = y
	mi.visible = false
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.set_meta("no_outline", true) # (the fire is selectable: PixelView)
	return mi


## The heat of a burning building over everything round it: a second halo,
## wide and soft, `HEAT_STRENGTH` strong by night and still there by day.
const HEAT_COLOR := Color(1.0, 0.47, 0.12)
const HEAT_STRENGTH := Vector2(0.05, 0.36)


const HEAT_GROUP := &"fire_heat"


## (Added light: fires burning side by side share it, or a burning town
## goes white.)
static func heat(width: float, y: float) -> MeshInstance3D:
	var mi := halo(width, y, HEAT_COLOR)
	mi.name = "Heat"
	mi.add_to_group(HEAT_GROUP)
	var m := (mi.mesh as QuadMesh).material as ShaderMaterial
	m.set_shader_parameter("bands", 60.0)
	m.set_shader_parameter("falloff", 1.0)
	m.set_shader_parameter("pull", 6.0)
	return mi


## What each of the buildings burning at once gives of its glow (1: only one).
static func share(mi: Node3D, power: float) -> float:
	if not mi.is_inside_tree():
		return 1.0
	return pow(maxf(mi.get_tree().get_node_count_in_group(HEAT_GROUP), 1.0), -power)


static func heat_glow(mi: MeshInstance3D, night: float, flicker: float) -> void:
	var v := lerpf(HEAT_STRENGTH.x, HEAT_STRENGTH.y, smoothstep(0.1, 0.8, night)) * maxf(flicker, 0.0)
	v *= share(mi, 0.52)
	mi.visible = v > 0.002
	((mi.mesh as QuadMesh).material as ShaderMaterial).set_shader_parameter("strength", v)


## A halo by `night`, as bright as the fire burns (`flicker`: its light,
## 1 = steady and full).
static func glow(mi: MeshInstance3D, night: float, flicker: float) -> void:
	var v := HALO_STRENGTH * smoothstep(0.15, 0.8, night) * maxf(flicker, 0.0)
	mi.visible = v > 0.005
	if mi.visible:
		((mi.mesh as QuadMesh).material as ShaderMaterial).set_shader_parameter("strength", v)


## The soot round a pit or a watch fire at `at` on the land, out to
## `radius` m (whole out to `solid` of it), for a node standing there
## unturned.
static func scorch(gen: LandGenerator, at: Vector2, radius: float, solid := 0.5) -> MeshInstance3D:
	var mi := _scorched(gen, at, Vector2.ONE * radius, 0.0)
	(mi.material_override as ShaderMaterial).set_shader_parameter("solid", solid)
	return mi


## The soot round a burned building `area` big (m), for its ruin's node
## (Ruins; at `at`, turned `yaw`): from its ash on out past its walls.
static func scorch_ruin(gen: LandGenerator, at: Vector2, area: Vector2, yaw: float) -> MeshInstance3D:
	var half := (area * 0.5 * 1.15 + Vector2.ONE * 0.65) * 0.7
	var mi := _scorched(gen, at, half, yaw)
	var m := mi.material_override as ShaderMaterial
	m.set_shader_parameter("shape", 4.0)
	m.set_shader_parameter("hole", minf(area.x * 0.45 / half.x, area.y * 0.45 / half.y) * 0.95)
	return mi


## How much of a scorch is left to see (1 .. 0).
static func scorch_fade(mi: MeshInstance3D, left: float) -> void:
	(mi.material_override as ShaderMaterial).set_shader_parameter("opacity", SCORCH_OPACITY * left)


## A patch `half` x 2 big laid on the land round `at`, 3 cm over it.
static func _scorched(gen: LandGenerator, at: Vector2, half: Vector2, yaw: float) -> MeshInstance3D:
	const STEP := 0.4
	var nx := maxi(ceili(half.x * 2.0 / STEP), 2)
	var nz := maxi(ceili(half.y * 2.0 / STEP), 2)
	var y0 := gen.surface_at(at)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_normal(Vector3.UP)
	for z in nz + 1:
		for x in nx + 1:
			var uv := Vector2(float(x) / nx, float(z) / nz)
			var p := (uv * 2.0 - Vector2.ONE) * half
			st.set_uv(uv)
			st.add_vertex(Vector3(p.x, gen.surface_at(at + p.rotated(-yaw)) - y0 + 0.03, p.y))
	for z in nz:
		for x in nx:
			var i := z * (nx + 1) + x
			for j: int in [i, i + 1, i + nx + 1, i + 1, i + nx + 2, i + nx + 1]:
				st.add_index(j)
	var m := ShaderMaterial.new()
	m.shader = SCORCH_SHADER
	m.render_priority = -1 # (under the other marks on the ground)
	m.set_shader_parameter("opacity", SCORCH_OPACITY)
	var mi := MeshInstance3D.new()
	mi.name = "Scorch"
	mi.mesh = st.commit()
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.set_meta("no_outline", true)
	return mi


## One texel of an ember, swaying `sway` m a second of its life.
static func ember_mesh(sway: float) -> QuadMesh:
	var m := ShaderMaterial.new()
	m.shader = EMBER_SHADER
	m.set_shader_parameter("sway", sway)
	var q := QuadMesh.new()
	q.size = Vector2.ONE * TEXEL
	q.material = m
	return q


## Embers drifting up off a fire, `amount` of them from a ball `radius` m
## big: two texels at first, bright, swaying, burning down to one dark red
## texel high over it. `climb` 1: some 9 m up (a small fire's less).
static func drift(amount: int, radius: float, climb := 1.0) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.name = "Drift"
	p.mesh = ember_mesh(0.7 * climb)
	p.amount = maxi(amount, 4)
	p.lifetime = 5.0
	p.lifetime_randomness = 0.45
	p.preprocess = 5.0
	p.direction = Vector3.UP
	p.spread = 14.0
	p.gravity = Vector3(0.16, 0.08, 0.05) * climb
	p.initial_velocity_min = 1.2 * climb
	p.initial_velocity_max = 2.4 * climb
	var shrink := Curve.new()
	shrink.max_value = 2.2
	shrink.add_point(Vector2(0.0, 1.9))
	shrink.add_point(Vector2(0.45, 1.7))
	shrink.add_point(Vector2(0.75, 1.0))
	shrink.add_point(Vector2(1.0, 1.0))
	p.scale_amount_curve = shrink
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	p.emission_sphere_radius = radius
	var hot := Color(1.0, 0.8, 0.38)
	var warm := Color(1.0, 0.55, 0.12)
	var dim := Color(0.92, 0.34, 0.05)
	var low := Color(0.68, 0.14, 0.03)
	var g := CentralFire._ramp([[0.0, hot], [0.08, warm], [0.14, hot], [0.22, warm], [0.3, dim], [0.36, warm],
		[0.46, dim], [0.55, warm], [0.62, dim], [0.72, low], [0.8, dim], [0.88, low], [0.95, Color(low, 0.0)]])
	g.interpolation_mode = Gradient.GRADIENT_INTERPOLATE_CONSTANT
	p.color_ramp = g
	return p


## A fire's life over time: its flipbooks' frames, and (`pops` set) a log
## settling now and then - the pops burst, `flare` (0..1) jumps up and dies
## down: the light goes up POP_FLARE x it.
class Beat extends RefCounted:
	var sprites: Array[Sprite3D] = []
	var pops: CPUParticles3D
	var flare := 0.0
	# (From anywhere in the book: fires lit at once must not burn in step.)
	var _t := randf() * FLIP_FRAMES / FLIP_FPS
	var _next := 1.5

	## `popping`: burning well enough for a log to settle.
	func update(delta: float, popping: bool) -> void:
		_t += delta
		if pops and popping:
			_next -= delta
			if _next <= 0.0:
				_next = randf_range(POP_GAP.x, POP_GAP.y)
				flare = 1.0
				pops.restart()
				pops.emitting = true
		flare = maxf(flare - delta / POP_FADE, 0.0)
		var f := _t * FLIP_FPS
		for i in sprites.size():
			var s := sprites[i]
			# (Each a little faster or slower than the next, turning its page
			# at its own moment.)
			var n := int(f * (0.88 + 0.24 * fposmod(i * 0.618, 1.0)) + i * 17.37) % s.hframes
			if s.frame != n:
				s.frame = n
