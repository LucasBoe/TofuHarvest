class_name RamChips
extends Node3D
## What flies off a wall or a house as a battering ram lands on it (Rams):
## slivers of wood, wisps of thatch. They tumble, lie about for a while and
## sink into the ground.

const WOOD: Array[String] = ["5e4128", "6e4c30", "85603c", "4a3222"]
const REED: Array[String] = ["8a7a4e", "a08c5a", "6e5c38", "5e4128"]
const SLIME: Array[String] = ["6b9e33", "557d2a", "86b34a", "5e4128"]
const MOST := 60
## Seconds they lie, and take to sink.
const LIE := 6.0
const SINK := 1.5

class Chip:
	var node: MeshInstance3D
	var v := Vector3.ZERO
	var spin := Vector3.ZERO
	var floor_y := 0.0
	var t := 0.0
	var lies := false

var ground: Callable
var _chips: Array[Chip] = []
static var _mats := {}
static var _box: BoxMesh


## `n` pieces off `at` (world), thrown along map direction `dir` at about
## `speed`, up to `spread` to either side of `at` to begin with.
func burst(at: Vector3, dir: Vector2, n: int, colors: Array[String], speed := 2.0, spread := 0.3) -> void:
	if _box == null:
		_box = BoxMesh.new()
		_box.size = Vector3.ONE
	for i in n:
		if _chips.size() >= MOST:
			_chips.pop_front().node.queue_free()
		var c := Chip.new()
		c.node = MeshInstance3D.new()
		c.node.mesh = _box
		c.node.material_override = _mat(colors[randi() % colors.size()])
		c.node.scale = Vector3(randf_range(0.12, 0.34), 0.05, randf_range(0.05, 0.08))
		var side := dir.orthogonal() * randf_range(-spread, spread)
		c.node.position = at + Vector3(side.x, randf_range(-0.15, 0.25), side.y)
		c.node.rotation = Vector3(0.0, randf() * TAU, randf_range(-1.0, 1.0))
		var way := dir.rotated(randf_range(-0.9, 0.9)) * speed * randf_range(0.3, 1.0)
		c.v = Vector3(way.x, randf_range(0.6, 2.2), way.y)
		c.spin = Vector3(randf_range(-6, 6), randf_range(-4, 4), randf_range(-9, 9))
		add_child(c.node)
		_chips.append(c)


static func _mat(hex: String) -> StandardMaterial3D:
	if not _mats.has(hex):
		var m := StandardMaterial3D.new()
		m.albedo_color = Color(hex)
		m.roughness = 1.0
		m.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
		_mats[hex] = m
	return _mats[hex]


func clear() -> void:
	for c in _chips:
		c.node.queue_free()
	_chips.clear()


func _process(delta: float) -> void:
	for i in range(_chips.size() - 1, -1, -1):
		var c := _chips[i]
		c.t += delta
		if not c.lies:
			c.v.y -= 9.0 * delta
			c.node.position += c.v * delta
			c.node.rotation += c.spin * delta
			var y := float(ground.call(Vector2(c.node.position.x, c.node.position.z))) + 0.03
			if c.node.position.y <= y and c.v.y < 0.0:
				c.lies = true
				c.t = 0.0
				c.node.position.y = y
				c.node.rotation = Vector3(0.0, c.node.rotation.y, 0.0)
		elif c.t > LIE:
			c.node.position.y -= delta * 0.08 / SINK
			if c.t > LIE + SINK:
				c.node.queue_free()
				_chips.remove_at(i)
