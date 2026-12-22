extends Node
## Folk say it when the village's last carpenter is gone (the user,
## 2026-12-21: building stopped for days on Splintered Bog and nothing said
## why): once each time, in a bark (LevelTalk.bark, held as the shortage
## barks are) by one of that settlement's folk in view - saved until someone
## is, dropped if a carpenter is back first (an apprentice made master, a
## recruit). No wandering master comes any more (the user: "I don't think it
## makes sense to spawn a new carpenter out of nowhere at all"), so it may be
## for good: the line says so, not how to get one. Nothing is said when one
## comes. The sites say "No carpenter left" meanwhile (SiteLabels.status).
## A settlement that never had a carpenter says nothing (Chapter I before
## Bram). A carpenter making arms (bowyer) still counts: nobody is gone.
## Made by Chapter1._trainers, every map with a village.

const LOST := "Our last carpenter's gone."
const EVERY := 0.5
## The share of the view kept clear round its edges (as RecruitComplaints).
const EDGE_X := 0.08
const EDGE_TOP := 0.2
const EDGE_BOTTOM := 0.1

var level: Chapter1
## Per settlement id: {count (carpenters last seen), due (the call to
## make: LOST or "")}.
var _towns := {}
var _tick := 0.0


func setup(p_level: Chapter1) -> void:
	level = p_level


func _process(delta: float) -> void:
	_tick += delta
	if _tick < EVERY or level == null or level.map == null:
		return
	_tick = 0.0
	for t in level.map.settlements:
		if t.villagers != null:
			_look(t)


func _look(t: Settlement) -> void:
	var vg := t.villagers
	var n := vg.carpenter_count() + vg.bowyer_count()
	var s: Dictionary = _towns.get_or_add(t.id, {"count": n, "due": ""})
	if n > 0:
		s.due = "" # (back before it was said: nothing to say)
	elif int(s.count) > 0:
		s.due = LOST
	s.count = n
	if s.due != "" and _say(t, s.due):
		s.due = ""


## One of t's folk says `what`; false: nobody could now.
func _say(t: Settlement, what: String) -> bool:
	var barks := level.get_node_or_null("ShortageBarks") as ShortageBarks
	var talk := barks._talk() if barks else null
	if talk == null or talk.busy() or talk.shouting():
		return false
	var vg := t.villagers
	var by: Villagers.Worker = null
	for i in vg.villager_count():
		var w := vg.worker(i)
		if w == null or w.sprite == null or not w.sprite.visible \
				or w.state in [Villagers.St.DOWN, Villagers.St.CARRIED, Villagers.St.HOME] \
				or not _in_view(w.sprite):
			continue
		by = w
		break
	if by == null:
		return false
	barks.say(by, what)
	return talk.shouting()


## The figure is within the camera's image, clear of its edges.
func _in_view(fig: Sprite3D) -> bool:
	var cam := level.rig.camera if level.rig else null
	if cam == null or cam.is_position_behind(fig.global_position):
		return false
	var r := cam.get_viewport().get_visible_rect()
	var inner := r.grow_individual(-r.size.x * EDGE_X, -r.size.y * EDGE_TOP, -r.size.x * EDGE_X, -r.size.y * EDGE_BOTTOM)
	return inner.has_point(cam.unproject_position(fig.global_position))
