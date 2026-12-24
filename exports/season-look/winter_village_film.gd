extends SceneTree
## Films the winter village (winter_village_10s.mp4). Started by
## winter_village_film.sh, which holds the shot's settings; changes no game
## file, setting or save.
##   --map --seed --sites=ids --skip=cells --people=n   the village, built at once
##   --warm=days    it lives so long before the film   --snow=0..1  snowfall
##   --out=<path>   pictures are <path>_0000.png ...
##   --rec          film (see record()), or
##   --views=right:near:zoom:yaw:time;...   just one still of each view
var o := {}
var l: Node
var map: Node
var dn: Node
var vg: Node
var vc := Vector2.ZERO
func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		var kv := a.trim_prefix("--").split("=", true, 1)
		o[kv[0]] = kv[1] if kv.size() > 1 else ""
	root.unfocusable = true
	run.call_deferred()
func fr(n: int) -> void:
	for i in n: await process_frame
## One frame of the game, drawn by hand: a covered window draws none by itself.
func draw() -> void:
	RenderingServer.render_loop_enabled = false
	await process_frame
	RenderingServer.force_draw(false, 1.0 / 60.0)
func hide_hud() -> void:
	for c in l.find_children("*", "CanvasLayer", true, false):
		if c != l.pixel_view and not c.is_ancestor_of(l.pixel_view) and not l.pixel_view.is_ancestor_of(c): c.visible = false
	for n in l.ui.get_children(): if n is CanvasItem: n.visible = false
	# The blue silhouettes of people behind things.
	for g in l.find_children("Ghost", "VisualInstance3D", true, false): g.layers = 0
func pass_time(days: float, scale := 4.0) -> void:
	Engine.time_scale = scale
	RenderingServer.render_loop_enabled = false
	var d := 0.0
	while d < days:
		await process_frame
		d += root.get_process_delta_time() / 240.0
	Engine.time_scale = 1.0
func run() -> void:
	seed(int(o.get("rnd", "5")))
	change_scene_to_file("res://scenes/levels/%s.tscn" % o.map)
	await fr(5)
	while current_scene == null or not current_scene.is_node_ready(): await process_frame
	l = current_scene
	if not l is Level or l.get("day_night") == null:
		print("The game did not load (a script being edited?)")
		quit(1)
		return
	root.always_on_top = false
	await fr(20)
	map = l.map
	dn = l.day_night
	vg = map.villagers()
	vc = map.village_center()
	map.monsters().set_process(false)
	map.monsters().visible = false
	print("T ", Time.get_ticks_msec(), " SEED ", map.settings.world_seed, " CENTRE ", vc, " people ", vg.villager_count())
	for r in ["wood","reed","mud","stone","food"]: l.storage.deposit(r, int(o.get("goods", "60")), vc, null, true)
	for i in int(o.get("people", "6")): vg.dev_spawn(map.player_paths.walkable_position(l.dev_spread(vc, i, 12)))
	for bid in String(o.get("sites", "")).split(",", false):
		var cells: Array = map.cells.duplicate()
		cells.sort_custom(func(p, q) -> bool: return p.centroid.distance_to(vc) < q.centroid.distance_to(vc))
		for c in cells.slice(0, 45):
			if str(c.id) in String(o.get("skip", "")).split(","): continue
			if not l.zones.options(c.id).any(func(e: Dictionary) -> bool: return e.ok and e.id == bid): continue
			var had: int = map.village().buildings.size()
			l.zones.plan(c.id, bid)
			l.construction.finish_now(c.id)
			if map.village().buildings.size() > had:
				print("BUILT ", bid, " cell ", c.id, " ", c.centroid - vc)
				break
	print("T ", Time.get_ticks_msec(), " BUILD DONE")
	l.season_look.set_place(0.625)
	map.snow_tracks._old = 0.0
	dn.paused = true
	dn.time_of_day = 0.45
	dn._apply()
	await pass_time(float(o.get("warm", "0.15")))
	l.season_look._amount = float(o.get("snow", "0.4"))
	l.season_look._weather = "snow"
	l.season_look._set_weather(true)
	hide_hud()
	l.rig.follow(null)
	for i in vg.villager_count(): print(vg.worker(i).name, " job ", vg.worker(i).job, " ", vg.worker(i).pos - vc)
	print("T ", Time.get_ticks_msec(), " LORD ", l.player.map_position() - vc)
	l.controls.process_mode = Node.PROCESS_MODE_DISABLED
	l.player.selected = false
	l.pixel_view.set_outlines([])
	l.pixel_view.set_sprite_outlines([])
	# Room in front of the fire: no loose goods, nor the lord and his guards.
	l.storage.visible = false
	l.player.visible = false
	map.spearmen().visible = false
	# (The red hearts of villagers who meet: on a layer of their own.)
	if is_instance_valid(vg.heart_layer): vg.heart_layer.visible = false
	if o.has("rec"):
		await record()
		quit()
		return
	var k := 0
	for v in String(o.views).split(";"):
		var p := v.split_floats(":")
		dn.time_of_day = p[4]
		dn._apply()
		look(p[0], p[1], p[2], p[3])
		for q in 25: await draw()
		root.get_texture().get_image().save_png("%s_%d.png" % [o.out, k])
		print("T ", Time.get_ticks_msec(), " SHOT ", k, " ", v)
		k += 1
	quit()
## `right`, `near`: metres off the village's centre as the camera sees it.
func look(right: float, near: float, zoom: float, yaw: float) -> void:
	l.rig.set_view(Vector3(vc.x, 0, vc.y), deg_to_rad(yaw), zoom)
	var b: Basis = l.rig.camera.global_basis
	var r := Vector2(b.x.x, b.x.z).normalized()
	var n := Vector2(b.z.x, b.z.z).normalized()
	var at := vc + r * right + n * near
	l.rig.set_view(Vector3(at.x, 0, at.y), deg_to_rad(yaw), zoom)
	l.rig._target_zoom = zoom # (between the wheel's steps too)
	l.rig._zoom = zoom
## The ground under a pixel of the picture (960 x 540).
func ground(px: Vector2) -> Vector2:
	var c: Camera3D = l.rig.camera
	var a := c.project_ray_origin(px)
	var d := c.project_ray_normal(px)
	var h := 0.0
	for i in 12:
		var q := a + d * ((h - a.y) / d.y)
		h = map.generator.height_at(Vector2(q.x, q.z))
	var e := a + d * ((h - a.y) / d.y)
	return Vector2(e.x, e.z)
## Someone's walk: waypoints one after the other.
class Walk:
	var i := 0
	var pts: Array[Vector2] = []
	var next := 0
	var wait := 0.0
	var pace := 1.0
	var carry := ""
var walks: Array[Walk] = []
func start(i: int, px: Array, wait := 0.0, pace := 1.0, carry := "") -> Walk:
	var w := Walk.new()
	w.i = i
	for p: Vector2 in px: w.pts.append(map.player_paths.walkable_position(ground(p)))
	w.wait = wait
	w.pace = pace
	w.carry = carry
	vg.story_send(i, w.pts[0], w.pts[1], true, false)
	vg.worker(i).carry = carry
	map.snow_tracks._gait.erase(vg.worker(i))
	walks.append(w)
	return w
func step_walks(d: float) -> void:
	for w in walks:
		w.wait -= d
		if w.wait > 0.0 or vg.story_state(w.i) != 2: continue
		w.next += 1
		if w.next < w.pts.size():
			var to: Vector2 = w.pts[w.next]
			vg.story_send(w.i, to, to * 2.0 - w.pts[w.next - 1], false, false)
			vg.worker(w.i).story_pace = w.pace
			vg.worker(w.i).carry = w.carry
func pts(t: String) -> Array:
	return Array(t.split(">")).map(func(q: String) -> Vector2: return Vector2(q.split_floats(",")[0], q.split_floats(",")[1]))
## --rec: --cam=right:near:zoom:yaw:t  --before=route;route  --route=route@wait@pace@carry;...  --lead=s (they walk so long before the film) --frames=600 --step=1
func record() -> void:
	var p := String(o.cam).split_floats(":")
	dn.time_of_day = p[4]
	dn._apply()
	look(p[0], p[1], p[2], p[3])
	for q in 5: await draw()
	var folk := range(vg.villager_count()).filter(func(i: int) -> bool: return vg.worker(i).job == 8)
	var n := 0
	# Older prints: walked before the film, one after the other, then half snowed in.
	for t in String(o.get("before", "")).split(";", false):
		var w := start(folk[n], pts(t))
		var guard := 0
		while w.next < w.pts.size() and guard < 3000:
			await process_frame
			step_walks(1.0 / 60.0)
			guard += 1
		n += 1
	for t in String(o.route).split(";", false):
		var a := t.split("@")
		start(folk[n], pts(a[0]), float(a[1]) + 0.5, float(a[2]), a[3] if a.size() > 3 else "")
		n += 1
	# Those of the older prints go back to work, out of the way.
	for q in 30 + int(float(o.get("lead", "0")) * 60.0):
		await draw()
		step_walks(1.0 / 60.0)
	var frames := int(o.get("frames", "600"))
	var every := int(o.get("step", "1"))
	print("T ", Time.get_ticks_msec(), " RECORDING")
	for f in frames:
		if f % 30 == 0: hide_hud()
		if f % every == 0:
			await draw()
			root.get_texture().get_image().save_png("%s_%04d.png" % [o.out, f / every])
		else:
			await process_frame
		step_walks(1.0 / 60.0)
	print("T ", Time.get_ticks_msec(), " RECORDED ", frames)
	for w in walks: print("WALK ", w.next, " of ", w.pts.size(), " at ", vg.worker(w.i).pos - vc)
