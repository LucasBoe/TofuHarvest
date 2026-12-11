@tool
class_name GothicWindow
extends LevelProp
## A tall pointed window set into a wall face: leaded glass lit warm from
## within (glows, level_stone's glass), a moulded frame, a sill. Faces local
## +z; place it on the wall's face. Not solid (it sits in the wall).

@export var width := 1.3:
	set(v):
		width = v
		queue_rebuild()
## Where the arch springs, above the sill.
@export var spring := 2.2:
	set(v):
		spring = v
		queue_rebuild()
@export var sill_height := 2.0:
	set(v):
		sill_height = v
		queue_rebuild()
## Lit from within (warm glow), else a dark room: the panes catch the sky.
@export var lit := true:
	set(v):
		lit = v
		queue_rebuild()
@export var tint := Color.WHITE:
	set(v):
		tint = v
		queue_rebuild()

const FRAME := 0.2


## The glass, sill to apex, in this window's local x / y (WallIvy keeps its
## leaves off it).
func glass_rect() -> Rect2:
	return Rect2(-width * 0.5, sill_height, width, spring + width * sin(PI / 3.0))


func _build(k: MeshKit) -> void:
	k.tint = tint
	var apex := spring + width * sin(PI / 3.0)
	var ow := width + FRAME * 2.0
	var old := k.xf
	k.xf = old * Transform3D(Basis(), Vector3(0, sill_height, 0))
	k.extrude(GothicPortal.framed(ow, apex + 0.3, width, spring), -0.05, 0.22, MeshKit.MAT_TRIM, MeshKit.MAT_TRIM, false)
	var glass := PackedVector2Array([Vector2(-width * 0.5, 0)])
	glass.append_array(GothicPortal.arch(width, spring))
	glass.append(Vector2(width * 0.5, 0))
	k.tint = Color(1, 1, 1) if lit else Color(0, 0, 1)
	k.extrude(glass, 0.06, 0.06, MeshKit.MAT_GLASS, -1, false)
	k.tint = tint
	k.xf = old
	k.box(Vector3(0, sill_height - 0.09, 0.14), Vector3(ow + 0.3, 0.18, 0.38), MeshKit.MAT_TRIM, MeshKit.MAT_SLAB)
	k.box(Vector3(0, sill_height + apex + 0.38, 0.12), Vector3(ow + 0.2, 0.16, 0.3), MeshKit.MAT_TRIM, MeshKit.MAT_SLAB)
