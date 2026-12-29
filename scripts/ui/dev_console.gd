class_name DevConsole
extends KitConsole
## The kit's dev console (autoload "Console") with this game's commands. They
## work on whatever level is running, through the Level's dev hooks
## (dev_items, dev_npcs, dev_beats ... in scripts/level/level.gd), so a new
## map brings its own items, people and story beats.

## Every map (chapter_1, prologue ...); the main scene, the campaign's book
## (CampaignBook), is "campaign" in levels().
const LEVEL_DIR := "res://scenes/levels/"
## The command line's one-shot dev options a reload or a skip drops (a
## reload keeps --beat: the same start again).
const ONE_SHOT := ["shot", "frames", "lowres", "burst", "perf", "view", "walk", "console"]

func _add_builtins() -> void:
	super()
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
