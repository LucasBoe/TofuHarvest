extends SceneTree
## Prints river sources and mouths (for framing screenshots).
func _init() -> void:
	var gen := WorldGenerator.new()
	gen.generate(WorldGenSettings.new())
	for p in gen.river_paths:
		print("river from ", p[0], " to ", p[p.size() - 1])
	quit()
