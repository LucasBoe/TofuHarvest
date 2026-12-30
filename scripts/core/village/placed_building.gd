class_name PlacedBuilding
extends RefCounted
## One placed building: its own selectable object, standing in (and sharing
## the base location of) a cell. Picked by a ray against its model's box.

## Key into Buildings.DEFS ("hut", "clan_hall", ...) or "fire".
var def_id := ""
var cell_id := -1
## Whose it is (Settlement.id; 0: the home village).
var town := 0
var node: Node3D
## Box to pick against, in `node`'s local space.
var local_box := AABB()
## Ground footprint (map space).
var footprint := PackedVector2Array()
## Beasts can't harm it (BuildingDamage): the old tower.
var unbreakable := false
## What it was upgraded to (Buildings.UPGRADES; "": as built).
var upgrade := ""
## Beds in it, if not as many as its kind has (Villagers.beds_in; -1: those).
var own_beds := -1


func _init(p_def: String, p_cell: int, p_node: Node3D, box: AABB, p_footprint: PackedVector2Array) -> void:
	def_id = p_def
	cell_id = p_cell
	node = p_node
	if p_def in ["storage", "food_storage"] and box.position.y < 0.0:
		# (Not the posts' ends in the ground, BuildingGen.DECK_LEGS: a click
		# before it would hit them.)
		box = AABB(Vector3(box.position.x, 0.0, box.position.z), Vector3(box.size.x, box.end.y, box.size.z))
	elif p_def == "charcoal":
		# (The whole yard with the stacks in its rings: its own model is little
		# more than the barrel.)
		box = AABB(Vector3(-0.92, 0.0, -0.86), Vector3(1.84, 0.85, 1.66))
	local_box = box
	footprint = p_footprint


func display_name() -> String:
	if upgrade != "":
		return Buildings.UPGRADES[def_id].name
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

