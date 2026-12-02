extends SceneTree
## Renders all card-tree variants side by side, at their in-game size and
## tint, in a pure side view and from the game's camera angle - to judge the
## tree shapes against real trees.
##   godot --path . --script res://tools/tree_preview.gd -- --out=/path/prefix [--only=fir|leaf]
## Writes <prefix>_side.png and <prefix>_game.png.

const W := 1600
const H := 700


func _initialize() -> void:
	var out := "user://tree_preview"
	var only := ""
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out = a.trim_prefix("--out=")
		elif a.begins_with("--only="):
			only = a.trim_prefix("--only=")
	root.size = Vector2i(W, H)
	# The project may keep its own window size: frame for the real one.
	var aspect := float(root.size.y) / float(root.size.x)
	var world := Node3D.new()
	root.add_child(world)
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.62, 0.66, 0.62)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.48, 0.54, 0.6)
	env.ambient_light_energy = 0.42
	var we := WorldEnvironment.new()
	we.environment = env
	world.add_child(we)
	var sun := DirectionalLight3D.new()
	sun.light_energy = 1.4
	sun.light_color = Color(1.0, 0.84, 0.62)
	sun.shadow_enabled = true
	sun.rotation_degrees = Vector3(-40, -45, 0) # from the front left, like midday in game
	world.add_child(sun)
	# Ground strip.
	var ground := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(400, 60)
	ground.mesh = pm
	var gm := StandardMaterial3D.new()
	gm.albedo_color = Color(0.36, 0.38, 0.2)
	ground.material_override = gm
	world.add_child(ground)

	var sc := 9.8 / 6.0
	var x := 0.0
	var max_h := 1.0
	for conifer: bool in [false, true]:
		if (only == "fir" and not conifer) or (only == "leaf" and conifer):
			continue
		var path: String = WorldProps.TREES_SLIM[0] if conifer else WorldProps.TREES_LARGE[0]
		var lo: Array = WorldProps.lo_tree(path)
		var w: float = (lo[1] as Vector3).x
		var avg := (WorldProps.SCALE_TREE_SLIM if conifer else WorldProps.SCALE_TREE_LARGE) * sc * WorldProps.TEST_TREE_SCALE
		var card := TreeCards.TILE * CameraController.TEXEL / (w * avg)
		var meshes := TreeCards.meshes(conifer, (lo[1] as Vector3).y / w, card)
		var base := (lo[2] as Color).lerp(Color(0.24, 0.29, 0.13), 0.55)
		if conifer:
			base = Color(base.r * 0.75, base.g * 0.85, base.b * 0.95)
		for m: Mesh in meshes:
			var s := w * WorldProps.TEST_TREE_SCALE * avg
			max_h = maxf(max_h, m.get_aabb().end.y * s)
			# Per-tree tint comes from the MultiMesh instance color, like in game.
			var mm := MultiMesh.new()
			mm.transform_format = MultiMesh.TRANSFORM_3D
			mm.use_colors = true
			mm.mesh = m
			mm.instance_count = 1
			mm.set_instance_transform(0, Transform3D(Basis.from_scale(Vector3.ONE * s), Vector3(x, 0, 0)))
			mm.set_instance_color(0, base)
			var mmi := MultiMeshInstance3D.new()
			mmi.multimesh = mm
			mmi.material_override = TreeCards.material()
			world.add_child(mmi)
			x += s * 1.15
		x += 4.0
	var cx := (x - 4.0) * 0.5 - 1.0
	var cam := Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.size = 22.0
	world.add_child(cam)
	for view: Array in [["side", 0.0], ["game", 40.0]]:
		var pitch := deg_to_rad(view[1])
		# Frame the row tightly: as tall as the tallest tree (+ margin), wide
		# enough for the whole row.
		cam.size = maxf(max_h * 1.25, (x - 4.0) * aspect * 1.04)
		var look := Vector3(cx, max_h * 0.5, 0)
		var dir := Vector3(0, sin(pitch), cos(pitch))
		cam.global_transform = Transform3D(Basis.from_euler(Vector3(-pitch, 0, 0)), look + dir * 100.0)
		cam.current = true
		for i in 8:
			await process_frame
		var img := root.get_texture().get_image()
		img.save_png("%s_%s.png" % [out, view[0]])
		print("TREE_PREVIEW ", out, "_", view[0], ".png")
	quit()
