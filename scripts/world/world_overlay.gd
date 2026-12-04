@tool
class_name WorldOverlay
extends RefCounted
## Bakes the vegetation masks (forest, field, flowers, rock) over the whole
## terrain into a texture for the terrain shader, and keeps the raw data for
## cheap lookups by the props. (The cell grid itself is drawn as vector meshes
## by WorldGridOverlay.)

var gen: WorldGenerator
var biome_texture: ImageTexture
## Second mask (r = lush forest, g = swamp): the slow ground.
var biome2_texture: ImageTexture
var biome_origin := Vector2.ZERO
var biome_size := 1.0
var _biome_res := 384
var _biome_rows: Array[PackedByteArray] = []
var _biome_data := PackedByteArray()
var _biome2_rows: Array[PackedByteArray] = []
var _biome2_data := PackedByteArray()


func build(p_gen: WorldGenerator) -> void:
	gen = p_gen
	_build_biome()


## Bilinear lookup in the baked vegetation masks (cheap; used by the props).
func sample_biome(p: Vector2) -> Color:
	return _sample(_biome_data, p)


## Lookup in the second mask: Color(lush forest, swamp, 0, 0).
func sample_biome2(p: Vector2) -> Color:
	return _sample(_biome2_data, p)


## How fast one walks at p (1 = open ground; lush forest and swamp slow).
func walk_factor(p: Vector2) -> float:
	var b := sample_biome2(p)
	return lerpf(1.0, 0.55, b.r) * lerpf(1.0, 0.63, b.g)


func _sample(data: PackedByteArray, p: Vector2) -> Color:
	if data.is_empty():
		return Color(0, 0, 0, 0)
	var g := (p - biome_origin) / biome_size * _biome_res - Vector2(0.5, 0.5)
	var x0 := clampi(floori(g.x), 0, _biome_res - 2)
	var z0 := clampi(floori(g.y), 0, _biome_res - 2)
	var fx := clampf(g.x - x0, 0.0, 1.0)
	var fz := clampf(g.y - z0, 0.0, 1.0)
	var out := Color(0, 0, 0, 0)
	for c in 4:
		var i00 := ((z0 * _biome_res) + x0) * 4 + c
		var i10 := i00 + 4
		var i01 := i00 + _biome_res * 4
		var i11 := i01 + 4
		var a := lerpf(data[i00], data[i10], fx)
		var b := lerpf(data[i01], data[i11], fx)
		out[c] = lerpf(a, b, fz) / 255.0
	return out

var _cells: Array[WorldCell] = []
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


func _biome_row(zi: int) -> void:
	var row := PackedByteArray()
	row.resize(_biome_res * 4)
	var row2 := PackedByteArray()
	row2.resize(_biome_res * 4)
	var texel := biome_size / _biome_res
	for xi in _biome_res:
		var b := gen.biome_at(biome_origin + Vector2(xi + 0.5, zi + 0.5) * texel)
		row[xi * 4] = b.r8
		row[xi * 4 + 1] = b.g8
		row[xi * 4 + 2] = b.b8
		row[xi * 4 + 3] = b.a8
		var b2 := gen.biome2_at(biome_origin + Vector2(xi + 0.5, zi + 0.5) * texel)
		row2[xi * 4] = b2.r8
		row2[xi * 4 + 1] = b2.g8
		row2[xi * 4 + 2] = b2.b8
		row2[xi * 4 + 3] = b2.a8
	_biome_rows[zi] = row
	_biome2_rows[zi] = row2
