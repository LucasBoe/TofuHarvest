class_name TrainMen
extends Node
## Chapter I (RoadHome): "They're still near" - the war band's first quest.
## Once the smiths' tools are home (Smiths.Stage.HOME), Harl and Odo have a
## word with the lord in the village (called over for it if they aren't by
## him): Ulf was right, they'll come - a training camp, Odo teaching there
## (Harl has a bow: no spearman to learn from). The quest's goal (StoryHud.goal "train"): a training camp
## standing, a spearman at it to teach (any spearman: the camp's trainer,
## Villagers.drill_rate, set by the war band's trainers; until those exist,
## one standing by it), FIRST spearmen trained there. Its hint is
## its own (owner OWNER). From the word on, newcomers move into free beds
## again (Villagers.arrivals: people group up in grim times - spare hands
## to train). Once they stand the goal goes, with a note, and first_men() is
## true: the smiths' second raid follows (SmithsFlee).

const OWNER := "train"
const GOAL := "Train men for a war band"
const CAMP_STEP := "A training camp"
const TRAINER_STEP := "A veteran spearman at the camp, to teach"
const MEN_STEP := "Spearmen trained %d/%d"
## Spearmen trained before the goal is met.
const FIRST := 3
const CAMP_HINT := "[LMB] A soldier [SEP] [KEY:B] Training camp [SEP] [LMB] a free peg"
const TRAINER_HINT := "[LMB] Odo, a veteran [SEP] [RMB] The training camp: he teaches there"
const QUEUE_HINT := "[LMB] The training camp: queue spearmen"
## Queued, but training waits (Villagers.training_info waiting).
const NOBODY_HINT := "Nobody is free to train: build huts for newcomers, or stop a workplace"
## ...while a hut laid out waits on reed, none in store and no Reedcamp.
const REED_HINT := "The hut needs reed: [LMB] the carpenter [SEP] [KEY:B] Reedcamp [SEP] [LMB] a peg by the water"
const WOOD_HINT := "A spear takes %d wood: the store is empty"
const DONE_NOTE := "The first spearmen stand"
## A trainer this near the camp counts (until the war band's trainers set
## Villagers.drill_rate) (m).
const TRAINER_NEAR := 4.0
const EVERY := 0.25

var story: RoadHome
var _done := false


func setup(p_story: RoadHome) -> void:
	story = p_story


## The first spearmen stand (the goal met).
func first_men() -> bool:
	return _done


## The quest (a coroutine of its own: RoadHome starts it and goes on).
func run() -> void:
	while story.smiths == null or story.smiths.stage != Smiths.Stage.HOME:
		await get_tree().create_timer(EVERY, false).timeout
	await _word()
	while not _done:
		_show()
		await get_tree().create_timer(EVERY, false).timeout


## Harl and Odo's word: in the village, no other talk on - called over for
## it if they aren't by the lord (sent home, at their posts), sent back
## after; with both gone the goal comes alone.
func _word() -> void:
	while not (story.in_village() and not story.talk.busy()):
		await get_tree().create_timer(EVERY, false).timeout
	await story.talk.take_floor()
	var sp := story.map.spearmen()
	var called: Array[int] = []
	if not story.smiths.guards_near():
		called = story._men()
		await sp.come_over(called, story.level.player)
	var smiths := story.smiths
	await smiths.guard_line(0, "Ulf was right, my lord.")
	await smiths.guard_line(1, "They'll come for us too.")
	await smiths.guard_line(0, "Our training camp needs men." if _has_camp() else "We need a training camp.")
	await smiths.guard_line(1, "I'll teach there.")
	await smiths.guard_line(0, "Each man cuts his own spear.")
	await smiths.guard_line(1, "And word spreads. Folk will come.")
	story.talk.end()
	for i in called:
		sp.send_back(i)
	# Grim times: people group up - newcomers take free beds again.
	story.map.villagers().arrivals = true


## A training camp stands already, or is being built.
func _has_camp() -> bool:
	return story.map.village().buildings.any(func(b: PlacedBuilding) -> bool: return b.def_id == "training_camp")


## The goal and its steps, and the hint.
func _show() -> void:
	var vg := story.map.villagers()
	var camp: PlacedBuilding = null
	var site := false
	for b: PlacedBuilding in story.map.village().buildings:
		if b.def_id != "training_camp":
			continue
		if story.level.construction.site_info(b).is_empty():
			if camp == null or _trainer_at(b):
				camp = b
		else:
			site = true
	var trainer := camp != null and _trainer_at(camp)
	var men := 0
	var queued := 0
	for b: PlacedBuilding in vg.train_orders:
		men += int(vg.train_orders[b].get("trained", 0))
		queued += int(vg.train_orders[b].get("queued", 0))
	if men >= FIRST:
		_done = true
		story.hud.goal_done(OWNER) # (flashes, ticks, chimes, goes)
		story.hud.hint("", OWNER)
		story.hud.note(DONE_NOTE)
		return
	story.goal(OWNER, GOAL, [
		[CAMP_STEP, camp != null],
		[TRAINER_STEP, trainer],
		[MEN_STEP % [men, FIRST], false],
	])
	var text := ""
	if story.talk.busy():
		text = ""
	elif camp == null:
		text = "" if site else CAMP_HINT
	elif not trainer:
		text = TRAINER_HINT
	elif queued == 0:
		text = QUEUE_HINT
	else:
		match String(vg.training_info(camp).waiting):
			"villager":
				text = REED_HINT if _hut_wants_reed() else NOBODY_HINT
			"wood":
				text = WOOD_HINT % int(Villagers.SPEAR_COST.wood)
			"trainer":
				text = TRAINER_HINT
	if story.hud.hint_of(OWNER) != text:
		story.hud.hint(text, OWNER)


## A hut laid out waits on reed, with none in store and no Reedcamp built or
## laid out (newcomers need its beds; a hut is wood and reed).
func _hut_wants_reed() -> bool:
	if story.map.economy.amount("reed") > 0:
		return false
	var c := story.level.construction
	var wants := false
	for b: PlacedBuilding in c.sites():
		if b.def_id == "reedcamp":
			return false
		if b.def_id == "hut" and (c.site_info(b).get("todo", []) as Array).has("reed"):
			wants = true
	if not wants:
		return false
	for b: PlacedBuilding in story.map.village().buildings:
		if b.def_id == "reedcamp":
			return false
	return true


## Harl or Odo trains at `camp`: the war band's trainers (drill_rate), else
## one of them standing by it.
func _trainer_at(camp: PlacedBuilding) -> bool:
	var vg := story.map.villagers()
	if vg.drill_rate.is_valid():
		return float(vg.drill_rate.call(camp)) > 0.0
	if not is_instance_valid(camp.node):
		return false
	var at := Vector2(camp.node.position.x, camp.node.position.z)
	var sp := story.map.spearmen()
	for i in sp.count():
		var s := sp.man(i)
		if s and s.pos.distance_to(at) < TRAINER_NEAR:
			return true
	return false
