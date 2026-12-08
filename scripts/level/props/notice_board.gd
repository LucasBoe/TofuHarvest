@tool
class_name NoticeBoard
extends LevelProp
## A notice board on two posts under a little roof, papers pinned all over
## it. Faces local +z. Solid.

@export var width := 1.7:
	set(v):
		width = v
		queue_rebuild()
@export var board_seed := 1:
	set(v):
		board_seed = v
		queue_rebuild()
@export var tint := Color.WHITE:
	set(v):
		tint = v
		queue_rebuild()


func _build(k: MeshKit) -> void:
	k.tint = tint
	var W := MeshKit.MAT_WOOD
	var hw := width * 0.5
	for sx: float in [-1.0, 1.0]:
		k.box(Vector3(sx * (hw - 0.06), 1.1, 0), Vector3(0.14, 2.2, 0.14), W)
	k.box(Vector3(0, 1.45, 0.02), Vector3(width - 0.1, 1.0, 0.07), W)
	k.box(Vector3(0, 0.92, 0.04), Vector3(width, 0.08, 0.12), W)
	k.box(Vector3(0, 1.98, 0.04), Vector3(width, 0.08, 0.12), W)
	# The roof: two boards meeting over the top.
	var n1 := Vector3(0, 0.8, 0.6).normalized()
	var n2 := Vector3(0, 0.8, -0.6).normalized()
	var y0 := 2.08
	var r := hw + 0.18
	k.quad(Vector3(-r, y0, 0.32), Vector3(r, y0, 0.32), Vector3(r, y0 + 0.3, 0), Vector3(-r, y0 + 0.3, 0),
		Vector2(-r, 0.4), Vector2(r, 0.4), Vector2(r, 0), Vector2(-r, 0), n1, MeshKit.MAT_SLATE)
	k.quad(Vector3(r, y0, -0.32), Vector3(-r, y0, -0.32), Vector3(-r, y0 + 0.3, 0), Vector3(r, y0 + 0.3, 0),
		Vector2(r, 0.4), Vector2(-r, 0.4), Vector2(-r, 0), Vector2(r, 0), n2, MeshKit.MAT_SLATE)
	# Papers, some yellowed, each with a pin.
	var rng := RandomNumberGenerator.new()
	rng.seed = board_seed
	for i in 7:
		var pw := rng.randf_range(0.22, 0.36)
		var ph := rng.randf_range(0.26, 0.4)
		var p := Vector3(rng.randf_range(-hw + 0.25, hw - 0.25), rng.randf_range(1.2, 1.72), 0.065 + i * 0.004)
		var c := rng.randf_range(0.0, 1.0)
		k.tint = Color(0.92, 0.9, 0.82).lerp(Color(0.8, 0.7, 0.5), c)
		k.box(p, Vector3(pw, ph, 0.01), MeshKit.MAT_CLOTH)
		k.tint = Color(0.6, 0.1, 0.08) if rng.randf() < 0.5 else Color(0.2, 0.2, 0.22)
		k.box(p + Vector3(0, ph * 0.5 - 0.05, 0.01), Vector3(0.05, 0.05, 0.02), MeshKit.MAT_CLOTH)
	k.tint = tint


func add_to_ground(g: GridGround) -> void:
	g.add_solid_box(map_point(Vector3.ZERO), Vector2(width * 0.5, 0.2), map_angle())
