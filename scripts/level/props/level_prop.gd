@tool
class_name LevelProp
extends MeshInstance3D
## Base for hand-built levels' props: builds its mesh in code (_build, with
## MeshKit) - live in the editor too, again whenever an export changes - and
## adds its footprint to the level's ground (add_to_ground: solids the player
## rides around, platforms he rides up onto). Place, turn and tune props in
## the scene; the ground follows.


func _ready() -> void:
	add_to_group(&"ground_shape")
	rebuild()


## The mesh (and its material) are made in code: not saved with the scene.
func _validate_property(property: Dictionary) -> void:
	if property.name in [&"mesh", &"material_override"]:
		property.usage &= ~PROPERTY_USAGE_STORAGE


## Call from export setters: rebuilds once, at the end of the frame.
func queue_rebuild() -> void:
	if is_inside_tree() and not has_meta(&"_rebuild_queued"):
		set_meta(&"_rebuild_queued", true)
		rebuild.call_deferred()


func rebuild() -> void:
	remove_meta(&"_rebuild_queued")
	var k := MeshKit.new()
	_build(k)
	mesh = k.commit()
	if material_override == null:
		material_override = _material()


## Override: add the prop's parts to `k` (local space).
func _build(_k: MeshKit) -> void:
	pass


## Override for another material than the stone.
func _material() -> Material:
	return LevelMaterials.stone(LevelMaterials.uses_cutaway(self))


## Override: the prop's footprint on the ground (GridGround).
func add_to_ground(_g: GridGround) -> void:
	pass


## A point in the prop's local space on the map (world x, z).
func map_point(local: Vector3) -> Vector2:
	var p := global_transform * local
	return Vector2(p.x, p.z)


## The prop's turn on the map (for GridGround boxes).
func map_angle() -> float:
	return global_rotation.y


## The heights something standing at the node fills, `h` tall: (lo, hi)
## for GridGround's ranged solids - it stops only those on its own floor,
## not anyone on a gallery above or in a pit below.
func standing(h: float) -> Vector2:
	var y := global_position.y
	return Vector2(y - 0.3, y + h)
