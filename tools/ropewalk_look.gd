extends Node3D
## Renders the ropewalk at every step of a rope, at the game's pixel size, from
## the game's camera angle - to judge the strands against the ropemaker's hands.
##   godot --path . res://tools/ropewalk_look.tscn -- --out=/path/file.png [--turn=25] [--nets]

const WALKS := preload("res://scripts/core/village/rope_walks.gd")
## Seconds into the rope (RopeWalks.STEPS).
const MOMENTS := [0.0, 3.0, 6.4, 11.0, 18.5, 21.5, 24.0, 27.0, 27.9]
## Into a net (--nets).
const NET_MOMENTS := [0.0, 3.0, 11.0, 20.5, 23.0, 26.0, 30.0, 32.0, 34.5]
const CELL := Vector2(7.0, 6.0)
const SC := 9.8 / 6.0 * 1.1
const SHEET := "res://sprites/characters/specialist_ropemaker_spritesheet.png"


func _ready() -> void:
	get_tree().create_timer(20.0).timeout.connect(get_tree().quit) # (an error below: no hanging)
	var out := "user://ropewalk.png"
	var turn := 0.0
	var item := "nets" if "--nets" in OS.get_cmdline_user_args() else "rope"
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out = a.trim_prefix("--out=")
		elif a.begins_with("--turn="):
			turn = deg_to_rad(float(a.trim_prefix("--turn=")))
	var pitch := deg_to_rad(40.0)
	var size := Vector2(CELL.x * 3.0, CELL.y * 3.0 * sin(pitch) + 1.5)
	var vp := SubViewport.new()
	vp.size = Vector2i(size / CameraController.TEXEL)
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	vp.own_world_3d = true
	add_child(vp)
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.3, 0.32, 0.22)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.48, 0.54, 0.6)
	env.ambient_light_energy = 0.6
	var we := WorldEnvironment.new()
	we.environment = env
	vp.add_child(we)
	var sun := DirectionalLight3D.new()
	sun.light_energy = 1.2
	sun.light_color = Color(1.0, 0.88, 0.7)
	sun.shadow_enabled = true
	sun.rotation_degrees = Vector3(-42, -40, 0)
	vp.add_child(sun)
	var ground := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(60, 60)
	ground.mesh = pm
	var gm := StandardMaterial3D.new()
	gm.albedo_color = Color(0.36, 0.38, 0.2)
	ground.material_override = gm
	vp.add_child(ground)
	var cam := Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.size = size.y
	cam.transform = Transform3D(Basis.from_euler(Vector3(-pitch, 0, 0)), Vector3(0, 0.6, 0) + Vector3(0, sin(pitch), cos(pitch)) * 50.0)
	vp.add_child(cam)
	cam.current = true
	var walks := WALKS.new()
	vp.add_child(walks)
	var sc := SC * float(BuildingGen.style("ropewalk").scale)
	for i in MOMENTS.size():
		var mi := MeshInstance3D.new()
		mi.mesh = BuildingGen.mesh("ropewalk")
		mi.transform = Transform3D(Basis(Vector3.UP, turn).scaled(Vector3.ONE * sc), Vector3((i % 3 - 1) * CELL.x, 0, (i / 3 - 1) * CELL.y))
		vp.add_child(mi)
		var extra := MeshInstance3D.new()
		extra.mesh = BuildingGen.attached("ropewalk")
		mi.add_child(extra)
		var b := PlacedBuilding.new("ropewalk", 0, mi, mi.mesh.get_aabb(), PackedVector2Array())
		var work: float = (NET_MOMENTS if item == "nets" else MOMENTS)[i]
		var lane := WALKS.lane(b)
		var now := WALKS.at(work, item)
		var at: Vector3 = (lane[0] as Vector3).lerp(lane[1], now.at)
		var s := Sprite3D.new()
		s.texture = load(SHEET)
		s.hframes = 4
		s.vframes = 3
		s.pixel_size = CameraController.SPRITE_PIXEL
		s.centered = false
		s.offset = Vector2(-6, 0)
		s.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		s.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
		s.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
		s.flip_h = now.kind not in ["coil", "roll"]
		s.position = at
		s.visible = work > 0.0
		vp.add_child(s)
		walks.show_walk(b, work, item, work > 0.0, at, 0.1, cam)
	for i in 6:
		await get_tree().process_frame
	var img := vp.get_texture().get_image()
	img.resize(img.get_width() * 6, img.get_height() * 6, Image.INTERPOLATE_NEAREST)
	img.save_png(out)
	print("ROPEWALK_LOOK ", out, " ", img.get_size(), " footprint ", BuildingGen.mesh("ropewalk").get_meta("footprint"))
	get_tree().quit()
