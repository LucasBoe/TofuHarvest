class_name Campaign
extends RefCounted
## The campaign: its chapters in order (each a map: a scene of its own) and
## the player's progress through them. They are played one after another: a
## chapter opens once the one before it is finished (or from the start, if
## marked "open": Chapter I, the core game). Between them the
## player is at the chronicle (CampaignBook, scenes/campaign.tscn): a page
## listing them all, from where each starts and finished ones are played
## again.
##   Campaign.finish(&"prologue")   # its ending reached
##   Campaign.open_book()            # back to the chronicle
##   Campaign.open(path)             # any scene, the running one dropped

const BOOK := "res://scenes/campaign.tscn"
const SAVE_PATH := "user://campaign.cfg"
const SECTION := "finished"
## Each chapter's entry (write_entry): how it went.
const ENTRIES := "chronicle"
## The villages that owe the lord (owe).
const VILLAGES := "villages"

## In order. title / sub: the chapter's name ("Prologue - The End of an
## Age"; no sub: just the title). open: playable from the start, not only
## once the one before is finished.
const CHAPTERS: Array[Dictionary] = [
	{
		"id": &"prologue",
		"title": "Prologue",
		"sub": "The End of an Age",
		"scene": "res://scenes/levels/prologue.tscn",
	},
	{
		"id": &"chapter_1",
		"title": "Chapter I",
		"sub": "The Road Home",
		"scene": "res://scenes/levels/chapter_1.tscn",
		"open": true,
	},
	# (Told so far: its opening, to the first morning; then free play.)
	{
		"id": &"splintered_bog",
		"title": "Chapter II",
		"sub": "Splintered Bog",
		"scene": "res://scenes/levels/splintered_bog.tscn",
	},
]

## Free play beside the campaign (the chronicle's last line): the core game
## with no story, on a new map each start (Sandbox). Not a chapter: always
## open, never finished, it counts for nothing in the progress.
const SANDBOX := {
	"title": "Sandbox",
	"scene": "res://scenes/levels/sandbox.tscn",
}
## Aremol, the lake town: a map of Chapter I's size, most of it a great
## lake, the town on its east shore (LandSettings.MapType.LAKE_TOWN).
const AREMOL := {
	"title": "Aremol, the Lake Town",
	"scene": "res://scenes/levels/aremol.tscn",
}
## Chapter II's map without its story.
const FREE_BOG := {
	"title": "Splintered Bog, free play",
	"scene": "res://scenes/levels/splintered_bog.tscn",
	"args": {"sandbox": ""},
}


static func count() -> int:
	return CHAPTERS.size()


static func chapter(i: int) -> Dictionary:
	return CHAPTERS[i]


static func finished(i: int) -> bool:
	return _load().get_value(SECTION, String(CHAPTERS[i].id), false)


## Open to play: the first chapter, one marked open, and each one after a
## finished one.
static func unlocked(i: int) -> bool:
	return i == 0 or CHAPTERS[i].get("open", false) or finished(i - 1)


## The chapter the book opens at: the first open one not yet finished (all
## finished: the last).
static func current() -> int:
	for i in count():
		if unlocked(i) and not finished(i):
			return i
	return count() - 1


## The chapter of the scene at `path` (-1: none).
static func index_of(path: String) -> int:
	for i in count():
		if CHAPTERS[i].scene == path:
			return i
	return -1


## Marks chapter `id` finished (saved at once): the next one opens.
static func finish(id: StringName) -> void:
	var cfg := _load()
	cfg.set_value(SECTION, String(id), true)
	cfg.save(SAVE_PATH)


## Chapter `id`'s entry in the chronicle: a few lines on how the player's
## way through it went, written as it ends (saved at once; played again,
## written anew). Later chapters may read it too.
static func write_entry(id: StringName, text: String) -> void:
	var cfg := _load()
	cfg.set_value(ENTRIES, String(id), text)
	cfg.save(SAVE_PATH)


## Chapter `i`'s entry ("": none written).
static func entry(i: int) -> String:
	return String(_load().get_value(ENTRIES, String(CHAPTERS[i].id), ""))


## A village that owes the lord (meta progression, the user 2026-12-15: the
## villages he helped, to call on later in the campaign). `data`: what it
## can send - e.g. {"chapter": "chapter_1", "spears": 6, "folk": 14}. Saved
## at once; played again, written anew. Not used by any chapter yet.
static func owe(id: StringName, data: Dictionary) -> void:
	var cfg := _load()
	cfg.set_value(VILLAGES, String(id), data)
	cfg.save(SAVE_PATH)


## The villages that owe him: id -> their data (owe).
static func villages() -> Dictionary:
	var cfg := _load()
	var out := {}
	if cfg.has_section(VILLAGES):
		for k: String in cfg.get_section_keys(VILLAGES):
			out[k] = cfg.get_value(VILLAGES, k)
	return out


## Forgets all progress (dev console: campaign reset).
static func reset() -> void:
	var cfg := ConfigFile.new()
	cfg.save(SAVE_PATH)


static func open_book() -> void:
	open(BOOK)


## Opens a free-play map behind a loading screen with its own title (`args`:
## the options its level gets, Level.next_args).
static func open_sandbox(map_entry := SANDBOX) -> void:
	var path: String = map_entry.scene
	var title: String = map_entry.title
	(func() -> void:
		if map_entry.has("args"):
			Level.next_args = map_entry.args
		LoadingScreen.swap(path, title)).call_deferred()


## Loads the scene at `path` in place of the running one, unpaused at normal
## speed, once the call that asked has returned: behind the loading screen
## (LoadingScreen, naming the chapter, or the chronicle), or with `screen`
## false straight away. The old one goes at once: freed, so its story's
## awaits are dropped with it (as DevConsole.open_level).
static func open(path: String, screen := true) -> void:
	if screen:
		var i := index_of(path)
		var title := full_name(i) if i >= 0 else ("Chronicle" if path == BOOK else "Multiplayer" if path == "res://scenes/lobby.tscn" else "")
		(func() -> void: LoadingScreen.swap(path, title)).call_deferred()
	else:
		(func() -> void: _swap(path)).call_deferred()


## Chapter `i`'s full name: "Prologue - The End of an Age" (no sub: the title).
static func full_name(i: int) -> String:
	var c := CHAPTERS[i]
	return c.title if String(c.sub) == "" else "%s - %s" % [c.title, c.sub]


static func _swap(path: String) -> void:
	var tree := Engine.get_main_loop() as SceneTree
	tree.paused = false
	Engine.time_scale = 1.0
	var old := tree.current_scene
	if old:
		old.free()
	var err := tree.change_scene_to_file(path)
	if err != OK:
		push_error("Campaign: could not load %s (error %d)." % [path, err])


static func _load() -> ConfigFile:
	var cfg := ConfigFile.new()
	cfg.load(SAVE_PATH) # a missing file: nothing finished yet
	return cfg
