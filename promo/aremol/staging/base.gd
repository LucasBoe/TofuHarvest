extends SceneTree
var lvl; var map; var rig; var out := ""
func arg(k, d=""):
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--"+k+"="): return a.substr(k.length()+3)
	return d
func frames(n):
	for i in n: await process_frame
func start():
	change_scene_to_file("res://scenes/levels/aremol.tscn")
	await process_frame
	await frames(40)
	lvl = current_scene; map = lvl.map; rig = lvl.rig; out = arg("out")
	hide_ui()
func hide_ui():
	lvl.ui.visible = false; lvl.hud.visible = false
	for c in lvl.find_children("*", "CanvasLayer", true, false):
		if c.name in ["FocusMarker"] : c.visible = false
	Input.warp_mouse(Vector2(960,540))
	Input.mouse_mode = Input.MOUSE_MODE_HIDDEN
func time(t):
	lvl.day_night.time_of_day = t; lvl.day_night.paused = true; lvl.day_night._apply()
func view(p, yaw, z):
	rig.set_view(Vector3(p.x,0,p.y), deg_to_rad(yaw), z)
func shot(name, wait=25):
	await frames(wait)
	RenderingServer.force_draw(false)
	root.get_texture().get_image().save_png(out+"/"+name+".png")
	print("SHOT ", name)
func deck_c(d):
	var c := Vector2.ZERO
	for q in d.poly: c += q
	return c / d.poly.size()
