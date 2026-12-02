extends SceneTree
## Generates worlds with extreme settings and checks invariants.
##   godot --headless --path . --script res://tools/stress.gd
func _init() -> void:
	var cases := [
		{},
		{"world_seed": 1337, "cell_size": 6.0, "map_radius": 13.0},
		{"seed_pattern": 0, "jitter": 0.0},
		{"seed_pattern": 0, "jitter": 1.0, "relax_iterations": 0, "area_equalize_iterations": 0},
		{"edge_noise": 0.3, "edge_subdivisions": 8},
		{"edge_noise": 0.0, "edge_subdivisions": 1},
		{"corner_radius": 3.0, "grid_line_width": 1.0},
		{"corner_radius": 0.0, "grid_line_width": 0.02},
		{"river_count": 8, "river_width": 6.0, "river_meander": 2.0},
		{"river_count": 0},
		{"map_radius": 4.0, "rim_width": 0.0, "crater_radius": 0.0},
		{"terrain_amplitude": 10.0, "water_level": 4.0, "rim_height": 0.0},
		{"cell_size": 2.0, "map_radius": 10.0},
		{"cell_size": 14.0, "map_radius": 30.0},
	]
	var ok := true
	for sd in [7, 99]:
		for cs in cases:
			var s := WorldGenSettings.new()
			s.world_seed = sd
			for k in cs:
				s.set(k, cs[k])
			var gen := WorldGenerator.new()
			var cells := gen.generate(s)
			var st := gen.area_stats()
			var asym := 0
			var bad := 0
			for c in cells:
				if not c.playable:
					continue
				if c.outline.size() < 3 or WorldGenerator.polygon_area(c.outline) <= 0.0 \
						or c.outline_labels.size() != c.outline.size():
					bad += 1
				for n in c.neighbors:
					if not cells[n].neighbors.has(c.id):
						asym += 1
			# Rivers must be continuous (no jumps) and flow downhill (surface).
			var broken := 0
			for r in gen.river_paths.size():
				var path := gen.river_paths[r]
				var surf := gen.river_surface[r]
				for k in path.size() - 1:
					if path[k].distance_to(path[k + 1]) > 1.0 or surf[k + 1] > surf[k] + 1e-4:
						broken += 1
			# Grid: every playable cell has a rounded shape inside its border.
			var miss := 0
			for c in cells:
				if c.playable:
					var shape := WorldGridOverlay.rounded_shape(c.outline, s.grid_line_width * 0.5, s.corner_radius)
					if shape.size() < 3 or WorldGenerator.polygon_area(shape) <= 0.0 \
							or WorldGenerator.polygon_area(shape) >= WorldGenerator.polygon_area(c.outline):
						miss += 1
			# Roads: a path exists between two far-apart nodes.
			var a := gen.nearest_road_node(Vector2(-s.cell_size * 3, 0), INF)
			var b := gen.nearest_road_node(Vector2(s.cell_size * 3, s.cell_size), INF)
			var route := gen.road_path(a, b)
			var terrain := WorldTerrainBuilder.new(gen).build_terrain()
			var line := "seed %d %s -> cells %d cv %.3f [%.2f..%.2f] | rivers %d broken %d | grid miss %d | road edges %d route %d | asym %d bad %d | tris %d" % [
				sd, cs, st.get("count", 0), st.get("cv", 0), st.get("min_ratio", 0), st.get("max_ratio", 0),
				gen.river_paths.size(), broken, miss, gen.road_edge_a.size(), route.size(), asym, bad,
				terrain.surface_get_array_index_len(0) / 3]
			if asym > 0 or bad > 0 or broken > 0 or miss > 0 or st.is_empty() or route.is_empty():
				ok = false
				line = "FAIL " + line
			print(line)
	print("ALL OK" if ok else "FAILURES")
	quit()
