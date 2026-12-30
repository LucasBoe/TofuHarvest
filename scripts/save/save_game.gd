class_name SaveGame
extends RefCounted
## Saved games: the free-play maps exactly as they stand, down to where
## everyone is on their way. A file holds a head (what the menu shows) and the
## game: the ground (save_land.gd) and all that lives on it (save_life.gd),
## both written with SaveCodec.
##   SaveGame.save(level, SaveGame.AUTO)   # "" or what went wrong
##   SaveGame.open(slot)                   # that game, behind the loading screen
## Loading makes the same map from its seed, puts the ground back while Land
## makes it (Land.regenerate: plan_land, settle_land) and the rest once the
## level stands (begin).

## Where they lie (a test's: elsewhere).
static var folder := "user://saves"
## Raise it when an older file can't be read any more.
const VERSION := 1
const AUTO := "auto"
## The autosave of the game played before this one: a new game's first autosave
## doesn't wipe it.
const AUTO_OLD := "auto_old"
const SLOTS: Array[String] = ["1", "2", "3", "4", "5"]

const RULES := preload("res://scripts/save/save_rules.gd")
const LAND := preload("res://scripts/save/save_land.gd")
const LIFE := preload("res://scripts/save/save_life.gd")

## The game being loaded (null: none): the land asks it while it is made.
static var loading: SaveGame = null
## The last one couldn't be loaded: its map can't be made any more (SaveKeeper
## says so).
static var outdated := false
## The game now running, the same through all its saves (new_game, arm).
static var game := ""

var head := {}
var data := {}
var codec: SaveCodec
var _land: LAND


# --- files -------------------------------------------------------------------

static func path_of(slot: String) -> String:
	return "%s/%s.save" % [folder, slot]


## What the menu shows of `slot` ({}: empty, or not readable): title, day,
## people, when, version.
static func head_of(slot: String) -> Dictionary:
	var f := FileAccess.open_compressed(path_of(slot), FileAccess.READ, FileAccess.COMPRESSION_ZSTD) if FileAccess.file_exists(path_of(slot)) else null
	if f == null:
		return {}
	var h: Variant = f.get_var()
	return h if h is Dictionary and int((h as Dictionary).get("version", 0)) == VERSION else {}


## No story on this map: only those games are saved so far (a story's scripts
## can't be taken up in the middle yet).
static func free_play(l: Chapter1) -> bool:
	return not l.story_on() and l.story == null and not (l.has_method("tells") and l.call("tells"))


## Why the game can't be saved now ("": it can).
static func why_not(level: Level) -> String:
	var l := level as Chapter1
	if l == null or not free_play(l):
		return "No saving in the campaign yet"
	if l.defeat != null and l.defeat.lost:
		return "The village is lost"
	if l.in_cutscene or (l.controls.talk != null and l.controls.talk.active):
		return "Not during a talk"
	if loading != null:
		return "Still loading"
	return ""


## Writes the running game to `slot`. "", or what went wrong.
static func save(level: Level, slot: String) -> String:
	var no := why_not(level)
	if no != "":
		return no
	var all := snapshot(level as Chapter1)
	DirAccess.make_dir_recursive_absolute(folder)
	if slot == AUTO:
		var was := head_of(AUTO)
		if not was.is_empty() and was.get("game", "") != game:
			DirAccess.rename_absolute(path_of(AUTO), path_of(AUTO_OLD))
	# (Written beside it first: the old one stays whole if this fails.)
	var tmp := path_of(slot) + ".new"
	var f := FileAccess.open_compressed(tmp, FileAccess.WRITE, FileAccess.COMPRESSION_ZSTD)
	if f == null:
		return "Could not write the file"
	f.store_var(all.head)
	f.store_var(all.data)
	var err := f.get_error()
	f.close()
	if err != OK or DirAccess.rename_absolute(tmp, path_of(slot)) != OK:
		return "Could not write the file"
	return ""


## The running game as plain values: {head, data}.
static func snapshot(level: Chapter1) -> Dictionary:
	var c := RULES.codec()
	var map := level.map
	var ground: Dictionary = {}
	var life := LIFE.new(c, level)
	var land := LAND.new(c, map)
	ground = land.take()
	var rest := life.take()
	var out := {"land": ground, "life": rest, "buildings": land.buildings()}
	out.records = c.records
	if OS.has_environment("SAVE_LEFT"):
		for k: String in c.left:
			print("SAVE left out %s: %s" % [k, c.left[k]])
	var people := 0
	for t in map.settlements:
		people += t.villagers.villager_count()
	var args := level.args.duplicate()
	args.erase("console")
	return {"head": {"version": VERSION, "game": game, "title": map_title(level), "scene": level.scene_file_path, "seed": map.settings.world_seed, "map": map_mark(map),
		"args": args, "day": level.sky_clock.day, "people": people, "when": Time.get_datetime_dict_from_system()}, "data": out}


static func map_title(level: Level) -> String:
	for e: Dictionary in [Campaign.SANDBOX, Campaign.AREMOL, Campaign.FREE_BOG]:
		if e.scene == level.scene_file_path:
			return String(e.title).trim_suffix(", free play")
	return "Free play"


## The slot saved last, by itself or by hand ("": none): the Chronicle's Continue.
static func latest() -> String:
	var best := ""
	var at := -1
	for slot: String in [AUTO, AUTO_OLD] + SLOTS:
		var h := head_of(slot)
		if h.is_empty():
			continue
		var t := Time.get_unix_time_from_datetime_dict(h.when)
		if t > at:
			at = t
			best = slot
	return best


## A slot's line in the menu.
static func words(slot: String, h: Dictionary) -> String:
	var name_of: String = {AUTO: "Autosave", AUTO_OLD: "Game before"}.get(slot, slot)
	if h.is_empty():
		return "%s  Empty" % name_of
	var w: Dictionary = h.when
	return "%s  %s, day %d, %d people  (%d.%d. %02d:%02d)" % [name_of, h.title, h.day, h.people, w.day, w.month, w.hour, w.minute]


static func read(slot: String) -> SaveGame:
	if head_of(slot).is_empty():
		return null
	var f := FileAccess.open_compressed(path_of(slot), FileAccess.READ, FileAccess.COMPRESSION_ZSTD)
	var g := SaveGame.new()
	g.head = f.get_var()
	var d: Variant = f.get_var()
	if not d is Dictionary:
		return null
	g.data = d
	return g


## Opens the game in `slot` in place of the running one. False: there is none.
static func open(slot: String) -> bool:
	var g := read(slot)
	if g == null:
		return false
	(func() -> void:
		g.arm()
		LoadingScreen.swap(g.head.scene, g.head.title)).call_deferred()
	return true


## The next level made is this game's.
func arm() -> void:
	var args: Dictionary = head.args.duplicate()
	args["seed"] = str(head.seed)
	Level.next_args = args
	game = head.get("game", "")
	codec = RULES.codec()
	codec.open(data.records)
	loading = self


# --- while the level is made -------------------------------------------------

func plan_land(land: Land) -> void:
	if map_mark(land) != int(head.get("map", 0)):
		# (The game makes other maps now: this one is gone. A new game instead.)
		push_warning("SaveGame: the map of this save is made differently now")
		loading = null
		outdated = true
		return
	_land = LAND.new(codec, land)
	_land.joined = data.life.joined
	_land.plan(data.land, data.buildings)


## Tells this map's cells from any other's.
static func map_mark(land: Land) -> int:
	var at := PackedVector2Array()
	for c in land.generator.cells:
		at.append(c.centroid.snappedf(0.01))
	return hash(at)


func settle_land(land: Land) -> void:
	_land.settle(data.land)


## The tents of place `title` as they were pitched (ThreePlaces): [title, at, yaw].
func tents(title: String) -> Array:
	return (data.life.bog.get("pitched", []) as Array).filter(func(t: Array) -> bool: return t[0] == title)


## Another game from here on: its autosave leaves the last one's alone.
static func new_game() -> void:
	game = "%d-%d" % [int(Time.get_unix_time_from_system()), randi()]


## The level stands: all the rest. (Two frames on, once what it sets up
## late is there - the hearths, the small fires.)
static func begin(level: Chapter1) -> void:
	var g := loading
	if g == null:
		new_game()
		return
	var tree := level.get_tree()
	for i in 2:
		await tree.process_frame
		if not is_instance_valid(level):
			loading = null
			return
	var life := LIFE.new(g.codec, level)
	life.join(g.data.life)
	if not (g.data.life.joined as Array).is_empty():
		await tree.process_frame # (their hearths)
	g._land.match_fires()
	life.restore(g.data.life)
	g._land.again()
	loading = null
