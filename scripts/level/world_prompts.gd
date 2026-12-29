class_name WorldPrompts
extends CanvasLayer
## Input prompts where they apply: a short line (tokens as in StoryHud.hint:
## [LMB] [RMB] [MMB] [WHEEL] [KEY:x] [SEP]) on a soft dark band, over the
## thing it is about - a figure, a spot on the ground, with a little point
## aimed at it - or beside the mouse cursor. A prompt shows only while it
## makes sense: the controls are on (no cutscene, no talk), its spot is in
## view, and for a `hover` prompt while the cursor is on its figure; it fades
## in and out. The story puts and removes them by key:
##   prompts.put("stones", "[LMB] Skip a stone", stones, 0.5)
##   prompts.put("talk_lady", "[LMB] Talk", lady, 2.0, true)       # on hover
##   prompts.put("step", "[RMB] Step back!", func() -> Vector3: return spot)
##   prompts.put("walk", "[RMB] Walk here", WorldPrompts.CURSOR)
##   prompts.beside("row", "[LMB] Onto your horse", func() -> Rect2: ...)  # a UI thing (screen rect)
##   prompts.remove("walk")

## Prompts (their keys) that show during a talk too: what is spoken of.
var in_talk: Array[String] = []

## A target meaning: beside the mouse cursor.
const CURSOR := &"cursor"
## The band: height, its fade at the ends, the room from its ends to the
## words; its point below.
const H := 19
const FADE := 14
const PAD := 12
const WEDGE_H := 5
## From the cursor to a prompt beside it (its top left).
const CURSOR_OFFSET := Vector2(14, 10)
## From a UI thing (beside()) to its prompt.
const BESIDE_GAP := 6.0
## The cursor counts as on a figure this near its sprite (px).
const HOVER_PX := 4.0
const FADE_RATE := 8.0
## Kept this far inside the view.
const MARGIN := 4.0

var level: Level
## Where the scene shows (StoryHud.view_band); unset: the whole view.
var band: Callable


class Prompt:
	var box: Control
	var back: NinePatchRect
	var wedge: TextureRect
	var row: HBoxContainer
	var text := ""
	var target: Variant
	var lift := 0.0
	var hover := false
	## beside(): `target` gives a screen Rect2 (a UI thing): the prompt
	## sits by its right side (else its left), no point.
	var beside := false
	var alpha := 0.0
	var leaving := false


var _prompts := {}


func setup(p_level: Level, p_band := Callable()) -> void:
	level = p_level
	band = p_band


func _init() -> void:
	name = "WorldPrompts"
	layer = 7 # with the focus marker: over the level's UI, under the bars


## Shows (or updates) the prompt `key`: `text` over `target` - a Node3D
## (`lift` m above it), a Vector3, a Callable giving a Vector3, or CURSOR.
## `hover`: only while the cursor is on the target (a figure: sprite()).
func put(key: String, text: String, target: Variant, lift := 2.0, hover := false) -> void:
	var p: Prompt = _prompts.get(key)
	if p == null:
		p = Prompt.new()
		p.box = Control.new()
		p.box.mouse_filter = Control.MOUSE_FILTER_IGNORE
		p.box.modulate.a = 0.0
		p.back = NinePatchRect.new()
		p.back.texture = HudGlyphs.backdrop(H, FADE)
		p.back.patch_margin_left = FADE
		p.back.patch_margin_right = FADE
		p.back.mouse_filter = Control.MOUSE_FILTER_IGNORE
		p.box.add_child(p.back)
		p.wedge = TextureRect.new()
		p.wedge.texture = HudGlyphs.wedge()
		p.wedge.mouse_filter = Control.MOUSE_FILTER_IGNORE
		p.box.add_child(p.wedge)
		p.row = HBoxContainer.new()
		p.row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		p.row.add_theme_constant_override("separation", 3)
		p.box.add_child(p.row)
		add_child(p.box)
		_prompts[key] = p
	if p.text != text:
		p.text = text
		HudGlyphs.fill_line(p.row, text)
	p.target = target
	p.lift = lift
	p.hover = hover
	p.beside = false
	p.leaving = false
	p.wedge.visible = not (target is StringName and target == CURSOR)


## Shows (or updates) the prompt `key` beside a UI thing: `rect` gives its
## screen Rect2 (in this layer's pixels; empty: not shown now). The prompt
## sits by its right side, or its left where the view ends.
func beside(key: String, text: String, rect: Callable) -> void:
	put(key, text, rect, 0.0)
	var p: Prompt = _prompts[key]
	p.beside = true
	p.wedge.visible = false


## Fades the prompt `key` out (and lets it go).
func remove(key: String) -> void:
	var p: Prompt = _prompts.get(key)
	if p:
		p.leaving = true


func has(key: String) -> bool:
	return _prompts.has(key) and not (_prompts[key] as Prompt).leaving


## Removes every prompt whose key starts with `prefix` ("" all).
func remove_all(prefix := "") -> void:
	for key: String in _prompts:
		if key.begins_with(prefix):
			remove(key)


func _process(delta: float) -> void:
	var view := get_viewport().get_visible_rect().size
	var b: Rect2 = band.call() if band.is_valid() else Rect2(Vector2.ZERO, view)
	var here := is_instance_valid(level) and b.size.y > 0.0
	var mouse := get_viewport().get_mouse_position()
	for key: String in _prompts.keys():
		var p: Prompt = _prompts[key]
		var live := here and (level.controls.enabled or in_talk.has(key))
		var at: Variant = _screen_point(p, mouse) if live else null
		var on: bool = live and not p.leaving and at != null and b.has_point(at)
		if on and p.hover:
			on = _hovered(p, mouse)
		p.alpha = move_toward(p.alpha, 1.0 if on else 0.0, delta * FADE_RATE)
		if p.leaving and p.alpha <= 0.0:
			p.box.queue_free()
			_prompts.erase(key)
			continue
		p.box.modulate.a = p.alpha
		p.box.visible = p.alpha > 0.0
		if at != null:
			_lay_out(p, at, b)


## Where the prompt points, on screen (null: nowhere now).
func _screen_point(p: Prompt, mouse: Vector2) -> Variant:
	if p.target is StringName and p.target == CURSOR:
		return mouse
	if p.beside:
		var r: Variant = (p.target as Callable).call() if (p.target as Callable).is_valid() else null
		return r.get_center() if r is Rect2 and (r as Rect2).has_area() else null
	var w: Variant = null
	if p.target is Node3D:
		if not is_instance_valid(p.target) or not (p.target as Node3D).is_visible_in_tree():
			return null
		w = (p.target as Node3D).global_position + Vector3.UP * p.lift
	elif p.target is Vector3:
		w = p.target + Vector3.UP * p.lift
	elif p.target is Callable and (p.target as Callable).is_valid():
		w = (p.target as Callable).call()
		if w is Vector3:
			w += Vector3.UP * p.lift
		else:
			return null
	if w == null or level.rig == null:
		return null
	# The unsnapped camera: it projects where the (shifted) image shows things
	# (the texel-snapped render camera is up to a texel off).
	var cam := level.rig.camera
	if cam == null:
		return null
	var vs := cam.get_viewport().get_visible_rect().size
	return cam.unproject_position(w) / vs * get_viewport().get_visible_rect().size


func _hovered(p: Prompt, mouse: Vector2) -> bool:
	if not (p.target is Node) or not is_instance_valid(p.target) or not (p.target as Node).has_method("sprite"):
		return false
	var s: Sprite3D = p.target.sprite()
	return s != null and UnitPicking.is_near(mouse, s, level.rig.camera, HOVER_PX)


## The band over its point (its point under it, aimed there), or beside the
## cursor; inside the view, on whole pixels.
func _lay_out(p: Prompt, at: Vector2, b: Rect2) -> void:
	var row := p.row.get_combined_minimum_size()
	p.row.size = row
	var w := row.x + PAD * 2.0
	p.back.size = Vector2(w, H)
	p.row.position = Vector2(PAD, floorf((H - row.y) * 0.5))
	var pos: Vector2
	if p.beside:
		var r: Rect2 = (p.target as Callable).call()
		pos = Vector2(r.end.x + BESIDE_GAP, at.y - H * 0.5)
		if pos.x + w > b.end.x - MARGIN:
			pos.x = r.position.x - BESIDE_GAP - w
	elif p.wedge.visible:
		pos = Vector2(at.x - w * 0.5, at.y - H - WEDGE_H)
	else:
		# Below right of the cursor; by the right / bottom edge, to its
		# other side (not pushed back under it).
		pos = at + CURSOR_OFFSET
		if pos.x + w > b.end.x - MARGIN:
			pos.x = at.x - CURSOR_OFFSET.x * 0.5 - w
		if pos.y + H > b.end.y - MARGIN:
			pos.y = at.y - CURSOR_OFFSET.y * 0.5 - H
	pos.x = clampf(pos.x, b.position.x + MARGIN, b.end.x - w - MARGIN)
	pos.y = clampf(pos.y, b.position.y + MARGIN, b.end.y - H - WEDGE_H - MARGIN)
	pos = pos.round()
	p.box.position = pos
	var wx := clampf(roundf(at.x - pos.x - 4.0), FADE * 0.5, w - FADE * 0.5 - 9.0)
	p.wedge.position = Vector2(wx, H)
