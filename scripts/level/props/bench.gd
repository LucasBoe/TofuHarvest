@tool
class_name Bench
extends LevelProp
## A park bench: wooden slats on wrought-iron ends, a backrest. The sitter
## faces local +z. Solid.

@export var length := 1.9:
	set(v):
		length = v
		queue_rebuild()
@export var tint := Color.WHITE:
	set(v):
		tint = v
		queue_rebuild()
@export var stone := false:
	set(v):
		stone = v
		queue_rebuild()


func _build(k: MeshKit) -> void:
	k.tint = tint
	if stone:
		for sx: float in [-1.0, 1.0]:
			var x := sx * (length * 0.5 - 0.32)
			k.box(Vector3(x, 0.23, 0), Vector3(0.35, 0.46, 0.53), MeshKit.MAT_BLOCKS)
			k.box(Vector3(x, 0.07, 0), Vector3(0.46, 0.14, 0.64), MeshKit.MAT_TRIM)
		k.box(Vector3(0, 0.54, 0), Vector3(length, 0.18, 0.68), MeshKit.MAT_TRIM, MeshKit.MAT_SLAB)
		return
	var I := MeshKit.MAT_IRON
	var W := MeshKit.MAT_WOOD
	var hx := length * 0.5 - 0.12
	for sx: float in [-1.0, 1.0]:
		var x := sx * hx
		k.box(Vector3(x, 0.22, 0.2), Vector3(0.08, 0.44, 0.08), I)
		k.box(Vector3(x, 0.5, -0.24), Vector3(0.08, 1.0, 0.08), I)
		k.box(Vector3(x, 0.4, -0.02), Vector3(0.08, 0.06, 0.5), I)
		k.box(Vector3(x, 0.66, 0.0), Vector3(0.09, 0.06, 0.52), I)
		k.box(Vector3(x, 0.55, 0.22), Vector3(0.07, 0.22, 0.07), I)
	for z: float in [-0.13, 0.02, 0.17]:
		k.box(Vector3(0, 0.46, z), Vector3(length, 0.06, 0.13), W)
	for y: float in [0.64, 0.84]:
		k.box(Vector3(0, y, -0.26), Vector3(length, 0.13, 0.05), W)


func add_to_ground(g: GridGround) -> void:
	g.add_solid_box(map_point(Vector3.ZERO), Vector2(length * 0.5, 0.32), map_angle())
