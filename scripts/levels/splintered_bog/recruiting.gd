extends Node
## Asking people along to another village (the user, 2026-12-22: "Recruiting
## should be a dialogue you can have with everyone. As soon as there is a new
## village you can pick up to 6 people via regular inteaction dialogue. Normal
## villagers and carpenters and other specialists"). With a second village
## his, a right click on any villager with the lord selected: he goes over
## and asks; those who come follow him, PARTY at most at a time (our reading
## of "up to 6"), and live in the village they were asked to as soon as they
## are there. A right click on one following: they can be sent home.
## The only master of a craft in their village says so, and comes if he
## insists. Made by opening.gd.

const PARTY := 6
const LESSON := "ask_along"
const TALK_NEAR := 2.6
const STAND := 1.7
## Following: behind him so far, side by side, at this pace (he rides).
const BEHIND := 2.2
const ROW := 1.0
const ASIDE := 0.7
const PACE := 2.4
const AGAIN := 1.2
## This near the village's fire (or its middle) they stay.
const ARRIVE := 9.0
const HINT_NEAR := 30.0
## The mason a story waits for is pointed out from this near until asked, every
## time (the user, 2026-12-23: "I had a hard time finding the mason in the
## swamp village"); indoors, the house is.
const MASON := "mason"
const MASON_NEAR := 45.0
const COMING := ["Right behind you, my lord.", "I'll get my things.", "Lead on, my lord."]
const HOME := "Back to work, then."
const BARK := 2.4

var story: Node # (opening.gd)
var level: Chapter1
var map: Land
## Which villager the hint should point at first (quarry_steps.gd: wanted).
var wanted: Callable

var _party := {} # Worker -> Settlement they go to
var _sent := {} # Worker -> where they were last sent
var _asked: Villagers.Worker # (he is on his way to them)
var _goal := Vector2.INF
var _orders := -1
var _talking := false
var _teaching := false
var _pointed: Villagers.Worker
var _tick := 0.0


func setup(p_story: Node) -> void:
	story = p_story
	level = story.level
	map = story.map
	var controls := level.world_input as MapControls
	if controls:
		controls.story_lead = lead


static func arrive_at(t: Settlement) -> Vector2:
	return t.fire_pos if t.fire_pos.is_finite() else t.center


func _town_of(w: Villagers.Worker) -> Settlement:
	for t: Settlement in map.settlements:
		if t.villagers == w.folk:
			return t
	return null


## Whether he can talk to `w` about coming along now.
func _can_ask(w: Villagers.Worker) -> bool:
	if w == null or map.settlements.size() < 2 or w.folk == null or not w.folk.has_worker(w) or _town_of(w) == null:
		return false
	if w.state in [Villagers.St.DOWN, Villagers.St.CARRIED]:
		return false # (carried home first, a follower too)
	if _party.has(w):
		return true
	return w.sprite.visible and w.job != Villagers.Job.TRAINEE and w.cart == null and w.helm == null \
		and w.state not in [Villagers.St.DOWN, Villagers.St.CARRIED, Villagers.St.FETCH, Villagers.St.BRING,
			Villagers.St.TO_STORY, Villagers.St.STORY]


## The right click (MapControls.story_lead); `do` false: only whether it
## would do anything.
func lead(w: Villagers.Worker, do: bool) -> bool:
	if not _can_ask(w) or _talking:
		return false
	if do:
		_asked = w
		_go_to(w)
	return true


func _go_to(w: Villagers.Worker) -> void:
	var off: Vector2 = story._me() - w.pos
	if off.length() > TALK_NEAR:
		_goal = w.pos
		level.player.walk_to(map.player_paths.walkable_position(w.pos + off.normalized() * STAND))
	_orders = level.player.walk_orders


func _process(delta: float) -> void:
	if story == null or map == null:
		return
	_approach()
	_tick -= delta
	if _tick > 0.0:
		return
	_tick = 0.25
	_follow()
	if _point_out():
		_release_hint()
	else:
		_hint()


## On his way to the one he asks: after them as they walk; off if he is sent
## elsewhere or they can't talk any more.
func _approach() -> void:
	if _asked == null or _talking:
		return
	if not _can_ask(_asked) or level.player.walk_orders != _orders:
		_asked = null
		return
	if _asked.pos.distance_to(story._me()) <= TALK_NEAR:
		var w := _asked
		_asked = null
		if not story.talk.busy() and not level.in_cutscene:
			_talk(w)
	elif _asked.pos.distance_to(_goal) > TALK_NEAR or not level.player.is_moving():
		_go_to(_asked)


func _talk(w: Villagers.Worker) -> void:
	_talking = true
	var vg := w.folk
	var talk: LevelTalk = story.talk
	var who: RoadHome.Voice = story._voice(w.name, 1.05, Color("4a3a24"))
	who.figure = w.sprite
	vg.story_send(vg._workers.find(w), w.pos, story._me(), true, false)
	var bark := ""
	if _party.has(w):
		if await talk.ask(who, "Still with you, my lord.", ["Stay close.", "Go back home."]) == 1:
			_party.erase(w)
			_sent.erase(w)
			bark = HOME
	elif _party.size() >= PARTY:
		await talk.say(who, "%d follow you already, my lord." % PARTY)
	else:
		var to: Array[Settlement] = []
		var answers := PackedStringArray()
		for t: Settlement in map.settlements:
			if t.villagers != vg:
				to.append(t)
				answers.append("Come to the %s with me." % t.title)
		answers.append("Carry on.")
		var i := await talk.ask(who, _greeting(w), answers)
		if i < to.size() and vg.has_worker(w):
			_party[w] = to[i]
			bark = COMING[absi(w.name.hash()) % COMING.size()]
			ClickGuide.learn(LESSON)
			_release_hint()
	talk.end()
	if vg.has_worker(w):
		if _party.has(w):
			w.story_line = _line(_party[w])
		else:
			vg.story_release(vg._workers.find(w))
	_talking = false
	if bark != "" and is_instance_valid(who) and story._there(who):
		talk.bark(who, bark, BARK)
		await get_tree().create_timer(BARK + 0.6, false).timeout
	if is_instance_valid(who):
		who.queue_free()


func _greeting(w: Villagers.Worker) -> String:
	if w.craft != "" and w.rank == Villagers.RANK_MASTER \
			and int(w.folk.craft_counts().get(w.craft, {}).get("masters", 0)) <= 1:
		return "My lord? I'm the only %s here." % Buildings.craft_name(w.craft).to_lower()
	return "My lord?"


func _line(t: Settlement) -> String:
	return "Coming along to the %s." % t.title


## Those with him: after him; in their new village they stay.
func _follow() -> void:
	var me: Vector2 = story._me()
	var k := 0
	for w: Villagers.Worker in _party.keys():
		var vg := w.folk
		if vg == null or not vg.has_worker(w):
			_party.erase(w)
			_sent.erase(w)
			continue
		if w.state in [Villagers.St.DOWN, Villagers.St.CARRIED]:
			_party.erase(w) # (home to rest; well again they'd set out alone: he asks anew)
			_sent.erase(w)
			w.story_line = ""
			continue
		var t: Settlement = _party[w]
		if w.pos.distance_to(arrive_at(t)) < ARRIVE:
			_party.erase(w)
			_sent.erase(w)
			w.folk.move_to(w, t.villagers)
			continue
		k += 1
		if _talking:
			continue
		var back := w.pos - me
		back = back.normalized() if back.length() > 0.1 else Vector2.DOWN
		var to := map.player_paths.walkable_position(me + back * (BEHIND + ROW * ((k - 1) / 2)) \
			+ back.orthogonal() * (ASIDE if k % 2 == 0 else -ASIDE))
		if w.pos.distance_to(me) < BEHIND + ROW * 2.0 + 0.6 and w.state == Villagers.St.STORY:
			continue
		if _sent.has(w) and to.distance_to(_sent[w]) < AGAIN and w.state == Villagers.St.TO_STORY:
			continue
		if vg.story_send(vg._workers.find(w), to, me, false, false):
			w.story_pace = PACE
			w.story_line = _line(t)
			_sent[w] = to


## The wanted mason near by: the click on them, with the guide's pulse and
## arrow while it is free, else the words alone. True while it shows.
func _point_out() -> bool:
	var guide: ClickGuide = story.guide
	var prompts: WorldPrompts = story.prompts
	var w := _mason()
	if w == null:
		guide.release(MASON)
		if prompts.has(MASON):
			prompts.remove(MASON)
		return false
	var out := w.sprite.visible
	var target: Node3D = w.sprite if out else w.house.node
	var text := "[RMB] Ask the mason along" if out else "The mason is in here"
	var lift := 1.9 if out else 2.6
	if guide.lesson == LESSON:
		_release_hint()
	if not (story.hunt and story.hunt.wants_guide) and guide.take(MASON):
		if prompts.has(MASON):
			prompts.remove(MASON)
		guide.point(text, target, lift)
	else:
		guide.release(MASON)
		prompts.put(MASON, text, target, lift)
	return true


func _mason() -> Villagers.Worker:
	if _talking or not wanted.is_valid():
		return null
	for t: Settlement in map.settlements:
		for i in t.villagers.villager_count():
			var w := t.villagers.worker(i)
			if w.craft == "mason" and wanted.call(w) and not _party.has(w) and w != _asked \
					and w.pos.distance_to(story._me()) < MASON_NEAR \
					and (_can_ask(w) or not w.sprite.visible and w.house and is_instance_valid(w.house.node)):
				return w
	return null


## The click shown once, on someone near: the one a story wants first.
func _hint() -> void:
	if map.settlements.size() < 2 or ClickGuide.learned(LESSON) or not level.player.selected or _talking \
			or (story.hunt and story.hunt.wants_guide):
		_release_hint()
		return
	var me: Vector2 = story._me()
	var best: Villagers.Worker = null
	var best_d := INF
	for t: Settlement in map.settlements:
		for i in t.villagers.villager_count():
			var w := t.villagers.worker(i)
			var d := w.pos.distance_to(me)
			if d > HINT_NEAR or not _can_ask(w):
				continue
			if wanted.is_valid() and wanted.call(w):
				d -= HINT_NEAR
			if w == _pointed:
				d -= 4.0 # (not hopping from one to the next)
			if d < best_d:
				best = w
				best_d = d
	if best == null:
		_release_hint()
		return
	if not _teaching:
		if not story.guide.take(LESSON):
			return
		_teaching = true
	if best != _pointed:
		_pointed = best
		story.guide.point("[RMB] Ask along to another village", best.sprite, 1.9)


func _release_hint() -> void:
	if _teaching:
		_teaching = false
		_pointed = null
		story.guide.release(LESSON)
