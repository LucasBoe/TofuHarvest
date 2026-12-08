@tool
class_name StoneBlocks
extends LevelProp
## A few fallen cut-stone blocks and rough boulders, half sunk into the
## ground, scattered around the node. Each one blocks the player.

@export var stone_seed := 1:
	set(v):
		stone_seed = v
		queue_rebuild()
@export_range(1, 8) var count := 3:
	set(v):
		count = v
		queue_rebuild()
## How far they scatter from the node.
@export var spread := 1.0:
	set(v):
		spread = v
		queue_rebuild()
@export var block_size := 0.9:
	set(v):
		block_size = v
		queue_rebuild()
## 0 = all cut blocks .. 1 = all boulders.
@export_range(0.0, 1.0) var boulders := 0.4:
	set(v):
		boulders = v
		queue_rebuild()
@export var tint := Color.WHITE:
	set(v):
		tint = v
		queue_rebuild()


## [position (local), size, turn, is_boulder] for each stone.
func _stones() -> Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = stone_seed
	var out := []
	for i in count:
		var a := TAU * float(i) / count + rng.randf_range(-0.6, 0.6)
		var d := spread * (0.0 if i == 0 else rng.randf_range(0.5, 1.0))
		var s := block_size * rng.randf_range(0.55, 1.1) * (1.0 if i == 0 else 0.8)
		var size := Vector3(s * rng.randf_range(1.0, 1.6), s * rng.randf_range(0.55, 0.9), s)
		out.append([Vector3(cos(a) * d, 0, sin(a) * d), size, rng.randf() * TAU, rng.randf() < boulders])
	return out


func _build(k: MeshKit) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = stone_seed + 99
	for st: Array in _stones():
		var at: Vector3 = st[0]
		var size: Vector3 = st[1]
		k.tint = tint * (0.9 + rng.randf() * 0.15)
		var tilt := Basis(Vector3.RIGHT, rng.randf_range(-0.12, 0.12)) * Basis(Vector3.BACK, rng.randf_range(-0.12, 0.12))
		k.xf = Transform3D(Basis(Vector3.UP, st[2]) * tilt, at + Vector3.DOWN * size.y * 0.15)
		if st[3]:
			var r := size.x * 0.5
			k.prism(Vector3.ZERO, r, r * 0.85, size.y * 0.55, 7, MeshKit.MAT_ROUGH, -1, false)
			k.prism(Vector3.UP * size.y * 0.55, r * 0.85, r * 0.4, size.y * 0.4, 7, MeshKit.MAT_ROUGH, -1, true, 0.3)
		else:
			k.box(Vector3(0, size.y * 0.5, 0), size, MeshKit.MAT_BLOCKS, MeshKit.MAT_ROUGH)
	k.xf = Transform3D.IDENTITY


func add_to_ground(g: GridGround) -> void:
	for st: Array in _stones():
		var size: Vector3 = st[1]
		g.add_solid_circle(map_point(st[0]), maxf(size.x, size.z) * 0.5)
