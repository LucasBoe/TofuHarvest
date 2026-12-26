extends SceneTree
func _initialize():
	for m in ["chapter_1","splintered_bog"]:
		var t = Time.get_ticks_msec(); change_scene_to_file("res://scenes/levels/%s.tscn" % m)
		for i in 30: await process_frame
		print("OK ", m, " ", current_scene != null, " ", Time.get_ticks_msec()-t)
	quit()
