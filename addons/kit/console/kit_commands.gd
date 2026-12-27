extends Node

## The commands every game has; the console adds this node itself.

const FPS_REFRESH_SECONDS := 0.25
const FPS_LAYER := 127 # under the console
const FPS_MARGIN := 8
const ERRORS_SHOWN := 10
const SCREENSHOT_DIR := "user://screenshots"

var _console: KitConsole
var _fps_label: Label

func _init(console: KitConsole) -> void:
	_console = console

func _ready() -> void:
	_console.add_command("quit", _quit, "Quits the game.")
	_console.add_command("pause", _pause, "Pauses the game, or lets it go on.")
	_console.add_command("reload", _reload, "Reloads the current scene.")
	_console.add_command("timescale", _timescale, "Shows or sets the game's speed; 1 is normal.", "timescale [factor]")
	_console.add_command("seed", _seed, "Seeds the global random numbers, to repeat a run.", "seed <number>")
	_console.add_command("version", _version, "Shows the game's version, commit and engine.")
	_console.add_command("system", _system, "Shows the hardware and software the game runs on.")
	_console.add_command("errors", _errors, "Lists the engine and script errors of the last minutes.")
	_console.add_command("fps", _fps, "Toggles an FPS display in the top right corner.")
	_console.add_command("screenshot", _screenshot, "Saves a screenshot without the console and shows its path.")
	_console.add_command("user_folder", _user_folder, "Opens the folder with the game's saves and logs.")
	_console.add_command("crash_test", _crash_test, "Crashes the game on purpose, to test crash reports.")

func _quit(_args: PackedStringArray) -> void:
	get_tree().quit()

func _pause(_args: PackedStringArray) -> String:
	get_tree().paused = not get_tree().paused
	return "Paused." if get_tree().paused else "Goes on."

func _reload(_args: PackedStringArray) -> void:
	var error := get_tree().reload_current_scene()
	if error != OK:
		_console.error("Could not reload the scene (error %d)." % error)

func _timescale(args: PackedStringArray) -> String:
	if not args.is_empty():
		if not args[0].is_valid_float() or float(args[0]) < 0.0:
			_console.error("The factor must be a number from 0.")
			return ""
		Engine.time_scale = float(args[0])
	return "Time scale is %s." % Engine.time_scale

func _seed(args: PackedStringArray) -> String:
	if args.is_empty() or not args[0].is_valid_int():
		_console.error("The seed must be a whole number.")
		return ""
	seed(int(args[0]))
	return "Seeded with %s." % args[0]

func _version(_args: PackedStringArray) -> String:
	return "%s %s %s (Godot %s)" % [BuildInfo.get_game_id(), BuildInfo.get_version(), BuildInfo.get_commit(), Engine.get_version_info()["string"]]

func _system(_args: PackedStringArray) -> void:
	var info := SystemInfo.collect()
	for key: String in info:
		_console.say("%s: %s" % [key, info[key]])

func _errors(_args: PackedStringArray) -> void:
	var groups := DiagnosticsLog.get_error_groups()
	if groups.is_empty():
		_console.say("No errors.")
	for group in groups.slice(-ERRORS_SHOWN):
		_console.error("%dx [%s] %s" % [group["count"], group["fingerprint"], group["sample"]])

func _fps(_args: PackedStringArray) -> void:
	if _fps_label != null:
		_fps_label.get_parent().queue_free()
		_fps_label = null
		return
	var layer := CanvasLayer.new()
	layer.layer = FPS_LAYER
	add_child(layer)
	_fps_label = Label.new()
	layer.add_child(_fps_label)
	_fps_label.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT, Control.PRESET_MODE_MINSIZE, FPS_MARGIN)
	_fps_label.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	var timer := Timer.new()
	timer.wait_time = FPS_REFRESH_SECONDS
	timer.ignore_time_scale = true
	timer.autostart = true
	timer.timeout.connect(_refresh_fps)
	layer.add_child(timer)
	_refresh_fps()

func _refresh_fps() -> void:
	_fps_label.text = "%d FPS" % Engine.get_frames_per_second()

func _screenshot(_args: PackedStringArray) -> void:
	var was_visible := _console.visible
	_console.hide()
	await RenderingServer.frame_post_draw
	var image := get_viewport().get_texture().get_image()
	_console.visible = was_visible
	DirAccess.make_dir_recursive_absolute(SCREENSHOT_DIR)
	var path := SCREENSHOT_DIR.path_join("%s.png" % Time.get_datetime_string_from_system().replace(":", "-"))
	var error := image.save_png(path)
	if error == OK:
		_console.ok(ProjectSettings.globalize_path(path))
	else:
		_console.error("Could not save the screenshot (error %d)." % error)

func _user_folder(_args: PackedStringArray) -> void:
	OS.shell_open(OS.get_user_data_dir())

func _crash_test(_args: PackedStringArray) -> void:
	OS.crash("Crash test from the console")
