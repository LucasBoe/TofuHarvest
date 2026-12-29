class_name LevelTalk
extends Node
## Story talks on a hand-built level, for a scenario's script (coroutines):
##
##   var i := await talk.ask(figure, "what they say", ["answer", "answer"])
##   await talk.say(figure, "what they say")     # the player goes on
##   talk.end()
##
## As Chapter I's hamlet talk: the line typed out in a speech bubble
## over the figure's head (SpeechBubble), then the player's answers in a
## bubble of his own under his feet; the picked one stays there a beat,
## then the next line comes. A line with nothing to answer (say) shows a
## little arrow at its end instead: a click anywhere, Enter or Space goes on
## (a click or Space while it types shows it all; one right after the line is
## complete doesn't count: SpeechBubble.GO_GUARD). The camera frames the two
## and the player's controls rest from the first line until end().
## The bubbles pop open and shrink away (SpeechBubble.close()); when someone
## else speaks, the bubble closes over the last speaker before it opens over
## the next. Each speaker's bubble has their own tint: a "bubble" metadata Color on
## the figure (tint()), as their mumble's pitch is their "voice" - and their
## own mumble, if they have one, their "voice_clip" (an AudioStream).
## What a left click does, the same everywhere (the user, 2026-12-27): it
## fills the line in, the next goes on. With the gold arrow the game waits
## for that, a click anywhere; without it the line goes by itself (a shout:
## bark), and only a click on its bubble closes it early.
## `speaker`: a node with sprite() -> Sprite3D (LevelFigure).

## A bubble's tail points this many art pixels over the speaker's head.
const HEAD_GAP := 1.0
## The lord's bubble hangs this far under his feet (screen px).
const REPLY_GAP := 6.0
## How long the lord's picked line stays up before the talk goes on.
const REPLY_BEAT := 0.7
## The lord mumbles a little deeper (pitch).
const LORD_VOICE := 0.8
## Longest line in either bubble (UI pixels, about 40 letters).
const LINE_W := 320
## Spare room over the bubble while the camera frames a talk (screen px).
const FRAME_ROOM := 48.0
## The answer that says nothing (silence as a choice, in ask()): not kept
## in the lord's bubble.
const GO_ON := "..."
## A shout (bark) stays up this long once typed out.
const BARK_HOLD := 2.6
## The lord's portrait in his bubble (as his HUD card): on horseback, on foot.
const LORD_PORTRAIT := PlayerPortrait.PORTRAIT
const LORD_PORTRAIT_FOOT := preload("res://sprites/characters/player_portrait_no_horse.png")
## A portrait cut from a speaker's sprite: each art pixel ZOOM UI pixels
## (ZOOM_SMALL for figures at most SMALL_FIGURE pixels tall, the villagers'),
## as many as fill the bubble's portrait square. The head: the first row at
## least HEAD_W pixels wide (under a spear's tip).
const PORTRAIT_ZOOM := 3
const PORTRAIT_ZOOM_SMALL := 4
const SMALL_FIGURE := 13
const HEAD_W := 4

var level: Level
## Dev: answers pick themselves (the first) and lines show at once -
## scripted playthroughs.
var auto := false
## A talk is on (from the first line until end()).
var active := false
## The view rests here (map space) instead of on the speaker while the talk
## goes on, `look_low` below the middle (CameraController.frame): what is
## spoken of, far off - the bubble stays at the screen's edge on the
## speaker's side, low (LOOK_BUBBLE of the height: clear of the quests).
## INF: the speaker. end() clears it.
var look_at := Vector2.INF
var look_low := 0.0
const LOOK_BUBBLE := 0.8

var _bubble: SpeechBubble
var _reply: SpeechBubble
## The shout's own bubble (bark), who shouts, and how long it stays up.
var _shout: SpeechBubble
var _shouter: Node3D
var _shout_left := 0.0
var _speaker: Node3D
## The line on is asked (the lord's answers come under him), not only said.
var _asking := false
## A beat holds the floor (take_floor): one conversation at a time.
var _floor := false
## Another talk that isn't ours is on (-> bool; unset: none) - Chapter I:
## the hamlet's talker. The floor waits for it too (take_floor, busy).
var blocked: Callable
## Shouts waiting ([speaker, text, secs, when]): for the one on screen to
## have been up READ_BEAT + READ_PER_CHAR s (typed out), in turn - or for a
## talk to end, then only the newest. None older than HOLD_MAX s is shown.
var _held: Array = []
const HOLD_MAX := 6.0
const READ_BEAT := 1.0
const READ_PER_CHAR := 0.03
## How long the shout on screen still keeps its place (s, real).
var _read_left := 0.0
## No waiting shout before this runs out (s, real): a breath after a talk.
var _held_wait := 0.0
const AFTER_TALK := 0.3
## The clock at the last frame (the shout's hold counts real seconds).
var _last_tick := 0

## While a conversation is on, a game running faster than 1x runs at 1x
## (the world at its own pace behind the words); the speed comes back once
## the last one ends - unless the player picked another meanwhile. Each
## talk system holds it by its own key (hold_speed): this one, the reed
## hamlet's (HamletFolk). Pause stays pause.
static var _speed_holders := {}
static var _speed_before := 0.0


static func hold_speed(holder: Object, on: bool) -> void:
	var key := holder.get_instance_id()
	if on:
		if _speed_holders.is_empty() and Engine.time_scale > 1.0:
			_speed_before = Engine.time_scale
			Engine.time_scale = 1.0
		_speed_holders[key] = true
	elif _speed_holders.erase(key) and _speed_holders.is_empty():
		if _speed_before > 0.0 and Engine.time_scale == 1.0:
			Engine.time_scale = _speed_before
		_speed_before = 0.0


## A conversation is on, of any talk system.
static func talking() -> bool:
	return not _speed_holders.is_empty()


## A timer of `secs` real seconds (the game's speed doesn't stretch a talk's
## beats) - standing still while the game is paused, and behind the menu.
func _wait(secs: float) -> void:
	var last := Time.get_ticks_usec()
	while secs > 0.0:
		await get_tree().process_frame
		var now := Time.get_ticks_usec()
		if Engine.time_scale > 0.0 and not get_tree().paused:
			secs -= clampf((now - last) / 1e6, 0.0, 0.1)
		last = now


## Places the bubbles once the pixel view has snapped its camera.
class Placer extends Node:
	var run: Callable

	func _process(_delta: float) -> void:
		run.call()


static func add_to(p_level: Level) -> LevelTalk:
	var t := LevelTalk.new()
	t.name = "Talk"
	t.level = p_level
	p_level.add_child(t)
	if p_level.controls:
		p_level.controls.talk = t # (the cursor stays up while it runs)
	# Before the rig (as the player): the framing set here moves the camera
	# the same frame - and wins over the level's own, set in its _process
	# before its children's.
	p_level.move_child(t, p_level.rig.get_index())
	return t


func _ready() -> void:
	_bubble = SpeechBubble.new()
	_bubble.name = "TalkBubble"
	_bubble.visible = false
	level.ui.add_child(_bubble)
	_reply = SpeechBubble.new()
	_reply.name = "TalkReply"
	_reply.tail_up = true
	_reply.portrait_right = true
	_reply.fill = tint(level.player, level)
	_reply.voice = LORD_VOICE
	_reply.visible = false
	level.ui.add_child(_reply)
	_shout = SpeechBubble.new()
	_shout.name = "TalkShout"
	_shout.visible = false
	# (The fight goes on under it: only a left click is for it, see _input.)
	_shout.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_shout.closes = true
	level.ui.add_child(_shout)
	# Interface, not world: in the UI's pixels, the text in Grape Soda.
	for b: SpeechBubble in [_bubble, _reply, _shout]:
		b.ui = true
		b.max_width = LINE_W
		b.stops_in_pause = true
	var placer := Placer.new()
	placer.name = "TalkPlacer"
	placer.run = _place
	placer.process_priority = level.pixel_view.process_priority + 5
	add_child(placer)


## `speaker` says `text`; the player picks one of `answers` (its index is
## returned). `keep`: the picked answer stays in his bubble a beat.
func ask(speaker: Node3D, text: String, answers: PackedStringArray, keep := true) -> int:
	await _hand_over(speaker)
	_begin(speaker)
	_asking = true
	_bubble.voice = speaker.get_meta("voice", 1.0)
	_bubble.voice_clip = speaker.get_meta("voice_clip") if speaker.has_meta("voice_clip") else null
	_bubble.fill = tint(speaker, level)
	_bubble.portrait = portrait(speaker, level)
	_reply.portrait = portrait(level.player, level)
	_bubble.say(text, PackedStringArray(), not auto)
	_bubble.visible = true
	# Laid out already (if it is not still closing), so the camera makes
	# room for it.
	if _reply.visible:
		_reply.close()
	else:
		_reply.say("", answers)
	while _bubble.typing():
		await get_tree().process_frame
	_reply.say("", answers)
	_reply.visible = true
	var i := 0
	if auto:
		await get_tree().create_timer(0.25, false).timeout
	else:
		i = await _reply.picked
	if keep and answers[i] != GO_ON:
		_reply.say(answers[i], PackedStringArray(), false)
		if auto:
			await get_tree().create_timer(REPLY_BEAT * 0.3, false).timeout
		else:
			await _wait(REPLY_BEAT)
	else:
		_reply.close()
	return i


## `speaker` says `text`; the player goes on (the arrow at its end: a
## click anywhere, Enter or Space).
func say(speaker: Node3D, text: String) -> void:
	await _hand_over(speaker)
	_begin(speaker)
	_asking = false
	_bubble.voice = speaker.get_meta("voice", 1.0)
	_bubble.voice_clip = speaker.get_meta("voice_clip") if speaker.has_meta("voice_clip") else null
	_bubble.fill = tint(speaker, level)
	_bubble.portrait = portrait(speaker, level)
	_bubble.say(text, PackedStringArray(), not auto, true)
	_bubble.visible = true
	_reply.close()
	if auto:
		await get_tree().create_timer(0.25, false).timeout
	else:
		await _bubble.went_on


## Where a bubble hangs over a figure (world units above its sprite's
## node): just over its head - the top of the pixels drawn in the row of
## frames it shows (the highest over the row, so the bubble holds still as
## it walks), its offset counted - not the top of its frame (sheets leave
## room over the head: a spear, a load). Cached per texture and row.
static func head_height(spr: Sprite3D) -> float:
	var tex := spr.texture
	if tex == null:
		return 1.6
	var fw := tex.get_width() / spr.hframes
	var fh := tex.get_height() / spr.vframes
	var row := spr.frame / spr.hframes
	var key := "%d:%d" % [tex.get_rid().get_id(), row]
	if not _head_tops.has(key):
		var top := fh
		var img := tex.get_image()
		if img and img.is_compressed():
			img = img.duplicate()
			img.decompress()
		if img:
			for c in spr.hframes:
				var used := img.get_region(Rect2i(c * fw, row * fh, fw, fh)).get_used_rect()
				if used.size.y > 0:
					top = mini(top, used.position.y)
		_head_tops[key] = top if top < fh else 0
	var bottom := spr.offset.y - (fh * 0.5 if spr.centered else 0.0)
	return (bottom + fh - int(_head_tops[key]) + HEAD_GAP) * spr.pixel_size


static var _head_tops := {}


## A figure's bubble fill: its "bubble" metadata (a Color) - else the
## player's night blue for the player, the plum for anyone else.
static func tint(fig: Node, p_level: Level) -> Color:
	if fig.has_meta("bubble"):
		return fig.get_meta("bubble")
	return SpeechBubble.FILL_PLAYER if p_level and fig == p_level.player else SpeechBubble.FILL


## A figure's portrait in its bubble: its "portrait" metadata (a Texture2D,
## or a Callable giving one when asked - a face that can change; null: none) - else the lord's HUD card art for the player, and for anyone
## else the head and shoulders cut from their own sprite (cut_portrait).
static func portrait(fig: Node, p_level: Level) -> Texture2D:
	if fig.has_meta("portrait"):
		var p: Variant = fig.get_meta("portrait")
		return p.call() if p is Callable else p
	if p_level and fig == p_level.player:
		var on_foot: bool = fig.has_method("foot_sheet") and fig.foot_sheet() != null
		return LORD_PORTRAIT_FOOT if on_foot else LORD_PORTRAIT
	var spr: Sprite3D = fig.sprite() if fig.has_method("sprite") else null
	return cut_portrait(spr) if spr else null


## The head and shoulders of a sprite's figure, scaled up by a whole number
## for a bubble: a square from a pixel over the top of the head, centered on
## the head (its top rows) - from the first frame of the row it shows (the
## same for every frame of a walk). Cached per texture and row.
static func cut_portrait(spr: Sprite3D) -> Texture2D:
	var tex := spr.texture
	if tex == null:
		return null
	var area := Rect2i(Vector2i.ZERO, Vector2i(tex.get_size()))
	if spr.region_enabled:
		area = Rect2i(spr.region_rect)
	var fw := area.size.x / spr.hframes
	var fh := area.size.y / spr.vframes
	var row := spr.frame / spr.hframes
	var key := "%d:%d" % [tex.get_instance_id(), row]
	if _portraits.has(key):
		return _portraits[key]
	var img := tex.get_image()
	if img == null:
		return null
	if img.is_compressed():
		img = img.duplicate()
		img.decompress()
	var cell := img.get_region(Rect2i(area.position + Vector2i(0, row * fh), Vector2i(fw, fh)))
	var used := cell.get_used_rect()
	var zoom := PORTRAIT_ZOOM_SMALL if used.size.y <= SMALL_FIGURE else PORTRAIT_ZOOM
	var c := SpeechBubble.PORTRAIT_PX / zoom
	# The head's top, and its middle: the widest run of pixels in each of its
	# top rows (not a spear beside it).
	var top := -1
	var sum := 0.0
	var n := 0
	for y in range(used.position.y, used.end.y):
		var run := _widest_run(cell, y)
		if top < 0 and run.y - run.x >= HEAD_W:
			top = y
		if top >= 0:
			sum += (run.x + run.y) * 0.5
			n += 1
			if n == 3:
				break
	if top < 0:
		top = used.position.y
	var mid := sum / n if n > 0 else used.position.x + used.size.x * 0.5
	var at := Vector2i(roundi(mid - c * 0.5), top - 1)
	var cut := Image.create_empty(c, c, false, Image.FORMAT_RGBA8)
	for y in c:
		for x in c:
			var p := at + Vector2i(x, y)
			if p.x >= 0 and p.y >= 0 and p.x < fw and p.y < fh:
				cut.set_pixel(x, y, cell.get_pixelv(p))
	cut.resize(c * zoom, c * zoom, Image.INTERPOLATE_NEAREST)
	var out := ImageTexture.create_from_image(cut)
	_portraits[key] = out
	return out


static var _portraits := {}


## The widest run of drawn pixels in row `y` of `img`: (first x, end x).
static func _widest_run(img: Image, y: int) -> Vector2i:
	var best := Vector2i.ZERO
	var from := -1
	for x in img.get_width() + 1:
		var on := x < img.get_width() and img.get_pixel(x, y).a > 0.5
		if on and from < 0:
			from = x
		elif not on and from >= 0:
			if x - from > best.y - best.x:
				best = Vector2i(from, x)
			from = -1
	return best


## Whether the talk waits on the player: a line all typed out, the answers
## or the go-on arrow up - a still moment (a scene can do heavy setup unseen
## then).
func waiting() -> bool:
	return active and _bubble.visible and not _bubble.typing() and (_reply.visible or _bubble.go_on)


## A click anywhere (on no other interface: the bubble takes its own) works
## as one on the speaker's bubble - it shows the line all at once, or goes
## on - and so does Space, while the camera frames the talk (panned away by
## hand, Space brings it back, as the level has it).
func _unhandled_input(event: InputEvent) -> void:
	var mb := event as InputEventMouseButton
	if mb and mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT and _press():
		get_viewport().set_input_as_handled()


func _input(event: InputEvent) -> void:
	if click_on_world(event, self) and _shout.visible and not _shout.closing():
		var at := (_shout.make_input_local(event) as InputEventMouseButton).position
		if Rect2(Vector2.ZERO, _shout.size).has_point(at) and _shout.press():
			get_viewport().set_input_as_handled()
			return
	var k := event as InputEventKey
	if k and k.pressed and not k.echo and k.physical_keycode == KEY_SPACE \
			and not level.rig.panned_off() and _press():
		get_viewport().set_input_as_handled()


## `event` (as _input gets it, before the interface) is a left press on no
## panel or button - or on `but`, a bubble that takes clicks itself.
static func click_on_world(event: InputEvent, of: Node, but: Control = null) -> bool:
	var mb := event as InputEventMouseButton
	if mb == null or not mb.pressed or mb.button_index != MOUSE_BUTTON_LEFT or DevConsole.is_open():
		return false
	var over := of.get_viewport().gui_get_hovered_control()
	return over == null or over == but or over.mouse_filter != Control.MOUSE_FILTER_STOP


func _press() -> bool:
	return active and not DevConsole.is_open() and _bubble.press()


## Someone else speaks next: the bubble (and the lord's) closes over the
## last speaker first.
func _hand_over(speaker: Node3D) -> void:
	if _speaker != null and speaker != _speaker and _bubble.visible:
		_reply.close()
		await _bubble.close()


## A line called out in passing (a shout in a fight): typed over the
## speaker in a bubble of its own that stops nothing - no framing, the
## controls stay on - and closes `secs` after it is typed out, or by a click
## on it. A new shout waits until the last could be read; a talk's line
## closes it. Called during a talk, it waits until the talk ends (if not too
## old by then).
func bark(speaker: Node3D, text: String, secs := BARK_HOLD) -> void:
	if speaker == null or not is_instance_valid(speaker):
		return
	_held.append([speaker, text, secs, PauseMenu.play_time()])
	_next_shout()


## The next waiting shout, if it can come now: the one on screen has been up
## long enough (it closes first), no talk is on.
func _next_shout() -> void:
	if active or _held_wait > 0.0:
		return
	var now := PauseMenu.play_time()
	_held = _held.filter(func(h: Array) -> bool:
		return is_instance_valid(h[0]) and now - float(h[3]) < HOLD_MAX)
	if _held.is_empty():
		return
	if _shout.visible:
		if not _shout.closing() and not _shout.typing() and _read_left <= 0.0:
			_shout.close()
		return
	var h: Array = _held.pop_front()
	_show_shout(h[0], h[1], h[2])


func _show_shout(speaker: Node3D, text: String, secs: float) -> void:
	_shouter = speaker
	_shout.voice = speaker.get_meta("voice", 1.0)
	_shout.voice_clip = speaker.get_meta("voice_clip") if speaker.has_meta("voice_clip") else null
	_shout.fill = tint(speaker, level)
	_shout.portrait = portrait(speaker, level)
	_shout.say(text, PackedStringArray(), not auto)
	_shout.visible = true
	_shout_left = secs
	_read_left = READ_BEAT + READ_PER_CHAR * text.length()
	_place_shout()


## A pause in the talk: the bubbles close for `secs` (a gesture, a breath),
## the camera and the controls stay as they are.
func pause(secs: float) -> void:
	_bubble.close()
	_reply.close()
	if auto:
		await get_tree().create_timer(secs * 0.2, false).timeout
	else:
		await _wait(secs)


## Ends the talk: the bubbles close, the camera lets go, controls return
## (not inside a cutscene: Level.cutscene).
func end() -> void:
	_floor = false
	if not active:
		return
	active = false
	look_at = Vector2.INF
	hold_speed(self, false)
	_bubble.close()
	_reply.close()
	_speaker = null
	level.rig.unframe()
	level.controls.enabled = not level.in_cutscene
	# (Of the shouts held through it only the newest is still worth hearing.)
	_held = _held.slice(-1)
	_held_wait = AFTER_TALK


## One conversation at a time: a beat that runs beside others (a quest's)
## takes the floor before it walks a speaker up or speaks, and waits while
## another has it or a talk is on; end() gives it back - every beat that
## took it ends its talk, said or not.
func take_floor() -> void:
	while _floor or active or _other():
		await get_tree().process_frame
	_floor = true


## A conversation is on, or a speaker is on the way to one (take_floor).
func busy() -> bool:
	return active or _floor or _other()


## Our own conversation is on or on its way (busy() less the other talks).
func own_busy() -> bool:
	return active or _floor


## A shout (bark) is up - being typed or held, not closing yet - or waits
## its turn.
func shouting() -> bool:
	return _shout != null and ((_shout.visible and not _shout.closing()) or not _held.is_empty())


## Who shouted last (bark; null: nobody yet).
func shouter() -> Node3D:
	return _shouter


func _other() -> bool:
	return blocked.is_valid() and bool(blocked.call())


func _begin(speaker: Node3D) -> void:
	_speaker = speaker
	if not active:
		active = true
		if not auto:
			hold_speed(self, true)
		level.controls.enabled = false
		# He stops where he is.
		level.player.walk_to(level.player.map_position())
	if speaker.has_method("face_toward"):
		speaker.face_toward(level.player.map_position())


## The camera frames the talk: the speaker in the middle of the screen, or
## lower if the bubble needs the room above them - and high enough, if it
## can be, for the lord's under him. (Before the rig moves.)
func _exit_tree() -> void:
	hold_speed(self, false)


func _process(_delta: float) -> void:
	# The shout stays up for real seconds (readable at 8x too), not counting
	# while the game is paused.
	var now := Time.get_ticks_usec()
	var real := clampf((now - _last_tick) / 1e6, 0.0, 0.1) if _last_tick > 0 else 0.0
	_last_tick = now
	if Engine.time_scale <= 0.0:
		real = 0.0
	if _shout.visible and not _shout.closing() and not _shout.typing():
		_shout_left -= real
		_read_left -= real
		if _shout_left <= 0.0 or active:
			_shout.close()
	_held_wait -= real
	if real > 0.0:
		_next_shout()
	if not active or _speaker == null or not is_instance_valid(_speaker):
		return
	if look_at.is_finite():
		level.rig.frame(look_at, look_low)
		return
	var cam := level.rig.camera
	var vh := cam.get_viewport().get_visible_rect().size.y
	var feet := cam.unproject_position(_speaker.global_position)
	var lord_feet := cam.unproject_position(level.player.global_position)
	var head_h := feet.y - _bubble.anchor.y
	var y := maxf(vh * 0.5, SpeechBubble.TOP_MARGIN + FRAME_ROOM + _bubble.size.y + head_h)
	var reply_h := _reply.size.y + REPLY_GAP if _asking else 0.0
	var y_max := vh - SpeechBubble.MARGIN - FRAME_ROOM * 0.5 - reply_h - (lord_feet.y - feet.y)
	if y > y_max:
		y = (y + y_max) * 0.5
	var at := Vector2(_speaker.global_position.x, _speaker.global_position.z)
	level.rig.frame(at, clampf(y / vh - 0.5, -0.3, 0.35))


## The bubbles over the speaker's head and under the player's feet (after
## the pixel view snapped its camera: they follow the image without lag).
func _place() -> void:
	_place_shout()
	if not active or _speaker == null or not is_instance_valid(_speaker):
		return
	var spr: Sprite3D = _speaker.sprite()
	if spr == null:
		return
	var cam := level.rig.camera
	var ref := spr.global_position
	var head := cam.unproject_position(ref + cam.global_basis.y * head_height(spr))
	if look_at.is_finite() and not cam.get_viewport().get_visible_rect().has_point(head):
		head.y = cam.get_viewport().get_visible_rect().size.y * LOOK_BUBBLE
	_bubble.anchor = head.round()
	_reply.avoid = Rect2(_bubble.position, _bubble.size)
	_reply.anchor = (cam.unproject_position(level.player.global_position) + Vector2(0.0, REPLY_GAP)).round()


## The shout's bubble over its speaker's head (gone with them).
func _place_shout() -> void:
	if not _shout.visible or _shout.closing():
		return
	var spr: Sprite3D = _shouter.sprite() if _shouter != null and is_instance_valid(_shouter) else null
	if spr == null or not spr.visible:
		_shout.close()
		return
	var cam := level.rig.camera
	_shout.anchor = cam.unproject_position(spr.global_position + cam.global_basis.y * head_height(spr)).round()
