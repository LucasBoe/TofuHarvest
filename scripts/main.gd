extends Node3D
## Entry point: wires the world map, camera, light, audio and HUD together.
## The HUD is a resource bar at the top with speed buttons on its right
## (styled by ui/default_theme.tres).
##
## Controls:
##   WASD / screen edges: pan   Right-drag: drag map   Middle-drag: rotate + tilt
##   Right click (no drag): open the building ring on any eligible cell
##   Q/E: rotate   R/F: tilt   Wheel: zoom to cursor   Shift: fast   Home: reset
##   B: road tool (click to start, click to build, Shift+click removes,
##      Esc / right click cancels)
##   G: grid   H: heat   1-4: speed 1x/2x/4x/8x   P: pause
##   Esc: close / cancel / deselect, else the pause menu (settings: fog
##        layers, god rays, zoom clouds, distance fog)
##   V: cycle trees (debug)   N: new map
##   Left click: villager walks there   Space / C: follow main character
##   Left click a spearman: select him; then right click a building or
##   someone (the player, a villager, a spearman): he guards it
##
## Command line (after `--`):
##   --shot=<path.png>      render a screenshot after load and quit
##   --view=x,z,yaw,zoom    initial camera view
##   --seed=<n>             world seed
##   --roadtest             build a few roads with simulated clicks
##   --time=0..1            time of day (0 midnight, 0.5 noon); pauses the cycle
##   --perf                 print frame time / draw calls / triangles and quit
##   --village[=yaw] --zoom=n  frame the village
##   --monsters             swamp monsters out now (use with --time=0), view the first

@onready var map: WorldMap = $WorldMap
@onready var cam_rig: CameraController = $CameraRig

var day_night: DayNightCycle
var villager: PlayerRider
var audio: AudioManager
var zones: WorldZones
var zone_ring: ZoneRing
var construction: WorldConstruction
## Esc menu: pauses the game; holds the settings.
var pause_menu: PauseMenu
## The stored building materials, shown on the storages' decks.
var storage: WorldStorage
## Right press position: a release close to it is a click, else it was a drag.
var _rmb_down := Vector2(-1, -1)
const CLICK_SLOP := 6.0
## Cell the ring is open on.
var _ring_cell := -1


func _ready() -> void:
	var args := _user_args()
	if args.has("seed"):
		map.settings.world_seed = int(args.seed)
		map.regenerate()
	cam_rig.ground_height = map.generator.surface_at
	# Low-res, texel-snapped 3D rendering, upscaled without jitter.
	var pixel_view := PixelView.new()
	pixel_view.name = "PixelView"
	add_child(pixel_view)
	pixel_view.setup(cam_rig)
	# Pixel outline around the hovered / selected building (with its attached
	# parts: winch, awning, boat ...) - only what the ground leaves visible.
	pixel_view.outline_occluders.append(map.terrain())
	var outline := func(_b: WorldBuilding) -> void:
		var t: Array = []
		var shown: Array[WorldBuilding] = []
		for b: WorldBuilding in [map.selected_building, map.hovered_building]:
			if b and is_instance_valid(b.node) and not shown.has(b):
				shown.append(b)
		for b in shown:
			var sel := b == map.selected_building
			t.append([b.node, sel])
			if b.node.has_meta("attached_part") and is_instance_valid(b.node.get_meta("attached_part")):
				t.append([b.node.get_meta("attached_part"), sel])
		pixel_view.set_outlines(t)
	map.hovered_building_changed.connect(outline)
	map.selected_building_changed.connect(outline)
	map.generated.connect(func(_s: Dictionary) -> void: outline.call(null))
	# Grid outlines as depth-tested 1 px lines (covered by things standing on them).
	var grid_lines := WorldGridLines.new()
	grid_lines.name = "GridLines"
	grid_lines.grid = map.grid_overlay()
	map.add_child(grid_lines)
	# Heat as light vs. dark (screen pass on the low-res image).
	var heat_shade := HeatShade.new()
	heat_shade.name = "HeatShade"
	heat_shade.heat = map.heat()
	pixel_view.add_camera_child(heat_shade)
	villager = PlayerRider.new()
	villager.name = "Player"
	map.add_child(villager)
	heat_shade.torch = villager
	heat_shade.villagers = map.villagers()
	heat_shade.spearmen = map.spearmen()
	# Villagers' hearts: 2D over the low-res image (true colors, no tonemap).
	var hearts := Node2D.new()
	hearts.name = "Hearts"
	pixel_view.add_overlay(hearts)
	map.villagers().heart_layer = hearts
	map.villagers().heart_camera = pixel_view.render_camera()
	_spawn_villager()
	map.generated.connect(func(_s: Dictionary) -> void: _spawn_villager())
	# The starting spearmen guard the player (a new map brings new ones).
	map.spearmen().spawn_defaults(villager, map.village().spawn_pos)
	map.generated.connect(func(_s: Dictionary) -> void:
		map.spearmen().spawn_defaults(villager, map.village().spawn_pos))
	# Swamp monsters are drawn to the people about: the player and villagers out.
	map.monsters().prey = func() -> Dictionary:
		var p := map.villagers().outdoor()
		p.merge(map.spearmen().people())
		p[villager] = villager.map_position()
		return p
	# Their stings hurt the player, the villagers and the spearmen.
	map.monsters().stung.connect(func(target: Object, damage: float) -> void:
		if target == villager:
			villager.hurt(damage)
		elif target is WorldSpearmen.Spearman:
			map.spearmen().hurt(target, damage)
		else:
			map.villagers().hurt(target, damage))
	# ... but keep out of the light: the villagers' torches and the player's
	# (the fire's light they read from the heated cells themselves).
	# A villager's or spearman's own torch is braved by a crowd of 3, the
	# player's (wider) light only by 7.
	map.monsters().lights = func() -> PackedVector4Array:
		var l := PackedVector4Array()
		for t: Vector4 in map.villagers().torch_points() + map.spearmen().torch_points():
			if t.w > 0.05:
				l.append(Vector4(t.x, t.y, t.z, WorldMonsters.CROWD_TORCH))
		var vp := villager.map_position()
		l.append(Vector4(vp.x, vp.y, HeatShade.TORCH_RADIUS, WorldMonsters.CROWD_PLAYER))
		return l
	_set_cursor()
	_build_hud()
	_build_zones()
	# Details panel for the selected building (bottom left).
	var details := BuildingDetails.new()
	details.name = "BuildingDetails"
	details.map = map
	details.construction = construction
	details.storage = storage
	get_node("HUD").add_child(details)
	details.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
	details.grow_vertical = Control.GROW_DIRECTION_BEGIN
	details.position += Vector2(12, -12)
	map.selected_building_changed.connect(details.show_building)
	# The selected villager: what they are up to (same corner; selecting a
	# villager clears the building selection and back).
	var npc := NpcDetails.new()
	npc.name = "NpcDetails"
	npc.source = map.villagers()
	get_node("HUD").add_child(npc)
	npc.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
	npc.grow_vertical = Control.GROW_DIRECTION_BEGIN
	npc.position += Vector2(12, -12)
	map.villagers().selected_changed.connect(npc.show_worker)
	# The selected spearman (same corner, same panel style).
	var guard := NpcDetails.new()
	guard.name = "SpearmanDetails"
	guard.source = map.spearmen()
	get_node("HUD").add_child(guard)
	guard.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
	guard.grow_vertical = Control.GROW_DIRECTION_BEGIN
	guard.position += Vector2(12, -12)
	map.spearmen().selected_changed.connect(guard.show_worker)
	map.selected_building_changed.connect(func(b: WorldBuilding) -> void:
		if b:
			map.villagers().select_worker(-1)
			map.spearmen().select(-1))
	day_night = DayNightCycle.new()
	day_night.name = "DayNight"
	pixel_view.day_night = day_night
	add_child(day_night)
	day_night.setup($Sun, ($WorldEnvironment as WorldEnvironment).environment, map)
	($HUD/ResourceBar as ResourceBar).clock = day_night # rates per in-game day
	_build_pause_menu(pixel_view)
	if args.has("time"):
		day_night.time_of_day = float(args.time)
		day_night.paused = true
		day_night._apply()
	audio = AudioManager.new()
	audio.name = "Audio"
	add_child(audio)
	audio.setup(map, cam_rig, day_night)
	audio.register_3d(villager.horse_player())
	map.monsters().register_sound = audio.register_3d
	map.road_built.connect(func() -> void: audio.play("builder_placing"))
	map.generated.connect(func(_s: Dictionary) -> void:
		_frame_map()
		_frame_village()
		cam_rig.follow(villager)) # a new map opens following its character
	_frame_map()
	_frame_village()
	cam_rig.follow(villager)
	if args.has("fire"):
		var fp := map.fire_position()
		cam_rig.set_view(Vector3(fp.x, 0.0, fp.z), deg_to_rad(float(args.fire) if args.fire != "" else 30.0), float(args.get("zoom", "22.5")))
	if args.has("village"):
		var vc := map.village_center()
		cam_rig.set_view(Vector3(vc.x, 0.0, vc.y), deg_to_rad(float(args.village) if args.village != "" else START_YAW), float(args.get("zoom", str(START_ZOOM))))
	if args.has("wood"):
		# Dev: look at the woodcamp in the forest.
		var wp: Vector2 = map.village().clear_spots[0][0]
		cam_rig.set_view(Vector3(wp.x, 0.0, wp.y), deg_to_rad(30.0), float(args.get("zoom", "16")))
	if args.has("view"):
		var v: PackedStringArray = String(args.view).split(",")
		cam_rig.set_view(Vector3(float(v[0]), 0.0, float(v[1])), deg_to_rad(float(v[2])), float(v[3]))
		if v.size() > 4:
			cam_rig.set_pitch_deg(float(v[4])) # optional 5th value: camera tilt in degrees
	if args.has("select"):
		var sv: PackedStringArray = String(args.select).split(",")
		var o := Vector3(float(sv[0]), 50.0, float(sv[1]))
		map.set_selected(map.pick(o, Vector3.DOWN))
		map.set_hovered(map.pick(o + Vector3(7, 0, 0), Vector3.DOWN))
		map.set_cursor(map.raycast_ground(o, Vector3.DOWN))
	if args.has("selbuilding"):
		# Dev: select the first building with this id (e.g. hut, fire).
		for b in map.village().buildings:
			if b.def_id == String(args.selbuilding):
				map.set_selected_building(b)
				break
	if args.has("models"):
		map.set_tree_mode(WorldProps.TreeMode.MODELS) # dev: start with the imported tree models
	if args.has("simple"):
		map.set_tree_mode(WorldProps.TreeMode.SIMPLE) # dev: plain stand-ins
	if args.has("solotree") or args.has("solofir"):
		# Dev: only the tree at x,z stays (clean single-tree screenshots); with
		# --solofir the fir nearest to x,z.
		var st: PackedStringArray = String(args.get("solotree", args.get("solofir"))).split(",")
		var props: WorldProps = map.find_child("Props", false, false)
		props.solo = Vector2(float(st[0]), float(st[1]))
		props.solo_fir = args.has("solofir")
		props.build(map.generator, map.overlay)
	if args.has("heat"):
		map.set_heat_overlay(true)
	if args.has("monsters"):
		# Dev: the night's swamp monsters, all out at once; look at the first.
		map.monsters().spawn_now()
		var mp: Variant = map.monsters().first_position()
		print("MONSTERS %d first at %s" % [map.monsters().count(), mp])
		if mp != null and not args.has("view"):
			cam_rig.set_view(Vector3(mp.x, 0.0, mp.y), deg_to_rad(30.0), float(args.get("zoom", "14")))
		for i in 30:
			await get_tree().process_frame
	if args.has("grid"):
		map.set_overlay_visible(true)
	if args.has("stats"):
		print("STATS ", map.stats)
		for b in map.village().buildings:
			print("BUILDING %s %.1f,%.1f" % [b.def_id, b.node.position.x, b.node.position.z])
	if args.has("walk"):
		# Dev: let the villager walk a bit toward +x before the shot.
		var far := float(args.walk) if args.walk != "" else 6.0
		villager.walk_to(villager.map_position() + Vector2(far, far * 0.5))
		for i in int(40 + far * 12):
			await get_tree().process_frame
	if args.has("plan"):
		# Dev: plan the first cell in the lord's reach where this building fits
		# (e.g. --plan=hut; --plan=hut:2 orders it twice), so --sim shows the
		# builders at work.
		var pa := String(args.plan).split(":")
		var pb := pa[0]
		var times := int(pa[1]) if pa.size() > 1 else 1
		for i in 3:
			await get_tree().process_frame
		print("PLAN reach %s" % zones.reach)
		for id in zones.reach:
			print("  cell %d type %d has %d: %s" % [id, map.cells[id].cell_type, map.cells[id].buildings.size(), zones.options(id).filter(func(o: Dictionary) -> bool: return o.ok).map(func(o: Dictionary) -> String: return "%s %d/%d" % [o.id, o.slots, o.max_slots])])
		# --anywhere: any cell bordering the village, not only the lord's reach.
		var plan_ids: Array = Array(zones.reach) if not args.has("anywhere") else range(map.cells.size())
		for id: int in plan_ids:
			if zones.options(id).any(func(o: Dictionary) -> bool: return o.ok and o.id == pb and int(o.get("slots", 1)) >= times):
				print("PLAN cell %d had %d buildings" % [id, map.cells[id].buildings.size()])
				for k in times:
					zones.plan(id, pb)
					print("PLAN order %d -> %d buildings in cell, sites %s" % [k + 1, map.cells[id].buildings.size(), construction.has_sites(id)])
				var cc := map.cells[id].centroid
				cam_rig.set_view(Vector3(cc.x, 0.0, cc.y), deg_to_rad(30.0), float(args.get("zoom", "16")))
				print("PLAN %s in cell %d" % [args.plan, id])
				break
	if args.has("shoresurvey"):
		# Dev: which way would fishers huts face (relative to the start camera)?
		# Counts every shore spot on the map, then builds one hut per facing and
		# shoots it in place: <prefix>_front.png / _side.png / _back.png.
		await _shore_survey(String(args.shoresurvey))
		get_tree().quit()
		return
	if args.has("build"):
		# Dev: these buildings stand at once (e.g. --build=woodcamp,fishers), each
		# in the cell nearest the village where it fits; their crews come from
		# the builders (and newcomers).
		for i in 3:
			await get_tree().process_frame
		var vc := map.village_center()
		for bid in String(args.build).split(","):
			var best := -1
			for c in map.cells:
				if (best < 0 or c.centroid.distance_to(vc) < map.cells[best].centroid.distance_to(vc)) \
						and zones.options(c.id).any(func(o: Dictionary) -> bool: return o.ok and o.id == bid):
					best = c.id
			if best >= 0:
				zones.plan(best, bid)
				construction.finish_now(best)
				print("BUILT %s in cell %d" % [bid, best])
	if args.has("sim"):
		# Dev: run the settlement at 8x for N game seconds, print the stock.
		day_night.paused = false
		Engine.time_scale = 8.0
		await get_tree().create_timer(float(args.sim) / 8.0, true, false, true).timeout
		Engine.time_scale = 1.0
		day_night.paused = true
		if args.has("follow"):
			# --follow=job[:STATE] (e.g. woodcutter:GATHER): frame the first one
			# of that job (in that state - simulated on until there is one);
			# --after=s: then let s more seconds pass before the shot.
			var fa := String(args.follow).to_upper().split(":")
			var want := fa[1] if fa.size() > 1 else ""
			var wp: Variant = map.villagers().worker_position(fa[0], want)
			var waited := 0
			Engine.time_scale = 4.0
			while wp == null and want != "" and waited < 3000:
				await get_tree().process_frame
				waited += 1
				wp = map.villagers().worker_position(fa[0], want)
			Engine.time_scale = 1.0
			if wp != null:
				cam_rig.set_view(Vector3(wp.x, 0.0, wp.y), deg_to_rad(float(args.get("yaw", "0"))), float(args.get("zoom", "8")))
				cam_rig.follow(map.villagers().worker_sprite(fa[0], want))
				if args.has("after"):
					await get_tree().create_timer(float(args.after), true, false, true).timeout
				for i in 5:
					await get_tree().process_frame
				print("FOLLOW %s at %s cam %s" % [args.follow, wp, cam_rig.global_position])
		print("SIM t=%.3f stock %s workers %s" % [day_night.time_of_day, map.economy.stock, map.villagers().debug_states()])
		for id: int in zones.planned:
			print("SITE cell %d %s progress %.2f" % [id, zones.planned[id], construction.cell_progress(id)])
		print("BUILDINGS %d population %d/%d" % [map.village().buildings.size(), map.villagers().population(), map.villagers().housing()])
	if args.has("selnpc"):
		map.villagers().select_worker(int(args.selnpc)) # dev: select villager n
	if args.has("selplayer"):
		# Dev: put the player on the outline of its cell, select it, center on it.
		var pc := map.generator.cell_at(villager.map_position())
		var line: PackedVector3Array = map.grid_overlay().full_lines.get(pc, PackedVector3Array())
		if not line.is_empty():
			var q := line[0]
			for p in line:
				if Vector2(p.x, p.z).distance_to(villager.map_position()) < Vector2(q.x, q.z).distance_to(villager.map_position()):
					q = p
			villager.teleport(Vector2(q.x, q.z))
			map.set_selected(map.generator.cells[pc])
			cam_rig.set_view(Vector3(q.x, 0.0, q.z), deg_to_rad(30.0), float(args.get("zoom", "10")))
		for i in 10:
			await get_tree().process_frame
	if args.has("hide"):
		# Dev: hide map layers by node name for profiling, e.g. --hide=Grass,Props
		for n in String(args.hide).split(","):
			var node := map.find_child(n, false, false)
			if node:
				node.visible = false
	if args.has("perf"):
		await _perf_report()
	if args.has("zonetest"):
		await _zone_test()
	if args.has("roadtest"):
		await _road_test()
	if args.has("camtest"):
		await _camera_test()
	if args.has("shot"):
		_take_shot(String(args.shot))


## Pixel mouse cursor at 2x (nearest). The OS cursor is in logical points, so
## HiDPI screens double it already.
func _set_cursor() -> void:
	var img: Image = (load("res://sprites/ui/cursor-pixel.png") as Texture2D).get_image()
	img.resize(img.get_width() * 2, img.get_height() * 2, Image.INTERPOLATE_NEAREST)
	Input.set_custom_mouse_cursor(ImageTexture.create_from_image(img), Input.CURSOR_ARROW, Vector2.ZERO)


## The Esc pause menu and its settings: one switch per fog layer, the god
## rays, the clouds when zoomed far out and the distance fog (saved, applied
## on start).
func _build_pause_menu(pixel_view: PixelView) -> void:
	pause_menu = PauseMenu.new()
	pause_menu.name = "PauseMenu"
	add_child(pause_menu)
	var fog := map.ground_fog()
	for e in fog.emitters():
		var n := String(e.name)
		pause_menu.add_toggle(n.to_snake_case(), n.trim_suffix("Fog") + " fog", e.shown,
			func(on: bool) -> void: fog.set_emitter_shown(n, on))
	pause_menu.add_toggle("god_rays", "God rays", map.shafts_shown,
		func(on: bool) -> void: map.shafts_shown = on)
	pause_menu.add_toggle("zoom_clouds", "Zoom clouds", true,
		func(on: bool) -> void: pixel_view.clouds_enabled = on)
	var env := ($WorldEnvironment as WorldEnvironment).environment
	pause_menu.add_toggle("distance_fog", "Distance fog", env.fog_enabled,
		func(on: bool) -> void: env.fog_enabled = on)


## Opening view: the village in the middle with the cells around it, a
## three-quarter turn (as --village).
func _frame_village() -> void:
	var vc := map.village_center()
	cam_rig.set_view(Vector3(vc.x, 0.0, vc.y), deg_to_rad(START_YAW), START_ZOOM)


## Resource bar across the top edge of the screen.
func _build_hud() -> void:
	var hud := CanvasLayer.new()
	hud.name = "HUD"
	hud.layer = 5
	add_child(hud)
	var bar := ResourceBar.new()
	bar.name = "ResourceBar"
	hud.add_child(bar)
	bar.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	bar.setup(map.economy)
	speed_control = SpeedControl.new()
	speed_control.name = "SpeedControl"
	speed_control.set_speed = set_game_speed
	bar.add_right(speed_control)
	bar.roster = map.villagers().roster
	var pop := func(_s: Dictionary = {}) -> void:
		bar.set_population(map.villagers().population(), map.villagers().housing())
	pop.call()
	map.generated.connect(pop)
	map.villagers().population_changed.connect(pop)


## Zone orders (WorldZones) and their ring menu on the HUD layer.
func _build_zones() -> void:
	zones = WorldZones.new()
	zones.name = "Zones"
	map.add_child(zones)
	zones.setup(map.generator, map.grid_overlay(), map.village())
	# Construction: plans put sites down, the free villagers build them.
	construction = WorldConstruction.new()
	construction.name = "Construction"
	map.add_child(construction)
	construction.setup(map.village())
	zones.construction = construction
	map.villagers().construction = construction
	construction.sites_changed.connect(map.villagers().refresh_paths)
	map.villagers().hammered.connect(construction.hammer_puff)
	storage = WorldStorage.new()
	storage.name = "Storage"
	map.add_child(storage)
	storage.setup(map.village(), map.economy, map.generator)
	map.villagers().storage = storage
	# Woodcutters fell the trees around their camp, gatherers pick mushrooms.
	map.villagers().prop_finder = map.find_props
	map.villagers().tree_feller = map.fell_tree_at
	map.villagers().mushroom_picker = map.pick_mushroom_at
	# Trees where a site goes are felled first - only felled: they stay
	# lying for the woodcutters to cut up and carry off (WorldTimber).
	construction.tree_finder = map.trees_to_fell
	construction.tree_felled.connect(map.fell_tree)
	map.villagers().timber = map.timber()
	construction.site_started.connect(map.site_started)
	construction.site_progress.connect(map.site_progress)
	construction.site_cancelled.connect(map.site_cancelled)
	construction.site_finished.connect(func(b: WorldBuilding) -> void:
		map.villagers().add_building(b)
		map.building_added(b)
		storage.building_added(b)
		audio.play("builder_placing"))
	construction.cell_finished.connect(zones.finish_cell)
	map.generated.connect(func(_s: Dictionary) -> void:
		_close_ring()
		construction.setup(map.village())
		storage.setup(map.village(), map.economy, map.generator)
		zones.setup(map.generator, map.grid_overlay(), map.village()))
	zone_ring = ZoneRing.new()
	zone_ring.name = "ZoneRing"
	zone_ring.camera = cam_rig.camera
	get_node("HUD").add_child(zone_ring)
	zone_ring.hovered.connect(func(b: String) -> void: zones.preview(_ring_cell, b))
	zone_ring.picked.connect(func(b: String) -> void:
		zones.plan(_ring_cell, b)
		audio.play("builder_placing"))
	zone_ring.closed.connect(func() -> void:
		zones.active = false
		zones.preview(-1, "")
		_ring_cell = -1)


func _open_ring(id: int) -> void:
	var opts := zones.options(id)
	if opts.is_empty():
		return
	var c := map.cells[id]
	_ring_cell = id
	zones.active = true
	zone_ring.open(Vector3(c.centroid.x, map.generator.surface_at(c.centroid), c.centroid.y), opts, c.terrain_name())
	audio.play("plop_high")


func _close_ring() -> void:
	if zone_ring and zone_ring.is_open():
		zone_ring.close()


## Right click (not a drag) on the ground: open the building ring immediately,
## regardless of the lord's position.
func _zone_click(screen_pos: Vector2) -> void:
	_close_ring()
	var c := _pick(screen_pos)
	if c != null:
		_open_ring(c.id)


## Game speed (1x / 2x / 4x / 8x, 0 = paused): scales the simulation, the
## day / night cycle and the workers; the camera runs on real time.
const GAME_SPEEDS := [1.0, 2.0, 4.0, 8.0]
var _last_speed := 1.0
var speed_control: SpeedControl


func set_game_speed(s: float) -> void:
	if s > 0.0:
		_last_speed = s
	Engine.time_scale = s
	if speed_control:
		speed_control.show_speed(s)


func _process(_delta: float) -> void:
	villager.night = map.heat().night
	zones.set_lord_position(villager.map_position())
	map.set_shaft_zoom(cam_rig.regular_zoom_fraction(cam_rig.camera.size))
	if day_night:
		map.villagers().time_of_day = day_night.time_of_day
		map.monsters().time_of_day = day_night.time_of_day
	map.villagers().night = map.heat().night
	if day_night:
		storage.set_night(day_night.night)
		WorldProps.set_night(day_night.night)
	# Orthographic camera: view size drives the vegetation LOD.
	var cam := cam_rig.camera
	var zoom := cam.size if cam.projection == Camera3D.PROJECTION_ORTHOGONAL \
		else cam.global_position.distance_to(cam_rig.global_position)
	var aspect := get_viewport().get_visible_rect().size.aspect()
	# Ground radius covered by the view (oblique view stretches the depth).
	var radius := zoom * 0.5 * maxf(aspect, 1.0 / maxf(sin(-cam.global_rotation.x), 0.3))
	map.update_prop_lod(Vector2(cam_rig.global_position.x, cam_rig.global_position.z), radius, zoom)


## Place the villager next to the fire.
func _spawn_villager() -> void:
	villager.paths = map.player_paths
	villager.slow = map.overlay.walk_factor
	villager.setup(map.generator, map.village().spawn_pos)


const START_YAW := 30.0
const START_ZOOM := 32.0


func _frame_map() -> void:
	var r := map.extent()
	cam_rig.bounds_radius = r
	# Size the regular overview to the playable area.
	cam_rig.set_max_view_height(r * 1.3)


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey:
		var k := event as InputEventKey
		if k.pressed and not k.echo:
			match k.physical_keycode:
				KEY_N:
					map.randomize_seed()
				KEY_1, KEY_2, KEY_3, KEY_4:
					set_game_speed(GAME_SPEEDS[k.physical_keycode - KEY_1])
				KEY_P:
					set_game_speed(_last_speed if Engine.time_scale == 0.0 else 0.0)
				KEY_V:
					map.set_tree_mode((map.tree_mode() + 1) % WorldProps.TreeMode.size())
				KEY_B:
					map.set_road_tool(not map.road_tool)
				KEY_G:
					map.set_overlay_visible(not map.overlay_visible())
				KEY_H:
					map.set_heat_overlay(not map.heat_overlay)
				KEY_SPACE, KEY_C:
					cam_rig.follow(villager)
				KEY_K:
					# Dev: one more spearman, guarding the player.
					map.spearmen().recruit(villager, villager.map_position())
					audio.play("plop_high")
				KEY_ESCAPE:
					if zone_ring.is_open():
						_close_ring()
					elif map.road_tool and map.road_drawing():
						map.road_cancel()
					elif map.road_tool:
						map.set_road_tool(false)
					elif map.villagers().selected_worker() >= 0:
						map.villagers().select_worker(-1)
					elif map.spearmen().selected() >= 0:
						map.spearmen().select(-1)
					elif map.selected_building or map.selected:
						map.set_selected_building(null)
						map.set_selected(null)
					else:
						pause_menu.open()
	elif event is InputEventMouseMotion:
		var hit: Variant = _ground((event as InputEventMouseMotion).position)
		map.set_cursor(hit)
		if map.road_tool:
			map.road_hover(hit)
		else:
			# Buildings first: hovering one also hovers the cell it stands in.
			var b := _pick_building((event as InputEventMouseMotion).position)
			map.set_hovered_building(b)
			map.set_hovered(map.cells[b.cell_id] if b else _cell_at(hit))
	elif event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_RIGHT and not map.road_tool:
			# Right drag pans the map (CameraController); a click zones.
			if mb.pressed:
				_rmb_down = mb.position
			elif _rmb_down.x >= 0.0 and mb.position.distance_to(_rmb_down) <= CLICK_SLOP:
				if not _assign_click(mb.position, mb.shift_pressed):
					_zone_click(mb.position)
			if not mb.pressed:
				_rmb_down = Vector2(-1, -1)
			return
		if not mb.pressed:
			return
		if mb.button_index == MOUSE_BUTTON_LEFT and zone_ring.is_open():
			_close_ring() # a click beside the ring only closes it
			return
		if map.road_tool:
			if mb.button_index == MOUSE_BUTTON_LEFT:
				map.road_click(mb.shift_pressed)
			elif mb.button_index == MOUSE_BUTTON_RIGHT and map.road_drawing():
				map.road_cancel()
		elif mb.button_index == MOUSE_BUTTON_LEFT:
			audio.play("plop_high")
			# Spearmen and villagers first: they stand in front of buildings and ground.
			var cam := cam_rig.camera
			var si := map.spearmen().pick(cam.project_ray_origin(mb.position),
				cam.project_ray_normal(mb.position), cam.global_basis.y)
			if si >= 0:
				map.set_selected_building(null)
				map.villagers().select_worker(-1)
				map.spearmen().select(si)
				return
			map.spearmen().select(-1)
			var wi := map.villagers().pick_worker(cam.project_ray_origin(mb.position),
				cam.project_ray_normal(mb.position), cam.global_basis.y)
			if wi >= 0:
				map.set_selected_building(null)
				map.villagers().select_worker(wi)
				return
			map.villagers().select_worker(-1)
			var b := _pick_building(mb.position)
			if b:
				map.set_selected_building(b)
				return
			map.set_selected(_pick(mb.position))
			# The villager walks to the clicked spot.
			var hit: Variant = _ground(mb.position)
			if hit != null:
				var p: Vector3 = hit
				villager.walk_to(Vector2(p.x, p.z))


func _cell_at(hit: Variant) -> WorldCell:
	if hit == null:
		return null
	var p: Vector3 = hit
	var id := map.generator.cell_at(Vector2(p.x, p.z))
	return map.cells[id] if id >= 0 and map.cells[id].playable else null


## With a spearman selected: right-clicking a building or someone (another
## spearman, a villager, the player) makes it his charge - a monster nest,
## he attacks it; with `all` (Shift) every spearman gets it. False if there
## was nothing to guard under the cursor (or no spearman selected).
func _assign_click(screen_pos: Vector2, all := false) -> bool:
	var sp := map.spearmen()
	if sp.selected() < 0:
		return false
	var cam := cam_rig.camera
	var o := cam.project_ray_origin(screen_pos)
	var d := cam.project_ray_normal(screen_pos)
	var up := cam.global_basis.y
	var target: Object = sp.man(sp.pick(o, d, up))
	if target == null:
		target = map.villagers().worker(map.villagers().pick_worker(o, d, up))
	if target == null and villager.ray_distance(o, d, up) >= 0.0:
		target = villager
	if target == null:
		target = map.nests().pick(o, d)
	if target == null:
		target = _pick_building(screen_pos)
	if target == null or target == sp.man(sp.selected()):
		return false
	if all:
		for i in sp.count():
			sp.assign(i, target) # (not the one it is: assign skips him)
	else:
		sp.assign(sp.selected(), target)
	audio.play("plop_high")
	return true


func _ground(screen_pos: Vector2) -> Variant:
	var cam := cam_rig.camera
	return map.raycast_ground(cam.project_ray_origin(screen_pos), cam.project_ray_normal(screen_pos))


func _pick_building(screen_pos: Vector2) -> WorldBuilding:
	var cam := cam_rig.camera
	return map.pick_building(cam.project_ray_origin(screen_pos), cam.project_ray_normal(screen_pos))


func _pick(screen_pos: Vector2) -> WorldCell:
	var cam := cam_rig.camera
	return map.pick(cam.project_ray_origin(screen_pos), cam.project_ray_normal(screen_pos))


## Prints frame time and render stats (dev check for --perf).
func _perf_report() -> void:
	for i in 60:
		await get_tree().process_frame
	var t0 := Time.get_ticks_usec()
	for i in 120:
		await get_tree().process_frame
	var ms := (Time.get_ticks_usec() - t0) / 120000.0
	print("PERF frame %.1f ms (%.0f fps) draw_calls %d objects %d primitives %d" % [ms, 1000.0 / ms,
		Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME),
		Performance.get_monitor(Performance.RENDER_TOTAL_OBJECTS_IN_FRAME),
		Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)])
	get_tree().quit()


## Dev check for --zonetest: plans the first cell in reach that has a valid
## option, then opens the ring on the next one (--zonetest=ok / =locked also
## hovers an available / locked button), framed on the lord. Prints the reach
## and options.
func _zone_test() -> void:
	var lp := villager.map_position()
	cam_rig.set_view(Vector3(lp.x, 0.0, lp.y), deg_to_rad(30.0), float(_user_args().get("zoom", "32")))
	for i in 5:
		await get_tree().process_frame
	print("ZONES lord cell %d reach %s" % [zones.lord_cell, zones.reach])
	# Cells in reach with something available: plan the first (if there are
	# two or more), open the ring on the last.
	var usable: Array[int] = []
	for id in zones.reach:
		var opts := zones.options(id)
		print("  cell %d %s: %s" % [id, map.cells[id].terrain_name(), opts])
		if opts.any(func(o: Dictionary) -> bool: return o.ok and o.id != ""):
			usable.append(id)
	if usable.size() >= 2:
		var first := zones.options(usable[0]).filter(func(o: Dictionary) -> bool: return o.ok)
		zones.plan(usable[0], first[0].id)
	if not usable.is_empty():
		_open_ring(usable[-1])
		# --zonetest=ok / =locked: hover an available / locked button.
		var mode := String(_user_args().get("zonetest", ""))
		if mode != "":
			zone_ring.debug_hover(zone_ring.first_button(mode == "ok"))
	for i in 10:
		await get_tree().process_frame


## Simulates the road tool with real mouse events (dev check for --roadtest).
func _road_test() -> void:
	await get_tree().process_frame
	var cam := cam_rig.camera
	map.set_road_tool(true)
	# Route: start, two waypoints - each click builds the segment to it.
	var targets := [Vector3(-30, 0, 10), Vector3(10, 0, 25), Vector3(35, 0, -5), Vector3(-5, 0, -30)]
	for t: Vector3 in targets:
		var wp := Vector3(t.x, map.generator.surface_at(Vector2(t.x, t.z)), t.z)
		var screen := cam.unproject_position(wp)
		var mm := InputEventMouseMotion.new()
		mm.position = screen
		Input.parse_input_event(mm)
		await get_tree().process_frame
		var click := InputEventMouseButton.new()
		click.button_index = MOUSE_BUTTON_LEFT
		click.pressed = true
		click.position = screen
		Input.parse_input_event(click)
		await get_tree().process_frame
	# Hover somewhere new to show the live preview from the last point.
	var mm2 := InputEventMouseMotion.new()
	mm2.position = cam.unproject_position(Vector3(-40, map.generator.surface_at(Vector2(-40, -20)), -20))
	Input.parse_input_event(mm2)
	await get_tree().process_frame
	print("ROADS built edges: ", map.generator.roads.size())


## Feeds real input events through the camera (dev check for --camtest).
func _camera_test() -> void:
	await get_tree().process_frame
	var center := get_viewport().get_visible_rect().size * 0.5
	var target := center + Vector2(300, 120)
	var before := cam_rig.position
	for i in 8: # zoom toward a point right of center
		var wheel := InputEventMouseButton.new()
		wheel.button_index = MOUSE_BUTTON_WHEEL_UP
		wheel.pressed = true
		wheel.position = target
		Input.parse_input_event(wheel)
		await get_tree().process_frame
	for i in 40:
		await get_tree().process_frame
	print("CAM zoom-to-cursor moved rig ", before, " -> ", cam_rig.position,
		" pixel_scale ", cam_rig.pixel_scale, " cam size ", cam_rig.camera.size,
		" texel ", cam_rig.camera.size * cam_rig.pixel_scale / get_viewport().get_visible_rect().size.y)
	# Right-drag (grab ground) then middle-drag (rotate + tilt).
	for btn in [MOUSE_BUTTON_RIGHT, MOUSE_BUTTON_MIDDLE]:
		var press := InputEventMouseButton.new()
		press.button_index = btn
		press.pressed = true
		press.position = center
		Input.parse_input_event(press)
		for i in 10:
			var mm := InputEventMouseMotion.new()
			mm.position = center + Vector2(i * 12, i * 4)
			mm.relative = Vector2(12, 4)
			Input.parse_input_event(mm)
			await get_tree().process_frame
		var rel := InputEventMouseButton.new()
		rel.button_index = btn
		rel.pressed = false
		Input.parse_input_event(rel)
		for i in 40:
			await get_tree().process_frame
		print("CAM after drag ", btn, ": pos ", cam_rig.position, " yaw ", rad_to_deg(cam_rig.rotation.y))


func _take_shot(path: String) -> void:
	for i in int(_user_args().get("frames", "30")): # --frames=n: wait n frames (default 30)
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	if _user_args().has("lowres"):
		# Raw low-res render (before upscale) - used to verify texel stability.
		img = ($PixelView/LowRes as SubViewport).get_texture().get_image()
		img.save_png(path)
		print("SHOT ", path)
		get_tree().quit()
		return
	# Low-res pixel viewport: upscale crisply so the shot is easy to inspect.
	if img.get_width() < 800:
		var f := int(ceil(1280.0 / img.get_width()))
		img.resize(img.get_width() * f, img.get_height() * f, Image.INTERPOLATE_NEAREST)
	img.save_png(path)
	print("SHOT ", path)
	if _user_args().has("burst"):
		# --burst=n:dt: n more shots dt seconds apart (<path>_1.png ...), to
		# see an animation play.
		var bs := String(_user_args().burst).split(":")
		for k in range(1, int(bs[0]) + 1):
			await get_tree().create_timer(float(bs[1]) if bs.size() > 1 else 0.1, true, false, true).timeout
			await RenderingServer.frame_post_draw
			var bi := get_viewport().get_texture().get_image()
			var bp := path.get_basename() + "_%d.png" % k
			bi.save_png(bp)
			print("SHOT ", bp)
	get_tree().quit()


static func _user_args() -> Dictionary:
	var out := {}
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--"):
			var kv := a.substr(2).split("=", true, 1)
			out[kv[0]] = kv[1] if kv.size() > 1 else ""
	return out


## Dev (--shoresurvey): see the comment where it is called.
func _shore_survey(prefix: String) -> void:
	for i in 3:
		await get_tree().process_frame
	var v := map.village()
	var cam_yaw := deg_to_rad(START_YAW)
	var sc := map.generator.settings.cell_size / 6.0 * WorldVillage.SCALE * v._style_scale("fishers")
	var count := {"front": 0, "side": 0, "back": 0}
	var pick := {}
	var vc := map.village_center()
	var all_placed: Array = []
	for o in v.buildings:
		all_placed.append(o.footprint)
	for c in map.cells:
		if not c.playable or c.rim or c.cell_type != Buildings.CellType.NONE:
			continue
		var area := v.build_area(c)
		if area.size() < 3:
			continue
		var spot: Array = v._find_shore_spot(c, area, WorldVillage.SHORE_HUT, sc, all_placed)
		if spot.is_empty():
			continue
		var r := absf(wrapf(float(spot[1]) - cam_yaw, -PI, PI))
		var k := "front" if r < PI * 0.25 else ("back" if r > PI * 0.75 else "side")
		count[k] += 1
		count[String(spot[3]).get_file()] = count.get(String(spot[3]).get_file(), 0) + 1
		if not pick.has(k) or c.centroid.distance_to(vc) < map.cells[pick[k]].centroid.distance_to(vc):
			pick[k] = c.id
	print("SURVEY fishers facing (start camera): %s" % count)
	for k: String in pick:
		var id: int = pick[k]
		zones.plan(id, "fishers")
		construction.finish_now(id)
		var wb: WorldBuilding = v.buildings[v.buildings.size() - 1]
		var p := wb.node.position
		cam_rig.set_view(Vector3(p.x, 0.0, p.z), cam_yaw, 9.0)
		for i in 40:
			await get_tree().process_frame
		await RenderingServer.frame_post_draw
		var img := get_viewport().get_texture().get_image()
		if img.get_width() < 800:
			var f := int(ceil(1280.0 / img.get_width()))
			img.resize(img.get_width() * f, img.get_height() * f, Image.INTERPOLATE_NEAREST)
		img.save_png("%s_%s.png" % [prefix, k])
		print("SURVEY %s: cell %d yaw %.0f deg -> %s_%s.png" % [k, id, rad_to_deg(wb.node.rotation.y), prefix, k])
