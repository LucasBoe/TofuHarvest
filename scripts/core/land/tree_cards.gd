class_name TreeCards
extends RefCounted
## Leaf-cluster card trees: real 3D trees whose crowns are made of crossed
## cards carrying cut-out pixel-art leaf clusters (generated here at world
## texel size: small leaves with lit top edges, darker undersides, darker
## toward the bottom, dark outline). The cards get "spherical" normals (from
## the crown center outward), so a crown is lit as one leafy volume - lit
## top, shaded bottom - with a jagged leafy silhouette, and casts leafy
## shadows through its cutouts.
##   broadleaf: trunk + branches, ~16 clusters on an ellipsoid shell
##   fir:       thin trunk, 5 tiers of drooping needle fans, a tip
## Meshes are unit size (base at y = 0, ~1 wide, 1 tall) like the other
## stand-ins; vertex alpha 1 = leaves (atlas UV), 0 = bark.

const SHADER := preload("res://shaders/tree_cards.gdshader")
## Atlas: 4 broadleaf clusters (row 0) + 4 needle fans (row 1), 32 px each.
const TILE := 32
const PER_ROW := 4
## Small needle sprigs for the firs (SPRIG px, shown 1:1), a row below the
## 32 px tiles.
const SPRIG := 16
const SPRIGS := 8
## Fir density: tier spacing and the spacing of boughs around a tier, as
## shares of a sprig's length.
const FIR_TIER_GAP := 0.42
const FIR_BOUGH_GAP := 0.75
## Full atlas size: 2 rows of 32 px tiles, a row of sprigs.
const ATLAS := Vector2(128, 80)
## Self-shading of the crowns: how much the underside / inside of a crown
## darkens (0 = off: the leaf texture's own light carries the form).
const CROWN_SHADE := 0.0

## UV offset marking the cut faces of felled wood (_Mesh.caps; the shader
## takes UV.x > 2 as cut wood).
const CUT_UV := Vector2(4, 0)

static var _material: ShaderMaterial
static var _cache: Dictionary = {}


static var _dead_mat: ShaderMaterial
static var _log_mat: ShaderMaterial


## Card-tree shader with weathered grey-brown bark (fallen logs, stumps).
static func log_material() -> ShaderMaterial:
	if _log_mat == null:
		_log_mat = ShaderMaterial.new()
		_log_mat.shader = SHADER
		_log_mat.set_shader_parameter("bark", Color(0.27, 0.23, 0.19))
	return _log_mat


## Card-tree shader with weathered brown bark (dead swamp trees).
static func dead_material() -> ShaderMaterial:
	if _dead_mat == null:
		_dead_mat = ShaderMaterial.new()
		_dead_mat.shader = SHADER
		_dead_mat.set_shader_parameter("bark", Color(0.38, 0.35, 0.29))
	return _dead_mat


static func material() -> ShaderMaterial:
	if _material == null:
		_material = ShaderMaterial.new()
		_material.shader = SHADER
		_material.set_shader_parameter("atlas", _atlas())
	return _material


## Variant meshes for a broadleaf or a fir. The mesh is 1 wide and
## `aspect` tall (scaled uniformly, so leaves are never stretched); `card` is
## the card size in those units that maps one atlas pixel to one world texel.
static func meshes(conifer: bool, aspect: float, card: float) -> Array:
	var key := "%s_%.2f_%.3f" % ["fir" if conifer else "leaf", aspect, card]
	if _cache.has(key):
		return _cache[key]
	var rng := RandomNumberGenerator.new()
	rng.seed = 777 if conifer else 555
	var out := []
	for i in (4 if conifer else VARIANTS.size()):
		if conifer:
			out.append(_fir(rng, aspect, card))
		else:
			out.append(_broadleaf(rng, aspect, card, VARIANTS[i]))
	_cache[key] = out
	return out


## Bare dead trees for the swamps (bark only, ~1 wide, 1.5 tall), variants.
static func dead_meshes() -> Array:
	if _cache.has("dead"):
		return _cache["dead"]
	var rng := RandomNumberGenerator.new()
	rng.seed = 999
	var out := []
	for i in 5:
		out.append(_dead(rng))
	_cache["dead"] = out
	return out


## Fallen logs and stumps (bark only, unit length ~1), variants.
static func log_meshes() -> Array:
	if _cache.has("logs"):
		return _cache["logs"]
	var rng := RandomNumberGenerator.new()
	rng.seed = 1234
	var out := []
	for i in 4:
		var b := _Mesh.new()
		if i == 3:
			# Stump with a jagged top.
			b.prism(Vector3.ZERO, Vector3(0.02, 0.16, 0.0), 0.11, 0.09)
			b.prism(Vector3(0.02, 0.16, 0.0), Vector3(0.05, 0.24, 0.02), 0.05, 0.01)
		else:
			var r := rng.randf_range(0.06, 0.09)
			var a := Vector3(-0.5, r * 0.8, 0)
			var e := Vector3(0.5, r * 0.7, rng.randf_range(-0.08, 0.08))
			b.prism(a, e, r, r * 0.75)
			# A broken branch stub sticking up.
			var m := a.lerp(e, rng.randf_range(0.3, 0.7))
			b.prism(m, m + Vector3(rng.randf_range(-0.1, 0.1), 0.18, rng.randf_range(-0.12, 0.12)), r * 0.45, r * 0.2)
			if i == 1:
				# Root plate at the thick end.
				b.prism(a - Vector3(0.03, 0, 0), a - Vector3(0.06, -0.1, 0), r * 2.0, r * 1.6)
		out.append(b.commit())
	_cache["logs"] = out
	return out


## A log cut from a felled tree (Timber): straight, a little tapered,
## both ends cut (pale wood), a branch stub. Along X from -0.5 to 0.5, radius
## 1 (instances scale it to the trunk).
static func cut_log_mesh() -> ArrayMesh:
	if _cache.has("cut_log"):
		return _cache["cut_log"]
	var b := _Mesh.new()
	var a := Vector3(-0.5, 0, 0)
	var e := Vector3(0.5, 0, 0.04)
	b.prism(a, e, 1.0, 0.88)
	b.caps(a, e, 1.0, 0.88, true, true)
	var m := a.lerp(e, 0.62)
	b.prism(m + Vector3(0, 0.7, 0), m + Vector3(0.12, 1.5, 0.25), 0.32, 0.18)
	_cache["cut_log"] = b.commit()
	return _cache["cut_log"]


## The stump a felled tree leaves: a wider foot, a flat cut top (pale wood).
## Height 1, radius 1 (instances scale it to the trunk).
static func stump_mesh() -> ArrayMesh:
	if _cache.has("stump"):
		return _cache["stump"]
	var b := _Mesh.new()
	b.prism(Vector3(0, -0.4, 0), Vector3(0, 0.35, 0), 1.45, 1.0)
	var top := Vector3(0.04, 1.0, 0.0)
	b.prism(Vector3(0, 0.3, 0), top, 1.0, 0.94)
	b.caps(Vector3(0, 0.3, 0), top, 1.0, 0.94, false, true)
	_cache["stump"] = b.commit()
	return _cache["stump"]


# ---------------------------------------------------------------------------
# Meshes
# ---------------------------------------------------------------------------

## Crooked bare trunk that forks into a few crooked branches, some snapped
## short; the odd one just a broken-off stump.
static func _dead(rng: RandomNumberGenerator) -> ArrayMesh:
	var b := _Mesh.new()
	var stump := rng.randf() < 0.2
	var h := rng.randf_range(0.5, 0.7) if stump else rng.randf_range(1.0, 1.35)
	var p := Vector3.ZERO
	var r := 0.065
	var segs := 2 if stump else 4
	var top := Vector3.ZERO
	for i in segs:
		var nxt := p + Vector3(rng.randf_range(-0.08, 0.08), h / segs, rng.randf_range(-0.08, 0.08))
		b.prism(p, nxt, r, r * 0.8)
		p = nxt
		r *= 0.8
		if not stump and i >= 1:
			_branch(b, p, r * 0.75, rng, 2)
			if i >= 2 and rng.randf() < 0.6:
				_branch(b, p, r * 0.7, rng, 1)
		top = p
	if not stump:
		_branch(b, top, r * 0.8, rng, 2)
	return b.commit()


static func _branch(b: _Mesh, from: Vector3, r: float, rng: RandomNumberGenerator, depth: int) -> void:
	var a := rng.randf() * TAU
	var up := rng.randf_range(0.35, 0.9)
	var dir := Vector3(cos(a), up, sin(a)).normalized()
	var length := rng.randf_range(0.2, 0.4) * (1.0 if depth > 1 else 0.7)
	if rng.randf() < 0.25:
		length *= 0.4 # snapped off
	var mid := from + dir * length * 0.5 + Vector3(rng.randf_range(-0.05, 0.05), 0, rng.randf_range(-0.05, 0.05))
	var end := mid + (dir + Vector3(rng.randf_range(-0.4, 0.4), rng.randf_range(-0.2, 0.3), rng.randf_range(-0.4, 0.4))).normalized() * length * 0.5
	b.prism(from, mid, r, r * 0.75)
	b.prism(mid, end, r * 0.75, r * 0.4)
	if depth > 1:
		for k in rng.randi_range(1, 2):
			_branch(b, mid.lerp(end, rng.randf_range(0.3, 1.0)), r * 0.5, rng, depth - 1)

## Broadleaf shapes: [crown bottom (share of height), crown width, lobes,
## trunk radius]. Real broadleaf crowns are big closed domes / ovals that
## make up most of the tree; the trunk only shows below them.
const SHAPES := {
	"round": [0.3, 0.98, 3, 0.032],   # oak-like dome
	"oval": [0.24, 0.72, 2, 0.028],   # beech / lime: taller than wide
	"spread": [0.36, 1.08, 3, 0.036], # broad, flat-topped
	"young": [0.4, 0.62, 1, 0.018],   # sapling: small crown, thin stem
	"tall": [0.6, 0.62, 2, 0.022],    # dense-forest tree: high, slim, crown on top
}
const VARIANTS := ["round", "oval", "round", "spread", "oval", "young", "tall", "tall", "tall"]
## Indices into VARIANTS: open-ground shapes and the tall forest trees.
const OPEN_VARIANTS := [0, 1, 2, 3, 4, 5]
const TALL_VARIANTS := [6, 7, 8]


static func _broadleaf(rng: RandomNumberGenerator, ay: float, card: float, shape := "round") -> ArrayMesh:
	var b := _Mesh.new()
	var sh: Array = SHAPES[shape]
	var top := ay * (0.72 if shape == "young" else (1.7 if shape == "tall" else 1.0))
	var y0: float = top * float(sh[0])
	var cw: float = float(sh[1]) * (0.75 if shape == "young" else 1.0) * 0.82
	var lean := Vector3(rng.randf_range(-0.04, 0.04), 0, rng.randf_range(-0.04, 0.04))
	var c := Vector3(0, (y0 + top) * 0.5, 0) + lean
	var rad := Vector3(cw * 0.5, (top - y0) * 0.5, cw * 0.5 * rng.randf_range(0.9, 1.0))
	if shape == "spread":
		rad.y *= 0.8
	if shape == "tall":
		rad.x *= rng.randf_range(0.85, 1.15)
		rad.z = rad.x * rng.randf_range(0.85, 1.0)
	# Lobes: a few overlapping sub-domes, so the outline is not a perfect ball.
	var lobes := []
	for l in int(sh[2]):
		var a := TAU * l / maxf(float(sh[2]), 1.0) + rng.randf() * 1.5
		var off := Vector3(cos(a) * rad.x * 0.3, rng.randf_range(-0.15, 0.1) * rad.y, sin(a) * rad.z * 0.3)
		if int(sh[2]) == 1:
			off = Vector3.ZERO
		lobes.append([c + off, rad * rng.randf_range(0.82, 0.92)])
	# Trunk up into the crown, short forks that vanish inside it.
	var tr: float = float(sh[3])
	b.prism(Vector3.ZERO, Vector3(0, y0 + rad.y * 0.4, 0) + lean, tr, tr * 0.6)
	for lb: Array in lobes:
		var lc: Vector3 = lb[0]
		b.prism(Vector3(0, y0 + rad.y * 0.15, 0) + lean * 0.7, lc.lerp(c, 0.3), tr * 0.5, tr * 0.25)
	# Clusters fill the lobes (denser toward the edge), enough to close the crown.
	# Enough cards to cover the crown's surface about twice over.
	var r_avg := (rad.x + rad.y + rad.z) / 3.0
	var n := clampi(int(4.0 * PI * r_avg * r_avg / (card * card) * 1.3), 14, 50)
	for i in n:
		var lb: Array = lobes[i % lobes.size()]
		var d := Vector3(rng.randf_range(-1, 1), rng.randf_range(-1, 1), rng.randf_range(-1, 1)).normalized()
		var p: Vector3 = (lb[0] as Vector3) + d * (lb[1] as Vector3) * lerpf(0.35, 0.95, sqrt(rng.randf()))
		# Underneath and deep inside the crown is dark, the outer top lit.
		var rel := (p - c) / rad
		var up := clampf(rel.y * 0.5 + 0.5, 0.0, 1.0)
		var outer := clampf(rel.length(), 0.0, 1.0)
		var jitter := rng.randf_range(0.92, 1.05)
		b.ao = lerpf(1.0 - CROWN_SHADE, 1.0, up * 0.7 + outer * 0.3) * (jitter if CROWN_SHADE > 0.0 else 1.0)
		b.cluster(p, c, rad, card * rng.randf_range(0.92, 1.05), rng.randi() % PER_ROW, rng)
	var leafy := b.commit()
	_crowns[leafy] = [c, rad, y0, tr, card / TILE, lean, shape]
	return leafy


## Broadleaf mesh -> what its bare crown grows from (_winter_crown's values),
## and the bare versions made so far, both ways.
static var _crowns := {}
static var _bare := {}
static var _leafy := {}


## The same tree with its branches in it, for the season without leaves
## (SeasonLook): made on first use. Other meshes: as they are.
static func bare(mesh: Mesh) -> Mesh:
	if not _crowns.has(mesh):
		return mesh
	if not _bare.has(mesh):
		var b := _Mesh.new()
		var arr := (mesh as ArrayMesh).surface_get_arrays(0)
		b.v = arr[Mesh.ARRAY_VERTEX]
		b.n = arr[Mesh.ARRAY_NORMAL]
		b.uv = arr[Mesh.ARRAY_TEX_UV]
		b.col = arr[Mesh.ARRAY_COLOR]
		var k: Array = _crowns[mesh]
		_winter_crown(b, k[0], k[1], k[2], k[3], k[4], k[5], k[6])
		_bare[mesh] = b.commit()
		_leafy[_bare[mesh]] = mesh
	return _bare[mesh]


## The tree in leaf for one of bare()'s meshes; others: as they are.
static func leafy(mesh: Mesh) -> Mesh:
	return _leafy.get(mesh, mesh)


## The branches a crown stands on, forking down to twigs one world texel
## thick (`px`), marked by UV.x 1.5 (tree_cards.gdshader). Its own random
## numbers, so the leafy trees stay as they were.
static func _winter_crown(b: _Mesh, c: Vector3, rad: Vector3, y0: float, tr: float, px: float, lean: Vector3, shape: String) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([shape, snappedf(rad.x, 0.001), snappedf(c.x, 0.001)])
	# The stem goes on up through the crown, bending a little.
	var p := Vector3(0, y0 * 0.92, 0) + lean * 0.6
	var top := c + Vector3(0, rad.y * 0.72, 0)
	var boughs := 5 if shape == "young" else (7 if shape == "tall" else 9)
	var steps := 4
	var knots := [p]
	for i in range(1, steps + 1):
		var q := p.lerp(top, float(i) / steps) + Vector3(rng.randf_range(-1, 1), 0, rng.randf_range(-1, 1)) * rad.x * 0.09
		b.stick(knots[-1], q, maxf(tr * lerpf(0.75, 0.2, float(i - 1) / steps), px * 0.6), maxf(tr * lerpf(0.75, 0.2, float(i) / steps), px * 0.5))
		knots.append(q)
	var turn := rng.randf() * TAU
	for i in boughs:
		var f := (float(i) + rng.randf() * 0.6) / boughs
		var at: Vector3 = (knots[mini(int(f * steps), steps - 1)] as Vector3).lerp(knots[mini(int(f * steps), steps - 1) + 1], fposmod(f * steps, 1.0))
		turn += 2.4 + rng.randf_range(-0.35, 0.35) # (golden angle)
		# Out to the crown's own shell: low boughs flat, high ones steep.
		var goal := c + Vector3(cos(turn) * rad.x, lerpf(-0.35, 0.95, f) * rad.y, sin(turn) * rad.z) * rng.randf_range(0.8, 0.98)
		_bough(b, rng, at, goal, maxf(tr * lerpf(0.5, 0.25, f), px * 0.6), px, 2)


static func _bough(b: _Mesh, rng: RandomNumberGenerator, from: Vector3, to: Vector3, r: float, px: float, depth: int) -> void:
	var way := to - from
	var l := way.length()
	# It sets off level and bends up.
	var mid := from + way * 0.5 + Vector3(rng.randf_range(-0.12, 0.12), rng.randf_range(-0.14, 0.02), rng.randf_range(-0.12, 0.12)) * l
	var thin := px * 0.5
	b.fine = 1.0 - depth * 0.35
	if depth == 2:
		b.stick(from, mid, r, maxf(r * 0.62, thin))
		b.stick(mid, to, maxf(r * 0.62, thin), thin)
	elif depth == 1:
		b.blade(from, mid, maxf(r, thin) * 1.25, thin * 1.25)
		b.blade(mid, to, thin * 1.25, thin)
	else:
		b.blade(from, to, thin * 1.2, thin)
	if depth == 0 or l < px * 5.0:
		return
	for k in (4 if depth == 2 else 2):
		var f := lerpf(0.35, 0.95, (float(k) + rng.randf()) / (4.0 if depth == 2 else 2.0))
		var at := from.lerp(mid, f * 2.0) if f < 0.5 else mid.lerp(to, f * 2.0 - 1.0)
		var side := way.normalized().cross(Vector3.UP).normalized() * (1.0 if k % 2 == 0 else -1.0)
		var dir := (way.normalized() * 0.75 + side * rng.randf_range(0.5, 1.0) + Vector3(0, rng.randf_range(0.1, 0.6), 0)).normalized()
		_bough(b, rng, at, at + dir * l * rng.randf_range(0.34, 0.55), maxf(r * 0.5, thin), px, depth - 1)


## Fir / spruce: a slim trunk and many tiers of boughs, each bough one or a
## few small needle sprigs (1:1 pixels) one after another, drooping more
## toward the tip - the crown reads as a mass of needles, no single card as a
## triangle. Wide at the bottom, narrowing to a pointed top; bough lengths
## vary and a few are missing.
static func _fir(rng: RandomNumberGenerator, ay: float, card: float) -> ArrayMesh:
	var b := _Mesh.new()
	b.prism(Vector3.ZERO, Vector3(0, 0.92 * ay, 0), 0.035, 0.012)
	var sm := card * float(SPRIG) / TILE # one sprig's length
	var base := rng.randf_range(0.14, 0.2)
	var tiers := clampi(int(0.7 * ay / (sm * FIR_TIER_GAP)), 6, 30)
	var w := rng.randf_range(0.88, 1.05)
	for t in tiers:
		var f := float(t) / (tiers - 1)
		var y := (lerpf(base, 0.86, f) + rng.randf_range(-0.01, 0.01)) * ay
		var reach := lerpf(0.46, 0.05, pow(f, 0.9)) * w * rng.randf_range(0.88, 1.1)
		var k := clampi(int(TAU * maxf(reach, sm * 0.6) / (sm * FIR_BOUGH_GAP)), 3, 16)
		var off := rng.randf() * TAU
		for i in k:
			if k > 4 and rng.randf() < 0.15:
				continue # a gap between boughs
			var a := off + TAU * i / k + rng.randf_range(-0.25, 0.25)
			var r := maxf(reach * rng.randf_range(0.65, 1.05), sm * 0.5)
			# Sprigs one after another along the bough, each drooping a bit more.
			var segs := maxi(1, int(ceil((r - sm * 0.3) / (sm * 0.7))))
			var p := Vector3(0, y, 0)
			for sg in segs:
				var droop := lerpf(0.3, 0.75, float(sg) / maxf(segs - 1, 1.0)) + f * 0.2
				b.fan(p, a + rng.randf_range(-0.12, 0.12), sm, 0, _sprig_uv(rng.randi() % SPRIGS), 1.0, droop)
				p += (Vector3(cos(a), 0, sin(a)) - Vector3(0, droop, 0)).normalized() * sm * 0.7
	# Top: a few short sprigs pointing up and out.
	var off := rng.randf() * TAU
	for i in 3:
		var a := off + TAU * i / 3.0
		b.fan(Vector3(0, 0.88 * ay, 0), a, sm * 0.8, 0, _sprig_uv(rng.randi() % SPRIGS), 1.0, -2.2)
	return b.commit()


class _Mesh:
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var uv := PackedVector2Array()
	var col := PackedColorArray()
	## Self-shading of the next leaf cards (1 = lit outer top, lower = deep
	## inside / underneath the crown).
	var ao := 1.0
	## How twiggy the next sticks are (0 stem .. 1 the finest): darker bark.
	var fine := 0.0

	func _tri(a: Vector3, b: Vector3, c: Vector3, na: Vector3, nb: Vector3, nc: Vector3,
			ua: Vector2, ub: Vector2, uc: Vector2, leaf: bool) -> void:
		var cc := Color(ao, ao, ao, 1.0) if leaf else Color(1, 1, 1, 0.0)
		for p: Array in [[a, na, ua], [b, nb, ub], [c, nc, uc]]:
			v.append(p[0])
			n.append(p[1])
			uv.append(p[2])
			col.append(cc)

	## Tapered 5-sided trunk / branch from a to e (bark).
	func prism(a: Vector3, e: Vector3, r0: float, r1: float) -> void:
		var dir := (e - a).normalized()
		var ref := Vector3.RIGHT if absf(dir.y) > 0.9 else Vector3.UP
		var ux := dir.cross(ref).normalized()
		var uy := ux.cross(dir).normalized()
		var sides := 5
		for i in sides:
			var a0 := TAU * i / sides
			var a1 := TAU * (i + 1) / sides
			var d0 := ux * cos(a0) + uy * sin(a0)
			var d1 := ux * cos(a1) + uy * sin(a1)
			_tri(a + d0 * r0, a + d1 * r0, e + d1 * r1, d0, d1, d1, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, false)
			_tri(a + d0 * r0, e + d1 * r1, e + d0 * r1, d0, d1, d0, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, false)

	## A thin three-sided prism (branches and twigs of the bare crown).
	func stick(a: Vector3, e: Vector3, r0: float, r1: float) -> void:
		var dir := (e - a).normalized()
		var ref := Vector3.RIGHT if absf(dir.y) > 0.9 else Vector3.UP
		var ux := dir.cross(ref).normalized()
		var uy := ux.cross(dir).normalized()
		var m := Vector2(1.5, fine)
		for i in 3:
			var d0 := ux * cos(TAU * i / 3.0 + 0.5) + uy * sin(TAU * i / 3.0 + 0.5)
			var d1 := ux * cos(TAU * (i + 1) / 3.0 + 0.5) + uy * sin(TAU * (i + 1) / 3.0 + 0.5)
			_tri(a + d0 * r0, a + d1 * r0, e + d1 * r1, d0, d1, d1, m, m, m, false)
			_tri(a + d0 * r0, e + d1 * r1, e + d0 * r1, d0, d1, d0, m, m, m, false)

	## A flat strip facing up, toward the camera above: the fine twigs, too
	## thin to show sides.
	func blade(a: Vector3, e: Vector3, r0: float, r1: float) -> void:
		var side := (e - a).cross(Vector3.UP)
		side = side.normalized() if side.length_squared() > 1e-8 else Vector3.RIGHT
		var up := side.cross(e - a).normalized()
		var m := Vector2(1.5, fine)
		_tri(a - side * r0, a + side * r0, e + side * r1, up, up, up, m, m, m, false)
		_tri(a - side * r0, e + side * r1, e - side * r1, up, up, up, m, m, m, false)

	## The cut faces closing a prism(a, e, r0, r1) at a (`at_a`) and / or e.
	## Marked by their UV (bark has UV 0, leaves 0..1): CUT_UV + the spot on
	## the face (-1..1, center 0) - not by vertex color, which the MultiMeshes
	## multiply with their instance colors.
	func caps(a: Vector3, e: Vector3, r0: float, r1: float, at_a: bool, at_e: bool) -> void:
		var dir := (e - a).normalized()
		var ref := Vector3.RIGHT if absf(dir.y) > 0.9 else Vector3.UP
		var ux := dir.cross(ref).normalized()
		var uy := ux.cross(dir).normalized()
		var sides := 5
		for i in sides:
			var a0 := TAU * i / sides
			var a1 := TAU * (i + 1) / sides
			var d0 := ux * cos(a0) + uy * sin(a0)
			var d1 := ux * cos(a1) + uy * sin(a1)
			var u0 := CUT_UV + Vector2(cos(a0), sin(a0))
			var u1 := CUT_UV + Vector2(cos(a1), sin(a1))
			if at_a:
				_tri(a, a + d1 * r0, a + d0 * r0, -dir, -dir, -dir, CUT_UV, u1, u0, false)
			if at_e:
				_tri(e, e + d0 * r1, e + d1 * r1, dir, dir, dir, CUT_UV, u0, u1, false)

	## One leaf cluster: two crossed cards around p, facing out of the crown
	## (biased upward, so the cluster reads from above), spherical normals.
	func cluster(p: Vector3, c: Vector3, rad: Vector3, size: float, tile: int, rng: RandomNumberGenerator) -> void:
		var out := ((p - c) / rad + Vector3(0, 0.6, 0)).normalized()
		var ref := Vector3.RIGHT if absf(out.y) > 0.95 else Vector3.UP
		var u := out.cross(ref).normalized()
		var w := out.cross(u).normalized()
		var spin := rng.randf() * TAU
		var u2 := u * cos(spin) + w * sin(spin)
		var w2 := out.cross(u2).normalized()
		_card(p, u2, w2, size, tile, c, rad)
		_card(p, u2, out, size * 0.85, tile, c, rad)

	func _card(p: Vector3, ax: Vector3, ay: Vector3, size: float, tile: int, c: Vector3, rad: Vector3) -> void:
		var h := size * 0.5
		var pts := [p - ax * h - ay * h, p + ax * h - ay * h, p + ax * h + ay * h, p - ax * h + ay * h]
		var t := TreeCards._tile_uv(tile)
		var uvs := [Vector2(t.position.x, t.end.y), t.end, Vector2(t.end.x, t.position.y), t.position]
		var nn := []
		for q: Vector3 in pts:
			nn.append(((q - c) / rad + Vector3(0, 0.35, 0)).normalized())
		_tri(pts[0], pts[1], pts[2], nn[0], nn[1], nn[2], uvs[0], uvs[1], uvs[2], true)
		_tri(pts[0], pts[2], pts[3], nn[0], nn[2], nn[3], uvs[0], uvs[2], uvs[3], true)

	## A drooping needle fan from the trunk at `at`, pointing out at angle a.
	## `uvr` overrides the tile (sprigs); `taper` = root width / tip width;
	## `droop` tilts it down (negative: up).
	func fan(at: Vector3, a: float, r: float, tile: int, uvr := Rect2(), taper := 0.25, droop := 0.55) -> void:
		var radial := Vector3(cos(a), 0, sin(a))
		var tangent := Vector3(-sin(a), 0, cos(a))
		var down := (radial - Vector3(0, droop, 0)).normalized()
		var root := at + Vector3(0, 0.06 if uvr.size == Vector2.ZERO else 0.0, 0)
		var tip := root + down * r
		var hw := r * 0.5
		# Texture apex (top of the tile) at the trunk, the wide end outward.
		var t := TreeCards._tile_uv(tile) if uvr.size == Vector2.ZERO else uvr
		var pts := [root - tangent * hw * taper, root + tangent * hw * taper, tip + tangent * hw, tip - tangent * hw]
		var uvs := [t.position, Vector2(t.end.x, t.position.y), t.end, Vector2(t.position.x, t.end.y)]
		var nn := []
		for q: Vector3 in pts:
			nn.append(((q - Vector3(0, at.y - 0.1, 0)) * Vector3(1, 1.6, 1) + Vector3(0, 0.5, 0)).normalized())
		_tri(pts[0], pts[1], pts[2], nn[0], nn[1], nn[2], uvs[0], uvs[1], uvs[2], true)
		_tri(pts[0], pts[2], pts[3], nn[0], nn[2], nn[3], uvs[0], uvs[2], uvs[3], true)

	func tip(at: Vector3, h: float, tile: int) -> void:
		var t := TreeCards._tile_uv(tile)
		for ax: Vector3 in [Vector3.RIGHT, Vector3.BACK]:
			var w := h * 0.45
			var pts := [at + Vector3(0, h, 0) - ax * w * 0.2, at + Vector3(0, h, 0) + ax * w * 0.2, at + ax * w, at - ax * w]
			var uvs := [t.position, Vector2(t.end.x, t.position.y), t.end, Vector2(t.position.x, t.end.y)]
			var nn := [Vector3.UP, Vector3.UP, (ax + Vector3.UP).normalized(), (-ax + Vector3.UP).normalized()]
			_tri(pts[0], pts[1], pts[2], nn[0], nn[1], nn[2], uvs[0], uvs[1], uvs[2], true)
			_tri(pts[0], pts[2], pts[3], nn[0], nn[2], nn[3], uvs[0], uvs[2], uvs[3], true)

	func commit() -> ArrayMesh:
		var arr := []
		arr.resize(Mesh.ARRAY_MAX)
		arr[Mesh.ARRAY_VERTEX] = v
		arr[Mesh.ARRAY_NORMAL] = n
		arr[Mesh.ARRAY_TEX_UV] = uv
		arr[Mesh.ARRAY_COLOR] = col
		var m := ArrayMesh.new()
		m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
		return m


static func _sprig_uv(i: int) -> Rect2:
	var px := Rect2(Vector2(i * SPRIG, 2 * TILE), Vector2(SPRIG, SPRIG))
	return Rect2((px.position + Vector2(0.5, 0.5)) / ATLAS, (px.size - Vector2.ONE) / ATLAS)


static func _tile_uv(tile: int) -> Rect2:
	var px := Rect2(Vector2(tile % PER_ROW, tile / PER_ROW) * TILE, Vector2(TILE, TILE))
	# Half-texel inset so nearest sampling never bleeds into the neighbor.
	return Rect2((px.position + Vector2(0.5, 0.5)) / ATLAS, (px.size - Vector2.ONE) / ATLAS)


# ---------------------------------------------------------------------------
# Leaf atlas
# ---------------------------------------------------------------------------
# Painted the way a pixel artist builds a bush: a base blob in the mid tone,
# pointed leaves in the light tone on the lit side (top left) breaking the
# silhouette, cool teal shadow leaves bottom right, the deepest shade at the
# far edge, then a few warm highlight leaves. Each leaf is a small pointed
# shape with a darker underside, so single leaves read inside the mass.
# Colors carry the hue shift (warm lights, cool shadows); the per-tree tint
# multiplies on top (stored / 1.6, the shader scales back).

const EXPORT_PATH := "res://sprites/foliage/leaf_atlas.png"
## A hand-painted atlas here (same layout, 128 x 64: bush tiles, fan tiles;
## leaves painted on top marked by alpha 0.9, their lit top edges 0.8)
## replaces the generated one.
const CUSTOM_PATH := "res://sprites/foliage/leaf_atlas_custom.png"

const PALETTE := [
	Color(0.20, 0.27, 0.31), # 0 deepest shade (cool)
	Color(0.36, 0.49, 0.52), # 1 shadow (teal)
	Color(0.62, 0.65, 0.57), # 2 base
	Color(0.86, 0.89, 0.64), # 3 light
	Color(1.06, 1.05, 0.58), # 4 highlight (warm)
]
## Leaf stamps ("X" = leaf), pointing down; mirrored at random.
const LEAVES := [
	["..X..", ".XXX.", "XXXXX", ".XXX.", "..XX.", "...X."],
	[".XX.", "XXXX", "XXX.", ".XX.", ".X.."],
	["..XX", ".XXX", "XXX.", "XX..", "X..."],
	[".X.", "XXX", "XXX", ".X."],
]
const NEEDLES := [
	["X...", ".X..", "..XX"],
	["X....", ".X...", "..X..", "...XX"],
	["X..", ".XX"],
]


static func _atlas() -> Texture2D:
	if ResourceLoader.exists(CUSTOM_PATH):
		return load(CUSTOM_PATH)
	var img := Image.create(int(ATLAS.x), int(ATLAS.y), false, Image.FORMAT_RGBA8)
	var rng := RandomNumberGenerator.new()
	rng.seed = 4242
	var top_rng := RandomNumberGenerator.new()
	top_rng.seed = 9191
	for i in PER_ROW:
		var bush := _bush(rng)
		_top_leaves(bush, top_rng)
		_blit(img, Vector2i(i * TILE, 0), bush)
		_blit(img, Vector2i(i * TILE, TILE), _fan(rng))
	var sprig_rng := RandomNumberGenerator.new()
	sprig_rng.seed = 7373
	for i in SPRIGS:
		_blit(img, Vector2i(i * SPRIG, 2 * TILE), _sprig(sprig_rng), SPRIG)
	# Exported for viewing / as a template for a hand-painted atlas.
	if OS.has_feature("editor"):
		img.save_png(EXPORT_PATH)
	return ImageTexture.create_from_image(img)


## Tone index per pixel (-1 = empty) of one round leaf cluster.
static func _bush(rng: RandomNumberGenerator) -> PackedInt32Array:
	var t := _empty()
	var c := Vector2(15.5, 15.5)
	var edge := []
	for k in 16:
		edge.append(rng.randf_range(10.0, 12.0))
	# I: base blob (mid tone), slightly lumpy.
	for y in TILE:
		for x in TILE:
			var d := Vector2(x, y) - c
			var a := fposmod(atan2(d.y, d.x) / TAU, 1.0) * 16.0
			var r := lerpf(edge[int(a) % 16], edge[(int(a) + 1) % 16], a - floor(a))
			if d.length() <= r:
				_tset(t, x, y, 2)
	# II-III: leaves. Light decides the tone; light leaves go on top.
	var leaves := []
	for i in 70:
		var ang := rng.randf() * TAU
		var p := c + Vector2(cos(ang), sin(ang)) * sqrt(rng.randf()) * 12.5
		var lit := _lit(p, c, 12.0) + rng.randf_range(-0.25, 0.25)
		var tone := 2
		if lit > 0.55:
			tone = 4 if rng.randf() < 0.5 else 3
		elif lit > 0.05:
			tone = 3
		elif lit < -0.55:
			tone = 0
		elif lit < -0.15:
			tone = 1
		leaves.append([p, tone])
	# Darker leaves first, lit ones over them.
	leaves.sort_custom(func(a: Array, b: Array) -> bool: return a[1] < b[1])
	for lf: Array in leaves:
		if lf[1] == 2:
			continue
		_stamp(t, lf[0], LEAVES[rng.randi() % LEAVES.size()], lf[1], rng.randf() < 0.5)
	return t


## Leaves painted on top of a cluster, the way a pixel artist finishes a
## bush: a few bigger single leaves spread over the blob, lit from above - a
## light top edge, the body, a darker lower edge - each casting a dark line
## onto whatever lies below it. Painted bottom to top, so upper leaves overlap
## and shade the lower ones. (Own rng: the other tiles stay as they were.)
const TOP_LEAVES := 8
## Smallest distance between two top leaves (px) and the tone of the shadow
## line each casts below it.
const TOP_LEAF_GAP := 6.0
const TOP_LEAF_SHADOW := 0
const TOP_LEAF_SHAPES := [
	["..XXX..", ".XXXXX.", "XXXXXXX", "XXXXXXX", ".XXXXX.", "...XX.."],
	[".XX..XX.", "XXXXXXXX", "XXXXXXXX", ".XXXXXX.", "..XXXX..", "...XX..."],
	["...XXX.", ".XXXXXX", "XXXXXXX", "XXXXXX.", ".XXXX..", "..X...."],
	[".XXXX.", "XXXXXX", "XXXXXX", ".XXXX.", "..XX.."],
]


static func _top_leaves(t: PackedInt32Array, rng: RandomNumberGenerator) -> void:
	var c := Vector2(15.5, 15.5)
	var spots: Array[Vector2] = []
	for k in 300:
		if spots.size() >= TOP_LEAVES:
			break
		var a := rng.randf() * TAU
		var p := c + Vector2(cos(a), sin(a)) * sqrt(rng.randf()) * 10.0 - Vector2(0, 1.5)
		var ip := Vector2i(p.round())
		if ip.x < 1 or ip.y < 1 or ip.x >= TILE - 1 or ip.y >= TILE - 1 or t[ip.y * TILE + ip.x] < 0:
			continue
		var free := true
		for q in spots:
			if q.distance_to(p) < TOP_LEAF_GAP:
				free = false
				break
		if free:
			spots.append(p)
	spots.sort_custom(func(a: Vector2, b: Vector2) -> bool: return a.y > b.y)
	for p in spots:
		var shape: Array = TOP_LEAF_SHAPES[rng.randi() % TOP_LEAF_SHAPES.size()]
		var mirror := rng.randf() < 0.5
		# Lit from above (a little from the left, like the cluster below).
		var lit := (c.y - p.y) / 10.0 * 0.8 + _lit(p, c, 12.0) * 0.3
		var body := 3 if lit > 0.3 else (2 if lit > -0.35 else 1)
		var h := shape.size()
		var w: int = (shape[0] as String).length()
		var o := Vector2i(p.round()) - Vector2i(w / 2, h / 2)
		for y in h:
			for x in w:
				if not _in_shape(shape, x, y, mirror):
					continue
				var code := body + 10
				if not _in_shape(shape, x, y - 1, mirror):
					code = mini(body + 1, 4) + (20 if body >= 2 else 10)
				elif not _in_shape(shape, x, y + 1, mirror):
					code = maxi(body - 1, 0) + 10
				_tset(t, o.x + x, o.y + y, code)
				# Its shadow on what lies below.
				var bx := o.x + x
				var by := o.y + y + 1
				if not _in_shape(shape, x, y + 1, mirror) and bx >= 1 and by >= 1 and bx < TILE - 1 and by < TILE - 1:
					var under := t[by * TILE + bx]
					if under >= 0:
						t[by * TILE + bx] = TOP_LEAF_SHADOW + (10 if under >= 10 else 0)


static func _in_shape(shape: Array, x: int, y: int, mirror: bool) -> bool:
	var h := shape.size()
	var w: int = (shape[0] as String).length()
	if x < 0 or y < 0 or x >= w or y >= h:
		return false
	return (shape[y] as String)[w - 1 - x if mirror else x] == "X"


## One needle sprig (SPRIG x SPRIG tone codes, -1 empty): needles slanting
## down and out from a twig at the top center, longer toward the bottom, so
## the outline is a ragged wedge, not a clean triangle. Upper needles overlap
## the lower ones; left (lit) needles light, right ones in shade, the inner
## half of each needle a tone darker, a dark twig down the middle.
static func _sprig(rng: RandomNumberGenerator) -> PackedInt32Array:
	var n := SPRIG
	var t := PackedInt32Array()
	t.resize(n * n)
	t.fill(-1)
	var cx := (n - 1) * 0.5
	for y0 in range(n - 4, 0, -1):
		var f := float(y0) / (n - 4)
		for side: float in [-1.0, 1.0]:
			if rng.randf() < 0.15:
				continue
			var ln := (1.0 + f * 6.0) * rng.randf_range(0.7, 1.15)
			var lit := -side * 0.45 + (1.0 - f) * 0.25 + rng.randf_range(-0.3, 0.3)
			var tone := 4 if lit > 0.55 else (3 if lit > 0.15 else (2 if lit > -0.3 else 1))
			for j in int(ln) + 1:
				var x := int(round(cx + side * (j + 0.5)))
				var y := int(round(y0 + j * 0.6))
				if x < 1 or y < 1 or x >= n - 1 or y >= n - 1:
					continue
				t[y * n + x] = tone if j > ln * 0.4 else maxi(tone - 1, 0)
	# The twig down the middle.
	for y in range(1, n - 3):
		var x := int(round(cx + (0.5 if y % 3 == 0 else -0.5)))
		if t[y * n + x] < 0 or y < n - 6:
			t[y * n + x] = 0 if y > 2 else 1
	return t


## Tone index per pixel of a drooping fir fan (trunk at the top center).
static func _fan(rng: RandomNumberGenerator) -> PackedInt32Array:
	var t := _empty()
	# Base: a triangle widening downward.
	for y in range(2, 29):
		var hw := (float(y) - 1.0) / 27.0 * 12.0
		for x in range(int(16 - hw), int(16 + hw) + 1):
			_tset(t, x, y, 1 if x > 16 + hw * 0.4 else 2)
	# Needle strokes in rows: light on the left / outer tips, shadow right.
	for row in range(4, 30, 3):
		var hw := (float(row) - 1.0) / 27.0 * 12.0
		var n := int(hw / 2.5) + 1
		for i in n * 2:
			var side := -1.0 if i % 2 == 0 else 1.0
			var x := 16.0 + side * rng.randf_range(0.0, hw)
			var lit := -side * 0.5 + (float(row) / 30.0) * 0.4 + rng.randf_range(-0.3, 0.3)
			var tone := 4 if lit > 0.75 else (3 if lit > 0.2 else (1 if lit > -0.35 else 0))
			_stamp(t, Vector2(x, row), NEEDLES[rng.randi() % NEEDLES.size()], tone, side > 0.0)
	return t


## How lit a point is: +1 top left, -1 bottom right.
static func _lit(p: Vector2, c: Vector2, r: float) -> float:
	return clampf((p - c).dot(Vector2(-0.7, -0.7)) / r * 1.4, -1.0, 1.0)


## A leaf stamp centered at p in one tone; pixels on its lower-right edge
## one tone darker (the underside), so the leaf separates from the mass.
static func _stamp(t: PackedInt32Array, p: Vector2, shape: Array, tone: int, mirror: bool) -> void:
	var h := shape.size()
	var w: int = (shape[0] as String).length()
	var o := Vector2i(p.round()) - Vector2i(w / 2, h / 2)
	for y in h:
		var row: String = shape[y]
		for x in w:
			var sx := w - 1 - x if mirror else x
			if row[sx] != "X":
				continue
			var below := y + 1 >= h or (shape[y + 1] as String)[sx] != "X"
			var right_x := sx - 1 if mirror else sx + 1
			var right := right_x < 0 or right_x >= w or row[right_x] != "X"
			var tn := tone - 1 if (below or right) and tone >= 2 else tone
			_tset(t, o.x + x, o.y + y, maxi(tn, 0))


## Tone codes: 0..4 palette tone, +10 top leaf, +20 a top leaf's lit edge
## (stored as alpha 0.9 / 0.8 for the shader).
static func _blit(img: Image, at: Vector2i, t: PackedInt32Array, n := TILE) -> void:
	for y in n:
		for x in n:
			var v := t[y * n + x]
			if v < 0:
				continue
			var col: Color = PALETTE[v % 10]
			var a := 1.0 if v < 10 else (0.9 if v < 20 else 0.8)
			img.set_pixel(at.x + x, at.y + y, Color(minf(col.r / 1.6, 1.0), minf(col.g / 1.6, 1.0), minf(col.b / 1.6, 1.0), a))


static func _empty() -> PackedInt32Array:
	var t := PackedInt32Array()
	t.resize(TILE * TILE)
	t.fill(-1)
	return t


static func _tset(t: PackedInt32Array, x: int, y: int, v: int) -> void:
	# Keep a 1 px border free (no bleeding into the neighbor tile).
	if x >= 1 and y >= 1 and x < TILE - 1 and y < TILE - 1:
		t[y * TILE + x] = v
