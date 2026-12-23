extends Node3D
## Aremol's life over the day (HamletFolk adds it to a town of townhouses):
## smoke out of a good share of its roofs - thin, drifting, more of it in
## the morning and the evening, a little all night; and from dusk its
## lights: lanterns on posts by the gangways, the piers, the hall's square
## and along the rims, the windows lit warm - some stay dark, more go out as
## the night goes on, a few burn till morning - with halos, warm pools on the
## decks, and on the lake their broken reflections and a soft spill
## (water.gdshader's lamp_map). No real lights: one mesh of quads
## (town_lights.gdshader), the water painted.
##
## Looks to choose from (LIGHTS, SMOKE_OPACITY, HamletFolk.TOWN_FOLK):
## --townlife=light:B,smoke:B,folk:B overrides.

const B := preload("res://scripts/core/village/building_gen.gd")
const LOOK := preload("res://scripts/core/village/town_look.gd")
const SHADER := preload("res://shaders/town_lights.gdshader")

## How bright: the panes, the halos, the pools on the decks, the light on
## the water. B is the one in use (the recommendation, 2026-12-23).
const LIGHTS := {
	"A": {"pane": 1.4, "halo": 0.35, "pool": 0.25, "water": 0.6},
	"B": {"pane": 2.2, "halo": 0.6, "pool": 0.45, "water": 1.0},
	"C": {"pane": 3.2, "halo": 0.95, "pool": 0.7, "water": 1.5},
}
static var pick := {"light": "B", "smoke": "B", "folk": "B"}
static var _read := false

## The light's colours: a window's, a lantern's flame.
const WINDOW_WARM := Color(1.0, 0.62, 0.27)
const LANTERN_WARM := Color(1.0, 0.7, 0.34)
## Lanterns at least this far apart (m); along the rims one in every RIM_EVERY
## railings.
const LANTERN_GAP := 3.0
const RIM_EVERY := 4
const RIM_IN := 0.6
## A lantern: its post's height, the halo's radius, its pool on the deck.
const POST_H := 1.5
const LANTERN_HALO := 1.15
const LANTERN_POOL := 2.4
## A window's halo (seen over the eaves where its wall faces the camera),
## the pool before a window low on its wall, before a door.
const WINDOW_HALO := 0.42
const WINDOW_POOL := 1.1
const DOOR_POOL := 1.4
## Windows always dark (share), and the most that go out late at night.
const DARK_SHARE := 0.2
const LATE_SHARE := 0.6
## Of the houses (main ones, the smaller ones) this share has a fire lit.
const SMOKE_MAIN := 0.55
const SMOKE_OTHER := 0.2
## How thick a chimney's haze (the campfire's is 0.16: lost over thatch).
const SMOKE_OPACITY := {"A": 0.32, "B": 0.45, "C": 0.6}
## Its puffs (m) and how long one lasts (s): big and long enough to read at
## the normal zoom by day (2026-12-23: at 0.5 m they were lost at noon).
const SMOKE_SIZE := Vector2(0.75, 0.95)
const SMOKE_LIFE := 5.5
## The water's lamp map: metres per texel; a lantern's and a window's
## spill on the water (m), the point the reflection is cast from.
const LAMP_STEP := 0.25
const LANTERN_SPILL := 5.0
const WINDOW_SPILL := 3.0
const POINT := 0.3

var _map: Land
var _lights: MeshInstance3D
var _mat: ShaderMaterial
var _over_mat: ShaderMaterial
var _water: ShaderMaterial
var _smokes: Array[CPUParticles3D] = []
var _smoke_at: PackedFloat32Array = [] # each chimney's threshold (0..1)
var _tick := 0.0


static func choice(what: String) -> String:
	if not _read:
		_read = true
		for part in String(Level.user_args().get("townlife", "")).split(",", false):
			var kv := part.split(":")
			if kv.size() == 2 and pick.has(kv[0]):
				pick[kv[0]] = kv[1]
	return pick[what]


func setup(map: Land, water: ShaderMaterial) -> void:
	_map = map
	_water = water
	var vl := map.village()
	var gen := map.generator
	var rng := RandomNumberGenerator.new()
	rng.seed = map.settings.world_seed + 9191
	var houses_mi := vl.get_node_or_null("TownHouses") as MeshInstance3D
	var windows: Array = houses_mi.mesh.get_meta("windows", []) if houses_mi and houses_mi.mesh else []
	var lanterns := _lantern_spots(vl, gen)
	set_meta("spots", lanterns)
	# Their arms out over the deck, toward the town's middle (not the water).
	var arms: Array[Vector3] = []
	for p in lanterns:
		var to := (vl.hamlet_center - p).normalized().rotated(rng.randf_range(-0.6, 0.6)) * 0.3
		arms.append(Vector3(to.x, 0, to.y))
	_build_lanterns(lanterns, arms, gen)
	_build_lights(lanterns, arms, windows, gen, rng)
	_paint_water(lanterns, windows, gen)
	_build_smoke(vl, gen, rng)
	_apply(true)


# ---------------------------------------------------------------------------
# Where the lanterns stand
# ---------------------------------------------------------------------------

## By each gangway's ends, at each pier, round the hall's square, along the
## rims now and then: on the deck, clear of houses, LANTERN_GAP apart.
func _lantern_spots(vl: Village, gen: LandGenerator) -> PackedVector2Array:
	var want := PackedVector2Array()
	for w in gen.deck_ways:
		var a: Vector2 = w.a
		var e: Vector2 = w.b
		if a.distance_to(e) < 0.1:
			continue
		var side := (e - a).normalized().orthogonal() * (float(w.half) + 0.22)
		var along := (e - a).normalized()
		want.append(a - along * 0.3 + side)
		want.append(e + along * 0.3 - side)
	for pier in vl.town_piers:
		var o: Vector2 = pier.spot.out
		want.append((pier.spot.at as Vector2) - o * 0.7 + o.orthogonal() * 0.9)
	for k in 6:
		want.append(vl.hamlet_center + Vector2.from_angle(TAU * k / 6.0 + 0.4) * 4.2)
	# (Along the rims set in, clear of boats coming alongside.)
	var rails := vl.town_parts.filter(func(h: Dictionary) -> bool: return h.kind == "rail")
	for i in range(0, rails.size(), RIM_EVERY):
		var a: Vector2 = rails[i].a
		var inward: Vector2 = ((rails[i].b as Vector2) - a).normalized().orthogonal()
		if not gen.on_deck(a + inward * 0.6):
			inward = -inward
		want.append(a + inward * RIM_IN)
	var out := PackedVector2Array()
	var blocked: Array = []
	for hb in vl.hamlet_buildings:
		blocked.append(hb.footprint)
	for p in want:
		var q := p
		var ok := false
		for k in 6:
			if gen.on_deck(q) and gen.on_deck(q + Vector2(0.25, 0)) and gen.on_deck(q - Vector2(0.25, 0)) \
					and not TownHouses.under(vl.town_houses, q) and not blocked.any(func(fp: PackedVector2Array) -> bool:
						return Geometry2D.is_point_in_polygon(q, fp)):
				ok = true
				break
			q = p.lerp(vl.hamlet_center, 0.06 * (k + 1))
		if ok and Array(out).all(func(o: Vector2) -> bool: return o.distance_to(q) >= LANTERN_GAP):
			out.append(q)
	return out


## A post at each, an arm out to the lantern: a little roofed box.
func _build_lanterns(spots: PackedVector2Array, arms: Array[Vector3], gen: LandGenerator) -> void:
	if spots.is_empty():
		return
	var b := B._B.new()
	b.rng.seed = 5
	for i in spots.size():
		var p := spots[i]
		var foot := Vector3(p.x, gen.walk_at(p), p.y)
		var arm := arms[i]
		b.tint = Color(0.9, 0.86, 0.8)
		b.beam(foot, foot + Vector3(0, POST_H + 0.1, 0), 0.05, 4, B.Mat.TIMBER)
		b.beam(foot + Vector3(0, POST_H, 0), foot + Vector3(0, POST_H, 0) + arm, 0.03, 4, B.Mat.TIMBER)
		var at := _lantern_at(foot, arm)
		b.box(at + Vector3(0, 0.1, 0), Vector3(0.17, 0.04, 0.17), B.Mat.TIMBER)
		for c: Vector3 in [Vector3(1, 0, 1), Vector3(-1, 0, 1), Vector3(1, 0, -1), Vector3(-1, 0, -1)]:
			b.beam(at + c * 0.06 - Vector3(0, 0.1, 0), at + c * 0.06 + Vector3(0, 0.1, 0), 0.012, 3, B.Mat.TIMBER)
	b.tint = Color.WHITE
	var mi := MeshInstance3D.new()
	mi.name = "Lanterns"
	mi.mesh = b.commit(LOOK.material())
	add_child(mi)


static func _lantern_at(foot: Vector3, arm: Vector3) -> Vector3:
	return foot + Vector3(0, POST_H - 0.16, 0) + arm


# ---------------------------------------------------------------------------
# The lights
# ---------------------------------------------------------------------------

func _build_lights(lanterns: PackedVector2Array, arms: Array[Vector3], windows: Array, gen: LandGenerator,
		rng: RandomNumberGenerator) -> void:
	var near := _Quads.new() # depth-tested: flames, halos, panes, pools
	var planks := func(q: Vector2) -> bool:
		for d in gen.decks:
			if Geometry2D.is_point_in_polygon(q, d.poly):
				return true
		return false
	var over := _Quads.new() # over everything: the windows' glow
	for i in lanterns.size():
		var p := lanterns[i]
		var y := gen.walk_at(p)
		var arm := arms[i]
		var at := _lantern_at(Vector3(p.x, y, p.y), arm)
		var c := Color(LANTERN_WARM, 1.0)
		near.halo(at, 0.11, Color(c.r * 2.5, c.g * 2.5, c.b * 2.5, 1.0)) # the flame
		near.halo(at, LANTERN_HALO, c)
		near.pool(Vector3(p.x + arm.x, y + 0.03, p.y + arm.z), LANTERN_POOL, c, planks)
	for w: Dictionary in windows:
		var bed := rng.randf()
		w["bed"] = bed
		var c := Color(WINDOW_WARM.r, WINDOW_WARM.g * rng.randf_range(0.92, 1.05), WINDOW_WARM.b, bed)
		var at: Vector3 = w.at
		var n: Vector3 = w.n
		var out := Vector2(n.x, n.z)
		var p := Vector2(at.x, at.z) + out * (0.9 if w.door else 0.8)
		if w.door:
			# A door: light out over the deck before it, as long as the house is up.
			if gen.on_deck(p):
				near.pool(Vector3(p.x, gen.walk_at(p) + 0.03, p.y), DOOR_POOL, Color(c.r * 0.7, c.g * 0.7, c.b * 0.7, bed), planks)
			continue
		near.pane(at, (w.al as Vector3) * float(w.w) * 0.5, Vector3(0, float(w.h) * 0.5, 0), n, c)
		over.halo(at + n * 0.05, WINDOW_HALO, Color(c.r * 0.55, c.g * 0.55, c.b * 0.55, bed), n)
		# Low on its wall: light on the deck before it.
		if at.y - gen.walk_at(p) < 1.0 and gen.on_deck(p):
			near.pool(Vector3(p.x, gen.walk_at(p) + 0.03, p.y), WINDOW_POOL, Color(c.r * 0.8, c.g * 0.8, c.b * 0.8, bed), planks)
	_mat = _light_mat(false)
	_over_mat = _light_mat(true)
	_lights = near.instance("Lights", _mat)
	if _lights:
		add_child(_lights)
	var o := over.instance("WindowGlow", _over_mat)
	if o:
		add_child(o)


func _light_mat(over_all: bool) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	if over_all:
		var sh := Shader.new()
		sh.code = SHADER.code.replace("fog_disabled;", "fog_disabled, depth_test_disabled;")
		m.shader = sh
		m.set_shader_parameter("facing", true)
	else:
		m.shader = SHADER
	var l: Dictionary = LIGHTS[choice("light")]
	for k: String in ["pane", "halo", "pool"]:
		m.set_shader_parameter(k, l[k])
	return m


## Quads for town_lights.gdshader.
class _Quads:
	const POOL_ROW := 0.15
	var v := PackedVector3Array()
	var nrm := PackedVector3Array()
	var uv := PackedVector2Array()
	var uv2 := PackedVector2Array()
	var col := PackedColorArray()
	var idx := PackedInt32Array()

	func quad(corners: Array, uvs: Array, kind: float, r: float, c: Color, n := Vector3.UP) -> void:
		var o := v.size()
		for i in 4:
			v.append(corners[i])
			nrm.append(n)
			uv.append(uvs[i])
			uv2.append(Vector2(kind, r))
			col.append(c)
		idx.append_array([o, o + 1, o + 2, o, o + 2, o + 3])

	func halo(at: Vector3, r: float, c: Color, n := Vector3.UP) -> void:
		quad([at, at, at, at], [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)], 1.0, r, c, n)

	## A pool of light on the ground round g, `r` across - only where
	## `on(p)` (the planks: not spilling flat over the water, where it read
	## as a sticker's rim, 2026-12-23): strips POOL_ROW deep along x.
	func pool(g: Vector3, r: float, c: Color, on := Callable()) -> void:
		if not on.is_valid():
			quad([g + Vector3(-r, 0, -r), g + Vector3(r, 0, -r), g + Vector3(r, 0, r), g + Vector3(-r, 0, r)],
				[Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)], 2.0, 0.0, c)
			return
		var n := int(ceil(2.0 * r / POOL_ROW))
		for j in n:
			var z0 := -r + j * POOL_ROW
			var z1 := minf(z0 + POOL_ROW, r)
			var zm := (z0 + z1) * 0.5
			var x0 := INF
			for i in n + 1:
				var x := -r + i * POOL_ROW
				var ok: bool = i < n and Vector2(x + POOL_ROW * 0.5, zm).length() < r and on.call(Vector2(g.x + x + POOL_ROW * 0.5, g.z + zm))
				if ok and x0 == INF:
					x0 = x
				elif not ok and x0 != INF:
					quad([g + Vector3(x0, 0, z0), g + Vector3(x, 0, z0), g + Vector3(x, 0, z1), g + Vector3(x0, 0, z1)],
						[Vector2(x0, z0) / r, Vector2(x, z0) / r, Vector2(x, z1) / r, Vector2(x0, z1) / r], 2.0, 0.0, c)
					x0 = INF

	func pane(at: Vector3, al: Vector3, up: Vector3, n: Vector3, c: Color) -> void:
		var f := n * 0.01
		quad([at - al - up + f, at + al - up + f, at + al + up + f, at - al + up + f],
			[Vector2(0, 1), Vector2(1, 1), Vector2(1, 0), Vector2(0, 0)], 0.0, 0.0, c, n)

	func instance(name: String, m: Material) -> MeshInstance3D:
		if v.is_empty():
			return null
		var arr := []
		arr.resize(Mesh.ARRAY_MAX)
		arr[Mesh.ARRAY_VERTEX] = v
		arr[Mesh.ARRAY_NORMAL] = nrm
		arr[Mesh.ARRAY_TEX_UV] = uv
		arr[Mesh.ARRAY_TEX_UV2] = uv2
		arr[Mesh.ARRAY_COLOR] = col
		arr[Mesh.ARRAY_INDEX] = idx
		var mesh := ArrayMesh.new()
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
		# (Halos reach out from their corners: no culling by the bare points.)
		mesh.custom_aabb = AABB(Vector3(-200, -20, -200), Vector3(400, 60, 400))
		var mi := MeshInstance3D.new()
		mi.name = name
		mi.mesh = mesh
		mi.material_override = m
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		return mi


## The lake's lamp map (water.gdshader): R the lanterns' points, G the
## windows', B the lanterns' spill, A the windows'.
func _paint_water(lanterns: PackedVector2Array, windows: Array, gen: LandGenerator) -> void:
	if _water == null or (lanterns.is_empty() and windows.is_empty()):
		return
	var pts: Array = [] # [p, point channel, spill channel, spill radius, strength]
	for p in lanterns:
		pts.append([p, 0, 2, LANTERN_SPILL, 1.0])
	for w: Dictionary in windows:
		var at: Vector3 = w.at
		if w.door:
			continue
		pts.append([Vector2(at.x, at.z) + Vector2(w.n.x, w.n.z) * 0.6, 1, 3, WINDOW_SPILL, 0.8])
	var lo := Vector2.INF
	var hi := -Vector2.INF
	for e: Array in pts:
		lo = lo.min(e[0])
		hi = hi.max(e[0])
	lo -= Vector2.ONE * (LANTERN_SPILL + 1.0)
	hi += Vector2.ONE * (LANTERN_SPILL + 1.0)
	var w := ceili((hi.x - lo.x) / LAMP_STEP)
	var t := ceili((hi.y - lo.y) / LAMP_STEP)
	var data := PackedFloat32Array()
	data.resize(w * t * 4)
	for e: Array in pts:
		var c: Vector2 = e[0]
		var r: float = e[3]
		var x0 := maxi(0, int((c.x - r - lo.x) / LAMP_STEP))
		var x1 := mini(w - 1, int((c.x + r - lo.x) / LAMP_STEP))
		var y0 := maxi(0, int((c.y - r - lo.y) / LAMP_STEP))
		var y1 := mini(t - 1, int((c.y + r - lo.y) / LAMP_STEP))
		for y in range(y0, y1 + 1):
			for x in range(x0, x1 + 1):
				var d := (lo + Vector2(x + 0.5, y + 0.5) * LAMP_STEP).distance_to(c)
				var i := (y * w + x) * 4
				if d < POINT:
					data[i + int(e[1])] = minf(1.0, data[i + int(e[1])] + float(e[4]))
				if d < r:
					var k := 1.0 - d / r
					data[i + int(e[2])] = minf(1.0, data[i + int(e[2])] + k * float(e[4]) * 0.5)
	var img := Image.create_empty(w, t, false, Image.FORMAT_RGBA8)
	for y in t:
		for x in w:
			var i := (y * w + x) * 4
			img.set_pixel(x, y, Color(data[i], data[i + 1], data[i + 2], data[i + 3]))
	_water.set_shader_parameter("lamp_map", ImageTexture.create_from_image(img))
	_water.set_shader_parameter("lamp_origin", lo)
	_water.set_shader_parameter("lamp_size", Vector2(w, t) * LAMP_STEP)
	_water.set_shader_parameter("lamp_strength", float(LIGHTS[choice("light")].water))


# ---------------------------------------------------------------------------
# Smoke
# ---------------------------------------------------------------------------

## Out of the ridge, near one end, of a share of the houses.
func _build_smoke(vl: Village, gen: LandGenerator, rng: RandomNumberGenerator) -> void:
	for h in vl.town_houses:
		if not h.has("poly"):
			continue
		if rng.randf() > (SMOKE_MAIN if h.kind == "main" else SMOKE_OTHER):
			continue
		var poly: PackedVector2Array = h.poly
		var mid := LandGenerator.polygon_centroid(poly)
		var ridge: Vector2 = h.ridge
		var nrm := ridge.orthogonal()
		var hw := 0.0
		var hl := 0.0
		for q in poly:
			hw = maxf(hw, absf((q - mid).dot(nrm)))
			hl = maxf(hl, absf((q - mid).dot(ridge)))
		var p := mid + ridge * hl * rng.randf_range(-0.45, 0.45)
		var top := float(h.y) + int(h.storeys) * TownHouses.STOREY + TownHouses.PITCH * hw + 0.05
		var s := FireLook.chimney_smoke(rng.randf_range(SMOKE_SIZE.x, SMOKE_SIZE.y), 9)
		s.lifetime = SMOKE_LIFE
		((s.mesh as QuadMesh).material as ShaderMaterial).set_shader_parameter("opacity", float(SMOKE_OPACITY[choice("smoke")]))
		s.position = Vector3(p.x, top, p.y)
		s.preprocess = 4.0
		s.speed_scale = rng.randf_range(0.85, 1.1)
		s.emitting = false
		add_child(s)
		_smokes.append(s)
		_smoke_at.append(rng.randf())


# ---------------------------------------------------------------------------
# Over the day
# ---------------------------------------------------------------------------

func _process(delta: float) -> void:
	_tick -= delta
	if _tick <= 0.0:
		_tick = 0.5
		_apply(false)


func _clock() -> float:
	var vg := _map.villagers() if _map else null
	return vg.time_of_day if vg else 0.4


## How lit (0 by day .. 1), as the buildings' fire glow (DayNightCycle).
static func lit_at(t: float) -> float:
	var h := -cos(t * TAU)
	return 1.0 - smoothstep(-0.05, 0.4, h)


## The share of the windows that have gone out by now (late in the night
## LATE_SHARE; some lit again before dawn), on top of DARK_SHARE.
static func out_at(t: float) -> float:
	var s := fposmod(t * 24.0 - 21.0, 24.0) # hours since nine at night
	var late := 0.0
	if s < 5.0:
		late = s / 5.0 * LATE_SHARE
	elif s < 8.0:
		late = LATE_SHARE
	elif s < 9.5:
		late = lerpf(LATE_SHARE, 0.1, (s - 8.0) / 1.5)
	return DARK_SHARE + late


## How many fires are lit (0..1): most in the morning and evening.
static func fires_at(t: float) -> float:
	var hr := t * 24.0
	if hr >= 5.0 and hr < 10.0 or hr >= 16.5 and hr < 22.0:
		return 1.0
	if hr >= 10.0 and hr < 16.5:
		return 0.55
	return 0.3


func _apply(now: bool) -> void:
	var t := _clock()
	var lit := lit_at(t)
	var out := out_at(t)
	for m: ShaderMaterial in [_mat, _over_mat]:
		if m:
			m.set_shader_parameter("night", lit)
			m.set_shader_parameter("late", out)
	if _water:
		_water.set_shader_parameter("lamp_night", lit)
		_water.set_shader_parameter("lamp_windows", 1.0 - out)
	var fires := fires_at(t)
	var tint := ForgeFire.smoke_tint(lit)
	for i in _smokes.size():
		var s := _smokes[i]
		var on := _smoke_at[i] < fires
		if s.emitting != on:
			s.emitting = on
		s.color = tint
		if now and on:
			s.restart()


## Day again or another map: the water's lamps off.
func _exit_tree() -> void:
	if _water:
		_water.set_shader_parameter("lamp_night", 0.0)
		_water.set_shader_parameter("lamp_map", null)
