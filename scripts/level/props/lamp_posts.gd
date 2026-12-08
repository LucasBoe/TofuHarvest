@tool
class_name LampPosts
extends LevelProp
## Wrought-iron lamp posts with glowing lanterns at `points` (local x, z),
## all in one mesh. With `wall` they are lanterns on brackets instead,
## sticking out of a wall face along local +z: `points` then give x and the
## bracket's height. The posts are solid; the light is the lanterns' glow
## (add an OmniLight3D beside the odd one for a pool of light).

@export var points: PackedVector2Array = [Vector2.ZERO]:
	set(v):
		points = v
		queue_rebuild()
@export var height := 3.4:
	set(v):
		height = v
		queue_rebuild()
@export var wall := false:
	set(v):
		wall = v
		queue_rebuild()
@export var tint := Color.WHITE:
	set(v):
		tint = v
		queue_rebuild()


func _build(k: MeshKit) -> void:
	for p in points:
		k.tint = tint
		if wall:
			_bracket(k, Vector3(p.x, p.y, 0))
		else:
			_post(k, Vector3(p.x, 0, p.y))


func _post(k: MeshKit, at: Vector3) -> void:
	var I := MeshKit.MAT_IRON
	k.prism(at, 0.24, 0.17, 0.4, 6, I)
	k.prism(at + Vector3.UP * 0.4, 0.075, 0.075, height - 1.0, 6, I, -1, false)
	k.prism(at + Vector3.UP * 1.2, 0.12, 0.12, 0.1, 6, I)
	k.prism(at + Vector3.UP * (height - 0.62), 0.11, 0.16, 0.08, 6, I)
	_lantern(k, at + Vector3.UP * (height - 0.54))


func _bracket(k: MeshKit, at: Vector3) -> void:
	var I := MeshKit.MAT_IRON
	k.box(at + Vector3(0, 0, 0.02), Vector3(0.22, 0.32, 0.06), I)
	k.box(at + Vector3(0, 0.08, 0.3), Vector3(0.07, 0.07, 0.58), I)
	k.box(at + Vector3(0, -0.06, 0.16), Vector3(0.06, 0.24, 0.06), I)
	k.box(at + Vector3(0, -0.03, 0.56), Vector3(0.05, 0.12, 0.05), I)
	_lantern(k, at + Vector3(0, -0.62, 0.56))


## A four-sided lantern standing on `base`: glass glowing plain (no lead),
## an iron cap and finial.
func _lantern(k: MeshKit, base: Vector3) -> void:
	var I := MeshKit.MAT_IRON
	var q := PI * 0.25
	k.prism(base, 0.13, 0.2, 0.08, 4, I, -1, true, q)
	var t := k.tint
	k.tint = Color(1, 0, 0) # lit, plain glass
	k.prism(base + Vector3.UP * 0.08, 0.17, 0.21, 0.38, 4, MeshKit.MAT_GLASS, -1, false, q)
	k.tint = t
	k.prism(base + Vector3.UP * 0.46, 0.29, 0.0, 0.26, 4, I, -1, false, q)
	k.prism(base + Vector3.UP * 0.7, 0.05, 0.05, 0.12, 4, I, -1, true, q)


func add_to_ground(g: GridGround) -> void:
	if wall:
		return
	for p in points:
		g.add_solid_circle(map_point(Vector3(p.x, 0, p.y)), 0.28)
