class_name FbmTexture
extends RefCounted
## The terrain's fractal value noise (fbm), baked once into a seamlessly
## repeating texture: the terrain and grass shaders sample it instead of
## evaluating ~14 fbm calls (12 hashes each) per pixel. Same statistics as
## the shader's fbm: value noise octaves at 1x / 2x / 4x frequency, weighted
## 0.5 / 0.3 / 0.2. One repeat spans PERIOD noise units.

const PERIOD := 64
const RES := 384 # texels per repeat (6 per noise unit)

static var _tex: ImageTexture


static func texture() -> ImageTexture:
	if _tex:
		return _tex
	var rng := RandomNumberGenerator.new()
	rng.seed = 2024
	var lattices := []
	for f in [1, 2, 4]:
		var n: int = PERIOD * f
		var l := PackedFloat32Array()
		l.resize(n * n)
		for i in n * n:
			l[i] = rng.randf()
		lattices.append(l)
	var rows: Array[PackedByteArray] = []
	rows.resize(RES)
	var task := WorkerThreadPool.add_group_task(func(y: int) -> void:
		var row := PackedByteArray()
		row.resize(RES)
		for x in RES:
			var p := Vector2(x + 0.5, y + 0.5) * float(PERIOD) / RES
			var v := _octave(lattices[0], PERIOD, p) * 0.5 \
				+ _octave(lattices[1], PERIOD * 2, p * 2.0) * 0.3 \
				+ _octave(lattices[2], PERIOD * 4, p * 4.0) * 0.2
			row[x] = clampi(int(v * 255.0 + 0.5), 0, 255)
		rows[y] = row, RES)
	WorkerThreadPool.wait_for_group_task_completion(task)
	var data := PackedByteArray()
	for r in rows:
		data.append_array(r)
	_tex = ImageTexture.create_from_image(Image.create_from_data(RES, RES, false, Image.FORMAT_R8, data))
	return _tex


## Smooth value noise on a periodic lattice of size n.
static func _octave(l: PackedFloat32Array, n: int, p: Vector2) -> float:
	var ix := floori(p.x)
	var iy := floori(p.y)
	var fx := p.x - ix
	var fy := p.y - iy
	fx = fx * fx * (3.0 - 2.0 * fx)
	fy = fy * fy * (3.0 - 2.0 * fy)
	var x0 := posmod(ix, n)
	var y0 := posmod(iy, n)
	var x1 := (x0 + 1) % n
	var y1 := (y0 + 1) % n
	var a := lerpf(l[y0 * n + x0], l[y0 * n + x1], fx)
	var b := lerpf(l[y1 * n + x0], l[y1 * n + x1], fx)
	return lerpf(a, b, fy)
