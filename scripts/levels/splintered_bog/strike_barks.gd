extends Node
## Folk call out when beasts strike one of their buildings (the user,
## 2026-12-21: "your villagers should make comments when your workplaces are
## attacked"). At a building's first blow one of its people says so in a bark
## (LevelTalk.bark, held as long as other barks): one in view who works or
## sleeps there, else one in view near it or by the fire, else one of his
## soldiers in view near it - else, as at night everyone has run indoors
## (raid_shelter.gd), one of them from the door they went in by (unseen; the
## bubble hangs there, with their face). Again for the same building only
## after AGAIN s, and once more when it is wrecked; never two within GAP s.
## Nobody to say it, or a talk or another shout up: it waits DUE s, then the
## moment has passed.
## Made by splintered_bog.gd; only on this map (BuildingDamage.struck).

const LINES := ["They're at the %s!", "The %s!"]
const WRECKED := "They've wrecked %s!"
## How folk call the buildings (else their name, small).
const PLACES := {"hut": "huts", "carpenter": "workshop", "storage": "store", "food_storage": "pantry",
	"gatherers": "gatherers' hut", "fishers": "fishers' hut", "training_camp": "camp", "digpit": "bog pit",
	"ox_station": "oxen", "charcoal": "clamp", "healer": "healer's hut"}
## Between two calls about one building, between any two of these calls (s);
## a call not made within DUE s is dropped.
const AGAIN := 45.0
const GAP := 8.0
const DUE := 12.0
## Someone this near the building, or the fire, may call (m); its own people
## from anywhere in view.
const NEAR := 30.0
## The share of the view kept clear round its edges (as RecruitComplaints).
const EDGE_X := 0.08
const EDGE_TOP := 0.2
const EDGE_BOTTOM := 0.1
const EVERY := 0.25

var level: Chapter1
## Calls to make: PlacedBuilding -> {line, form (its LINES entry), waited (s)}.
var _due := {}
## When each building was last called about (s, on _clock).
var _last := {}
var _soldiers := {} # Spearman -> RecruitComplaints.Speaker
## A voice from indoors: its speaker, and the (empty) figure at the door its
## bubble hangs from.
var _indoors: RecruitComplaints.Speaker
var _door: Sprite3D
var _clock := 0.0
var _tick := 0.0
var _gap := 0.0
var _said := ""
var _rng := RandomNumberGenerator.new()


func setup(p_level: Chapter1) -> void:
	level = p_level
	level.map.damage.struck.connect(_on_struck)
	level.map.damage.broke.connect(func(b: PlacedBuilding) -> void:
		_due[b] = {"line": WRECKED % ("a hut" if b.def_id == "hut" else "the " + place(b)), "form": WRECKED, "waited": 0.0})


func _on_struck(b: PlacedBuilding, _from: Vector2) -> void:
	if _due.has(b) or _clock - float(_last.get(b, -AGAIN)) < AGAIN:
		return
	var pick := LINES.filter(func(l: String) -> bool: return l != _said)
	var form: String = pick[_rng.randi() % pick.size()]
	_due[b] = {"line": form % place(b), "form": form, "waited": 0.0}


## What folk call building b.
static func place(b: PlacedBuilding) -> String:
	return PLACES.get(b.def_id, Buildings.building_name(b.def_id).to_lower())


func _process(delta: float) -> void:
	_clock += delta
	_gap = maxf(_gap - delta, 0.0)
	_tick += delta
	if _tick < EVERY:
		return
	var dt := _tick
	_tick = 0.0
	if _door and is_instance_valid(_door) and _door.visible and not _calling(_indoors):
		_door.visible = false
	for b: PlacedBuilding in _due.keys():
		var d: Dictionary = _due[b]
		d.waited = float(d.waited) + dt
		if float(d.waited) > DUE or not is_instance_valid(b.node):
			_due.erase(b)
		elif _call(b, d.line):
			_due.erase(b)
			_last[b] = _clock
			_said = d.form
			_gap = GAP
			return


## One of b's people says `line`; false: nobody could now.
func _call(b: PlacedBuilding, line: String) -> bool:
	var barks := level.get_node_or_null("ShortageBarks") as ShortageBarks
	var talk := barks._talk() if barks else null
	if talk == null or _gap > 0.0 or talk.busy() or talk.shouting():
		return false
	var at := Vector2(b.node.global_position.x, b.node.global_position.z)
	var vg := level.map.folk_at(b)
	var seen: Villagers.Worker = null
	var inside: Villagers.Worker = null
	var seen_d := INF
	var inside_d := INF
	for i in vg.villager_count():
		var w := vg.worker(i)
		if w == null or w.sprite == null or w.state in [Villagers.St.DOWN, Villagers.St.CARRIED] or not _in_view(w.sprite):
			continue
		var d := -1.0 if w.workplace == b or w.house == b else w.pos.distance_to(at) # (its own people first)
		if w.sprite.visible and w.state != Villagers.St.HOME:
			if d < seen_d and (d <= NEAR or w.pos.distance_to(vg.town.fire_pos) <= NEAR):
				seen = w
				seen_d = d
		elif not w.sprite.visible and d < inside_d:
			inside = w
			inside_d = d
	var hold := RoadHome.BARK_HOLD + RoadHome.BARK_PER_CHAR * line.length()
	if seen:
		barks.say(seen, line)
		return talk.shouting()
	var sp := level.map.spearmen()
	for i in sp.count():
		var m := sp.man(i)
		if m.health > 0.0 and m.sprite and m.sprite.visible and m.pos.distance_to(at) < NEAR and _in_view(m.sprite):
			talk.bark(_soldier(m), line, hold)
			return true
	if inside:
		talk.bark(_voice(inside), line, hold)
		return true
	return false


## A soldier as a bark's speaker.
func _soldier(m: Spearmen.Spearman) -> RecruitComplaints.Speaker:
	var s: RecruitComplaints.Speaker = _soldiers.get(m)
	if s == null or not is_instance_valid(s):
		s = RecruitComplaints.Speaker.new()
		s.name = "Calls" + m.name.replace(" ", "")
		s.process_priority = -10 # (where the figure is before the bubble is placed)
		s.set_meta("voice", 0.85 + float(absi(m.name.hash()) % 15) / 100.0)
		level.add_child(s)
		_soldiers[m] = s
	s.figure = m.sprite
	return s


## `w`, indoors, calling out: from where their figure went in, with its face.
func _voice(w: Villagers.Worker) -> RecruitComplaints.Speaker:
	if _indoors == null or not is_instance_valid(_indoors):
		_door = Sprite3D.new() # (no picture: nothing shows but the bubble)
		_door.name = "IndoorsDoor"
		level.add_child(_door)
		_indoors = RecruitComplaints.Speaker.new()
		_indoors.name = "IndoorsCall"
		_indoors.process_priority = -10
		level.add_child(_indoors)
	_indoors.figure = _door
	_door.global_position = w.sprite.global_position
	_door.visible = true
	_indoors.set_meta("portrait", LevelTalk.cut_portrait(w.sprite))
	_indoors.set_meta("voice", 0.95 + float(absi(w.name.hash()) % 20) / 100.0)
	return _indoors


## Speaker s's bark is up.
func _calling(s: Node3D) -> bool:
	var talk := (level.get_node("ShortageBarks") as ShortageBarks)._talk() if level.has_node("ShortageBarks") else null
	return talk != null and talk.shouting() and talk.shouter() == s


## The figure is within the camera's image, clear of its edges.
func _in_view(fig: Sprite3D) -> bool:
	var cam := level.rig.camera if level.rig else null
	if cam == null or cam.is_position_behind(fig.global_position):
		return false
	var r := cam.get_viewport().get_visible_rect()
	var inner := r.grow_individual(-r.size.x * EDGE_X, -r.size.y * EDGE_TOP, -r.size.x * EDGE_X, -r.size.y * EDGE_BOTTOM)
	return inner.has_point(cam.unproject_position(fig.global_position))
