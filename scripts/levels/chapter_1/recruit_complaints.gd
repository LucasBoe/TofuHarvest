class_name RecruitComplaints
extends Node
## Recruits with nobody to train them say so (the user, 2026-12-15: "if
## there are recruits they should complain"). By day, recruits stand at a
## training camp's dummies while training there waits (Villagers.drill_rate
## 0: no veteran of their arm at his place, none on his way): after GRACE s one of them
## shouts FIRST in a bark (LevelTalk.bark), then AGAIN_LINES now and then,
## at most every AGAIN s, until a man stands there. A complaint is saved
## until its speaker is on screen (the camp in view), and never covers a
## talk or another shout. The camp's panel says the same quietly ("Waiting
## for a trainer at the camp.").
## A child of the level, with or without the story (Chapter1._trainers):
## the story's talk, else one of its own.
##   RecruitComplaints.add_to(level)

const FIRST := "Hey, anyone there?"
const AGAIN_LINES := ["Hello? Who shows us?", "Do we just stand here?"]
## Waiting this long (s) before a word: a trainer off after a diving beast
## for a moment sets nobody off.
const GRACE := 5.0
## Between two complaints at one camp while the wait goes on (s), and
## between any two (two camps waiting).
const AGAIN := 60.0
const GAP := 8.0
## The share of the view kept clear round its edges: the speaker within the
## rest is "in view" (more on top, for the bubble over him).
const EDGE_X := 0.08
const EDGE_TOP := 0.2
const EDGE_BOTTOM := 0.1
const EVERY := 0.25

var level: Chapter1
var talk: LevelTalk

## Per waiting camp: {waited (s), since (s since its last complaint), said
## (complaints in this wait), turn (whose turn to speak), last (line)}.
var _waits := {}
## Speakers by villager (Worker -> Speaker).
var _speakers := {}
var _gap := 0.0
var _tick := 0.0
var _rng := RandomNumberGenerator.new()


## A villager's figure, as a talk's speaker: follows the figure (a bark sits
## over it; LevelTalk cuts its portrait from the sprite).
class Speaker extends Node3D:
	var figure: Sprite3D

	func sprite() -> Sprite3D:
		return figure if figure and is_instance_valid(figure) else null

	func _process(_delta: float) -> void:
		var s := sprite()
		if s:
			global_position = s.global_position


static func add_to(p_level: Chapter1) -> RecruitComplaints:
	var c := RecruitComplaints.new()
	c.name = "RecruitComplaints"
	c.level = p_level
	p_level.add_child(c)
	return c


func _process(delta: float) -> void:
	_gap = maxf(_gap - delta, 0.0)
	_tick += delta
	if _tick < EVERY:
		return
	var dt := _tick
	_tick = 0.0
	var map := level.map
	if map == null:
		return
	var vg := map.villagers()
	if vg == null or not vg.drill_rate.is_valid():
		return
	var camps := {}
	for b: PlacedBuilding in map.village().buildings:
		if Spearmen.is_camp(b) and is_instance_valid(b.node):
			camps[b] = true
	for b: Object in _waits.keys():
		if not camps.has(b):
			_waits.erase(b)
	for b: PlacedBuilding in camps:
		var waiting := _waiting(b)
		if waiting.is_empty():
			_waits.erase(b)
			continue
		var w: Dictionary = _waits.get_or_add(b, {"waited": 0.0, "since": 0.0, "said": 0, "turn": 0, "last": ""})
		w.waited = float(w.waited) + dt
		w.since = float(w.since) + dt
		if float(w.waited) < GRACE or (int(w.said) > 0 and float(w.since) < AGAIN):
			continue
		_complain(w, waiting)
	_tidy()


## The recruits standing at camp b's dummies while training there waits
## with no man on his way (empty: it doesn't, or nobody stands there).
func _waiting(b: PlacedBuilding) -> Array[Villagers.Worker]:
	var out: Array[Villagers.Worker] = []
	var vg := level.map.folk_at(b)
	var sp := level.map.spearmen()
	# (Recruits wait for a veteran of their own arm.)
	for arm: String in Villagers.KITS:
		if vg._drill_rate(b, arm) > 0.0:
			continue
		var coming := not sp.veterans_at(b, arm).is_empty() # (sent there: on his way, or off after a beast)
		if coming:
			continue
		for r: Array in vg.training_info(b, arm).recruits:
			var w := vg.worker(int(r[0]))
			if w and w.state == Villagers.St.CRAFT and w.sprite and is_instance_valid(w.sprite) and w.sprite.visible:
				out.append(w)
	return out


## One of `who` says it, if one is in view and nothing else is said now -
## else it stays due (saved for when the camp comes into view).
func _complain(w: Dictionary, who: Array[Villagers.Worker]) -> void:
	var t := _talk()
	if t == null or _gap > 0.0 or t.busy() or t.shouting():
		return
	var seen: Array[Villagers.Worker] = []
	for x in who:
		if _in_view(x.sprite):
			seen.append(x)
	if seen.is_empty():
		return
	var speaker := _speaker(seen[int(w.turn) % seen.size()])
	var line := FIRST
	if int(w.said) > 0:
		var pick: Array[String] = []
		for l: String in AGAIN_LINES:
			if l != w.last:
				pick.append(l)
		if not pick.is_empty():
			line = pick[_rng.randi() % pick.size()]
	t.bark(speaker, line, RoadHome.BARK_HOLD + RoadHome.BARK_PER_CHAR * line.length())
	w.said = int(w.said) + 1
	w.since = 0.0
	w.turn = int(w.turn) + 1
	w.last = line
	_gap = GAP


## The story's talk, else one of our own (the sandbox has none).
func _talk() -> LevelTalk:
	if talk == null or not is_instance_valid(talk):
		var story: RoadHome = level.story
		talk = story.talk if story and story.talk else LevelTalk.add_to(level)
	return talk


## The figure is in view: within the camera's image, clear of its edges.
func _in_view(fig: Sprite3D) -> bool:
	var cam := level.rig.camera if level.rig else null
	if cam == null or fig == null:
		return false
	var at := fig.global_position
	if cam.is_position_behind(at):
		return false
	var r := cam.get_viewport().get_visible_rect()
	var inner := r.grow_individual(-r.size.x * EDGE_X, -r.size.y * EDGE_TOP, -r.size.x * EDGE_X, -r.size.y * EDGE_BOTTOM)
	return inner.has_point(cam.unproject_position(at))


func _speaker(w: Villagers.Worker) -> Speaker:
	var s: Speaker = _speakers.get(w)
	if s == null or not is_instance_valid(s):
		s = Speaker.new()
		s.name = "Recruit" + w.name.replace(" ", "")
		s.process_priority = -10 # (where the figure is before the bubble is placed)
		s.set_meta("voice", 0.95 + float(absi(w.name.hash()) % 20) / 100.0)
		level.add_child(s)
		_speakers[w] = s
	s.figure = w.sprite
	return s


## Speakers whose villager is gone or trained (a spearman now) go.
func _tidy() -> void:
	for w: Object in _speakers.keys():
		var gone: bool = not (w as Villagers.Worker).folk.has_worker(w) or (w as Villagers.Worker).job != Villagers.Job.TRAINEE
		var s: Speaker = _speakers[w]
		if gone and not (is_instance_valid(s) and _talk_on(s)):
			if is_instance_valid(s):
				s.queue_free()
			_speakers.erase(w)


## Speaker s's bark is still up (keep him while it shows).
func _talk_on(s: Speaker) -> bool:
	return talk != null and is_instance_valid(talk) and talk.shouting() and talk.shouter() == s
