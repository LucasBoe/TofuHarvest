@tool
class_name StatueNiche
extends LevelProp
## A pointed-arch niche against a wall, raised on a solid base, with a
## hooded stone figure standing in it (or empty). Faces local +z; its back
## stands at -depth / 2, against the wall.

@export var width := 1.5:
	set(v):
		width = v
		queue_rebuild()
## Where the arch springs, above the niche's floor.
@export var spring := 2.5:
	set(v):
		spring = v
		queue_rebuild()
@export var depth := 0.9:
	set(v):
		depth = v
		queue_rebuild()
## The base under the niche.
@export var base := 0.8:
	set(v):
		base = v
		queue_rebuild()
@export var statue := true:
	set(v):
		statue = v
		queue_rebuild()
@export var tint := Color.WHITE:
	set(v):
		tint = v
		queue_rebuild()

const FRAME := 0.28


func _build(k: MeshKit) -> void:
	k.tint = tint
	var back := -depth * 0.5
	var front := depth * 0.5
	var ow := width + FRAME * 2.0
	var apex := spring + width * sin(PI / 3.0)
	k.box(Vector3(0, base * 0.5, 0), Vector3(ow + 0.1, base, depth + 0.1), MeshKit.MAT_BLOCKS, MeshKit.MAT_SLAB)
	k.box(Vector3(0, base - 0.08, front + 0.04), Vector3(ow + 0.2, 0.16, 0.2), MeshKit.MAT_TRIM, MeshKit.MAT_SLAB)
	var old := k.xf
	k.xf = old * Transform3D(Basis(), Vector3(0, base, 0))
	k.extrude(GothicPortal.framed(ow, apex + 0.45, width, spring), back, front, MeshKit.MAT_BLOCKS, MeshKit.MAT_TRIM)
	# The niche's back, in shadow.
	var hole := PackedVector2Array([Vector2(-width * 0.5, 0)])
	hole.append_array(GothicPortal.arch(width, spring))
	hole.append(Vector2(width * 0.5, 0))
	k.tint = tint * Color(0.55, 0.57, 0.6)
	k.extrude(hole, back + 0.02, back + 0.02, MeshKit.MAT_BLOCKS, -1, false)
	k.tint = tint
	# Hood mould and a little gable finial.
	k.box(Vector3(0, apex + 0.5, 0.05), Vector3(ow + 0.24, 0.16, depth + 0.1), MeshKit.MAT_TRIM, MeshKit.MAT_SLAB)
	k.prism(Vector3(0, apex + 0.58, 0.05), 0.2, 0.0, 0.5, 4, MeshKit.MAT_TRIM, -1, false, PI * 0.25)
	if statue:
		_statue(k, Vector3(0, 0, back * 0.25))
	k.xf = old


## A hooded figure in stone: robe, shoulders, hood with a dark face.
func _statue(k: MeshKit, at: Vector3) -> void:
	var s := minf(1.0, spring / 2.5)
	k.tint = tint * Color(1.08, 1.08, 1.05)
	k.prism(at, 0.36 * s, 0.42 * s, 0.14, 8, MeshKit.MAT_TRIM, MeshKit.MAT_SLAB)
	k.prism(at + Vector3.UP * 0.14, 0.4 * s, 0.24 * s, 1.45 * s, 7, MeshKit.MAT_SHAFT, -1, false)
	var sh := at + Vector3.UP * (0.14 + 1.45 * s)
	k.prism(sh, 0.27 * s, 0.22 * s, 0.22 * s, 7, MeshKit.MAT_SHAFT, -1, false)
	k.prism(sh + Vector3.UP * 0.22 * s, 0.22 * s, 0.17 * s, 0.22 * s, 7, MeshKit.MAT_SHAFT, -1, false)
	k.prism(sh + Vector3.UP * 0.44 * s, 0.17 * s, 0.0, 0.2 * s, 7, MeshKit.MAT_SHAFT, -1, false)
	k.box(sh + Vector3(0, 0.28 * s, 0.17 * s), Vector3(0.18, 0.2, 0.04) * s, MeshKit.MAT_VOID)
	k.tint = tint


func add_to_ground(g: GridGround) -> void:
	g.add_solid_box(map_point(Vector3.ZERO), Vector2(width * 0.5 + FRAME, depth * 0.5 + 0.05), map_angle())
