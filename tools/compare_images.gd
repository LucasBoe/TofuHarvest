extends SceneTree
## Pixel-diff of PNGs against the first one; writes <name>_diff.png (magenta = changed).
##   godot --headless --path . --script res://tools/compare_images.gd -- a.png b.png ...
func _init() -> void:
	var a := OS.get_cmdline_user_args()
	var base := Image.load_from_file(a[0])
	for i in range(1, a.size()):
		var other := Image.load_from_file(a[i])
		var diff := 0
		var vis := base.duplicate() as Image
		for y in base.get_height():
			for x in base.get_width():
				if not base.get_pixel(x, y).is_equal_approx(other.get_pixel(x, y)):
					diff += 1
					vis.set_pixel(x, y, Color(1, 0, 1))
				else:
					vis.set_pixel(x, y, base.get_pixel(x, y).darkened(0.5))
		vis.resize(vis.get_width() * 4, vis.get_height() * 4, Image.INTERPOLATE_NEAREST)
		vis.save_png(a[i].get_basename() + "_diff.png")
		print("CMP %s vs %s: %d / %d pixels differ (%.2f%%)" % [a[0].get_file(), a[i].get_file(), diff, base.get_width() * base.get_height(), 100.0 * diff / (base.get_width() * base.get_height())])
	quit()
