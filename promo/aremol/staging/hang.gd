extends "lib.gd"
func _initialize():
	await prep()
	print("PREP ", Time.get_ticks_msec())
	time(0.5); view(map.village().hamlet_center, 30, 34)
	for i in 40:
		var t = Time.get_ticks_msec(); await process_frame
		print("F ", i, " ", Time.get_ticks_msec()-t)
	quit()
