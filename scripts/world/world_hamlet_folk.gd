class_name WorldHamletFolk
extends Node3D
## The neighbouring hamlet's folk (WorldVillage.hamlet_ids). Not the clan's
## people - they just live there, pottering about between the well and
## their huts. One of them stands by the well and wants a word: a "!" floats
## over their head (from afar too, once the hamlet has been seen). When the
## player walks up, a speech bubble opens over them (SpeechBubble) with what
## they say; once it is said, the player's answers pop up in a bubble of their
## own (tinted, under the lord's feet). The picked one is what the lord says
## there, then the talker answers. The camera frames the talk; walking off
## closes it. Once talked to,
## the "!" is gone.

const MARK := preload("res://sprites/ui/exclamation.png")
## The "!" - its red fill drawn in MARK_FILL - flashes MARK_FLASH and hops a
## pixel on every beat: MARK_SLOW times a second from MARK_FAR away or more,
## faster the closer the player gets, up to MARK_FAST at talking distance;
## lit for MARK_LIT of each beat.
const MARK_FAR := 14.0
const MARK_SLOW := 1.0
const MARK_FAST := 4.0
const MARK_LIT := 0.35
const MARK_FILL := UIPalette.GOLD
const MARK_FLASH := Color("fff6c8")
## How many live there; the first is the one by the well.
const COUNT := 3
## Their looks, [tunic, hair]: brighter than the clan's browns.
const LOOKS := [
	[Color("4a90b0"), Color("d9823b")],
	[Color("c0573e"), Color("3a2a20")],
	[Color("d0a040"), Color("e8dcc0")],
]
## The sheet's (WorldVillagers.SHEET) skin, and its hair and tunic browns
## the new colours are matched to (darker browns get darker colours).
const SKIN := "f7be73"
const HAIR_BROWN := Color("8c714a")
const TUNIC_BROWN := Color("94754d")
const SRC_W := WorldVillagers.SRC_W
const SRC_H := WorldVillagers.SRC_H
const FRAMES := WorldVillagers.FRAMES
## Built frames: a pixel of room around the figure (top, sides) for the outline.
const FRAME_W := SRC_W + 2
const FRAME_H := SRC_H + 1
const SPEED := 1.1
## The player this close to the talker opens the bubble; this far closes it.
const TALK_NEAR := 2.4
const TALK_FAR := 3.6
## Spare room over the bubble while the camera frames a talk (screen px).
const FRAME_ROOM := 48.0
## The lord's bubble hangs this far under his feet (screen px).
const REPLY_GAP := 6.0
## How long the lord's line stays up (once typed) before the talker answers.
const REPLY_BEAT := 0.7
## The lord mumbles a little deeper than the hamlet folk (pitch).
const LORD_VOICE := 0.8
## Longest line in either bubble (world pixels, about 50 TinyFont letters).
const LINE_W := 200
## What the talker says: id -> [line, [[answer, next id], ...]] ("" ends;
## ~tildes~ make words wave, SpeechBubble).
const DIALOG := {
	"start": ["oh! someone came up the old road. that hasn't happened in ~ages~.",
		[["who are you?", "who"], ["just passing by", "bye"]]],
	"who": ["we're the ~reed folk~. a few huts and a well, that's all of us.",
		[["nice well", "well"], ["see you around", "bye"]]],
	"well": ["~dug it myself!~ drink from it whenever you like, neighbour.",
		[["thanks!", "bye"]]],
	"bye": ["safe travels. mind the ~woods~ on your way back.", [["bye", ""]]],
	"again": ["back again? the well's still the ~best water~ around.", [["see you", ""]]],
}

class Folk:
	var sprite: Sprite3D
	var pos := Vector2.ZERO
	var path := PackedVector2Array()
	var path_i := 0
	var wait := 0.0
	var anim := 0.0

var _map: WorldMap
var _lord: PlayerRider
var _overlay: Node2D
var _render_cam: Camera3D
var _rig: CameraController
var _view_cam: Camera3D
var _folk: Array[Folk] = []
var _spots := PackedVector2Array()
var _rng := RandomNumberGenerator.new()
var _mark: Sprite2D
## The talker's bubble, and the lord's (his answers, then what he says).
var _bubble: SpeechBubble
var _reply: SpeechBubble
var _node := ""
var _answers := PackedStringArray()
## After the lord said his answer: where the talk goes next ("" ends) once
## _beat has run out.
var _said := false
var _next := ""
var _beat := 0.0
var _talked := false
var _mark_base: Texture2D
var _mark_lit: Texture2D
var _mark_beat := 0.0


## `overlay`: a 2D layer over the low-res image (the "!"), drawn with
## `render_cam`; `hud`: where the bubbles go, placed with the `rig`'s camera
## (which frames the talk: the speaker low on screen, room for the bubbles).
func setup(map: WorldMap, lord: PlayerRider, overlay: Node2D, render_cam: Camera3D,
		rig: CameraController, hud: CanvasLayer) -> void:
	_map = map
	_lord = lord
	_overlay = overlay
	_render_cam = render_cam
	_rig = rig
	_view_cam = rig.camera
	# After PixelView (100) has snapped its camera this frame: the "!" and the
	# bubbles' grid follow the low-res image without lagging a frame.
	process_priority = 101
	_mark = Sprite2D.new()
	_mark.name = "HamletMark"
	_mark.centered = false
	_mark.offset = Vector2(-floorf(MARK.get_width() * 0.5), -MARK.get_height())
	_mark.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_mark.visible = false
	_mark_base = _recolored(MARK, MARK_FILL)
	_mark_lit = _recolored(MARK, MARK_FLASH)
	_mark.texture = _mark_base
	_overlay.add_child(_mark)
	_bubble = SpeechBubble.new()
	_bubble.name = "HamletBubble"
	_bubble.visible = false
	hud.add_child(_bubble)
	_reply = SpeechBubble.new()
	_reply.name = "HamletReply"
	_reply.tail_up = true
	_reply.fill = SpeechBubble.FILL_PLAYER
	_reply.voice = LORD_VOICE
	_reply.visible = false
	_reply.picked.connect(_on_picked)
	hud.add_child(_reply)
	# Like the storage bubble: the text in the world's pixels too (TinyFont),
	# zooming with the world.
	for b: SpeechBubble in [_bubble, _reply]:
		b.pixel_text = true
		b.pixel_max_w = LINE_W
	map.generated.connect(func(_s: Dictionary) -> void: build())
	build()


## `tex` with its red fill (not the black and white rims) in `fill`.
static func _recolored(tex: Texture2D, fill: Color) -> Texture2D:
	var img := tex.get_image()
	for y in img.get_height():
		for x in img.get_width():
			var c := img.get_pixel(x, y)
			if c.a > 0.0 and c.r > 0.5 and c.g < 0.3:
				img.set_pixel(x, y, fill)
	return ImageTexture.create_from_image(img)


## New map: the folk of its hamlet (none without one).
func build() -> void:
	for f in _folk:
		f.sprite.queue_free()
	_folk.clear()
	_spots = PackedVector2Array()
	_talked = false
	_node = ""
	_close()
	var vl := _map.village()
	if vl.hamlet_ids.is_empty():
		return
	_rng.seed = _map.settings.world_seed + 77
	var paths := _map.player_paths
	# Spots to stand about: around the well and in the hamlet's cells.
	for i in 10:
		var c := _map.generator.cells[vl.hamlet_ids[i % vl.hamlet_ids.size()]].centroid
		var p := c + Vector2.from_angle(_rng.randf() * TAU) * _rng.randf_range(1.8, 4.5)
		_spots.append(paths.walkable_position(p))
	var src := WorldVillagers.rgba(load(WorldVillagers.SHEET))
	for i in COUNT:
		var f := Folk.new()
		var look: Array = LOOKS[i % LOOKS.size()]
		f.sprite = _sprite(_dressed(src, look[0], look[1]))
		add_child(f.sprite)
		# The talker by the well, on the camera side; the others somewhere about.
		f.pos = paths.walkable_position(vl.hamlet_center + Vector2(0.3, 1.5)) if i == 0 \
			else _spots[_rng.randi() % _spots.size()]
		f.wait = _rng.randf_range(0.5, 4.0)
		_folk.append(f)
		_place(f)


func _process(delta: float) -> void:
	if _folk.is_empty():
		return
	for i in _folk.size():
		var f := _folk[i]
		if i > 0:
			_wander(f, delta)
		_place(f)
	_talk(delta)


## Stands a while, then walks to another spot.
func _wander(f: Folk, delta: float) -> void:
	if f.path_i < f.path.size():
		var to := f.path[f.path_i] - f.pos
		var step := SPEED * delta * _map.overlay.walk_factor(f.pos)
		if to.length() <= step:
			f.pos = f.path[f.path_i]
			f.path_i += 1
		else:
			f.pos += to.normalized() * step
		f.anim += delta * 8.0
		f.sprite.frame = int(f.anim) % FRAMES
		_face(f, to)
		return
	f.sprite.frame = 0
	f.wait -= delta
	if f.wait <= 0.0:
		f.wait = _rng.randf_range(3.0, 8.0)
		f.path = _map.player_paths.path(f.pos, _spots[_rng.randi() % _spots.size()])
		f.path_i = 0


func _face(f: Folk, dir: Vector2) -> void:
	if _view_cam == null or dir.length() < 0.05:
		return
	var b := _view_cam.global_basis
	var sx := dir.x * b.x.x + dir.y * b.x.z
	if absf(sx) > 0.05:
		f.sprite.flip_h = sx < 0.0


func _place(f: Folk) -> void:
	f.sprite.position = Vector3(f.pos.x, _map.generator.surface_at(f.pos) + 0.03, f.pos.y)


## The talker: the "!" over their head until talked to, the bubble while
## the player stands close.
func _talk(delta: float) -> void:
	var t := _folk[0]
	var near := _lord.map_position().distance_to(t.pos)
	if _bubble.visible:
		if near > TALK_FAR:
			_close()
	elif near < TALK_NEAR and _node == "":
		_open("again" if _talked else "start")
	elif near > TALK_FAR:
		_node = "" # walked off: talks again next time
	# Turned toward the player while talking.
	if _bubble.visible:
		_face(t, _lord.map_position() - t.pos)
	var head := t.sprite.position + _render_cam.global_basis.y * (FRAME_H + 1.0) * CameraController.SPRITE_PIXEL
	var fog := _map.fog_of_war()
	_mark.visible = not _talked and not _bubble.visible and (fog == null or fog.explored(t.pos)) \
		and not _render_cam.is_position_behind(head)
	if _mark.visible:
		# The beat quickens most over the last few steps.
		var k := clampf(inverse_lerp(MARK_FAR, TALK_NEAR, near), 0.0, 1.0)
		_mark_beat = fmod(_mark_beat + delta * lerpf(MARK_SLOW, MARK_FAST, k * k), 1.0)
		var lit := _mark_beat < MARK_LIT
		_mark.texture = _mark_lit if lit else _mark_base
		_mark.position = _render_cam.unproject_position(head).round() + Vector2(0, -1.0 if lit else 0.0)
	if not _bubble.visible:
		return
	# Turns: the talker's line typed out, then the lord's answers; once he
	# said one (and a beat passed), the talker goes on (or the talk ends).
	if _said:
		if not _reply.typing():
			_beat -= delta
			if _beat <= 0.0:
				_said = false
				if _next == "":
					_talked = true
					_close()
					return
				_open(_next)
	elif not _reply.visible and not _bubble.typing() and not _answers.is_empty():
		_reply.say("", _answers)
		_reply.visible = true
	# Placed with the gameplay camera, their shapes on the world's pixel grid:
	# the low-res image's texels on screen, found from a point both cameras
	# see (this runs after PixelView snapped its camera, so they agree).
	var s := _rig.pixel_scale
	var ref := t.sprite.position
	var grid := _view_cam.unproject_position(ref) - _render_cam.unproject_position(ref) * float(s)
	for b: SpeechBubble in [_bubble, _reply]:
		b.unit = s
		b.grid = grid
	var top := t.sprite.position + _view_cam.global_basis.y * float(FRAME_H) * CameraController.SPRITE_PIXEL
	_bubble.anchor = _view_cam.unproject_position(top).round()
	var lp := _lord.map_position()
	var lord_ground := Vector3(lp.x, _map.generator.surface_at(lp), lp.y)
	_reply.avoid = Rect2(_bubble.position, _bubble.size)
	_reply.anchor = (_view_cam.unproject_position(lord_ground) + Vector2(0.0, REPLY_GAP)).round()
	# The camera frames the talk: the talker in the middle of the screen, or
	# lower if their bubble needs the room above them (under the top bar) -
	# and high enough, if it can be, for the lord's under him.
	var feet := _view_cam.unproject_position(t.sprite.position)
	var lord_feet := _view_cam.unproject_position(lord_ground)
	var head_h := feet.y - _bubble.anchor.y
	var vh := _view_cam.get_viewport().get_visible_rect().size.y
	var y := maxf(vh * 0.5, SpeechBubble.TOP_MARGIN + FRAME_ROOM + _bubble.size.y + head_h)
	var y_max := vh - SpeechBubble.MARGIN - FRAME_ROOM * 0.5 - _reply.size.y - REPLY_GAP - (lord_feet.y - feet.y)
	if y > y_max:
		y = (y + y_max) * 0.5
	_rig.frame(t.pos, clampf(y / vh - 0.5, -0.3, 0.35))


## The talker says `id`'s line; the lord's answers wait (laid out already,
## so the camera makes room for them) until it is said.
func _open(id: String) -> void:
	_node = id
	var d: Array = DIALOG[id]
	_answers = PackedStringArray()
	for a: Array in d[1]:
		_answers.append(a[0])
	_bubble.say(d[0], PackedStringArray())
	_bubble.visible = true
	_reply.visible = false
	_reply.say("", _answers)
	_said = false


func _close() -> void:
	if _bubble:
		_bubble.visible = false
		_reply.visible = false
	_said = false
	if _rig:
		_rig.unframe()


## The picked answer stays in the lord's bubble (the others go; not typed
## out again); the talker goes on after a beat.
func _on_picked(i: int) -> void:
	var a: Array = DIALOG[_node][1][i]
	_reply.say(a[0], PackedStringArray(), false)
	_next = a[1]
	_said = true
	_beat = REPLY_BEAT


func _sprite(tex: Texture2D) -> Sprite3D:
	var s := Sprite3D.new()
	s.texture = tex
	s.hframes = FRAMES
	s.pixel_size = CameraController.SPRITE_PIXEL
	s.centered = false
	s.offset = Vector2(-FRAME_W * 0.5, 0)
	s.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	s.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	s.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
	s.shaded = true
	s.double_sided = true
	WorldVillagers.lit(s)
	s.add_child(WorldVillagers.blob_shadow(0.7))
	return s


## The sheet's walk frames re-dressed, then outlined like the clan's
## villagers (WorldVillagers.outlined). The sheet's browns mean different
## things in different frames, so it goes by rows from each frame's top: the
## first three are the head (hair, skin kept), the next four the tunic and
## sleeves, the rest the legs (left brown). Light and dark are kept.
static func _dressed(src: Image, tunic: Color, hair: Color) -> ImageTexture:
	var img := Image.create_empty(FRAMES * FRAME_W, FRAME_H, false, Image.FORMAT_RGBA8)
	for f in FRAMES:
		var top := SRC_H
		for y in SRC_H:
			for x in SRC_W:
				if src.get_pixel(f * SRC_W + x, y).a > 0.5:
					top = mini(top, y)
		for y in SRC_H:
			for x in SRC_W:
				var c := src.get_pixel(f * SRC_W + x, y)
				if c.a < 0.5:
					continue
				var d := c
				if c.to_html(false) != SKIN and y < top + 3:
					d = hair * (c.get_luminance() / HAIR_BROWN.get_luminance())
				elif c.to_html(false) != SKIN and y < top + 7:
					d = tunic * (c.get_luminance() / TUNIC_BROWN.get_luminance())
				d = d.clamp()
				d.a = 1.0
				img.set_pixel(f * FRAME_W + 1 + x, 1 + y, d)
	return ImageTexture.create_from_image(WorldVillagers.outlined(img, FRAME_W, FRAME_H))
