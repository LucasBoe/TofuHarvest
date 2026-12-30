extends Node
## Keeps the running free-play game saved (a child of the level, added by
## Chapter1): by itself at each dawn and when the player leaves - the
## Chronicle, Quit, the window closed - and by hand in the Esc menu. Starts
## what was loaded, too (SaveGame.begin).
##
## Test runs (any option on the command line) save nothing by themselves,
## except with --autosave. --save-test: scripts/save/save_test.gd.

## The day's autosave: once the sun is up and the night's beasts are gone (the
## user, 2026-12-15: "at each dawn").
const DAWN := 0.30

var level: Chapter1
var _last := -1.0
var _due := false
## Seconds played; a game just begun is not worth keeping.
const FRESH := 60.0
var _played := 0.0


static func add_to(p_level: Chapter1) -> void:
	var k := (load("res://scripts/save/save_keeper.gd") as Script).new() as Node
	k.name = "SaveKeeper"
	k.level = p_level
	p_level.add_child(k)


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	if Level.user_args().has("save-test") or Level.user_args().has("save-flow"):
		add_child((load("res://scripts/save/save_test.gd") as Script).new()) # (first: it says where saves lie)
	if autosaves():
		get_tree().auto_accept_quit = false
	if SaveGame.free_play(level):
		level.pause_menu.save_page(level, leave)
	SaveGame.begin(level)
	level.map.generated.connect(func(_s: Dictionary) -> void: # (the N key)
		SaveGame.new_game()
		_played = 0.0)
	if SaveGame.outdated:
		SaveGame.outdated = false
		await get_tree().create_timer(1.5).timeout # (the map is in sight)
		level.pause_menu.tell("Load", "That game is from an older version and can't be opened. This is a new one.")


func _exit_tree() -> void:
	get_tree().auto_accept_quit = true


func autosaves() -> bool:
	var a := Level.user_args()
	return (a.is_empty() or a.has("autosave")) and SaveGame.free_play(level)


func _process(delta: float) -> void:
	if not get_tree().paused:
		_played += delta / maxf(Engine.time_scale, 0.01)
	if level.day_night == null or SaveGame.loading != null:
		_last = -1.0
		return
	var t := level.day_night.time_of_day
	if _last >= 0.0 and _last < DAWN and t >= DAWN:
		_due = true
	_last = t
	if _due and SaveGame.why_not(level) == "":
		_due = false
		if autosaves():
			SaveGame.save(level, SaveGame.AUTO)


## He leaves: the game is saved. False: it couldn't be (what is lost is asked
## then, PauseMenu.ask).
func leave() -> bool:
	if not autosaves():
		return false
	if _played < FRESH:
		return true
	return SaveGame.save(level, SaveGame.AUTO) == ""


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST and autosaves():
		leave()
		get_tree().quit()
