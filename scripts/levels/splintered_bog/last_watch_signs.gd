extends RefCounted
## The Last Watch's great sign in the ground (last_watch.gd lays it): one
## pattern over the whole place, true circles round the middle of town. A band
## of runes runs along the old walls; from it rays and slanting lines lead
## inward, through a ring of small signs, to a ring of runes at the heart.
##
## It is cut in old flagstones, flush with the land. By day only those are to
## be seen, sunk and scattered, more of them about than the pattern needs;
## after dark the lines show, as a thin light over them
## (shaders/watch_ground.gdshader, shaders/watch_glow.gdshader).

const WALLS := preload("res://scripts/levels/splintered_bog/last_watch_walls.gd")
const SHADER := preload("res://shaders/watch_ground.gdshader")
const GLOW := preload("res://shaders/watch_glow.gdshader")
const TEXEL := CameraController.TEXEL
## The mesh's step over the land (m), and of the map of where stones lie.
const STEP := 0.45
const RAYS := 12
## The ring at the heart, and how wide the bands of runes are (m).
const HEART := 5.4
const BAND := 2.3
## A rune's dots lie so far apart (texels).
const DOT := 3

## How wide its lines are cut (texels), and how strong they glow.
var wide := 1
var shine := 0.28
## Its glow (dark: 0 day .. 1 night).
var mat: ShaderMaterial
var _mid := Vector2.ZERO
var _size := 0
var _half := 0
var _lines := PackedByteArray()
var _cells := 0
var _stones := PackedByteArray()
var _r := 0.0


## The sign round `mid`, `r` metres across half.
func lay(mid: Vector2, r: float, ground: Callable) -> MeshInstance3D:
	_mid = (mid / TEXEL).floor() * TEXEL
	_r = r
	_half = ceili(r / TEXEL) + 4
	_size = _half * 2 + 1
	_lines.resize(_size * _size)
	_cells = ceili(_half * TEXEL / STEP) * 2
	_stones.resize(_cells * _cells)
	_draw()
	mat = ShaderMaterial.new()
	mat.shader = GLOW
	mat.set_shader_parameter("drawn", ImageTexture.create_from_image(Image.create_from_data(_size, _size, false, Image.FORMAT_R8, _lines)))
	mat.set_shader_parameter("shine", shine)
	var stone := ShaderMaterial.new()
	stone.shader = SHADER
	stone.set_shader_parameter("laid", ImageTexture.create_from_image(Image.create_from_data(_cells, _cells, false, Image.FORMAT_R8, _stones)))
	stone.set_shader_parameter("laid_step", STEP / TEXEL)
	stone.next_pass = mat
	for m: ShaderMaterial in [stone, mat]:
		m.set_shader_parameter("middle", (_mid / TEXEL).round())
		m.set_shader_parameter("reach", r / TEXEL)
	var mi := MeshInstance3D.new()
	mi.name = "GroundSign"
	mi.mesh = _drape(ground)
	mi.material_override = stone
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi


## Whether a line of the sign is cut near p: its stones lie there.
func has(p: Vector2) -> bool:
	var c := Vector2i(((p - _mid) / STEP).floor()) + Vector2i.ONE * (_cells / 2)
	return c.x >= 0 and c.y >= 0 and c.x < _cells and c.y < _cells and _stones[c.y * _cells + c.x] > 100


# ---------------------------------------------------------------------------
# Its lines
# ---------------------------------------------------------------------------

func _draw() -> void:
	for r: float in [_r, _r - BAND, HEART, HEART - BAND]:
		_circle(Vector2.ZERO, r)
	_runes(_r - BAND * 0.5)
	_runes(HEART - BAND * 0.5)
	# Rays in to the heart, the small signs on them, and slanting lines from
	# each ray's root to its neighbours' signs.
	const R := 1.35
	var mid := lerpf(HEART, _r - BAND, 0.46)
	for i in RAYS:
		var a := TAU * (i + 0.5) / RAYS
		var dir := Vector2.from_angle(a)
		var root := dir * (_r - BAND)
		_groove(root, dir * (mid + R))
		_groove(dir * (mid - R), dir * HEART)
		_circle(dir * mid, R)
		_rune(dir * mid, a, i * 5 + 2)
		for s: float in [-1.0, 1.0]:
			var next := Vector2.from_angle(a + s * TAU / RAYS) * mid
			_groove(root, next + (root - next).normalized() * R)


func _circle(at: Vector2, r: float) -> void:
	var n := maxi(20, int(r * 10.0))
	for i in n:
		_groove(at + Vector2.from_angle(TAU * i / n) * r, at + Vector2.from_angle(TAU * (i + 1) / n) * r)


## Runes all round the middle, evenly, now and then one missing.
func _runes(r: float) -> void:
	var n := int(TAU * r / 2.0)
	for i in n:
		if i % 7 != 4:
			var a := TAU * i / n
			_rune(Vector2.from_angle(a) * r, a, i * 5 + 1)


## A line, and the stones it is cut in.
func _groove(a: Vector2, b: Vector2) -> void:
	var n := maxi(1, ceili(a.distance_to(b) / (TEXEL * 0.6)))
	for i in n + 1:
		var p := a.lerp(b, float(i) / n)
		var c := Vector2i((p / TEXEL).round()) + Vector2i.ONE * _half
		for y in wide:
			for x in wide:
				_cut(c + Vector2i(x, y))
		if i % 5 == 0:
			_stone(p, 0.62)


## A rune, upright to the middle: strokes from dot to dot.
func _rune(p: Vector2, a: float, n: int) -> void:
	var rows := (WALLS.GLYPHS[n % WALLS.GLYPHS.size()] as String).split(" ")
	var up := Vector2.from_angle(a) * DOT * TEXEL
	var right := -up.orthogonal()
	var dot := func(x: int, y: int) -> bool:
		return x >= 0 and x < 5 and y < 7 and rows[y][x] == "#"
	for y in 7:
		for x in 5:
			if not dot.call(x, y):
				continue
			var at := p + right * (x - 2.0) + up * (3.0 - y)
			for to: Vector2i in [Vector2i(1, 0), Vector2i(0, 1), Vector2i(1, 1), Vector2i(-1, 1)]:
				# (Slanting only where no square corner joins them.)
				if dot.call(x + to.x, y + to.y) and (to.x == 0 or to.y == 0 or not (dot.call(x + to.x, y) or dot.call(x, y + to.y))):
					_groove(at, at + right * to.x - up * to.y)
	_stone(p, 1.05)


func _cut(c: Vector2i) -> void:
	if c.x >= 0 and c.y >= 0 and c.x < _size and c.y < _size:
		_lines[c.y * _size + c.x] = 255


func _stone(p: Vector2, r: float) -> void:
	var c := Vector2i((p / STEP).floor()) + Vector2i.ONE * (_cells / 2)
	for y in range(-2, 3):
		for x in range(-2, 3):
			var q := c + Vector2i(x, y)
			if q.x < 0 or q.y < 0 or q.x >= _cells or q.y >= _cells:
				continue
			if ((Vector2(q - Vector2i.ONE * (_cells / 2)) + Vector2(0.5, 0.5)) * STEP).distance_to(p) < r:
				_stones[q.y * _cells + q.x] = 255


## The land under it, a hand's breadth up; none over ledges.
func _drape(ground: Callable) -> ArrayMesh:
	var n := _cells + 1
	var v := PackedVector3Array()
	var nn := PackedVector3Array()
	v.resize(n * n)
	nn.resize(n * n)
	for y in n:
		for x in n:
			var p := _mid + Vector2(x - _cells / 2, y - _cells / 2) * STEP
			v[y * n + x] = Vector3(p.x, float(ground.call(p)) + 0.05, p.y)
	for y in n:
		for x in n:
			var l := v[y * n + maxi(x - 1, 0)].y - v[y * n + mini(x + 1, n - 1)].y
			var u := v[maxi(y - 1, 0) * n + x].y - v[mini(y + 1, n - 1) * n + x].y
			nn[y * n + x] = Vector3(l, STEP * 2.0, u).normalized()
	var idx := PackedInt32Array()
	for y in _cells:
		for x in _cells:
			var off := Vector2(x - _cells / 2 + 0.5, y - _cells / 2 + 0.5) * STEP
			if off.length() > _r + 1.3:
				continue
			var i := y * n + x
			var lo := minf(minf(v[i].y, v[i + 1].y), minf(v[i + n].y, v[i + n + 1].y))
			var hi := maxf(maxf(v[i].y, v[i + 1].y), maxf(v[i + n].y, v[i + n + 1].y))
			if hi - lo > 0.45:
				continue
			idx.append_array([i, i + 1, i + n + 1, i, i + n + 1, i + n])
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = v
	a[Mesh.ARRAY_NORMAL] = nn
	a[Mesh.ARRAY_INDEX] = idx
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	return m
