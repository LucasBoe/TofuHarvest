extends Node3D
## Entry point: wires the world map, camera, light, audio and HUD together.
## The HUD is a resource bar at the top with speed buttons on its right
## (styled by ui/default_theme.tres).
##
## Controls:
##   WASD / screen edges: pan   Middle-drag: drag map   Right-drag: rotate + tilt
##   Left click (no drag) on the ground: open the building ring on any
##      eligible cell (the player and spearmen stay selected)
##   Hover: free building spots near the cursor show   Alt: show them all
##   Q/E: rotate   R/F: tilt   Wheel: zoom to cursor   Shift: fast   Home: reset
##   B: road tool (click to start, click to build, Shift+click removes,
##      Esc / right click cancels)
##   G: grid   H: heat   1-4: speed 1x/2x/4x/8x   P: pause
##   Esc: close / cancel / deselect, else the pause menu (settings: fog
##        layers, god rays, zoom clouds, distance fog)
##   V: cycle trees (debug)   N: new map
##   Left click the player / Space: select him (Space also follows him,
##   C only follows); then right click: he rides there (onto a storage: to
##   its door, to look in). Left click a unit or building selects that.
##   Left click a spearman: select him (Shift+click: add / remove one or
##   the player; left-drag: box-select several, the player too); then right
##   click a building or someone (the player, a villager, a spearman): they
##   guard it. Selected with the player, they escort him where he rides.
##   Units under the cursor get a light outline, selected ones a gold one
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
##   --nofow                no fog of war (the whole map and every monster shown)
##   --seltest[=box|player|assign|ring|near]  box-select the spearmen and player (near: click beside him) with simulated mouse events
@onready var map: WorldMap = $WorldMap
@onready var cam_rig: CameraController = $CameraRig

var day_night: DayNightCycle
var villager: PlayerRider
var audio: AudioManager
var zones: WorldZones
var zone_ring: ZoneRing
## Ghost markers on the free building spots (near the cursor; all with Alt).
var spots: WorldSpots
## Dev (--spots=all): show every spot without holding Alt.
var _all_spots := false
var construction: WorldConstruction
## Esc menu: pauses the game; holds the settings.
var pause_menu: PauseMenu
## The stored building materials, shown on the storages' decks.
var storage: WorldStorage
## A click on a storage rides the player there; a bubble lists what it holds.
var storage_visit: WorldStorageVisit
## The neighbouring hamlet's folk (the one by the well has a word to say).
var hamlet_folk: WorldHamletFolk
## Right press position: a release close to it is a click; once dragged past
## CLICK_SLOP it is a drag (it turns the view) and no click any more.
var _rmb_down := Vector2(-1, -1)
const CLICK_SLOP := 6.0
## Cell the ring is open on, and its spot peg (WorldSpots.NONE: the cell).
var _ring_cell := -1
var _ring_spot := WorldSpots.NONE
## Left press position: a release close to it is a click, a drag past
## CLICK_SLOP draws a selection box (spearmen).
var _lmb_down := Vector2(-1, -1)
var _boxing := false
var _box: SelectionBox
var _pixel_view: PixelView
## The unit under the cursor: {kind: "spearman" / "villager" / "player",
## index, sprite}, or empty.
var _hover_unit := {}
## Every kind of unit that can be hovered and picked.
const UNIT_KINDS := ["spearman", "villager", "player"]
## The cursor is over the HUD: nothing in the world is hovered.
var _mouse_over_ui := false
## Where the cursor last moved to (window pixels).
var _mouse_pos := Vector2(-1000, -1000)
## A unit counts as under the cursor this far (window pixels) outside its
## sprite's frame - the small figures are easy to miss.
const PICK_SLACK := 10.0
## A click that hits nothing else takes the player this far (window pixels)
## outside his frame - or half his height, when zoomed in closer.
const PLAYER_NEAR_PX := 36.0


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
	_pixel_view = pixel_view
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
		# The spot peg a left click would take (selected look: the ring's).
		var peg: Node3D = spots.focus_node() if spots else null
		if peg:
			t.append([peg, spots.chosen != WorldSpots.NONE, true]) # (no line at its foot)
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
	_setup_fog_of_war(pixel_view, args.has("nofow"))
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
	# The hamlet's folk: their "!" on the hearts' layer, the bubble on the HUD.
	hamlet_folk = WorldHamletFolk.new()
	hamlet_folk.name = "HamletFolk"
	map.add_child(hamlet_folk)
	hamlet_folk.setup(map, villager, hearts, pixel_view.render_camera(), cam_rig, get_node("HUD"))
	_box = SelectionBox.new()
	_box.name = "SelectionBox"
	_box.grid = cam_rig.pixel_scale
	get_node("HUD").add_child(_box)
	_build_zones()
	spots.focus_changed.connect(func() -> void: outline.call(null))
	# Looking into a storage: its bubble on the HUD.
	storage_visit = WorldStorageVisit.new()
	storage_visit.name = "StorageVisit"
	map.add_child(storage_visit)
	storage_visit.setup(storage, villager, pixel_view.render_camera(), cam_rig, get_node("HUD"))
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
			map.spearmen().select(-1)
			villager.selected = false)
	# The player is selected like the units: a villager (also picked from a
	# building's panel) lets go of him. Spearmen can be selected with him.
	map.villagers().selected_changed.connect(func(i: int) -> void:
		if i >= 0:
			villager.selected = false)
	map.generated.connect(func(_s: Dictionary) -> void: villager.selected = false)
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
	if args.has("hamlet"):
		# Dev: the hamlet up close; --hamlet=talk puts the player by the one
		# with something to say (the bubble opens), --hamlet=near a few steps off.
		var hc := map.village().hamlet_center
		if args.hamlet == "talk" or args.hamlet == "near":
			villager.teleport(map.player_paths.walkable_position(hc + (Vector2(2.3, 2.0) if args.hamlet == "talk" else Vector2(4.5, 4.0))))
		cam_rig.set_view(Vector3(hc.x, 0.0, hc.y + 1.0), deg_to_rad(START_YAW), float(args.get("zoom", "14")))
	if args.has("road"):
		# Dev: the old road between the village and the hamlet, both in view.
		var vl := map.village()
		var mid := (vl.center + vl.hamlet_center) * 0.5
		var span := vl.center.distance_to(vl.hamlet_center)
		print("ROAD village %s hamlet %s edges %d forest %.2f" % [vl.center, vl.hamlet_center,
			vl.road_edges.size(), vl._forest_share(vl.road_edges)])
		cam_rig.set_view(Vector3(mid.x, 0.0, mid.y), deg_to_rad(float(args.road) if args.road != "" else START_YAW),
			float(args.get("zoom", str(span * 1.1))))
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
	if args.has("stock"):
		# Dev: N more wood and reed, lying by the village centre (e.g. to
		# queue many boats).
		var sc := map.village_center()
		for res in ["wood", "reed"]:
			storage.deposit(res, int(args.stock), sc, null, true)
	if args.has("boats"):
		# Dev: queue N boats at the first fishers hut (e.g. --build=fishers
		# --boats=2), select it (its panel shows the queue) and frame it.
		for b in map.village().buildings:
			if b.def_id == "fishers" and is_instance_valid(b.node):
				map.villagers().queue_boat(b, int(args.boats))
				map.set_selected_building(b)
				var bp := b.node.position
				cam_rig.set_view(Vector3(bp.x, 0.0, bp.z), deg_to_rad(START_YAW), float(args.get("zoom", "12")))
				print("BOATS queued %s at %s" % [args.boats, b.display_name()])
				break
	if args.has("train"):
		# Dev: queue N spearmen at the first training camp (e.g.
		# --build=training_camp --train=2), select it (not with --follow:
		# its outline would hide the recruits) and frame it.
		for b in map.village().buildings:
			if b.def_id == "training_camp" and is_instance_valid(b.node):
				map.villagers().queue_training(b, int(args.train))
				if not args.has("follow"):
					map.set_selected_building(b)
				var bp := b.node.position
				cam_rig.set_view(Vector3(bp.x, 0.0, bp.z), deg_to_rad(START_YAW), float(args.get("zoom", "12")))
				print("TRAIN queued %s at %s" % [args.train, b.display_name()])
				break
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
		for b in map.village().buildings:
			if b.def_id == "fishers":
				print("BOATS %s stock boat %d" % [map.villagers().boat_info(b), map.economy.amount("boat")])
			if b.def_id == "training_camp":
				print("TRAIN %s spearmen %d" % [map.villagers().training_info(b), map.spearmen().count()])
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
	if args.has("spots"):
		await _spots_test(String(args.spots))
	if args.has("storevisit"):
		await _storage_visit_test()
	if args.has("roadtest"):
		await _road_test()
	if args.has("camtest"):
		await _camera_test()
	if args.has("seltest"):
		await _selection_test(String(args.seltest))
	if args.has("settings"):
		pause_menu.open() # dev: shoot the Esc menu's settings page
		pause_menu._show_settings(true)
	if args.has("shot"):
		_take_shot(String(args.shot))


## Fog of war: we see what our people see - the player, the villagers out,
## the spearmen, and a little around every building. Never-seen ground is
## dark, seen ground out of sight dimmed, and monsters show only in sight.
func _setup_fog_of_war(pixel_view: PixelView, off: bool) -> void:
	var fog := map.fog_of_war()
	fog.enabled = not off
	fog.sources = func() -> Dictionary:
		var s := {}
		var vp := villager.map_position()
		s[villager] = Vector3(vp.x, vp.y, FogOfWar.SIGHT_PLAYER)
		var people := map.villagers().outdoor()
		for w: Object in people:
			var p: Vector2 = people[w]
			s[w] = Vector3(p.x, p.y, FogOfWar.SIGHT_VILLAGER)
		var men := map.spearmen().people()
		for m: Object in men:
			var p: Vector2 = men[m]
			s[m] = Vector3(p.x, p.y, FogOfWar.SIGHT_SPEARMAN)
		for b in map.village().buildings:
			if is_instance_valid(b.node):
				var bp := b.node.global_position
				s[b] = Vector3(bp.x, bp.z, FogOfWar.SIGHT_BUILDING)
		return s
	map.monsters().seen = fog.seen
	var shade := FogOfWarShade.new()
	shade.name = "FogOfWarShade"
	shade.fog = fog
	pixel_view.add_camera_child(shade)


## Pixel mouse cursor at 2x (nearest). The OS cursor is in logical points, so
## HiDPI screens double it already.
func _set_cursor() -> void:
	var img: Image = (load("res://sprites/ui/cursor-pixel.png") as Texture2D).get_image()
	img.resize(img.get_width() * 2, img.get_height() * 2, Image.INTERPOLATE_NEAREST)
	Input.set_custom_mouse_cursor(ImageTexture.create_from_image(img), Input.CURSOR_ARROW, Vector2.ZERO)


## The Esc pause menu and its settings: the master volume (25% by default),
## one switch per fog layer, the god rays, the clouds when zoomed far out and
## the distance fog (saved, applied on start).
func _build_pause_menu(pixel_view: PixelView) -> void:
	pause_menu = PauseMenu.new()
	pause_menu.name = "PauseMenu"
	add_child(pause_menu)
	pause_menu.add_slider("audio", "master_volume", "Volume", 0.25,
		func(v: float) -> void: AudioServer.set_bus_volume_linear(0, v))
	pause_menu.add_separator()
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
	spots = WorldSpots.new()
	spots.name = "Spots"
	map.add_child(spots)
	spots.setup(zones)
	spots.explored = map.fog_of_war().explored
	construction.sites_changed.connect(spots.invalidate_cell)
	map.generated.connect(func(_s: Dictionary) -> void:
		_close_ring()
		construction.setup(map.village())
		storage.setup(map.village(), map.economy, map.generator)
		zones.setup(map.generator, map.grid_overlay(), map.village())
		spots.setup(zones))
	zone_ring = ZoneRing.new()
	zone_ring.name = "ZoneRing"
	zone_ring.camera = cam_rig.camera
	zone_ring.economy = map.economy
	get_node("HUD").add_child(zone_ring)
	zone_ring.hovered.connect(func(b: String) -> void: zones.preview(_ring_cell, b))
	zone_ring.picked.connect(func(b: String) -> void:
		zones.plan(_ring_cell, b, _ring_spot)
		if b != "":
			spots.consume(_ring_spot) # the site's flag grows out of it
		audio.play("builder_placing"))
	zone_ring.closed.connect(func() -> void:
		zones.active = false
		zones.preview(-1, "")
		_ring_cell = -1
		_ring_spot = WorldSpots.NONE
		spots.chosen = WorldSpots.NONE)


## Opens the building ring on cell `id`: on its spot peg `spot` (Vector3(x,
## z, yaw), WorldSpots - the building goes exactly there), or, for a cell
## without pegs, on its middle. False if there is nothing to build there.
func _open_ring(id: int, spot := WorldSpots.NONE) -> bool:
	var opts := zones.options(id) if spot == WorldSpots.NONE else zones.options_at(id, spot)
	if opts.is_empty():
		return false
	var c := map.cells[id]
	_ring_cell = id
	_ring_spot = spot
	spots.chosen = spot
	zones.active = true
	var at := c.centroid if spot == WorldSpots.NONE else Vector2(spot.x, spot.y)
	zone_ring.open(Vector3(at.x, map.generator.surface_at(at), at.y), opts, c.terrain_name())
	audio.play("plop_high")
	return true


func _close_ring() -> void:
	if zone_ring and zone_ring.is_open():
		zone_ring.close()


## Left click (not a drag) on the ground: open the building ring immediately,
## regardless of the lord's position - on the nearest spot peg in the cell
## (the one outlined), else on the cell. False if it didn't open.
func _zone_click(screen_pos: Vector2) -> bool:
	_close_ring()
	var c := _pick(screen_pos)
	if c == null:
		return false
	var hit: Variant = _ground(screen_pos)
	var spot := WorldSpots.NONE
	if hit != null:
		var hp := hit as Vector3
		spot = spots.spot_near(Vector2(hp.x, hp.z))
		if spot != WorldSpots.NONE and map.generator.cell_at(Vector2(spot.x, spot.y)) != c.id:
			spot = WorldSpots.NONE # (the ray picked a neighbour)
	return _open_ring(c.id, spot)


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
	_update_unit_outlines()
	villager.night = map.heat().night
	zones.set_lord_position(villager.map_position())
	spots.show_all = _all_spots or Input.is_physical_key_pressed(KEY_ALT)
	# (Over a unit - or beside the player - a click takes it, not a peg.)
	spots.suppressed = zone_ring.is_open() or map.road_tool or _mouse_over_ui or not _hover_unit.is_empty()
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
				KEY_SPACE:
					_select_player()
					cam_rig.follow(villager)
				KEY_C:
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
					elif villager.selected or map.spearmen().selected() >= 0:
						villager.selected = false
						map.spearmen().select(-1)
					elif map.villagers().selected_worker() >= 0:
						map.villagers().select_worker(-1)
					elif map.selected_building or map.selected:
						map.set_selected_building(null)
						map.set_selected(null)
					else:
						pause_menu.open()
	elif event is InputEventMouseMotion:
		_mouse_over_ui = false
		var mpos := (event as InputEventMouseMotion).position
		# Left-dragged past the slop: a selection box.
		if _lmb_down.x >= 0.0 and not _boxing and mpos.distance_to(_lmb_down) > CLICK_SLOP:
			_boxing = true
		if _boxing:
			_box.show_box(_lmb_down, mpos)
		# Right-dragged past the slop: turning the view, not an order.
		if _rmb_down.x >= 0.0 and mpos.distance_to(_rmb_down) > CLICK_SLOP:
			_rmb_down = Vector2(-1, -1)
		var hit: Variant = _ground(mpos)
		map.set_cursor(hit)
		spots.set_cursor(hit)
		if map.road_tool:
			map.road_hover(hit)
		else:
			# Units first, then buildings: hovering one also hovers the cell
			# it stands in.
			_hover_unit = _unit_at(mpos, UNIT_KINDS)
			var b := _pick_building(mpos) if _hover_unit.is_empty() and not _boxing else null
			map.set_hovered_building(b)
			map.set_hovered(map.cells[b.cell_id] if b else _cell_at(hit))
	elif event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_RIGHT and not map.road_tool:
			# Right drag turns the view (CameraController); a click gives the
			# selected units their orders.
			if mb.pressed:
				_rmb_down = mb.position
			elif _rmb_down.x >= 0.0 and mb.position.distance_to(_rmb_down) <= CLICK_SLOP:
				_close_ring()
				_command_click(mb.position, mb.shift_pressed)
			if not mb.pressed:
				_rmb_down = Vector2(-1, -1)
			return
		if mb.button_index == MOUSE_BUTTON_LEFT and not mb.pressed:
			# Released: the end of a box, or a click.
			if _boxing:
				_finish_box(mb.shift_pressed)
			elif _lmb_down.x >= 0.0:
				_left_click(mb.position, mb.shift_pressed)
			_lmb_down = Vector2(-1, -1)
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
			_lmb_down = mb.position # (acts on release: a click, or a box)


func _input(event: InputEvent) -> void:
	# Cleared again in _unhandled_input - unless the HUD took the motion.
	if event is InputEventMouseMotion:
		_mouse_over_ui = true
		_mouse_pos = (event as InputEventMouseMotion).position


## Left click (released close to where it was pressed): the player, a
## spearman or a villager is selected (Shift+click: the player or a spearman
## joins or leaves the selection), else a building. On the ground the
## building ring opens (else the cell is selected) - the player and the
## spearmen stay selected.
func _left_click(pos: Vector2, shift: bool) -> void:
	var sp := map.spearmen()
	# Units first: they stand in front of buildings and ground.
	var u := _unit_at(pos, UNIT_KINDS)
	var b := _pick_building(pos) if u.is_empty() else null
	if u.is_empty() and b == null:
		u = _near_player(pos) # (a miss beside him: he was meant)
	if u.is_empty() and b == null:
		map.villagers().select_worker(-1)
		map.set_selected(_pick(pos))
		if not _zone_click(pos): # (the ring plops itself)
			audio.play("plop_high")
		return
	audio.play("plop_high")
	match u.get("kind", ""):
		"player":
			if shift:
				map.set_selected_building(null)
				map.villagers().select_worker(-1)
				villager.selected = not villager.selected
			else:
				_select_player()
		"spearman":
			map.set_selected_building(null)
			map.villagers().select_worker(-1)
			if shift:
				sp.toggle(u["index"])
			else:
				villager.selected = false
				sp.select(u["index"])
		"villager":
			map.set_selected_building(null)
			sp.select(-1)
			map.villagers().select_worker(u["index"]) # (lets go of the player)
		_:
			map.set_selected_building(b) # (lets go of the player and spearmen)


## Selects only the player (left click on him, Space): right clicks then
## ride him about. Selecting a villager, a building or (without Shift) a
## spearman lets go of him again.
func _select_player() -> void:
	map.set_selected_building(null)
	map.villagers().select_worker(-1)
	map.spearmen().select(-1)
	villager.selected = true


## Right click: orders for whoever is selected - the spearmen guard what is
## under the cursor (_assign_click; `all`: every spearman), the player rides
## there (_ride_click). Spearmen selected with him, given nothing to guard,
## escort him.
func _command_click(screen_pos: Vector2, all: bool) -> void:
	var guarding := _assign_click(screen_pos, all)
	if not villager.selected:
		return
	if not guarding:
		var sp := map.spearmen()
		for i in sp.selection():
			if sp.man(i).charge != villager:
				sp.assign(i, villager)
	_ride_click(screen_pos)
	if not guarding: # (else _assign_click plopped)
		audio.play("plop_high")


## The player rides to the spot - onto a storage, to its door to look in
## (its bubble opens there).
func _ride_click(screen_pos: Vector2) -> void:
	var b := _pick_building(screen_pos)
	if b and storage.storages().has(b):
		storage_visit.visit(b)
		return
	var hit: Variant = _ground(screen_pos)
	if hit == null:
		return
	var p: Vector3 = hit
	storage_visit.end()
	villager.walk_to(Vector2(p.x, p.z))


## A selection box was dragged: the spearmen and the player in it are
## selected (Shift: added to those selected). An empty box clears the
## selection (Shift: keeps it).
func _finish_box(add: bool) -> void:
	var picked := _spearmen_in(_box.box())
	var player := _in_box(villager.sprite(), _box.box())
	_box.hide_box()
	_boxing = false
	if picked.is_empty() and not player and add:
		return
	if not picked.is_empty() or player:
		map.set_selected_building(null)
		map.villagers().select_worker(-1)
		audio.play("plop_high")
	map.spearmen().select_many(picked, add)
	villager.selected = player or (add and villager.selected)


## Spearmen whose figure's middle lies in `box` (window pixels).
func _spearmen_in(box: Rect2) -> Array[int]:
	var out: Array[int] = []
	var sp := map.spearmen()
	for i in sp.count():
		if _in_box(sp.man(i).sprite, box):
			out.append(i)
	return out


## The player as a picked unit ({kind, index, sprite}) if screen point `p`
## is near him (PLAYER_NEAR_PX), else empty. For clicks that hit nothing.
func _near_player(p: Vector2) -> Dictionary:
	var r := _screen_rect(villager.sprite(), cam_rig.camera)
	if r.size == Vector2.ZERO or not r.grow(maxf(PLAYER_NEAR_PX, r.size.y * 0.5)).has_point(p):
		return {}
	return {"kind": "player", "index": -1, "sprite": villager.sprite()}


## Whether billboard sprite `s`'s figure has its middle in `box` (window
## pixels).
func _in_box(s: Sprite3D, box: Rect2) -> bool:
	var r := _screen_rect(s, cam_rig.camera)
	return r.size != Vector2.ZERO and box.grow(4.0).has_point(r.get_center())


## The unit under screen point `p` among `kinds` ("spearman", "villager",
## "player"): {kind, index, sprite} - the nearest whose sprite's frame is
## within PICK_SLACK window pixels; empty if none.
func _unit_at(p: Vector2, kinds: Array) -> Dictionary:
	var cam := cam_rig.camera
	var best := {}
	var best_score := INF
	for c: Dictionary in _units(kinds):
		var r := _screen_rect(c.sprite, cam)
		if r.size == Vector2.ZERO:
			continue
		var dx := maxf(maxf(r.position.x - p.x, 0.0), p.x - r.end.x)
		var dy := maxf(maxf(r.position.y - p.y, 0.0), p.y - r.end.y)
		var d := Vector2(dx, dy).length()
		if d > PICK_SLACK:
			continue
		# The closest frame wins; among frames under the cursor, the
		# closest middle.
		var score := d * 100.0 + p.distance_to(r.get_center())
		if score < best_score:
			best_score = score
			best = c
	return best


## The units of `kinds` that are out (shown): [{kind, index, sprite}].
func _units(kinds: Array) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if kinds.has("spearman"):
		var sp := map.spearmen()
		for i in sp.count():
			out.append({"kind": "spearman", "index": i, "sprite": sp.man(i).sprite})
	if kinds.has("villager"):
		var vs := map.villagers()
		for i in vs.population():
			var w := vs.worker(i)
			if w and w.sprite.visible:
				out.append({"kind": "villager", "index": i, "sprite": w.sprite})
	if kinds.has("player") and villager.sprite():
		out.append({"kind": "player", "index": -1, "sprite": villager.sprite()})
	return out


## Where billboard sprite `s` covers the screen (its whole frame, window
## pixels); empty if it isn't shown.
func _screen_rect(s: Sprite3D, cam: Camera3D) -> Rect2:
	if not is_instance_valid(s) or not s.is_visible_in_tree():
		return Rect2()
	var ab := s.get_aabb()
	var k := s.global_basis.get_scale()
	var c := s.global_position + cam.global_basis.x * (ab.get_center().x * k.x) \
		+ cam.global_basis.y * (ab.get_center().y * k.y)
	var per_unit := get_viewport().get_visible_rect().size.y / maxf(cam.size, 0.01)
	var half := Vector2(ab.size.x * k.x, ab.size.y * k.y) * 0.5 * per_unit
	return Rect2(cam.unproject_position(c) - half, half * 2.0)


## Outlines on units like the buildings': gold around the selected spearmen,
## villager or player, warm white around the one under the cursor (or, while
## a box is dragged, the spearmen and player in it).
func _update_unit_outlines() -> void:
	if _pixel_view == null:
		return
	var sp := map.spearmen()
	if _mouse_over_ui or map.road_tool or _boxing or zone_ring.is_open():
		_hover_unit = {}
	else:
		# (Units walk under a still cursor too.)
		_hover_unit = _unit_at(_mouse_pos, UNIT_KINDS)
		if _hover_unit.is_empty() and map.hovered_building == null:
			_hover_unit = _near_player(_mouse_pos) # (what a click there takes)
		if not _hover_unit.is_empty() and map.hovered_building:
			map.set_hovered_building(null)
	var targets := []
	var shown := {}
	for i in sp.selection():
		targets.append([sp.man(i).sprite, true])
		shown[sp.man(i).sprite] = true
	var w := map.villagers().worker(map.villagers().selected_worker())
	if w and w.sprite.visible:
		targets.append([w.sprite, true])
		shown[w.sprite] = true
	if villager.selected and villager.sprite():
		targets.append([villager.sprite(), true])
		shown[villager.sprite()] = true
	if _boxing:
		for i in _spearmen_in(_box.box()):
			if not shown.has(sp.man(i).sprite):
				targets.append([sp.man(i).sprite, false])
		if not shown.has(villager.sprite()) and _in_box(villager.sprite(), _box.box()):
			targets.append([villager.sprite(), false])
	elif not _hover_unit.is_empty() and not shown.has(_hover_unit.sprite):
		targets.append([_hover_unit.sprite, false])
	_pixel_view.set_sprite_outlines(targets)


func _cell_at(hit: Variant) -> WorldCell:
	if hit == null:
		return null
	var p: Vector3 = hit
	var id := map.generator.cell_at(Vector2(p.x, p.z))
	return map.cells[id] if id >= 0 and map.cells[id].playable else null


## With spearmen selected: right-clicking a building or someone (another
## spearman, a villager, the player) makes it their charge - a monster nest,
## they attack it; with `all` (Shift) every spearman gets it. False if there
## was nothing to guard under the cursor (or no spearman selected).
func _assign_click(screen_pos: Vector2, all := false) -> bool:
	var sp := map.spearmen()
	var chosen := sp.selection()
	if chosen.is_empty():
		return false
	var cam := cam_rig.camera
	var target: Object = null
	var u := _unit_at(screen_pos, UNIT_KINDS)
	match u.get("kind", ""):
		"spearman":
			target = sp.man(u["index"])
		"villager":
			target = map.villagers().worker(u["index"])
		"player":
			target = villager
	if target == null:
		target = map.nests().pick(cam.project_ray_origin(screen_pos), cam.project_ray_normal(screen_pos))
	if target == null:
		target = _pick_building(screen_pos)
	if target == null:
		return false
	var given := false
	for i: int in (range(sp.count()) if all else chosen):
		if sp.man(i) != target: # (not the one it is)
			sp.assign(i, target)
			given = true
	if not given:
		return false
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
		# Ordered on a spot peg (the first cell that has one, not the ring's):
		# the site must stand exactly on it.
		var pid := usable[0]
		for id in usable.slice(0, usable.size() - 1):
			if not spots.free_spots(id).is_empty():
				pid = id
				break
		var pegs := spots.free_spots(pid)
		var at0 := pegs[0] if not pegs.is_empty() else WorldSpots.NONE
		var opts0 := zones.options(pid) if at0 == WorldSpots.NONE else zones.options_at(pid, at0)
		var first := opts0.filter(func(o: Dictionary) -> bool: return o.ok and o.id != "")
		if not first.is_empty():
			zones.plan(pid, first[0].id, at0)
			spots.consume(at0)
			var n: Node3D = map.village()._last_node
			print("PLANNED %s in cell %d on peg %s -> site at %s" % [first[0].id, pid, at0, Vector2(n.position.x, n.position.z)])
	if not usable.is_empty():
		var pegs := spots.free_spots(usable[-1])
		_open_ring(usable[-1], pegs[0] if not pegs.is_empty() else WorldSpots.NONE)
		print("RING cell %d on peg %s" % [usable[-1], _ring_spot])
		# --zonetest=ok / =locked: hover an available / locked button.
		var mode := String(_user_args().get("zonetest", ""))
		if mode != "":
			zone_ring.debug_hover(zone_ring.first_button(mode == "ok"))
	for i in 10:
		await get_tree().process_frame


## Dev check for --spots=hover / =all: the free building spots near a cursor
## put beside the player / all of them, framed on the player. Prints how
## long the background work-out over frames took and its longest frame
## (waits for it up to --prewarm=<s>, default 60), then how long working
## out the rest at once takes.
func _spots_test(mode: String) -> void:
	var lp := villager.map_position()
	cam_rig.set_view(Vector3(lp.x, 0.0, lp.y), deg_to_rad(30.0), float(_user_args().get("zoom", "32")))
	var w0 := Time.get_ticks_usec()
	var wait := float(_user_args().get("prewarm", "60")) * 1e6
	while spots.prewarming() and Time.get_ticks_usec() - w0 < wait:
		await get_tree().process_frame
	print("SPOTS prewarm took %.1f s, longest spots frame %.1f ms" % [
		(Time.get_ticks_usec() - w0) / 1e6, spots.worst_us / 1000.0])
	var t0 := Time.get_ticks_usec()
	var n := 0
	var worst := 0
	for c in map.cells:
		var tc := Time.get_ticks_usec()
		n += spots.free_spots(c.id).size()
		worst = maxi(worst, Time.get_ticks_usec() - tc)
	print("SPOTS %d free spots in %d cells, worked out in %.1f ms (slowest cell %.1f ms)" % [n, map.cells.size(),
		(Time.get_ticks_usec() - t0) / 1000.0, worst / 1000.0])
	if mode == "all":
		_all_spots = true
	else:
		var p := lp + Vector2(4.0, 3.0)
		spots.set_cursor(Vector3(p.x, 0.0, p.y))
	# The pegs rise over real time.
	await get_tree().create_timer(1.0, true, false, true).timeout


## Dev check for --storevisit: builds a storage in the cell nearest the
## village where one fits (if there is none yet), puts a few materials in it,
## selects the player, right-clicks it and waits for him to ride there and
## its bubble to open.
func _storage_visit_test() -> void:
	cam_rig.edge_scroll = false # (the real mouse may rest on the window's edge)
	for i in 3:
		await get_tree().process_frame
	if storage.storages().is_empty():
		var vc := map.village_center()
		var ids := range(map.cells.size())
		ids.sort_custom(func(a: int, c: int) -> bool:
			return map.cells[a].centroid.distance_to(vc) < map.cells[c].centroid.distance_to(vc))
		for id: int in ids:
			if zones.options(id).any(func(o: Dictionary) -> bool: return o.ok and o.id == "storage"):
				zones.plan(id, "storage")
				if construction.has_sites(id):
					construction.finish_now(id)
					break
	var list := storage.storages()
	if list.is_empty():
		print("STOREVISIT no storage fits anywhere")
		return
	var b := list[0]
	var door := WorldStorage.door(b)
	for item: Array in [["wood", 7], ["reed", 12], ["stone", 3]]:
		storage.deposit(item[0], item[1], door, b, true)
	# The player a ride away (his guards with him, out of the way of the click).
	villager.teleport(map.player_paths.walkable_position(door + Vector2(9.0, 5.0)))
	var bp := b.node.position
	cam_rig.set_view(Vector3(bp.x, 0.0, bp.z), deg_to_rad(START_YAW), float(_user_args().get("zoom", "16")))
	for i in 30:
		await get_tree().process_frame
	# Clicked where it shows (not behind someone standing in front of it).
	var box := b.local_box
	var spos := Vector2(-1, -1)
	for fy: float in [0.5, 0.8, 0.3, 0.95]:
		for fx: float in [0.5, 0.25, 0.75]:
			var q := cam_rig.camera.unproject_position(b.node.global_transform * (box.position + box.size * Vector3(fx, fy, 0.5)))
			if spos.x < 0.0 and _unit_at(q, ["spearman", "villager"]).is_empty() and _pick_building(q) == b:
				spos = q
	_select_player()
	_ride_click(spos)
	var t0 := Time.get_ticks_msec()
	var start_d := villager.map_position().distance_to(door)
	while Time.get_ticks_msec() - t0 < 30000 and not storage_visit._bubble.visible:
		await get_tree().process_frame
	print("STOREVISIT rode %.1f -> %.1f from the door, bubble %s after %.1f s" % [
		start_d, villager.map_position().distance_to(door),
		"open" if storage_visit._bubble.visible else "NOT open", (Time.get_ticks_msec() - t0) / 1000.0])
	# Let it pop open.
	await get_tree().create_timer(0.5, true, false, true).timeout
	if _user_args().has("take"):
		# --take=<row>[:<clicks>]: click that row of the bubble (real mouse
		# events) that often, 0.1 s apart: an item of its material into the
		# lord's pack per click (up to his limit), flying onto the horse.
		var bb := storage_visit._bubble
		var take := String(_user_args().take).split(":")
		var row := int(take[0])
		for c in (int(take[1]) if take.size() > 1 else 1):
			var at := bb.get_global_transform() * Vector2(bb._box.x * 0.5,
					bb._box_top() + bb._items_top + (row + 0.5) * bb._item_h)
			var mm := InputEventMouseMotion.new()
			mm.position = at
			Input.parse_input_event(mm)
			await get_tree().process_frame
			for down: bool in [true, false]:
				var click := InputEventMouseButton.new()
				click.button_index = MOUSE_BUTTON_LEFT
				click.pressed = down
				click.position = at
				Input.parse_input_event(click)
				await get_tree().process_frame
			if c < int(take[1] if take.size() > 1 else "1") - 1:
				await get_tree().create_timer(0.1, true, false, true).timeout
		print("STOREVISIT clicked row %d %s times: storage now holds %s" % [row, take[1] if take.size() > 1 else "1", storage.contents(b)])
		if not _user_args().has("burst"): # (with --burst: shoot the flight)
			await get_tree().create_timer(1.0, true, false, true).timeout
			print("STOREVISIT pack %s, bubble rows %d" % [villager.cargo, bb._items.size()])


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


## Dev check for --seltest: drags a selection box over the spearmen and the
## player with real mouse events, then moves the cursor onto the first
## villager out (hover). --seltest=box stops mid-drag (the box and what it
## would take show); --seltest=player hovers the player instead;
## --seltest=assign then right-clicks the villager (both spearmen guard
## them); --seltest=ring left-clicks the ground beside them instead (the
## building ring opens, they stay selected); --seltest=near only clicks
## beside the player (it takes him).
func _selection_test(mode: String) -> void:
	for i in 20:
		await get_tree().process_frame
	var cam := cam_rig.camera
	var sp := map.spearmen()
	var r := _screen_rect(villager.sprite(), cam)
	for i in sp.count():
		r = r.merge(_screen_rect(sp.man(i).sprite, cam))
	r = r.grow(24.0)
	var send := func(e: InputEvent) -> void:
		Input.parse_input_event(e)
		await get_tree().process_frame
	if mode == "near":
		# A click beside the player, on nothing else: it takes him.
		var pr := _screen_rect(villager.sprite(), cam)
		var at := Vector2(-1, -1)
		for off: Vector2 in [Vector2(-30, 0), Vector2(30, 0), Vector2(0, 30), Vector2(0, -30)]:
			var q := pr.get_center() + off + Vector2(signf(off.x) * pr.size.x, signf(off.y) * pr.size.y) * 0.5
			if at.x < 0.0 and _unit_at(q, UNIT_KINDS).is_empty() and _pick_building(q) == null:
				at = q
		var mm := InputEventMouseMotion.new()
		mm.position = at
		await send.call(mm)
		await get_tree().process_frame
		print("SELTEST near %s off his frame %s: hover %s" % [at, pr, _hover_unit.get("kind", "none")])
		for pressed in [true, false]:
			var lc := InputEventMouseButton.new()
			lc.button_index = MOUSE_BUTTON_LEFT
			lc.pressed = pressed
			lc.position = at
			await send.call(lc)
		print("SELTEST near: player %s, ring %s" % [villager.selected, zone_ring.is_open()])
		return
	var press := InputEventMouseButton.new()
	press.button_index = MOUSE_BUTTON_LEFT
	press.pressed = true
	press.position = r.position
	await send.call(press)
	for k in range(1, 9):
		var mm := InputEventMouseMotion.new()
		mm.position = r.position + r.size * (k / 8.0)
		mm.button_mask = MOUSE_BUTTON_MASK_LEFT
		await send.call(mm)
	if mode == "box":
		print("SELTEST box %s takes %s, player %s" % [_box.box(), _spearmen_in(_box.box()), _in_box(villager.sprite(), _box.box())])
		return
	var rel := InputEventMouseButton.new()
	rel.button_index = MOUSE_BUTTON_LEFT
	rel.pressed = false
	rel.position = r.end
	await send.call(rel)
	print("SELTEST selected %s of %d, player %s" % [sp.selection(), sp.count(), villager.selected])
	if mode == "ring":
		for pressed in [true, false]:
			var lc := InputEventMouseButton.new()
			lc.button_index = MOUSE_BUTTON_LEFT
			lc.pressed = pressed
			lc.position = r.end + Vector2(140, 30)
			await send.call(lc)
		print("SELTEST ring %s, selected %s, player %s" % [zone_ring.is_open(), sp.selection(), villager.selected])
		return
	var target := Vector2(-1, -1)
	if mode == "player":
		target = _screen_rect(villager.sprite(), cam).get_center()
	else:
		for u: Dictionary in _units(["villager"]):
			target = _screen_rect(u.sprite, cam).get_center()
			break
	if target.x >= 0.0:
		var hover := InputEventMouseMotion.new()
		hover.position = target + Vector2(PICK_SLACK * 0.5, 0) # (a little beside it)
		await send.call(hover)
		await get_tree().process_frame
		print("SELTEST hover %s" % [_hover_unit.get("kind", "none")])
		if mode == "assign":
			# Right-click there: every selected spearman guards the villager.
			for pressed in [true, false]:
				var rc := InputEventMouseButton.new()
				rc.button_index = MOUSE_BUTTON_RIGHT
				rc.pressed = pressed
				rc.position = hover.position
				await send.call(rc)
			for i in sp.count():
				print("SELTEST %s: %s" % [sp.man(i).name, sp.describe(i).text])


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
	# Middle-drag (grab ground) then right-drag (rotate + tilt).
	for btn in [MOUSE_BUTTON_MIDDLE, MOUSE_BUTTON_RIGHT]:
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
	# A shaky right click while following the selected player: he rides off,
	# the view neither turns nor lets go of him.
	_select_player()
	cam_rig.follow(villager)
	var yaw := cam_rig.rotation.y
	var at := center + Vector2(160, 0)
	for step: Array in [[true, Vector2.ZERO], [true, Vector2(3, 2)], [false, Vector2(4, 1)]]:
		if step[1] != Vector2.ZERO:
			var mm := InputEventMouseMotion.new()
			mm.position = at + step[1]
			mm.relative = Vector2(1, 1)
			mm.button_mask = MOUSE_BUTTON_MASK_RIGHT
			Input.parse_input_event(mm)
			await get_tree().process_frame
		if step[1] == Vector2.ZERO or not step[0]:
			var e := InputEventMouseButton.new()
			e.button_index = MOUSE_BUTTON_RIGHT
			e.pressed = step[0]
			e.position = at + step[1]
			Input.parse_input_event(e)
			await get_tree().process_frame
	for i in 10:
		await get_tree().process_frame
	print("CAM shaky right click: following %s, yaw turned %.2f deg, player riding %s" % [
		cam_rig.following, rad_to_deg(cam_rig.rotation.y - yaw), villager.is_moving()])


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
