@tool
class_name VegetationMasks
extends RefCounted
## Bakes the vegetation masks (forest, field, flowers, rock) over the whole
## terrain into a texture for the terrain shader, and keeps the raw data for
## cheap lookups by the props. (The cell grid itself is drawn as vector meshes
## by GridOverlay.)

var gen: LandGenerator
var biome_texture: ImageTexture
## Second mask (r = lush forest, g = swamp): the slow ground.
var biome2_texture: ImageTexture
## Cleared forests' old dark floor fading out (r, LandGenerator.scar_at):
## only the ground's color reads it - for everything else it is meadow.
## Its second channel (g): how red bogs and waters are with iron (paint_iron).
## Its third (b): how settled the ground is round the player's buildings
## (paint_settled), its fourth (a) how far the plants there have given way.
var scar_texture: ImageTexture
var _scar_data := PackedByteArray()
var biome_origin := Vector2.ZERO
var biome_size := 1.0
var _biome_res := 384
var _biome_rows: Array[PackedByteArray] = []
var _biome_data := PackedByteArray()
var _biome2_rows: Array[PackedByteArray] = []
var _biome2_data := PackedByteArray()
## Built roads (TerrainBuilder.build_road_mask, set_roads): per texel the
## distance to the nearest road center line, over the biome area.
var _road_data := PackedByteArray()
var _road_res := 0
var _road_reach := 1.0
var _road_band := 0.45

## The ways people have worn into the ground (Land.worn; null: none), and how
## much quicker one walks on one worn to a road.
var worn: Node
## The ground round the player's buildings (SettledGround; null: none).
var settled: Node
const WORN_SPEED := 0.2

## Walking speed on a road (open ground = 1).
const ROAD_SPEED := 1.3
## Walking speed in swamp and in lush forest (open ground = 1).
const SWAMP_SPEED := 0.6
const LUSH_SPEED := 0.8


func build(p_gen: LandGenerator) -> void:
	gen = p_gen
	worn = null # (a new map: untrodden, till Land sets it up)
	settled = null
	_build_biome()


## Cells in `rect` (map space) changed (e.g. a farm's field spreading):
## bakes the mask again there only and updates its texture (the same object
## the shaders hold) and the data the props look up; with `paths`, the
## second mask (footpaths, swamp) too.
func repaint(rect: Rect2, paths := false) -> void:
	if gen == null or biome_texture == null or _biome_data.is_empty():
		return
	var texel := biome_size / _biome_res
	var lo := ((rect.position - biome_origin) / texel).floor()
	var hi := ((rect.end - biome_origin) / texel).ceil()
	var x0 := clampi(int(lo.x), 0, _biome_res - 1)
	var z0 := clampi(int(lo.y), 0, _biome_res - 1)
	var x1 := clampi(int(hi.x), 0, _biome_res - 1)
	var z1 := clampi(int(hi.y), 0, _biome_res - 1)
	for zi in range(z0, z1 + 1):
		for xi in range(x0, x1 + 1):
			var p := biome_origin + Vector2(xi + 0.5, zi + 0.5) * texel
			var b := gen.biome_at(p)
			var k := (zi * _biome_res + xi) * 4
			_biome_data[k] = b.r8
			_biome_data[k + 1] = b.g8
			_biome_data[k + 2] = b.b8
			_biome_data[k + 3] = b.a8
			if paths:
				var b2 := gen.biome2_at(p)
				_biome2_data[k] = b2.r8
				_biome2_data[k + 1] = b2.g8
				_biome2_data[k + 2] = b2.b8
				_biome2_data[k + 3] = b2.a8
	var img := Image.create_from_data(_biome_res, _biome_res, false, Image.FORMAT_RGBA8, _biome_data)
	img.generate_mipmaps()
	biome_texture.update(img)
	if paths:
		var img2 := Image.create_from_data(_biome_res, _biome_res, false, Image.FORMAT_RGBA8, _biome2_data)
		img2.generate_mipmaps()
		biome2_texture.update(img2)


## The roads changed: the road mask's bytes (L8, res x res over the biome
## area), the distance a byte of 255 stands for, and the half width of the
## band walked as road.
func set_roads(data: PackedByteArray, res: int, reach: float, band: float) -> void:
	_road_data = data
	_road_res = res
	_road_reach = reach
	_road_band = band


## Distance from p to the nearest road center line (INF far from any road).
func road_distance(p: Vector2) -> float:
	if _road_res == 0:
		return INF
	var g := (p - biome_origin) / biome_size * _road_res
	var x := clampi(int(g.x), 0, _road_res - 1)
	var z := clampi(int(g.y), 0, _road_res - 1)
	var v := _road_data[z * _road_res + x]
	return INF if v == 255 else v / 255.0 * _road_reach


## Bilinear lookup in the baked vegetation masks (cheap; used by the props).
func sample_biome(p: Vector2) -> Color:
	return _sample(_biome_data, p)


## Lookup in the second mask: Color(lush forest, swamp, 0, 0).
func sample_biome2(p: Vector2) -> Color:
	return _sample(_biome2_data, p)


## How fast one walks at p (1 = open ground; lush forest and swamp slow,
## roads are quicker - also where they cross slow ground).
func walk_factor(p: Vector2) -> float:
	var f := walk_factor_on(p, sample_biome2(p))
	return maxf(f, minf(f * (1.0 + WORN_SPEED * worn.at(p)), ROAD_SPEED)) if worn else f


## walk_factor of the ground itself (no worn ways), given the second mask at p.
func walk_factor_on(p: Vector2, b: Color) -> float:
	var f := lerpf(1.0, LUSH_SPEED, b.r) * lerpf(1.0, SWAMP_SPEED, b.g)
	var d := road_distance(p)
	if d < _road_band + 0.3 and not (gen and gen.road_broken(p)):
		f = lerpf(ROAD_SPEED, f, smoothstep(_road_band - 0.1, _road_band + 0.3, d))
	return f


func _sample(data: PackedByteArray, p: Vector2) -> Color:
	if data.is_empty():
		return Color(0, 0, 0, 0)
	var g := (p - biome_origin) / biome_size * _biome_res - Vector2(0.5, 0.5)
	var x0 := clampi(floori(g.x), 0, _biome_res - 2)
	var z0 := clampi(floori(g.y), 0, _biome_res - 2)
	var i := (z0 * _biome_res + x0) * 4
	var j := i + _biome_res * 4
	# Mostly all four texels are the same.
	var same := data.decode_u32(i)
	if data.decode_u32(i + 4) == same and data.decode_u32(j) == same and data.decode_u32(j + 4) == same:
		if same == 0:
			return Color(0, 0, 0, 0)
		return Color(data[i] / 255.0, data[i + 1] / 255.0, data[i + 2] / 255.0, data[i + 3] / 255.0)
	var fx := clampf(g.x - x0, 0.0, 1.0)
	var fz := clampf(g.y - z0, 0.0, 1.0)
	return Color(
		lerpf(lerpf(data[i], data[i + 4], fx), lerpf(data[j], data[j + 4], fx), fz) / 255.0,
		lerpf(lerpf(data[i + 1], data[i + 5], fx), lerpf(data[j + 1], data[j + 5], fx), fz) / 255.0,
		lerpf(lerpf(data[i + 2], data[i + 6], fx), lerpf(data[j + 2], data[j + 6], fx), fz) / 255.0,
		lerpf(lerpf(data[i + 3], data[i + 7], fx), lerpf(data[j + 3], data[j + 7], fx), fz) / 255.0)

var _cells: Array[Cell] = []
var _seg_edge: Array[PackedInt32Array] = [] # per cell: border index of each outline segment
var _edge_count := PackedInt32Array()
var _results: Array = []


## Miter inset of a CCW polygon by d (vertex count preserved). Used by props.
static func _inset(poly: PackedVector2Array, d: float) -> PackedVector2Array:
	var n := poly.size()
	var out := PackedVector2Array()
	out.resize(n)
	for k in n:
		var prev := poly[(k - 1 + n) % n]
		var cur := poly[k]
		var nxt := poly[(k + 1) % n]
		var e0 := (cur - prev).normalized()
		var e1 := (nxt - cur).normalized()
		var n0 := Vector2(-e0.y, e0.x)
		var n1 := Vector2(-e1.y, e1.x)
		var m := n0 + n1
		m = n0 if m.length_squared() < 1e-6 else m.normalized()
		out[k] = cur + m * (d / maxf(m.dot(n0), 0.3))
	return out


func _build_biome() -> void:
	var r := gen.terrain_radius()
	biome_origin = Vector2(-r, -r)
	biome_size = r * 2.0
	_biome_rows.clear()
	_biome_rows.resize(_biome_res)
	_biome2_rows.clear()
	_biome2_rows.resize(_biome_res)
	var task := WorkerThreadPool.add_group_task(_biome_row, _biome_res)
	WorkerThreadPool.wait_for_group_task_completion(task)
	var data := PackedByteArray()
	for row in _biome_rows:
		data.append_array(row)
	_biome_rows.clear()
	_biome_data = data
	var data2 := PackedByteArray()
	for row in _biome2_rows:
		data2.append_array(row)
	_biome2_rows.clear()
	_biome2_data = data2
	var img2 := Image.create_from_data(_biome_res, _biome_res, false, Image.FORMAT_RGBA8, data2)
	img2.generate_mipmaps()
	biome2_texture = ImageTexture.create_from_image(img2)
	var img := Image.create_from_data(_biome_res, _biome_res, false, Image.FORMAT_RGBA8, data)
	img.generate_mipmaps()
	biome_texture = ImageTexture.create_from_image(img)
	_scar_data = PackedByteArray()
	_scar_data.resize(_biome_res * _biome_res * 4)
	scar_texture = ImageTexture.create_from_image(
		Image.create_from_data(_biome_res, _biome_res, false, Image.FORMAT_RGBA8, _scar_data))


## The cleared forests' scars in `rect` (map space) changed: bakes them
## again there (scar_texture).
func repaint_scar(rect: Rect2) -> void:
	if gen == null or scar_texture == null:
		return
	var texel := biome_size / _biome_res
	var lo := ((rect.position - biome_origin) / texel).floor()
	var hi := ((rect.end - biome_origin) / texel).ceil()
	for zi in range(clampi(int(lo.y), 0, _biome_res - 1), clampi(int(hi.y), 0, _biome_res - 1) + 1):
		for xi in range(clampi(int(lo.x), 0, _biome_res - 1), clampi(int(hi.x), 0, _biome_res - 1) + 1):
			var p := biome_origin + Vector2(xi + 0.5, zi + 0.5) * texel
			_scar_data[(zi * _biome_res + xi) * 4] = roundi(gen.scar_at(p) * 255.0)
	scar_texture.update(Image.create_from_data(_biome_res, _biome_res, false, Image.FORMAT_RGBA8, _scar_data))


## One row of settled ground (SettledGround): from texel (x, z) on, what
## nature keeps of each (1 .. 0) - its turf (b, drawn: show_scars()) and its
## plants (a, only looked up: settled_at).
func paint_settled(x: int, z: int, turf: PackedFloat32Array, green: PackedFloat32Array) -> void:
	var i := (z * _biome_res + x) * 4 + 2
	for k in turf.size():
		_scar_data[i] = roundi((1.0 - turf[k]) * 255.0)
		_scar_data[i + 1] = roundi((1.0 - green[k]) * 255.0)
		i += 4


func show_scars() -> void:
	scar_texture.update(Image.create_from_data(_biome_res, _biome_res, false, Image.FORMAT_RGBA8, _scar_data))


## How far the plants at p have given way (0..1).
func settled_at(p: Vector2) -> float:
	return _sample(_scar_data, p).a


## How far (m) the red of iron runs out past its cell's border.
const IRON_SOFT := 1.4

## Paints how red bogs and waters are with iron (BogIron.redness) round cell
## `id` again, or round every cell that has some (-1): each cell's own value,
## smoothed over the borders.
func paint_iron(id := -1) -> void:
	if gen == null or scar_texture == null:
		return
	for c in gen.cells:
		if c.id == id or (id < 0 and BogIron.seen(c)):
			_paint_iron_cell(c)
	scar_texture.update(Image.create_from_data(_biome_res, _biome_res, false, Image.FORMAT_RGBA8, _scar_data))


func _paint_iron_cell(c: Cell) -> void:
	var texel := biome_size / _biome_res
	var soft := maxi(1, roundi(IRON_SOFT / texel))
	var box := Land.cell_rect(gen, c.id).grow(IRON_SOFT * 2.0)
	var lo := Vector2i(((box.position - biome_origin) / texel).floor()).maxi(soft * 2)
	var hi := Vector2i(((box.end - biome_origin) / texel).ceil()).mini(_biome_res - 1 - soft * 2)
	# Raw, with a margin; then smoothed along both axes.
	var w := hi.x - lo.x + 1 + soft * 2
	var h := hi.y - lo.y + 1 + soft * 2
	if w <= soft * 2 or h <= soft * 2:
		return
	var red := {}
	var raw := PackedFloat32Array()
	raw.resize(w * h)
	for z in h:
		for x in w:
			var id := gen.cell_at(biome_origin + Vector2(lo.x - soft + x + 0.5, lo.y - soft + z + 0.5) * texel)
			if id < 0:
				continue
			if not red.has(id):
				red[id] = BogIron.redness(gen.cells[id])
			raw[z * w + x] = red[id]
	var side := PackedFloat32Array()
	side.resize(w * h)
	var n := float(soft * 2 + 1)
	for z in h:
		for x in range(soft, w - soft):
			var sum := 0.0
			for k in range(-soft, soft + 1):
				sum += raw[z * w + x + k]
			side[z * w + x] = sum / n
	for z in range(soft, h - soft):
		for x in range(soft, w - soft):
			var sum := 0.0
			for k in range(-soft, soft + 1):
				sum += side[(z + k) * w + x]
			_scar_data[((lo.y - soft + z) * _biome_res + lo.x - soft + x) * 4 + 1] = roundi(sum / n * 255.0)


func _biome_row(zi: int) -> void:
	var texel := biome_size / _biome_res
	var rows := gen.mask_row(biome_origin, texel, _biome_res, zi)
	_biome_rows[zi] = rows[0]
	_biome2_rows[zi] = rows[1]
