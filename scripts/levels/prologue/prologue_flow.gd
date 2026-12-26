class_name PrologueFlow
extends Node
## The prologue's story - "Prologue - The End of an Age" - beat by beat,
## each a coroutine (the script: docs/prologue_transcript.md):
##   garden    by the pond in the palace garden, stones to skip; Barrek
##             finds the player, tells him the Emperor has asked to see him
##             and goes ahead to the courtyard; how to move and look about
##   palace    Barrek: "Follow me." He leads through the court (courtiers
##             to talk to on the way), waiting whenever the player lags -
##             and at the library's door until the player follows him
##   library   once the player follows him into the rotunda: on through
##             the library up to the terrace, as a cutscene
##             (bars, the controls rest; the player walks behind Barrek):
##             the light turns ominous on the way (`ominous` on the level,
##             for its mood)
##   terrace   the Emperor over his burning capital; he sends Barrek away
##             (the bars go once he has gone) and the player for a drink (a
##             cutscene) - the assassins: the fight (the combat tutorial);
##             the dying Emperor's artifact, his blood spreading
## The left button only selects; the right one does the rest: people with
## something to say are talked to (ridden up to first), anyone else followed;
## on the pond's water, a stone skipped; foes attacked. The cursor shows
## what a right click would do under it (PixelCursor).
## Places and people are nodes under the scene's "Flow" node (markers, the
## route Barrek leads along, LevelFigures, the pebbles, the drinks table),
## so they move in the editor; Barrek is the court's hooded figure.
## Dev (after `--`): --beat=<name> starts at that beat, --autotalk picks
## every first answer, --nostory leaves the level to itself (walk tests).

const BEATS := ["garden", "palace", "library", "terrace"]
## What the Emperor hands over (placeholder name).
const RELIC := "the Emperor's artifact"
## Input prompts where they apply (WorldPrompts): how high over a figure,
## a foe (over his health bar), the pebbles; the camera's hint at the bottom
## (while Barrek is out of view, this long at most); "Talk" offered once
## over the first person the player comes this near; "Attack" back over the
## foes after this long without going at one; a step back this far.
const FIGURE_LIFT := 1.75
const FOE_LIFT := 2.3
const STONES_LIFT := 0.35
const CAMERA_HINT := "[KEY:W][KEY:A][KEY:S][KEY:D] or [MMB] drag to look around [SEP] [WHEEL] zoom"
const CAMERA_HINT_TIME := 8.0
const TALK_OFFER_NEAR := 4.5
const ATTACK_AGAIN := 2.5
const STEP_BACK := 1.6
## His face on the pin that shows where he went once the camera lost him
## (FocusMarker).
const PLAYER_PORTRAIT := preload("res://sprites/characters/player_portrait_no_horse.png")
## Barrek sets off after this long in the garden at the latest (seconds),
## sooner once a stone or two has been skipped. His way round the pond's
## north shore takes about 25 s more.
const FRIEND_WAIT := 8.0
const FRIEND_AFTER_STONES := 6.0
## Where Barrek stops beside the player when he finds him still at the
## pond's stage (PondSpot): on the glade's side, across the view from him.
const STAGE_SIDE := Vector2(1.5, -0.6)
## The lord's own men, Harl and Odo (the scene's Flow/Men, LevelFigures):
## on watch in the garden, then at his heels (LevelEscort) until the
## library, where they stay at its door (Flow/Men/Door, this far to each
## side across the view). Odo calls out once at a throw of CHEER_AT skips
## or more, if the lord is within CHEER_NEAR. (Their lines when clicked:
## each one's `lines` metadata in the scene, as the courtiers'.)
const DOOR_SIDE := 0.9
## After Barrek's talk they keep their posts until the lord walks off from
## them this far (m; LevelEscort.stir).
const MEN_STIR := 2.5
const CHEER_AT := 3
const CHEER_NEAR := 12.0
const CHEER := "Ha! Nice one, my lord."
## Clicked people talk once the player is this close; farther, he rides up.
const TALK_NEAR := 2.6
## Barrek greets the player in the courtyard once he is this close.
const MEET_NEAR := 3.0
## Leading: Barrek's pace; he waits while the player is farther behind
## than LEAD_WAIT - until he is back within LEAD_RESUME.
const LEAD_SPEED := 2.1
const LEAD_WAIT := 7.0
const LEAD_RESUME := 4.0
## The library: how ominous it is from the rotunda (z) to the gallery.
const OMINOUS_FROM := -14.0
const OMINOUS_TO := -56.0
## Fetching the drink: where the player stands at the side table (from it),
## and the cups in his hands (pixels from his feet: DrinksTable.CUPS).
const DRINK_STAND := Vector2(1.1, 0.2)
const CUPS_AT := Vector2i(-5, 2)
## The Emperor on his throne (the scene's Library/Throne): where his feet
## go, up on its step before the seat, and where he steps down to (both in
## the throne's own frame); drawn this much nearer the camera while up there,
## so the seat and its back don't cut into him (LevelFigure.nearer).
const THRONE_SEAT := Vector3(0.0, 0.24, 0.55)
const THRONE_FLOOR := Vector3(0.0, 0.0, 1.4)
const THRONE_NEARER := 1.2
## His poses' pace (frames a second: rows of his sheet).
const SHAKE_FPS := 6.0
const SIT_FPS := 1.4
const DYING_FPS := 1.6
const GASP_FPS := 4.0
## The ambush: the rail's top over the terrace floor (m); the vault - up
## the outer wall onto the rail, then the hop down to where the scene put
## each assassin (s, and the hop's rise, m); the wine spilt from the cups.
const RAIL_H := 0.95
const CLIMB_TIME := 0.3
const HOP_TIME := 0.34
const HOP_RISE := 0.55
const SPILL_RADIUS := 0.55
## How far beside the dying Emperor the player stands (across the view).
const KNEEL_SIDE := 1.15
const CLANK: Array[AudioStream] = [preload("res://audio/swords_clash1.wav"), preload("res://audio/swords_clash2.wav")]
const WHOOSH := preload("res://audio/flying_monster_flap.wav")
const THUD := preload("res://audio/step_outdoor2.wav")
## The cups hitting the floor: the clatter starts ~20 ms in (and peaks at
## full scale - played quieter).
const CUPS_DROP := preload("res://audio/cups_drop.wav")
const CUPS_DROP_DB := -8.0
const CUPS_FALL := 0.2
## The Emperor stabbed: the blade going in, his cry (a snatch of his own
## mumble, lower, cut short) and his moan on his knees (lower, longer), the
## assassin's wind-up held where one sees it (s), how far beside him the
## assassin strikes from (m).
const STAB_SOUND := preload("res://audio/npc_hit.wav")
const CRY := preload("res://audio/talk5.wav")
const CRY_TIME := 0.32
const MOAN_TIME := 0.55
const STAB_WIND_UP := 0.6
const STAB_SIDE := 1.2
## His fall, pose by pose, from a sheet of its own (rows "stab": brace,
## impact, flail, clutch; "fall": stagger, knees, slump, topple; "land":
## bounce, flat - his own sheet stays as it is): how long each is held (s of
## game time; the blow's slow motion stretches the first ones), how far the
## blow, his stagger and his fall take him back from the blade (m), how
## high the blow throws him (m), and his shaking (a pixel, s a step).
const STABBED_ART := preload("res://sprites/characters/emperor_stabbed.png")
const STABBED_ROWS := ["stab", "fall", "land"]
const FALL_HOLD := {
	"brace": 0.36, "impact": 0.22, "flail": 0.3, "clutch": 0.6, "stagger": 0.5,
	"knees": 0.85, "slump": 0.6, "topple": 0.16, "bounce": 0.14, "flat": 0.55,
}
const FALL_PUSH := {"brace": 0.08, "impact": 0.4, "stagger": 0.22, "topple": 0.3}
const IMPACT_HOP := 0.14
## The room he needs to fall back into (m): the way the blade drives him,
## turned as little as it takes to find it.
const FALL_ROOM := 1.1
const TREMBLE_STEP := 0.04
## His blood: how wide the pool grows (m) and over how long (s) - about the
## length of his last words.
const BLOOD_RADIUS := 1.3
const BLOOD_TIME := 26.0

signal beat_started(beat: String)

var level: Level
var beat := ""
var talk: LevelTalk
var hud: StoryHud

var _n: Node3D # the scene's "Flow" node
var _friend: LevelFigure # Barrek
var _friend_home := Vector3.ZERO
var _emperor: LevelFigure
var _emperor_seat := Vector3.ZERO # where he sits, by the throne
var _assassin_a: LevelFigure
var _assassin_b: LevelFigure
var _stones: StoneSkipping
var _drinks: DrinksTable
var _courtiers: Array[LevelFigure] = []
## Harl and Odo (DOOR_SIDE), and who keeps them at the player's heels.
var _men: Array[LevelFigure] = []
var _escort: LevelEscort
var _cheered := false
## Who says what when clicked (outside the story's own talks).
var _barks := {}
var _talked_to := {}
var _going_to: Node3D # clicked from afar: talked to on arrival
var _throws := 0
var _best := 0
var _last_throw := -100.0
var _clock := 0.0
var _leading := false
var _lead_done := false
var _lead_waiting := false
var _fight_seen := {} # cue -> when first given (_clock)
var prompts: WorldPrompts
var _taught_walking := false
var emotes: EmoteBubbles
var _sounds: Array[AudioStreamPlayer] = []
## Staging: the camera looks past this map point instead of the player
## (INF: as it would; the level's camera code reads it).
var look_at := Vector2.INF
## The Emperor being struck down: the camera takes him in with the player.
var _emperor_falling := false
var _blood: BloodPool


func setup(p_level: Level) -> void:
	level = p_level
	_n = level.get_node("Flow")
	_friend = level.get_node("Court/Figure")
	_friend_home = _friend.global_position
	_friend.solid = false
	_emperor = _n.get_node("Emperor")
	_emperor_seat = _emperor.global_position
	_emperor.more_rows = PackedStringArray(STABBED_ROWS)
	_emperor.more_art = STABBED_ART
	_assassin_a = _n.get_node("AssassinA")
	_assassin_b = _n.get_node("AssassinB")
	_stones = _n.get_node("Stones")
	_drinks = _n.get_node("Drinks")
	for c in _n.get_node("Courtiers").get_children():
		if c is LevelFigure:
			_courtiers.append(c)
	_friend.set_meta("voice", 1.05)
	_friend.set_meta("portrait", preload("res://sprites/characters/portraits/barrek.png"))
	_emperor.set_meta("portrait", preload("res://sprites/characters/portraits/emperor.png"))
	for c in _courtiers:
		var face := "res://sprites/characters/portraits/%s.png" % String(c.name).to_lower()
		if ResourceLoader.exists(face):
			c.set_meta("portrait", load(face))
	_emperor.set_meta("voice", 0.85)
	_emperor.set_meta("voice_clip", preload("res://audio/emperor_talk.wav"))
	for c in _courtiers:
		_barks[c] = Array(c.get_meta("lines", PackedStringArray(["..."])))
	# The lord's men: their faces, their spears in hand (the scene's art is
	# the body alone), their lines when clicked; at his heels later.
	var men := _n.get_node_or_null("Men")
	if men:
		for m in men.get_children():
			if m is LevelFigure:
				_men.append(m)
	for m in _men:
		var face := "res://sprites/characters/portraits/%s.png" % String(m.name).to_lower()
		if ResourceLoader.exists(face):
			m.set_meta("portrait", load(face))
		m.art = Spearmen.carrying(m.art)
		_barks[m] = Array(m.get_meta("lines", PackedStringArray(["..."])))
	_escort = LevelEscort.new()
	_escort.name = "Escort"
	_escort.men = _men
	_escort.stir = MEN_STIR
	level.add_child(_escort)
	talk = LevelTalk.add_to(level)
	talk.auto = level.args.has("autotalk")
	hud = StoryHud.new()
	level.add_child(hud)
	var marker := FocusMarker.new()
	marker.setup(level, PLAYER_PORTRAIT, hud.view_band, hud.edge_room)
	level.add_child(marker)
	prompts = WorldPrompts.new()
	prompts.setup(level, hud.view_band)
	level.add_child(prompts)
	emotes = EmoteBubbles.add_to(level)
	for a: LevelFigure in [_assassin_a, _assassin_b]:
		a.visible = false
	level.controls.unit_commanded.connect(_on_commanded)
	level.controls.ground_command = _on_ground_command
	level.controls.cursor_hook = _cursor_at
	_stones.skipped.connect(_on_skipped)
	if level.args.has("nostory"):
		_units([_friend] + _courtiers + _men)
		level.cutscene(false)
		return
	# The Emperor stands at the parapet, watching the city burn.
	var view := (_n.get_node("EmperorView") as Node3D).global_position
	_emperor.place(_flat(view), view.y)
	if not level.args.has("beat"):
		hud._black.modulate.a = 1.0 # (the opening card fades in from black)
	_run.call_deferred(String(level.args.get("beat", "garden")))


## While the controls rest (cutscenes, talks) the camera can still be panned
## away; Space brings it back onto the player, as it does in play (the
## controls ignore every key while they rest). Any framing a talk or the
## balcony asked for comes back with it.
func _unhandled_input(event: InputEvent) -> void:
	if level == null or level.controls.enabled or not (event is InputEventKey):
		return
	var k := event as InputEventKey
	if k.pressed and not k.echo and k.physical_keycode == KEY_SPACE:
		level.rig.unframe()
		level.rig.follow(level.player)
		get_viewport().set_input_as_handled()


func _process(delta: float) -> void:
	_clock += delta
	# Let go of (Esc), he takes no orders: "Select" over him until he is
	# selected again - once walking has been taught, and not in cutscenes.
	if prompts == null:
		pass
	elif _taught_walking and level.controls.enabled and not level.player.selected \
			and not talk.active and not hud.cinema():
		prompts.put("select", "[LMB] Select", level.player, FIGURE_LIFT)
	else:
		prompts.remove("select")
	# Clicked from afar: on arrival, the talk.
	if _going_to and not talk.active:
		var p := level.player
		var d := p.map_position().distance_to(_map(_going_to))
		if d <= TALK_NEAR:
			var who := _going_to
			_going_to = null
			_interact(who)
		elif not p.is_moving():
			_going_to = null


func _run(from: String) -> void:
	var i := maxi(BEATS.find(from), 0)
	if i > 0:
		_skip_to(BEATS[i])
	for b in BEATS.slice(i):
		beat = b
		beat_started.emit(b)
		match b:
			"garden":
				await _garden()
			"palace":
				await _palace()
			"library":
				await _library()
			"terrace":
				await _terrace()
	beat = "end"
	await _ending()


## Dev: the world as it stands at the start of `b`.
func _skip_to(b: String) -> void:
	var route := _route()
	var last: Vector3 = route[route.size() - 1]
	var at := {
		"palace": Vector3(2.6, 11.0, -0.8),
		"library": Vector3(0.0, 11.48, -11.6),
		"terrace": last + Vector3(1.4, 0.0, 1.8),
	}
	var p := level.player
	var a: Vector3 = at[b]
	# On his floor first, so the ground knows which it is.
	p.position.y = a.y
	p.teleport(Vector2(a.x, a.z))
	level.rig.set_view(Vector3(a.x, 0.0, a.z), level.rig.rotation.y, level.rig.target_zoom)
	level.rig.follow(p)
	match b:
		"palace":
			_friend.place(_flat(_friend_home), _friend_home.y)
		"library":
			_friend.place(_flat(route[1]), route[1].y)
		"terrace":
			_friend.place(_flat(last), last.y)
			_lead_done = true
			_set_ominous(1.0)
	# His men: at his heels in the palace, at the library's door after.
	for k in _men.size():
		if b == "palace":
			_men[k].place(_flat(a) + Vector2(0.8, 1.0) * (k + 1), a.y)
		else:
			var d := _door_spot(k)
			_men[k].place(_flat(d), d.y)
	if b == "palace":
		_escort.lead = p
	_units([_friend] + _courtiers + _men)
	level.cutscene(false)
	_taught_walking = true
	if b != "palace":
		hud.objective("Follow Barrek")


# --- garden ------------------------------------------------------------

func _garden() -> void:
	var p := level.player
	var spot := _map(_n.get_node("PondSpot"))
	p.teleport(spot)
	level.rig.set_view(Vector3(spot.x, 0.0, spot.y), level.rig.rotation.y, level.rig.target_zoom)
	level.rig.follow(p)
	var entry := (_n.get_node("FriendEntry") as Node3D).global_position
	_friend.place(_flat(entry), entry.y)
	_friend.visible = false
	_units(_men) # (his men on watch by the glade: a word with them)
	# The title card, as a cutscene; then he is free (and selected: a right
	# click on the water skips a stone at once).
	level.cutscene(true)
	await hud.card("Prologue - The End of an Age", "", 2.5)
	level.cutscene(false)
	# Over the pebbles until the first throw; after it, while pointed at.
	prompts.put("stones", "[RMB] Skip a stone", _stones.prompt_spot(), STONES_LIFT)
	# Barrek comes: after a while, a little after some stones - or at once
	# if the player wanders off toward the gate.
	var start := _clock
	while true:
		if _clock - start > FRIEND_WAIT:
			break
		if _throws > 0 and _clock - _last_throw > FRIEND_AFTER_STONES and not _stones.throwing:
			break
		if p.map_position().distance_to(spot) > 6.0:
			break
		if _throws > 0:
			prompts.put("stones", "[RMB] Skip a stone", _stones.cursor_water, STONES_LIFT)
		await get_tree().process_frame
	prompts.put("stones", "[RMB] Skip a stone", _stones.cursor_water, STONES_LIFT)
	while _stones.throwing:
		await get_tree().process_frame
	_friend.visible = true
	await _friend_comes(spot)
	await _garden_talk()
	# He goes ahead to the courtyard and waits on its rune circle; the
	# lord's men fall in behind him.
	_units([_friend] + _courtiers + _men)
	_escort.lead = p
	_talk_prompts(null)
	_friend.speed = LEAD_SPEED
	_friend.walk_to(_flat(_friend_home), _friend_home.y)
	hud.objective("Meet Barrek in the courtyard")
	# The movement tutorial: by the cursor while a right click would walk
	# him (he is selected), until he has walked a little.
	p.selected = true
	_taught_walking = true
	var from := p.map_position()
	while p.map_position().distance_to(from) < 4.0 and not _met():
		if p.selected:
			prompts.put("walk", "[RMB] Walk here", WorldPrompts.CURSOR)
		else:
			prompts.remove("walk")
		await get_tree().process_frame
	prompts.remove("walk")
	# How to look about - while Barrek, where he is going, is out of view.
	var shown := 0.0
	var last := _clock
	while not _met():
		var lost := shown < CAMERA_HINT_TIME and not _in_view(_friend)
		hud.hint(CAMERA_HINT if lost else "")
		if lost:
			shown += _clock - last
		last = _clock
		await get_tree().process_frame
	hud.hint("")


## Whether a figure is on screen now (within the story's band).
func _in_view(n: Node3D) -> bool:
	var cam := level.rig.camera
	if cam == null or not n.is_visible_in_tree():
		return false
	var b := hud.view_band()
	var vs := cam.get_viewport().get_visible_rect().size
	var at := cam.unproject_position(n.global_position + Vector3.UP * 0.6) / vs * hud.get_viewport().get_visible_rect().size
	return b.grow(-8.0).has_point(at)


## "Talk" over the people one can talk to, while the cursor is on them -
## and over `offer` (if any) without it.
func _talk_prompts(offer: Node) -> void:
	for c in _courtiers:
		prompts.put("talk_" + c.name, "[RMB] Talk", c, FIGURE_LIFT, c != offer)
	for m in _men:
		prompts.put("talk_" + m.name, "[RMB] Talk", m, FIGURE_LIFT, true)


## Barrek waits on the courtyard's circle, and the player is with him.
func _met() -> bool:
	var b := _friend
	return not b.is_walking() and b.global_position.distance_to(_friend_home) < 1.5 \
		and level.player.global_position.distance_to(b.global_position) < MEET_NEAR


func _garden_talk() -> void:
	var b := _friend
	var i := await talk.ask(b, "I knew I would find you here. What is it about this place?",
		["It reminds me of home.", "It helps me forget the war.", "I'm hiding from the Emperor."])
	match i:
		0:
			await talk.say(b, "Wild nature like the ~swamplands~ is hard to find between these walls.")
		1:
			await talk.say(b, "Strange, isn't it? The world is ~falling apart~ around us, yet it's so peaceful here.")
		2:
			await talk.say(b, "Funny. The ~old man~ used to hide here himself, back when his legs still allowed it.")
	await talk.say(b, "Anyway, the ~Emperor~ has asked to see you.")
	await talk.say(b, "He hasn't slept since the news arrived. He walks the terrace at night and watches the ~city burn~.")
	await talk.say(b, "Take your time. I'll be waiting in the ~courtyard~.")
	talk.end()


# --- palace ------------------------------------------------------------

func _palace() -> void:
	_friend.stop()
	await talk.say(_friend, "There you are. ~Follow me~.")
	talk.end()
	hud.objective("Follow Barrek")
	level.player.selected = true
	prompts.remove("stones")
	_lead(0)
	# "Talk" offered over the first person he comes near (until he has
	# talked to someone); "Follow" over Barrek while he waits for him.
	var p := level.player
	var t0 := _clock
	# On until he follows Barrek in the rotunda (Barrek waits at the
	# library's door for that: _lead) - or past it, run ahead into the library.
	while not (p.follow_target == _friend and (_in("rotunda") or _ahead())):
		var offer: Node = null
		if _talked_to.is_empty() and _clock - t0 < 40.0:
			var best := TALK_OFFER_NEAR
			for c in _courtiers:
				var d := p.global_position.distance_to(c.global_position)
				if d < best and _in_view(c):
					best = d
					offer = c
		_talk_prompts(offer)
		if _lead_waiting and p.follow_target != _friend:
			prompts.put("follow", "[RMB] Follow", _friend, FIGURE_LIFT)
		else:
			prompts.remove("follow")
		await get_tree().process_frame
	prompts.remove("follow")
	_talk_prompts(null)


## The player is past the rotunda already, Barrek come as far as it: he
## turns to him from in there and would never be in the rotunda again.
func _ahead() -> bool:
	var cz: CutawayZones = level.get_node("Cutaways")
	var b := _friend.global_position
	return (_in("library") or _in("balcony")) and (cz.contains("rotunda", b) or cz.contains("library", b))


## Barrek leads along the route's markers from `first` on, waiting while
## the player lags behind - and into the library only once the player
## follows him (right click: PlayerRider.follow_target).
func _lead(first: int) -> void:
	if _leading:
		return
	_leading = true
	var b := _friend
	b.speed = LEAD_SPEED
	var route := _route()
	var gate := _library_gate()
	for k in range(first, route.size()):
		var wp: Vector3 = route[k]
		while k >= gate and level.player.follow_target != b:
			b.stop()
			b.face_toward(level.player.map_position())
			_lead_waiting = true # ("Follow" over him)
			await get_tree().process_frame
		while true:
			while _behind(wp):
				b.stop()
				b.face_toward(level.player.map_position())
				await get_tree().process_frame
			b.walk_to(_flat(wp), wp.y)
			await get_tree().process_frame
			while b.is_walking() and not _behind(wp):
				await get_tree().process_frame
			if not b.is_walking():
				break # there (or as near as his way goes)
	b.face_toward(level.player.map_position())
	_leading = false
	_lead_done = true


## The player lags behind Barrek on his way to `wp`: far from him, and
## farther from where he is going (a player ahead is not waited for).
## With some slack before he goes on.
func _behind(wp: Vector3) -> bool:
	var p := level.player.global_position
	var b := _friend.global_position
	var far := p.distance_to(b) > (LEAD_RESUME if _lead_waiting else LEAD_WAIT)
	_lead_waiting = far and p.distance_to(wp) > b.distance_to(wp)
	return _lead_waiting


# --- library -----------------------------------------------------------

func _library() -> void:
	var p := level.player
	# A cutscene from here until the fight (Level.cutscene): the player walks
	# behind Barrek, up to the Emperor; the talk, the drink, the ambush.
	while talk.active:
		await get_tree().process_frame
	_going_to = null
	level.cutscene(true)
	_units([])
	hud.hint("")
	prompts.remove_all()
	level.rig.follow(p)
	# His men stay behind, at the library's door (not a word).
	_escort.lead = null
	for k in _men.size():
		var d := _door_spot(k)
		_men[k].walk_to(_flat(d), d.y)
	if not _leading and not _lead_done:
		_lead(_next_route_index()) # (a dev start here)
	p.follow(_friend)
	var t0 := _clock
	# Barrek at the end of the route; the player beside him (or as near as
	# following him gets).
	while not (_lead_done and (_in("balcony") or not p.is_moving())) and _clock - t0 < 180.0:
		if p.global_position.y > 9.0:
			_set_ominous(inverse_lerp(OMINOUS_FROM, OMINOUS_TO, p.global_position.z))
		await get_tree().process_frame
	p.follow(null)
	_set_ominous(1.0)


## The first of the route's markers in the library: Barrek goes on to it
## only while the player follows him.
func _library_gate() -> int:
	var cz: CutawayZones = level.get_node("Cutaways")
	var route := _route()
	for k in route.size():
		if cz.contains("library", route[k]):
			return k
	return route.size()


## The route marker after the one Barrek stands nearest.
func _next_route_index() -> int:
	var route := _route()
	var best := 0
	for k in route.size():
		if route[k].distance_to(_friend.global_position) < route[best].distance_to(_friend.global_position):
			best = k
	return mini(best + 1, route.size() - 1)


# --- terrace -----------------------------------------------------------

func _terrace() -> void:
	var p := level.player
	var e := _emperor
	var b := _friend
	hud.objective("")
	_going_to = null
	level.cutscene(true) # (on already, but for a dev start here)
	_prime_blood()
	# The fight, held until the ambush is over: set up while the first line
	# waits on the player, when a stutter goes unseen.
	var fight := PrologueFight.new()
	fight.name = "Fight"
	fight.held = true
	_set_up_fight(fight)
	# Up to the Emperor at the parapet.
	var at := e.map_position()
	p.walk_to(at + (p.map_position() - at).normalized() * 1.8)
	var t0 := _clock
	while p.is_moving() and _clock - t0 < 8.0:
		await get_tree().process_frame
	await talk.say(e, "Thank you, Barrek. You may leave us.")
	# Barrek goes, back through the arch.
	var exit := (_n.get_node("BarrekExit") as Node3D).global_position
	b.walk_to(_flat(exit), exit.y)
	b.arrived.connect(func() -> void: b.visible = false, CONNECT_ONE_SHOT)
	# He looks over the burning capital.
	await talk.pause(0.4)
	e.face_toward(at + Vector2(-2.0, -3.0))
	await talk.pause(1.6)
	await talk.say(e, "This city stood long before our oldest histories were written. And here I stand, watching it ~burn~.")
	var i := await talk.ask(e, "All my life, I believed we had banished the ~ancient demons~. But somewhere along the road, we ~became them~ ourselves.",
		["There is still time to leave.", LevelTalk.GO_ON])
	if i == 0:
		await talk.say(e, "An emperor who runs is only a man with a ~fancy hat~.")
	# He shakes his head.
	_shake_head(e)
	await talk.pause(1.3)
	await talk.say(e, "I need to sit down. Be so kind and fetch me a ~drink~. Pour yourself one while you're at it.")
	talk.end()
	await _fetch_drink()
	while not fight.is_inside_tree():
		await get_tree().process_frame
	await _ambush()
	# The fight: one comes at the player, the other for the Emperor.
	fight.begin()
	_units([_assassin_a, _assassin_b])
	await get_tree().create_timer(0.3, false).timeout
	# The cutscene is over: the fight is the player's.
	level.cutscene(false)
	hud.note("Assassins!")
	_fight_prompts(fight)
	var b_done := [false]
	_strike_emperor(b_done)
	await fight.won
	prompts.remove_all()
	_units([e])
	while not b_done[0]:
		await get_tree().process_frame
	await _death()


## Sets the (held) fight up in a still moment: as a talk line waits on the
## player (its effects' first draw stutters), or after 20 s anyway.
func _set_up_fight(fight: PrologueFight) -> void:
	var t0 := _clock
	while not talk.waiting() and _clock - t0 < 20.0:
		await get_tree().process_frame
	add_child(fight)
	fight.setup(level, [_assassin_a])
	# The other is after the Emperor first (he joins the fight after).
	fight.add_foe(_assassin_b, true)
	fight.cue.connect(_on_fight_cue)


## Fetching the drink, in the terrace's cutscene: the Emperor
## goes to sit on his throne, the player to the side table; he pours two
## cups, takes them and carries them over - until, some way there, the
## ambush (_ambush) stops him.
func _fetch_drink() -> void:
	var p := level.player
	var e := _emperor
	level.cutscene(true) # (on already, but for a dev start here)
	_units([])
	hud.objective("")
	hud.hint("")
	e.walk_to(_flat(_emperor_seat), _emperor_seat.y)
	e.arrived.connect(_sit_emperor, CONNECT_ONE_SHOT)
	var table := _drinks.map_position()
	p.walk_to(table + DRINK_STAND)
	await _arrival(p, 10.0)
	p.face_toward(table)
	await get_tree().create_timer(0.5, false).timeout
	_drinks.pour()
	await get_tree().create_timer(1.0, false).timeout
	_drinks.take()
	p.hold(DrinksTable.cups_texture(), CUPS_AT)
	await get_tree().create_timer(0.4, false).timeout
	var t1 := _clock
	while (e.is_walking() or e.pose != "sit") and _clock - t1 < 12.0: # (he sits first)
		await get_tree().process_frame
	var at := e.map_position()
	p.walk_to(at + (p.map_position() - at).normalized() * 1.6)
	var from := p.map_position()
	var some := from.distance_to(at) * 0.4
	while p.is_moving() and p.map_position().distance_to(from) < some:
		await get_tree().process_frame


## The ambush, still in the cutscene. Iron bites on the parapet, left, then
## right: the player stops and turns to it, the Emperor stops breathing
## ("?" over both). Two assassins come up the outer wall and vault over the
## rail onto the terrace. The player starts ("!") and the cups fall and
## spill; the Emperor rises from his throne. The assassins draw their
## blades, one on the player, one on the Emperor. The camera holds the
## whole terrace meanwhile.
func _ambush() -> void:
	var p := level.player
	var e := _emperor
	var a := _assassin_a
	var b := _assassin_b
	# Where each lands: where the scene put him. Where he comes over: the
	# rail behind that, on the terrace's north edge.
	var edge: float = (level.get_node("Library/Balcony").get("area") as Rect2).position.y
	var land_a := a.global_position
	var land_b := b.global_position
	# The camera takes in the whole terrace (even if it was panned away:
	# unframe() forgets that; panning now lets go again).
	level.rig.unframe()
	look_at = (p.map_position() + e.map_position() + _flat(land_a) + _flat(land_b)) * 0.25
	p.halt()
	_sound(CLANK[0], -9.0, 0.62)
	p.face_toward(_flat(land_a))
	await _secs(0.35)
	_sound(CLANK[1], -11.0, 0.56)
	await _secs(0.25)
	emotes.pop(p, "?", 1.1)
	e.pose_frame("sit", 0) # he holds his breath
	await _secs(0.3)
	emotes.pop(e, "?", 1.0)
	await _secs(0.9)
	# Over the rail.
	_vault(a, land_a, edge)
	await _secs(0.12)
	_vault(b, land_b, edge)
	await _secs(CLIMB_TIME + HOP_TIME - 0.12)
	# Landed: he starts, the cups fall. The Emperor rises.
	emotes.pop(p, "!", 1.2)
	p.face_toward(a.map_position())
	_drop_cups()
	await _secs(0.25)
	emotes.pop(e, "!", 1.2)
	_rise_emperor()
	e.face_toward(_flat(land_b))
	await _secs(0.45)
	# Blades out: one on the player, one on the Emperor.
	a.face_toward(p.map_position())
	b.face_toward(e.map_position())
	for f: LevelFigure in [a, b]:
		f.pose_frame("attack", 0)
		f.flash(Color(1.9, 1.9, 2.0), 0.35)
	_sound(CLANK[0], -13.0, 1.7)
	await _secs(0.85)
	look_at = Vector2.INF
	level.rig.follow(p)


## An assassin comes over the rail: up the outer wall from below the floor's
## edge (hidden behind it) onto the rail, a hop down to `land`. His shadow
## stays off while he is in the air.
func _vault(f: LevelFigure, land: Vector3, edge: float) -> void:
	var shadow := f.get_node_or_null("Shadow") as Node3D
	var rail := Vector3(land.x, land.y + RAIL_H, edge - 0.1)
	f.stop()
	f.lying = false
	f.play("")
	f.global_position = Vector3(land.x, land.y - 1.3, edge - 0.45)
	if shadow:
		shadow.visible = false
	f.visible = true
	_sound(WHOOSH, -10.0, randf_range(1.15, 1.3))
	var up := create_tween().set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	up.tween_property(f, "global_position", rail, CLIMB_TIME)
	await up.finished
	var hop := create_tween()
	hop.tween_method(func(t: float) -> void:
		var q := rail.lerp(land, t)
		q.y += sin(t * PI) * HOP_RISE
		f.global_position = q, 0.0, 1.0, HOP_TIME)
	await hop.finished
	f.global_position = land
	if shadow:
		shadow.visible = true
	_sound(THUD, 0.0, randf_range(0.65, 0.75))


## The cups fall from his hands to the floor just before him (toward the
## camera, clear of his legs) with a clatter, one spilling its wine.
func _drop_cups() -> void:
	var p := level.player
	var cam := level.rig.camera
	var before := Vector3(cam.global_basis.z.x, 0.0, cam.global_basis.z.z).normalized() * 0.65
	p.hold(null)
	var cups := Sprite3D.new()
	cups.name = "DroppedCups"
	cups.pixel_size = CameraController.SPRITE_PIXEL
	cups.centered = false
	cups.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	cups.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	cups.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
	cups.double_sided = true
	cups.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	cups.texture = DrinksTable.cups_texture()
	cups.offset = Vector2(CUPS_AT)
	Villagers.lit(cups)
	level.add_child(cups)
	cups.global_position = p.global_position
	var fall := create_tween().set_parallel().set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	fall.tween_property(cups, "offset:y", -1.0, CUPS_FALL)
	fall.tween_property(cups, "global_position", p.global_position + before, CUPS_FALL)
	# The clatter a hair early: its first hit lands as they do.
	await _secs(CUPS_FALL - 0.02)
	_sound(CUPS_DROP, CUPS_DROP_DB)
	await fall.finished
	cups.texture = DrinksTable.cups_texture(true)
	cups.offset = Vector2(-floorf(cups.texture.get_width() * 0.5), -1.0)
	var wine := BloodPool.new()
	wine.name = "Wine"
	wine.material.set_shader_parameter("blood_dark", Color(0.12, 0.0, 0.05))
	wine.material.set_shader_parameter("blood", Color(0.27, 0.02, 0.1))
	wine.material.set_shader_parameter("blood_rim", Color(0.4, 0.04, 0.13))
	level.add_child(wine)
	wine.global_position = cups.global_position + before * 0.5
	var mood := level.get_node_or_null("Mood") as PrologueMood
	if mood:
		mood.add_material(wine.material)
	wine.spread(SPILL_RADIUS, 2.2)


## Waits `secs` of game time.
func _secs(secs: float) -> void:
	await get_tree().create_timer(secs, false).timeout


## Plays a one-off sound (UI-like: not placed in the world).
func _sound(stream: AudioStream, db := 0.0, pitch := 1.0) -> AudioStreamPlayer:
	var s: AudioStreamPlayer = null
	for q in _sounds:
		if not q.playing:
			s = q
	if s == null:
		s = AudioStreamPlayer.new()
		add_child(s)
		_sounds.append(s)
	s.stream = stream
	s.volume_db = db
	s.pitch_scale = pitch
	s.play()
	return s


## Fades sound `s` out quickly after `secs` (a snatch of a longer clip).
func _cut(s: AudioStreamPlayer, secs: float) -> void:
	var stream := s.stream
	await _secs(secs)
	if not s.playing or s.stream != stream:
		return
	var fade := create_tween()
	fade.tween_property(s, "volume_db", -40.0, 0.1)
	await fade.finished
	if s.stream == stream:
		s.stop()


## Until `p` stops walking (at most `secs`).
func _arrival(p: PlayerRider, secs: float) -> void:
	var t0 := _clock
	while p.is_moving() and _clock - t0 < secs:
		await get_tree().process_frame


## The Emperor turns his head this way and that, twice.
func _shake_head(e: LevelFigure) -> void:
	await get_tree().create_timer(0.3, false).timeout
	e.play("shake", SHAKE_FPS)
	await get_tree().create_timer(8.0 / SHAKE_FPS, false).timeout
	if e.pose == "shake":
		e.play("")


## The Emperor takes his throne: up its step, and sits.
func _sit_emperor() -> void:
	var e := _emperor
	var throne := level.get_node_or_null("Library/Throne") as Node3D
	if throne:
		e.nearer = THRONE_NEARER
		var tw := create_tween()
		tw.tween_property(e, "global_position", throne.global_transform * THRONE_SEAT, 0.45)
		await tw.finished
	e.play("sit", SIT_FPS)


## Up from his throne and down its step (if he sits there).
func _rise_emperor() -> void:
	var e := _emperor
	var throne := level.get_node_or_null("Library/Throne") as Node3D
	e.play("")
	if throne == null or e.nearer == 0.0:
		return
	var tw := create_tween()
	tw.tween_property(e, "global_position", throne.global_transform * THRONE_FLOOR, 0.4)
	await tw.finished
	e.nearer = 0.0


## The fight's tutorial, a hint as each thing first happens: his wind-up
## (every one, until the player has stepped back once), his miss, the first
## hard blow. (His parries and the stabs speak for themselves: steel, sparks,
## a red flash - and he winds up right after.)
func _on_fight_cue(what: String) -> void:
	if not _fight_seen.has(what):
		_fight_seen[what] = _clock


## The fight's prompts, over who and where they are about:
##   "Attack" over each foe one can go at - until the player goes at one;
##     again after ATTACK_AGAIN s of not going at anyone
##   "Step back!" on the ground behind the player, away from a foe winding
##     up near him (until he has once stepped back)
##   "Strike now!" over a foe off balance (until a hard blow has landed),
##     then "Hard blows land!" while that lasts
func _fight_prompts(fight: PrologueFight) -> void:
	var p := level.player
	var went := false
	var idle := 0.0
	var last := _clock
	var step_to := Vector3.INF # where to, pinned as a wind-up starts
	while not fight.over:
		var dt := _clock - last
		last = _clock
		var going := fight.pressing
		went = went or going
		idle = 0.0 if going else idle + dt
		var a := fight.attacker
		var near := a != null and p.map_position().distance_to(a.fig.map_position()) < PrologueFight.REACH + 0.35
		var winding := near and a.state == PrologueFight.WINDING
		# Step back: the spot behind him, away from the blade, while he is
		# still in reach of it.
		if winding and not _fight_seen.has("dodged"):
			if step_to == Vector3.INF:
				var away := (p.map_position() - a.fig.map_position()).normalized()
				var at := p.map_position() + away * STEP_BACK
				step_to = Vector3(at.x, p.global_position.y, at.y)
			prompts.put("step", "[RMB] Step back!", step_to, 0.15)
		else:
			step_to = Vector3.INF
			prompts.remove("step")
		# Strike while he is off balance.
		var open: PrologueFight.Foe = null
		for f: PrologueFight.Foe in fight.foes:
			if f.state == PrologueFight.STAGGERED:
				open = f
		if open and not _fight_seen.has("hit_open"):
			prompts.put("strike", "[RMB] Strike now!", open.fig, FOE_LIFT)
		elif open and _clock - float(_fight_seen["hit_open"]) < 3.0:
			prompts.put("strike", "Hard blows land!", open.fig, FOE_LIFT)
		else:
			prompts.remove("strike")
		for f: PrologueFight.Foe in fight.foes:
			var key := "attack_" + f.fig.name
			var offer := f.state != PrologueFight.DOWN and not f.busy and f != open \
				and not going and not (a != null and near and (a.state == PrologueFight.WINDING or a.state == PrologueFight.LUNGING)) \
				and (not went or idle > ATTACK_AGAIN)
			if offer:
				prompts.put(key, "[RMB] Attack", f.fig, FOE_LIFT)
			else:
				prompts.remove(key)
		await get_tree().process_frame
	prompts.remove_all()


## The second assassin: to the Emperor - who rises from his throne to meet
## him - a stab; then he turns on the player (the fight lets him go).
func _strike_emperor(done: Array) -> void:
	var b := _assassin_b
	var e := _emperor
	var p := level.player
	b.speed = 1.6
	await get_tree().create_timer(0.4, false).timeout
	b.walk_to(e.map_position() + Vector2(0.9, 1.2))
	await get_tree().create_timer(0.6, false).timeout
	await _rise_emperor()
	var at := e.map_position()
	# He strikes from the Emperor's side as the camera sees them (from in
	# front, he hid him), the side he comes from.
	var r3 := level.rig.camera.global_basis.x
	var right := Vector2(r3.x, r3.z).normalized()
	var side := -1.0 if (b.map_position() - at).dot(right) < 0.0 else 1.0
	var spot := at + right * side * STAB_SIDE
	var g := level.ground as GridGround
	if g and not (g.is_walkable(spot) and g.line_clear(spot, at)):
		spot = at - right * side * STAB_SIDE # (the throne that side)
	b.walk_to(spot)
	while b.is_walking():
		await get_tree().process_frame
	b.face_toward(at)
	e.face_toward(b.map_position())
	# From here until he lies, the camera takes him in with the player.
	_emperor_falling = true
	_watch_emperor_fall()
	var away := _way_out(at, (at - b.map_position()).normalized(), FALL_ROOM)
	var r := level.rig.camera.global_basis.z
	var down := Vector2(r.x, r.z).normalized() # (on the screen)
	var fight := get_node_or_null("Fight") as PrologueFight
	# The wind-up, held where one sees it - and he sees it coming: he
	# shrinks back, his hands up.
	b.pose_frame("attack", 0)
	b.flash(Color(1.7, 0.45, 0.45), STAB_WIND_UP)
	await _secs(STAB_WIND_UP - FALL_HOLD.brace)
	e.pose_frame("stab", 0)
	emotes.pop(e, "!", 0.7)
	_shove(e, away, FALL_PUSH.brace, 0.2)
	await _secs(FALL_HOLD.brace)
	# The lunge.
	b.pose_frame("attack", 1)
	_sound(WHOOSH, -10.0, 1.7)
	await _secs(0.12)
	# It goes in: he is thrown back off his feet, arms flung wide, the crown
	# jolted off his head - the blade, his cry, the blow felt (hit-stop, the
	# jolt, slow motion); the player starts.
	b.pose_frame("attack", 2)
	_sound(STAB_SOUND, -2.0, 0.55)
	_cut(_sound(CRY, -5.0, 0.78), CRY_TIME)
	if fight:
		fight.impact(e.global_position + Vector3.UP * 0.7 - Vector3(away.x, 0.0, away.y) * 0.1, away,
			Color(1.0, 0.45, 0.45), 0.16, 4.0, 0.35, 1.1)
	emotes.pop(p, "!", 1.3)
	e.stop()
	e.flash(Color(1.0, 0.3, 0.3), 0.3) # (short: the poses read)
	e.pose_frame("stab", 1)
	_shove(e, away, FALL_PUSH.impact, 0.3, IMPACT_HOP)
	await _secs(FALL_HOLD.impact)
	# The whiplash: his arms thrown up over his head.
	e.pose_frame("stab", 2)
	await _secs(FALL_HOLD.flail)
	# He doubles over the wound, shaking; the assassin draws back.
	e.pose_frame("stab", 3)
	b.play("")
	_tremble(e, FALL_HOLD.clutch)
	await _secs(FALL_HOLD.clutch)
	# He reels back, a hand held out.
	e.pose_frame("fall", 0)
	_shove(e, away, FALL_PUSH.stagger, 0.2)
	_sound(THUD, -10.0, 0.8)
	await _secs(FALL_HOLD.stagger)
	# Down on his knees, an arm thrust at the sky, a moan.
	e.pose_frame("fall", 1)
	_sound(THUD, -4.0, 0.62)
	_cut(_sound(CRY, -8.0, 0.6), MOAN_TIME)
	if fight:
		fight.impact(e.global_position, down, Color(0, 0, 0, 0), 0.0, 1.5)
	await _secs(FALL_HOLD.knees)
	# He sags...
	e.pose_frame("fall", 2)
	_tremble(e, FALL_HOLD.slump * 0.6)
	await _secs(FALL_HOLD.slump)
	# ...and goes over backwards...
	e.pose_frame("fall", 3)
	_shove(e, away, FALL_PUSH.topple, FALL_HOLD.topple + FALL_HOLD.bounce)
	await _secs(FALL_HOLD.topple)
	# ...hits the floor, his arms and legs flung up - and lies still.
	e.pose_frame("land", 0)
	_sound(THUD, -1.0, 0.5)
	_sound(THUD, -7.0, 0.38)
	if fight:
		fight.impact(e.global_position, down, Color(0, 0, 0, 0), 0.05, 2.5)
	await _secs(FALL_HOLD.bounce)
	e.pose_frame("land", 1)
	_bleed()
	await _secs(FALL_HOLD.flat)
	e.play("dying", DYING_FPS)
	_emperor_falling = false
	# His errand done, he turns on the player.
	if fight:
		fight.release(b)
	done[0] = true


## Moves figure `f` `dist` m along `dir` over `secs`, slowing, as far as the
## ground lets it; `hop` m up and down again on the way (thrown).
func _shove(f: LevelFigure, dir: Vector2, dist: float, secs: float, hop := 0.0) -> void:
	var from := f.map_position()
	var to := from + dir * dist
	var g := level.ground as GridGround
	# (Off the walkable ground already - beside the throne - only where he
	# ends up counts.)
	if g:
		var tries := 4
		while tries > 0 and not (g.is_walkable(to) and (g.line_clear(from, to) or not g.is_walkable(from))):
			dist *= 0.5
			to = from + dir * dist
			tries -= 1
		if tries == 0:
			to = from
	var move := create_tween().set_parallel().set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	move.tween_property(f, "global_position:x", to.x, secs)
	move.tween_property(f, "global_position:z", to.y, secs)
	if hop > 0.0:
		var y := f.global_position.y
		var up := create_tween().set_trans(Tween.TRANS_SINE)
		up.tween_property(f, "global_position:y", y + hop, secs * 0.4).set_ease(Tween.EASE_OUT)
		up.tween_property(f, "global_position:y", y, secs * 0.6).set_ease(Tween.EASE_IN)


## Direction `dir` from `at`, or the nearest turn of it with `room` m of
## walkable ground that way.
func _way_out(at: Vector2, dir: Vector2, room: float) -> Vector2:
	var g := level.ground as GridGround
	if g == null:
		return dir
	for deg: float in [0.0, 25.0, -25.0, 50.0, -50.0, 75.0, -75.0]:
		var d := dir.rotated(deg_to_rad(deg))
		if g.is_walkable(at + d * room) and g.is_walkable(at + d * room * 0.5):
			return d
	return dir


## Shakes figure `f` a pixel side to side for `secs` (in pain).
func _tremble(f: LevelFigure, secs: float) -> void:
	var s := f.sprite()
	if s == null:
		return
	var base := s.offset
	var t := 0.0
	var k := 0
	while t < secs:
		s.offset = base + Vector2([1, 0, -1, 0][k % 4], 0)
		k += 1
		await _secs(TREMBLE_STEP)
		t += TREMBLE_STEP
	s.offset = base


## While the Emperor is struck down (_emperor_falling): the camera looks
## past the middle of him and the player (both in view, wherever the fight
## has taken the player), then goes back to the player.
func _watch_emperor_fall() -> void:
	level.rig.unframe()
	while _emperor_falling:
		look_at = (_emperor.map_position() + level.player.map_position()) * 0.5
		await get_tree().process_frame
	look_at = Vector2.INF


## Under the fallen Emperor, his blood: it spreads while he talks (a big
## pool by his last words) and stays.
func _bleed() -> void:
	if _blood == null:
		_prime_blood()
	elif _blood.radius > 0.0:
		return
	_blood.global_position = _emperor.global_position
	_blood.spread(BLOOD_RADIUS, BLOOD_TIME)


## The Emperor's blood, unseen at his feet from the terrace's start: its
## shader is built by the time it spreads (else the stab hitches).
func _prime_blood() -> void:
	if _blood:
		return
	_blood = BloodPool.new()
	_blood.name = "Blood"
	level.add_child(_blood)
	_blood.global_position = _emperor.global_position
	var mood := level.get_node_or_null("Mood") as PrologueMood
	if mood:
		mood.add_material(_blood.material)
	_blood.prime(BLOOD_RADIUS)


## The death of the Emperor.
func _death() -> void:
	var p := level.player
	var e := _emperor
	# A cutscene to the end (no outline over him either).
	level.cutscene(true)
	_units([])
	await get_tree().create_timer(0.8, false).timeout
	await talk.say(e, "Come here, ~son~.")
	var at := e.map_position()
	var spot := _beside(at)
	p.walk_to(spot)
	var t0 := _clock
	while p.is_moving() and _clock - t0 < 6.0:
		await get_tree().process_frame
	p.face_toward(at)
	e.face_toward(p.map_position())
	await talk.say(e, "We have failed. ~I have failed you~.")
	await talk.say(e, "Your people still keep the ~old gods~, don't they?")
	# He raises the artifact and hands it over.
	await talk.pause(0.4)
	e.play("give", 3.0, false)
	await talk.pause(1.0)
	await talk.say(e, "Take this. Go back to the ~swamplands~. Go home. There may still be time.")
	e.play("dying", DYING_FPS)
	hud.note("Received %s" % RELIC, 2.6)
	await talk.pause(1.2)
	# He struggles to breathe.
	e.play("dying", GASP_FPS)
	e.flash(Color(0.75, 0.55, 0.55), 1.4)
	await talk.pause(1.5)
	e.play("dying", DYING_FPS * 0.6)
	await talk.say(e, "We may be witnessing the ~end of an age~. But it does not have to be the end of ~our kind~.")
	# The camera stays on the two of them to the end (the talk let go, it
	# would swing out over the city); the controls stay at rest.
	look_at = (at + p.map_position()) * 0.5
	talk.end() # (the cutscene goes on: the controls stay at rest)
	# He is gone.
	await get_tree().create_timer(0.6, false).timeout
	e.play("dead")
	await get_tree().create_timer(1.4, false).timeout


## Where the player goes to the dying Emperor (at `at`): at his side as
## the camera sees them, on the side he comes from - not in front of him,
## where he hid him.
func _beside(at: Vector2) -> Vector2:
	var r3 := level.rig.camera.global_basis.x
	var right := Vector2(r3.x, r3.z).normalized()
	var side := -1.0 if (level.player.map_position() - at).dot(right) < 0.0 else 1.0
	return at + right * side * KNEEL_SIDE


func _ending() -> void:
	level.cutscene(true)
	await hud.fade(true, 2.0)
	await hud.card("End of the Prologue", "The End of an Age", 4.0, false)
	# Back to the chronicle, the next chapter open.
	Campaign.finish(&"prologue")
	Campaign.open_book()


# --- people ------------------------------------------------------------

## Whether `u` has something to say (a right click talks to them).
func _talkative(u: Node) -> bool:
	return _barks.has(u) and beat != "terrace"


## `u` is talked to - ridden up to first if far (the talk on arrival).
func _talk_to(u: Node) -> void:
	var p := level.player
	if p.map_position().distance_to(_map(u)) <= TALK_NEAR:
		_interact(u)
	else:
		_going_to = u
		var at := _map(u)
		p.walk_to(at + (p.map_position() - at).normalized() * 1.4)


func _interact(u: Node) -> void:
	if not _barks.has(u) or beat == "terrace":
		return
	_talked_to[u] = true
	var lines: Array = _barks[u]
	for l: String in lines:
		await talk.say(u, l)
	talk.end()


## A right-clicked figure: someone with something to say is talked to,
## anyone else followed (PlayerRider.follow); the fight's foes are the
## fight's. (The left button only selects.)
func _on_commanded(u: Node) -> void:
	if u == _assassin_a or u == _assassin_b or talk.active or not level.controls.enabled:
		return
	if _talkative(u):
		_talk_to(u)
	elif u is LevelFigure:
		_going_to = null
		level.player.follow(u)


## A right click on the ground: on the pond's water, he skips a stone there
## (true: taken - he doesn't wade in; nor while a stone is still out).
func _on_ground_command(at: Vector3) -> bool:
	if talk.active or not level.controls.enabled or not _stones.accepts(_flat(at)):
		return false
	if _stones.throwing:
		return true
	_going_to = null
	_last_throw = _clock
	level.controls.sound.emit("plop_high")
	_stones.throw_at(level.player, _flat(at))
	return true


## What a right click would do at the cursor (PlayerControls.cursor_hook;
## it shows it): talk, follow, attack, skip a stone, walk there - else the
## plain arrow (over himself, and while he is let go of: the left button
## selects him first).
func _cursor_at(pos: Vector2) -> StringName:
	var c := level.controls
	if talk.active or hud.cinema() or not level.player.selected:
		return &"pointer"
	var u := c.hovered()
	if u == _assassin_a or u == _assassin_b:
		return &"attack"
	if u != null and u != level.player:
		return &"talk" if _talkative(u) else &"follow"
	if u != null:
		return &"pointer"
	var hit: Variant = c.ground_at(pos)
	if hit == null:
		return &"pointer"
	if _stones.accepts(_flat(hit)):
		# (As the click takes it: _on_ground_command - nothing while a stone is out.)
		return &"pointer" if _stones.throwing else &"stone"
	return &"walk"


func _on_skipped(count: int) -> void:
	_throws += 1
	_last_throw = _clock
	_best = maxi(_best, count)
	if count == 0:
		hud.note("Plop. It sank.")
	else:
		hud.note("%d skip%s!%s" % [count, "" if count == 1 else "s", "  (best %d)" % _best if _throws > 1 else ""])
	# Odo, on watch nearby, calls out once at a good one.
	var odo := _man("Odo")
	if count >= CHEER_AT and not _cheered and odo \
			and odo.map_position().distance_to(level.player.map_position()) < CHEER_NEAR:
		_cheered = true
		talk.bark(odo, CHEER)


## One of the lord's men by name (null if the scene has none).
func _man(who: String) -> LevelFigure:
	for m in _men:
		if String(m.name) == who:
			return m
	return null


## Where man `k` waits at the library's door (Flow/Men/Door): to one side
## of it or the other, across the view.
func _door_spot(k: int) -> Vector3:
	var door := (_n.get_node("Men/Door") as Node3D).global_position
	var across := level.rig.global_basis.x
	across.y = 0.0
	across = across.normalized() if across.length() > 0.01 else Vector3.RIGHT
	return door + across * DOOR_SIDE * (-1.0 if k % 2 == 0 else 1.0)


## The figures the player can hover and click.
func _units(list: Array) -> void:
	level.controls.units.clear()
	for u in list:
		level.controls.units.append(u)


## The way Barrek leads: the "Route" markers, in order.
func _route() -> Array[Vector3]:
	var out: Array[Vector3] = []
	for m in _n.get_node("Route").get_children():
		out.append((m as Node3D).global_position)
	return out


func _in(zone: String) -> bool:
	var cz: CutawayZones = level.get_node("Cutaways")
	return cz.is_inside(zone)


func _set_ominous(v: float) -> void:
	v = clampf(v, 0.0, 1.0)
	if v > float(level.get("ominous")):
		level.set("ominous", v)


## Barrek comes along the north shore (the "FriendPath" markers, in order)
## to the player - meeting him on the way if he has come toward the gate -
## and stops beside him: at STAGE_SIDE if he is still at the pond's stage
## (`spot`), else on the side Barrek came from.
func _friend_comes(spot: Vector2) -> void:
	var p := level.player
	var path := _n.get_node_or_null("FriendPath")
	var ways: Array[Vector2] = []
	if path:
		for m in path.get_children():
			if m is Node3D:
				ways.append(_map(m))
	for w in ways:
		_friend.walk_to(w)
		while _friend.is_walking():
			if _friend.map_position().distance_to(p.map_position()) < 2.0:
				_friend.stop()
				return
			await get_tree().process_frame
	var at_stage := p.map_position().distance_to(spot) < 3.0
	var me := _friend.map_position()
	var side := STAGE_SIDE if at_stage else (me - p.map_position()).normalized() * 1.7
	_friend.walk_to(p.map_position() + side)
	while _friend.is_walking():
		if not at_stage and _friend.map_position().distance_to(p.map_position()) < 2.0:
			_friend.stop()
		await get_tree().process_frame


static func _map(n: Node) -> Vector2:
	var p := (n as Node3D).global_position
	return Vector2(p.x, p.z)


static func _flat(v: Vector3) -> Vector2:
	return Vector2(v.x, v.z)
