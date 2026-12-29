class_name BoatWakes
extends MeshInstance3D
## The water's answer to the boats (the user, 2026-12-17: "we def. need some
## sort of wave in front of the ship. The water needs to react proper."):
##   - a bow wave: a curl of foam at the bow, pushed out to both sides, as
##     big as the boat is fast;
##   - a wake: two foam lines spreading out behind in a V and fading, laid
##     down where the stern really went (a turn leaves a curved wake), and
##     churned water just behind the stern;
##   - oars: a splash and a ring where a blade goes in and where it comes
##     out; the punt's pole: a ring where it is planted;
##   - at rest: a faint ring lapping out from the hull now and then.
## All of it scales with the boat (hull length and beam) and its way.
## One mesh for every boat, built anew each frame (a single draw call),
## shaded by boat_foam.gdshader: crisp foam texels in two tones.
##   var w := BoatWakes.new(); boats.add_child(w)
##   w.update(boats, delta)   # after the boats are placed

const SHADER := preload("res://shaders/boat_foam.gdshader")
## Wake: a point laid every SEG of the stern's way (times the hull length),
## lasting LIFE seconds (plus LIFE_PER_LEN a unit of hull), its lines
## spreading SPREAD units a second at full way.
const SEG := 0.06
const LIFE := 2.2
const LIFE_PER_LEN := 0.22
const SPREAD := 0.75
## Above the water (units): no z-fighting with its surface.
const LIFT := 0.035
## Rings: segments round, and the band's width (units: about two texels).
const RING_SEGS := 18
const RING_W := 0.16

## Per boat: {trail: [{p, side, t, spd, half, y}], way: eased speed 0..1,
## last_stroke, lap: seconds to the next lap ring}.
var _state := {}
## Rings and splashes on the water: {kind: "ring"/"splash", p, y, t, life,
## r0, r1, ax (ellipse: the long axis's direction, len/beam ratio), str}.
var _fx: Array[Dictionary] = []
var _time := 0.0
## The bow's look (the user picked all three at bow:1.5, 2026-12-17). For
## trials, --wakelook= lists the ones to keep (e.g. cut,spray,bow:2; none):
##   cut: a tight, bright, churning line of foam along the waterline, the
##        bow wave then standing further out and softer;
##   spray: droplets thrown up and out at the bow (and off dipping oars),
##        falling back with a tiny ring;
##   trough: the dark hollow beside the hull behind the bow wave.
var cut := true
var spray := true
var trough := true
## How big the bow's effects stand (--wakelook=...,bow:1.5): reach, widths,
## brightness and spray grow with it.
var bow_size := 1.5
## Droplets in the air: {p: Vector3, v: Vector3, y (the water under it)}.
var _drops: Array[Dictionary] = []
const GRAVITY := 7.0
## A screen texel in world units (CameraController.TEXEL, pixel.gdshaderinc).
const PX := 0.09
var _mesh := ArrayMesh.new()
var _rng := RandomNumberGenerator.new()

# The arrays of the frame being built.
var _v := PackedVector3Array()
var _c := PackedColorArray()
var _uv := PackedVector2Array()
var _i := PackedInt32Array()


func _ready() -> void:
	name = "BoatWakes"
	mesh = _mesh
	var mat := ShaderMaterial.new()
	mat.shader = SHADER
	material_override = mat
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# Built in world space, anywhere on the map: never culled.
	custom_aabb = AABB(Vector3(-1e5, -1e3, -1e5), Vector3(2e5, 2e3, 2e5))
	_rng.seed = 911
	var args := Level.user_args()
	if not args.has("wakelook"):
		return
	cut = false
	spray = false
	trough = false
	for o in String(args.wakelook).split(","):
		match o:
			"cut": cut = true
			_ when o.begins_with("bow:"): bow_size = maxf(o.trim_prefix("bow:").to_float(), 0.1)
			"spray": spray = true
			"trough": trough = true


func update(boats: Boats, delta: float) -> void:
	_time += delta
	_v.clear()
	_c.clear()
	_uv.clear()
	_i.clear()
	var alive := {}
	for b in boats.fleet:
		if not is_instance_valid(b.node):
			continue
		alive[b] = true
		_boat(boats, b, delta)
	for b in _state.keys():
		if not alive.has(b):
			_state.erase(b)
	_draw_fx()
	_draw_drops(delta)
	_mesh.clear_surfaces()
	if _i.is_empty():
		return
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = _v
	arr[Mesh.ARRAY_COLOR] = _c
	arr[Mesh.ARRAY_TEX_UV] = _uv
	arr[Mesh.ARRAY_INDEX] = _i
	_mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)


func _boat(boats: Boats, b: Boats.Boat, delta: float) -> void:
	if not _state.has(b):
		_state[b] = {"trail": [], "way": 0.0, "last_stroke": b.stroke, "lap": _rng.randf_range(0.5, 2.5)}
	var st: Dictionary = _state[b]
	var l := boats.hull_length(b)
	var beam := boats.hull_beam(b)
	var y := boats.water_y(b.pos) + LIFT
	var full := float(Boats.SPECS[b.kind].speed)
	var want := clampf(b.speed / maxf(full, 0.01), 0.0, 1.0) if b.sailing else 0.0
	st.way = move_toward(st.way, want, delta * 1.2)
	var way: float = st.way
	var side := Vector2(b.way_dir().y, -b.way_dir().x)
	var wl := _waterline(b)
	# The wake: points laid where the hull leaves the water - the lines from
	# its sides near the stern, the churn from the stern itself.
	var aft := _wl_at(wl, b, -0.8)
	var half := _wl_hw(wl, -0.8) + 0.04
	var stern := _wl_at(wl, b, -1.0)
	var trail: Array = st.trail
	var life := LIFE + LIFE_PER_LEN * l
	var now := {"p": aft, "s": stern, "side": side, "t": _time, "spd": way, "half": half, "y": y}
	if way > 0.05 and (trail.is_empty() or (trail[-1].p as Vector2).distance_to(aft) > SEG * l):
		trail.append(now)
	while not trail.is_empty() and _time - float(trail[0].t) > life:
		trail.pop_front()
	_wake(trail, now, life, l)
	# At the bow: the wave, where the hull cuts in, the hollow, the spray.
	if way > 0.03:
		var raw := way
		way = sqrt(way) # (a slow boat still pushes a little wave)
		_bow(wl, b, side, y, l, beam, way)
		if cut:
			_cut(wl, b, side, y, l, beam, way)
		if trough:
			_trough(wl, b, side, y, beam, way)
		if spray:
			st.spray = float(st.get("spray", 0.0)) + delta * 60.0 * bow_size * pow(raw, 1.5) * clampf(l / 9.0, 0.5, 1.3)
			while st.spray >= 1.0:
				st.spray -= 1.0
				var sd := -1.0 if _rng.randf() < 0.5 else 1.0
				var t := _rng.randf_range(0.55, 0.95)
				var o := _wl_at(wl, b, t) + side * sd * (_wl_hw(wl, t) + 0.05)
				# Carried along with the boat, thrown a little out and up.
				var v := b.way_dir() * b.speed * 0.9 + side * sd * _rng.randf_range(0.3, 0.8) * (0.4 + raw) * sqrt(bow_size)
				_drops.append({"p": Vector3(o.x, y + 0.04, o.y), "v": Vector3(v.x, _rng.randf_range(1.3, 2.3) * (0.5 + 0.5 * raw) * sqrt(bow_size), v.y),
					"y": y, "big": _rng.randf() < 0.45 * minf(bow_size, 2.0)})
	# Oars and pole: in, and out again.
	var t0: float = st.last_stroke
	var t1 := b.stroke
	st.last_stroke = t1
	if b.rowing > 0.5 and not b.oars.is_empty():
		var wrapped := t1 < t0 # (0: blades in / the pole planted)
		var out := t0 < 0.45 and t1 >= 0.45
		if wrapped or out:
			for o in b.oars:
				var e: Dictionary = o.get_meta("oar")
				var pole := int(e.get("side", 0)) == 0
				if pole and not wrapped:
					continue
				var tip := _tip(o)
				var p := Vector2(tip.x, tip.z)
				var s := clampf(l / 9.0, 0.5, 1.2)
				_fx.append({"kind": "ring", "p": p, "y": y, "t": _time, "life": 1.3 if pole else 0.9,
					"r0": 0.12 * s, "r1": (0.75 if pole else 0.5) * s, "ax": Vector2.RIGHT, "ratio": 1.0, "str": 0.85})
				if not pole:
					_fx.append({"kind": "splash", "p": p, "y": y, "t": _time, "life": 0.3,
						"r0": 0.1 * s, "r1": 0.24 * s, "str": 1.0 if wrapped else 0.8})
					if spray and not wrapped:
						# Off the blade as it comes out (with the boat's way).
						for d in 2:
							var dv := b.way_dir() * b.speed * 0.8 + Vector2.from_angle(_rng.randf() * TAU) * _rng.randf_range(0.1, 0.35)
							_drops.append({"p": Vector3(p.x, y + 0.06, p.y), "v": Vector3(dv.x, _rng.randf_range(0.5, 1.0), dv.y),
								"y": y, "big": false})
	# At rest: a lap ring now and then round the waterline, as it rocks.
	if not b.sailing and way < 0.05 and not (b.beached and b.pos.distance_to(b.berth) < 0.5):
		st.lap -= delta
		if st.lap <= 0.0:
			st.lap = _rng.randf_range(2.2, 3.6)
			var ra := (float(wl.z1) - float(wl.z0)) * float(wl.s) * 0.5 + 0.08
			_fx.append({"kind": "ring", "p": _wl_at(wl, b, 0.0), "y": y, "t": _time, "life": 2.4,
				"r0": ra, "r1": ra + 0.7, "ax": b.way_dir(), "ratio": (float(wl.max) + 0.08) / maxf(ra, 0.01), "str": 0.5})


## The two lines of the V, and the churned water just behind the stern;
## `now`: this frame's (keeps the wake joined to the boat).
func _wake(trail: Array, now: Dictionary, life: float, l: float) -> void:
	var pts := trail.duplicate()
	if float(now.spd) > 0.05:
		pts.append(now)
	if pts.size() < 2:
		return
	for arm: float in [-1.0, 1.0]:
		var line := []
		for q: Dictionary in pts:
			var age := _time - float(q.t)
			var k := clampf(age / life, 0.0, 1.0)
			var spd := float(q.spd)
			var off := float(q.half) + age * SPREAD * spd * clampf(l / 9.0, 0.6, 1.3)
			var p: Vector2 = q.p + (q.side as Vector2) * off * arm
			var w := (0.14 + 0.22 * k) * clampf(l / 9.0, 0.7, 1.3)
			line.append([p, q.side, w, sqrt(spd) * pow(1.0 - k, 1.3) * 1.1, float(q.y), 0.0])
		_ribbon(line)
	# Churned water from the stern: short, narrowing, quick to settle.
	var wash := []
	for q: Dictionary in pts:
		var age := _time - float(q.t)
		var k := clampf(age / (life * 0.4), 0.0, 1.0)
		if k >= 1.0:
			continue
		wash.append([q.s, q.side, float(q.half) * (1.6 - 0.9 * k) + 0.1, sqrt(float(q.spd)) * (1.0 - k) * 0.7, float(q.y), 0.6])
	if wash.size() >= 2:
		_ribbon(wash)


## The bow wave, tight round the stem: an arch just ahead of it and two
## shoulders running out and aft from its ends (with the cut line: softer,
## as the cut is the bright part).
func _bow(wl: Dictionary, b: Boats.Boat, side: Vector2, y: float, l: float, beam: float, way: float) -> void:
	var bs := bow_size
	var sc := clampf(l / 9.0, 0.7, 1.3) * bs
	var dir := b.way_dir()
	var stem := _wl_at(wl, b, 1.0)
	var ahead := beam * (0.16 + 0.16 * way) * bs
	var half := _wl_hw(wl, 0.6) + beam * (0.12 + 0.1 * way) * bs
	var soft := (0.75 if cut else 1.0) * sqrt(bs)
	var arch := []
	for k in 9:
		var x := float(k) / 8.0 * 2.0 - 1.0
		var p := stem + dir * (ahead * (1.0 - x * x) - beam * 0.25 * x * x) + side * x * half
		arch.append([p, dir, (0.16 + 0.18 * way) * sc, way * (1.2 - 0.3 * absf(x)) * soft, y, 0.7])
	_ribbon(arch)
	var n := 7
	for s: float in [-1.0, 1.0]:
		var line := []
		for k in n + 1:
			var u := float(k) / n
			var t := lerpf(0.6, -0.05, u)
			var off := maxf(_wl_hw(wl, t) + 0.1, half + u * beam * (0.22 + 0.3 * way) * bs)
			var p := _wl_at(wl, b, t) - dir * beam * 0.25 * (1.0 - u) + side * s * off
			var w := (0.18 + 0.22 * way) * (1.0 - 0.4 * u) * sc
			line.append([p, side, w, way * (0.95 - 0.6 * u) * soft, y, 0.4])
		_ribbon(line)


## Where the hull cuts the water: a tight band of bright, boiling foam hugging
## the waterline from the stem back to about the middle, brightest at the stem.
func _cut(wl: Dictionary, b: Boats.Boat, side: Vector2, y: float, l: float, beam: float, way: float) -> void:
	var n := 12
	var sc := clampf(l / 9.0, 0.7, 1.3) * bow_size
	for s: float in [-1.0, 1.0]:
		var line := []
		for k in n + 1:
			var u := float(k) / n
			var t := lerpf(1.0, 0.0 - 0.15 * (bow_size - 1.0), u)
			var w := (0.1 + 0.1 * way) * sc * (1.0 - 0.4 * u)
			var p := _wl_at(wl, b, t) + side * s * (_wl_hw(wl, t) + w * 0.5)
			line.append([p, side, w, way * lerpf(1.45, 0.3, u) * sqrt(bow_size), y, 1.0])
		_ribbon(line)
	_disc(_wl_at(wl, b, 1.0), y, beam * 0.09 * sc, way * 1.4, 1.0)


## The hollow beside the hull behind the bow wave's shoulder (dark).
func _trough(wl: Dictionary, b: Boats.Boat, side: Vector2, y: float, beam: float, way: float) -> void:
	var n := 8
	for s: float in [-1.0, 1.0]:
		var line := []
		for k in n + 1:
			var u := float(k) / n
			var t := lerpf(0.45, -0.3, u)
			var p := _wl_at(wl, b, t) + side * s * (_wl_hw(wl, t) + beam * (0.16 + 0.14 * way) * bow_size)
			line.append([p, side, beam * 0.2 * bow_size, way * 0.75 * sin(PI * u), y - 0.01, 0.0, 1.0])
		_ribbon(line)


# ---------------------------------------------------------------------------
# The waterline: where each hull's mesh meets the water (model y = 0)
# ---------------------------------------------------------------------------

## Mesh -> {z0, z1 (model units, stern and stem of the waterline), hw
## (half widths, BINS along it)}: once per hull.
static var _profiles := {}
const BINS := 20


## The boat's waterline in world units now: the profile and its scale.
func _waterline(b: Boats.Boat) -> Dictionary:
	var prof := _profile(b.node.mesh)
	var sc := b.node.transform.basis.get_scale().x
	var mx := 0.0
	for h in (prof.hw as PackedFloat32Array):
		mx = maxf(mx, h)
	return {"z0": prof.z0, "z1": prof.z1, "hw": prof.hw, "s": sc, "max": mx * sc}


## On the keel line at t (-1: where the stern leaves the water .. 1: the stem).
func _wl_at(wl: Dictionary, b: Boats.Boat, t: float) -> Vector2:
	var z := lerpf(float(wl.z0), float(wl.z1), (t + 1.0) * 0.5) * float(wl.s)
	return b.pos + b.way_dir() * z


## The waterline's half width at t (world units).
func _wl_hw(wl: Dictionary, t: float) -> float:
	var hw: PackedFloat32Array = wl.hw
	var f := clampf((t + 1.0) * 0.5, 0.0, 1.0) * (hw.size() - 1)
	var i := mini(int(f), hw.size() - 2)
	return lerpf(hw[i], hw[i + 1], f - i) * float(wl.s)


## Where surface 0 (the hull's shell) crosses the water's plane: its ends
## along z and its half width in BINS along them. A mesh without any (a
## stand-in box) gets a rough one from its bounds.
static func _profile(m: Mesh) -> Dictionary:
	if _profiles.has(m):
		return _profiles[m]
	var H := 0.01
	var pts := PackedVector2Array()
	if m and m.get_surface_count() > 0:
		var arr := m.surface_get_arrays(0)
		var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
		var idx: PackedInt32Array = arr[Mesh.ARRAY_INDEX] if arr[Mesh.ARRAY_INDEX] != null else PackedInt32Array()
		var n := idx.size() if not idx.is_empty() else v.size()
		for i in range(0, n - 2, 3):
			var tri := [v[idx[i]], v[idx[i + 1]], v[idx[i + 2]]] if not idx.is_empty() else [v[i], v[i + 1], v[i + 2]]
			for j in 3:
				var a: Vector3 = tri[j]
				var c: Vector3 = tri[(j + 1) % 3]
				if (a.y - H) * (c.y - H) < 0.0:
					var k := (H - a.y) / (c.y - a.y)
					pts.append(Vector2(lerpf(a.x, c.x, k), lerpf(a.z, c.z, k)))
	var out := {}
	if pts.size() < 4:
		var box := m.get_aabb() if m else AABB(Vector3(-0.5, 0, -1), Vector3(1, 1, 2))
		var hw := PackedFloat32Array()
		for i in BINS:
			var t := float(i) / (BINS - 1) * 2.0 - 1.0
			hw.append(box.size.x * 0.5 * pow(maxf(1.0 - pow(absf(t), 2.4), 0.0), 0.6))
		out = {"z0": box.position.z * 0.8, "z1": box.end.z * 0.8, "hw": hw}
	else:
		var z0 := INF
		var z1 := -INF
		for p in pts:
			z0 = minf(z0, p.y)
			z1 = maxf(z1, p.y)
		var hw := PackedFloat32Array()
		hw.resize(BINS)
		hw.fill(0.0)
		for p in pts:
			var i := clampi(int(round((p.y - z0) / maxf(z1 - z0, 1e-4) * (BINS - 1))), 0, BINS - 1)
			hw[i] = maxf(hw[i], absf(p.x))
		# (A bin no crossing fell in: from its neighbours.)
		for i in range(1, BINS - 1):
			if hw[i] == 0.0:
				hw[i] = (hw[i - 1] + hw[i + 1]) * 0.5
		out = {"z0": z0, "z1": z1, "hw": hw}
	_profiles[m] = out
	return out


## Spray: droplets fly with the boat, fall back, and some leave a tiny ring.
## Each a pixel drop square to the camera and on its texel grid: a big one a
## plus of three texels (boat_foam.gdshader cuts it), a small one a texel.
func _draw_drops(delta: float) -> void:
	if _drops.is_empty():
		return
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return
	var cx := cam.global_transform
	var inv := cx.affine_inverse()
	var keep: Array[Dictionary] = []
	for d in _drops:
		d.v.y -= GRAVITY * delta
		d.p += d.v * delta
		if (d.p as Vector3).y < float(d.y):
			if _rng.randf() < 0.35:
				_fx.append({"kind": "ring", "p": Vector2(d.p.x, d.p.z), "y": d.y, "t": _time, "life": 0.45,
					"r0": 0.04, "r1": 0.2, "ax": Vector2.RIGHT, "ratio": 1.0, "str": 0.6})
			continue
		keep.append(d)
		# Falling, a big drop breaks to a small one.
		var big: bool = d.big and float(d.v.y) > -1.2
		var half := PX * (1.5 if big else 0.5)
		var lp: Vector3 = inv * (d.p as Vector3)
		lp.x = (floor(lp.x / PX) + 0.5) * PX
		lp.y = (floor(lp.y / PX) + 0.5) * PX
		var base := _v.size()
		var col := Color(0, 0, 1.0, 1.5)
		for q: Vector3 in [Vector3(-half, -half, 0), Vector3(half, -half, 0), Vector3(half, half, 0), Vector3(-half, half, 0)]:
			_v.append(cx * (lp + q))
			_c.append(col)
		if big:
			_uv.append_array([Vector2(0, 1), Vector2(1, 1), Vector2(1, 0), Vector2(0, 0)])
		else:
			_uv.append_array([Vector2(0.5, 0.5), Vector2(0.5, 0.5), Vector2(0.5, 0.5), Vector2(0.5, 0.5)])
		_i.append_array([base, base + 1, base + 2, base, base + 2, base + 3])
	_drops = keep


func _draw_fx() -> void:
	var keep: Array[Dictionary] = []
	for f in _fx:
		var k := (_time - float(f.t)) / float(f.life)
		if k >= 1.0 or k < 0.0:
			continue
		keep.append(f)
		var e := 1.0 - pow(1.0 - k, 2.0) # (fast out, then slow)
		var r := lerpf(float(f.r0), float(f.r1), e)
		if f.kind == "splash":
			_disc(f.p, float(f.y), r, float(f.str) * (1.0 - k), 1.0)
		else:
			# (An ellipse grows the same out on every side.)
			var rb := float(f.r0) * float(f.ratio) + (r - float(f.r0))
			_ring(f.p, float(f.y), r, rb, f.ax, float(f.str) * pow(1.0 - k, 1.2))
	_fx = keep


## A strip of foam through points [p (Vector2), across (Vector2), width,
## strength, y, churn].
func _ribbon(pts: Array) -> void:
	var base := _v.size()
	for j in pts.size():
		var q: Array = pts[j]
		var p: Vector2 = q[0]
		var across: Vector2 = q[1]
		# Across the strip's own run where it bends.
		if pts.size() > 1:
			var a: Vector2 = (pts[mini(j + 1, pts.size() - 1)][0] as Vector2) - (pts[maxi(j - 1, 0)][0] as Vector2)
			if a.length_squared() > 1e-6:
				across = Vector2(a.y, -a.x).normalized()
		var h := float(q[2]) * 0.5
		var col := Color(float(q[5]), float(q[6]) if q.size() > 6 else 0.0, 0.0, clampf(float(q[3]), 0.0, 1.5))
		_v.append(Vector3(p.x + across.x * h, float(q[4]), p.y + across.y * h))
		_v.append(Vector3(p.x - across.x * h, float(q[4]), p.y - across.y * h))
		_c.append(col)
		_c.append(col)
		_uv.append(Vector2(0, 0))
		_uv.append(Vector2(1, 0))
		if j > 0:
			var i := base + j * 2
			_i.append_array([i - 2, i - 1, i, i - 1, i + 1, i])


## A ring: an ellipse with half axes ra along `ax` and rb across it.
func _ring(c: Vector2, y: float, ra: float, rb: float, ax: Vector2, strength: float) -> void:
	var base := _v.size()
	var bx := Vector2(ax.y, -ax.x)
	var col := Color(0, 0, 0, strength)
	for j in RING_SEGS + 1:
		var a := TAU * j / RING_SEGS
		var o := c + ax * cos(a) * ra + bx * sin(a) * rb
		var nd := (ax * cos(a) / maxf(ra, 1e-3) + bx * sin(a) / maxf(rb, 1e-3)).normalized()
		_v.append(Vector3(o.x + nd.x * RING_W * 0.5, y, o.y + nd.y * RING_W * 0.5))
		_v.append(Vector3(o.x - nd.x * RING_W * 0.5, y, o.y - nd.y * RING_W * 0.5))
		_c.append(col)
		_c.append(col)
		_uv.append(Vector2(0, 0))
		_uv.append(Vector2(1, 0))
		if j > 0:
			var i := base + j * 2
			_i.append_array([i - 2, i - 1, i, i - 1, i + 1, i])


## A round patch of foam, strongest in the middle.
func _disc(c: Vector2, y: float, r: float, strength: float, churn: float) -> void:
	var base := _v.size()
	_v.append(Vector3(c.x, y, c.y))
	_c.append(Color(churn, 0, 0, strength))
	_uv.append(Vector2(0.5, 0))
	var n := 10
	for j in n:
		var a := TAU * j / n
		_v.append(Vector3(c.x + cos(a) * r, y, c.y + sin(a) * r))
		_c.append(Color(churn, 0, 0, strength))
		_uv.append(Vector2(0, 0))
		_i.append_array([base, base + 1 + j, base + 1 + (j + 1) % n])


## Where an oar's blade (or the pole's foot) is now (world).
static func _tip(o: MeshInstance3D) -> Vector3:
	var box := o.mesh.get_aabb() if o.mesh else AABB()
	return o.global_transform * Vector3(0, 0, box.position.z)
