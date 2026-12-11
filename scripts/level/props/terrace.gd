@tool
class_name Terrace
extends LevelProp
## A raised stone terrace - a balcony, a gallery: one solid block from
## `footing` below the node up to its paved deck `height` above it, a
## moulded band under the deck's edge, buttresses down the walls listed in
## `buttressed`, and a balustrade round the edges listed in `rails` - with
## gaps where stairs or bridges join - and posts every `post_every` (for
## fire bowls: post_tops()). `area` is local (x, z). The player rides on
## the deck; the rails stop only those up there, and the block stops no
## one below its footing (a gallery on a wall: one rides on beneath it).

@export var area := Rect2(-4, -3, 8, 6):
	set(v):
		area = v
		queue_rebuild()
@export var height := 3.0:
	set(v):
		height = v
		queue_rebuild()
## How far the walls reach below the node.
@export var footing := 0.0:
	set(v):
		footing = v
		queue_rebuild()
## Edges with a balustrade: any of "n", "e", "s", "w" (n: low z).
@export var rails := "nesw":
	set(v):
		rails = v
		queue_rebuild()
## Gaps in the rails: (edge 0 n / 1 e / 2 s / 3 w, from, to), along the edge
## in local x (n, s) or z (e, w).
@export var gaps: PackedVector3Array = []:
	set(v):
		gaps = v
		queue_rebuild()
@export var post_every := 3.6:
	set(v):
		post_every = v
		queue_rebuild()
## A deep coping and fat balusters (Balustrade.rail heavy): a parapet that
## must read from far off.
@export var heavy_rails := false:
	set(v):
		heavy_rails = v
		queue_rebuild()
## Edges whose walls carry buttresses.
@export var buttressed := "":
	set(v):
		buttressed = v
		queue_rebuild()
## The ground runs on this far past the railed edges at the deck's height,
## out of reach beyond the rails: looking out over a drop, the camera (it
## rides on the ground) doesn't sink.
@export var overlook := 0.0
## Off: scenery out of reach - no footprint.
@export var ground := true
@export var tint := Color.WHITE:
	set(v):
		tint = v
		queue_rebuild()

const RAIL_H := 1.05
const EDGES := "nesw"


## An edge's ends (local, at deck height) and its outward normal (x, z).
func _edge(i: int) -> Array:
	var a := area
	var y := height
	match i:
		0: return [Vector3(a.position.x, y, a.position.y), Vector3(a.end.x, y, a.position.y), Vector2(0, -1)]
		1: return [Vector3(a.end.x, y, a.position.y), Vector3(a.end.x, y, a.end.y), Vector2(1, 0)]
		2: return [Vector3(a.position.x, y, a.end.y), Vector3(a.end.x, y, a.end.y), Vector2(0, 1)]
		_: return [Vector3(a.position.x, y, a.position.y), Vector3(a.position.x, y, a.end.y), Vector2(-1, 0)]


## The rail runs along an edge (inset half a post all round, so corner
## posts meet), split by its gaps: [[from, to], ...] in local space.
func _segments(i: int) -> Array:
	var e := _edge(i)
	var r := Balustrade.POST * 0.5
	var a: Vector3 = e[0]
	var b: Vector3 = e[1]
	a = Vector3(clampf(a.x, area.position.x + r, area.end.x - r), a.y, clampf(a.z, area.position.y + r, area.end.y - r))
	b = Vector3(clampf(b.x, area.position.x + r, area.end.x - r), b.y, clampf(b.z, area.position.y + r, area.end.y - r))
	var along := 0 if i == 0 or i == 2 else 2
	var lo: float = a[along]
	var hi: float = b[along]
	var cuts: Array[Vector2] = []
	for g in gaps:
		if int(g.x) == i:
			cuts.append(Vector2(minf(g.y, g.z), maxf(g.y, g.z)))
	cuts.sort_custom(func(u: Vector2, v: Vector2) -> bool: return u.x < v.x)
	var out := []
	var at := lo
	for c in cuts:
		if c.x > at + 0.2:
			out.append([at, minf(c.x, hi)])
		at = maxf(at, c.y)
	if hi > at + 0.2:
		out.append([at, hi])
	var segs := []
	for s in out:
		var p := a
		var q := a
		p[along] = s[0]
		q[along] = s[1]
		segs.append([p, q])
	return segs


## Tops of the rails' posts (local) - for fire bowls on them.
func post_tops() -> Array[Vector3]:
	var out: Array[Vector3] = []
	for i in 4:
		if not EDGES[i] in rails:
			continue
		for s in _segments(i):
			for p in _posts(s[0], s[1]):
				out.append(p + Vector3.UP * (RAIL_H + 0.15))
	return out


func _posts(a: Vector3, b: Vector3) -> Array[Vector3]:
	var out: Array[Vector3] = [a, b]
	var l := a.distance_to(b)
	if post_every > 0.0:
		var n := floori(l / post_every)
		for j in range(1, n):
			out.append(a.lerp(b, float(j) / n))
	return out


func _build(k: MeshKit) -> void:
	k.tint = tint
	var c := area.get_center()
	var s := area.size
	var h := height + footing
	k.box(Vector3(c.x, height - h * 0.5, c.y), Vector3(s.x, h, s.y), MeshKit.MAT_BLOCKS, MeshKit.MAT_SLAB)
	k.box(Vector3(c.x, height - 0.2, c.y), Vector3(s.x + 0.24, 0.4, s.y + 0.24), MeshKit.MAT_TRIM, MeshKit.MAT_SLAB)
	for i in 4:
		if EDGES[i] in buttressed and h > 2.0:
			var e := _edge(i)
			var n: Vector2 = e[2]
			var a: Vector3 = e[0]
			var b: Vector3 = e[1]
			var l := a.distance_to(b)
			var old := k.xf
			# A frame on the edge's middle, local +z out of the wall.
			var mid := (a + b) * 0.5
			k.xf = old * Transform3D(Basis(Vector3.UP, atan2(n.x, n.y)), Vector3(mid.x, 0, mid.z))
			var cnt := floori(l / 3.6)
			for j in cnt:
				var x := -l * 0.5 + (j + 0.5) * l / cnt
				StoneWall.buttress(k, x, 0.0, -footing, h - 0.6, clampf(h * 0.12, 0.6, 1.2))
			k.xf = old
	for i in 4:
		if not EDGES[i] in rails:
			continue
		for seg in _segments(i):
			Balustrade.rail(k, seg[0], seg[1], RAIL_H, heavy_rails)
			for p in _posts(seg[0], seg[1]):
				Balustrade.post(k, p, RAIL_H + 0.15, heavy_rails)


func add_to_ground(g: GridGround) -> void:
	if not ground:
		return
	var top := global_position.y + height
	g.add_raised_box(map_point(Vector3(area.get_center().x, 0, area.get_center().y)), area.size * 0.5,
		top, map_angle(), global_position.y - footing)
	if overlook > 0.0:
		# Thin: whatever lies below the drop stays open.
		var o := area.grow_individual(overlook if "w" in rails else 0.0, overlook if "n" in rails else 0.0,
			overlook if "e" in rails else 0.0, overlook if "s" in rails else 0.0)
		g.add_raised_box(map_point(Vector3(o.get_center().x, 0, o.get_center().y)), o.size * 0.5,
			top, map_angle(), top - 0.2)
	for i in 4:
		if not EDGES[i] in rails:
			continue
		for seg in _segments(i):
			var p: Vector3 = seg[0]
			var q: Vector3 = seg[1]
			var mid := (p + q) * 0.5
			var half := Vector2(absf(q.x - p.x), absf(q.z - p.z)) * 0.5 + Vector2.ONE * Balustrade.POST * 0.5
			g.add_solid_box(map_point(mid), half, map_angle(), top - 0.3, top + RAIL_H + 0.3)
