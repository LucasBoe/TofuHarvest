extends SceneTree
## Dev look at Chapter I's burned bridge (Smiths) at every stage of its
## rebuilding, in a window: stills into --out, then quits.
##   godot --path . --script res://tools/bridge_site_look.gd --audio-driver Dummy
##       --resolution 1280x720 -- --beat=errand --nofow --out=<folder>
##       [--yaws=30,120] [--zooms=32,18] [--stages=before,ordered,wood,half,nearly,done]
## The stages are set by hand (no villagers at work): the bridge offered,
## ordered, all its wood brought, half of it worked in, all but one, done. The camera on
## the crossing, from each yaw at each zoom.

var lv: Chapter1


func _initialize() -> void:
	root.unfocusable = true
	root.set_disable_input(true) # (a key pressed elsewhere paused it once)
	lv = (load("res://scenes/levels/chapter_1.tscn") as PackedScene).instantiate()
	root.add_child(lv)
	current_scene = lv
	_look.call_deferred()


func _look() -> void:
	var args := Level.user_args()
	var t0 := Time.get_ticks_msec()
	while (lv.story == null or lv.story.smiths == null or lv.story.smiths.crossing == Vector2.INF) and Time.get_ticks_msec() - t0 < 60000:
		await process_frame
	await create_timer(1.0).timeout
	var sm: Smiths = lv.story.smiths
	var at := sm.crossing
	print("BRIDGE at %s" % at)
	lv.day_night.time_of_day = 0.4
	lv.day_night.paused = true
	var stages := String(args.get("stages", "before,ordered,wood,half,nearly,done")).split(",")
	var c: Construction = lv.construction
	var site: Construction.Site
	sm.found = true
	if not sm._offer_bridge():
		push_error("bridge_site_look: no room for the site")
		quit(1)
		return
	await create_timer(0.6).timeout
	for stage: String in ["before", "ordered", "wood", "half", "nearly", "done"]:
		match stage:
			"ordered":
				var spot: Vector3 = lv.zones.extra_spots.values()[0].site
				if not c.start(lv.map.generator.cell_at(Vector2(spot.x, spot.y)), "bridge", spot):
					push_error("bridge_site_look: not started")
				for s in c._sites:
					if s.building.def_id == "bridge":
						site = s
						s.fell.clear()
						s.kept = true
			"wood":
				_bring(c, site, site.total)
			"half":
				_work_in(c, site, site.total / 2)
			"nearly":
				_work_in(c, site, site.total - 1)
			"done":
				_work_in(c, site, site.total)
		await create_timer(1.7 if stage == "wood" else 0.7).timeout
		if stage in stages:
			await _shoot(String(args.out), stage, at, args)
	quit()


func _bring(c: Construction, s: Construction.Site, n: int) -> void:
	for i in n:
		var res := c.take_unit(s)
		if res == "":
			return
		var stand := c.take_spot(s)
		c.deliver(s, res, stand, stand)


func _work_in(c: Construction, s: Construction.Site, upto: int) -> void:
	while s.built < upto:
		var job := c.take_build(Vector2.ZERO, s)
		if job.is_empty():
			return
		c.built(s, job[1], 0.2)


func _shoot(out: String, stage: String, at: Vector2, args: Dictionary) -> void:
	for yaw: String in String(args.get("yaws", "30")).split(","):
		for zoom: String in String(args.get("zooms", "32")).split(","):
			lv.rig.set_view(Vector3(at.x, 0.0, at.y), deg_to_rad(float(yaw)), float(zoom))
			for i in 12: # (held: the story's talks pull it to the lord)
				await process_frame
				lv.rig.set_view(Vector3(at.x, 0.0, at.y), deg_to_rad(float(yaw)), float(zoom))
			await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_png("%s/%s_y%s_z%s.png" % [out, stage, yaw, zoom])
