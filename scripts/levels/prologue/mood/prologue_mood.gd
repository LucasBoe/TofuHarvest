class_name PrologueMood
extends Node3D
## The prologue's mood beyond the sun and the sky (prologue.gd blends
## those, and calls apply() each frame with the library's and the balcony's
## weights):
##   - candle and fire light on the stone and floors (level_mood's glow:
##     no real lights, no draws) from the reading desks' candles and the
##     braziers that have no light of their own;
##   - the murk the floors below the player sink into (deep in the library,
##     the lowland below the court, the drop under the balcony);
##   - the evening light breaking in through the library's north windows:
##     beams down to the floors, the windows' shapes bright where they land,
##     dust drifting in it;
##   - embers rising over the balcony from the burning city;
##   - leaves falling in the court and the garden;
##   - as the story grows ominous (prologue.gd's `ominous`) the library and
##     the terrace darken and chill: the candles gutter, the window light
##     reddens.
## Everything is built at run time (nothing saved in the scene).

## Windows the evening light falls in through (the library's north wall).
@export var shaft_windows: Array[NodePath] = []
## The way that light travels (the low sun behind the city).
@export var light_travel := Vector3(-0.35, -0.5, 0.79)
## The garden's low sun: the way its light travels (prologue.gd turns the
## sun to it in the garden; outdoor LightShafts' rays go along it), their
## color and strength.
@export var sun_travel := Vector3(-0.5, -0.55, 0.67)
@export var sun_ray_color := Color(1.0, 0.6, 0.26)
@export var sun_ray_strength := 0.5
## The court's fires (braziers and torches straight under Court) light
## their surroundings this much more than others, and this much farther:
## pools of firelight on the flags and walls.
@export var court_fire := 1.9
@export var court_fire_reach := 1.35
## How far a beam reaches at the most (it ends where it lands on a floor).
@export var shaft_length := 30.0
@export var shaft_color := Color(1.0, 0.45, 0.1)
@export var shaft_strength := 0.8
## The windows' shapes where the light lands.
@export var patch_strength := 0.8
## Where the balcony's embers rise from, and the court's leaves fall (world).
@export var embers_box := AABB(Vector3(-14, 10, -73), Vector3(28, 6, 5))
@export var leaves_box := AABB(Vector3(-11, 17, -12), Vector3(53, 6, 22))

## Glows further than this from the middle of the view are left out (the
## shaders take MOOD_GLOWS).
const GLOW_REACH := 30.0
const GLOW_MAX := 48
## How often the glows in view are picked again (seconds; and on moving).
const GLOW_REFRESH := 0.25
const CANDLE := Color(1.0, 0.62, 0.3)
const CANDLE_STRENGTH := 1.15
const CANDLE_REACH := 2.6
const FIRE_STRENGTH := 1.4
## The murk per area: its color, how dark at the most, over how many metres
## below the player's floor.
const MURK_COURT := {"color": Color(0.025, 0.03, 0.06), "max": 0.5, "depth": 9.0}
## The library's is fixed, not the player's: from just under the upper
## floor (the bridges, the north walkway, the tower's top - world y 16.9)
## down, whoever stands where - upper floor bright, lower floors dark.
const MURK_LIBRARY := {"color": Color(0.1, 0.065, 0.025), "max": 0.42, "depth": 11.0}
const LIBRARY_MURK_TOP := 16.2
## And the upper floor lit up (the light comes in high): from LIFT_FROM
## (world y) to all of LIBRARY_LIFT a LIFT_SPAN higher (added to the glow),
## less again from LIFT_TOP up (the walls' tops, the roof stay dark); only
## in the library's hall (world x, z - not the terrace beyond its north wall,
## level with the upper floor).
const LIBRARY_LIFT := Color(0.8, 0.46, 0.13)
const LIBRARY_LIFT_FROM := 13.4
const LIBRARY_LIFT_SPAN := 3.2
const LIBRARY_LIFT_TOP := 18.0
const LIBRARY_LIFT_AREA := Rect2(-21.0, -57.2, 35.0, 47.0)
const MURK_BALCONY := {"color": Color(0.05, 0.02, 0.06), "max": 0.6, "depth": 14.0}
## The library's murk once the story has grown ominous (it goes toward it).
const MURK_OMINOUS := {"color": Color(0.03, 0.035, 0.06), "max": 0.3, "depth": 15.0}
## Ominous: the candles this strong (and guttering), the window light this
## color and strong.
const OMINOUS_GLOW := 0.75
const OMINOUS_SHAFT := Color(0.95, 0.3, 0.22)
const OMINOUS_SHAFT_STRENGTH := 0.75
## The light where it lands: a grid of rays this fine (m), cells across a
## step or a drop (more than this, m) left out, lifted this far off the
## floor.
const PATCH_CELL := 0.35
const PATCH_STEP := 0.25
const PATCH_LIFT := 0.03
## A shaft's pool over its floor (over a dais the ground doesn't know of).
const POOL_LIFT := 0.2
## The rays through a window: about one per this much glass (m², 2 to 6),
## this wide (of the window's width), and one broad faint one through all of
## it (this share).
const RAY_GLASS := 0.42
const RAY_MAX := 20
const RAY_WIDTH := Vector2(0.24, 0.7)
const RAY_BROAD := 0.4
## The dusty air round each window's light: one wide, faint ray (this many
## times the window's width, this share).
const RAY_HAZE := 2.6
const RAY_HAZE_SHARE := 0.3
## In the library the windows' glass glows this strong, this color (it
## blooms); their light lights the stone round each window and round where
## it lands (glows: this far, this strong).
const LIBRARY_GLASS := 1.2
const LIBRARY_GLASS_COLOR := Color(1.0, 0.56, 0.16)
## Where the stone gets crisp edges and a calm plane (world x, z; from world
## y up): the terrace over the burning city.
const TERRACE_EDGES := Rect2(-10.6, -72.2, 21.2, 14.4)
const TERRACE_EDGES_FROM := 14.0
const WINDOW_GLOW_REACH := 3.6
const LANDING_GLOW_REACH := 5.0
const WINDOW_GLOW := 1.1
## Dust in the light: motes per window.
const DUST_PER_WINDOW := 110
## The way through the library the evening light picks out (where the
## player goes: the octagon's landing, the upper bridge north, its runner
## to the door): glows along it, this far, this strong (world, the floor's
## height plus a little).
const PATH_LIGHT: Array[Vector3] = [
	Vector3(0, 17.7, -38.5), Vector3(0, 17.7, -42.0), Vector3(0, 17.7, -45.5),
	Vector3(0, 17.7, -49.0), Vector3(0, 17.7, -52.5), Vector3(0, 17.7, -56.0),
]
const PATH_LIGHT_REACH := 3.6
const PATH_LIGHT_STRENGTH := 2.0
## The murk starts this far below the player's feet, and follows him at
## this rate (per second) - down a stair it slides, it doesn't jump.
const MURK_BELOW := 0.6
const MURK_FOLLOW := 3.0

var library := 0.0
var balcony := 0.0
## How ominous the story has grown (0..1): the library and the terrace follow.
var ominous := 0.0

var _level: Level
var _materials: Array[ShaderMaterial] = []
var _glows: Array[Vector4] = []   # xyz, reach
var _glow_cols: Array[Color] = [] # color * strength
var _glow_t := 0.0
var _glow_at := Vector3(INF, INF, INF)
var _murk_top := 0.0
var _shaft_mat: ShaderMaterial
var _shafts: MeshInstance3D
var _patch_mat: ShaderMaterial
var _patches: MeshInstance3D
var _pool_mat: ShaderMaterial
var _pools: MeshInstance3D
var _sun_mat: ShaderMaterial
var _sun_rays: MeshInstance3D
var _sun_dust: CPUParticles3D
var garden := 0.0
var _glass_base := 0.9
var _glass_color := Color(1.0, 0.66, 0.28)
var _dust: CPUParticles3D
var _embers: CPUParticles3D
var _leaves: CPUParticles3D


func _ready() -> void:
	_level = get_parent() as Level
	if _level == null:
		return
	# After the props have built their meshes (candles).
	_setup.call_deferred()


func _setup() -> void:
	_materials.append(LevelMaterials.stone())
	for n in _descendants(_level):
		if n is PavedFloor and (n as MeshInstance3D).material_override is ShaderMaterial:
			_materials.append((n as MeshInstance3D).material_override)
		elif n is ReadingDesks:
			_add_candles(n)
		elif n is Brazier and (n as Brazier).light_energy <= 0.0:
			var b := n as Brazier
			var court := b.get_parent() == _level.get_node_or_null("Court")
			var c := b.fire_color * FIRE_STRENGTH * (court_fire if court else 1.0) * b.glow
			var reach := (3.4 + b.bowl_radius * 3.0) * (court_fire_reach if court else 1.0) * lerpf(1.0, b.glow, 0.4)
			_add_glow(b.global_position + Vector3.UP * (b._fire_y() + 0.2), reach, c)
			if b.lift > 0.0:
				_add_glow(b.global_position + Vector3.UP * (b._fire_y() + 0.2 + b.lift), reach * 0.9, c * 0.55)
	var stone := LevelMaterials.stone()
	# The terrace: crisp arrises and rims, a calm deck between.
	stone.set_shader_parameter("edge_area", Vector4(TERRACE_EDGES.position.x, TERRACE_EDGES.position.y,
		TERRACE_EDGES.end.x, TERRACE_EDGES.end.y))
	stone.set_shader_parameter("edge_from", TERRACE_EDGES_FROM)
	stone.set_shader_parameter("edge_amount", 1.0)
	var gs: Variant = stone.get_shader_parameter("glass_strength")
	var gc: Variant = stone.get_shader_parameter("glass_glow")
	if gs != null:
		_glass_base = gs
	if gc != null:
		_glass_color = gc
	_build_shafts()
	for p in PATH_LIGHT:
		_add_glow(p, PATH_LIGHT_REACH, shaft_color * PATH_LIGHT_STRENGTH)
	var pts := _shaft_points()
	_dust = _particles("Dust", pts.size(), 7.0, _dust_mesh(), pts)
	_dust.direction = Vector3.UP
	_dust.spread = 180.0
	_dust.gravity = Vector3(0, -0.015, 0)
	_dust.initial_velocity_min = 0.03
	_dust.initial_velocity_max = 0.12
	_dust.color_ramp = CentralFire._ramp([[0.0, Color(1, 0.8, 0.55, 0.0)], [0.3, Color(1, 0.84, 0.6, 0.85)],
		[0.7, Color(1, 0.72, 0.45, 0.6)], [1.0, Color(1, 0.7, 0.4, 0.0)]])
	var sun_pts := _sun_points()
	if not sun_pts.is_empty():
		_sun_dust = _particles("SunDust", sun_pts.size(), 7.0, _dust_mesh(), sun_pts)
		_sun_dust.direction = Vector3.UP
		_sun_dust.spread = 180.0
		_sun_dust.gravity = Vector3(0, -0.015, 0)
		_sun_dust.initial_velocity_min = 0.03
		_sun_dust.initial_velocity_max = 0.12
		_sun_dust.color_ramp = _dust.color_ramp
	_embers = _particles("Embers", 110, 6.0, _ember_mesh(), PackedVector3Array())
	_embers.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	_embers.position = embers_box.get_center()
	_embers.emission_box_extents = embers_box.size * 0.5
	_embers.direction = Vector3.UP
	_embers.spread = 25.0
	_embers.gravity = Vector3(-0.25, 0.2, 0.55)
	_embers.initial_velocity_min = 0.7
	_embers.initial_velocity_max = 1.6
	_embers.scale_amount_min = 1.0
	_embers.scale_amount_max = 2.0
	_embers.color_ramp = CentralFire._ramp([[0.0, Color(1.0, 0.85, 0.45, 0.0)], [0.1, Color(1.0, 0.75, 0.35, 1.0)],
		[0.6, Color(1.0, 0.42, 0.1, 0.9)], [1.0, Color(0.55, 0.08, 0.02, 0.0)]])
	_leaves = _particles("Leaves", 80, 9.0, _leaf_mesh(), PackedVector3Array())
	_leaves.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	_leaves.position = leaves_box.get_center()
	_leaves.emission_box_extents = leaves_box.size * 0.5
	_leaves.direction = Vector3(1, -0.2, 0.3)
	_leaves.spread = 40.0
	_leaves.gravity = Vector3(0.25, -0.55, 0.15)
	_leaves.initial_velocity_min = 0.2
	_leaves.initial_velocity_max = 0.6
	_leaves.angle_min = -180.0
	_leaves.angle_max = 180.0
	_leaves.angular_velocity_min = -120.0
	_leaves.angular_velocity_max = 120.0
	var leaf_cols := Gradient.new()
	leaf_cols.interpolation_mode = Gradient.GRADIENT_INTERPOLATE_CONSTANT
	leaf_cols.offsets = PackedFloat32Array([0.0, 0.35, 0.6, 0.85])
	leaf_cols.colors = PackedColorArray([Color(0.62, 0.27, 0.09), Color(0.47, 0.15, 0.07),
		Color(0.7, 0.42, 0.14), Color(0.3, 0.1, 0.06)])
	_leaves.color_initial_ramp = leaf_cols
	_leaves.color_ramp = CentralFire._ramp([[0.0, Color(1, 1, 1, 0)], [0.08, Color(1, 1, 1, 1)],
		[0.9, Color(1, 1, 1, 1)], [1.0, Color(1, 1, 1, 0)]])
	if is_instance_valid(_level.player):
		_murk_top = _level.player.global_position.y - MURK_BELOW


## The library's and the balcony's weights (0..1, eased by prologue.gd)
## and how ominous the story has grown.
func apply(p_library: float, p_balcony: float, delta: float, p_ominous := 0.0, p_garden := 0.0) -> void:
	library = p_library
	garden = p_garden
	balcony = p_balcony
	ominous = p_ominous
	if _shaft_mat == null:
		return
	var court := (1.0 - library) * (1.0 - balcony)
	# Ominous only up the library and on the terrace (it never goes back).
	var o := ominous * maxf(library, balcony)
	var dim := library * lerpf(1.0, OMINOUS_SHAFT_STRENGTH, o)
	var light := shaft_color.lerp(OMINOUS_SHAFT, o)
	_shaft_mat.set_shader_parameter("strength", shaft_strength * dim)
	_shaft_mat.set_shader_parameter("color", light)
	_patch_mat.set_shader_parameter("strength", patch_strength * dim)
	_patch_mat.set_shader_parameter("color", light)
	_pool_mat.set_shader_parameter("strength", patch_strength * dim)
	_pool_mat.set_shader_parameter("color", light)
	_pools.visible = library > 0.01
	_sun_mat.set_shader_parameter("strength", sun_ray_strength * garden)
	_sun_rays.visible = garden > 0.01
	if _sun_dust:
		_sun_dust.visible = garden > 0.01
	_shafts.visible = library > 0.01
	_patches.visible = library > 0.01
	var stone := LevelMaterials.stone()
	stone.set_shader_parameter("glass_strength", lerpf(_glass_base, LIBRARY_GLASS, dim))
	stone.set_shader_parameter("glass_glow", _glass_color.lerp(LIBRARY_GLASS_COLOR.lerp(OMINOUS_SHAFT, o), library))
	_dust.visible = library > 0.01
	_embers.visible = balcony > 0.01
	_leaves.visible = court > 0.01
	# The murk: below the player's floor, eased as he climbs or goes down.
	if is_instance_valid(_level.player):
		var goal := _level.player.global_position.y - MURK_BELOW
		_murk_top = lerpf(_murk_top, goal, 1.0 - exp(-MURK_FOLLOW * delta))
	var lib_col: Color = (MURK_LIBRARY.color as Color).lerp(MURK_OMINOUS.color, ominous)
	var lib_max := lerpf(MURK_LIBRARY.max, MURK_OMINOUS.max, ominous)
	var lib_depth := lerpf(MURK_LIBRARY.depth, MURK_OMINOUS.depth, ominous)
	var col: Color = (MURK_COURT.color as Color).lerp(lib_col, library).lerp(MURK_BALCONY.color, balcony)
	var most := lerpf(lerpf(MURK_COURT.max, lib_max, library), MURK_BALCONY.max, balcony)
	var depth := lerpf(lerpf(MURK_COURT.depth, lib_depth, library), MURK_BALCONY.depth, balcony)
	var top := lerpf(_murk_top, LIBRARY_MURK_TOP, library)
	var lift := LIBRARY_LIFT.lerp(OMINOUS_SHAFT * LIBRARY_LIFT.v, o) * dim
	for m in _materials:
		m.set_shader_parameter("murk_top", top)
		m.set_shader_parameter("lift_from", LIBRARY_LIFT_FROM)
		m.set_shader_parameter("lift_span", LIBRARY_LIFT_SPAN)
		m.set_shader_parameter("lift_top", LIBRARY_LIFT_TOP)
		m.set_shader_parameter("lift_area", Vector4(LIBRARY_LIFT_AREA.position.x, LIBRARY_LIFT_AREA.position.y,
			LIBRARY_LIFT_AREA.end.x, LIBRARY_LIFT_AREA.end.y))
		m.set_shader_parameter("lift_color", Vector3(lift.r, lift.g, lift.b))
		m.set_shader_parameter("murk_max", most)
		m.set_shader_parameter("murk_depth", depth)
		m.set_shader_parameter("murk_color", col)
		m.set_shader_parameter("glow_gain", lerpf(1.0, OMINOUS_GLOW, o))
		m.set_shader_parameter("glow_gutter", o)
	_glow_t -= delta
	var at := _level.rig.global_position
	if _glow_t <= 0.0 or at.distance_to(_glow_at) > 2.0:
		_glow_t = GLOW_REFRESH
		_glow_at = at
		_pick_glows(at)


## Another surface lit like the floors (glows, murk): a material with the
## level_mood uniforms (BloodPool's), from the next frame on.
func add_material(m: ShaderMaterial) -> void:
	if m and not _materials.has(m):
		_materials.append(m)
		_glow_t = 0.0


## The glows nearest the middle of the view, into the shaders.
func _pick_glows(at: Vector3) -> void:
	var near: Array = []
	for i in _glows.size():
		var g := _glows[i]
		var d := Vector2(g.x - at.x, g.z - at.z).length()
		if d < GLOW_REACH:
			near.append([d, i])
	near.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	var pos := PackedVector4Array()
	var col := PackedVector4Array()
	pos.resize(GLOW_MAX)
	col.resize(GLOW_MAX)
	var n := mini(near.size(), GLOW_MAX)
	for k in n:
		var i: int = near[k][1]
		var c := _glow_cols[i]
		pos[k] = _glows[i]
		col[k] = Vector4(c.r, c.g, c.b, fmod(float(i) * 0.618, 1.0))
	for m in _materials:
		m.set_shader_parameter("glow_pos", pos)
		m.set_shader_parameter("glow_col", col)
		m.set_shader_parameter("glow_count", n)


func _add_glow(p: Vector3, reach: float, c: Color) -> void:
	# Flames close together (a candle stand's three) light as one.
	for i in _glows.size():
		var g := _glows[i]
		if Vector3(g.x, g.y, g.z).distance_to(p) < 0.6:
			_glow_cols[i] = Color(_glow_cols[i].r + c.r * 0.5, _glow_cols[i].g + c.g * 0.5, _glow_cols[i].b + c.b * 0.5)
			g.w = maxf(g.w, reach) + 0.3
			_glows[i] = g
			return
	_glows.append(Vector4(p.x, p.y, p.z, reach))
	_glow_cols.append(c)


func _add_candles(desks: ReadingDesks) -> void:
	for p in desks.candles:
		_add_glow(desks.global_transform * p, CANDLE_REACH, CANDLE * CANDLE_STRENGTH)


## The light through the windows: rays from each window's glass along the
## light to where they land, in one mesh (one draw); and each window's
## shape where it lands, in another. The hand-placed shafts' rays go in with
## the windows', their pools in a third.
func _build_shafts() -> void:
	var dir := light_travel.normalized()
	_shaft_mat = ShaderMaterial.new()
	_shaft_mat.shader = preload("res://shaders/level_shaft.gdshader")
	_shaft_mat.set_shader_parameter("color", shaft_color)
	_shaft_mat.set_shader_parameter("travel", dir)
	_patch_mat = ShaderMaterial.new()
	_patch_mat.shader = preload("res://shaders/level_light_patch.gdshader")
	_patch_mat.set_shader_parameter("color", shaft_color)
	_pool_mat = ShaderMaterial.new()
	_pool_mat.shader = preload("res://shaders/level_light_pool.gdshader")
	_pool_mat.set_shader_parameter("color", shaft_color)
	_sun_mat = ShaderMaterial.new()
	_sun_mat.shader = preload("res://shaders/level_shaft.gdshader")
	_sun_mat.set_shader_parameter("color", sun_ray_color)
	_sun_mat.set_shader_parameter("travel", sun_travel.normalized())
	var sun_rays := SurfaceTool.new()
	sun_rays.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rays := SurfaceTool.new()
	rays.begin(Mesh.PRIMITIVE_TRIANGLES)
	var patches := SurfaceTool.new()
	patches.begin(Mesh.PRIMITIVE_TRIANGLES)
	var g := _level.ground as GridGround
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	for w in _lit_windows():
		var xf := w.global_transform
		var tall := w.spring + w.width * sin(PI / 3.0) * 0.5
		# The broad one through the middle, then the rays from here and there.
		_add_ray(rays, g, xf * Vector3(0, w.sill_height + tall * 0.5, 0.1), dir, w.width * RAY_HAZE, RAY_HAZE_SHARE, rng.randf())
		_add_ray(rays, g, xf * Vector3(0, w.sill_height + tall * 0.45, 0.1), dir, w.width * 1.3, RAY_BROAD, rng.randf())
		var n := clampi(roundi(w.width * tall / RAY_GLASS), 2, RAY_MAX)
		for i in n:
			var at := Vector3(rng.randf_range(-0.4, 0.4) * w.width,
				w.sill_height + tall * (float(i) + rng.randf_range(0.15, 0.85)) / n, 0.1)
			_add_ray(rays, g, xf * at, dir, w.width * rng.randf_range(RAY_WIDTH.x, RAY_WIDTH.y),
				rng.randf_range(0.35, 0.9), rng.randf())
		if g:
			_add_patch(patches, g, w, dir)
		# Its light on the stone round it and round where it lands.
		var glow := shaft_color * WINDOW_GLOW
		_add_glow(xf * Vector3(0, w.sill_height + 0.8, 0.9), WINDOW_GLOW_REACH, glow)
		var lands: Variant = g.raycast(xf * Vector3(0, w.sill_height + tall * 0.3, 0.1), dir) if g else null
		if lands != null:
			_add_glow(lands + Vector3.UP * 0.9, LANDING_GLOW_REACH * clampf(w.width / 1.4, 0.5, 1.0), glow)
	var pools := SurfaceTool.new()
	pools.begin(Mesh.PRIMITIVE_TRIANGLES)
	for s in _light_shafts():
		if s.outdoors:
			_add_shaft(sun_rays, null, null, s, sun_travel.normalized(), rng)
		else:
			_add_shaft(rays, pools, g, s, dir, rng)
	_shafts = MeshInstance3D.new()
	_shafts.name = "Shafts"
	_shafts.mesh = rays.commit()
	_shafts.material_override = _shaft_mat
	_shafts.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# The strips are turned in the shader: generous bounds.
	_shafts.custom_aabb = _shafts.mesh.get_aabb().grow(2.0)
	_shafts.visible = false
	add_child(_shafts)
	_patches = MeshInstance3D.new()
	_patches.name = "LightPatches"
	_patches.mesh = patches.commit()
	_patches.material_override = _patch_mat
	_patches.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_patches.visible = false
	add_child(_patches)
	_pools = MeshInstance3D.new()
	_pools.name = "LightPools"
	_pools.mesh = pools.commit()
	_pools.material_override = _pool_mat
	_pools.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_pools.visible = false
	add_child(_pools)
	_sun_rays = MeshInstance3D.new()
	_sun_rays.name = "SunRays"
	_sun_rays.mesh = sun_rays.commit()
	_sun_rays.material_override = _sun_mat
	_sun_rays.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if _sun_rays.mesh.get_surface_count() > 0:
		_sun_rays.custom_aabb = _sun_rays.mesh.get_aabb().grow(2.0)
	_sun_rays.visible = false
	add_child(_sun_rays)


## The hand-placed shafts (LightShaft) anywhere in the level.
func _light_shafts() -> Array[LightShaft]:
	var out: Array[LightShaft] = []
	for n in _descendants(_level):
		if n is LightShaft:
			out.append(n)
	return out


## Shaft `s`: its rays down the light onto where it stands (fading in from
## high up, keeping their strength to the floor, one broad and faint among
## them), its pool on the floor there and its glow.
func _add_shaft(rays: SurfaceTool, pools: SurfaceTool, g: GridGround, s: LightShaft, dir: Vector3,
		rng: RandomNumberGenerator) -> void:
	var c := s.global_position
	var along := Vector3(dir.x, 0.0, dir.z).normalized()
	var side := along.cross(Vector3.UP).normalized()
	var long := s.width * s.stretch
	_add_strip(rays, c + dir * 0.6 - dir * s.length, c + dir * 0.6, s.width * 1.1,
		RAY_HAZE_SHARE * 1.4 * s.strength, rng.randf(), 0.5, 1.0)
	for i in s.rays:
		var to := c + side * s.width * lerpf(-0.42, 0.42, (float(i) + rng.randf_range(0.2, 0.8)) / s.rays) \
			+ along * long * rng.randf_range(-0.3, 0.3) + dir * 0.6
		var from := to - dir * s.length * rng.randf_range(0.75, 1.0)
		_add_strip(rays, from, to, s.width * rng.randf_range(0.1, 0.3),
			rng.randf_range(0.45, 1.0) * s.strength, rng.randf(), rng.randf_range(0.35, 0.6), 1.0)
	if s.outdoors:
		return
	if g:
		_add_pool(pools, g, s, side, along, rng.randf())
	_add_glow(c + Vector3.UP * 1.0, s.glow_reach, shaft_color * s.glow)


## Shaft `s`'s pool: a grid of cells on its floor (none across a step or on
## the floors below), `side` across, `along` the light.
func _add_pool(st: SurfaceTool, g: GridGround, s: LightShaft, side: Vector3, along: Vector3, rnd: float) -> void:
	var c := s.global_position
	var half := Vector2(s.width * 0.5, s.width * s.stretch * 0.5)
	var nx := maxi(2, ceili(half.x * 2.0 / PATCH_CELL))
	var ny := maxi(2, ceili(half.y * 2.0 / PATCH_CELL))
	var pts: Array = []
	for ix in nx + 1:
		var col: Array = []
		for iy in ny + 1:
			var uv := Vector2(float(ix) / nx * 2.0 - 1.0, float(iy) / ny * 2.0 - 1.0)
			var q := c + side * uv.x * half.x + along * uv.y * half.y
			# (Its floor, walkable or not - a dais, under a railing - but
			# not the floors below past its edge.)
			var p: Variant = null
			var h := g.height_near(Vector2(q.x, q.z), c.y)
			if absf(h - c.y) < 0.6:
				p = Vector3(q.x, h + POOL_LIFT, q.z)
			col.append(p)
		pts.append(col)
	for ix in nx:
		for iy in ny:
			var corners := [[ix, iy], [ix + 1, iy], [ix + 1, iy + 1], [ix, iy + 1]]
			var quad: Array[Vector3] = []
			for k: Array in corners:
				if pts[k[0]][k[1]] == null:
					break
				quad.append(pts[k[0]][k[1]])
			if quad.size() < 4:
				continue
			var ys := quad.map(func(v: Vector3) -> float: return v.y)
			if ys.max() - ys.min() > PATCH_STEP:
				continue
			for i: int in [0, 1, 2, 0, 2, 3]:
				var k: Array = corners[i]
				st.set_color(Color(s.strength, 0, 0))
				st.set_uv(Vector2(float(k[0]) / nx * 2.0 - 1.0, float(k[1]) / ny * 2.0 - 1.0))
				st.set_uv2(Vector2(rnd, 0.0))
				st.add_vertex(quad[i])


## One ray from `from` along the light to where it lands: a strip `width`
## wide (the shader turns it to the camera), its share of the light, its
## own random.
func _add_ray(st: SurfaceTool, g: GridGround, from: Vector3, dir: Vector3, width: float, share: float, rnd: float) -> void:
	_add_strip(st, from, from + dir * _reach(g, from, dir), width, share, rnd)


## A ray from `from` to `to` (see _add_ray); fading in over `head` of its
## length, keeping `keep` of its strength along it (level_shaft).
func _add_strip(st: SurfaceTool, from: Vector3, to: Vector3, width: float, share: float, rnd: float,
		head := 0.0, keep := 0.0) -> void:
	for v: Array in [[from, Vector2(0, 0)], [from, Vector2(0, 1)], [to, Vector2(1, 1)],
			[from, Vector2(0, 0)], [to, Vector2(1, 1)], [to, Vector2(1, 0)]]:
		st.set_color(Color(share, head, keep))
		st.set_uv(v[1])
		st.set_uv2(Vector2(width, rnd))
		st.add_vertex(v[0])


## The windows the light comes in through (it doesn't come in through those
## turned away from it).
func _lit_windows() -> Array[GothicWindow]:
	var out: Array[GothicWindow] = []
	var dir := light_travel.normalized()
	for path in shaft_windows:
		var w := get_node_or_null(path) as GothicWindow
		if w and w.global_basis.z.normalized().dot(dir) >= 0.2:
			out.append(w)
	return out


## How far the light from `from` travels before it lands on a floor (a bit
## past it: the beam fades into it), `shaft_length` at the most.
func _reach(g: GridGround, from: Vector3, dir: Vector3) -> float:
	if g == null:
		return shaft_length
	var hit: Variant = g.raycast(from, dir)
	if hit == null:
		return shaft_length
	return minf(from.distance_to(hit) + 0.6, shaft_length)


## Window `w`'s shape where its light lands: a grid of rays from its glass
## along the light down to the floors, each cell a quad on the floor it
## lands on (one across a step or a drop is left out). UV: across the
## window (-1..1) and up it (m); UV2: its width and spring.
func _add_patch(st: SurfaceTool, g: GridGround, w: GothicWindow, dir: Vector3) -> void:
	var apex := w.spring + w.width * sin(PI / 3.0)
	var nx := maxi(2, ceili(w.width / PATCH_CELL))
	var ny := maxi(2, ceili(apex / PATCH_CELL))
	var xf := w.global_transform
	# Most of it lands on one floor: where its middle lands, the rest found
	# on that floor's level first (cheap), by ray only where it isn't.
	var mid: Variant = g.raycast(xf * Vector3(0, w.sill_height + apex * 0.3, 0.1), dir)
	var hits: Array = []
	for ix in nx + 1:
		var col: Array = []
		for iy in ny + 1:
			var local := Vector3(w.width * (float(ix) / nx - 0.5), w.sill_height + apex * iy / ny, 0.1)
			var from := xf * local
			var hit: Variant = null
			if mid != null:
				var t := ((mid as Vector3).y - from.y) / dir.y
				var q := from + dir * t
				if t > 0.0 and g.is_walkable(Vector2(q.x, q.z)) \
						and absf(g.height_near(Vector2(q.x, q.z), q.y) - q.y) < 0.05:
					hit = q
			if hit == null:
				hit = g.raycast(from, dir)
			col.append(hit)
		hits.append(col)
	var size := Vector2(w.width, w.spring)
	for ix in nx:
		for iy in ny:
			var corners := [[ix, iy], [ix + 1, iy], [ix + 1, iy + 1], [ix, iy + 1]]
			var pts: Array[Vector3] = []
			for k: Array in corners:
				if hits[k[0]][k[1]] == null:
					break
				pts.append(hits[k[0]][k[1]])
			if pts.size() < 4:
				continue
			var ys := pts.map(func(v: Vector3) -> float: return v.y)
			if ys.max() - ys.min() > PATCH_STEP:
				continue
			var uvs: Array[Vector2] = []
			for k: Array in corners:
				uvs.append(Vector2(float(k[0]) / nx * 2.0 - 1.0, apex * k[1] / ny))
			for i: int in [0, 1, 2, 0, 2, 3]:
				st.set_uv(uvs[i])
				st.set_uv2(size)
				st.add_vertex(pts[i] + Vector3.UP * PATCH_LIFT)


## Points inside the light's slabs (where the dust shows).
func _shaft_points() -> PackedVector3Array:
	var pts := PackedVector3Array()
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var dir := light_travel.normalized()
	var g := _level.ground as GridGround
	for w in _lit_windows():
		var hw := w.width * 0.5
		var lo := w.sill_height
		var hi := w.sill_height + w.spring
		for i in DUST_PER_WINDOW:
			var from := w.global_transform * Vector3(rng.randf_range(-hw, hw), rng.randf_range(lo, hi), 0.1)
			pts.append(from + dir * (_reach(g, from, dir) - 0.6) * pow(rng.randf(), 1.5) * 0.9)
	for s in _light_shafts():
		if not s.outdoors:
			_add_shaft_points(pts, s, dir, rng)
	return pts


## Points inside the outdoor shafts (the garden's sunbeams' dust).
func _sun_points() -> PackedVector3Array:
	var pts := PackedVector3Array()
	var rng := RandomNumberGenerator.new()
	rng.seed = 9
	for s in _light_shafts():
		if s.outdoors:
			_add_shaft_points(pts, s, sun_travel.normalized(), rng)
	return pts


func _add_shaft_points(pts: PackedVector3Array, s: LightShaft, dir: Vector3, rng: RandomNumberGenerator) -> void:
	var side := Vector3(dir.x, 0.0, dir.z).normalized().cross(Vector3.UP).normalized()
	for i in DUST_PER_WINDOW:
		var at := s.global_position + side * s.width * rng.randf_range(-0.45, 0.45)
		pts.append(at - dir * s.length * 0.75 * pow(rng.randf(), 0.8))


func _particles(p_name: String, amount: int, lifetime: float, mesh: Mesh, points: PackedVector3Array) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.name = p_name
	p.amount = amount
	p.lifetime = lifetime
	p.preprocess = lifetime
	p.local_coords = false
	p.mesh = mesh
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if not points.is_empty():
		p.emission_shape = CPUParticles3D.EMISSION_SHAPE_POINTS
		p.emission_points = points
	p.visible = false
	add_child(p)
	return p


func _dust_mesh() -> Mesh:
	var q := QuadMesh.new()
	q.size = Vector2.ONE * CameraController.SPRITE_PIXEL
	q.material = CentralFire._particle_mat(true)
	return q


func _ember_mesh() -> Mesh:
	var q := QuadMesh.new()
	q.size = Vector2.ONE * CameraController.SPRITE_PIXEL
	q.material = CentralFire._particle_mat(false)
	return q


func _leaf_mesh() -> Mesh:
	var q := QuadMesh.new()
	q.size = Vector2(2.0, 1.0) * CameraController.SPRITE_PIXEL
	q.material = CentralFire._particle_mat(false)
	return q


static func _descendants(root: Node) -> Array[Node]:
	var out: Array[Node] = []
	var stack: Array[Node] = [root]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		out.append(n)
		stack.append_array(n.get_children())
	return out
