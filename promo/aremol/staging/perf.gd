extends "lib.gd"
func _initialize():
	await prep(); DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	var h = map.village().hamlet_center
	for x in [["town noon",0.5,h,34],["town night",0.9,h,34],["islands noon",0.5,Vector2(-15,-32),48],["village noon",0.5,map.village_center(),30]]:
		time(x[1]); view(x[2],30,x[3]); await frames(40)
		var l = []
		for i in 200:
			var t = Time.get_ticks_usec(); await process_frame; l.append((Time.get_ticks_usec()-t)/1000.0)
		l.sort(); print("PERF ", x[0], " median ", snappedf(l[100],0.1), " p95 ", snappedf(l[190],0.1), " draws ", RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME))
	quit()
