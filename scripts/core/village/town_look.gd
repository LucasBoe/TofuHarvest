extends RefCounted
## The buildings' look, made for the lake town (Aremol) and since 2026-12-18
## on every map (BuildingGen.material): building.gdshader `town` - big shingle
## rows, thatch in rows, boards with gaps, more wrap light on shaded fronts.
## And what the lake town's water mirrors of it (dress_water).

const B := preload("res://scripts/core/village/building_gen.gd")
## World units per texel of the height map the water mirrors, its highest
## value (HEIGHT_MAX, world units over the water).
const MAP_STEP := 0.25
const HEIGHT_MAX := 8.0

## Look trials (2026-12-18), one letter a choice: the ones not picked go
## once the user has chosen. Dev: --townlook=decks:B,roofs:J overrides.
static var pick := {"frames": "B", "decks": "B", "roofs": "J", "planks": "F"}
## The roofs (chosen 2026-12-18: shaggy, at half its pattern's contrast on
## screen; the environment's contrast of 1.1 adds to the value here).
## Trials on it: what each changes of ROOF (below).
const ROOF := {"shingle": Vector2(0.45, 0.36), "thatch": Vector2(0.63, 0.27), # row height, width
	"shaggy": 0.6, "edge": 1.26, "wave": 0.0, "patch": 0.0, "slope": 0.0, "bands": 0.0,
	"reed": Color(0.635, 0.455, 0.29), "wood": Color(0.302, 0.228, 0.182)}
const ROOFS := {
	"A": {},
	"B": {"edge": 1.55, "reed": Color(0.7, 0.465, 0.23), "wood": Color(0.33, 0.225, 0.165)},
	"C": {"shingle": Vector2(0.81, 0.18), "thatch": Vector2(0.99, 0.18), "shaggy": 1.0},
	"D": {"wave": 1.0},
	"E": {"patch": 1.0},
	"F": {"bands": 1.0, "shaggy": 1.0, "thatch": Vector2(0.9, 0.18)},
	"G": {"slope": 1.0},
	"I": {"wave": 1.0, "patch": 1.0, "bands": 1.0, "slope": 1.0, "shaggy": 1.0, "thatch": Vector2(0.9, 0.18)}, # D to G
	"J": {"wave": 0.7, "patch": 0.5, "bands": 0.5, "slope": 0.5, "shaggy": 1.0, "thatch": Vector2(0.9, 0.18)}, # calmer
	"H": {"edge": 1.5, "wave": 0.5, "patch": 0.5, "slope": 0.7, "reed": Color(0.7, 0.465, 0.23),
		"wood": Color(0.33, 0.225, 0.165)},
}
const ROOF_CONTRAST := 0.46
## How much of their saturation the browns keep.
const BROWN := 0.7
## The platforms' boards (TownDecks): width, a walk of boards laid across
## round the rim (its width, 0 none), a pale board along the edge, posts'
## spacing and thickness, how bright the boards are next to that edge and how
## uneven, the gaps (width, brightness), the railing (TownHouses._rail:
## "bars" two, "bar" one, "posts" none between, "none"), their colour.
const PLANKS := {
	"A": {"w": 0.62, "ring": 0.0, "kerb": false, "step": 1.5, "post": 1.0, "level": 1.0, "vary": 0.2,
		"gap": Vector2(0.06, 0.55), "rail": "bars", "col": Color(0.325, 0.293, 0.26)},
	"B": {"w": 0.62, "ring": 0.0, "kerb": false, "step": 1.5, "post": 1.0, "level": 1.0, "vary": 0.14,
		"gap": Vector2(0.1, 0.72), "rail": "posts", "col": Color(0.42, 0.33, 0.25)},
	"C": {"w": 0.45, "ring": 1.4, "kerb": false, "step": 1.5, "post": 1.0, "level": 1.0, "vary": 0.18,
		"gap": Vector2(0.1, 0.66), "rail": "bar", "col": Color(0.42, 0.33, 0.25)},
	"D": {"w": 0.62, "ring": 0.0, "kerb": true, "step": 1.0, "post": 1.4, "level": 0.62, "vary": 0.14,
		"gap": Vector2(0.1, 0.72), "rail": "none", "col": Color(0.6, 0.47, 0.35)},
	"E": {"w": 0.45, "ring": 1.4, "kerb": false, "step": 1.0, "post": 1.4, "level": 1.0, "vary": 0.2,
		"gap": Vector2(0.1, 0.66), "rail": "posts", "col": Color(0.6, 0.48, 0.365)},
	"F": {"w": 0.45, "ring": 1.4, "kerb": true, "step": 1.0, "post": 1.4, "level": 0.66, "vary": 0.18,
		"gap": Vector2(0.1, 0.66), "rail": "posts", "col": Color(0.432, 0.338, 0.252)},
}
## Wrap light: how bright walls turned from the sun stay.
const WRAP := 0.95
const BOARD := {"A": Color(0.58, 0.435, 0.32), "B": Color(0.325, 0.293, 0.26), "C": Color(0.6, 0.4, 0.23)}
## How strongly the lake mirrors the houses.
const MIRROR := 0.3
## The water under the open sun: that light is warmer and half again as strong
## as the Bog's overcast, and washed the dark peat out to a pale brown. Less
## sheen and a cooler paint bring it back to the Bog's slate.
const SUNNY_TINT := Vector3(1.0, 1.2, 1.4)
const SUNNY_SHEEN := 0.17

static var _material: ShaderMaterial
static var _read := false


## The variant in use of one choice.
static func choice(what: String) -> String:
	if not _read:
		_read = true
		for part in String(Level.user_args().get("townlook", "")).split(",", false):
			var kv := part.split(":")
			if kv.size() == 2 and pick.has(kv[0]):
				pick[kv[0]] = kv[1]
	return pick[what]


## The roofs' brown line darkens with the day (0 night .. 1): it is unshaded.
static func daylight(amount: float) -> void:
	for m: ShaderMaterial in [material(), B._site_material]:
		if m and m.next_pass:
			(m.next_pass as ShaderMaterial).set_shader_parameter("daylight", amount)


static func apply() -> void:
	var m := material()
	var r := ROOF.merged(ROOFS[choice("roofs")], true)
	for k: String in ["shingle", "thatch", "shaggy", "edge", "wave", "patch", "slope", "bands"]:
		m.set_shader_parameter("town_" + k, r[k])
	m.set_shader_parameter("thatch", r.reed)
	m.set_shader_parameter("shingles", r.wood)
	m.set_shader_parameter("town_moss", 0.7)
	m.set_shader_parameter("town_thatch_mean", 0.78)
	m.set_shader_parameter("daub", Color(0.415, 0.351, 0.282))
	m.set_shader_parameter("town_contrast", ROOF_CONTRAST)
	m.set_shader_parameter("town_brown", BROWN)
	if m.next_pass:
		(m.next_pass as ShaderMaterial).set_shader_parameter("brown_line", Vector3(0.33, 0.213, 0.135))
		(m.next_pass as ShaderMaterial).set_shader_parameter("bare_ends", true)
	m.set_shader_parameter("wrap", WRAP)
	m.set_shader_parameter("town_board", PLANKS[choice("planks")].col)
	m.set_shader_parameter("town_gap", PLANKS[choice("planks")].gap)


static func material() -> ShaderMaterial:
	if _material == null:
		_material = B.plain_material().duplicate() as ShaderMaterial
		_material.set_shader_parameter("town", true)
		_material.set_shader_parameter("shingles", Color(0.302, 0.228, 0.182))
		_material.set_shader_parameter("stone", Color(0.416, 0.408, 0.376))
		_material.set_shader_parameter("town_slate", Vector3(1.3, 1.54, 1.515))
		_material.set_shader_parameter("thatch", Color(0.635, 0.455, 0.29))
		_material.set_shader_parameter("timber", Color(0.35, 0.26, 0.195))
		# Rich red-brown boards and logs (the user's pick, 2026-12-31; a fifth darker was "too dark").
		_material.set_shader_parameter("planks", Color(0.508, 0.258, 0.166))
		_material.set_shader_parameter("logs", Color(0.479, 0.233, 0.14))
		if _material.next_pass:
			var line := _material.next_pass.duplicate() as ShaderMaterial
			line.set_shader_parameter("thickness", 0.75)
			line.set_shader_parameter("bare_boards", true)
			_material.next_pass = line
		apply()
	return _material


## Sets the water for a map's sky. Round the lake town it also gets what stands
## on it, seen from above (R height over the water / HEIGHT_MAX, G how warm:
## deck, shingles, thatch), to mirror it; on the other maps it mirrors nothing.
static func dress_water(mat: ShaderMaterial, gen: LandGenerator, houses: Array[Dictionary]) -> void:
	var overcast := gen.settings.map_type == LandSettings.MapType.ROCKY_HIGHLANDS # (DayNightCycle)
	mat.set_shader_parameter("tint", Vector3.ONE if overcast else SUNNY_TINT)
	mat.set_shader_parameter("sheen", 0.25 if overcast else SUNNY_SHEEN)
	if gen.decks.is_empty():
		mat.set_shader_parameter("town_map", null)
		mat.set_shader_parameter("town_mirror", 0.0)
		return
	mat.set_shader_parameter("town_mirror", MIRROR)
	var wl := gen.settings.water_level
	var shapes: Array = [] # [poly, height, warm]
	for d in gen.decks:
		shapes.append([d.poly, float(d.y) - wl, 0.25])
	for h in houses:
		if h.has("poly"):
			shapes.append([h.poly, float(h.y) - wl + int(h.storeys) * TownHouses.STOREY + 0.7, 1.0 if h.thatch else 0.65])
	var lo := Vector2.INF
	var hi := -Vector2.INF
	for s: Array in shapes:
		for q: Vector2 in s[0]:
			lo = lo.min(q)
			hi = hi.max(q)
	lo -= Vector2.ONE
	hi += Vector2.ONE
	var w := ceili((hi.x - lo.x) / MAP_STEP)
	var t := ceili((hi.y - lo.y) / MAP_STEP)
	var img := Image.create(w, t, false, Image.FORMAT_RG8)
	for s: Array in shapes:
		var a := Vector2.INF
		var e := -Vector2.INF
		for q: Vector2 in s[0]:
			a = a.min(q)
			e = e.max(q)
		var c := Color(clampf(float(s[1]) / HEIGHT_MAX, 0.0, 1.0), s[2], 0)
		for y in range(int((a.y - lo.y) / MAP_STEP), mini(t, ceili((e.y - lo.y) / MAP_STEP))):
			for x in range(int((a.x - lo.x) / MAP_STEP), mini(w, ceili((e.x - lo.x) / MAP_STEP))):
				if Geometry2D.is_point_in_polygon(lo + Vector2(x + 0.5, y + 0.5) * MAP_STEP, s[0]):
					img.set_pixel(x, y, c)
	mat.set_shader_parameter("town_map", ImageTexture.create_from_image(img))
	mat.set_shader_parameter("town_origin", lo)
	mat.set_shader_parameter("town_size", Vector2(w, t) * MAP_STEP)
