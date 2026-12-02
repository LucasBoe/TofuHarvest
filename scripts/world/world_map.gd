@tool
class_name WorldMap
extends Node3D
## The world in the scene: terrain with the soft grid overlay (revealed around
## the cursor), rivers and ponds, vegetation, player-built roads, drifting mist,
## picking and the road tool.

signal generated(stats: Dictionary)
signal hovered_cell_changed(cell: WorldCell)
signal selected_cell_changed(cell: WorldCell)
signal road_tool_changed(active: bool)
signal road_built
signal hovered_building_changed(building: WorldBuilding)
signal selected_building_changed(building: WorldBuilding)

const TERRAIN_SHADER := preload("res://shaders/terrain.gdshader")
const MIST_SHADER := preload("res://shaders/mist.gdshader")
const WATER_SHADER := preload("res://shaders/water.gdshader")
const PROPS_SHADER := preload("res://shaders/props.gdshader")

@export var settings: WorldGenSettings
@export_tool_button("Regenerate", "Reload") var regenerate_action := regenerate
@export_tool_button("Random Seed", "RandomNumberGenerator") var random_seed_action := randomize_seed

var generator := WorldGenerator.new()
var overlay := WorldOverlay.new()
var cells: Array[WorldCell] = []
var stats: Dictionary = {}
var hovered: WorldCell
var selected: WorldCell
## Buildings are their own selectable objects (standing in a cell).
var hovered_building: WorldBuilding
var selected_building: WorldBuilding

## Road tool: click a grid point to start, click again to build along the
## cell borders. Shift + click removes instead. Right click / Esc cancels.
var road_tool := false
var _road_start := -1
var _road_hover := -1
var _road_preview := PackedInt32Array()

var _terrain: MeshInstance3D
var _water: MeshInstance3D
var _mist: Node3D
var _roads: MeshInstance3D
var _preview: MeshInstance3D
var _marker: MeshInstance3D
var _props: WorldProps
var _grass: WorldGrass
var _village: WorldVillage
var _fire: WorldFire
var _villagers: WorldVillagers
## The settlement's resource stock (reset on every new map).
var economy := WorldEconomy.new()
## Paths for the player (whole playable map; water, forest, buildings blocked).
var player_paths := WorldPaths.new()
var _night := 0.0
var _heat: WorldHeat
## H toggles the heat overlay emphasis.
var heat_overlay := false
var _mist_mat: ShaderMaterial
var _shaft_mat: ShaderMaterial
var _shafts: Node3D
var _grid: WorldGridOverlay
var _terrain_mat: ShaderMaterial
var _preview_mat: StandardMaterial3D


func _ready() -> void:
	if settings == null:
		settings = WorldGenSettings.new()
	_ensure_nodes()
	regenerate()


func randomize_seed() -> void:
	settings.world_seed = randi() % 1000000
	regenerate()


func regenerate() -> void:
	if settings == null:
		settings = WorldGenSettings.new()
	_ensure_nodes()
	var t0 := Time.get_ticks_usec()
	cells = generator.generate(settings)
	# Starting settlement: decides cell types / terrain before the vegetation bake.
	_village.plan(generator)
	var t1 := Time.get_ticks_usec()
	var builder := WorldTerrainBuilder.new(generator)
	_terrain.mesh = builder.build_terrain()
	_water.mesh = builder.build_water()
	overlay.build(generator)
	_apply_terrain_uniforms()
	_grid.build(generator)
	# The village picks the central (hearth) cell; fire and heat need it.
	_village.build(generator)
	_terrain_mat.set_shader_parameter("holes", _village.terrain_holes())
	economy.reset()
	_villagers.build(generator, _village, economy, overlay)
	_fire.build(generator, _village.hearth_cell, _village.fire_pos)
	_heat.build(generator, _village.hearth_cell)
	if _village.hearth_cell >= 0:
		# The fire is selectable like a building.
		var k := settings.cell_size / 9.8
		_village.buildings.append(WorldBuilding.new("fire", _village.hearth_cell, _fire,
			AABB(Vector3(-1.6, -0.3, -1.6) * k, Vector3(3.2 * k, 2.6, 3.2 * k)),
			WorldVillage._circle(_village.fire_pos, 1.7 * k)))
	_props.blocked_cells = _village.cells
	_props.clear_spots = _village.clear_spots
	_props.build(generator, overlay)
	_grass.build(generator, overlay, _village)
	_rebuild_player_paths()
	if _village.hearth_cell >= 0:
		_village.spawn_pos = player_paths.walkable_position(_village.spawn_pos)
	_rebuild_roads()
	_build_mist()
	_build_shafts()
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


## Level of detail for the vegetation, from the current view.
func update_prop_lod(center: Vector2, radius: float, zoom: float) -> void:
	_props.update_lod(center, radius, zoom)
	_grass.update_lod(center, radius, zoom)


## Debug: tree look (WorldProps.TreeMode: cards / stylized / simple / models).
func set_tree_mode(mode: int) -> void:
	_props.tree_mode = mode
	_props.build(generator, overlay)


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


## The workers (time of day is fed in from the day / night cycle).
func villagers() -> WorldVillagers:
	return _villagers


## Shared material of all grass clusters (tweak its shader parameters live).
func grass_material() -> ShaderMaterial:
	return _grass.material


## The cell grid data (outlines, cursor / hover / selection state).
func grid_overlay() -> WorldGridOverlay:
	return _grid


## From the day/night cycle: overall light level (mist brightness) and how
## deep into the night it is (fire strength).
func is_night() -> bool:
	return _night > 0.5


## `firelight` (0..1): how strongly the fire glows - leads `night` at dusk
## and trails it at dawn.
func set_light_level(level: float, night: float, firelight: float = -1.0) -> void:
	_night = night
	if firelight < 0.0:
		firelight = night
	if _mist_mat:
		_mist_mat.set_shader_parameter("light", level)
	if _fire:
		_fire.night = firelight
	BuildingGen.material().set_shader_parameter("glow", firelight)
	if _heat:
		_heat.night = firelight


func set_heat_overlay(on: bool) -> void:
	heat_overlay = on
	_update_heat_emphasis()


## Heat zones stand out while toggled on, or while the fire cell is hovered
## or selected.
func _update_heat_emphasis() -> void:
	if _heat == null:
		return
	var hearth := _village.hearth_cell
	_heat.emphasis = heat_overlay or (hovered != null and hovered.id == hearth) \
		or (selected != null and selected.id == hearth)


## Heat data around the fire (levels per cell, heat field for HeatShade).
func heat() -> WorldHeat:
	return _heat


## World position of the central fire.
func fire_position() -> Vector3:
	return _fire.global_position


func village() -> WorldVillage:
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


func _apply_terrain_uniforms() -> void:
	# The grass computes the same ground color at its base: same uniforms.
	for m: ShaderMaterial in [_terrain_mat, _grass.material]:
		m.set_shader_parameter("biome", overlay.biome_texture)
		m.set_shader_parameter("biome_origin", overlay.biome_origin)
		m.set_shader_parameter("biome_size", overlay.biome_size)
		m.set_shader_parameter("biome2", overlay.biome2_texture)
		m.set_shader_parameter("fbm_tex", FbmTexture.texture())
		m.set_shader_parameter("water_level", settings.water_level)
		m.set_shader_parameter("height_lo", settings.water_level)
		m.set_shader_parameter("height_hi", settings.water_level + settings.terrain_amplitude * 2.0 + settings.basin_lift)


func _ensure_nodes() -> void:
	if _terrain:
		return
	_terrain = MeshInstance3D.new()
	_terrain.name = "Terrain"
	_terrain_mat = ShaderMaterial.new()
	_terrain_mat.shader = TERRAIN_SHADER
	_terrain.material_override = _terrain_mat
	add_child(_terrain)

	_water = MeshInstance3D.new()
	_water.name = "Water"
	var wmat := ShaderMaterial.new()
	wmat.shader = WATER_SHADER
	_water.material_override = wmat
	_water.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_water)

	_mist = Node3D.new()
	_mist.name = "Mist"
	add_child(_mist)

	_roads = MeshInstance3D.new()
	_roads.name = "Roads"
	var rmat := ShaderMaterial.new()
	rmat.shader = PROPS_SHADER
	rmat.set_shader_parameter("albedo", Color(0.50, 0.37, 0.21))
	_roads.material_override = rmat
	_roads.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_roads)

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

	_props = WorldProps.new()
	_props.name = "Props"
	add_child(_props)
	_grass = WorldGrass.new()
	_grass.name = "Grass"
	add_child(_grass)

	_village = WorldVillage.new()
	_village.name = "Village"
	add_child(_village)

	_villagers = WorldVillagers.new()
	_villagers.name = "Villagers"
	add_child(_villagers)

	_fire = WorldFire.new()
	_fire.name = "Fire"
	add_child(_fire)

	_heat = WorldHeat.new()
	_heat.name = "Heat"
	add_child(_heat)

	_grid = WorldGridOverlay.new()
	_grid.name = "Grid"
	add_child(_grid)


# ---------------------------------------------------------------------------
# Picking
# ---------------------------------------------------------------------------

## Ray (world space) -> playable cell or null.
func pick(origin: Vector3, dir: Vector3) -> WorldCell:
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


func set_hovered(c: WorldCell) -> void:
	if c == hovered:
		return
	hovered = c
	_grid.set_hovered(c)
	_update_heat_emphasis()
	hovered_cell_changed.emit(c)


func set_selected(c: WorldCell) -> void:
	if selected_building and (c == null or c.id != selected_building.cell_id):
		set_selected_building(null)
	selected = c
	_grid.set_selected(c)
	_update_heat_emphasis()
	selected_cell_changed.emit(c)


## Ray (world space) -> nearest building it hits, or null.
func pick_building(origin: Vector3, dir: Vector3) -> WorldBuilding:
	var best: WorldBuilding = null
	var best_d := INF
	for b in _village.buildings:
		var d := b.ray_distance(origin, dir)
		if d >= 0.0 and d < best_d:
			best_d = d
			best = b
	return best


func set_hovered_building(b: WorldBuilding) -> void:
	if b == hovered_building:
		return
	hovered_building = b
	hovered_building_changed.emit(b)


## Selects a building (and the cell it stands in), or clears it.
func set_selected_building(b: WorldBuilding) -> void:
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
	var builder := WorldTerrainBuilder.new(generator)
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


func _rebuild_roads() -> void:
	_roads.mesh = WorldTerrainBuilder.new(generator).build_roads(generator.roads.keys(), settings.road_width)


## Sun shafts at forest edges: quads along the sun ray, re-aimed by set_sun.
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
		q.mesh = _shaft_quad(rng.randf_range(5.0, 9.0), rng.randf_range(16.0, 24.0))
		q.material_override = _shaft_mat
		q.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		q.set_instance_shader_parameter("seed", rng.randf() * 100.0)
		q.position = Vector3(p.x, generator.surface_at(p), p.y)
		q.custom_aabb = AABB(Vector3(-30, -5, -30), Vector3(60, 40, 60))
		_shafts.add_child(q)
		n += 1


## Unit shaft: along local +Y (aimed at the sun by the node's basis), width
## along X. UV.x runs ground -> sky, UV.y across.
static func _shaft_quad(width: float, length: float) -> ArrayMesh:
	var v := PackedVector3Array([Vector3(-width * 0.5, 0, 0), Vector3(width * 0.5, 0, 0),
		Vector3(width * 0.5, length, 0), Vector3(-width * 0.5, length, 0)])
	var uv := PackedVector2Array([Vector2(0, 0), Vector2(0, 1), Vector2(1, 1), Vector2(1, 0)])
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = v
	arr[Mesh.ARRAY_TEX_UV] = uv
	arr[Mesh.ARRAY_INDEX] = PackedInt32Array([0, 1, 2, 0, 2, 3])
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	return m


## Day cycle: aim the shafts along the sun and fade them with low sun.
func set_sun(dir_to_sun: Vector3, amount: float) -> void:
	if _shafts == null:
		return
	_shaft_mat.set_shader_parameter("amount", amount)
	_shafts.visible = amount > 0.01
	if not _shafts.visible:
		return
	var up := dir_to_sun.normalized()
	# Lie flat-ish across the view: width axis horizontal, facing up.
	var side := up.cross(Vector3.UP)
	side = Vector3.RIGHT if side.length_squared() < 1e-4 else side.normalized()
	var nrm := side.cross(up).normalized()
	var basis := Basis(side, up, nrm)
	for q: Node3D in _shafts.get_children():
		q.basis = basis


## Soft mist wisps drifting low over the land.
func _build_mist() -> void:
	for c in _mist.get_children():
		c.queue_free()
	var rng := RandomNumberGenerator.new()
	rng.seed = settings.world_seed + 77
	var r := extent() * 1.3
	var mat := ShaderMaterial.new()
	mat.shader = MIST_SHADER
	_mist_mat = mat
	for i in 16:
		var p := Vector2(rng.randf_range(-1, 1), rng.randf_range(-1, 1)) * r
		var q := MeshInstance3D.new()
		var quad := QuadMesh.new()
		var w := rng.randf_range(38.0, 75.0) * settings.cell_size / 6.0
		quad.size = Vector2(w, w * 0.45)
		q.mesh = quad
		q.material_override = mat
		q.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		q.set_instance_shader_parameter("seed", rng.randf() * 100.0)
		# High enough that the big billboard does not cut into the hills.
		q.position = Vector3(p.x, generator.surface_at(p) + w * 0.28 + rng.randf_range(2.0, 6.0), p.y)
		_mist.add_child(q)
	# Low ground mist hanging in the forest edges and over the swamps.
	var placed := 0
	for _t in 3000:
		if placed >= 34:
			break
		var p := Vector2(rng.randf_range(-1, 1), rng.randf_range(-1, 1)) * extent() * 0.95
		var f := overlay.sample_biome(p).r
		var swamp := overlay.sample_biome2(p).g > 0.5
		if not swamp and (f < 0.25 or f > 0.75):
			continue
		var q := MeshInstance3D.new()
		var quad := QuadMesh.new()
		var w := rng.randf_range(7.0, 14.0) * settings.cell_size / 6.0
		quad.size = Vector2(w, w * 0.3)
		q.mesh = quad
		q.material_override = mat
		q.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		q.set_instance_shader_parameter("seed", rng.randf() * 100.0)
		q.position = Vector3(p.x, generator.surface_at(p) + w * 0.1 + 0.4, p.y)
		_mist.add_child(q)
		placed += 1
