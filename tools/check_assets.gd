extends SceneTree
## Loads every asset under res://meshes and res://materials and reports problems.
##   godot --headless --path . --script res://tools/check_assets.gd
var ok := 0
var bad := 0

func _init() -> void:
	_walk("res://meshes")
	_walk("res://materials")
	print("ASSETS ok %d  failed %d" % [ok, bad])
	quit()

func _walk(dir: String) -> void:
	for d in DirAccess.get_directories_at(dir):
		_walk(dir + "/" + d)
	for f in DirAccess.get_files_at(dir):
		var ext := f.get_extension()
		if ext not in ["glb", "obj", "png", "jpg", "tscn", "tres"]:
			continue
		var path := dir + "/" + f
		var res := load(path)
		if res == null:
			bad += 1
			print("FAIL load ", path)
			continue
		if res is PackedScene:
			var inst: Node = (res as PackedScene).instantiate()
			if inst == null:
				bad += 1
				print("FAIL instantiate ", path)
				continue
			var meshes := inst.find_children("*", "MeshInstance3D", true, false)
			if inst is MeshInstance3D:
				meshes.append(inst)
			var missing_mesh := 0
			for m: MeshInstance3D in meshes:
				if m.mesh == null:
					missing_mesh += 1
			if meshes.is_empty() or missing_mesh > 0:
				bad += 1
				print("FAIL meshes ", path, " count=", meshes.size(), " empty=", missing_mesh)
				inst.free()
				continue
			inst.free()
		ok += 1
