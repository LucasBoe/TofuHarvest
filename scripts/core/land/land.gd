@tool
class_name Land
extends Node3D
## The world in the scene: terrain with the soft grid overlay (revealed around
## the cursor), rivers and ponds, vegetation, player-built roads, ground fog,
## picking and the road tool.

signal generated(stats: Dictionary)
signal hovered_cell_changed(cell: Cell)
signal selected_cell_changed(cell: Cell)
signal road_tool_changed(active: bool)
signal road_built
signal hovered_building_changed(building: PlacedBuilding)
signal selected_building_changed(building: PlacedBuilding)
## A place joined the player's (join_place): the level wires it up.
signal town_joined(town: Settlement)

## High places that see the land round them on their own (the fog of war's
## `sources`): any object -> Vector3(x, z, radius). Emptied with each map.
var lookouts := {}
## Who keeps watch up on the lookout buildings (Lookouts; the level makes it).
var watch: Node
## Where the home village's fire burns, if not in its town (INF: there, the
## usual): Splintered Bog's Watchtower has none of its own - the Last Watch's
## circle is its fire (the user, 2026-12-21). Set by the map's script before
## the map is made (ThreePlaces); the place itself stays where it is.
var home_fire_at := Vector2.INF
## The ox carriers' carts (OxCarts), where the map has other places to drive
## to (the level makes it); null elsewhere.
var ox_carts: Node3D

const TERRAIN_SHADER := preload("res://shaders/terrain.gdshader")
const WATER_SHADER := preload("res://shaders/water.gdshader")
const TOWN_LOOK := preload("res://scripts/core/village/town_look.gd")
const HIGHLAND_ROCKS := preload("res://scripts/core/land/highland_rocks.gd")
const HUGE_ROCKS := preload("res://scripts/core/land/huge_rocks.gd")

@export var settings: LandSettings
@export_tool_button("Regenerate", "Reload") var regenerate_action := regenerate
@export_tool_button("Random Seed", "RandomNumberGenerator") var random_seed_action := randomize_seed
## Sun shaft strength over the day: x = time of day (0 midnight, 0.25 sunrise,
## 0.5 noon, 0.75 sunset), y = amount (0 none .. 1 full).
@export var shaft_amount_curve: Curve = preload("res://materials/shaft_amount_curve.tres")

var generator := LandGenerator.new()
var overlay := VegetationMasks.new()
var cells: Array[Cell] = []
var stats: Dictionary = {}
var hovered: Cell
var selected: Cell
## Buildings are their own selectable objects (standing in a cell).
var hovered_building: PlacedBuilding
var selected_building: PlacedBuilding

## Road tool: click a grid point to start, click again to build along the
## cell borders. Shift + click removes instead. Right click / Esc cancels.
var road_tool := false
var _road_start := -1
var _road_hover := -1
var _road_preview := PackedInt32Array()

var _terrain: MeshInstance3D
var _cliffs: Node3D
var _water: MeshInstance3D
## Particle ground fog over water, swamp and forest (fades out at midday).
var _fog: GroundFog
var _preview: MeshInstance3D
var _marker: MeshInstance3D
var _props: Vegetation
## Fog of war (see fog_of_war()).
var _vision: FogOfWar
var _grass: Grass
var _boards: RoadBoards
var _fences: FieldFences
## Palisades round whole cells (ordered in the building ring, Zones), and
## the carpenters' work at them.
var _palisades: Palisades
const WALL_WORKS := preload("res://scripts/core/village/wall_works.gd")
var wall_works: WALL_WORKS
const BUILDING_DAMAGE := preload("res://scripts/core/village/building_damage.gd")
## What beasts have done to the buildings (strike; only where it is `on`).
var damage: BUILDING_DAMAGE
## Grass, trees and rocks that construction clears go over a moment, bit by
## bit as the work goes on (shared by props and grass).
var _fader: InstanceFader
## Felled trees lying, cut logs, stumps (Timber).
var _timber: Timber
## Site -> the trees its builders fell before it goes up (map positions).
var _fell := {}
var _village: Village
## The village as Chapter I's story finds it, half burned (Village.ruined):
## set before the map is generated (Chapter1._enter_tree).
var ruined := false
var _fire: CentralFire
var _villagers: Villagers
var _monsters: Monsters
var _beasts: Node
## The beasts' walk grids (beast_paths): breaks walls -> WalkPaths.
var _beast_paths := {}
## The circle no beast bears (the Last Watch's great sign; else none).
var ward: Ward = Ward.new()
const Ward := preload("res://scripts/core/land/ward.gd")
## A step through a palisade costs a wall-breaker this many steps round it.
const BEAST_WALL_COST := 25.0
## Open ground counts so much more for an ox cart than for walkers.
const CART_DEAR := 1.6
const STONE_GROUND := preload("res://scripts/core/land/stone_ground.gd")
## Where the rock comes up: the spots for a quarry.
var stone_ground: STONE_GROUND
var _nests: Nests
var _spearmen: Spearmen
const WORN_GROUND := preload("res://scripts/core/land/worn_ground.gd")
## The ways people wear into the ground by walking them a lot.
var worn: WORN_GROUND
const SETTLED_GROUND := preload("res://scripts/core/land/settled_ground.gd")
## The land giving way round the player's buildings.
var settled: SETTLED_GROUND
## Prints and trodden trails in the snow (SnowTracks).
const SNOW_TRACKS := preload("res://scripts/core/land/snow_tracks.gd")
var snow_tracks: SNOW_TRACKS
## The settlement's resource stock (reset on every new map).
var economy := Economy.new()
## The places the player runs (Settlement), the home village first. The
## others join (join_place) and go with the map.
var settlements: Array[Settlement] = []
## Paths for the player (whole playable map; water, forest, buildings blocked).
var player_paths := WalkPaths.new()
var _boulders_gone: Array[Rect2] = []
## The lord's own rides: the same, but planned on the land he knows (the
## fog of war's explored ground) - land never seen is open ground to him,
## learned as the fog lifts (LandGround.ride_path).
var lord_paths := WalkPaths.new()
var _night := 0.0
var _heat: FireHeat
## H toggles the heat overlay emphasis.
var heat_overlay := false
var _shaft_mat: ShaderMaterial
var _shafts: Node3D
## Debug toggle (HUD): false hides the sun shafts at any time of day.
var shafts_shown := true:
	set(on):
		shafts_shown = on
		if _shafts:
			_shafts.visible = on and _shaft_amount > 0.01
var _shaft_amount := 0.0
var _grid: GridOverlay
var _decks: MeshInstance3D
var _terrain_mat: ShaderMaterial
var _preview_mat: StandardMaterial3D


func _ready() -> void:
	if settings == null:
		settings = LandSettings.new()
	_ensure_nodes()
	regenerate()


func randomize_seed() -> void:
	settings.world_seed = randi() % 1000000
	regenerate()


func regenerate() -> void:
	if settings == null:
		settings = LandSettings.new()
	_ensure_nodes()
	var t0 := Time.get_ticks_usec()
	cells = generator.generate(settings)
	# Starting settlement: decides cell types / terrain before the vegetation bake.
	_drop_towns()
	_village.ruined = ruined
	lookouts.clear()
	_village.plan(generator)
	# Old walls a map has of its own (a child that lays them: ground nobody
	# walks, builds or grows on - scripts/levels/splintered_bog/last_watch.gd).
	ward.lift()
	get_tree().call_group(&"old_walls", &"lay_out", self)
	var t1 := Time.get_ticks_usec()
	var builder := TerrainBuilder.new(generator)
	for slab in _cliffs.get_children():
		_cliffs.remove_child(slab)
		slab.queue_free()
	if settings.map_type == LandSettings.MapType.ROCKY_HIGHLANDS:
		HIGHLAND_ROCKS.stone_material().set_shader_parameter("cliff_texture", settings.cliff_texture)
		HIGHLAND_ROCKS.build_ledges(_cliffs, generator, _village.cells, _terrain_mat)
		HUGE_ROCKS.build(_cliffs, generator, _village)
	_slips.clear()
	_terrain.mesh = builder.build_terrain()
	_water.mesh = builder.build_water()
	overlay.build(generator)
	_apply_terrain_uniforms(builder)
	_grid.build(generator)
	_build_decks()
	# The village picks the central (hearth) cell; fire and heat need it.
	_village.build(generator)
	if home_fire_at.is_finite() and _village.hearth_cell >= 0:
		_village.fire_pos = home_fire_at
		_village.hearth_cell = generator.cell_at(home_fire_at)
		_village.spawn_pos = home_fire_at + Vector2(0.0, 2.0)
	# Iron in the bogs, red where it shows (once the fires' places are known).
	BogIron.spread(generator, _village, ward.has)
	overlay.paint_iron()
	TOWN_LOOK.dress_water(_water.material_override, generator, _village.town_houses)
	var water := _water.material_override as ShaderMaterial
	water.set_shader_parameter("iron_map", overlay.scar_texture)
	water.set_shader_parameter("iron_origin", overlay.biome_origin)
	water.set_shader_parameter("iron_size", overlay.biome_size)
	# A monster nest in each swamp, kept clear of trees and grass.
	_nests.build(generator, _village)
	# The wagon wrecked on the road in, by a nest (its clearing: clear_spots).
	_village.plan_road_in_wagon(_nests)
	for n in _nests.list():
		_village.clear_spots.append([n.pos, Nests.CLEAR])
	# Bare rock, where a quarry can be dug (once every clearing is known). None
	# in Chapter I's story, which has no quarry (BuildingLimits).
	stone_ground.spots.clear()
	if not ruined:
		stone_ground.spread(generator, _village, ward.has)
	# A saved game: the cells, roads and buildings as they were then.
	if SaveGame.loading != null:
		SaveGame.loading.plan_land(self)
	_terrain_mat.set_shader_parameter("holes", _village.terrain_holes())
	economy.reset()
	economy.stock.merge(settings.town_stock, true)
	if settings.town_people > 0:
		_villagers.start_people = settings.town_people
	_villagers.crowded = settings.town_crowded
	_villagers.sleep_spots = PackedVector2Array()
	_villagers.wait_by_bed = false
	if not settings.town_crafts.is_empty():
		_villagers.start_crafts.assign(settings.town_crafts)
	_fader.clear()
	_field_ease.clear()
	_fields_seen.clear()
	_fences.setup(generator, _village)
	_palisades.setup(generator, _village)
	_timber.gen = generator
	_timber.clear()
	_fell.clear()
	_villagers.build(generator, _village, economy, overlay, settlements[0])
	_fire.build(generator, _village.hearth_cell, _village.fire_pos)
	_heat.build(generator, _village.hearth_cell)
	_village.fires = PackedVector2Array([_village.fire_pos])
	_monsters.build(generator, _village)
	# (The starting spearmen come with the player, see Main.)
	_spearmen.build(generator, player_paths, _monsters, _villagers)
	_spearmen.slow = overlay.walk_factor
	if _village.hearth_cell >= 0:
		_village.buildings.append(_fire_building(_fire, _village.hearth_cell, _village.fire_pos))
	_props.blocked_cells = _village.cells
	_props.clear_spots = _village.clear_spots
	_props.open_spots = _village.open_spots
	_props.build(generator, overlay)
	stone_ground.build(_props.boulders)
	# (The villagers' ways were laid before the boulders lay there.)
	for f in folks():
		for box in _props.boulders.boxes_in(f._paths.bounds()):
			f._paths.refresh(box)
	_vision.build(generator, _props.tree_spots())
	_grass.stones = _props.stones
	_grass.build(generator, overlay, _village)
	_rebuild_player_paths()
	if _village.hearth_cell >= 0:
		_village.spawn_pos = player_paths.walkable_position(_village.spawn_pos)
	_rebuild_roads()
	# The neighbouring town (Jon's village) stands walled: a palisade round
	# its cells (not its work outside), up from the start (its line's plants
	# cleared, walkers told).
	if not _village.hamlet_walled.is_empty():
		_palisades.add_cells(Array(_village.hamlet_walled))
		_palisades.finish_now()
	worn.setup(self, player_paths.bounds(), [_terrain_mat, _grass.material])
	settled.setup(self)
	snow_tracks.setup(self, player_paths.bounds(), [_terrain_mat, _grass.material])
	_fog.build(generator, overlay, settings, _village.cells)
	_build_shafts()
	if SaveGame.loading != null:
		SaveGame.loading.settle_land(self)
	var t2 := Time.get_ticks_usec()

	hovered = null
	selected = null
	hovered_building = null
	selected_building = null
	_road_start = -1
	_road_hover = -1
	_road_preview = PackedInt32Array()
	_preview.mesh = null
	_marker.mesh = null

	stats = generator.area_stats()
	stats["gen_ms"] = (t1 - t0) / 1000.0
	stats["mesh_ms"] = (t2 - t1) / 1000.0
	stats["seed"] = settings.world_seed
	stats["rivers"] = generator.river_paths.size()
	generated.emit(stats)
	selected_cell_changed.emit(null)
	# Old building objects are gone: clear their outlines / cards too.
	hovered_building_changed.emit(null)
	selected_building_changed.emit(null)


## The fire is selectable like a building.
func _fire_building(fire: CentralFire, cell: int, at: Vector2) -> PlacedBuilding:
	var k := settings.cell_size / 9.8
	return PlacedBuilding.new("fire", cell, fire,
		AABB(Vector3(-1.6, -0.3, -1.6) * k, Vector3(3.2 * k, 2.6, 3.2 * k)), Village._circle(at, 1.7 * k))


# ---------------------------------------------------------------------------
# Settlements
# ---------------------------------------------------------------------------

## A new map starts with the home village alone.
func _drop_towns() -> void:
	if settlements.is_empty():
		var home := Settlement.new()
		home.village = _village
		home.economy = economy
		home.villagers = _villagers
		home.fire = _fire
		settlements.append(home)
	settlements[0].title = settings.town_title
	for t in settlements.slice(1):
		for n in t.nodes:
			if is_instance_valid(n):
				n.queue_free()
	settlements.resize(1)


## Place `i` (Village.places) becomes the player's: a Settlement with its own
## stock, people and fire, its cells open to build in. Its people start at
## `spots` (where they stood before; by day). Null if it is already.
func join_place(i: int, spots := PackedVector2Array()) -> Settlement:
	if i < 0 or i >= _village.places.size() or bool(_village.places[i].joined):
		return null
	var pl := _village.places[i]
	var t := Settlement.new()
	t.id = settlements.size()
	t.title = pl.title
	t.village = _village
	t.economy = Economy.new()
	t.economy.left_out = economy.left_out
	for r: String in Economy.START:
		t.economy.stock[r] = int((pl.get("stock", {}) as Dictionary).get(r, 0)) if economy.in_play(r) else 0
	if SaveGame.loading == null: # (else done while the map was made)
		Places.join(_village, pl, t.id)
	pl.joined = true
	var at: Vector2 = pl.fire
	var cell := generator.cell_at(at)
	t.settle(at, pl.spawn, pl.center, cell)
	settlements.append(t)
	t.fire = CentralFire.new()
	t.fire.name = "Fire%d" % t.id
	add_child(t.fire)
	t.fire.build(generator, cell, at)
	t.nodes.append(t.fire)
	_village.buildings.append(_fire_building(t.fire, cell, at))
	_village.buildings[-1].town = t.id
	_village.fires.append(at)
	_heat.add_source(generator, cell)
	# The plants on the fire's ground go, the ways open.
	var area := cell_rect(generator, cell)
	var near := func(p: Vector2) -> bool: return p.distance_to(at) < settings.cell_size * 0.2
	_grass.clear_where(area, near, at)
	_props.clear_where(area, near, at)
	_refresh_paths(area)
	t._spawn_pos = player_paths.walkable_position(t.spawn_pos)
	t.villagers = Villagers.new()
	t.villagers.name = "Villagers%d" % t.id
	t.villagers.dev_commands = false
	t.villagers.remade.connect(damage.remodel)
	t.villagers.start_crafts.assign(pl.get("crafts", ["carpenter"]))
	t.villagers.start_people = int(pl.get("people", Villagers.STARTING_VILLAGERS))
	t.villagers.start_spots = spots
	t.villagers.crowded = bool(pl.get("crowded", false))
	t.villagers.sleep_spots = pl.get("sleep_spots", PackedVector2Array())
	t.villagers.night = _villagers.night
	t.villagers.time_of_day = _villagers.time_of_day
	add_child(t.villagers)
	t.nodes.append(t.villagers)
	_wire_spearmen(t.villagers)
	t.villagers.share_looks(_villagers)
	t.villagers.build(generator, _village, t.economy, overlay, t)
	town_joined.emit(t)
	return t


func _wire_spearmen(folk: Villagers) -> void:
	# Villagers trained at a training camp join the spearmen.
	folk.trained.connect(_spearmen.enlist)
	folk.arrow_loosed.connect(func(from: Vector3, to: Vector3) -> void: _spearmen.arrows.shoot(from, to))


## The settlement nearest `p` (by its middle: a fire may burn away from it,
## Splintered Bog's home fire in the Last Watch's circle).
func town_near(p: Vector2) -> Settlement:
	var best := settlements[0]
	for t in settlements:
		if t.center.distance_squared_to(p) < best.center.distance_squared_to(p):
			best = t
	return best


## The settlement building `b` (or its site) belongs to.
func town_of(b: PlacedBuilding) -> Settlement:
	return settlements[b.town] if b != null and b.town < settlements.size() else settlements[0]


## The people building `b` belongs to.
func folk_at(b: PlacedBuilding) -> Villagers:
	return town_of(b).villagers


## Every settlement's people.
func folks() -> Array[Villagers]:
	var out: Array[Villagers] = []
	for t in settlements:
		out.append(t.villagers)
	return out


## The people the selected villager is one of (none selected: the home ones).
func picked_folk() -> Villagers:
	for f in folks():
		if f.selected_worker() >= 0:
			return f
	return _villagers


## No villager selected any more, in any settlement.
func drop_worker() -> void:
	for f in folks():
		f.select_worker(-1)


## The people whose boat is selected (none: the home ones).
func boat_folk() -> Villagers:
	for f in folks():
		if f.boats and f.boats.selected != null:
			return f
	return _villagers


## Every settlement's villagers out and about (Villagers.outdoor).
func outdoor() -> Dictionary:
	if settlements.size() == 1:
		return _villagers.outdoor()
	var out := {}
	for f in folks():
		out.merge(f.outdoor())
	return out


func hurt_villager(w: Object, amount: float) -> void:
	if w is Villagers.Worker and is_instance_valid((w as Villagers.Worker).folk):
		(w as Villagers.Worker).folk.hurt(w, amount)


## Every settlement's torches (Villagers.torch_points).
func torch_points() -> Array:
	var out := []
	for f in folks():
		out.append_array(f.torch_points())
	return out


## Level of detail for the vegetation, from the current view.
func update_prop_lod(center: Vector2, radius: float, zoom: float) -> void:
	_props.update_lod(center, radius, zoom)
	_grass.update_lod(center, radius, zoom)


## Debug: tree look (Vegetation.TreeMode: cards / stylized / simple / models).
func set_tree_mode(mode: int) -> void:
	_props.tree_mode = mode
	_timber.clear() # (its lying trees are gone with the old props)
	_props.build(generator, overlay)
	_vision.set_trees(_props.tree_spots())


func tree_mode() -> int:
	return _props.tree_mode


## Player grid: the playable cells' bounds, 0.6-unit cells, strict.
func _rebuild_player_paths() -> void:
	var lo := Vector2(INF, INF)
	var hi := -lo
	for c in cells:
		if c.playable:
			for p in c.outline:
				lo = lo.min(p)
				hi = hi.max(p)
	if lo.x > hi.x:
		return
	player_paths.strict = true
	player_paths.build(generator, _village, Rect2(lo, hi - lo).grow(1.0), 0.6, overlay, true, true)
	lord_paths.mirror(player_paths, _vision.explored, _vision.explored_box())
	_beast_paths.clear()
	_village.foot_paths = foot_paths


## The beasts' walk grid: the player's, with the palisades' gates shut; for
## those that break walls down (`breaks`) a way leads through the stakes too,
## a dear one. Made when first asked for.
func beast_paths(breaks := true) -> WalkPaths:
	if not _beast_paths.has(breaks):
		var p := WalkPaths.new()
		p.strict = true
		p.gates_shut = true
		p.wall_cost = BEAST_WALL_COST if breaks else 0.0
		p.build(generator, _village, player_paths.bounds(), 0.6, overlay, true, true)
		_beast_paths[breaks] = p
	return _beast_paths[breaks]


## The villagers' walk grid over the whole land (their own covers only their
## settlement): through forest too. Made when first asked for, kept beside the
## beasts'.
func foot_paths() -> WalkPaths:
	if not _beast_paths.has("foot"):
		var p := WalkPaths.new()
		p.strict = true
		p.build(generator, _village, player_paths.bounds(), 0.6, overlay, false, true)
		_beast_paths["foot"] = p
	return _beast_paths["foot"]


## The ox carts' walk grid: the player's, but they keep to the roads
## (CART_DEAR) and the palisades' wickets are shut to them. Made when first
## asked for, kept beside the beasts'.
func cart_paths() -> WalkPaths:
	if not _beast_paths.has("cart"):
		var p := WalkPaths.new()
		p.dear = CART_DEAR
		p.wickets_shut = true # (an ox and cart don't fit through a palisade's wicket)
		p.mirror(player_paths, func(_at: Vector2) -> bool: return true, player_paths.bounds())
		_beast_paths["cart"] = p
	return _beast_paths["cart"]


## The ground in `area` is worn more or less than before (WornGround): every
## walk grid weighs it anew - people's, not the beasts'.
func tread(area: Rect2) -> void:
	player_paths.tread(area)
	lord_paths.refresh(area)
	if _beast_paths.has("cart"):
		(_beast_paths["cart"] as WalkPaths).refresh(area)
	for f in folks():
		f._paths.tread(area)


## Both the player grids (player_paths, lord_paths) re-stamp `area`.
func _refresh_paths(area: Rect2) -> void:
	player_paths.refresh(area)
	for p: WalkPaths in _beast_paths.values():
		p.refresh(area)
	lord_paths.refresh(area)
	_vision.refresh_walls(area) # (a clearing opened in the forest: sight too)
	if _spearmen != null and _spearmen.paths == player_paths:
		_spearmen.make_room(area)


## A boulder is cleared away (InstanceFader): the way over its ground opens,
## for everyone - once a frame, however many go.
func _on_boulder_went(mm: MultiMesh, i: int) -> void:
	var o := mm.get_instance_transform(i).origin
	var box := _props.boulders.box_of(mm, i, Vector2(o.x, o.z))
	if not box.has_area():
		return
	if _boulders_gone.is_empty():
		_open_boulder_ground.call_deferred()
	_boulders_gone.append(box)


func _open_boulder_ground() -> void:
	var boxes := _boulders_gone
	_boulders_gone = []
	for box in boxes:
		_refresh_paths(box)
		for f in folks():
			if f._paths.bounds().intersects(box):
				f._paths.refresh(box)


## Forest nobody walks through (WalkPaths' block_forest rule: dark forest,
## not lush, outside the village's clear spots) - a wall to sight as well
## (FogOfWar.walls).
func _forest_wall(p: Vector2) -> bool:
	if overlay.sample_biome(p).r <= 0.45 or overlay.sample_biome2(p).r >= 0.3:
		return false
	for cs: Array in _village.clear_spots:
		if p.distance_to(cs[0]) < cs[1]:
			return false
	return true


## A construction site was laid out (Construction): the builders clear
## its ground as they go - the grass and trees on its footprint at once, the
## rest of what the finished building leaves no room for (its cell's trees,
## three in four tufts of grass) from the site outward with the progress.
func site_started(b: PlacedBuilding) -> void:
	if b.node.has_meta("slip_water"):
		for t in settlements:
			if t.storage:
				t.storage.make_way(b.footprint)
	var area := cell_rect(generator, b.cell_id)
	_props.blocked_cells = _village.cells
	_props.clear_spots = _village.clear_spots
	_fell[b] = _props.plan_site(b, area)
	_grass.plan_site(b, area)
	stone_ground.site_started(b)
	if _palisades.touches(b.cell_id):
		_palisades.relayout() # (the wall goes round the site)


## The trees standing where site `b` clears its ground (Construction
## has builders fell them before the materials come).
func trees_to_fell(b: PlacedBuilding) -> Array[Vector2]:
	var out: Array[Vector2] = []
	out.assign(_fell.get(b, []))
	return out


## A builder felled the tree at `pos` for site `b`: it falls away from the
## site and stays lying there for the woodcutters (that is all clearing a
## site takes - cutting it up and carrying it off is their work).
func fell_tree(b: PlacedBuilding, pos: Vector2) -> void:
	_props.fell(pos, Vector2(b.node.global_position.x, b.node.global_position.z))


## Felled trees, their logs and stumps (the woodcutters' work, Timber).
func timber() -> Timber:
	return _timber


## Trees ("tree") / mushrooms ("mushroom") near `center` for the villagers'
## work (Vegetation.find).
func find_props(kind: String, center: Vector2, radius: float) -> Array[Vector2]:
	return _props.find(kind, center, radius)


## A woodcutter felled the tree at `pos`: it falls away from `from` (where
## they stand) and lies there (null if no tree stood there any more).
func fell_tree_at(pos: Vector2, from: Vector2) -> Timber.Felled:
	return _props.fell(pos, from)


## A gatherer picked the mushroom at `pos` (it grows back later), or the
## "herb" or "stone" there.
func pick_mushroom_at(pos: Vector2, kind := "mushroom") -> void:
	_props.pick_mushroom(pos, kind)


## Share of the site's cost worked in so far (0..1).
func site_progress(b: PlacedBuilding, progress: float) -> void:
	_slips.dig(b, progress)
	_fader.progress(b, progress)


## A pit is begun, or filled up again: the ground over it, the bare rock there.
func _on_holes_changed(b: PlacedBuilding, open: bool) -> void:
	if _terrain_mat != null:
		_terrain_mat.set_shader_parameter("holes", _village.terrain_holes())
	if b == null:
		return
	if open:
		stone_ground.building_added(b)
	else:
		stone_ground.building_removed(b)


## A site was cancelled: what is cleared stays cleared.
func site_cancelled(b: PlacedBuilding) -> void:
	_slips.fill(b)
	_fader.drop(b)
	_fell.erase(b)
	_grass.site_cancelled(b)
	if _palisades.touches(b.cell_id):
		_palisades.relayout()


## A construction site became a building (Construction): clear what is
## left of its ground (trees from its cell, grass out of it), cut a dig pit's
## hole, and let the player route around it. Only the building's cell is
## updated - rebuilding props, grass and the player's walk grid over the
## whole map stalls the game for a second. (The villagers update their own
## paths.)
func building_added(b: PlacedBuilding) -> void:
	var area := cell_rect(generator, b.cell_id)
	_fader.flush(b)
	_fell.erase(b)
	_props.blocked_cells = _village.cells
	_props.clear_spots = _village.clear_spots
	_props.clear_cell(b.cell_id, area)
	# Felled trees, logs and stumps on its footprint go (the rest stay for
	# the woodcutters).
	var grown := Geometry2D.offset_polygon(b.footprint, 0.3)
	_timber.clear_in(grown[0] if not grown.is_empty() else b.footprint)
	_grass.clear_building(b, area)
	stone_ground.building_added(b)
	_slips.flood(b)
	_terrain_mat.set_shader_parameter("holes", _village.terrain_holes())
	if _palisades.touches(b.cell_id):
		_palisades.relayout()
	_refresh_paths(area)


## A building the lord had taken down is gone (Construction.taken_down): a
## pit's hole closes, the way over its ground is free. (What was cleared
## for it stays cleared.)
func building_removed(b: PlacedBuilding) -> void:
	_slips.fill(b)
	stone_ground.building_removed(b)
	_terrain_mat.set_shader_parameter("holes", _village.terrain_holes())
	if _palisades.touches(b.cell_id):
		_palisades.relayout()
	_refresh_paths(cell_rect(generator, b.cell_id))


var _slips := preload("res://scripts/core/village/yard_slip.gd").new(self)


## The ground's raster changed within `area` (a slip dug, YardSlip).
func ground_reshaped(area: Rect2) -> void:
	TerrainBuilder.new(generator).refresh_terrain(_terrain.mesh as ArrayMesh, area)
	_refresh_heights()


## So did the water: its surface, everyone's ways and the boats' waters.
func water_reshaped(area: Rect2) -> void:
	_water.mesh = TerrainBuilder.new(generator).build_water()
	_refresh_paths(area)
	for f in folks():
		f._paths.refresh(area)
		if f.boats:
			f.boats.waters_changed(area)


## Grass, reeds, trees and stones in `area` where `drop` (map point -> bool).
func clear_plants(area: Rect2, drop: Callable) -> void:
	_grass.clear_where(area, drop, area.get_center())
	Vegetation.hide_instances(_props, area, drop)


## Grass and low plants (no trees) within `shape`: things stand there now.
func clear_low(shape: PackedVector2Array) -> void:
	var area := Rect2(shape[0], Vector2.ZERO)
	for q in shape:
		area = area.expand(q)
	var inside := func(p: Vector2) -> bool: return Geometry2D.is_point_in_polygon(p, shape)
	_grass.clear_where(area.grow(0.1), inside, area.get_center())
	Vegetation.hide_instances(_props, area.grow(0.1), inside, InstanceFader.TALL)


## Field `id` is open ground again (Village.field_ended): its ground and
## its neighbours' borders painted anew, its footpath with them.
func _on_field_ended(id: int) -> void:
	_fields_seen.erase(id)
	_field_ease.erase(id)
	var rect := cell_rect(generator, id)
	for nb in generator.cells[id].neighbors:
		rect = rect.merge(cell_rect(generator, nb))
	overlay.repaint(rect, true)
	_refresh_paths(rect)


## A farm raised a field or ploughed it further (Village.field_changed):
## a new one gets its footpath, joins the fields next to it and (drained out
## of the swamp) leaves its neighbours' bog a dry margin at once; then
## its crop spreads toward the work done over FIELD_SPREAD seconds, the
## grass and bushes going under it as it reaches them (_process).
func _on_field_changed(id: int) -> void:
	if not _fields_seen.has(id):
		_fields_seen[id] = true
		var c := generator.cells[id]
		var rect := cell_rect(generator, id)
		for nb in c.neighbors:
			var t := generator.cells[nb].terrain
			if t == Cell.Terrain.FIELD or t == Cell.Terrain.SWAMP or _village.field_drained.has(id):
				rect = rect.merge(cell_rect(generator, nb))
		var farm: PlacedBuilding = _village.field_farm.get(id)
		if farm:
			rect = rect.merge(cell_rect(generator, farm.cell_id))
		overlay.repaint(rect, true)
		_grass.clear_where(rect, func(p: Vector2) -> bool: return overlay.sample_biome2(p).b > 0.45, c.centroid)
		if c.field_grow >= 1.0:
			_clear_field(id) # (a wild field taken in: ripe already)
	_field_ease[id] = true


## Seconds a field's crop takes to spread to a new stage, and between
## repaints while it does.
const FIELD_SPREAD := 2.4
const FIELD_REPAINT := 0.1

## Fields whose crop is still spreading (cell id -> true), fields already
## seen (their footpath painted), and when the next repaint is due.
var _field_ease: Dictionary = {}
var _fields_seen: Dictionary = {}
var _field_tick := 0.0


func _process(delta: float) -> void:
	_fade_scars(delta)
	if _field_ease.is_empty():
		return
	_field_tick -= delta
	if _field_tick > 0.0:
		return
	var step := (FIELD_REPAINT - _field_tick) / FIELD_SPREAD
	_field_tick = FIELD_REPAINT
	for id: int in _field_ease.keys():
		var c := generator.cells[id]
		var gone: bool = _village.fallow.has(id) # (its farm taken down: the crop goes back)
		var goal := 0.0 if gone else _village.field_shown(id) if _village.field_farm.has(id) else 1.0
		c.field_grow = move_toward(c.field_grow, goal, step)
		overlay.repaint(cell_rect(generator, id))
		if is_equal_approx(c.field_grow, goal):
			c.field_grow = goal
			_field_ease.erase(id)
			if gone:
				_village.end_fallow(id)
			else:
				_clear_field(id)


## A forest cell felled to its last tree becomes meadow, its old dark floor
## fading out over SCAR_FADE seconds (two days), repainted every
## SCAR_REPAINT; the stumps stay.
const SCAR_FADE := 480.0
const SCAR_REPAINT := 1.0

## Cells to look at for trees left (a tree in them went this frame), the
## cleared cells still fading (cell id -> true), and the next repaint.
var _scar_check: Dictionary = {}
var _scar_ease: Dictionary = {}
var _scar_tick := 0.0


func _on_tree_removed(pos: Vector2) -> void:
	var id := generator.cell_at(pos)
	if id < 0 or generator.pinned[id] or _scar_check.has(id):
		return
	var t := generator.cells[id].terrain
	if t != Cell.Terrain.FOREST and t != Cell.Terrain.LUSH_FOREST:
		return
	if _scar_check.is_empty():
		_check_cleared.call_deferred()
	_scar_check[id] = true


## Forest cells (_scar_check) with no tree standing in them any more turn
## meadow - open ground to everything reading the masks (walking, fog, the
## forest's sounds) - but their ground still looks dark for a while
## (scar_at, only the terrain color reads it).
func _check_cleared() -> void:
	for id: int in _scar_check.keys():
		var c := generator.cells[id]
		var rect := cell_rect(generator, id)
		var left := _props.find("tree", rect.get_center(), rect.size.length() * 0.5) \
			.any(func(p: Vector2) -> bool: return generator.cell_at(p) == id)
		if left:
			continue
		c.terrain = Cell.Terrain.MEADOW
		c.forest_scar = 1.0
		generator.update_type_borders(id)
		# Its neighbours' forest now ends at its border too.
		var area := rect
		for nb in c.neighbors:
			area = area.merge(cell_rect(generator, nb))
		overlay.repaint(area, true)
		overlay.repaint_scar(rect)
		_refresh_paths(area)
		_scar_ease[id] = true
	_scar_check.clear()


func _fade_scars(delta: float) -> void:
	if _scar_ease.is_empty():
		return
	_scar_tick -= delta
	if _scar_tick > 0.0:
		return
	var step := (SCAR_REPAINT - _scar_tick) / SCAR_FADE
	_scar_tick = SCAR_REPAINT
	for id: int in _scar_ease.keys():
		var c := generator.cells[id]
		c.forest_scar = move_toward(c.forest_scar, 0.0, step)
		overlay.repaint_scar(cell_rect(generator, id))
		if c.forest_scar <= 0.0:
			_scar_ease.erase(id)


## The grass and bushes the field's crop covers now go (tall grass would
## hide it), and the player can walk where they stood.
func _clear_field(id: int) -> void:
	var area := cell_rect(generator, id)
	var from := generator.cells[id].centroid
	_grass.clear_where(area, func(p: Vector2) -> bool:
		return generator.cell_at(p) == id and overlay.sample_biome(p).g > 0.3, from)
	_props.clear_where(area, func(p: Vector2) -> bool:
		return generator.cell_at(p) == id and overlay.sample_biome(p).g > 0.2, from)
	_refresh_paths(area)


## A stretch of field fence starts going up: the bushes and the tall grass
## right on its line go (they hid it).
func _on_stretch_started(p: Village.FencePiece) -> void:
	var area := Rect2(p.a, Vector2.ZERO).expand(p.b).grow(1.0)
	var on := func(reach: float) -> Callable:
		return func(q: Vector2) -> bool:
			return q.distance_to(Geometry2D.get_closest_point_to_segment(q, p.a, p.b)) < reach
	var mid := (p.a + p.b) * 0.5
	_props.clear_where(area, on.call(0.6), mid)
	_grass.clear_where(area, on.call(0.25), mid)


## Palisade stakes start going up: the trees, bushes, rocks and tall grass
## right on their line go.
func _on_stakes_started(pts: PackedVector2Array) -> void:
	if pts.is_empty():
		return
	var area := Rect2(pts[0], Vector2.ZERO)
	for p in pts:
		area = area.expand(p)
	area = area.grow(1.2)
	var on := func(reach: float) -> Callable:
		return func(q: Vector2) -> bool:
			for p in pts:
				if q.distance_squared_to(p) < reach * reach:
					return true
			return false
	var mid := area.get_center()
	_props.clear_where(area, on.call(Palisades.CLEAR_PROPS), mid)
	_grass.clear_where(area, on.call(Palisades.CLEAR_GRASS), mid)


## The plants grown anew (a road laid): those on the palisades' line go again.
func _reclear_palisades() -> void:
	var box := _palisades.prepare_lookup()
	if box.size == Vector2.ZERO:
		return
	var mid := box.get_center()
	_props.clear_where(box, func(q: Vector2) -> bool: return _palisades.near_wall(q, Palisades.CLEAR_PROPS), mid)
	_grass.clear_where(box, func(q: Vector2) -> bool: return _palisades.near_wall(q, Palisades.CLEAR_GRASS), mid)


## The palisades (Palisades): Zones orders them.
func palisades() -> Palisades:
	return _palisades


## Bounding box of a cell (map space), a little grown.
static func cell_rect(gen: LandGenerator, id: int) -> Rect2:
	var outline := gen.cells[id].outline
	var r := Rect2(outline[0], Vector2.ZERO)
	for p in outline:
		r = r.expand(p)
	return r.grow(1.0)


## The ground mesh (e.g. an occluder for the building outlines).
func terrain() -> MeshInstance3D:
	return _terrain


## What our people see (and have seen) of the map.
func fog_of_war() -> FogOfWar:
	return _vision


## The workers (time of day is fed in from the day / night cycle).
func villagers() -> Villagers:
	return _villagers


## The swamp monsters (come out at night; night is fed in by set_light_level).
func monsters() -> Monsters:
	return _monsters


## The beasts on foot (beasts.gd: Miregrub, Badgehorn, Mireworm).
func beasts() -> Node:
	return _beasts


## The spearmen (guards; they walk the player's path grid).
func spearmen() -> Spearmen:
	return _spearmen


## The monster nests, one per swamp.
func nests() -> Nests:
	return _nests


## Shared material of all grass clusters (tweak its shader parameters live).
func grass_material() -> ShaderMaterial:
	return _grass.material


## The cell grid data (outlines, cursor / hover / selection state).
func grid_overlay() -> GridOverlay:
	return _grid


## From the day/night cycle: overall light level and how
## deep into the night it is (fire strength).
func is_night() -> bool:
	return _night > 0.5


## `firelight` (0..1): how strongly the fire glows - leads `night` at dusk
## and trails it at dawn.
func set_light_level(level: float, night: float, firelight: float = -1.0) -> void:
	_night = night
	if _terrain_mat and settings.map_type == LandSettings.MapType.ROCKY_HIGHLANDS:
		_terrain_mat.set_shader_parameter("cliff_daylight", level * (1.0 - night))
	if _monsters:
		_monsters.night = night
	if firelight < 0.0:
		firelight = night
	if _fire:
		_fire.night = firelight
	for t in settlements.slice(1):
		t.fire.night = firelight
	if _village:
		_village.set_ruin_night(firelight)
		_village.set_outpost_night(firelight)
	if _spearmen:
		_spearmen.night = firelight
	BuildingGen.set_glow(firelight)
	if _heat:
		_heat.night = firelight


## Ground fog from the day/night cycle: time of day (each fog type maps it to
## an amount with its own curve), light level and fog color.
func set_ground_fog(time_of_day: float, level: float, tint: Color) -> void:
	if _fog:
		_fog.set_time_of_day(time_of_day)
		_fog.set_light(level, tint)


## The ground fog particle systems (Land/GroundFog).
func ground_fog() -> GroundFog:
	return _fog


func set_heat_overlay(on: bool) -> void:
	heat_overlay = on
	_update_heat_emphasis()


## Heat zones stand out while toggled on, or while the fire cell is hovered
## or selected.
func _update_heat_emphasis() -> void:
	if _heat == null:
		return
	_heat.emphasis = heat_overlay or settlements.any(func(t: Settlement) -> bool:
		return (hovered != null and hovered.id == t.hearth_cell) or (selected != null and selected.id == t.hearth_cell))


## Heat data around the fire (levels per cell, heat field for HeatShade).
func heat() -> FireHeat:
	return _heat


## World position of the central fire.
func fire_position() -> Vector3:
	return _fire.global_position


## The central fire (the village's big fire).
func central_fire() -> CentralFire:
	return _fire


func vegetation() -> Vegetation:
	return _props


func village() -> Village:
	return _village


## Center of the showcase village (map space).
func village_center() -> Vector2:
	return _village.center


## Radius of the playable area in world units.
func extent() -> float:
	return settings.map_radius * settings.cell_size


## G: show the whole grid instead of only around the cursor.
func set_overlay_visible(on: bool) -> void:
	_grid.set_show_all(on)


func overlay_visible() -> bool:
	return _grid.show_all()


## The grid fades in around this world point (the mouse on the terrain).
func set_cursor(p: Variant) -> void:
	_grid.set_cursor(p)


func _apply_terrain_uniforms(builder: TerrainBuilder) -> void:
	# The grass computes the same ground color at its base: same uniforms.
	var highland := settings.map_type == LandSettings.MapType.ROCKY_HIGHLANDS
	var apron: ImageTexture
	var span: ImageTexture
	if highland:
		span = LandGenerator.HIGHLAND_CLIFFS.span_texture(generator)
		apron = ImageTexture.create_from_image(builder.build_cliff_apron(overlay.biome_origin, overlay.biome_size))
	for m: ShaderMaterial in [_terrain_mat, _grass.material]:
		m.set_shader_parameter("biome", overlay.biome_texture)
		m.set_shader_parameter("biome_origin", overlay.biome_origin)
		m.set_shader_parameter("biome_size", overlay.biome_size)
		m.set_shader_parameter("biome2", overlay.biome2_texture)
		m.set_shader_parameter("scar", overlay.scar_texture)
		m.set_shader_parameter("fbm_tex", FbmTexture.texture())
		m.set_shader_parameter("water_level", settings.water_level)
		m.set_shader_parameter("height_lo", settings.water_level)
		m.set_shader_parameter("height_hi", settings.water_level + settings.terrain_amplitude * 2.0 + settings.basin_lift)
		m.set_shader_parameter("highland", highland)
		m.set_shader_parameter("cliff_apron", apron)
		m.set_shader_parameter("cliff_texture", settings.cliff_texture)
		m.set_shader_parameter("cliff_brightness", settings.cliff_brightness)
		m.set_shader_parameter("cliff_contrast", settings.cliff_contrast)
		if highland:
			LandGenerator.HIGHLAND_CLIFFS.set_uniforms(m, generator, span)
	if highland:
		_refresh_heights()
		_terrain_mat.set_shader_parameter("cliff_grid_origin", generator.terrain_origin)
		_terrain_mat.set_shader_parameter("cliff_grid_step", generator.terrain_step)
	else:
		_terrain_mat.set_shader_parameter("cliff_ground_heights", null)


## The ground's heights as the highland ground's shader reads them.
func _refresh_heights() -> void:
	if settings.map_type != LandSettings.MapType.ROCKY_HIGHLANDS:
		return
	var side := generator.terrain_side
	var heights := Image.create_from_data(side, side, false, Image.FORMAT_RF,
		generator.terrain_heights.to_byte_array())
	_terrain_mat.set_shader_parameter("cliff_ground_heights", ImageTexture.create_from_image(heights))


## Render layers (bit values). Everything is drawn on every layer; they only
## tell the fire light (CentralFire) what not to cast shadows from: the terrain
## and the trees / rocks. In its cube shadow (six passes) those were most of
## the draw calls - whole 56-unit tree chunks touching its range - for shadows
## nobody sees.
const LAYER_TERRAIN := 2
const LAYER_PROPS := 4


## The lake town's wooden decks (TownDecks), if the map has any.
func _build_decks() -> void:
	if _decks:
		_decks.queue_free()
		_decks = null
	_decks = TownDecks.build(generator)
	if _decks:
		add_child(_decks)


func _ensure_nodes() -> void:
	if _terrain:
		return
	_terrain = MeshInstance3D.new()
	_terrain.name = "Terrain"
	_terrain.layers = LAYER_TERRAIN
	_terrain_mat = ShaderMaterial.new()
	_terrain_mat.shader = TERRAIN_SHADER
	_terrain.material_override = _terrain_mat
	add_child(_terrain)

	_cliffs = Node3D.new()
	_cliffs.name = "CliffLedges"
	add_child(_cliffs)

	_water = MeshInstance3D.new()
	_water.name = "Water"
	var wmat := ShaderMaterial.new()
	wmat.shader = WATER_SHADER
	_water.material_override = wmat
	_water.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# Drawn before whatever else is see-through: smoke and fire write no depth,
	# so a lake drawn after them painted over them.
	_water.sorting_offset = -100000.0
	add_child(_water)

	# Ground fog: the GroundFog node placed in the scene (editable layers),
	# or a default one if the scene has none.
	_fog = get_node_or_null("GroundFog") as GroundFog
	if _fog == null:
		_fog = GroundFog.new()
		_fog.name = "GroundFog"
		add_child(_fog)

	_preview = MeshInstance3D.new()
	_preview.name = "RoadPreview"
	_preview_mat = StandardMaterial3D.new()
	_preview_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_preview_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_preview_mat.albedo_color = Color(1.0, 0.92, 0.6, 0.75)
	_preview.material_override = _preview_mat
	_preview.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_preview)

	_marker = MeshInstance3D.new()
	_marker.name = "RoadMarker"
	var mmat := _preview_mat.duplicate() as StandardMaterial3D
	mmat.albedo_color = Color(1.0, 0.8, 0.4, 0.95)
	_marker.material_override = mmat
	_marker.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_marker)

	_props = Vegetation.new()
	_props.name = "Props"
	add_child(_props)
	_grass = Grass.new()
	_grass.name = "Grass"
	add_child(_grass)
	_fader = InstanceFader.new()
	_fader.name = "GroundFader"
	add_child(_fader)
	_props.fader = _fader
	_fader.went.connect(_on_boulder_went)
	_grass.fader = _fader
	stone_ground = STONE_GROUND.new()
	stone_ground.name = "StoneGround"
	stone_ground.fader = _fader
	add_child(stone_ground)
	_timber = Timber.new()
	_timber.name = "Timber"
	_timber.fader = _fader
	add_child(_timber)
	_props.timber = _timber
	worn = WORN_GROUND.new()
	worn.name = "WornGround"
	add_child(worn)
	settled = SETTLED_GROUND.new()
	settled.name = "SettledGround"
	add_child(settled)
	snow_tracks = SNOW_TRACKS.new()
	snow_tracks.name = "SnowTracks"
	add_child(snow_tracks)
	worn.tracks = snow_tracks
	_props.built.connect(worn._index_bushes)
	_props.built.connect(settled.replant)
	_vision = FogOfWar.new()
	_vision.name = "FogOfWar"
	_vision.walls = _forest_wall
	add_child(_vision)
	_props.tree_removed.connect(_vision.tree_removed)
	_props.tree_removed.connect(_on_tree_removed)
	_vision.explored_grew.connect(func(area: Rect2) -> void: lord_paths.reveal(area))
	_vision.explored_reset.connect(func() -> void:
		lord_paths.mirror(player_paths, _vision.explored, _vision.explored_box()))

	_village = Village.new()
	_village.name = "Village"
	_village.boulders = _props.boulders
	add_child(_village)
	_village.field_changed.connect(_on_field_changed)
	_village.field_ended.connect(_on_field_ended)
	_village.fence_moved.connect(_refresh_paths)
	_village.holes_changed.connect(_on_holes_changed)

	_fences = FieldFences.new()
	_fences.name = "FieldFences"
	add_child(_fences)
	_fences.stretch_started.connect(_on_stretch_started)

	_palisades = Palisades.new()
	_palisades.name = "Palisades"
	add_child(_palisades)
	_palisades.stakes_started.connect(_on_stakes_started)
	_village.palisades = _palisades
	wall_works = WALL_WORKS.new()
	wall_works.name = "WallWorks"
	add_child(wall_works)
	wall_works.setup(self, _palisades)
	damage = BUILDING_DAMAGE.new()
	damage.name = "BuildingDamage"
	add_child(damage)
	damage.setup(self)

	_villagers = Villagers.new()
	_villagers.name = "Villagers"
	_villagers.remade.connect(damage.remodel)
	add_child(_villagers)

	_nests = Nests.new()
	_nests.name = "Nests"
	add_child(_nests)

	_monsters = Monsters.new()
	_monsters.name = "Monsters"
	_monsters.nests = _nests
	_monsters.ward = ward
	add_child(_monsters)
	_nests.destroyed.connect(_monsters.nest_destroyed)

	_beasts = preload("res://scripts/core/units/beasts.gd").new()
	_beasts.name = "Beasts"
	add_child(_beasts)

	_spearmen = Spearmen.new()
	_spearmen.name = "Spearmen"
	_spearmen.nests = _nests
	_spearmen.beasts = _beasts
	add_child(_spearmen)
	_spearmen.folk_at = folk_at
	_wire_spearmen(_villagers)

	_fire = CentralFire.new()
	_fire.name = "Fire"
	add_child(_fire)

	_heat = FireHeat.new()
	_heat.name = "Heat"
	add_child(_heat)

	_grid = GridOverlay.new()
	_grid.name = "Grid"
	add_child(_grid)


# ---------------------------------------------------------------------------
# Picking
# ---------------------------------------------------------------------------

## Ray (world space) -> playable cell or null.
func pick(origin: Vector3, dir: Vector3) -> Cell:
	var hit: Variant = raycast_ground(origin, dir)
	if hit == null:
		return null
	var p: Vector3 = hit
	var id := generator.cell_at(Vector2(p.x, p.z))
	if id < 0 or not cells[id].playable:
		return null
	return cells[id]


## World-space point where the ray meets the terrain surface, or null.
func raycast_ground(origin: Vector3, dir: Vector3) -> Variant:
	var o := to_local(origin)
	var d := (global_transform.basis.inverse() * dir).normalized()
	if d.y >= -1e-4:
		return null
	var top := generator.max_height()
	var t := maxf((o.y - top) / -d.y, 0.0) if o.y > top else 0.0
	var prev_t := t
	for _i in 800:
		var p := o + d * t
		var gap := p.y - generator.surface_at(Vector2(p.x, p.z))
		if gap <= 0.0:
			var lo := prev_t
			var hi := t
			for _j in 12:
				var mid := (lo + hi) * 0.5
				var q := o + d * mid
				if q.y - generator.surface_at(Vector2(q.x, q.z)) > 0.0:
					lo = mid
				else:
					hi = mid
			return to_global(o + d * hi)
		prev_t = t
		t += clampf(gap * 0.6, 0.15, 8.0)
	return null


func set_hovered(c: Cell) -> void:
	if c == hovered:
		return
	hovered = c
	_grid.set_hovered(c)
	_update_heat_emphasis()
	hovered_cell_changed.emit(c)


func set_selected(c: Cell) -> void:
	if selected_building and (c == null or c.id != selected_building.cell_id):
		set_selected_building(null)
	selected = c
	_grid.set_selected(c)
	_update_heat_emphasis()
	selected_cell_changed.emit(c)


## Ray (world space) -> nearest building it hits, or null.
func pick_building(origin: Vector3, dir: Vector3) -> PlacedBuilding:
	var best: PlacedBuilding = null
	var best_d := INF
	for b in _village.buildings:
		var d := b.ray_distance(origin, dir)
		if d >= 0.0 and d < best_d:
			best_d = d
			best = b
	return best


func set_hovered_building(b: PlacedBuilding) -> void:
	if b == hovered_building:
		return
	hovered_building = b
	hovered_building_changed.emit(b)


## Selects a building (and the cell it stands in), or clears it.
func set_selected_building(b: PlacedBuilding) -> void:
	selected_building = b
	if b:
		if selected == null or selected.id != b.cell_id:
			set_selected(cells[b.cell_id])
	selected_building_changed.emit(b)


# ---------------------------------------------------------------------------
# Road tool
# ---------------------------------------------------------------------------


func set_road_tool(on: bool) -> void:
	road_tool = on
	_grid.set_placement(on)
	road_cancel()
	_road_hover = -1
	_marker.mesh = null
	if on:
		set_hovered(null)
	road_tool_changed.emit(on)


## Mouse moved to world point p (or null) while the road tool is active.
func road_hover(p: Variant) -> void:
	var node := -1
	if p != null:
		var v: Vector3 = p
		node = generator.nearest_road_node(Vector2(v.x, v.z), settings.cell_size * 0.75)
	if node == _road_hover:
		return
	_road_hover = node
	var builder := TerrainBuilder.new(generator)
	_marker.mesh = builder.build_marker(generator.road_nodes[node], settings.road_width * 0.9) \
		if node >= 0 else null
	if _road_start >= 0 and node >= 0:
		_road_preview = generator.road_path(_road_start, node)
		_preview.mesh = builder.build_roads(Array(_road_preview), settings.road_width * 1.15, 0.12)
	else:
		_road_preview = PackedInt32Array()
		_preview.mesh = null


## Left click with the road tool. remove = Shift held (bulldoze).
func road_click(remove: bool) -> void:
	if _road_hover < 0:
		return
	_preview_mat.albedo_color = Color(1.0, 0.35, 0.3, 0.75) if remove else Color(1.0, 0.92, 0.6, 0.75)
	if _road_start < 0:
		_road_start = _road_hover
		return
	if not _road_preview.is_empty():
		if remove:
			generator.remove_roads(_road_preview)
		else:
			generator.build_roads(_road_preview)
			road_built.emit()
		_rebuild_roads()
		_props.build(generator, overlay) # clear trees off the new road
		_villagers.rebuild_paths()
		_rebuild_player_paths()
		_grass.build(generator, overlay, _village)
		_reclear_palisades()
	# Keep drawing from where this segment ended.
	_road_start = _road_hover
	_road_preview = PackedInt32Array()
	_preview.mesh = null


func road_cancel() -> void:
	_road_start = -1
	_road_preview = PackedInt32Array()
	if _preview:
		_preview.mesh = null


func road_drawing() -> bool:
	return _road_start >= 0


## A road laid (road graph `edges`, as the road tool lays them): its wood,
## the trees off it, the walkers' ways. Where it crosses a river at one of
## `burned` (LandGenerator.burned_bridges), its bridge stands burned down.
func build_road(edges: PackedInt32Array, burned := PackedVector2Array()) -> void:
	generator.build_roads(edges)
	generator.burned_bridges.append_array(burned)
	_rebuild_roads()
	_props.build(generator, overlay) # clear trees off the new road
	_villagers.rebuild_paths()
	_rebuild_player_paths()
	_grass.build(generator, overlay, _village)
	_reclear_palisades()


## A dense little walled town laid in cell `id` on the made map (CraftTown), as
## add_outpost.
func add_craft_town(id: int, yaw: float) -> Dictionary:
	var op := _village.add_craft_town(id, yaw)
	if op.is_empty():
		return op
	_palisades.add_cells([id], -1, true)
	_palisades.finish_now()
	var area := cell_rect(generator, id).grow(settings.cell_size * Village.OUTPOST_CLEAR)
	overlay.repaint(area, true)
	_props.blocked_cells = _village.cells
	_props.clear_spots = _village.clear_spots
	_props.clear_cell(id, area.grow(settings.cell_size))
	for h: Dictionary in op.town.houses:
		var fp: PackedVector2Array = h.poly
		_grass.clear_where(area, func(q: Vector2) -> bool: return Geometry2D.is_point_in_polygon(q, fp), op.center)
	for b: PlacedBuilding in op.buildings:
		_grass.clear_building(b, area)
	_reclear_palisades()
	_refresh_paths(area)
	return op


## A mercenary camp laid in cell `id` on the made map (MercCamp.lay).
func add_merc_camp(id: int, yaw: float) -> Dictionary:
	var camp := _village.add_merc_camp(id, yaw)
	_palisades.add_cells([id], -1, false)
	_palisades.finish_now()
	var area := cell_rect(generator, id).grow(settings.cell_size * Village.OUTPOST_CLEAR)
	overlay.repaint(area, true)
	_props.blocked_cells = _village.cells
	_props.clear_spots = _village.clear_spots
	_props.clear_cell(id, area.grow(settings.cell_size))
	var r: float = camp.radius
	_grass.clear_where(area, func(q: Vector2) -> bool: return q.distance_to(camp.mid) < r * 0.85, camp.mid)
	_reclear_palisades()
	_refresh_paths(area)
	return camp


## Other folks' place laid on the made map (Village.add_outpost: `kinds` at
## `at`, the camera looking from +Z turned by `view_yaw`): its ground
## painted again (meadow, the trampled yard, the footpath), the trees and
## grass gone off it, the walkers' ways round it - only round it, not over
## the whole map. The outpost ({} if none).
func add_outpost(at: Vector2, kinds: Array, view_yaw := 0.0) -> Dictionary:
	var op := _village.add_outpost(at, kinds, view_yaw)
	if op.is_empty():
		return op
	var area := cell_rect(generator, op.cell).grow(settings.cell_size * Village.OUTPOST_CLEAR)
	overlay.repaint(area, true)
	_props.blocked_cells = _village.cells
	_props.clear_spots = _village.clear_spots
	_props.clear_cell(op.cell, area)
	for b: PlacedBuilding in op.buildings + op.get("ruins", []):
		_grass.clear_building(b, area)
	_refresh_paths(area)
	return op


## A camp in an old ruin laid on the made map (Village.add_camp: at `at`,
## the camera looking from +Z turned by `view_yaw`, `sleepers` sleeping
## there): its ground painted again (the trodden yard and ways out), the
## trees and grass gone off it and its camera side, the walkers' ways round
## it - only round it, not over the whole map. The camp ({} if none).
func add_camp(at: Vector2, view_yaw := 0.0, sleepers := Village.CAMP_SLEEP) -> Dictionary:
	var cp := _village.add_camp(at, view_yaw, sleepers)
	if cp.is_empty():
		return cp
	var r := settings.cell_size * 1.6
	var area := Rect2(at - Vector2.ONE * r, Vector2.ONE * r * 2.0)
	overlay.repaint(area, true)
	_props.blocked_cells = _village.cells
	_props.clear_spots = _village.clear_spots
	_props.clear_cell(cp.cell, area)
	_props.clear_open(at)
	_grass.show_low()
	var walls: Array = cp.walls
	var spots: Array = _village.clear_spots.filter(func(s: Array) -> bool: return area.has_point(s[0]))
	_grass.clear_where(area, func(p: Vector2) -> bool:
		for s: Array in spots:
			if p.distance_to(s[0]) < float(s[1]) * 0.6:
				return true
		for poly: PackedVector2Array in walls:
			if Geometry2D.is_point_in_polygon(p, poly):
				return true
		return false, at)
	_refresh_paths(area)
	return cp


## A bog a story lays on the map once it is made (campaign maps: e.g. round
## a ruin): swamp ground out to about `r` (m) from `at`, firm ground within
## `island` (LandGenerator.bogs) - the ground's look and reeds (the masks
## baked again there), slow going (the walk paths).
func add_bog(at: Vector2, r: float, island := 0.0) -> void:
	generator.bogs.append(Vector4(at.x, at.y, island, r))
	var box := Rect2(at, Vector2.ZERO).grow(r * (1.0 + LandGenerator.BOG_RAGGED) + 1.0)
	overlay.repaint(box, true)
	_refresh_paths(box)


## What the lord would see riding by `points` (map space): FogOfWar's own
## line of sight from each (SIGHT_PLAYER, through the forests as they stand
## now), as a mask over its texels for unseen_near. Empty: no fog of war.
func sight_mask(points: PackedVector2Array) -> PackedByteArray:
	var out := PackedByteArray()
	if _vision == null or _vision._w == 0:
		return out
	out.resize(_vision._w * _vision._h)
	var r := roundi(FogOfWar.SIGHT_PLAYER / FogOfWar.CELL)
	for p in points:
		var c := ((p - _vision.origin) / FogOfWar.CELL).floor()
		for i in _vision._sight(int(c.x), int(c.y), r):
			out[i] = 1
	return out


## Nothing within `r` (m) of `p` is in `mask` (sight_mask): out of sight.
func unseen_near(mask: PackedByteArray, p: Vector2, r: float) -> bool:
	if mask.is_empty():
		return true
	var w := _vision._w
	var h := _vision._h
	var c := Vector2i(((p - _vision.origin) / FogOfWar.CELL).floor())
	var n := ceili(r / FogOfWar.CELL)
	for dz in range(-n, n + 1):
		for dx in range(-n, n + 1):
			var x := c.x + dx
			var z := c.y + dz
			if x < 0 or z < 0 or x >= w or z >= h or dx * dx + dz * dz > n * n:
				continue
			if mask[z * w + x] == 1:
				return false
	return true


## A nest set down by a story at `at` (Nests.add: e.g. round a camp), its
## ground kept clear of trees, bushes and grass as the swamps' nests' is.
func add_nest(at: Vector2) -> Nests.Nest:
	var n := _nests.add(at)
	_clear_nest_ground(at)
	return n


## Nest `n` set down at `at` instead (Nests.move), its guards with it.
func move_nest(n: Nests.Nest, at: Vector2) -> void:
	_nests.move(n, at)
	_monsters.nest_moved(n)
	_clear_nest_ground(at)


func _clear_nest_ground(at: Vector2) -> void:
	_village.clear_spots.append([at, Nests.CLEAR])
	var r := Nests.CLEAR + 1.0
	var area := Rect2(at - Vector2.ONE * r, Vector2.ONE * r * 2.0)
	_props.clear_spots = _village.clear_spots
	_props.clear_where(area, func(p: Vector2) -> bool: return p.distance_to(at) < Nests.CLEAR, at)
	_grass.clear_where(area, func(p: Vector2) -> bool: return p.distance_to(at) < Nests.CLEAR * 0.6, at)
	_refresh_paths(area)


## The burned bridge at `at` (LandGenerator.burned_bridges) is rebuilt: a
## new one is laid there with the roads' wood, and walkers go over it again.
func rebuild_bridge(at: Vector2) -> void:
	var i := -1
	for k in generator.burned_bridges.size():
		if generator.burned_bridges[k].distance_to(at) < LandGenerator.BURNED_R:
			i = k
	if i < 0:
		return
	generator.burned_bridges.remove_at(i)
	_rebuild_roads()
	var r := LandGenerator.BURNED_R + settings.road_width + 1.0
	_refresh_paths(Rect2(at - Vector2.ONE * r, Vector2.ONE * r * 2.0))
	_villagers.rebuild_paths()


## The boards' two ends on the banks (their undersides) of the burned bridge
## at `at`, [] if none stands there.
func burned_span(at: Vector2) -> PackedVector3Array:
	for s in _boards.burned_spans if _boards else []:
		var m: Vector3 = (s[0] + s[1]) * 0.5
		if Vector2(m.x, m.z).distance_to(at) < LandGenerator.BURNED_R:
			return s
	return PackedVector3Array()


## The burned bridges' charred remains shown, or cleared away (BridgeSite: a
## new one is going up there).
func burned_down(shown: bool) -> void:
	if _boards and _boards.burned_gone == shown:
		_boards.burned_gone = not shown
		_boards.rebuild(generator)


## Built roads are painted into the ground (a slim worn track, see
## terrain_color.gdshaderinc) from a distance mask; the grass base matches.
## The same mask makes walking on them faster (VegetationMasks.walk_factor).
## Where they cross swamp or a river, wood is laid on them (RoadBoards).
func _rebuild_roads() -> void:
	if _boards == null:
		_boards = RoadBoards.new()
		_boards.name = "RoadBoards"
		add_child(_boards)
	_boards.rebuild(generator)
	if _palisades:
		_palisades.relayout() # (a gate where a road now crosses the wall)
	var img := TerrainBuilder.new(generator).build_road_mask(generator.roads.keys(),
		overlay.biome_origin, overlay.biome_size)
	overlay.set_roads(img.get_data(), img.get_width(), TerrainBuilder.ROAD_RANGE,
		settings.road_width * 0.5)
	var lines: Array[PackedVector2Array] = []
	for e: int in generator.roads:
		lines.append(generator.road_edge_line[e])
	_vision.set_roads(lines)
	var mask := ImageTexture.create_from_image(img)
	for m: ShaderMaterial in [_terrain_mat, _grass.material]:
		m.set_shader_parameter("road_mask", mask)
		m.set_shader_parameter("road_range", TerrainBuilder.ROAD_RANGE)
		m.set_shader_parameter("road_half", TerrainBuilder.ROAD_TRACK_HALF)


## Sun shafts at forest edges: big fans of soft rays toward the sun (they
## turn to face the camera, see light_shaft.gdshader). Aimed and faded by
## set_sun.
func _build_shafts() -> void:
	if _shafts == null:
		_shafts = Node3D.new()
		_shafts.name = "LightShafts"
		add_child(_shafts)
		_shaft_mat = ShaderMaterial.new()
		_shaft_mat.shader = preload("res://shaders/light_shaft.gdshader")
	for c in _shafts.get_children():
		c.queue_free()
	var rng := RandomNumberGenerator.new()
	rng.seed = settings.world_seed + 313
	var r := extent() * 0.9
	var n := 0
	for _t in 3000:
		if n >= 10:
			break
		var p := Vector2(rng.randf_range(-r, r), rng.randf_range(-r, r))
		var f := overlay.sample_biome(p).r
		if f < 0.35 or f > 0.7:
			continue # forest edges only
		var q := MeshInstance3D.new()
		q.mesh = _shaft_mesh(rng, rng.randf_range(29.0, 48.0), rng.randf_range(77.0, 110.0))
		q.material_override = _shaft_mat
		q.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		q.set_instance_shader_parameter("seed", rng.randf() * 100.0)
		q.position = Vector3(p.x, generator.surface_at(p), p.y)
		# The rays are placed in the shader (toward the sun): generous bounds.
		q.custom_aabb = AABB(Vector3(-120, -10, -120), Vector3(240, 120, 240))
		_shafts.add_child(q)
		n += 1


## One shaft: a fan of 5-8 soft rays of different width and length.
## VERTEX.x = position across the fan, VERTEX.y = distance up the ray (the
## shader turns the fan toward the camera around the sun direction). UV.x
## runs ground -> top, UV.y across the ray; COLOR.r = per-ray random.
static func _shaft_mesh(rng: RandomNumberGenerator, width: float, length: float) -> ArrayMesh:
	var v := PackedVector3Array()
	var uv := PackedVector2Array()
	var col := PackedColorArray()
	var idx := PackedInt32Array()
	for k in rng.randi_range(5, 8):
		var x := rng.randf_range(-0.5, 0.5) * width
		var w := rng.randf_range(5.4, 18.0)
		var l := length * rng.randf_range(0.6, 1.0)
		var top := w * 1.4 # light spreads a little toward the sky
		var base := v.size()
		# Starts a little below the ground (the foot is hidden in it).
		v.append_array([Vector3(x - w * 0.5, -2.4, 0), Vector3(x + w * 0.5, -2.4, 0),
			Vector3(x + top * 0.5, l, 0), Vector3(x - top * 0.5, l, 0)])
		uv.append_array([Vector2(0, 0), Vector2(0, 1), Vector2(1, 1), Vector2(1, 0)])
		var c := Color(rng.randf(), 0, 0)
		col.append_array([c, c, c, c])
		idx.append_array([base, base + 1, base + 2, base, base + 2, base + 3])
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = v
	arr[Mesh.ARRAY_TEX_UV] = uv
	arr[Mesh.ARRAY_COLOR] = col
	arr[Mesh.ARRAY_INDEX] = idx
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	return m


## The settings' season (SeasonLook): how much snow lies (0..1), and whether
## the broadleaves stand bare. Looks only.
func season_changed(snow: float, bare: bool) -> void:
	snow_tracks.snow = snow
	_props.bare_trees = bare


## Day cycle: aim the shafts along the sun and fade them with low sun.
func set_sun(dir_to_sun: Vector3, amount: float) -> void:
	if _terrain_mat and settings.map_type == LandSettings.MapType.ROCKY_HIGHLANDS:
		_terrain_mat.set_shader_parameter("cliff_sun_dir", dir_to_sun)
	if _shafts == null:
		return
	_shaft_mat.set_shader_parameter("amount", amount)
	_shaft_amount = amount
	_shafts.visible = shafts_shown and amount > 0.01
	if _shafts.visible:
		_shaft_mat.set_shader_parameter("sun_dir", dir_to_sun.normalized())


## Shaft zoom fade: 0 fully zoomed in (shafts gone) .. 1 overview (full).
func set_shaft_zoom(fraction: float) -> void:
	if _shaft_mat:
		_shaft_mat.set_shader_parameter("zoom", fraction)


## Sun shaft amount (0..1) at this time of day (0..1), from shaft_amount_curve.
func shaft_amount_at(time_of_day: float) -> float:
	if shaft_amount_curve == null:
		return 1.0
	return clampf(shaft_amount_curve.sample(fposmod(time_of_day, 1.0)), 0.0, 1.0)
