class_name KitConsole
extends CanvasLayer
## The in-game dev console (autoload "Console"): ^ - the
## key left of 1, ` on US keyboards - opens and closes it, on macOS and
## Windows alike. Type a command and Enter; Tab completes commands and their
## arguments, Up / Down step through earlier commands, Esc closes it.
##
## Scripts add commands with add_command. A game wanting more of its own
## extends this class, adds them in _add_builtins (after super) and names its
## script as the autoload "Console" instead.
##
## While it is open the game's keys should rest: code that polls keys asks
## KitConsole.is_open(); the mouse still works below it.
##
## From a shell, after `--`: --console-cmd="give wood 5" (repeatable),
## --console-script=<file with a command per line>, --console-quit. There,
## "wait <seconds>" lets the game run before the next command.
##
## Off in exported builds of the release channel (BuildInfo).

const KitCommands := preload("kit_commands.gd")

const HISTORY_PATH := "user://console_history.txt"
const HISTORY_MAX := 50
const HEIGHT := 0.36 # of the view
const LAYER := 128
const BG := Color(0.07, 0.047, 0.063, 0.9)
const FIELD_BG := Color(0.0, 0.0, 0.0, 0.4)
const RIM := Color("5c3f30")
const TEXT := Color("f0e2c2")
const TEXT_DIM := Color("9c8a74")
const TEXT_COMMAND := Color("eab53e")
const TEXT_ERROR := Color("d24a40")
const TEXT_OK := Color("93cf4c")

## Open now (read by the code that polls keys).
static var _open := false

var enabled := OS.is_debug_build() or not BuildInfo.is_release()

## name -> {fn: Callable(args: PackedStringArray) -> Variant (a String to
## print, or nothing), help, usage, complete: Callable(i, args) ->
## PackedStringArray (candidates for argument i), by: Node (dropped with
## it; null: always)}
var _commands := {}
var _history: PackedStringArray = []
var _history_i := -1
var _panel: PanelContainer
var _log: RichTextLabel
var _line: LineEdit
var _tags: RegEx


static func is_open() -> bool:
	return _open


func _ready() -> void:
	layer = LAYER
	process_mode = Node.PROCESS_MODE_ALWAYS
	_build()
	visible = false
	_load_history()
	_add_builtins()
	_print("[color=#%s]Dev console - [b]help[/b] lists the commands. ^ closes.[/color]" % TEXT_DIM.to_html(false))
	if enabled:
		_run_shell_commands()


func _build() -> void:
	_panel = PanelContainer.new()
	_panel.name = "Panel"
	_panel.anchor_right = 1.0
	_panel.anchor_bottom = HEIGHT
	_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	var bg := StyleBoxFlat.new()
	bg.bg_color = BG
	bg.border_color = RIM
	bg.border_width_bottom = 1
	bg.content_margin_left = 6
	bg.content_margin_right = 6
	bg.content_margin_top = 4
	bg.content_margin_bottom = 4
	_panel.add_theme_stylebox_override("panel", bg)
	add_child(_panel)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 3)
	_panel.add_child(box)
	_log = RichTextLabel.new()
	_log.bbcode_enabled = true
	_log.scroll_following = true
	_log.selection_enabled = true
	_log.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_log.focus_mode = Control.FOCUS_NONE
	_log.add_theme_color_override("default_color", TEXT)
	box.add_child(_log)
	_line = LineEdit.new()
	_line.placeholder_text = "command  (Tab completes, Up/Down history)"
	_line.keep_editing_on_text_submit = true
	_line.caret_blink = true
	var field := StyleBoxFlat.new()
	field.bg_color = FIELD_BG
	field.border_color = RIM
	field.set_border_width_all(1)
	field.content_margin_left = 4
	field.content_margin_right = 4
	field.content_margin_top = 1
	field.content_margin_bottom = 1
	_line.add_theme_stylebox_override("normal", field)
	_line.add_theme_stylebox_override("focus", field)
	_line.text_submitted.connect(_submit)
	_line.text_changed.connect(_on_text_changed)
	box.add_child(_line)


# --- toggling ---------------------------------------------------------

func _input(event: InputEvent) -> void:
	var k := event as InputEventKey
	if not enabled or k == null or not k.pressed:
		return
	if is_toggle_key(k):
		if not k.echo:
			toggle()
		get_viewport().set_input_as_handled()
		return
	if not visible:
		return
	match k.keycode:
		KEY_ESCAPE:
			toggle()
			get_viewport().set_input_as_handled()
		KEY_TAB:
			_complete()
			get_viewport().set_input_as_handled()
		KEY_UP:
			_step_history(1)
			get_viewport().set_input_as_handled()
		KEY_DOWN:
			_step_history(-1)
			get_viewport().set_input_as_handled()


## The console's key: ^ on German keyboards (macOS and Windows), ` on US
## ones - the key left of 1. By its symbol where the layout gives one
## (macOS: ^ even as a dead key), else by its place: on Windows the dead ^
## reports no symbol, and Mac ISO boards report that key as SECTION (and
## the < > key beside left Shift as the PC's QUOTELEFT - not that one).
static func is_toggle_key(k: InputEventKey) -> bool:
	if k.keycode == KEY_ASCIICIRCUM or k.key_label == KEY_ASCIICIRCUM:
		return true
	match k.physical_keycode:
		KEY_QUOTELEFT:
			return k.keycode != KEY_LESS and k.keycode != KEY_GREATER
		KEY_SECTION:
			return true
	return false


func toggle() -> void:
	set_open(not visible)


func set_open(on: bool) -> void:
	if on == _open:
		return
	visible = on
	_open = on
	if on:
		_line.clear()
		_line.grab_focus()
		_history_i = -1
	else:
		_line.release_focus()


## The key's ^ (or °) can still arrive as typed text (a dead key's
## composition): never part of a command.
func _on_text_changed(t: String) -> void:
	var clean := t.replace("^", "").replace("°", "").replace("`", "")
	if clean != t:
		var c := _line.caret_column
		_line.text = clean
		_line.caret_column = mini(c, clean.length())


# --- running commands -------------------------------------------------

## Registers command `cmd_name`: `fn` takes the arguments (a
## PackedStringArray) and may return a String to print; `complete` (i,
## args) -> PackedStringArray gives Tab's candidates for argument i. With a
## node `by`, it goes when that node leaves the tree.
func add_command(cmd_name: String, fn: Callable, help := "", usage := "",
		complete := Callable(), by: Node = null) -> void:
	_commands[cmd_name] = {"fn": fn, "help": help, "usage": usage,
		"complete": complete, "by": by}
	if by:
		by.tree_exiting.connect(func() -> void:
			if _commands.has(cmd_name) and _commands[cmd_name]["by"] == by:
				_commands.erase(cmd_name), CONNECT_ONE_SHOT)


func remove_command(cmd_name: String) -> void:
	_commands.erase(cmd_name)


## Runs a line as if typed (also for scripts and dev checks).
func run(line: String) -> void:
	line = line.strip_edges()
	if line.is_empty():
		return
	_print("[color=#%s]> %s[/color]" % [TEXT_COMMAND.to_html(false), _escape(line)])
	var parts := _split(line)
	var cmd_name := parts[0].to_lower()
	var args := parts.slice(1)
	if not _commands.has(cmd_name):
		error("Unknown command \"%s\" - try help." % cmd_name)
		return
	var out: Variant = (_commands[cmd_name]["fn"] as Callable).call(args)
	if out is String and out != "":
		_print(_escape(out))


func _submit(t: String) -> void:
	_line.clear()
	t = t.strip_edges()
	if t.is_empty():
		return
	if _history.is_empty() or _history[_history.size() - 1] != t:
		_history.append(t)
		if _history.size() > HISTORY_MAX:
			_history = _history.slice(_history.size() - HISTORY_MAX)
		var file := FileAccess.open(HISTORY_PATH, FileAccess.WRITE)
		if file:
			file.store_string("\n".join(_history))
	_history_i = -1
	run(t)


func _load_history() -> void:
	if FileAccess.file_exists(HISTORY_PATH):
		_history = FileAccess.get_file_as_string(HISTORY_PATH).split("\n", false)


func _step_history(dir: int) -> void:
	if _history.is_empty():
		return
	if _history_i < 0:
		_history_i = _history.size()
	_history_i = clampi(_history_i - dir, 0, _history.size())
	_line.text = _history[_history_i] if _history_i < _history.size() else ""
	_line.caret_column = _line.text.length()


## Tab: completes the word at the end of the line - a command, else the
## argument from the command's candidates; several fitting: their common
## start, and the list printed.
func _complete() -> void:
	var t := _line.text
	var parts := _split(t)
	if t.is_empty() or t.ends_with(" "):
		parts.append("")
	var word := parts[parts.size() - 1]
	var options := PackedStringArray()
	if parts.size() == 1:
		options = PackedStringArray(_commands.keys())
	else:
		var c: Dictionary = _commands.get(parts[0].to_lower(), {})
		var fn: Callable = c.get("complete", Callable())
		if not fn.is_valid():
			return
		options = fn.call(parts.size() - 2, parts.slice(1, parts.size() - 1))
	var fits := PackedStringArray()
	for o in options:
		if o.begins_with(word.to_lower()) or o.begins_with(word):
			fits.append(o)
	fits.sort()
	if fits.is_empty():
		return
	var common := fits[0]
	for f in fits:
		while not f.begins_with(common):
			common = common.left(common.length() - 1)
	# (The rest of the line stays as typed, quotes included.)
	_line.text = t.left(t.length() - word.length()) + (common if fits.size() > 1 else fits[0] + " ")
	_line.caret_column = _line.text.length()
	if fits.size() > 1:
		_print("[color=#%s]%s[/color]" % [TEXT_DIM.to_html(false), _escape("  ".join(fits))])


## Words by spaces; "two words" in quotes are one.
static func _split(line: String) -> PackedStringArray:
	var out := PackedStringArray()
	var word := ""
	var quoted := false
	var started := false
	for c in line:
		if c == "\"":
			quoted = not quoted
			started = true
		elif c == " " and not quoted:
			if started:
				out.append(word)
			word = ""
			started = false
		else:
			word += c
			started = true
	if started:
		out.append(word)
	return out


## The commands named on the command line, once the other autoloads and the
## main scene have added theirs.
func _run_shell_commands() -> void:
	var lines := PackedStringArray()
	var quits := false
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--console-cmd="):
			lines.append(arg.trim_prefix("--console-cmd="))
		elif arg.begins_with("--console-script="):
			var path := arg.trim_prefix("--console-script=")
			if not FileAccess.file_exists(path):
				push_error("Console: no command script \"%s\"." % path)
			lines.append_array(FileAccess.get_file_as_string(path).split("\n", false))
		elif arg == "--console-quit":
			quits = true
	if lines.is_empty():
		return
	await get_tree().process_frame
	await get_tree().process_frame
	for line in lines:
		var parts := _split(line)
		if parts.size() == 2 and parts[0] == "wait" and parts[1].is_valid_float():
			await get_tree().create_timer(float(parts[1]), true, false, true).timeout
		else:
			run(line)
			await get_tree().process_frame
	if quits:
		get_tree().quit()


# --- output -----------------------------------------------------------

## Prints a line (BBCode); to stdout too, plain.
func _print(bb: String) -> void:
	if _log:
		_log.append_text(bb + "\n")
	if _tags == null:
		_tags = RegEx.create_from_string("\\[/?[a-z]+(=[^\\]]*)?\\]")
	print("[console] ", _tags.sub(bb.replace("[lb]", "\u0001"), "", true).replace("\u0001", "["))


## Prints plain text.
func say(text: String) -> void:
	_print(_escape(text))


func error(text: String) -> void:
	_print("[color=#%s]%s[/color]" % [TEXT_ERROR.to_html(false), _escape(text)])


func ok(text: String) -> void:
	_print("[color=#%s]%s[/color]" % [TEXT_OK.to_html(false), _escape(text)])


static func _escape(s: String) -> String:
	return s.replace("[", "[lb]")


# --- the built-in commands --------------------------------------------

func _add_builtins() -> void:
	add_command("help", _cmd_help, "Lists the commands, or tells how one works.", "help [command]",
		func(i: int, _a: PackedStringArray) -> PackedStringArray:
			return PackedStringArray(_commands.keys()) if i == 0 else PackedStringArray())
	add_command("clear", func(_a: PackedStringArray) -> void: _log.clear(), "Clears the console.")
	add_child(KitCommands.new(self))


func _cmd_help(args: PackedStringArray) -> void:
	if args.size() > 0:
		var c: Dictionary = _commands.get(args[0].to_lower(), {})
		if c.is_empty():
			error("No command \"%s\"." % args[0])
			return
		say("%s - %s" % [_usage(args[0].to_lower()), c["help"]])
		return
	var names: Array = _commands.keys()
	names.sort()
	for n: String in names:
		_print("[color=#%s]%s[/color]  %s" % [TEXT_COMMAND.to_html(false), _escape(_usage(n)), _escape(_commands[n]["help"])])


func _usage(cmd_name: String) -> String:
	var u: String = _commands[cmd_name]["usage"]
	return u if u != "" else cmd_name
