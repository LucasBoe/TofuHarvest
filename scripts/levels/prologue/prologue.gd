extends Level
## Prologue: an autumn courtyard before a gothic doorway at dusk. A hooded
## figure waits in the light of a rune circle; the player rides in from the
## open south side. Through the door: the library, and through it the
## balcony over the burning city. Built from level props
## (scenes/levels/prologue.tscn) on the shared Level stack: same player,
## controls and camera as Chapter I.

@onready var figure: LevelFigure = $Court/Figure
@onready var dais: RuneDais = $Court/Dais
@onready var rune_circle: RuneDais = $Library/RuneCircle
@onready var tower_circle: RuneDais = $Library/TowerCircle
@onready var cutaways: CutawayZones = $Cutaways
@onready var sun: DirectionalLight3D = $Sun
@onready var env: Environment = ($WorldEnvironment as WorldEnvironment).environment

## The player on foot: his sheet (FigureSheet) - walking (frame 0 also
## standing), his sword strokes.
const PLAYER_ON_FOOT := preload("res://sprites/characters/player_on_foot.png")
## His portrait on foot (PlayerPortrait's card, the FocusMarker's pin).
const PLAYER_PORTRAIT := preload("res://sprites/characters/player_portrait_no_horse.png")
const PLAYER_CELL := Vector2i(15, 13)
const PLAYER_ROWS: PackedStringArray = ["walk", "attack", "throw"]
## His footsteps: indoors (the rotunda, library and pit) and outdoors, each
## set's loudness evened out (the outdoor files are some 20 dB quieter).
const STEPS_INDOOR := ["res://audio/step_indoor1.wav", "res://audio/step_indoor2.wav",
	"res://audio/step_indoor3.wav", "res://audio/step_indoor4.wav"]
const STEPS_OUTDOOR := ["res://audio/step_outdoor1.wav", "res://audio/step_outdoor2.wav",
	"res://audio/step_outdoor3.wav"]
const STEP_INDOOR_DB := -13.0
const STEP_OUTDOOR_DB := 8.0

## The library: candlelight and the rune circle under the hall's roof - a
## low, warm ambient and the sun all but shut out (`LIBRARY_SUN` of its
## strength outside), so the candles, fires and the evening light breaking
## in through the windows carry it (PrologueMood's glow, beams and the light
## where they land); a warm, strong grade - deep shadows, glowing lights -
## and the dusty air's haze (stronger bloom, from dimmer lights, over all).
const LIBRARY_AMBIENT := Color(0.72, 0.58, 0.24)
const LIBRARY_AMBIENT_ENERGY := 0.32
const LIBRARY_SUN := 0.15
const LIBRARY_BACKGROUND := Color(0.03, 0.012, 0.005)
const LIBRARY_CONTRAST := 1.1
const LIBRARY_SATURATION := 1.32
const LIBRARY_GLOW := 1.1
const LIBRARY_GLOW_THRESHOLD := 0.6
const LIBRARY_BLOOM := 0.16
## The library's rune circles light this much of what they would (their
## runes glow as bright): pools in the dark, not a lit hall.
const LIBRARY_CIRCLE := 0.7
## The balcony: the low sun behind the burning city, light coming at the
## camera; dusk-violet sky.
const BALCONY_SUN_COLOR := Color(1.0, 0.6, 0.38)
const BALCONY_SUN_ENERGY := 1.7
const BALCONY_SUN_TRAVEL := Vector3(-0.35, -0.5, 0.79)
const BALCONY_AMBIENT := Color(0.62, 0.44, 0.5)
const BALCONY_AMBIENT_ENERGY := 0.6
const BALCONY_BACKGROUND := Color(0.17, 0.1, 0.26)
const BALCONY_CONTRAST := 1.12
const BALCONY_SATURATION := 1.06
## The city's fires flicker in the low sun's light (fraction of it).
const BALCONY_FIRE_FLICKER := 0.12
## As the story grows ominous (0..1, `ominous`) the library and the terrace
## darken and cool: their ambient goes toward these, less saturated, the
## sunset redder, the library's rune circles dim (and PrologueMood: the
## candles gutter, the murk deepens and chills, the window light reddens).
const OMINOUS_LIBRARY_AMBIENT := Color(0.34, 0.36, 0.52)
const OMINOUS_LIBRARY_AMBIENT_ENERGY := 0.46
const OMINOUS_LIBRARY_SATURATION := 0.78
const OMINOUS_LIBRARY_CONTRAST := 1.2
const OMINOUS_BALCONY_AMBIENT := Color(0.44, 0.32, 0.46)
const OMINOUS_BALCONY_AMBIENT_ENERGY := 0.5
const OMINOUS_SUN_COLOR := Color(1.0, 0.46, 0.3)
const OMINOUS_CIRCLE_DIM := 0.55
## On the balcony the camera looks out past the player: he sits this far
## (fraction of the view's height) below the middle of the screen.
const BALCONY_LOOK_OUT := 0.3
## In the widest views less: the painted sky ends above.
const WIDE_LOOK_OUT := 0.23
## The garden (east of the court: GARDEN_AREA, world xz) in the late
## afternoon - a low golden sun over its east wall (PrologueMood's
## sun_travel: long shadows, its rays over the wall), a warm, soft grade.
## The court keeps the scene's own light.
const GARDEN_AREA := Rect2(14.0, -15.0, 42.0, 35.5)
const GARDEN_SUN_COLOR := Color(1.0, 0.72, 0.42)
const GARDEN_SUN_ENERGY := 2.7
const GARDEN_AMBIENT := Color(0.42, 0.42, 0.52)
const GARDEN_AMBIENT_ENERGY := 0.16
const GARDEN_CONTRAST := 1.1
const GARDEN_SATURATION := 1.0
## How far the view turns (each way) and tilts (lower, steeper) by hand from
## the opening one, degrees: past it the world's end shows - sky beyond the
## castle's walls, and on the terrace the edges of the painted city (a picture
## square to the opening view: Vista). Less in the widest views (from
## WIDE_FROM to WIDE_TO, the view's height) - they reach past the walls sooner.
## The terrace's while the camera goes from TERRACE_FROM to TERRACE_TO (z).
const TURN := 15.0
const TILT := Vector2(-12.0, 3.0)
const WIDE_TURN := 8.0
const WIDE_TILT := Vector2(-12.0, 0.0)
const TERRACE_TURN := 5.0
const TERRACE_TILT := Vector2(-5.0, 0.0)
const WIDE_TERRACE_TURN := 2.0
const WIDE_TERRACE_TILT := Vector2(-2.0, 0.0)
const WIDE_FROM := 19.0
const WIDE_TO := 32.0
const TERRACE_FROM := -44.0
const TERRACE_TO := -58.0
## Seconds to blend from one mood to the next.
const MOOD_TIME := 0.8

var _flicker := FastNoiseLite.new()
var _t := 0.0
var _court := {}        # the court's light, as the scene sets it
var _library := 0.0     # mood weights, eased
var _balcony := 0.0
var _garden := 0.0
var _framed := false


## The story, beat by beat (PrologueFlow; its places and people are under
## the scene's "Flow" node).
var story: PrologueFlow
## How ominous it has grown, 0..1: the story raises it on the way up
## through the library (1 on the terrace); the mood follows it.
var ominous := 0.0
var _steps_in: AudioStreamRandomizer
var _steps_out: AudioStreamRandomizer


func _level_ready() -> void:
	# The library's floors stack (a pit, bridges over it): the ground goes
	# by the player's height - and so does the camera while it follows him.
	(ground as GridGround).ref_node = player
	rig.ground_height = _rig_height
	# In the palace he goes on foot (his horse is in the stables).
	player.go_on_foot(PLAYER_ON_FOOT, PLAYER_CELL, PLAYER_ROWS)
	_steps_in = _steps(STEPS_INDOOR)
	_steps_out = _steps(STEPS_OUTDOOR)
	audio.register_3d(player.feet_player())
	story = PrologueFlow.new()
	story.name = "Story"
	add_child(story)
	story.setup(self)
	# The screen edge pans Chapter I only: here a mouse resting on the
	# window's edge would pull the camera off him unnoticed.
	rig.edge_scroll = false
	# His card top right, as in Chapter I: the camera lock shows on it
	# (hidden in cutscenes and talks).
	var portrait := PlayerPortrait.new()
	portrait.name = "PlayerPortrait"
	portrait.player = player
	portrait.lord_art = PLAYER_PORTRAIT
	portrait.show_pack = false
	portrait.hide_when = func() -> bool: return not controls.enabled or story.hud.cinema()
	ui.add_child(portrait)
	audio.add_loop("ambient_open_night_loop", -16.0)
	audio.add_loop("ambient_far_wind_loop", -26.0)
	_flicker.frequency = 0.6
	_court = {
		"sun": sun.global_basis.get_rotation_quaternion(), "sun_color": sun.light_color,
		"sun_energy": sun.light_energy, "ambient": env.ambient_light_color,
		"ambient_energy": env.ambient_light_energy, "background": env.background_color,
		"fog": env.fog_height_density, "glow": env.glow_intensity,
		"glow_threshold": env.glow_hdr_threshold, "bloom": env.glow_bloom,
	}


## The story's beats for the dev console (`beat`, `skip`: PrologueFlow
## starts at any of them with --beat=<name>).
func dev_beats() -> PackedStringArray:
	return PackedStringArray(PrologueFlow.BEATS)


func dev_beat() -> String:
	return story.beat if story else ""


## The height the camera rides at near p: the player's while it follows
## him - the rig averages the ground round it, and beside a bridge or a
## tier's edge that mixes floors up to 16 m apart, leaving him high or low
## on the screen; panned away, the ground's (as the player stands).
func _rig_height(p: Vector2) -> float:
	if rig.following and is_instance_valid(player):
		return player.global_position.y - 0.05
	return ground.height_at(p)


func _process(delta: float) -> void:
	super._process(delta)
	# The circles' light breathes a little.
	_t += delta
	var breath := 1.0 + 0.08 * _flicker.get_noise_1d(_t * 10.0)
	for d: RuneDais in [dais, rune_circle, tower_circle]:
		var l := d.light()
		if l:
			# The library's circles dim as the story grows ominous.
			var dim := 1.0 if d == dais else LIBRARY_CIRCLE * lerpf(1.0, OMINOUS_CIRCLE_DIM, ominous)
			l.light_energy = d.light_energy * breath * dim
	_update_mood(delta)
	_limit_view()
	var indoors := cutaways.is_inside("library") or cutaways.is_inside("rotunda") or cutaways.is_inside("pit")
	player.set_steps(_steps_in if indoors else _steps_out, STEP_INDOOR_DB if indoors else STEP_OUTDOOR_DB)


## A set of footsteps, one picked at random per step (never twice running).
static func _steps(paths: Array) -> AudioStreamRandomizer:
	var r := AudioStreamRandomizer.new()
	r.playback_mode = AudioStreamRandomizer.PLAYBACK_RANDOM_NO_REPEATS
	r.random_pitch = 1.08
	r.random_volume_offset_db = 2.0
	for path: String in paths:
		r.add_stream(-1, load(path))
	return r


## Keeps the view from turning or tilting to where the world ends (TURN).
func _limit_view() -> void:
	var wide := _wide()
	var near := smoothstep(0.0, 1.0, inverse_lerp(TERRACE_FROM, TERRACE_TO, rig.position.z))
	rig.turn_range = deg_to_rad(lerpf(lerpf(TURN, WIDE_TURN, wide), lerpf(TERRACE_TURN, WIDE_TERRACE_TURN, wide), near))
	rig.tilt_range = TILT.lerp(WIDE_TILT, wide).lerp(TERRACE_TILT.lerp(WIDE_TERRACE_TILT, wide), near) * (PI / 180.0)


## How wide the view is, 0..1 from WIDE_FROM to WIDE_TO.
func _wide() -> float:
	return clampf(inverse_lerp(WIDE_FROM, WIDE_TO, rig.target_zoom), 0.0, 1.0)


## Eases the light between the court, the library and the balcony as the
## player goes from one to the next, and on the balcony turns the camera's
## look out over the city.
func _update_mood(delta: float) -> void:
	if _court.is_empty():
		return
	var step := delta / MOOD_TIME
	var inside := cutaways.is_inside("library") or cutaways.is_inside("rotunda") or cutaways.is_inside("pit")
	_library = move_toward(_library, 1.0 if inside else 0.0, step)
	_balcony = move_toward(_balcony, 1.0 if cutaways.is_inside("balcony") else 0.0, step)
	var in_garden := not inside and player != null \
		and GARDEN_AREA.has_point(Vector2(player.global_position.x, player.global_position.z))
	_garden = move_toward(_garden, 1.0 if in_garden else 0.0, step)
	var l := smoothstep(0.0, 1.0, _library)
	var b := smoothstep(0.0, 1.0, _balcony)
	var gd := smoothstep(0.0, 1.0, _garden)
	var mood := get_node_or_null("Mood") as PrologueMood
	# Outdoors: the court's light, or the garden's.
	var garden_travel := mood.sun_travel if mood else BALCONY_SUN_TRAVEL
	var garden_sun := Basis.looking_at(garden_travel.normalized(), Vector3.UP).get_rotation_quaternion()
	var out_sun := (_court.sun as Quaternion).slerp(garden_sun, gd)
	var out_color := (_court.sun_color as Color).lerp(GARDEN_SUN_COLOR, gd)
	var out_energy := lerpf(_court.sun_energy, GARDEN_SUN_ENERGY, gd)
	var out_ambient := (_court.ambient as Color).lerp(GARDEN_AMBIENT, gd)
	var out_ambient_energy := lerpf(_court.ambient_energy, GARDEN_AMBIENT_ENERGY, gd)
	var low_sun := Basis.looking_at(BALCONY_SUN_TRAVEL.normalized(), Vector3.UP).get_rotation_quaternion()
	sun.global_basis = Basis(out_sun.slerp(low_sun, b))
	# The library and the terrace as ominous as the story has grown.
	var o := clampf(ominous, 0.0, 1.0)
	var lib_ambient := LIBRARY_AMBIENT.lerp(OMINOUS_LIBRARY_AMBIENT, o)
	var lib_energy := lerpf(LIBRARY_AMBIENT_ENERGY, OMINOUS_LIBRARY_AMBIENT_ENERGY, o)
	var bal_ambient := BALCONY_AMBIENT.lerp(OMINOUS_BALCONY_AMBIENT, o)
	var bal_energy := lerpf(BALCONY_AMBIENT_ENERGY, OMINOUS_BALCONY_AMBIENT_ENERGY, o)
	sun.light_color = out_color.lerp(BALCONY_SUN_COLOR.lerp(OMINOUS_SUN_COLOR, o), b)
	# On the balcony the city's fires flicker in its light.
	var fire := 1.0 + BALCONY_FIRE_FLICKER * b * _flicker.get_noise_1d(_t * 4.0 + 50.0)
	var sun_in := lerpf(out_energy, _court.sun_energy * LIBRARY_SUN, l)
	sun.light_energy = lerpf(sun_in, BALCONY_SUN_ENERGY, b) * fire
	env.ambient_light_color = out_ambient.lerp(lib_ambient, l).lerp(bal_ambient, b)
	env.ambient_light_energy = lerpf(lerpf(out_ambient_energy, lib_energy, l), bal_energy, b)
	env.background_color = (_court.background as Color).lerp(LIBRARY_BACKGROUND, l).lerp(BALCONY_BACKGROUND, b)
	if not _court.has("contrast"):
		_court.contrast = env.adjustment_contrast
		_court.saturation = env.adjustment_saturation
	var lib_contrast := lerpf(LIBRARY_CONTRAST, OMINOUS_LIBRARY_CONTRAST, o)
	var lib_saturation := lerpf(LIBRARY_SATURATION, OMINOUS_LIBRARY_SATURATION, o)
	var out_contrast := lerpf(_court.contrast, GARDEN_CONTRAST, gd)
	var out_saturation := lerpf(_court.saturation, GARDEN_SATURATION, gd)
	env.adjustment_contrast = lerpf(lerpf(out_contrast, lib_contrast, l), BALCONY_CONTRAST, b)
	env.adjustment_saturation = lerpf(lerpf(out_saturation, lib_saturation, l), BALCONY_SATURATION, b)
	env.glow_intensity = lerpf(_court.glow, LIBRARY_GLOW, l)
	env.glow_hdr_threshold = lerpf(_court.glow_threshold, LIBRARY_GLOW_THRESHOLD, l)
	env.glow_bloom = lerpf(_court.bloom, LIBRARY_BLOOM, l)
	# The mist stays at its scene height. Ease it out as the player enters the library.
	env.fog_height_density = lerpf(_court.fog, 0.0, l)
	# Candle and fire light, the murk below, window light, embers, leaves.
	if mood:
		mood.apply(l, b, delta, o, gd)
	if story and story.look_at != Vector2.INF:
		# The story stages a moment: the camera holds where it says.
		rig.frame(story.look_at, 0.0)
		_framed = true
	elif b > 0.0 and player:
		rig.frame(Vector2(player.global_position.x, player.global_position.z), lerpf(BALCONY_LOOK_OUT, WIDE_LOOK_OUT, _wide()) * b)
		_framed = true
	elif _framed:
		rig.unframe()
		_framed = false
