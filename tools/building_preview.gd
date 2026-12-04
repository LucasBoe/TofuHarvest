extends SceneTree
## Renders the starter buildings in a 3 x 3 grid, at the game's pixel size
## (one texel per world TEXEL, then enlarged with nearest filtering), from
## the game's camera angle and in day light - to judge them against the
## concept art.
##   godot --path . --script res://tools/building_preview.gd -- --out=/path/file.png [--pitch=40] [--up=4] [--yaw=25]
## --yaw turns the buildings (alternately left / right) by that many degrees.
## --kind=<kind>: that building from four sides instead (0, 90, 180, 270 deg).

const KINDS := ["clan_hall", "hut/0", "hut/2", "reedcamp", "farm", "gatherers", "fishers", "woodcamp", "digpit"]
## World units per model unit (WorldVillage: cell_size / 6 * SCALE).
const SC := 9.8 / 6.0 * 1.1
## Grid spacing in world units.
const CELL := 7.5


func _initialize() -> void:
	var out := "user://buildings.png"
	var pitch := 40.0
	var up := 4
	var yaw := 0.0
	var kinds: Array = KINDS
	var sides := false
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out = a.trim_prefix("--out=")
		elif a.begins_with("--pitch="):
			pitch = float(a.trim_prefix("--pitch="))
		elif a.begins_with("--up="):
			up = int(a.trim_prefix("--up="))
		elif a.begins_with("--kind="):
			kinds = [a.trim_prefix("--kind=")]
			kinds.resize(4)
			kinds.fill(a.trim_prefix("--kind="))
			sides = true
		elif a.begins_with("--yaw="):
			yaw = deg_to_rad(float(a.trim_prefix("--yaw=")))
	var span := CELL * 3.0
	var view_h := span * sin(deg_to_rad(pitch)) + 3.0
	var vp := SubViewport.new()
	vp.size = Vector2i(int(span / CameraController.TEXEL), int(view_h / CameraController.TEXEL))
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	vp.own_world_3d = true
	vp.msaa_3d = Viewport.MSAA_DISABLED
	root.add_child(vp)
	var world := Node3D.new()
	vp.add_child(world)
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.3, 0.32, 0.22)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.48, 0.54, 0.6)
	env.ambient_light_energy = 0.42
	env.tonemap_mode = Environment.TONE_MAPPER_AGX
	var we := WorldEnvironment.new()
	we.environment = env
	world.add_child(we)
	var sun := DirectionalLight3D.new()
	sun.light_energy = 1.4
	sun.light_color = Color(1.0, 0.84, 0.62)
	sun.shadow_enabled = true
	sun.rotation_degrees = Vector3(-38, -40, 0)
	world.add_child(sun)
	var ground := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(span + 10.0, span + 10.0)
	ground.mesh = pm
	var gm := ShaderMaterial.new()
	gm.shader = preload("res://shaders/showcase_ground.gdshader")
	ground.material_override = gm
	world.add_child(ground)
	var holes := PackedVector3Array([Vector3.ZERO, Vector3.ZERO, Vector3.ZERO, Vector3.ZERO])
	for i in kinds.size():
		var mi := MeshInstance3D.new()
		mi.mesh = BuildingGen.mesh(kinds[i])
		var p := Vector3((i - 1.5) * CELL * 0.75, 0, 0) if sides else Vector3((i % 3 - 1) * CELL, 0, (i / 3 - 1) * CELL)
		var turn := PI * 0.5 * i if sides else yaw * (1.0 if i % 2 == 0 else -1.0)
		mi.transform = Transform3D(Basis(Vector3.UP, turn).scaled(Vector3.ONE * SC), p)
		world.add_child(mi)
		var dm := BuildingGen.attached(kinds[i])
		if dm:
			var dmi := MeshInstance3D.new()
			dmi.mesh = dm
			dmi.transform = mi.transform
			world.add_child(dmi)
		if kinds[i] == "digpit":
			holes[0] = Vector3(p.x, p.z, float(BuildingGen.style("digpit").radius) * SC - 0.03)
	gm.set_shader_parameter("holes", holes)
	var cam := Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.size = view_h
	cam.keep_aspect = Camera3D.KEEP_HEIGHT
	var pr := deg_to_rad(pitch)
	cam.transform = Transform3D(Basis.from_euler(Vector3(-pr, 0, 0)), Vector3(0, 1.0, 0) + Vector3(0, sin(pr), cos(pr)) * 60.0)
	world.add_child(cam)
	cam.current = true
	for i in 10:
		await process_frame
	var img := vp.get_texture().get_image()
	img.resize(img.get_width() * up, img.get_height() * up, Image.INTERPOLATE_NEAREST)
	img.save_png(out)
	print("BUILDING_PREVIEW ", out, " ", img.get_size())
	quit()
