class_name MeshKit
extends RefCounted
## Building blocks for hand-built props' meshes: boxes, prisms / frustums,
## discs and extruded outlines, flat-shaded. UVs are world units along each
## surface (u around / along, v up the sides; x, z on tops), so the stone
## shader paints courses and blocks at the world's texel size whatever the
## part's size. The vertex color carries a tint (rgb) and the material id
## (alpha, MAT_* / MAT_SLOTS) - see level_stone.gdshader.
##
##   var k := MeshKit.new()
##   k.box(Vector3(0, 0.5, 0), Vector3(2, 1, 2), MeshKit.MAT_BLOCKS)
##   k.xf = Transform3D(Basis(), Vector3(0, 1, 0))   # later parts placed so
##   k.prism(Vector3.ZERO, 0.6, 0.6, 4.0, 12, MeshKit.MAT_SHAFT)
##   mesh = k.commit()

## Ashlar blocks in courses.
const MAT_BLOCKS := 0
## Smooth column drums with fluting.
const MAT_SHAFT := 1
## Carved moulding: bands with a lit top edge.
const MAT_TRIM := 2
## The dark beyond a doorway (no light).
const MAT_VOID := 3
## Big flat slabs (tops, treads).
const MAT_SLAB := 4
## Rough broken stone.
const MAT_ROUGH := 5
## Bark (AutumnTree; autumn_leaves.gdshader).
const MAT_BARK := 6
## Bronze (brazier bowls, rods).
const MAT_METAL := 7
## Leaded glass lit from inside (windows; glows).
const MAT_GLASS := 8
## Cloth in the tint's color, a fine weave (carpets).
const MAT_CLOTH := 9
## A lit space beyond (an open door into a lit hall): glows in the tint's
## color, brighter low down.
const MAT_GLOW := 10
## Slate roof shingles in staggered rows.
const MAT_SLATE := 11
## Planks of dark wood with a grain (benches, boards).
const MAT_WOOD := 12
## Wrought iron: near black, a dull highlight on top (fences, lamp posts).
const MAT_IRON := 13
## Moving water: ripples round the part's middle on tops, falling streaks
## down the sides (fountains).
const MAT_WATER := 14
## Book spines on shelves (a bookcase's front).
const MAT_BOOKS := 15
const MAT_SLOTS := 16.0

## Applied to every part added after it is set.
var xf := Transform3D.IDENTITY
## Tint (rgb) of the parts added after it is set.
var tint := Color.WHITE

var _st := SurfaceTool.new()
var _any := false

## UV2 off a face's own corners (0..1 across it; boxes give them) lets the
## stone shader find the face's edges - a lit arris, a shaded foot, where a
## level asks for it. Everything else carries this: none.
const NO_EDGE := Vector2(-1, -1)


func _init() -> void:
	_st.begin(Mesh.PRIMITIVE_TRIANGLES)


func commit() -> ArrayMesh:
	if not _any:
		return null
	return _st.commit()


## One triangle, flat-shaded with normal `n` (local), wound to face it.
func tri(a: Vector3, b: Vector3, c: Vector3, ua: Vector2, ub: Vector2, uc: Vector2, n: Vector3, mat: int,
		ea := NO_EDGE, eb := NO_EDGE, ec := NO_EDGE) -> void:
	var col := Color(tint.r, tint.g, tint.b, (mat + 0.5) / MAT_SLOTS)
	var wa := xf * a
	var wb := xf * b
	var wc := xf * c
	var wn := (xf.basis * n).normalized()
	# Godot: front faces wind clockwise (seen from the front).
	if (wb - wa).cross(wc - wa).dot(wn) > 0.0:
		var t := wb
		wb = wc
		wc = t
		var tu := ub
		ub = uc
		uc = tu
		var te := eb
		eb = ec
		ec = te
	_st.set_color(col)
	_st.set_normal(wn)
	for v: Array in [[wa, ua, ea], [wb, ub, eb], [wc, uc, ec]]:
		_st.set_uv(v[1])
		_st.set_uv2(v[2])
		_st.add_vertex(v[0])
	_any = true


## A double-sided card (cull off in its shader): corners a..d with their own
## normals (a crown's round volume), UVs and color (tint rgb + `mat`).
func card(pts: Array[Vector3], uvs: Array[Vector2], nrm: Array[Vector3], mat: int) -> void:
	var col := Color(tint.r, tint.g, tint.b, (mat + 0.5) / MAT_SLOTS)
	for i: int in [0, 1, 2, 0, 2, 3]:
		_st.set_color(col)
		_st.set_normal((xf.basis * nrm[i]).normalized())
		_st.set_uv(uvs[i])
		_st.set_uv2(NO_EDGE)
		_st.add_vertex(xf * pts[i])
	_any = true


## A transform whose y axis runs from `from` to `to` (for a prism along it).
static func along(from: Vector3, to: Vector3) -> Transform3D:
	var y := (to - from).normalized()
	var ref := Vector3.FORWARD if absf(y.dot(Vector3.FORWARD)) < 0.9 else Vector3.RIGHT
	var x := y.cross(ref).normalized()
	var z := x.cross(y)
	return Transform3D(Basis(x, y, z), from)


func quad(a: Vector3, b: Vector3, c: Vector3, d: Vector3, ua: Vector2, ub: Vector2, uc: Vector2, ud: Vector2, n: Vector3, mat: int,
		edged := false) -> void:
	if edged:
		tri(a, b, c, ua, ub, uc, n, mat, Vector2(0, 0), Vector2(1, 0), Vector2(1, 1))
		tri(a, c, d, ua, uc, ud, n, mat, Vector2(0, 0), Vector2(1, 1), Vector2(0, 1))
	else:
		tri(a, b, c, ua, ub, uc, n, mat)
		tri(a, c, d, ua, uc, ud, n, mat)


## An axis-aligned box around `center` (local), `size` across. `top_mat`
## (-1: same) for its top face; no bottom face unless `bottom`.
func box(center: Vector3, size: Vector3, mat: int, top_mat := -1, bottom := false) -> void:
	var h := size * 0.5
	var lo := center - h
	var hi := center + h
	var tm := mat if top_mat < 0 else top_mat
	# Sides: u along the face (x or z), v up (y).
	quad(Vector3(lo.x, lo.y, hi.z), Vector3(hi.x, lo.y, hi.z), Vector3(hi.x, hi.y, hi.z), Vector3(lo.x, hi.y, hi.z),
		Vector2(lo.x, lo.y), Vector2(hi.x, lo.y), Vector2(hi.x, hi.y), Vector2(lo.x, hi.y), Vector3.BACK, mat, true)
	quad(Vector3(hi.x, lo.y, lo.z), Vector3(lo.x, lo.y, lo.z), Vector3(lo.x, hi.y, lo.z), Vector3(hi.x, hi.y, lo.z),
		Vector2(-hi.x, lo.y), Vector2(-lo.x, lo.y), Vector2(-lo.x, hi.y), Vector2(-hi.x, hi.y), Vector3.FORWARD, mat, true)
	quad(Vector3(hi.x, lo.y, hi.z), Vector3(hi.x, lo.y, lo.z), Vector3(hi.x, hi.y, lo.z), Vector3(hi.x, hi.y, hi.z),
		Vector2(-hi.z, lo.y), Vector2(-lo.z, lo.y), Vector2(-lo.z, hi.y), Vector2(-hi.z, hi.y), Vector3.RIGHT, mat, true)
	quad(Vector3(lo.x, lo.y, lo.z), Vector3(lo.x, lo.y, hi.z), Vector3(lo.x, hi.y, hi.z), Vector3(lo.x, hi.y, lo.z),
		Vector2(lo.z, lo.y), Vector2(hi.z, lo.y), Vector2(hi.z, hi.y), Vector2(lo.z, hi.y), Vector3.LEFT, mat, true)
	quad(Vector3(lo.x, hi.y, lo.z), Vector3(hi.x, hi.y, lo.z), Vector3(hi.x, hi.y, hi.z), Vector3(lo.x, hi.y, hi.z),
		Vector2(lo.x, lo.z), Vector2(hi.x, lo.z), Vector2(hi.x, hi.z), Vector2(lo.x, hi.z), Vector3.UP, tm, true)
	if bottom:
		quad(Vector3(lo.x, lo.y, lo.z), Vector3(hi.x, lo.y, lo.z), Vector3(hi.x, lo.y, hi.z), Vector3(lo.x, lo.y, hi.z),
			Vector2(lo.x, lo.z), Vector2(hi.x, lo.z), Vector2(hi.x, hi.z), Vector2(lo.x, hi.z), Vector3.DOWN, mat, true)


## A frustum (prism when r0 == r1) standing on `base` (local): `sides`
## facets from radius r0 at the bottom to r1 at the top, `height` tall,
## turned `turn` radians. A top cap (`top_mat`, -1: same) unless `cap` is off.
func prism(base: Vector3, r0: float, r1: float, height: float, sides: int, mat: int,
		top_mat := -1, cap := true, turn := 0.0) -> void:
	var tm := mat if top_mat < 0 else top_mat
	var step := TAU / sides
	var facet := 2.0 * sin(step * 0.5) * (r0 + r1) * 0.5
	for i in sides:
		var a0 := turn + i * step
		var a1 := a0 + step
		var d0 := Vector3(cos(a0), 0.0, sin(a0))
		var d1 := Vector3(cos(a1), 0.0, sin(a1))
		var mid := Vector3(cos(a0 + step * 0.5), 0.0, sin(a0 + step * 0.5))
		var slope := (r0 - r1) / maxf(height, 0.001)
		var n := (mid + Vector3.UP * slope).normalized()
		var u0 := i * facet
		quad(base + d0 * r0, base + d1 * r0, base + d1 * r1 + Vector3.UP * height, base + d0 * r1 + Vector3.UP * height,
			Vector2(u0, base.y), Vector2(u0 + facet, base.y), Vector2(u0 + facet, base.y + height), Vector2(u0, base.y + height), n, mat)
		if cap and r1 > 0.0:
			var top := base + Vector3.UP * height
			tri(top, top + d0 * r1, top + d1 * r1, Vector2(top.x, top.z),
				Vector2(top.x + d0.x * r1, top.z + d0.z * r1), Vector2(top.x + d1.x * r1, top.z + d1.z * r1), Vector3.UP, tm)


## A flat disc (polygon) facing up at `center` (local); UV = local x, z.
func disc(center: Vector3, r: float, sides: int, mat: int) -> void:
	var step := TAU / sides
	for i in sides:
		var d0 := Vector3(cos(i * step), 0.0, sin(i * step)) * r
		var d1 := Vector3(cos((i + 1) * step), 0.0, sin((i + 1) * step)) * r
		tri(center, center + d0, center + d1, Vector2.ZERO, Vector2(d0.x, d0.z), Vector2(d1.x, d1.z), Vector3.UP, mat)


## An outline in the x-y plane (local; counter-clockwise or clockwise, no
## holes) extruded along z from z0 (back) to z1 (front). Faces: front, back
## (unless `back` is off) and the sides; edges lying on y = 0 get no side
## (they stand on the ground). Side UVs: u along the outline, v = z (on
## upright edges u = z, v = y, so courses stay level).
func extrude(outline: PackedVector2Array, z0: float, z1: float, mat: int, side_mat := -1, back := true) -> void:
	var sm := mat if side_mat < 0 else side_mat
	var idx := Geometry2D.triangulate_polygon(outline)
	for i in range(0, idx.size(), 3):
		var p := [outline[idx[i]], outline[idx[i + 1]], outline[idx[i + 2]]]
		tri(Vector3(p[0].x, p[0].y, z1), Vector3(p[1].x, p[1].y, z1), Vector3(p[2].x, p[2].y, z1),
			p[0], p[1], p[2], Vector3.BACK, mat)
		if back:
			tri(Vector3(p[0].x, p[0].y, z0), Vector3(p[1].x, p[1].y, z0), Vector3(p[2].x, p[2].y, z0),
				Vector2(-p[0].x, p[0].y), Vector2(-p[1].x, p[1].y), Vector2(-p[2].x, p[2].y), Vector3.FORWARD, mat)
	# Outward normals: which side is out depends on the outline's direction
	# (signed area, y up).
	var area := 0.0
	for i in outline.size():
		var a := outline[i]
		var b := outline[(i + 1) % outline.size()]
		area += a.x * b.y - b.x * a.y
	var ccw := area > 0.0
	var u := 0.0
	for i in outline.size():
		var a := outline[i]
		var b := outline[(i + 1) % outline.size()]
		var len := a.distance_to(b)
		if len < 1e-5 or (absf(a.y) < 1e-4 and absf(b.y) < 1e-4):
			u += len
			continue
		var e := (b - a) / len
		var n2 := Vector2(e.y, -e.x) if ccw else Vector2(-e.y, e.x)
		var n := Vector3(n2.x, n2.y, 0.0)
		if absf(e.y) > 0.7:
			# Upright edges (jambs): courses stay level - v up.
			quad(Vector3(a.x, a.y, z0), Vector3(b.x, b.y, z0), Vector3(b.x, b.y, z1), Vector3(a.x, a.y, z1),
				Vector2(z0, a.y), Vector2(z0, b.y), Vector2(z1, b.y), Vector2(z1, a.y), n, sm)
		else:
			quad(Vector3(a.x, a.y, z0), Vector3(b.x, b.y, z0), Vector3(b.x, b.y, z1), Vector3(a.x, a.y, z1),
				Vector2(u, z0), Vector2(u + len, z0), Vector2(u + len, z1), Vector2(u, z1), n, sm)
		u += len
