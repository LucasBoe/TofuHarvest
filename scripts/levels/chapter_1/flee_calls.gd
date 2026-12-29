extends Node
## Villagers under attack scream for help (the user, 2026-12-27: "can we let
## her scream for help?") as they run home (Villagers.flee_home): FIRST at once,
## then another line every AGAIN s while they run, in a bark (LevelTalk.bark).
## So does one of a story's people lying fallen, every AGAIN_DOWN s until
## somebody is on their way. Only in view, never over a talk or another shout;
## of several, the one who has waited longest calls.
## Made by Chapter1._trainers, every map with a village.

const FIRST := "Help!"
const LINES := ["Help me!", "Somebody, please!", "It's after me!", "Get it off me!"]
const LYING := ["Help me!", "Somebody, please!", "I can't get up!", "Is anyone there?"]
## Between two cries of one of them (s).
const AGAIN := 5.0
const AGAIN_DOWN := 14.0
const EVERY := 0.25

var level: Chapter1
## Those crying: Worker -> {wait (s to the next cry), said, last}.
var _down := {}
var _tick := 0.0
var _rng := RandomNumberGenerator.new()


func setup(p_level: Chapter1) -> void:
	level = p_level


func _process(delta: float) -> void:
	_tick += delta
	if _tick < EVERY or level == null or level.map == null:
		return
	var dt := _tick
	_tick = 0.0
	var lying := {}
	for t in level.map.settlements:
		var vg := t.villagers
		if vg == null:
			continue
		for i in vg.villager_count():
			if vg.is_fleeing(i) or vg.is_down(i) and not vg.help_coming(i):
				lying[vg.worker(i)] = true
	for w: Object in _down.keys():
		if not lying.has(w):
			_down.erase(w)
	var due: Villagers.Worker = null
	for w: Villagers.Worker in lying:
		var s: Dictionary = _down.get_or_add(w, {"wait": 0.0, "said": 0, "last": ""})
		s.wait = float(s.wait) - dt
		if float(s.wait) <= 0.0 and (due == null or float(s.wait) < float(_down[due].wait)) and _in_view(w):
			due = w
	if due != null:
		_cry(due, _down[due])


func _cry(w: Villagers.Worker, s: Dictionary) -> void:
	var barks := _barks()
	var talk := barks._talk() if barks else null
	if talk == null or talk.busy() or talk.shouting():
		return
	var down := w.state == Villagers.St.DOWN
	var pick := (LYING if down else LINES).filter(func(l: String) -> bool: return l != s.last)
	var line: String = FIRST if int(s.said) == 0 else pick[_rng.randi() % pick.size()]
	# (Their face as they stand, not cut from the figure lying down.)
	barks._speaker(w).set_meta("portrait", _face.bind(w))
	barks.say(w, line)
	if talk.shouting():
		s.said = int(s.said) + 1
		s.last = line
		s.wait = AGAIN_DOWN if down else AGAIN


static func _face(w: Villagers.Worker) -> Texture2D:
	var up := Sprite3D.new()
	up.texture = w.sprite.texture
	up.hframes = w.sprite.hframes
	up.vframes = w.sprite.vframes
	var out := LevelTalk.cut_portrait(up)
	up.free()
	return out


func _in_view(w: Villagers.Worker) -> bool:
	var barks := _barks()
	return barks != null and w.sprite.visible and barks._helper()._in_view(w.sprite)


func _barks() -> ShortageBarks:
	return level.get_node_or_null("ShortageBarks") as ShortageBarks
