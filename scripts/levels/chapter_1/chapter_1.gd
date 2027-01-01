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
##   G: grid   H: heat   , / .: slower / faster (1x/2x/4x/8x)   P: pause
##   1-9: a control group (MapControls)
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
##     --run                the clock runs on from there (not paused; after --sim too)
##   --perf                 print frame time / draw calls / triangles and quit
##   --village[=yaw] --zoom=n  frame the village
##   --monsters             swamp monsters out now (use with --time=0), view the first
##   --nofow                no fog of war (the whole map and every monster shown)
##   --palisade[=n]         dev (not in the story): a palisade round the hearth cell
##                          and n-1 cells by it (default 3), standing at once;
##     --palisade-rise      going up as in play instead
##     --palisade-stone     the hearth cell's of stone
##     --palisade-road      a road between the first two cells and on out
##   --sandbox              no story (RoadHome): start in the village as it is
##                          (--shot and --perf too, unless --beat is given)
##   --beat=<name>          the story from that beat (RoadHome.BEATS)
##   --seltest[=box|player|assign|ring|near]  box-select the spearmen and player (near: click beside him) with simulated mouse events
##   --outlaws=n            dev: a band of n outlaws (Outlaws) some way off the
##                          lord, framed (with --time: by day awake, by night
##                          asleep); --warband=n: n more spearmen by him
##   --skirmish[=n]         dev: n spearmen and n archers (3) against as many
##                          of a rival faction, framed (0: none yet); Alt+1-8 then
##                          add one at the cursor: our spearman, our archer, a
##                          rival spearman, a rival archer, our shield-bearer, a
##                          rival shield-bearer, our axeman, a rival axeman;
##                          Alt+9 / 0: a battering ram, ours / theirs
@onready var map: Land = $Land

var day_night: DayNightCycle
## The season and weather picked in the settings: looks only.
const LIMITS := preload("res://scripts/campaign/building_limits.gd")
const FORWARD_FIRES := preload("res://scripts/core/village/forward_fires.gd")
const SEASON_LOOK := preload("res://scripts/core/weather/season_look.gd")
var season_look: SEASON_LOOK
var zones: Zones
var build_bar: BuildBar
## Ghost markers on the free building spots (near the cursor; all with Alt).
var spots: BuildSpots
var construction: Construction
## The stored building materials, shown on the storages' decks.
var storage: Storage
## A click on a storage rides the player there; a bubble lists what it holds.
var storage_visit: StorageVisit
## The neighbouring hamlet's folk (the one by the well has a word to say).
var hamlet_folk: HamletFolk
## The world's controls (Level.controls): units, buildings, the build bar, roads.
var world_input: MapControls
## Draws the outlines of what is hovered and selected anew.
var _outline: Callable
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
		map.drop_worker()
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


const SAVE_KEEPER := preload("res://scripts/save/save_keeper.gd")


func _level_ready() -> void:
	# Planks are for the maps where they can be sawn (BuildingLimits "sawing").
	Buildings.planks = limits().get("sawing", "yes") != LIMITS.NEVER
	if not Buildings.planks:
		map.economy.leave_out("planks")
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
		# The transport boat picked / under the cursor (Boats).
		var boats := map.boat_folk().boats
		if boats:
			for bt: Boats.Boat in [boats.selected, boats.hovered]:
				if bt and is_instance_valid(bt.node) and not t.any(func(e: Array) -> bool: return e[0] == bt.node):
					t.append([bt.node, bt == boats.selected])
		pixel_view.set_outlines(t)
	_outline = outline
	map.hovered_building_changed.connect(outline)
	map.selected_building_changed.connect(outline)
	_each_town(func(t: Settlement) -> void:
		t.villagers.boat_selected.connect(func(_b: Object) -> void: outline.call(null)))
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
	heat_shade.villagers = map # (every settlement's: Land.torch_points)
	heat_shade.view = rig
	heat_shade.spearmen = map.spearmen()
	_setup_fog_of_war(args.has("nofow"))
	# Villagers' hearts: 2D over the low-res image (true colors, no tonemap).
	var hearts := Node2D.new()
	hearts.name = "Hearts"
	pixel_view.add_overlay(hearts)
	_each_town(func(t: Settlement) -> void:
		t.villagers.heart_layer = hearts
		t.villagers.heart_camera = pixel_view.render_camera())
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
	var con := get_node_or_null("/root/Console") as DevConsole
	if con:
		con.add_command("skirmish", func(a: PackedStringArray) -> String:
			dev_skirmish(clampi(int(a[0]), 0, 10) if not a.is_empty() else 3)
			return "Ours in crimson, the rivals in mustard. At the cursor: 1 our spearman, 2 our archer, 3 a rival spearman, 4 a rival archer, 5 our shield-bearer, 6 a rival shield-bearer, 7 our axeman, 8 a rival axeman (Shift: game speed).",
			"A fight to look at: n spearmen and n archers (3) against as many of a rival faction (0: an empty field); then 1-8 add fighters at the cursor.",
			"skirmish [n]", Callable(), self)
		con.add_command("nightlook", func(_a: PackedStringArray) -> String:
			night_fight.on = not night_fight.on
			return "Night fights: moonlight, firelight and brighter soldiers." if night_fight.on else "Night fights as they were.",
			"Switches the look of fights by night on and off, to compare.", "nightlook", Callable(), self)
		con.add_command("juice", func(a: PackedStringArray) -> String:
			if not a.is_empty() and a[0].is_valid_float():
				FightMotion.power = clampf(a[0].to_float(), 0.5, FightMotion.POWER_MOST)
				FightMotion.juice = true
			else:
				FightMotion.juice = not FightMotion.juice
			return "Weighty blows, strength %.1f: freeze, streaks, white blink, arrows that stay." % FightMotion.power if FightMotion.juice else "Blows as they were.",
			"Switches the weight of blows on and off, or sets how strong they are (0.5 to 3).", "juice [strength]", Callable(), self)
		con.add_command("ram", func(a: PackedStringArray) -> String:
			var hit: Variant = world_input.ground_at(get_viewport().get_visible_rect().size * 0.5)
			if hit == null:
				return "No ground there."
			var theirs := not a.is_empty() and a[0] == "rivals"
			dev_ram(Vector2(hit.x, hit.z), theirs)
			return "The rivals bring a ram." if theirs else "A ram, and six men: select them, right-click the trunk.",
			"A battering ram in the middle of the view, with six men (rivals: theirs, at the nearest building).",
			"ram [rivals]", Callable(), self)
		con.add_command("trebuchet", func(_a: PackedStringArray) -> String:
			var hit: Variant = world_input.ground_at(get_viewport().get_visible_rect().size * 0.5)
			if hit == null:
				return "No ground there."
			dev_trebuchet(Vector2(hit.x, hit.z))
			return "A trebuchet, and four men: select them, right-click it.",
			"A trebuchet in the middle of the view, with four men.", "trebuchet", Callable(), self)
		con.add_command("veteran", func(a: PackedStringArray) -> String:
			var sp := map.spearmen()
			var n := clampi(int(a[0]), 0, 9) if not a.is_empty() else Spearmen.VETERAN_NIGHTS
			var who := sp.selection()
			if who.is_empty():
				who.assign(range(sp.count()))
			for i in who:
				sp.man(i).nights = n
			return "%d of your men have fought on %d nights." % [who.size(), n],
			"Sets the nights fought of the selected soldiers (all, if none is selected): n (3, a veteran).",
			"veteran [n]", Callable(), self)
		con.add_command("decay", func(a: PackedStringArray) -> String:
			var days := clampf(float(a[0]), 0.0, 20.0) if not a.is_empty() else 1.0
			map.spearmen().fx.age(days)
			return "The dead lie %.1f days longer." % days,
			"Dead bodies decay by so many days at once: n (1; after about %d nothing is left)." % int(FightFx.DECAY_DAYS),
			"decay [n]", Callable(), self)
	outlaws.seen = map.fog_of_war().seen
	map.spearmen().outlaws = outlaws
	rams = Rams.new()
	rams.name = "Rams"
	map.add_child(rams)
	rams.setup(map, outlaws)
	map.spearmen().rams = rams
	trebuchets = Trebuchets.new()
	trebuchets.name = "Trebuchets"
	map.add_child(trebuchets)
	trebuchets.setup(map, rams)
	map.spearmen().trebuchets = trebuchets
	night_fight = NightFight.new()
	night_fight.name = "NightFight"
	map.add_child(night_fight)
	night_fight.setup(map.spearmen(), outlaws, rig)
	night_fight.day_night = day_night
	heat_shade.fights = night_fight
	map.beasts().setup(map, player, outlaws)
	_add_beasts()
	outlaws.damaged.connect(func(pos: Vector2) -> void: (audio as AudioManager).hit_at(pos))
	map.generated.connect(func(_s: Dictionary) -> void:
		trebuchets.clear()
		rams.clear()
		outlaws.clear())
	# Swamp monsters are drawn to the people about: the player and villagers out.
	map.monsters().prey = func() -> Dictionary:
		var p := map.outdoor()
		p.merge(map.spearmen().people())
		if map.ox_carts:
			p.merge(map.ox_carts.people())
		p[player] = player.map_position()
		return p
	# Their stings hurt the player, the villagers and the spearmen.
	map.monsters().stung.connect(func(target: Object, damage: float) -> void:
		if target == player:
			player.hurt(damage)
		elif target is Spearmen.Spearman:
			map.spearmen().hurt(target, damage)
		elif target.has_meta("charge_name"): # (an ox before its cart)
			map.ox_carts.harm(target, damage)
		else:
			map.hurt_villager(target, damage))
	# ... but keep out of the light: the villagers' torches and the player's
	# (the fire's light they read from the heated cells themselves).
	# A villager's or spearman's own torch is braved by a crowd of 3, the
	# player's (wider) light only by 7.
	map.monsters().lights = func() -> PackedVector4Array:
		var l := PackedVector4Array()
		for t: Vector4 in map.torch_points() + map.spearmen().torch_points():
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
	map.worn.lord = player # (their footsteps count too: ways worn by walking)
	map.worn.hamlet = hamlet_folk
	_build_zones()
	spots.focus_changed.connect(func() -> void:
		# The fireflies under the cursor draw together: a soft pop.
		if spots.focus != BuildSpots.NONE:
			audio.play("plop_high", -9.0))
	# Looking into a storage: its bubble on the HUD.
	storage_visit = StorageVisit.new()
	storage_visit.name = "StorageVisit"
	map.add_child(storage_visit)
	storage_visit.setup(storage, player, pixel_view.render_camera(), rig, ui)
	storage_visit.stores = func() -> Array[Storage]:
		var out: Array[Storage] = []
		for t in map.settlements:
			out.append(t.storage)
		if map.ox_carts:
			out.append(map.ox_carts.loose)
		return out
	storage_visit.storage_near = func(p: Vector2) -> Storage: return map.town_near(p).storage
	# Clicking an item in the lord's pack (under his portrait) puts it back.
	(ui.get_node("PlayerPortrait") as PlayerPortrait).pack_item_clicked.connect(storage_visit.put_back)
	world_input.setup_world(map, zones, spots, build_bar, storage, storage_visit)
	var tabs := ControlGroupTabs.new()
	tabs.name = "ControlGroups"
	tabs.groups = world_input.groups
	tabs.spearmen = map.spearmen()
	tabs.recall = world_input.recall_group
	tabs.compass = compass
	ui.add_child(tabs)
	world_input.hamlet_folk = hamlet_folk
	world_input.outlaws = outlaws
	world_input.rams = rams
	world_input.trebuchets = trebuchets
	# (Struck while he rides at a monster or nest, the lord keeps at it.)
	outlaws.lord_busy = func() -> bool: return world_input.lord.target != null
	# Details panel for the selected building (bottom left).
	var details := BuildingDetails.new()
	details.name = "BuildingDetails"
	details.map = map
	details.construction = construction
	details.storage = storage
	details.zones = zones
	details.rig = rig
	details.pixel_view = pixel_view
	ui.add_child(details)
	details.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
	details.grow_vertical = Control.GROW_DIRECTION_BEGIN
	details.position += Vector2(6, -6)
	map.selected_building_changed.connect(details.show_building)
	# The selected transport boat (same corner): captain, aboard, cargo.
	var boat_panel := BoatDetails.new()
	boat_panel.name = "BoatDetails"
	boat_panel.map = map
	ui.add_child(boat_panel)
	boat_panel.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
	boat_panel.grow_vertical = Control.GROW_DIRECTION_BEGIN
	boat_panel.position += Vector2(6, -6)
	_each_town(func(t: Settlement) -> void:
		t.villagers.boat_selected.connect(func(_b: Object) -> void:
			var bs := map.boat_folk().boats
			boat_panel.show_boat(bs.selected if bs else null)))
	# Anyone else picked lets go of the boat.
	var drop_boat := func() -> void:
		for f in map.folks():
			if f.boats:
				f.boats.select(null)
	map.selected_building_changed.connect(func(b: PlacedBuilding) -> void:
		if b:
			drop_boat.call())
	map.spearmen().selected_changed.connect(func(i: int) -> void:
		if i >= 0:
			drop_boat.call())
	# The selected villager: what they are up to (same corner; selecting a
	# villager clears the building selection and back).
	var npc := NpcDetails.new()
	npc.name = "NpcDetails"
	npc.source = map.villagers()
	ui.add_child(npc)
	npc.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
	npc.grow_vertical = Control.GROW_DIRECTION_BEGIN
	npc.position += Vector2(6, -6)
	# One villager at a time, in whichever settlement.
	_each_town(func(t: Settlement) -> void:
		t.villagers.selected_changed.connect(func(i: int) -> void:
			if i >= 0:
				for f in map.folks():
					if f != t.villagers:
						f.select_worker(-1)
				npc.source = t.villagers
				npc.show_worker(i)
				drop_boat.call()
				outlaws.select(-1)
				player.selected = false
			elif npc.source == t.villagers:
				npc.show_worker(i)))
	map.generated.connect(func(_s: Dictionary) -> void:
		npc.source = map.villagers()
		npc.show_worker(-1))
	# The selected spearman (same corner, same panel style).
	var guard := NpcDetails.new()
	guard.name = "SpearmanDetails"
	guard.source = map.spearmen()
	ui.add_child(guard)
	guard.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
	guard.grow_vertical = Control.GROW_DIRECTION_BEGIN
	guard.position += Vector2(6, -6)
	map.spearmen().selected_changed.connect(guard.show_worker)
	# (The build menu opens from either.)
	build_bar.attach(npc)
	build_bar.attach(guard)
	# The selected outlaw (same corner): who he is, what he does.
	var foe := NpcDetails.new()
	foe.name = "OutlawDetails"
	foe.source = outlaws
	ui.add_child(foe)
	foe.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
	foe.grow_vertical = Control.GROW_DIRECTION_BEGIN
	foe.position += Vector2(6, -6)
	outlaws.selected_changed.connect(foe.show_worker)
	map.spearmen().selected_changed.connect(func(i: int) -> void:
		if i >= 0:
			outlaws.select(-1))
	map.selected_building_changed.connect(func(b: PlacedBuilding) -> void:
		if b:
			outlaws.select(-1))
	map.selected_building_changed.connect(func(b: PlacedBuilding) -> void:
		if b:
			map.drop_worker()
			map.spearmen().select(-1)
			player.selected = false)
	# The player is selected like the units: a villager (also picked from a
	# building's panel) lets go of him. Spearmen can be selected with him.
	map.generated.connect(func(_s: Dictionary) -> void: player.selected = false)
	day_night = DayNightCycle.new()
	day_night.name = "DayNight"
	pixel_view.day_night = day_night
	add_child(day_night)
	if night_fight:
		night_fight.day_night = day_night
	day_night.setup($Sun, ($WorldEnvironment as WorldEnvironment).environment, map)
	season_look.bind(day_night, player)
	(ui.get_node("ResourceBar") as ResourceBar).clock = day_night # rates per in-game day
	sky_clock.clock = day_night
	if args.has("time"):
		day_night.time_of_day = float(args.time)
		day_night.paused = not args.has("run")
		day_night._apply()
	(audio as AudioManager).setup_world(map, day_night)
	(audio as AudioManager).bells_rang.connect(sky_clock.glow)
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
	defeat = DEFEAT.new()
	defeat.name = "Defeat"
	add_child(defeat)
	defeat.setup(self)
	_trainers()
	_ox_carts()
	var towers: Node = load("res://scripts/core/village/stone_towers.gd").new()
	towers.name = "StoneTowers"
	map.add_child(towers)
	towers.setup(map)
	map.watch = load("res://scripts/core/village/lookouts.gd").new()
	map.watch.name = "Lookouts"
	map.add_child(map.watch)
	map.watch.setup(map, player, towers)
	# Out of view, the lord's pin on the edge of the screen, with Space.
	var marker := FocusMarker.new()
	if story:
		marker.setup(self, PlayerPortrait.PORTRAIT, story.hud.view_band, story.hud.edge_room)
	else:
		marker.setup(self, PlayerPortrait.PORTRAIT)
	add_child(marker)
	SAVE_KEEPER.add_to(self)


## Trainers: recruits at a training camp drill while a veteran of their
## arm stands there (Spearmen.Spearman.veteran: fought on three nights) -
## one the player sends (select him, right-click the camp) (Villagers
## .drill_rate, arm_rate; Spearmen.trains_at). With the story and without
## (--sandbox). With no man of that arm at all they drill on their own (no
## dead end: the first of an arm). Recruits left waiting say so, once the
## camp is in view (RecruitComplaints).
func _trainers() -> void:
	_each_town(_limit_town)
	zones.limits_changed.connect(func() -> void: map.settlements.map(_limit_town))
	_each_town(func(t: Settlement) -> void:
		t.villagers.drill_rate = func(camp: PlacedBuilding) -> float:
			return _trained_by(camp, "spear", t.villagers)
		t.villagers.ram_out = lay_ram
		t.villagers.ram_room = _ram_spot
		t.villagers.arm_rate = func(camp: PlacedBuilding, arm: String) -> float:
			return _trained_by(camp, arm, t.villagers))
	RecruitComplaints.add_to(self)
	ShortageBarks.add_to(self) # (torches out, hunger: said in a bark)
	var calls: Node = load("res://scripts/levels/chapter_1/carpenter_calls.gd").new()
	calls.name = "CarpenterCalls" # (the last carpenter gone: said in a bark)
	add_child(calls)
	calls.setup(self)
	var cries: Node = load("res://scripts/levels/chapter_1/flee_calls.gd").new()
	cries.name = "FleeCalls" # (who is attacked cries for help)
	add_child(cries)
	cries.setup(self)


## 1 while a veteran of `arm` trains at `camp` - or nobody of `folk` carries
## that arm yet; else 0 (they wait).
func _trained_by(camp: PlacedBuilding, arm: String, folk: Villagers) -> float:
	var sp := map.spearmen()
	return 1.0 if (sp.first_alone and sp.arm_count(arm, folk) == 0) or sp.trains_at(camp, arm) else 0.0


## The ox carriers (OxCarts) and their trips' popout: only on a map with other
## places to drive to (LandSettings.places).
func _ox_carts() -> void:
	if map.settings.places.is_empty():
		return
	var carts := Node3D.new()
	carts.set_script(load("res://scripts/core/village/ox_carts.gd"))
	carts.name = "OxCarts"
	map.add_child(carts)
	map.ox_carts = carts
	carts.setup(map, day_night)
	map.generated.connect(func(_s: Dictionary) -> void: carts.setup(map, day_night))
	_each_town(func(t: Settlement) -> void: t.villagers.carts = carts)
	carts.said.connect((get_node("ShortageBarks") as ShortageBarks).say)
	var trips := PanelContainer.new()
	trips.set_script(load("res://scripts/ui/trip_planner.gd"))
	trips.name = "TripPlanner"
	trips.map = map
	var details := ui.get_node("BuildingDetails") as BuildingDetails
	trips.beside = details
	ui.add_child(trips)
	details.trips = trips
	map.selected_building_changed.connect(trips.show_building)


## Dev (--outlaws, --warband): a band this far off the lord.
const DEV_BAND_OFF := 22.0
## Its sleep spots this far round its middle (a fire's place), its guard
## spots this far.
const DEV_BAND_SLEEP := 1.6
const DEV_BAND_GUARD := 3.6


## The beasts on foot of this map (Land.beasts): none in Chapter I.
func _add_beasts() -> void:
	pass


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


## Dev (--skirmish, the console's `skirmish`): `n` spearmen and `n` archers of
## ours against as many of a rival faction, drawn up facing each other across
## the screen on open ground some way off the lord - framed. They go at each
## other at once; ours guard nobody (give them a charge after).
const SKIRMISH_OFF := 20.0
const SKIRMISH_GAP := 11.0


## How fights look by night (NightFight).
var night_fight: NightFight
## The battering rams (Rams).
var rams: Rams
## The trebuchets (Trebuchets).
var trebuchets: Trebuchets


## A ram or a trebuchet (`good`) the carpenter has made: where it was made
## (`at`, its head to `along`), else on open ground by the workshop at `by`.
func lay_ram(by: Vector2, at := Vector2.INF, along := Vector2.ZERO, good := "rams") -> void:
	if not at.is_finite():
		var spot := _ram_spot(by, good)
		at = spot[0]
		along = spot[1]
	if good == "trebuchets":
		trebuchets.add(at, along)
	else:
		rams.add(at, along)
	audio.play("plop_high")


## Open ground for a ram (or a trebuchet: `good`) by the workshop at `by`, [place,
## way]: nothing standing or lying where it goes, nor beside it, where the carpenter works.
func _ram_spot(by: Vector2, good := "rams") -> Array[Vector2]:
	var right := rig.camera.global_basis.x
	var dir := Vector2(right.x, right.z).normalized()
	var fire := Vector2(map.fire_position().x, map.fire_position().z)
	var best := map.player_paths.walkable_position(by)
	var least := INF
	var best_dir := dir
	# (Half its length and half its width.)
	var room := Vector2(Rams.LENGTH * 0.5, Rams.RADIUS)
	if good == "trebuchets":
		room = Vector2(Trebuchets.LONG * 0.5 + 0.8, Trebuchets.WIDE + 0.25) * Trebuchets.SIZE
	var far := RAM_RINGS[-1] + room.x * 2.0
	var solid: Array[PackedVector2Array] = []
	for b in map.village().buildings:
		solid.append(b.footprint)
	for f: PackedVector2Array in map.village().deco_footprints:
		solid.append(f)
	solid = solid.filter(func(f: PackedVector2Array) -> bool: return not f.is_empty() and f[0].distance_to(by) < far + 4.0)
	for ring in RAM_RINGS: # (near first)
		for turn: float in [0.0, 0.5, -0.5, PI * 0.5]: # (across the view, else turned)
			var along := dir.rotated(turn)
			for n in 16:
				var at := by + Vector2.from_angle(n * TAU / 16.0) * ring
				var cost := _ram_cost(at, along, fire, solid, room)
				if cost < least:
					least = cost
					best = at
					best_dir = along
				if cost == 0.0:
					return [best, best_dir]
	return [best, best_dir]


const RAM_RINGS: Array[float] = [2.5, 4.0, 5.5, 7.0, 9.0]
## Room kept beside the trunk, and past its ends (someone works there too).
const RAM_BESIDE := 0.9
const RAM_ENDS := 1.4


## What stands in the way at `at` of a ram or an engine `room` large (_ram_spot;
## 0: nothing).
func _ram_cost(at: Vector2, along: Vector2, fire: Vector2, solid: Array[PackedVector2Array], room: Vector2) -> float:
	var half := along * (room.x + RAM_ENDS)
	var side := along.orthogonal() * (room.y + RAM_BESIDE)
	var strip := PackedVector2Array([at - half - side, at + half - side, at + half + side, at - half + side])
	var cost := 0.0
	for f in solid:
		if not Geometry2D.intersect_polygons(strip, f).is_empty():
			cost += 10.0
	for pile: Storage.Pile in storage._piles:
		cost += 5.0 * float(Geometry2D.is_point_in_polygon(pile.pos, strip))
	if Geometry2D.get_closest_point_to_segment(fire, at - half, at + half).distance_to(fire) < 2.0:
		cost += 10.0
	for r in rams.all:
		if Geometry2D.get_closest_point_to_segment(r.pos, at - half, at + half).distance_to(r.pos) < 2.0:
			cost += 10.0
	for e in trebuchets.all:
		if Geometry2D.get_closest_point_to_segment(e.pos, at - half, at + half).distance_to(e.pos) < 2.4 + room.y:
			cost += 10.0
	var ends := [map.generator.walk_at(at - along * 1.6), map.generator.walk_at(at + along * 1.6)]
	for q in range(-3, 4): # (dry, open, even ground)
		var p := at + along * q * 0.8
		if absf(map.generator.walk_at(p) - lerpf(ends[0], ends[1], (q * 0.8 + 1.6) / 3.2)) > 0.12:
			cost += 1.0
		for e: float in [-maxf(0.8, room.y), 0.0, maxf(0.8, room.y)]:
			var o := p + along.orthogonal() * e
			if map.player_paths.walkable_position(o).distance_to(o) > 0.3:
				cost += 1.0
	return cost


## Dev: a ram at map point `at` - ours, lying there, six spearmen by it; or
## the rivals' (`theirs`), carried at the nearest building.
func dev_ram(at: Vector2, theirs := false) -> void:
	var sp := map.spearmen()
	var right := rig.camera.global_basis.x
	var dir := Vector2(right.x, right.z).normalized()
	at = map.player_paths.walkable_position(at)
	if theirs and not skirmish_on():
		_rivals = outlaws.spawn_troop(0, 0, at, dir)
	var r := rams.add(at, dir, _rivals if theirs else null)
	for i in Rams.MEN:
		var p := map.player_paths.walkable_position(rams.place(r, i) + dir.orthogonal() * (0.9 if i < 3 else -0.9))
		if theirs:
			outlaws.reinforce(_rivals, "spear", p, dir)
		else:
			var s := sp.post(p, "spear")
			sp.send([sp.index_of(s)], p)
	audio.play("plop_high")


## Dev (--siege, with --build=carpenter): the weapon workshop stands, selected,
## its carpenter, the planks, ore and rope for a few trebuchets and four spearmen are there:
## only what it makes is left to choose.
func _dev_siege() -> void:
	var shop: PlacedBuilding
	for i in 600: # (--build may still be at it)
		for b in map.village().buildings:
			if b.def_id == "carpenter" and is_instance_valid(b.node):
				shop = b
		if shop != null:
			break
		await get_tree().process_frame
	if shop == null:
		return
	var folk := map.folk_at(shop)
	var at := Vector2(shop.node.global_position.x, shop.node.global_position.z)
	folk.arm_workshop(shop)
	for good: String in ["wood", "planks", "ore", "rope", "food"]:
		folk.storage.deposit(good, 60, map.village_center(), null, true)
	folk.join("Hanno", "carpenter", "master", map.player_paths.walkable_position(at + Vector2(2.5, 2.5)))
	var sp := map.spearmen()
	for i in Trebuchets.MEN:
		sp.post(map.player_paths.walkable_position(map.village_center() + Vector2(-3.0 + i * 1.3, 4.5)), "spear")
	rig.follow(null)
	rig.set_view(shop.node.global_position, deg_to_rad(START_YAW), 20.0)
	map.set_selected_building(shop)


## Dev: a trebuchet at map point `at`, four spearmen by it.
func dev_trebuchet(at: Vector2) -> void:
	var sp := map.spearmen()
	var right := rig.camera.global_basis.x
	at = map.player_paths.walkable_position(at)
	var e := trebuchets.add(at, Vector2(right.x, right.z).normalized())
	for i in Trebuchets.MEN:
		var p := map.player_paths.walkable_position(trebuchets.place(e, i))
		var s := sp.post(p, "spear")
		sp.send([sp.index_of(s)], p)
	audio.play("plop_high")


## The rivals of the test fight (dev_skirmish; null: none on): while they are
## on the map, Alt+1-8 put more fighters at the cursor (dev_fighter).
var _rivals: Outlaws.Band


## A test fight is on.
func skirmish_on() -> bool:
	return _rivals != null and outlaws.bands().has(_rivals)


## Dev: one more fighter at map point `at` (keys Alt+1-8 in a test fight:
## FIGHTERS), [ours, arm]. He goes
## for the nearest enemy; our men standing idle go for a new rival.
const FIGHTERS := [[true, "spear"], [true, "bow"], [false, "spear"], [false, "bow"], [true, "shield"], [false, "shield"],
	[true, "axe"], [false, "axe"]]


func dev_fighter(kind: int, at: Vector2) -> void:
	var arm: String = FIGHTERS[kind][1]
	var sp := map.spearmen()
	if FIGHTERS[kind][0]:
		var s := sp.post(at, arm)
		var foe := outlaws.next_near(null, s.pos, INF, sp._gone_for.bind(s))
		if foe:
			sp.attack(sp.index_of(s), foe)
	else:
		var right := rig.camera.global_basis.x
		var o := outlaws.reinforce(_rivals, arm, at, -Vector2(right.x, right.z))
		outlaws.alarm(_rivals)
		for i in sp.count():
			var s := sp.man(i)
			if s.charge == null and s.prey == null:
				sp.attack(i, o)
	audio.play("plop_high")


func dev_skirmish(n := 3) -> Outlaws.Band:
	var mid := _open_spot(player.map_position(), SKIRMISH_OFF)
	rig.set_view(Vector3(mid.x, 0.0, mid.y), deg_to_rad(START_YAW), float(args.get("zoom", "16")))
	var right := rig.camera.global_basis.x
	var across := Vector2(right.x, right.z).normalized()
	var band := outlaws.spawn_troop(n, n, mid + across * SKIRMISH_GAP * 0.5, -across)
	_rivals = band
	outlaws.alarm(band)
	for i in n * 2:
		var s := map.spearmen().post(Outlaws.line_spot(mid - across * SKIRMISH_GAP * 0.5, across, i, n, n), "bow" if i >= n else "spear")
		map.spearmen().attack(map.spearmen().index_of(s), band.men[n - 1 - i % n]) # (archers too: the spearmen come first)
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
	if args.has("join"): # (--join=all, --join=refuge: run from the start)
		for i in map.village().places.size():
			if String(args.join) == "all" or String(map.village().places[i].title).to_lower().contains(String(args.join)):
				join_place(i)
	if args.has("outlaws") or args.has("warband"):
		dev_war(int(args.get("outlaws", "0")), int(args.get("warband", "0")))
	if args.has("siege"):
		_dev_siege()
	if args.has("skirmish"):
		dev_skirmish(int(args.skirmish) if str(args.skirmish).is_valid_int() else 3)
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
	if args.has("palisade") and not held_back(Zones.PALISADE):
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
			# The nearest cell that offers it - and where it fits after all
			# (zones.plan finds no spot in some: on to the next). Nearest
			# first, each asked only when its turn comes (options is slow).
			var cells: Array = map.cells.duplicate()
			cells.sort_custom(func(p: Cell, q: Cell) -> bool: return p.centroid.distance_to(vc) < q.centroid.distance_to(vc))
			for c: Cell in cells:
				if not zones.options(c.id).any(func(o: Dictionary) -> bool: return o.ok and o.id == bid):
					continue
				print("BUILD %s: cell %d" % [bid, c.id])
				var had := construction.has_sites(c.id)
				zones.plan(c.id, bid)
				if not had and not construction.has_sites(c.id):
					continue
				construction.finish_now(c.id)
				print("BUILT %s in cell %d" % [bid, c.id])
				break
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
	if args.has("uishots"):
		_ui_prep()
	if args.has("sim"):
		# Dev: run the settlement at 8x for N game seconds, print the stock.
		day_night.paused = false
		Engine.time_scale = 8.0
		await get_tree().create_timer(float(args.sim) / 8.0, true, false, true).timeout
		Engine.time_scale = 1.0
		day_night.paused = not args.has("run")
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
	if args.has("boattest"):
		await _boat_test(String(args.boattest))
	if args.has("boatcursor"):
		await _boat_cursor_test(String(args.boatcursor))
	if args.has("rowtest"):
		await _row_test(String(args.rowtest))
	if args.has("docktest"):
		await _dock_test(String(args.docktest))
	if args.has("stationtest"):
		await _station_test(String(args.stationtest))
	if args.has("lookshot"):
		await _look_shot(String(args.lookshot))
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
	if args.has("uishots"):
		await _ui_shots(String(args.uishots))
		get_tree().quit()
		return
	if args.has("shot"):
		await take_shot(String(args.shot), int(args.get("frames", "30")))
		get_tree().quit()


## Dev (--uishots, before --sim): fills the village for the panels' shots
## (_ui_shots): more hands, plenty of the raw goods (no arms: they are made
## and waited for), one more hut planned (a site), an apprentice asked for
## at every craft's building, the workshop on bows, the forge on
## battle-axes, the pit on bog ore, men of every arm and boats of both
## kinds queued. (Masters of every craft: --crafts=boatwright,mason,smith;
## --build=carpenter,... first: the rest stand only in its range.)
func _ui_prep() -> void:
	var v := map.villagers()
	var sc := map.village_center()
	for i in 16:
		v.dev_spawn(map.player_paths.walkable_position(dev_spread(sc, i, 16)))
	for res: String in ["wood", "reed", "mud", "stone", "ore", "food"]:
		storage.deposit(res, 40, sc, null, true)
	# A site: one more hut, in the nearest of a few cells that take it.
	var cells: Array = map.cells.duplicate()
	cells.sort_custom(func(p: Cell, q: Cell) -> bool: return p.centroid.distance_to(sc) < q.centroid.distance_to(sc))
	for c: Cell in cells.slice(0, 12):
		if not zones.options(c.id).any(func(o: Dictionary) -> bool: return o.ok and o.id == "hut"):
			continue
		zones.plan(c.id, "hut")
		if construction.has_sites(c.id):
			print("UIPREP site in cell %d" % c.id)
			break
	print("UIPREP buildings %s" % ", ".join(map.village().buildings.map(func(b: PlacedBuilding) -> String: return b.def_id)))
	for b in map.village().buildings:
		if not is_instance_valid(b.node):
			continue
		v.queue_apprentice(b)
		match b.def_id:
			"carpenter":
				v.set_bench(b, "bows")
			"forge":
				v.arm_forge(b)
			"digpit":
				v.set_dig(b, "ore")
			"training_camp":
				for arm: String in ["spear", "shield", "axe", "bow"]:
					v.queue_training(b, 2, arm)
			"boatyard":
				v.queue_boat(b, 2)
				v.queue_boat(b, 1, &"big")


## Dev (--uishots=<dir>): the building panel of each kind of building in
## turn (the first of each, in every settlement), cut out of the window at
## 3x as <dir>/<id>.png - with the ox carriers' trips beside theirs - then
## the site under construction (_ui_prep), a damaged and a badly damaged
## hut. Prints each panel's size (a panel taller than the view is cut off
## at its top).
func _ui_shots(dir: String) -> void:
	DirAccess.make_dir_recursive_absolute(dir)
	var details := ui.get_node("BuildingDetails") as BuildingDetails
	var seen := {}
	var hut: PlacedBuilding = null
	var site: PlacedBuilding = null
	for t in map.settlements:
		if site == null and not t.construction.sites().is_empty():
			site = t.construction.sites()[0]
		for b in t.buildings():
			if not is_instance_valid(b.node) or not t.construction.site_info(b).is_empty():
				continue
			if seen.has(b.def_id):
				continue
			seen[b.def_id] = true
			if b.def_id == "hut":
				hut = b
			await _ui_shot(details, b, dir.path_join(b.def_id + ".png"))
	if site != null:
		await _ui_shot(details, site, dir.path_join("site.png"))
	# Damaged, then badly (as the console's wreck).
	if hut != null:
		map.damage.on = true
		for blows: Array in [[15, "damaged"], [30, "broken"]]:
			for i in int(blows[0]):
				map.damage.strike(hut, 1.0, Vector2(hut.node.global_position.x, hut.node.global_position.z) + Vector2(3, 0))
			await _ui_shot(details, hut, dir.path_join(String(blows[1]) + ".png"))
	# The foldouts open: each with a list once more.
	BuildingDetails._open = {"crew": true, "residents": true}
	var opened := {}
	for t in map.settlements:
		for b in t.buildings():
			if opened.has(b.def_id) or not is_instance_valid(b.node) or not t.construction.site_info(b).is_empty() \
					or map.damage.hurt(b) > 0.0:
				continue
			var info := t.villagers.building_info(b)
			if (info.crew as Array).is_empty() and (info.people as Array).is_empty():
				continue
			opened[b.def_id] = true
			await _ui_shot(details, b, dir.path_join(b.def_id + "_open.png"))
	BuildingDetails._open = {}
	# What a hovered row stands for, outlined in the world: a farm's fields,
	# the carpenter's master.
	for t in map.settlements:
		for b in t.buildings():
			if b.def_id in ["farm", "carpenter"] and is_instance_valid(b.node) and not opened.has("link:" + b.def_id):
				var seats := t.villagers.seat_info(b)
				if b.def_id == "carpenter" and (seats.get("master", []) as Array).is_empty():
					continue
				opened["link:" + b.def_id] = true
				map.set_selected_building(b)
				var at := (b.node as Node3D).global_position
				rig.set_view(Vector3(at.x, 0.0, at.z), deg_to_rad(START_YAW), START_ZOOM * 0.4)
				for i in 12:
					await get_tree().process_frame
				if b.def_id == "farm":
					details._link_to("fields")
				else:
					details._link_person(seats.master[0])
				for i in 4:
					await get_tree().process_frame
				await RenderingServer.frame_post_draw
				get_viewport().get_texture().get_image().save_png(dir.path_join("link_%s.png" % b.def_id))
				print("UISHOT link ", b.def_id)
				details._unlink()
				map.set_selected_building(null)
	# The workplaces list, opened from the villager count.
	var pop: Control = resource_bar._entries.get("population", {}).get("box")
	if pop:
		workplaces.toggle(pop.get_global_rect())
		for i in 6:
			await get_tree().process_frame
		await RenderingServer.frame_post_draw
		var img := _view_image()
		var cut := Rect2i(workplaces.get_global_rect().merge(pop.get_global_rect()).grow(3.0)).intersection(Rect2i(Vector2i.ZERO, img.get_size()))
		var part := img.get_region(cut)
		part.resize(cut.size.x * 3, cut.size.y * 3, Image.INTERPOLATE_NEAREST)
		part.save_png(dir.path_join("workplaces.png"))
		print("UISHOT workplaces %dx%d" % [roundi(workplaces.size.x), roundi(workplaces.size.y)])
		workplaces.toggle(Rect2())
	print("UISHOTS done")


## The window's picture at the UI's own size (its rects fit it as they are).
func _view_image() -> Image:
	var img := get_viewport().get_texture().get_image()
	var view := Vector2i(get_viewport().get_visible_rect().size)
	img.resize(view.x, view.y, Image.INTERPOLATE_NEAREST)
	return img


## Selects `b`, waits `frames`, saves its panel (and the trips beside it,
## if open) from the window at 3x to `path`.
func _ui_shot(details: BuildingDetails, b: PlacedBuilding, path: String, frames := 12) -> void:
	map.set_selected_building(b)
	# (the building in the middle of the view, for the whole-frame shot)
	if is_instance_valid(b.node):
		var at := (b.node as Node3D).global_position
		rig.set_view(Vector3(at.x, 0.0, at.z), deg_to_rad(START_YAW), START_ZOOM * 0.55)
	for i in frames:
		await get_tree().process_frame
	# (the whole frame without the panel, still selected)
	details.modulate.a = 0.0
	for i in 2:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(path.get_basename() + "_full.png")
	details.modulate.a = 1.0
	for i in 2:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var img := _view_image()
	var r := details.get_global_rect()
	if details.trips and details.trips.visible:
		r = r.merge(details.trips.get_global_rect())
	var cut := Rect2i(r.grow(3.0)).intersection(Rect2i(Vector2i.ZERO, img.get_size()))
	var part := img.get_region(cut)
	part.resize(cut.size.x * 3, cut.size.y * 3, Image.INTERPOLATE_NEAREST)
	part.save_png(path)
	print("UISHOT %s %s panel %dx%d%s" % [path, b.def_id, roundi(r.size.x), roundi(r.size.y),
		" (cut off at the top)" if r.position.y < 0.0 else ""])
	map.set_selected_building(null)


## Dev (--boattest[=men]): the first cargo (else war) boat gets its captain,
## loads at the nearest storage, crosses the water and lands on the far
## shore, unloading there (men: two spearmen board first and step off
## there); prints each step and frames the boat for the shot.
func _boat_test(what: String) -> void:
	var vs := map.villagers()
	var boats := vs.boats
	boats.spearmen = map.spearmen()
	var b: Boats.Boat = null
	for k: StringName in [&"big"]:
		if b == null and not boats.boats_of(k).is_empty():
			b = boats.boats_of(k)[0]
	if b == null:
		print("BOATTEST no transport boat")
		return
	boats.select(b) # (its outline and panel, as the player sees it)
	Engine.time_scale = 6.0
	var wait := func(cond: Callable, secs: float) -> bool:
		var t := 0.0
		while not cond.call() and t < secs:
			await get_tree().process_frame
			t += get_process_delta_time()
		return cond.call()
	var aboard := func() -> bool: return b.captain != null and (b.captain as Villagers.Worker).aboard
	print("BOATTEST captain aboard %s" % await wait.call(aboard, 400.0))
	if what == "men":
		var sp := map.spearmen()
		for i in mini(2, sp.count()): # (near the landing: the camp may lie across a stream)
			sp.put(i, boats.landing_of(b) + Vector2(1.5 + i, 1.0))
		print("BOATTEST boarding %d" % boats.board_men(b, [0, 1]))
		player.teleport(boats.landing_of(b) + Vector2(-2.0, 1.5))
		print("BOATTEST lord boarding %s" % boats.board_lord(b, player))
		print("BOATTEST lord aboard %s" % await wait.call(func() -> bool: return boats.lord_boat == b, 60.0))
		print("BOATTEST riders %s (men at %s, landing %s)" % [await wait.call(func() -> bool: return b.riders.size() >= 2, 300.0),
			[sp.man(0).pos, sp.man(1).pos] if sp.count() > 1 else [], boats.landing_of(b)])
	if int(Boats.CARGO_CAP.get(b.kind, 0)) > 0:
		# Load from the first place with goods the boat can reach.
		var places: Array = []
		for st in storage.storages():
			places.append([Storage.door(st), st])
		for r in ["wood", "reed"]:
			var src := storage.source(r, b.pos, b.pos)
			if not src.is_empty():
				places.append(src)
		var ok := false
		for pl: Array in places:
			if vs.boat_order(b, "load", pl[0], pl[1]):
				print("BOATTEST load order at %s (%s)" % [pl[0], pl[1]])
				ok = true
				break
		print("BOATTEST load ordered %s of %d places" % [ok, places.size()])
		if ok:
			await wait.call(func() -> bool: return boats.cargo_total(b) > 0, 200.0)
			print("BOATTEST loading... %s" % b.cargo)
			await wait.call(func() -> bool: return aboard.call() and b.order.is_empty() and not b.sailing, 200.0)
			print("BOATTEST loaded %s" % b.cargo)
	# Across the water: the open water farthest from here, then its shore.
	var far := b.pos
	for i in 40:
		var p := boats.open_water_spot(b.pos, 20.0, 70.0)
		if p.is_finite() and p.distance_to(b.pos) > far.distance_to(b.pos):
			far = p
	var shore := far
	var d := (far - b.pos).normalized()
	for i in 200:
		shore = far + d * (i * 0.5)
		if not map.generator.is_water(shore, 0.0):
			break
	var land_at := shore + d * 1.5
	# --boatdeck: on the nearest town deck instead (RMB on its planks).
	if args.has("boatdeck") and not map.generator.decks.is_empty():
		var best := Vector2.INF
		for dk: Dictionary in map.generator.decks:
			var c := Vector2.ZERO
			for q: Vector2 in dk.poly:
				c += q
			c /= float((dk.poly as PackedVector2Array).size())
			if not best.is_finite() or c.distance_to(b.pos) < best.distance_to(b.pos):
				best = c
		land_at = best
	print("BOATTEST land order %s at %s (deck %s)" % [vs.boat_order(b, "land", land_at), land_at, map.generator.on_deck(land_at)])
	await wait.call(func() -> bool: return b.sailing, 10.0)
	var half := func() -> bool: return b.pos.distance_to(far) < b.pos.distance_to(b.berth)
	await wait.call(half, 120.0)
	print("BOATTEST under way at %s cargo %s lord aboard %s at %s" % [b.pos, b.cargo, boats.lord_boat == b, player.map_position()])
	if what == "men":
		rig.follow(player)
	rig.set_view(Vector3(b.pos.x, 0.0, b.pos.y), deg_to_rad(30.0), float(args.get("zoom", "14")))
	if args.has("midshot"):
		await take_shot(String(args.midshot), 10)
	await wait.call(func() -> bool: return aboard.call() and not b.sailing and b.order.is_empty() \
		and boats.cargo_total(b) == 0, 180.0)
	print("BOATTEST landed %s cargo %s riders %d loose piles near: %s" % [b.landed, b.cargo, b.riders.size(), storage.available("wood")])
	print("BOATTEST lord after landing: aboard %s riding %s at %s" % [boats.lord_boat != null, player.riding, player.map_position()])
	Engine.time_scale = 1.0
	rig.set_view(Vector3(b.pos.x, 0.0, b.pos.y), deg_to_rad(30.0), float(args.get("zoom", "14")))
	if args.has("boatdeck"):
		var pre := String(args.boatdeck)
		var sp2 := map.spearmen()
		var on := []
		for i in mini(2, sp2.count()):
			on.append(map.generator.on_deck(sp2.man(i).pos))
		print("BOATTEST deck: lord on deck %s y %.2f, men on deck %s, landed on deck %s" % [map.generator.on_deck(player.map_position()),
			player.global_position.y, on, map.generator.on_deck(b.landed)])
		var hl := boats.hull_length(b) * 0.5
		print("BOATTEST deck boat at %s dir %s y %.2f water %.2f; deck under bow %.2f mid %.2f stern %.2f; side %.2f / %.2f" % [b.pos, b.dir, b.node.position.y, boats.water_y(b.pos),
			map.generator.deck_at(b.pos + b.dir * hl), map.generator.deck_at(b.pos), map.generator.deck_at(b.pos - b.dir * hl),
			map.generator.deck_at(b.pos + b.dir.orthogonal() * boats.hull_beam(b) * 0.5), map.generator.deck_at(b.pos - b.dir.orthogonal() * boats.hull_beam(b) * 0.5)])
		rig.set_view(Vector3(b.landed.x, 0.0, b.landed.y), deg_to_rad(30.0), float(args.get("zoom", "14")))
		await take_shot("%s_landed.png" % pre, 20)
		boats.select(null)
		rig.set_view(Vector3(b.pos.x, 0.0, b.pos.y), deg_to_rad(210.0), 16.0)
		await take_shot("%s_landed_other.png" % pre, 20)
		boats.select(b)
		# The lord walks about the deck a little, then aboard again.
		var walk_to := b.landed + (b.landed - b.pos).normalized() * 4.0
		player.walk_to(walk_to)
		await wait.call(func() -> bool: return not player.is_moving(), 30.0)
		print("BOATTEST lord walked on deck to %s (on deck %s, y %.2f deck %.2f; men y %s)" % [player.map_position(), map.generator.on_deck(player.map_position()),
			player.global_position.y, map.generator.deck_at(player.map_position()), [sp2.man(0).sprite.global_position.y if sp2.count() > 0 else -99.0]])
		print("BOATTEST lord boarding from deck %s" % boats.board_lord(b, player))
		print("BOATTEST lord aboard again %s" % await wait.call(func() -> bool: return boats.lord_boat == b, 60.0))
		Engine.time_scale = 6.0
		print("BOATTEST back to shore %s" % vs.boat_order(b, "land", shore + d * 1.5 if not args.has("boatback") else b.landing))
		await wait.call(func() -> bool: return b.sailing, 10.0)
		await wait.call(func() -> bool: return b.pos.distance_to(land_at) > 12.0, 60.0)
		Engine.time_scale = 1.0
		rig.set_view(Vector3(b.pos.x, 0.0, b.pos.y), deg_to_rad(30.0), float(args.get("zoom", "14")))
		await take_shot("%s_back.png" % pre, 10)
		Engine.time_scale = 6.0
		await wait.call(func() -> bool: return not b.sailing and b.order.is_empty(), 120.0)
		Engine.time_scale = 1.0
		print("BOATTEST back: landed %s lord aboard %s at %s" % [b.landed, boats.lord_boat != null, player.map_position()])
		rig.set_view(Vector3(b.pos.x, 0.0, b.pos.y), deg_to_rad(30.0), float(args.get("zoom", "14")))
		await take_shot("%s_ashore.png" % pre, 20)


## Dev (--lookshot=<path>): every boat lined up side by side on open water
## near the first one's berth, moored there, and a still of them (look
## trials: --boatlook).
func _look_shot(path: String) -> void:
	var boats := map.villagers().boats
	if boats.fleet.is_empty():
		print("LOOKSHOT no boats")
		return
	var order := []
	for k: StringName in Boats.KINDS:
		order.append_array(boats.boats_of(k))
	# Broadside to the camera (bows to the screen's right, a little turned),
	# one under the other: their sides show.
	rig.set_view(Vector3(order[0].pos.x, 0.0, order[0].pos.y), deg_to_rad(30.0), float(args.get("zoom", "14")))
	await get_tree().process_frame
	var right := rig.camera.global_basis.x
	var dir := Vector2(right.x, right.z).normalized().rotated(-0.35)
	var up := rig.camera.global_basis.y
	var across := Vector2(up.x, up.z).normalized()
	var gap := 4.6 * boats.size_scale
	var spots: Array[Vector2] = []
	for tries in 200:
		var c := boats.open_water_spot(order[0].berth, 10.0, 60.0)
		if not c.is_finite():
			continue
		spots.clear()
		var ok := true
		for i in order.size():
			var p := c + across * (i - (order.size() - 1) * 0.5) * gap
			for e in [-12.0, 0.0, 12.0]:
				for f in [-6.0, 6.0]:
					if not map.generator.is_water(p + dir * e + across * f, -0.3):
						ok = false
			spots.append(p)
		if ok:
			break
	for i in order.size():
		var b: Boats.Boat = order[i]
		b.sailing = false
		b.pos = spots[i]
		b.berth = spots[i]
		b.dir = dir
		b.rest_dir = dir
		b.home_dir = dir
	var mid := (spots[0] + spots[spots.size() - 1]) * 0.5
	rig.set_view(Vector3(mid.x, 0.0, mid.y), deg_to_rad(30.0), float(args.get("zoom", "14")))
	Input.warp_mouse(Vector2(4, 4)) # (no hover outline)
	await take_shot(path, 30)
	# --lookburst=n: n more, 0.7 s apart (rings lapping at the hulls).
	for i in int(args.get("lookburst", "0")):
		await get_tree().create_timer(0.7, true, false, true).timeout
		rig.set_view(Vector3(mid.x, 0.0, mid.y), deg_to_rad(30.0), float(args.get("zoom", "14")))
		await take_shot(path.get_basename() + "_b%d.png" % i, 2)


## Dev (--rowtest=<prefix>): each boat kind there (--fleet=war,punt...)
## sails out behind it and back to its berth: the times, how far it turned
## and whether it got home square, and bursts of stills of the war boat
## rowing and the punt poling.
func _row_test(prefix: String) -> void:
	var boats := map.villagers().boats
	for k: StringName in [&"big", &"small"]:
		if boats.boats_of(k).is_empty():
			continue
		var b: Boats.Boat = boats.boats_of(k)[0]
		var to := boats.open_water_spot(b.pos, 10.0, 18.0)
		# --rowfar: a long run out across the open water instead.
		if args.has("rowfar"):
			for i in 40:
				var p := boats.open_water_spot(b.pos, 25.0, 60.0)
				if p.is_finite() and (not to.is_finite() or p.distance_to(b.pos) > to.distance_to(b.pos)):
					to = p
		# Behind it if there is such a spot: a full turn.
		for i in (0 if args.has("rowfar") else 30):
			var p := boats.open_water_spot(b.pos, 10.0, 18.0)
			if p.is_finite() and (p - b.pos).normalized().dot(b.dir) < (to - b.pos).normalized().dot(b.dir):
				to = p
		rig.set_view(Vector3(b.pos.x, 0.0, b.pos.y), deg_to_rad(30.0), float(args.get("zoom", "14")))
		await take_shot("%s_%s_rest.png" % [prefix, k], 10)
		if not to.is_finite() or not boats.sail(b, to):
			print("ROWTEST %s no water to sail" % k)
			continue
		var turned := 0.0
		var last := b.dir
		var t := 0.0
		var shot := false
		rig.set_view(Vector3(b.pos.x, 0.0, b.pos.y), deg_to_rad(30.0), float(args.get("zoom", "14")))
		while b.sailing and t < 120.0:
			await get_tree().process_frame
			t += get_process_delta_time()
			turned += absf(last.angle_to(b.dir))
			last = b.dir
			if not shot and t > float(args.get("rowat", "3")):
				shot = true
				rig.set_view(Vector3(b.pos.x, 0.0, b.pos.y), deg_to_rad(30.0), float(args.get("zoom", "14")))
				for f in 5:
					rig.set_view(Vector3(b.pos.x, 0.0, b.pos.y), deg_to_rad(30.0), float(args.get("zoom", "14")))
					await take_shot("%s_%s_%d.png" % [prefix, k, f], 1)
					print("ROWTEST %s shot %d steer %.2f rowing %.2f stroke %.2f" % [k, f, b.steer, b.rowing, b.stroke])
					await get_tree().create_timer(0.35, true, false, true).timeout
					t += 0.35
		print("ROWTEST %s out: %.1fs for %.1f straight, turned %.0f deg, arrived %s, rowing %.2f" % [k, t, b.berth.distance_to(to), rad_to_deg(turned), b.arrived, b.rowing])
		# A hard turn out on the open water (--turnshot): back the way it
		# came, a burst while it swings round.
		if args.has("turnshot"):
			var back := b.pos - b.dir * 9.0 + Vector2(b.dir.y, -b.dir.x) * 3.0
			if boats.sail(b, back):
				await get_tree().create_timer(float(args.turnshot), true, false, true).timeout
				for f in 6:
					rig.set_view(Vector3(b.pos.x, 0.0, b.pos.y), deg_to_rad(30.0), float(args.get("zoom", "14")))
					await take_shot("%s_%s_turn%d.png" % [prefix, k, f], 1)
					print("ROWTEST %s turn shot %d steer %.2f rowing %.2f stroke %.2f" % [k, f, b.steer, b.rowing, b.stroke])
					await get_tree().create_timer(0.3, true, false, true).timeout
				while b.sailing:
					await get_tree().process_frame
		# Home again: to its berth, swung back to lie as it was.
		boats.sail(b, b.berth)
		t = 0.0
		turned = 0.0
		while (b.sailing or b.dir.dot(b.home_dir) < 0.99) and t < 150.0:
			await get_tree().process_frame
			t += get_process_delta_time()
			turned += absf(last.angle_to(b.dir))
			last = b.dir
		print("ROWTEST %s home: %.1fs, turned %.0f deg, at berth %s (%.2f off), square %.3f, rowing %.2f" % [k, t, rad_to_deg(turned), boats.at_berth(b), b.pos.distance_to(b.berth), b.dir.dot(b.home_dir), b.rowing])
		rig.set_view(Vector3(b.pos.x, 0.0, b.pos.y), deg_to_rad(30.0), float(args.get("zoom", "14")))
		await take_shot("%s_%s_home.png" % [prefix, k], 10)


## Dev (--stationtest=<prefix>): where the boats lie and what they do over
## --stationsecs (default 90) at 4x: each boat's kind, home, beached, user,
## printed every few seconds; then stills of each boat at rest.
func _station_test(prefix: String) -> void:
	var boats := map.villagers().boats
	# --reedhire: someone (a fisher, else anyone) is made the reed camp's
	# reedcutter (the village may have no free hand for it).
	if args.has("reedhire"):
		var vs := map.villagers()
		for camp: PlacedBuilding in vs.village.buildings:
			if camp.def_id != "reedcamp":
				continue
			for w in vs._workers:
				if w.job == Villagers.Job.FISHER or w.job == Villagers.Job.HELPER:
					var door: Vector2 = vs._door(camp)
					vs._drop_task(w)
					w.job = Villagers.Job.REEDCUTTER
					w.work = door
					w.workplace = camp
					w.spots = vs._job_spots(Villagers.Job.REEDCUTTER, door, camp)
					vs._next_cycle(w)
					print("STATION reedcutter hired")
					break
			break
	Engine.time_scale = float(args.get("stationspeed", "4"))
	var secs := float(args.get("stationsecs", "90"))
	var t := 0.0
	var seen := {}
	var last := -99.0
	var early := false
	while t < secs:
		# Once all lie at their homes (delivered): a still of each there.
		if not early and t > 4.0 and boats.fleet.all(func(x: Boats.Boat) -> bool: return not x.sailing):
			early = true
			Engine.time_scale = 1.0
			for j in boats.fleet.size():
				var b0: Boats.Boat = boats.fleet[j]
				rig.set_view(Vector3(b0.pos.x, 0.0, b0.pos.y), deg_to_rad(30.0), float(args.get("zoom", "14")))
				await take_shot("%s_home%d_%s_%s.png" % [prefix, j, b0.kind, b0.yard.def_id if b0.yard else "none"], 10)
			Engine.time_scale = float(args.get("stationspeed", "4"))
		await get_tree().process_frame
		t += get_process_delta_time()
		for b in boats.fleet:
			var u := b.user != null
			var k := "%s %s" % [b, u]
			if not seen.has(k):
				seen[k] = true
				print("STATION t %.0f %s home %s beached %s user %s sailing %s" % [t, b.kind, b.yard.def_id if b.yard else "-", b.beached, u, b.sailing])
		# The first trip out from each kind of place: a still, under way.
		for b in boats.fleet:
			var key := "trip_%s" % (b.yard.def_id if b.yard else "-")
			if b.user != null and b.sailing and b.speed > 1.0 and not seen.has(key) and t > 8.0:
				seen[key] = true
				Engine.time_scale = 1.0
				rig.set_view(Vector3(b.pos.x, 0.0, b.pos.y), deg_to_rad(30.0), float(args.get("zoom", "14")))
				await take_shot("%s_%s.png" % [prefix, key], 3)
				Engine.time_scale = float(args.get("stationspeed", "4"))
		if t - last > 10.0:
			last = t
			var line := []
			for b in boats.fleet:
				line.append("%s@%s%s%s" % [b.kind, b.yard.def_id if b.yard else "-", "*" if b.user != null else "", "~" if b.sailing else ""])
			print("STATION t %.0f: %s" % [t, " ".join(line)])
	Engine.time_scale = 1.0
	for bd: PlacedBuilding in map.villagers().village.buildings:
		if bd.def_id in ["fishers", "boatyard", "reedcamp"]:
			var r := Rect2(bd.footprint[0], Vector2.ZERO)
			for q in bd.footprint:
				r = r.expand(q)
			print("STATION building %s(%d) at %s footprint %s pts %d" % [bd.def_id, bd.cell_id, Vector2(bd.node.global_position.x, bd.node.global_position.z), r, bd.footprint.size()])
	for bd: PlacedBuilding in map.villagers().village.buildings:
		var mi := bd.node as MeshInstance3D
		if bd.def_id == "fishers" and mi and mi.mesh and mi.mesh.has_meta("moor"):
			var sb: Boats.Boat = boats.boats_of(&"small")[0]
			for m: Vector4 in mi.mesh.get_meta("moor"):
				var w := mi.global_transform * Vector3(m.x, 0, m.y)
				var at := Vector2(w.x, w.z)
				var hv := mi.global_transform.basis * Vector3(m.z, 0, m.w)
				var d := Vector2(hv.x, hv.z).normalized()
				var hl := boats.hull_length(sb) * 0.45
				print("STATION moor %d %s wet %s %s %s clear %s" % [bd.cell_id, at, map.generator.is_water(at - d * hl, -0.02), map.generator.is_water(at, -0.02), map.generator.is_water(at + d * hl, -0.02), boats._berth_clear(sb, at, d, bd)])
	for b in boats.fleet:
		print("STATION boat %s at %s berth %s clear %s clear_spot %s bdist %.2f need %.2f" % [b.kind, b.pos, b.berth, boats._berth_clear(b, b.berth, b.home_dir), boats.clear_spot(b, b.berth), boats.building_dist(b.berth), boats.hull_length(b) * 0.5 + 0.3])
	for b in boats.fleet:
		var h := boats.hull_length(b) * 0.45
		var near := ""
		var nd := INF
		for bd: PlacedBuilding in map.villagers().village.buildings:
			for q: Vector2 in [b.pos, b.pos + b.dir * h, b.pos - b.dir * h]:
				var d := Boats._poly_dist(bd.footprint, q)
				if d < nd:
					nd = d
					near = "%s(%d)" % [bd.def_id, bd.cell_id]
		print("STATION hull %s home %s: nearest building %s at %.2f" % [b.kind, b.yard.def_id if b.yard else "-", near, nd])
	var i := 0
	for b in boats.fleet:
		rig.set_view(Vector3(b.pos.x, 0.0, b.pos.y), deg_to_rad(30.0), float(args.get("zoom", "14")))
		await take_shot("%s_%d_%s_%s.png" % [prefix, i, b.kind, b.yard.def_id if b.yard else "none"], 10)
		i += 1


## Dev (--docktest=<prefix>): a boat sent by "right clicks" (as MapControls
## takes them: _yard_under, Boats.dock / clear_spot) onto a boatyard's pier,
## its shed and its slip water (the last yard built - not the boat's own if
## there are two), and onto the fishers hut's pier; a still where it lies.
func _dock_test(prefix: String) -> void:
	var boats := map.villagers().boats
	var yards: Array = map.villagers().village.buildings.filter(func(x: PlacedBuilding) -> bool: return x.def_id == "boatyard")
	var huts: Array = map.villagers().village.buildings.filter(func(x: PlacedBuilding) -> bool: return x.def_id == "fishers")
	if yards.is_empty() or boats.fleet.is_empty():
		print("DOCKTEST nothing to test")
		return
	var yard: PlacedBuilding = yards[-1]
	var kind := Boats.kind_of(StringName(args.get("dockkind", "big")))
	var b: Boats.Boat = boats.boats_of(kind)[0] if not boats.boats_of(kind).is_empty() else boats.fleet[0]
	# --dockvisit: the boat counts as another yard's (the slip, if it lay in
	# it, given up), so the yard is a stranger's to it.
	if args.has("dockvisit"):
		b.yard = null
		b.slip = false
		b.berth = Vector2(1e6, 1e6)
	var c := Vector2.ZERO
	for q in yard.footprint:
		c += q
	c /= maxf(yard.footprint.size(), 1.0)
	var sl: Dictionary = boats._slip(yard)
	var targets := []
	# The pier: the footprint's corner farthest out on the water, a little in.
	var far := c
	for q in yard.footprint:
		if map.generator.is_water(q, 0.0) and q.distance_to(c) > far.distance_to(c):
			far = q
	targets.append(["pier", far.lerp(c, 0.12)])
	targets.append(["shed", Vector2(yard.node.global_position.x, yard.node.global_position.z)])
	if not sl.is_empty():
		targets.append(["slip", (sl.inner as Vector2).lerp(sl.mouth, 0.5)])
	for h: PlacedBuilding in huts:
		var hc := Vector2.ZERO
		for q in h.footprint:
			hc += q
		hc /= maxf(h.footprint.size(), 1.0)
		var wet := hc
		for q in h.footprint:
			if map.generator.is_water(q, 0.0):
				wet = q.lerp(hc, 0.15)
				break
		targets.append(["fisherpier", wet])
	for t: Array in targets:
		var at: Vector2 = t[1]
		# From out on the open water each time.
		var out := boats.open_water_spot(Vector2(yard.node.global_position.x, yard.node.global_position.z), 14.0, 22.0)
		if out.is_finite() and boats.sail(b, out):
			while b.sailing:
				await get_tree().process_frame
		var y := map.generator.surface_at(at)
		rig.set_view(Vector3(at.x, 0.0, at.y), deg_to_rad(30.0), float(args.get("zoom", "16")))
		await get_tree().process_frame
		await get_tree().process_frame
		var screen := rig.camera.unproject_position(Vector3(at.x, y, at.y))
		var hit: Variant = world_input.ground_at(screen)
		var under: PlacedBuilding = world_input._yard_under(screen, hit)
		var picked := map.pick_building(rig.camera.project_ray_origin(screen), rig.camera.project_ray_normal(screen))
		print("DOCKTEST %s at %s: picked %s, hit %s, yard footprint dist %.2f" % [t[0], at, picked.def_id if picked else "-", hit, boats._poly_dist(yard.footprint, at)])
		var ok := false
		var where := ""
		if under:
			ok = not boats.dock(b, under).is_empty()
			where = "dock %s yard (%s)" % ["own" if under == b.yard else "other", "slip free" if boats._slip_free(under, boats._slip(under), b) else "slip taken"]
		else:
			var to := boats.clear_spot(b, at)
			ok = boats.sail(b, to)
			where = "sail %.1f off the click" % to.distance_to(at)
		var tt := 0.0
		while (b.sailing or (b.rest_dir != Vector2.ZERO and b.dir.dot(b.rest_dir) < 0.99)) and tt < 120.0:
			await get_tree().process_frame
			tt += get_process_delta_time()
		var room := boats.building_dist(b.pos)
		var ends := minf(boats.building_dist(b.pos + b.dir * boats.hull_length(b) * 0.45), boats.building_dist(b.pos - b.dir * boats.hull_length(b) * 0.45))
		print("DOCKTEST %s: %s, ok %s, %.1fs, in slip %s, middle %.2f / ends %.2f from buildings" % [t[0], where, ok, tt, not b.lying_in.is_empty(), room, ends])
		rig.set_view(Vector3(b.pos.x, 0.0, b.pos.y), deg_to_rad(30.0), float(args.get("zoom", "16")))
		await take_shot("%s_%s.png" % [prefix, t[0]], 10)


## Dev (--boatcursor=<prefix>): a captained boat selected, the cursor the
## controls pick over water and over land (stills with the cursor image
## pasted at the spot: the OS cursor is not in a screenshot), then a sail
## order with its pennant dropping.
func _boat_cursor_test(prefix: String) -> void:
	var vs := map.villagers()
	var boats := vs.boats
	var b: Boats.Boat = null
	for k: StringName in [&"big"]:
		if b == null and not boats.boats_of(k).is_empty():
			b = boats.boats_of(k)[0]
	if b == null:
		print("BOATCURSOR no transport boat")
		return
	player.selected = false
	boats.select(b)
	Engine.time_scale = 6.0
	var t := 0.0
	while not (b.captain != null and (b.captain as Villagers.Worker).aboard) and t < 400.0:
		await get_tree().process_frame
		t += get_process_delta_time()
	Engine.time_scale = 1.0
	var water := boats.open_water_spot(b.pos, 8.0, 14.0)
	var land := boats.landing_of(b)
	land += (land - b.pos).normalized() * 3.0
	rig.set_view(Vector3((b.pos.x + water.x) * 0.5, 0.0, (b.pos.y + water.y) * 0.5), deg_to_rad(30.0), float(args.get("zoom", "14")))
	for i in 10:
		await get_tree().process_frame
	# Screen points (as the controls get them) over water and over land
	# near the boat's landing.
	var rect := get_viewport().get_visible_rect()
	var picks := {}
	for y in range(40, int(rect.size.y) - 40, 6):
		for x in range(40, int(rect.size.x) - 40, 6):
			var hit: Variant = world_input.ground_at(Vector2(x, y))
			if hit == null:
				continue
			var at := Vector2((hit as Vector3).x, (hit as Vector3).z)
			var wet := map.generator.is_water(at, -0.05)
			var name := "water" if wet else "land"
			var aim := water if wet else land
			if not picks.has(name) or at.distance_to(aim) < (picks[name][1] as Vector2).distance_to(aim):
				picks[name] = [Vector2(x, y), at]
	for spot: Array in [["water", picks.get("water", [Vector2.ZERO, water])], ["land", picks.get("land", [Vector2.ZERO, land])]]:
		var screen: Vector2 = spot[1][0]
		var at: Vector2 = spot[1][1]
		var kind: StringName = world_input._cursor_at(screen)
		print("BOATCURSOR %s at %s (screen %s) -> %s" % [spot[0], at, screen, kind])
		for i in 3:
			await get_tree().process_frame
		await RenderingServer.frame_post_draw
		var img := get_viewport().get_texture().get_image()
		var f := 1
		if img.get_width() < 800:
			f = int(ceil(1280.0 / img.get_width()))
			img.resize(img.get_width() * f, img.get_height() * f, Image.INTERPOLATE_NEAREST)
		var k: Array = PixelCursor.KINDS.get(kind, PixelCursor.KINDS[&"pointer"])
		var cur := (load(k[0]) as Texture2D).get_image()
		cur.convert(img.get_format())
		# Its size on screen: PixelCursor.SCALE logical points a pixel.
		var logical := float(get_window().size.x) / DisplayServer.screen_get_scale()
		var cs := maxi(1, roundi(PixelCursor.SCALE * img.get_width() / logical))
		cur.resize(cur.get_width() * cs, cur.get_height() * cs, Image.INTERPOLATE_NEAREST)
		var sc := float(img.get_width()) / rect.size.x
		img.blend_rect(cur, Rect2i(Vector2i.ZERO, cur.get_size()), Vector2i(screen * sc) - (k[1] as Vector2i) * cs)
		img.save_png("%s_%s.png" % [prefix, spot[0]])
		print("SHOT %s_%s.png" % [prefix, spot[0]])
	# Far inland (no bank in reach): no order, so the plain arrow.
	var inland := land + (land - b.pos).normalized() * 40.0
	print("BOATCURSOR far inland %s: order would be taken %s" % [inland, vs.can_order(b, "land", inland)])
	if vs.boat_order(b, "sail", water):
		world_input.show_sail(Vector3(water.x, boats.water_y(water), water.y))
		await get_tree().create_timer(0.3, true, false, true).timeout
		await take_shot("%s_drop.png" % prefix, 1)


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
		s.merge(map.lookouts)
		var vp := player.map_position()
		s[player] = Vector3(vp.x, vp.y, FogOfWar.SIGHT_PLAYER)
		var men := map.spearmen().people()
		for m: Object in men:
			var p: Vector2 = men[m]
			s[m] = Vector3(p.x, p.y, FogOfWar.SIGHT_SPEARMAN + (Spearmen.HIGH_SIGHT if map.spearmen().on_top(m) else 0.0))
		if world_input is MapControls and not (world_input as MapControls).village_ours:
			return s
		var people := map.outdoor()
		for w: Object in people:
			var p: Vector2 = people[w]
			s[w] = Vector3(p.x, p.y, FogOfWar.SIGHT_VILLAGER)
		for b in map.village().buildings:
			if is_instance_valid(b.node):
				var bp := b.node.global_position
				if b.def_id == "lookout" and not (map.damage != null and map.damage.broken(b)):
					s[b] = Vector4(bp.x, bp.z, FogOfWar.SIGHT_MANNED if map.watch and map.watch.manned(b) else FogOfWar.SIGHT_LOOKOUT, 1.0)
				else:
					s[b] = Vector3(bp.x, bp.z, FogOfWar.SIGHT_BUILDING)
		return s
	map.monsters().seen = fog.seen
	var shade := FogOfWarShade.new()
	shade.name = "FogOfWarShade"
	shade.fog = fog
	pixel_view.add_camera_child(shade)


## (Free play has no chapter to start over: its village goes.)
func leaving_loses() -> String:
	return super() if story != null else "This village will be lost."


## The Esc pause menu and its settings: the master volume (25% by default,
## Level), the season and the weather (SeasonLook), one switch per fog layer, the god rays, the clouds when zoomed far
## out and the distance fog (saved, applied on start).
func _build_pause_menu() -> void:
	super()
	pause_menu.add_separator()
	season_look = SEASON_LOOK.new(map)
	add_child(season_look)
	pause_menu.add_slider("season", "place", "Season", 0.0, season_look.set_place,
		SEASON_LOOK.title, "Early autumn", true)
	# (Weather without an amount: only the choice shows.)
	var how_much: Array[Control] = []
	pause_menu.add_choice("season", "weather", "Weather", SEASON_LOOK.WEATHERS, "none",
		func(id: String) -> void:
			season_look.set_weather(id)
			for row in how_much:
				row.visible = id != "none"
				if id != "none": # (each starts at its own strength)
					(row.find_children("*", "HSlider", true, false)[0] as HSlider).value = SEASON_LOOK.start_amount(id), true)
	how_much.append(pause_menu.add_slider("season", "amount", "Amount", 0.7, season_look.set_amount,
		PauseMenu._percent, "100%", true))
	how_much[0].visible = season_look._weather != "none"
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


## The buildings this level holds back (BuildingLimits.LIMITS): Chapter I's
## while its story plays, none in free play.
func limits() -> Dictionary:
	return LIMITS.LIMITS[&"chapter_1"] if story_on() else {}


## Whether the story has come to `point` (limits()' values).
func limit_reached(_point: String) -> bool:
	return false


## Whether building `id` (or LIMITS.ARMS) is held back at this point.
func held_back(id: String) -> bool:
	var l := limits()
	return l.has(id) and (l[id] == LIMITS.NEVER or not limit_reached(l[id]))


## Settlement `t` as the limits have it now: the arms, and the goods only a
## building held back makes.
func _limit_town(t: Settlement) -> void:
	t.villagers.archery = not held_back(LIMITS.ARMS)
	t.villagers.town_houses = not held_back("town_house")
	t.villagers.sawing = not held_back("sawing")
	for b: String in LIMITS.GOODS:
		if held_back(b):
			for good: String in LIMITS.GOODS[b]:
				t.villagers.leave_out(good)
		else:
			for good: String in LIMITS.GOODS[b]:
				t.economy.bring_in(good)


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
		map.palisades().add_cell(id, 0, args.has("palisade-stone") and id == ids[0])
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
	PlayLog.add_to(self) # (how the game goes, to look up afterwards)
	SiteLabels.add_to(self) # (what each building site will be, and how far along)
	var bar := ResourceBar.new()
	bar.name = "ResourceBar"
	ui.add_child(bar)
	bar.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	bar.setup(map.economy)
	resource_bar = bar
	speed_control = SpeedControl.new()
	speed_control.name = "SpeedControl"
	speed_control.set_speed = set_game_speed
	bar.add_right(speed_control)
	sky_clock = SkyClock.new()
	sky_clock.name = "SkyClock"
	sky_clock.bar = bar
	ui.add_child(sky_clock)
	map.generated.connect(func(_s: Dictionary) -> void: sky_clock.day = 1)
	workplaces = WorkplacesPanel.new()
	workplaces.name = "WorkplacesPanel"
	workplaces.map = map
	workplaces.bar = bar
	workplaces.pixel_view = pixel_view
	ui.add_child(workplaces)
	bar.population_pressed.connect(workplaces.toggle)
	var portrait := PlayerPortrait.new()
	portrait.name = "PlayerPortrait"
	portrait.player = player
	portrait.spearmen = map.spearmen()
	portrait.resource_bar = bar
	ui.add_child(portrait)
	_show_town(map.settlements[0])
	map.generated.connect(func(_s: Dictionary) -> void: _show_town(map.settlements[0]))
	_each_town(func(t: Settlement) -> void:
		t.villagers.population_changed.connect(func() -> void:
			if t == shown_town:
				_show_population()))


## Whose stock and people the top bar shows: the settlement closest to the
## middle of the view (true) - orders work everywhere, so it is the one being
## looked at - or to the lord (false).
const TOP_BAR_BY_VIEW := true
## Another one takes the bar over once it is this much closer (share).
const TOWN_SWAP := 0.9
var resource_bar: ResourceBar
## Everyone in one list, from the villager count and the figures in the top bar.
var workplaces: WorkplacesPanel
var shown_town: Settlement


## `what`(Settlement) for every settlement: the ones there are, and each that
## joins later.
func _each_town(what: Callable) -> void:
	for t in map.settlements:
		what.call(t)
	map.town_joined.connect(what)


func _show_town(t: Settlement) -> void:
	shown_town = t
	if workplaces:
		workplaces.town = t
	var v := t.villagers
	resource_bar.show_economy(t.economy, t.title if map.settlements.size() > 1 else "")
	resource_bar.crafts = v.craft_counts # the people strip (refreshed with the population)
	resource_bar.helpers = v.helper_names
	resource_bar.notes = v.shortage_notes # (wood kept for building, torches out, hunger)
	_show_population()
	for o in map.settlements: # (one fire's shadows at a time: they are dear)
		if o.fire:
			o.fire.shadows = o == t


func _show_population() -> void:
	var v := shown_town.villagers
	resource_bar.set_population(v.population(), v.housing())



## The top bar goes over to the closest settlement.
func _closest_town() -> void:
	if map.settlements.size() < 2:
		return
	var p := Vector2(rig.global_position.x, rig.global_position.z) if TOP_BAR_BY_VIEW else player.map_position()
	var near := map.town_near(p)
	if near != shown_town and near.center.distance_to(p) < shown_town.center.distance_to(p) * TOWN_SWAP:
		_show_town(near)


# ---------------------------------------------------------------------------
# The map's other places (Village.places) coming under the player's command
# ---------------------------------------------------------------------------

## A stand-in until the story says how: the lord rides up to one's middle,
## this close, and it is his. (Or the console's `join`, --join=all.)
const JOIN_NEAR := 9.0

const DEFEAT := preload("res://scripts/levels/chapter_1/defeat.gd")
## The free game's end, once nobody is left.
var defeat: Node


## Nobody left is the end here: in free play, with no place still to join
## (its people would be new ones).
func can_lose() -> bool:
	return story == null and map.village().places.all(func(p: Dictionary) -> bool: return p.joined)


func _arrive() -> void:
	if map.settlements.size() > map.village().places.size():
		return
	var p := player.map_position()
	for i in map.village().places.size():
		var pl := map.village().places[i]
		if not pl.joined and p.distance_to(pl.center) < JOIN_NEAR:
			join_place(i)


## Place `i` is the player's from now on (Land.join_place); the folk seen
## there before give way to villagers where they stood.
func join_place(i: int) -> Settlement:
	var pl := map.village().places[i]
	if pl.joined:
		return null
	var spots := PackedVector2Array()
	if bool(pl.get("hamlet", false)) and hamlet_folk:
		spots = hamlet_folk.hand_over()
	var t := map.join_place(i, spots)
	audio.play("builder_placing")
	if resource_bar:
		_show_town(map.town_near(Vector2(rig.global_position.x, rig.global_position.z)) if TOP_BAR_BY_VIEW else t)
	return t


func _join_command() -> void:
	var con := get_node_or_null("/root/Console") as DevConsole
	if con == null or map.settings.places.is_empty():
		return
	con.add_command("join", func(a: PackedStringArray) -> String:
		var want := " ".join(a).to_lower()
		var out := PackedStringArray()
		for i in map.village().places.size():
			var pl := map.village().places[i]
			if not pl.joined and want != "" and (want == "all" or String(pl.title).to_lower().contains(want)):
				join_place(i)
				out.append("%s is yours." % pl.title)
		if out.is_empty():
			for pl in map.village().places:
				out.append("%s%s" % [pl.title, " (yours)" if pl.joined else ""])
		return "\n".join(out),
		"A place on the map becomes yours to run: its name, or all. Riding the lord there does it too.",
		"join <place|all>", func(i: int, _a: PackedStringArray) -> PackedStringArray:
			return PackedStringArray(["all", "refuge", "quarry", "watchtower"]) if i == 0 else PackedStringArray(), self)


## Zone orders (Zones) and the build bar on the HUD layer (its clicks:
## MapControls).
func _build_zones() -> void:
	zones = Zones.new()
	zones.name = "Zones"
	map.add_child(zones)
	zones.setup(map.generator, map.grid_overlay(), map.village())
	zones.villagers = map.villagers() # who could build (carpenters, crafts' masters); kept across maps
	zones.palisades = map.palisades()
	zones.held_back = held_back
	spots = BuildSpots.new()
	spots.name = "Spots"
	build_bar = BuildBar.new()
	build_bar.short_of.connect(func(goods: Array) -> void:
		if resource_bar:
			resource_bar.flash_missing(goods))
	build_bar.name = "BuildBar"
	build_bar.zones = zones
	_each_town(wire_town)
	construction = map.settlements[0].construction
	storage = map.settlements[0].storage
	zones.construction = construction
	zones.map = map
	map.add_child(spots)
	spots.setup(zones)
	spots.explored = map.fog_of_war().explored
	map.generated.connect(func(_s: Dictionary) -> void:
		world_input.close_bar()
		construction.setup(map.village(), map.settlements[0])
		storage.setup(map.village(), map.economy, map.generator, map.settlements[0])
		# (The other places went with the old map: back to the home village's.)
		zones.villagers = map.villagers()
		zones.construction = construction
		storage_visit.end()
		storage_visit.home(storage)
		zones.setup(map.generator, map.grid_overlay(), map.village())
		spots.setup(zones))
	map.town_joined.connect(func(_t: Settlement) -> void: spots.invalidate())
	ui.add_child(build_bar)
	# Small fires out in the wild, on every map (the user, 2026-12-27).
	var small_fires := FORWARD_FIRES.new()
	small_fires.name = "ForwardFires"
	add_child(small_fires)
	small_fires.setup.call_deferred(self) # (after the panels, and a level's own rows in them)
	_join_command()


## What a settlement `t` builds and stores with: its own Construction and
## Storage, its people set to work on them.
func wire_town(t: Settlement) -> void:
	var folk := t.villagers
	var suffix := str(t.id) if t.id > 0 else ""
	# Construction: plans put sites down, the free villagers build them.
	var construction := Construction.new()
	construction.name = "Construction" + suffix
	map.add_child(construction)
	t.construction = construction
	construction.setup(map.village(), t)
	folk.construction = construction
	# (Everyone's ways go round a site, whoever builds there.)
	construction.sites_changed.connect(func(cell: int) -> void:
		for f in map.folks():
			f.refresh_paths(cell))
	folk.hammered.connect(construction.hammer_puff)
	var storage := Storage.new()
	storage.name = "Storage" + suffix
	map.add_child(storage)
	t.storage = storage
	storage.setup(map.village(), t.economy, map.generator, t)
	if t.id > 0:
		storage.stow_loose() # (a place that stood already: its goods are in)
		t.nodes.append_array([construction, storage])
	folk.storage = storage
	storage.in_hands = folk.hauled # (its count check)
	# Units set down at a site lie there (an icon each) for the carpenters;
	# a cancelled site's go back into the stock where they lie.
	construction.pile_icon = storage.site_unit
	# Helpers go for what lies in a storage or a pile (not in a hauler's hands).
	construction.to_hand = storage.available
	construction.refund = func(res: String, at: Vector2) -> void:
		storage.deposit(res, 1, at, null, true)
	# Woodcutters fell the trees around their camp, gatherers pick mushrooms.
	folk.prop_finder = map.find_props
	folk.by_nest = func(p: Vector2) -> bool: # (its beasts dive at who comes near)
		return map.monsters().nests != null and map.monsters().nests.list().any(func(n: Nests.Nest) -> bool:
			return n.alive and n.pos.distance_to(p) < Villagers.YARD_FROM_NEST)
	folk.tree_feller = map.fell_tree_at
	folk.mushroom_picker = map.pick_mushroom_at
	# Trees where a site goes are felled first - only felled: they stay
	# lying for the woodcutters to cut up and carry off (Timber).
	construction.tree_finder = map.trees_to_fell
	construction.tree_felled.connect(map.fell_tree)
	construction.wall_feller = map.fell_tree_at
	construction.wall_finished.connect(func(_b: PlacedBuilding) -> void: audio.play("builder_placing"))
	construction.repaired.connect(func(_b: PlacedBuilding) -> void: audio.play("builder_placing"))
	construction.wall_changed.connect(func() -> void:
		folk.reach_walls()
		zones.mark_walls())
	folk.timber = map.timber()
	construction.site_started.connect(map.site_started)
	construction.site_progress.connect(map.site_progress)
	construction.site_cancelled.connect(map.site_cancelled)
	construction.site_finished.connect(func(b: PlacedBuilding) -> void:
		folk.add_building(b)
		map.building_added(b)
		for f in map.folks():
			if f != folk:
				f.refresh_paths(b.cell_id)
		storage.building_added(b)
		audio.play("builder_placing"))
	# Upgrades: a new house's ground and its people's door, a forge's new work.
	construction.upgrade_laid.connect(func(b: PlacedBuilding) -> void:
		map.building_added(b)
		for f in map.folks():
			f.refresh_paths(b.cell_id))
	construction.house_raised.connect(func(b: PlacedBuilding) -> void:
		map.damage.forget(b)
		_outline.call_deferred(null)) # (the new house's shape)
	construction.upgraded.connect(func(b: PlacedBuilding, was: String) -> void:
		if was == "forge":
			folk.arm_forge(b)
		elif was == "woodcamp":
			folk.saw_camp(b)
		elif was == "carpenter":
			folk.arm_workshop(b)
		else:
			map.building_added(b)
			folk.house_upgraded(b, was)
			for f in map.folks():
				f.refresh_paths(b.cell_id)
		_outline.call_deferred(null) # (its new shape)
		audio.play("builder_placing"))
	# A building taken down closes at the order, is cleared out at the first
	# strike and forgotten once it is gone.
	construction.needed_by = takedown_reason
	construction.takedown_ordered.connect(func(b: PlacedBuilding) -> void:
		if map.damage:
			map.damage.let_go(b)
		folk.set_broken(b, true))
	construction.takedown_off.connect(func(b: PlacedBuilding) -> void:
		if map.damage == null or not map.damage.broken(b):
			folk.set_broken(b, false))
	construction.takedown_begun.connect(func(b: PlacedBuilding) -> void:
		storage.clear_out(b)
		folk.clear_out(b))
	construction.taken_down.connect(func(b: PlacedBuilding) -> void:
		folk.remove_building(b)
		map.building_removed(b)
		_forget_building(b)
		audio.play("builder_placing"))
	construction.cell_finished.connect(zones.finish_cell)
	construction.sites_changed.connect(spots.invalidate_cell)
	construction.site_finished.connect(zones.on_site_finished)


## `b` was taken down: let go of if it was picked or under the cursor.
func _forget_building(b: PlacedBuilding) -> void:
	if map.selected_building == b:
		map.set_selected_building(null)
	if map.hovered_building == b:
		map.set_hovered_building(null)


## The running quest that needs building `b` ("": none): the lord can't have
## it taken down meanwhile (Construction.needed_by; the user, 2026-12-27).
func takedown_reason(b: PlacedBuilding) -> String:
	return story.needs_building(b) if story != null else ""


## Is `b` the last of its kind in its settlement (those coming down not
## counted)?
func last_of_kind(b: PlacedBuilding) -> bool:
	var work := map.town_of(b).construction
	return not map.town_of(b).buildings().any(func(o: PlacedBuilding) -> bool:
		return o != b and o.def_id == b.def_id and not work.coming_down(o))


## Game speed (1x / 2x / 4x / 8x, 0 = paused): scales the simulation, the
## day / night cycle and the workers; the camera runs on real time.
const GAME_SPEEDS := [1.0, 2.0, 4.0, 8.0]
var _last_speed := 1.0
var speed_control: SpeedControl
## The time of day, hanging from the top bar.
var sky_clock: SkyClock
## The settlement's HUD is up (show_settlement): the speed keys work.
var _settlement_shown := true
## The big fire burns wood or peat from the store (Hearth) - while the village is his.
var hearth: Hearth
## The tags over the fires that are out of fuel.
var _fire_tags: WorldPrompts


## Over settlement `t`'s fire while it has nothing to burn: what comes of it
## (Hearth.word).
func _fire_word(t: Settlement) -> void:
	var key := "hearth%d" % t.id
	var text := t.hearth.word() if is_instance_valid(t.fire) else ""
	if text == "":
		if _fire_tags and _fire_tags.has(key):
			_fire_tags.remove(key)
		return
	if _fire_tags == null:
		_fire_tags = WorldPrompts.new()
		add_child(_fire_tags)
		_fire_tags.setup(self)
	_fire_tags.put(key, text, t.fire, 1.4)


## One speed slower or faster (the , and . keys); faster while paused: on again
## as it was.
func _step_speed(by: int) -> void:
	if not _settlement_shown:
		return
	if Engine.time_scale == 0.0:
		if by > 0:
			set_game_speed(_last_speed)
		return
	var i := GAME_SPEEDS.find(Engine.time_scale)
	set_game_speed(GAME_SPEEDS[clampi(i + by, 0, GAME_SPEEDS.size() - 1)])


func set_game_speed(s: float) -> void:
	if s > 0.0:
		_last_speed = s
	Engine.time_scale = s
	if speed_control:
		speed_control.show_speed(s)


## The grass laid down where the lord's horse grazes or sleeps, as last given
## to it (PlayerRider.rested).
var _rested := Vector4.ZERO


func _process(delta: float) -> void:
	super._process(delta)
	player.night = map.heat().night
	var rest := player.rested()
	if rest != _rested:
		_rested = rest
		map.grass_material().set_shader_parameter("rested", rest)
	zones.set_lord_position(player.map_position())
	map.set_shaft_zoom(rig.regular_zoom_fraction(rig.camera.size))
	if day_night:
		for f in map.folks():
			f.time_of_day = day_night.time_of_day
		map.monsters().time_of_day = day_night.time_of_day
		if map.spearmen().fx:
			map.spearmen().fx.time_of_day = day_night.time_of_day
	for f in map.folks():
		f.night = map.heat().night
	_closest_town()
	_arrive()
	outlaws.night = map.heat().night
	outlaws.time_of_day = day_night.time_of_day if day_night else -1.0
	if day_night:
		for t in map.settlements:
			if t.hearth == null:
				t.hearth = Hearth.new()
				t.hearth.name = "Hearth%s" % (str(t.id) if t.id > 0 else "")
				t.hearth.economy = t.economy
				t.hearth.burn = t.villagers.burn_fuel # (builds first; from a storage)
				t.hearth.fire = t.fire
				t.villagers.hearth = t.hearth
				add_child(t.hearth)
				if t.id > 0:
					t.nodes.append(t.hearth)
			t.hearth.active = _settlement_shown
			t.hearth.update(day_night.time_of_day, day_night.night, delta)
			map.heat().dim(map.generator, t.hearth_cell, t.hearth.shrunk)
			_fire_word(t)
			t.storage.set_night(day_night.night)
		hearth = map.settlements[0].hearth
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
				pause_menu.ask("New map", "New map", func() -> void:
					pause_menu.close()
					map.randomize_seed())
		KEY_1, KEY_2, KEY_3, KEY_4, KEY_5, KEY_6, KEY_7, KEY_8:
			if skirmish_on() and k.alt_pressed: # (alone: a control group, MapControls)
				var hit: Variant = world_input.ground_at(get_viewport().get_mouse_position())
				if hit != null:
					dev_fighter(k.physical_keycode - KEY_1, Vector2(hit.x, hit.z))
		KEY_9, KEY_0: # (a test fight: a battering ram, ours or the rivals')
			var hit: Variant = world_input.ground_at(get_viewport().get_mouse_position())
			if skirmish_on() and k.alt_pressed and hit != null:
				dev_ram(Vector2(hit.x, hit.z), k.physical_keycode == KEY_0)
		KEY_COMMA:
			_step_speed(-1)
		KEY_PERIOD:
			_step_speed(1)
		KEY_P:
			if _settlement_shown:
				set_game_speed(_last_speed if Engine.time_scale == 0.0 else 0.0)
		KEY_V:
			map.set_tree_mode((map.tree_mode() + 1) % Vegetation.TreeMode.size())
		KEY_B:
			if world_input.settle and k.shift_pressed:
				world_input.close_bar()
				map.set_road_tool(not map.road_tool)
			elif world_input.settle:
				map.set_road_tool(false)
				build_bar.toggle()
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
	map.town_near(Vector2(at.x, at.z)).storage.deposit(id, count, map.player_paths.walkable_position(Vector2(at.x, at.z)))
	return ""


func dev_npcs() -> Dictionary:
	return {
		"villager": "a newcomer helper (at night: home in bed)",
		"spearman": "guards the player",
		"archer": "guards the player",
		"shield_bearer": "guards the player",
		"axeman": "guards the player",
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
				map.town_near(p).villagers.dev_spawn(p)
			"spearman":
				map.spearmen().recruit(player, p)
			"shield_bearer", "axeman":
				map.spearmen().recruit_arm(player, p, "axe" if id == "axeman" else "shield")
			"archer":
				map.spearmen().recruit_archer(player, p)
			"monster":
				map.monsters().dev_spawn(p)
			_:
				return "No one called \"%s\" here." % id
	audio.play("plop_high")
	return ""


## Dev check for --zonetest: plans the first cell in reach that has a valid
## option, then opens the build bar (--zonetest=<building> also picks it
## hovers an available / locked button), framed on the lord. Prints the reach
## and options.
func _zone_test() -> void:
	var lp := player.map_position()
	rig.set_view(Vector3(lp.x, 0.0, lp.y), deg_to_rad(30.0), float(args.get("zoom", "32")))
	for i in 5:
		await get_tree().process_frame
	print("ZONES lord cell %d reach %s" % [zones.lord_cell, zones.reach])
	# Cells in reach with something available: plan the first (if there are
	# two or more), open the build bar.
	var usable: Array[int] = []
	for id in zones.reach:
		var opts := zones.options(id)
		print("  cell %d %s: %s" % [id, map.cells[id].terrain_name(), opts])
		if opts.any(func(o: Dictionary) -> bool: return o.ok and o.id != ""):
			usable.append(id)
	if usable.size() >= 2:
		# Ordered on a spot peg (the first cell that has one):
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
	# --zonetest=<building>: the bar open with it picked, its pegs up.
	var pick := String(args.get("zonetest", ""))
	var folk := map.villagers()
	for i in folk.villager_count():
		if folk.trades_of(i).has(Buildings.builder_of(pick if pick != "" else "carpenter")):
			folk.select_worker(i)
	world_input.build_bar.open()
	if Buildings.PLACEABLE.has(pick) or pick == Zones.PALISADE:
		world_input.start_placing(pick)
		await get_tree().create_timer(2.0, true, false, true).timeout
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
		print("SELTEST near: player %s" % player.selected)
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
		print("SELTEST ground: selected %s, player %s" % [sp.selection(), player.selected])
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
		" texel ", rig.camera.size * rig.pixel_scale / CameraController.screen_size(get_viewport()).y)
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
