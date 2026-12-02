extends SceneTree
## Builds the mist wisp atlas (sprites/fx/mist_atlas.png): 2 x 2 frames of
## soft, drifting mist wisps. RGB = shading (lit top edges, darker undersides),
## A = density. The texture stays soft on purpose: the mist shaders sample it
## once per world texel and quantize it into dithered pixel bands
## (see shaders/mist_common.gdshaderinc), so it reads crisp at any size.
##
##   godot --headless --path . -s tools/build_mist_texture.gd
##   godot --headless --path . --import

const OUT := "res://sprites/fx/mist_atlas.png"
const FRAME := Vector2i(256, 128)
const GRID := Vector2i(2, 2)

## Per frame: [seed, blob count, streakiness 0..1].
const FRAMES := [
	[11, 7, 0.35], # broad bank
	[23, 5, 0.55], # wispy bank
	[37, 9, 0.25], # lumpy, thick (swamps)
	[41, 4, 0.85], # thin streaks (over water)
]


func _init() -> void:
	var img := Image.create(FRAME.x * GRID.x, FRAME.y * GRID.y, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	for i in FRAMES.size():
		var origin := Vector2i(i % GRID.x, i / GRID.x) * FRAME
		_draw_frame(img, origin, FRAMES[i])
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT.get_base_dir()))
	img.save_png(ProjectSettings.globalize_path(OUT))
	print("wrote ", OUT)
	if OS.get_cmdline_user_args().size() > 0:
		# Preview over a dark ground: -- <preview.png>
		var pv := Image.create(img.get_width(), img.get_height(), false, Image.FORMAT_RGBA8)
		pv.fill(Color(0.16, 0.18, 0.14))
		pv.blend_rect(img, Rect2i(Vector2i.ZERO, img.get_size()), Vector2i.ZERO)
		pv.save_png(OS.get_cmdline_user_args()[0])
	quit()


func _draw_frame(img: Image, origin: Vector2i, f: Array) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = f[0]
	var streak: float = f[2]
	# Wispy detail: noise stretched along x (mist is drawn out by the breeze).
	var noise := FastNoiseLite.new()
	noise.seed = f[0]
	noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	noise.fractal_type = FastNoiseLite.FRACTAL_FBM
	noise.fractal_octaves = 4
	noise.frequency = 0.02
	var warp := FastNoiseLite.new()
	warp.seed = f[0] + 100
	warp.frequency = 0.012
	# Elongated blobs that make up the body of the wisp.
	var blobs: Array[Vector4] = []
	for b in int(f[1]):
		var c := Vector2(rng.randf_range(0.22, 0.78), rng.randf_range(0.36, 0.64))
		var r := Vector2(rng.randf_range(0.2, 0.38), rng.randf_range(0.14, 0.26) * (1.0 - streak * 0.45))
		blobs.append(Vector4(c.x, c.y, r.x, r.y))

	var w := FRAME.x
	var h := FRAME.y
	var dens := PackedFloat32Array()
	dens.resize(w * h)
	for y in h:
		for x in w:
			var uv := Vector2((x + 0.5) / w, (y + 0.5) / h)
			# Domain warp: wavy, flowing outlines.
			var wv := warp.get_noise_2d(x * 1.0, y * 3.0) * 0.08
			var p := uv + Vector2(0.0, wv)
			var body := 0.0
			for bl in blobs:
				var d := Vector2((p.x - bl.x) / bl.z, (p.y - bl.y) / bl.w)
				body += exp(-d.length_squared() * 1.6)
			body = minf(body, 1.4)
			# Streaks: noise squeezed in y.
			var n := noise.get_noise_2d(x * 0.55, y * (1.6 + streak * 2.2)) * 0.5 + 0.5
			var v := body * lerpf(0.35, 1.3, n * n * (3.0 - 2.0 * n)) - 0.2 - streak * 0.08
			# Fade out well inside the frame borders (no clipped edges).
			var edge := minf(minf(uv.x, 1.0 - uv.x) / 0.12, minf(uv.y, 1.0 - uv.y) / 0.18)
			v *= clampf(edge, 0.0, 1.0)
			dens[y * w + x] = smoothstep(0.0, 1.1, v)
	for y in h:
		for x in w:
			var d := dens[y * w + x]
			if d <= 0.0:
				continue
			# Light from above: bright where the mist thins out upward.
			var above := dens[maxi(y - 4, 0) * w + x]
			var below := dens[mini(y + 4, h - 1) * w + x]
			var shade := clampf(0.72 + (below - above) * 0.9 + (d - 0.5) * 0.2, 0.5, 1.0)
			img.set_pixel(origin.x + x, origin.y + y, Color(shade, shade, shade, d))
