class_name Compass
extends Control
## The HUD's compass, bottom right on every level (Level adds it to its UI
## layer once the opening view is set): a little silver pocket compass, a 3D
## model drawn at the UI's native 1x in its own SubViewport. Its camera
## copies the level camera's turn and tilt, so the compass lies in the world
## as the ground does. The case stays put on screen (it is "held"); the
## plain dark card and its red needle turn with the world, pointing north,
## and a pixel "N" stands outside the rim on that side. A quick turn drags
## the card along a little; it swings back and settles.
## North is screen-up at the levels' opening turn (NORTH_YAW, 30 degrees:
## Level.start_yaw_deg in the prologue, Chapter1.START_YAW), so the needle
## points straight up as a level opens. A left click turns the view back
## there. Hidden in cutscenes and talks, as the player's card is.

## The box, in UI pixels (the case is 32 across, the "N" goes round it).
const SIZE := 48
## Space to the screen's bottom-right corner (as PlayerPortrait.MARGIN).
const MARGIN := 6
## UI pixels per model unit: the case's radius is 1.0.
const UNIT_PX := 16.0
## The model point the compass camera looks at (the case's middle).
const FOCUS := Vector3(0.0, 0.2, 0.0)
## Card swing: the magnet's pull, the fluid's damping, how much a turning
## case drags the card along (per radian per second), the most it swings.
const SPRING := 50.0
const DAMP := 3.5
const DRAG := 3.9
const MAX_SWING := 0.35
## Seconds to fade in or out.
const FADE := 0.2
## North: the camera's turn (rig yaw, radians) at which it is straight up on
## screen - the levels' opening turn, 30 degrees.
const NORTH_YAW := PI / 6.0

## Silver (case, rim), the dark card, the needle: lit / middle / shaded
## tones (the model's three-band shading, light from the upper left).
const SILVER := [Color("c3c7ce"), Color("878d97"), Color("4d515a")]
const CARD := [Color("2c2830"), Color("221f26"), Color("17151a")]
const NORTH := [Color("ea6a55"), Color("d24a40"), Color("8e2a2a")]

## Three flat tones by the face's turn to a light fixed to the view.
const TONE_SHADER := """
shader_type spatial;
render_mode unshaded, cull_disabled, fog_disabled;
uniform vec3 lit : source_color;
uniform vec3 mid : source_color;
uniform vec3 shade : source_color;
void fragment() {
	float l = dot(normalize(NORMAL), vec3(-0.35, 0.6, 0.72));
	ALBEDO = l > 0.75 ? lit : (l > 0.0 ? mid : shade);
}
"""

## The rendered model, outlined in ink (and, hovered, a light ring outside
## that): pixel-art edges on the scene, like the HUD's glyphs.
const OUTLINE_SHADER := """
shader_type canvas_item;
uniform vec4 ink : source_color;
uniform vec4 ring : source_color;
uniform float hover = 0.0;
varying vec4 tint;
void vertex() {
	tint = COLOR;
}
void fragment() {
	vec2 p = TEXTURE_PIXEL_SIZE;
	vec4 c = texture(TEXTURE, UV);
	vec4 o = vec4(0.0);
	if (c.a >= 0.5) {
		o = vec4(c.rgb, 1.0);
	} else {
		float n1 = step(0.5, texture(TEXTURE, UV + vec2(p.x, 0.0)).a)
			+ step(0.5, texture(TEXTURE, UV - vec2(p.x, 0.0)).a)
			+ step(0.5, texture(TEXTURE, UV + vec2(0.0, p.y)).a)
			+ step(0.5, texture(TEXTURE, UV - vec2(0.0, p.y)).a);
		if (n1 > 0.0) {
			o = ink;
		} else if (hover > 0.0) {
			float n2 = step(0.5, texture(TEXTURE, UV + vec2(2.0 * p.x, 0.0)).a)
				+ step(0.5, texture(TEXTURE, UV - vec2(2.0 * p.x, 0.0)).a)
				+ step(0.5, texture(TEXTURE, UV + vec2(0.0, 2.0 * p.y)).a)
				+ step(0.5, texture(TEXTURE, UV - vec2(0.0, 2.0 * p.y)).a)
				+ step(0.5, texture(TEXTURE, UV + p).a)
				+ step(0.5, texture(TEXTURE, UV - p).a)
				+ step(0.5, texture(TEXTURE, UV + vec2(p.x, -p.y)).a)
				+ step(0.5, texture(TEXTURE, UV + vec2(-p.x, p.y)).a);
			if (n2 > 0.0) {
				o = vec4(ring.rgb, ring.a * hover);
			}
		}
	}
	COLOR = o * tint;
}
"""

var level: Level
var rig: CameraController

var _sub: SubViewport
var _cam: Camera3D
## The case (turned with the camera: still on screen) and the card with the
## needle (turned to north, plus its swing).
var _case: Node3D
var _card: Node3D
## The outlined render and the "N", in a holder nudged down while pressed.
var _face: Control
var _view: TextureRect
var _outline: ShaderMaterial
var _n: TextureRect
var _huds: Array[StoryHud] = []
var _basis_was := Basis()
var _swing_was := INF
var _yaw_was := 0.0
var _swing := 0.0
var _swing_v := 0.0
var _tick := 0
var _fade := 1.0
var _hover := false


## Adds the compass to `p_level`'s UI layer (once its rig is up).
static func add_to(p_level: Level) -> Compass:
	var c := Compass.new()
	c.name = "Compass"
	c.level = p_level
	c.rig = p_level.rig
	p_level.ui.add_child(c)
	return c


func _ready() -> void:
	set_anchors_preset(PRESET_BOTTOM_RIGHT)
	offset_left = -SIZE - MARGIN
	offset_top = -SIZE - MARGIN
	offset_right = -MARGIN
	offset_bottom = -MARGIN
	mouse_filter = MOUSE_FILTER_STOP
	mouse_default_cursor_shape = CURSOR_POINTING_HAND
	tooltip_text = "Click: turn the view back"
	mouse_entered.connect(_hovered.bind(true))
	mouse_exited.connect(_hovered.bind(false))

	_sub = SubViewport.new()
	_sub.size = Vector2i(SIZE, SIZE)
	_sub.own_world_3d = true
	_sub.transparent_bg = true
	_sub.msaa_3d = Viewport.MSAA_DISABLED
	_sub.screen_space_aa = Viewport.SCREEN_SPACE_AA_DISABLED
	_sub.positional_shadow_atlas_size = 0
	_sub.gui_disable_input = true
	_sub.render_target_update_mode = SubViewport.UPDATE_ONCE
	add_child(_sub)
	_cam = Camera3D.new()
	_cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	_cam.size = SIZE / UNIT_PX
	_cam.near = 0.1
	_cam.far = 30.0
	var env := Environment.new()
	env.background_mode = Environment.BG_CLEAR_COLOR
	env.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	_cam.environment = env
	_sub.add_child(_cam)
	_cam.current = true
	_build_model()

	_face = Control.new()
	_face.mouse_filter = MOUSE_FILTER_IGNORE
	_face.size = Vector2(SIZE, SIZE)
	add_child(_face)
	_view = TextureRect.new()
	_view.texture = _sub.get_texture()
	_view.size = Vector2(SIZE, SIZE)
	_view.mouse_filter = MOUSE_FILTER_IGNORE
	_view.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	var sh := Shader.new()
	sh.code = OUTLINE_SHADER
	_outline = ShaderMaterial.new()
	_outline.shader = sh
	_outline.set_shader_parameter("ink", UIPalette.INK)
	_outline.set_shader_parameter("ring", UIPalette.FRAME_LIGHT)
	_view.material = _outline
	_face.add_child(_view)
	_n = TextureRect.new()
	_n.texture = _n_glyph()
	_n.mouse_filter = MOUSE_FILTER_IGNORE
	_face.add_child(_n)

	for c in level.get_children():
		if c is StoryHud:
			_huds.append(c)
	level.child_entered_tree.connect(func(c: Node) -> void:
		if c is StoryHud:
			_huds.append(c))
	_yaw_was = rig.rotation.y
	_fade = 0.0 if _hidden_now() else 1.0
	modulate.a = _fade
	visible = _fade > 0.0
	_update(true)


## The model, in its own world: case and rim (still on screen), the
## card and the needle (turning).
func _build_model() -> void:
	_case = Node3D.new()
	_sub.add_child(_case)
	var body := CylinderMesh.new()
	body.top_radius = 1.0
	body.bottom_radius = 0.94
	body.height = 0.26
	body.radial_segments = 48
	body.rings = 0
	_part(_case, body, SILVER, Vector3(0.0, 0.13, 0.0))
	var rim := TorusMesh.new()
	rim.inner_radius = 0.88
	rim.outer_radius = 1.0
	rim.rings = 48
	rim.ring_segments = 12
	_part(_case, rim, SILVER, Vector3(0.0, 0.28, 0.0))

	_card = Node3D.new()
	_sub.add_child(_card)
	var dial := CylinderMesh.new()
	dial.top_radius = 0.91
	dial.bottom_radius = 0.91
	dial.height = 0.02
	dial.radial_segments = 48
	dial.rings = 0
	_part(_card, dial, CARD, Vector3(0.0, 0.26, 0.0))
	_part(_card, _needle(), NORTH, Vector3(0.0, 0.275, 0.0))


## The needle, from the middle to north (-Z) only: a flat point with a ridge
## down its middle, closed at its back end.
func _needle() -> Mesh:
	const LENGTH := 0.8
	const HALF_WIDTH := 0.13
	const RIDGE := 0.05
	var tip := Vector3(0.0, 0.0, -LENGTH)
	var top := Vector3(0.0, RIDGE, 0.0)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_smooth_group(-1)
	for side: float in [-1.0, 1.0]:
		st.add_vertex(tip)
		st.add_vertex(Vector3(side * HALF_WIDTH, 0.0, 0.0))
		st.add_vertex(top)
	st.add_vertex(Vector3(-HALF_WIDTH, 0.0, 0.0))
	st.add_vertex(Vector3(HALF_WIDTH, 0.0, 0.0))
	st.add_vertex(top)
	st.generate_normals()
	return st.commit()


## A mesh of the model in three tones (TONE_SHADER), under `parent` at `at`.
func _part(parent: Node3D, mesh: Mesh, tones: Array, at: Vector3) -> MeshInstance3D:
	var m := ShaderMaterial.new()
	m.shader = _tone_shader()
	m.set_shader_parameter("lit", tones[0])
	m.set_shader_parameter("mid", tones[1])
	m.set_shader_parameter("shade", tones[2])
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = m
	mi.position = at
	parent.add_child(mi)
	return mi


static var _tone: Shader
static func _tone_shader() -> Shader:
	if _tone == null:
		_tone = Shader.new()
		_tone.code = TONE_SHADER
	return _tone


## The "N": a 5 x 5 letter in the UI's text colour, ringed in ink (7 x 7).
static func _n_glyph() -> ImageTexture:
	var rows := [
		"#...#",
		"##..#",
		"#.#.#",
		"#..##",
		"#...#",
	]
	var img := Image.create_empty(7, 7, false, Image.FORMAT_RGBA8)
	for y in 5:
		for x in 5:
			if rows[y][x] != "#":
				continue
			for oy in range(-1, 2):
				for ox in range(-1, 2):
					var px := Vector2i(x + 1 + ox, y + 1 + oy)
					if img.get_pixelv(px).a == 0.0:
						img.set_pixelv(px, UIPalette.INK)
	for y in 5:
		for x in 5:
			if rows[y][x] == "#":
				img.set_pixel(x + 1, y + 1, UIPalette.TEXT)
	return ImageTexture.create_from_image(img)


func _process(_delta: float) -> void:
	if rig == null or not is_instance_valid(rig):
		return
	# Real time, as the camera: the game's speed must not change the swing.
	var now := Time.get_ticks_usec()
	var dt := clampf((now - _tick) / 1e6, 0.0, 0.1) if _tick > 0 else 0.0
	_tick = now
	var yaw := rig.rotation.y
	var turned := wrapf(yaw - _yaw_was, -PI, PI)
	_yaw_was = yaw
	if dt > 0.0:
		var pull := -SPRING * _swing - DAMP * _swing_v + DRAG * turned / dt
		_swing_v += pull * dt
		_swing = clampf(_swing + _swing_v * dt, -MAX_SWING, MAX_SWING)
		if absf(_swing) < 0.002 and absf(_swing_v) < 0.02:
			_swing = 0.0
			_swing_v = 0.0
		var want := 0.0 if _hidden_now() else 1.0
		_fade = move_toward(_fade, want, dt / FADE)
		modulate.a = _fade
		visible = _fade > 0.0
	_update(false)


## Turns the compass camera with the level's and the card by its swing; the
## SubViewport draws again only when something moved.
func _update(force: bool) -> void:
	var b := rig.camera.global_basis.orthonormalized()
	if not force and b.is_equal_approx(_basis_was) and _swing == _swing_was:
		return
	_basis_was = b
	_swing_was = _swing
	_cam.global_transform = Transform3D(b, FOCUS + b.z * 10.0)
	_case.rotation.y = rig.rotation.y
	_card.rotation.y = NORTH_YAW + _swing
	_sub.render_target_update_mode = SubViewport.UPDATE_ONCE
	_place_n()


## The "N" just outside the rim on the card's north side: the rim's far
## point that way (its top or bottom edge, whichever reaches further), then
## out by the letter's half-size.
func _place_n() -> void:
	var a := NORTH_YAW + _swing
	var north := Vector3(-sin(a), 0.0, -cos(a))
	var mid := _cam.unproject_position(Vector3(0.0, 0.13, 0.0))
	var top := _cam.unproject_position(north + Vector3(0.0, 0.38, 0.0))
	var bottom := _cam.unproject_position(north)
	var dir := (top - mid).normalized()
	var edge := top if (top - mid).dot(dir) >= (bottom - mid).dot(dir) else bottom
	var half := 3.5
	var at := edge + dir * (half / maxf(absf(dir.x), absf(dir.y)) + 0.5)
	at = at.clamp(Vector2(half, half), Vector2(SIZE - half, SIZE - half))
	_n.position = (at - Vector2(half, half)).round()


## A cutscene, its bars, or a talk (the controls resting).
func _hidden_now() -> bool:
	if level.in_cutscene or (level.controls and not level.controls.enabled):
		return true
	for h in _huds:
		if is_instance_valid(h) and h.cinema():
			return true
	return false


func _hovered(on: bool) -> void:
	_hover = on
	_outline.set_shader_parameter("hover", 1.0 if on else 0.0)
	if on and level.audio:
		level.audio.play("hover")
	if not on:
		_face.position.y = 0.0


func _gui_input(event: InputEvent) -> void:
	var mb := event as InputEventMouseButton
	if mb == null or mb.button_index != MOUSE_BUTTON_LEFT:
		return
	_face.position.y = 1.0 if mb.pressed else 0.0
	if mb.pressed:
		turn_north()
		if level.audio:
			level.audio.play("plop_high", -6.0)
	accept_event()


## Turns the view back to north up (the opening turn), the short way round
## (the rig eases there as for Q / E).
func turn_north() -> void:
	# CameraController has no public "turn to" yet: its target yaw directly.
	var t: float = rig._target_yaw
	rig._target_yaw = t + wrapf(NORTH_YAW - t, -PI, PI)
