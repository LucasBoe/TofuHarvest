extends Node
## The season and the weather picked in the settings (PauseMenu): looks only,
## nothing in the game changes with them, and only the player moves them.
##
## One slider goes once round the year, from today's look (summer) back to
## it. KEYS says what each place on it looks like; in between, it slides.
## Drives the global shader value `season` (pixel.gdshaderinc), the sun
## (DayNightCycle, Weather), the bare trees (Vegetation) and the trails in
## the snow (SnowTracks). Gone from the tree, it leaves everything as without
## it: the Prologue has its own look.

const WEATHER := preload("res://scripts/core/weather/weather.gd")
## [name, place on the slider, season (x autumn, y snow, z spring, w bare
## trees), sun strength, sun colour, how low the sun stays (0..1)].
const KEYS := [
	["Summer", 0.0, Vector4(0, 0, 0, 0), 1.0, Color.WHITE, 0.0],
	["Early autumn", 0.125, Vector4(0.45, 0, 0, 0), 0.97, Color(1.0, 0.96, 0.88), 0.1],
	["Autumn", 0.25, Vector4(1, 0, 0, 0.1), 0.95, Color(1.0, 0.94, 0.84), 0.2],
	["Late autumn", 0.375, Vector4(1, 0, 0, 0.92), 0.86, Color(0.95, 0.96, 0.97), 0.4],
	["First snow", 0.5, Vector4(1, 0.45, 0, 1.0), 0.76, Color(0.93, 0.96, 1.0), 0.6],
	["Deep winter", 0.625, Vector4(0.6, 1, 0, 1.2), 0.72, Color(0.88, 0.94, 1.0), 1.0],
	["Thaw", 0.75, Vector4(0.6, 0.25, 0, 1.2), 0.82, Color(0.94, 0.97, 1.0), 0.6],
	["", 0.8125, Vector4(0, 0, 0.3, 1.0), 0.93, Color(0.98, 1.0, 0.98), 0.3],
	["Spring", 0.875, Vector4(0, 0, 1, 0), 1.0, Color(0.97, 1.0, 0.95), 0.1],
	["Summer", 1.0, Vector4(0, 0, 0, 0), 1.0, Color.WHITE, 0.0],
]
## The noon sun's height in deep winter (degrees).
const LOW_SUN := 24.0
## From here on the branches show through the leaves (tree_cards.gdshader).
const BARE_FROM := 0.34
## The settings' weathers: [saved as, shown as, Weather.Kind, the amount
## it starts at when picked: pretty, and people still easy to see].
const WEATHERS := [
	["none", "None", WEATHER.Kind.CLEAR, 0.0],
	["snow", "Snow", WEATHER.Kind.SNOW, 0.7],
	["blizzard", "Blizzard", WEATHER.Kind.BLIZZARD, 0.4],
	["rain", "Rain", WEATHER.Kind.RAIN, 0.6],
	["storm", "Thunderstorm", WEATHER.Kind.STORM, 0.5],
	["fog", "Fog", WEATHER.Kind.FOG, 0.4],
	["wind", "Autumn wind", WEATHER.Kind.LEAVES, 0.8],
]

var map: Land
var place := 0.0
var _weather := "none"
var _amount := 0.7
var _cycle: DayNightCycle
var _high_sun := 42.0


func _init(p_map: Land) -> void:
	map = p_map
	name = "SeasonLook"


## The day / night cycle is up: from now on the light follows too.
func bind(cycle: DayNightCycle, player: Node3D) -> void:
	_cycle = cycle
	_high_sun = cycle.max_sun_elevation_deg
	cycle.weather.keep_clear = player
	set_place(place)
	_set_weather(true)


func _exit_tree() -> void:
	RenderingServer.global_shader_parameter_set("season", Vector4.ZERO)
	RenderingServer.global_shader_parameter_set("weather_now", Vector4.ZERO)


## The nearest named place on the slider.
static func title(at: float) -> String:
	var best := ""
	var d := INF
	for k: Array in KEYS:
		if k[0] != "" and absf(k[1] - at) < d:
			d = absf(k[1] - at)
			best = k[0]
	return best


## Slider at `p` (0..1).
func set_place(p: float) -> void:
	place = clampf(p, 0.0, 1.0)
	var i := 1
	while i < KEYS.size() - 1 and float(KEYS[i][1]) < place:
		i += 1
	var a: Array = KEYS[i - 1]
	var b: Array = KEYS[i]
	var f := inverse_lerp(a[1], b[1], place)
	var s: Vector4 = (a[2] as Vector4).lerp(b[2], f)
	RenderingServer.global_shader_parameter_set("season", s)
	map.season_changed(s.y, s.w > BARE_FROM)
	if _cycle:
		_cycle.max_sun_elevation_deg = lerpf(_high_sun, LOW_SUN, lerpf(a[5], b[5], f))
		_cycle.weather.sun_scale = lerpf(a[3], b[3], f)
		_cycle.weather.sun_tint = (a[4] as Color).lerp(b[4], f)
		_cycle._apply()


static func start_amount(id: String) -> float:
	for w: Array in WEATHERS:
		if w[0] == id:
			return w[3]
	return 0.0


func set_weather(id: String) -> void:
	_weather = id
	_set_weather()


func set_amount(v: float) -> void:
	_amount = v
	_set_weather()


func _set_weather(at_once := false) -> void:
	if _cycle == null:
		return
	for w: Array in WEATHERS:
		if w[0] == _weather:
			_cycle.weather.set_weather(w[2], _amount, at_once)


func _process(_delta: float) -> void:
	if _cycle:
		map.snow_tracks.falling = _cycle.weather.snowfall()
