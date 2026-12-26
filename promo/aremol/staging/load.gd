extends SceneTree
func _initialize():
	var a := 0.0
	for s in OS.get_cmdline_user_args():
		if s.begins_with("--rag="): a = float(s.substr(6))
	var sc = load("res://scenes/levels/aremol.tscn").instantiate()
	sc.get_node("Land").settings.lake_ragged = a
	var t := Time.get_ticks_msec()
	root.add_child(sc)
	print("ADDED ", a, " ", Time.get_ticks_msec() - t)
	for i in 5: await process_frame
	print("LOADED ", a, " ", Time.get_ticks_msec() - t)
	quit()
