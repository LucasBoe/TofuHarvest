@tool
class_name SteppingStones
extends LevelProp
## A path of flat stepping stones along a line of points (local x, z), set
## into the ground a little crooked. Not solid: the player rides over them.
## `worn`: a trodden trail of bare earth this wide under them, painted by the
## floor they lie on (PavedFloor finds them in group &"stepping_stones").

@export var points: PackedVector2Array = [Vector2(0, 0), Vector2(4, 0)]:
	set(v):
		points = v
		queue_rebuild()
@export var spacing := 0.85:
	set(v):
		spacing = v
		queue_rebuild()
@export var stone_size := 0.6:
	set(v):
		stone_size = v
		queue_rebuild()
@export var stone_seed := 1:
	set(v):
		stone_seed = v
		queue_rebuild()
@export var tint := Color.WHITE:
	set(v):
		tint = v
		queue_rebuild()
## The trail's width (m); 0: none, just the stones in the grass.
@export var worn := 0.0


func _init() -> void:
	add_to_group(&"stepping_stones")


func _build(k: MeshKit) -> void:
	if points.size() < 2 or stone_size <= 0.0:
		return
	var rng := RandomNumberGenerator.new()
	rng.seed = stone_seed
	var left := 0.0
	for i in points.size() - 1:
		var a := points[i]
		var b := points[i + 1]
		var len := a.distance_to(b)
		var d := left
		while d < len:
			var p := a.lerp(b, d / len) + Vector2(rng.randf_range(-0.12, 0.12), rng.randf_range(-0.12, 0.12))
			var s := stone_size * rng.randf_range(0.8, 1.15)
			k.tint = tint * rng.randf_range(0.85, 1.05)
			k.xf = Transform3D(Basis(Vector3.UP, rng.randf() * TAU), Vector3(p.x, 0, p.y))
			k.prism(Vector3(0, -0.04, 0), s * 0.5, s * 0.46, 0.1, rng.randi_range(5, 7), MeshKit.MAT_SLAB, -1, true)
			d += spacing
		left = d - len
	k.xf = Transform3D.IDENTITY
