extends "base.gd"
var boats; var sp; var mates := []
func prep():
	await start()
	lvl.pixel_view.clouds_enabled = false
	sp = map.spearmen()
	boats = Boats.new(); boats.settled = true; boats.spearmen = sp; map.add_child(boats); boats.setup(map.generator)
	if lvl.hamlet_folk._mark: lvl.hamlet_folk._mark.modulate.a = 0.0; lvl.hamlet_folk._mark.self_modulate.a = 0.0
func ax(yaw):  # screen right, screen up on the ground
	var a = deg_to_rad(yaw)
	var r = Vector3.RIGHT.rotated(Vector3.UP, a); var f = Vector3.FORWARD.rotated(Vector3.UP, a)
	return [Vector2(r.x, r.z), Vector2(f.x, f.z)]
func light(t, moon, amb, sun=-1.0):
	time(t)
	if moon >= 0: lvl.day_night.moon.light_energy = moon; lvl.day_night.moon.visible = moon > 0
	if amb >= 0: lvl.day_night.env.ambient_light_energy = amb
	if sun >= 0: lvl.day_night.sun.light_energy = sun
func boat(kind, p, d):
	var b = Boats.Boat.new()
	b.kind = kind; boats._make_node(b)
	b.pos = p; b.berth = p; b.landing = p; b.dir = d.normalized(); b.home_dir = b.dir; b.rest_dir = b.dir; b.phase = randf()*TAU
	boats.fleet.append(b); boats._place(b, 0.0); return b
func man(b, seat, arm="spear"):
	var s = sp.post(map.village_center(), arm)
	var i = sp.index_of(s)
	b.riders.append(s)
	sp.board(i, func(): return boats.seat(b, seat))
	return s
func rider(b, src, seat, tint=Color.WHITE): # a still copy of a figure, kept on the boat
	var c = figure(src, Vector3.ZERO, tint)
	mates.append([b, c, seat]); return c
func figure(src, at, tint=Color.WHITE, flip=false):
	var c = Sprite3D.new()
	for k in ["texture","hframes","vframes","frame","offset","centered","pixel_size","billboard","texture_filter","alpha_cut","double_sided","shaded","render_priority","region_enabled","region_rect","material_override","modulate"]: c.set(k, src.get(k))
	c.modulate = c.modulate * tint; c.flip_h = flip
	lvl.add_child(c); c.global_position = at; return c
func _process(_d):
	for m in mates:
		if is_instance_valid(m[1]): m[1].global_position = boats.seat(m[0], m[2])
	return false
func lamp(at, e=2.0, r=6.0, flame=true):
	var l = OmniLight3D.new(); l.light_color = Color(1.0,0.62,0.28); l.omni_range = r; l.light_energy = e; l.omni_attenuation = 0.8
	lvl.add_child(l); l.global_position = at
	if flame:
		var f = Villagers.torch_flame(); lvl.add_child(f); f.global_position = at; f.emitting = true
	return l
func boat_lamp(b, e=2.5, r=7.0):
	var n = lamp(Vector3.ZERO, e, r, false); n.reparent(b.node); n.position = Vector3(0, 1.6, 1.8)
	var f = Villagers.torch_flame(); b.node.add_child(f); f.position = Vector3(0,1.5,1.8)
func fire(p, size=1.0):
	var w = WatchFire.new(); map.add_child(w); w.build(Vector3(p.x, map.generator.surface_at(p), p.y), size, int(p.x*7), map.generator); w.night = lvl.day_night.night; return w
func deck_y(p): return map.generator.deck_at(p)

func outlaws(n=8, at=Vector2(-60,40)):
	var b = lvl.outlaws.spawn_band(n, map.player_paths.walkable_position(at))
	lvl.outlaws.wake_now(b); await frames(3)
	return b.men
func freeze():
	lvl.outlaws.process_mode = Node.PROCESS_MODE_DISABLED
func island_edge(c, d):
	for i in 400:
		var p = c + d*(i*0.1)
		if map.generator.is_water(p, 0.0): return p
	return c
func go(b, to):
	b.path = PackedVector2Array([b.pos, to]); b.path_i = 0; b.arrived = false; b.rest_dir = b.dir; b.sailing = true
func tick(what):
	var t = Time.get_ticks_msec(); await process_frame; await process_frame
	print("TICK ", what, " ", Time.get_ticks_msec()-t, " ms at ", t)
func build(ids):
	var vc = map.village_center(); var made = []
	for bid in ids:
		var cells: Array = map.cells.duplicate()
		cells.sort_custom(func(p, q): return p.centroid.distance_to(vc) < q.centroid.distance_to(vc))
		var n = map.village().buildings.size()
		for c in cells:
			if c.centroid.distance_to(vc) > 60: break
			if not lvl.zones.options(c.id).any(func(o): return o.ok and o.id == bid): continue
			var had = lvl.construction.has_sites(c.id)
			lvl.zones.plan(c.id, bid)
			if not had and not lvl.construction.has_sites(c.id): continue
			lvl.construction.finish_now(c.id); break
		for b in map.village().buildings.slice(n): made.append(b); print("MADE ", b.def_id, " ", b.node.position)
		await process_frame
	return made
func folk(n, at, r):
	for i in n: map.villagers().dev_spawn(map.player_paths.walkable_position(at + Vector2.from_angle(i*2.4)*r*sqrt((i+1.0)/n)))
func clear_boats(h, a):
	var tb = lvl.hamlet_folk._boats
	for b in tb.fleet.duplicate():
		if (b.pos - h).dot(a[0]) < -12:
			if b.user: b.user.sprite.visible = false; lvl.hamlet_folk._folk.erase(b.user)
			b.node.visible = false; tb.fleet.erase(b)
			for o in b.oars: o.visible = false
			for o in b.deck: o.visible = false
func blaze(at, y, area, yaw):
	var f = CentralFire.new(); map.add_child(f)
	f.build(map.generator, 8, at, 1.0, true, area, yaw)
	f.position.y = y; f.night = lvl.day_night.night
	if is_instance_valid(f._frame): f._frame.queue_free()
	f._frame = null; f._light.shadow_enabled = false; f._light.omni_range = 11.0
	return f

func tread(passes): # the ways people of this village would have worn (its real walk paths)
	var c = map.village_center(); var pts = []
	for b in map.village().buildings:
		var q = b.get("door_pos"); if not q is Vector2: q = map.cells[b.cell_id].centroid
		pts.append(q)
	for i in pts.size():
		for to in [c, pts[(i*7+3) % pts.size()]]:
			var line = map.player_paths.path(c if to == c else to, pts[i])
			for n in passes:
				var off = Vector2(randf()-0.5, randf()-0.5)*0.45
				for j in line.size()-1:
					var d = line[j].distance_to(line[j+1])
					for k in int(d/0.2): map.worn._press(line[j].lerp(line[j+1], k*0.2/d)+off, 1.0)
