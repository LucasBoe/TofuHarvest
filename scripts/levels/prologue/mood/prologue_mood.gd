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
##   - the evening light falling in through the library's north windows,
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
@export var shaft_length := 22.0
@export var shaft_color := Color(1.0, 0.56, 0.3)
@export var shaft_strength := 0.2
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
const CANDLE_STRENGTH := 0.9
const CANDLE_REACH := 2.6
const FIRE_STRENGTH := 1.4
## The murk per area: its color, how dark at the most, over how many metres
## below the player's floor.
const MURK_COURT := {"color": Color(0.025, 0.03, 0.06), "max": 0.5, "depth": 9.0}
const MURK_LIBRARY := {"color": Color(0.1, 0.06, 0.05), "max": 0.46, "depth": 18.0}
const MURK_BALCONY := {"color": Color(0.05, 0.02, 0.06), "max": 0.6, "depth": 14.0}
## The library's murk once the story has grown ominous (it goes toward it).
const MURK_OMINOUS := {"color": Color(0.03, 0.035, 0.06), "max": 0.62, "depth": 15.0}
## Ominous: the candles this strong (and guttering), the window light this
## color and strong.
const OMINOUS_GLOW := 0.6
const OMINOUS_SHAFT := Color(0.95, 0.3, 0.22)
const OMINOUS_SHAFT_STRENGTH := 0.75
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
			var c := b.fire_color * FIRE_STRENGTH
			_add_glow(b.global_position + Vector3.UP * (b._fire_y() + 0.2), 3.4 + b.bowl_radius * 3.0, c)
	_build_shafts()
	_dust = _particles("Dust", 150, 6.0, _dust_mesh(), _shaft_points())
	_dust.direction = Vector3.UP
	_dust.spread = 180.0
	_dust.gravity = Vector3(0, -0.015, 0)
	_dust.initial_velocity_min = 0.03
	_dust.initial_velocity_max = 0.12
	_dust.color_ramp = WorldFire._ramp([[0.0, Color(1, 0.8, 0.55, 0.0)], [0.3, Color(1, 0.8, 0.55, 0.55)],
		[0.7, Color(1, 0.72, 0.45, 0.45)], [1.0, Color(1, 0.7, 0.4, 0.0)]])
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
	_embers.color_ramp = WorldFire._ramp([[0.0, Color(1.0, 0.85, 0.45, 0.0)], [0.1, Color(1.0, 0.75, 0.35, 1.0)],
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
	_leaves.color_ramp = WorldFire._ramp([[0.0, Color(1, 1, 1, 0)], [0.08, Color(1, 1, 1, 1)],
		[0.9, Color(1, 1, 1, 1)], [1.0, Color(1, 1, 1, 0)]])
	if is_instance_valid(_level.player):
		_murk_top = _level.player.global_position.y - MURK_BELOW


## The library's and the balcony's weights (0..1, eased by prologue.gd)
## and how ominous the story has grown.
func apply(p_library: float, p_balcony: float, delta: float, p_ominous := 0.0) -> void:
	library = p_library
	balcony = p_balcony
	ominous = p_ominous
	if _shaft_mat == null:
		return
	var court := (1.0 - library) * (1.0 - balcony)
	# Ominous only up the library and on the terrace (it never goes back).
	var o := ominous * maxf(library, balcony)
	_shaft_mat.set_shader_parameter("strength", shaft_strength * library * lerpf(1.0, OMINOUS_SHAFT_STRENGTH, o))
	_shaft_mat.set_shader_parameter("color", shaft_color.lerp(OMINOUS_SHAFT, o))
	_shafts.visible = library > 0.01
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
	for m in _materials:
		m.set_shader_parameter("murk_top", _murk_top)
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


## The light through the windows: each a slab swept from its glass along
## the light, its four sides in one mesh (one draw).
func _build_shafts() -> void:
	_shaft_mat = ShaderMaterial.new()
	_shaft_mat.shader = preload("res://shaders/level_shaft.gdshader")
	_shaft_mat.set_shader_parameter("color", shaft_color)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var dir := light_travel.normalized()
	for path in shaft_windows:
		var w := get_node_or_null(path) as GothicWindow
		if w == null:
			continue
		var xf := w.global_transform
		if (xf.basis.z.normalized()).dot(dir) < 0.2:
			continue # the light doesn't come in through it
		var hw := w.width * 0.5
		var lo := w.sill_height
		var hi := w.sill_height + w.spring + w.width * sin(PI / 3.0) * 0.6
		var c: Array[Vector3] = [xf * Vector3(-hw, lo, 0.1), xf * Vector3(hw, lo, 0.1),
			xf * Vector3(hw, hi, 0.1), xf * Vector3(-hw, hi, 0.1)]
		var d := dir * shaft_length
		for e: Array in [[0, 1], [1, 2], [2, 3], [3, 0]]:
			var a: Vector3 = c[e[0]]
			var b: Vector3 = c[e[1]]
			for v: Array in [[a, Vector2(0, 0)], [b, Vector2(1, 0)], [b + d, Vector2(1, 1)],
					[a, Vector2(0, 0)], [b + d, Vector2(1, 1)], [a + d, Vector2(0, 1)]]:
				st.set_uv(v[1])
				st.add_vertex(v[0])
	_shafts = MeshInstance3D.new()
	_shafts.name = "Shafts"
	_shafts.mesh = st.commit()
	_shafts.material_override = _shaft_mat
	_shafts.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_shafts.visible = false
	add_child(_shafts)


## Points inside the light's slabs (where the dust shows).
func _shaft_points() -> PackedVector3Array:
	var pts := PackedVector3Array()
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var dir := light_travel.normalized()
	for path in shaft_windows:
		var w := get_node_or_null(path) as GothicWindow
		if w == null or w.global_basis.z.normalized().dot(dir) < 0.2:
			continue
		var hw := w.width * 0.5
		var lo := w.sill_height
		var hi := w.sill_height + w.spring
		for i in 60:
			var local := Vector3(rng.randf_range(-hw, hw), rng.randf_range(lo, hi), 0.1)
			pts.append(w.global_transform * local + dir * shaft_length * pow(rng.randf(), 1.5) * 0.8)
	return pts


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
	q.material = WorldFire._particle_mat(true)
	return q


func _ember_mesh() -> Mesh:
	var q := QuadMesh.new()
	q.size = Vector2.ONE * CameraController.SPRITE_PIXEL
	q.material = WorldFire._particle_mat(false)
	return q


func _leaf_mesh() -> Mesh:
	var q := QuadMesh.new()
	q.size = Vector2(2.0, 1.0) * CameraController.SPRITE_PIXEL
	q.material = WorldFire._particle_mat(false)
	return q


static func _descendants(root: Node) -> Array[Node]:
	var out: Array[Node] = []
	var stack: Array[Node] = [root]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		out.append(n)
		stack.append_array(n.get_children())
	return out
