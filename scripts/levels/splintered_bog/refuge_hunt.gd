extends Node
## The Refuge's own story (the user, 2026-12-22: "depending on if you
## encountered the beast in the swamp yet they tell you about it / the quest
## goal becomes to defeat it / the refuge has a smith so you can craft axes
## and let Neskon train axe people"). Once the Refuge is the lord's, its smith
## - Neskon's father (our idea) - comes to him and tells of the Mireworm: news
## to a lord who never met it, else as to one who did; if it is dead already
## he thanks him and there is no hunt. Then the goal: the beast, by whatever
## men; AXES axemen taught by Neskon (a veteran) are optional (the user,
## 2026-12-22: "make tge beast quest simpler! Battle Axe guys are optional.").
## Made by opening.gd.

const KEY := "refuge_hunt"
const TITLE := "The beast in the mire"
const FATHER := "Osmund"
const NESKON := 2 # (opening.gd's _men)
## So many axes and axemen the goal asks for.
const AXES := 6
const COME := 3.2 # (he stands this near before he speaks)
const CALL := 45.0
const NESKON_NEAR := 16.0
const UNMET := ["Nobody crosses the mire any more.", "A worm lives in it. As big as a hall.",
	"First bubbles in the mud, then it screams!"]
const MET := ["You came through the mire? You saw it?", "Few come back from that worm."]
const MET_ROAD := ["You have seen it, then. The worm.", "Few come back from it."]
const TRAPPED := ["Worm to the south, horns to the north.", "We're trapped here."]
const SMITH := ["Bring shields. They stop its bite.", "Axes would help. I can help forge them."]
const SLAIN := ["The worm is dead? By your hand?", "Then the mire is open again.", "I'm the smith here. My forge is yours."]
## The clicks shown once, in this order.
const LESSONS := ["forge_axes", "axe_trainer", "axemen"]

var story: Node # (opening.gd)
var level: Chapter1
var map: Land
var _worms: Node
var _father: Villagers.Worker
var _told := false
var _talking := false
var _done := false
var _made := 0
var _last := {} # Settlement -> battle-axes in its store
var _teaching := ""
## A click of its own to show: the others leave the pointer to it (recruiting.gd,
## opening.gd _teach).
var wants_guide := false
var _tick := 0.0


func setup(p_story: Node) -> void:
	story = p_story
	level = story.level
	map = story.map
	_worms = map.get_node_or_null("Mireworms")


func _process(delta: float) -> void:
	if story == null or _done or _worms == null:
		return
	_tick -= delta
	if _tick > 0.0:
		return
	_tick = 0.25
	var t: Settlement = story._town("Swamp Village")
	if t == null:
		return
	if _father == null:
		_find_father(t)
	if _told:
		_show(t)
	elif not _talking:
		_come(t)


func _find_father(t: Settlement) -> void:
	for i in t.villagers.villager_count():
		var w := t.villagers.worker(i)
		if w.craft == "smith":
			_father = w
			w.name = FATHER
			return


## The smith walks up to him; near enough, he talks.
func _come(t: Settlement) -> void:
	var talk: LevelTalk = story.talk
	var me: Vector2 = story._me()
	var vg := t.villagers
	var w := _father if _father != null and vg.has_worker(_father) else null
	if w != null and (w.pos.distance_to(me) > CALL or _alarm()):
		if w.state in [Villagers.St.TO_STORY, Villagers.St.STORY]:
			vg.story_release(vg._workers.find(w))
		return
	if talk.busy() or level.in_cutscene or _alarm():
		return
	if w == null: # (dead or gone: whoever is near)
		var other: RoadHome.Voice = story._villager_near(t)
		if other != null:
			_tell(other, null)
	elif w.pos.distance_to(me) <= COME:
		vg.story_send(vg._workers.find(w), w.pos, me, true, false)
		var v: RoadHome.Voice = story._voice(FATHER, 0.85, Color("4a3a24"))
		v.figure = w.sprite
		_tell(v, w)
	else:
		var to := map.player_paths.walkable_position(me + (w.pos - me).normalized() * COME * 0.6)
		if vg.story_send(vg._workers.find(w), to, me, false, false):
			w.story_line = "Off to meet the lord."
			w.story_pace = 1.4


func _tell(who: RoadHome.Voice, father: Villagers.Worker) -> void:
	_talking = true
	var talk: LevelTalk = story.talk
	var slain: bool = _worms.slain
	var son: RoadHome.Voice = story._men[NESKON]
	var here: bool = story._there(son) and son.sprite().global_position.distance_to(level.player.global_position) < NESKON_NEAR
	if father != null:
		if here:
			await talk.say(son, "Father!")
			await talk.say(who, "Neskon! You live!")
		else:
			await talk.say(who, "I am Osmund, father of Neskon!")
	var met: Array = MET if _worms.met_lord else MET_ROAD
	for line: String in SLAIN if slain else (met if _worms.met else UNMET) + TRAPPED:
		if story._there(who):
			await talk.say(who, line)
	if not slain:
		await talk.say(level.player, "Then we kill it.")
		if father != null:
			for line: String in SMITH:
				if story._there(who):
					await talk.say(who, line)
			if here and story._there(son):
				await talk.say(son, "And I'll teach your men to swing them.")
			elif story._there(who):
				await talk.say(who, "My son can teach your men to swing them.")
	talk.end()
	if is_instance_valid(who):
		who.queue_free()
	if father != null and father.folk != null and father.folk.has_worker(father):
		father.folk.story_release(father.folk._workers.find(father))
	_told = true
	_talking = false
	_done = slain


func _alarm() -> bool:
	var shelter := level.find_child("RaidShelter", true, false)
	return shelter != null and bool(shelter.get("alarm"))


## Axes made since, wherever: what comes into a store.
func _count_axes() -> void:
	for t: Settlement in map.settlements:
		var now := t.economy.amount("battle_axes")
		_made += maxi(now - int(_last.get(t, 0)), 0)
		_last[t] = now


## His axemen but Neskon, and those who learn it now.
func _axemen() -> int:
	var sp := map.spearmen()
	var n := 0
	for i in sp.count():
		var s := sp.man(i)
		if s.arm == "axe" and not sp.not_ours.has(s) and s != story._men[NESKON].man:
			n += 1
	return n


var _most := {} # step -> the most of it there ever was (done stays done)


func _reached(step: String, n: int) -> int:
	_most[step] = maxi(int(_most.get(step, 0)), n)
	return mini(_most[step], AXES)


func _show(t: Settlement) -> void:
	if _worms.slain:
		_done = true
		_release()
		story.hud.goal(KEY, TITLE, [["Defeat the beast", true]])
		story.hud.goal_done(KEY)
		return
	_count_axes()
	var men := _reached("men", _axemen())
	var axes := maxi(_reached("axes", _made), men)
	var camps: Array = story._camp(t)
	story.hud.goal(KEY, TITLE, [
		["Defeat the beast", false],
		["Let Neskon train axemen %d/%d (optional)" % [men, AXES], men >= AXES]])
	_teach(t, camps, axes, men)


## The clicks, each the first time: the forge made a weapon smithy, Neskon sent
## to the camp, the first axeman taken on.
func _teach(t: Settlement, camps: Array, axes: int, men: int) -> void:
	var guide: ClickGuide = story.guide
	var vg := t.villagers
	var forges := t.buildings().filter(func(b: PlacedBuilding) -> bool: return b.def_id == "forge")
	if forges.any(func(b: PlacedBuilding) -> bool: return b.upgrade != "" or not t.construction.upgrade_info(b).is_empty()):
		ClickGuide.learn("forge_axes")
	var taught := not (story._camp(t, "axe") as Array).is_empty()
	if taught:
		ClickGuide.learn("axe_trainer")
	if camps.any(func(b: PlacedBuilding) -> bool:
			var i := vg.training_info(b, "axe")
			return int(i.queued) + int(i.trained) > 0):
		ClickGuide.learn("axemen")
	var teacher: int = story._teacher_near(camps[0], "axe") if not camps.is_empty() else -1
	var ready := {"forge_axes": forges.any(vg.can_upgrade) and vg.has_workshop() and axes < AXES, "axe_trainer": teacher >= 0 and men < AXES,
		"axemen": taught and t.economy.amount("battle_axes") > 0 and men < AXES}
	var key := ""
	for k: String in LESSONS:
		if ready[k] and not ClickGuide.learned(k):
			key = k
			break
	if story._me().distance_to(t.center) > CALL: # (not from afar)
		key = ""
	wants_guide = key != ""
	if _teaching != "" and _teaching != key:
		_release()
		wants_guide = key != ""
	if key == "" or not guide.take(key):
		return
	_teaching = key
	var details := level.ui.get_node_or_null("BuildingDetails") as BuildingDetails
	var shown: PlacedBuilding = details.shown_building() if details else null
	match key:
		"forge_axes":
			if shown in forges and details.action_rect("upgrade").has_area():
				guide.point_ui("[LMB] Weapon smithy", func() -> Rect2: return details.action_rect("upgrade"))
			else:
				guide.point("[LMB] The forge", forges[0].node, 1.5)
		"axe_trainer":
			var sp := map.spearmen()
			if sp.selected() >= 0 and story._teacher(sp.man(sp.selected()), "axe"):
				guide.point("[RMB] Train recruits here", camps[0].node, 1.5)
			else:
				guide.point("[LMB] Select %s" % sp.man(teacher).name, sp.man(teacher).sprite, 1.9)
		"axemen":
			if shown in camps and details.train_rect("axe").has_area():
				guide.point_ui("[LMB] Train axeman", func() -> Rect2: return details.train_rect("axe"))
			else:
				guide.point("[LMB] The training camp", camps[0].node, 1.5)


func _release() -> void:
	wants_guide = false
	if _teaching != "":
		story.guide.release(_teaching)
		_teaching = ""
