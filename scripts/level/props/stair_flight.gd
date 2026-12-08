@tool
class_name StairFlight
extends LevelProp
## A long, straight flight of old stone steps between solid parapet walls -
## a stair down a hillside. The steps climb toward local -z from the node
## (the foot of the lowest step). The walls reach `plinth` below the foot,
## down to the ground beneath where the flight stands out over lower
## ground, carry a sloped coping `parapet` above the steps, and buttresses
## on their outer faces where they stand tall. Optionally a walled landing
## at the foot (`foot_landing`), its front open where the next flight goes
## on down (`foot_opening`); the parapets may run on level past the top step
## into a terrace (`top_landing`). The player rides up and down the steps
## and across the landing; the walls stop him.

@export var width := 6.0:
	set(v):
		width = v
		queue_rebuild()
@export_range(1, 40) var steps := 15:
	set(v):
		steps = v
		queue_rebuild()
@export var rise := 0.2:
	set(v):
		rise = v
		queue_rebuild()
@export var run := 0.45:
	set(v):
		run = v
		queue_rebuild()
## How far the walls reach below the foot (down to the ground beneath).
@export var plinth := 0.0:
	set(v):
		plinth = v
		queue_rebuild()
## The parapets' height above the steps (and the landing).
@export var parapet := 0.9:
	set(v):
		parapet = v
		queue_rebuild()
## The walls' thickness.
@export var wall := 0.6:
	set(v):
		wall = v
		queue_rebuild()
## The parapets run on level past the top step this far.
@export var top_landing := 0.0:
	set(v):
		top_landing = v
		queue_rebuild()
## A landing at the foot: width (x, centered) and depth (+z), walled down
## to the plinth with parapets round it; its back is open to the flight.
@export var foot_landing := Vector2.ZERO:
	set(v):
		foot_landing = v
		queue_rebuild()
## The gap in the foot landing's front wall, centered (0: none).
@export var foot_opening := 0.0:
	set(v):
		foot_opening = v
		queue_rebuild()
## A gap in one of the foot landing's side walls, where a flight comes in
## from the side (a stair that turns): x the side (-1: local -x, 1: +x),
## y its middle (local z, from the flight's foot), z its width (0: none).
@export var side_opening := Vector3.ZERO:
	set(v):
		side_opening = v
		queue_rebuild()
## Buttresses on the walls' outer faces this far apart where they stand
## taller than BUTTRESS_MIN (0: none).
@export var buttress_every := 3.4:
	set(v):
		buttress_every = v
		queue_rebuild()
@export var tint := Color.WHITE:
	set(v):
		tint = v
		queue_rebuild()

const BUTTRESS_MIN := 1.6
const COPE := 0.16
const POST_LIFT := 0.3
const NOSE := 0.08
const NOSE_H := 0.09


func _length() -> float:
	return steps * run


func top_height() -> float:
	return steps * rise


## The side walls' middles (local x).
func _wall_x() -> float:
	return width * 0.5 + wall * 0.5


## The steps' line at u (distance up the flight from the foot).
func _step_line(u: float) -> float:
	return rise + (top_height() - rise) * clampf(u / _length(), 0.0, 1.0)


func _buttress_depth(h: float) -> float:
	return clampf(h * 0.16, 0.5, 1.1)


func _build(k: MeshKit) -> void:
	k.tint = tint
	var B := MeshKit.MAT_BLOCKS
	var l := _length()
	var h := top_height()
	var p := parapet
	var tl := top_landing
	# Each step: a darker body (its riser in shadow) under a tread slab whose
	# nosing stands a little proud - the flight reads step by step from above.
	var dark := Color(tint.r * 0.6, tint.g * 0.6, tint.b * 0.62)
	for i in steps:
		var top := (i + 1) * rise
		var z := -(i + 0.5) * run
		k.tint = dark
		k.box(Vector3(0, (top - NOSE_H) * 0.5, z), Vector3(width, top - NOSE_H, run), B, MeshKit.MAT_SLAB)
		k.tint = tint
		k.box(Vector3(0, top - NOSE_H * 0.5, z + NOSE * 0.5), Vector3(width, NOSE_H, run + NOSE), MeshKit.MAT_TRIM, MeshKit.MAT_SLAB)
	# The side walls (a profile along u = -z), a coping over their slope.
	var prof := PackedVector2Array([Vector2(0, -plinth), Vector2(l + tl, -plinth), Vector2(l + tl, h + p)])
	var lo := PackedVector2Array([Vector2(0, rise + p - 0.04), Vector2(l, h + p - 0.04)])
	if tl > 0.01:
		prof.append(Vector2(l, h + p))
		lo.append(Vector2(l + tl, h + p - 0.04))
	prof.append(Vector2(0, rise + p))
	var cope := lo.duplicate()
	for i in range(lo.size() - 1, -1, -1):
		cope.append(lo[i] + Vector2(0, COPE + 0.04))
	var wx := _wall_x()
	var old := k.xf
	k.xf = old * Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3.ZERO)
	for sx: float in [-1.0, 1.0]:
		k.extrude(prof, sx * wx - wall * 0.5, sx * wx + wall * 0.5, B, B)
		k.extrude(cope, sx * wx - wall * 0.5 - 0.08, sx * wx + wall * 0.5 + 0.08, MeshKit.MAT_TRIM, MeshKit.MAT_SLAB)
	k.xf = old
	# Posts at the foot; buttresses down the walls' outer faces.
	for sx: float in [-1.0, 1.0]:
		var ph := rise + p + POST_LIFT
		k.box(Vector3(sx * wx, (ph - plinth) * 0.5, 0.12), Vector3(wall + 0.18, ph + plinth, 0.66), B, MeshKit.MAT_SLAB)
		k.box(Vector3(sx * wx, ph + 0.08, 0.12), Vector3(wall + 0.32, 0.16, 0.8), MeshKit.MAT_TRIM, MeshKit.MAT_SLAB)
		if buttress_every <= 0.0:
			continue
		k.xf = old * Transform3D(Basis(Vector3.UP, sx * PI * 0.5), Vector3.ZERO)
		var u := buttress_every * 0.6
		while u < l + tl - 0.6:
			var bh := _step_line(u) - 0.3 + plinth
			if bh >= BUTTRESS_MIN:
				StoneWall.buttress(k, u if sx > 0.0 else -u, width * 0.5 + wall, -plinth, bh, _buttress_depth(bh))
			u += buttress_every
		k.xf = old
	if foot_landing.x > 0.0:
		_build_landing(k, old)


## The foot landing's walls: its back either side of the flight, its sides,
## its front (around the opening); a coping on each, buttresses outside.
func _build_landing(k: MeshKit, old: Transform3D) -> void:
	for w in _landing_walls():
		var c: Vector2 = w.c
		var s: Vector2 = w.size
		k.box(Vector3(c.x, (parapet - plinth) * 0.5, c.y), Vector3(s.x, parapet + plinth, s.y), MeshKit.MAT_BLOCKS)
		k.box(Vector3(c.x, parapet + COPE * 0.5, c.y), Vector3(s.x + 0.12, COPE, s.y + 0.16), MeshKit.MAT_TRIM, MeshKit.MAT_SLAB)
	var bh := plinth - 0.25
	if buttress_every <= 0.0 or bh < BUTTRESS_MIN:
		return
	var half := foot_landing.x * 0.5 + wall
	var d := foot_landing.y
	var bd := _buttress_depth(bh)
	# Front (+z): along x, clear of the opening.
	var x := -half + 0.7
	while x < half - 0.5:
		if absf(x) > foot_opening * 0.5 + 0.6 or foot_opening <= 0.0:
			StoneWall.buttress(k, x, d + wall, -plinth, bh, bd)
		x += buttress_every
	# Sides (+-x): along z.
	for sx: float in [-1.0, 1.0]:
		k.xf = old * Transform3D(Basis(Vector3.UP, sx * PI * 0.5), Vector3.ZERO)
		var z := d - 0.7
		while z > 0.5:
			if not _in_side_opening(sx, z, 0.6):
				StoneWall.buttress(k, -z if sx > 0.0 else z, half, -plinth, bh, bd)
			z -= buttress_every
	# Back (-z): either side of the flight.
	k.xf = old * Transform3D(Basis(Vector3.UP, PI), Vector3.ZERO)
	var inner := width * 0.5 + wall
	if half - inner > 1.4:
		for sx: float in [-1.0, 1.0]:
			var bx := (inner + half) * 0.5
			StoneWall.buttress(k, -sx * bx, wall, -plinth, bh, bd)
	k.xf = old


## Whether z (along a side) lies in the side opening on side sx, give or
## take `grow`.
func _in_side_opening(sx: float, z: float, grow: float) -> bool:
	return side_opening.z > 0.0 and signf(side_opening.x) == sx \
		and absf(z - side_opening.y) < side_opening.z * 0.5 + grow


## The foot landing's walls (local x, z): [{c, size}].
func _landing_walls() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var half := foot_landing.x * 0.5
	var d := foot_landing.y
	var t := wall
	var inner := width * 0.5 + t
	for sx: float in [-1.0, 1.0]:
		if half + t - inner > 0.05:
			out.append({"c": Vector2(sx * (inner + half + t) * 0.5, -t * 0.5), "size": Vector2(half + t - inner, t)})
		if side_opening.z > 0.0 and signf(side_opening.x) == sx:
			# The side wall either side of the opening.
			var o0 := side_opening.y - side_opening.z * 0.5
			var o1 := side_opening.y + side_opening.z * 0.5
			if o0 > 0.05:
				out.append({"c": Vector2(sx * (half + t * 0.5), o0 * 0.5), "size": Vector2(t, o0)})
			if d + t - o1 > 0.05:
				out.append({"c": Vector2(sx * (half + t * 0.5), (o1 + d + t) * 0.5 - t * 0.5), "size": Vector2(t, d - o1)})
		else:
			out.append({"c": Vector2(sx * (half + t * 0.5), d * 0.5), "size": Vector2(t, d)})
		if foot_opening > 0.0:
			var o := foot_opening * 0.5
			out.append({"c": Vector2(sx * (o + half + t) * 0.5, d + t * 0.5), "size": Vector2(half + t - o, t)})
	if foot_opening <= 0.0:
		out.append({"c": Vector2(0, d + t * 0.5), "size": Vector2(foot_landing.x + t * 2.0, t)})
	return out


func add_to_ground(g: GridGround) -> void:
	var a := map_angle()
	var base := global_position.y
	var l := _length()
	var tl := top_landing
	var wx := _wall_x()
	# The walls stand from their plinth to their parapets' tops.
	var lo := base - plinth - 0.3
	var hi := base + top_height() + parapet + 0.3
	for i in steps:
		# (A hair deeper than a step: no seam between two.)
		g.add_raised_box(map_point(Vector3(0, 0, -(i + 0.5) * run)), Vector2(width * 0.5, run * 0.5 + 0.01), base + (i + 1) * rise, a)
	for sx: float in [-1.0, 1.0]:
		g.add_solid_box(map_point(Vector3(sx * wx, 0, -(l + tl) * 0.5 + 0.2)), Vector2(wall * 0.5, (l + tl) * 0.5 + 0.2), a, lo, hi)
		var bd := _buttress_depth(top_height() + plinth)
		if buttress_every > 0.0 and top_height() + plinth - 0.3 >= BUTTRESS_MIN:
			g.add_solid_box(map_point(Vector3(sx * (width * 0.5 + wall + bd * 0.5), 0, -l * 0.5)), Vector2(bd * 0.5, l * 0.5), a, lo, hi)
	if foot_landing.x > 0.0:
		var d := foot_landing.y
		g.add_raised_box(map_point(Vector3(0, 0, d * 0.5)), Vector2(foot_landing.x * 0.5, d * 0.5), base, a)
		for w in _landing_walls():
			var c: Vector2 = w.c
			var s: Vector2 = w.size
			g.add_solid_box(map_point(Vector3(c.x, 0, c.y)), s * 0.5, a, lo, base + parapet + 0.3)
