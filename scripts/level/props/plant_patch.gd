@tool
class_name PlantPatch
extends MultiMeshInstance3D
## A patch of garden plants (lavender, grasses, weeds, bushes): pixel-art
## sprites from a strip atlas (16 px cells, sprites/level/plants.png)
## scattered over an oval or a box, one draw call for the lot
## (plant_sprite.gdshader). Not solid - the player rides through.

const ART := preload("res://sprites/level/plants.png")
const SHADER := preload("res://shaders/plant_sprite.gdshader")
const CELL_PX := 16

## Atlas cells: lavender, olive grass, green grass, weed, autumn bush, dry
## grass, reeds, cattails, fern.
enum Kind { LAVENDER, OLIVE, GREEN, WEED, BUSH, DRY, REEDS, CATTAIL, FERN }

## The patch's extent (x, z), around the node.
@export var size := Vector2(3, 2):
	set(v):
		size = v
		_queue()
@export var oval := true:
	set(v):
		oval = v
		_queue()
@export_range(1, 200) var count := 20:
	set(v):
		count = v
		_queue()
## Which cells, picked at random (repeat one to weight it).
@export var kinds: PackedInt32Array = [0]:
	set(v):
		kinds = v
		_queue()
@export var plant_seed := 1:
	set(v):
		plant_seed = v
		_queue()


func _ready() -> void:
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	rebuild()


func _validate_property(property: Dictionary) -> void:
	if property.name in [&"multimesh", &"material_override"]:
		property.usage &= ~PROPERTY_USAGE_STORAGE


func _queue() -> void:
	if is_inside_tree() and not has_meta(&"_rebuild_queued"):
		set_meta(&"_rebuild_queued", true)
		rebuild.call_deferred()


func rebuild() -> void:
	remove_meta(&"_rebuild_queued")
	var texel := CameraController.SPRITE_PIXEL
	var q := QuadMesh.new()
	q.size = Vector2.ONE * CELL_PX * texel
	q.center_offset = Vector3(0, CELL_PX * texel * 0.5, 0)
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.mesh = q
	mm.instance_count = count
	var rng := RandomNumberGenerator.new()
	rng.seed = plant_seed
	var cells := ART.get_width() / CELL_PX
	var placed: Array[Vector2] = []
	for i in count:
		var p := Vector2.ZERO
		# Spread out a little: best of a few tries.
		var best := -1.0
		for t in 6:
			var c := Vector2(rng.randf_range(-0.5, 0.5), rng.randf_range(-0.5, 0.5))
			if oval:
				var a := rng.randf() * TAU
				c = Vector2(cos(a), sin(a)) * sqrt(rng.randf()) * 0.5
			c *= size
			var d := INF
			for o in placed:
				d = minf(d, o.distance_squared_to(c))
			if d > best:
				best = d
				p = c
		placed.append(p)
		mm.set_instance_transform(i, Transform3D(Basis(), Vector3(p.x, 0, p.y)))
		var kind := kinds[rng.randi() % kinds.size()] if kinds.size() > 0 else 0
		mm.set_instance_custom_data(i, Color(clampi(kind, 0, cells - 1), rng.randf(), rng.randf(), 0))
	multimesh = mm
	var m := ShaderMaterial.new()
	m.shader = SHADER
	m.set_shader_parameter("atlas", ART)
	m.set_shader_parameter("cells", float(cells))
	m.set_shader_parameter("cell_px", float(CELL_PX))
	m.set_shader_parameter("texel", texel)
	material_override = m
