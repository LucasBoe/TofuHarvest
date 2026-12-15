class_name EmoteBubbles
extends Node
## Little reaction bubbles over figures' heads: "?" at a noise, "!" when
## startled. Each is a talk's speech bubble (SpeechBubble, in the UI's
## pixels, in the figure's own tint) with just the mark in it. It pops open
## with a plop and shrinks away after a moment. Clicks pass through it.
##   var emotes := EmoteBubbles.add_to(level)
##   emotes.pop(level.player, "!")
## It sits over the figure the way the talk's bubble does, placed after the
## pixel view has snapped its camera, so it follows the image without lag.

## How long one shows (s, game time).
const SHOW := 1.3

var level: Level

var _shown := {} # figure -> Shown


class Shown:
	var bubble: SpeechBubble
	var left := 0.0


static func add_to(p_level: Level) -> EmoteBubbles:
	var e := EmoteBubbles.new()
	e.name = "Emotes"
	e.level = p_level
	p_level.add_child(e)
	return e


func _ready() -> void:
	process_priority = level.pixel_view.process_priority + 5


## `mark` over `fig`'s head for `secs` (a new one there replaces it).
func pop(fig: Node3D, mark := "!", secs := SHOW) -> void:
	var s: Shown = _shown.get(fig)
	if s == null:
		s = Shown.new()
		s.bubble = SpeechBubble.new()
		s.bubble.name = "Emote"
		s.bubble.ui = true
		s.bubble.visible = false
		s.bubble.voice = fig.get_meta("voice", 1.0)
		s.bubble.voice_clip = fig.get_meta("voice_clip") if fig.has_meta("voice_clip") else null
		s.bubble.fill = LevelTalk.tint(fig, level)
		level.ui.add_child(s.bubble)
		s.bubble.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_shown[fig] = s
	s.bubble.visible = false # (it plops open again)
	s.bubble.say(mark, PackedStringArray())
	_place(fig, s.bubble)
	s.bubble.visible = true
	s.left = secs


func _close_and_free(b: SpeechBubble) -> void:
	await b.close()
	b.queue_free()


## `mark` kept over `fig` while `on` (a villager with a word for the lord):
## popped once, then up until taken away (`on` false) - or while the figure
## is out of sight (indoors), popped again once it is back.
func hold(fig: Node3D, on: bool, mark := "!") -> void:
	if fig == null or not is_instance_valid(fig):
		return
	var spr: Node3D = fig.sprite() if fig.has_method("sprite") else fig
	if on and spr and spr.is_visible_in_tree():
		if not _shown.has(fig):
			pop(fig, mark, INF)
	elif _shown.has(fig):
		var s: Shown = _shown[fig]
		_shown.erase(fig)
		_close_and_free(s.bubble)


## Takes every bubble away at once.
func clear() -> void:
	for s: Shown in _shown.values():
		s.bubble.queue_free()
	_shown.clear()


func _process(delta: float) -> void:
	for fig: Node3D in _shown.keys():
		var s: Shown = _shown[fig]
		s.left -= delta
		if s.left <= 0.0 or not is_instance_valid(fig) or not fig.is_visible_in_tree():
			_shown.erase(fig)
			_close_and_free(s.bubble)
			continue
		_place(fig, s.bubble)


## Over the head: the top of its sprite's frame, as the talk places its
## bubble.
func _place(fig: Node3D, b: SpeechBubble) -> void:
	var cam := level.rig.camera
	if cam == null:
		return
	var spr: Sprite3D = fig.sprite() if fig.has_method("sprite") else null
	var ref := spr.global_position if spr else fig.global_position
	var h := 1.6
	if spr and spr.texture:
		h = (spr.texture.get_height() / float(spr.vframes) - 1.0) * spr.pixel_size
	b.anchor = cam.unproject_position(ref + cam.global_basis.y * h).round()
