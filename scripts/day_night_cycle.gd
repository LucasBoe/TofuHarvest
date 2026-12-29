class_name DayNightCycle
extends Node
## Day/night cycle around the central fire. The sun circles the map center:
## its azimuth turns once per day and its elevation follows the time of day
## (rises at 0.25, highest at 0.5, sets at 0.75). At night a dim, cool moon
## takes over (from the opposite side) and the fire becomes the main light.
## Sky, ambient light and the fog follow along.
##
##   T: fast-forward time (x30) while held.

## Real seconds per in-game day (day + night).
@export var day_length: float = 240.0
## Share of the real cycle spent in daylight: the clock runs slower while the
## sun is up and faster at night, so days feel long and nights pass quickly
## (0.75 of 240 s: 180 s of day, 60 s of night). 0.5 = even.
@export_range(0.3, 0.9, 0.01) var day_share: float = 0.75
## 0 = midnight, 0.25 = sunrise, 0.5 = noon, 0.75 = sunset.
@export_range(0.0, 1.0, 0.001) var time_of_day: float = 0.35
@export var max_sun_elevation_deg: float = 42.0
@export var paused := false
## T rushes the clock (not with others in the game).
var can_rush := true

var sun: DirectionalLight3D
var moon: DirectionalLight3D
var env: Environment
var sky: ProceduralSkyMaterial
var map: Land
## Rain, snow, fog .. (looks only): weather.set_weather(kind, amount).
var weather: Node3D

## 0 = day, 1 = night (for things like the fire).
var night := 0.0

## The moon out in full (0..1; NightFight: over a fight by night).
var moonlit := 0.0:
	set(v):
		if v != moonlit:
			moonlit = v
			if paused:
				_apply()

const TOWN_LOOK := preload("res://scripts/core/village/town_look.gd")

# Palette (sRGB).
const SUN_LOW := Color(1.0, 0.74, 0.5)
const SUN_HIGH := Color(1.0, 0.87, 0.7)
## The afternoon turns golden, the evening orange, so the hour shows in the
## light (the user, 2026-12-27: "warmer evenings"; mornings and nights stay
## as they were): the sun's and the shade's colour towards sunset.
const SUN_EVENING := Color(1.0, 0.58, 0.30)
const AMB_EVENING := Color(0.50, 0.42, 0.62)
const MOON := Color(0.55, 0.66, 1.0)
const MOON_FULL := Color(0.46, 0.60, 1.0)
## How light the night is everywhere: the moon, and the light from all round
## (the user, 2026-12-23: "increase overall nigth brightness, decrease glow
## strength", then "somewhere inbetween": 0.8 and 0.34 were too dark, 1.9 and
## 0.7 too light).
const NIGHT_MOON := 1.45
const NIGHT_AMBIENT := 0.56
const AMB_DAY := Color(0.5, 0.56, 0.68)
const AMB_NIGHT := Color(0.30, 0.36, 0.58)
const SKY_TOP_DAY := Color(0.26, 0.31, 0.36)
const SKY_TOP_NIGHT := Color(0.02, 0.03, 0.07)
const HORIZON_DAY := Color(0.52, 0.50, 0.44)
const HORIZON_DUSK := Color(0.78, 0.46, 0.30)
const HORIZON_NIGHT := Color(0.06, 0.07, 0.12)
const FOG_DAY := Color(0.52, 0.6, 0.64)
const FOG_DUSK := Color(0.45, 0.32, 0.26)
const FOG_NIGHT := Color(0.05, 0.06, 0.10)
# Ground fog particles (unshaded): pale by day, warm at dusk, moonlit blue at night.
const GROUND_FOG_DAY := Color(0.82, 0.84, 0.86)
const GROUND_FOG_DUSK := Color(0.92, 0.72, 0.6)
const GROUND_FOG_NIGHT := Color(0.5, 0.58, 0.82)


func setup(p_sun: DirectionalLight3D, p_env: Environment, p_map: Land) -> void:
	sun = p_sun
	env = p_env
	map = p_map
	sky = (env.sky.sky_material as ProceduralSkyMaterial) if env.sky else null
	moon = DirectionalLight3D.new()
	moon.name = "Moon"
	moon.light_color = MOON
	moon.shadow_enabled = false
	moon.light_energy = 0.0
	moon.tree_entered.connect(_apply)
	sun.get_parent().add_child.call_deferred(moon)
	weather = preload("res://scripts/core/weather/weather.gd").new()
	weather.setup(self)
	add_child(weather)
	_apply()


## How fast the clock runs right now (1 = even): slower by day, faster at
## night, blended over dawn and dusk.
func clock_rate() -> float:
	var h := -cos(time_of_day * TAU)
	var day := smoothstep(-0.12, 0.12, h)
	return lerpf(0.5 / (1.0 - day_share), 0.5 / day_share, day)


func _process(delta: float) -> void:
	if paused or sun == null:
		return
	var speed := 30.0 if can_rush and Input.is_physical_key_pressed(KEY_T) and not DevConsole.is_open() else 1.0
	time_of_day = fmod(time_of_day + delta * speed * clock_rate() / day_length, 1.0)
	_apply()


func _apply() -> void:
	if sun == null:
		return
	var t := time_of_day
	# Sun height: -1 at midnight, +1 at noon.
	var h := -cos(t * TAU)
	var elev := h * deg_to_rad(max_sun_elevation_deg)
	# The sun circles the center once per day.
	var az := t * TAU + PI * 0.25
	var sun_dir := Vector3(cos(az) * cos(elev), sin(elev), sin(az) * cos(elev))
	_point(sun, sun_dir)
	if moon.is_inside_tree():
		_point(moon, Vector3(-sun_dir.x * 0.6, maxf(-sun_dir.y, 0.9), -sun_dir.z * 0.6))

	var day := smoothstep(-0.2, 0.15, h)         # 0 night .. 1 day
	var low := 1.0 - smoothstep(0.05, 0.45, absf(h)) # near the horizon (dawn / dusk)
	night = 1.0 - smoothstep(-0.3, 0.05, h)
	# The fire is lit ahead of the dark (from late afternoon, while the light
	# still fades) and burns on into the morning, well after sunrise.
	var firelight := 1.0 - smoothstep(-0.05, 0.4, h)

	sun.light_energy = 1.55 * smoothstep(-0.04, 0.1, h)
	sun.light_color = SUN_LOW.lerp(SUN_HIGH, smoothstep(0.1, 0.55, h))
	# 0 at noon .. 1 late in the evening, gone with the daylight.
	var evening := (1.0 - smoothstep(0.25, 0.95, h)) * day if t > 0.5 else 0.0
	sun.light_color = sun.light_color.lerp(SUN_EVENING, evening * 0.85)
	sun.light_energy *= 1.0 + 0.25 * evening
	if map != null:
		TOWN_LOOK.daylight(smoothstep(-0.05, 0.4, h))
	sun.visible = sun.light_energy > 0.001
	if is_instance_valid(moon) and moon.is_inside_tree():
		moon.light_energy = (NIGHT_MOON + 1.8 * moonlit) * night
		moon.light_color = MOON.lerp(MOON_FULL, moonlit)
		moon.shadow_enabled = moonlit * night > 0.05
		moon.shadow_opacity = moonlit
		moon.visible = night > 0.01

	env.ambient_light_color = AMB_NIGHT.lerp(AMB_DAY, day).lerp(AMB_EVENING, evening * 0.7)
	env.ambient_light_energy = lerpf(NIGHT_AMBIENT + 0.2 * moonlit, 0.52, day)
	var dusk := low * (1.0 - night * 0.6)
	env.fog_light_color = FOG_NIGHT.lerp(FOG_DAY, day).lerp(FOG_DUSK, dusk * 0.6)
	# Exception to the shared map look (MapLook): the Splintered Bog lies under
	# an overcast sky, the swamp's weather - a dimmer, greyer sun, fuller shade,
	# grey fog and sky, faint sun shafts (TownLook's water follows it).
	var overcast := map != null and map.settings.map_type == LandSettings.MapType.ROCKY_HIGHLANDS
	if overcast:
		sun.light_energy *= 0.67
		sun.light_color = sun.light_color.lerp(Color(0.90, 0.92, 0.94), 0.7)
		env.ambient_light_energy += day * 0.24
		env.fog_light_color = env.fog_light_color.lerp(Color(0.49, 0.52, 0.55), day * 0.7)
	if sky:
		sky.sky_top_color = SKY_TOP_NIGHT.lerp(SKY_TOP_DAY, day)
		var hz := HORIZON_NIGHT.lerp(HORIZON_DAY, day).lerp(HORIZON_DUSK, dusk * 0.7)
		if overcast:
			sky.sky_top_color = sky.sky_top_color.lerp(Color(0.35, 0.39, 0.43), day)
			hz = hz.lerp(Color(0.55, 0.55, 0.54), day)
		sky.sky_horizon_color = hz
		sky.ground_horizon_color = hz
	if map:
		map.set_light_level(lerpf(0.15, 1.0, day), night, firelight)
		# Shafts: strength over the day from the map's curve (only while the sun is up).
		var shafts := map.shaft_amount_at(t) * smoothstep(-0.05, 0.05, h)
		map.set_sun(sun_dir, shafts * (0.25 if overcast else 1.0))
		# Ground fog over water, swamp and forest: each type sets its amount over
		# the day with its own curve (FogEmitter.amount_curve).
		var fog_tint := GROUND_FOG_NIGHT.lerp(GROUND_FOG_DAY, day).lerp(GROUND_FOG_DUSK, dusk * 0.5)
		map.set_ground_fog(t, lerpf(0.42, 1.0, day), fog_tint)
	# Tree leaf highlights follow the sun (and vanish at night).
	TreeCards.material().set_shader_parameter("sun_dir", sun_dir.normalized())
	TreeCards.material().set_shader_parameter("sun_amount", smoothstep(-0.04, 0.1, h) * (1.0 - weather.overcast() if weather else 1.0))
	if weather:
		weather.light()


## Orient a directional light so it shines from `from_dir` toward the center.
static func _point(light: DirectionalLight3D, from_dir: Vector3) -> void:
	if light == null:
		return
	var d := -from_dir.normalized()
	var up := Vector3.UP if absf(d.y) < 0.98 else Vector3.FORWARD
	light.global_basis = Basis.looking_at(d, up)
