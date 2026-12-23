extends Node3D
## Weather, looks only (no gameplay): one kind at a time, one amount from 0
## (none: everything as without it) to 1. Everything is driven from here -
## what falls (weather_fall.gdshader), haze and blown snow
## (weather_veil.gdshader), the light (light(), called at the end of
## DayNightCycle._apply) and the global shader value `weather_now` (wet ground,
## rain on water, gusts in grass and trees; pixel.gdshaderinc).
##
##   day_night.weather.set_weather(Kind.RAIN, 0.8)

enum Kind { CLEAR, SNOW, BLIZZARD, RAIN, STORM, FOG, LEAVES }

const FbmTex := preload("res://scripts/core/land/fbm_texture.gd")
const FALL := preload("res://shaders/weather_fall.gdshader")
const VEIL := preload("res://shaders/weather_veil.gdshader")
const MAX_FALL := 14000
## Falling positions wrap over this, a multiple of every box size.
const WRAP := 1280.0
const GROUND := preload("res://scripts/core/weather/weather_ground.gd")
const LIGHTS := 6

## Each kind at full amount:
##   fall: 0 flakes, 1 rain, 2 leaves; count: share of MAX_FALL;
##   wind (x, z) and drop: metres per second; streak: length in seconds of fall
##   cloud: how overcast (sun down and grey, shade filled), dark: dimmer still
##   haze: thickness, low: 1 lies in the hollows .. 0 up over everything,
##   torn: 1 driven streaks .. 0 calm banks, shade: cloud shadows passing over
##   wet, rings, gust: the global `weather_now`
const LOOKS := {
	Kind.SNOW: {fall = 0, count = 0.55, wind = Vector2(0.5, 0.2), drop = 1.7, streak = 0.0,
		cloud = 0.7, dark = 0.05, tint = Color(0.88, 0.93, 1.0), haze = 0.16, low = 0.2, torn = 0.0, shade = 0.0,
		wet = 0.0, rings = 0.0, gust = 0.1},
	Kind.BLIZZARD: {fall = 0, count = 1.0, wind = Vector2(17.0, 6.5), drop = 3.6, streak = 0.022,
		cloud = 1.0, dark = 0.0, tint = Color(0.88, 0.94, 1.0), haze = 0.97, low = 0.0, torn = 1.0, shade = 0.0,
		wet = 0.0, rings = 0.0, gust = 1.0},
	Kind.RAIN: {fall = 1, count = 0.42, wind = Vector2(2.4, 0.9), drop = 21.0, streak = 0.045,
		cloud = 0.8, dark = 0.0, tint = Color(0.84, 0.92, 1.0), haze = 0.20, low = 0.4, torn = 0.0, shade = 0.0,
		wet = 0.8, rings = 0.6, gust = 0.25},
	Kind.STORM: {fall = 1, count = 0.8, wind = Vector2(8.5, 3.2), drop = 25.0, streak = 0.05,
		cloud = 1.0, dark = 0.26, tint = Color(0.74, 0.86, 1.0), haze = 0.30, low = 0.1, torn = 0.6, shade = 0.0,
		wet = 1.0, rings = 1.0, gust = 0.85},
	Kind.FOG: {fall = 0, count = 0.0, wind = Vector2(0.45, 0.17), drop = 1.0, streak = 0.0,
		cloud = 0.85, dark = 0.0, tint = Color(0.95, 0.98, 1.0), haze = 1.0, low = 0.55, torn = 0.0, shade = 0.0,
		wet = 0.25, rings = 0.0, gust = 0.0},
	Kind.LEAVES: {fall = 2, count = 0.8, wind = Vector2(4.6, 1.7), drop = 1.15, streak = 0.0,
		cloud = 0.15, dark = 0.0, tint = Color(1.0, 0.96, 0.9), haze = 0.0, low = 0.0, torn = 0.0, shade = 0.24,
		wet = 0.0, rings = 0.0, gust = 0.6},
}

## When and where each is stronger than `amount`, as a push (_pushed; 0 none,
## 1 about half again, 2 twice as strong from a middling amount):
##   night, dawn: in those hours; wild: times that in marsh and forest;
##   town: how much of the hour's push reaches where people live
const PUSH := {
	Kind.BLIZZARD: {night = 2.0, dawn = 0.0, wild = 1.0, town = 0.45},
	Kind.STORM: {night = 0.7, dawn = 0.0, wild = 1.0, town = 0.6},
	Kind.FOG: {night = 0.3, dawn = 0.45, wild = 2.1, town = 0.0},
}
## The hours the dawn push lasts: its middle, and how far it reaches (days).
const DAWN := Vector2(0.27, 0.09)

var kind := Kind.CLEAR
var amount := 0.0
## The season's own light (a lower, cooler sun in winter), 1 and white = none.
var sun_scale := 1.0
var sun_tint := Color.WHITE
## Lightning by itself in a STORM (off: only strike()).
var lightning := true
## Kept clear of the thickest haze besides the fires: who the player leads.
var keep_clear: Node3D

## What it is changing to: the old weather dies down, then the new one rises.
var _to_kind := Kind.CLEAR
var _to_amount := 0.0
## Amount per second while changing.
const EASE := 1.4

var _cycle: Node
## `amount` in the open at this hour, in marsh and forest, among the houses.
var _now := 0.0
var _wild := 0.0
var _town := 0.0
var _ground: GROUND
var _fall: MeshInstance3D
var _fall_mat: ShaderMaterial
var _veil: MeshInstance3D
var _veil_mat: ShaderMaterial
var _omnis: Array[OmniLight3D] = []
var _drift := Vector3.ZERO
var _haze_drift := Vector2.ZERO
var _flash := 0.0
var _flash_age := 9.0
var _flash_dir := Vector3(-0.5, 0.6, -0.4)
var _next_strike := 2.0


func setup(cycle: Node) -> void:
	_cycle = cycle
	name = "Weather"
	process_priority = 20 # (after the day / night cycle)
	process_mode = Node.PROCESS_MODE_ALWAYS # (it goes on behind the open menu, like wind and water)
	RenderingServer.global_shader_parameter_set("weather_now", Vector4.ZERO)


func set_weather(p_kind: Kind, p_amount: float, at_once := false) -> void:
	_to_kind = p_kind
	_to_amount = clampf(p_amount, 0.0, 1.0) if p_kind != Kind.CLEAR else 0.0
	if at_once:
		_put(_to_kind, _to_amount)


## Snow falling now (0..1), as the trails in the snow need it.
func snowfall() -> float:
	return _now if kind == Kind.SNOW or kind == Kind.BLIZZARD else 0.0


func _change(delta: float) -> void:
	if kind == _to_kind:
		if amount != _to_amount:
			_put(kind, move_toward(amount, _to_amount, delta * EASE))
	elif amount > 0.0:
		_put(kind, move_toward(amount, 0.0, delta * EASE))
	else:
		_put(_to_kind, 0.0)


func _put(p_kind: Kind, p_amount: float) -> void:
	var was := active()
	kind = p_kind
	amount = clampf(p_amount, 0.0, 1.0)
	if active() and _fall == null:
		_build()
	if _fall:
		_fall.visible = active() and float(LOOKS[kind].count) > 0.0
		_veil.visible = active() and (float(LOOKS[kind].haze) > 0.0 or float(LOOKS[kind].shade) > 0.0)
	_weigh()
	if was and not active():
		_cycle._apply()


## How strong it is at this hour, here and there.
func _weigh() -> void:
	_now = amount if active() else 0.0
	_wild = _now
	_town = _now
	var g := Vector4.ZERO
	if active():
		var p: Dictionary = PUSH.get(kind, {})
		if not p.is_empty():
			var dawn := 1.0 - smoothstep(0.03, DAWN.y, absf(_cycle.time_of_day - DAWN.x))
			var hour := maxf(float(p.night) * _cycle.night, float(p.dawn) * dawn)
			_now = _pushed(1.0 + hour)
			_wild = _pushed((1.0 + hour) * float(p.wild))
			_town = _pushed(1.0 + hour * float(p.town))
		var k: Dictionary = LOOKS[kind]
		g = Vector4(k.wet * _now, k.rings * _now, k.gust * _now, 0.0)
	RenderingServer.global_shader_parameter_set("weather_now", g)


## `amount` pushed toward full (1: as it is); none stays none, full stays full.
func _pushed(by: float) -> float:
	return 1.0 - pow(1.0 - amount, by)


func active() -> bool:
	return kind != Kind.CLEAR and amount > 0.001


## How overcast it is (0..1).
func overcast() -> float:
	return float(LOOKS[kind].cloud) * _now if active() else 0.0


## One flash of lightning: two beats and an afterglow.
func strike() -> void:
	_flash_age = 0.0
	var a := randf() * TAU
	_flash_dir = Vector3(cos(a), 0.9, sin(a)).normalized()


func _process(delta: float) -> void:
	_change(delta / maxf(Engine.time_scale, 0.01))
	if not active():
		return
	_weigh()
	if _ground == null and _cycle.map:
		_ground = GROUND.new(_cycle.map)
		add_child(_ground)
	if _ground:
		_ground.keep(delta / maxf(Engine.time_scale, 0.01))
	var k: Dictionary = LOOKS[kind]
	# Positions are carried on, not derived from TIME: changing the wind or the
	# amount never makes what is in the air jump.
	var gusty := 1.0 + 0.25 * float(k.gust) * sin(Time.get_ticks_msec() * 0.0007)
	var w: Vector2 = k.wind * gusty * lerpf(0.5, 1.0, _now)
	_drift += Vector3(w.x, -float(k.drop), w.y) * delta
	_drift = Vector3(fposmod(_drift.x, WRAP), fposmod(_drift.y, WRAP), fposmod(_drift.z, WRAP))
	_haze_drift += (k.wind as Vector2) * delta * (0.8 if k.torn > 0.5 else 1.0)
	_flash_age += delta
	if kind == Kind.STORM and lightning:
		_next_strike -= delta
		if _next_strike <= 0.0:
			strike()
			_next_strike = randf_range(3.5, 10.0) / maxf(_now, 0.3)
	_flash = _flash_at(_flash_age) * _now if kind == Kind.STORM else 0.0
	if _cycle.paused or get_tree().paused or _flash > 0.0 or _flash_age < 1.0:
		_cycle._apply()
	_feed(k, w)


static func _flash_at(t: float) -> float:
	if t < 0.07:
		return 1.0
	if t < 0.13:
		return 0.15
	if t < 0.20:
		return 0.8
	return 0.6 * exp(-(t - 0.2) * 7.0) if t < 0.9 else 0.0


## Called at the end of DayNightCycle._apply: the light under this weather.
func light() -> void:
	var sun: DirectionalLight3D = _cycle.sun
	sun.light_energy *= sun_scale
	sun.light_color *= sun_tint
	if not active():
		return
	var k: Dictionary = LOOKS[kind]
	var env: Environment = _cycle.env
	var cloud: float = k.cloud * _now
	var day: float = 1.0 - _cycle.night
	var dark: float = k.dark * _now * lerpf(0.3, 1.0, day)
	sun.light_energy *= (1.0 - 0.62 * cloud) * (1.0 - dark)
	var l := sun.light_color.get_luminance()
	sun.light_color = sun.light_color.lerp((k.tint as Color) * maxf(l, 0.8), 0.85 * cloud)
	env.ambient_light_energy = (env.ambient_light_energy + 0.46 * cloud * day) * (1.0 - dark * 0.8)
	env.ambient_light_color = env.ambient_light_color.lerp(k.tint * 0.66, 0.6 * cloud * day)
	var grey := Color(0.49, 0.53, 0.57) * lerpf(0.16, 1.0, day) * (1.0 - dark)
	env.fog_light_color = env.fog_light_color.lerp(grey, cloud * 0.8)
	if _cycle.sky:
		_cycle.sky.sky_top_color = (_cycle.sky.sky_top_color as Color).lerp(grey * 0.8, cloud)
		_cycle.sky.sky_horizon_color = (_cycle.sky.sky_horizon_color as Color).lerp(grey, cloud)
		_cycle.sky.ground_horizon_color = _cycle.sky.sky_horizon_color
	if is_instance_valid(_cycle.moon):
		_cycle.moon.light_energy *= 1.0 - 0.2 * cloud
	if _cycle.map:
		var h := -cos(_cycle.time_of_day * TAU)
		var elev: float = h * deg_to_rad(_cycle.max_sun_elevation_deg)
		var az: float = _cycle.time_of_day * TAU + PI * 0.25
		_cycle.map.set_sun(Vector3(cos(az) * cos(elev), sin(elev), sin(az) * cos(elev)),
			_cycle.map.shaft_amount_at(_cycle.time_of_day) * smoothstep(-0.05, 0.05, h) * (1.0 - cloud))
	if _flash > 0.01:
		sun.visible = true
		sun.light_energy = lerpf(sun.light_energy, 2.3, _flash)
		sun.light_color = sun.light_color.lerp(Color(0.74, 0.84, 1.0), _flash)
		sun.look_at_from_position(sun.global_position, sun.global_position - _flash_dir)
		env.ambient_light_energy += 0.35 * _flash


func _feed(k: Dictionary, w: Vector2) -> void:
	var cam := _view_camera()
	if cam == null:
		return
	var day: float = 1.0 - _cycle.night
	var dark: float = k.dark * _now
	# Unshaded things take the day's brightness, and the fires' glow near them.
	var level := lerpf(0.30, 1.0, day) * (1.0 - dark * 0.55) + _flash * 0.4
	if kind == Kind.BLIZZARD: # (driven snow catches what light there is: a white night, not a black one)
		level += 0.30 * (1.0 - day) * _now
	var tint := Color(0.62, 0.74, 1.0).lerp(Color.WHITE, clampf(day + _flash, 0.0, 1.0))
	var near := _near_lights(cam)
	# Whole boxes: 40, 80, 160 .. metres, so the flakes only change on zoom.
	var need := cam.size * 2.35 + 8.0
	var box := 40.0
	while box < need and box < 640.0:
		box *= 2.0
	var full := smoothstep(0.0, 1.0, _now)
	var land := _ground.texture if _ground else null
	for m: ShaderMaterial in [_fall_mat, _veil_mat]:
		m.set_shader_parameter("light", level)
		m.set_shader_parameter("ground_on", land != null)
		if land:
			m.set_shader_parameter("ground_tex", land)
			m.set_shader_parameter("forest_tex", _ground.forest())
			m.set_shader_parameter("marsh_tex", _ground.marsh())
			m.set_shader_parameter("ground_area", Vector3(_ground.origin.x, _ground.origin.y, _ground.size))
		m.set_shader_parameter("tint", tint)
		m.set_shader_parameter("fires", near[0])
		m.set_shader_parameter("fire_colors", near[1])
	_fall_mat.set_shader_parameter("kind", int(k.fall))
	_fall_mat.set_shader_parameter("share", float(k.count) * full)
	_fall_mat.set_shader_parameter("drift", _drift)
	_fall_mat.set_shader_parameter("speed", Vector3(w.x, -float(k.drop), w.y))
	_fall_mat.set_shader_parameter("streak", float(k.streak))
	_fall_mat.set_shader_parameter("box", box)
	_veil_mat.set_shader_parameter("haze", float(k.haze) * full)
	_veil_mat.set_shader_parameter("haze_wild", float(k.haze) * smoothstep(0.0, 1.0, _wild))
	_veil_mat.set_shader_parameter("haze_town", float(k.haze) * smoothstep(0.0, 1.0, _town))
	_veil_mat.set_shader_parameter("low", float(k.low))
	_veil_mat.set_shader_parameter("torn", float(k.torn))
	_veil_mat.set_shader_parameter("shade", float(k.shade) * full * day)
	_veil_mat.set_shader_parameter("drift", _haze_drift)
	_veil_mat.set_shader_parameter("wind_dir", (k.wind as Vector2).normalized())
	var clear := Vector4(0, 0, 0, 0)
	if is_instance_valid(keep_clear):
		var p := keep_clear.global_position
		clear = Vector4(p.x, p.y, p.z, 1.0)
	_veil_mat.set_shader_parameter("keep_clear", clear)


func _view_camera() -> Camera3D:
	return get_viewport().get_camera_3d()


## The lit fires nearest the middle of the view: [positions + reach, colours].
func _near_lights(cam: Camera3D) -> Array:
	var fwd := -cam.global_basis.z
	var mid := cam.global_position + fwd * (cam.global_position.y / maxf(-fwd.y, 0.1))
	var lit: Array[OmniLight3D] = []
	for i in range(_omnis.size() - 1, -1, -1):
		var o: Variant = _omnis[i]
		if not is_instance_valid(o):
			_omnis.remove_at(i)
		elif o.is_inside_tree() and o.is_visible_in_tree() and o.light_energy > 0.15:
			lit.append(o)
	lit.sort_custom(func(a: OmniLight3D, b: OmniLight3D) -> bool:
		return a.global_position.distance_squared_to(mid) < b.global_position.distance_squared_to(mid))
	var at := PackedVector4Array()
	var col := PackedVector3Array()
	for i in LIGHTS:
		if i < lit.size():
			var p := lit[i].global_position
			at.append(Vector4(p.x, p.y, p.z, lit[i].omni_range))
			var c := lit[i].light_color.srgb_to_linear() * minf(lit[i].light_energy, 2.5) * 0.4
			col.append(Vector3(c.r, c.g, c.b))
		else:
			at.append(Vector4(0, -999, 0, 0.01))
			col.append(Vector3.ZERO)
	return [at, col]


func _on_node_added(n: Node) -> void:
	if n is OmniLight3D:
		_omnis.append(n)


func _build() -> void:
	for n in get_tree().root.find_children("*", "OmniLight3D", true, false):
		_omnis.append(n)
	get_tree().node_added.connect(_on_node_added)
	var rng := RandomNumberGenerator.new()
	rng.seed = 90210
	var v := PackedVector3Array()
	var uv := PackedVector2Array()
	var s0 := PackedFloat32Array()
	var s1 := PackedFloat32Array()
	var ix := PackedInt32Array()
	for i in MAX_FALL:
		var a := [rng.randf(), rng.randf(), rng.randf(), float(i) / MAX_FALL]
		var b := [rng.randf(), rng.randf(), rng.randf(), rng.randf()]
		for c: Vector2 in [Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)]:
			v.append(Vector3.ZERO)
			uv.append(c)
			s0.append_array(a)
			s1.append_array(b)
		for j in [0, 1, 2, 0, 2, 3]:
			ix.append(i * 4 + j)
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = v
	arr[Mesh.ARRAY_TEX_UV] = uv
	arr[Mesh.ARRAY_CUSTOM0] = s0
	arr[Mesh.ARRAY_CUSTOM1] = s1
	arr[Mesh.ARRAY_INDEX] = ix
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr, [], {},
		(Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT)
		| (Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM1_SHIFT))
	_fall_mat = _material(FALL, 100)
	_fall = _pass(mesh, _fall_mat)
	var q := QuadMesh.new()
	_veil_mat = _material(VEIL, 90) # (over sprites and smoke, under the fog of war)
	_veil_mat.set_shader_parameter("fbm_tex", FbmTex.texture())
	_veil = _pass(q, _veil_mat)


func _material(s: Shader, priority: int) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = s
	m.render_priority = priority
	return m


func _pass(mesh: Mesh, m: ShaderMaterial) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.custom_aabb = AABB(Vector3.ONE * -5000.0, Vector3.ONE * 10000.0)
	add_child(mi)
	return mi
