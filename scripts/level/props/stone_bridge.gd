@tool
class_name StoneBridge
extends LevelProp
## A stone bridge on pointed arches - a flying stair where it climbs. The
## deck runs toward local -z from the node (its near end, at the node's
## height) for `length`, `width` across: a level landing at each end
## (`landings`: near, far) and between them `steps` steps climbing `rise` in
## all (none: a level bridge). Under the deck piers and arches reach `drop`
## down to the floor beneath - or, `flying`, one arch leaps the whole way
## from end to end with nothing under it; balustrades run along both sides,
## trimmed short of the ends where the deck runs on into a terrace
## (`rail_trim`). The player rides along the deck and its rails stop him;
## below, one rides on under the arches, between the piers.

@export var length := 8.0:
	set(v):
		length = v
		queue_rebuild()
@export var width := 3.0:
	set(v):
		width = v
		queue_rebuild()
@export_range(0, 40) var steps := 0:
	set(v):
		steps = v
		queue_rebuild()
@export var rise := 0.0:
	set(v):
		rise = v
		queue_rebuild()
## Level stretches at the near and far ends (only with steps).
@export var landings := Vector2(0.5, 0.5):
	set(v):
		landings = v
		queue_rebuild()
## How far the piers reach below the node (to the floor beneath).
@export var drop := 6.0:
	set(v):
		drop = v
		queue_rebuild()
## The piers about this far apart.
@export var arch_span := 3.2:
	set(v):
		arch_span = v
		queue_rebuild()
## Where the rails stop short of the ends: left near, left far, right near,
## right far (left: local -x).
@export var rail_trim := Vector4.ZERO:
	set(v):
		rail_trim = v
		queue_rebuild()
## A carpet runner along the deck (alpha 0: none).
@export var carpet := Color(0.42, 0.06, 0.05, 0.0):
	set(v):
		carpet = v
		queue_rebuild()
@export var carpet_width := 1.6:
	set(v):
		carpet_width = v
		queue_rebuild()
## One pointed arch springing from the ends spans the whole length - no
## piers down to the floor: the ends must rest on something (a tower, a
## terrace's face). Where the deck climbs the arch is rampant, rising with
## it.
@export var flying := false:
	set(v):
		flying = v
		queue_rebuild()
## A balustrade across the far end (a stair along a wall, landing beside
## the terrace it climbs to rather than at its end).
@export var far_rail := false:
	set(v):
		far_rail = v
		queue_rebuild()
## Its far end broken off: a ragged stub, no posts there.
@export var broken := false:
	set(v):
		broken = v
		queue_rebuild()
## Off: scenery out of reach - no footprint.
@export var ground := true
@export var tint := Color.WHITE:
	set(v):
		tint = v
		queue_rebuild()

const DECK_T := 0.45
const PIER := 0.7
const RAIL_H := 1.0
## The outline sits a hair above the node: extrude() leaves out edges lying
## on y = 0 (feet on the ground), and the near landing's top is one.
const LIFT := 0.003
## A flying arch's crown stands this far under the deck's underside.
const CROWN := 0.35


func _run() -> float:
	return (length - landings.x - landings.y) / steps if steps > 0 else 0.0


func _rs() -> float:
	return rise / steps if steps > 0 else 0.0


## The deck's top at distance s from the near end (above the node).
func deck_height(s: float) -> float:
	if steps <= 0 or s <= landings.x:
		return 0.0
	var i := mini(floori((s - landings.x) / _run()), steps - 1)
	return (i + 1) * _rs()


## The deck's pieces: [from s, to s, height].
func _segments() -> Array:
	var out := []
	if steps <= 0:
		out.append([0.0, length, 0.0])
		return out
	var r := _run()
	if landings.x > 0.01:
		out.append([0.0, landings.x, 0.0])
	for i in steps:
		out.append([landings.x + i * r, landings.x + (i + 1) * r, (i + 1) * _rs()])
	if landings.y > 0.01:
		out.append([length - landings.y, length, rise])
	return out


## The top of the deck along its length, near to far: (s, height).
func _top_line() -> PackedVector2Array:
	var pts := PackedVector2Array([Vector2(0, 0)])
	for seg in _segments():
		pts.append(Vector2(seg[0], seg[2]))
		pts.append(Vector2(seg[1], seg[2]))
	var out := PackedVector2Array()
	for p in pts:
		if out.is_empty() or out[out.size() - 1].distance_to(p) > 0.001:
			out.append(p)
	return out


## A pointed arch from the spring at xl to the one at xr (both at height
## sp), radius r (> half the span): its points, left to right.
static func arch(xl: float, xr: float, r: float, sp: float, n := 5) -> PackedVector2Array:
	var cl := xl + r
	var cr := xr - r
	var xm := (xl + xr) * 0.5
	var phi := acos(clampf((xm - cl) / r, -1.0, 1.0))
	var out := PackedVector2Array()
	for i in n + 1:
		var a := lerpf(PI, phi, float(i) / n)
		out.append(Vector2(cl + r * cos(a), sp + r * sin(a)))
	for i in range(1, n + 1):
		var a := lerpf(PI - phi, 0.0, float(i) / n)
		out.append(Vector2(cr + r * cos(a), sp + r * sin(a)))
	return out


## The arches' openings along the bridge: [from s, to s, spring height].
func _openings() -> Array:
	var bottom := -drop
	var out := []
	var n := maxi(1, roundi(length / arch_span))
	var gap := (length - PIER * (n + 1)) / n
	for j in n:
		var u0 := PIER + j * (gap + PIER)
		var u1 := u0 + gap
		var crown := minf(deck_height(u0), deck_height(u1)) - DECK_T - 0.35
		var room := crown - bottom - 0.4
		if room < 1.2 or gap < 0.6:
			continue
		var w := gap
		var arch_rise := 0.742 * w
		if arch_rise > room * 0.7:
			arch_rise = room * 0.7
			w = arch_rise / 0.742
		var c := (u0 + u1) * 0.5
		out.append([c - w * 0.5, c + w * 0.5, crown - arch_rise])
	return out


## The deck's straight line at s: level on the landings, a slope over the
## steps (whose nosings ride on it or just above).
func _deck_line(s: float) -> float:
	if steps <= 0:
		return 0.0
	var s0 := landings.x
	var s1 := length - landings.y
	return rise * clampf((s - s0) / maxf(s1 - s0, 0.001), 0.0, 1.0)


## A flying arch's rise from its springing to its crown: a pointed arch's
## (radius 0.8 the span), short of the floor beneath.
func _fly_rise() -> float:
	return clampf(0.742 * length, 0.5, maxf(drop - DECK_T - CROWN - 0.5, 0.5))


## A flying arch's underside, near end to far (s, height): springing at
## both ends `_fly_rise` below the crown, sheared along the deck's slope
## where it climbs - and never closer under the deck than its stone.
func _fly_arch() -> PackedVector2Array:
	var r := _fly_rise()
	var n := clampi(roundi(length / 0.7), 6, 14)
	var pts := arch(0.0, length, length * 0.8, 0.0, n)
	var k := r / (0.742 * length)
	var y0 := -DECK_T - CROWN - r
	var out := PackedVector2Array()
	for p in pts:
		var y := y0 + rise * clampf(p.x / length, 0.0, 1.0) + p.y * k if steps > 0 else y0 + p.y * k
		out.append(Vector2(p.x, minf(y, _deck_line(p.x) - DECK_T - 0.15)))
	return out


## The bridge seen from the side (s along it, height): piers and arches
## below, the deck's steps on top.
func _elevation() -> PackedVector2Array:
	if flying:
		var f := _fly_arch()
		var top_f := _top_line()
		for i in range(top_f.size() - 1, -1, -1):
			f.append(top_f[i])
		for i in f.size():
			f[i].y += LIFT
		return f
	var bottom := -drop
	var o := PackedVector2Array([Vector2(0, bottom)])
	for op in _openings():
		var a: float = op[0]
		var b: float = op[1]
		o.append(Vector2(a, bottom))
		o.append_array(arch(a, b, (b - a) * 0.8, op[2]))
		o.append(Vector2(b, bottom))
	var top := _top_line()
	var end_h := top[top.size() - 1].y
	if broken:
		# A ragged break instead of the far end face.
		o.append(Vector2(length - 0.9, bottom))
		o.append(Vector2(length - 0.5, bottom + (end_h - bottom) * 0.35))
		o.append(Vector2(length - 0.75, bottom + (end_h - bottom) * 0.6))
		o.append(Vector2(length - 0.2, end_h - 0.25))
	else:
		o.append(Vector2(length, bottom))
	for i in range(top.size() - 1, -1, -1):
		o.append(top[i])
	for i in o.size():
		o[i].y += LIFT
	return o


func _build(k: MeshKit) -> void:
	k.tint = tint
	var old := k.xf
	# Side elevation, extruded across the width (profile u runs along -z).
	k.xf = old * Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3.ZERO)
	k.extrude(_elevation(), -width * 0.5, width * 0.5, MeshKit.MAT_BLOCKS, MeshKit.MAT_SLAB)
	# A string course along each side under the deck's edge.
	var top := _top_line()
	var band := PackedVector2Array()
	for p in top:
		band.append(p + Vector2(0, LIFT - 0.12))
	for i in range(top.size() - 1, -1, -1):
		band.append(top[i] + Vector2(0, LIFT - 0.42))
	for sx: float in [-1.0, 1.0]:
		var z0 := sx * width * 0.5 - 0.02 * sx
		var z1 := sx * (width * 0.5 + 0.09)
		k.extrude(band, minf(z0, z1), maxf(z0, z1), MeshKit.MAT_TRIM)
	k.xf = old
	if carpet.a > 0.0:
		k.tint = Color(carpet.r, carpet.g, carpet.b)
		var rs := _rs()
		for seg in _segments():
			var h: float = seg[2]
			var th := 0.03 if seg[0] < 0.01 or seg[1] > length - 0.01 or steps <= 0 else rs + 0.03
			k.box(Vector3(0, h + 0.015 - th * 0.5 + LIFT, -(seg[0] + seg[1]) * 0.5), Vector3(carpet_width, th, seg[1] - seg[0] + 0.01), MeshKit.MAT_CLOTH)
		k.tint = tint
	# Balustrades and their posts.
	for sx: float in [-1.0, 1.0]:
		var x := sx * (width * 0.5 - Balustrade.POST * 0.5)
		for run in _rail_runs(sx):
			var a: Vector2 = run[0]
			var b: Vector2 = run[1]
			Balustrade.rail(k, Vector3(x, a.y, -a.x), Vector3(x, b.y, -b.x), RAIL_H)
		for p in _posts(sx):
			Balustrade.post(k, Vector3(x, p.y, -p.x), RAIL_H + 0.15)
	if far_rail:
		var e := _far_rail_ends()
		Balustrade.rail(k, e[0], e[1], RAIL_H)
		Balustrade.post(k, e[0], RAIL_H + 0.15)
		Balustrade.post(k, e[1], RAIL_H + 0.15)


## The far end's balustrade: its two ends (local).
func _far_rail_ends() -> Array[Vector3]:
	var x := width * 0.5 - Balustrade.POST * 0.5
	var z := -(length - Balustrade.POST * 0.5)
	return [Vector3(-x, rise, z), Vector3(x, rise, z)]


## The rail's foot along the deck: level on the landings, a straight slope
## over the steps (riding a little above their nosings' line).
func _rail_foot(s: float) -> float:
	if steps <= 0:
		return 0.0
	var s0 := landings.x
	var s1 := length - landings.y
	if s <= s0:
		return 0.0
	if s >= s1:
		return rise
	return lerpf(_rs() * 0.6, rise, (s - s0) / (s1 - s0))


## One side's rail runs (from, to as (s, foot)), between its trims.
func _rail_runs(sx: float) -> Array:
	var t0 := rail_trim.x if sx < 0.0 else rail_trim.z
	var t1 := length - (rail_trim.y if sx < 0.0 else rail_trim.w) - (0.8 if broken else 0.0)
	var cuts: Array[float] = [t0]
	if steps > 0:
		for c: float in [landings.x, length - landings.y]:
			if c > t0 + 0.2 and c < t1 - 0.2:
				cuts.append(c)
	cuts.append(t1)
	var out := []
	for i in cuts.size() - 1:
		var a := cuts[i]
		var b := cuts[i + 1]
		if b - a < 0.2:
			continue
		# Just inside each end, so a slope's run takes the slope's heights.
		out.append([Vector2(a, _rail_foot(a + 0.01) if i > 0 or steps <= 0 else _rail_foot(a + 0.01)),
			Vector2(b, _rail_foot(b - 0.01))])
	return out


## Posts on one side: (s, foot) - at the runs' ends and every 3 m on the level.
func _posts(sx: float) -> Array[Vector2]:
	var out: Array[Vector2] = []
	var runs := _rail_runs(sx)
	for i in runs.size():
		var a: Vector2 = runs[i][0]
		var b: Vector2 = runs[i][1]
		out.append(Vector2(a.x, maxf(a.y, _rail_foot(a.x - 0.01))))
		if not (broken and i == runs.size() - 1):
			out.append(Vector2(b.x, maxf(b.y, _rail_foot(b.x + 0.01))))
		if absf(b.y - a.y) < 0.01:
			var n := floori((b.x - a.x) / 3.0)
			for j in range(1, n):
				out.append(Vector2(lerpf(a.x, b.x, float(j) / n), a.y))
	return out


## Tops of the near end's posts (local): for fire bowls.
func near_post_tops() -> Array[Vector3]:
	var out: Array[Vector3] = []
	for sx: float in [-1.0, 1.0]:
		var t0 := rail_trim.x if sx < 0.0 else rail_trim.z
		out.append(Vector3(sx * (width * 0.5 - Balustrade.POST * 0.5), _rail_foot(t0) + RAIL_H + 0.15, -t0))
	return out


func add_to_ground(g: GridGround) -> void:
	if not ground:
		return
	var a := map_angle()
	var base := global_position.y
	# The deck: thin - one rides on beneath it, through the arches.
	for seg in _segments():
		var s0: float = seg[0]
		var s1: float = seg[1]
		var h := base + float(seg[2]) + LIFT
		g.add_raised_box(map_point(Vector3(0, 0, -(s0 + s1) * 0.5)), Vector2(width * 0.5, (s1 - s0) * 0.5 + 0.01),
			h, a, h - DECK_T - 0.35)
	# The piers: everything under the deck but the arches' openings. Flying,
	# the arch's stone from its underside up to the deck: it stops only
	# those on a floor it comes low enough over (a terrace it leaps, the
	# floor at its feet).
	var at := 0.0
	var spans := []
	if flying:
		var fa := _fly_arch()
		for i in fa.size() - 1:
			var p := fa[i]
			var q := fa[i + 1]
			if q.x - p.x < 0.02:
				continue
			g.add_solid_box(map_point(Vector3(0, 0, -(p.x + q.x) * 0.5)), Vector2(width * 0.5, (q.x - p.x) * 0.5), a,
				base + minf(p.y, q.y), base + minf(deck_height(p.x), deck_height(q.x)) - DECK_T)
	else:
		for op in _openings():
			spans.append([at, op[0]])
			at = op[1]
		spans.append([at, length - (0.9 if broken else 0.0)])
	for sp in spans:
		var s0: float = sp[0]
		var s1: float = sp[1]
		if s1 - s0 < 0.05:
			continue
		g.add_solid_box(map_point(Vector3(0, 0, -(s0 + s1) * 0.5)), Vector2(width * 0.5, (s1 - s0) * 0.5), a,
			base - drop, base + minf(deck_height(s0), deck_height(s1)) - DECK_T)
	# The rails: on the deck, stopping only those up there.
	for sx: float in [-1.0, 1.0]:
		var x := sx * (width * 0.5 - Balustrade.POST * 0.5)
		for run in _rail_runs(sx):
			var p: Vector2 = run[0]
			var q: Vector2 = run[1]
			g.add_solid_box(map_point(Vector3(x, 0, -(p.x + q.x) * 0.5)), Vector2(Balustrade.POST * 0.5 + 0.05, (q.x - p.x) * 0.5 + 0.1),
				a, base + minf(p.y, q.y) - 0.3, base + maxf(p.y, q.y) + RAIL_H + 0.2)
	if broken:
		var h := base + rise
		g.add_solid_box(map_point(Vector3(0, 0, -length + 0.9)), Vector2(width * 0.5, 0.3), a, h - 0.3, h + 1.5)
	if far_rail:
		var h := base + rise
		g.add_solid_box(map_point(Vector3(0, 0, -(length - Balustrade.POST * 0.5))),
			Vector2(width * 0.5, Balustrade.POST * 0.5 + 0.05), a, h - 0.3, h + RAIL_H + 0.3)
