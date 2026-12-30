@tool
class_name BoatGen
extends RefCounted
## Procedural reed boats, in BuildingGen's material language (its builder,
## palette and shader): hulls of bundled reed lashed with rope bands, tall
## bound reed bundles curling up at bow and stern.
##
## Kinds:
##   &"punt"   small and narrow: a woven seat, a long pole lying across.
##   &"fisher" wider: wooden ribs and a plank floor, a cone fish trap, a
##             basket of fish, a net over one side with floats, two oars.
##   &"cargo"  long and broad: a flat plank deck, low post-and-rail sides,
##             sacks, a crate, a basket trap, coiled rope, two oars.
##   &"war"    the longest: a railing of lashed posts, rowing benches, red
##             and white shields along the sides, spears at the stern, oars out.
##
## Model units like BuildingGen (a villager stands ~0.6 tall; place with the
## settlement's scale, cell_size / 6 * Village.SCALE). Bow toward +Z, the
## waterline at y = 0 (the hull dips a little below it; its inside floor stays
## above it, so a water plane at 0 does not show through), centered on its
## middle. Meta: "length" (z, bundles included), "beam" (x), "draft" (below 0),
## "footprint" (Vector2 x, z), "crew" (PackedVector3Array: where people stand
## or sit, on the floor/deck/benches), "oars" (see below).
##
## Oars (and the punt's pole) are not part of the hull, so they can move:
## build_oar(kind) is one of them, its pivot at the origin, its shaft along -Z
## (blade end at -Z, the grip end at +Z). Meta "oars" places them at rest:
## an Array of {"pivot": Vector3 (the oarlock on the rim, or for the punt the
## hand point, hull space), "rest": Basis (the oar's orientation there), "side":
## int (-1 port, 1 starboard, 0 the punt's pole)}. A boat that does not row
## draws each at pivot with rest.

const THATCH := BuildingGen.Mat.THATCH
const TIMBER := BuildingGen.Mat.TIMBER
const PLANKS := BuildingGen.Mat.PLANKS
const WATTLE := BuildingGen.Mat.WATTLE
const CLOTH := BuildingGen.Mat.CLOTH
const METAL := BuildingGen.Mat.METAL
const NET := BuildingGen.Mat.NET
const DARK := BuildingGen.Mat.DARK
const HIDE := BuildingGen.Mat.HIDE
const LOG_END := BuildingGen.Mat.LOG_END

const KINDS: Array[StringName] = [&"punt", &"fisher", &"cargo", &"war"]

## Inside of the hull (shaded reed).
## Inside of the hull: a dark, calm hollow inside the light rim, so a boat
## reads as a light ring round a dark middle from the camera's height.
const INSIDE := Color(0.6, 0.54, 0.46)
## Floor boards and decks (on PLANKS): darker and calm.
const DECK := Color(0.72, 0.64, 0.56)
## The outside of the hull: a shade under the rim rolls, so the rim reads as
## a crisp light edge.
const HULL := Color(0.86, 0.84, 0.8)
## The boats' straw (their material's `thatch`): lighter and more golden than
## the roofs', so a hull stands clearly lighter than the dark lake.
const STRAW := Color(0.94, 0.74, 0.4)
## Rope lashings (on TIMBER): a little lighter and straw-yellow.
const ROPE := Color(1.25, 1.12, 0.86)
## The lashings round the reed (on THATCH): darker, browner straw - at least
## a texel wide, or they break up into dark specks at the game's zoom.
const LASHING := Color(0.8, 0.7, 0.58)
const SHIELD_RED := Color(1.2, 0.42, 0.36)
const SHIELD_WHITE := Color(1.15, 1.12, 1.08)
const FISH := Color(0.82, 0.88, 0.92)

## Hull of each kind: length (hull body, without the bundles), beam, rim
## height over the water, draft, sheer (rim rises toward the ends), wall
## thickness, bundle radius, bundle length, rope band spacing.
const HULLS := {
	&"punt": {"l": 1.3, "w": 0.32, "rim": 0.13, "draft": 0.035, "sheer": 0.06, "th": 0.05, "br": 0.088, "bl": 0.47, "band": 0.4},
	&"fisher": {"l": 1.6, "w": 0.52, "rim": 0.17, "draft": 0.045, "sheer": 0.07, "th": 0.065, "br": 0.112, "bl": 0.55, "band": 0.42},
	&"cargo": {"l": 2.1, "w": 0.74, "rim": 0.2, "draft": 0.05, "sheer": 0.07, "th": 0.08, "br": 0.13, "bl": 0.62, "band": 0.45},
	&"war": {"l": 2.8, "w": 0.64, "rim": 0.2, "draft": 0.05, "sheer": 0.09, "th": 0.075, "br": 0.13, "bl": 0.73, "band": 0.48},
}

static var _cache: Dictionary = {}
static var _oar_cache: Dictionary = {}
## Oar rests collected while a hull is drawn (see _rest_oar).
static var _rests: Array = []

## Oar of each kind (model units before SIZE): length inboard of the pivot (the
## grip end) and outboard (to the blade's tip); the punt's pole is held at its
## middle. One mesh per kind, so every oar of a boat is the same.
const OARS := {
	&"punt": Vector2(0.8, 0.8),
	&"fisher": Vector2(0.24, 0.78),
	&"cargo": Vector2(0.3, 0.84),
	&"war": Vector2(0.2, 0.7),
}
## Every recipe below is drawn at 1 and scaled up by SIZE as it is built
## (geometry and surface coordinates alike, so reed, planks and weave keep
## the world's texel size). The user asked for boats 2x the first draft.
const SIZE := 2.0
## Look trials (the user, 2026-12-17: walls far too thick, darker where it
## sits in the water): `wall` scales the wall thickness and the rim roll;
## `wet` how dark the soaked lower hull gets (0: not at all, 1: WET), fading
## out by `wet_top` of the way from the keel up to the rim. Picked by the
## user from trials (walls 50%, strong wet); --boatlook still overrides.
static var wall := 0.5
static var wet := 1.0
static var wet_top := 0.7
## The soaked reed at the keel: darker, a little greener (times HULL).
const WET := Color(0.42, 0.41, 0.34)

static var _material: ShaderMaterial
static var _detail_material: ShaderMaterial


## A boat of `kind` (one of KINDS; anything else: a punt). The same kind and
## seed give the same (shared) mesh.
static func build(kind: StringName, rng_seed := 0) -> ArrayMesh:
	var key := "%s/%d" % [kind, rng_seed]
	if _cache.has(key):
		return _cache[key]
	var k: StringName = kind if HULLS.has(kind) else &"punt"
	var b := BuildingGen._B.new()
	b.rng.seed = hash(key)
	b.xf = Transform3D(Basis.from_scale(Vector3.ONE * SIZE), Vector3.ZERO)
	var h := _Hull.new(HULLS[k], b.rng)
	_hull(b, h)
	var crew := PackedVector3Array()
	_rests = []
	b.attached = true # details: no outline (see detail_material())
	match k:
		&"punt": crew = _punt(b, h)
		&"fisher": crew = _fisher(b, h)
		&"cargo": crew = _cargo(b, h)
		&"war": crew = _war(b, h)
	for i in crew.size():
		crew[i] *= SIZE
	var oars: Array[Dictionary] = []
	for r: Dictionary in _rests:
		oars.append({"pivot": (r.pivot as Vector3) * SIZE, "rest": r.rest, "side": r.side})
	b.meta = {"beam": h.w * SIZE, "draft": h.draft * SIZE, "crew": crew, "oars": oars}
	b.attached = false
	b.xf = Transform3D.IDENTITY
	b.uv = _scaled(b.uv)
	b.uv2 = _scaled(b.uv2)
	b.duv = _scaled(b.duv)
	b.duv2 = _scaled(b.duv2)
	var m := b.commit(material())
	var d := b.commit(material(), true)
	if d != null:
		m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, d.surface_get_arrays(0), [], {},
			(Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT)
			| (Mesh.ARRAY_CUSTOM_R_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM1_SHIFT))
		m.surface_set_material(1, detail_material())
	# Size from what was drawn (bundles, oars out and all).
	var box := m.get_aabb()
	m.set_meta("length", box.size.z)
	m.set_meta("footprint", Vector2(maxf(box.size.x, (h.w + 0.1) * SIZE), box.size.z))
	_cache[key] = m
	return m


## The hull of `kind` as it is being built, the very boat build() gives in the
## end: 1 the keel, 2-3 its ribs, 4-7 reed bound on from the keel up to the
## rim, 8 lashed, its ends curled up, 9 dark with pitch.
const STAGES := 9

static func build_stage(kind: StringName, stage: int) -> ArrayMesh:
	var k: StringName = kind if HULLS.has(kind) else &"punt"
	stage = clampi(stage, 1, STAGES)
	var key := "%s/stage%d" % [k, stage]
	if _cache.has(key):
		return _cache[key]
	var b := BuildingGen._B.new()
	b.rng.seed = hash("%s/0" % k)
	b.xf = Transform3D(Basis.from_scale(Vector3.ONE * SIZE), Vector3.ZERO)
	var h := _Hull.new(HULLS[k], b.rng)
	if stage < 7:
		_frame(b, h, stage)
	if stage >= 4:
		var was := wet
		wet = was if stage >= 9 else 0.0
		_hull(b, h, mini(stage - 3, 4) * 2, stage >= 8)
		wet = was
	b.attached = false
	b.xf = Transform3D.IDENTITY
	b.uv = _scaled(b.uv)
	b.uv2 = _scaled(b.uv2)
	b.duv = _scaled(b.duv)
	b.duv2 = _scaled(b.duv2)
	var m := b.commit(detail_material() if stage < 4 else material())
	var d := b.commit(material(), true)
	if d != null:
		m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, d.surface_get_arrays(0), [], {},
			(Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT)
			| (Mesh.ARRAY_CUSTOM_R_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM1_SHIFT))
		m.surface_set_material(1, detail_material())
	_cache[key] = m
	return m


## The keel, a thick bundle of reed from end to end, and (stage 2: half of
## them, 3 on: all) the ribs bent up from it to the rim.
static func _frame(b: BuildingGen._B, h: _Hull, stage: int) -> void:
	b.begin_piece()
	var prev := Vector3.INF
	for i in 13:
		var t := lerpf(-0.97, 0.97, i / 12.0)
		var p := Vector3(0, h.yk(t) + 0.03, h.z(t))
		if prev.is_finite():
			_taper(b, prev, p, 0.032, 0.032, 6, THATCH, Vector3.RIGHT, 1.0)
		prev = p
	b.end_piece()
	if stage < 2:
		return
	b.tint = Color(2.0, 1.7, 1.3) # (fresh-cut, pale against the dark bay)
	var n := 7
	for k in (4 if stage == 2 else n):
		var t := lerpf(-0.75, 0.75, float(k) / (n - 1))
		b.begin_piece()
		prev = Vector3.INF
		for j in 9:
			var p := h.inner(t, j / 4.0 - 1.0)
			if prev.is_finite():
				b.beam(prev, p, 0.024, 4, TIMBER, LOG_END)
			prev = p
		b.end_piece()
	b.tint = Color.WHITE


## One oar of `kind` (the punt: its pole), pivot at the origin, the shaft
## along -Z, the blade end at -Z; model units, the same scale as build().
## Shared per kind (rng_seed is kept for the API; every oar is the same).
static func build_oar(kind: StringName, rng_seed := 0) -> ArrayMesh:
	var k: StringName = kind if OARS.has(kind) else &"punt"
	if _oar_cache.has(k):
		return _oar_cache[k]
	var b := BuildingGen._B.new()
	b.rng.seed = hash("oar/%s/%d" % [k, rng_seed])
	b.xf = Transform3D(Basis.from_scale(Vector3.ONE * SIZE), Vector3.ZERO)
	b.attached = true
	var io: Vector2 = OARS[k]
	if k == &"punt":
		b.beam(Vector3(0, 0, io.x), Vector3(0, 0, -io.y), 0.016, 5, TIMBER, LOG_END)
	else:
		_oar(b, Vector3(0, 0, io.x), Vector3(0, 0, -io.y), Vector3.UP)
	b.xf = Transform3D.IDENTITY
	b.duv = _scaled(b.duv)
	b.duv2 = _scaled(b.duv2)
	var m := b.commit(detail_material(), true)
	m.surface_set_material(0, detail_material())
	_oar_cache[k] = m
	return m


## Records an oar at rest (drawn by the caller with build_oar, not into the
## hull): its pivot, pointing at `toward` (blade side), blade face toward
## `flat`. Pre-SIZE model units.
static func _rest_oar(pivot: Vector3, toward: Vector3, flat: Vector3, side: int) -> void:
	var dir := (toward - pivot).normalized()
	var z := -dir
	var y := (flat - dir * flat.dot(dir)).normalized()
	var x := y.cross(z)
	_rests.append({"pivot": pivot, "rest": Basis(x, y, z), "side": side})


static func _scaled(a: PackedVector2Array) -> PackedVector2Array:
	for i in a.size():
		a[i] *= SIZE
	return a


static func clear_cache() -> void:
	_cache.clear()


## The look trials at once (see `wall`), the cache cleared.
static func set_look(p_wall: float, p_wet: float, p_wet_top: float) -> void:
	wall = p_wall
	wet = p_wet
	wet_top = p_wet_top
	_cache.clear()


## The building material, but boats float: no dark foot at y = 0 (only a
## faint wet line), like RoadBoards. Surface 0 of a boat (the hull's shell and
## its end bundles) wears it, dark pixel outline and all.
static func material() -> ShaderMaterial:
	if _material == null:
		_material = BuildingGen.plain_material().duplicate() as ShaderMaterial
		_material.set_shader_parameter("foot_shade", 0.86)
		_material.set_shader_parameter("thatch", STRAW)
	return _material


## Surface 1 (everything small: rolls, lashings, gear, benches): the same
## without the outline - a texel of outline round parts this thin would
## swallow them.
static func detail_material() -> ShaderMaterial:
	if _detail_material == null:
		_detail_material = material().duplicate() as ShaderMaterial
		_detail_material.next_pass = null
	return _detail_material


# ---------------------------------------------------------------------------
# The reed hull
# ---------------------------------------------------------------------------

## The hull's shape: stations along z from t = -1 (stern) to 1 (bow), each a
## U of reed from rim to rim. Slow wobbles (per boat) keep it hand-made.
class _Hull:
	var l: float
	var w: float
	var rim: float
	var draft: float
	var sheer: float
	var th: float
	var br: float
	var bl: float
	var band: float
	var ph := PackedFloat32Array()

	func _init(d: Dictionary, rng: RandomNumberGenerator) -> void:
		l = d.l
		w = d.w
		rim = d.rim
		draft = d.draft
		sheer = d.sheer
		th = d.th * BoatGen.wall
		br = d.br
		bl = d.bl
		band = d.band
		for i in 6:
			ph.append(rng.randf() * TAU)

	func z(t: float) -> float:
		return t * l * 0.5

	## Half width of the outside at t.
	func hw(t: float) -> float:
		var e := absf(t)
		var wob := 1.0 + 0.035 * sin(t * 6.0 + ph[0]) + 0.02 * sin(t * 13.0 + ph[1])
		return w * 0.5 * pow(maxf(1.0 - pow(e, 2.4), 0.0), 0.6) * wob

	## Rim height at t (on side s: the two sides sag a little differently).
	func yr(t: float, s := 0.0) -> float:
		var e := absf(t)
		return rim + sheer * e * e + 0.008 * sin(t * 5.0 + ph[2] + s) + 0.03 * pow(e, 8.0)

	## Keel (outside bottom) at t: rockered, rising to the rim at the ends.
	func yk(t: float) -> float:
		var e := absf(t)
		return lerpf(-draft, yr(t) - br * 0.9, pow(e, 3.0))

	## Inside half width and floor.
	func hw_in(t: float) -> float:
		return maxf(hw(t) - th, 0.0)

	func yk_in(t: float) -> float:
		return minf(maxf(yk(t) + th * 0.9, 0.03), yr(t) - 0.02)

	## A point on the outside at t, `u` around the U (-1: left rim, 0: keel,
	## 1: right rim).
	func outer(t: float, u: float) -> Vector3:
		var a := u * PI * 0.5
		var s := signf(u)
		return Vector3(hw(t) * sin(a), yk(t) + (yr(t, s) - yk(t)) * (1.0 - cos(a)), z(t))

	func inner(t: float, u: float) -> Vector3:
		var a := u * PI * 0.5
		var s := signf(u)
		var top := yr(t, s) - 0.012
		return Vector3(hw_in(t) * sin(a), yk_in(t) + (top - yk_in(t)) * (1.0 - cos(a)), z(t))

	## The middle of the rim roll on side s (top of the wall).
	func roll(t: float, s: float) -> Vector3:
		return (outer(t, s) + inner(t, s)) * 0.5 + Vector3(0, roll_r() * 0.45, 0)

	func roll_r() -> float:
		return th * 1.0

	## Outward direction of the outside at u.
	static func out_dir(u: float) -> Vector3:
		var a := u * PI * 0.5
		return Vector3(sin(a), -cos(a), 0.0)


const STATIONS := 16
const RING := 8


## `rows`: how many of its RING rows of reed are on, from the keel up; `bound`:
## the lashings and the curled ends too (build_stage: a hull half built).
static func _hull(b: BuildingGen._B, h: _Hull, rows := RING, bound := true) -> void:
	var ts := PackedFloat32Array()
	for i in STATIONS + 1:
		var t := float(i) / STATIONS * 2.0 - 1.0
		ts.append(signf(t) * pow(absf(t), 0.85)) # denser toward the ends
	# Few texel columns round the hull: the thatch's per-column strands become
	# a handful of smooth bundle rows along it instead of speckle.
	var arc := 0.07
	# Outside and inside.
	for side in 2:
		var inside := side == 1
		b.begin_piece()
		b.tint = INSIDE if inside else HULL
		var wet_rows := not inside and wet > 0.0
		for i in STATIONS:
			var t0 := ts[i]
			var t1 := ts[i + 1]
			for j in range((RING - rows) / 2, (RING + rows) / 2):
				var u0 := float(j) / RING * 2.0 - 1.0
				var u1 := float(j + 1) / RING * 2.0 - 1.0
				var q: Array
				if inside:
					q = [h.inner(t0, u0), h.inner(t1, u0), h.inner(t1, u1), h.inner(t0, u1)]
				else:
					q = [h.outer(t0, u0), h.outer(t1, u0), h.outer(t1, u1), h.outer(t0, u1)]
				var nn := _face_normal(q)
				var ref := _Hull.out_dir((u0 + u1) * 0.5) + Vector3(0, 0, signf(t0 + t1) * pow(absf(t0 + t1) * 0.5, 4.0) * 2.0)
				if inside:
					ref = -ref
				if nn.dot(ref) < 0.0:
					nn = -nn
				var uv := [Vector2((u0 + 1.0) * arc, (q[0] as Vector3).z + h.l + 1.0),
					Vector2((u0 + 1.0) * arc, (q[1] as Vector3).z + h.l + 1.0),
					Vector2((u1 + 1.0) * arc, (q[2] as Vector3).z + h.l + 1.0),
					Vector2((u1 + 1.0) * arc, (q[3] as Vector3).z + h.l + 1.0)]
				if wet_rows:
					# Soaked below, dry and bright toward the rim: by how
					# far up from the keel the quad's middle lies.
					var ym := ((q[0] as Vector3).y + (q[1] as Vector3).y + (q[2] as Vector3).y + (q[3] as Vector3).y) * 0.25
					var tm := (t0 + t1) * 0.5
					var up := (ym - h.yk(tm)) / maxf(h.yr(tm) - h.yk(tm), 1e-4)
					var k := (1.0 - smoothstep(0.0, wet_top, up)) * wet
					b.tint = HULL * Color.WHITE.lerp(WET, k)
				b.quad(q, uv, nn, Vector2(arc * 2.0, h.l), THATCH)
		b.end_piece()
	b.tint = Color.WHITE
	if rows < RING:
		return
	# The top of the walls, and the fat roll of reed along each rim.
	for s: float in [-1.0, 1.0]:
		b.begin_piece()
		for i in STATIONS:
			var t0 := ts[i]
			var t1 := ts[i + 1]
			var q := [h.outer(t0, s), h.outer(t1, s), h.inner(t1, s), h.inner(t0, s)]
			var nn := _face_normal(q)
			if nn.y < 0.0:
				nn = -nn
			b.quad(q, [Vector2(0, 1), Vector2(0, 2), Vector2(0.05, 2), Vector2(0.05, 1)], nn, Vector2(0.05, h.l), THATCH)
		b.end_piece()
		b.attached = true
		b.begin_piece()
		var prev := h.roll(-0.97, s)
		for i in range(1, 13):
			var t := lerpf(-0.97, 0.97, i / 12.0)
			var p := h.roll(t, s)
			_taper(b, prev, p, h.roll_r(), h.roll_r(), 5, THATCH, Vector3.UP, 1.0)
			prev = p
		b.end_piece()
		b.attached = false
	if not bound:
		return
	# Rope bands round the hull.
	b.attached = true
	var n := maxi(2, int(h.l * 0.8 / h.band))
	for k in n + 1:
		var t := lerpf(-0.8, 0.8, float(k) / n) + b.rng.randf_range(-0.03, 0.03)
		_band(b, h, t)
	_lip(b, h)
	b.attached = false
	# The bound bundles curling up at both ends.
	for s: float in [-1.0, 1.0]:
		_curl(b, h, s)


## The flat normal of a quad (p0, p1, p3).
static func _face_normal(q: Array) -> Vector3:
	var a: Vector3 = q[0]
	var nn := ((q[1] as Vector3) - a).cross((q[3] as Vector3) - a)
	if nn.length_squared() < 1e-12:
		nn = ((q[2] as Vector3) - (q[1] as Vector3)).cross((q[3] as Vector3) - (q[2] as Vector3))
	return nn.normalized() if nn.length_squared() > 1e-12 else Vector3.UP


## A dark line of shadow round the hull where it meets the water: a flat
## strip just over y = 0, along both sides where the hull dips in.
static func _lip(b: BuildingGen._B, h: _Hull) -> void:
	var n := 18
	var wide := 0.04
	for s: float in [-1.0, 1.0]:
		b.begin_piece()
		var prev_in := Vector3.INF
		var prev_out := Vector3.INF
		for i in n + 1:
			var t := lerpf(-1.0, 1.0, float(i) / n)
			var yk := h.yk(t)
			var yr := h.yr(t, s)
			var inner := Vector3.INF
			var outer := Vector3.INF
			if yk < 0.0:
				var a := acos(clampf(1.0 + yk / (yr - yk), -1.0, 1.0))
				var x := h.hw(t) * sin(a)
				var k := clampf(-yk / maxf(h.draft, 1e-4), 0.0, 1.0)
				inner = Vector3(s * (x - 0.004), 0.005, h.z(t))
				outer = Vector3(s * (x + wide * sqrt(k)), 0.005, h.z(t))
			if inner.x != INF and prev_in.x != INF:
				b.quad([prev_in, inner, outer, prev_out], [Vector2(0, 1), Vector2(0.1, 1), Vector2(0.1, 1.03), Vector2(0, 1.03)],
					Vector3.UP, Vector2(0.1, 0.03), DARK)
			prev_in = inner
			prev_out = outer
		b.end_piece()
	b.tint = Color.WHITE


## A rope band round the hull at t: over the outside and both rolls.
static func _band(b: BuildingGen._B, h: _Hull, t: float) -> void:
	b.begin_piece()
	b.tint = LASHING
	var dz := 0.036
	var dt := dz / (h.l * 0.5)
	for j in RING:
		var u0 := float(j) / RING * 2.0 - 1.0
		var u1 := float(j + 1) / RING * 2.0 - 1.0
		var o0 := _Hull.out_dir(u0) * 0.01
		var o1 := _Hull.out_dir(u1) * 0.01
		var q := [h.outer(t - dt, u0) + o0, h.outer(t + dt, u0) + o0, h.outer(t + dt, u1) + o1, h.outer(t - dt, u1) + o1]
		var nn := _face_normal(q)
		if nn.dot(_Hull.out_dir((u0 + u1) * 0.5)) < 0.0:
			nn = -nn
		b.quad(q, [Vector2(0, 1), Vector2(0, 1.05), Vector2(0.1, 1.05), Vector2(0.1, 1)], nn, Vector2(0.1, 0.05), THATCH)
	for s: float in [-1.0, 1.0]:
		var c := h.roll(t, s)
		_taper(b, c - Vector3(0, 0, dz), c + Vector3(0, 0, dz), h.roll_r() * 1.25, h.roll_r() * 1.25, 5, THATCH, Vector3.UP)
	b.tint = Color.WHITE
	b.end_piece()


## The bundle at one end (s = 1: bow): out of the hull, up and curling back,
## lashed every other joint, a frayed tuft at the tip.
static func _curl(b: BuildingGen._B, h: _Hull, s: float) -> void:
	b.attached = true # outlined, a bundle this thin turns dark
	b.begin_piece()
	var p0 := Vector3(0, h.yr(0.72 * s) - h.br * 0.3, h.z(0.72 * s))
	var p1 := Vector3(0, h.yr(s) - h.br * 0.2, h.z(s))
	var r := h.br
	_taper(b, p0, p1, r * 0.95, r, 6, THATCH, Vector3.RIGHT, 1.0)
	var steps := 6
	var seg := h.bl / steps
	var head := deg_to_rad(14.0) # reaching out first (long seen from above) ...
	var end := deg_to_rad(b.rng.randf_range(74.0, 92.0)) # ... then up to about upright, the tip nodding in
	var prev := p1
	var pr := r
	for k in steps:
		head = lerpf(head, end, 1.0 / (steps - k) * 1.15)
		var d := Vector3(0, sin(head), cos(head) * s)
		d.x = b.rng.randf_range(-0.04, 0.04)
		var p := prev + d.normalized() * seg
		var nr := r * lerpf(1.0, 0.58, float(k + 1) / steps)
		_taper(b, prev, p, pr, nr, 6, THATCH, Vector3.RIGHT, 1.0 + k * seg)
		if k % 2 == 0:
			var dir := (p - prev).normalized()
			b.tint = LASHING
			_taper(b, prev + dir * seg * 0.3, prev + dir * seg * 0.62, pr * 1.15, pr * 1.12, 6, THATCH, Vector3.RIGHT)
			b.tint = Color.WHITE
		prev = p
		pr = nr
	# The tuft: the reed ends fanning out, ragged at the tip.
	var tipd := Vector3(0, sin(head), cos(head) * s).normalized()
	var mid := prev + tipd * 0.07
	_taper(b, prev - tipd * 0.005, mid, pr * 0.95, pr * 1.4, 7, THATCH, Vector3.RIGHT)
	_taper(b, prev + tipd * 0.13, mid, pr * 0.25, pr * 1.4, 7, THATCH, Vector3.RIGHT, 0.0)
	b.end_piece()
	b.attached = false


## A tapered round (sides `sides`) from a (radius r0) to e (r1) with end caps.
## `ref`: a direction it never runs along (keeps chained pieces untwisted).
## UV y runs along it from `v0` (thatch frays below 0.15: start at 1 unless
## the end at `a` is meant to be ragged).
static func _taper(b: BuildingGen._B, a: Vector3, e: Vector3, r0: float, r1: float, sides: int, mat: int,
		ref: Vector3, v0 := 1.0, open_a := false) -> void:
	var dv := e - a
	var l := dv.length()
	if l < 1e-4:
		return
	b.begin_piece()
	var dir := dv / l
	var ux := dir.cross(ref)
	if ux.length_squared() < 1e-6:
		ux = dir.cross(Vector3.FORWARD)
	ux = ux.normalized()
	var uy := ux.cross(dir).normalized()
	var circ := TAU * maxf(r0, r1)
	var segw := circ / sides
	for i in sides:
		var a0 := TAU * i / sides + PI / sides
		var a1 := TAU * (i + 1) / sides + PI / sides
		var d0 := ux * cos(a0) + uy * sin(a0)
		var d1 := ux * cos(a1) + uy * sin(a1)
		var am := (a0 + a1) * 0.5
		var nn := ((ux * cos(am) + uy * sin(am)) * l + dir * (r0 - r1)).normalized()
		b.quad([a + d0 * r0, a + d1 * r0, e + d1 * r1, e + d0 * r1],
			[Vector2(segw * i, v0), Vector2(segw * (i + 1), v0), Vector2(segw * (i + 1), v0 + l), Vector2(segw * i, v0 + l)],
			nn, Vector2(circ, l), mat)
		var c0 := Vector2(r1, r1) + Vector2(cos(a0), sin(a0)) * r1
		var c1 := Vector2(r1, r1) + Vector2(cos(a1), sin(a1)) * r1
		b.tri(e, e + d0 * r1, e + d1 * r1, Vector2(r1, r1 + 1.0), c0 + Vector2(0, 1), c1 + Vector2(0, 1), dir, Vector2(r1 * 2, r1 * 2), mat)
		if not open_a:
			b.tri(a, a + d0 * r0, a + d1 * r0, Vector2(r0, r0 + 1.0), Vector2(r0, r0 + 1.0) + Vector2(cos(a0), sin(a0)) * r0,
				Vector2(r0, r0 + 1.0) + Vector2(cos(a1), sin(a1)) * r0, -dir, Vector2(r0 * 2, r0 * 2), mat)
		else:
			b.tri(a, a + d0 * r0, a + d1 * r0, Vector2(r0, 0.0), Vector2(r0, 0.0), Vector2(r0, 0.0), -dir, Vector2(r0 * 2, r0 * 2), mat)
	b.end_piece()


# ---------------------------------------------------------------------------
# Props
# ---------------------------------------------------------------------------

## An oar from the grip to the blade's tip, its blade facing `flat`.
static func _oar(b: BuildingGen._B, grip: Vector3, tip: Vector3, flat: Vector3) -> void:
	b.begin_piece()
	var dir := (tip - grip).normalized()
	var bl := 0.17
	var root := tip - dir * bl
	b.beam(grip, root + dir * 0.02, 0.012, 4, TIMBER)
	var side := dir.cross(flat).normalized()
	BuildingGen._sheet_quad(b, [root - side * 0.024, root + side * 0.024, tip + side * 0.036, tip - side * 0.036], PLANKS)
	b.end_piece()


## A round shield hung at `at`, its face toward `out`: quartered red and white,
## an iron boss.
static func _shield(b: BuildingGen._B, at: Vector3, out: Vector3, r: float) -> void:
	b.begin_piece()
	var side := out.cross(Vector3.UP).normalized()
	var up := side.cross(out).normalized()
	var front := at + out * 0.006
	var n := 12
	var turn := b.rng.randf_range(-0.2, 0.2) + PI * 0.25
	var c := Vector2(r, r + 0.5)
	for i in n:
		var a0 := TAU * i / n + turn
		var a1 := TAU * (i + 1) / n + turn
		var e0 := side * cos(a0) + up * sin(a0)
		var e1 := side * cos(a1) + up * sin(a1)
		b.tint = SHIELD_RED if (i / 3) % 2 == 0 else SHIELD_WHITE
		b.tri(front, front + e0 * r, front + e1 * r, c, c + Vector2(cos(a0), sin(a0)) * r, c + Vector2(cos(a1), sin(a1)) * r,
			out, Vector2(r * 2, r * 2), CLOTH)
		b.tint = Color(0.8, 0.8, 0.8)
		b.quad([front + e0 * r, front + e1 * r, at + e1 * r * 1.02, at + e0 * r * 1.02],
			[Vector2(0, 0), Vector2(0.02, 0), Vector2(0.02, 0.01), Vector2(0, 0.01)], (e0 + e1).normalized(), Vector2(0.02, 0.01), TIMBER)
		b.tri(at, at + e0 * r, at + e1 * r, c, c, c, -out, Vector2(r * 2, r * 2), TIMBER)
	b.tint = Color.WHITE
	b.beam(front - out * 0.002, front + out * 0.018, r * 0.24, 6, METAL)
	b.end_piece()


## A cone fish trap of woven withies standing on `at`.
static func _trap(b: BuildingGen._B, at: Vector3, r: float, h: float) -> void:
	b.begin_piece()
	b.frustum(at, r, r * 0.45, h, 7, WATTLE)
	b.prism(at + Vector3(0, h - 0.003, 0), r * 0.45, 0.006, 7, DARK)
	b.tint = ROPE
	b.frustum(at + Vector3(0, h * 0.3, 0), r * 0.86, r * 0.83, 0.012, 7, TIMBER)
	b.tint = Color.WHITE
	b.end_piece()


static func _crate(b: BuildingGen._B, at: Vector3, s: Vector3, yaw: float) -> void:
	b.begin_piece()
	var keep := b.xf
	b.xf = keep * Transform3D(Basis(Vector3.UP, yaw), at)
	b.box(Vector3.ZERO, s, PLANKS)
	for x: float in [-1.0, 1.0]:
		for z: float in [-1.0, 1.0]:
			var p := Vector3(s.x * 0.5 * x, 0, s.z * 0.5 * z)
			b.beam(p, p + Vector3(0, s.y + 0.004, 0), 0.011, 4, TIMBER)
	b.box(Vector3(0, s.y, 0), Vector3(s.x * 0.95, 0.008, 0.03), TIMBER)
	b.xf = keep
	b.end_piece()


## Coiled rope lying on `at`.
static func _coil(b: BuildingGen._B, at: Vector3, r: float) -> void:
	b.begin_piece()
	b.tint = ROPE
	for k in 2:
		var rr := r - k * 0.016
		var n := 7
		var y := at.y + 0.009 + k * 0.012
		for i in n:
			var a0 := TAU * i / n
			var a1 := TAU * (i + 1) / n + 0.08
			b.beam(Vector3(at.x + cos(a0) * rr, y, at.z + sin(a0) * rr), Vector3(at.x + cos(a1) * rr, y, at.z + sin(a1) * rr), 0.009, 3, TIMBER)
	b.tint = Color.WHITE
	b.end_piece()


## A net heaped inside and hung over the rim on side s from t0 to t1, floats
## along its lower edge.
static func _net(b: BuildingGen._B, h: _Hull, s: float, t0: float, t1: float) -> void:
	var n := 3
	for i in n:
		var ta := lerpf(t0, t1, float(i) / n)
		var tb := lerpf(t0, t1, float(i + 1) / n)
		var ra := h.roll(ta, s) + Vector3(0, h.roll_r() * 0.7, 0)
		var rb := h.roll(tb, s) + Vector3(0, h.roll_r() * 0.7, 0)
		var dip_a := b.rng.randf_range(0.0, 0.03)
		var dip_b := b.rng.randf_range(0.0, 0.03)
		var fa := Vector3(s * (h.hw(ta) + 0.03), 0.02 + dip_a, h.z(ta))
		var fb := Vector3(s * (h.hw(tb) + 0.03), 0.02 + dip_b, h.z(tb))
		BuildingGen._sheet_quad(b, [fa, fb, rb, ra], NET)
		var ia := Vector3(s * h.hw_in(ta) * 0.1, h.yk_in(ta) + 0.015, h.z(ta) + 0.03)
		var ib := Vector3(s * h.hw_in(tb) * 0.2, h.yk_in(tb) + 0.015, h.z(tb) - 0.02)
		BuildingGen._sheet_quad(b, [ia, ib, rb, ra], NET)
		b.tint = Color(0.75, 0.62, 0.5)
		b.prism((fa + fb) * 0.5 - Vector3(0, 0.012, 0) + Vector3(s * 0.008, 0, 0), 0.016, 0.026, 6, LOG_END)
		b.tint = Color.WHITE


## Low posts along the rolls on both sides (|t| < tm), lashed at the top,
## with a top rail (and a middle one if `mid`).
static func _railing(b: BuildingGen._B, h: _Hull, tm: float, ph: float, gap: float, mid: bool) -> void:
	var n := maxi(2, int(round(h.l * tm / gap)))
	for s: float in [-1.0, 1.0]:
		b.begin_piece()
		var tops: Array[Vector3] = []
		for i in n + 1:
			var t := lerpf(-tm, tm, float(i) / n)
			var base := h.roll(t, s) - Vector3(0, h.roll_r() * 0.6, 0)
			var top := BuildingGen._post(b, base, ph + h.roll_r() + b.rng.randf_range(-0.012, 0.012), 0.016, 0.008)
			tops.append(top)
			b.tint = ROPE
			b.beam(top - Vector3(0, 0.04, 0), top - Vector3(0, 0.012, 0), 0.027, 4, TIMBER)
			b.tint = Color.WHITE
		for i in n:
			var a := tops[i] - Vector3(0, 0.012, 0)
			var e := tops[i + 1] - Vector3(0, 0.012, 0)
			b.beam(a, e, 0.013, 4, TIMBER)
			if mid:
				b.beam(a.lerp(Vector3(a.x, h.roll(0, s).y, a.z), 0.5), e.lerp(Vector3(e.x, h.roll(0, s).y, e.z), 0.5), 0.011, 4, TIMBER)
		b.end_piece()


# ---------------------------------------------------------------------------
# The kinds
# ---------------------------------------------------------------------------

static func _punt(b: BuildingGen._B, h: _Hull) -> PackedVector3Array:
	var fl := h.yk_in(0.0)
	# A little woven seat across the middle.
	var sz := 0.06
	var sy := fl + 0.045
	b.begin_piece()
	b.box(Vector3(0, sy, sz), Vector3(h.hw_in(0.08) * 2.0 + 0.01, 0.028, 0.17), WATTLE)
	for x: float in [-1.0, 1.0]:
		b.box(Vector3(x * 0.06, fl, sz), Vector3(0.025, sy - fl, 0.12), TIMBER)
	b.end_piece()
	# The pole lying across, out over both ends.
	var pa := Vector3(0.24, h.yr(-0.9) + 0.03, -0.82)
	var pe := Vector3(-0.12, h.yr(0.6) + 0.025, 0.72)
	_rest_oar((pa + pe) * 0.5, pa, Vector3.UP, 0)
	return PackedVector3Array([Vector3(0, fl, -0.32), Vector3(0, sy + 0.028, sz)])


static func _fisher(b: BuildingGen._B, h: _Hull) -> PackedVector3Array:
	var fl := h.yk_in(0.0)
	# Ribs inside the reed.
	var ribs := 5
	for i in ribs:
		var t := lerpf(-0.62, 0.62, float(i) / (ribs - 1))
		b.begin_piece()
		var prev := h.inner(t, -1.0) + Vector3(0.008, 0.008, 0)
		for k in range(1, 5):
			var u := -1.0 + k * 0.5
			var p := h.inner(t, u) - _Hull.out_dir(u) * 0.01
			if k == 4:
				p += Vector3(-0.008, 0.008, 0)
			b.beam(prev, p, 0.013, 4, TIMBER)
			prev = p
		b.end_piece()
	# A floor of three boards.
	b.tint = DECK
	b.begin_piece()
	for x: float in [-0.07, 0.0, 0.07]:
		var zl := 0.95 + b.rng.randf_range(-0.08, 0.04)
		b.box(Vector3(x, fl + 0.012, b.rng.randf_range(-0.03, 0.03)), Vector3(0.068, 0.014, zl), PLANKS)
	b.end_piece()
	b.tint = Color.WHITE
	# A thwart.
	var ty := h.yr(0.0) - 0.05
	b.box(Vector3(0, ty, 0.18), Vector3(h.hw_in(0.2) * 2.0 + 0.02, 0.022, 0.08), PLANKS)
	# Cone trap, basket of fish, the net over the right side, two oars.
	_trap(b, Vector3(-0.08, fl + 0.026, 0.46), 0.075, 0.17)
	BuildingGen._basket(b, Vector3(0.07, fl + 0.026, 0.34), 0.075, 0.06, FISH)
	_net(b, h, 1.0, -0.62, 0.1)
	# Two oars shipped in their oarlocks on the rim, along the boat, blades
	# out past the stern.
	for s: float in [-1.0, 1.0]:
		var lock := h.roll(0.12, s) + Vector3(0, h.roll_r() * 0.8, 0)
		_rest_oar(lock, Vector3(s * (h.hw(-0.8) + 0.1), 0.05, -0.62 + s * 0.04), Vector3(0.3 * s, 1, 0).normalized(), int(s))
	return PackedVector3Array([Vector3(0, ty + 0.022, 0.18), Vector3(0, fl + 0.026, -0.4)])


static func _cargo(b: BuildingGen._B, h: _Hull) -> PackedVector3Array:
	var dy := h.yr(0.0) - 0.035
	# A flat deck of planks laid across.
	b.tint = DECK
	b.begin_piece()
	var z := -h.l * 0.5 * 0.74
	while z < h.l * 0.5 * 0.74:
		var pw := 0.075 + b.rng.randf_range(-0.01, 0.01)
		var t := (z + pw * 0.5) / (h.l * 0.5)
		var wd := (h.hw_in(t) + h.th * 0.35) * 2.0
		b.box(Vector3(b.rng.randf_range(-0.01, 0.01), dy - 0.02, z + pw * 0.5), Vector3(wd, 0.02, pw - 0.002), PLANKS)
		z += pw
	b.end_piece()
	b.tint = Color.WHITE
	# Low post-and-rail sides.
	_railing(b, h, 0.72, 0.1, 0.32, false)
	# Sacks, a crate, a basket trap toward the bow; coiled rope aft.
	BuildingGen._sack(b, Vector3(-0.13, dy, 0.24), 0.1, 0.15)
	BuildingGen._sack(b, Vector3(-0.03, dy, 0.42), 0.1, 0.16)
	BuildingGen._sack(b, Vector3(-0.15, dy + 0.12, 0.34), 0.085, 0.13)
	_crate(b, Vector3(0.15, dy, 0.5), Vector3(0.24, 0.2, 0.24), b.rng.randf_range(-0.15, 0.15))
	_trap(b, Vector3(0.0, dy, 0.72), 0.085, 0.2)
	_coil(b, Vector3(-0.13, dy, -0.5), 0.075)
	# A cloth thrown over the left rail.
	var ca := h.roll(-0.2, -1.0) + Vector3(0, 0.12, 0)
	var ce := h.roll(0.05, -1.0) + Vector3(0, 0.12, 0)
	b.tint = Color(0.62, 0.6, 0.55)
	BuildingGen._sheet_quad(b, [ca + Vector3(-0.025, -0.13, 0.01), ce + Vector3(-0.025, -0.14, 0), ce + Vector3(0, 0.008, 0), ca + Vector3(0, 0.008, 0)], CLOTH)
	BuildingGen._sheet_quad(b, [ca + Vector3(0.1, -0.1, 0.02), ce + Vector3(0.09, -0.1, 0), ce + Vector3(0, 0.008, 0), ca + Vector3(0, 0.008, 0)], CLOTH)
	b.tint = Color.WHITE
	# Two oars resting across the deck, out over the right side.
	for s: float in [-1.0, 1.0]:
		var lock := h.roll(-0.05, s) + Vector3(0, h.roll_r() * 0.8 + 0.1, 0)
		_rest_oar(lock, Vector3(s * (h.hw(-0.6) + 0.12), dy - 0.04, -0.95 + s * 0.05), Vector3(0.3 * s, 1, 0).normalized(), int(s))
	return PackedVector3Array([Vector3(0.05, dy, -0.25), Vector3(0.1, dy, 0.1), Vector3(-0.08, dy, -0.7)])


static func _war(b: BuildingGen._B, h: _Hull) -> PackedVector3Array:
	var fl := h.yk_in(0.0)
	b.tint = DECK
	b.begin_piece()
	for x: float in [-0.09, 0.0, 0.09]:
		b.box(Vector3(x, fl + 0.012, b.rng.randf_range(-0.04, 0.04)), Vector3(0.085, 0.014, h.l * 0.62), PLANKS)
	b.end_piece()
	b.tint = Color.WHITE
	# Rowing benches.
	var benches := 4
	var by := h.yr(0.0) - 0.06
	var bz := PackedFloat32Array()
	for i in benches:
		var t := lerpf(-0.5, 0.42, float(i) / (benches - 1))
		bz.append(h.z(t))
		b.box(Vector3(b.rng.randf_range(-0.01, 0.01), by, h.z(t)), Vector3(h.hw_in(t) * 2.0 + h.th * 0.6, 0.024, 0.085), PLANKS)
	# The railing of lashed posts.
	_railing(b, h, 0.74, 0.17, 0.27, true)
	# Oars out on both sides, between the shields.
	for s: float in [-1.0, 1.0]:
		for i in benches:
			var z := bz[i] - 0.06
			var t := z / (h.l * 0.5)
			var lock := h.roll(t, s) + Vector3(0, 0.08, 0)
			var tip := Vector3(s * (h.hw(t) + 0.55), 0.015, z - 0.22 + b.rng.randf_range(-0.04, 0.04))
			_rest_oar(lock, tip, Vector3(0, 1, 0).lerp(Vector3(s, 0, 0), 0.3).normalized(), int(s))
	# Shields along both sides, over the rail.
	for s: float in [-1.0, 1.0]:
		for i in 3:
			var z := (bz[i] + bz[i + 1]) * 0.5 + b.rng.randf_range(-0.02, 0.02)
			var t := z / (h.l * 0.5)
			var c := h.roll(t, s) + Vector3(s * (h.roll_r() + 0.016), 0.075, 0)
			_shield(b, c, Vector3(s, 0, 0), 0.12)
	# Spears standing at the stern.
	for i in 4:
		var base := Vector3(-0.07 + i * 0.05 + b.rng.randf_range(-0.01, 0.01), fl + 0.02, h.z(-0.66) + b.rng.randf_range(-0.03, 0.03))
		var top := base + Vector3(b.rng.randf_range(-0.04, 0.04), 0.62 + b.rng.randf_range(-0.05, 0.05), b.rng.randf_range(-0.07, 0.0))
		var dir := (top - base).normalized()
		b.begin_piece()
		b.beam(base, top, 0.011, 4, TIMBER)
		b.beam(top - dir * 0.004, top + dir * 0.014, 0.018, 4, METAL)
		_taper(b, top + dir * 0.014, top + dir * 0.1, 0.024, 0.003, 4, METAL, Vector3.RIGHT)
		b.end_piece()
	var crew := PackedVector3Array()
	for z: float in bz:
		crew.append(Vector3(-0.1, by + 0.024, z))
		crew.append(Vector3(0.1, by + 0.024, z))
	crew.append(Vector3(0, fl + 0.026, h.z(-0.72)))
	return crew
