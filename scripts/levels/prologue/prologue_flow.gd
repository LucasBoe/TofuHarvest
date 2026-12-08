class_name PrologueFlow
extends Node
## The prologue's story - "Returning Home", Act I: The End of an Age - beat
## by beat, each a coroutine (the script: docs/prologue_transcript.md):
##   garden    by the pond in the palace garden, stones to skip; Barrek
##             finds the player, tells him the Emperor has asked to see him
##             and goes ahead to the courtyard; how to move and look about
##   palace    Barrek: "Follow me." He leads through the court (courtiers
##             to talk to on the way), waiting whenever the player lags
##   library   on through the library up to the terrace, as a cutscene
##             (bars, the controls rest; the player walks behind Barrek):
##             the light turns ominous on the way (`ominous` on the level,
##             for its mood)
##   terrace   the Emperor over his burning capital; he sends Barrek away
##             (the bars go once he has gone) and the player for a drink (a
##             cutscene) - the assassins: the fight (the combat tutorial);
##             the dying Emperor's artifact, his blood spreading
## People: left click talks (rides up first), right click follows them.
## Places and people are nodes under the scene's "Flow" node (markers, the
## route Barrek leads along, LevelFigures, the pebbles, the drinks table),
## so they move in the editor; Barrek is the court's hooded figure.
## Dev (after `--`): --beat=<name> starts at that beat, --autotalk picks
## every first answer, --nostory leaves the level to itself (walk tests).

const BEATS := ["garden", "palace", "library", "terrace"]
## What the Emperor hands over (placeholder name).
const RELIC := "the Emperor's artifact"
## His face on the pin that shows where he went once the camera lost him
## (FocusMarker).
const PLAYER_PORTRAIT := preload("res://sprites/characters/player_portrait_no_horse.png")
## Barrek comes by after this long in the garden at the latest (seconds),
## sooner once a stone or two has been skipped.
const FRIEND_WAIT := 22.0
const FRIEND_AFTER_STONES := 6.0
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
var _fight_seen := {}
var _drinking := false
var _blood: BloodPool


func setup(p_level: Level) -> void:
	level = p_level
	_n = level.get_node("Flow")
	_friend = level.get_node("Court/Figure")
	_friend_home = _friend.global_position
	_friend.solid = false
	_emperor = _n.get_node("Emperor")
	_emperor_seat = _emperor.global_position
	_assassin_a = _n.get_node("AssassinA")
	_assassin_b = _n.get_node("AssassinB")
	_stones = _n.get_node("Stones")
	_drinks = _n.get_node("Drinks")
	for c in _n.get_node("Courtiers").get_children():
		if c is LevelFigure:
			_courtiers.append(c)
	_friend.set_meta("voice", 1.05)
	_emperor.set_meta("voice", 0.85)
	for c in _courtiers:
		_barks[c] = Array(c.get_meta("lines", PackedStringArray(["..."])))
	talk = LevelTalk.add_to(level)
	talk.auto = level.args.has("autotalk")
	hud = StoryHud.new()
	level.add_child(hud)
	var marker := FocusMarker.new()
	marker.setup(level, PLAYER_PORTRAIT, hud.view_band)
	level.add_child(marker)
	for a: LevelFigure in [_assassin_a, _assassin_b]:
		a.visible = false
	level.controls.unit_clicked.connect(_on_clicked)
	level.controls.unit_commanded.connect(_on_commanded)
	_stones.skipped.connect(_on_skipped)
	if level.args.has("nostory"):
		_units([_friend] + _courtiers)
		return
	# The Emperor stands at the parapet, watching the city burn.
	var view := (_n.get_node("EmperorView") as Node3D).global_position
	_emperor.place(_flat(view), view.y)
	if not level.args.has("beat"):
		hud._black.modulate.a = 1.0 # (the opening card fades in from black)
	_run.call_deferred(String(level.args.get("beat", "garden")))


## While the controls rest (cutscenes, talks) the camera can still be panned
## away; Space or C brings it back onto the player, as they do in play (the
## controls ignore every key while they rest). Any framing a talk or the
## balcony asked for comes back with it.
func _unhandled_input(event: InputEvent) -> void:
	if level == null or level.controls.enabled or not (event is InputEventKey):
		return
	var k := event as InputEventKey
	if k.pressed and not k.echo and (k.physical_keycode == KEY_SPACE or k.physical_keycode == KEY_C):
		level.rig.unframe()
		level.rig.follow(level.player)
		get_viewport().set_input_as_handled()


func _process(delta: float) -> void:
	_clock += delta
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
	_units([_friend] + _courtiers)
	p.selected = true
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
	_units([_stones])
	await hud.card("Prologue: Returning Home", "Act I - The End of an Age", 2.5)
	hud.hint("Left-click the pebbles by the water to skip a stone.")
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
		await get_tree().process_frame
	while _stones.throwing:
		await get_tree().process_frame
	hud.hint("")
	_friend.visible = true
	_friend.walk_to(p.map_position() + Vector2(-1.6, 0.4))
	while _friend.is_walking():
		if _friend.map_position().distance_to(p.map_position()) < 2.0:
			_friend.stop()
		await get_tree().process_frame
	await _garden_talk()
	# He goes ahead to the courtyard and waits on its rune circle.
	_units([_friend, _stones] + _courtiers)
	_friend.speed = LEAD_SPEED
	_friend.walk_to(_flat(_friend_home), _friend_home.y)
	hud.objective("Meet Barrek in the courtyard")
	# The movement tutorial.
	p.selected = true
	hud.hint("Right-click the ground to walk there.")
	var from := p.map_position()
	while p.map_position().distance_to(from) < 4.0 and not _met():
		await get_tree().process_frame
	hud.hint("W A S D or middle-drag move the view - scroll to zoom - Space follows you.")
	var t0 := _clock
	while not _met():
		if _clock - t0 > 8.0:
			hud.hint("")
		await get_tree().process_frame
	hud.hint("")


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
			await talk.say(b, "Wild nature like the swamplands is hard to find between these walls.")
		1:
			await talk.say(b, "Strange, isn't it? The world is falling apart around us, yet it's so peaceful here.")
		2:
			await talk.say(b, "Funny. The old man used to hide here himself, back when his legs still allowed it.")
	await talk.say(b, "Anyway, the Emperor has asked to see you.")
	await talk.say(b, "He hasn't slept since the news arrived. He walks the terrace at night and watches the city burn.")
	await talk.say(b, "Take your time. I'll be waiting in the courtyard.")
	talk.end()


# --- palace ------------------------------------------------------------

func _palace() -> void:
	_friend.stop()
	await talk.say(_friend, "There you are. Follow me.")
	talk.end()
	hud.objective("Follow Barrek")
	level.player.selected = true
	_lead(0)
	hud.hint("Left-click people to talk to them - Barrek waits for you.")
	var t0 := _clock
	while _talked_to.is_empty() and _clock - t0 < 20.0 and not _in("rotunda"):
		await get_tree().process_frame
	hud.hint("")
	while not _in("rotunda"):
		await get_tree().process_frame


## Barrek leads along the route's markers from `first` on, waiting while
## the player lags behind.
func _lead(first: int) -> void:
	if _leading:
		return
	_leading = true
	var b := _friend
	b.speed = LEAD_SPEED
	var route := _route()
	for k in range(first, route.size()):
		var wp: Vector3 = route[k]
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
	# A cutscene from here until Barrek has left the terrace: the bars, the
	# controls rest, the player walks behind him.
	while talk.active:
		await get_tree().process_frame
	_going_to = null
	level.controls.enabled = false
	p.selected = false
	_units([])
	hud.hint("")
	hud.bars(true)
	level.rig.follow(p)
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
	level.controls.enabled = false
	p.selected = false
	hud.bars(true) # (on already, but for a dev start here)
	_prime_blood()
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
	_see_off(b)
	# He looks over the burning capital.
	await talk.pause(0.4)
	e.face_toward(at + Vector2(-2.0, -3.0))
	await talk.pause(1.6)
	await talk.say(e, "This city stood long before our oldest histories were written. And here I stand, watching it burn.")
	var i := await talk.ask(e, "All my life, I believed we had banished the ancient demons. But somewhere along the road, we became them ourselves.",
		["There is still time to leave.", LevelTalk.GO_ON])
	if i == 0:
		await talk.say(e, "An emperor who runs is only a man with a fancy hat.")
	# He shakes his head.
	_shake_head(e)
	await talk.pause(1.3)
	await talk.say(e, "I need to sit down. Be so kind and fetch me a drink. Pour yourself one while you're at it.")
	talk.end()
	await _fetch_drink()
	# The assassins: one comes at the player, the other for the Emperor.
	for a: LevelFigure in [_assassin_a, _assassin_b]:
		a.visible = true
		a.lying = false
		a.play("")
		a.flash(Color(0.2, 0.2, 0.25), 0.6)
	var fight := PrologueFight.new()
	fight.name = "Fight"
	add_child(fight)
	fight.setup(level, [_assassin_a])
	# The other is after the Emperor first (he joins the fight after).
	fight.add_foe(_assassin_b, true)
	fight.cue.connect(_on_fight_cue)
	_units([_assassin_a, _assassin_b])
	await get_tree().create_timer(0.4).timeout
	# The cutscene is over: the fight is the player's.
	hud.bars(false)
	level.controls.enabled = true
	p.selected = true
	hud.hint("Assassins! Right-click one to attack.")
	var b_done := [false]
	_strike_emperor(b_done)
	await fight.won
	hud.hint("")
	_units([e])
	while not b_done[0]:
		await get_tree().process_frame
	await _death()


## Barrek leaving: once he is off the terrace (or gone), the cutscene ends
## - unless the drink's has begun.
func _see_off(b: LevelFigure) -> void:
	var cz: CutawayZones = level.get_node("Cutaways")
	var t0 := _clock
	while b.visible and cz.contains("balcony", b.global_position) and _clock - t0 < 15.0:
		await get_tree().process_frame
	if not _drinking:
		hud.bars(false)


## Fetching the drink, as a cutscene (bars; the controls rest): the Emperor
## goes to sit on his throne, the player to the side table; he pours two
## cups, takes them and carries them over - halfway there it returns (the
## assassins come): he stops and lets the cups fall.
func _fetch_drink() -> void:
	var p := level.player
	var e := _emperor
	_drinking = true
	level.controls.enabled = false
	p.selected = false
	_units([])
	hud.objective("")
	hud.hint("")
	hud.bars(true)
	e.walk_to(_flat(_emperor_seat), _emperor_seat.y)
	e.arrived.connect(_sit_emperor, CONNECT_ONE_SHOT)
	var table := _drinks.map_position()
	p.walk_to(table + DRINK_STAND)
	await _arrival(p, 10.0)
	p.face_toward(table)
	await get_tree().create_timer(0.5).timeout
	_drinks.pour()
	await get_tree().create_timer(1.0).timeout
	_drinks.take()
	p.hold(DrinksTable.cups_texture(), CUPS_AT)
	await get_tree().create_timer(0.4).timeout
	var t1 := _clock
	while (e.is_walking() or e.pose != "sit") and _clock - t1 < 12.0: # (he sits first)
		await get_tree().process_frame
	var at := e.map_position()
	p.walk_to(at + (p.map_position() - at).normalized() * 1.6)
	var from := p.map_position()
	var half := from.distance_to(at) * 0.5
	while p.is_moving() and p.map_position().distance_to(from) < half:
		await get_tree().process_frame
	p.walk_to(p.map_position())
	p.hold(null)


## Until `p` stops walking (at most `secs`).
func _arrival(p: PlayerRider, secs: float) -> void:
	var t0 := _clock
	while p.is_moving() and _clock - t0 < secs:
		await get_tree().process_frame


## The Emperor turns his head this way and that, twice.
func _shake_head(e: LevelFigure) -> void:
	await get_tree().create_timer(0.3).timeout
	e.play("shake", SHAKE_FPS)
	await get_tree().create_timer(8.0 / SHAKE_FPS).timeout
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
	var first := not _fight_seen.has(what)
	_fight_seen[what] = true
	match what:
		"winding":
			if not _fight_seen.has("dodged"):
				hud.hint("He's about to strike - right-click the ground to step back!")
		"dodged":
			if first:
				hud.hint("He missed! Strike now, while he's off balance.")
		"hit_open":
			if first:
				hud.hint("Hard blows land while he's off balance.")
				var text := hud._hint.text
				await get_tree().create_timer(3.0).timeout
				if hud._hint.text == text:
					hud.hint("")


## The second assassin: to the Emperor - who rises from his throne to meet
## him - a stab; then he turns on the player (the fight lets him go).
func _strike_emperor(done: Array) -> void:
	var b := _assassin_b
	var e := _emperor
	b.speed = 1.6
	await get_tree().create_timer(1.2).timeout
	b.walk_to(e.map_position() + Vector2(0.9, 1.2))
	await get_tree().create_timer(0.6).timeout
	await _rise_emperor()
	var at := e.map_position()
	b.walk_to(at + Vector2(0.9, 0.5))
	while b.is_walking():
		await get_tree().process_frame
	b.face_toward(at)
	e.face_toward(b.map_position())
	# The wind-up, the lunge; the stab lands on the third frame.
	b.play("attack", PrologueFight.FOE_ATTACK_FPS, false)
	b.flash(Color(1.6, 0.5, 0.5), 0.5)
	await get_tree().create_timer(2.0 / PrologueFight.FOE_ATTACK_FPS).timeout
	e.stop()
	e.flash(Color(1.0, 0.3, 0.3), 0.6)
	e.play("hit", 5.0, false)
	await get_tree().create_timer(0.7).timeout
	e.play("dying", DYING_FPS)
	_bleed()
	# His errand done, he turns on the player.
	var fight := get_node_or_null("Fight") as PrologueFight
	if fight:
		fight.release(b)
	done[0] = true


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
	level.controls.enabled = false
	await get_tree().create_timer(0.8).timeout
	await talk.say(e, "Come here, son.")
	var at := e.map_position()
	p.walk_to(at + (p.map_position() - at).normalized() * 1.3)
	var t0 := _clock
	while p.is_moving() and _clock - t0 < 6.0:
		await get_tree().process_frame
	await talk.say(e, "We have failed. I have failed you.")
	await talk.say(e, "Your people still keep the old gods, don't they?")
	# He raises the artifact and hands it over.
	await talk.pause(0.4)
	e.play("give", 3.0, false)
	await talk.pause(1.0)
	await talk.say(e, "Take this. Go back to the swamplands. Go home. There may still be time.")
	e.play("dying", DYING_FPS)
	hud.note("Received %s" % RELIC, 2.6)
	await talk.pause(1.2)
	# He struggles to breathe.
	e.play("dying", GASP_FPS)
	e.flash(Color(0.75, 0.55, 0.55), 1.4)
	await talk.pause(1.5)
	e.play("dying", DYING_FPS * 0.6)
	await talk.say(e, "We may be witnessing the end of an age. But it does not have to be the end of our kind.")
	talk.end()
	# He is gone.
	await get_tree().create_timer(0.6).timeout
	e.play("dead")
	await get_tree().create_timer(1.4).timeout


func _ending() -> void:
	level.controls.enabled = false
	level.player.selected = false
	await hud.fade(true, 2.0)
	await hud.card("End of Act I", "The End of an Age", 4.0, false)


# --- people ------------------------------------------------------------

## A left-clicked figure: the pebbles throw, people talk (riding up first if
## far); the fight's foe is the fight's.
func _on_clicked(u: Node) -> void:
	if talk.active or u == _assassin_a or u == _assassin_b or not level.controls.enabled:
		return
	var p := level.player
	if p.map_position().distance_to(_map(u)) <= TALK_NEAR:
		_interact(u)
	else:
		_going_to = u
		var at := _map(u)
		p.walk_to(at + (p.map_position() - at).normalized() * 1.4)


func _interact(u: Node) -> void:
	if u == _stones:
		if not _stones.throwing:
			_last_throw = _clock
			_stones.throw(level.player.global_position + Vector3.UP * StoneSkipping.HAND_HEIGHT)
		return
	if not _barks.has(u) or beat == "terrace":
		return
	_talked_to[u] = true
	var lines: Array = _barks[u]
	for l: String in lines:
		await talk.say(u, l)
	talk.end()


## A right-clicked figure: people are followed (PlayerRider.follow), the
## pebbles thrown as on a left click; the fight's foe is the fight's.
func _on_commanded(u: Node) -> void:
	if u == _assassin_a or u == _assassin_b or talk.active or not level.controls.enabled:
		return
	if u is LevelFigure:
		_going_to = null
		level.player.follow(u)
	else:
		_on_clicked(u)


func _on_skipped(count: int) -> void:
	_throws += 1
	_last_throw = _clock
	_best = maxi(_best, count)
	if count == 0:
		hud.note("Plop. It sank.")
	else:
		hud.note("%d skip%s!%s" % [count, "" if count == 1 else "s", "  (best %d)" % _best if _throws > 1 else ""])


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


static func _map(n: Node) -> Vector2:
	var p := (n as Node3D).global_position
	return Vector2(p.x, p.z)


static func _flat(v: Vector3) -> Vector2:
	return Vector2(v.x, v.z)
