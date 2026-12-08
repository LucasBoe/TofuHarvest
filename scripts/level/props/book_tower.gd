@tool
class_name BookTower
extends LevelProp
## A tower of books rising out of a pit: eight faces of shelves, their books
## facing out, between slender stone piers; a moulded band at every storey,
## a paved top `height` above the node (its foot) and a balustrade round
## the top - open on the faces in `openings`, where bridges come in. The
## player rides on the top; the rails stop him, and the tower anyone below.
## `open`: no books - the top a landing on slender shafts at the corners,
## pointed arches between them (and a ring of them every storey down); one
## rides on beneath it, between the shafts.

@export var apothem := 3.8:
	set(v):
		apothem = v
		queue_rebuild()
@export var height := 10.8:
	set(v):
		height = v
		queue_rebuild()
## A moulded band this far apart up the tower.
@export var storey := 5.4:
	set(v):
		storey = v
		queue_rebuild()
## Faces left open at the top: 0 = north, then clockwise (1 north-east,
## 2 east ... 7 north-west).
@export var openings: PackedInt32Array = [0, 3]:
	set(v):
		openings = v
		queue_rebuild()
## Open: the shafts and arches only, the space under the top open.
@export var open := false:
	set(v):
		open = v
		queue_rebuild()
@export var tint := Color.WHITE:
	set(v):
		tint = v
		queue_rebuild()

const RAIL_H := 1.0
const PIER_R := 0.3
## The books stand back this far behind the piers and bands.
const RECESS := 0.28
const TOP_T := 0.5


## Face i's outward normal and the direction along it (x, z).
static func face_normal(i: int) -> Vector2:
	var a := i * PI * 0.25
	return Vector2(sin(a), -cos(a))


static func face_along(i: int) -> Vector2:
	var a := i * PI * 0.25
	return Vector2(cos(a), sin(a))


## The octagon's corner between face i and face i + 1, at apothem r.
static func corner(i: int, r: float) -> Vector2:
	return face_normal(i) * r + face_along(i) * r * tan(PI / 8.0)


## A prism's radius (to its corners) for an octagon of apothem r.
static func circum(r: float) -> float:
	return r / cos(PI / 8.0)


func _build(k: MeshKit) -> void:
	k.tint = tint
	var a := apothem
	var h := height
	var turn := PI / 8.0
	if open:
		_build_arcade(k)
	else:
		_build_books(k)
	# The top: a moulded slab, paved.
	k.prism(Vector3(0, h - TOP_T, 0), circum(a + 0.12), circum(a + 0.12), TOP_T, 8, MeshKit.MAT_TRIM, MeshKit.MAT_SLAB, true, turn)
	# Piers up the corners, a pinnacle on each above the rail.
	for i in 8:
		if not _has_pier(i):
			continue
		var c := corner(i, a - 0.05)
		k.prism(Vector3(c.x, 0, c.y), PIER_R + 0.08, PIER_R + 0.08, 0.6, 8, MeshKit.MAT_BLOCKS, MeshKit.MAT_SLAB)
		k.prism(Vector3(c.x, 0.6, c.y), PIER_R, PIER_R, h + RAIL_H - 0.6, 8, MeshKit.MAT_SHAFT, MeshKit.MAT_SLAB)
		k.prism(Vector3(c.x, h + RAIL_H, c.y), PIER_R + 0.06, PIER_R + 0.06, 0.14, 8, MeshKit.MAT_TRIM, MeshKit.MAT_SLAB)
		k.prism(Vector3(c.x, h + RAIL_H + 0.14, c.y), PIER_R * 0.8, 0.0, 1.3, 4, MeshKit.MAT_TRIM, -1, false, PI * 0.25)
	# The balustrade round the top, between the piers.
	for i in 8:
		if i in openings:
			continue
		var p := corner(i - 1, a - Balustrade.POST * 0.5)
		var q := corner(i, a - Balustrade.POST * 0.5)
		var along := (q - p).normalized()
		p += along * (PIER_R + 0.05)
		q -= along * (PIER_R + 0.05)
		Balustrade.rail(k, Vector3(p.x, h, p.y), Vector3(q.x, h, q.y), RAIL_H)


## The shelves: books all round, standing back between piers and bands.
func _build_books(k: MeshKit) -> void:
	var a := apothem
	var h := height
	var turn := PI / 8.0
	k.prism(Vector3(0, 0.45, 0), circum(a - RECESS), circum(a - RECESS), h - TOP_T - 0.45, 8, MeshKit.MAT_BOOKS,
		MeshKit.MAT_SLAB, false, turn)
	# Shelf boards across each face: dark wood lines between the rows.
	k.prism(Vector3(0, 0, 0), circum(a + 0.06), circum(a + 0.06), 0.45, 8, MeshKit.MAT_BLOCKS, MeshKit.MAT_SLAB, false, turn)
	var y := storey
	while y < h - TOP_T - 0.3:
		k.prism(Vector3(0, y - 0.18, 0), circum(a + 0.04), circum(a + 0.04), 0.36, 8, MeshKit.MAT_TRIM, MeshKit.MAT_SLAB, false, turn)
		y += storey
	var wood := Color(tint.r * 0.55, tint.g * 0.42, tint.b * 0.34)
	k.tint = wood
	var rows := floori((h - TOP_T - 0.45) / 1.35)
	for j in range(1, rows):
		var ry := 0.45 + j * (h - TOP_T - 0.45) / rows
		if absf(fposmod(ry, storey)) < 0.4 or absf(fposmod(ry, storey) - storey) < 0.4:
			continue
		k.prism(Vector3(0, ry - 0.04, 0), circum(a - RECESS + 0.05), circum(a - RECESS + 0.05), 0.08, 8, MeshKit.MAT_WOOD,
			MeshKit.MAT_WOOD, false, turn)
	k.tint = tint


## Open: between the corner shafts a pointed arch on each face carrying the
## top (its hood moulding outside), a band round under the slab - and a
## ring of arches every storey further down, bracing the shafts of a tall
## one (open in the middle: one looks down through them).
func _build_arcade(k: MeshKit) -> void:
	var a := apothem
	var t := 0.4
	var hw := a * tan(PI / 8.0) - PIER_R * 0.6
	var ring := 0.25 + 1.484 * hw
	var top := height - TOP_T
	var y := top
	while y - ring > 1.0:
		_arcade_ring(k, y, ring, hw, t, y < top)
		y -= storey
	k.xf = Transform3D.IDENTITY
	k.prism(Vector3(0, top - 0.3, 0), circum(a + 0.02), circum(a + 0.02), 0.3, 8, MeshKit.MAT_TRIM, MeshKit.MAT_SLAB,
		false, PI / 8.0)


## One ring of eight arches, their heads level at `y` (`capped`: a moulded
## coping along the top - the uppermost ring has the slab's band instead).
func _arcade_ring(k: MeshKit, y: float, ring: float, hw: float, t: float, capped: bool) -> void:
	var a := apothem
	var sp := y - ring
	var inner := StoneBridge.arch(-hw, hw, hw * 1.6, sp, 6)
	var head := inner.duplicate()
	head.append(Vector2(hw, y))
	head.append(Vector2(-hw, y))
	var hood := StoneBridge.arch(-hw - 0.12, hw + 0.12, (hw + 0.12) * 1.6, sp, 6)
	for j in range(inner.size() - 1, -1, -1):
		hood.append(inner[j])
	for i in 8:
		var n := face_normal(i)
		k.xf = Transform3D(Basis(Vector3.UP, PI - i * PI * 0.25), Vector3(n.x, 0, n.y) * (a - t * 0.5 - 0.02))
		k.extrude(head, -t * 0.5, t * 0.5, MeshKit.MAT_BLOCKS)
		k.extrude(hood, t * 0.5, t * 0.5 + 0.07, MeshKit.MAT_TRIM)
		if capped:
			k.box(Vector3(0, y + 0.07, 0), Vector3(2.0 * hw + 0.3, 0.14, t + 0.16), MeshKit.MAT_TRIM, MeshKit.MAT_SLAB)


## Whether corner i (between face i and face i + 1) has its pier: not
## between two open faces - there the tower runs on into a terrace (a bay
## half sunk in a gallery's front).
func _has_pier(i: int) -> bool:
	return not (i in openings and posmod(i + 1, 8) in openings)


## The top's height above the node.
func top() -> float:
	return height


func add_to_ground(g: GridGround) -> void:
	var c := map_point(Vector3.ZERO)
	var foot := global_position.y
	var t := foot + height
	# Open, the top is a slab one rides on under, between the shafts.
	g.add_raised_disc(c, apothem + 0.1, t, t - TOP_T - 0.35 if open else -INF)
	for i in 8:
		var p := corner(i - 1, apothem - Balustrade.POST * 0.5)
		var q := corner(i, apothem - Balustrade.POST * 0.5)
		var mid := map_point(Vector3((p.x + q.x) * 0.5, 0, (p.y + q.y) * 0.5))
		var ang := map_angle() + (-i * PI * 0.25)
		# The piers stand at the corners even where a face is open.
		if _has_pier(i):
			g.add_solid_circle(map_point(Vector3(q.x, 0, q.y)), PIER_R + 0.05, (foot if open else t) - 0.3, t + RAIL_H + 1.5)
		if i in openings:
			continue
		g.add_solid_box(mid, Vector2(p.distance_to(q) * 0.5, Balustrade.POST * 0.5 + 0.05), ang, t - 0.3, t + RAIL_H + 0.3)
