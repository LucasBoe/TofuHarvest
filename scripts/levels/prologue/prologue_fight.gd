class_name PrologueFight
extends Node
## The prologue's one fight (the combat tutorial): the player against two
## assassins.
## - The player, sent at one (a right click), closes in and strikes
##   while in reach. A right click on the ground breaks off.
## - One assassin attacks at a time; the other keeps his distance, prowling
##   round. The one whose turn it is closes in, circles once, steps in and
##   winds up: his blade raised, a red glow. Then he lunges. A player still
##   in reach takes the stab (he can't lose here: the hits stop short of the
##   end). One who stepped back leaves him off balance for a moment (stars
##   over his head), and the player's blows land twice as hard. After each
##   lunge it is the other one's turn.
## - On guard (closing in, circling, keeping off) they parry the player's
##   blows - the blade bounces off, they hold their guard a moment - and
##   the one whose turn it is attacks; while he winds up blows land but
##   don't stop him.
## - The second comes for the Emperor first (the story's errand: add_foe
##   with `busy`): targetable, he turns every blow aside without stopping;
##   the story lets him go (release) and he joins the fight.
## - Stepping aside doesn't end the attack: once the player has stopped and
##   no one is about to strike, he goes back at his foe. One down, he goes
##   on at the other (if he is in the fight yet).
## Feel: a blow freezes the game for a few frames (hit-stop), then the one
## hit slides back (eased out, never through a rail) and the view jolts
## along the blow and springs back; the first wind-up comes in slow motion,
## the killing blow too. The player stands still to swing. His swing
## leaves a trail (sprites/characters/player_swing.png, frame for frame over
## his attack row) and a blow bursts where it lands (sprites/fx/
## hit_burst.png, in game time: the hit-stop holds its first frame). The
## effects are drawn once, unseen, during the cutscene: a first draw stalls
## the game.
## Sounds: a parry is one of the clashes (audio/swords_clash*.wav); swings
## are a generated placeholder.
## `cue` tells the story what happened (for its hints).

## A foe beaten; and all of them (the fight is over).
signal foe_down(fig: LevelFigure)
signal won
## What just happened in the fight: "parried", "winding", "dodged",
## "stabbed", "hit_open".
signal cue(what: String)

enum { APPROACH, CIRCLE, WINDING, LUNGING, STAGGERED, RETREAT, DOWN, PARRY }

## The player strikes within this reach, a stroke every STRIKE_TIME; his
## blade lands STRIKE_LAND into it (his attack row at STRIKE_FPS: the
## swing).
const REACH := 1.6
const STRIKE_TIME := 0.55
const STRIKE_LAND := 0.14
const STRIKE_FPS := 10.0
const FOE_HEALTH := 8
const FOE_SPEED := 2.2
## He circles at this distance (once before each attack, for a time in
## this range), then steps in to STEP_IN and winds up.
const GUARD_DIST := 2.4
const CIRCLE_TIME := Vector2(0.5, 1.0)
## Not his turn: he keeps this far off, going round the player a little
## (HOLD_TURN radians) every HOLD_REPATH seconds, and not within HOLD_CLEAR
## of the one attacking.
const HOLD_DIST := 3.3
const HOLD_TURN := 0.15
const HOLD_REPATH := 0.8
const HOLD_CLEAR := 1.4
const STEP_IN := 1.3
## Spots tried round someone to stand at with nothing between (a table, a
## brazier, the throne): straight in first, then further round each way.
const SPOT_TRIES := 16
## The player stands still out of reach this long: he tries another side.
const STUCK_TIME := 0.5
const WIND_UP := 0.75
## The lunge: this far at most (never closer than 0.7 m), this quick; then
## the stab reaches this far.
const LUNGE_DIST := 1.0
const LUNGE_TIME := 0.14
const STAB_REACH := 0.95
const STAB := 5.0
## The player's health doesn't go under this here.
const FLOOR := 12.0
## Off balance after a miss; backing off after a stab that landed.
const OPEN_TIME := 1.7
const BACK_OFF_DIST := 1.1
const BACK_OFF_TIME := 0.9
## Knocked back by a blow (when off balance: less, so the next one lands);
## the player by a stab.
const KNOCK := 0.25
const KNOCK_OPEN := 0.12
const KNOCK_DOWN := 0.6
const PLAYER_KNOCK := 0.45
## Parrying: he holds his guard this long; the player's blade bounces him
## back this far.
const PARRY_TIME := 0.35
const PARRY_PUSH := 0.2
## Knockbacks and stumbles slide over this long (game seconds, eased out).
const SLIDE_TIME := 0.16
## Off balance he sways between his recover frame and standing.
const SWAY_TIME := 0.28
## Hit-stop (real seconds the game nearly halts) and the view's kick along
## the blow (sprite pixels; it springs back: KICK_DAMP, KICK_FREQ).
const HITSTOP := 0.05
const HITSTOP_OPEN := 0.09
const HITSTOP_STAB := 0.08
const HITSTOP_KILL := 0.2
const HITSTOP_SCALE := 0.03
const KICK := 1.0
const KICK_PARRY := 0.8
const KICK_OPEN := 2.0
const KICK_STAB := 2.5
const KICK_KILL := 3.5
const KICK_DAMP := 16.0
const KICK_FREQ := 38.0
## Slow motion: the first wind-up (the player has time to read it and the
## hint), and after the killing blow.
const FIRST_SLOW := 0.3
const KILL_SLOW := 0.35
const KILL_SLOW_TIME := 0.7
## The assassin's attack row at this pace: wind-up, lunge, stab, recover -
## the second assassin's strike on the Emperor (PrologueFlow) lands on its
## third frame.
const FOE_ATTACK_FPS := 4.0
const HIT := preload("res://audio/npc_hit.wav")
## Blade on blade (a parry), and how loud each plays: the second is the
## louder recording.
const CLASHES: Array[AudioStream] = [preload("res://audio/swords_clash1.wav"), preload("res://audio/swords_clash2.wav")]
const CLASH_DB: Array[float] = [-6.0, -12.0]
## His swing's trail: a cell per frame of his attack row, the same size.
const SWING_TRAIL := preload("res://sprites/characters/player_swing.png")
## Where a blow lands: frames in a row, square.
const HIT_BURST := preload("res://sprites/fx/hit_burst.png")
const BURST_FPS := 18.0
const MIX_RATE := 22050

var level: Level
var foes: Array[Foe] = []
## Set up but not begun yet (begin()): nothing moves, no health bars show,
## it takes no orders. Set it before setup to set the fight up early, in a
## still moment: its effects' first draw (setup prewarms them where the
## fight will be) costs some 130 ms of shader compiling.
var held := false
## Whom the player goes at (null: no one), and whose turn it is to attack.
var target: Foe
var _attacker: Foe
## Whose turn it is to attack (null: no one's).
var attacker: Foe:
	get:
		return _attacker
## The player is at a foe: going for him, or stepped aside and about to go
## back at him.
var pressing: bool:
	get:
		return target != null and target.state != DOWN and (engaged or _resume)
## The player was sent at a foe: he strikes once in reach.
var engaged := false
## Every foe down.
var over := false
## The foe the player is at, else the first one still up (hints, checks).
var foe: LevelFigure:
	get:
		var f := target if target and target.state != DOWN else _first_up()
		return f.fig if f else null

var _first_wind_up := true
var _strike_cd := 0.0
var _repath := 0.0
var _orders := 0
## Turned off the straight way in (he got stuck): round to another side.
var _detour := 0.0
var _stuck := 0.0
## Stepped aside while attacking: back at him once he can (see _player_step).
var _resume := false
## Sliding figures: [who, by, progress 0..1, eased so far].
var _slides: Array = []
var _warming := false
var _trail: Sprite3D
var _trail_row := -1
var _burst: Sprite3D
var _burst_t := INF
var _spark: Sprite3D
var _sfx: Array[AudioStreamPlayer] = []
var _whoosh: AudioStreamWAV
var _clash := 0
# Time: the game's own speed (as it was before the fight slowed it), slow
# motion and hit-stop (until real times, usec), the view's shake.
var _base_scale := 1.0
var _scaled := false
var _slow_scale := 1.0
var _slow_until := 0
var _stop_until := 0
var _kick_vec := Vector3.ZERO
var _kick_amp := 0.0
var _kick_t := 0.0
var _cam_off := Vector3.ZERO
var _cam_written := Vector3.INF
var _real := 0


## One assassin and how his fight goes.
class Foe:
	var fig: LevelFigure
	var health := 0
	var state := 0
	var t := 0.0
	var circled := false
	var side := 1.0
	var lunge_dir := Vector2.ZERO
	var lunge_left := 0.0
	var repath := 0.0
	## On the story's errand (the Emperor): not fighting yet, every blow
	## turned aside (PrologueFight.release ends it).
	var busy := false
	var bar: Sprite3D
	var stars: Sprite3D


func setup(p_level: Level, p_foes: Array) -> void:
	level = p_level
	# After the camera rig (0), before the pixel view copies the camera (100):
	# the shake goes on the camera in between.
	process_priority = 50
	_real = Time.get_ticks_usec()
	level.controls.unit_commanded.connect(_on_sent)
	for i in 4:
		var a := AudioStreamPlayer.new()
		add_child(a)
		_sfx.append(a)
	_whoosh = _make_whoosh()
	_make_trail()
	_burst = _effect(Villagers.rgba(HIT_BURST))
	_burst.hframes = maxi(1, HIT_BURST.get_width() / HIT_BURST.get_height())
	_spark = _effect(_spark_image())
	for fig: LevelFigure in p_foes:
		add_foe(fig)
	_prewarm()


## Another foe; `busy`: on the story's errand first - he fights once the
## story lets him go (release).
func add_foe(fig: LevelFigure, busy := false) -> void:
	var f := Foe.new()
	f.fig = fig
	f.health = FOE_HEALTH
	f.state = APPROACH
	f.busy = busy
	f.side = 1.0 if foes.size() % 2 == 0 else -1.0
	if not busy:
		fig.speed = FOE_SPEED
	f.bar = Villagers.health_bar()
	f.bar.visible = false # (until the marks are first laid out)
	fig.add_child(f.bar)
	f.stars = _effect(_stars_image())
	f.stars.hframes = 2
	f.stars.no_depth_test = false
	foes.append(f)
	if _attacker == null and not busy:
		_attacker = f


## His errand done, `fig` joins the fight.
func release(fig: LevelFigure) -> void:
	var f := _foe_of(fig)
	if f == null or not f.busy or f.state == DOWN:
		return
	f.busy = false
	fig.speed = FOE_SPEED
	fig.play("")
	f.state = APPROACH
	f.circled = false
	if _attacker == null or _attacker.state == DOWN:
		_attacker = f


## Draws each effect once, unseen, while the cutscene bars are still in: a
## sprite's first draw compiles its shader, a stall of some 70 ms otherwise
## - in the middle of the fight.
func _prewarm() -> void:
	var fx: Array[Sprite3D] = [_burst, _spark]
	for f in foes:
		fx.append(f.stars)
	var at := foes[0].fig.global_position + Vector3.UP * 0.8 if foes.size() > 0 else Vector3.ZERO
	_warming = true
	for s in fx:
		s.modulate = Color(1, 1, 1, 0.01)
		s.global_position = at
		s.visible = true
	if _trail:
		_trail.modulate = Color(1, 1, 1, 0.01)
		_trail.frame = mini(2, _trail.hframes - 1)
		_trail.visible = true
	# A health bar too (unshaded, its own material): the foes' first show as
	# the fight begins.
	var bar := Villagers.health_bar()
	bar.texture = Villagers.health_bar_texture(FOE_HEALTH, FOE_HEALTH, true)
	bar.modulate = Color(1, 1, 1, 0.01)
	bar.visible = true
	level.add_child(bar)
	bar.global_position = at
	for i in 3:
		await get_tree().process_frame
	bar.queue_free()
	for s in fx:
		s.visible = false
		s.modulate = Color.WHITE
	if _trail:
		_trail.visible = false
		_trail.modulate = Color.WHITE
	_warming = false


## The trail sprite: on his own, a child of it, its cells laid out like his
## sheet's (see FigureSheet.overlay), shown while his attack row plays.
func _make_trail() -> void:
	var p := level.player
	var sheet := p.foot_sheet()
	_trail_row = p.foot_row("attack")
	if sheet == null or _trail_row <= 0:
		return
	var s := p.sprite()
	_trail = Sprite3D.new()
	_trail.name = "SwingTrail"
	_trail.texture = ImageTexture.create_from_image(sheet.overlay(SWING_TRAIL))
	_trail.hframes = maxi(1, SWING_TRAIL.get_width() / sheet.source_cell.x)
	_trail.pixel_size = s.pixel_size
	_trail.centered = s.centered
	_trail.offset = s.offset
	_trail.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_trail.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	_trail.shaded = false
	_trail.no_depth_test = true
	_trail.visible = false
	s.add_child(_trail)


func _exit_tree() -> void:
	if _scaled:
		Engine.time_scale = _base_scale


func _on_sent(u: Node) -> void:
	var f := _foe_of(u)
	if f and f.state != DOWN and not over and not held:
		target = f
		engaged = true
		_resume = false
		_detour = 0.0
		_stuck = 0.0
		level.player.selected = true
		_orders = level.player.walk_orders


## The fight starts (after a held setup).
func begin() -> void:
	held = false


func _process(delta: float) -> void:
	_time_step()
	if foes.is_empty() or held:
		return
	_slide_step(delta)
	_update_marks()
	_update_trail()
	_burst_step(delta)
	if over:
		return
	_strike_cd -= delta
	_player_step(delta)
	for f in foes:
		if f.state != DOWN and not f.busy:
			_foe_step(f, delta)


# --- the player --------------------------------------------------------------

func _player_step(delta: float) -> void:
	var p := level.player
	# Stepped aside: back at him once he has stopped - and no one is about
	# to strike.
	if _resume and not p.is_moving() and not _striking():
		_resume = false
		if target and target.state != DOWN:
			engaged = true
			_orders = p.walk_orders
	if not engaged or target == null:
		return
	# Sent somewhere else (a right click on the ground): he steps aside.
	if p.walk_orders != _orders:
		engaged = false
		_resume = true
		return
	if _dist(target) > REACH or not _clear(target):
		_repath -= delta
		# Not getting there (his spot out of his way): round another side.
		if p.is_moving():
			_stuck = 0.0
		else:
			_stuck += delta
			if _stuck > STUCK_TIME:
				_stuck = 0.0
				_detour += PI * 0.5
				_repath = 0.0
		if _repath <= 0.0:
			_repath = 0.3
			var at := target.fig.map_position()
			var spot := _spot(at, (p.map_position() - at).rotated(_detour), REACH - 0.5)
			p.walk_to(spot if spot != Vector2.INF else at)
			_orders = p.walk_orders
		return
	_detour = 0.0
	_stuck = 0.0
	# In reach: he stands to swing.
	if p.is_moving():
		p.halt()
	if _strike_cd <= 0.0:
		_strike_cd = STRIKE_TIME
		_strike(target)


## A stroke at `f`: the swing, and as the blade comes round, a blow or a
## parry - or nothing, if he got out of reach.
func _strike(f: Foe) -> void:
	var p := level.player
	p.face_toward(f.fig.map_position())
	p.play("attack", STRIKE_FPS)
	_play(_whoosh, -12.0, randf_range(1.0, 1.2))
	await get_tree().create_timer(STRIKE_LAND, false).timeout
	if over or f.state == DOWN or _dist(f) > REACH + 0.35 or not _clear(f):
		return
	if f.busy:
		_parry(f)
		return
	match f.state:
		APPROACH, CIRCLE, PARRY:
			_parry(f)
		STAGGERED:
			_blow(f, 2, KNOCK_OPEN, HITSTOP_OPEN, KICK_OPEN)
			cue.emit("hit_open")
		WINDING:
			_blow(f, 1, 0.0, HITSTOP, KICK) # (he doesn't stop for it)
		_:
			_blow(f, 1, KNOCK, HITSTOP, KICK)


## On guard he turns the blade aside: it bounces off, he holds his guard
## a moment (PARRY) - then, if it is his turn, he answers with an attack. One on an
## errand turns it aside without stopping.
func _parry(f: Foe) -> void:
	var p := level.player
	_clash = (_clash + 1 + randi() % (CLASHES.size() - 1)) % CLASHES.size() if CLASHES.size() > 1 else 0
	_play(CLASHES[_clash], CLASH_DB[_clash], randf_range(0.94, 1.06))
	_flash_at(_spark, (f.fig.global_position + p.global_position) * 0.5 + Vector3.UP * 0.6, 0.1)
	var back := (p.map_position() - f.fig.map_position()).normalized()
	_slide(p, back * PARRY_PUSH)
	_kick(back, KICK_PARRY)
	_hitstop(HITSTOP * 0.6)
	if not f.busy:
		f.fig.stop()
		f.fig.face_toward(p.map_position())
		f.fig.pose_frame("attack", 1)
		f.state = PARRY
		f.t = PARRY_TIME
	cue.emit("parried")


func _blow(f: Foe, n: int, knock: float, stop: float, kick: float) -> void:
	var p := level.player
	f.health -= n
	f.fig.flash(Color(1.0, 0.35, 0.3), 0.3)
	_play(HIT, -6.0 + 2.0 * (n - 1), randf_range(0.9, 1.1))
	var away := (f.fig.map_position() - p.map_position()).normalized()
	_burst_at(f.fig.global_position + Vector3.UP * 0.65 - Vector3(away.x, 0.0, away.y) * 0.12)
	_hitstop(stop)
	_kick(away, kick)
	if f.health <= 0:
		_fall(f, away)
	elif knock > 0.0:
		_slide(f.fig, away * knock)


## Down: the player goes on at another (one who is fighting); the last one
## ends the fight, in slow motion.
func _fall(f: Foe, away: Vector2) -> void:
	f.state = DOWN
	f.fig.stop()
	_slide(f.fig, away * KNOCK_DOWN)
	if f.fig.has_pose("down"):
		f.fig.play("down")
	else:
		f.fig.lying = true
	f.bar.visible = false
	f.stars.visible = false
	_hitstop(HITSTOP_KILL)
	_kick(away, KICK_KILL)
	var last := _first_up() == null
	if last:
		over = true
		engaged = false
		_slow(KILL_SLOW, HITSTOP_KILL + KILL_SLOW_TIME)
	else:
		if _attacker == f:
			_attacker = _fighter_besides(f)
		if target == f:
			target = _fighter_besides(f)
			engaged = engaged and target != null
	foe_down.emit(f.fig)
	if last:
		won.emit()


# --- the assassins -----------------------------------------------------------

func _foe_step(f: Foe, delta: float) -> void:
	var p := level.player
	var d := _dist(f)
	f.t -= delta
	if _attacker == null or _attacker.state == DOWN or _attacker.busy:
		_attacker = f
	match f.state:
		APPROACH:
			_approach(f, delta, d)
		CIRCLE:
			if f.t <= 0.0 or d < STEP_IN:
				f.circled = true
				f.state = APPROACH
			else:
				f.repath -= delta
				if f.repath <= 0.0:
					f.repath = 0.3
					var at := p.map_position()
					var from := (f.fig.map_position() - at).normalized().rotated(f.side * 0.6)
					var spot := _spot(at, from, GUARD_DIST)
					if spot != Vector2.INF:
						_foe_walk(f, spot)
		WINDING:
			f.fig.face_toward(p.map_position())
			if f.t <= 0.0:
				_lunge(f)
		LUNGING:
			var step := minf(f.lunge_left, LUNGE_DIST / LUNGE_TIME * delta)
			f.lunge_left -= step
			_step_move(f.fig, f.lunge_dir * step)
			if f.lunge_left <= 0.0 or f.t <= 0.0:
				_stab(f)
		STAGGERED:
			if f.t <= 0.0:
				f.fig.play("")
				f.circled = false
				f.state = APPROACH
			elif OPEN_TIME - f.t > 0.3:
				# Swaying, catching his balance.
				var bent := int((OPEN_TIME - f.t) / SWAY_TIME) % 2 == 0
				if bent and f.fig.pose == "":
					f.fig.pose_frame("attack", 3)
				elif not bent and f.fig.pose != "":
					f.fig.play("")
		PARRY:
			if f.t <= 0.0:
				f.fig.play("")
				f.circled = true
				f.state = APPROACH
				# His answer, if it's his turn: straight into an attack (the
				# player's next blow would only be parried again otherwise).
				if f == _attacker and d <= REACH + 0.3:
					_wind_up(f)
		RETREAT:
			if f.t <= BACK_OFF_TIME - 0.25 and f.fig.pose != "" and not f.fig.is_walking():
				var away := (f.fig.map_position() - p.map_position()).normalized()
				_foe_walk(f, f.fig.map_position() + away * BACK_OFF_DIST)
			if f.t <= 0.0:
				f.fig.play("")
				f.circled = false
				f.state = APPROACH


func _approach(f: Foe, delta: float, d: float) -> void:
	if f != _attacker:
		_hold(f, delta)
		return
	var p := level.player
	if d <= STEP_IN and _clear(f):
		_wind_up(f)
		return
	if not f.circled and d <= GUARD_DIST:
		f.state = CIRCLE
		f.t = randf_range(CIRCLE_TIME.x, CIRCLE_TIME.y)
		f.side = -f.side
		f.repath = 0.0
		return
	f.repath -= delta
	if f.repath <= 0.0 or not f.fig.is_walking():
		f.repath = 0.4
		var at := p.map_position()
		var keep := STEP_IN - 0.2 if f.circled else GUARD_DIST - 0.1
		# Where he can get at him (round whatever stands between), else
		# straight at him: the way there goes round it.
		var spot := _spot(at, f.fig.map_position() - at, keep)
		_foe_walk(f, spot if spot != Vector2.INF else at)


## Not his turn: he keeps his distance (HOLD_DIST), prowling round the
## player - clear of the one attacking - and watches him.
func _hold(f: Foe, delta: float) -> void:
	var at := level.player.map_position()
	f.repath -= delta
	if not f.fig.is_walking():
		f.fig.face_toward(at)
	if f.repath > 0.0:
		return
	f.repath = HOLD_REPATH
	var away := f.fig.map_position() - at
	if away.length() < 0.01:
		away = Vector2.RIGHT
	var to := _spot(at, away.rotated(f.side * HOLD_TURN), HOLD_DIST)
	if to != Vector2.INF and _attacker and _attacker != f and to.distance_to(_attacker.fig.map_position()) < HOLD_CLEAR:
		to = _spot(at, away.rotated(f.side * HOLD_TURN * 6.0), HOLD_DIST)
	if to == Vector2.INF or to.distance_to(f.fig.map_position()) < 0.3:
		return
	_foe_walk(f, to)
	if not f.fig.is_walking():
		f.side = -f.side # (a rail that way: round the other way)


func _wind_up(f: Foe) -> void:
	var p := level.player
	f.state = WINDING
	f.t = WIND_UP
	f.fig.stop()
	f.fig.face_toward(p.map_position())
	f.fig.pose_frame("attack", 0)
	f.fig.flash(Color(1.7, 0.45, 0.45), WIND_UP)
	if _first_wind_up:
		# The first time, in slow motion: time to read it (and the hint).
		_first_wind_up = false
		_slow(FIRST_SLOW, 60.0)
	cue.emit("winding")


func _lunge(f: Foe) -> void:
	var p := level.player
	f.state = LUNGING
	f.t = LUNGE_TIME * 1.5
	var to := p.map_position() - f.fig.map_position()
	f.lunge_dir = to.normalized()
	f.lunge_left = clampf(to.length() - 0.7, 0.0, LUNGE_DIST)
	f.fig.pose_frame("attack", 1)
	_play(_whoosh, -10.0, 0.75)
	_slow_until = 0 # (the first wind-up's slow motion ends here)


func _stab(f: Foe) -> void:
	var p := level.player
	f.fig.pose_frame("attack", 2)
	if _dist(f) <= STAB_REACH and _clear(f):
		# Still in reach: it lands.
		p.hurt(clampf(p.health - FLOOR, 0.0, STAB))
		var s := p.sprite()
		s.modulate = Color(1.8, 0.45, 0.45)
		create_tween().tween_property(s, "modulate", Color.WHITE, 0.35)
		_slide(p, f.lunge_dir * PLAYER_KNOCK)
		_play(HIT, -4.0, 0.7)
		_burst_at(p.global_position + Vector3.UP * 0.65 + Vector3(f.lunge_dir.x, 0.0, f.lunge_dir.y) * -0.1, Color(1.0, 0.62, 0.55))
		_hitstop(HITSTOP_STAB)
		_kick(f.lunge_dir, KICK_STAB)
		_strike_cd = maxf(_strike_cd, 0.45)
		f.state = RETREAT
		f.t = BACK_OFF_TIME
		cue.emit("stabbed")
	else:
		# He stepped back: the blade cuts the air, and the lunge carries the
		# assassin on, off balance.
		f.state = STAGGERED
		f.t = OPEN_TIME
		_slide(f.fig, f.lunge_dir * 0.3)
		cue.emit("dodged")
	# The other one's turn next.
	var next := _fighter_besides(f)
	if next:
		_attacker = next
		next.circled = false
	await get_tree().create_timer(0.15, false).timeout
	if f.state in [STAGGERED, RETREAT] and f.fig.pose == "attack":
		f.fig.pose_frame("attack", 3)


func _foe_walk(f: Foe, to: Vector2) -> void:
	var g := level.ground as GridGround
	if g and not g.is_walkable(to):
		to = f.fig.map_position().lerp(to, 0.5)
		if not g.is_walkable(to):
			return
	f.fig.walk_to(to)


func _foe_of(u: Node) -> Foe:
	for f in foes:
		if f.fig == u:
			return f
	return null


## The first foe not down (one on an errand too), or null.
func _first_up() -> Foe:
	for f in foes:
		if f.state != DOWN:
			return f
	return null


## Another foe in the fight (not down, not on an errand) than `f`, or null.
func _fighter_besides(f: Foe) -> Foe:
	for o in foes:
		if o != f and o.state != DOWN and not o.busy:
			return o
	return null


## Someone is about to strike (winding up, lunging).
func _striking() -> bool:
	for f in foes:
		if f.state == WINDING or f.state == LUNGING:
			return true
	return false


# --- feel --------------------------------------------------------------------

## Slides a figure (the foe or the player) by `by` over SLIDE_TIME, easing
## out - a knockback, a stumble. It stops at a rail or a wall.
func _slide(who: Node3D, by: Vector2) -> void:
	_slides.append([who, by, 0.0, 0.0])


func _slide_step(delta: float) -> void:
	for sl: Array in _slides.duplicate():
		sl[2] = minf(sl[2] + delta / SLIDE_TIME, 1.0)
		var e := 1.0 - pow(1.0 - sl[2], 3.0)
		var moved := _step_move(sl[0], sl[1] * (e - sl[3]))
		sl[3] = e
		if not moved or sl[2] >= 1.0:
			_slides.erase(sl)


## Moves a figure a small step on the ground, if nothing is in the way
## (false: it stays).
func _step_move(who: Node3D, by: Vector2) -> bool:
	var from := Vector2(who.global_position.x, who.global_position.z)
	var to := from + by
	var g := level.ground as GridGround
	if g and not (g.line_clear(from, to) and g.is_walkable(to)):
		return false
	if who is LevelFigure:
		(who as LevelFigure).place(to)
	else:
		who.global_position.x = to.x
		who.global_position.z = to.y
	return true


## The view jolts against a blow going `dir` on the ground (as it shows on
## the screen), `px` pixels, and springs back; a weaker kick doesn't cut a
## stronger one short.
func _kick(dir: Vector2, px: float) -> void:
	var cam := level.rig.camera if level.rig else null
	if cam == null or px < _kick_amp * exp(-KICK_DAMP * _kick_t):
		return
	var d3 := Vector3(dir.x, 0.0, dir.y)
	var on_screen := Vector2(d3.dot(cam.global_basis.x), d3.dot(cam.global_basis.y))
	if on_screen.length() < 0.001:
		return
	on_screen = on_screen.normalized()
	# The camera's own axes in the rig's frame (it sits in the rig).
	_kick_vec = -(cam.transform.basis.x * on_screen.x + cam.transform.basis.y * on_screen.y)
	_kick_amp = px
	_kick_t = 0.0


## A blow outside the fight (the story's: the Emperor stabbed) that should
## land as hard as one in it: the burst at `at` (tinted), the hit-stop
## (`stop` s), the view's jolt along `dir` (`kick` px) and slow motion
## (`slow`, for `slow_secs` real seconds; 0: none).
func impact(at: Vector3, dir: Vector2, tint: Color, stop: float, kick: float, slow := 1.0, slow_secs := 0.0) -> void:
	if tint.a > 0.0:
		_burst_at(at, tint)
	if stop > 0.0:
		_hitstop(stop)
	_kick(dir, kick)
	if slow_secs > 0.0:
		_slow(slow, slow_secs)


func _hitstop(secs: float) -> void:
	_stop_until = maxi(_stop_until, Time.get_ticks_usec() + int(secs * 1e6))


func _slow(scale: float, secs: float) -> void:
	_slow_scale = scale
	_slow_until = Time.get_ticks_usec() + int(secs * 1e6)


## The game's speed (hit-stop, slow motion) and the view's shake, by real
## time.
func _time_step() -> void:
	var now := Time.get_ticks_usec()
	var dt := (now - _real) / 1e6
	_real = now
	var s := 1.0
	if now < _slow_until:
		s = _slow_scale
	if now < _stop_until:
		s = HITSTOP_SCALE
	# (Only while the fight slows it: the game's speed is its own otherwise.)
	if s != 1.0:
		if not _scaled:
			_base_scale = Engine.time_scale
			_scaled = true
		Engine.time_scale = _base_scale * s
	elif _scaled:
		Engine.time_scale = _base_scale
		_scaled = false
	# The kick: the camera moved on its own plane (the rig puts it back each
	# frame; if it didn't, take the last offset off first).
	var cam := level.rig.camera if level and level.rig else null
	if cam == null or (_kick_amp == 0.0 and _cam_off == Vector3.ZERO):
		return
	var cp := cam.position
	if cp.is_equal_approx(_cam_written):
		cp -= _cam_off
	_kick_t += dt
	var amp := _kick_amp * exp(-KICK_DAMP * _kick_t) * cos(KICK_FREQ * _kick_t)
	if _kick_t > 0.4:
		_kick_amp = 0.0
		amp = 0.0
	_cam_off = _kick_vec * amp * CameraController.SPRITE_PIXEL
	cam.position = cp + _cam_off
	_cam_written = cam.position


## Their health bars and, off balance, the stars over their heads.
func _update_marks() -> void:
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return
	var up := CameraController.upright(cam) * CameraController.SPRITE_PIXEL
	for f in foes:
		if not f.fig.visible:
			continue
		var top := f.fig.height_px() + 3.0
		f.bar.visible = f.state != DOWN
		if f.bar.visible:
			f.bar.texture = Villagers.health_bar_texture(maxf(f.health, 0.0), FOE_HEALTH, true)
			f.bar.position = up * top
		if _warming:
			continue
		f.stars.visible = f.state == STAGGERED
		if f.stars.visible:
			f.stars.global_position = f.fig.global_position + up * (top + Villagers.BAR_H + 2.0)
			f.stars.frame = int(Time.get_ticks_msec() / 150.0) % 2


func _dist(f: Foe) -> float:
	return level.player.map_position().distance_to(f.fig.map_position())


## Nothing stands between the player and `f` (a blade gets through).
func _clear(f: Foe) -> bool:
	var g := level.ground as GridGround
	return g == null or g.line_clear(level.player.map_position(), f.fig.map_position())


## A spot `dist` from map point `at`, as near the way `dir` as can be, that
## one can stand on with nothing between it and `at`. INF: none.
func _spot(at: Vector2, dir: Vector2, dist: float) -> Vector2:
	if dir.length() < 0.01:
		dir = Vector2.RIGHT
	dir = dir.normalized()
	var g := level.ground as GridGround
	if g == null:
		return at + dir * dist
	for i in SPOT_TRIES:
		var a := ceili(i / 2.0) * TAU / SPOT_TRIES * (1.0 if i % 2 == 1 else -1.0)
		var s := at + dir.rotated(a) * dist
		if g.is_walkable(s) and g.line_clear(s, at):
			return s
	return Vector2.INF


func _play(stream: AudioStream, db: float, pitch: float) -> void:
	for a in _sfx:
		if not a.playing:
			a.stream = stream
			a.volume_db = db
			a.pitch_scale = pitch
			a.play()
			return


func _effect(img: Image) -> Sprite3D:
	var s := Sprite3D.new()
	s.texture = ImageTexture.create_from_image(img)
	s.pixel_size = CameraController.SPRITE_PIXEL
	s.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	s.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	s.shaded = false
	s.no_depth_test = true
	s.visible = false
	level.add_child(s)
	return s


## His trail follows his frame: the trail's cell for the frame of his
## attack row he is on (and his facing).
func _update_trail() -> void:
	if _trail == null or _warming:
		return
	var s := level.player.sprite()
	var i := s.frame - _trail_row * s.hframes
	_trail.visible = i >= 0 and i < _trail.hframes
	if _trail.visible:
		_trail.frame = i
		_trail.flip_h = s.flip_h


func _burst_at(at: Vector3, tint := Color.WHITE) -> void:
	_burst.global_position = at
	_burst.modulate = tint
	_burst.flip_h = randf() < 0.5
	_burst.frame = 0
	_burst.visible = true
	_burst_t = 0.0


## The burst plays out in game time: slowed to a crawl, the hit-stop holds
## its first frame.
func _burst_step(delta: float) -> void:
	if _burst_t == INF or _warming:
		return
	_burst_t += delta
	var f := int(_burst_t * BURST_FPS)
	if f >= _burst.hframes:
		_burst.visible = false
		_burst_t = INF
	else:
		_burst.frame = f


func _flash_at(s: Sprite3D, at: Vector3, secs: float) -> void:
	s.global_position = at
	s.flip_h = not s.flip_h
	s.visible = true
	await get_tree().create_timer(secs, false, false, true).timeout
	s.visible = false


# --- placeholder art and sounds -------------------------------------------------

## Sparks off a parried blade: a pale star, 7 px.
static func _spark_image() -> Image:
	var img := Image.create_empty(7, 7, false, Image.FORMAT_RGBA8)
	var c := Color(1.0, 0.95, 0.6)
	for i in 7:
		if i != 3:
			img.set_pixel(i, 3, c if absi(i - 3) < 3 else Color(1, 0.7, 0.3))
			img.set_pixel(3, i, c if absi(i - 3) < 3 else Color(1, 0.7, 0.3))
	img.set_pixel(3, 3, Color.WHITE)
	for o: Vector2i in [Vector2i(1, 1), Vector2i(5, 1), Vector2i(1, 5), Vector2i(5, 5)]:
		img.set_pixel(o.x, o.y, Color(1, 0.8, 0.4))
	return img


## Off balance: three little stars in a row, two frames (they twinkle).
static func _stars_image() -> Image:
	var img := Image.create_empty(14, 3, false, Image.FORMAT_RGBA8)
	var c := Color(1.0, 0.86, 0.3)
	for f in 2:
		for k in 3:
			var x := f * 7 + 1 + k * 2
			var y := 1 + ((k + f) % 2) - (0 if (k + f) % 2 else 1)
			img.set_pixel(x, clampi(y, 0, 2), c)
	return img


## A swing: noise through a low-pass that opens and closes, swelling and
## fading.
static func _make_whoosh() -> AudioStreamWAV:
	var n := int(0.2 * MIX_RATE)
	var out := PackedFloat32Array()
	out.resize(n)
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var lp := 0.0
	var lp2 := 0.0
	for i in n:
		var t := float(i) / n
		var cut := lerpf(0.04, 0.3, sin(PI * t))
		lp += (rng.randf_range(-1.0, 1.0) - lp) * cut
		lp2 += (lp - lp2) * cut
		out[i] = lp2 * sin(PI * pow(t, 0.6))
	return _wav(out, 0.8)


## 16-bit mono at MIX_RATE, scaled to `peak`.
static func _wav(samples: PackedFloat32Array, peak: float) -> AudioStreamWAV:
	var top := 0.0001
	for v in samples:
		top = maxf(top, absf(v))
	var data := PackedByteArray()
	data.resize(samples.size() * 2)
	for i in samples.size():
		data.encode_s16(i * 2, int(clampf(samples[i] / top * peak, -1.0, 1.0) * 32767.0))
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = MIX_RATE
	w.stereo = false
	w.data = data
	return w
