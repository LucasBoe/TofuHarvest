class_name WorldBuilding
extends RefCounted
## One placed building: its own selectable object, standing in (and sharing
## the base location of) a cell. Picked by a ray against its model's box.

## Key into Buildings.DEFS ("cottage", "lords_hall", ...) or "fire".
var def_id := ""
var cell_id := -1
var node: Node3D
## Box to pick against, in `node`'s local space.
var local_box := AABB()
## Ground footprint (map space).
var footprint := PackedVector2Array()


func _init(p_def: String, p_cell: int, p_node: Node3D, box: AABB, p_footprint: PackedVector2Array) -> void:
	def_id = p_def
	cell_id = p_cell
	node = p_node
	local_box = box
	footprint = p_footprint


func display_name() -> String:
	return "Central Fire" if def_id == "fire" else Buildings.building_name(def_id)


## Distance along the ray to the box, or -1 if it misses.
func ray_distance(origin: Vector3, dir: Vector3) -> float:
	if not is_instance_valid(node):
		return -1.0
	var inv := node.global_transform.affine_inverse()
	var o := inv * origin
	var d := inv.basis * dir
	var hit: Variant = local_box.intersects_ray(o, d)
	if hit == null:
		return -1.0
	return origin.distance_to(node.global_transform * (hit as Vector3))

