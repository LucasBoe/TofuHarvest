class_name WorldGround
extends LevelGround
## The procedural world map's ground for the shared player stack: terrain
## height, the player's A* paths around rivers / forests / buildings, slow
## swamp and forest, and the fire's warmth from the heated cells. Reads the
## map's current generator every call, so it stays valid across new maps.

var map: WorldMap


func _init(p_map: WorldMap) -> void:
	map = p_map


func height_at(p: Vector2) -> float:
	return map.generator.surface_at(p)


func walk_path(from: Vector2, to: Vector2) -> PackedVector2Array:
	return map.player_paths.path(from, to) if map.player_paths else PackedVector2Array([to])


func speed_factor(p: Vector2) -> float:
	return map.overlay.walk_factor(p)


func is_warm(p: Vector2) -> bool:
	var gen := map.generator
	return gen.cells[gen.cell_at(p)].heat != WorldHeat.Level.COLD


func extent() -> float:
	return map.extent()


func raycast(origin: Vector3, dir: Vector3) -> Variant:
	return map.raycast_ground(origin, dir)
