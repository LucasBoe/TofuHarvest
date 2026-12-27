class_name SmithsFlee
extends Node
## Chapter I (RoadHome): the smiths' second raid, their forge and the scout
## (docs/chapter_1_second_half.md, "The story (decided)",
## beats 6 and 7; the lines: docs/chapter_1_transcript.md).
##
##   1. The night after the first spearmen stand (TrainMen.first_men), the
##      smiths walk in to the village's fire from their side, wounded and
##      with nothing: the outlaws struck them again. Over the bridge if it
##      was rebuilt (Smiths.crossing INF) - all of them, and Ulf thanks the
##      lord for it; else round by the river's head, and some of their folk
##      (FLED) ran to the reed folk instead (none if there is no hamlet).
##      Their place across the river stands empty from then on, its forge
##      cold. Ulf has a word with the lord once he is in the village (a "!"
##      over him meanwhile, as RoadHome._meet); Hedda takes them in, and they
##      join the village (Villagers.join_all: Ulf a master smith - the
##      village's one - Wido and the rest Folk, each as hurt as they came,
##      JOINS).
##   2. No bridge: a quest of its own (goal KIN_KEY) - ride to the reed
##      hamlet and ask them home. They come only once the village has free
##      beds for them all (Villagers.free_beds; that many kept from newcomers
##      meanwhile: Villagers.beds_kept), follow the lord home on foot and
##      join at the fire.
##   3. The forge (goal FORGE_KEY): the morning after they came Ulf asks for
##      one. A Bog Pit for mud (the forge takes 10, the village starts with
##      8; none while the store has the mud: then the pit comes after the
##      forge, for the ore), the forge itself (the bar's buttons for both framed in gold:
##      BuildBar.highlight); then the pit switched to bog ore (its panel's
##      choice: a click lesson the first time, ORE_LESSON) and the first tool
##      forged. Ulf shouts as the forge burns and again at the first tool:
##      the tool shortage is over.
##   4. The scout: once the forge burns (or SCOUT_DAYS days after they came),
##      Wido has a word by day: he followed the outlaws to their camp, the old
##      fort in the swamp past the smiths' place, its fires burning all
##      night. The view goes over to its smoke trail, labelled (CAMP_KEY,
##      until the camp falls quiet); camp_known: the attack (Assault) begins.
## The beats wait for one another through LevelTalk.take_floor; the quests'
## goals, hints and the bar's gold frames are each their own (owner keys).

const EVERY := 0.25

## The smiths' folk beside Ulf and Wido (Smiths.MASTER, APPRENTICE), as
## Travellers.PEOPLE: Gerd, the charcoal burner; Alma, his wife; Rike, Ulf's
## daughter; Lenz, Gerd and Alma's boy.
const GERD := {"name": "Gerd", "craft": "", "look": [Color("4a4038"), Color("1e1814")], "voice": 0.86, "bubble": Color("2e2a24")}
const ALMA := {"name": "Alma", "craft": "", "look": [Color("7a4a3a"), Color("c09048")], "voice": 1.15, "bubble": Color("4a2a22")}
const RIKE := {"name": "Rike", "craft": "", "look": [Color("5a6a4a"), Color("3a2418")], "voice": 1.3, "bubble": Color("2a3a22")}
const LENZ := {"name": "Lenz", "craft": "", "look": [Color("8a6a4a"), Color("d8c890")], "voice": 1.45, "bubble": Color("4a3a22")}
## How each joins (Villagers.join_all: craft, rank, taught) and the share
## of their health they come with.
const JOINS := {
	"Ulf": {"craft": "smith", "health": 0.45},
	# (Ulf is the village's smith: Wido, his apprentice at their own place,
	# joins as Folk - not a learner at the forge, slowing Ulf down.)
	"Wido": {"health": 0.6},
	"Gerd": {"health": 0.35},
	"Alma": {"health": 0.55},
	"Rike": {"health": 0.7},
	"Lenz": {"health": 0.6},
}
## No bridge: these ran to the reed folk instead (the first speaks for them).
const FLED := ["Alma", "Rike", "Lenz"]

## The night they come: once it is this late (or before Monsters.HIDE_AT) -
## the next night after the first spearmen stand.
const ARRIVE_AT := 0.76
## Where they set out, on their way from their place to the fire: over the
## bridge, BEYOND m past it on their side; round, WALK_IN m of walking out.
## Each FILE m behind the one before, at SPEED m/s; after WALK_MAX s the
## last are there.
const BEYOND := 3.0
const WALK_IN := 40.0
const FILE := 1.4
const SPEED := 1.6
const WALK_MAX := 90.0
## At the fire: STAND m out on their side, STAND_TURN (rad) apart; they
## come in on the way's last IN_FROM m.
const STAND := 3.2
const STAND_TURN := 0.42
const IN_FROM := 6.0
## Harl's shout once Ulf is within SEEN of the lord, him in the village.
const SEEN := 22.0
## Name tags (and the shouts heard, not noted) this near the lord (m).
const LABEL_NEAR := 40.0
## Ulf walks up to the lord, to ASK_NEAR of him (at most ASK_WAIT s).
const ASK_NEAR := 1.8
const ASK_WAIT := 25.0

## The folk at the reed hamlet (KIN_KEY): KIN_OFF from its middle (inside
## its palisade), turned KIN_TURN (rad) off the way to the fire (Jon waited
## on that way, outside the gate), KIN_GAP apart. The lord talks within NEAR, has left beyond FAR. Leading them
## home: past LAG behind him, Harl says so; home within HOME_REACH of the
## fire.
const KIN_KEY := "kin"
const KIN_GOAL := "Bring %s home"
const KIN_RIDE := "Ride to the reed folk"
const KIN_BEDS := "Free beds %d/%d"
const KIN_LEAD := "Lead them home"
const KIN_HINT := "A hut has 6 beds: [LMB] anyone [SEP] [KEY:B] Hut [SEP] [LMB] a free peg"
const KIN_REED_HINT := "The hut needs reed: [LMB] the carpenter [SEP] [KEY:B] Reedcamp [SEP] [LMB] a peg by the water"
const KIN_WAIT_HINT := "[RMB] Wait for them: they follow on foot"
const KIN_OFF := 3.5
const KIN_TURN := -1.2
const KIN_GAP := 0.9
const NEAR := 3.2
const FAR := 7.0
const LAG := 24.0
const HOME_REACH := 7.0
## The edge arrow's way is worked out again once the lord moved this far.
const WAY_AGAIN := 6.0

## The forge (FORGE_KEY): Ulf's word the morning after they came (by day:
## RoadHome.errand_time), FORGE_GAP s after their talk at least.
const FORGE_KEY := "forge"
const FORGE_GOAL := "A forge for the smiths"
const PIT_STEP := "A Bog Pit, to dig mud"
## The pit's step once the forge stands without one (the mud was in store).
const PIT_ORE_STEP := "A Bog Pit by the red water"
const MUD_STEP := "Mud for the forge %d/%d"
const FORGE_STEP := "The forge"
const ORE_STEP := "The pit digs bog ore"
const TOOL_STEP := "A tool forged"
const PIT_HINT := "[LMB] The carpenter [SEP] [KEY:B] Bog Pit [SEP] [LMB] a peg in the swamp"
const PIT_ORE_HINT := "[LMB] The carpenter [SEP] [KEY:B] Bog Pit [SEP] [LMB] a peg by the red water"
const FORGE_HINT := "[LMB] The smith [SEP] [KEY:B] Forge [SEP] [LMB] a free peg"
const MUD_HINT := "[LMB] The Bog Pit · then: Mud"
const ORE_HINT := "[LMB] The Bog Pit · then: Bog ore"
const ORE_LESSON := "bog_ore"
const FORGE_GAP := 45.0
## Tools in the store once the shortage is clearly over (as many as the
## village started with; wear keeps the store low, one smith barely ahead
## of it): Ulf's word. Follows Economy.START (8 since the 2026-12-15 playtest).
const TOOLS_PLENTY: int = Economy.START[ToolWear.RES]
const PIT_LIFT := 1.5

## The scout: SCOUT_DAYS days after they came at the latest. The view goes
## over to the camp as its smoke is spoken of, and rests there LOOK s (real
## time) past the line: its site LOOK_LOW below the middle - room for the
## smoke - drawn back to LOOK_ZOOM m of view if it was closer. Its label
## CAMP_LIFT m over the yard's fire.
const SCOUT_DAYS := 2
const CAMP_KEY := "outlaw_camp"
const CAMP_LABEL := "Outlaws' camp"
const CAMP_LIFT := 9.0
const LOOK := 3.5
const LOOK_LOW := 0.3
const LOOK_ZOOM := 36.0
## The land this far round the camp (m) is known from then on, dim
## (FogOfWar.learn).
const CAMP_KNOWN := 20.0

var story: RoadHome
## The outlaws' camp is known (the scout told): the attack (Assault) begins.
var camp_known := false
## They came and joined the village; over the rebuilt bridge (else round).
var arrived := false
var bridged := false
## Who ran to the reed folk (names), their group there, all of them home.
var fled: Array[String] = []
var kin: Travellers
var kin_home := false
## The forge stands (and burns), tools made there since, its goal met.
var forge_burns := false
var tools_made := 0
## The store holds TOOLS_PLENTY again (Ulf said so).
var tools_plenty := false
var forge_done := false
## The forge goal's mud was all there with the forge laid (stays met).
var _mud_met := false
## The forge goal's Bog Pit came for mud (laid before the forge stood): its
## step stays first and says so; else it comes after the forge, for ore.
var _pit_mud := false
## A pit by the red water is asked for (none stands there): its step stays.
var _pit_ore := false
## The burned bridge's middle (as the story started).
var _crossing := Vector2.INF
## The smiths walking in at night (Travellers), until they join.
var _group: Travellers
## The ring's gold frames each quest wants (owner -> PackedStringArray).
var _wants := {}
## The kin quest's edge arrow: its way, where and to what it was worked out.
var _way := PackedVector3Array()
var _way_from := Vector2.INF
var _way_to := Vector2.INF
## Before the look at the camp: the edge scroll, the zoom; the look's zoom.
var _edge := true
var _zoom_was := 0.0
var _zoom_look := 0.0


func setup(p_story: RoadHome) -> void:
	story = p_story
	if story.smiths:
		_crossing = story.smiths.crossing
	# Their names stay theirs: no newcomer is called Ulf before Ulf comes.
	var vg := story.map.villagers()
	for d: Dictionary in _people():
		if not vg.kept_names.has(d.name):
			vg.kept_names.append(d.name)


## The quest (a coroutine of its own: RoadHome starts it and goes on).
## Dev, --beat=errand --scout: the scout's word at once (Harl and Odo say it).
func run() -> void:
	var sm := story.smiths
	if sm == null or sm.group == null:
		return
	if story.level.args.has("scout"): # (dev)
		forge_burns = true
		await _scout()
		return
	while story.train_men == null or not story.train_men.first_men():
		await _tick()
	await _next_night()
	await _arrive()
	_forge_quest()
	if not fled.is_empty():
		_kin_quest()
	await _scout()


func _tick() -> void:
	await get_tree().create_timer(EVERY, false).timeout


## Their folk as Travellers.PEOPLE: Ulf, Wido, then the rest.
static func _people() -> Array:
	return [Smiths.MASTER, Smiths.APPRENTICE, GERD, ALMA, RIKE, LENZ]


## Night for their coming (ARRIVE_AT on, to Monsters.HIDE_AT).
func _night() -> bool:
	var t := story.level.day_night.time_of_day
	return t >= ARRIVE_AT or t < Monsters.HIDE_AT


## The next night: if it is night now, the one after the day.
func _next_night() -> void:
	while _night():
		await _tick()
	while not _night():
		await _tick()


# ---------------------------------------------------------------------------
# 1. They come at night
# ---------------------------------------------------------------------------

## They walk in to the fire from their side (over the bridge, or round by
## the river's head), wounded; the talk once the lord is in the village;
## Hedda takes them in, and they join.
func _arrive() -> void:
	var sm := story.smiths
	var paths := story.map.player_paths
	var fp := story.map.fire_position()
	var fire := Vector2(fp.x, fp.z)
	bridged = sm.crossing == Vector2.INF and _crossing.is_finite()
	var who: Array = []
	var hamlet := not story.map.village().hamlet_ids.is_empty()
	for d: Dictionary in _people():
		if not bridged and hamlet and FLED.has(d.name):
			fled.append(String(d.name))
		else:
			who.append(d)
	_empty_place()
	# Their way: from their place to the fire (over the bridge, or round).
	var way := paths.path(sm.site, fire)
	var from_end := minf(WALK_IN, _length(way) - 1.0)
	if bridged:
		from_end = _along_to(way, _crossing) + BEYOND
	var side := _back_along(way, IN_FROM) - fire
	if side.length() < 0.1:
		side = Vector2.RIGHT
	side = side.normalized()
	_group = Travellers.new()
	_group.name = "SmithsFled"
	story.map.add_child(_group)
	_group.setup(story.level, _back_along(way, from_end), fire, who, false)
	var n := _group.people_list.size()
	for k in n:
		var t := _group.people_list[k]
		var start := paths.walkable_position(_back_along(way, from_end + k * FILE))
		var stand := paths.walkable_position(fire + side.rotated((k - (n - 1) * 0.5) * STAND_TURN) * STAND)
		t.pos = start
		t.health = Travellers.HEALTH * float(JOINS.get(t.name, {}).get("health", 1.0))
		t.speed = SPEED
		t.path = paths.path(start, stand)
		t.path_i = 0
	var ulf := _group.by_name(Smiths.MASTER.name)
	var lord := story.level.player
	story.prompts.put("flee", "The smiths", func() -> Variant:
		var near := is_instance_valid(ulf.sprite) and lord.map_position().distance_to(ulf.pos) < LABEL_NEAR
		return ulf.sprite.global_position if near else null, 1.9)
	# The walk in (the scene: a shout as they come out of the dark).
	var walked := 0.0
	var shouted := false
	while walked < WALK_MAX and _group.people_list.any(func(t: Travellers.Traveller) -> bool:
			return t.path_i < t.path.size()):
		if not shouted and story.in_village() and ulf.pos.distance_to(lord.map_position()) < SEEN:
			shouted = true
			_shout_in(ulf.voice)
		await _tick()
		walked += EVERY
	for t in _group.people_list:
		if t.path_i < t.path.size():
			t.pos = t.path[t.path.size() - 1]
			t.path_i = t.path.size()
	# Ulf's word: once the lord is in the village (as RoadHome._meet: a "!"
	# over him from now until he reaches the lord, here or away).
	var key := "word:" + ulf.name
	while true:
		var here := story.in_village()
		story.emotes.hold(ulf.voice, true)
		if here and not story.talk.busy():
			break
		story.goal(key, "" if here else "%s wants a word" % ulf.name)
		await _tick()
	story.goal(key, "")
	await story.talk.take_floor()
	story.prompts.remove("flee")
	await _walk_up(ulf)
	story.emotes.hold(ulf.voice, false)
	await _arrival_talk(ulf.voice)
	story.talk.end()
	_join()


## The shout as they come out of the dark: Harl's (Odo's), if one is with
## the lord (RoadHome._companion); else Wido hails the fire (Ulf, if Wido
## fell on the way).
func _shout_in(ulf: RoadHome.Voice) -> void:
	if story._companion(0):
		story._bark(0, "Someone's coming!")
		return
	var w := _traveller_voice(Smiths.APPRENTICE.name)
	var line := "It's us! The smiths!"
	story.talk.bark(w if w else ulf, line, RoadHome.BARK_HOLD + RoadHome.BARK_PER_CHAR * line.length())


## Their place across the river stands empty, its forge cold.
func _empty_place() -> void:
	var sm := story.smiths
	for t in sm.group.people_list:
		t.gone = true
		t.sprite.visible = false
		t.bar.visible = false
	var f: ForgeFire = sm.smithy.fire if sm.smithy else null
	if f and is_instance_valid(f):
		f.visible = false
		f.set_process(false)


## What they say: what happened, how they came (the bridge's thanks, or
## who ran to the reed folk), and Hedda takes them in.
func _arrival_talk(ulf: RoadHome.Voice) -> void:
	var talk := story.talk
	var wido := _traveller_voice(Smiths.APPRENTICE.name)
	var gerd := _traveller_voice(GERD.name)
	await talk.say(ulf, "My lord.")
	await talk.say(ulf, "They came back. In the night.")
	await talk.say(ulf, "They took everything.")
	await talk.say(ulf, "Burned our forge.")
	if bridged:
		await talk.say(wido if wido else ulf, "We ran. Over your bridge.")
		await talk.say(ulf, "It saved us.")
		await talk.say(ulf, "Thank you, my lord.")
	else:
		await talk.say(wido if wido else ulf, "We ran round. By the river's head.")
		if fled.is_empty():
			await talk.say(ulf, "We barely made it.")
		else:
			var g := gerd if gerd else ulf
			await talk.say(g, "Not all of us.")
			await talk.say(g, "%s ran to the reed folk." % fled[0])
			if fled.size() > 1:
				await talk.say(g, "With %s." % RoadHome._and(fled.slice(1)))
			await talk.say(g, "Bring them home, my lord.")
	# Hedda takes them in (she gone: Harl or Odo, if with the lord; neither:
	# the talk ends on the smiths' own word).
	var hedda := await story._comes_up(RoadHome.KEEPER.name, story.keeper_voice())
	if hedda:
		await talk.say(hedda, "Ulf! Come in, all of you.")
		await talk.say(hedda, "Sit by the fire.")
		story._let_go(RoadHome.KEEPER.name)
	else:
		await story._say(0, "Sit by the fire.")


## They join where they stand (Villagers.join_all, one by one: each as
## JOINS has them); their own figures go.
func _join() -> void:
	var vg := story.map.villagers()
	for t in _group.people_list:
		if not t.alive or t.gone:
			continue
		var d: Dictionary = JOINS.get(t.name, {}).duplicate()
		d["name"] = t.name
		d["health"] = clampf(t.health / Travellers.HEALTH, 0.05, 1.0)
		vg.join_all([d], t.pos)
		t.gone = true
		t.sprite.visible = false
		t.bar.visible = false
	arrived = true


## Traveller `t` walks up to the lord (toward ASK_NEAR from him, following
## him as he moves; within a step of that he speaks, walking the rest) - or
## ASK_WAIT s pass.
func _walk_up(t: Travellers.Traveller) -> void:
	var paths := story.map.player_paths
	var sent := Vector2.INF
	var waited := 0.0
	while waited < ASK_WAIT:
		var me := story.level.player.map_position()
		if t.pos.distance_to(me) < ASK_NEAR + 1.0:
			break
		if sent == Vector2.INF or sent.distance_to(me) > 2.0:
			var side := (t.pos - me).normalized() if t.pos.distance_to(me) > 0.1 else Vector2.DOWN
			t.path = paths.path(t.pos, paths.walkable_position(me + side * ASK_NEAR))
			t.path_i = 0
			t.speed = SPEED
			sent = me
		await _tick()
		waited += EVERY


# ---------------------------------------------------------------------------
# 2. No bridge: the folk at the reed hamlet
# ---------------------------------------------------------------------------

## They wait at the reed hamlet. The lord rides there and asks them home;
## they come once the village has a free bed for each of them (kept from
## newcomers meanwhile), follow him and join at the fire.
func _kin_quest() -> void:
	var v := story.map.village()
	var vg := story.map.villagers()
	var paths := story.map.player_paths
	var lord := story.level.player
	var talk := story.talk
	var fp := story.map.fire_position()
	var fire := Vector2(fp.x, fp.z)
	var away := (fire - v.hamlet_center).normalized().rotated(KIN_TURN)
	var at := paths.walkable_position(v.hamlet_center + away * KIN_OFF)
	var who: Array = _people().filter(func(d: Dictionary) -> bool: return fled.has(String(d.name)))
	kin = Travellers.new()
	kin.name = "SmithsKin"
	story.map.add_child(kin)
	kin.setup(story.level, at, at + away, who, false)
	var n := kin.people_list.size()
	for k in n:
		kin.people_list[k].pos = paths.walkable_position(at + away.orthogonal() * (k - (n - 1) * 0.5) * KIN_GAP)
	var need := n
	vg.beds_kept = need
	var alma := kin.people_list[0]
	var title := KIN_GOAL % RoadHome._and(fled)
	story.prompts.put(KIN_KEY, RoadHome._and(fled), func() -> Variant:
		var near := is_instance_valid(alma.sprite) and lord.map_position().distance_to(alma.pos) < LABEL_NEAR
		return alma.sprite.global_position if near and not talk.busy() else null, 1.9)
	var met := false
	var coming := false
	var arrow_on := false
	# "No beds yet" once per visit (again after he rode off).
	var told_short := false
	while not coming:
		var free := vg.free_beds()
		var ready := free >= need
		story.goal(KIN_KEY, title, [[KIN_RIDE, met], [KIN_BEDS % [mini(free, need), need], ready], [KIN_LEAD, false]])
		var short := met and not ready
		# Beds short: a hut (unless those laid out give enough), and reed for
		# one waiting on it (a Reedcamp, if there is none).
		var huts := _sites_of("hut")
		var more := short and free + huts.size() * int(Villagers.BEDS["hut"]) < need
		var reed := short and _short_of(huts, "reed") and _sites_of("reedcamp").is_empty() \
				and _standing("reedcamp") == 0
		_want(KIN_KEY, (["hut"] if more else []) + (["reedcamp"] if reed else []))
		var hint := KIN_HINT if more else (KIN_REED_HINT if reed else "")
		_hint(KIN_KEY, hint if not talk.busy() else "")
		# Their next step is a talk: the "!" over Alma (as RoadHome._meet: near
		# or far, until it starts), the arrow to them.
		var wanted := not met or ready
		story.emotes.hold(alma.voice, wanted)
		if wanted != arrow_on:
			arrow_on = wanted
			if wanted:
				story.arrow.push(KIN_KEY, _kin_way.bind(alma))
			else:
				story.arrow.release(KIN_KEY)
		var d := lord.map_position().distance_to(alma.pos)
		if d > FAR:
			told_short = false
		if d <= NEAR and not talk.busy():
			if wanted:
				story.emotes.hold(alma.voice, false)
				coming = await _kin_talk(met, ready)
				met = true
				told_short = true # (just said so)
			elif not wanted and not told_short:
				told_short = true
				talk.bark(alma.voice, "No beds yet, my lord.", RoadHome.BARK_HOLD + 1.0)
		await _tick()
	story.emotes.hold(alma.voice, false)
	_want(KIN_KEY, [])
	_hint(KIN_KEY, "")
	story.prompts.remove(KIN_KEY)
	# Home, on foot behind him.
	kin.follow()
	story.goal(KIN_KEY, title, [[KIN_RIDE, true], [KIN_BEDS % [need, need], true], [KIN_LEAD, false]])
	story.arrow.release(KIN_KEY)
	story.arrow.push(KIN_KEY, _kin_way.bind(null))
	var lag := false
	while lord.map_position().distance_to(fire) > HOME_REACH:
		var me := lord.map_position()
		var far := kin.living().any(func(t: Travellers.Traveller) -> bool:
			return not t.gone and t.pos.distance_to(me) > LAG)
		if far and not lag:
			lag = true
			_lag_shout(me)
			_hint(KIN_KEY, KIN_WAIT_HINT)
		elif not far and lag:
			lag = false
			_hint(KIN_KEY, "")
		await _tick()
	_hint(KIN_KEY, "")
	story.arrow.release(KIN_KEY)
	story.hud.goal_done(KIN_KEY)
	kin.home_open = true
	var waited := 0.0
	while waited < 60.0 and kin.living().any(func(t: Travellers.Traveller) -> bool: return not t.gone):
		await _tick()
		waited += EVERY
	vg.beds_kept = 0
	kin_home = true
	# Gerd sees them (else Ulf).
	await get_tree().create_timer(1.0, false).timeout
	var line := "%s! You came home!" % fled[0]
	var g := _villager_voice(GERD.name)
	if g == null:
		g = _villager_voice(Smiths.MASTER.name)
	if g and story.level.player.map_position().distance_to(fire) < LABEL_NEAR:
		talk.bark(g, line, RoadHome.BARK_HOLD + RoadHome.BARK_PER_CHAR * line.length())
	story.hud.note("The smiths' folk are home")


## The kin fall behind on the way home: Harl (Odo) says so, if with the
## lord; else the one behind nearest him calls after him.
func _lag_shout(me: Vector2) -> void:
	if story._companion(0):
		story._bark(0, "They can't keep up, my lord!")
		return
	var best: Travellers.Traveller = null
	for t in kin.living():
		if not t.gone and t.pos.distance_to(me) > LAG \
				and (best == null or t.pos.distance_to(me) < best.pos.distance_to(me)):
			best = t
	if best:
		var line := "Wait for us, my lord!"
		story.talk.bark(best.voice, line, RoadHome.BARK_HOLD + RoadHome.BARK_PER_CHAR * line.length())


## At the hamlet: the first time, that he came for them (so Gerd lives);
## then whether there are beds for them. True if they come now. (The lord
## says nothing: one answer that changes nothing is no choice.)
func _kin_talk(met: bool, ready: bool) -> bool:
	var talk := story.talk
	await talk.take_floor()
	var a := kin.people_list[0].voice
	var coming := ready
	if not met:
		await talk.say(a, "Riders!" if story._companion(0) else "A rider!")
		await talk.say(a, "You came for us?")
		await talk.say(a, "So Gerd made it.")
		if ready:
			await talk.say(a, "We'll come home.")
		else:
			await talk.say(a, "But where would we sleep?")
			await talk.say(a, "Build us a roof first.")
	else:
		await talk.say(a, "You came back!")
		await talk.say(a, "So there's room for us now.")
	if coming and kin.people_list.size() > 1:
		await talk.say(kin.people_list[1].voice, "Lead on, my lord.")
	talk.end()
	return coming


## Building sites of `id` still being built (Construction's: a site joins
## Village.buildings only once it is built).
func _sites_of(id: String) -> Array[PlacedBuilding]:
	var out: Array[PlacedBuilding] = []
	for b: PlacedBuilding in story.level.construction.sites():
		if b.def_id == id:
			out.append(b)
	return out


## Buildings of `id` that stand (built).
func _standing(id: String) -> int:
	var n := 0
	for b: PlacedBuilding in story.map.village().buildings:
		if b.def_id == id:
			n += 1
	return n


## One of `sites` still wants `res` and the stock has none.
func _short_of(sites: Array[PlacedBuilding], res: String) -> bool:
	if story.map.economy.amount(res) > 0:
		return false
	var c := story.level.construction
	return sites.any(func(b: PlacedBuilding) -> bool: return (c.site_info(b).todo as Array).has(res))


## The kin quest's edge arrow: to `t` (null: home to the fire), from the
## lord on.
func _kin_way(t: Travellers.Traveller) -> PackedVector3Array:
	var lord := story.level.player.map_position()
	var fp := story.map.fire_position()
	var to := t.pos if t else Vector2(fp.x, fp.z)
	if to.distance_to(_way_to) > 2.0 or lord.distance_to(_way_from) > WAY_AGAIN:
		_way = story._path3(lord, to)
		_way_from = lord
		_way_to = to
	var best := 0
	var best_d := INF
	for i in _way.size():
		var d := Vector2(_way[i].x, _way[i].z).distance_squared_to(lord)
		if d < best_d:
			best_d = d
			best = i
	return _way.slice(best)


# ---------------------------------------------------------------------------
# 3. The forge
# ---------------------------------------------------------------------------

## Ulf's word the next morning (no forge yet), then the goal until the pit
## digs bog ore and a tool is forged.
func _forge_quest() -> void:
	story.level.construction.site_finished.connect(_on_site_finished)
	story.map.villagers().delivered.connect(_on_delivered)
	var s := _forge_state()
	if s.forge == null and s.forge_site == null:
		await _forge_word()
	var guide := story.guide
	var details := story.level.ui.get_node_or_null("BuildingDetails") as BuildingDetails
	var teach := not ClickGuide.learned(ORE_LESSON)
	var guided := false
	while true:
		s = _forge_state()
		if s.done:
			break
		story.goal(FORGE_KEY, FORGE_GOAL, s.lines)
		_want(FORGE_KEY, s.wanted)
		var text: String = s.hint
		var pit: PlacedBuilding = s.pit
		if s.ore_now and teach and guide.take(ORE_LESSON):
			# The pit's choice, the first time: the pit, then its button.
			guided = true
			text = ""
			if details and details.shown_building() == pit and details.action_rect("dig:ore").has_area():
				guide.point_ui("[LMB] Bog ore", func() -> Rect2: return details.action_rect("dig:ore"))
			elif is_instance_valid(pit.node):
				guide.point("[LMB] The Bog Pit", pit.node, PIT_LIFT)
		elif guided and not s.ore_now:
			guided = false
			teach = false
			ClickGuide.learn(ORE_LESSON)
			guide.release(ORE_LESSON)
		_hint(FORGE_KEY, "" if story.talk.busy() else text)
		await _tick()
	if guided:
		ClickGuide.learn(ORE_LESSON)
	guide.release(ORE_LESSON)
	_want(FORGE_KEY, [])
	_hint(FORGE_KEY, "")
	story.hud.goal_done(FORGE_KEY)
	forge_done = true


## Ulf asks for a forge: by day, in the village, FORGE_GAP s on at least.
func _forge_word() -> void:
	await get_tree().create_timer(FORGE_GAP, false).timeout
	while not story.errand_time():
		await _tick()
	var name_ := Smiths.MASTER.name
	var ulf := await story._meet(name_, _group.by_name(name_).voice)
	if ulf:
		var talk := story.talk
		await talk.say(ulf, "My lord, a word.")
		await talk.say(ulf, "Our hands are idle.")
		await talk.say(ulf, "Build us a forge.")
		await talk.say(ulf, "Wood and mud. Nothing more.")
		await talk.say(ulf, "We'll make your tools.")
		story._let_go(name_)
	story.talk.end()


## How the forge stands: pit (a standing bog pit, one digging ore first),
## pit_site, forge, forge_site, mud (for it, counted to its need), ore (a
## pit digs it), ore_now (the forge stands: switch the pit), lines (the
## goal's), wanted (the bar's gold frames), hint, done.
func _forge_state() -> Dictionary:
	var vg := story.map.villagers()
	var c := story.level.construction
	var pit: PlacedBuilding = null
	var pit_site := false
	# The one with iron in reach (BogIron), standing or a site.
	var ore_pit: PlacedBuilding = null
	var ore_site := false
	var digs_mud := false
	var ore := false
	var forge: PlacedBuilding = null
	var forge_site: PlacedBuilding = null
	# (Sites are Construction's; Village.buildings has the built ones.)
	var sites := c.sites()
	for b: PlacedBuilding in story.map.village().buildings + sites:
		var standing := not sites.has(b)
		match b.def_id:
			"digpit":
				if not standing:
					pit_site = true
					ore_site = ore_site or vg.iron_left(b) > 0
				else:
					if ore_pit == null and vg.iron_left(b) > 0:
						ore_pit = b
					var digs := vg.dig_of(b)
					if pit == null or digs == "ore":
						pit = b
					ore = ore or digs == "ore"
					digs_mud = digs_mud or digs == "mud"
			"forge":
				if standing:
					forge = b
				elif forge_site == null:
					forge_site = b
	var need := int(Buildings.PLACEABLE["forge"]["cost"]["mud"])
	var mud := story.map.economy.amount("mud")
	if forge != null:
		mud = need
	elif forge_site:
		# Stock, plus what the site has or a helper carries to it.
		mud += need - (c.site_info(forge_site).todo as Array).count("mud") \
				- vg.site_reserved(forge_site, "mud")
	mud = mini(mud, need)
	# Once there is enough with the site laid, it stays so (a unit on its
	# way between stock and site never makes the count jump back).
	if forge_site == null and forge == null:
		_mud_met = false
	elif mud >= need:
		_mud_met = true
	if _mud_met:
		mud = need
	var mud_ok := forge != null or mud >= need
	var made := tools_made > 0 or vg.tools.count() >= Villagers.TOOL_CAP
	var wanted: Array = []
	# The pit is wanted for mud only while the store is short of it (the
	# user, 2026-12-15: "bog pit should not be required for forge ... if you
	# have mud enough"); once the forge stands, for the bog ore.
	var pit_wanted := (ore_pit == null and not ore_site and not ore) if forge != null \
		else (pit == null and not pit_site and not mud_ok)
	if pit_wanted:
		wanted.append("digpit")
	if forge == null and forge_site == null:
		wanted.append("forge")
	var ore_now := forge != null and ore_pit != null and not ore
	var hint := ""
	if pit_wanted:
		hint = PIT_ORE_HINT if forge != null else PIT_HINT
	elif not mud_ok and pit != null and not digs_mud:
		hint = MUD_HINT
	elif forge == null and forge_site == null and mud_ok:
		hint = FORGE_HINT
	elif ore_now:
		hint = ORE_HINT
	# The pit's step: first while it is wanted (or came) for mud; with the
	# mud in store none, until the forge stands - then after it, for ore.
	if forge == null and (pit != null or pit_site):
		_pit_mud = true
	var lines: Array = []
	if _pit_mud or (forge == null and not mud_ok):
		lines.append([PIT_STEP, pit != null])
	lines.append([MUD_STEP % [mud, need], mud_ok])
	lines.append([FORGE_STEP, forge != null])
	if forge != null and not ore and (not _pit_mud or ore_pit == null):
		_pit_ore = true
	if _pit_ore:
		lines.append([PIT_ORE_STEP, ore_pit != null or ore])
	lines.append([ORE_STEP, ore])
	lines.append([TOOL_STEP, made])
	return {
		"pit": ore_pit if ore_now else pit, "pit_site": pit_site, "forge": forge, "forge_site": forge_site,
		"mud": mud, "ore": ore, "ore_now": ore_now, "wanted": wanted, "hint": hint,
		"done": forge != null and ore and made,
		"lines": lines,
	}


## A forge stood: Ulf's shout (heard near it, else a note).
func _on_site_finished(b: PlacedBuilding) -> void:
	if b.def_id != "forge" or forge_burns or not arrived:
		return
	forge_burns = true
	var at := Vector2(b.node.position.x, b.node.position.z) if is_instance_valid(b.node) else Vector2.INF
	_shout_or_note(Smiths.MASTER.name, "Fire in the forge again!", "The forge burns", at)


## A tool forged (carried to the store): the first, Ulf's shout - the
## shortage is over.
func _on_delivered(res: String, n: int, pos: Vector2) -> void:
	if res != ToolWear.RES or not forge_burns:
		return
	tools_made += n
	if tools_made == n:
		story.hud.note("The forge makes tools")
	if not tools_plenty and story.map.villagers().tools.count() >= TOOLS_PLENTY:
		# The shortage clearly over: as many in the store as they started with.
		tools_plenty = true
		_shout_or_note(Smiths.MASTER.name, "Tools again. For all of you.", "Tools enough for all again", pos)


## `person` shouts `line` if the lord is near `at` (else the note says it).
func _shout_or_note(person: String, line: String, note: String, at: Vector2) -> void:
	var v := _villager_voice(person)
	if v and at.is_finite() and story.level.player.map_position().distance_to(at) < LABEL_NEAR:
		story.talk.bark(v, line, RoadHome.BARK_HOLD + RoadHome.BARK_PER_CHAR * line.length())
	else:
		story.hud.note(note)


# ---------------------------------------------------------------------------
# 4. The scout
# ---------------------------------------------------------------------------

## Once the forge burns (or SCOUT_DAYS days after they came): Wido's word
## (Ulf's, if Wido is gone; if both are, Harl's and Odo's when with the
## lord, else Hedda's; none of them: the view alone), the view over at the
## camp's smoke, its label; camp_known.
func _scout() -> void:
	var dn := story.level.day_night
	var days := 0
	var last := dn.time_of_day
	while not forge_burns and days < SCOUT_DAYS:
		await _tick()
		if dn.time_of_day < last - 0.5:
			days += 1
		last = dn.time_of_day
	var talk := story.talk
	# Who tells it (_scout_teller); one gone on the way up: the next.
	var w: RoadHome.Voice = null
	var who := ""
	var tried: Array[String] = []
	while true:
		who = _scout_teller(tried)
		if who == "":
			while not story.errand_time() or not story.in_village():
				await _tick()
			if _scout_teller(tried) != "":
				continue # (Harl and Odo went off meanwhile: Hedda)
			await talk.take_floor()
			break
		tried.append(who)
		var t := _group.by_name(who) if who != RoadHome.KEEPER.name else null
		w = await story._meet(who, t.voice if t else story.keeper_voice(), true)
		if w:
			break
		talk.end() # (the floor _meet took, back)
		await _tick()
	var keeper := w != null and who == RoadHome.KEEPER.name
	if keeper:
		await talk.say(w, "My lord. Look.")
		_look_over()
		await talk.say(w, "Smoke over the bog.")
		await talk.say(w, "Past the smiths' place.")
	elif w:
		await talk.say(w, "My lord, a word.")
		await talk.say(w, "That night, I followed them.")
		await talk.say(w, "To an old fort in the bog.")
		await talk.say(w, "Past our place.")
		await talk.say(w, "Their fires burn all night.")
		_look_over()
		await talk.say(w, "Look. Their smoke.")
	else:
		_look_over()
		await story._say(0, "Look, my lord. Smoke.")
		await story._say(1, "Over the swamp. Past the smiths.")
	await _look()
	if keeper:
		await talk.say(w, "That's where they hide.")
		story._let_go(who)
	elif w:
		await talk.say(w, "I can lead you there.")
		story._let_go(who)
	else:
		await story._say(0, "That's their camp.")
	talk.end()
	camp_known = true


## Who brings the scout's word (none in `tried`): Wido, else Ulf; both
## gone, Hedda - unless Harl or Odo is with the lord ("": they say it, or
## nobody does).
func _scout_teller(tried: Array[String]) -> String:
	for n in [Smiths.APPRENTICE.name, Smiths.MASTER.name]:
		if not tried.has(n) and story._villager(n) >= 0:
			return n
	var k := RoadHome.KEEPER.name
	if not tried.has(k) and story._companion(0) == null and story._villager(k) >= 0:
		return k
	return ""


## The view goes over to the camp (its smoke and its label in view), and
## stays there while the talk goes on, until _look ends. Panning by hand lets
## go of it; a mouse resting at the screen's edge doesn't.
func _look_over() -> void:
	var c := story.camp
	if c == null:
		return
	_show_camp()
	var fog := story.map.fog_of_war()
	if fog:
		fog.learn(c.site, CAMP_KNOWN)
	story.prompts.in_talk.append(CAMP_KEY)
	var rig := story.level.rig
	story.talk.look_at = c.site
	story.talk.look_low = LOOK_LOW
	_edge = rig.edge_scroll
	rig.edge_scroll = false
	_zoom_was = rig.target_zoom
	if _zoom_was < LOOK_ZOOM:
		rig.zoom_to(LOOK_ZOOM)
	_zoom_look = rig.target_zoom


## The view rests on the camp LOOK s more (the bubble closed), then goes
## back. With nobody there to speak of it there is no talk: the view alone.
func _look() -> void:
	if story.camp == null:
		return
	var talk := story.talk
	var rig := story.level.rig
	if talk.active:
		await talk.pause(LOOK)
	else:
		LevelTalk.hold_speed(self, true)
		var until := PauseMenu.play_time() + LOOK * (0.3 if talk.auto else 1.0)
		while PauseMenu.play_time() < until and not rig.panned_off():
			rig.frame(story.camp.site, LOOK_LOW)
			await get_tree().process_frame
		rig.unframe()
		LevelTalk.hold_speed(self, false)
	talk.look_at = Vector2.INF
	story.prompts.in_talk.erase(CAMP_KEY)
	rig.edge_scroll = _edge
	if is_equal_approx(rig.target_zoom, _zoom_look): # (not zoomed by hand meanwhile)
		rig.zoom_to(_zoom_was)


## The camp's label over its yard fire (CAMP_KEY), until it falls quiet.
func _show_camp() -> void:
	var c := story.camp
	if c == null:
		return
	var gen := story.map.generator
	var top := Vector3(c.site.x, gen.surface_at(c.site) + CAMP_LIFT, c.site.y)
	story.prompts.put(CAMP_KEY, CAMP_LABEL, func() -> Variant:
		return null if c.quiet else top, 0.0)


# ---------------------------------------------------------------------------
# Helpers
# ---------------------------------------------------------------------------

## A traveller's speaker among those walking in (null: none such).
func _traveller_voice(person: String) -> RoadHome.Voice:
	var t := _group.by_name(person) if _group else null
	return t.voice if t and t.alive and not t.gone else null


## The speaker on villager `person`'s figure (they joined), null if gone.
func _villager_voice(person: String) -> RoadHome.Voice:
	for g: Travellers in [_group, kin]:
		if g and g.by_name(person):
			return story._figure_voice(person, g.by_name(person).voice)
	return null


## Quest `owner`'s hint (StoryHud.hint), set only when it changes.
func _hint(owner: String, text: String) -> void:
	if story.hud.hint_of(owner) != text:
		story.hud.hint(text, owner)


## The bar's buttons quest `owner` wants framed in gold now (all of this
## story's quests together: BuildBar.highlight).
func _want(owner: String, ids: Array) -> void:
	var now := PackedStringArray(ids)
	if _wants.get(owner, PackedStringArray()) == now:
		return
	_wants[owner] = now
	var all := PackedStringArray()
	for o: String in _wants:
		for id: String in _wants[o]:
			if not all.has(id):
				all.append(id)
	var bar := (story.level.world_input as MapControls).build_bar
	if bar:
		bar.highlight = all


## The way's length (m).
static func _length(pts: PackedVector2Array) -> float:
	var l := 0.0
	for i in pts.size() - 1:
		l += pts[i].distance_to(pts[i + 1])
	return l


## The point `back` m of walking back from the way's end (its start, if
## shorter).
static func _back_along(pts: PackedVector2Array, back: float) -> Vector2:
	if pts.is_empty():
		return Vector2.ZERO
	var left := back
	for i in range(pts.size() - 1, 0, -1):
		var d := pts[i].distance_to(pts[i - 1])
		if d >= left:
			return pts[i].lerp(pts[i - 1], left / maxf(d, 0.001))
		left -= d
	return pts[0]


## How far back from the way's end (m of walking) its point nearest `p` is.
static func _along_to(pts: PackedVector2Array, p: Vector2) -> float:
	var best := pts.size() - 1
	var best_d := INF
	for i in pts.size():
		var d := pts[i].distance_squared_to(p)
		if d < best_d:
			best_d = d
			best = i
	var l := 0.0
	for i in range(best, pts.size() - 1):
		l += pts[i].distance_to(pts[i + 1])
	return l
