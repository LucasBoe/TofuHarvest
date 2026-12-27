class_name LandGround
extends LevelGround
## The generated land's ground (Land) for the shared player stack: terrain
## height, the player's A* paths around rivers / forests / buildings, slow
## swamp and forest, and the fire's warmth from the heated cells. Reads the
## map's current generator every call, so it stays valid across new maps.

var map: Land


func _init(p_map: Land) -> void:
	map = p_map


func height_at(p: Vector2) -> float:
	return map.generator.walk_at(p) # (on a footbridge's boards, not the river bed)


func walk_path(from: Vector2, to: Vector2) -> PackedVector2Array:
	return map.player_paths.path(from, to) if map.player_paths else PackedVector2Array([to])


## The lord rides by what he knows: land never seen is open ground to him
## till he sees it (Land.lord_paths).
func ride_path(from: Vector2, to: Vector2) -> PackedVector2Array:
	return map.lord_paths.path(from, to) if map.lord_paths else walk_path(from, to)


func knowledge() -> int:
	return map.lord_paths.revision if map.lord_paths else 0


func learned_on(here: Vector2, path: PackedVector2Array, i: int, since: int) -> bool:
	return map.lord_paths.learned_on(here, path, i, since) if map.lord_paths else false


func speed_factor(p: Vector2) -> float:
	return map.overlay.walk_factor(p)


func is_warm(p: Vector2) -> bool:
	var gen := map.generator
	return gen.cells[gen.cell_at(p)].heat != FireHeat.Level.COLD


func is_built(p: Vector2) -> bool:
	return map.generator.on_deck(p)


func extent() -> float:
	return map.extent()


func raycast(origin: Vector3, dir: Vector3) -> Variant:
	return map.raycast_ground(origin, dir)
