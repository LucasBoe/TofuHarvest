class_name AudioManager
extends LevelAudio
## Chapter I's sound (res://audio), on top of a level's (LevelAudio: the
## listener, positional range, UI sounds); setup_world() once the day / night
## cycle is up:
##   - daytime meadow and forest ambience, and a nighttime loop in open land
##     (quieter far out)
##   - wind ambience that fades in with the clouds at the farthest zoom
##   - hover tick, click plop, building-placed sound
##   - the music crossfading from the day's track to the night's
##     (Level.music, Level.night_music) by the time of day (music_night)
##   - positional (3D) world sounds: the central fire, woodcutters' axe strokes,
##     builders' hammer knocks, the rider's horse, and the swamp monsters' wing
##     flaps (players they own). They fade as you zoom out: the listener
##     rises from the camera's focus toward the camera (LevelAudio).

var map: Land

var _day_night: DayNightCycle
var _meadow: AudioStreamPlayer
var _forest: AudioStreamPlayer
var _open_night: AudioStreamPlayer
var _wind: AudioStreamPlayer
var _fire_sound: AudioStreamPlayer3D
## Pool of positional chop players (several woodcutters at once).
var _chops: Array[AudioStreamPlayer3D] = []
## Builders' hammer knocks: the first chop of tree-chop.wav (the file holds
## five, ~0.45 s apart), pitched up into a short knock and cut off before the
## next one. Its own pool, with the time each player is cut off (msec).
const HAMMER_POOL := 6
const HAMMER_LEN := 0.22
const HAMMER_DB := -6.0
var _hammers: Array[AudioStreamPlayer3D] = []
var _hammer_stop: Array[int] = []
var _forest_mix := 0.0
## Separate pools keep simultaneous combat hits audible and survive unit deaths.
const DAMAGE_POOL := 6
var _damage_players: Dictionary = {}
## The clan hall's bells ring the night in, once it is dark (night this far
## up, DayNightCycle.night); again the next night once it was morning again
## (night under BELLS_DAY, before noon).
const BELLS_DB := -4.0
const BELLS_DARK := 0.98
const BELLS_DAY := 0.5
var _bells: AudioStreamPlayer3D
## The bells ring (the sky clock glows: SkyClock).
signal bells_rang
var _dark := false
## The lake: a 2D loop by how much water the view holds (sampled like the
## forest share); quieter at night, as the meadow's day sounds are.
const LAKE_DB := -3.0
const LAKE_NIGHT := 0.6
var _lake: AudioStreamPlayer
var _lake_mix := 0.0
## Each boat's own sounds (Boats.fleet; made as boats are launched, freed
## with them): the lap of the water on its hull at rest, the rush of water
## along it under way (by its speed), and the oars (by how hard it rows; the
## punt has none). Boat -> [lap, rush, oars]. dB at full; a big hull is
## louder (BOAT_SIZE_DB per unit of length over the punt's).
const BOAT_LAP_DB := -12.0
const BOAT_RUSH_DB := -8.0
const BOAT_ROW_DB := -9.0
const BOAT_SIZE_DB := 0.5
var _boat_sounds: Dictionary = {}


## The world's ambience and sounds (after LevelAudio.setup).
func setup_world(p_map: Land, p_day_night: DayNightCycle) -> void:
	map = p_map
	_day_night = p_day_night
	_meadow = add_loop("ambient_meadow_loop", -60.0)
	_forest = add_loop("ambient_forest_loop", -60.0)
	_open_night = add_loop("ambient_open_night_loop", -60.0)
	_wind = add_loop("ambient_far_wind_loop", -INF)
	_lake = add_loop("lake_ambient", -60.0)
	_sfx.builder_placing = add_loop("builder_placing", -6.0, false)
	_fire_sound = AudioStreamPlayer3D.new()
	_fire_sound.name = "FireSound"
	_fire_sound.stream = load(DIR + "fire_loop.wav")
	_fire_sound.volume_linear = 0.0
	_fire_sound.max_db = 0.0
	map.add_child(_fire_sound)
	register_3d(_fire_sound)
	_sync_fire()
	map.generated.connect(func(_stats: Dictionary) -> void: _sync_fire())
	for i in 4:
		var p := AudioStreamPlayer3D.new()
		p.stream = load(DIR + "tree-chop.wav")
		p.volume_db = -2.0
		map.add_child(p)
		register_3d(p)
		_chops.append(p)
	for i in HAMMER_POOL:
		var p := AudioStreamPlayer3D.new()
		p.stream = load(DIR + "tree-chop.wav")
		p.volume_db = HAMMER_DB
		map.add_child(p)
		register_3d(p)
		_hammers.append(p)
		_hammer_stop.append(0)
	map.spearmen().struck.connect(_on_struck)
	for sound: String in ["npc_hit", "monster_shreak", "monster_hit"]:
		var players: Array[AudioStreamPlayer3D] = []
		for i in DAMAGE_POOL:
			var p := AudioStreamPlayer3D.new()
			p.stream = load(DIR + ("npc_hit" if sound == "monster_hit" else sound) + ".wav")
			p.volume_db = -6.0
			map.add_child(p)
			register_3d(p)
			players.append(p)
		_damage_players[sound] = players
	for f in map.folks():
		_hear_folk(f)
	map.town_joined.connect(func(t: Settlement) -> void: _hear_folk(t.villagers))
	map.spearmen().damaged.connect(func(pos: Vector2) -> void: _on_damage("npc_hit", pos))
	map.monsters().damaged.connect(func(pos: Vector2) -> void:
		_on_damage("monster_shreak", pos)
		_on_damage("monster_hit", pos))
	# Nests: a monster comes out of one shrieking; a poke; one collapsing.
	map.monsters().shrieked.connect(func(pos: Vector2) -> void: _on_damage("monster_shreak", pos))
	map.nests().damaged.connect(func(pos: Vector2) -> void: _on_damage("monster_hit", pos))
	map.nests().destroyed.connect(func(n: Nests.Nest) -> void:
		_on_damage("monster_shreak", n.pos)
		_on_damage("npc_hit", n.pos))
	map.hovered_cell_changed.connect(func(c: Cell) -> void:
		if c != null:
			play("hover"))
	_bells = AudioStreamPlayer3D.new()
	_bells.name = "NightBells"
	_bells.stream = load(DIR + "night_bells.wav")
	_bells.volume_db = BELLS_DB
	map.add_child(_bells)
	register_3d(_bells)
	_dark = _day_night.night >= BELLS_DARK # (a game begun at night: no bells)


## A settlement's people at work, and hurt.
func _hear_folk(folk: Villagers) -> void:
	folk.chop.connect(_on_chop)
	folk.hammered.connect(_on_hammer)
	folk.knocked.connect(_on_hammer)
	folk.dug.connect(_on_dug)
	folk.forged.connect(clang) # (the smith's strokes at the anvil)
	folk.sawed.connect(_on_sawed)
	folk.damaged.connect(func(pos: Vector2) -> void: _on_damage("npc_hit", pos))


func _sync_fire() -> void:
	if map.village().hearth_cell < 0:
		_fire_sound.stop()
		return
	_fire_sound.global_position = map.fire_position() + Vector3.UP
	if not _fire_sound.playing:
		_fire_sound.play()


func _process(delta: float) -> void:
	super._process(delta) # the listener and the positional players' range
	var now := Time.get_ticks_msec()
	for i in _hammers.size():
		if _hammers[i].playing and now >= _hammer_stop[i]:
			_hammers[i].stop() # only the first knock of the file
	if map == null or map.overlay.biome_texture == null:
		return
	var center := Vector2(rig.global_position.x, rig.global_position.z)
	# Forest share around the view center (a few samples).
	var r := rig.camera.size * 0.35
	var forest_at_center := map.overlay.sample_biome(center).r
	var f := forest_at_center
	for o in [Vector2(r, 0), Vector2(-r, 0), Vector2(0, r), Vector2(0, -r)]:
		f += map.overlay.sample_biome(center + o).r
	f /= 5.0
	_forest_mix = lerpf(_forest_mix, f, 1.0 - exp(-1.5 * delta))
	# Water share round the view center (the same samples, a little wider).
	var gen := map.generator
	var w := 0.0
	for o in [Vector2.ZERO, Vector2(r, 0), Vector2(-r, 0), Vector2(0, r), Vector2(0, -r),
			Vector2(r, r) * 0.7, Vector2(-r, r) * 0.7, Vector2(r, -r) * 0.7, Vector2(-r, -r) * 0.7]:
		if gen.is_water(center + o * 1.3, 0.0):
			w += 1.0
	_lake_mix = lerpf(_lake_mix, w / 9.0, 1.0 - exp(-1.5 * delta))
	# Zoomed far out -> quieter ambience.
	var near := 1.0 - rig.regular_zoom_fraction(rig.camera.size)
	var amb := lerpf(0.35, 0.8, near) * db_to_linear(-6.0)
	var night := _day_night.night
	var day_gain := amb * (1.0 - night)
	# Lush forest interiors reach 0.6 on this mask and dense forests reach 1.0.
	var open_land := 1.0 - smoothstep(0.0, 0.6, forest_at_center)
	_meadow.volume_linear = day_gain * (1.0 - _forest_mix)
	_forest.volume_linear = day_gain * _forest_mix
	_open_night.volume_linear = amb * night * open_land
	# The lake under the land's sounds: more of it, the more water in view.
	_lake.volume_linear = amb * db_to_linear(LAKE_DB) * smoothstep(0.0, 0.7, _lake_mix) \
		* lerpf(1.0, LAKE_NIGHT, night)
	_sync_boats(rig.far_zoom_blend())
	if night >= BELLS_DARK and not _dark:
		_dark = true
		_ring_bells()
	elif night < BELLS_DAY and _day_night.time_of_day < 0.5: # (morning, not dusk: a level may
		_dark = false # ring them before full dark - raid_shelter.gd - and they ring once a night)
	var far_zoom := rig.far_zoom_blend()
	_wind.volume_linear = db_to_linear(-15.0) * far_zoom
	var fire_db := lerpf(-19.0, -13.0, map.heat().night)
	if map.settlements.size() > 1: # (the settlements' fires: the nearest is heard)
		_fire_sound.global_position = map.town_near(center).fire.global_position + Vector3.UP
	_fire_sound.volume_linear = db_to_linear(fire_db) * (1.0 - far_zoom)
	set_music_night(music_night(_day_night.time_of_day))


## Each boat's sounds at its hull, made for a new boat and freed with a
## gone one; their loudness follows its way and its oars (Boats.Boat).
func _sync_boats(far_zoom: float) -> void:
	# The clan's boats, and another town's (Aremol).
	var whose := {}
	for bs: Variant in map.folks().map(func(f: Villagers) -> Boats: return f.boats) + [map.village().town_boats]:
		if is_instance_valid(bs):
			for b in (bs as Boats).fleet:
				whose[b] = bs
	for b: Variant in _boat_sounds.keys():
		if not whose.has(b) or not is_instance_valid((b as Boats.Boat).node):
			for p: AudioStreamPlayer3D in _boat_sounds[b]:
				_spatial.erase(p)
				p.queue_free()
			_boat_sounds.erase(b)
	for b: Boats.Boat in whose:
		var boats: Boats = whose[b]
		if b.node == null or not is_instance_valid(b.node):
			continue
		if not _boat_sounds.has(b):
			var made: Array[AudioStreamPlayer3D] = []
			for n: String in ["waves_on_boat", "waves_on_boat_moving", "rowing"]:
				var p := AudioStreamPlayer3D.new()
				p.stream = load(DIR + n + ".wav")
				p.volume_linear = 0.0
				p.max_db = 0.0
				map.add_child(p)
				register_3d(p)
				# (each boat from its own place in the loop: no two in phase)
				p.play(randf() * maxf(p.stream.get_length() - 0.1, 0.0))
				made.append(p)
			_boat_sounds[b] = made
		var ps: Array = _boat_sounds[b]
		var at := b.node.global_position + Vector3.UP * 0.3
		var size_db := BOAT_SIZE_DB * maxf(boats.hull_length(b) - 6.0, 0.0)
		var top := float(Boats.SPECS[b.kind].speed)
		var way := clampf(b.speed / maxf(top, 0.01), 0.0, 1.0)
		var near := 1.0 - far_zoom
		var lap := ps[0] as AudioStreamPlayer3D
		var rush := ps[1] as AudioStreamPlayer3D
		var row := ps[2] as AudioStreamPlayer3D
		for p: AudioStreamPlayer3D in ps:
			p.global_position = at
		lap.volume_linear = db_to_linear(BOAT_LAP_DB + size_db) * (1.0 - 0.6 * way) * near
		rush.volume_linear = db_to_linear(BOAT_RUSH_DB + size_db) * smoothstep(0.05, 0.7, way) * near
		rush.pitch_scale = lerpf(0.9, 1.08, way)
		var oars := 0.0 if Boats.model_of(b.kind) == &"punt" or b.oars.is_empty() else b.rowing
		row.volume_linear = db_to_linear(BOAT_ROW_DB + size_db) * oars * near
		# (the strokes on screen: Boats.STROKE_RATE a second at full way)
		row.pitch_scale = lerpf(0.92, 1.06, way)


## Dark has come: the bells ring from the clan hall (none standing: none).
func _ring_bells() -> void:
	for b in map.village().buildings:
		if b.def_id == "clan_hall" and is_instance_valid(b.node):
			_bells.global_position = b.node.global_position + Vector3.UP * 3.0
			_bells.play()
			bells_rang.emit()
			return


## How far the music is over to the night track (0..1) at time of day `t`:
## slowly, by the sun's height - from late afternoon (0.3) until it is
## dark (-0.35), back the same way at dawn. About 20 s each way at the
## clock's normal pace (the night itself is about a minute).
static func music_night(t: float) -> float:
	return 1.0 - smoothstep(-0.35, 0.3, -cos(t * TAU))


## A woodcutter's axe stroke at `pos`: played there (positional).
## A builder's hammer lands at map position pos: one short knock there.
func _on_hammer(pos: Vector2) -> void:
	_knock(pos, randf_range(1.45, 1.7), HAMMER_DB)


## Earth thrown off a spade (onto a fire: Villagers.dug): no knock - the
## story plays the fire's hiss and steam for it (RoadHome: FireOut.beat).
func _on_dug(_pos: Vector2) -> void:
	pass


## A spearman's work (Spearmen.struck): his hammer as a builder's; a branch
## snapped off a tree, a light high crack; a load set down, a dull knock.
func _on_struck(kind: String, pos: Vector2) -> void:
	if ENGINE.has(kind) and _engine(kind, pos):
		return
	match kind:
		"hammer":
			_on_hammer(pos)
		"snap":
			_knock(pos, randf_range(2.1, 2.5), HAMMER_DB - 3.0)
		"put":
			_knock(pos, randf_range(0.7, 0.85), HAMMER_DB - 2.0)
		"ram", "loose": # (a battering ram lands, a trebuchet's arm stops: deep, with the wood's crack over it)
			_knock(pos, randf_range(0.42, 0.48), HAMMER_DB + 3.0)
			_knock(pos, randf_range(0.8, 0.95), HAMMER_DB - 2.0)
		"throw": # (a trebuchet's weight let go: wood creaking)
			_knock(pos, randf_range(0.6, 0.68), HAMMER_DB)
		"winch": # (its winch's pawl drops in after a pull)
			_knock(pos, randf_range(1.15, 1.3), HAMMER_DB - 9.0)
		"stone", "crash": # (its stone comes down, on the ground or on what stands there)
			_knock(pos, randf_range(0.3, 0.36), HAMMER_DB + 5.0)
			_knock(pos, randf_range(0.65, 0.8), HAMMER_DB)
		"thud": # (its trunk falls to the ground)
			_knock(pos, randf_range(0.5, 0.58), HAMMER_DB - 1.0)


## A trebuchet's own sounds (docs/sounds.md): what is heard -> [file name, dB].
## Recordings are taken as they are: audio/trebuchet_throw1.wav, ..2.wav (at
## most ENGINE_OWN, any but the last one again). Without any, the knocks of
## _on_struck stand in for some, the others are silent.
const ENGINE := {
	"roll": ["trebuchet_roll", -10.0],
	"props": ["trebuchet_set_up", -8.0],
	"winch": ["trebuchet_winch", -10.0],
	"load": ["trebuchet_load", -8.0],
	"throw": ["trebuchet_throw", -5.0],
	"loose": ["trebuchet_loose", -4.0],
	"stone": ["trebuchet_land", -3.0],
	"crash": ["trebuchet_crash", -2.0],
}
const ENGINE_OWN := 8
const ENGINE_POOL := 6
var _engine_files: Dictionary = {} # (file name -> its recordings)
var _engine_last: Dictionary = {}
var _engine_players: Array[AudioStreamPlayer3D] = []


## Plays the recording of `kind` at `pos`. False: there is none.
func _engine(kind: String, pos: Vector2) -> bool:
	if map == null:
		return false
	var file: String = ENGINE[kind][0]
	if not _engine_files.has(file):
		var found: Array[AudioStream] = []
		while found.size() < ENGINE_OWN and ResourceLoader.exists(DIR + "%s%d.wav" % [file, found.size() + 1]):
			found.append(load(DIR + "%s%d.wav" % [file, found.size() + 1]))
		_engine_files[file] = found
	var own: Array[AudioStream] = _engine_files[file]
	if own.is_empty():
		return false
	if _engine_players.is_empty():
		for i in ENGINE_POOL:
			var made := AudioStreamPlayer3D.new()
			made.name = "Engine%d" % i
			map.add_child(made)
			register_3d(made)
			_engine_players.append(made)
	for p in _engine_players:
		if p.playing:
			continue
		var k := randi() % own.size()
		if own.size() > 1 and k == int(_engine_last.get(file, -1)):
			k = (k + 1) % own.size()
		_engine_last[file] = k
		p.stream = own[k]
		p.global_position = Vector3(pos.x, map.generator.surface_at(pos) + 0.5, pos.y)
		p.pitch_scale = randf_range(0.95, 1.05)
		p.volume_db = float(ENGINE[kind][1]) + randf_range(-1.0, 1.0)
		p.play()
		break
	return true


## A smith's hammer on the anvil at map position pos (Chapter I's smithy,
## Smithy): the swords' clash cut to CLANG_LEN and pitched up - a short,
## bright clang. Its own small pool, made on the first. Recordings of a real
## one take its place as they are: audio/anvil1.wav, anvil2.wav, ... (CLANG_OWN
## of them at most, played by turns, whole).
const CLANG_OWN := 6
var _clang_own := 0
const CLANG_POOL := 3
const CLANG_LEN := 0.2
const CLANG_DB := -13.0
var _clangs: Array[AudioStreamPlayer3D] = []
var _clang_n := 0


func clang(pos: Vector2) -> void:
	if map == null:
		return
	if _clangs.is_empty():
		while _clang_own < CLANG_OWN and ResourceLoader.exists(DIR + "anvil%d.wav" % (_clang_own + 1)):
			_clang_own += 1
		for i in maxi(CLANG_POOL, _clang_own):
			var p := AudioStreamPlayer3D.new()
			p.name = "Clang%d" % i
			p.stream = load(DIR + ("anvil%d.wav" % (1 + i % _clang_own) if _clang_own > 0 else "swords_clash%d.wav" % (1 + i % 2)))
			map.add_child(p)
			register_3d(p)
			_clangs.append(p)
	_clang_n += 1
	var p := _clangs[_clang_n % _clangs.size()]
	p.global_position = Vector3(pos.x, map.generator.surface_at(pos) + 0.5, pos.y)
	p.pitch_scale = randf_range(0.9, 1.1) if _clang_own > 0 else randf_range(1.5, 1.75)
	p.volume_db = CLANG_DB + randf_range(-1.5, 1.0)
	p.play()
	if _clang_own > 0:
		return
	var n := _clang_n
	p.set_meta("clang", n)
	get_tree().create_timer(CLANG_LEN, false).timeout.connect(func() -> void:
		# (unless it rang again since, or the level is gone meanwhile)
		if is_instance_valid(p) and int(p.get_meta("clang", -1)) == n:
			p.stop())


## A saw's stroke at map position pos: the woodcutter's at the trestle
## (audio/saw_camp1.wav ...) or the river mill's (saw_mill1.wav ...), any but
## the last one again. They are single strokes cut from the user's two
## recordings, each a little shorter than the saw takes for one. Too many at
## once (several saws, the game sped up): left out.
const SAW_SOUNDS := 8
const SAW_POOL := 4
const SAW_DB := {"saw_camp": -10.0, "saw_mill": -8.0}
var _saws: Dictionary = {} # (name -> its players)
var _saw_last: Dictionary = {}


func _on_sawed(pos: Vector2, mill: bool) -> void:
	if map == null:
		return
	var sound := "saw_mill" if mill else "saw_camp"
	if not _saws.has(sound):
		var made: Array[AudioStreamPlayer3D] = []
		for i in SAW_POOL:
			var p := AudioStreamPlayer3D.new()
			p.name = "%s%d" % [sound, i]
			map.add_child(p)
			register_3d(p)
			made.append(p)
		_saws[sound] = made
	for p: AudioStreamPlayer3D in _saws[sound]:
		if p.playing:
			continue
		var k: int = (int(_saw_last.get(sound, 0)) + randi_range(1, SAW_SOUNDS - 1)) % SAW_SOUNDS
		_saw_last[sound] = k
		p.stream = load(DIR + "%s%d.wav" % [sound, k + 1])
		p.global_position = Vector3(pos.x, map.generator.surface_at(pos) + 0.5, pos.y)
		p.pitch_scale = randf_range(0.96, 1.04)
		p.volume_db = float(SAW_DB[sound]) + randf_range(-1.0, 1.0)
		p.play()
		return


## One short knock (the chop cut to HAMMER_LEN) at map position pos.
func _knock(pos: Vector2, pitch: float, db: float) -> void:
	for i in _hammers.size():
		var p := _hammers[i]
		if p.playing:
			continue
		p.global_position = Vector3(pos.x, map.generator.surface_at(pos) + 0.3, pos.y)
		p.pitch_scale = pitch
		p.volume_db = db
		p.play()
		_hammer_stop[i] = Time.get_ticks_msec() + int(HAMMER_LEN * 1000.0)
		return


func _on_chop(pos: Vector2) -> void:
	for p in _chops:
		if not p.playing:
			p.global_position = Vector3(pos.x, map.generator.surface_at(pos) + 0.5, pos.y)
			p.pitch_scale = randf_range(0.92, 1.08)
			p.play()
			return


## A damage cry at its unit's position. Reuse a voice if the whole pool is busy.
## A hit at `pos` (someone a story keeps: RoadHome's travellers).
func hit_at(pos: Vector2, sound := "npc_hit") -> void:
	_on_damage(sound, pos)


func _on_damage(sound: String, pos: Vector2) -> void:
	var players: Array = _damage_players.get(sound, [])
	if players.is_empty():
		return
	var chosen: AudioStreamPlayer3D = players[0]
	for p: AudioStreamPlayer3D in players:
		if not p.playing:
			chosen = p
			break
	chosen.global_position = Vector3(pos.x, map.generator.surface_at(pos) + 1.0, pos.y)
	chosen.pitch_scale = randf_range(1.45, 1.55) if sound == "monster_hit" else randf_range(0.95, 1.05)
	chosen.play()
