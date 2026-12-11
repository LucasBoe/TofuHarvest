@tool
class_name Throne
extends LevelProp
## A throne under a canopy: a high-backed chair of dark wood and gilt with
## red cloth, on a step; four slender gilt posts carry a cloth canopy with a
## fringed valance and finials, a curtain hangs behind. Faces local +z.
## Solid.

@export var cloth := Color(0.5, 0.07, 0.06):
	set(v):
		cloth = v
		queue_rebuild()
@export var canopy := true:
	set(v):
		canopy = v
		queue_rebuild()
@export var tint := Color.WHITE:
	set(v):
		tint = v
		queue_rebuild()
## A gilt emblem on the throne's cloth back (a tree, as the carpets'
## motif; the curtain behind hides under the canopy from the level camera)
## and a hem down the curtain, the thread catching the firelight (lit as
## lantern glass, by the level's glass glow - it all hangs in the shade);
## its red: how bright. Transparent: none.
@export var emblem := Color(0, 0, 0, 0):
	set(v):
		emblem = v
		queue_rebuild()

const CANOPY_H := 5.2
const PX := 0.09


func _build(k: MeshKit) -> void:
	var W := MeshKit.MAT_WOOD
	var M := MeshKit.MAT_METAL
	var C := MeshKit.MAT_CLOTH
	k.tint = tint
	k.box(Vector3(0, 0.12, 0.1), Vector3(2.0, 0.24, 1.9), MeshKit.MAT_TRIM, MeshKit.MAT_SLAB)
	var y := 0.24
	# Seat, arms, the tall back with its crest.
	k.box(Vector3(0, y + 0.25, 0), Vector3(1.1, 0.5, 0.9), W)
	for sx: float in [-1.0, 1.0]:
		k.box(Vector3(sx * 0.55, y + 0.72, 0.02), Vector3(0.16, 0.44, 0.86), W)
		k.prism(Vector3(sx * 0.55, y + 0.94, 0.42), 0.09, 0.05, 0.12, 6, M)
	k.box(Vector3(0, y + 1.75, -0.38), Vector3(1.0, 3.0, 0.16), W)
	for sx: float in [-1.0, 1.0]:
		k.prism(Vector3(sx * 0.46, y + 3.25, -0.38), 0.07, 0.0, 0.7, 6, M, -1, false)
	k.prism(Vector3(0, y + 3.25, -0.38), 0.16, 0.0, 1.1, 6, M, -1, false)
	k.box(Vector3(0, y + 3.27, -0.38), Vector3(1.04, 0.06, 0.2), M)
	k.tint = cloth
	k.box(Vector3(0, y + 0.55, 0.02), Vector3(0.94, 0.12, 0.82), C)
	k.box(Vector3(0, y + 1.75, -0.29), Vector3(0.74, 2.3, 0.04), C)
	if not canopy:
		return
	# The canopy: posts, a cloth top with a valance and fringe, a curtain.
	k.tint = tint
	var px := 0.9
	var pz := 0.8
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			var at := Vector3(sx * px, y, 0.1 + sz * pz)
			k.prism(at, 0.05, 0.045, CANOPY_H, 6, M, -1, false)
			k.prism(at + Vector3.UP * (CANOPY_H + 0.3), 0.07, 0.0, 0.7, 6, M, -1, false)
	var top := y + CANOPY_H
	k.tint = cloth
	k.box(Vector3(0, top + 0.06, 0.1), Vector3(px * 2.0 + 0.3, 0.12, pz * 2.0 + 0.3), C)
	k.prism(Vector3(0, top + 0.12, 0.1), 0.9, 0.0, 1.5, 4, C, -1, false, PI * 0.25)
	for sz: float in [-1.0, 1.0]:
		k.box(Vector3(0, top - 0.16, 0.1 + sz * (pz + 0.15)), Vector3(px * 2.0 + 0.3, 0.36, 0.05), C)
	for sx: float in [-1.0, 1.0]:
		k.box(Vector3(sx * (px + 0.15), top - 0.16, 0.1), Vector3(0.05, 0.36, pz * 2.0 + 0.3), C)
	k.tint = Color.WHITE
	for sz: float in [-1.0, 1.0]:
		k.box(Vector3(0, top - 0.36, 0.1 + sz * (pz + 0.16)), Vector3(px * 2.0 + 0.32, 0.06, 0.06), M)
	for sx: float in [-1.0, 1.0]:
		k.box(Vector3(sx * (px + 0.16), top - 0.36, 0.1), Vector3(0.06, 0.06, pz * 2.0 + 0.32), M)
	k.prism(Vector3(0, top + 1.55, 0.1), 0.08, 0.0, 0.6, 6, M, -1, false)
	k.tint = Color(cloth.r * 0.75, cloth.g * 0.75, cloth.b * 0.75)
	k.box(Vector3(0, y + CANOPY_H * 0.5, 0.1 - pz - 0.02), Vector3(px * 2.0, CANOPY_H, 0.06), C)
	if emblem.a > 0.0:
		k.tint = Color(emblem.r, 0.0, 0.0)
		_tree(k, Vector3(0, y + 2.05, -0.255), 0.36)
		# A gilt hem down the curtain's sides.
		for sx: float in [-1.0, 1.0]:
			k.box(Vector3(sx * (px - 0.1), y + CANOPY_H * 0.5, 0.1 - pz + 0.035), Vector3(PX, CANOPY_H - 0.6, 0.012), MeshKit.MAT_GLASS)


## A gilt tree a texel wide, upright on the curtain: trunk, stepped
## branches, roots, as the carpets' motif.
func _tree(k: MeshKit, at: Vector3, s: float) -> void:
	var C := MeshKit.MAT_GLASS
	k.box(at, Vector3(PX, s * 2.0, 0.012), C)
	for j in 3:
		var by := at.y - s * 0.35 + j * s * 0.5
		var bl := s * (0.95 - j * 0.25)
		for sx: float in [-1.0, 1.0]:
			var steps := maxi(1, floori(bl / PX))
			for q in steps:
				k.box(Vector3(at.x + sx * (q + 1) * PX, by + q * PX * 0.75, at.z), Vector3(PX, PX, 0.012), C)
	for sx: float in [-1.0, 1.0]:
		for q in 3:
			k.box(Vector3(at.x + sx * (q + 1) * PX, at.y - s + 0.12 - q * PX * 0.6, at.z), Vector3(PX, PX, 0.012), C)
	k.box(at + Vector3(0, s * 1.05, 0), Vector3(PX * 3.0, PX, 0.012), C)


func add_to_ground(g: GridGround) -> void:
	var st := standing(3.0)
	g.add_solid_box(map_point(Vector3(0, 0, 0.1)), Vector2(1.2, 1.1), map_angle(), st.x, st.y)
