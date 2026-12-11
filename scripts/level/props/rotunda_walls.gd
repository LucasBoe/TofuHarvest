@tool
class_name RotundaWalls
extends LevelProp
## An eight-sided room round the node: its walls (just the faces listed in
## `faces`, so the ones toward the camera can be a node of their own and cut
## away), pointed doorways in the faces listed in `doors`, clustered piers
## with pinnacles at the corners, a cornice. With a `drum` the room stands
## on an eight-sided block that deep - the floor up in a hall, a pit round
## it - its top paved: the floor the player rides on. Faces: 0 = north,
## then clockwise (1 north-east, 2 east ... 7 north-west).

## The inside's apothem (middle to a wall's inner face).
@export var apothem := 6.5:
	set(v):
		apothem = v
		queue_rebuild()
@export var thickness := 0.8:
	set(v):
		thickness = v
		queue_rebuild()
@export var height := 7.0:
	set(v):
		height = v
		queue_rebuild()
@export var faces: PackedInt32Array = [0, 1, 2, 3, 4, 5, 6, 7]:
	set(v):
		faces = v
		queue_rebuild()
@export var doors: PackedInt32Array = []:
	set(v):
		doors = v
		queue_rebuild()
@export var door_width := 2.4:
	set(v):
		door_width = v
		queue_rebuild()
## The doorways' arches spring this high.
@export var door_spring := 3.4:
	set(v):
		door_spring = v
		queue_rebuild()
## The block under the floor: this deep below the node (0: none).
@export var drum := 0.0:
	set(v):
		drum = v
		queue_rebuild()
@export var tint := Color.WHITE:
	set(v):
		tint = v
		queue_rebuild()

const PIER_R := 0.42


## The wall's middle line: its apothem.
func _mid() -> float:
	return apothem + thickness * 0.5


func _face_len() -> float:
	return 2.0 * _mid() * tan(PI / 8.0)


## A frame on face i's middle: local x along it, +z out of the room.
func _face_xf(i: int) -> Transform3D:
	var n := BookTower.face_normal(i)
	return Transform3D(Basis(Vector3.UP, PI - i * PI * 0.25), Vector3(n.x, 0, n.y) * _mid())


func _build(k: MeshKit) -> void:
	k.tint = tint
	var t := thickness
	var h := height
	var l := _face_len()
	var hw := door_width * 0.5
	var r := door_width * 0.8
	for i in faces:
		k.xf = _face_xf(i)
		if i in doors:
			var jl := l * 0.5 - hw
			for sx: float in [-1.0, 1.0]:
				k.box(Vector3(sx * (hw + jl * 0.5), h * 0.5, 0), Vector3(jl, h, t), MeshKit.MAT_BLOCKS)
			var head := StoneBridge.arch(-hw, hw, r, door_spring, 6)
			head.append(Vector2(hw, h))
			head.append(Vector2(-hw, h))
			k.extrude(head, -t * 0.5, t * 0.5, MeshKit.MAT_BLOCKS)
			# A hood moulding round the arch, inside and out.
			var hood := StoneBridge.arch(-hw - 0.16, hw + 0.16, r + 0.16, door_spring, 6)
			var inner := StoneBridge.arch(-hw, hw, r, door_spring, 6)
			for j in range(inner.size() - 1, -1, -1):
				hood.append(inner[j])
			for sz: float in [-1.0, 1.0]:
				var z0 := sz * t * 0.5
				var z1 := sz * (t * 0.5 + 0.07)
				k.extrude(hood, minf(z0, z1), maxf(z0, z1), MeshKit.MAT_TRIM)
			# The plinth under the jambs only: one walks through a doorway
			# (across it, it hid the legs of whoever went through).
			for sx: float in [-1.0, 1.0]:
				k.box(Vector3(sx * (hw + jl * 0.5), 0.25, 0), Vector3(jl, 0.5, t + 0.16), MeshKit.MAT_TRIM, MeshKit.MAT_SLAB)
		else:
			k.box(Vector3(0, h * 0.5, 0), Vector3(l, h, t), MeshKit.MAT_BLOCKS)
			k.box(Vector3(0, 0.25, 0), Vector3(l, 0.5, t + 0.16), MeshKit.MAT_TRIM, MeshKit.MAT_SLAB)
		k.box(Vector3(0, h - 0.2, 0), Vector3(l, 0.4, t + 0.24), MeshKit.MAT_TRIM)
		k.box(Vector3(0, h + 0.08, 0), Vector3(l, 0.16, t + 0.08), MeshKit.MAT_SLAB)
	k.xf = Transform3D.IDENTITY
	# Clustered piers at the corners of the faces built, pinnacles on top.
	var corners: Array[int] = []
	for i in faces:
		for c in [posmod(i - 1, 8), i]:
			if not c in corners:
				corners.append(c)
	for c in corners:
		var p := BookTower.corner(c, _mid())
		k.prism(Vector3(p.x, 0, p.y), PIER_R + 0.1, PIER_R + 0.1, 0.6, 8, MeshKit.MAT_BLOCKS, MeshKit.MAT_SLAB)
		k.prism(Vector3(p.x, 0.6, p.y), PIER_R, PIER_R, h + 0.6, 8, MeshKit.MAT_SHAFT, MeshKit.MAT_SLAB)
		for j in 4:
			var a := j * PI * 0.5 + PI * 0.25
			k.prism(Vector3(p.x + cos(a) * PIER_R, 0.6, p.y + sin(a) * PIER_R), 0.13, 0.13, h + 0.6, 6, MeshKit.MAT_SHAFT, MeshKit.MAT_SLAB)
		k.prism(Vector3(p.x, h + 1.2, p.y), PIER_R + 0.12, PIER_R + 0.12, 0.18, 8, MeshKit.MAT_TRIM, MeshKit.MAT_SLAB)
		k.prism(Vector3(p.x, h + 1.38, p.y), PIER_R * 0.9, 0.0, 2.2, 4, MeshKit.MAT_TRIM, -1, false, PI * 0.25)
	if drum > 0.0:
		_build_drum(k)


## The block under the floor: blind arcades between corner shafts, a band
## round its top, the floor paved.
func _build_drum(k: MeshKit) -> void:
	var o := apothem + thickness
	var turn := PI / 8.0
	k.prism(Vector3(0, -drum, 0), BookTower.circum(o), BookTower.circum(o), drum - 0.02, 8, MeshKit.MAT_BLOCKS, MeshKit.MAT_SLAB, true, turn)
	k.prism(Vector3(0, -0.5, 0), BookTower.circum(o + 0.12), BookTower.circum(o + 0.12), 0.48, 8, MeshKit.MAT_TRIM, MeshKit.MAT_SLAB, false, turn)
	k.prism(Vector3(0, -drum, 0), BookTower.circum(o + 0.15), BookTower.circum(o + 0.15), 0.7, 8, MeshKit.MAT_TRIM, MeshKit.MAT_SLAB, false, turn)
	for c in 8:
		var p := BookTower.corner(c, o)
		k.prism(Vector3(p.x, -drum, p.y), 0.32, 0.32, drum - 0.5, 8, MeshKit.MAT_SHAFT, MeshKit.MAT_SLAB)
	# A blind lancet on each face.
	var l := 2.0 * o * tan(PI / 8.0)
	for i in 8:
		var n := BookTower.face_normal(i)
		k.xf = Transform3D(Basis(Vector3.UP, PI - i * PI * 0.25), Vector3(n.x, 0, n.y) * o)
		var w := minf(1.4, l * 0.3)
		var sp := -drum * 0.38
		var arch := StoneBridge.arch(-w * 0.5, w * 0.5, w * 0.8, sp, 5)
		arch.append(Vector2(w * 0.5, -drum + 1.4))
		arch.append(Vector2(-w * 0.5, -drum + 1.4))
		k.extrude(arch, -0.02, 0.06, MeshKit.MAT_VOID, MeshKit.MAT_TRIM)
	k.xf = Transform3D.IDENTITY
	# Paving: a ring of slabs round the middle, darker.
	k.prism(Vector3(0, 0, 0), BookTower.circum(apothem - 0.4), BookTower.circum(apothem - 0.4), 0.02, 8, MeshKit.MAT_SLAB, MeshKit.MAT_SLAB, true, turn)


func add_to_ground(g: GridGround) -> void:
	var base := global_position.y
	if drum > 0.0:
		g.add_raised_disc(map_point(Vector3.ZERO), apothem + thickness + 0.12, base, base - drum)
	var l := _face_len()
	var hw := door_width * 0.5
	for i in faces:
		var xf := _face_xf(i)
		var ang := map_angle() - i * PI * 0.25
		if i in doors:
			var jl := l * 0.5 - hw
			for sx: float in [-1.0, 1.0]:
				var c := xf * Vector3(sx * (hw + jl * 0.5), 0, 0)
				g.add_solid_box(map_point(c), Vector2(jl * 0.5 + 0.2, thickness * 0.5 + 0.1), ang, base - 0.3, base + height)
		else:
			g.add_solid_box(map_point(xf.origin), Vector2(l * 0.5 + 0.2, thickness * 0.5 + 0.1), ang, base - 0.3, base + height)
