class_name Chapter1
extends Level
## Chapter I: the core game - the generated land (Land), the village, its
## folk and the monsters (scripts/core, shared by every such map) - on the
## shared Level stack (scripts/level: the player, camera, PixelView, audio,
## HUD layer and Esc menu, as on every map). Wires the land, light, the
## settlement's HUD and the map's controls (MapControls) together. The HUD is a resource bar at the top with speed
## buttons on its right (styled by ui/default_theme.tres).
##
## Controls (the clicks and selection: MapControls):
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
##   V: cycle trees (debug)   N: new map   K: one more spearman (debug)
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
##                          (--frames=n, --lowres, --burst=n:dt: Level)
##   --view=x,z,yaw,zoom    initial camera view
##   --seed=<n>             world seed
##   --roadtest             build a few roads with simulated clicks
##   --time=0..1            time of day (0 midnight, 0.5 noon); pauses the cycle
##     --run                the clock runs on from there (not paused)
##   --perf                 print frame time / draw calls / triangles and quit
##   --village[=yaw] --zoom=n  frame the village
##   --monsters             swamp monsters out now (use with --time=0), view the first
##   --nofow                no fog of war (the whole map and every monster shown)
##   --palisade[=n]         dev (Sandbox only): a palisade round the hearth cell
##                          and n-1 cells by it (default 3), standing at once;
##     --palisade-rise      going up as in play instead
##     --palisade-road      a road between the first two cells and on out
##   --sandbox              no story (RoadHome): start in the village as it is
##                          (--shot and --perf too, unless --beat is given)
##   --beat=<name>          the story from that beat (RoadHome.BEATS)
##   --seltest[=box|player|assign|ring|near]  box-select the spearmen and player (near: click beside him) with simulated mouse events
##   --outlaws=n            dev: a band of n outlaws (Outlaws) some way off the
##                          lord, framed (with --time: by day awake, by night
##                          asleep); --warband=n: n more spearmen by him
@onready var map: Land = $Land

var day_night: DayNightCycle
var zones: Zones
var zone_ring: ZoneRing
## Ghost markers on the free building spots (near the cursor; all with Alt).
var spots: BuildSpots
var construction: Construction
## The stored building materials, shown on the storages' decks.
var storage: Storage
## A click on a storage rides the player there; a bubble lists what it holds.
var storage_visit: StorageVisit
## The neighbouring hamlet's folk (the one by the well has a word to say).
var hamlet_folk: HamletFolk
## The world's controls (Level.controls): units, buildings, the ring, roads.
var world_input: MapControls
## The chapter's story ("The Road Home"; null with --sandbox).
var story: RoadHome
## The outlaws (Outlaws): the bands a story spawns (spawn_band).
var outlaws: Outlaws

const START_YAW := 30.0
const START_ZOOM := 32.0


func _init() -> void:
	xray = false # (no hand-built walls to see through)
	clouds = true # (the pause menu's "Zoom clouds" may turn them off)


## The story's village is half burned (Land.ruined), and that is planned with
## the map: Land is told before it generates (its _ready runs after this) -
## from the options story_on() goes by.
func _enter_tree() -> void:
	var a: Dictionary = Level.next_args if Level.next_args is Dictionary else Level.user_args()
	($Land as Land).ruined = a.has("beat") or not (a.has("sandbox") or a.has("shot") or a.has("perf"))


## The generated world (--seed=n: another one).
func _make_ground() -> LevelGround:
	if args.has("seed"):
		map.settings.world_seed = int(args.seed)
		map.regenerate()
	return LandGround.new(map)


## The camera keeps to the map; the regular overview fits the playable area.
func _fit_camera() -> void:
	var r := map.extent()
	rig.bounds_radius = r
	rig.set_max_view_height(r * 1.3)


## The player starts next to the fire.
func spawn_point() -> Vector2:
	if story_on():
		# (--fires-out: by the fire, as the errand start)
		return RoadHome.start_point(map, "errand" if args.has("fires-out") else String(args.get("beat", "journey")))
	return map.village().spawn_pos


## The story plays (RoadHome): the party starts out on the road in, far from
## the village - unless --sandbox, or the tools' renders (--shot, --perf:
## the map as it is) without a --beat (or the map has no road in).
func story_on() -> bool:
	if map.village().road_in_line.is_empty():
		return false
	if args.has("beat"):
		return true
	return not (args.has("sandbox") or args.has("shot") or args.has("perf"))


## The settlement's HUD - the stock across the top, the clock's speed -
## shown (home) or not (on the road). Without it the game runs at 1x and
## the speed keys do nothing (the story holds the clock).
## The settlement is the player's (on) or not yet (Chapter I's road): its
## HUD (resources, the speed keys) and command of its people and buildings
## (MapControls.village_ours) - off, whatever of it was picked is let go.
func show_settlement(on: bool) -> void:
	_settlement_shown = on
	var bar := ui.get_node_or_null("ResourceBar") as Control
	if bar:
		bar.visible = on
	var wi := world_input as MapControls
	if wi:
		wi.village_ours = on
	if not on:
		set_game_speed(1.0)
		map.villagers().select_worker(-1)
		map.set_selected_building(null)


func _make_audio() -> LevelAudio:
	return AudioManager.new()


func _make_controls() -> PlayerControls:
	world_input = MapControls.new()
	return world_input


## Opening view: the village in the middle, following its character.
func _frame_start() -> void:
	if story_on():
		var p := player.map_position()
		rig.set_view(Vector3(p.x, 0.0, p.y), deg_to_rad(START_YAW), START_ZOOM)
	else:
		_frame_village()
	rig.follow(player)


func _level_ready() -> void:
	# Pixel outline around the hovered / selected building (with its attached
	# parts: winch, awning, boat ...) - only what the ground leaves visible.
	pixel_view.outline_occluders.append(map.terrain())
	var outline := func(_b: PlacedBuilding) -> void:
		var t: Array = []
		var shown: Array[PlacedBuilding] = []
		for b: PlacedBuilding in [map.selected_building, map.hovered_building]:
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
			t.append([peg, spots.chosen != BuildSpots.NONE, true]) # (no line at its foot)
		pixel_view.set_outlines(t)
	map.hovered_building_changed.connect(outline)
	map.selected_building_changed.connect(outline)
	map.generated.connect(func(_s: Dictionary) -> void: outline.call(null))
	# Grid outlines as depth-tested 1 px lines (covered by things standing on them).
	var grid_lines := GridLines.new()
	grid_lines.name = "GridLines"
	grid_lines.grid = map.grid_overlay()
	map.add_child(grid_lines)
	# Heat as light vs. dark (screen pass on the low-res image).
	var heat_shade := HeatShade.new()
	heat_shade.name = "HeatShade"
	heat_shade.heat = map.heat()
	pixel_view.add_camera_child(heat_shade)
	heat_shade.torch = player
	heat_shade.villagers = map.villagers()
	heat_shade.spearmen = map.spearmen()
	_setup_fog_of_war(args.has("nofow"))
	# Villagers' hearts: 2D over the low-res image (true colors, no tonemap).
	var hearts := Node2D.new()
	hearts.name = "Hearts"
	pixel_view.add_overlay(hearts)
	map.villagers().heart_layer = hearts
	map.villagers().heart_camera = pixel_view.render_camera()
	# A new map: the player by its fire.
	map.generated.connect(func(_s: Dictionary) -> void: player.setup(ground, spawn_point()))
	# The starting spearmen guard the player (a new map brings new ones).
	map.spearmen().spawn_defaults(player, spawn_point())
	map.generated.connect(func(_s: Dictionary) -> void:
		map.spearmen().spawn_defaults(player, spawn_point()))
	# The outlaws: men the spearmen and the lord fight (a story's bands).
	outlaws = Outlaws.new()
	outlaws.name = "Outlaws"
	map.add_child(outlaws)
	outlaws.setup(map, player)
	outlaws.seen = map.fog_of_war().seen
	map.spearmen().outlaws = outlaws
	outlaws.damaged.connect(func(pos: Vector2) -> void: (audio as AudioManager).hit_at(pos))
	map.generated.connect(func(_s: Dictionary) -> void: outlaws.clear())
	# Swamp monsters are drawn to the people about: the player and villagers out.
	map.monsters().prey = func() -> Dictionary:
		var p := map.villagers().outdoor()
		p.merge(map.spearmen().people())
		p[player] = player.map_position()
		return p
	# Their stings hurt the player, the villagers and the spearmen.
	map.monsters().stung.connect(func(target: Object, damage: float) -> void:
		if target == player:
			player.hurt(damage)
		elif target is Spearmen.Spearman:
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
				l.append(Vector4(t.x, t.y, t.z, Monsters.CROWD_TORCH))
		var vp := player.map_position()
		l.append(Vector4(vp.x, vp.y, HeatShade.TORCH_RADIUS, Monsters.CROWD_PLAYER))
		return l
	_build_hud()
	# The hamlet's folk: their "!" on the hearts' layer, the bubble on the HUD.
	hamlet_folk = HamletFolk.new()
	hamlet_folk.name = "HamletFolk"
	map.add_child(hamlet_folk)
	hamlet_folk.setup(map, player, hearts, pixel_view.render_camera(), rig, ui)
	_build_zones()
	spots.focus_changed.connect(func() -> void:
		outline.call(null)
		# A building peg comes up under the cursor: a soft pop (not the one
		# the ring stands open on).
		if spots.focus != BuildSpots.NONE and spots.chosen == BuildSpots.NONE:
			audio.play("plop_high", -9.0))
	# Looking into a storage: its bubble on the HUD.
	storage_visit = StorageVisit.new()
	storage_visit.name = "StorageVisit"
	map.add_child(storage_visit)
	storage_visit.setup(storage, player, pixel_view.render_camera(), rig, ui)
	# Clicking an item in the lord's pack (under his portrait) puts it back.
	(ui.get_node("PlayerPortrait") as PlayerPortrait).pack_item_clicked.connect(storage_visit.put_back)
	world_input.setup_world(map, zones, spots, zone_ring, storage, storage_visit)
	world_input.hamlet_folk = hamlet_folk
	world_input.outlaws = outlaws
	# (Struck while he rides at a monster or nest, the lord keeps at it.)
	outlaws.lord_busy = func() -> bool: return world_input.lord.target != null
	# Details panel for the selected building (bottom left).
	var details := BuildingDetails.new()
	details.name = "BuildingDetails"
	details.map = map
	details.construction = construction
	details.storage = storage
	ui.add_child(details)
	details.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
	details.grow_vertical = Control.GROW_DIRECTION_BEGIN
	details.position += Vector2(6, -6)
	map.selected_building_changed.connect(details.show_building)
	# The selected villager: what they are up to (same corner; selecting a
	# villager clears the building selection and back).
	var npc := NpcDetails.new()
	npc.name = "NpcDetails"
	npc.source = map.villagers()
	ui.add_child(npc)
	npc.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
	npc.grow_vertical = Control.GROW_DIRECTION_BEGIN
	npc.position += Vector2(6, -6)
	map.villagers().selected_changed.connect(npc.show_worker)
	# The selected spearman (same corner, same panel style).
	var guard := NpcDetails.new()
	guard.name = "SpearmanDetails"
	guard.source = map.spearmen()
	ui.add_child(guard)
	guard.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
	guard.grow_vertical = Control.GROW_DIRECTION_BEGIN
	guard.position += Vector2(6, -6)
	map.spearmen().selected_changed.connect(guard.show_worker)
	# The selected outlaw (same corner): who he is, what he does.
	var foe := NpcDetails.new()
	foe.name = "OutlawDetails"
	foe.source = outlaws
	ui.add_child(foe)
	foe.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
	foe.grow_vertical = Control.GROW_DIRECTION_BEGIN
	foe.position += Vector2(6, -6)
	outlaws.selected_changed.connect(foe.show_worker)
	for sel: Signal in [map.spearmen().selected_changed, map.villagers().selected_changed]:
		sel.connect(func(i: int) -> void:
			if i >= 0:
				outlaws.select(-1))
	map.selected_building_changed.connect(func(b: PlacedBuilding) -> void:
		if b:
			outlaws.select(-1))
	map.selected_building_changed.connect(func(b: PlacedBuilding) -> void:
		if b:
			map.villagers().select_worker(-1)
			map.spearmen().select(-1)
			player.selected = false)
	# The player is selected like the units: a villager (also picked from a
	# building's panel) lets go of him. Spearmen can be selected with him.
	map.villagers().selected_changed.connect(func(i: int) -> void:
		if i >= 0:
			player.selected = false)
	map.generated.connect(func(_s: Dictionary) -> void: player.selected = false)
	day_night = DayNightCycle.new()
	day_night.name = "DayNight"
	pixel_view.day_night = day_night
	add_child(day_night)
	day_night.setup($Sun, ($WorldEnvironment as WorldEnvironment).environment, map)
	(ui.get_node("ResourceBar") as ResourceBar).clock = day_night # rates per in-game day
	if args.has("time"):
		day_night.time_of_day = float(args.time)
		day_night.paused = not args.has("run")
		day_night._apply()
	(audio as AudioManager).setup_world(map, day_night)
	map.monsters().register_sound = audio.register_3d
	map.road_built.connect(func() -> void: audio.play("builder_placing"))
	map.generated.connect(func(_s: Dictionary) -> void:
		_fit_camera()
		_frame_start()) # a new map opens following its character
	if story_on():
		story = RoadHome.new()
		story.name = "Story"
		add_child(story)
		story.setup(self)
	_trainers()
	# Out of view, the lord's pin on the edge of the screen, with Space.
	var marker := FocusMarker.new()
	if story:
		marker.setup(self, PlayerPortrait.PORTRAIT, story.hud.view_band, story.hud.edge_room)
	else:
		marker.setup(self, PlayerPortrait.PORTRAIT)
	add_child(marker)


## Trainers: recruits at a training camp drill while a spearman stands
## there - any the player sends (select him, right-click the camp), a man
## trained there too, as he comes out (Villagers.drill_rate;
## Spearmen.trains_at). With the story and without (--sandbox). With no
## spearman left at all they drill on their own (no dead end). Recruits left
## waiting say so, once the camp is in view (RecruitComplaints).
func _trainers() -> void:
	map.villagers().drill_rate = func(camp: PlacedBuilding) -> float:
		var sp := map.spearmen()
		return 1.0 if sp.count() == 0 or sp.trains_at(camp) else 0.0
	RecruitComplaints.add_to(self)
	ShortageBarks.add_to(self) # (torches out, hunger: said in a bark)


## Dev (--outlaws, --warband): a band this far off the lord.
const DEV_BAND_OFF := 22.0
## Its sleep spots this far round its middle (a fire's place), its guard
## spots this far.
const DEV_BAND_SLEEP := 1.6
const DEV_BAND_GUARD := 3.6


## Dev: `men` more spearmen by the lord (guarding him), and a band of `n`
## outlaws at `at` (else DEV_BAND_OFF off him on open ground) - sleep spots
## round its middle, guard spots round those - framed between them.
func dev_war(n: int, men := 0, at := Vector2.INF) -> Outlaws.Band:
	var lord := player.map_position()
	for i in men:
		map.spearmen().recruit(player, lord)
	if n <= 0:
		return null
	var mid := at if at.is_finite() else _open_spot(lord, DEV_BAND_OFF)
	var sleep := []
	var guard := []
	for i in n:
		sleep.append(mid + Vector2.from_angle(i * TAU / n) * DEV_BAND_SLEEP)
	for i in n - 1:
		guard.append(mid + Vector2.from_angle(0.4 + i * TAU / maxi(n - 1, 1)) * DEV_BAND_GUARD)
	if day_night:
		outlaws.time_of_day = day_night.time_of_day # (before the first frame's: asleep at once by night)
	var band := outlaws.spawn_band(n, mid + Vector2(0.6, 0.0), guard, sleep)
	if not at.is_finite():
		var c := (lord + mid) * 0.5
		rig.set_view(Vector3(c.x, 0.0, c.y), deg_to_rad(START_YAW), float(args.get("zoom", "30")))
	print("OUTLAWS %d at %s (lord at %s), asleep %s" % [n, mid, lord, outlaws.asleep(band)])
	return band


## Open, walkable ground `dist` from `from` that the lord can ride to, room
## round it for a camp (DEV_BAND_GUARD).
func _open_spot(from: Vector2, dist: float) -> Vector2:
	var paths := map.player_paths
	for k in 16:
		var p := from + Vector2.from_angle(k * TAU / 16.0 + 0.3) * dist
		if paths.walkable_position(p).distance_to(p) > 0.5:
			continue
		var ok := true
		for j in 8:
			var q := p + Vector2.from_angle(j * TAU / 8.0) * DEV_BAND_GUARD
			if paths.walkable_position(q).distance_to(q) > 0.5:
				ok = false
				break
		var way := paths.path(from, p)
		if ok and not way.is_empty() and way[way.size() - 1].distance_to(p) < 0.5:
			return p
	return paths.walkable_position(from + Vector2(dist, 0.0))


## Dev checks and views from the command line (see the top).
func _dev_args() -> void:
	if args.has("outlaws") or args.has("warband"):
		dev_war(int(args.get("outlaws", "0")), int(args.get("warband", "0")))
	if args.has("hamlet"):
		# Dev: the hamlet up close; --hamlet=talk puts the player by the one
		# with something to say (the bubble opens), --hamlet=near a few steps off.
		var hc := map.village().hamlet_center
		if args.hamlet == "talk" or args.hamlet == "near":
			player.teleport(map.player_paths.walkable_position(hc + (Vector2(2.3, 2.0) if args.hamlet == "talk" else Vector2(4.5, 4.0))))
		rig.set_view(Vector3(hc.x, 0.0, hc.y + 1.0), deg_to_rad(START_YAW), float(args.get("zoom", "14")))
	if args.has("road"):
		# Dev: the old road between the village and the hamlet, both in view.
		var vl := map.village()
		var mid := (vl.center + vl.hamlet_center) * 0.5
		var span := vl.center.distance_to(vl.hamlet_center)
		print("ROAD village %s hamlet %s edges %d forest %.2f" % [vl.center, vl.hamlet_center,
			vl.road_edges.size(), vl._forest_share(vl.road_edges)])
		rig.set_view(Vector3(mid.x, 0.0, mid.y), deg_to_rad(float(args.road) if args.road != "" else START_YAW),
			float(args.get("zoom", str(span * 1.1))))
	if args.has("fire"):
		var fp := map.fire_position()
		rig.set_view(Vector3(fp.x, 0.0, fp.z), deg_to_rad(float(args.fire) if args.fire != "" else 30.0), float(args.get("zoom", "22.5")))
	if args.has("palisade") and palisades_on():
		_dev_palisade(int(args.palisade) if args.palisade != "" else 3)
	if args.has("village"):
		var vc := map.village_center()
		rig.set_view(Vector3(vc.x, 0.0, vc.y), deg_to_rad(float(args.village) if args.village != "" else START_YAW), float(args.get("zoom", str(START_ZOOM))))
	if args.has("wood"):
		# Dev: look at the woodcamp in the forest.
		var wp: Vector2 = map.village().clear_spots[0][0]
		rig.set_view(Vector3(wp.x, 0.0, wp.y), deg_to_rad(30.0), float(args.get("zoom", "16")))
	if args.has("view"):
		var v: PackedStringArray = String(args.view).split(",")
		rig.set_view(Vector3(float(v[0]), 0.0, float(v[1])), deg_to_rad(float(v[2])), float(v[3]))
		if v.size() > 4:
			rig.set_pitch_deg(float(v[4])) # optional 5th value: camera tilt in degrees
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
		map.set_tree_mode(Vegetation.TreeMode.MODELS) # dev: start with the imported tree models
	if args.has("simple"):
		map.set_tree_mode(Vegetation.TreeMode.SIMPLE) # dev: plain stand-ins
	if args.has("solotree") or args.has("solofir"):
		# Dev: only the tree at x,z stays (clean single-tree screenshots); with
		# --solofir the fir nearest to x,z.
		var st: PackedStringArray = String(args.get("solotree", args.get("solofir"))).split(",")
		var props: Vegetation = map.find_child("Props", false, false)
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
			rig.set_view(Vector3(mp.x, 0.0, mp.y), deg_to_rad(30.0), float(args.get("zoom", "14")))
		for i in 30:
			await get_tree().process_frame
	if args.has("grid"):
		map.set_overlay_visible(true)
	if args.has("stats"):
		print("STATS ", map.stats)
		for b in map.village().buildings:
			print("BUILDING %s %.1f,%.1f" % [b.def_id, b.node.position.x, b.node.position.z])
	if args.has("walk"):
		# Dev: let the player walk a bit toward +x before the shot.
		var far := float(args.walk) if args.walk != "" else 6.0
		player.walk_to(player.map_position() + Vector2(far, far * 0.5))
		for i in int(40 + far * 12):
			await get_tree().process_frame
	if args.has("plan"):
		# Dev: plan the first cell in the lord's reach where this building fits
		# (e.g. --plan=hut; --plan=hut:2 orders it twice), so --sim shows the
		# helpers and carpenters at work.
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
				rig.set_view(Vector3(cc.x, 0.0, cc.y), deg_to_rad(30.0), float(args.get("zoom", "16")))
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
		# the helpers (and newcomers).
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
		# Dev: queue N boats at the first boatyard (e.g. --build=boatyard
		# --boats=2; its boatwright builds them), select it (its panel shows
		# the queue) and frame it.
		for b in map.village().buildings:
			if b.def_id == "boatyard" and is_instance_valid(b.node):
				map.villagers().queue_boat(b, int(args.boats))
				map.set_selected_building(b)
				var bp := b.node.position
				rig.set_view(Vector3(bp.x, 0.0, bp.z), deg_to_rad(START_YAW), float(args.get("zoom", "12")))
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
				rig.set_view(Vector3(bp.x, 0.0, bp.z), deg_to_rad(START_YAW), float(args.get("zoom", "12")))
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
				rig.set_view(Vector3(wp.x, 0.0, wp.y), deg_to_rad(float(args.get("yaw", "0"))), float(args.get("zoom", "8")))
				rig.follow(map.villagers().worker_sprite(fa[0], want))
				if args.has("after"):
					await get_tree().create_timer(float(args.after), true, false, true).timeout
				for i in 5:
					await get_tree().process_frame
				print("FOLLOW %s at %s cam %s" % [args.follow, wp, rig.global_position])
		print("SIM t=%.3f stock %s workers %s" % [day_night.time_of_day, map.economy.stock, map.villagers().debug_states()])
		for id: int in zones.planned:
			print("SITE cell %d %s progress %.2f" % [id, zones.planned[id], construction.cell_progress(id)])
		print("BUILDINGS %d population %d/%d (%d spearmen)" % [map.village().buildings.size(), map.villagers().population(), map.villagers().housing(), map.villagers().guard_count()])
		for b in map.village().buildings:
			if b.def_id == "boatyard":
				print("BOATS %s stock boat %d" % [map.villagers().boat_info(b), map.economy.amount("boat")])
			if b.def_id == "training_camp":
				print("TRAIN %s spearmen %d" % [map.villagers().training_info(b), map.spearmen().count()])
	if args.has("selnpc"):
		map.villagers().select_worker(int(args.selnpc)) # dev: select player n
	if args.has("selplayer"):
		# Dev: put the player on the outline of its cell, select it, center on it.
		var pc := map.generator.cell_at(player.map_position())
		var line: PackedVector3Array = map.grid_overlay().full_lines.get(pc, PackedVector3Array())
		if not line.is_empty():
			var q := line[0]
			for p in line:
				if Vector2(p.x, p.z).distance_to(player.map_position()) < Vector2(q.x, q.z).distance_to(player.map_position()):
					q = p
			player.teleport(Vector2(q.x, q.z))
			map.set_selected(map.generator.cells[pc])
			rig.set_view(Vector3(q.x, 0.0, q.z), deg_to_rad(30.0), float(args.get("zoom", "10")))
		for i in 10:
			await get_tree().process_frame
	if args.has("hide"):
		# Dev: hide map layers by node name for profiling, e.g. --hide=Grass,Props
		for n in String(args.hide).split(","):
			var node := map.find_child(n, false, false)
			if node:
				node.visible = false
	if args.has("perf"):
		await perf_report()
		get_tree().quit()
		return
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
		await take_shot(String(args.shot), int(args.get("frames", "30")))
		get_tree().quit()


## Fog of war: we see what our people see - the player, the villagers out,
## the spearmen, and a little around every building. Never-seen ground is
## dark, seen ground out of sight dimmed, and monsters show only in sight.
## The villagers and buildings only once the village is ours (show_settlement:
## Chapter I's road - till then it is dark like any place not yet seen).
func _setup_fog_of_war(off: bool) -> void:
	var fog := map.fog_of_war()
	fog.enabled = not off
	fog.sources = func() -> Dictionary:
		var s := {}
		var vp := player.map_position()
		s[player] = Vector3(vp.x, vp.y, FogOfWar.SIGHT_PLAYER)
		var men := map.spearmen().people()
		for m: Object in men:
			var p: Vector2 = men[m]
			s[m] = Vector3(p.x, p.y, FogOfWar.SIGHT_SPEARMAN)
		if world_input is MapControls and not (world_input as MapControls).village_ours:
			return s
		var people := map.villagers().outdoor()
		for w: Object in people:
			var p: Vector2 = people[w]
			s[w] = Vector3(p.x, p.y, FogOfWar.SIGHT_VILLAGER)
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


## The Esc pause menu and its settings: the master volume (25% by default,
## Level), one switch per fog layer, the god rays, the clouds when zoomed far
## out and the distance fog (saved, applied on start).
func _build_pause_menu() -> void:
	super()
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


## Palisades (Palisades, a prototype) can be ordered here: not in Chapter I
## (Sandbox: yes).
func palisades_on() -> bool:
	return false


## Dev (--palisade=n): a palisade round the hearth cell and the n-1 cells
## by it that can take one, standing at once (--palisade-rise: going up).
func _dev_palisade(n: int) -> void:
	var vl := map.village()
	var ids: Array = [vl.hearth_cell]
	for nb in map.cells[vl.hearth_cell].neighbors:
		if ids.size() >= n:
			break
		if zones.orderable(nb):
			ids.append(nb)
	for id: int in ids:
		map.palisades().add_cell(id)
	if args.has("palisade-road") and ids.size() >= 2:
		# A road along the border between the first two cells (inside the
		# wall), then on out along the border of the second.
		var gen := map.generator
		var shared: Array[int] = []
		for i in gen.road_nodes.size():
			var q := gen.road_nodes[i]
			if Array(map.cells[ids[0]].outline).any(func(o: Vector2) -> bool: return o.distance_to(q) < 0.01) \
					and Array(map.cells[ids[1]].outline).any(func(o: Vector2) -> bool: return o.distance_to(q) < 0.01):
				shared.append(i)
		if shared.size() >= 2:
			var c0: Vector2 = map.cells[ids[0]].centroid
			var c1: Vector2 = map.cells[ids[1]].centroid
			var far := gen.nearest_road_node(c1 + (c1 - c0).normalized() * 16.0, 8.0)
			var edges := gen.road_path(shared[0], shared[1])
			edges.append_array(gen.road_path(shared[1], far))
			map.build_road(edges)
			print("PALISADE road edges %s" % [edges])
	if not args.has("palisade-rise"):
		map.palisades().finish_now()
	print("PALISADE cells %s" % [ids])
	map.palisades().debug_print()


## Opening view: the village in the middle with the cells around it, a
## three-quarter turn (as --village).
func _frame_village() -> void:
	var vc := map.village_center()
	rig.set_view(Vector3(vc.x, 0.0, vc.y), deg_to_rad(START_YAW), START_ZOOM)


## Resource bar across the top edge of the screen (on Level's UI layer).
func _build_hud() -> void:
	SiteLabels.add_to(self) # (what each building site will be, and how far along)
	var bar := ResourceBar.new()
	bar.name = "ResourceBar"
	ui.add_child(bar)
	bar.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	bar.setup(map.economy)
	speed_control = SpeedControl.new()
	speed_control.name = "SpeedControl"
	speed_control.set_speed = set_game_speed
	bar.add_right(speed_control)
	bar.roster = map.villagers().roster
	bar.crafts = map.villagers().craft_counts # the people strip (refreshed with the population)
	bar.helpers = map.villagers().helper_names
	bar.notes = map.villagers().shortage_notes # (wood kept for building, torches out, hunger)
	var portrait := PlayerPortrait.new()
	portrait.name = "PlayerPortrait"
	portrait.player = player
	portrait.spearmen = map.spearmen()
	portrait.resource_bar = bar
	ui.add_child(portrait)
	var pop := func(_s: Dictionary = {}) -> void:
		bar.set_population(map.villagers().population(), map.villagers().housing(), map.villagers().guard_count())
	pop.call()
	map.generated.connect(pop)
	map.villagers().population_changed.connect(pop)


## Zone orders (Zones) and their ring menu on the HUD layer (its clicks:
## MapControls).
func _build_zones() -> void:
	zones = Zones.new()
	zones.name = "Zones"
	map.add_child(zones)
	zones.setup(map.generator, map.grid_overlay(), map.village())
	zones.villagers = map.villagers() # who could build (carpenters, crafts' masters); kept across maps
	zones.palisades = map.palisades() if palisades_on() else null # (the ring offers them)
	# Construction: plans put sites down, the free villagers build them.
	construction = Construction.new()
	construction.name = "Construction"
	map.add_child(construction)
	construction.setup(map.village())
	zones.construction = construction
	map.villagers().construction = construction
	construction.sites_changed.connect(map.villagers().refresh_paths)
	map.villagers().hammered.connect(construction.hammer_puff)
	storage = Storage.new()
	storage.name = "Storage"
	map.add_child(storage)
	storage.setup(map.village(), map.economy, map.generator)
	map.villagers().storage = storage
	storage.in_hands = map.villagers().hauled # (its count check)
	# Units set down at a site lie there (an icon each) for the carpenters;
	# a cancelled site's go back into the stock where they lie.
	construction.pile_icon = storage.site_unit
	# Helpers go for what lies in a storage or a pile (not in a hauler's hands).
	construction.to_hand = storage.available
	construction.refund = func(res: String, at: Vector2) -> void:
		storage.deposit(res, 1, at, null, true)
	# Woodcutters fell the trees around their camp, gatherers pick mushrooms.
	map.villagers().prop_finder = map.find_props
	map.villagers().tree_feller = map.fell_tree_at
	map.villagers().mushroom_picker = map.pick_mushroom_at
	# Trees where a site goes are felled first - only felled: they stay
	# lying for the woodcutters to cut up and carry off (Timber).
	construction.tree_finder = map.trees_to_fell
	construction.tree_felled.connect(map.fell_tree)
	map.villagers().timber = map.timber()
	construction.site_started.connect(map.site_started)
	construction.site_progress.connect(map.site_progress)
	construction.site_cancelled.connect(map.site_cancelled)
	construction.site_finished.connect(func(b: PlacedBuilding) -> void:
		map.villagers().add_building(b)
		map.building_added(b)
		storage.building_added(b)
		audio.play("builder_placing"))
	construction.cell_finished.connect(zones.finish_cell)
	spots = BuildSpots.new()
	spots.name = "Spots"
	map.add_child(spots)
	spots.setup(zones)
	spots.explored = map.fog_of_war().explored
	construction.sites_changed.connect(spots.invalidate_cell)
	map.generated.connect(func(_s: Dictionary) -> void:
		world_input.close_ring()
		construction.setup(map.village())
		storage.setup(map.village(), map.economy, map.generator)
		zones.setup(map.generator, map.grid_overlay(), map.village())
		spots.setup(zones))
	zone_ring = ZoneRing.new()
	zone_ring.name = "ZoneRing"
	zone_ring.camera = rig.camera
	zone_ring.economy = map.economy
	ui.add_child(zone_ring)


## Game speed (1x / 2x / 4x / 8x, 0 = paused): scales the simulation, the
## day / night cycle and the workers; the camera runs on real time.
const GAME_SPEEDS := [1.0, 2.0, 4.0, 8.0]
var _last_speed := 1.0
var speed_control: SpeedControl
## The settlement's HUD is up (show_settlement): the speed keys work.
var _settlement_shown := true
## The big fire burns wood from the store (Hearth) - while the village is his.
var hearth: Hearth


func set_game_speed(s: float) -> void:
	if s > 0.0:
		_last_speed = s
	Engine.time_scale = s
	if speed_control:
		speed_control.show_speed(s)


func _process(delta: float) -> void:
	super._process(delta)
	player.night = map.heat().night
	zones.set_lord_position(player.map_position())
	map.set_shaft_zoom(rig.regular_zoom_fraction(rig.camera.size))
	if day_night:
		map.villagers().time_of_day = day_night.time_of_day
		map.monsters().time_of_day = day_night.time_of_day
	map.villagers().night = map.heat().night
	outlaws.night = map.heat().night
	outlaws.time_of_day = day_night.time_of_day if day_night else -1.0
	if day_night:
		if hearth == null:
			hearth = Hearth.new()
			hearth.name = "Hearth"
			hearth.economy = map.economy
			hearth.burn = map.villagers().burn_wood # (builds first; from a storage)
			hearth.fire = map.central_fire()
			add_child(hearth)
		hearth.active = _settlement_shown
		hearth.update(day_night.time_of_day, day_night.night, delta)
		storage.set_night(day_night.night)
		Vegetation.set_night(day_night.night)
	_night_goal()
	# Orthographic camera: view size drives the vegetation LOD.
	var cam := rig.camera
	var zoom := cam.size if cam.projection == Camera3D.PROJECTION_ORTHOGONAL \
		else cam.global_position.distance_to(rig.global_position)
	var aspect := get_viewport().get_visible_rect().size.aspect()
	# Ground radius covered by the view (oblique view stretches the depth).
	var radius := zoom * 0.5 * maxf(aspect, 1.0 / maxf(sin(-cam.global_rotation.x), 0.3))
	map.update_prop_lod(Vector2(rig.global_position.x, rig.global_position.z), radius, zoom)


## The goal shown while the monsters are out (Monsters: from RISE_AT at
## dusk until they go to hide at HIDE_AT), in place of the story's.
const NIGHT_GOAL := "Survive the night"


## Home (show_settlement), the night's goal shows under the story's (which
## stays, with its tasks) while the monsters are out; gone at daybreak.
## Not on the road: the camp night there is the story's own.
func _night_goal() -> void:
	if story == null or not is_instance_valid(story.hud) or day_night == null:
		return
	var t := day_night.time_of_day
	var out := t >= Monsters.RISE_AT or t < Monsters.HIDE_AT
	story.hud.urgent(NIGHT_GOAL if out and _settlement_shown else "")


## The world's keys (the player's and the clicks: MapControls).
func _unhandled_input(event: InputEvent) -> void:
	if not event is InputEventKey:
		return
	var k := event as InputEventKey
	if not k.pressed or k.echo:
		return
	match k.physical_keycode:
		KEY_N:
			if story == null: # (the story is laid out on this map)
				map.randomize_seed()
		KEY_1, KEY_2, KEY_3, KEY_4:
			if _settlement_shown:
				set_game_speed(GAME_SPEEDS[k.physical_keycode - KEY_1])
		KEY_P:
			if _settlement_shown:
				set_game_speed(_last_speed if Engine.time_scale == 0.0 else 0.0)
		KEY_V:
			map.set_tree_mode((map.tree_mode() + 1) % Vegetation.TreeMode.size())
		KEY_B:
			if world_input.settle:
				map.set_road_tool(not map.road_tool)
		KEY_G:
			map.set_overlay_visible(not map.overlay_visible())
		KEY_H:
			map.set_heat_overlay(not map.heat_overlay)
		KEY_K:
			# Dev: one more spearman, guarding the player.
			map.spearmen().recruit(player, player.map_position())
			audio.play("plop_high")


# --- dev console (DevConsole) ------------------------------------------

## The goods that lie in piles and storages (Buildings.STORED).
func dev_items() -> Dictionary:
	var out := {}
	for r: String in Buildings.STORED:
		out[r] = "a loose pile (counts in the stock)"
	return out


## Goods set down loose around `at`, as a villager drops them (a storage's
## carriers bring them in).
func dev_spawn_item(id: String, count: int, at: Vector3) -> String:
	storage.deposit(id, count, map.player_paths.walkable_position(Vector2(at.x, at.z)))
	return ""


func dev_npcs() -> Dictionary:
	return {
		"villager": "a newcomer helper (at night: home in bed)",
		"spearman": "guards the player",
		"monster": "a swamp monster (by day it flies off to hide)",
		"outlaw": "a band of outlaws, its leader among them (by night asleep)",
	}


func dev_spawn_npc(id: String, count: int, at: Vector3) -> String:
	if id == "outlaw":
		dev_war(count, 0, map.player_paths.walkable_position(Vector2(at.x, at.z)))
		audio.play("plop_high")
		return ""
	for i in count:
		var p := map.player_paths.walkable_position(dev_spread(Vector2(at.x, at.z), i, count))
		match id:
			"villager":
				map.villagers().dev_spawn(p)
			"spearman":
				map.spearmen().recruit(player, p)
			"monster":
				map.monsters().dev_spawn(p)
			_:
				return "No one called \"%s\" here." % id
	audio.play("plop_high")
	return ""


## Dev check for --zonetest: plans the first cell in reach that has a valid
## option, then opens the ring on the next one (--zonetest=ok / =locked also
## hovers an available / locked button), framed on the lord. Prints the reach
## and options.
func _zone_test() -> void:
	var lp := player.map_position()
	rig.set_view(Vector3(lp.x, 0.0, lp.y), deg_to_rad(30.0), float(args.get("zoom", "32")))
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
		var at0 := pegs[0] if not pegs.is_empty() else BuildSpots.NONE
		var opts0 := zones.options(pid) if at0 == BuildSpots.NONE else zones.options_at(pid, at0)
		var first := opts0.filter(func(o: Dictionary) -> bool: return o.ok and o.id != "")
		if not first.is_empty():
			zones.plan(pid, first[0].id, at0)
			spots.consume(at0)
			var n: Node3D = map.village()._last_node
			print("PLANNED %s in cell %d on peg %s -> site at %s" % [first[0].id, pid, at0, Vector2(n.position.x, n.position.z)])
	if not usable.is_empty():
		var pegs := spots.free_spots(usable[-1])
		world_input.open_ring(usable[-1], pegs[0] if not pegs.is_empty() else BuildSpots.NONE)
		print("RING cell %d on peg %s" % [usable[-1], world_input.ring_spot])
		# --zonetest=ok / =locked: hover an available / locked button.
		var mode := String(args.get("zonetest", ""))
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
	var lp := player.map_position()
	rig.set_view(Vector3(lp.x, 0.0, lp.y), deg_to_rad(30.0), float(args.get("zoom", "32")))
	var w0 := Time.get_ticks_usec()
	var wait := float(args.get("prewarm", "60")) * 1e6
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
		world_input.all_spots = true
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
	rig.edge_scroll = false # (the real mouse may rest on the window's edge)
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
	var door := Storage.door(b)
	for item: Array in [["wood", 7], ["reed", 12], ["stone", 3]]:
		storage.deposit(item[0], item[1], door, b, true)
	# The player a ride away (his guards with him, out of the way of the click).
	player.teleport(map.player_paths.walkable_position(door + Vector2(9.0, 5.0)))
	var bp := b.node.position
	rig.set_view(Vector3(bp.x, 0.0, bp.z), deg_to_rad(START_YAW), float(args.get("zoom", "16")))
	for i in 30:
		await get_tree().process_frame
	# Clicked where it shows (not behind someone standing in front of it).
	var box := b.local_box
	var spos := Vector2(-1, -1)
	for fy: float in [0.5, 0.8, 0.3, 0.95]:
		for fx: float in [0.5, 0.25, 0.75]:
			var q := rig.camera.unproject_position(b.node.global_transform * (box.position + box.size * Vector3(fx, fy, 0.5)))
			if spos.x < 0.0 and world_input.pick_unit(q, ["spearman", "villager"]).is_empty() and world_input.pick_building(q) == b:
				spos = q
	world_input.select_player()
	world_input.ride_click(spos)
	var t0 := Time.get_ticks_msec()
	var start_d := player.map_position().distance_to(door)
	while Time.get_ticks_msec() - t0 < 30000 and not storage_visit._bubble.visible:
		await get_tree().process_frame
	print("STOREVISIT rode %.1f -> %.1f from the door, bubble %s after %.1f s" % [
		start_d, player.map_position().distance_to(door),
		"open" if storage_visit._bubble.visible else "NOT open", (Time.get_ticks_msec() - t0) / 1000.0])
	# Let it pop open.
	await get_tree().create_timer(0.5, true, false, true).timeout
	if args.has("take"):
		# --take=<row>[:<clicks>]: click that row of the bubble (real mouse
		# events) that often, 0.1 s apart: an item of its material into the
		# lord's pack per click (up to his limit), flying onto the horse.
		var bb := storage_visit._bubble
		var take := String(args.take).split(":")
		var row := int(take[0])
		for c in (int(take[1]) if take.size() > 1 else 1):
			var at := bb.get_global_transform() * Vector2(bb._box.x * 0.5,
					bb._box_top() + bb._items_top + (row + 0.5) * bb._item_h)
			var mm := InputEventMouseMotion.new()
			mm.position = at
			send_input(mm)
			await get_tree().process_frame
			for down: bool in [true, false]:
				var click := InputEventMouseButton.new()
				click.button_index = MOUSE_BUTTON_LEFT
				click.pressed = down
				click.position = at
				send_input(click)
				await get_tree().process_frame
			if c < int(take[1] if take.size() > 1 else "1") - 1:
				await get_tree().create_timer(0.1, true, false, true).timeout
		print("STOREVISIT clicked row %d %s times: storage now holds %s" % [row, take[1] if take.size() > 1 else "1", storage.contents(b)])
		if not args.has("burst"): # (with --burst: shoot the flight)
			await get_tree().create_timer(1.0, true, false, true).timeout
			print("STOREVISIT pack %s, bubble rows %d" % [player.cargo, bb._items.size()])


## Simulates the road tool with real mouse events (dev check for --roadtest).
func _road_test() -> void:
	await get_tree().process_frame
	var cam := rig.camera
	map.set_road_tool(true)
	# Route: start, two waypoints - each click builds the segment to it.
	var targets := [Vector3(-30, 0, 10), Vector3(10, 0, 25), Vector3(35, 0, -5), Vector3(-5, 0, -30)]
	for t: Vector3 in targets:
		var wp := Vector3(t.x, map.generator.surface_at(Vector2(t.x, t.z)), t.z)
		var screen := cam.unproject_position(wp)
		var mm := InputEventMouseMotion.new()
		mm.position = screen
		send_input(mm)
		await get_tree().process_frame
		var click := InputEventMouseButton.new()
		click.button_index = MOUSE_BUTTON_LEFT
		click.pressed = true
		click.position = screen
		send_input(click)
		await get_tree().process_frame
	# Hover somewhere new to show the live preview from the last point.
	var mm2 := InputEventMouseMotion.new()
	mm2.position = cam.unproject_position(Vector3(-40, map.generator.surface_at(Vector2(-40, -20)), -20))
	send_input(mm2)
	await get_tree().process_frame
	print("ROADS built edges: ", map.generator.roads.size())


## Dev check for --seltest: drags a selection box over the spearmen and the
## player with real mouse events, then moves the cursor onto the first
## player out (hover). --seltest=box stops mid-drag (the box and what it
## would take show); --seltest=player hovers the player instead;
## --seltest=assign then right-clicks the player (both spearmen guard
## them); --seltest=ring left-clicks the ground beside them instead (the
## building ring opens, they stay selected); --seltest=near only clicks
## beside the player (it takes him).
func _selection_test(mode: String) -> void:
	for i in 20:
		await get_tree().process_frame
	var cam := rig.camera
	var sp := map.spearmen()
	var r := UnitPicking.screen_rect(player.sprite(), cam)
	for i in sp.count():
		r = r.merge(UnitPicking.screen_rect(sp.man(i).sprite, cam))
	r = r.grow(24.0)
	var send := func(e: InputEvent) -> void:
		send_input(e)
		await get_tree().process_frame
	if mode == "near":
		# A click beside the player, on nothing else: it takes him.
		var pr := UnitPicking.screen_rect(player.sprite(), cam)
		var at := Vector2(-1, -1)
		for off: Vector2 in [Vector2(-30, 0), Vector2(30, 0), Vector2(0, 30), Vector2(0, -30)]:
			var q := pr.get_center() + off + Vector2(signf(off.x) * pr.size.x, signf(off.y) * pr.size.y) * 0.5
			if at.x < 0.0 and world_input.pick_unit(q).is_empty() and world_input.pick_building(q) == null:
				at = q
		var mm := InputEventMouseMotion.new()
		mm.position = at
		await send.call(mm)
		await get_tree().process_frame
		print("SELTEST near %s off his frame %s: hover %s" % [at, pr, world_input.hover_unit.get("kind", "none")])
		for pressed in [true, false]:
			var lc := InputEventMouseButton.new()
			lc.button_index = MOUSE_BUTTON_LEFT
			lc.pressed = pressed
			lc.position = at
			await send.call(lc)
		print("SELTEST near: player %s, ring %s" % [player.selected, zone_ring.is_open()])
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
		print("SELTEST box %s takes %s, player %s" % [world_input.box.box(), world_input.spearmen_in(world_input.box.box()), world_input.in_box(player.sprite(), world_input.box.box())])
		return
	var rel := InputEventMouseButton.new()
	rel.button_index = MOUSE_BUTTON_LEFT
	rel.pressed = false
	rel.position = r.end
	await send.call(rel)
	print("SELTEST selected %s of %d, player %s" % [sp.selection(), sp.count(), player.selected])
	if mode == "ring":
		for pressed in [true, false]:
			var lc := InputEventMouseButton.new()
			lc.button_index = MOUSE_BUTTON_LEFT
			lc.pressed = pressed
			lc.position = r.end + Vector2(140, 30)
			await send.call(lc)
		print("SELTEST ring %s, selected %s, player %s" % [zone_ring.is_open(), sp.selection(), player.selected])
		return
	var target := Vector2(-1, -1)
	if mode == "player":
		target = UnitPicking.screen_rect(player.sprite(), cam).get_center()
	else:
		for u: Dictionary in world_input.units_of(["villager"]):
			target = UnitPicking.screen_rect(u.sprite, cam).get_center()
			break
	if target.x >= 0.0:
		var hover := InputEventMouseMotion.new()
		hover.position = target + Vector2(MapControls.PICK_SLACK * 0.5, 0) # (a little beside it)
		await send.call(hover)
		await get_tree().process_frame
		print("SELTEST hover %s" % [world_input.hover_unit.get("kind", "none")])
		if mode == "assign":
			# Right-click there: every selected spearman guards the player.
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
	var before := rig.position
	for i in 8: # zoom toward a point right of center
		var wheel := InputEventMouseButton.new()
		wheel.button_index = MOUSE_BUTTON_WHEEL_UP
		wheel.pressed = true
		wheel.position = target
		send_input(wheel)
		await get_tree().process_frame
	for i in 40:
		await get_tree().process_frame
	print("CAM zoom-to-cursor moved rig ", before, " -> ", rig.position,
		" pixel_scale ", rig.pixel_scale, " cam size ", rig.camera.size,
		" texel ", rig.camera.size * rig.pixel_scale / get_viewport().get_visible_rect().size.y)
	# Middle-drag (grab ground) then right-drag (rotate + tilt).
	for btn in [MOUSE_BUTTON_MIDDLE, MOUSE_BUTTON_RIGHT]:
		var press := InputEventMouseButton.new()
		press.button_index = btn
		press.pressed = true
		press.position = center
		send_input(press)
		for i in 10:
			var mm := InputEventMouseMotion.new()
			mm.position = center + Vector2(i * 12, i * 4)
			mm.relative = Vector2(12, 4)
			send_input(mm)
			await get_tree().process_frame
		var rel := InputEventMouseButton.new()
		rel.button_index = btn
		rel.pressed = false
		send_input(rel)
		for i in 40:
			await get_tree().process_frame
		print("CAM after drag ", btn, ": pos ", rig.position, " yaw ", rad_to_deg(rig.rotation.y))
	# A shaky right click while following the selected player: he rides off,
	# the view neither turns nor lets go of him.
	world_input.select_player()
	rig.follow(player)
	var yaw := rig.rotation.y
	var at := center + Vector2(160, 0)
	for step: Array in [[true, Vector2.ZERO], [true, Vector2(3, 2)], [false, Vector2(4, 1)]]:
		if step[1] != Vector2.ZERO:
			var mm := InputEventMouseMotion.new()
			mm.position = at + step[1]
			mm.relative = Vector2(1, 1)
			mm.button_mask = MOUSE_BUTTON_MASK_RIGHT
			send_input(mm)
			await get_tree().process_frame
		if step[1] == Vector2.ZERO or not step[0]:
			var e := InputEventMouseButton.new()
			e.button_index = MOUSE_BUTTON_RIGHT
			e.pressed = step[0]
			e.position = at + step[1]
			send_input(e)
			await get_tree().process_frame
	for i in 10:
		await get_tree().process_frame
	print("CAM shaky right click: following %s, yaw turned %.2f deg, player riding %s" % [
		rig.following, rad_to_deg(rig.rotation.y - yaw), player.is_moving()])


## Dev (--shoresurvey): see the comment where it is called.
func _shore_survey(prefix: String) -> void:
	for i in 3:
		await get_tree().process_frame
	var v := map.village()
	var cam_yaw := deg_to_rad(START_YAW)
	var sc := map.generator.settings.cell_size / 6.0 * Village.SCALE * v._style_scale("fishers")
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
		var spot: Array = v._find_shore_spot(c, area, Village.SHORE_HUT, sc, all_placed)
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
		var wb: PlacedBuilding = v.buildings[v.buildings.size() - 1]
		var p := wb.node.position
		rig.set_view(Vector3(p.x, 0.0, p.z), cam_yaw, 9.0)
		for i in 40:
			await get_tree().process_frame
		await RenderingServer.frame_post_draw
		var img := get_viewport().get_texture().get_image()
		if img.get_width() < 800:
			var f := int(ceil(1280.0 / img.get_width()))
			img.resize(img.get_width() * f, img.get_height() * f, Image.INTERPOLATE_NEAREST)
		img.save_png("%s_%s.png" % [prefix, k])
		print("SURVEY %s: cell %d yaw %.0f deg -> %s_%s.png" % [k, id, rad_to_deg(wb.node.rotation.y), prefix, k])
