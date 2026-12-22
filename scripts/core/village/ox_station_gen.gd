extends RefCounted
## The ox carriers' station (BuildingGen "ox_station", its recipe): a byre of
## wattle under reed thatch, open to the yard, a hay rack along its back; a
## trough and a heap of hay beside it; on the other side the cart's stand, a
## rail with the spare yoke and a wheel leaning on it. The ox and the cart
## themselves stand here only while they are home (OxCarts): where, in the
## mesh's "ox" and "cart" metas (model units).

const G := preload("res://scripts/core/village/building_gen.gd")
const M := G.Mat


static func build(b: G._B) -> void:
	var st: Resource = G.style("ox_station")
	var r := b.rng
	var w: float = st.width
	var d: float = st.depth
	var g := 0.03
	b.tint = Color(0.8, 0.7, 0.56)
	b.box(Vector3.ZERO, Vector3(w + 0.1, g, d + 0.1), M.SOIL)
	b.tint = Color.WHITE
	# The byre: wattle at the back and sides between leaning posts.
	var bw: float = w * st.byre_width
	var bd: float = st.byre_depth
	var wh: float = st.wall_height
	var x0 := -w * 0.5 + 0.06
	var x1 := x0 + bw
	var z0 := -d * 0.5 + 0.05
	var z1 := z0 + bd
	var xc := (x0 + x1) * 0.5
	var zc := (z0 + z1) * 0.5
	G._sheet(b, Vector3(xc, g, z0), Vector3.RIGHT, Vector3.BACK, bw, wh, M.WATTLE)
	G._sheet(b, Vector3(x0, g, zc), Vector3.BACK, Vector3.LEFT, bd, wh, M.WATTLE)
	G._sheet(b, Vector3(x1, g, zc), Vector3.BACK, Vector3.RIGHT, bd, wh * 0.62, M.WATTLE)
	for x: float in [x0, x1]:
		G._post(b, Vector3(x, 0, z1), g + wh, 0.032, 0.006)
		b.beam(Vector3(x, 0, z0), Vector3(x, g + wh, z0), 0.026, 4, M.TIMBER)
	b.beam(Vector3(x0 - 0.04, g + wh, z1), Vector3(x1 + 0.04, g + wh + 0.01, z1), 0.026, 5, M.TIMBER, M.LOG_END)
	# Inside: its dark back wall, the rack of hay along it, litter.
	G._rect_on(b, Vector3(xc, g, z0 + 0.012), Vector3.RIGHT, Vector3.BACK, bw - 0.04, wh - 0.02, M.DARK)
	b.beam(Vector3(x0 + 0.05, g + 0.26, z0 + 0.1), Vector3(x1 - 0.05, g + 0.27, z0 + 0.1), 0.085, 6, M.THATCH)
	for i in 7:
		var x := lerpf(x0 + 0.08, x1 - 0.08, i / 6.0)
		b.beam(Vector3(x, g + 0.12, z0 + 0.12), Vector3(x + r.randf_range(-0.015, 0.015), g + 0.36, z0 + 0.2), 0.011, 4, M.TIMBER)
	b.beam(Vector3(x0 + 0.04, g + 0.36, z0 + 0.2), Vector3(x1 - 0.04, g + 0.36, z0 + 0.2), 0.013, 4, M.TIMBER)
	b.tint = Color(0.95, 0.86, 0.66)
	b.box(Vector3(xc, g, zc + 0.04), Vector3(bw - 0.12, 0.012, bd - 0.1), M.THATCH)
	b.tint = Color.WHITE
	# The roof: wattle gables, thick thatch, the ridge's ends crossed.
	var pitch: float = st.roof_pitch
	G._gable_fill(b, Vector3(xc, 0, zc), bw, bd, g, g + wh, pitch, M.WATTLE)
	G._gable(b, Vector3(xc, g + wh, zc), -bw * 0.5 - 0.11, bw * 0.5 + 0.11, bd, pitch, 0.12, M.THATCH, M.THATCH, 0.09)
	for s: float in [-1.0, 1.0]:
		G._horns(b, Vector3(xc, g + wh, zc), s * (bw * 0.5 + 0.08), bd, pitch, 0.1, 0.16, 0.016)
	b.attached = true
	# The trough, hewn from a log, by the byre's open end.
	var t := Vector3(x1 + 0.17, g, z0 + 0.16)
	b.box(t, Vector3(0.18, 0.11, 0.34), M.LOGS_H)
	b.box(t + Vector3(0, 0.111, 0), Vector3(0.12, 0.006, 0.28), M.WATER)
	# Hay, forked into a heap in the front corner.
	G._haystack(b, Vector3(x0 + 0.12, g - 0.02, z1 + 0.3), 0.5)
	b.beam(Vector3(x0 + 0.26, g, z1 + 0.34), Vector3(x0 + 0.12, g + 0.42, z1 + 0.2), 0.009, 4, M.TIMBER)
	# The rail by the stand: the spare yoke over it, a wheel leaning on it.
	var rx := w * 0.5 - 0.03
	for z: float in [z0 + 0.1, z0 + 0.62]:
		G._post(b, Vector3(rx, 0, z), 0.3, 0.02, 0.012)
	b.beam(Vector3(rx, 0.27, z0 + 0.04), Vector3(rx, 0.28, z0 + 0.68), 0.016, 4, M.TIMBER)
	b.tint = Color(0.95, 0.85, 0.72)
	b.beam(Vector3(rx - 0.015, 0.31, z0 + 0.2), Vector3(rx - 0.005, 0.315, z0 + 0.5), 0.026, 5, M.TIMBER, M.LOG_END)
	b.tint = Color.WHITE
	var lean := Vector3(-0.3, 0.0, 0.0)
	b.begin_piece()
	b.beam(Vector3(rx + 0.07, 0.2, z0 + 0.66), Vector3(rx + 0.045, 0.2, z0 + 0.66) + lean * 0.02, 0.2, 10, M.TIMBER, M.PLANKS)
	b.beam(Vector3(rx + 0.08, 0.2, z0 + 0.66), Vector3(rx + 0.035, 0.2, z0 + 0.66), 0.045, 6, M.DARK)
	b.end_piece()
	# Wheel ruts through the yard where the cart stands.
	b.tint = Color(0.55, 0.47, 0.38)
	for s: float in [-1.0, 1.0]:
		b.box(Vector3(x1 + 0.44 + 0.15 * s, g, d * 0.12), Vector3(0.05, 0.004, d * 0.8), M.SOIL)
	b.tint = Color.WHITE
	b.attached = false
	b.footprint = Vector2(w + 0.12, d + 0.12)
	# (The ox before its byre, side on, its head in the hay: under the eaves the
	# roof would hide it.)
	b.meta["ox"] = Vector3(-0.08, g, z1 + 0.4)
	b.meta["cart"] = Vector3(x1 + 0.44, g, d * 0.5 + 0.05)
