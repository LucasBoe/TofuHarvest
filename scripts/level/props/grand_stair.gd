@tool
class_name GrandStair
extends LevelProp
## A wide stone stair up to a landing (a doorway's terrace): the steps
## climb toward local -z from the node (the foot of the lowest step), walled
## in by cheek walls carrying sloped balustrades, with posts at the foot and
## at the landing's corners (for braziers: post_tops()). Balustrades run
## along the landing's front either side of the stair and back along its
## sides. The player rides up the steps; the walls and rails stop him.

@export var width := 5.0:
	set(v):
		width = v
		queue_rebuild()
@export_range(1, 32) var steps := 6:
	set(v):
		steps = v
		queue_rebuild()
@export var rise := 0.2:
	set(v):
		rise = v
		queue_rebuild()
@export var run := 0.5:
	set(v):
		run = v
		queue_rebuild()
@export var landing_depth := 3.2:
	set(v):
		landing_depth = v
		queue_rebuild()
@export var landing_width := 10.0:
	set(v):
		landing_width = v
		queue_rebuild()
## A carpet runner up the steps and across the landing (alpha 0: none).
@export var carpet := Color(0.45, 0.06, 0.05, 0.0):
	set(v):
		carpet = v
		queue_rebuild()
@export var carpet_width := 1.8:
	set(v):
		carpet_width = v
		queue_rebuild()
## Balustrades along the landing's sides (off: it meets walls there).
@export var side_rails := true:
	set(v):
		side_rails = v
		queue_rebuild()
## How far back from the landing's front the side rails run (< 0: all the
## way; shorter where a wall stands across the landing).
@export var side_rail_length := -1.0:
	set(v):
		side_rail_length = v
		queue_rebuild()
@export var tint := Color.WHITE:
	set(v):
		tint = v
		queue_rebuild()
## Posts along the side rails this far apart (for fire bowls:
## side_post_tops(); 0: none).
@export var side_post_every := 0.0:
	set(v):
		side_post_every = v
		queue_rebuild()

const CHEEK := 0.36
const CHEEK_LIFT := 0.35
const RAIL_H := 0.95
const FOOT_POST_H := 1.8
const NEWEL_H := 1.5


func _side_len() -> float:
	return landing_depth - 0.5 if side_rail_length < 0.0 else side_rail_length


func top_height() -> float:
	return steps * rise


func _length() -> float:
	return steps * run


## Where the cheek walls run (local x of their middles).
func _cheek_x() -> float:
	return width * 0.5 + CHEEK * 0.5


## Tops of the posts at the foot and at the landing's front corners
## (local): [foot left, foot right, landing left, landing right].
func post_tops() -> Array[Vector3]:
	var cx := _cheek_x()
	var lx := landing_width * 0.5 - Balustrade.POST * 0.5
	var h := top_height()
	return [Vector3(-cx, FOOT_POST_H, -0.15), Vector3(cx, FOOT_POST_H, -0.15),
		Vector3(-lx, h + RAIL_H + 0.15, -_length() - 0.2), Vector3(lx, h + RAIL_H + 0.15, -_length() - 0.2)]


func _build(k: MeshKit) -> void:
	k.tint = tint
	var l := _length()
	var h := top_height()
	for i in steps:
		var top := (i + 1) * rise
		k.box(Vector3(0, top * 0.5, -(i + 0.5) * run), Vector3(width, top, run), MeshKit.MAT_BLOCKS, MeshKit.MAT_SLAB)
	k.box(Vector3(0, h * 0.5, -l - landing_depth * 0.5), Vector3(landing_width, h, landing_depth), MeshKit.MAT_BLOCKS, MeshKit.MAT_SLAB)
	if carpet.a > 0.0:
		# Over each tread and down its riser (a hair proud of the stone),
		# then across the landing.
		k.tint = Color(carpet.r, carpet.g, carpet.b)
		var cw := carpet_width
		for i in steps:
			var top := (i + 1) * rise + 0.015
			k.box(Vector3(0, top * 0.5, -(i + 0.5) * run + 0.005), Vector3(cw, top, run + 0.01), MeshKit.MAT_CLOTH)
		k.box(Vector3(0, (h + 0.015) * 0.5, -l - landing_depth * 0.5), Vector3(cw, h + 0.015, landing_depth), MeshKit.MAT_CLOTH)
		k.tint = tint
	# Cheek walls: their tops follow the steps, a little above them.
	var cx := _cheek_x()
	var profile := PackedVector2Array([Vector2(0, 0), Vector2(l, 0), Vector2(l, h + CHEEK_LIFT), Vector2(0, CHEEK_LIFT + rise)])
	var old := k.xf
	k.xf = old * Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3.ZERO)
	for sx: float in [-1.0, 1.0]:
		k.extrude(profile, sx * cx - CHEEK * 0.5, sx * cx + CHEEK * 0.5, MeshKit.MAT_BLOCKS, MeshKit.MAT_BLOCKS)
	k.xf = old
	# Sloped balustrades on them, posts at the foot.
	for sx: float in [-1.0, 1.0]:
		var a := Vector3(sx * cx, CHEEK_LIFT + rise + 0.05, -0.45)
		var b := Vector3(sx * cx, h + CHEEK_LIFT, -l)
		Balustrade.rail(k, a, b, RAIL_H * 0.85)
		Balustrade.post(k, Vector3(sx * cx, 0, -0.15), FOOT_POST_H)
		Balustrade.post(k, Vector3(sx * cx, h, -l - 0.1), NEWEL_H)
	# The landing's front, either side of the stair, and its sides.
	var lx := landing_width * 0.5
	var px := lx - Balustrade.POST * 0.5
	for sx: float in [-1.0, 1.0]:
		var inner := cx + CHEEK * 0.5
		if px > inner + 0.4:
			Balustrade.rail(k, Vector3(sx * inner, h, -l - 0.2), Vector3(sx * px, h, -l - 0.2), RAIL_H)
		Balustrade.post(k, Vector3(sx * px, h, -l - 0.2), RAIL_H + 0.15)
		if side_rails:
			Balustrade.rail(k, Vector3(sx * px, h, -l - 0.2), Vector3(sx * px, h, -l - 0.2 - _side_len()), RAIL_H)
	for p in side_post_tops():
		Balustrade.post(k, p - Vector3.UP * (RAIL_H + 0.15), RAIL_H + 0.15)


## Tops of the posts along the side rails (local).
func side_post_tops() -> Array[Vector3]:
	var out: Array[Vector3] = []
	if not side_rails or side_post_every <= 0.0:
		return out
	var px := landing_width * 0.5 - Balustrade.POST * 0.5
	var n := floori(_side_len() / side_post_every)
	for i in range(1, n + 1):
		var z := -_length() - 0.2 - _side_len() * float(i) / n
		for sx: float in [-1.0, 1.0]:
			out.append(Vector3(sx * px, top_height() + RAIL_H + 0.15, z))
	return out


func add_to_ground(g: GridGround) -> void:
	var a := map_angle()
	var base := global_position.y
	var l := _length()
	var h := top_height()
	for i in steps:
		# (A hair deeper than a step: no seam between two.)
		g.add_raised_box(map_point(Vector3(0, 0, -(i + 0.5) * run)), Vector2(width * 0.5, run * 0.5 + 0.01), base + (i + 1) * rise, a)
	g.add_raised_box(map_point(Vector3(0, 0, -l - landing_depth * 0.5)), Vector2(landing_width * 0.5, landing_depth * 0.5), base + h, a)
	var cx := _cheek_x()
	var lo := base - 0.3
	var hi := base + h + 1.4
	for sx: float in [-1.0, 1.0]:
		g.add_solid_box(map_point(Vector3(sx * cx, 0, -l * 0.5)), Vector2(CHEEK * 0.5, l * 0.5 + 0.2), a, lo, hi)
		var lx := landing_width * 0.5 - Balustrade.POST * 0.5
		var inner := cx + CHEEK * 0.5
		if lx > inner:
			g.add_solid_box(map_point(Vector3(sx * (inner + lx) * 0.5, 0, -l - 0.2)), Vector2((lx - inner) * 0.5 + 0.3, 0.3), a, base + h - 0.3, hi)
		if side_rails:
			g.add_solid_box(map_point(Vector3(sx * lx, 0, -l - 0.2 - _side_len() * 0.5)), Vector2(0.3, _side_len() * 0.5 + 0.2), a, base + h - 0.3, hi)
