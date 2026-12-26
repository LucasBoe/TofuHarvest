class_name Level
extends Node3D
## Base for every playable map: Chapter I (chapter_1.gd, Chapter1), the
## prologue, later maps and scenarios. Brings the same player (PlayerRider),
## controls (PlayerControls) and camera (CameraController + PixelView,
## pixel-perfect low-res rendering) to each, on the level's own ground. The
## level brings everything else.
##
## A hand-built level scene: a script extending Level on its root, with a
## WorldEnvironment, lights and the environment as children. The
## WorldEnvironment uses the shared map look (MapLook,
## scenes/levels/map_environment.tres) unless a reason for its own is written
## into its "look_exception" metadata (the prologue's own lights and mood).
##   - Props in group &"ground_shape" (add_to_ground) make up its ground
##     (a GridGround over `bounds`); override _make_ground() for another kind.
##   - A Marker3D named "Spawn" places the player, one named "CameraStart"
##     the opening view (else the spawn).
##   - Meshes in group &"outline_occluder" (the floor) hide the parts of unit
##     outlines they cover.
##   - Override _level_ready() for the level's own setup; it runs once the
##     shared stack is up (player, rig, view, controls, audio, hud).
##
## The stack is built in _ready, in this order, each step a hook to override:
##   _make_ground()          the walkable ground (LevelGround)
##   (camera rig)            a child named "CameraRig" is used if there is one
##   _fit_camera()           how far the camera pans and zooms out
##   (PixelView, player)     the player at spawn_point()
##   _make_audio()           a LevelAudio (or a subclass); starts `music`
##   (hud, ui)               the "HUD" CanvasLayer for overlays on the world,
##                           the "UI" CanvasLayer for the interface above it
##   _build_pause_menu()     the Esc menu (master volume; add settings)
##   _make_controls()        a PlayerControls (or a subclass)
##   _frame_start()          the opening view
##   (compass)               bottom right on the UI layer (Compass); north
##                           is up at the opening 30-degree turn
##   _level_ready()          the level's own setup
##   _dev_args()             command-line checks (`args`: shots, perf, ...)
##
## Command line (after `--`):
##   --shot=<path.png> [--frames=n]   screenshot after n frames, then quit
##     --lowres                       the raw low-res render instead
##     --burst=n:dt                   n more shots dt s apart (<path>_1.png ...)
##   --view=x,z,yaw,zoom[,pitch]      opening view
##   --walk=x,z                       the player rides there first
##   --select                         the player starts selected
##   --perf                           print frame time and draw calls, quit
##   --console=<cmd>[;<cmd> ...]      run dev console commands once up (the
##                                    console opens to show what they said)
##
## The dev console (DevConsole, ^) works on each level through the dev_*
## hooks at the end: what `item` and `npc` spawn here, the story's beats
## and how `beat` skips to one. A level brings its own by overriding them.
##
## Cutscenes: a scenario starts and ends them with cutscene(true / false) -
## bars, controls, selection, cursor and health bar all follow it.

## A cutscene started (true) or ended (false): cutscene().
signal cutscene_changed(on: bool)

## The walkable floor (GridGround bounds).
@export var bounds := Rect2(-20, -20, 40, 40)
## Height of the ground outside the platforms and terraces.
@export var base_ground_height := 0.0
## The camera may pan this far from the origin.
@export var pan_extent := 20.0
## Widest regular zoom (view height, world units); one extra-wide step
## beyond it, as in Chapter I.
@export var max_view_height := 36.0
@export var start_yaw_deg := 0.0
## Opening view height (world units; 21.6 = 3 window pixels per texel at 720p).
@export var start_zoom := 21.6
## Opening camera tilt (degrees above the ground); 0 = the zoom's default.
@export var start_pitch_deg := 0.0
@export var follow_at_start := false
## The player's torch: 0 = as by day, 1 = night-bright.
@export_range(0.0, 1.0) var torch := 0.8
## Cut a hole through walls and pillars between the camera and the player.
@export var xray := true
## Clouds drift over the view when zoomed far out (PixelView).
@export var clouds := false
## Background music from the start, looping: "Blue" on every level but the
## prologue, which sets res://audio/music/st_anthonys_fire.mp3. None: no music.
@export var music: AudioStream = preload("res://audio/music/blue.mp3")
## Takes over from `music` at night, on a level with a day / night cycle
## (Chapter I's AudioManager crossfades them by the time of day).
@export var night_music: AudioStream = preload("res://audio/music/dust.mp3")
@export_range(-40.0, 6.0) var music_db := -6.0

var ground: LevelGround
var rig: CameraController
var pixel_view: PixelView
var player: PlayerRider
var controls: PlayerControls
## A cutscene runs (cutscene()): the story drives, not the player.
var in_cutscene := false
var audio: LevelAudio
var pause_menu: PauseMenu
## The HUD's compass, turning with the camera (Compass).
var compass: Compass
## Layer for overlays drawn in screen pixels, over the world: speech bubbles
## (world pixels), the selection box.
var hud: CanvasLayer
## The interface (panels, bars, menus), above the HUD: its art at the
## theme's native 1x (the project's stretch scales the view to the window).
var ui: CanvasLayer
## The command line's `--key=value` options (user_args()) - or, for a level
## the dev console loaded, the options it gave (next_args).
var args := {}

## Set (a Dictionary) to give the next level to load these options instead
## of the command line's (DevConsole.open_level); used up by its _ready.
static var next_args: Variant = null


func _ready() -> void:
	MapLook.check(self) # (before anything changes the environment)
	args = user_args()
	if next_args is Dictionary:
		args = next_args
		next_args = null
	ground = _make_ground()

	rig = get_node_or_null("CameraRig") as CameraController
	if rig == null:
		rig = CameraController.new()
		rig.name = "CameraRig"
		add_child(rig)
	rig.ground_height = ground.height_at
	_fit_camera()

	pixel_view = PixelView.new()
	pixel_view.name = "PixelView"
	add_child(pixel_view)
	pixel_view.setup(rig)
	pixel_view.clouds_enabled = clouds
	for n in get_tree().get_nodes_in_group(&"outline_occluder"):
		if n is MeshInstance3D and is_ancestor_of(n):
			pixel_view.outline_occluders.append(n)

	player = PlayerRider.new()
	player.name = "Player"
	add_child(player)
	# Before the rig: he moves, then the camera follows him the same frame.
	move_child(player, rig.get_index())
	player.setup(ground, spawn_point())
	player.night = torch

	audio = _make_audio()
	audio.name = "Audio"
	add_child(audio)
	audio.setup(rig, ground)
	audio.register_3d(player.horse_player())
	if music:
		audio.play_music(music, music_db, night_music)

	hud = CanvasLayer.new()
	hud.name = "HUD"
	hud.layer = 5
	add_child(hud)
	ui = CanvasLayer.new()
	ui.name = "UI"
	ui.layer = 6
	add_child(ui)
	_build_pause_menu()

	controls = _make_controls()
	controls.name = "PlayerControls"
	add_child(controls)
	controls.setup(player, rig, pixel_view, ground)
	controls.pause_menu = pause_menu
	controls.sound.connect(audio.play)

	_add_vignette()
	set_pixel_cursor()
	_frame_start()
	compass = Compass.add_to(self)
	if xray:
		# Once everything has moved this frame (the camera, the player).
		RenderingServer.frame_pre_draw.connect(_update_xray)

	_level_ready()
	if args.has("console"):
		var con := get_node_or_null("/root/Console") as DevConsole
		if con:
			con.set_open.call_deferred(true)
			for c in String(args.console).split(";", false):
				con.run.call_deferred(c)
	await _dev_args()


## The level's ground: by default a GridGround over `bounds`, made of the
## shapes its props add (group &"ground_shape", add_to_ground).
func _make_ground() -> LevelGround:
	var g := GridGround.new()
	g.bounds = bounds
	g.base_height = base_ground_height
	g.pan_extent = pan_extent
	for n in get_tree().get_nodes_in_group(&"ground_shape"):
		if is_ancestor_of(n) and n.has_method("add_to_ground"):
			n.add_to_ground(g)
	g.bake()
	return g


## How far the camera may pan (the ground's extent) and zoom out.
func _fit_camera() -> void:
	rig.bounds_radius = ground.extent()
	rig.min_ground_height = minf(base_ground_height, 0.0)
	rig.set_max_view_height(max_view_height)


## Where the player starts: the "Spawn" marker, else the middle.
func spawn_point() -> Vector2:
	var s := get_node_or_null("Spawn") as Node3D
	return Vector2(s.global_position.x, s.global_position.z) if s else Vector2.ZERO


## The level's sound (set up with the rig and ground once added).
func _make_audio() -> LevelAudio:
	return LevelAudio.new()


## The player's controls (set up with the player, rig, view and ground once
## added).
func _make_controls() -> PlayerControls:
	return PlayerControls.new()


## The opening view: from "CameraStart" (else the spawn) at start_yaw_deg,
## start_zoom and start_pitch_deg; following the player if follow_at_start.
func _frame_start() -> void:
	var start := spawn_point()
	var cs := get_node_or_null("CameraStart") as Node3D
	if cs:
		start = Vector2(cs.global_position.x, cs.global_position.z)
	rig.set_view(Vector3(start.x, 0.0, start.y), deg_to_rad(start_yaw_deg), start_zoom)
	if start_pitch_deg > 0.0:
		rig.set_pitch_deg(start_pitch_deg)
	if follow_at_start:
		rig.follow(player)


## Override: the level's own setup, once the shared stack is up.
func _level_ready() -> void:
	pass


## Levels may override (call super._process); the x-ray runs before each draw
## (_update_xray), so the level's own work keeps the normal process order.
func _process(_delta: float) -> void:
	pass


func _update_xray() -> void:
	if player and pixel_view:
		LevelMaterials.update_xray(player.global_position + Vector3.UP * 0.7, pixel_view.render_camera())


## The Esc menu with the master volume (the same saved setting on every
## map). Override and call super to add settings.
func _build_pause_menu() -> void:
	pause_menu = PauseMenu.new()
	pause_menu.name = "PauseMenu"
	pause_menu.loses = leaving_loses
	add_child(pause_menu)
	pause_menu.add_slider("audio", "master_volume", "Volume", 0.25,
		func(v: float) -> void: AudioServer.set_bus_volume_linear(0, v))


## What leaving now throws away, asked first by the pause menu (PauseMenu.
## ask): there are no saves yet, a chapter left starts over.
func leaving_loses() -> String:
	return "This chapter will start over."


func _add_vignette() -> void:
	if has_node("Vignette"):
		return
	var layer := CanvasLayer.new()
	layer.name = "Vignette"
	layer.layer = 0
	add_child(layer)
	var rect := ColorRect.new()
	var m := ShaderMaterial.new()
	m.shader = preload("res://shaders/vignette.gdshader")
	m.set_shader_parameter("strength", 0.42)
	m.set_shader_parameter("tint", Color(0.04, 0.05, 0.06))
	rect.material = m
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	layer.add_child(rect)


## A cutscene starts (true) or ends (false). The one switch for it - the
## story drives in one, the player is free outside:
##   on   the bars slide in (StoryHud listens), the controls rest (the
##        cursor hides while no talk runs), the player is let go of and his
##        health bar steps aside
##   off  free play: no bars, the controls on, the player selected (a right
##        click works at once)
## A talk inside a cutscene leaves it as it was (LevelTalk.end); one still
## running when the cutscene ends gives the controls back as it ends.
func cutscene(on: bool) -> void:
	var talking := controls.talk != null and controls.talk.active
	controls.enabled = not on and not talking
	player.selected = not on
	player.health_hidden = on
	if on and not talking:
		PixelCursor.show(&"none") # (at once; the controls keep it so)
	if on != in_cutscene:
		in_cutscene = on
		cutscene_changed.emit(on)


## The pixel mouse cursors (PixelCursor): the plain arrow, the hand on buttons.
static func set_pixel_cursor() -> void:
	PixelCursor.setup()


## Command-line checks (`args`); override for the level's own (the shared
## pieces: perf_report, take_shot).
func _dev_args() -> void:
	if args.has("view"):
		var v: PackedStringArray = String(args.view).split(",")
		rig.set_view(Vector3(float(v[0]), 0.0, float(v[1])), deg_to_rad(float(v[2])), float(v[3]))
		if v.size() > 4:
			rig.set_pitch_deg(float(v[4]))
	if args.has("select"):
		player.selected = true
	if args.has("walk"):
		var w: PackedStringArray = String(args.walk).split(",")
		player.walk_to(Vector2(float(w[0]), float(w[1])))
		while player.is_moving():
			await get_tree().process_frame
	if args.has("perf"):
		await perf_report()
		get_tree().quit()
	if args.has("shot"):
		await take_shot(String(args.shot), int(args.get("frames", "30")))
		get_tree().quit()


## Feeds a dev check's input event through Input as the OS would: mouse
## positions given in view pixels (as unproject_position gives them) go in
## as window pixels (the project's stretch scales the view to the window).
func send_input(e: InputEvent) -> void:
	var m := e as InputEventMouse
	if m:
		var xf := get_viewport().get_final_transform()
		m.position = xf * m.position
		m.global_position = m.position
		if m is InputEventMouseMotion:
			(m as InputEventMouseMotion).relative = xf.basis_xform((m as InputEventMouseMotion).relative)
	Input.parse_input_event(e)


## Prints the mean / worst frame time over 240 frames and the draw calls.
## (Keeps the window on top: a covered window reports fake steady times.)
func perf_report() -> void:
	DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_ALWAYS_ON_TOP, true)
	for i in 60:
		await get_tree().process_frame
	var times: Array[float] = []
	var last := Time.get_ticks_usec()
	for i in 240:
		await get_tree().process_frame
		var now := Time.get_ticks_usec()
		times.append((now - last) / 1000.0)
		last = now
	var sum := 0.0
	for t in times:
		sum += t
	print("PERF frame %.2f ms (worst %.2f), draw calls %d, objects %d, primitives %d" % [
		sum / times.size(), times.max(),
		RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME),
		RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_OBJECTS_IN_FRAME),
		RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME)])


## Saves the window (upscaled crisply if small) to `path` after `frames`.
## --lowres: the raw low-res render instead (to check texel stability);
## --burst=n:dt: n more shots dt seconds apart (<path>_1.png ...), to see an
## animation play.
func take_shot(path: String, frames := 30) -> void:
	for i in frames:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	if args.has("lowres"):
		var low := pixel_view.get_node("LowRes") as SubViewport
		low.get_texture().get_image().save_png(path)
		print("SHOT ", path)
		return
	var img := get_viewport().get_texture().get_image()
	if img.get_width() < 800:
		var f := int(ceil(1280.0 / img.get_width()))
		img.resize(img.get_width() * f, img.get_height() * f, Image.INTERPOLATE_NEAREST)
	img.save_png(path)
	print("SHOT ", path)
	if args.has("burst"):
		var bs := String(args.burst).split(":")
		for k in range(1, int(bs[0]) + 1):
			await get_tree().create_timer(float(bs[1]) if bs.size() > 1 else 0.1, true, false, true).timeout
			await RenderingServer.frame_post_draw
			var bp := path.get_basename() + "_%d.png" % k
			get_viewport().get_texture().get_image().save_png(bp)
			print("SHOT ", bp)


static func user_args() -> Dictionary:
	var out := {}
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--"):
			var kv := a.substr(2).split("=", true, 1)
			out[kv[0]] = kv[1] if kv.size() > 1 else ""
	return out


# --- dev console (DevConsole) ------------------------------------------

## What the console's `item` can spawn here: {id: description}.
func dev_items() -> Dictionary:
	return {}


## Spawns `count` of item `id` (one of dev_items) around `at`; "" when done,
## else what went wrong.
func dev_spawn_item(_id: String, _count: int, _at: Vector3) -> String:
	return "This level has no items."


## Who the console's `npc` can spawn here: {id: description}. By default
## the level's own cast - a kind per figure sheet among its LevelFigures
## (named after the sheet's file: barrek, guard ...).
func dev_npcs() -> Dictionary:
	var out := {}
	var cast := _dev_cast()
	for kind: String in cast:
		var f: LevelFigure = cast[kind]
		out[kind] = f.display_name if f.display_name != "" else String(f.name)
	return out


## Spawns `count` people of kind `id` (dev_npcs) around `at`; by default
## copies of the cast's figure, standing about (hover, click, follow).
func dev_spawn_npc(id: String, count: int, at: Vector3) -> String:
	var src: LevelFigure = _dev_cast().get(id)
	if src == null:
		return "No one called \"%s\" here." % id
	for i in count:
		var f := LevelFigure.new()
		f.name = "Dev_%s" % id
		f.art = src.art
		f.art_region = src.art_region
		f.frames = src.frames
		f.fps = src.fps
		f.cell = src.cell
		f.rows = src.rows
		f.walk_loop = src.walk_loop
		f.display_name = src.display_name
		f.tint = src.tint
		f.speed = src.speed
		f.solid = false # (the ground is baked already)
		add_child(f)
		var p := dev_spread(Vector2(at.x, at.z), i, count)
		f.place(p, at.y)
		f.face_toward(player.map_position())
		if controls:
			controls.units.append(f)
	return ""


## The level's figures by sheet (first of each).
func _dev_cast() -> Dictionary:
	var out := {}
	for n in find_children("*", "Node3D", true, false):
		var lf := n as LevelFigure
		if lf == null or lf.art == null or lf.name.begins_with("Dev_"):
			continue
		var kind := lf.art.resource_path.get_file().get_basename().trim_suffix("_sheet").to_lower()
		if kind != "" and not out.has(kind):
			out[kind] = lf
	return out


## Where `item` and `npc` spawn: the ground under the mouse, if it points
## at the ground below the console; else beside the player.
func dev_spawn_point() -> Vector3:
	var vp := get_viewport()
	var m := vp.get_mouse_position()
	var over_console := m.y < vp.get_visible_rect().size.y * DevConsole.HEIGHT
	if controls and vp.get_visible_rect().has_point(m) and not over_console:
		var hit: Variant = controls.ground_at(m)
		if hit != null:
			return hit
	var p := player.map_position() + Vector2(1.2, 0.6).rotated(rig.rotation.y)
	return Vector3(p.x, player.global_position.y, p.y)


## The i-th of n places around `at`: the first on it, the rest in a ring.
static func dev_spread(at: Vector2, i: int, n: int) -> Vector2:
	if n <= 1 or i == 0:
		return at
	var ring := 0.7 + 0.12 * n
	return at + Vector2.from_angle(TAU * (i - 1) / (n - 1)) * ring


## The level's story beats in order (a pre-defined sequence the console's
## `beat` lists and skips through); empty: none.
func dev_beats() -> PackedStringArray:
	return PackedStringArray()


## The beat now playing ("" before the first; past the last: anything not
## in dev_beats).
func dev_beat() -> String:
	return ""


## Skips to beat `beat`: by default loads the level again with
## --beat=<beat> (keeping the other dev options but the one-shot ones) - so
## a level's story starts from any beat given that option.
func dev_skip_to(beat: String) -> void:
	var opts := DevConsole.carried_args(self)
	opts["beat"] = beat
	(get_node("/root/Console") as DevConsole).open_level(scene_file_path, opts)
