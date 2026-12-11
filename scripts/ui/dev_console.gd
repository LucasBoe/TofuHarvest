class_name DevConsole
extends CanvasLayer
## The in-game dev console (autoload "Console", debug builds only): ^ - the
## key left of 1, ` on US keyboards - opens and closes it, on macOS and
## Windows alike. Type a command and Enter; Tab completes commands and their
## arguments, Up / Down step through earlier commands, Esc closes it.
##
## The commands work on whatever level is running, through the Level's dev
## hooks (dev_items, dev_npcs, dev_beats ... in scripts/level/level.gd), so
## a new map brings its own items, people and story beats:
##   level [name] [key=value ...]   load a level (no name: list them)
##   reload                         the current level again
##   item <id> [count]              items at the cursor (else by the player)
##   npc <id> [count]               people, the same
##   beat [name|next|prev]          the story's beats, or skip to one
##   skip                           the next beat
## Other scripts add theirs with add_command (e.g. a level in _level_ready;
## they go when it leaves the tree).
##
## While it is open the game's keys rest (is_open: the camera's WASD and
## the like poll it); the mouse still works below it.

## Open now (read by the code that polls keys: the camera, the clock).
static var _open := false

## Every map (chapter_1, prologue ...); the main scene, the campaign's book
## (CampaignBook), is "campaign" in levels().
const LEVEL_DIR := "res://scenes/levels/"
## The command line's one-shot dev options a reload or a skip drops (a
## reload keeps --beat: the same start again).
const ONE_SHOT := ["shot", "frames", "lowres", "burst", "perf", "view", "walk", "console"]
const HISTORY_MAX := 50
const HEIGHT := 0.36 # of the view
const BG := Color(0.07, 0.047, 0.063, 0.9)
const TEXT_ERROR := Color("d24a40")
const TEXT_OK := Color("93cf4c")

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
	layer = 100 # (over the pause menu)
	process_mode = Node.PROCESS_MODE_ALWAYS
	if not OS.is_debug_build():
		set_process_input(false)
		return
	_build()
	visible = false
	_add_builtins()
	_print("[color=#9c8a74]Dev console - [b]help[/b] lists the commands. ^ closes.[/color]")


func _build() -> void:
	_panel = PanelContainer.new()
	_panel.name = "Panel"
	_panel.anchor_right = 1.0
	_panel.anchor_bottom = HEIGHT
	_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	var bg := StyleBoxFlat.new()
	bg.bg_color = BG
	bg.border_color = UIPalette.FRAME_DARK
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
	_log.add_theme_color_override("default_color", UIPalette.TEXT)
	box.add_child(_log)
	_line = LineEdit.new()
	_line.placeholder_text = "command  (Tab completes, Up/Down history)"
	_line.keep_editing_on_text_submit = true
	_line.caret_blink = true
	var field := StyleBoxFlat.new()
	field.bg_color = UIPalette.SLOT
	field.border_color = UIPalette.FRAME_DARK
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
	if k == null or not k.pressed:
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
	if not OS.is_debug_build() or on == _open:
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
	_print("[color=#eab53e]> %s[/color]" % _escape(line))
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
	_history_i = -1
	run(t)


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
	parts[parts.size() - 1] = common if fits.size() > 1 else fits[0] + " "
	_line.text = " ".join(parts)
	_line.caret_column = _line.text.length()
	if fits.size() > 1:
		_print("[color=#9c8a74]%s[/color]" % "  ".join(fits))


static func _split(line: String) -> PackedStringArray:
	return line.strip_edges().split(" ", false)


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
	add_command("level", _cmd_level, "Loads a level (no name: lists them). key=value pairs are its dev options, as after -- on the command line (beat=terrace, autotalk, seed=4 ...).",
		"level [name] [key=value ...]",
		func(i: int, _a: PackedStringArray) -> PackedStringArray:
			return PackedStringArray(levels().keys()) if i == 0 else PackedStringArray())
	add_command("reload", _cmd_reload, "Loads the current level again (with its dev options).")
	add_command("campaign", _cmd_campaign, "Lists the campaign's chapters and which are finished; reset forgets them all, finish marks them all finished (every chapter open).",
		"campaign [reset|finish]",
		func(i: int, _a: PackedStringArray) -> PackedStringArray:
			return PackedStringArray(["reset", "finish"]) if i == 0 else PackedStringArray())
	add_command("item", _cmd_item, "Spawns items at the cursor (else beside the player). No id: lists this level's.",
		"item <id> [count]", _complete_from(func(l: Level) -> Dictionary: return l.dev_items()))
	add_command("npc", _cmd_npc, "Spawns people at the cursor (else beside the player). No id: lists this level's.",
		"npc <id> [count]", _complete_from(func(l: Level) -> Dictionary: return l.dev_npcs()))
	add_command("beat", _cmd_beat, "Lists the level's story beats, or skips to one (next / prev, or its name).",
		"beat [name|next|prev]",
		func(i: int, _a: PackedStringArray) -> PackedStringArray:
			var l := level()
			if i != 0 or l == null:
				return PackedStringArray()
			var out := l.dev_beats().duplicate()
			out.append_array(["next", "prev"])
			return out)
	add_command("skip", func(_a: PackedStringArray) -> void: _cmd_beat(PackedStringArray(["next"])),
		"Skips to the next story beat.")


func _complete_from(list: Callable) -> Callable:
	return func(i: int, _a: PackedStringArray) -> PackedStringArray:
		var l := level()
		return PackedStringArray(list.call(l).keys()) if i == 0 and l else PackedStringArray()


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
		_print("[color=#eab53e]%s[/color]  %s" % [_escape(_usage(n)), _escape(_commands[n]["help"])])


func _usage(cmd_name: String) -> String:
	var u: String = _commands[cmd_name]["usage"]
	return u if u != "" else cmd_name


func _cmd_level(args: PackedStringArray) -> void:
	var all := levels()
	if args.is_empty():
		var cur := _current_path()
		for n: String in all:
			say("  %s%s" % [n, "   (running)" if all[n] == cur else ""])
		return
	var key := args[0].to_lower()
	var path: String = all.get(key, "")
	if path == "" and ResourceLoader.exists(args[0]):
		path = args[0]
	if path == "":
		error("No level \"%s\" - level lists them." % args[0])
		return
	var opts := {}
	for a in args.slice(1):
		var kv := a.trim_prefix("--").split("=", true, 1)
		opts[kv[0]] = kv[1] if kv.size() > 1 else ""
	say("Loading %s ..." % key)
	open_level(path, opts)


func _cmd_reload(_args: PackedStringArray) -> void:
	var l := level()
	var path := _current_path()
	if path == "":
		error("Nothing to reload.")
		return
	say("Reloading ...")
	open_level(path, carried_args(l))


func _cmd_campaign(args: PackedStringArray) -> void:
	var what := args[0].to_lower() if args.size() > 0 else ""
	if what == "reset":
		Campaign.reset()
		say("Campaign progress forgotten: only the first chapter is open.")
	elif what == "finish":
		for i in Campaign.count():
			Campaign.finish(Campaign.chapter(i).id)
		say("Every chapter finished (and open).")
	elif what != "":
		error("campaign [reset|finish]")
		return
	for i in Campaign.count():
		var c := Campaign.chapter(i)
		var state := "finished" if Campaign.finished(i) else ("open" if Campaign.unlocked(i) else "locked")
		say("  %s - %s   (%s)" % [c.title, c.sub, state])


func _cmd_item(args: PackedStringArray) -> void:
	_spawn(args, "items", func(l: Level) -> Dictionary: return l.dev_items(),
		func(l: Level, id: String, n: int, at: Vector3) -> String: return l.dev_spawn_item(id, n, at))


func _cmd_npc(args: PackedStringArray) -> void:
	_spawn(args, "people", func(l: Level) -> Dictionary: return l.dev_npcs(),
		func(l: Level, id: String, n: int, at: Vector3) -> String: return l.dev_spawn_npc(id, n, at))


## item / npc: the id and count checked against the level's list, then
## spawned at its dev_spawn_point.
func _spawn(args: PackedStringArray, what: String, list: Callable, spawn: Callable) -> void:
	var l := level()
	if l == null:
		error("No level running.")
		return
	var kinds: Dictionary = list.call(l)
	if kinds.is_empty():
		error("This level has no %s to spawn." % what)
		return
	if args.is_empty():
		var ids: Array = kinds.keys()
		ids.sort()
		for id: String in ids:
			_print("[color=#eab53e]%s[/color]  %s" % [id, _escape(String(kinds[id]))])
		return
	var id := args[0].to_lower()
	if not kinds.has(id):
		error("No %s \"%s\" here - one of: %s" % [what, id, ", ".join(PackedStringArray(kinds.keys()))])
		return
	var n := 1
	if args.size() > 1:
		if not args[1].is_valid_int() or int(args[1]) < 1:
			error("The count must be a whole number from 1.")
			return
		n = mini(int(args[1]), 100)
	var at := l.dev_spawn_point()
	var err: String = spawn.call(l, id, n, at)
	if err != "":
		error(err)
	else:
		ok("%d x %s at (%.1f, %.1f)" % [n, id, at.x, at.z])


func _cmd_beat(args: PackedStringArray) -> void:
	var l := level()
	if l == null:
		error("No level running.")
		return
	var beats := l.dev_beats()
	if beats.is_empty():
		error("This level has no story beats.")
		return
	var cur := l.dev_beat()
	var i := beats.find(cur)
	if args.is_empty():
		for b in beats:
			say("  %s%s" % [b, "   (now)" if b == cur else ""])
		if i < 0 and cur != "":
			say("(now: %s)" % cur)
		return
	var to := args[0].to_lower()
	# (Not in the list: before the first beat, or past the last.)
	var past := i < 0 and cur != ""
	match to:
		"next":
			if past or i + 1 >= beats.size():
				error("No beat after %s." % (cur if cur != "" else "this"))
				return
			to = beats[i + 1]
		"prev":
			if i == 0:
				error("%s is the first beat." % cur)
				return
			to = beats[beats.size() - 1] if past else beats[maxi(i - 1, 0)]
	if not beats.has(to):
		error("No beat \"%s\" - one of: %s" % [to, ", ".join(beats)])
		return
	say("Skipping to %s ..." % to)
	l.dev_skip_to(to)


# --- levels -----------------------------------------------------------

## The running level (null: none, or not a Level).
func level() -> Level:
	return get_tree().current_scene as Level


## The levels by name: every scene in LEVEL_DIR (by its file name:
## chapter_1, prologue ...) and the campaign's book ("campaign").
static func levels() -> Dictionary:
	var out := {"campaign": Campaign.BOOK}
	var dir := DirAccess.open(LEVEL_DIR)
	if dir:
		for f in dir.get_files():
			f = f.trim_suffix(".remap") # (exported builds)
			if f.ends_with(".tscn") or f.ends_with(".scn"):
				out[f.get_basename()] = LEVEL_DIR + f
	return out


## The running level's dev options without the one-shot ones (a reload, a
## skip keeps --autotalk and the like, not --shot).
static func carried_args(l: Level) -> Dictionary:
	var out := {}
	if l:
		for k: String in l.args:
			if not ONE_SHOT.has(k):
				out[k] = l.args[k]
	return out


## Loads the level at `path` with dev options `opts` (in place of the
## command line's), unpaused at normal speed - once the call that asked
## has returned (a level may ask for itself: dev_skip_to).
func open_level(path: String, opts := {}) -> void:
	if not ResourceLoader.exists(path):
		error("No scene %s." % path)
		return
	_open_now.call_deferred(path, opts)


## The old level goes at once: freed, its story's awaits are dropped with
## it. (Swapped the usual way it leaves the tree a frame before it is
## freed, and coroutines waiting on the tree's frames resume out of it.)
func _open_now(path: String, opts: Dictionary) -> void:
	get_tree().paused = false
	Engine.time_scale = 1.0
	var old := get_tree().current_scene
	if old:
		old.free()
	Level.next_args = opts
	var err := get_tree().change_scene_to_file(path)
	if err != OK:
		Level.next_args = null
		error("Could not load %s (error %d)." % [path, err])


func _current_path() -> String:
	var s := get_tree().current_scene
	return s.scene_file_path if s else ""
