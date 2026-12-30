@tool
class_name BuildingGen
extends RefCounted
## Procedural clan buildings. Each type differs in roof shape, footprint, wall
## treatment, outside clutter, silhouette and material quality, in a rough,
## hand-built material language: round logs, reed thatch, wattle weave, daub,
## turf, split shingles, hide.
##
## Meshes are built from flat surfaces. Each vertex carries:
##   COLOR.a  material id ((Mat + 0.5) / MAT_SLOTS), COLOR.rgb a tint,
##   UV       position on its surface in model units (y = 0 at a roof's eave),
##   UV2      the surface size - building.gdshader lays out logs, courses,
##            weave and ragged thatch edges from these, at world texel size.
## Keys: "kind/variant", e.g. "hut/2" (Vegetation.model_mesh "gen://...").
## Models face +Z (entrance side), base at y = 0, centered on their core.
## Each mesh has meta "footprint" (Vector2, the core without clutter) for
## placement collision.
##
## Construction (Construction): every primitive call (a post, a box, a
## wall face; or a group a helper wraps in begin_piece / end_piece, like a
## whole roof) is one *piece*. commit() orders the pieces by build stage
## (STAGE_OF_MAT: ground, frame, walls, roof, details, or `b.stage` while a
## recipe sets one; a piece takes its latest part's), then bottom-up by
## height layer, then sweeping around the building - and gives each a slot
## on a 0..1 build timeline, overlapping
## its neighbors, longer for bigger pieces. Each piece builds along an axis:
## up (y) if it is tall, else along its longer side (x or z: decks, floors,
## platforms laid plank by plank). CUSTOM0 = (slot start, slot end, piece
## min, piece max along that axis), CUSTOM1.x = the axis (0 y, 1 x, 2 z).
## build_progress.gdshaderinc reveals them course by course; pieces too
## small for that drop in. Meta "build_pieces" = the piece count.

enum Mat { DAUB, PLANKS, LOGS_V, THATCH, SHINGLES, TURF, STONE, TIMBER, DARK, WINDOW, DOOR,
	WATTLE, HIDE, LOGS_H, LOG_END, FLAME, CLOTH, SOIL, WATER, NET, METAL, BOARD, ASHLAR,
	ROCK, DUST, SAWN }
## Material id in COLOR.a as (id + 0.5) / MAT_SLOTS (keep equal in the shaders).
const MAT_SLOTS := 32.0
## Default build stage per material (see the header).
const STAGE_OF_MAT := {
	Mat.STONE: 0, Mat.SOIL: 0, Mat.WATER: 0, Mat.ASHLAR: 0, Mat.ROCK: 0, Mat.DUST: 0,
	Mat.PLANKS: 1, Mat.TIMBER: 1, Mat.LOGS_V: 1, Mat.BOARD: 1,
	Mat.DAUB: 2, Mat.WATTLE: 2, Mat.LOGS_H: 2, Mat.LOG_END: 2,
	Mat.THATCH: 3, Mat.SHINGLES: 3, Mat.TURF: 3, Mat.HIDE: 3, Mat.CLOTH: 3,
	Mat.DOOR: 4, Mat.WINDOW: 4, Mat.METAL: 4, Mat.NET: 4, Mat.FLAME: 4, Mat.DARK: 4, Mat.SAWN: 4,
}
const STAGE_DETAILS := 4
## Build order (commit): height layers (model units) pieces are grouped in,
## how far past its share each piece's slot runs (in weight units, so pieces
## overlap; added, not scaled, so a big roof does not drag on alone at the
## end), and a base weight so tiny pieces still get a visible slot.
const BUILD_LAYER := 0.06
## Model units: a piece at least this tall goes up; flatter ones are laid
## along their longer side.
const BUILD_TALL := 0.12
const BUILD_OVERLAP := 1.2
const BUILD_MIN_WEIGHT := 0.25

const SHADER := preload("res://shaders/building.gdshader")

static var _cache: Dictionary = {}
static var _material: ShaderMaterial
static var _styles: Dictionary = {}
## Tweakable styles, one per building type (scripts/core/village/styles/).
const STYLE_DIR := "res://buildings/"
## The building material (colors of every material, glow, wrap light) -
## edit it in the inspector.
const MATERIAL := "res://materials/building_material.tres"


## Every building's material, in the look chosen for the lake town (TownLook;
## the user, 2026-12-18: "apply it to all"). In the editor the plain one.
static func material() -> ShaderMaterial:
	if Engine.is_editor_hint():
		return plain_material()
	if _look == null:
		_look = load("res://scripts/core/village/town_look.gd")
	return _look.call("material")


static var _look: GDScript


## The material as its file has it, without that look: boats, road boards and
## ruins recolour their own copies of it.
static func plain_material() -> ShaderMaterial:
	if _material == null:
		if ResourceLoader.exists(MATERIAL):
			_material = load(MATERIAL)
		else:
			_material = ShaderMaterial.new()
			_material.shader = SHADER
			# Dark pixel outline (inverted hull, depth-tested).
			var outline := ShaderMaterial.new()
			outline.shader = preload("res://shaders/building_outline.gdshader")
			_material.next_pass = outline
	return _material


static var _site_material: ShaderMaterial
## Each shader's variant for buildings going up (Shader -> Shader).
static var _site_shaders: Dictionary = {}


## The material of a building going up (Construction puts it over the model's
## own until it stands): material() with the `build_progress` instance
## parameter. Finished buildings and props do without it, as only 256 objects
## on a map can have one (build_progress.gdshaderinc). Takes on material()'s
## colours as they are now; what changes over the day: set_glow,
## TownLook.daylight.
static func site_material() -> ShaderMaterial:
	_site_material = _as_site(material(), _site_material)
	return _site_material


## `of` and its next passes with the sites' shaders, written into `into`.
## (Not a duplicate(): that keeps the old shader's list of parameters.)
static func _as_site(of: ShaderMaterial, into: ShaderMaterial) -> ShaderMaterial:
	if into == null:
		into = ShaderMaterial.new()
	if not _site_shaders.has(of.shader):
		var s := Shader.new()
		s.code = "#define BUILDING_SITE\n" + of.shader.code
		_site_shaders[of.shader] = s
	into.shader = _site_shaders[of.shader]
	into.render_priority = of.render_priority
	for u: Dictionary in of.shader.get_shader_uniform_list():
		into.set_shader_parameter(u.name, of.get_shader_parameter(u.name))
	var next := of.next_pass as ShaderMaterial
	into.next_pass = _as_site(next, into.next_pass as ShaderMaterial) if next else null
	return into


## The windows' glow (0..1, with the firelight), sites' too.
static func set_glow(amount: float) -> void:
	material().set_shader_parameter("glow", amount)
	if _site_material:
		_site_material.set_shader_parameter("glow", amount)


## The tweakable style of a building type (res://buildings/<kind>.tres; the
## class's defaults if there is no file yet). Shared with the editor, so its
## inspector edits show up live.
static func style(kind: String) -> Resource:
	var k := kind.split("/")[0]
	if _styles.has(k):
		return _styles[k]
	var st: Resource = null
	var path := STYLE_DIR + k + ".tres"
	if ResourceLoader.exists(path):
		st = load(path)
	else:
		var script_path := "res://scripts/core/village/styles/%s_style.gd" % k
		if ResourceLoader.exists(script_path):
			st = (load(script_path) as GDScript).new()
	_styles[k] = st
	return st


## Forget built models (after editing the recipes; BuildingModel's Rebuild).
static func clear_cache() -> void:
	_cache.clear()


## A building's base shape: walls, roofs, platforms (what gets selected).
static func mesh(key: String) -> ArrayMesh:
	return _built(key)[0]


## The parts fixed to a building but not its shape - an awning over the door,
## the pool under stilts, the digpit's winch, the boat at the pier ... -
## placed with it; null if it has none. Free-standing deco comes from the
## building's deco pool instead (item(), the deco entries of its style).
static func attached(key: String) -> ArrayMesh:
	return _built(key)[1]


## How far out an uneven hole (the quarry's) reaches at the angle `a` (map
## space), as a share of its radius; `phase` makes one unlike the other. The
## same as in shaders/holes.gdshaderinc, which cuts the ground.
static func pit_uneven(a: float, phase: float) -> float:
	return 0.92 + 0.085 * sin(a * 2.0 + phase) + 0.07 * sin(a * 3.0 + phase * 2.3) + 0.045 * sin(a * 5.0 + phase * 4.1)


## A pit's base shape (digpit, quarry) fitted to the ground: `rim` = the ground
## height around it (one per side of its style, model units relative to
## its base).
## Not cached: one per placed pit.
static func pit_mesh(rim: PackedFloat32Array, key := "digpit") -> ArrayMesh:
	var b := pit_drawn(rim, key)
	var m := b.commit(material())
	if key == "quarry": # (the ground round its own outline: Village._add_attached)
		m.set_meta("parts", b.commit(material(), true))
	m.set_meta("rim", rim)
	return m


static func pit_drawn(rim: PackedFloat32Array, key: String) -> _B:
	var b := _B.new()
	b.rng.seed = hash(key)
	if key == "quarry":
		_quarry(b, rim)
	else:
		_digpit(b, rim)
	return b


static func _built(key: String) -> Array:
	if _cache.has(key):
		return _cache[key]
	var b := _drawn(key)
	var out := [b.commit(material()), b.commit(material(), true)]
	if out[0]:
		(out[0] as ArrayMesh).set_meta("gen_key", key) # (BuildingHurt draws it again, broken)
	_cache[key] = out
	return out


## A building's recipe as drawn, not committed yet.
static func _drawn(key: String) -> _B:
	var parts := key.split("/")
	var kind := parts[0]
	var variant := int(parts[1]) if parts.size() > 1 else 0
	var b := _B.new()
	b.rng.seed = hash(key)
	match kind:
		"clan_hall": _clan_hall(b)
		"hut": _hut(b, variant)
		"reedcamp": _reedcamp(b)
		"farm": _farm(b, variant == 1)
		"gatherers": _gatherers(b)
		"fishers": _fishers(b, variant)
		"woodcamp": _woodcamp(b, variant == 1)
		"storage": _storage(b)
		"food_storage": _food_storage(b)
		"training_camp": _training_camp(b)
		"carpenter": _carpenter(b, variant == 1)
		"quarry": _quarry(b, PackedFloat32Array())
		"boatyard": _boatyard(b)
		"digpit": _digpit(b, PackedFloat32Array())
		"campfire": _campfire(b)
		"bridge": _bridge_yard(b)
		"forge": _forge(b, variant == 1)
		"charcoal": load("res://scripts/core/village/charcoal_gen.gd").yard(b, variant == 1)
		"charcoal_stack": load("res://scripts/core/village/charcoal_gen.gd").stack(b, variant)
		"charcoal_pile": load("res://scripts/core/village/charcoal_gen.gd").pile(b, variant)
		"ox_station": load("res://scripts/core/village/ox_station_gen.gd").build(b)
		"stone_tower": load("res://scripts/core/village/stone_tower_gen.gd").build(b)
		"lookout": load("res://scripts/core/village/lookout_gen.gd").build(b)
		"healer": load("res://scripts/core/village/healer_gen.gd").build(b)
		"ropewalk": load("res://scripts/core/village/ropewalk_gen.gd").build(b)
		"rope_wheel": load("res://scripts/core/village/ropewalk_gen.gd").wheel(b)
		"town_house": load("res://scripts/core/village/town_house_gen.gd").build(b, variant)
		"sawmill": load("res://scripts/core/village/sawmill_gen.gd").build(b, variant == 1)
		"mill_wheel": load("res://scripts/core/village/sawmill_gen.gd").wheel(b)
		"mill_gate": load("res://scripts/core/village/sawmill_gen.gd").gate(b)
		"mill_float": load("res://scripts/core/village/sawmill_gen.gd").float_link(b)
		"mill_stake": load("res://scripts/core/village/sawmill_gen.gd").stake(b)
		"mill_sawn": load("res://scripts/core/village/sawmill_gen.gd").sawn(b)
		"fort_ruin": _fort_ruin(b)
		"hay": _hay(b)
		"bench": _bench(b)
		_: _hut(b, variant)
	return b


# ---------------------------------------------------------------------------
# Recipes: the starter buildings
# ---------------------------------------------------------------------------
# Rough and exaggerated: big roofs, long crossed ridge horns, chunky leaning
# posts. Each type keeps its own materials: slate-grey split shingles and a
# stone platform (clan hall), reed thatch (huts, camps, farm), wooden
# shingles (gatherers), rough boards (woodcamp), dug soil (digpit).
# Parts fixed to a building but not its shape (awnings, pools under stilts,
# winches, boats at the pier ...) are drawn with `b.attached = true`: a
# separate mesh placed with it. Free-standing deco is no part of a building:
# each type has a pool of deco items (its style's deco entries, recipes below)
# that Village places wherever its cell still has room.

const SLATE := Color(0.6, 0.76, 1.0) # slate-grey split shingles
const WOOD := Color(1.0, 0.86, 0.7) # warm brown wooden shingles
const BRONZE := Color(1.0, 0.66, 0.34) # on METAL
const BONE := Color(0.96, 0.9, 0.78) # on CLOTH
const BURLAP := Color(0.92, 0.8, 0.62) # on CLOTH


## Clan Hall: the clan's big L-shaped hall on a raised stone platform - a long
## main wing at the back and a side wing reaching forward on the right, around
## the yard with the fire; walls of heavy horizontal logs, steep roofs of
## slate-grey split shingles with ridge beams and long crossed horns, a gabled
## porch with lanterns over the main door, antlers on the side wing's gable,
## a stone chimney. (The bell tower comes from its deco pool.)
static func _clan_hall(b: _B) -> void:
	var st: Resource = style("clan_hall")
	var y0: float = st.platform_height
	var pitch := deg_to_rad(st.roof_pitch)
	var mw: float = st.main_length
	var md: float = st.main_depth
	var lw: float = minf(st.wing_width, mw * 0.8)
	var ll: float = st.wing_length
	var mh: float = st.main_wall_height
	var lh: float = minf(st.wing_wall_height, mh)
	# Centered: the main wing at the back, the side wing at its right end.
	var mx0 := -mw * 0.5
	var mx1 := mw * 0.5
	var mz0 := -(md + ll) * 0.5
	var mz1 := mz0 + md
	var lx1 := mx1
	var lx0 := lx1 - lw
	var lz1 := mz1 + ll
	var mc := Vector3((mx0 + mx1) * 0.5, 0, (mz0 + mz1) * 0.5)
	var lc := Vector3((lx0 + lx1) * 0.5, 0, (mz1 + lz1) * 0.5)
	var m: float = st.platform_margin
	# Stone platform under both wings, steps down into the yard.
	b.box(mc, Vector3(mw + m * 2.0, y0, md + m * 2.0), Mat.STONE)
	b.box(Vector3(lc.x, 0, (mz1 + lz1 + m) * 0.5), Vector3(lw + m * 2.0, y0, lz1 + m - mz1), Mat.STONE)
	var pcx := (mx0 + lx0) * 0.5 + 0.05
	b.box(Vector3(pcx, 0, mz1 + m + 0.14), Vector3(0.8, y0 * 0.62, 0.28), Mat.STONE)
	b.box(Vector3(pcx, 0, mz1 + m + 0.36), Vector3(0.66, y0 * 0.3, 0.2), Mat.STONE)
	# Main wing: log walls, plank gables, posts.
	_walls(b, mc, mw, md, y0, mh, Mat.LOGS_H)
	_gable_fill(b, mc, mw, md, y0, mh, pitch, Mat.PLANKS)
	for x: float in [mx0, mx1]:
		for z: float in [mz0, mz1]:
			b.beam(Vector3(x, 0, z), Vector3(x, mh + 0.05, z), 0.08, 4, Mat.TIMBER)
	for x: float in [mx0 + mw / 3.0, mx0 + mw * 2.0 / 3.0]:
		b.beam(Vector3(x, y0, mz1 + 0.02), Vector3(x, mh, mz1 + 0.02), 0.055, 4, Mat.TIMBER)
	b.tint = st.roof_tint
	var mr := _gable(b, Vector3(mc.x, mh, mc.z), -mw * 0.5 - 0.3, mw * 0.5 + 0.3, md, pitch, st.roof_overhang, Mat.SHINGLES, Mat.TIMBER, 0.11)
	b.tint = Color.WHITE
	b.beam(Vector3(mx0 - 0.38, mr + 0.04, mc.z), Vector3(mx1 + 0.38, mr + 0.04, mc.z), 0.06, 6, Mat.TIMBER, Mat.LOG_END)
	for e: float in [-1.0, 1.0]:
		_horns(b, Vector3(mc.x, mh, mc.z), (mw * 0.5 + 0.34) * e, md, pitch, 0.5, st.horn_length, 0.055)
	# Side wing (ridge along Z), its gable to the front.
	b.xf = Transform3D(Basis(Vector3.UP, PI * 0.5), lc)
	_walls(b, Vector3.ZERO, ll, lw, y0, lh, Mat.LOGS_H)
	_gable_fill(b, Vector3.ZERO, ll, lw, y0, lh, pitch, Mat.PLANKS)
	b.tint = st.roof_tint
	_gable(b, Vector3(0, lh, 0), -ll * 0.5 - 0.28, ll * 0.5 + 0.3, lw, pitch, maxf(st.roof_overhang - 0.02, 0.0), Mat.SHINGLES, Mat.TIMBER, 0.1)
	b.tint = Color.WHITE
	_horns(b, Vector3(0, lh, 0), -ll * 0.5 - 0.31, lw, pitch, 0.5, st.horn_length + 0.04, 0.05)
	b.xf = Transform3D.IDENTITY
	for x: float in [lx0, lx1]:
		b.beam(Vector3(x, 0, lz1), Vector3(x, lh + 0.05, lz1), 0.075, 4, Mat.TIMBER)
	var lrh := lw * 0.5 * tan(pitch)
	var lf := lz1 + 0.025
	_rect_on(b, Vector3(lc.x, y0, lf), Vector3.RIGHT, Vector3.BACK, 0.34, 0.46, Mat.DOOR)
	_rect_on(b, Vector3(lc.x, lh + lrh * 0.25, lf), Vector3.RIGHT, Vector3.BACK, 0.14, 0.14, Mat.WINDOW)
	b.tint = BONE
	_antlers(b, Vector3(lc.x, lh + lrh + 0.08, lf + 0.02), 0.26)
	b.tint = Color.WHITE
	for z: float in [mz1 + ll * 0.35, mz1 + ll * 0.72]:
		_rect_on(b, Vector3(lx0 - 0.025, y0 + 0.32, z), Vector3.FORWARD, Vector3.LEFT, 0.16, 0.2, Mat.WINDOW)
	# Main wing front (to the yard): windows, banners, porch over the door.
	var fz := mz1 + 0.025
	for x: float in [mx0 + 0.32, lx0 - 0.25]:
		_rect_on(b, Vector3(x, y0 + 0.34, fz), Vector3.RIGHT, Vector3.BACK, 0.16, 0.2, Mat.WINDOW)
	for x: float in [mx0 + 0.62, lx0 - 0.5]:
		_rect_on(b, Vector3(x, mh - 0.46, fz + 0.01), Vector3.RIGHT, Vector3.BACK, 0.15, 0.4, Mat.HIDE)
	_rect_on(b, Vector3(pcx, y0, fz), Vector3.RIGHT, Vector3.BACK, 0.46, 0.54, Mat.DOOR)
	var pw := 0.86
	var ze := mz1 + 0.5
	var py := mh - 0.04
	var pp := deg_to_rad(48)
	b.xf = Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3(pcx, 0, 0))
	b.tint = st.roof_tint
	_gable(b, Vector3(0, py, 0), -ze, -mz1 + 0.1, pw, pp, 0.12, Mat.SHINGLES, Mat.TIMBER, 0.08)
	b.tint = Color.WHITE
	_horns(b, Vector3(0, py, 0), -ze - 0.03, pw, pp, 0.35, 0.6, 0.035)
	b.xf = Transform3D.IDENTITY
	var prh := pw * 0.5 * tan(pp)
	var gz := ze - 0.03
	b.poly([Vector3(pcx - pw * 0.5, py, gz), Vector3(pcx + pw * 0.5, py, gz), Vector3(pcx, py + prh, gz)],
		[Vector2(0, 0), Vector2(pw, 0), Vector2(pw * 0.5, prh)], Vector3.BACK, Vector2(pw, prh), Mat.PLANKS)
	for x: float in [-pw * 0.5 + 0.05, pw * 0.5 - 0.05]:
		b.beam(Vector3(pcx + x, y0, gz - 0.02), Vector3(pcx + x, py, gz - 0.02), 0.048, 4, Mat.TIMBER, Mat.LOG_END)
		var br := Vector3(pcx + x * 1.3, py - 0.1, gz + 0.05)
		b.beam(Vector3(pcx + x, py - 0.1, gz - 0.02), br, 0.014, 4, Mat.TIMBER)
		_lantern(b, br - Vector3(0, 0.2, 0))
	b.beam(Vector3(pcx - pw * 0.5 - 0.05, py, gz - 0.02), Vector3(pcx + pw * 0.5 + 0.05, py, gz - 0.02), 0.042, 4, Mat.TIMBER)
	# Stone chimney through the main roof.
	var ch := Vector3(mx0 + 0.65, 0, mc.z - 0.22)
	b.box(ch, Vector3(0.26, mr + 0.3, 0.26), Mat.STONE)
	b.box(ch + Vector3(0, mr + 0.3, 0), Vector3(0.32, 0.05, 0.32), Mat.STONE)
	b.meta["yard"] = Vector2((mx0 + lx0) * 0.5 - 0.05, lz1 - 0.15)
	var e := lx1 + m
	b.footprint_poly = PackedVector2Array([Vector2(mx0 - m, mz0 - m), Vector2(e, mz0 - m), Vector2(e, lz1 + m),
		Vector2(lx0 - m, lz1 + m), Vector2(lx0 - m, mz1 + m), Vector2(mx0 - m, mz1 + m)])
	b.footprint = Vector2(e - (mx0 - m), lz1 - mz0 + m * 2.0)


## The clan's bell: a stone base, four leaning posts with braces, a bronze
## bell under a little pyramid roof of slate shingles.
static func _bell_tower(b: _B, at: Vector3) -> void:
	b.box(at, Vector3(0.5, 0.2, 0.5), Mat.STONE)
	var top := 1.3
	for dx: float in [-0.16, 0.16]:
		for dz: float in [-0.16, 0.16]:
			b.beam(at + Vector3(dx, 0.2, dz), at + Vector3(dx * 0.8, top, dz * 0.8), 0.035, 4, Mat.TIMBER)
	for s: float in [-1.0, 1.0]:
		b.beam(at + Vector3(-0.15 * s, 0.4, 0.17), at + Vector3(0.13 * s, 0.85, 0.15), 0.02, 4, Mat.TIMBER)
	b.beam(at + Vector3(-0.17, top - 0.12, 0), at + Vector3(0.17, top - 0.12, 0), 0.025, 4, Mat.TIMBER)
	b.tint = BRONZE
	b.frustum(at + Vector3(0, top - 0.34, 0), 0.11, 0.055, 0.18, 8, Mat.METAL)
	b.prism(at + Vector3(0, top - 0.16, 0), 0.055, 0.035, 8, Mat.METAL)
	b.tint = Color.WHITE
	b.xf = Transform3D(Basis(Vector3.UP, PI * 0.25), at + Vector3(0, top - 0.02, 0))
	b.tint = SLATE
	b.frustum(Vector3.ZERO, 0.34, 0.0, 0.32, 4, Mat.SHINGLES)
	b.tint = Color.WHITE
	b.xf = Transform3D.IDENTITY
	b.beam(at + Vector3(0, top + 0.28, 0), at + Vector3(0, top + 0.42, 0), 0.02, 4, Mat.TIMBER)


## Hut: an A-frame of thick reed thatch reaching down to the ground (the roof
## is the walls), a plank gable front with a low door, long crossed ridge
## sticks; variants 2-3 stand on stilts with a deck, stairs and a railing.
static func _hut(b: _B, variant: int) -> void:
	var st: Resource = style("hut")
	var stilts := variant >= 2
	var vr: float = st.variation
	var w: float = st.length * (1.0 + b.rng.randf_range(-vr, vr)) # ridge length (becomes the depth)
	var d: float = st.width * (1.0 + b.rng.randf_range(-vr, vr) * 0.7) # width at the eaves line
	var pitch := deg_to_rad(st.roof_pitch + b.rng.randf_range(-2.0, 2.0) * vr / 0.07)
	var sh: float = st.stilt_height if stilts else 0.0
	var dw: float = d + st.deck_margin
	var dd := w + 0.42
	var dz := 0.06
	if stilts:
		b.box(Vector3(0, sh - 0.05, dz), Vector3(dw, 0.05, dd), Mat.PLANKS)
		for x: float in [-dw * 0.5 + 0.05, dw * 0.5 - 0.05]:
			for z: float in [dz - dd * 0.5 + 0.06, dz, dz + dd * 0.5 - 0.05]:
				_post(b, Vector3(x, 0, z), maxf(sh - 0.05, 0.01), 0.032, 0.02)
		var z0 := dz + dd * 0.5
		_stairs(b, Vector3(dw * 0.3, sh - 0.04, z0 - 0.02), Vector3(dw * 0.3, 0.0, z0 + 0.4), 0.2)
		_fence(b, Vector3(-dw * 0.5 + 0.04, sh, z0 - 0.04), Vector3(dw * 0.05, sh, z0 - 0.04), 0.15)
	# The A-frame, built with its ridge along X, then turned: gable to +Z.
	b.xf = Transform3D(Basis(Vector3.UP, -PI * 0.5), Vector3(0, sh, 0))
	var over: float = st.eave_overhang
	var tk: float = st.thatch_thickness
	var ay := 0.05 + over * tan(pitch) # eaves end just above the floor
	var x1 := w * 0.5 + 0.08
	var ridge := _gable(b, Vector3(0, ay, 0), -x1, x1, d, pitch, over, Mat.THATCH, Mat.THATCH, tk)
	for e: float in [-1.0, 1.0]:
		_horns(b, Vector3(0, ay, 0), (x1 + 0.02) * e, d, pitch, 0.22, st.horn_length, 0.03)
	var zo := d * 0.5 + over * 0.5
	var yz := maxf(ay - over * 0.5 * tan(pitch) - tk, 0.02)
	var yt := ridge - tk / cos(pitch) - 0.02
	for s: float in [1.0, -1.0]:
		var x := w * 0.5 * s
		b.poly([Vector3(x, 0, zo), Vector3(x, 0, -zo), Vector3(x, yz, -zo), Vector3(x, yt, 0), Vector3(x, yz, zo)],
			[Vector2(0, 0), Vector2(zo * 2.0, 0), Vector2(zo * 2.0, yz), Vector2(zo, yt), Vector2(0, yz)],
			Vector3(s, 0, 0), Vector2(zo * 2.0, yt), Mat.PLANKS)
	var fx := w * 0.5 + 0.012
	_rect_on(b, Vector3(fx, 0.0, 0.0), Vector3.FORWARD, Vector3.RIGHT, 0.26, 0.44, Mat.DOOR)
	_rect_on(b, Vector3(fx, yt * 0.62, 0.0), Vector3.FORWARD, Vector3.RIGHT, 0.12, 0.11, Mat.WINDOW)
	b.xf = Transform3D.IDENTITY
	if not stilts:
		b.box(Vector3(0, 0, w * 0.5 + 0.1), Vector3(0.34, 0.05, 0.16), Mat.PLANKS)
	b.footprint = Vector2(dw + 0.1, dd + 0.5) if stilts else Vector2(d + 0.3, w + 0.35)


## Reedcamp: a plank deck on stilts over a reedy pool, an open shelter under a
## low, flat thatch roof with crossed horns, a wattle back wall. Attached:
## the pool with lily pads and cattails, cut reed and a barrel on the deck, a
## ladder.
static func _reedcamp(b: _B) -> void:
	var st: Resource = style("reedcamp")
	var w: float = st.width
	var d: float = st.depth
	var sh: float = st.deck_height
	var ps: float = st.pool_size
	var dw := w + 0.24
	var dd := d + 0.24
	b.box(Vector3(0, sh - 0.05, 0), Vector3(dw, 0.05, dd), Mat.PLANKS)
	for x: float in [-dw * 0.5 + 0.05, 0.0, dw * 0.5 - 0.05]:
		for z: float in [-dd * 0.5 + 0.05, dd * 0.5 - 0.05]:
			_post(b, Vector3(x, 0, z), maxf(sh - 0.05, 0.01), 0.03, 0.02)
	var ph: float = st.post_height
	for x: float in [-w * 0.5, w * 0.5]:
		for z: float in [-d * 0.5, d * 0.5]:
			_post(b, Vector3(x, sh, z), ph, 0.035, 0.03)
	var pitch := deg_to_rad(st.roof_pitch)
	var x1 := w * 0.5 + 0.26
	_gable(b, Vector3(0, sh + ph, 0), -x1, x1, d, pitch, st.roof_overhang, Mat.THATCH, Mat.THATCH, 0.12)
	for e: float in [-1.0, 1.0]:
		_horns(b, Vector3(0, sh + ph, 0), (x1 + 0.02) * e, d, pitch, 0.3, st.horn_length, 0.03)
	_sheet(b, Vector3(0, sh, -d * 0.5), Vector3.RIGHT, Vector3.BACK, w, 0.24, Mat.WATTLE)
	b.attached = true
	_water(b, Vector3(0.05, 0, 0.2), ps, ps * 0.78, 4)
	for i in 6:
		_bundle(b, Vector3(-w * 0.42 + i * w * 0.168, sh, -d * 0.5 + 0.09), 0.05, b.rng.randf_range(0.32, 0.4))
	for i in 3:
		var z := d * 0.5 - 0.02 - i * 0.06
		b.beam(Vector3(-0.42, sh + 0.04 + i * 0.05, z), Vector3(0.08, sh + 0.04 + i * 0.05, z + 0.03), 0.045, 6, Mat.THATCH, Mat.THATCH)
	_barrel(b, Vector3(w * 0.3, sh, d * 0.22), 0.07, 0.16)
	_ladder(b, Vector3(-dw * 0.5 - 0.05, 0.0, 0.25), Vector3(-dw * 0.5 + 0.02, sh + 0.08, 0.25), 0.12)
	for i in 16:
		var a := b.rng.randf() * TAU
		var k := b.rng.randf_range(0.82, 1.02)
		_cattail(b, Vector3(0.05 + cos(a) * ps * k, 0, 0.2 + sin(a) * ps * 0.78 * k), b.rng.randf_range(0.24, 0.4))
	b.attached = false
	b.footprint = Vector2(dw + 0.3, dd + 0.25)


## Farm: a big barn with dry-stone walls under a huge thatched hip roof whose
## ridge is cut open (the dark barn and its rafters show through), a wide
## dark barn door. Attached: a cart wheel and a pitchfork against the wall.
## `small`: the barn about a hut's size - a narrower door, no window, no
## wheel. Not built any more (the user, 2026-12-27: farms stay big); saves
## may still hold one.
static func _farm(b: _B, small := false) -> void:
	var st: Resource = style("farm")
	var w: float = 0.95 if small else st.width
	var d: float = 0.8 if small else st.depth
	var h: float = st.wall_height
	var sw: float = minf(st.stone_height, h)
	_walls(b, Vector3.ZERO, w, d, 0.0, sw, Mat.STONE)
	_walls(b, Vector3.ZERO, w, d, sw, h, Mat.PLANKS)
	_corner_posts(b, w, d, h + 0.03, 0.055)
	for x: float in [-w * 0.25, w * 0.25]:
		b.beam(Vector3(x, sw, d * 0.5 + 0.02), Vector3(x, h, d * 0.5 + 0.02), 0.04, 4, Mat.TIMBER)
	var cut := _hip(b, Vector3(0, h, 0), w, d, deg_to_rad(st.roof_pitch), st.roof_overhang, Mat.THATCH, Mat.THATCH, 0.15, st.open_ridge)
	# Through the open ridge: the dark barn inside, ridge beam and rafters.
	var cy: float = cut[0]
	var cx: float = cut[1]
	var cz: float = cut[2]
	if st.open_ridge > 0.01:
		b.box(Vector3(0, h - 0.02, 0), Vector3(w - 0.04, 0.02, d - 0.04), Mat.DARK)
		b.beam(Vector3(-cx - 0.06, cy + 0.02, 0), Vector3(cx + 0.06, cy + 0.02, 0), 0.035, 4, Mat.TIMBER)
		for i in 5:
			var x := -cx + 0.12 + i * (cx * 2.0 - 0.24) / 4.0
			b.beam(Vector3(x, cy - 0.12, -cz - 0.1), Vector3(x, cy + 0.03, 0), 0.022, 4, Mat.TIMBER)
			b.beam(Vector3(x, cy - 0.12, cz + 0.1), Vector3(x, cy + 0.03, 0), 0.022, 4, Mat.TIMBER)
	var fz := d * 0.5 + 0.022
	var dx := -0.1 if small else -0.18
	var dw := 0.46 if small else 0.62
	_rect_on(b, Vector3(dx, 0, fz), Vector3.RIGHT, Vector3.BACK, dw, 0.5, Mat.DARK)
	for x: float in [dx - dw * 0.5 - 0.02, dx + dw * 0.5 + 0.02]:
		b.beam(Vector3(x, 0, fz + 0.01), Vector3(x, 0.53, fz + 0.01), 0.035, 4, Mat.TIMBER)
	b.beam(Vector3(dx - dw * 0.5 - 0.07, 0.53, fz + 0.01), Vector3(dx + dw * 0.5 + 0.07, 0.53, fz + 0.01), 0.035, 4, Mat.TIMBER)
	if not small:
		_rect_on(b, Vector3(0.6, 0.36, fz), Vector3.RIGHT, Vector3.BACK, 0.14, 0.12, Mat.WINDOW)
	b.attached = true
	if not small:
		_wheel(b, Vector3(-0.82, 0.2, fz + 0.05), 0.2, Vector3(0, 0.15, 1).normalized())
	b.beam(Vector3(0.32, 0, fz + 0.14), Vector3(0.38, 0.6, fz + 0.03), 0.012, 4, Mat.TIMBER)
	for k in 3:
		b.beam(Vector3(0.36 + (k - 1) * 0.025, 0.58, fz + 0.04), Vector3(0.375 + (k - 1) * 0.03, 0.7, fz + 0.02), 0.006, 3, Mat.METAL)
	b.attached = false
	b.footprint = Vector2(w + 0.42, d + 0.5) if small else Vector2(w + 0.58, d + 0.62)


## Gatherers Hut: a small round hut of woven wattle under a low, flat cone of
## wooden shingles with a wooden cap. Attached: a canvas awning on two poles
## over the door, herbs hanging under the eaves.
static func _gatherers(b: _B) -> void:
	var st: Resource = style("gatherers")
	var r: float = st.wall_radius
	var wh: float = st.wall_height
	b.prism(Vector3.ZERO, r + 0.05, 0.05, 12, Mat.STONE)
	b.frustum(Vector3(0, 0.05, 0), r, r * 0.97, wh, 12, Mat.WATTLE)
	var ry := 0.05 + wh
	var top: float = ry - 0.05 + st.roof_height
	b.tint = st.roof_tint
	b.frustum(Vector3(0, ry - 0.05, 0), r + st.roof_overhang, 0.06, st.roof_height, 14, Mat.SHINGLES)
	b.tint = Color.WHITE
	b.stage = STAGE_DETAILS # the cap and its stick crown the finished roof
	b.prism(Vector3(0, top - 0.02, 0), 0.08, 0.06, 8, Mat.TIMBER)
	b.beam(Vector3(0, top + 0.04, 0), Vector3(0.02, top + 0.18, 0.01), 0.022, 5, Mat.TIMBER, Mat.LOG_END)
	b.stage = -1
	_rect_on(b, Vector3(0, 0.05, r * 0.98 + 0.012), Vector3.RIGHT, Vector3.BACK, 0.22, 0.36, Mat.DOOR)
	b.attached = true
	var az := r + 0.38
	for x: float in [-0.25, 0.25]:
		b.beam(Vector3(x, 0, az), Vector3(x, 0.44, az), 0.016, 4, Mat.TIMBER)
	_sheet_quad(b, [Vector3(-0.3, 0.42, az + 0.05), Vector3(0.3, 0.42, az + 0.05),
		Vector3(0.27, ry - 0.04, r * 0.85), Vector3(-0.27, ry - 0.04, r * 0.85)], Mat.CLOTH)
	for i in 7:
		var a := PI * 0.5 + (i - 3) * 0.32
		var p: Vector3 = Vector3(cos(a), 0, sin(a)) * (r + float(st.roof_overhang) * 0.55) + Vector3(0, ry - 0.19, 0)
		b.tint = Color(0.7, 1.0, 0.55) if i % 2 == 0 else Color(1.0, 0.9, 0.7)
		b.box(p, Vector3(0.04, 0.12, 0.04), Mat.TURF if i % 2 == 0 else Mat.THATCH)
	b.tint = Color.WHITE
	b.attached = false
	b.footprint = Vector2((r + 0.12) * 2.0, (r + 0.12) * 2.0 + 0.5)


## Fishers Hut: built lengthwise out into the water - a long open shed under
## a curved thatch vault on a plank deck on stilts, the land end closed by a
## plank wall, and beside it (on its right; variant 1: left) a narrow pier
## running from the shed's middle on out past its water end. Local +z points
## out over the water (Village places it on the shoreline that way).
## Attached: the water, fish on a rack and a net drying between poles on the
## pier, a little boat moored alongside it, reed bundles, a basket, a barrel.
const FISHERS_PIER_W := 0.36
## The fishing boat as Boats draws it (BoatGen "fisher", ~5.5 x 0.9 world at
## today's scale), in the fishers hut's model units: length, beam.
const FISHER_HULL := Vector2(3.05, 0.5)


## Local x of the fishers hut's pier (center line); the shed sits left of it.
static func fishers_pier_x() -> float:
	var sd: float = style("fishers").shed_depth
	return (sd + 0.15 + FISHERS_PIER_W) * 0.5 - FISHERS_PIER_W * 0.5


## variant 1: mirrored, the pier on the shed's left.
static func _fishers(b: _B, variant := 0) -> void:
	var m := -1.0 if variant == 1 else 1.0
	var st: Resource = style("fishers")
	var sh: float = st.deck_height
	var sl: float = st.length # shed, along z
	var sd: float = st.shed_depth # shed width, across x
	var pl: float = st.pier_length # pier past the shed's water end
	var dw := sd + 0.15 # shed deck
	var pw := FISHERS_PIER_W
	var ww := dw + pw
	var sx := (-ww * 0.5 + dw * 0.5) * m # shed center line
	var px := (ww * 0.5 - pw * 0.5) * m # pier center line
	var z0 := -(sl + pl) * 0.5
	var zs := z0 + sl # shed's water end
	var z1 := zs + pl # pier end
	var zm := (z0 + zs) * 0.5 # shed middle: the pier starts here
	var ps: float = st.pool_size
	# Shed deck and its stilts.
	b.box(Vector3(sx, sh - 0.045, zm), Vector3(dw, 0.045, sl), Mat.PLANKS)
	var rows := maxi(2, ceili(sl / 0.5))
	for i in rows + 1:
		var z := lerpf(z0 + 0.05, zs - 0.05, float(i) / rows)
		for x: float in [sx - dw * 0.5 + 0.05, sx + dw * 0.5 - 0.05]:
			_post(b, Vector3(x, 0, z), maxf(sh, 0.02), 0.03, 0.02)
	# Pier beside it, a little lower, out past the shed.
	var pz := (zm + z1) * 0.5
	b.box(Vector3(px, sh - 0.065, pz), Vector3(pw, 0.04, z1 - zm), Mat.PLANKS)
	rows = maxi(2, ceili((z1 - zm) / 0.45))
	for i in rows + 1:
		var z := lerpf(zm + 0.05, z1 - 0.04, float(i) / rows)
		for x: float in [px - pw * 0.5 + 0.04, px + pw * 0.5 - 0.04]:
			_post(b, Vector3(x, 0, z), maxf(sh - 0.02, 0.02) + (0.14 if i == rows else 0.0), 0.026, 0.02)
	var ph: float = st.post_height
	for i in 4:
		var z := lerpf(z0 + 0.1, zs - 0.1, i / 3.0)
		for x: float in [sx - sd * 0.5, sx + sd * 0.5]:
			_post(b, Vector3(x, sh, z), ph, 0.032, 0.02)
	# Land end: a plank wall.
	_sheet(b, Vector3(sx, sh, z0 + 0.06), Vector3.RIGHT, Vector3.BACK, sd + 0.04, ph, Mat.PLANKS)
	# The vault runs along the shed (toward the water) and meets the post tops
	# (its height there: rise * k).
	var k := sqrt(maxf(1.0 - pow(sd * 0.5 / (sd * 0.5 + 0.12), 2.0), 0.0))
	b.xf = Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3(sx, 0, zm))
	_arch(b, Vector3(0, sh + ph + 0.1 - st.roof_rise * k, 0), -sl * 0.5 - 0.16, sl * 0.5 + 0.16, sd, st.roof_rise, 0.12, 7,
		Mat.THATCH, Mat.THATCH, 0.1)
	b.xf = Transform3D.IDENTITY
	b.attached = true
	_water(b, Vector3(px, 0, z1 - 0.4), (pw * 0.5 + 0.7) * ps, 0.8 * ps, 3)
	var top := sh - 0.045
	# Net drying between two poles at the pier end.
	var np := Vector3(px + m * (pw * 0.5 - 0.05), top, z1 - 0.1)
	var nb := np + Vector3(0, 0, -0.5)
	b.beam(np, np + Vector3(0, 0.55, 0), 0.02, 4, Mat.TIMBER)
	b.beam(nb, nb + Vector3(0, 0.5, 0), 0.02, 4, Mat.TIMBER)
	_sheet_quad(b, [np + Vector3(0, 0.1, -0.02), nb + Vector3(0.0, 0.08, 0.02),
		nb + Vector3(0.0, 0.48, 0.02), np + Vector3(0, 0.53, -0.02)], Mat.NET)
	# Fish on a rack on the pier, beside the shed's open end.
	var fr := Vector3(px - 0.04 * m, top, zs - 0.05)
	for z: float in [-0.22, 0.22]:
		b.beam(fr + Vector3(0, 0, z), fr + Vector3(0, 0.44, z), 0.018, 4, Mat.TIMBER)
	b.beam(fr + Vector3(0, 0.42, -0.26), fr + Vector3(0, 0.42, 0.26), 0.014, 4, Mat.TIMBER)
	b.tint = Color(0.82, 0.88, 0.92)
	for i in 6:
		b.box(fr + Vector3(0.0, 0.27, -0.19 + i * 0.075), Vector3(0.018, 0.13, 0.035), Mat.CLOTH)
	b.tint = Color.WHITE
	# Where its small boats moor (Boats; mesh meta "moor": Vector4(x, z, bow
	# x, bow z) each, model units): first one along the pier's outer side, one on
	# its shed side past the shed's water end; bows out, sterns by the deck.
	# (Only one side may be open water; Boats skips a spot that is not.)
	var gap := pw * 0.5 + 0.05 + FISHER_HULL.y * 0.5
	var half := FISHER_HULL.x * 0.5
	# Then two further out (sterns by the pier's end), for a bank that stays
	# shallow: Boats takes the first free ones that float and are clear.
	# The way over it from the land end to the pier's end (HamletFolk's fishers).
	b.meta["walk"] = PackedVector3Array([Vector3(sx, sh, z0 + 0.1), Vector3(sx, sh, zm), Vector3(px, sh - 0.025, zm + 0.1),
		Vector3(px, sh - 0.025, z1 - 0.15)])
	b.meta["moor"] = [Vector4(px + m * gap, zs - 0.25 + half, 0, 1),
		Vector4(px - m * gap, zs + 0.1 + half, 0, 1),
		Vector4(px + m * gap, z1 - 0.3 + half, 0, 1),
		Vector4(px - m * gap, z1 - 0.3 + half, 0, 1)]
	for i in 3:
		_bundle(b, Vector3(sx - m * (sd * 0.5 - 0.12 - i * 0.1), sh, z0 + 0.2), 0.045, b.rng.randf_range(0.42, 0.52))
	_basket(b, Vector3(px, top, z1 - 0.7), 0.08, 0.08, Color(0.82, 0.88, 0.92))
	_barrel(b, Vector3(sx + m * (sd * 0.5 - 0.12), sh, z0 + 0.25), 0.07, 0.15)
	b.attached = false
	b.footprint = Vector2(ww + 0.8, z1 - z0 + 0.1)


## Woodcamp: an open shed of rough boards on leaning posts (one long sloping
## roof with loose boards askew), a back wall of logs on a trodden floor.
## Attached: split firewood stacked inside. `saws`: upgraded (Villagers.saw_camp)
## - a trestle by its side (meta "trestle"; the door is where the wood
## piles up) and sawn boards on the other.
static func _woodcamp(b: _B, saws := false) -> void:
	var st: Resource = style("woodcamp")
	var w: float = st.width
	var d: float = st.depth
	var hb: float = st.back_height
	var hf: float = minf(st.front_height, hb)
	var zb := -d * 0.5
	var zf := d * 0.5
	b.tint = Color(0.85, 0.75, 0.62)
	b.box(Vector3.ZERO, Vector3(w + 0.12, 0.03, d + 0.12), Mat.SOIL)
	b.tint = Color.WHITE
	_sheet(b, Vector3(0, 0.03, zb), Vector3.RIGHT, Vector3.BACK, w, hb * 0.62, Mat.LOGS_H)
	for x: float in [-w * 0.5, 0.0, w * 0.5]:
		_post(b, Vector3(x, 0, zf), hf, 0.04, 0.03)
		_post(b, Vector3(x, 0, zb), hb, 0.04, 0.015)
	var yh := hb + 0.08
	var yl := hf - 0.08
	var zh := zb - 0.14
	var zl := zf + 0.26
	_lean(b, -w * 0.5 - 0.18, w * 0.5 + 0.18, zh, yh, zl, yl, Mat.PLANKS, Mat.TIMBER, 0.05)
	var slope := atan2(yh - yl, zl - zh)
	for i in int(st.loose_boards):
		var t := b.rng.randf_range(0.25, 0.7)
		var p := Vector3(b.rng.randf_range(-w * 0.42, w * 0.42), lerpf(yh, yl, t) + 0.035, lerpf(zh, zl, t))
		b.xf = Transform3D(Basis.from_euler(Vector3(slope, b.rng.randf_range(-0.4, 0.4), 0)), p)
		b.box(Vector3.ZERO, Vector3(0.11, 0.025, 0.52), Mat.PLANKS)
	b.xf = Transform3D.IDENTITY
	b.attached = true
	_log_pile(b, Vector3(-0.3, 0.03, zb + 0.2), Vector3.BACK, 0.28, 0.042, 4)
	_log_pile(b, Vector3(0.14, 0.03, zb + 0.2), Vector3.BACK, 0.28, 0.042, 3)
	if saws:
		var at := Vector3(-w * 0.5 - 0.42, 0.0, zf - 0.1)
		b.xf = Transform3D(Basis(Vector3.UP, 1.25), at)
		for x: float in [-0.2, 0.2]:
			b.beam(Vector3(x, 0, -0.11), Vector3(x, 0.27, 0.05), 0.02, 4, Mat.TIMBER)
			b.beam(Vector3(x, 0, 0.11), Vector3(x, 0.27, -0.05), 0.02, 4, Mat.TIMBER)
		b.meta["trestle"] = b.xf * Transform3D(Basis.IDENTITY, Vector3(0, 0.23, 0))
		var planks: GDScript = load("res://scripts/core/village/sawmill_gen.gd")
		for i in 4:
			b.xf = Transform3D(Basis(Vector3.UP, b.rng.randf_range(-0.08, 0.08)), Vector3(w * 0.5 + 0.3, 0.02 + i * 0.045, 0.0))
			for k in 3:
				b.tint = planks.PALE if (i + k) % 2 == 1 else planks.BROWN
				b.box(Vector3((k - 1) * 0.11, 0, 0), Vector3(0.095, 0.035, 0.6), Mat.SAWN)
		b.tint = Color.WHITE
		b.xf = Transform3D.IDENTITY
	b.attached = false
	b.footprint = Vector2(w + 0.5, d + 0.62)


## Storage: a plain platform of planks on short leaning posts, raised off the
## wet ground on two log bearers, with a step at the front - where the clan
## keeps its building materials. The deck stays bare: Storage stacks
## the stored goods on it (mesh meta "deck": Vector3(width, top height,
## depth), model units).
## How far a raised deck's posts reach below its ground (model units): it
## stands above the highest ground under it (Village._deck_ground), the posts
## go on down to the lowest.
const DECK_LEGS := 0.8


static func _storage(b: _B) -> void:
	var st: Resource = style("storage")
	var w: float = st.width
	var d: float = st.depth
	var h: float = st.deck_height
	var r: float = st.post_radius
	var t := 0.045
	var under := h - t
	var zs: Array[float] = [-d * 0.5 + 0.1, d * 0.5 - 0.1]
	for x: float in [-w * 0.5 + 0.1, 0.0, w * 0.5 - 0.1]:
		for z: float in zs:
			_post(b, Vector3(x, -DECK_LEGS, z), under - r + DECK_LEGS, r, 0.015)
	for z: float in zs:
		b.beam(Vector3(-w * 0.5 - 0.05, under - r, z), Vector3(w * 0.5 + 0.05, under - r, z), r, 6, Mat.LOGS_H, Mat.LOG_END)
	b.box(Vector3(0, under, 0), Vector3(w, t, d), Mat.PLANKS)
	b.box(Vector3(0, 0, d * 0.5 + 0.09), Vector3(0.34, under * 0.5, 0.16), Mat.PLANKS)
	for x: float in [-0.13, 0.13]:
		_post(b, Vector3(x, -DECK_LEGS, d * 0.5 + 0.12), DECK_LEGS, r * 0.8, 0.0)
	b.meta["deck"] = Vector3(w, h, d)
	b.footprint = Vector2(w + 0.2, d + 0.4)


## Round food room: a raised plank deck and short log posts matching storage,
## with a woven enclosure, an open doorway and a low thatched cone.
static func _food_storage(b: _B) -> void:
	var st: Resource = style("food_storage")
	var r: float = st.radius
	var h: float = st.deck_height
	var wr: float = st.wall_radius
	var wh: float = st.wall_height
	var pr: float = st.post_radius
	for i in 8:
		var a := TAU * i / 8.0
		_post(b, Vector3(cos(a) * r * 0.76, -DECK_LEGS, sin(a) * r * 0.76), h - 0.065 + DECK_LEGS, pr, 0.012)
	for z: float in [-r * 0.5, r * 0.5]:
		b.beam(Vector3(-r * 0.84, h - 0.07, z), Vector3(r * 0.84, h - 0.07, z), pr, 6, Mat.LOGS_H, Mat.LOG_END)
	# Individual planks clipped to a circular outline.
	for i in 15:
		var x := (i - 7) * (r * 2.0 / 15.0)
		var half_z := sqrt(maxf(r * r - pow(absf(x) + r / 15.0, 2.0), 0.01))
		b.box(Vector3(x, h - 0.045, 0), Vector3(r * 2.0 / 15.0 - 0.008, 0.045, half_z * 2.0), Mat.PLANKS)
	# Leave a front doorway; the vertical posts frame each woven panel.
	for i in 12:
		if i in [2, 3]:
			continue
		var a := TAU * i / 12.0
		var a1 := TAU * (i + 1) / 12.0
		var start := Vector3(cos(a) * wr, h, sin(a) * wr)
		var end := Vector3(cos(a1) * wr, h, sin(a1) * wr)
		_sheet(b, start, (end - start).normalized(), Vector3(cos((a + a1) * 0.5), 0, sin((a + a1) * 0.5)), start.distance_to(end), wh, Mat.WATTLE)
		b.beam(start, start + Vector3.UP * wh, pr * 0.65, 5, Mat.TIMBER, Mat.LOG_END)
	var top := h + wh
	b.frustum(Vector3(0, top, 0), wr + 0.16, 0.045, st.roof_height, 16, Mat.THATCH)
	b.prism(Vector3(0, top + float(st.roof_height) - 0.015, 0), 0.07, 0.045, 8, Mat.TIMBER)
	b.box(Vector3(0, 0, r + 0.06), Vector3(0.4, h * 0.45, 0.2), Mat.PLANKS)
	for x: float in [-0.15, 0.15]:
		_post(b, Vector3(x, -DECK_LEGS, r + 0.1), DECK_LEGS, pr * 0.8, 0.0)
	# The visible food stack stands on the front landing by the doorway.
	b.meta["deck"] = Vector3(r * 1.3, h, r * 1.3)
	b.meta["food_landing"] = Vector3(0, h, r * 0.76)
	b.footprint = Vector2(r * 2.0 + 0.1, r * 2.0 + 0.35)


## Training Camp: a yard of trodden earth where the clan drills with the
## spear - a cloth tent at the back left (ridge front to back, a dark
## opening in its front gable), a rack of spears leaning on a rail at the
## back right, straw dummies on posts along the front (crossed arms, a sack
## for a head). Mesh meta "dummies": where the dummies stand (model units,
## on the ground) - trainees drill beside them (Villagers).
static func _training_camp(b: _B) -> void:
	var st: Resource = style("training_camp")
	var w: float = st.width
	var d: float = st.depth
	var zb := -d * 0.5
	var zf := d * 0.5
	var g := 0.025
	b.tint = Color(0.85, 0.75, 0.62)
	b.box(Vector3.ZERO, Vector3(w, g, d), Mat.SOIL)
	b.tint = Color.WHITE
	# The tent.
	var tw: float = st.tent_width
	var td: float = st.tent_depth
	var th: float = st.tent_height
	var xc := -w * 0.5 + tw * 0.5 + 0.06
	var x0 := xc - tw * 0.5
	var x1 := xc + tw * 0.5
	var z0 := zb + 0.06
	var z1 := z0 + td
	var yt := g + th
	b.tint = st.tent_color
	_sheet_quad(b, [Vector3(x0, g, z1), Vector3(x0, g, z0), Vector3(xc, yt, z0), Vector3(xc, yt, z1)], Mat.CLOTH)
	_sheet_quad(b, [Vector3(x1, g, z0), Vector3(x1, g, z1), Vector3(xc, yt, z1), Vector3(xc, yt, z0)], Mat.CLOTH)
	var size := Vector2(tw, th)
	var ua := Vector2(0, 0)
	var ub := Vector2(tw, 0)
	var uc := Vector2(tw * 0.5, th)
	b.begin_piece()
	b.tri(Vector3(x1, g, z0), Vector3(x0, g, z0), Vector3(xc, yt, z0), ua, ub, uc, Vector3.FORWARD, size, Mat.CLOTH)
	b.tri(Vector3(x0, g, z0), Vector3(x1, g, z0), Vector3(xc, yt, z0), ua, ub, uc, Vector3.BACK, size, Mat.CLOTH)
	b.tri(Vector3(x0, g, z1), Vector3(x1, g, z1), Vector3(xc, yt, z1), ua, ub, uc, Vector3.BACK, size, Mat.CLOTH)
	b.end_piece()
	b.tint = Color.WHITE
	var ow := tw * 0.2
	b.tri(Vector3(xc - ow, g, z1 + 0.004), Vector3(xc + ow, g, z1 + 0.004), Vector3(xc, g + th * 0.62, z1 + 0.004),
		Vector2(0, 0), Vector2(ow * 2.0, 0), Vector2(ow, th * 0.62), Vector3.BACK, Vector2(ow * 2.0, th * 0.62), Mat.DARK)
	b.beam(Vector3(xc, yt + 0.01, z0 - 0.06), Vector3(xc, yt + 0.01, z1 + 0.06), 0.014, 4, Mat.TIMBER)
	for z: float in [z0 - 0.02, z1 + 0.02]:
		b.beam(Vector3(xc, 0, z), Vector3(xc, yt + 0.02, z), 0.012, 4, Mat.TIMBER)
	# The spear rack: a rail on two posts, spears leaning on it.
	var rx := w * 0.5 - 0.3
	var rz := zb + 0.12
	for x: float in [rx - 0.17, rx + 0.17]:
		_post(b, Vector3(x, 0, rz), 0.3, 0.018, 0.01)
	b.beam(Vector3(rx - 0.22, 0.27, rz), Vector3(rx + 0.22, 0.27, rz), 0.012, 4, Mat.TIMBER)
	for k in 4:
		var foot := Vector3(rx - 0.14 + k * 0.095 + b.rng.randf_range(-0.01, 0.01), g, rz + 0.11)
		var top := Vector3(foot.x + b.rng.randf_range(-0.03, 0.03), 0.6 + b.rng.randf_range(-0.03, 0.03), rz - 0.05)
		var dir := (top - foot).normalized()
		b.beam(foot, top, 0.008, 4, Mat.TIMBER)
		b.beam(top, top + dir * 0.07, 0.015, 4, Mat.METAL)
	# The dummies along the front.
	var n: int = st.dummies
	var h: float = st.dummy_height
	var spots := PackedVector3Array()
	for i in n:
		var x := 0.0 if n == 1 else lerpf(-w * 0.3, w * 0.3, float(i) / (n - 1))
		var p := Vector3(x, 0, zf - 0.2)
		spots.append(p)
		b.begin_piece()
		b.beam(p, p + Vector3(0, h, 0), 0.022, 5, Mat.TIMBER, Mat.LOG_END)
		# (Broad and pale: a man's width, or a spear covers it and seems to
		# stab the air.)
		b.tint = Color(1.5, 1.35, 1.0)
		b.frustum(p + Vector3(0, h * 0.26, 0), 0.085, 0.105, h * 0.5, 8, Mat.THATCH)
		b.tint = Color.WHITE
		b.beam(p + Vector3(-0.18, h * 0.68, 0), p + Vector3(0.18, h * 0.68, 0), 0.022, 4, Mat.TIMBER)
		b.end_piece()
		_sack(b, p + Vector3(0, h * 0.78, 0), 0.062, 0.12)
	b.meta["dummies"] = spots
	b.footprint = Vector2(w + 0.1, d + 0.1)


## Carpenter: a small plank workshop at the back of a trodden yard, under a
## steep shingled gable, its long front open on three posts (tools hang on
## the back wall inside); a workbench out front with a board and a mallet
## on it. Attached: sawn boards stacked on bearers beside the bench and a few
## leaning on the shop's side.
## `siege`: upgraded to the weapon workshop (the user, 2026-12-30) - the same
## shop grown higher, under slate, a red banner at the yard's corner, a wheel
## leaning on the shop, stones for a trebuchet heaped in front.
static func _carpenter(b: _B, siege := false) -> void:
	if siege:
		b.rng.seed = hash("carpenter") # (as it stood: the same posts and boards)
	var st: Resource = style("carpenter")
	var w: float = st.width
	var d: float = st.depth
	var zb := -d * 0.5
	var zf := d * 0.5
	var g := 0.03
	b.tint = Color(0.85, 0.75, 0.62)
	b.box(Vector3.ZERO, Vector3(w + 0.1, g, d + 0.1), Mat.SOIL)
	b.tint = Color.WHITE
	# The shop: plank walls at the back and sides, open to the front.
	var sw: float = w * st.shop_width
	var sd: float = d * st.shop_depth
	var wh: float = float(st.wall_height) + (0.16 if siege else 0.0)
	var z0 := zb + 0.05
	var z1 := z0 + sd
	var zc := (z0 + z1) * 0.5
	var xs := sw * 0.5
	_sheet(b, Vector3(0, g, z0), Vector3.RIGHT, Vector3.BACK, sw, wh, Mat.PLANKS)
	for s: float in [-1.0, 1.0]:
		_sheet(b, Vector3(xs * s, g, zc), Vector3.BACK, Vector3.RIGHT * s, sd, wh, Mat.PLANKS)
	for x: float in [-xs, 0.0, xs]:
		_post(b, Vector3(x, 0, z1), g + wh, 0.026, 0.004)
		b.beam(Vector3(x, 0, z0), Vector3(x, g + wh, z0), 0.022, 4, Mat.TIMBER)
	b.beam(Vector3(-xs - 0.03, g + wh, z1), Vector3(xs + 0.03, g + wh, z1), 0.022, 4, Mat.TIMBER)
	# Inside: the shadowed back wall with a saw and an adze hanging on it.
	_rect_on(b, Vector3(0, g, z0 + 0.01), Vector3.RIGHT, Vector3.BACK, sw - 0.04, wh - 0.02, Mat.DARK)
	b.box(Vector3(-xs * 0.4, g + wh * 0.55, z0 + 0.02), Vector3(0.2, 0.05, 0.01), Mat.METAL)
	b.beam(Vector3(xs * 0.35, g + wh * 0.3, z0 + 0.025), Vector3(xs * 0.4, g + wh * 0.72, z0 + 0.025), 0.01, 4, Mat.TIMBER)
	b.box(Vector3(xs * 0.4, g + wh * 0.7, z0 + 0.03), Vector3(0.06, 0.025, 0.02), Mat.METAL)
	# The roof: gable ends of planks, shingles over them.
	var pitch: float = st.roof_pitch
	_gable_fill(b, Vector3(0, 0, zc), sw, sd, g, g + wh, pitch, Mat.PLANKS)
	b.tint = SLATE if siege else st.roof_tint
	_gable(b, Vector3(0, g + wh, zc), -xs - 0.1, xs + 0.1, sd, pitch, 0.13, Mat.SHINGLES, Mat.TIMBER, 0.05)
	b.tint = Color.WHITE
	# The workbench out front: a thick top on four legs. (Well clear of the eave: whoever works there is
	# seen, and so is what lies on it.)
	var bz := zf - 0.03
	var bx := -0.2
	var bh := 0.2
	var bw := 0.6
	var bd := 0.15
	b.begin_piece()
	for x: float in [bx - bw * 0.42, bx + bw * 0.42]:
		for z: float in [bz - bd * 0.36, bz + bd * 0.36]:
			b.beam(Vector3(x, 0, z), Vector3(x, bh, z), 0.014, 4, Mat.TIMBER)
	b.box(Vector3(bx, bh, bz), Vector3(bw, 0.035, bd), Mat.PLANKS)
	b.end_piece()
	b.meta["shop"] = Vector2(xs + 0.12, z1 + 0.12)
	# What they make lies on the bench, finished ones by the shop's corner post
	# (CraftSteps, which finds the places to stand at round it).
	# (No store for them: put down round the corner, not before the bench.)
	b.meta["heap"] = Vector3(-w * 0.5 - 0.5, 0, z1 - 0.1)
	b.meta["bench"] = Vector3(bx, bh + 0.04, bz)
	b.meta["stack"] = Vector3(w * 0.5 - 0.08, 0.13, z1 + 0.3)
	b.meta["ready"] = Vector3(-xs - 0.02, g, z1 + 0.05)
	b.attached = true
	# Sawn boards stacked crosswise on two bearers, beside the bench.
	var px := w * 0.5 - 0.2
	var pz := z1 + 0.22
	for z: float in [pz - 0.12, pz + 0.12]:
		b.beam(Vector3(px - 0.16, g + 0.015, z), Vector3(px + 0.16, g + 0.015, z), 0.015, 4, Mat.TIMBER)
	var n: int = st.stacked_boards
	for i in n:
		var y := g + 0.03 + i * 0.019
		var jx := b.rng.randf_range(-0.015, 0.015)
		var jz := b.rng.randf_range(-0.02, 0.02)
		b.box(Vector3(px - 0.06 + jx, y, pz + jz), Vector3(0.085, 0.017, 0.42), Mat.PLANKS)
		b.box(Vector3(px + 0.05 - jx, y, pz - jz), Vector3(0.085, 0.017, 0.42), Mat.PLANKS)
	# A few boards leaning on the shop's side.
	for i in int(st.leaning_boards):
		var z := z0 + 0.08 + i * 0.11 + b.rng.randf_range(-0.02, 0.02)
		b.xf = Transform3D(Basis.from_euler(Vector3(0, 0, -0.28 + b.rng.randf_range(-0.05, 0.05))),
			Vector3(-xs - 0.09, 0.0, z))
		b.box(Vector3(0, 0.25, 0), Vector3(0.017, 0.5, 0.085), Mat.PLANKS)
	b.xf = Transform3D.IDENTITY
	if siege:
		_siege_yard(b, Vector3(xs + 0.07, 0, zc + 0.02), Vector3(w * 0.5 - 0.02, 0, zf - 0.06), Vector3(-w * 0.5 + 0.02, 0, zf - 0.02))
	b.attached = false
	b.footprint = Vector2(w + 0.2, d + 0.15)


## The weapon workshop's yard: a wheel leaning on the shop's side at `wheel`,
## stones heaped at `heap`, a pole at `sign` with the banner.
static func _siege_yard(b: _B, wheel: Vector3, heap: Vector3, sign: Vector3) -> void:
	var save := b.xf
	b.xf = save * Transform3D(Basis(Vector3.BACK, 0.22), wheel)
	b.beam(Vector3(-0.02, 0.17, 0), Vector3(0.02, 0.17, 0), 0.17, 12, Mat.TIMBER)
	b.beam(Vector3(-0.026, 0.17, 0), Vector3(0.026, 0.17, 0), 0.14, 12, Mat.PLANKS)
	b.beam(Vector3(-0.04, 0.17, 0), Vector3(0.04, 0.17, 0), 0.035, 6, Mat.METAL)
	b.xf = save
	_lumps(b, heap, 0.12, 0.11, 9, Vector3(0.08, 0.065, 0.07), Mat.STONE)
	_banner(b, _post(b, sign, 1.35, 0.026, 0.02))


## Quarry: a pit going down into the pale rock in uneven rings; on its floor a bed of stone half taken away, where the
## mason breaks the blocks. `rim`: the ground round it, as for the digpit,
## then its outline there (pit_uneven).
## Round it shear legs with a block on their rope at the back, a small reed
## roof over a bench at the back right, squared blocks stacked at the front
## right; attached (it lies on the ground): the trodden rim of stone dust.
static func _quarry(b: _B, rim: PackedFloat32Array) -> void:
	var st: Resource = style("quarry")
	var w: float = st.width
	var r0: float = st.radius
	var n: int = st.sides
	var rings: int = st.rings
	var drop: float = float(st.depth) / rings
	# Dug by hand, no ring like the other: the outline as the ground is cut
	# there (pit_uneven), each ledge here a mere lip, there twice as broad, up
	# and down a little. Only the floor is level, and the ledges by the steps.
	var out := Vector3(-0.72, 0, -0.69).normalized()
	var fits := rim.size() == n * 2
	var shape := RandomNumberGenerator.new()
	shape.seed = hash(rim)
	var edge: Array[PackedFloat32Array] = [] # per ring: its wall's distance from the middle
	var level: Array[PackedFloat32Array] = [] # per ring: its ledge's height
	for k in rings:
		var p1 := shape.randf() * TAU
		var p2 := shape.randf() * TAU
		var rr := PackedFloat32Array()
		var yy := PackedFloat32Array()
		for i in n:
			var a := TAU * i / n
			var top := r0 * (rim[n + i] if fits else pit_uneven(a, 1.0))
			var by_steps := smoothstep(0.75, 0.97, Vector2(cos(a), sin(a)).dot(Vector2(out.x, out.z)))
			var wave := (sin(a * 2.0 + p1) * 0.6 + sin(a * 3.0 + p2) * 0.4) * (1.0 - by_steps)
			var in_ := (r0 - float(st.ledge) * (rings - 1)) * (1.0 + 0.1 * sin(a * 3.0 + p2) + 0.05 * sin(a * 5.0 + p1))
			var share := float(k) / maxi(rings - 1, 1)
			if k > 0 and k < rings - 1:
				share = clampf(share + wave * 0.36 + shape.randf_range(-0.05, 0.05), 0.12, 0.88)
			rr.append(lerpf(top, in_, share))
			yy.append(-drop * (k + 1) + (0.0 if k == rings - 1 else wave * 0.05 + shape.randf_range(-0.012, 0.012)))
		edge.append(rr)
		level.append(yy)
	var around := func(of: PackedFloat32Array, dir: Vector3) -> float:
		var f := fposmod(atan2(dir.z, dir.x) / TAU, 1.0) * n
		return lerpf(of[int(f) % n], of[(int(f) + 1) % n], f - floorf(f))
	# (One piece, the last: a site shows nothing of what lies under the ground.)
	b.stage = STAGE_DETAILS
	b.begin_piece()
	for k in rings:
		for i in n:
			var j := (i + 1) % n
			var d0 := Vector3(cos(TAU * i / n), 0, sin(TAU * i / n))
			var d1 := Vector3(cos(TAU * j / n), 0, sin(TAU * j / n))
			var t0: float = level[k - 1][i] if k > 0 else (rim[i] if fits else 0.0) + 0.02
			var t1: float = level[k - 1][j] if k > 0 else (rim[j] if fits else 0.0) + 0.02
			var y0 := level[k][i]
			var y1 := level[k][j]
			var a0 := d0 * edge[k][i]
			var a1 := d1 * edge[k][j]
			var seg := TAU * r0 / n
			b.tint = Color.WHITE * shape.randf_range(0.93, 1.05)
			b.quad([a0 + Vector3(0, y0, 0), a1 + Vector3(0, y1, 0), a1 + Vector3(0, t1, 0), a0 + Vector3(0, t0, 0)],
				[Vector2(seg * i, 0), Vector2(seg * (i + 1), 0), Vector2(seg * (i + 1), t1 - y1), Vector2(seg * i, t0 - y0)],
				Vector3(a1.z - a0.z, 0, a0.x - a1.x).normalized() * -1.0, Vector2(TAU * r0, drop), Mat.ROCK)
			b.tint = Color.WHITE
			var flat := func(p: Vector3) -> Vector2: return Vector2(p.x, p.z) + Vector2.ONE * (r0 + 1.0)
			var last := k == rings - 1
			var q := [a0 + Vector3(0, y0, 0), a1 + Vector3(0, y1, 0),
				Vector3(0, y1, 0) if last else d1 * edge[k + 1][j] + Vector3(0, y1, 0),
				Vector3(0, y0, 0) if last else d0 * edge[k + 1][i] + Vector3(0, y0, 0)]
			b.quad(q, q.map(flat), Vector3.UP, Vector2.ONE * (r0 + 1.0) * 2.0, Mat.ROCK)
	# Broken stone lying about on the ledges and at the foot of the walls.
	for i in 11:
		var dir := Vector3.RIGHT.rotated(Vector3.UP, TAU * (i + shape.randf()) / 11.0)
		if dir.dot(out) > 0.75:
			continue
		var k := shape.randi() % rings
		var size := shape.randf_range(0.06, 0.15)
		b.xf = Transform3D(Basis.from_euler(Vector3(shape.randf_range(-0.35, 0.35), shape.randf() * TAU, shape.randf_range(-0.35, 0.35))),
			dir * (float(around.call(edge[k], dir)) - size * 0.6) + Vector3(0, float(around.call(level[k], dir)) - size * 0.12, 0))
		b.box(Vector3.ZERO, Vector3(size, size * shape.randf_range(0.5, 0.8), size * shape.randf_range(0.6, 0.9)), Mat.ROCK)
	b.xf = Transform3D.IDENTITY
	# The bed on the floor, one end taken off in blocks already.
	var fl := -float(st.depth)
	_block(b, -0.3, 0.14, -0.22, 0.08, fl, fl + BED, Color.WHITE, Color.WHITE, Mat.ROCK)
	b.xf = Transform3D(Basis(Vector3.UP, 0.35), Vector3(0.36, fl, -0.14))
	b.box(Vector3.ZERO, BLOCK, Mat.ROCK)
	b.xf = Transform3D.IDENTITY
	# Steps down, ledge by ledge, at the back left.
	var via: Array[Vector3] = [out * (float(around.call(edge[0], out)) - 0.03) + Vector3(0, 0.05, 0)]
	for k in rings:
		var r: float = around.call(edge[k], out)
		var y: float = around.call(level[k], out)
		var above: float = around.call(level[k - 1], out) if k > 0 else 0.0
		var rise := (above - y) * 0.5
		var step := out * (r - 0.075) + Vector3(0, y, 0)
		b.xf = Transform3D(Basis(Vector3.UP, atan2(out.x, out.z)), step)
		b.box(Vector3.ZERO, Vector3(0.3, rise, 0.15), Mat.ROCK)
		b.xf = Transform3D.IDENTITY
		via.append(step + Vector3(0, rise, 0))
		via.append(step - out * 0.12)
		if k < rings - 1:
			via.append(out * float(around.call(edge[k + 1], out)) + Vector3(0, y, 0))
	b.end_piece()
	b.stage = -1
	b.attached = true
	_dust_ring(b, r0, w * 0.5 + 0.22, func(a: float) -> float:
		return around.call(edge[0], Vector3(cos(a), 0, sin(a))) - 0.02)
	b.attached = false # (what stands there goes up with the site)
	# The shelter beside it.
	var sw: float = st.shelter_width
	var sh: float = st.shelter_height
	var sdp := 0.32
	var sx := w * 0.5 - sw * 0.5 - 0.02
	var sz := -w * 0.5 + 0.02 + sdp * 0.5
	for x: float in [sx - sw * 0.5, sx + sw * 0.5]:
		for z: float in [sz - sdp * 0.5, sz + sdp * 0.5]:
			_post(b, Vector3(x, 0, z), sh, 0.022, 0.008)
	var pitch := deg_to_rad(38.0)
	_gable(b, Vector3(sx, sh, sz), -sw * 0.5 - 0.07, sw * 0.5 + 0.07, sdp, pitch, 0.07, Mat.THATCH, Mat.THATCH, 0.07)
	for e: float in [-1.0, 1.0]:
		_horns(b, Vector3(sx, sh, sz), (sw * 0.5 + 0.09) * e, sdp, pitch, 0.3, 0.32, 0.018)
	b.box(Vector3(sx, 0.0, sz), Vector3(0.17, 0.12, 0.12), Mat.ROCK)
	if st.shear_legs:
		# Leaning out over the edge from the back, a rope back to a stake.
		var away := Vector3(0.16, 0, -0.99).normalized()
		var along := Vector3(away.z, 0, -away.x)
		var apex := away * (r0 - 0.4) + Vector3(0, 0.92, 0)
		for s: float in [-1.0, 1.0]:
			var foot := away * (r0 + 0.17) + along * 0.24 * s
			b.beam(foot, apex + (apex - foot).normalized() * 0.09, 0.03, 4, Mat.PLANKS, Mat.LOG_END)
		b.beam(apex, away * (r0 + 0.4) + Vector3(0, 0.02, 0), 0.01, 3, Mat.DARK)
		var hang := Vector3(apex.x, 0.2, apex.z)
		b.beam(apex, hang, 0.01, 3, Mat.DARK)
		b.xf = Transform3D(Basis(Vector3.UP, 0.3), hang + Vector3(0, -BLOCK.y, 0))
		b.box(Vector3.ZERO, BLOCK, Mat.ROCK)
		b.xf = Transform3D.IDENTITY
	# Squared blocks stacked in the front corner.
	var bx := w * 0.5 - 0.3
	var bz := w * 0.5 - 0.1
	var k := 0
	for row in 3:
		for i in 3 - row:
			if k >= int(st.stacked_blocks):
				break
			k += 1
			b.xf = Transform3D(Basis(Vector3.UP, b.rng.randf_range(-0.07, 0.07)),
				Vector3(bx + (i - (2 - row) * 0.5) * (BLOCK.x + 0.012), 0.02 + row * BLOCK.y, bz + b.rng.randf_range(-0.012, 0.012)))
			b.box(Vector3.ZERO, BLOCK, Mat.ROCK)
	b.xf = Transform3D.IDENTITY
	b.footprint = Vector2(w + 0.2, w + 0.2)
	# (The bed to break, and the way down to it: Villagers.)
	b.meta["pit"] = {"floor": Vector3(0, fl, 0), "via": via, "bank": out * (float(around.call(edge[0], out)) + 0.18) + Vector3(0, 0.02, 0)}
	b.meta["yard"] = {"cut0": Vector3(-0.2, fl + BED, 0.0), "cut1": Vector3(0.05, fl + BED, 0.0)}


## A squared block of stone (the quarry's).
const BLOCK := Vector3(0.2, 0.12, 0.14)
## How high the bed of stone in the quarry's pit stands.
const BED := 0.19


## Trodden ground of stone dust round a pit `r0` wide, from its edge (`from`:
## the distance at an angle) out to about `r1`
## (Village._drape lays it on the ground).
static func _dust_ring(b: _B, r0: float, r1: float, from: Callable) -> void:
	b.begin_piece()
	var n := 36
	var rings := 3
	var rim := PackedFloat32Array()
	for i in n:
		rim.append(b.rng.randf_range(0.6, 1.1))
	var at := func(r: int, i: int) -> Vector3:
		var a := TAU * (i % n) / n
		return Vector3(cos(a), 0.0, sin(a)) * lerpf(from.call(a), lerpf(r0, r1, rim[i % n]), float(r) / rings) + Vector3(0, 0.03, 0)
	# (The shader thins it out by the distance from the middle, from about
	# two thirds of this on: a little by the pit, mostly at r1.)
	var half := r0 * 1.45
	var uv := func(p: Vector3) -> Vector2:
		return Vector2(p.x + half + 1.0, p.z + half + 1.0)
	for r in rings:
		for i in n:
			var q := [at.call(r, i), at.call(r + 1, i), at.call(r + 1, i + 1), at.call(r, i + 1)]
			b.quad(q, q.map(uv), Vector3.UP, Vector2.ONE * half * 2.0, Mat.DUST)
	b.end_piece()


## Boatyard: a reed-boat yard standing in its own shallow slip of water.
## A U of plank piers on lashed posts round the open slip: the left arm
## carries a long open shed under a thatched gable (posts, a reed screen at
## the back, a workbench, a lantern, baskets, a coil of rope on a post) and
## goes on as a narrow gangway out to the front; the right arm holds piles of
## reed bundles, a mallet, a sickle and a sawhorse; the back pier runs along
## the bank. In the slip lashed post-and-crossbar trestles, for the hull being
## built (CraftSteps shows it). Behind: a strip of trodden bank with a bench, a rack of reed
## bundles and coiled rope; the water, lily pads, reeds round the rim. All in
## the base shape, nothing attached: attached parts are draped onto the
## terrain, and the slip's water must stay level with the decks (Village
## seats the yard at the highest ground under it; an earthen base and long
## posts reach down where the bank falls away).
static func _boatyard(b: _B) -> void:
	var st: Resource = style("boatyard")
	var dh: float = st.deck_height
	var aw: float = st.shed_width
	var rw: float = st.arm_width
	var bay: float = st.build_bay
	var fw: float = st.finger_width
	var ew: float = st.berth_width
	var bp := 0.14 # back pier, across
	var w := aw + bay + fw + ew + rw
	var d := float(st.bank_depth) + bp + float(st.berth_length) + float(st.gangway_length)
	var x0 := -w * 0.5
	var x1 := w * 0.5
	var zb := -d * 0.5
	var zf := d * 0.5
	var zl := zb + float(st.bank_depth) # the bank's edge: water from here
	var zg := zf - float(st.gangway_length) # the arms' front ends: the slip's mouth
	var zr := zg # the right arm's front end
	var zi := zl - 0.04 + bp # the slip's inner end (the back pier's water side)
	# Across: the shed arm, the building bay (the hull on its trestles), the
	# finger pier, the berth (finished boats), the right arm.
	var bx0 := x0 + aw
	var fx0 := bx0 + bay
	var ex0 := fx0 + fw
	var ex1 := ex0 + ew
	var top := dh # deck top
	# Drawn with the bank at -z, then turned round: the bank (and the door)
	# at +z on the shore, the slip and piers out over the water at -z.
	var base := Transform3D(Basis(Vector3.UP, PI), Vector3.ZERO)
	b.xf = base
	# The bank's earthen base: Village seats the yard at the bank's height
	# (_yard_spot, _place); its muddy sides reach down where the ground falls
	# away toward the water.
	b.stage = 0
	_mud_base(b, Vector3(0, -0.012, (zb + zl) * 0.5 + 0.02), w * 0.5 + 0.08, (zl - zb) * 0.5 + 0.07, YARD_SINK)
	# The bank: trodden earth.
	b.tint = Color(0.95, 0.9, 0.84)
	_patch(b, Vector3(0, 0.003, (zb + zl) * 0.5 + 0.03), w * 0.5 + 0.05, (zl - zb) * 0.5 + 0.09, 14, 4.0, Mat.SOIL)
	b.tint = Color.WHITE
	b.stage = -1
	# The piers: decks of planks on posts standing in the water, lashed.
	var lx := x0 + aw * 0.5 # left arm's middle
	var rx := x1 - rw * 0.5
	_deck(b, Vector3(lx, top, (zl - 0.04 + zg) * 0.5), Vector2(aw, zg - zl + 0.04), 0.45)
	_deck(b, Vector3(rx, top - 0.01, (zl - 0.04 + zr) * 0.5), Vector2(rw, zr - zl + 0.04), 0.45)
	_deck(b, Vector3((x0 + aw + x1 - rw) * 0.5, top - 0.005, zl - 0.04 + bp * 0.5), Vector2(x1 - rw - x0 - aw + 0.02, bp), 0.5)
	# The finger pier between the bays, a little short of the mouth.
	var fz1 := zg - 0.18
	_deck(b, Vector3(fx0 + fw * 0.5, top - 0.015, (zi - 0.02 + fz1) * 0.5), Vector2(fw, fz1 - zi + 0.02), 0.5)
	# The gangway: narrower, a step lower, out to the front.
	var gx := lx - 0.03
	var gw := 0.2
	if zf - zg > 0.05:
		_deck(b, Vector3(gx, top - 0.025, (zg + zf) * 0.5 + 0.01), Vector2(gw, zf - zg + 0.02), 0.26)
		for s: float in [-1.0, 1.0]:
			_lashed_post(b, Vector3(gx + s * (gw * 0.5 + 0.015), -YARD_SINK, zf - 0.02), top + 0.1 + YARD_SINK, 0.022)
	# Mooring posts at the arms' ends, up past the decks.
	for p: Vector3 in [Vector3(ex1 - 0.01, 0, zr - 0.01), Vector3(x1 + 0.01, 0, zr - 0.01),
			Vector3(fx0 - 0.01, 0, fz1 - 0.01), Vector3(ex0 + 0.01, 0, fz1 - 0.01),
			Vector3(bx0 + 0.01, 0, zg - 0.01), Vector3(ex1 - 0.01, 0, (zi + zr) * 0.5)]:
		_lashed_post(b, p + Vector3(0, -YARD_SINK, 0), top + 0.12 + YARD_SINK + b.rng.randf_range(-0.02, 0.03), 0.024)
	# --- The shed down the left arm ---
	var ph: float = st.post_height
	var s0 := zl + 0.01 # shed's back
	var s1 := minf(zg - 0.17, s0 + float(st.shed_length)) # shed's front
	var sl := s1 - s0
	var sm := (s0 + s1) * 0.5
	var pxo := x0 + 0.04 # outer posts
	var pxi := x0 + aw - 0.04 # slip side
	var rows := maxi(2, roundi(sl / 0.3))
	for i in rows + 1:
		var z := lerpf(s0 + 0.02, s1 - 0.02, float(i) / rows)
		for x: float in [pxo, pxi]:
			_lashed_post(b, Vector3(x, top, z), ph, 0.022, 0.012)
	# Eave plates along both sides.
	for x: float in [pxo, pxi]:
		b.beam(Vector3(x, top + ph - 0.01, s0 - 0.04), Vector3(x, top + ph - 0.01, s1 + 0.04), 0.016, 4, Mat.TIMBER, Mat.LOG_END)
	# A reed screen across the back, a low one down the outer side.
	b.tint = Color(0.92, 0.84, 0.66)
	_sheet(b, Vector3(lx, top, s0 + 0.005), Vector3.RIGHT, Vector3.BACK, aw - 0.06, ph * 0.9, Mat.WATTLE)
	_sheet(b, Vector3(pxo + 0.008, top, sm - sl * 0.15), Vector3.BACK, Vector3.RIGHT, sl * 0.6, ph * 0.42, Mat.WATTLE)
	b.tint = Color.WHITE
	# The roof: a long thatched gable along the arm, ridge pole and horns.
	var pitch := deg_to_rad(float(st.roof_pitch))
	b.xf = base * Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3(lx, 0, sm))
	var ry := _gable(b, Vector3(0, top + ph, 0), -sl * 0.5 - 0.08, sl * 0.5 + 0.08, aw - 0.04, pitch, 0.1,
		Mat.THATCH, Mat.THATCH, 0.07)
	b.beam(Vector3(-sl * 0.5 - 0.12, ry + 0.012, 0), Vector3(sl * 0.5 + 0.12, ry + 0.012, 0), 0.02, 5, Mat.TIMBER, Mat.LOG_END)
	for e: float in [-1.0, 1.0]:
		_horns(b, Vector3(0, top + ph, 0), (sl * 0.5 + 0.1) * e, aw - 0.04, pitch, 0.25, 0.3, 0.016)
	b.xf = base
	# Under it: a workbench along the outer side with a board and a knife.
	var wz := sm + sl * 0.12
	var wx := pxo + 0.1
	b.begin_piece()
	for z: float in [wz - 0.13, wz + 0.13]:
		for x: float in [wx - 0.045, wx + 0.045]:
			b.beam(Vector3(x, top, z), Vector3(x, top + 0.15, z), 0.009, 4, Mat.TIMBER)
	b.box(Vector3(wx, top + 0.15, wz), Vector3(0.13, 0.025, 0.34), Mat.PLANKS)
	b.end_piece()
	b.box(Vector3(wx + 0.01, top + 0.175, wz + 0.05), Vector3(0.06, 0.01, 0.13), Mat.BOARD)
	b.box(Vector3(wx - 0.02, top + 0.175, wz - 0.08), Vector3(0.012, 0.01, 0.07), Mat.METAL)
	# A stool at the back, baskets by the slip side, rope on a post.
	b.prism(Vector3(pxi - 0.07, top, s0 + 0.12), 0.035, 0.1, 6, Mat.LOGS_H)
	_basket(b, Vector3(pxi - 0.06, top, s1 - 0.08), 0.05, 0.06, Color(0.72, 0.6, 0.42))
	_basket(b, Vector3(pxi - 0.1, top, wz - 0.22), 0.04, 0.05, Color(0.8, 0.86, 0.9))
	b.tint = BURLAP
	b.beam(Vector3(pxo + 0.02, top + ph * 0.62, s0 + sl * 0.3 - 0.01), Vector3(pxo + 0.04, top + ph * 0.62, s0 + sl * 0.3 - 0.01),
		0.04, 8, Mat.CLOTH)
	b.tint = Color.WHITE
	# The lantern hangs under the eave on the slip side.
	_lantern(b, Vector3(pxi - 0.02, top + ph - 0.22, sm - sl * 0.08))
	# Bundles of reed stood against the back screen.
	for i in 3:
		_bundle(b, Vector3(x0 + 0.1 + i * 0.08, top, s0 + 0.05), 0.03, b.rng.randf_range(0.26, 0.32))
	# The open front of the arm: a coil of rope, a bucket of pitch.
	_rope_coil(b, Vector3(lx + 0.04, top, (s1 + zg) * 0.5 + 0.02), 0.055)
	# --- The right arm: reed piles and tools ---
	var rt := top - 0.01
	var pile_l := minf((zr - zl) * 0.46, 0.5)
	_reed_pile(b, Vector3(rx, rt, zl + 0.04 + pile_l * 0.5), pile_l, 0.045, 3)
	_reed_pile(b, Vector3(rx + 0.02, rt, zl + 0.16 + pile_l * 1.4), pile_l * 0.8, 0.042, 2)
	# A tall bundle stood up at the back corner.
	for i in 2:
		_bundle(b, Vector3(x1 - 0.05 - i * 0.07, rt, zl + 0.01), 0.032, 0.38 - i * 0.06)
	# Tools at the front: a mallet, a little sawhorse, a basket.
	var tz := zr - 0.1
	b.beam(Vector3(rx - 0.07, rt + 0.012, tz - 0.06), Vector3(rx + 0.0, rt + 0.012, tz + 0.04), 0.008, 4, Mat.TIMBER)
	b.beam(Vector3(rx - 0.11, rt + 0.03, tz - 0.05), Vector3(rx - 0.04, rt + 0.03, tz - 0.1), 0.028, 6, Mat.LOGS_H, Mat.LOG_END)
	var hz := zr - 0.33
	b.begin_piece()
	for z: float in [hz - 0.07, hz + 0.07]:
		b.beam(Vector3(rx - 0.05, rt, z), Vector3(rx, rt + 0.11, z), 0.008, 4, Mat.TIMBER)
		b.beam(Vector3(rx + 0.05, rt, z), Vector3(rx, rt + 0.11, z), 0.008, 4, Mat.TIMBER)
	b.beam(Vector3(rx, rt + 0.125, hz - 0.12), Vector3(rx, rt + 0.125, hz + 0.12), 0.02, 5, Mat.LOGS_H, Mat.LOG_END)
	b.end_piece()
	_basket(b, Vector3(rx + 0.07, rt, hz + 0.16), 0.045, 0.05, Color(0.85, 0.75, 0.5))
	# --- The slip: the reed hull on its trestles ---
	var cx := (bx0 + fx0) * 0.5
	var hl: float = st.hull_length
	var hb: float = st.hull_beam
	var cz := zi + 0.12 + hl * 0.5
	var ky := top + 0.02 # the hull's bottom: over the decks (a big boat is wider than the bay)
	for f: float in [-0.34, 0.0, 0.34]:
		var z := cz + hl * f
		var hw := hb * 0.5 + 0.035
		for s: float in [-1.0, 1.0]:
			_post(b, Vector3(cx + hw * s, -YARD_SINK, z), ky + YARD_SINK + b.rng.randf_range(-0.01, 0.02), 0.018, 0.008)
		b.beam(Vector3(cx - hw - 0.03, ky - 0.012, z), Vector3(cx + hw + 0.03, ky - 0.012, z), 0.012, 4, Mat.TIMBER)
	b.rng.randf() # (the hull that lay here: the reeds below stay where they were)
	# The stocks, as placed: where the hull's stern lies and the bay's mouth
	# (CraftSteps shows it growing there), and the boatwright's places round it:
	# along the finger pier, by its stern to push it out.
	b.meta["stocks"] = {"inner": base * Vector3(cx, ky, zi + 0.02), "mouth": base * Vector3(cx, ky, zg)}
	var py := top - 0.015
	var px := fx0 + fw * 0.62
	var pier := {"bank": base * Vector3(px, 0.0, zl - 0.1), "via": [base * Vector3(px, py, zl + bp * 0.5)]}
	var craft := {}
	for spot: Array in [["keel", 0.35], ["ribs", 0.62], ["wall", 0.88], ["seal", 0.6], ["mate", 1.2]]:
		var z: float = zi + float(spot[1])
		craft[spot[0]] = {"at": base * Vector3(px, py, z), "face": base * Vector3(cx, py, z)}.merged(pier)
	craft["push"] = {"at": base * Vector3(fx0 + fw * 0.3, py, zi + 0.3), "face": base * Vector3(fx0 + fw * 0.3, py, zg)}.merged(pier)
	b.meta["craft"] = craft
	# --- The bank behind ---
	# A log bench at the left, coiled rope, a rack of reed bundles at the right.
	var bz := zb + 0.12
	b.begin_piece()
	for x: float in [x0 + 0.12, x0 + 0.34]:
		b.prism(Vector3(x, 0, bz), 0.03, 0.07, 6, Mat.LOGS_H)
	b.beam(Vector3(x0 + 0.06, 0.09, bz), Vector3(x0 + 0.4, 0.09, bz), 0.028, 6, Mat.LOGS_H, Mat.LOG_END)
	b.end_piece()
	_rope_coil(b, Vector3(x0 + 0.52, 0, bz + 0.02), 0.06)
	var kx0 := x1 - 0.58
	var kx1 := x1 - 0.12
	var kz := zb + 0.13
	for x: float in [kx0, kx1]:
		for s: float in [-1.0, 1.0]:
			b.beam(Vector3(x, 0, kz + 0.09 * s), Vector3(x, 0.27, kz - 0.03 * s), 0.012, 4, Mat.TIMBER)
	for i in 4:
		var y := 0.2 + (0.04 if i == 3 else 0.0)
		var z := kz - 0.06 + (i % 3) * 0.055 + (0.03 if i == 3 else 0.0)
		_lying_bundle(b, Vector3(kx0 - 0.08, y, z), Vector3(kx1 + 0.08, y, z), 0.03)
	# Reeds round the rim, standing up out of the water below the decks (the
	# slip is the lake itself).
	var wzc := (zl - 0.06 + zf - 0.03) * 0.5
	var wrx := w * 0.5 + 0.08
	var wrz := (zf - 0.03 - zl + 0.06) * 0.5
	for i in int(st.reeds):
		# Round the rim, mostly at the sides and front corners, none in the gangway.
		var a := b.rng.randf() * TAU
		var ca := cos(a)
		var sa := sin(a)
		var k := pow(pow(absf(ca), 3.6) + pow(absf(sa), 3.6), -1.0 / 3.6) * b.rng.randf_range(0.94, 1.08)
		var p := Vector3(ca * wrx * k, 0.0, wzc + sa * wrz * k)
		if absf(p.x - gx) < gw and p.z > zg - 0.05:
			continue
		if p.z < zl - 0.02:
			continue # (the bank keeps its own things)
		_reed_tuft(b, p + Vector3(0, -0.25, 0), b.rng.randf_range(0.18, 0.32) + 0.25)
	b.xf = Transform3D.IDENTITY
	b.footprint = Vector2(w + 0.16, d + 0.06)
	# For Village's shore search (turned round, as placed): the bank's middle
	# (+z) and depth, and the far end of the piers out over the water (-z).
	b.meta["shore"] = Vector3(-((zb + zl) * 0.5), zl - zb, -zf)
	# The berth for finished boats (Boats), as placed: its middle line x, its
	# inner end z (by the back pier), its mouth z, its width; the decks along
	# it (finger pier, right arm) at the yard's floor + "deck" high.
	b.meta["berth"] = Vector4(-(ex0 + ex1) * 0.5, -zi, -zr, ew)
	b.meta["deck"] = dh
	# The water between the piers, as placed (YardSlip digs it where the yard
	# stands on a bank): x from and to (both bays), inner end z, mouth z.
	b.meta["basin"] = Vector4(-ex1, -bx0, -zi, -zg)


## How far the boatyard's base, posts and stilts reach below its floor
## (model units): Village seats it at the highest ground under it, the bank
## may fall away this much toward the water.
const YARD_SINK := 0.6


## A flat-topped block of mud (a round-cornered rectangle, rx x rz, top at
## c.y) with sides `depth` deep: a yard's base that meets a falling bank.
static func _mud_base(b: _B, c: Vector3, rx: float, rz: float, depth: float) -> void:
	b.begin_piece()
	var n := 28
	var sq := 4.0
	var ring: Array[Vector3] = []
	for i in n:
		var a := TAU * i / n
		var ca := cos(a)
		var sa := sin(a)
		var k := pow(pow(absf(ca), sq) + pow(absf(sa), sq), -1.0 / sq) * (1.0 + 0.03 * sin(a * 5.0 + 1.3))
		ring.append(c + Vector3(ca * rx * k, 0, sa * rz * k))
	var size := Vector2(rx * 2.0, rz * 2.0)
	var uc := Vector2(rx, rz)
	b.tint = Color(0.72, 0.68, 0.64) # wet
	for i in n:
		var p0 := ring[i]
		var p1 := ring[(i + 1) % n]
		b.tri(c, p0, p1, uc, uc + Vector2(p0.x - c.x, p0.z - c.z), uc + Vector2(p1.x - c.x, p1.z - c.z),
			Vector3.UP, size, Mat.SOIL)
		var down := Vector3(0, -depth, 0)
		var l := p0.distance_to(p1)
		var nn := Vector3(p1.z - p0.z, 0, -(p1.x - p0.x)).normalized()
		if nn.dot(Vector3((p0.x + p1.x) * 0.5 - c.x, 0, (p0.z + p1.z) * 0.5 - c.z)) < 0.0:
			nn = -nn
		b.quad([p0 + down, p1 + down, p1, p0], [Vector2(0, 0), Vector2(l, 0), Vector2(l, depth), Vector2(0, depth)],
			nn, Vector2(l, depth), Mat.SOIL)
	b.tint = Color.WHITE
	b.end_piece()


## A plank deck `size` (x, z) with its top at `c.y`, on rows of posts down to
## the water (and the ground below it) every `step` or so along its longer side.
static func _deck(b: _B, c: Vector3, size: Vector2, step: float) -> void:
	b.box(Vector3(c.x, c.y - 0.035, c.z), Vector3(size.x, 0.035, size.y), Mat.PLANKS)
	var along_z := size.y >= size.x
	var l := size.y if along_z else size.x
	var n := maxi(1, roundi(l / step))
	for i in n + 1:
		var t := lerpf(-l * 0.5 + 0.03, l * 0.5 - 0.03, float(i) / n)
		for s: float in [-1.0, 1.0]:
			var p := Vector3(c.x + t, 0, c.z + s * (size.y * 0.5 - 0.02)) if not along_z \
				else Vector3(c.x + s * (size.x * 0.5 - 0.02), 0, c.z + t)
			_post(b, p + Vector3(0, -YARD_SINK, 0), c.y - 0.03 + YARD_SINK, 0.022, 0.01)


## A post with a rope lashing round it near the top. Returns its top.
static func _lashed_post(b: _B, base: Vector3, h: float, r: float, lean := 0.015) -> Vector3:
	var t := _post(b, base, h, r, lean)
	var dir := (t - base).normalized()
	b.tint = BURLAP
	b.beam(t - dir * 0.045, t - dir * 0.02, r * 1.3, 5, Mat.CLOTH)
	b.tint = Color.WHITE
	return t


## A coil of rope lying flat.
static func _rope_coil(b: _B, at: Vector3, r: float) -> void:
	b.begin_piece()
	b.tint = BURLAP
	b.frustum(at, r, r * 0.9, 0.028, 9, Mat.CLOTH)
	b.tint = Color.WHITE
	b.prism(at + Vector3(0, 0.002, 0), r * 0.45, 0.028, 7, Mat.DARK)
	b.end_piece()


## A bundle of cut reed lying from a to e, tied near both ends.
static func _lying_bundle(b: _B, a: Vector3, e: Vector3, r: float) -> void:
	b.begin_piece()
	b.beam(a, e, r, 6, Mat.THATCH, Mat.THATCH)
	var dir := (e - a).normalized()
	for f: float in [0.22, 0.78]:
		var m := a.lerp(e, f)
		b.beam(m - dir * 0.012, m + dir * 0.012, r * 1.15, 6, Mat.TIMBER)
	b.end_piece()


## A pile of reed bundles lying along Z on `at` (its bottom middle): `rows`
## rows, each one bundle fewer than the one below.
static func _reed_pile(b: _B, at: Vector3, length: float, r: float, rows: int) -> void:
	for row in rows:
		var n := rows - row
		for i in n:
			var x := (float(i) - (n - 1) * 0.5) * r * 2.05
			var y := r + row * r * 1.75
			var j := b.rng.randf_range(-0.03, 0.03)
			_lying_bundle(b, at + Vector3(x, y, j - length * 0.5), at + Vector3(x, y, j + length * 0.5), r)


## A clump of green reeds: thin blades fanning out from the water.
static func _reed_tuft(b: _B, at: Vector3, h: float) -> void:
	b.begin_piece()
	var n := b.rng.randi_range(3, 5)
	for i in n:
		var a := b.rng.randf() * TAU
		var lean := b.rng.randf_range(0.02, 0.07)
		var top := at + Vector3(cos(a) * lean, h * b.rng.randf_range(0.7, 1.05), sin(a) * lean)
		b.tint = Color(0.6, 0.78, 0.42).lerp(Color(0.9, 0.82, 0.5), b.rng.randf() * 0.6)
		b.beam(at + Vector3(0, 0.01, 0), top, 0.01, 3, Mat.TURF)
		if i == 0 and b.rng.randf() < 0.6:
			var dir := (top - at).normalized()
			b.tint = Color.WHITE
			b.beam(top - dir * 0.07, top - dir * 0.01, 0.016, 4, Mat.TIMBER) # a cattail head
	b.tint = Color.WHITE
	b.end_piece()


## A reed boat along Z (bow toward +Z), the middle of its bottom at `at`: `l`
## long, `bw` across, `h` deep amidships. Two fat side bundles sweep up into
## bound, splayed tips at both ends, a bottom bundle between them, rope
## bands round them, slats across inside.
static func _reed_hull(b: _B, at: Vector3, l: float, bw: float, h: float) -> void:
	var n := 12
	var r0 := minf(h * 0.5, bw * 0.27)
	var pts: Array[Vector3] = [] # side bundle's middle line (side +x)
	var rad: Array[float] = []
	for i in n + 1:
		var e := lerpf(-1.0, 1.0, float(i) / n)
		var a := absf(e)
		var r := r0 * (1.0 - 0.62 * a * a)
		var hw := bw * 0.5 * sqrt(maxf(1.0 - pow(a, 2.4), 0.0))
		var up := h * 1.25 * pow(maxf(a - 0.45, 0.0) / 0.55, 2.0)
		pts.append(at + Vector3(maxf(hw - r, 0.0), h - r + up, e * l * 0.5 * (1.0 - 0.06 * up / h)))
		rad.append(r)
	# The bottom bundle.
	b.begin_piece()
	var rb := r0 * 0.72
	for i in range(2, n - 1):
		var p0 := pts[i - 1]
		var p1 := pts[i]
		var y0 := at.y + (p0.y - at.y - h + rad[i - 1]) * 0.8 + rb * 0.85
		var y1 := at.y + (p1.y - at.y - h + rad[i]) * 0.8 + rb * 0.85
		b.beam(Vector3(at.x, y0, p0.z * 0.96), Vector3(at.x, y1, p1.z * 0.96), rb * (rad[i] / r0), 6, Mat.THATCH, Mat.THATCH)
	b.end_piece()
	# Slats across inside, on the bottom bundle.
	b.tint = Color(0.8, 0.74, 0.66)
	for k in 4:
		var i := 3 + k * 2
		var x := pts[i].x
		b.box(at + Vector3(0, rb * 1.7, pts[i].z - at.z), Vector3(x * 2.0, 0.012, 0.035), Mat.PLANKS)
	b.tint = Color.WHITE
	for s: float in [-1.0, 1.0]:
		var m := Vector3(s, 1, 1)
		b.begin_piece()
		for i in n:
			b.beam((pts[i] - at) * m + at, (pts[i + 1] - at) * m + at, (rad[i] + rad[i + 1]) * 0.5, 6, Mat.THATCH, Mat.THATCH)
		b.end_piece()
		# Rope bands round the bundle.
		b.begin_piece()
		for i in [2, 5, 7, 10]:
			var p := (pts[i] - at) * m + at
			var dir := ((pts[i + 1] - pts[i - 1]) * m).normalized()
			b.beam(p - dir * 0.008, p + dir * 0.008, rad[i] * 1.12, 6, Mat.TIMBER)
		b.end_piece()
	# The tips: bound, then splayed like a brush.
	for t: int in [0, n]:
		var tip := pts[t]
		var inward := pts[1] if t == 0 else pts[n - 1]
		var dir := (tip - inward).normalized()
		b.begin_piece()
		b.beam(tip - dir * 0.01, tip + dir * 0.012, rad[t] * 1.3, 6, Mat.TIMBER)
		for k in 5:
			var a := TAU * k / 5.0
			var side := dir.cross(Vector3.RIGHT).normalized()
			var spread := (Vector3.RIGHT * cos(a) + side * sin(a)) * 0.022
			b.beam(tip, tip + dir * 0.06 + spread + Vector3(0, 0.012, 0), 0.008, 3, Mat.THATCH)
		b.end_piece()


## Digpit: a round hole dug into the ground (the terrain is cut away above
## it, see Village): soil walls braced with planks at the top, a ring of
## logs around the rim, a ledge half way down, a puddle on the floor. `rim`:
## the ground height around the pit (one per side, model units relative
## to the base; empty = flat), so the walls meet the ground on slopes.
## Attached: a ladder down, a windlass over the pit with rope and bucket.
static func _digpit(b: _B, rim: PackedFloat32Array) -> void:
	var st: Resource = style("digpit")
	var r: float = st.radius
	var fl: float = -st.depth
	var n: int = st.sides
	var tops := PackedFloat32Array()
	for i in n:
		tops.append((rim[i] if rim.size() == n else 0.0) + 0.015)
	var seg := TAU * r / n
	var sy := -0.17 # planks from here up to the rim
	var ledge := fl + minf(0.2, st.depth * 0.45)
	for i in n:
		var a0 := TAU * i / n
		var a1 := TAU * (i + 1) / n
		var d0 := Vector3(cos(a0), 0, sin(a0))
		var d1 := Vector3(cos(a1), 0, sin(a1))
		var t0: float = tops[i]
		var t1: float = tops[(i + 1) % n]
		var nrm := -((d0 + d1) * 0.5).normalized()
		var u := Vector2(seg * i, 0)
		b.tint = Color(0.82, 0.76, 0.7)
		b.quad([d0 * r + Vector3(0, fl, 0), d1 * r + Vector3(0, fl, 0), d1 * r + Vector3(0, sy, 0), d0 * r + Vector3(0, sy, 0)],
			[u, u + Vector2(seg, 0), u + Vector2(seg, sy - fl), Vector2(u.x, sy - fl)], nrm, Vector2(TAU * r, sy - fl), Mat.SOIL)
		b.tint = Color.WHITE
		b.quad([d0 * r + Vector3(0, sy, 0), d1 * r + Vector3(0, sy, 0), d1 * r + Vector3(0, t1, 0), d0 * r + Vector3(0, t0, 0)],
			[u, u + Vector2(seg, 0), u + Vector2(seg, t1 - sy), Vector2(u.x, t0 - sy)], nrm, Vector2(TAU * r, maxf(t0, t1) - sy), Mat.PLANKS)
		# A ledge along the back half, a step down into the pit.
		var mid := (a0 + a1) * 0.5
		if st.ledge and sin(mid) < -0.25:
			var ri := r - 0.15
			b.tint = Color(0.9, 0.84, 0.78)
			b.quad([d0 * r + Vector3(0, ledge, 0), d1 * r + Vector3(0, ledge, 0), d1 * ri + Vector3(0, ledge, 0), d0 * ri + Vector3(0, ledge, 0)],
				[Vector2(0, 0), Vector2(seg, 0), Vector2(seg, 0.15), Vector2(0, 0.15)], Vector3.UP, Vector2(seg, 0.15), Mat.SOIL)
			b.quad([d0 * ri + Vector3(0, fl, 0), d1 * ri + Vector3(0, fl, 0), d1 * ri + Vector3(0, ledge, 0), d0 * ri + Vector3(0, ledge, 0)],
				[u, u + Vector2(seg, 0), u + Vector2(seg, ledge - fl), Vector2(u.x, ledge - fl)], nrm, Vector2(TAU * r, ledge - fl), Mat.SOIL)
			b.tint = Color.WHITE
		# Logs around the rim.
		b.beam(d0 * (r + 0.035) + Vector3(0, t0 + 0.03, 0), d1 * (r + 0.035) + Vector3(0, t1 + 0.03, 0), 0.032, 5, Mat.LOGS_H, Mat.LOG_END)
	# Floor (darker, damp) with a puddle; bracing posts.
	b.tint = Color(0.62, 0.58, 0.54)
	for i in n:
		var a0 := TAU * i / n
		var a1 := TAU * (i + 1) / n
		var p0 := Vector3(cos(a0) * r, fl, sin(a0) * r)
		var p1 := Vector3(cos(a1) * r, fl, sin(a1) * r)
		b.tri(Vector3(0, fl, 0), p0, p1, Vector2(r, r), Vector2(r + p0.x, r + p0.z), Vector2(r + p1.x, r + p1.z),
			Vector3.UP, Vector2(r * 2.0, r * 2.0), Mat.SOIL)
	b.tint = Color.WHITE
	_water(b, Vector3(0.12, fl, 0.16), 0.2, 0.15, 0)
	for k in 6:
		var a := TAU * (k + 0.5) / 6.0
		var dd := Vector3(cos(a), 0, sin(a)) * (r - 0.03)
		var ti := int(round(a / TAU * n)) % n
		b.beam(dd + Vector3(0, fl, 0), dd + Vector3(0, tops[ti] + 0.07, 0), 0.03, 4, Mat.TIMBER, Mat.LOG_END)
	b.attached = true
	_ladder(b, Vector3(-0.22, fl + 0.01, 0.2), Vector3(-0.3, 0.32, r + 0.1), 0.13)
	var ay := 0.6
	var az := -0.05
	for x: float in [-r - 0.1, r + 0.1]:
		b.beam(Vector3(x, 0, az - 0.26), Vector3(x, ay, az), 0.025, 4, Mat.TIMBER)
		b.beam(Vector3(x, 0, az + 0.26), Vector3(x, ay, az), 0.025, 4, Mat.TIMBER)
	b.beam(Vector3(-r - 0.16, ay, az), Vector3(r + 0.18, ay, az), 0.035, 6, Mat.TIMBER, Mat.LOG_END)
	b.beam(Vector3(r + 0.18, ay, az), Vector3(r + 0.18, ay - 0.12, az + 0.05), 0.014, 4, Mat.TIMBER)
	b.beam(Vector3(0.1, ay, az), Vector3(0.1, fl + 0.3, az), 0.007, 3, Mat.DARK)
	b.frustum(Vector3(0.1, fl + 0.17, az), 0.055, 0.07, 0.12, 7, Mat.PLANKS)
	b.attached = false
	b.footprint = Vector2((r + 0.25) * 2.0, (r + 0.32) * 2.0)
	# (The floor to dig, and the way down by the ladder: Villagers.)
	b.meta["pit"] = {"floor": Vector3(0, fl, 0), "via": [Vector3(-0.28, 0.1, r), Vector3(-0.22, fl, 0.16)], "bank": Vector3(-0.3, 0.02, r + 0.2)}


## Campfire: a ring of rough stones on a patch of ash, a little tipi of
## branches leaning together in the middle (the flames are CentralFire's).
## Goes up stone by stone, then branch by branch.
static func _campfire(b: _B) -> void:
	var st: Resource = style("campfire")
	var r: float = st.radius
	var n: int = st.stones
	b.tint = Color(0.5, 0.46, 0.42)
	b.stage = 0
	b.prism(Vector3(0, 0, 0), r * 0.82, 0.012, 10, Mat.SOIL) # ash
	for i in n:
		var a := TAU * i / n + b.rng.randf_range(-0.12, 0.12)
		var sz := Vector3(b.rng.randf_range(0.11, 0.16), b.rng.randf_range(0.07, 0.11), b.rng.randf_range(0.1, 0.14))
		b.tint = Color.WHITE * b.rng.randf_range(0.82, 1.0)
		b.tint.a = 1.0
		var save := b.xf
		b.xf = b.xf * Transform3D(Basis(Vector3.UP, -a + b.rng.randf_range(-0.3, 0.3)), Vector3(cos(a), 0, sin(a)) * r)
		b.box(Vector3.ZERO, sz, Mat.STONE)
		b.xf = save
	b.tint = Color.WHITE
	b.stage = 2
	var m: int = st.branches
	var l: float = st.branch_length
	for i in m:
		var a := TAU * (i + 0.5) / m + b.rng.randf_range(-0.2, 0.2)
		var foot := Vector3(cos(a), 0, sin(a)) * r * 0.62
		var top := Vector3(cos(a + PI) * 0.03, sqrt(maxf(l * l - (r * 0.62) * (r * 0.62), 0.01)), sin(a + PI) * 0.03)
		b.beam(foot, top, b.rng.randf_range(0.018, 0.026), 5, Mat.LOGS_H, Mat.LOG_END)
	b.stage = -1
	b.footprint = Vector2((r + 0.12) * 2.0, (r + 0.12) * 2.0)


## A bridge's timber yard on the bank (Buildings "bridge": the bridge
## itself is laid over the river once it stands - RoadBoards): two sleepers
## on the ground, fresh planks stacked crosswise on them, a few askew, and
## a post driven in at each end. Goes up sleepers first, then the planks,
## then the posts.
static func _bridge_yard(b: _B) -> void:
	b.stage = 0
	for z: float in [-0.22, 0.22]:
		b.beam(Vector3(-0.42, 0.04, z), Vector3(0.42, 0.04, z), 0.04, 6, Mat.LOGS_H, Mat.LOG_END)
	b.stage = 1
	for k in 5:
		var y := 0.09 + k * 0.035
		var n := 4 - k / 2
		for i in n:
			var x := (i - (n - 1) * 0.5) * 0.17 + b.rng.randf_range(-0.02, 0.02)
			var save := b.xf
			b.xf = b.xf * Transform3D(Basis(Vector3.UP, b.rng.randf_range(-0.08, 0.08)), Vector3(x, y, 0))
			b.tint = Color.WHITE * b.rng.randf_range(0.85, 1.05)
			b.tint.a = 1.0
			b.box(Vector3.ZERO, Vector3(0.15, 0.03, 0.62 + b.rng.randf_range(-0.04, 0.06)), Mat.PLANKS)
			b.xf = save
	b.tint = Color.WHITE
	b.stage = 2
	for x: float in [-0.55, 0.55]:
		b.beam(Vector3(x, 0.0, 0.0), Vector3(x + b.rng.randf_range(-0.02, 0.02), 0.42, 0.0), 0.035, 6, Mat.LOGS_V, Mat.LOG_END)
	b.stage = -1
	b.footprint = Vector2(1.3, 0.8)


## Smithy (forge): a poor bog-iron smithy (other folks', Village.add_outpost),
## open toward the camera. Back left the forge itself: a waist-high hearth of
## rough stones stacked dry, the coals glowing in a clay rim on it, and off
## its back a chimney of the same stones, course on course, a little askew
## and leaning, a clay pot on top, standing well over everything else; the
## bellows on the hearth's left (two boards and a leather on a trestle, a
## lever on a post to work them). Back right a low wattle shed under sooty
## thatch, open to the front, its stock in the dark inside. Out in front, in
## the open, the anvil on its stump with the quench tub and tongs: nothing
## tall behind the smith as the camera sees him. The yard is a rough patch
## of trodden earth (no square), cinders trodden in darker round the hearth
## and the anvil. Attached: a heap of charcoal at the yard's front left, one
## of bog ore (rusty lumps, a bloom or two) at its front right, finished work
## by the tub.
## Mesh meta (Vector3, model units; on the ground unless said): "anvil" (its
## face), "smith" (where the smith stands at it), "hearth" (the coals),
## "chimney" (its mouth: smoke), "bellows" (the lever's end), "blower"
## (where the bellows are worked from), "coal" (the charcoal heap),
## "coaler" (where it is shovelled from), "stoker" (where the coals are
## fed from, in front of the hearth).
## `arms`: upgraded to the weapon smithy (the user, 2026-12-27) - the same forge,
## its chimney taller and wider, its shed grown higher, of stone under slate, and
## in the yard a rack of axes, a grindstone and a red banner on a pole.
static func _forge(b: _B, arms := false) -> void:
	if arms:
		b.rng.seed = hash("forge") # (as it stood: the same stones and posts)
	var st: Resource = style("forge")
	var w: float = st.width
	var d: float = st.depth
	var soot: Color = st.soot
	var xs := w * 0.5
	var zb := -d * 0.5
	var zf := d * 0.5
	var g := 0.012
	# Where things stand: the hearth back left, the anvil out in front.
	var hh: float = st.hearth_height
	var hw := 0.36
	var hd := 0.34
	var hx := -xs + 0.55
	var hz := zb + 0.28
	var ax := 0.1
	var az := zf - 0.36
	# The yard: trodden earth, cinders darker before the hearth (not behind
	# the smith: he stands out against the plain earth).
	b.tint = st.yard_tint
	_patch(b, Vector3(0, g, 0), xs + 0.04, zf + 0.04, 22, 3.0, Mat.SOIL)
	b.tint = Color(soot.r * 0.9, soot.g * 1.0, soot.b * 1.25)
	_patch(b, Vector3(hx - 0.12, g + 0.006, hz + hd * 0.5 + 0.08), 0.34, 0.2, 12, 2.2, Mat.SOIL)
	# The hearth: a waist-high block of clay daubed over stones - light, so
	# the dark smith stands out against it - a few sooty stones bare at its
	# foot.
	b.tint = st.clay_tint
	_stone_stack(b, Vector3(hx, 0, hz), Vector2(hw, hd), Vector2(hw * 0.94, hd * 0.94), hh, 0.08, Vector2.ZERO, Mat.DAUB)
	b.tint = soot
	for i in 4:
		b.box(Vector3(hx + b.rng.randf_range(-hw * 0.4, hw * 0.4), 0.0, hz + hd * 0.5 - 0.012),
			Vector3(0.07, b.rng.randf_range(0.04, 0.07), 0.04) * b.rng.randf_range(0.85, 1.2), Mat.STONE)
	# The chimney off its back, from the ground up: clay daubed thick,
	# lumpy, narrowing and leaning, black with soot at the top; the dark
	# flue mouth over the coals.
	var top: float = float(st.chimney_height) * (1.28 if arms else 1.0)
	var cd := 0.17
	var cw: float = float(st.chimney_width) * (1.2 if arms else 1.0)
	var cz := hz - hd * 0.5 + cd * 0.5 - 0.03
	var bed_z0 := cz + cd * 0.5
	var lean := Vector2(b.rng.randf_range(0.6, 1.0), -b.rng.randf_range(0.0, 0.5)) * float(st.chimney_lean)
	var crown := 0.1
	b.tint = st.clay_tint
	var neck := _stone_stack(b, Vector3(hx, 0, cz), Vector2(cw, cd), Vector2(cw * 0.66, cd * 0.76), top - crown, 0.09,
		lean, Mat.DAUB)
	b.tint = Color(soot.r * 0.62, soot.g * 0.6, soot.b * 0.6)
	var head := _stone_stack(b, neck, Vector2(cw * 0.68, cd * 0.78), Vector2(cw * 0.62, cd * 0.72), crown, 0.05,
		Vector2(lean.x, lean.y) * crown / top, Mat.DAUB)
	b.tint = Color.WHITE
	b.prism(head + Vector3(0, -0.004, 0), cw * 0.22, 0.008, 6, Mat.DARK)
	b.box(Vector3(hx, hh, bed_z0 - 0.02), Vector3(cw * 0.56, 0.1, 0.034), Mat.DARK)
	# The coals in a sooty clay rim on the hearth, before the flue mouth.
	var rim := 0.032
	var bed_z1 := hz + hd * 0.5
	var bz := (bed_z0 + bed_z1) * 0.5
	var bd := bed_z1 - bed_z0
	b.tint = Color(soot.r * 0.7, soot.g * 0.68, soot.b * 0.66)
	b.box(Vector3(hx, hh, bed_z1 - rim * 0.5), Vector3(hw, 0.024, rim), Mat.DAUB)
	for s: float in [-1.0, 1.0]:
		b.box(Vector3(hx + (hw * 0.5 - rim * 0.5) * s, hh, bz - rim * 0.5), Vector3(rim, 0.024, bd - rim), Mat.DAUB)
	b.tint = Color.WHITE
	b.box(Vector3(hx, hh, bz - rim * 0.5 - 0.01), Vector3(hw - rim * 2.0, 0.012, bd - rim + 0.02), Mat.FLAME)
	for i in 4:
		b.box(Vector3(hx + b.rng.randf_range(-hw * 0.32, hw * 0.32), hh + 0.008, bz + b.rng.randf_range(-bd * 0.3, bd * 0.2)),
			Vector3(0.03, 0.018, 0.028) * b.rng.randf_range(0.8, 1.3), Mat.DARK)
	# The bellows on a trestle at the hearth's left, the nose in the coals;
	# the lever on a post to work them.
	var bl := 0.3
	var bx := hx - hw * 0.5 - bl * 0.5 - 0.04
	var by := 0.1
	var bz2 := hz + 0.02
	for x: float in [bx - bl * 0.3, bx + bl * 0.25]:
		for s: float in [-1.0, 1.0]:
			b.beam(Vector3(x, 0, bz2 + 0.06 * s), Vector3(x, by, bz2), 0.011, 4, Mat.TIMBER)
	var tail := Vector3(bx - bl * 0.5, by, bz2)
	var nose := Vector3(bx + bl * 0.5, by + 0.025, bz2)
	var wide := 0.1
	var thin := 0.03
	var lid := 0.09
	b.begin_piece()
	for y: float in [0.0, lid]:
		b.poly([tail + Vector3(0, y, -wide), nose + Vector3(0, y * 0.35, -thin), nose + Vector3(0, y * 0.35, thin),
			tail + Vector3(0, y, wide)],
			[Vector2(0, 0), Vector2(bl, 0.07), Vector2(bl, 0.13), Vector2(0, 0.2)], Vector3.UP, Vector2(bl, 0.2), Mat.PLANKS)
	b.tint = st.leather_tint
	for s: float in [-1.0, 1.0]:
		b.quad([tail + Vector3(0, 0, wide * s), nose + Vector3(0, 0, thin * s), nose + Vector3(0, lid * 0.35, thin * s),
			tail + Vector3(0, lid, wide * s)],
			[Vector2(0, 0), Vector2(bl, 0), Vector2(bl, 0.03), Vector2(0, lid)], Vector3(0, 0, s), Vector2(bl, lid), Mat.CLOTH)
	b.quad([tail + Vector3(0, 0, -wide), tail + Vector3(0, 0, wide), tail + Vector3(0, lid, wide), tail + Vector3(0, lid, -wide)],
		[Vector2(0, 0), Vector2(0.2, 0), Vector2(0.2, lid), Vector2(0, lid)], Vector3.LEFT, Vector2(0.2, lid), Mat.CLOTH)
	b.tint = Color.WHITE
	b.end_piece()
	b.beam(nose + Vector3(-0.01, 0.012, 0), Vector3(hx - hw * 0.5 + 0.02, hh - 0.05, bz2), 0.014, 5, Mat.METAL)
	var post := _post(b, Vector3(bx - 0.04, 0, bz2 - 0.16), 0.42, 0.018, 0.01)
	var grip := Vector3(bx - 0.16, 0.34, bz2 + 0.17)
	var lift := Vector3(bx + 0.02, by + lid + 0.01, bz2)
	b.beam(lift, post + (post - lift) * 0.05, 0.009, 4, Mat.TIMBER)
	b.beam(post + Vector3(0.06, -0.03, 0.02), grip, 0.013, 4, Mat.TIMBER)
	# The shed, back right: wattle at the back and sides, open to the front.
	var sx0 := hx + hw * 0.5 + 0.12
	var sx1 := xs - 0.06 + (0.12 if arms else 0.0)
	var scx := (sx0 + sx1) * 0.5
	var sw := sx1 - sx0
	var sd: float = d * st.shed_depth
	var wh: float = float(st.wall_height) + (0.16 if arms else 0.0)
	var z0 := zb + 0.05
	var z1 := z0 + sd
	var zc := (z0 + z1) * 0.5
	if arms:
		# Walls of stone, thick as an arm is long.
		b.box(Vector3(scx, 0, z0), Vector3(sw + 0.09, g + wh, 0.1), Mat.ASHLAR)
		for s: float in [-1.0, 1.0]:
			b.box(Vector3(scx + sw * 0.5 * s, 0, zc), Vector3(0.1, g + wh, sd), Mat.ASHLAR)
	else:
		_sheet(b, Vector3(scx, g, z0), Vector3.RIGHT, Vector3.BACK, sw, wh, Mat.WATTLE)
		for s: float in [-1.0, 1.0]:
			_sheet(b, Vector3(scx + sw * 0.5 * s, g, zc), Vector3.BACK, Vector3.RIGHT * s, sd, wh, Mat.WATTLE)
	_rect_on(b, Vector3(scx, g, z0 + (0.056 if arms else 0.012)), Vector3.RIGHT, Vector3.BACK, sw - 0.04, wh - 0.02, Mat.DARK)
	# Daub smeared on the sides, half of it fallen off.
	b.tint = Color(0.86, 0.8, 0.72)
	for s: float in [-1.0, 1.0]:
		for i in (0 if arms else 2):
			var z := zc + b.rng.randf_range(-sd * 0.25, sd * 0.25)
			_rect_on(b, Vector3(scx + (sw * 0.5 + 0.008) * s, g + b.rng.randf_range(0.02, wh * 0.4), z), Vector3.BACK * s,
				Vector3.RIGHT * s, b.rng.randf_range(0.08, 0.16), b.rng.randf_range(0.07, 0.14), Mat.DAUB)
	b.tint = Color.WHITE
	for x: float in [sx0, scx + sw * 0.08, sx1]:
		_post(b, Vector3(x, 0, z1), g + wh, 0.024, 0.02)
	b.beam(Vector3(sx0 - 0.03, g + wh, z1), Vector3(sx1 + 0.03, g + wh, z1 + 0.01), 0.02, 4, Mat.TIMBER)
	# Its roof turned gable end to the yard (as the huts stand) and steep:
	# wattle in the gables, crossed horns over both.
	var pitch: float = st.roof_pitch
	var save := b.xf
	b.xf = save * Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3(scx, 0, zc)) # local -x: the front
	_gable_fill(b, Vector3.ZERO, sd, sw, g, g + wh, pitch, Mat.WATTLE)
	b.tint = SLATE if arms else st.roof_tint
	var roof := Mat.SHINGLES if arms else Mat.THATCH
	_gable(b, Vector3(0, g + wh, 0), -sd * 0.5 - (0.18 if arms else 0.12), sd * 0.5 + 0.06, sw, pitch, 0.1, roof, roof, 0.055)
	b.tint = Color.WHITE
	for x: float in [-sd * 0.5 - 0.13, sd * 0.5 + 0.07]:
		_horns(b, Vector3(0, g + wh, 0), x, sw, pitch, 0.2, 0.32, 0.02)
	b.xf = save
	# Its stock under the eave: charcoal in baskets, bars of iron.
	for i in 2:
		_basket(b, Vector3(sx0 + 0.12 + i * 0.13, 0, z1 - 0.1 + i * 0.02), 0.055, 0.07, Color(0.32, 0.3, 0.3))
	for i in 3:
		b.box(Vector3(sx1 - 0.16 + i * 0.012, 0.01 + i * 0.014, z1 - 0.12), Vector3(0.012, 0.014, 0.16), Mat.METAL)
	# Out in front: the anvil on its stump, the quench tub, tongs.
	b.prism(Vector3(ax, 0, az), 0.085, 0.16, 7, Mat.LOGS_V)
	b.prism(Vector3(ax, 0.16, az), 0.08, 0.006, 7, Mat.LOG_END)
	b.box(Vector3(ax, 0.165, az), Vector3(0.1, 0.032, 0.066), Mat.METAL)
	b.box(Vector3(ax, 0.197, az), Vector3(0.18, 0.04, 0.082), Mat.METAL)
	b.beam(Vector3(ax + 0.085, 0.217, az), Vector3(ax + 0.16, 0.224, az), 0.017, 5, Mat.METAL)
	var tub := Vector3(ax + 0.31, 0, az - 0.07)
	_barrel(b, tub, 0.11, 0.13)
	b.tint = Color(1.7, 1.8, 1.9) # (seen from above among the dark tools)
	b.prism(tub + Vector3(0, 0.124, 0), 0.095, 0.008, 8, Mat.WATER)
	b.tint = Color.WHITE
	for k in 2:
		b.beam(Vector3(ax - 0.03 + k * 0.025, 0.0, az + 0.09), Vector3(ax - 0.035 + k * 0.012, 0.16, az + 0.075), 0.006, 4, Mat.METAL)
	b.attached = true
	# Charcoal heaped at the yard's front left, by the bellows.
	var coal := Vector3(-xs + 0.18, 0, zf - 0.17)
	b.tint = Color.WHITE
	_lumps(b, coal, 0.15, 0.1, int(st.charcoal_lumps), Vector3(0.04, 0.03, 0.034), Mat.DARK)
	# Bog ore at the yard's front right: rusty lumps, a dark bloom or two.
	var ore := Vector3(xs - 0.18, 0, zf - 0.17)
	b.tint = st.ore_tint
	_lumps(b, ore, 0.14, 0.09, int(st.ore_lumps), Vector3(0.055, 0.04, 0.05), Mat.STONE)
	b.tint = Color(0.7, 0.66, 0.62)
	for i in 2:
		b.box(ore + Vector3(b.rng.randf_range(-0.05, 0.05), 0.07, b.rng.randf_range(-0.04, 0.04)), Vector3(0.06, 0.035, 0.05), Mat.METAL)
	b.tint = Color.WHITE
	# Finished work by the tub: a hoe blade, an axe head.
	b.box(tub + Vector3(-0.02, 0.0, 0.16), Vector3(0.08, 0.014, 0.045), Mat.METAL)
	b.box(tub + Vector3(0.09, 0.0, 0.14), Vector3(0.055, 0.018, 0.034), Mat.METAL)
	b.attached = false
	if arms:
		_arms_yard(b, Vector3(scx, 0, z1 + 0.09), sw, Vector3(xs - 0.1, 0, 0.14), Vector3(xs + 0.02, 0, zf - 0.02))
	b.footprint = Vector2(w + 0.1, d + 0.1)
	b.meta["anvil"] = Vector3(ax, 0.237, az)
	b.meta["smith"] = Vector3(ax - 0.19, 0, az + 0.03)
	b.meta["hearth"] = Vector3(hx, hh + 0.02, bz)
	b.meta["chimney"] = head + Vector3(0, 0.05, 0)
	b.meta["yard"] = {"anvil": Vector3(ax, 0.237, az), "tub": tub + Vector3(0, 0.13, 0)}
	b.meta["bellows"] = grip
	b.meta["blower"] = Vector3(bx - 0.2, 0, bz2 + 0.22)
	b.meta["coal"] = coal
	b.meta["coaler"] = coal + Vector3(0.26, 0, 0.02)
	b.meta["stoker"] = Vector3(hx + 0.08, 0, bed_z1 + 0.13)


## The weapon smithy's yard: axes standing in a rack at `rack` (`wide`), a
## grindstone at `wheel`, a pole at `sign` with the banner.
static func _arms_yard(b: _B, rack: Vector3, wide: float, wheel: Vector3, sign: Vector3) -> void:
	for s: float in [-1.0, 1.0]:
		b.beam(rack + Vector3(wide * 0.5 * s, -0.03, 0), rack + Vector3(wide * 0.5 * s, 0.36, -0.02), 0.02, 5, Mat.TIMBER)
	for y: float in [0.1, 0.31]:
		b.beam(rack + Vector3(-wide * 0.55, y, 0), rack + Vector3(wide * 0.55, y, 0), 0.015, 4, Mat.TIMBER)
	for k in 4:
		var x := lerpf(-wide * 0.38, wide * 0.38, k / 3.0)
		var head := rack + Vector3(x + b.rng.randf_range(-0.015, 0.015), 0.5 + b.rng.randf_range(-0.02, 0.03), 0.03)
		b.beam(rack + Vector3(x, 0.0, 0.07), head, 0.013, 4, Mat.TIMBER)
		_axe_head(b, head - Vector3(0, 0.09, 0), 0.075, 0.11)
	# The grindstone in its trestle, its crank.
	for s: float in [-1.0, 1.0]:
		for t: float in [-1.0, 1.0]:
			b.beam(wheel + Vector3(0.05 * s, 0, 0.11 * t), wheel + Vector3(0.05 * s, 0.19, 0), 0.013, 4, Mat.TIMBER)
	b.beam(wheel + Vector3(-0.028, 0.19, 0), wheel + Vector3(0.028, 0.19, 0), 0.13, 10, Mat.STONE)
	b.beam(wheel + Vector3(-0.1, 0.19, 0), wheel + Vector3(0.1, 0.19, 0), 0.01, 4, Mat.METAL)
	b.beam(wheel + Vector3(-0.1, 0.19, 0), wheel + Vector3(-0.1, 0.11, 0.03), 0.01, 4, Mat.METAL)
	# A tall pole with a red banner, across the yard's corner (never edge-on to
	# the usual view), an axe's head on its tip.
	var top := _post(b, sign, 1.5, 0.026, 0.02)
	_axe_head(b, top - Vector3(0, 0.03, 0), 0.1, 0.15)
	_banner(b, top)


## A red banner off the pole whose tip is `top`.
static func _banner(b: _B, top: Vector3) -> void:
	var way := Vector3(-0.8, 0, -0.6)
	var arm := top + Vector3(0, -0.14, 0)
	b.beam(arm - way * 0.04, arm + way * 0.36, 0.015, 4, Mat.TIMBER)
	b.tint = Color(0.78, 0.2, 0.16)
	for s: float in [-1.0, 1.0]:
		var off := Vector3(0.6, 0, -0.8) * 0.006 * s
		var p0 := arm + way * 0.03 + off
		var p1 := arm + way * 0.33 + off
		b.poly([p0, p1, p1 - Vector3(0, 0.56, 0), p0.lerp(p1, 0.5) - Vector3(0, 0.44, 0), p0 - Vector3(0, 0.6, 0)],
			[Vector2(0, 0), Vector2(0.3, 0), Vector2(0.3, 0.56), Vector2(0.15, 0.44), Vector2(0, 0.6)],
			Vector3(0.6, 0, -0.8) * s, Vector2(0.3, 0.6), Mat.CLOTH)
	b.tint = Color.WHITE


## A double-bitted axe's head on its haft at `at` (its foot): `wide` each way,
## `high` at the edges.
static func _axe_head(b: _B, at: Vector3, wide: float, high: float) -> void:
	b.box(at + Vector3(0, high * 0.25, 0), Vector3(wide * 0.8, high * 0.5, 0.03), Mat.METAL)
	for s: float in [-1.0, 1.0]:
		b.box(at + Vector3(wide * 0.62 * s, 0, 0), Vector3(wide * 0.5, high, 0.022), Mat.METAL)


## A heap of small lumps (charcoal, ore): `n` blocks of about `size`, turned
## at random, piled into a cone `r` across and `h` high on `at`.
static func _lumps(b: _B, at: Vector3, r: float, h: float, n: int, size: Vector3, mat: int) -> void:
	var save := b.xf
	b.begin_piece()
	for i in n:
		var a := b.rng.randf() * TAU
		var q := sqrt(b.rng.randf()) * r
		var y := (1.0 - q / r) * h * b.rng.randf_range(0.55, 1.0)
		b.xf = save * Transform3D(Basis(Vector3.UP, b.rng.randf() * TAU), at + Vector3(cos(a) * q, y, sin(a) * q * 0.8))
		b.box(Vector3.ZERO, size * b.rng.randf_range(0.7, 1.3), mat)
	b.end_piece()
	b.xf = save


## A rough patch of flat ground on `c` (`c.y` its height): an uneven
## round-cornered oval `rx` x `rz` (`sq` 2: an oval, higher: squarer) of `n`
## corners, its rim pushed in and out a little.
static func _patch(b: _B, c: Vector3, rx: float, rz: float, n: int, sq: float, mat: int) -> void:
	b.begin_piece()
	var ring: Array[Vector3] = []
	for i in n:
		var a := TAU * (i + b.rng.randf_range(-0.3, 0.3)) / n
		var ca := cos(a)
		var sa := sin(a)
		var k := pow(pow(absf(ca), sq) + pow(absf(sa), sq), -1.0 / sq) * b.rng.randf_range(0.86, 1.04)
		ring.append(c + Vector3(ca * rx * k, 0, sa * rz * k))
	var size := Vector2(rx * 2.0, rz * 2.0)
	var uc := Vector2(rx, rz) + Vector2.ONE
	for i in n:
		var p0 := ring[i]
		var p1 := ring[(i + 1) % n]
		b.tri(c, p0, p1, uc, uc + Vector2(p0.x - c.x, p0.z - c.z), uc + Vector2(p1.x - c.x, p1.z - c.z),
			Vector3.UP, size, mat)
	b.end_piece()


## Rough stones (or lumps of clay: `mat`) stacked course on course from
## `at` up `h`: `foot` (x, z across) at the bottom narrowing to `head` at
## the top, each course about `course` high, set on a little askew and off
## line, the whole leaning `lean` (x, z) by the top; the odd one juts out of
## a face. Returns the top's middle.
static func _stone_stack(b: _B, at: Vector3, foot: Vector2, head: Vector2, h: float, course: float,
		lean: Vector2, mat := Mat.STONE) -> Vector3:
	var save := b.xf
	var n := maxi(1, roundi(h / course))
	var hs: Array[float] = []
	var sum := 0.0
	for i in n:
		hs.append(b.rng.randf_range(0.8, 1.2))
		sum += hs[i]
	var faces: Array[Vector3] = [Vector3.RIGHT, Vector3.LEFT, Vector3.BACK, Vector3.FORWARD]
	var y := 0.0
	b.begin_piece()
	for i in n:
		var ch := hs[i] / sum * h
		var t := (y + ch * 0.5) / h
		var s := foot.lerp(head, t) * Vector2(b.rng.randf_range(0.92, 1.06), b.rng.randf_range(0.92, 1.06))
		var j := course * 0.16
		var mid := at + Vector3(lean.x * t + b.rng.randf_range(-j, j), y, lean.y * t + b.rng.randf_range(-j, j))
		b.xf = save * Transform3D(Basis(Vector3.UP, b.rng.randf_range(-0.12, 0.12)), mid)
		b.box(Vector3.ZERO, Vector3(s.x, ch + 0.004, s.y), mat)
		if b.rng.randf() < 0.45:
			var k := b.rng.randi_range(0, 3)
			var out: Vector3 = faces[k]
			var half := s.x * 0.5 if k < 2 else s.y * 0.5
			var span := s.y if k < 2 else s.x
			var along := Vector3(out.z, 0, -out.x) * b.rng.randf_range(-0.3, 0.3) * span
			b.box(out * (half - 0.012) + along + Vector3(0, ch * 0.08, 0),
				Vector3(0.06, ch * 0.75, 0.06) * b.rng.randf_range(0.8, 1.2), mat)
		y += ch
	b.end_piece()
	b.xf = save
	return at + Vector3(lean.x, h, lean.y)


## A split-log bench on two stumps.
static func _bench(b: _B) -> void:
	for x: float in [-0.28, 0.28]:
		b.prism(Vector3(x, 0, 0), 0.07, 0.14, 6, Mat.LOGS_H)
	b.beam(Vector3(-0.42, 0.17, 0), Vector3(0.42, 0.17, 0), 0.05, 6, Mat.LOGS_H, Mat.LOG_END)
	b.footprint = Vector2(0.9, 0.2)


static func _hay(b: _B) -> void:
	_haystack(b, Vector3.ZERO, 1.0)
	b.footprint = Vector2(0.6, 0.6)


# ---------------------------------------------------------------------------
# A ruined watch fort (Village.add_camp: a camp in the wild, e.g. Chapter I's
# outlaws)
# ---------------------------------------------------------------------------

## Its ring of walls round the yard (to the walls' middle; FORT_RUNS uneven
## corners), their thickness, their height behind (x, the tallest) and in
## front (y: the camera's side - the yard stays in view), laid in chunks
## about FORT_CHUNK long, course on course about FORT_COURSE high.
const FORT_R := 2.9
const FORT_RUNS := 11
const FORT_T := 0.3
const FORT_H := Vector2(0.95, 0.24)
const FORT_CHUNK := 0.36
const FORT_COURSE := 0.16
## Where the walls are broken through: (direction - radians from +X toward
## +Z, the front -, width). In front a little to the left, on the left, on
## the right.
const FORT_GAPS := [Vector2(PI * 0.5 + 0.2, 1.05), Vector2(PI * 1.06, 0.9), Vector2(-0.1, 0.9)]
## Within this of a gap's edge the wall breaks down to its rubble.
const FORT_BREAK := 0.75
## The tower's stump, standing in the ring behind on the right: its
## direction, radius, height on its far side (fallen in toward the yard,
## down to FORT_TOWER_LOW), its walls' thickness, stones per course.
const FORT_TOWER_AT := -PI * 0.36
const FORT_TOWER_R := 0.92
const FORT_TOWER_H := 2.3
const FORT_TOWER_LOW := 0.26
const FORT_TOWER_T := 0.3
const FORT_TOWER_STONES := 14
## Share of the wall tops grown over with turf, and of the chunks with a
## stone fallen off them lying by their foot.
const FORT_TURF := 0.35
const FORT_FALLEN := 0.3


## An old watch fort fallen to ruin: a ring of low dry-stone walls round a
## yard (the origin), broken through at FORT_GAPS, the stump of a round
## tower in the ring behind - tall on its far side, fallen in toward the
## yard - turf on the odd wall top, the fallen stone heaped in the gaps and
## lying about. Rough: every course and stone a little off.
## Meta: "walls" (Array of PackedVector2Array: each standing run's line,
## x z), "wall_t" (their thickness), "gaps" (Array of Vector3: a gap's
## middle x, z and its width), "tower" (Vector3: middle x, z, radius),
## "yard" (the open ground's radius inside the walls).
static func _fort_ruin(b: _B) -> void:
	var r := b.rng
	var ring := PackedVector2Array()
	for i in FORT_RUNS:
		var a := TAU * (i + r.randf_range(-0.25, 0.25)) / FORT_RUNS
		ring.append(Vector2(cos(a), sin(a)) * FORT_R * r.randf_range(0.94, 1.06))
	var tower := Vector2(cos(FORT_TOWER_AT), sin(FORT_TOWER_AT)) * FORT_R
	var phase := [r.randf() * TAU, r.randf() * TAU]
	# The ring walked in chunks: [from, to, kept, gap index or -1].
	var chunks: Array = []
	for i in FORT_RUNS:
		var a := ring[i]
		var e := ring[(i + 1) % FORT_RUNS]
		var n := maxi(1, roundi(a.distance_to(e) / FORT_CHUNK))
		for k in n:
			var p0 := a.lerp(e, float(k) / n)
			var p1 := a.lerp(e, float(k + 1) / n)
			var m := (p0 + p1) * 0.5
			var gap := -1
			for g in FORT_GAPS.size():
				var gv: Vector2 = FORT_GAPS[g]
				if absf(angle_difference(m.angle(), gv.x)) * FORT_R < gv.y * 0.5:
					gap = g
			var keep := gap < 0 and m.distance_to(tower) > FORT_TOWER_R - FORT_TOWER_T * 0.3
			chunks.append([p0, p1, keep, gap])
	# Each gap's middle: the middle of the chunks it took.
	var gaps: Array = []
	for g in FORT_GAPS.size():
		var sum := Vector2.ZERO
		var cnt := 0
		for c: Array in chunks:
			if c[3] == g:
				sum += ((c[0] as Vector2) + c[1]) * 0.5
				cnt += 1
		var gv: Vector2 = FORT_GAPS[g]
		var mid := sum / cnt if cnt > 0 else Vector2(cos(gv.x), sin(gv.x)) * FORT_R
		gaps.append(Vector3(mid.x, mid.y, gv.y))
	# The standing walls.
	var save := b.xf
	for c: Array in chunks:
		if not c[2]:
			continue
		var p0: Vector2 = c[0]
		var p1: Vector2 = c[1]
		var m := (p0 + p1) * 0.5
		var t := (p1 - p0).normalized()
		var nrm := m.normalized()
		var l := p0.distance_to(p1)
		var front := (sin(m.angle()) + 1.0) * 0.5
		var h := lerpf(FORT_H.x, FORT_H.y, front)
		h *= 0.78 + 0.22 * sin(m.angle() * 3.0 + phase[0]) * sin(m.angle() * 5.0 + phase[1])
		h *= r.randf_range(0.85, 1.05)
		# Broken down toward the gaps, raised a little by the tower.
		var edge := INF
		for gv: Vector3 in gaps:
			edge = minf(edge, m.distance_to(Vector2(gv.x, gv.y)) - gv.z * 0.5)
		h = lerpf(r.randf_range(0.06, 0.12), h, smoothstep(0.0, FORT_BREAK, edge))
		h *= lerpf(1.35, 1.0, clampf((m.distance_to(tower) - FORT_TOWER_R) / 0.9, 0.0, 1.0))
		var yaw := atan2(-t.y, t.x)
		var n := maxi(1, roundi(h / FORT_COURSE))
		var ch := h / n
		var y := -0.06
		for j in n:
			var top := j == n - 1 and n > 1
			var ln := l * (r.randf_range(0.5, 0.95) if top else r.randf_range(1.02, 1.12))
			var slide := t * (r.randf_range(-1.0, 1.0) * (l - ln) * 0.5 if top else r.randf_range(-0.03, 0.03))
			var mid := m + slide + nrm * r.randf_range(-0.025, 0.025)
			b.xf = save * Transform3D(Basis(Vector3.UP, yaw + r.randf_range(-0.05, 0.05)), Vector3(mid.x, y, mid.y))
			b.box(Vector3.ZERO, Vector3(ln, ch + 0.005 + (0.06 if j == 0 else 0.0), FORT_T * r.randf_range(0.9, 1.05)), Mat.STONE)
			if top or n == 1:
				if h > 0.3 and r.randf() < FORT_TURF:
					b.tint = Color(0.85, 1.0, 0.7) * r.randf_range(0.85, 1.0)
					b.tint.a = 1.0
					b.box(Vector3(0, ch + (0.06 if j == 0 else 0.0), 0), Vector3(ln * 0.9, 0.035, FORT_T * 0.86), Mat.TURF)
					b.tint = Color.WHITE
			y += ch + (0.06 if j == 0 else 0.0)
		b.xf = save
		if r.randf() < FORT_FALLEN:
			# A stone fallen off it, by its foot (in or out).
			var side := 1.0 if r.randf() < 0.5 else -1.0
			var at := m + nrm * side * (FORT_T * 0.5 + r.randf_range(0.08, 0.32)) + t * r.randf_range(-0.15, 0.15)
			b.xf = save * Transform3D(Basis(Vector3.UP, r.randf() * TAU) * Basis(Vector3.RIGHT, r.randf_range(-0.2, 0.2)),
				Vector3(at.x, -0.02, at.y))
			b.box(Vector3.ZERO, Vector3(r.randf_range(0.14, 0.22), r.randf_range(0.08, 0.12), r.randf_range(0.11, 0.17)), Mat.STONE)
			b.xf = save
	# The fallen stone heaped in the gaps: low (one steps over it), spilled
	# out more than in.
	for gv: Vector3 in gaps:
		var mid := Vector2(gv.x, gv.y)
		var out := mid.normalized()
		var along := Vector2(-out.y, out.x)
		_lumps(b, Vector3(mid.x + out.x * 0.3, -0.02, mid.y + out.y * 0.3), gv.z * 0.42, 0.13, 12,
			Vector3(0.17, 0.09, 0.13), Mat.STONE)
		_lumps(b, Vector3(mid.x - out.x * 0.25, -0.02, mid.y - out.y * 0.25), gv.z * 0.28, 0.08, 6,
			Vector3(0.15, 0.08, 0.12), Mat.STONE)
		for s: float in [-1.0, 1.0]:
			var at := mid + along * s * gv.z * 0.42 + out * r.randf_range(0.1, 0.5)
			b.xf = save * Transform3D(Basis(Vector3.UP, r.randf() * TAU), Vector3(at.x, -0.03, at.y))
			b.box(Vector3.ZERO, Vector3(0.24, 0.12, 0.18) * r.randf_range(0.85, 1.15), Mat.STONE)
			b.xf = save
	# The tower's stump: course on course round, staggered; tall on the far
	# side, fallen in toward the yard, every column broken off at its own
	# height; its own rubble inside.
	var toward := (-tower).normalized()
	var caps: Array[float] = []
	for s in FORT_TOWER_STONES:
		var phi := TAU * s / FORT_TOWER_STONES
		var d := Vector2(cos(phi), sin(phi))
		var k := pow(clampf((d.dot(toward) + 0.4) / 1.4, 0.0, 1.0), 0.8)
		caps.append(lerpf(FORT_TOWER_H, FORT_TOWER_LOW, k) * r.randf_range(0.78, 1.0))
	var seg := TAU * (FORT_TOWER_R - FORT_TOWER_T * 0.5) / FORT_TOWER_STONES
	var tc := FORT_COURSE * 1.1
	var courses := ceili(FORT_TOWER_H / tc)
	for j in courses:
		var y := -0.06 + j * tc
		for s in FORT_TOWER_STONES:
			if y + tc * 0.5 > caps[s]:
				continue
			if y + tc * 1.5 > caps[s] and r.randf() < 0.3:
				continue # (the top stones missing here and there)
			var phi := TAU * (s + (0.5 if j % 2 == 1 else 0.0)) / FORT_TOWER_STONES
			var d := Vector2(cos(phi), sin(phi))
			var at := tower + d * (FORT_TOWER_R - FORT_TOWER_T * 0.5 + r.randf_range(-0.02, 0.02))
			b.xf = save * Transform3D(Basis(Vector3.UP, atan2(d.x, d.y) + r.randf_range(-0.05, 0.05)), Vector3(at.x, y, at.y))
			b.box(Vector3.ZERO, Vector3(seg * r.randf_range(1.05, 1.18), tc + 0.006, FORT_TOWER_T * r.randf_range(0.9, 1.05)), Mat.STONE)
	b.xf = save
	_lumps(b, Vector3(tower.x, -0.02, tower.y), FORT_TOWER_R * 0.62, 0.24, 14, Vector3(0.17, 0.1, 0.14), Mat.STONE)
	# Spilled out of its broken side into the yard.
	var spill := tower + toward * FORT_TOWER_R * 1.15
	_lumps(b, Vector3(spill.x, -0.02, spill.y), 0.32, 0.1, 7, Vector3(0.16, 0.09, 0.13), Mat.STONE)
	# The standing runs (for the walkers: Village keeps them off them).
	var start := 0
	for i in chunks.size():
		if not chunks[i][2]:
			start = i
			break
	var runs: Array = []
	var run := PackedVector2Array()
	for k in chunks.size():
		var c: Array = chunks[(start + k) % chunks.size()]
		if c[2]:
			if run.is_empty():
				run.append(c[0])
			run.append(c[1])
		elif not run.is_empty():
			runs.append(run)
			run = PackedVector2Array()
	if not run.is_empty():
		runs.append(run)
	var inner := INF
	for q in ring:
		inner = minf(inner, q.length())
	b.meta["walls"] = runs
	b.meta["wall_t"] = FORT_T
	b.meta["gaps"] = gaps
	b.meta["tower"] = Vector3(tower.x, tower.y, FORT_TOWER_R)
	b.meta["yard"] = inner - FORT_T * 0.5
	var outer := FORT_R * 1.06 + FORT_T
	b.footprint = Vector2(outer * 2.0, outer * 2.0)


# ---------------------------------------------------------------------------
# Deco items: the free-standing objects of the buildings' deco pools
# (the deco entries of their styles), placed by Village wherever a cell still has
# room. Each is built around its own center, base at y = 0, with its own
# footprint.
# ---------------------------------------------------------------------------

const ITEMS := ["bell_tower", "barrel", "barrels", "bucket", "firewood", "log_pyramid", "hide_rack",
	"reed_stack", "sacks", "haystack", "garden", "baskets_produce", "drying_rack", "basket_berries",
	"basket_mushrooms", "basket_roots", "basket_fish", "fish_rack", "net_rack", "chopping_block",
	"sawhorse", "tarp", "spoil_heap", "shade", "barrow", "shovels", "stones"]


## A deco item's mesh (cached).
static func item(key: String) -> ArrayMesh:
	var ck := "item:" + key
	if _cache.has(ck):
		return _cache[ck][0]
	var b := _B.new()
	b.rng.seed = hash(ck)
	match key:
		"bell_tower": _i_bell_tower(b)
		"barrel": _i_barrel(b)
		"barrels": _i_barrels(b)
		"bucket": _i_bucket(b)
		"firewood": _i_logs(b, 0.55, 0.045)
		"log_pyramid": _i_logs(b, 0.82, 0.066)
		"hide_rack": _i_hide_rack(b)
		"reed_stack": _i_reed_stack(b)
		"sacks": _i_sacks(b)
		"haystack": _i_haystack(b)
		"garden": _i_garden(b)
		"baskets_produce": _i_baskets_produce(b)
		"drying_rack": _i_drying_rack(b)
		"basket_berries": _i_basket(b, Color(0.9, 0.2, 0.25))
		"basket_mushrooms": _i_basket(b, Color(1.0, 0.92, 0.78))
		"basket_roots": _i_basket(b, Color(0.55, 0.3, 0.75))
		"basket_fish": _i_basket(b, Color(0.82, 0.88, 0.92))
		"fish_rack": _i_fish_rack(b)
		"net_rack": _i_net_rack(b)
		"chopping_block": _i_chopping_block(b)
		"sawhorse": _i_sawhorse(b)
		"tarp": _i_tarp(b)
		"spoil_heap": _i_spoil_heap(b)
		"shade": _i_shade(b)
		"barrow": _i_barrow(b)
		"shovels": _i_shovels(b)
		"stones": _i_stones(b)
		"bedroll": _i_bedroll(b, false)
		"bedroll_furs": _i_bedroll(b, true)
		"leanto": _i_leanto(b)
		"stake": _i_stake(b)
		"leader_bed": _i_leader_bed(b)
		"spike": _i_spike(b)
		"grave": _i_grave(b)
		_ when key.begins_with("yard_"): load("res://scripts/core/village/yard_gen.gd").build(b, key.trim_prefix("yard_"))
		_: _i_barrel(b)
	var m := b.commit(material())
	_cache[ck] = [m, null]
	return m


static func _i_bell_tower(b: _B) -> void:
	_bell_tower(b, Vector3.ZERO)
	b.footprint = Vector2(0.62, 0.62)


static func _i_barrel(b: _B) -> void:
	_barrel(b, Vector3.ZERO, 0.075, 0.17)
	b.footprint = Vector2(0.2, 0.2)


static func _i_barrels(b: _B) -> void:
	_barrel(b, Vector3(-0.09, 0, 0.02), 0.075, 0.17)
	_barrel(b, Vector3(0.1, 0, -0.04), 0.07, 0.15)
	_barrel(b, Vector3(0.02, 0, 0.13), 0.065, 0.14)
	b.footprint = Vector2(0.4, 0.38)


static func _i_bucket(b: _B) -> void:
	b.frustum(Vector3.ZERO, 0.045, 0.06, 0.08, 7, Mat.PLANKS)
	b.frustum(Vector3(0, 0.07, 0), 0.062, 0.062, 0.012, 7, Mat.METAL)
	b.footprint = Vector2(0.16, 0.16)


## A pile of logs, ends to the front.
static func _i_logs(b: _B, length: float, r: float) -> void:
	_log_pile(b, Vector3.ZERO, Vector3.BACK, length, r, 3)
	b.footprint = Vector2(r * 6.5, length + 0.06)


## Hides and a cloth drying on a line between two poles.
static func _i_hide_rack(b: _B) -> void:
	for x: float in [-0.27, 0.27]:
		b.beam(Vector3(x, 0, 0), Vector3(x, 0.5, 0), 0.018, 4, Mat.TIMBER)
	b.beam(Vector3(-0.27, 0.48, 0), Vector3(0.27, 0.46, 0), 0.007, 3, Mat.DARK)
	_sheet(b, Vector3(-0.1, 0.22, 0), Vector3.RIGHT, Vector3.BACK, 0.17, 0.25, Mat.HIDE)
	b.tint = Color(0.95, 0.85, 0.7)
	_sheet(b, Vector3(0.12, 0.26, 0), Vector3.RIGHT, Vector3.BACK, 0.15, 0.2, Mat.CLOTH)
	b.tint = Color.WHITE
	b.footprint = Vector2(0.62, 0.14)


## Bundles of cut reed standing together.
static func _i_reed_stack(b: _B) -> void:
	for i in 4:
		var a := TAU * i / 4.0 + 0.4
		_bundle(b, Vector3(cos(a), 0, sin(a)) * 0.075, 0.05, b.rng.randf_range(0.46, 0.62))
	b.footprint = Vector2(0.32, 0.32)


static func _i_sacks(b: _B) -> void:
	_sack(b, Vector3(-0.07, 0, 0.02), 0.075, 0.18)
	_sack(b, Vector3(0.08, 0, -0.02), 0.07, 0.16)
	b.footprint = Vector2(0.34, 0.22)


static func _i_haystack(b: _B) -> void:
	_haystack(b, Vector3.ZERO, 0.85)
	b.footprint = Vector2(0.62, 0.62)


## A raised vegetable bed in a plank border, rows of greens and pumpkins, a
## crooked fence around it with a gap.
static func _i_garden(b: _B) -> void:
	var gw := 1.0
	var gd := 0.52
	b.box(Vector3.ZERO, Vector3(gw, 0.07, gd), Mat.SOIL)
	for x: float in [-gw * 0.5, gw * 0.5]:
		b.box(Vector3(x, 0, 0), Vector3(0.03, 0.08, gd), Mat.PLANKS)
	for z: float in [-gd * 0.5, gd * 0.5]:
		b.box(Vector3(0, 0, z), Vector3(gw, 0.08, 0.03), Mat.PLANKS)
	for row in 3:
		for i in 7:
			var p := Vector3(-gw * 0.5 + 0.1 + i * (gw - 0.2) / 6.0 + b.rng.randf_range(-0.015, 0.015), 0.07,
				-gd * 0.5 + 0.11 + row * 0.17)
			if row == 1 and i % 3 == 1:
				b.tint = Color(1.0, 0.56, 0.2)
				b.prism(p, 0.045, 0.05, 7, Mat.CLOTH)
			else:
				b.tint = Color(0.8, 1.0, 0.62) if row != 2 else Color(0.6, 0.85, 0.45)
				b.prism(p, b.rng.randf_range(0.03, 0.042), b.rng.randf_range(0.04, 0.075), 5, Mat.TURF)
	b.tint = Color.WHITE
	var gx := gw * 0.5 + 0.05
	var gz := gd * 0.5 + 0.05
	_fence(b, Vector3(-gx, 0, -gz), Vector3(gx, 0, -gz), 0.15)
	_fence(b, Vector3(gx, 0, -gz), Vector3(gx, 0, gz), 0.15)
	_fence(b, Vector3(gx, 0, gz), Vector3(-gx + 0.3, 0, gz), 0.15)
	_fence(b, Vector3(-gx, 0, gz), Vector3(-gx, 0, -gz), 0.15)
	b.footprint = Vector2(gw + 0.14, gd + 0.14)


static func _i_baskets_produce(b: _B) -> void:
	_basket(b, Vector3(-0.07, 0, 0.0), 0.07, 0.07, Color(1.0, 0.45, 0.25))
	_basket(b, Vector3(0.09, 0, 0.03), 0.065, 0.07, Color(0.75, 0.95, 0.5))
	b.footprint = Vector2(0.32, 0.2)


## A hanger for the gatherers' plants: an A-frame with a pole, bundles of
## herbs and roots drying on it.
static func _i_drying_rack(b: _B) -> void:
	for z: float in [-0.22, 0.22]:
		b.beam(Vector3(-0.08, 0, z), Vector3(0, 0.42, z), 0.014, 4, Mat.TIMBER)
		b.beam(Vector3(0.08, 0, z), Vector3(0, 0.42, z), 0.014, 4, Mat.TIMBER)
	b.beam(Vector3(0, 0.42, -0.26), Vector3(0, 0.42, 0.26), 0.014, 4, Mat.TIMBER)
	for i in 5:
		b.tint = Color(0.7, 1.0, 0.55) if i % 2 == 1 else Color(1.0, 0.9, 0.7)
		b.box(Vector3(0, 0.3, -0.18 + i * 0.09), Vector3(0.04, 0.11, 0.04), Mat.TURF if i % 2 == 1 else Mat.THATCH)
	b.tint = Color.WHITE
	b.footprint = Vector2(0.24, 0.6)


static func _i_basket(b: _B, fill: Color) -> void:
	_basket(b, Vector3.ZERO, 0.075, 0.075, fill)
	b.footprint = Vector2(0.18, 0.18)


## Fish drying on a rack.
static func _i_fish_rack(b: _B) -> void:
	for x: float in [-0.25, 0.25]:
		b.beam(Vector3(x, 0, 0), Vector3(x, 0.44, 0), 0.018, 4, Mat.TIMBER)
	b.beam(Vector3(-0.29, 0.42, 0), Vector3(0.29, 0.42, 0), 0.014, 4, Mat.TIMBER)
	b.tint = Color(0.82, 0.88, 0.92)
	for i in 6:
		b.box(Vector3(-0.19 + i * 0.075, 0.27, 0), Vector3(0.035, 0.13, 0.018), Mat.CLOTH)
	b.tint = Color.WHITE
	b.footprint = Vector2(0.62, 0.12)


## A net drying between two poles.
static func _i_net_rack(b: _B) -> void:
	b.beam(Vector3(-0.24, 0, 0), Vector3(-0.24, 0.55, 0), 0.02, 4, Mat.TIMBER)
	b.beam(Vector3(0.24, 0, 0), Vector3(0.24, 0.5, 0), 0.02, 4, Mat.TIMBER)
	_sheet_quad(b, [Vector3(-0.22, 0.1, 0), Vector3(0.22, 0.08, 0), Vector3(0.22, 0.48, 0), Vector3(-0.22, 0.53, 0)], Mat.NET)
	b.footprint = Vector2(0.56, 0.1)


static func _i_chopping_block(b: _B) -> void:
	b.prism(Vector3.ZERO, 0.1, 0.15, 8, Mat.TIMBER)
	b.prism(Vector3(0, 0.15, 0), 0.1, 0.005, 8, Mat.LOG_END)
	b.beam(Vector3(0, 0.15, 0), Vector3(0.1, 0.4, 0.08), 0.014, 4, Mat.TIMBER)
	b.box(Vector3(0, 0.125, 0), Vector3(0.1, 0.06, 0.025), Mat.METAL)
	b.footprint = Vector2(0.24, 0.24)


## A sawhorse with a log on it, a saw leaning against it.
static func _i_sawhorse(b: _B) -> void:
	for x: float in [-0.18, 0.18]:
		b.beam(Vector3(x, 0, -0.09), Vector3(x, 0.22, 0), 0.016, 4, Mat.TIMBER)
		b.beam(Vector3(x, 0, 0.09), Vector3(x, 0.22, 0), 0.016, 4, Mat.TIMBER)
	b.beam(Vector3(-0.34, 0.27, 0), Vector3(0.34, 0.27, 0), 0.055, 6, Mat.LOGS_H, Mat.LOG_END)
	b.xf = Transform3D(Basis.from_euler(Vector3(-0.3, 0, 0.1)), Vector3(0.05, 0, 0.13))
	b.box(Vector3.ZERO, Vector3(0.34, 0.07, 0.01), Mat.METAL)
	b.xf = Transform3D.IDENTITY
	b.footprint = Vector2(0.76, 0.32)


## A canvas tarp sloping off two poles over a few logs.
static func _i_tarp(b: _B) -> void:
	for z: float in [-0.32, 0.32]:
		b.beam(Vector3(-0.24, 0, z), Vector3(-0.24, 0.44, z), 0.018, 4, Mat.TIMBER)
		b.beam(Vector3(0.24, 0, z), Vector3(0.24, 0.24, z), 0.018, 4, Mat.TIMBER)
	_sheet_quad(b, [Vector3(0.27, 0.22, 0.36), Vector3(0.27, 0.22, -0.36), Vector3(-0.27, 0.46, -0.36), Vector3(-0.27, 0.46, 0.36)], Mat.CLOTH)
	_log_pile(b, Vector3.ZERO, Vector3.BACK, 0.5, 0.04, 2)
	b.footprint = Vector2(0.6, 0.8)


static func _i_spoil_heap(b: _B) -> void:
	b.frustum(Vector3.ZERO, 0.26, 0.04, 0.22, 8, Mat.SOIL)
	b.footprint = Vector2(0.52, 0.52)


## Canvas shade on four poles.
static func _i_shade(b: _B) -> void:
	for p: Vector3 in [Vector3(-0.27, 0, -0.25), Vector3(0.27, 0, -0.25), Vector3(-0.27, 0, 0.25), Vector3(0.27, 0, 0.25)]:
		b.beam(p, p + Vector3(0, 0.5 if p.z > 0.0 else 0.6, 0), 0.016, 4, Mat.TIMBER)
	_sheet_quad(b, [Vector3(-0.28, 0.5, 0.27), Vector3(0.28, 0.5, 0.27), Vector3(0.28, 0.6, -0.27), Vector3(-0.28, 0.6, -0.27)], Mat.CLOTH)
	b.footprint = Vector2(0.6, 0.56)


## A wheelbarrow full of earth.
static func _i_barrow(b: _B) -> void:
	b.box(Vector3(0, 0.08, 0.05), Vector3(0.22, 0.09, 0.3), Mat.PLANKS)
	b.tint = Color(0.9, 0.85, 0.8)
	b.box(Vector3(0, 0.17, 0.05), Vector3(0.18, 0.03, 0.26), Mat.SOIL)
	b.tint = Color.WHITE
	_wheel(b, Vector3(0, 0.07, 0.25), 0.07, Vector3.RIGHT)
	b.beam(Vector3(-0.08, 0.1, -0.07), Vector3(-0.1, 0.06, -0.33), 0.012, 4, Mat.TIMBER)
	b.beam(Vector3(0.08, 0.1, -0.07), Vector3(0.1, 0.06, -0.33), 0.012, 4, Mat.TIMBER)
	b.footprint = Vector2(0.26, 0.66)


## Two shovels stuck in a small mound.
static func _i_shovels(b: _B) -> void:
	b.frustum(Vector3.ZERO, 0.1, 0.02, 0.05, 7, Mat.SOIL)
	for k in 2:
		var sp := Vector3(-0.04 + k * 0.08, 0.02, 0)
		b.beam(sp, sp + Vector3(0.04, 0.5, -0.06), 0.011, 4, Mat.TIMBER)
		b.box(sp + Vector3(-0.005, -0.02, 0.01), Vector3(0.07, 0.09, 0.012), Mat.METAL)
	b.footprint = Vector2(0.22, 0.16)


static func _i_stones(b: _B) -> void:
	for i in 4:
		b.box(Vector3(b.rng.randf_range(-0.12, 0.12), 0, b.rng.randf_range(-0.1, 0.1)),
			Vector3(0.07, 0.05, 0.06) * b.rng.randf_range(0.8, 1.3), Mat.STONE)
	b.footprint = Vector2(0.36, 0.3)


# A camp's things (Village.add_camp): where its men sleep, its leader's
# place, its captive's stake.

## A bedroll on the bare ground: a hide spread out (`furs`: a second, darker
## one heaped on it), a blanket rolled at its head (-Z; the feet toward +Z,
## the fire) and one thrown back, a bundle by the head.
static func _i_bedroll(b: _B, furs: bool) -> void:
	var r := b.rng
	_bedroll(b, Vector3.ZERO, r.randf_range(-0.08, 0.08), furs)
	_sack(b, Vector3(0.22, 0, -0.2), 0.05, 0.09)
	b.footprint = Vector2(0.34, 0.64)


## A bedroll's hide, rolled blanket and thrown-back blanket on `at` (head
## toward -Z), turned `yaw`.
static func _bedroll(b: _B, at: Vector3, yaw: float, furs: bool) -> void:
	var r := b.rng
	var save := b.xf
	b.xf = save * Transform3D(Basis(Vector3.UP, yaw), at)
	b.tint = Color(0.55, 0.48, 0.42) if furs else Color(0.86, 0.76, 0.62) * r.randf_range(0.9, 1.0)
	b.tint.a = 1.0
	b.box(Vector3(0, -0.005, 0.02), Vector3(0.3, 0.02, 0.6), Mat.HIDE)
	if furs:
		b.tint = Color(0.4, 0.35, 0.32)
		b.xf = save * Transform3D(Basis(Vector3.UP, yaw + r.randf_range(0.1, 0.25)), at + Vector3(0.02, 0.012, -0.03))
		b.box(Vector3.ZERO, Vector3(0.26, 0.022, 0.46), Mat.HIDE)
		b.xf = save * Transform3D(Basis(Vector3.UP, yaw), at)
	b.tint = Color(0.62, 0.52, 0.46) if r.randf() < 0.5 else Color(0.5, 0.55, 0.5)
	b.beam(Vector3(-0.13, 0.04, -0.24), Vector3(0.13, 0.045, -0.25), 0.04, 6, Mat.CLOTH)
	b.xf = save * Transform3D(Basis(Vector3.UP, yaw + r.randf_range(-0.2, 0.2)), at + Vector3(r.randf_range(-0.03, 0.03), 0.014, 0.12))
	b.box(Vector3.ZERO, Vector3(0.27, 0.016, 0.28), Mat.CLOTH)
	b.xf = save
	b.tint = Color.WHITE


## A lean-to: two forked posts in front (+Z: its open side, toward the
## fire), a pole across them, branches from it down to the ground behind, a
## hide and a heap of boughs thrown over; two bedrolls under it, their feet
## out in front. Meta "sleep" (PackedVector2Array, x z): where the two lie.
static func _i_leanto(b: _B) -> void:
	var r := b.rng
	var w := 0.95
	var h := 0.56
	var d := 0.72
	var fz := 0.22
	for x: float in [-w * 0.5, w * 0.5]:
		var top := _post(b, Vector3(x, -0.02, fz), h + 0.05, 0.022, 0.03)
		b.beam(top - Vector3(0, 0.07, 0), top + Vector3(0.045 * signf(x), 0.04, 0), 0.01, 4, Mat.TIMBER)
	b.beam(Vector3(-w * 0.58, h, fz), Vector3(w * 0.58, h + r.randf_range(-0.03, 0.03), fz), 0.02, 5, Mat.LOGS_H, Mat.LOG_END)
	for i in 7:
		var x := lerpf(-w * 0.47, w * 0.47, i / 6.0) + r.randf_range(-0.03, 0.03)
		b.beam(Vector3(x, h + 0.01, fz + 0.02), Vector3(x + r.randf_range(-0.05, 0.05), -0.02, fz - d), 0.011, 4, Mat.TIMBER)
	# The cover: a hide over one part, boughs over the rest (their lower
	# edges ragged on the ground behind).
	b.tint = Color(0.8, 0.7, 0.58)
	_sheet_quad(b, [Vector3(-w * 0.53, 0.02, fz - d * 0.96), Vector3(0.1, 0.02, fz - d * 0.96),
		Vector3(0.1, h + 0.025, fz + 0.01), Vector3(-w * 0.53, h + 0.025, fz + 0.01)], Mat.HIDE)
	b.tint = Color(0.62, 0.8, 0.5)
	_sheet_quad(b, [Vector3(0.0, 0.01, fz - d), Vector3(w * 0.55, 0.01, fz - d),
		Vector3(w * 0.55, h + 0.04, fz + 0.03), Vector3(0.0, h + 0.04, fz + 0.03)], Mat.THATCH)
	b.tint = Color.WHITE
	var sleep := PackedVector2Array()
	for x: float in [-0.22, 0.22]:
		_bedroll(b, Vector3(x, 0, fz - 0.12), r.randf_range(-0.06, 0.06), r.randf() < 0.4)
		sleep.append(Vector2(x, fz - 0.08))
	b.meta["sleep"] = sleep
	b.footprint = Vector2(w + 0.15, d + 0.45)


## A stake driven into the ground, a captive's: rope wound round it at
## sitting height, its end trailing in front, the ground trodden bare round
## it. Meta "captive" (Vector2, x z): where he sits tied to it, in front.
static func _i_stake(b: _B) -> void:
	var r := b.rng
	b.tint = Color(0.9, 0.85, 0.8)
	b.prism(Vector3(0, -0.012, 0), 0.2, 0.014, 9, Mat.SOIL)
	b.tint = Color.WHITE
	var foot := Vector3(0, -0.05, 0)
	var top := Vector3(r.randf_range(-0.03, 0.03), 0.8, r.randf_range(-0.05, -0.02))
	b.beam(foot, top, 0.042, 6, Mat.TIMBER, Mat.LOG_END)
	b.tint = Color(0.78, 0.66, 0.5)
	for y: float in [0.24, 0.29, 0.34]:
		var c := foot.lerp(top, (y - foot.y) / (top.y - foot.y))
		var prev := Vector3.ZERO
		for i in 7:
			var a := TAU * i / 6.0 + y * 9.0
			var p := c + Vector3(cos(a) * 0.05, i / 6.0 * 0.025, sin(a) * 0.05)
			if i > 0:
				b.beam(prev, p, 0.009, 3, Mat.CLOTH)
			prev = p
	var knot := foot.lerp(top, (0.3 - foot.y) / (top.y - foot.y)) + Vector3(0.01, 0, 0.05)
	b.beam(knot, Vector3(0.03, 0.02, 0.18), 0.009, 3, Mat.CLOTH)
	b.beam(Vector3(0.03, 0.02, 0.18), Vector3(0.13, 0.01, 0.27), 0.009, 3, Mat.CLOTH)
	b.tint = Color.WHITE
	b.meta["captive"] = Vector2(0.0, 0.16)
	b.footprint = Vector2(0.2, 0.2)


## A grave by the road (Chapter I: the dead at the wagon): a long low mound
## of dug earth, stones along its edge, at its head a little cairn with a
## stake in it and a rag tied round. Rough, by hand. Long along z (the
## head at -z).
static func _i_grave(b: _B) -> void:
	var r := b.rng
	var save := b.xf
	# The mound: earth heaped long (stretched along z).
	b.xf = save * Transform3D(Basis.from_scale(Vector3(1.0, 1.0, 2.0)), Vector3.ZERO)
	b.tint = Color(0.8, 0.7, 0.6)
	b.frustum(Vector3(0, -0.02, 0), 0.23, 0.15, 0.07, 9, Mat.SOIL)
	b.prism(Vector3(0.01, 0.05, 0.01), 0.15, 0.022, 9, Mat.SOIL)
	b.xf = save
	b.tint = Color.WHITE
	for i in 8:
		var a := TAU * i / 8.0 + r.randf_range(-0.2, 0.2)
		b.box(Vector3(cos(a) * 0.25, -0.01, sin(a) * 0.47), Vector3(0.07, 0.045, 0.06) * r.randf_range(0.75, 1.2), Mat.STONE)
	# The head: a few stones heaped, a stake driven in among them.
	var head := Vector3(r.randf_range(-0.02, 0.02), -0.01, -0.52)
	for i in 5:
		var a := TAU * i / 5.0 + r.randf_range(-0.3, 0.3)
		b.box(head + Vector3(cos(a) * 0.07, 0.0, sin(a) * 0.06), Vector3(0.08, 0.06, 0.07) * r.randf_range(0.8, 1.2), Mat.STONE)
	b.box(head + Vector3(0.01, 0.055, 0.0), Vector3(0.07, 0.05, 0.06), Mat.STONE)
	var top := head + Vector3(r.randf_range(-0.03, 0.03), 0.5, r.randf_range(-0.03, 0.0))
	b.beam(head + Vector3(0, -0.04, 0), top, 0.019, 5, Mat.TIMBER, Mat.LOG_END)
	b.tint = Color(0.72, 0.6, 0.46)
	var knot := head.lerp(top, 0.78)
	var prev := Vector3.ZERO
	for i in 6:
		var a := TAU * i / 5.0
		var p := knot + Vector3(cos(a) * 0.026, i * 0.004, sin(a) * 0.026)
		if i > 0:
			b.beam(prev, p, 0.007, 3, Mat.CLOTH)
		prev = p
	b.beam(prev, prev + Vector3(0.03, -0.14, 0.02), 0.012, 3, Mat.CLOTH)
	b.beam(prev, prev + Vector3(-0.01, -0.1, 0.04), 0.009, 3, Mat.CLOTH)
	b.tint = Color.WHITE
	b.footprint = Vector2(0.5, 1.1)


## A spike at a village's edge (Chapter I, the judgment): a crooked pole
## cut green and sharpened, driven into a heap of dug earth wedged with
## stones, a rag of rope round it. Rough, by hand: nothing on it straight.
## Meta "tip" (Vector3): its point, where the head goes (Assault: a pixel
## sprite, as the figures).
static func _i_spike(b: _B) -> void:
	var r := b.rng
	b.tint = Color(0.85, 0.78, 0.7)
	b.prism(Vector3(0, -0.01, 0), 0.17, 0.05, 7, Mat.SOIL)
	b.prism(Vector3(0.03, 0.02, -0.02), 0.1, 0.04, 6, Mat.SOIL)
	b.tint = Color.WHITE
	for i in 4:
		var a := TAU * i / 4.0 + r.randf_range(-0.4, 0.4)
		b.box(Vector3(cos(a) * 0.1, 0.0, sin(a) * 0.1), Vector3(0.06, 0.045, 0.05) * r.randf_range(0.8, 1.2), Mat.STONE)
	# The pole: three lengths, each bent a little off the last; a stub of a
	# lopped branch halfway up.
	var foot := Vector3(0, -0.05, 0)
	var k1 := Vector3(r.randf_range(0.01, 0.03), 0.46, r.randf_range(-0.02, 0.01))
	var k2 := k1 + Vector3(r.randf_range(-0.03, 0.0), 0.42, r.randf_range(0.0, 0.03))
	var top := k2 + Vector3(r.randf_range(0.01, 0.025), 0.26, r.randf_range(-0.015, 0.0))
	b.beam(foot, k1, 0.034, 6, Mat.TIMBER)
	b.beam(k1, k2, 0.029, 6, Mat.TIMBER)
	b.beam(k2, top, 0.024, 5, Mat.TIMBER, Mat.LOG_END)
	b.beam(k1 + Vector3(0, 0.05, 0), k1 + Vector3(0.09, 0.12, 0.03), 0.011, 4, Mat.TIMBER, Mat.LOG_END)
	b.tint = Color(0.78, 0.66, 0.5)
	var prev := Vector3.ZERO
	for i in 6:
		var a := TAU * i / 5.0
		var p := foot.lerp(k1, 0.55) + Vector3(cos(a) * 0.04, i * 0.008, sin(a) * 0.04)
		if i > 0:
			b.beam(prev, p, 0.008, 3, Mat.CLOTH)
		prev = p
	b.beam(prev, prev + Vector3(0.02, -0.12, 0.04), 0.007, 3, Mat.CLOTH)
	b.tint = Color.WHITE
	b.meta["tip"] = top
	b.footprint = Vector2(0.36, 0.36)


## The leader's place: furs heaped on a bed of boughs under a hide stretched
## from two poles in front (+Z) down low behind, a stump to sit on in front
## of it, his spear stuck in the ground by it. Meta "seat" (Vector2, x z):
## where he sits; "bed": where he lies.
static func _i_leader_bed(b: _B) -> void:
	var r := b.rng
	b.tint = Color(0.55, 0.75, 0.48)
	b.box(Vector3(0, -0.012, -0.05), Vector3(0.52, 0.03, 0.68), Mat.TURF)
	b.tint = Color(0.5, 0.42, 0.36)
	b.xf = Transform3D(Basis(Vector3.UP, 0.15), Vector3(0, 0.016, -0.05))
	b.box(Vector3.ZERO, Vector3(0.4, 0.03, 0.56), Mat.HIDE)
	b.tint = Color(0.34, 0.3, 0.3)
	b.xf = Transform3D(Basis(Vector3.UP, -0.2), Vector3(0.03, 0.044, -0.1))
	b.box(Vector3.ZERO, Vector3(0.34, 0.025, 0.4), Mat.HIDE)
	b.xf = Transform3D.IDENTITY
	b.tint = Color.WHITE
	var fz := 0.3
	for x: float in [-0.33, 0.33]:
		_post(b, Vector3(x, -0.02, fz), 0.66 + r.randf_range(-0.03, 0.03), 0.018, 0.02)
		b.beam(Vector3(x, -0.02, -0.45), Vector3(x + r.randf_range(-0.02, 0.02), 0.32, -0.43), 0.012, 4, Mat.TIMBER)
	b.tint = Color(0.78, 0.66, 0.54)
	_sheet_quad(b, [Vector3(-0.37, 0.3, -0.44), Vector3(0.37, 0.3, -0.44),
		Vector3(0.37, 0.64, fz + 0.02), Vector3(-0.37, 0.64, fz + 0.02)], Mat.HIDE)
	b.tint = Color.WHITE
	var seat := Vector2(0.3, 0.52)
	b.beam(Vector3(seat.x, -0.02, seat.y), Vector3(seat.x, 0.15, seat.y), 0.075, 7, Mat.LOGS_V, Mat.LOG_END)
	var foot := Vector3(-0.44, -0.03, 0.42)
	var tip := foot + Vector3(0.05, 0.95, -0.04)
	b.beam(foot, tip, 0.011, 4, Mat.TIMBER)
	b.xf = Transform3D(Basis(Vector3.UP, 0.3), tip - Vector3(0, 0.01, 0))
	b.box(Vector3.ZERO, Vector3(0.035, 0.11, 0.012), Mat.METAL)
	b.xf = Transform3D.IDENTITY
	b.meta["seat"] = seat
	b.meta["bed"] = Vector2(0.0, -0.08)
	b.footprint = Vector2(0.85, 0.95)


# ---------------------------------------------------------------------------
# Parts
# ---------------------------------------------------------------------------

## Four walls of a w x d body from y0 to h (long sides along X).
static func _walls(b: _B, at: Vector3, w: float, d: float, y0: float, h: float, mat: int) -> void:
	b.begin_piece()
	var hh := h - y0
	b.rect(at + Vector3(-w * 0.5, y0, d * 0.5), Vector3.RIGHT, Vector3.UP, w, hh, Vector3.BACK, mat)
	b.rect(at + Vector3(w * 0.5, y0, -d * 0.5), Vector3.LEFT, Vector3.UP, w, hh, Vector3.FORWARD, mat)
	b.rect(at + Vector3(w * 0.5, y0, d * 0.5), Vector3.FORWARD, Vector3.UP, d, hh, Vector3.RIGHT, mat)
	b.rect(at + Vector3(-w * 0.5, y0, -d * 0.5), Vector3.BACK, Vector3.UP, d, hh, Vector3.LEFT, mat)
	b.end_piece()


## Gable triangles above the walls at both X ends.
static func _gable_fill(b: _B, at: Vector3, w: float, d: float, y0: float, h: float, pitch: float, mat: int) -> void:
	var rh := d * 0.5 * tan(pitch)
	var hh := h - y0
	for s: float in [1.0, -1.0]:
		var x := at.x + w * 0.5 * s
		b.poly([Vector3(x, h, at.z + d * 0.5), Vector3(x, h, at.z - d * 0.5), Vector3(x, h + rh, at.z)],
			[Vector2(0, hh), Vector2(d, hh), Vector2(d * 0.5, hh + rh)], Vector3(s, 0, 0), Vector2(d, hh + rh), mat)


static func _corner_posts(b: _B, w: float, d: float, h: float, r: float) -> void:
	for x: float in [-w * 0.5, w * 0.5]:
		for z: float in [-d * 0.5, d * 0.5]:
			b.beam(Vector3(x, 0, z), Vector3(x, h, z), r, 4, Mat.TIMBER)


## Gable roof over walls ending at `at.y`, ridge along X from x0 to x1.
## `under` is the material of the underside / edges (the roof material
## itself for thatch and turf, so their ragged eaves stay consistent).
## Returns the ridge height (model space).
static func _gable(b: _B, at: Vector3, x0: float, x1: float, d: float, pitch: float, over: float,
		mat: int, under: int, t := 0.07) -> float:
	b.begin_piece()
	var rh := d * 0.5 * tan(pitch)
	var oz := d * 0.5 + over
	var drop := over * tan(pitch)
	var slope := Vector2(oz, rh + drop).length()
	var l := x1 - x0
	var down := Vector3(0, -t, 0)
	for s: float in [1.0, -1.0]:
		var el := at + Vector3(x0, -drop, oz * s)
		var er := at + Vector3(x1, -drop, oz * s)
		var rr := at + Vector3(x1, rh, 0)
		var rl := at + Vector3(x0, rh, 0)
		var nrm := Vector3(0, oz, (rh + drop) * s).normalized()
		var uv := [Vector2(0, 0), Vector2(l, 0), Vector2(l, slope), Vector2(0, slope)]
		b.quad([el, er, rr, rl], uv, nrm, Vector2(l, slope), mat)
		b.quad([el + down, er + down, rr + down, rl + down], uv, -nrm, Vector2(l, slope), under)
		b.quad([el + down, er + down, er, el], [Vector2(0, 0), Vector2(l, 0), Vector2(l, t), Vector2(0, t)],
			Vector3(0, 0, s), Vector2(l, t), under)
		for e: float in [x0, x1]:
			var a := at + Vector3(e, -drop, oz * s)
			var c := at + Vector3(e, rh, 0)
			b.quad([a + down, c + down, c, a], [Vector2(0, 0), Vector2(slope, 0), Vector2(slope, t), Vector2(0, t)],
				Vector3(signf(e), 0, 0), Vector2(slope, t), under)
	b.end_piece()
	return at.y + rh


## Crossed sticks at a gable end: both roof slopes extended past the ridge.
static func _horns(b: _B, at: Vector3, x: float, d: float, pitch: float, k_down: float, k_up: float, r: float) -> void:
	var rh := d * 0.5 * tan(pitch)
	var ridge := at + Vector3(x, rh + r, 0)
	var l := Vector2(d * 0.5, rh).length()
	var prev := b.stage
	b.stage = STAGE_DETAILS # crowns the finished roof
	for s: float in [1.0, -1.0]:
		var dn := Vector3(0, -rh, d * 0.5 * s).normalized()
		b.beam(ridge + dn * l * k_down, ridge - dn * l * k_up, r, 4, Mat.TIMBER)
	b.stage = prev


## Single roof slope along X, high edge at (z_hi, y_hi), low eave at (z_lo, y_lo).
static func _lean(b: _B, x0: float, x1: float, z_hi: float, y_hi: float, z_lo: float, y_lo: float,
		mat: int, under: int, t := 0.06) -> void:
	b.begin_piece()
	var slope := Vector2(z_lo - z_hi, y_hi - y_lo).length()
	var l := x1 - x0
	var lo_l := Vector3(x0, y_lo, z_lo)
	var lo_r := Vector3(x1, y_lo, z_lo)
	var hi_r := Vector3(x1, y_hi, z_hi)
	var hi_l := Vector3(x0, y_hi, z_hi)
	var nrm := Vector3(0, z_lo - z_hi, y_hi - y_lo).normalized()
	var uv := [Vector2(0, 0), Vector2(l, 0), Vector2(l, slope), Vector2(0, slope)]
	var down := Vector3(0, -t, 0)
	b.quad([lo_l, lo_r, hi_r, hi_l], uv, nrm, Vector2(l, slope), mat)
	b.quad([lo_l + down, lo_r + down, hi_r + down, hi_l + down], uv, -nrm, Vector2(l, slope), under)
	b.quad([lo_l + down, lo_r + down, lo_r, lo_l], [Vector2(0, 0), Vector2(l, 0), Vector2(l, t), Vector2(0, t)],
		Vector3.BACK, Vector2(l, t), under)
	b.quad([hi_l + down, hi_r + down, hi_r, hi_l], [Vector2(0, 0), Vector2(l, 0), Vector2(l, t), Vector2(0, t)],
		Vector3.FORWARD, Vector2(l, t), under)
	b.end_piece()


## Flat rectangle centered (horizontally) on `bottom`, on a face with normal nn.
static func _rect_on(b: _B, bottom: Vector3, along: Vector3, nn: Vector3, w: float, h: float, mat: int) -> void:
	b.rect(bottom - along * w * 0.5, along, Vector3.UP, w, h, nn, mat)


## Stacked logs lying along `axis` (pyramid of `rows`), centered on `at`.
static func _log_pile(b: _B, at: Vector3, axis: Vector3, length: float, r: float, rows: int) -> void:
	var side := axis.cross(Vector3.UP).normalized()
	for row in rows:
		var n := rows - row
		for i in n:
			var off := side * (float(i) - (n - 1) * 0.5) * r * 2.05 + Vector3(0, r + row * r * 1.75, 0)
			var jit := axis * b.rng.randf_range(-0.03, 0.03)
			b.beam(at + off + jit - axis * length * 0.5, at + off + jit + axis * length * 0.5, r, 6, Mat.LOGS_H, Mat.LOG_END)


## Hip roof over a w x d body (ridge along X): all four slopes at `pitch`,
## eaves `over` past the walls (at.y = wall top), `t` thick, with underside
## and edges. `open` > 0 leaves that share of the slopes' height open at the
## top (an open ridge, its inner edges shown). Returns [height, half x,
## half z] of the top: the ridge of a closed roof, else the opening.
static func _hip(b: _B, at: Vector3, w: float, d: float, pitch: float, over: float,
		mat: int, under: int, t := 0.08, open := 0.0) -> Array:
	b.begin_piece()
	var hx := w * 0.5 + over
	var hz := d * 0.5 + over
	var ye := at.y - over * tan(pitch)
	var rh := hz * tan(pitch)
	var rx := maxf(hx - hz, 0.0)
	var cx := rx + hz * open
	var cz := hz * open
	var yc := ye + rh * (1.0 - open)
	var c := Vector3(at.x, 0, at.z)
	var e0 := c + Vector3(-hx, ye, hz)
	var e1 := c + Vector3(hx, ye, hz)
	var e2 := c + Vector3(hx, ye, -hz)
	var e3 := c + Vector3(-hx, ye, -hz)
	var k0 := c + Vector3(-cx, yc, cz)
	var k1 := c + Vector3(cx, yc, cz)
	var k2 := c + Vector3(cx, yc, -cz)
	var k3 := c + Vector3(-cx, yc, -cz)
	var sl := Vector2(hz, rh).length()
	var v := sl * (1.0 - open)
	var down := Vector3(0, -t, 0)
	# Front and back slopes, then the hip ends: eave edge up to the top edge.
	var faces := [
		[[e0, e1, k1, k0], Vector3(0, hz, rh), 2.0 * hx, hx - cx],
		[[e2, e3, k3, k2], Vector3(0, hz, -rh), 2.0 * hx, hx - cx],
		[[e1, e2, k2, k1], Vector3(rh, hz, 0), 2.0 * hz, hz - cz],
		[[e3, e0, k0, k3], Vector3(-rh, hz, 0), 2.0 * hz, hz - cz],
	]
	for fc: Array in faces:
		var q: Array = fc[0]
		var nrm: Vector3 = (fc[1] as Vector3).normalized()
		var l: float = fc[2]
		var inset: float = fc[3]
		var uv := [Vector2(0, 0), Vector2(l, 0), Vector2(l - inset, v), Vector2(inset, v)]
		b.quad(q, uv, nrm, Vector2(l, sl), mat)
		b.quad([q[0] + down, q[1] + down, q[2] + down, q[3] + down], uv, -nrm, Vector2(l, sl), under)
	var ring := [e0, e1, e2, e3]
	for i in 4:
		var a: Vector3 = ring[i]
		var e: Vector3 = ring[(i + 1) % 4]
		var l := a.distance_to(e)
		var out := (a + e) * 0.5 - c
		out.y = 0.0
		b.quad([a + down, e + down, e, a], [Vector2(0, 0), Vector2(l, 0), Vector2(l, t), Vector2(0, t)],
			out.normalized(), Vector2(l, t), under)
	if open > 0.0:
		var top := [k0, k1, k2, k3]
		for i in 4:
			var a: Vector3 = top[i]
			var e: Vector3 = top[(i + 1) % 4]
			var l := a.distance_to(e)
			var inward := c - (a + e) * 0.5
			inward.y = 0.0
			b.quad([a + down, e + down, e, a], [Vector2(0, 0), Vector2(l, 0), Vector2(l, t), Vector2(0, t)],
				inward.normalized(), Vector2(l, t), under)
	b.end_piece()
	return [yc, cx, cz]


## Curved (barrel) roof along X from x0 to x1: a half-ellipse vault over a span
## `d` (centered on at.z), `rise` above at.y (the eaves' height), eaves `over`
## past the span, `segs` strips, `t` thick. UV.y runs up from both eaves, so
## thatch frays at both. Returns the crown height.
static func _arch(b: _B, at: Vector3, x0: float, x1: float, d: float, rise: float, over: float,
		segs: int, mat: int, under: int, t := 0.07) -> float:
	b.begin_piece()
	var hz := d * 0.5 + over
	var pts: Array[Vector2] = [] # (z, y)
	for i in segs + 1:
		var a := PI * float(i) / segs
		pts.append(Vector2(cos(a) * hz, at.y + sin(a) * rise))
	var acc: Array[float] = [0.0]
	for i in segs:
		acc.append(acc[i] + pts[i].distance_to(pts[i + 1]))
	var total: float = acc[segs]
	var l := x1 - x0
	var down := Vector3(0, -t, 0)
	for i in segs:
		var p0 := pts[i]
		var p1 := pts[i + 1]
		var v0 := minf(acc[i], total - acc[i])
		var v1 := minf(acc[i + 1], total - acc[i + 1])
		var mid := (p0 + p1) * 0.5
		var nrm := Vector3(0, (mid.y - at.y) / (rise * rise), mid.x / (hz * hz)).normalized()
		var q := [Vector3(x0, p0.y, at.z + p0.x), Vector3(x1, p0.y, at.z + p0.x),
			Vector3(x1, p1.y, at.z + p1.x), Vector3(x0, p1.y, at.z + p1.x)]
		var uv := [Vector2(0, v0), Vector2(l, v0), Vector2(l, v1), Vector2(0, v1)]
		b.quad(q, uv, nrm, Vector2(l, total), mat)
		b.quad([q[0] + down, q[1] + down, q[2] + down, q[3] + down], uv, -nrm, Vector2(l, total), under)
	for s: float in [1.0, -1.0]:
		var ez := at.z + hz * s
		b.quad([Vector3(x0, at.y - t, ez), Vector3(x1, at.y - t, ez), Vector3(x1, at.y, ez), Vector3(x0, at.y, ez)],
			[Vector2(0, 0), Vector2(l, 0), Vector2(l, t), Vector2(0, t)], Vector3(0, 0, s), Vector2(l, t), under)
	b.end_piece()
	return at.y + rise


## A post from `base` up `h`, leaning a little at random (hand-built).
static func _post(b: _B, base: Vector3, h: float, r: float, lean := 0.03) -> Vector3:
	var top := base + Vector3(b.rng.randf_range(-lean, lean), h, b.rng.randf_range(-lean, lean))
	b.beam(base, top, r, 5, Mat.TIMBER, Mat.LOG_END)
	return top


## Both faces of an upright rectangle (cloth, wattle, boards seen from both
## sides), centered on `bottom`.
static func _sheet(b: _B, bottom: Vector3, along: Vector3, nn: Vector3, w: float, h: float, mat: int) -> void:
	b.begin_piece()
	_rect_on(b, bottom + nn * 0.004, along, nn, w, h, mat)
	_rect_on(b, bottom - nn * 0.004, -along, -nn, w, h, mat)
	b.end_piece()


## Both faces of a quad p0..p3 (p0 - p1 is the lower, free edge: cloth frays
## there).
static func _sheet_quad(b: _B, p: Array, mat: int) -> void:
	b.begin_piece()
	var p0: Vector3 = p[0]
	var w := p0.distance_to(p[1])
	var h := p0.distance_to(p[3])
	var n := ((p[1] as Vector3) - p0).cross((p[3] as Vector3) - p0).normalized()
	var uv := [Vector2(0, 0), Vector2(w, 0), Vector2(w, h), Vector2(0, h)]
	b.quad(p, uv, n, Vector2(w, h), mat)
	b.quad(p, uv, -n, Vector2(w, h), mat)
	b.end_piece()


## Stairs (along Z) from a top edge down to the ground: two stringers, treads.
static func _stairs(b: _B, top: Vector3, bottom: Vector3, width: float) -> void:
	var side := Vector3.RIGHT * width * 0.5
	for s: float in [-1.0, 1.0]:
		b.beam(top + side * s, bottom + side * s, 0.018, 4, Mat.TIMBER)
	var n := maxi(2, int(top.y / 0.08))
	for i in range(1, n + 1):
		var p := top.lerp(bottom, float(i) / (n + 1))
		b.box(p - Vector3(0, 0.012, 0), Vector3(width, 0.024, 0.07), Mat.PLANKS)


static func _ladder(b: _B, a: Vector3, e: Vector3, w: float) -> void:
	var dir := (e - a).normalized()
	var side := dir.cross(Vector3.UP).normalized() if absf(dir.y) < 0.99 else Vector3.RIGHT
	for s: float in [-0.5, 0.5]:
		b.beam(a + side * w * s, e + side * w * s, 0.014, 4, Mat.TIMBER)
	var n := maxi(2, int(a.distance_to(e) / 0.09))
	for i in range(1, n):
		var p := a.lerp(e, float(i) / n)
		b.beam(p - side * w * 0.5, p + side * w * 0.5, 0.01, 4, Mat.TIMBER)


## Post-and-rail fence from a to e, slightly crooked.
static func _fence(b: _B, a: Vector3, e: Vector3, h := 0.16) -> void:
	var n := maxi(1, int(ceil(a.distance_to(e) / 0.28)))
	for i in n + 1:
		var p := a.lerp(e, float(i) / n)
		b.beam(p, p + Vector3(b.rng.randf_range(-0.012, 0.012), h + b.rng.randf_range(-0.02, 0.02), 0), 0.014, 4, Mat.TIMBER)
	for y: float in [h * 0.45, h * 0.85]:
		b.beam(a + Vector3(0, y, 0), e + Vector3(0, y + b.rng.randf_range(-0.015, 0.015), 0), 0.01, 4, Mat.TIMBER)


static func _barrel(b: _B, at: Vector3, r: float, h: float) -> void:
	b.begin_piece()
	b.frustum(at, r * 0.86, r, h * 0.5, 8, Mat.PLANKS)
	b.frustum(at + Vector3(0, h * 0.5, 0), r, r * 0.86, h * 0.5, 8, Mat.PLANKS)
	b.prism(at + Vector3(0, h - 0.004, 0), r * 0.86, 0.004, 8, Mat.LOG_END)
	for y: float in [0.2, 0.8]:
		b.frustum(at + Vector3(0, h * y - 0.008, 0), r * 0.95 + 0.004, r * 0.95 + 0.004, 0.016, 8, Mat.METAL)
	b.end_piece()


## Wicker basket heaped with `fill` (berries, roots, fish ...).
static func _basket(b: _B, at: Vector3, r: float, h: float, fill: Color) -> void:
	b.begin_piece()
	b.frustum(at, r * 0.78, r, h, 8, Mat.WATTLE)
	b.tint = fill
	b.frustum(at + Vector3(0, h, 0), r * 0.96, r * 0.25, h * 0.45, 8, Mat.CLOTH)
	b.tint = Color.WHITE
	b.end_piece()


static func _sack(b: _B, at: Vector3, r: float, h: float) -> void:
	b.begin_piece()
	b.tint = BURLAP
	b.frustum(at, r, r * 1.06, h * 0.62, 7, Mat.CLOTH)
	b.frustum(at + Vector3(0, h * 0.62, 0), r * 1.06, r * 0.28, h * 0.38, 7, Mat.CLOTH)
	b.tint = Color.WHITE
	b.end_piece()


## An upright bundle of cut reed, tied a little below the middle.
static func _bundle(b: _B, at: Vector3, r: float, h: float) -> void:
	b.begin_piece()
	var top := at + Vector3(b.rng.randf_range(-0.05, 0.05), h, b.rng.randf_range(-0.05, 0.05))
	b.beam(at, top, r, 6, Mat.THATCH, Mat.THATCH)
	var dir := (top - at).normalized()
	var m := at.lerp(top, 0.42)
	b.beam(m - dir * 0.016, m + dir * 0.016, r * 1.15, 6, Mat.TIMBER)
	b.end_piece()


static func _cattail(b: _B, at: Vector3, h: float) -> void:
	b.begin_piece()
	var top := at + Vector3(b.rng.randf_range(-0.04, 0.04), h, b.rng.randf_range(-0.04, 0.04))
	var dir := (top - at).normalized()
	b.tint = Color(0.62, 0.8, 0.45)
	b.beam(at, top, 0.012, 3, Mat.TURF)
	b.tint = Color.WHITE
	b.beam(top - dir * 0.09, top - dir * 0.01, 0.022, 4, Mat.TIMBER)
	b.end_piece()


## Cart wheel: a disc of boards (spokes) around a metal hub, facing `axis`.
static func _wheel(b: _B, at: Vector3, r: float, axis: Vector3) -> void:
	b.begin_piece()
	b.beam(at - axis * 0.018, at + axis * 0.018, r, 10, Mat.TIMBER, Mat.PLANKS)
	b.beam(at - axis * 0.04, at + axis * 0.04, r * 0.22, 6, Mat.METAL)
	b.end_piece()


## A patch of open water at ground level (irregular oval) with lily pads.
static func _water(b: _B, c: Vector3, rx: float, rz: float, pads: int) -> void:
	b.begin_piece()
	var n := 16
	var ring: Array[Vector3] = []
	for i in n:
		var a := TAU * i / n
		var k := b.rng.randf_range(0.82, 1.08)
		ring.append(Vector3(c.x + cos(a) * rx * k, c.y + 0.012, c.z + sin(a) * rz * k))
	var mid := Vector3(c.x, c.y + 0.012, c.z)
	var size := Vector2(rx * 2.0, rz * 2.0)
	var uc := Vector2(rx, rz)
	for i in n:
		var p0 := ring[i]
		var p1 := ring[(i + 1) % n]
		b.tri(mid, p0, p1, uc, uc + Vector2(p0.x - c.x, p0.z - c.z), uc + Vector2(p1.x - c.x, p1.z - c.z),
			Vector3.UP, size, Mat.WATER)
	b.tint = Color(0.7, 0.95, 0.55)
	for i in pads:
		var a := b.rng.randf() * TAU
		var k := b.rng.randf_range(0.35, 0.75)
		b.prism(Vector3(c.x + cos(a) * rx * k, c.y + 0.014, c.z + sin(a) * rz * k), b.rng.randf_range(0.035, 0.05), 0.004, 7, Mat.TURF)
	b.tint = Color.WHITE
	b.end_piece()


## A small plank boat on the water, bow toward +Z: hull sides around a dark
## inside, a thwart across.
static func _boat(b: _B, at: Vector3, l: float) -> void:
	b.begin_piece()
	var n := 12
	var hw := 0.14
	var rim: Array[Vector3] = []
	var keel: Array[Vector3] = []
	for i in n:
		var a := TAU * i / n
		var x := sin(a) * hw * (1.0 - 0.35 * absf(cos(a)))
		var z := cos(a) * l * 0.5
		rim.append(at + Vector3(x, 0.1, z))
		keel.append(at + Vector3(x * 0.6, 0.015, z * 0.88))
	for i in n:
		var j := (i + 1) % n
		var mid := (rim[i] + rim[j]) * 0.5 - at
		mid.y = 0.0
		b.quad([keel[i], keel[j], rim[j], rim[i]], [Vector2(0, 0), Vector2(0.1, 0), Vector2(0.1, 0.09), Vector2(0, 0.09)],
			(mid.normalized() + Vector3(0, -0.3, 0)).normalized(), Vector2(0.1, 0.09), Mat.PLANKS)
		b.tri(at + Vector3(0, 0.04, 0), rim[j] - Vector3(0, 0.02, 0), rim[i] - Vector3(0, 0.02, 0),
			Vector2(0, 0), Vector2(0.1, 0), Vector2(0, 0.1), Vector3.UP, Vector2(0.2, 0.2), Mat.DARK)
	b.box(at + Vector3(0, 0.06, 0.05), Vector3(hw * 1.7, 0.02, 0.06), Mat.PLANKS)
	b.beam(at + Vector3(-0.05, 0.1, -0.1), at + Vector3(0.2, 0.06, -0.55), 0.01, 4, Mat.TIMBER) # oar
	b.end_piece()


static func _lantern(b: _B, at: Vector3) -> void:
	b.begin_piece()
	var prev := b.stage
	b.stage = STAGE_DETAILS
	b.box(at, Vector3(0.07, 0.09, 0.07), Mat.FLAME)
	b.box(at + Vector3(0, 0.09, 0), Vector3(0.09, 0.025, 0.09), Mat.TIMBER)
	b.beam(at + Vector3(0, 0.115, 0), at + Vector3(0, 0.2, 0), 0.008, 3, Mat.DARK)
	b.stage = prev
	b.end_piece()


## A pair of antlers on a skull (tint them with BONE).
static func _antlers(b: _B, at: Vector3, s: float) -> void:
	b.begin_piece()
	var prev := b.stage
	b.stage = STAGE_DETAILS
	for e: float in [-1.0, 1.0]:
		var p1 := at + Vector3(e * s * 0.45, s * 0.65, 0)
		b.beam(at, p1, 0.02, 4, Mat.CLOTH)
		b.beam(p1, p1 + Vector3(e * s * 0.35, s * 0.4, 0), 0.016, 4, Mat.CLOTH)
		b.beam(p1, p1 + Vector3(-e * s * 0.12, s * 0.42, 0), 0.015, 4, Mat.CLOTH)
		var m := at.lerp(p1, 0.5)
		b.beam(m, m + Vector3(e * s * 0.38, s * 0.12, 0), 0.014, 4, Mat.CLOTH)
	b.box(at + Vector3(0, -0.05, 0), Vector3(0.08, 0.07, 0.05), Mat.CLOTH)
	b.stage = prev
	b.end_piece()


static func _haystack(b: _B, at: Vector3, k: float) -> void:
	b.begin_piece()
	var rings := [[0.32, 0.0], [0.34, 0.16], [0.26, 0.34], [0.0, 0.5]]
	for i in rings.size() - 1:
		b.frustum(at + Vector3(0, rings[i][1] * k, 0), rings[i][0] * k, rings[i + 1][0] * k,
			(rings[i + 1][1] - rings[i][1]) * k, 9, Mat.THATCH)
	b.end_piece()


## A block from (x0, y0, z0) to (x1, y1, z1) without a bottom: its front
## (+z) and top tinted `cut` (freshly cut faces), its other sides
## `weathered`.
static func _block(b: _B, x0: float, x1: float, z0: float, z1: float, y0: float, y1: float,
		weathered: Color, cut: Color, mat: int) -> void:
	b.begin_piece()
	var w := x1 - x0
	var dd := z1 - z0
	var h := y1 - y0
	var prev := b.tint
	b.tint = weathered
	b.rect(Vector3(x1, y0, z0), Vector3.LEFT, Vector3.UP, w, h, Vector3.FORWARD, mat)
	b.rect(Vector3(x1, y0, z1), Vector3.FORWARD, Vector3.UP, dd, h, Vector3.RIGHT, mat)
	b.rect(Vector3(x0, y0, z0), Vector3.BACK, Vector3.UP, dd, h, Vector3.LEFT, mat)
	b.tint = cut
	b.rect(Vector3(x0, y0, z1), Vector3.RIGHT, Vector3.UP, w, h, Vector3.BACK, mat)
	b.rect(Vector3(x0, y1, z1), Vector3.RIGHT, Vector3.FORWARD, w, dd, Vector3.UP, mat)
	b.tint = prev
	b.end_piece()


## How much finer than cut stone a rough rock's surface is laid out (its
## stone courses come out this much broader: strata, not masonry).
const ROCK_GRAIN := 0.4


## A rough lump of rock standing on `at`: `sides` uneven faces, `rx` x `rz`
## across at the foot, bulging a little at mid height, narrower and a little
## off center on top, `h` high. Its top is turf (`turf`) or bare rock.
static func _rough_rock(b: _B, at: Vector3, rx: float, rz: float, h: float, sides: int, turf: bool, mat := Mat.STONE) -> void:
	b.begin_piece()
	var grain := ROCK_GRAIN if mat == Mat.STONE else 1.0
	var shift := Vector3(b.rng.randf_range(-0.15, 0.15) * rx, 0.0, b.rng.randf_range(-0.15, 0.15) * rz)
	var rings: Array = [[], [], []]
	for i in sides:
		var a := TAU * (i + b.rng.randf_range(-0.2, 0.2)) / sides
		var dir := Vector3(cos(a) * rx, 0.0, sin(a) * rz) * b.rng.randf_range(0.86, 1.08)
		rings[0].append(at + dir)
		rings[1].append(at + dir * b.rng.randf_range(0.9, 1.02) + shift * 0.5 + Vector3(0, h * b.rng.randf_range(0.5, 0.62), 0))
		rings[2].append(at + dir * b.rng.randf_range(0.42, 0.58) + shift + Vector3(0, h * b.rng.randf_range(0.88, 1.0), 0))
	var circ := TAU * maxf(rx, rz)
	for r in 2:
		var lo: Array = rings[r]
		var hi: Array = rings[r + 1]
		for i in sides:
			var j := (i + 1) % sides
			var q := [lo[i], lo[j], hi[j], hi[i]]
			var nn: Vector3 = ((q[1] as Vector3) - q[0]).cross((q[3] as Vector3) - q[0])
			var out: Vector3 = ((q[0] as Vector3) + q[2]) * 0.5 - at
			out.y = 0.0
			if nn.dot(out) < 0.0:
				nn = -nn
			# (UV shrunk: the stone's courses come out as broad strata.)
			var u0 := circ * i / sides * grain
			var u1 := circ * (i + 1) / sides * grain
			var v0 := (0.0 if r == 0 else h * 0.55) * grain
			var v1 := (h * 0.55 if r == 0 else h) * grain
			b.quad(q, [Vector2(u0, v0), Vector2(u1, v0), Vector2(u1, v1), Vector2(u0, v1)], nn.normalized(),
				Vector2(circ, h) * grain, mat)
	var top: Array = rings[2]
	var mid := Vector3.ZERO
	for p: Vector3 in top:
		mid += p
	mid /= sides
	var prev := b.tint
	if turf:
		b.tint = Color(0.85, 1.0, 0.7)
	var size := Vector2(rx * 2.0, rz * 2.0)
	for i in sides:
		var p0: Vector3 = top[i]
		var p1: Vector3 = top[(i + 1) % sides]
		# (UV well away from 0: turf frays only along an edge at v = 0.)
		b.tri(mid, p0, p1, Vector2(1.0, 1.0), Vector2(1.0 + p0.x - mid.x, 1.0 + p0.z - mid.z),
			Vector2(1.0 + p1.x - mid.x, 1.0 + p1.z - mid.z), Vector3.UP, size, Mat.TURF if turf else mat)
	b.tint = prev
	b.end_piece()


## Strakes from the keel up to the gunwale of a finished hull (_hull).
const HULL_STRAKES := 4


## A point on a hull's side (_hull): `x` along it from its middle, `t` of
## the way from the keel (0) up to the gunwale (1), on side `s` (+1: +z).
## Round in the middle, narrowing to the stem and stern, the sheer rising
## toward the ends.
static func _hull_point(at: Vector3, l: float, bw: float, h: float, x: float, t: float, s: float) -> Vector3:
	var e := clampf(x / (l * 0.5), -1.0, 1.0)
	var hw := bw * 0.5 * sqrt(maxf(1.0 - e * e, 0.0))
	var sheer := h * (1.0 + 0.35 * e * e)
	return at + Vector3(x, sheer * t, s * hw * (1.0 - (1.0 - t) * (1.0 - t)))


## A boat's hull along X, the middle of its keel at `at`: `l` long, `bw`
## across, `h` deep (more at the ends). Keel, stem and stern posts, `ribs`
## frames and the lower `planked` of HULL_STRAKES strakes, each lapped over
## the one below (darker inside). All of them: a finished boat.
static func _hull(b: _B, at: Vector3, l: float, bw: float, h: float, ribs: int, planked: int) -> void:
	var half := l * 0.5
	b.beam(at + Vector3(-half - 0.015, -0.012, 0), at + Vector3(half + 0.015, -0.012, 0), 0.016, 4, Mat.TIMBER)
	for s: float in [-1.0, 1.0]:
		var top := _hull_point(at, l, bw, h, half * s, 1.0, 1.0)
		b.beam(at + Vector3(half * s, -0.012, 0), top + Vector3(0.035 * s, 0.03, 0), 0.014, 4, Mat.TIMBER)
	for i in ribs:
		var x := lerpf(-half * 0.78, half * 0.78, float(i) / maxf(ribs - 1, 1))
		for s: float in [-1.0, 1.0]:
			b.begin_piece()
			var prev := _hull_point(at, l, bw, h, x, 0.0, s)
			for k in range(1, 5):
				var p := _hull_point(at, l, bw, h, x, k / 4.0, s * 0.93)
				b.beam(prev, p, 0.008, 4, Mat.PLANKS)
				prev = p
			b.end_piece()
	var segs := 8
	var inside := Color(0.74, 0.7, 0.66)
	var outside := b.tint
	for k in mini(planked, HULL_STRAKES):
		var t0 := float(k) / HULL_STRAKES
		var t1 := minf(float(k + 1) / HULL_STRAKES + 0.04, 1.0)
		var u0 := k * 0.11
		for s: float in [-1.0, 1.0]:
			b.begin_piece()
			for j in segs:
				var xa := lerpf(-half, half, float(j) / segs)
				var xb := lerpf(-half, half, float(j + 1) / segs)
				var q := [_hull_point(at, l, bw, h, xa, t0, s), _hull_point(at, l, bw, h, xb, t0, s),
					_hull_point(at, l, bw, h, xb, t1, s), _hull_point(at, l, bw, h, xa, t1, s)]
				var nn: Vector3 = ((q[1] as Vector3) - q[0]).cross((q[3] as Vector3) - q[0])
				if nn.length_squared() < 1e-10:
					nn = Vector3(0, 0, s)
				if nn.z * s < 0.0:
					nn = -nn
				nn = nn.normalized()
				var uv := [Vector2(u0, xa + half), Vector2(u0, xb + half), Vector2(u0 + 0.06, xb + half), Vector2(u0 + 0.06, xa + half)]
				b.quad(q, uv, nn, Vector2(0.06, l), Mat.PLANKS)
				b.tint = inside
				b.quad(q, uv, -nn, Vector2(0.06, l), Mat.PLANKS)
				b.tint = outside
			b.end_piece()
	if planked >= HULL_STRAKES:
		for s: float in [-1.0, 1.0]:
			b.begin_piece()
			for j in segs:
				var xa := lerpf(-half, half, float(j) / segs)
				var xb := lerpf(-half, half, float(j + 1) / segs)
				b.beam(_hull_point(at, l, bw, h, xa, 1.0, s), _hull_point(at, l, bw, h, xb, 1.0, s), 0.01, 4, Mat.TIMBER)
			b.end_piece()


# ---------------------------------------------------------------------------
# Builder
# ---------------------------------------------------------------------------

class _B:
	var rng := RandomNumberGenerator.new()
	var xf := Transform3D.IDENTITY
	var tint := Color.WHITE
	var footprint := Vector2.ONE
	## Footprint outline (model units, XZ) where it is no plain rectangle.
	var footprint_poly := PackedVector2Array()
	## True: new geometry goes to the attached part instead of the base shape.
	var attached := false
	## Build stage of new geometry; -1 = from its material (STAGE_OF_MAT).
	var stage := -1
	## Current piece (see the header) and how deep in nested primitive calls
	## we are: only the outermost call starts a new piece.
	var piece := -1
	var _depth := 0
	## Extra meta on both meshes (e.g. "yard": where the clan hall's fire burns).
	var meta := {}
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var uv := PackedVector2Array()
	var uv2 := PackedVector2Array()
	var col := PackedColorArray()
	var st := PackedInt32Array()
	var dst := PackedInt32Array()
	var pc := PackedInt32Array()
	var dpc := PackedInt32Array()
	var dv := PackedVector3Array()
	var dn := PackedVector3Array()
	var duv := PackedVector2Array()
	var duv2 := PackedVector2Array()
	var dcol := PackedColorArray()

	## Groups everything drawn until end_piece() into one piece (nests: an
	## inner group joins the outer one).
	func begin_piece() -> void:
		if _depth == 0:
			piece += 1
		_depth += 1

	func end_piece() -> void:
		_depth -= 1

	## One triangle facing `nn` (winding fixed to Godot's front face).
	func tri(a: Vector3, b: Vector3, c: Vector3, ua: Vector2, ub: Vector2, uc: Vector2, nn: Vector3, size: Vector2, mat: int) -> void:
		a = xf * a
		b = xf * b
		c = xf * c
		nn = (xf.basis * nn).normalized()
		if (b - a).cross(c - a).dot(nn) > 0.0:
			var t := b
			b = c
			c = t
			var tu := ub
			ub = uc
			uc = tu
		var cc := Color(tint.r, tint.g, tint.b, (float(mat) + 0.5) / MAT_SLOTS)
		var sg: int = stage if stage >= 0 else int(STAGE_OF_MAT.get(mat, 1))
		if _depth == 0:
			piece += 1 # a lone triangle is a piece of its own
		for p: Array in [[a, ua], [b, ub], [c, uc]]:
			if attached:
				dv.append(p[0])
				dn.append(nn)
				duv.append(p[1])
				duv2.append(size)
				dcol.append(cc)
				dst.append(sg)
				dpc.append(piece)
			else:
				v.append(p[0])
				n.append(nn)
				uv.append(p[1])
				uv2.append(size)
				col.append(cc)
				st.append(sg)
				pc.append(piece)

	func quad(p: Array, u: Array, nn: Vector3, size: Vector2, mat: int) -> void:
		begin_piece()
		tri(p[0], p[1], p[2], u[0], u[1], u[2], nn, size, mat)
		tri(p[0], p[2], p[3], u[0], u[2], u[3], nn, size, mat)
		end_piece()

	func poly(p: Array, u: Array, nn: Vector3, size: Vector2, mat: int) -> void:
		begin_piece()
		for i in range(1, p.size() - 1):
			tri(p[0], p[i], p[i + 1], u[0], u[i], u[i + 1], nn, size, mat)
		end_piece()

	## Rectangle from `o` along ax (w) and ay (h).
	func rect(o: Vector3, ax: Vector3, ay: Vector3, w: float, h: float, nn: Vector3, mat: int) -> void:
		quad([o, o + ax * w, o + ax * w + ay * h, o + ay * h],
			[Vector2(0, 0), Vector2(w, 0), Vector2(w, h), Vector2(0, h)], nn, Vector2(w, h), mat)

	## Box standing on `c` (bottom center): 4 sides + top.
	func box(c: Vector3, s: Vector3, mat: int) -> void:
		begin_piece()
		var hx := s.x * 0.5
		var hz := s.z * 0.5
		rect(c + Vector3(-hx, 0, hz), Vector3.RIGHT, Vector3.UP, s.x, s.y, Vector3.BACK, mat)
		rect(c + Vector3(hx, 0, -hz), Vector3.LEFT, Vector3.UP, s.x, s.y, Vector3.FORWARD, mat)
		rect(c + Vector3(hx, 0, hz), Vector3.FORWARD, Vector3.UP, s.z, s.y, Vector3.RIGHT, mat)
		rect(c + Vector3(-hx, 0, -hz), Vector3.BACK, Vector3.UP, s.z, s.y, Vector3.LEFT, mat)
		rect(c + Vector3(-hx, s.y, hz), Vector3.RIGHT, Vector3.FORWARD, s.x, s.z, Vector3.UP, mat)
		end_piece()

	## n-sided prism from a to e (posts, beams, logs) with end caps.
	func beam(a: Vector3, e: Vector3, r: float, sides: int, mat: int, cap_mat := -1) -> void:
		var dv := e - a
		var l := dv.length()
		if l < 1e-4:
			return
		begin_piece()
		var dir := dv / l
		var ref := Vector3.UP if absf(dir.y) < 0.9 else Vector3.RIGHT
		var ux := dir.cross(ref).normalized()
		var uy := ux.cross(dir).normalized()
		var seg := TAU * r / sides
		var off := PI / sides
		var cm := mat if cap_mat < 0 else cap_mat
		var prev := stage
		if stage < 0:
			stage = int(STAGE_OF_MAT.get(mat, 1)) # end caps go up with the beam
		for i in sides:
			var a0 := TAU * i / sides + off
			var a1 := TAU * (i + 1) / sides + off
			var o0 := (ux * cos(a0) + uy * sin(a0)) * r
			var o1 := (ux * cos(a1) + uy * sin(a1)) * r
			var am := (a0 + a1) * 0.5
			quad([a + o0, a + o1, e + o1, e + o0],
				[Vector2(seg * i, 0), Vector2(seg * (i + 1), 0), Vector2(seg * (i + 1), l), Vector2(seg * i, l)],
				ux * cos(am) + uy * sin(am), Vector2(seg * sides, l), mat)
			var c0 := Vector2(r, r) + Vector2(cos(a0), sin(a0)) * r
			var c1 := Vector2(r, r) + Vector2(cos(a1), sin(a1)) * r
			tri(a, a + o0, a + o1, Vector2(r, r), c0, c1, -dir, Vector2(r * 2, r * 2), cm)
			tri(e, e + o0, e + o1, Vector2(r, r), c0, c1, dir, Vector2(r * 2, r * 2), cm)
		stage = prev
		end_piece()

	## Upright prism (n sides) with a top cap.
	func prism(c: Vector3, r: float, h: float, sides: int, mat: int) -> void:
		begin_piece()
		frustum(c, r, r, h, sides, mat)
		var top := c + Vector3(0, h, 0)
		for i in sides:
			var a0 := TAU * i / sides
			var a1 := TAU * (i + 1) / sides
			tri(top, top + Vector3(cos(a0), 0, sin(a0)) * r, top + Vector3(cos(a1), 0, sin(a1)) * r,
				Vector2(r, r), Vector2(r, r) + Vector2(cos(a0), sin(a0)) * r, Vector2(r, r) + Vector2(cos(a1), sin(a1)) * r,
				Vector3.UP, Vector2(r * 2, r * 2), mat)
		end_piece()

	## Side of an upright frustum (r1 = 0: cone). UV y runs up from the base.
	func frustum(c: Vector3, r0: float, r1: float, h: float, sides: int, mat: int) -> void:
		var circ := TAU * maxf(r0, r1)
		var seg := circ / sides
		var sl := Vector2(h, r0 - r1).length()
		begin_piece()
		for i in sides:
			var a0 := TAU * i / sides
			var a1 := TAU * (i + 1) / sides
			var d0 := Vector3(cos(a0), 0, sin(a0))
			var d1 := Vector3(cos(a1), 0, sin(a1))
			var am := (a0 + a1) * 0.5
			var nn := (Vector3(cos(am), 0, sin(am)) * h + Vector3(0, r0 - r1, 0)).normalized()
			var top := c + Vector3(0, h, 0)
			var u0 := seg * i
			quad([c + d0 * r0, c + d1 * r0, top + d1 * r1, top + d0 * r1],
				[Vector2(u0, 0), Vector2(u0 + seg, 0), Vector2(u0 + seg, sl), Vector2(u0, sl)], nn, Vector2(circ, sl), mat)
		end_piece()

	## Normals averaged over coincident vertices (stored as tangents): the
	## outline hull is pushed out along these, so corners don't open up.
	static func _smooth_normals(vs: PackedVector3Array, ns: PackedVector3Array) -> PackedFloat32Array:
		var sums := {}
		for i in vs.size():
			var key := Vector3i((vs[i] * 1000.0).round())
			sums[key] = sums.get(key, Vector3.ZERO) + ns[i]
		var out := PackedFloat32Array()
		out.resize(vs.size() * 4)
		for i in vs.size():
			var s: Vector3 = sums[Vector3i((vs[i] * 1000.0).round())]
			var m := s.normalized() if s.length_squared() > 1e-8 else ns[i]
			out[i * 4] = m.x
			out[i * 4 + 1] = m.y
			out[i * 4 + 2] = m.z
			out[i * 4 + 3] = 1.0
		return out

	## Build order of the pieces (see the header): [CUSTOM0 per vertex
	## (slot start, slot end, piece min, piece max along its axis), CUSTOM1
	## per vertex (the axis), piece count].
	static func _build_timeline(vs: PackedVector3Array, stg: PackedInt32Array, pcs: PackedInt32Array) -> Array:
		var info := {} # piece -> [stage, min corner, max corner]
		var lo := Vector3.INF
		var hi := -Vector3.INF
		for i in vs.size():
			var p := vs[i]
			lo = lo.min(p)
			hi = hi.max(p)
			var e: Array = info.get(pcs[i], [])
			if e.is_empty():
				info[pcs[i]] = [stg[i], p, p]
			else:
				e[0] = maxi(e[0], stg[i]) # a roof with a timber underside is roof
				e[1] = (e[1] as Vector3).min(p)
				e[2] = (e[2] as Vector3).max(p)
		var mid := (lo + hi) * 0.5
		# Sort key: stage, height layer, angle around the building (front first).
		var keys := {}
		for k: int in info:
			var e: Array = info[k]
			var a: Vector3 = e[1]
			var b: Vector3 = e[2]
			var c := (a + b) * 0.5 - mid
			var ang := fposmod(atan2(c.x, c.z), TAU)
			keys[k] = [e[0], floorf(maxf(a.y, 0.0) / BUILD_LAYER), ang, k]
		var order: Array = info.keys()
		order.sort_custom(func(x: int, y: int) -> bool:
			var kx: Array = keys[x]
			var ky: Array = keys[y]
			for j in 4:
				if kx[j] != ky[j]:
					return kx[j] < ky[j]
			return false)
		# Slots: back to back by weight (bigger pieces longer), each running
		# BUILD_OVERLAP into its successors, then scaled to end at 1.
		var slot := {}
		var t := 0.0
		var end := 0.0
		for k: int in order:
			var e: Array = info[k]
			var size: Vector3 = (e[2] as Vector3) - (e[1] as Vector3)
			var w := BUILD_MIN_WEIGHT + size.x + size.y + size.z
			slot[k] = Vector2(t, t + w + BUILD_OVERLAP)
			end = maxf(end, t + w + BUILD_OVERLAP)
			t += w
		# Axis per piece: up if tall, else its longer horizontal side.
		var axis := {}
		for k: int in order:
			var e: Array = info[k]
			var size: Vector3 = (e[2] as Vector3) - (e[1] as Vector3)
			axis[k] = 1 if size.y < BUILD_TALL and size.x >= size.z else (2 if size.y < BUILD_TALL else 0)
		var out := PackedFloat32Array()
		out.resize(vs.size() * 4)
		var ax_out := PackedFloat32Array()
		ax_out.resize(vs.size())
		const COMP := [1, 0, 2] # axis 0 -> y, 1 -> x, 2 -> z
		for i in vs.size():
			var e: Array = info[pcs[i]]
			var sl: Vector2 = slot[pcs[i]] / maxf(end, 1e-4)
			var ax: int = axis[pcs[i]]
			out[i * 4] = sl.x
			out[i * 4 + 1] = sl.y
			out[i * 4 + 2] = (e[1] as Vector3)[COMP[ax]]
			out[i * 4 + 3] = (e[2] as Vector3)[COMP[ax]]
			ax_out[i] = float(ax)
		return [out, ax_out, order.size()]

	## The base shape, or (attached_part) the attached parts - null if empty.
	func commit(m: Material, attached_part := false) -> ArrayMesh:
		var vs := dv if attached_part else v
		if vs.is_empty():
			return null
		var ns := dn if attached_part else n
		var arr := []
		arr.resize(Mesh.ARRAY_MAX)
		arr[Mesh.ARRAY_VERTEX] = vs
		arr[Mesh.ARRAY_NORMAL] = ns
		arr[Mesh.ARRAY_TEX_UV] = duv if attached_part else uv
		arr[Mesh.ARRAY_TEX_UV2] = duv2 if attached_part else uv2
		arr[Mesh.ARRAY_COLOR] = dcol if attached_part else col
		arr[Mesh.ARRAY_TANGENT] = _smooth_normals(vs, ns)
		var timeline := _build_timeline(vs, dst if attached_part else st, dpc if attached_part else pc)
		arr[Mesh.ARRAY_CUSTOM0] = timeline[0]
		arr[Mesh.ARRAY_CUSTOM1] = timeline[1]
		var mesh := ArrayMesh.new()
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr, [], {},
			(Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT)
			| (Mesh.ARRAY_CUSTOM_R_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM1_SHIFT))
		mesh.set_meta("build_pieces", timeline[2])
		mesh.surface_set_material(0, m)
		mesh.set_meta("footprint", footprint)
		if not footprint_poly.is_empty():
			mesh.set_meta("footprint_poly", footprint_poly)
		for k: String in meta:
			mesh.set_meta(k, meta[k])
		return mesh
