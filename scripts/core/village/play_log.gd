class_name PlayLog
extends Node
## Writes down how a played game goes, so it can be looked up afterwards (the
## user, 2026-12-30, after a village starved and nothing showed why): a small
## text file per game in DIR, on this computer only. Every EVERY days a few
## lines per settlement - people by job, the stock, what came in and went out
## since, what each gatherers' hut is after - and between them what was built,
## who died, when hunger began and ended.
## The KEEP newest files stay. Not written with the sound driver "Dummy": that
## is how test games are started, and they pushed the user's own out of
## Godot's logs (it keeps five).
##   PlayLog.add_to(level)   # (the level has `map` and `day_night`)

const DIR := "user://play_logs"
const KEEP := 30
## In-game days between the entries.
const EVERY := 0.25

var level: Level
var _file: FileAccess
var _days := 0.0
var _last_tod := -1.0
var _next := 0.0
## Settlements listened to, and their goods' flows since the last entry:
## settlement -> {"good activity": units}.
var _flows := {}


static func add_to(p_level: Level) -> PlayLog:
	if AudioServer.get_driver_name() == "Dummy" and not Level.user_args().has("playlog"):
		return null
	var l := PlayLog.new()
	l.name = "PlayLog"
	l.level = p_level
	p_level.add_child(l)
	return l


func _ready() -> void:
	DirAccess.make_dir_recursive_absolute(DIR)
	var old := Array(DirAccess.get_files_at(DIR)).filter(func(f: String) -> bool: return f.ends_with(".log"))
	old.sort() # (named by date)
	while old.size() >= KEEP:
		DirAccess.remove_absolute(DIR.path_join(old.pop_front()))
	var at := Time.get_datetime_string_from_system().replace(":", "-")
	_file = FileAccess.open(DIR.path_join("%s_%d.log" % [at, OS.get_process_id()]), FileAccess.WRITE)
	if _file == null:
		set_process(false)
		return
	_line("%s, map seed %d" % [level.scene_file_path.get_file().get_basename(), level.map.settings.world_seed])


func _process(_delta: float) -> void:
	var clock: DayNightCycle = level.day_night
	if clock == null or level.map == null:
		return
	# (A jump of the clock is no time passing: as ResourceBar.)
	var d := fposmod(clock.time_of_day - _last_tod, 1.0)
	if _last_tod >= 0.0 and d < 0.5:
		_days += d
	_last_tod = clock.time_of_day
	for t: Settlement in level.map.settlements:
		if not _flows.has(t) and t.villagers != null and t.construction != null:
			_listen(t)
	if _days >= _next:
		_next = _days + EVERY
		for t: Settlement in _flows:
			_entry(t)


func _listen(t: Settlement) -> void:
	_flows[t] = {}
	t.economy.flowed.connect(func(res: String, n: int, activity: String, building: bool) -> void:
		var key := "%s %s" % [res, "building" if building else (activity if activity != "" else "other")]
		_flows[t][key] = int(_flows[t].get(key, 0)) + n)
	t.villagers.died.connect(func(person: String, _at: Vector2) -> void: _line("%s died" % person, t))
	t.villagers.hunger_changed.connect(func(on: bool) -> void: _line("hunger begins" if on else "hunger ends", t))
	t.construction.site_finished.connect(func(b: PlacedBuilding) -> void: _line("built: %s" % b.def_id, t))
	t.construction.upgraded.connect(func(b: PlacedBuilding, was: String) -> void: _line("upgraded: %s, now %s" % [was, b.def_id], t))


func _entry(t: Settlement) -> void:
	var vg := t.villagers
	_line("%d people (%s), %d soldiers fed, %d beds%s" % [vg.villager_count(), _list(vg.jobs_count()),
		vg.mouths() - vg.villager_count(), vg.housing(), ", HUNGRY" if vg.hungry else ""], t)
	_line("  stock: " + _list(t.economy.stock), t)
	_line("  since: " + _list(_flows[t]), t)
	for b in t.buildings():
		if b.def_id == "gatherers":
			_line("  gatherers' hut: after %s, %d at work" % [vg.forage_of(b), vg.crew_count(b)], t)
	_flows[t] = {}


## "good n, good n", those at 0 left out.
static func _list(of: Dictionary) -> String:
	var out := PackedStringArray()
	for k: String in of:
		if int(of[k]) != 0:
			out.append("%s %d" % [k, of[k]])
	return ", ".join(out) if not out.is_empty() else "nothing"


## (Flushed line by line: a crash loses none.)
func _line(text: String, t: Settlement = null) -> void:
	var place := "%s: " % t.title if t != null and level.map.settlements.size() > 1 else ""
	_file.store_line("day %.2f  %s%s" % [_days + 1.0, place, text])
	_file.flush()
