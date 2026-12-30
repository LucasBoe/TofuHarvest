extends Node
## Test: how near the nests lie to the ways from the homes to the neutral places.
##   as mp_craft_maps.gd; "CN <players> <seed> [nearest nest to each home's ways, m]".

var _on := false


func _process(_d: float) -> void:
	var l := get_tree().current_scene as Chapter1
	if _on or l == null or l.map == null or l.spots == null:
		return
	_on = true
	get_tree().paused = true
	process_mode = PROCESS_MODE_ALWAYS
	var args := Level.user_args()
	var map := l.map
	var s := map.settings
	s.craft_villages = true
	var n := int(args.get("cm-players", "2"))
	s.player_starts = n
	s.map_radius = MultiplayerLevel.RADIUS[n]
	var ab: PackedStringArray = args.get("cm-seeds", "0-9").split("-")
	for sd in range(int(ab[0]), int(ab[-1]) + 1):
		s.world_seed = sd
		map.regenerate()
		await get_tree().process_frame
		var v := map.village()
		var all := []
		for st: Dictionary in v.starts:
			var row := []
			for id in Array(v.craft_ids) + Array(v.camp_ids):
				var way := map.player_paths.path(st.spawn, map.player_paths.walkable_position(map.generator.cells[id].centroid))
				var least := INF
				for nest in map.nests().list():
					for k in way.size() - 1:
						least = minf(least, Geometry2D.get_closest_point_to_segment(nest.pos, way[k], way[k + 1]).distance_to(nest.pos))
				row.append(snappedf(least, 0.1))
			all.append(row)
		print("CN %d %d %s nests %d" % [n, sd, all, map.nests().list().size()])
	print("CN done")
	get_tree().quit()
