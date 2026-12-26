extends "lib.gd"
const ISLE := preload("res://scripts/levels/aremol/pirate_island.gd")
const THINGS := preload("res://scripts/levels/aremol/pirate_things.gd")
var each := []
func film(secs, cam):
	var name = arg("clip"); var n = int(secs*30); var dir = out+"/clip/"+name
	DirAccess.make_dir_recursive_absolute(dir)
	for f in DirAccess.get_files_at(dir): DirAccess.remove_absolute(dir+"/"+f)
	for q in n:
		var t = float(q)/n; cam.call(t)
		for e in each: e.call(q/30.0)
		await process_frame
		RenderingServer.force_draw(false)
		root.get_texture().get_image().save_png("%s/%04d.png" % [dir, q])
	print("FILM ", name, " ", n)
func soft(t): return t*t*(3.0-2.0*t)
func pirates():
	for i in 200:
		for n in map.find_children("*", "Node3D", true, false):
			if n.get_script() and n.get_script().resource_path.ends_with("aremol/pirates.gd") and n.band: return n
		await process_frame
	print("INFO no pirates")
func pirate_boat(p, d):
	var b = boat(&"big", p, d)
	for i in b.node.mesh.get_surface_count(): b.node.set_surface_override_material(i, ISLE.tarred()[i])
	var k = THINGS.new(7); k.rig()
	var rig2 = MeshInstance3D.new(); rig2.mesh = k.b.commit(ISLE._material()); b.node.add_child(rig2)
	boat_lamp(b, 5.0, 10.0); return b
func bars():
	for o in (await pirates()).band.men: o.bar.layers = 0
	for s in sp._men: if s.bar: s.bar.layers = 0
