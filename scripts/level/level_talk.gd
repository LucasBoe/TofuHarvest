class_name LevelTalk
extends Node
## Story talks on a hand-built level, for a scenario's script (coroutines):
##
##   var i := await talk.ask(figure, "what they say", ["answer", "answer"])
##   await talk.say(figure, "what they say")     # the player goes on: "..."
##   talk.end()
##
## As the world map's hamlet talk: the line typed out in a speech bubble
## over the figure's head (SpeechBubble), then the player's answers in a
## bubble of his own under his feet; the picked one stays there a beat,
## then the next line comes. The camera frames the two and the player's
## controls rest from the first line until end().
## `speaker`: a node with sprite() -> Sprite3D (LevelFigure).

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
## The answer that only goes on (say()): not kept in the lord's bubble.
const GO_ON := "..."

var level: Level
## Dev: answers pick themselves (the first) and lines show at once -
## scripted playthroughs.
var auto := false
## A talk is on (from the first line until end()).
var active := false

var _bubble: SpeechBubble
var _reply: SpeechBubble
var _speaker: Node3D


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
	_reply.fill = SpeechBubble.FILL_PLAYER
	_reply.voice = LORD_VOICE
	_reply.visible = false
	level.ui.add_child(_reply)
	# Interface, not world: in the UI's pixels, the text in Grape Soda.
	for b: SpeechBubble in [_bubble, _reply]:
		b.ui = true
		b.max_width = LINE_W
	var placer := Placer.new()
	placer.name = "TalkPlacer"
	placer.run = _place
	placer.process_priority = level.pixel_view.process_priority + 5
	add_child(placer)


## `speaker` says `text`; the player picks one of `answers` (its index is
## returned). `keep`: the picked answer stays in his bubble a beat.
func ask(speaker: Node3D, text: String, answers: PackedStringArray, keep := true) -> int:
	_begin(speaker)
	_bubble.voice = speaker.get_meta("voice", 1.0)
	_bubble.say(text, PackedStringArray(), not auto)
	_bubble.visible = true
	_reply.visible = false
	# Laid out already, so the camera makes room for it.
	_reply.say("", answers)
	while _bubble.typing():
		await get_tree().process_frame
	_reply.say("", answers)
	_reply.visible = true
	var i := 0
	if auto:
		await get_tree().create_timer(0.25).timeout
	else:
		i = await _reply.picked
	if keep and answers[i] != GO_ON:
		_reply.say(answers[i], PackedStringArray(), false)
		await get_tree().create_timer(REPLY_BEAT * (0.3 if auto else 1.0)).timeout
	else:
		_reply.visible = false
	return i


## `speaker` says `text`; the player goes on ("...").
func say(speaker: Node3D, text: String) -> void:
	await ask(speaker, text, PackedStringArray([GO_ON]), false)


## A pause in the talk: the bubbles close for `secs` (a gesture, a breath),
## the camera and the controls stay as they are.
func pause(secs: float) -> void:
	_bubble.visible = false
	_reply.visible = false
	await get_tree().create_timer(secs * (0.2 if auto else 1.0)).timeout


## Ends the talk: the bubbles close, the camera lets go, controls return.
func end() -> void:
	if not active:
		return
	active = false
	_bubble.visible = false
	_reply.visible = false
	_speaker = null
	level.rig.unframe()
	level.controls.enabled = true


func _begin(speaker: Node3D) -> void:
	_speaker = speaker
	if not active:
		active = true
		level.controls.enabled = false
		# He stops where he is.
		level.player.walk_to(level.player.map_position())
	if speaker.has_method("face_toward"):
		speaker.face_toward(level.player.map_position())


## The camera frames the talk: the speaker in the middle of the screen, or
## lower if the bubble needs the room above them - and high enough, if it
## can be, for the lord's under him. (Before the rig moves.)
func _process(_delta: float) -> void:
	if not active or _speaker == null or not is_instance_valid(_speaker):
		return
	var cam := level.rig.camera
	var vh := cam.get_viewport().get_visible_rect().size.y
	var feet := cam.unproject_position(_speaker.global_position)
	var lord_feet := cam.unproject_position(level.player.global_position)
	var head_h := feet.y - _bubble.anchor.y
	var y := maxf(vh * 0.5, SpeechBubble.TOP_MARGIN + FRAME_ROOM + _bubble.size.y + head_h)
	var y_max := vh - SpeechBubble.MARGIN - FRAME_ROOM * 0.5 - _reply.size.y - REPLY_GAP - (lord_feet.y - feet.y)
	if y > y_max:
		y = (y + y_max) * 0.5
	var at := Vector2(_speaker.global_position.x, _speaker.global_position.z)
	level.rig.frame(at, clampf(y / vh - 0.5, -0.3, 0.35))


## The bubbles over the speaker's head and under the player's feet (after
## the pixel view snapped its camera: they follow the image without lag).
func _place() -> void:
	if not active or _speaker == null or not is_instance_valid(_speaker):
		return
	var spr: Sprite3D = _speaker.sprite()
	if spr == null:
		return
	var cam := level.rig.camera
	var ref := spr.global_position
	var h := (spr.texture.get_height() / float(spr.vframes) - 1.0) * spr.pixel_size if spr.texture else 1.6
	_bubble.anchor = cam.unproject_position(ref + cam.global_basis.y * h).round()
	_reply.avoid = Rect2(_bubble.position, _bubble.size)
	_reply.anchor = (cam.unproject_position(level.player.global_position) + Vector2(0.0, REPLY_GAP)).round()
