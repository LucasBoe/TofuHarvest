class_name ShortageBarks
extends Node
## Folk say it when the village runs short (the user, 2026-12-15: show what
## running low does): the torches out for want of spare wood
## (Villagers.torches_lit: builds first) while it is dark, and hunger
## (Villagers.hungry: food gone, everyone loses health), and once ahead of
## it, when less than a day's food is left (the user, 2026-12-21: hunger
## needs hints). One of the folk in
## view shouts the first line in a bark (LevelTalk.bark) once it starts,
## then another now and then (AGAIN s) while it lasts. Saved until someone
## is in view; never over a talk or another shout. The resource bar's
## tooltip says the same quietly.
## A child of the level, with or without the story (Chapter1._trainers),
## as RecruitComplaints is (whose Speaker and view test it shares).
##   ShortageBarks.add_to(level)

const LINES := {
	"torches": ["No wood for torches.", "Dark tonight. No torches.", "Wood for the sites, none for us."],
	"hunger": ["Nothing left to eat?", "I'm so hungry.", "My belly's empty.", "I'm starving."],
	# (Less than a day's food left, not hungry yet: once each time.)
	"low": ["Food's running low.", "Not much left to eat."],
}
## Said once each time it starts, not again while it lasts.
const ONCE := ["low"]
## Between two shouts of one shortage while it lasts (s), and between any
## two (both at once).
const AGAIN := 75.0
const GAP := 10.0
const EVERY := 0.25

var level: Chapter1
## Per shortage going on: {since (s since its last shout), said, last}.
var _on := {}
var _speakers := {}
var _gap := 0.0
var _tick := 0.0
var _rng := RandomNumberGenerator.new()
var _talk_helper: RecruitComplaints


static func add_to(p_level: Chapter1) -> ShortageBarks:
	var b := ShortageBarks.new()
	b.name = "ShortageBarks"
	b.level = p_level
	p_level.add_child(b)
	return b


func _process(delta: float) -> void:
	_gap = maxf(_gap - delta, 0.0)
	_tick += delta
	if _tick < EVERY:
		return
	var dt := _tick
	_tick = 0.0
	if level.map == null:
		return
	for t in level.map.settlements:
		_look(t.id, t.villagers, dt)


## One settlement's folk: what they lack, said by one of them.
func _look(town: int, vg: Villagers, dt: float) -> void:
	if vg == null:
		return
	var now := {
		"torches": not vg.torches_lit and vg.night > Villagers.TORCH_ON,
		"hunger": vg.hungry,
		"low": not vg.hungry and vg.population() > 0 and vg.economy != null \
			and vg.economy.amount("food") < vg.population() * Villagers.FOOD_PER_DAY \
				* (1.5 if _on.has("low%d" % town) else 1.0), # (not again for every crumb)
	}
	for kind: String in now:
		var k := "%s%d" % [kind, town]
		if not now[kind]:
			_on.erase(k)
			continue
		var s: Dictionary = _on.get_or_add(k, {"since": AGAIN, "said": 0, "last": ""})
		s.since = float(s.since) + dt
		if int(s.said) == 0 or (float(s.since) >= AGAIN and kind not in ONCE):
			_shout(kind, s, vg)


## One of the folk in view says it, if nothing else is said now.
func _shout(kind: String, s: Dictionary, vg: Villagers) -> void:
	var t := _talk()
	if t == null or _gap > 0.0 or t.busy() or t.shouting():
		return
	var seen: Array[Villagers.Worker] = []
	for i in vg.villager_count():
		var w := vg.worker(i)
		if w and w.sprite and is_instance_valid(w.sprite) and w.sprite.visible \
				and w.state not in [Villagers.St.DOWN, Villagers.St.CARRIED, Villagers.St.HOME] \
				and _helper()._in_view(w.sprite):
			seen.append(w)
	if seen.is_empty():
		return
	# The first line first, then any other than the last one said.
	var lines: Array = LINES[kind]
	var line: String = lines[0] if kind not in ONCE else lines[_rng.randi() % lines.size()]
	if int(s.said) > 0:
		var pick := lines.filter(func(l: String) -> bool: return l != s.last)
		line = pick[_rng.randi() % pick.size()]
	var who := seen[_rng.randi() % seen.size()]
	t.bark(_speaker(who), line, RoadHome.BARK_HOLD + RoadHome.BARK_PER_CHAR * line.length())
	s.said = int(s.said) + 1
	s.since = 0.0
	s.last = line
	_gap = GAP


## One of the folk says `line` (an ox driver: OxCarts), if they are in view and
## nothing else is said now.
func say(w: Villagers.Worker, line: String) -> void:
	var t := _talk()
	if t != null and _gap <= 0.0 and not t.busy() and not t.shouting() and w.sprite.visible and _helper()._in_view(w.sprite):
		t.bark(_speaker(w), line, RoadHome.BARK_HOLD + RoadHome.BARK_PER_CHAR * line.length())
		_gap = GAP


## The view test and the story's talk, as the recruits' complaints have them.
func _helper() -> RecruitComplaints:
	if _talk_helper == null or not is_instance_valid(_talk_helper):
		_talk_helper = level.get_node_or_null("RecruitComplaints") as RecruitComplaints
		if _talk_helper == null:
			_talk_helper = RecruitComplaints.add_to(level)
	return _talk_helper


func _talk() -> LevelTalk:
	return _helper()._talk()


func _speaker(w: Villagers.Worker) -> RecruitComplaints.Speaker:
	var s: RecruitComplaints.Speaker = _speakers.get(w)
	if s == null or not is_instance_valid(s):
		s = RecruitComplaints.Speaker.new()
		s.name = "Short" + w.name.replace(" ", "")
		s.process_priority = -10
		s.set_meta("voice", 0.95 + float(absi(w.name.hash()) % 20) / 100.0)
		level.add_child(s)
		_speakers[w] = s
	s.figure = w.sprite
	for x: Object in _speakers.keys():
		if not (x as Villagers.Worker).folk.has_worker(x):
			var gone: Node = _speakers[x]
			if is_instance_valid(gone) and not (_talk().shouting() and _talk().shouter() == gone):
				gone.queue_free()
			_speakers.erase(x)
	return s
