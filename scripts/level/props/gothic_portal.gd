@tool
class_name GothicPortal
extends LevelProp
## A gothic doorway set against a wall: stepped orders of pointed arches
## around a dark opening, slim colonettes in the jambs, a pointed gable with
## a medallion and two pinnacles, and steps up to the threshold. Faces local
## +z (its back stands at -depth / 2, against the wall). The player can ride
## up the steps into the doorway, as far as the dark - or, `open`, through
## it (a gate in a wall). Its ground heights start at the node's own height.

@export var opening_width := 2.6:
	set(v):
		opening_width = v
		queue_rebuild()
## Where the arch springs from the jambs.
@export var spring := 3.0:
	set(v):
		spring = v
		queue_rebuild()
@export var frame_width := 6.0:
	set(v):
		frame_width = v
		queue_rebuild()
@export var frame_height := 7.4:
	set(v):
		frame_height = v
		queue_rebuild()
@export var depth := 1.8:
	set(v):
		depth = v
		queue_rebuild()
## Arch orders stepping in toward the door.
@export_range(1, 4) var orders := 3:
	set(v):
		orders = v
		queue_rebuild()
@export var gable_height := 2.2:
	set(v):
		gable_height = v
		queue_rebuild()
@export_range(0, 6) var steps := 3:
	set(v):
		steps = v
		queue_rebuild()
@export var step_depth := 0.5:
	set(v):
		step_depth = v
		queue_rebuild()
@export var step_rise := 0.16:
	set(v):
		step_rise = v
		queue_rebuild()
## The light beyond the door (black: dark) - a lit hall. An `open` door
## with a light still shows it from afar (a door into an interior the level
## cuts away as the player goes in).
@export var beyond := Color.BLACK:
	set(v):
		beyond = v
		queue_rebuild()
## A gateway: no dark beyond, the player rides through.
@export var open := false:
	set(v):
		open = v
		queue_rebuild()
## Fill a closed doorway with planks, iron straps and ring pulls.
@export var timber_door := false:
	set(v):
		timber_door = v
		queue_rebuild()
## The gable holds a lit wheel window instead of the medallion, crockets
## climb its edges and a finial stands on its point.
@export var rose := false:
	set(v):
		rose = v
		queue_rebuild()
@export var tint := Color.WHITE:
	set(v):
		tint = v
		queue_rebuild()

const ORDER_STEP := 0.42
## The wheel window's glass: plain (no leading; the stone shader's lantern
## glass, b < 0.5), lit this much (r).
const ROSE_GLOW := Color(0.6, 0, 0)
const ORDER_SET_BACK := 0.24
const ARCH_SEGMENTS := 8


## The pointed (equilateral) arch over an opening `w` wide springing at `s`:
## from the left spring up to the apex and down to the right spring.
static func arch(w: float, s: float) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for i in ARCH_SEGMENTS + 1:
		var a := PI - (PI / 3.0) * i / ARCH_SEGMENTS
		pts.append(Vector2(w * 0.5 + w * cos(a), s + w * sin(a)))
	for i in range(1, ARCH_SEGMENTS + 1):
		var a := PI / 3.0 - (PI / 3.0) * i / ARCH_SEGMENTS
		pts.append(Vector2(-w * 0.5 + w * cos(a), s + w * sin(a)))
	return pts


## A frame `ow` wide, `oh` tall with the arched opening `w` wide cut out.
static func framed(ow: float, oh: float, w: float, s: float) -> PackedVector2Array:
	var pts := PackedVector2Array([Vector2(-ow * 0.5, 0), Vector2(-w * 0.5, 0)])
	pts.append_array(arch(w, s))
	pts.append_array([Vector2(w * 0.5, 0), Vector2(ow * 0.5, 0), Vector2(ow * 0.5, oh), Vector2(-ow * 0.5, oh)])
	return pts


func _apex(w: float) -> float:
	return spring + w * sin(PI / 3.0)


func _build(k: MeshKit) -> void:
	k.tint = tint
	var back := -depth * 0.5
	var front := depth * 0.5
	# Orders, outermost (and front-most) first; each further one stands
	# behind it, its opening a step narrower - only that step shows.
	var prev_w := 0.0
	for i in orders:
		var w := opening_width + (orders - 1 - i) * ORDER_STEP
		var ow := frame_width if i == 0 else prev_w + 0.3
		var oh := frame_height if i == 0 else _apex(prev_w) + 0.3
		# Open, the back shows too: every order gets one (a hair apart).
		k.extrude(framed(ow, oh, w, spring), back + (0.01 * i if open else 0.0), front - i * ORDER_SET_BACK,
			MeshKit.MAT_BLOCKS if i == 0 else MeshKit.MAT_TRIM, MeshKit.MAT_TRIM, i == 0 or open)
		prev_w = w
	# The dark beyond, just in front of the back.
	if not open or beyond.r + beyond.g + beyond.b > 0.0:
		var hole := PackedVector2Array([Vector2(-opening_width * 0.5, 0)])
		hole.append_array(arch(opening_width, spring))
		hole.append(Vector2(opening_width * 0.5, 0))
		var lit := beyond.r + beyond.g + beyond.b > 0.0
		if lit:
			k.tint = beyond
		if timber_door and not open:
			_timber_door(k, hole, back)
		else:
			k.extrude(hole, back + 0.06, back + 0.06, MeshKit.MAT_GLOW if lit else MeshKit.MAT_VOID, -1, false)
		k.tint = tint
	# Colonettes in the outer jambs.
	var w0 := opening_width + (orders - 1) * ORDER_STEP
	for sx: float in [-1.0, 1.0]:
		var at := Vector3(sx * (w0 * 0.5 + 0.12), 0, front - 0.12)
		k.prism(at, 0.2, 0.2, 0.3, 8, MeshKit.MAT_TRIM)
		k.prism(at + Vector3.UP * 0.3, 0.14, 0.14, spring - 0.6, 8, MeshKit.MAT_SHAFT)
		k.prism(at + Vector3.UP * (spring - 0.3), 0.14, 0.22, 0.3, 8, MeshKit.MAT_TRIM)
	# Cornice, gable, medallion, pinnacles.
	k.box(Vector3(0, frame_height - 0.15, 0.05), Vector3(frame_width + 0.3, 0.3, depth + 0.1), MeshKit.MAT_TRIM)
	var gable := PackedVector2Array([Vector2(-frame_width * 0.5 + 0.2, frame_height),
		Vector2(frame_width * 0.5 - 0.2, frame_height), Vector2(0, frame_height + gable_height)])
	k.extrude(gable, back, front - 0.25, MeshKit.MAT_TRIM if rose else MeshKit.MAT_BLOCKS, MeshKit.MAT_TRIM)
	if rose:
		_rose(k, front - 0.25)
	else:
		var med := Vector3(0, frame_height + gable_height * 0.4, front - 0.25)
		k.xf = Transform3D(Basis(Vector3.RIGHT, PI * 0.5), med)
		k.prism(Vector3.ZERO, 0.72, 0.72, 0.12, 16, MeshKit.MAT_TRIM)
		k.prism(Vector3(0, 0.12, 0), 0.52, 0.46, 0.08, 16, MeshKit.MAT_SLAB)
		k.prism(Vector3(0, 0.2, 0), 0.2, 0.12, 0.08, 8, MeshKit.MAT_TRIM)
		k.xf = Transform3D.IDENTITY
	for sx: float in [-1.0, 1.0]:
		var at := Vector3(sx * (frame_width * 0.5 - 0.1), frame_height, 0.2)
		k.prism(at, 0.36, 0.3, 1.3, 4, MeshKit.MAT_BLOCKS, -1, false, PI * 0.25)
		k.prism(at + Vector3.UP * 1.3, 0.38, 0.0, 0.9, 4, MeshKit.MAT_TRIM, -1, false, PI * 0.25)
	# Threshold and steps.
	var top := steps * step_rise
	if steps > 0:
		k.box(Vector3(0, top * 0.5, (back + front) * 0.5), Vector3(opening_width + 0.1, top, depth), MeshKit.MAT_BLOCKS, MeshKit.MAT_SLAB)
	for i in steps:
		var h := (steps - i) * step_rise
		var w := w0 + 0.9 + i * 0.6
		k.box(Vector3(0, h * 0.5, front + (i + 0.5) * step_depth), Vector3(w, h, step_depth), MeshKit.MAT_BLOCKS, MeshKit.MAT_SLAB)


func _timber_door(k: MeshKit, outline: PackedVector2Array, back: float) -> void:
	var width := opening_width
	var face := back + 0.08
	k.tint = Color(0.83, 0.74, 0.63)
	k.extrude(outline, face, face, MeshKit.MAT_WOOD, -1, false)
	var planks := maxi(2, roundi(width / 0.3))
	for i in range(1, planks):
		var x := width * (float(i) / planks - 0.5)
		var top := spring + sqrt(width * width - pow(absf(x) + width * 0.5, 2.0))
		k.box(Vector3(x, top * 0.5, face + 0.015), Vector3(0.026, top, 0.026), MeshKit.MAT_WOOD)
	k.tint = Color.WHITE
	for side in [-1.0, 1.0]:
		for height in [spring * 0.3, spring * 0.82]:
			k.box(Vector3(side * width * 0.27, height, face + 0.04), Vector3(width * 0.4, 0.09, 0.06), MeshKit.MAT_IRON)
		var at := Vector3(side * width * 0.12, spring * 0.42, face + 0.07)
		for i in 8:
			var a := TAU * i / 8.0
			var b := TAU * (i + 1) / 8.0
			var start := at + Vector3(cos(a), sin(a), 0) * 0.09
			var end := at + Vector3(cos(b), sin(b), 0) * 0.09
			k.xf = MeshKit.along(start, end)
			k.prism(Vector3.ZERO, 0.018, 0.018, start.distance_to(end), 5, MeshKit.MAT_IRON)
	k.xf = Transform3D.IDENTITY


## The wheel window filling the gable (its face at local z `zf`): a moulded
## rim round lit glass, spokes from a hub to an inner ring and the rim, and
## crockets up the gable's edges to a finial.
func _rose(k: MeshKit, zf: float) -> void:
	var bw := frame_width * 0.5 - 0.2
	var gh := gable_height
	var r_in := bw * gh / (bw + sqrt(bw * bw + gh * gh))
	var r := r_in * 0.86
	var face := Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(0, frame_height + r_in, zf))
	k.xf = face
	k.prism(Vector3.ZERO, r + 0.14, r + 0.02, 0.16, 20, MeshKit.MAT_TRIM)
	k.tint = ROSE_GLOW
	k.disc(Vector3(0, 0.18, 0), r * 0.8, 20, MeshKit.MAT_GLASS)
	k.tint = tint
	var spokes := 6
	for i in spokes:
		k.xf = face * Transform3D(Basis(Vector3.UP, TAU * i / spokes + PI * 0.5), Vector3.ZERO)
		k.box(Vector3(r * 0.5, 0.24, 0), Vector3(r * 0.8, 0.1, 0.17), MeshKit.MAT_TRIM)
	var ring := r * 0.5
	var segs := 12
	for i in segs:
		k.xf = face * Transform3D(Basis(Vector3.UP, TAU * (i + 0.5) / segs), Vector3.ZERO)
		k.box(Vector3(ring, 0.25, 0), Vector3(0.14, 0.1, TAU * ring / segs + 0.04), MeshKit.MAT_TRIM)
	k.xf = face
	k.prism(Vector3(0, 0.19, 0), 0.24, 0.2, 0.14, 8, MeshKit.MAT_TRIM)
	k.xf = Transform3D.IDENTITY
	# Crockets up both edges, a finial on the point.
	for sx: float in [-1.0, 1.0]:
		for t: float in [0.2, 0.4, 0.6, 0.8]:
			var at := Vector3(sx * bw * (1.0 - t), frame_height + gh * t - 0.06, zf - 0.18)
			k.prism(at, 0.13, 0.0, 0.36, 4, MeshKit.MAT_TRIM, -1, false, PI * 0.25)
	var tip := Vector3(0, frame_height + gh - 0.15, zf - 0.3)
	k.prism(tip, 0.22, 0.16, 0.5, 4, MeshKit.MAT_TRIM, -1, true, PI * 0.25)
	k.prism(tip + Vector3.UP * 0.5, 0.2, 0.0, 0.9, 4, MeshKit.MAT_TRIM, -1, false, PI * 0.25)


func add_to_ground(g: GridGround) -> void:
	var a := map_angle()
	var st := standing(frame_height)
	var jamb := (frame_width - opening_width) * 0.5
	for sx: float in [-1.0, 1.0]:
		g.add_solid_box(map_point(Vector3(sx * (opening_width * 0.5 + jamb * 0.5), 0, 0)), Vector2(jamb * 0.5, depth * 0.5), a, st.x, st.y)
	# The dark at the back stops him.
	if not open:
		g.add_solid_box(map_point(Vector3(0, 0, -depth * 0.5 + 0.1)), Vector2(opening_width * 0.5, 0.1), a, st.x, st.y)
	var base := global_position.y
	var w0 := opening_width + (orders - 1) * ORDER_STEP
	if steps > 0:
		g.add_raised_box(map_point(Vector3.ZERO), Vector2(opening_width * 0.5, depth * 0.5), base + steps * step_rise, a)
	for i in steps:
		var w := w0 + 0.9 + i * 0.6
		g.add_raised_box(map_point(Vector3(0, 0, depth * 0.5 + (i + 0.5) * step_depth)),
			Vector2(w * 0.5, step_depth * 0.5), base + (steps - i) * step_rise, a)
