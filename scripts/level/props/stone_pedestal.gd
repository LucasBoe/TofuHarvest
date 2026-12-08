@tool
class_name StonePedestal
extends LevelProp
## A small stone pedestal: a square plinth, a tapered die and a cornice,
## topped with an urn (or left bare).

@export var size := 1.0:
	set(v):
		size = v
		queue_rebuild()
@export var height := 1.3:
	set(v):
		height = v
		queue_rebuild()
@export var urn := true:
	set(v):
		urn = v
		queue_rebuild()
@export var tint := Color.WHITE:
	set(v):
		tint = v
		queue_rebuild()


func _build(k: MeshKit) -> void:
	k.tint = tint
	var s := size
	k.box(Vector3(0, 0.15, 0), Vector3(s * 1.2, 0.3, s * 1.2), MeshKit.MAT_TRIM, MeshKit.MAT_SLAB)
	k.prism(Vector3(0, 0.3, 0), s * 0.62, s * 0.5, height - 0.55, 4, MeshKit.MAT_BLOCKS, -1, false, PI * 0.25)
	k.box(Vector3(0, height - 0.12, 0), Vector3(s * 1.05, 0.25, s * 1.05), MeshKit.MAT_TRIM, MeshKit.MAT_SLAB)
	if urn:
		var y := height
		k.prism(Vector3(0, y, 0), s * 0.18, s * 0.14, 0.12, 8, MeshKit.MAT_TRIM)
		k.prism(Vector3(0, y + 0.12, 0), s * 0.2, s * 0.38, 0.3, 8, MeshKit.MAT_SHAFT, -1, false)
		k.prism(Vector3(0, y + 0.42, 0), s * 0.38, s * 0.24, 0.24, 8, MeshKit.MAT_SHAFT, -1, false)
		k.prism(Vector3(0, y + 0.66, 0), s * 0.3, s * 0.3, 0.08, 8, MeshKit.MAT_TRIM, MeshKit.MAT_VOID)


func add_to_ground(g: GridGround) -> void:
	var st := standing(height)
	g.add_solid_box(map_point(Vector3.ZERO), Vector2(size * 0.6, size * 0.6), map_angle(), st.x, st.y)
