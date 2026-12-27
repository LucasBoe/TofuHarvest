class_name Assault
extends Node
## Chapter I (RoadHome): the attack on the outlaws' camp and the chapter's
## end (docs/chapter_1_second_half.md, "The story
## (decided)"; the lines: docs/chapter_1_transcript.md).
##
##   The march. Once the camp is known (SmithsFlee.camp_known) the band is
##     at the ruin in the swamp (Outlaws.spawn_band on the OutlawCamp's
##     places: by night most of them asleep, by day all awake) and a captive
##     stands tied at its stake. The goal (StoryHud.goal OWNER): a war band
##     of BAND spearmen (Harl and Odo aside), march on the camp, beat their
##     captain. With the band ready, in the village, Harl and Odo have
##     their word (called over from the training camp and sent back): Odo is
##     for the night (they sleep), Harl for the day (fewer beasts, we see
##     what we strike). No choice is asked: when to go is the player's. Wido
##     (who followed the outlaws home: SmithsFlee) offers to lead and waits
##     at the village's edge on the way; the lord rides up to him and he
##     sets off, a figure of his own while he leads (Travellers; the
##     villager's own out of sight), waiting whenever the lord falls behind,
##     and stops short of the camp where it can be seen, out of the
##     fight (_lookout); he walks home with
##     the lord after. Without Wido the edge arrow shows the way there (once
##     they had their word, or once he is out of the village); near the
##     camp, the attack hint.
##   The fight is the war band's (Outlaws, Spearmen). Their captain down
##     (Outlaws.leader_down) the band breaks and the camp falls quiet
##     (OutlawCamp.fall_quiet). The lord rides up to the captain: his words
##     (the old army coming back, something they ran from); he is bound (on
##     his feet: a figure of his own, Travellers). The captive at the stake:
##     the lord rides up, he is cut loose and talks (another valley, the
##     beasts everywhere, no lord, no king). Both follow the lord home.
##   Felled at the camp (PlayerRider.fell; RoadHome._fell takes him home):
##     the men out with him are carried home too, the band left as it is -
##     its wounded rest, the dead stay dead - to be tried again.
##   The judgment. In the village the captain is led to the fire, the folk
##     gather, Hedda and Ulf come up; the lord leaves it to them - their
##     first act as the village's leaders. To black: his head on a spike at
##     the village's edge, by the road in, there for the rest of the game;
##     the light comes back on it (the view rests there, then back).
##   Riding on. The village owes him ("Send word, and we come."); Hedda
##     and Ulf lead it together ("Grim times ahead"); the captive's valley
##     lies off his road (the choice comes in an interlude). The spearmen
##     stay - the village asks for them, they are its own - and see him
##     off in a line by his way out (_see_off); Harl, Odo and the captive
##     follow the lord on along his own road home: over the river, past the
##     outlaws' burned camp (the goal, the arrow there and on to the way out
##     past it).
##     There: the end card, Chapter I finished (Campaign.finish, its entry
##     in the Chronicle: _chronicle), the Chronicle.
##   What is remembered (docs/chapter_1_choices.md): how many of the war
##     band came (Harl's doubt at the camp, Odo's "Four was enough"), the
##     fallen (the judgment), none lost (Ulf at the farewell), a fall at
##     the camp (the captain: "You came back."; Harl riding out), the dead
##     at the wagon (named at the judgment), the smiths' folk never fetched
##     (Gerd at the farewell); all of it in the Chronicle's entry.
##   Harl and Odo speak only while with the lord (RoadHome._companion): sent
##     home, the men's lines go to another spearman by him, or Wido, or are
##     left out (the captain's and the captive's lines take note: "Alone?").
##     The argument and riding on call them over; one of them dead, the
##     argument is the other's alone.
##
## Dev (after `--`, with --beat=errand; --jon --autotalk help):
##   --assault[=march]   the camp known at once, the war band given (by the
##                       lord, following him): the argument, then the march
##   --assault=camp      the same, the lord and the band outside the camp
##   --assault=judge     their captain taken: by the lord in the village
##   --assault=ride      after the judgment: riding on
##   --assault-men=n     spearmen given (BAND)
##   --assault-hour=t    the time of day to start at (0.9: night, asleep)
##   (Ulf and Wido join the village first if they are not in it yet.)

const OWNER := "assault"
## Spearmen in the war band (Harl and Odo aside); men in the outlaws' band
## (their captain among them; 8 was too many - the lord kept falling, the
## user, 2026-12-15).
const BAND := 6
const OUTLAWS := 5
const GOAL := "Strike the outlaws' camp"
const BAND_STEP := "A war band: spearmen %d/%d"
const MARCH_STEP := "March on the camp"
## (Not "alive": he is always taken, so it said nothing - the user,
## 2026-12-15, docs/chapter_1_choices.md.)
const CAPTAIN_STEP := "Beat their captain"
const HOME_GOAL := "Back to the village"
const FREE_STEP := "Free the captive at the stake"
const LEAD_STEP := "Bring their captain to the village"
const RIDE_GOAL := "Ride on"
const WITH_STEP := "%s with you"
const OUT_STEP := "Over the river, past their camp"
const OUT_STEP_ANY := "Ride out of the valley"
const FOLLOW_HINT := "[LMB] Drag round your men [SEP] [RMB] Yourself: they follow you"
const MARCH_HINT := "[RMB] Ride to the camp: the arrow shows the way"
const ATTACK_HINT := "[LMB] Drag round your men [SEP] [RMB] An outlaw: attack"
const CAPTAIN_HINT := "[RMB] Ride to their captain"
const CAPTIVE_HINT := "[RMB] Ride to the captive"
const LAG_HINT := "[RMB] Wait for them: they follow on foot"
const OUT_HINT := "[RMB] Ride on: the arrow shows the way"
const GUIDE_HINT := "[RMB] Ride to Wido: he shows the way"
const LEAD_HINT := "[RMB] Ride after Wido"
const CAMP_LABEL := "Outlaws' camp"
## The captain bound (a figure of his own) and the captive (as
## Travellers.PEOPLE).
const CAPTAIN := {"name": "Their captain", "craft": "", "look": Outlaws.LEADER_LOOK, "voice": 0.7, "bubble": Color("1a1a16")}
const CAPTIVE := {"name": "Neskon", "craft": "", "look": [Color("8a7f6a"), Color("5a4a3a")], "voice": 1.06, "bubble": Color("33402a")}
## The smith who judges with Hedda (a villager once the smiths fled to the
## village: SmithsFlee).
const SMITH := "Ulf"
## Wido, the smiths' apprentice, leads the band to the camp: he waits
## GUIDE_EDGE from the fire (walked) on the way there; the lord within
## GUIDE_MEET of him, he sets off, GUIDE_AHEAD on along the way at a time,
## and stands while the lord is GUIDE_WAIT behind. He stops where the camp
## can be seen, out of the fight: the farthest point of his way LOOKOUT_MAX
## to LOOKOUT_MIN (walked) short of the camp's middle that sees the ruin
## (FogOfWar's line of sight, Land.sight_mask: within its walls' reach of
## the middle, CAMP_SEEN at least) and lies NEST_OFF from every nest (their
## guards stay in); none such: the nearest point LOOKOUT or more short that
## is clear of the nests; none: LOOKOUT short. He says so once the lord by
## him sees the ruin too.
const GUIDE := "Wido"
const GUIDE_EDGE := 30.0
const GUIDE_MEET := 7.0
const GUIDE_AHEAD := 6.0
const GUIDE_WAIT := 12.0
const LOOKOUT := 30.0
const LOOKOUT_MAX := 45.0
const LOOKOUT_MIN := 24.0
const CAMP_SEEN := 6.0
const NEST_OFF := Monsters.GUARD_WAKE + 1.5
enum Guide { NONE, WAIT, LEAD, THERE, HOME }
## The lord this near the camp's middle: marched on it; this near: the
## attack hint and its name tag.
const ARRIVE := 30.0
const HINT_NEAR := 45.0
const LABEL_NEAR := 60.0
## After the fight: the band given this long to clear off (s), then a beat.
const SETTLE := 15.0
const AFTER := 1.5
## The lord this near the captain (lying), the captive: they talk.
const TALK_NEAR := 6.0
const NEAR := 3.2
## Who speaks for the men: Harl or Odo - or another spearman - this near
## the lord.
const SPEAK_NEAR := 25.0
## Felled: the men within this of him are carried home with him.
const CARRIED := 70.0
## The judgment: the captain stands this far from the fire; the folk
## gather round him this far (at most CROWD of them).
const DOCK := 3.0
const RING := 4.6
const CROWD := 8
## The spike: by the road in, this far from the fire (tried in turn), this
## far off the road.
const SPIKE_AT := [18.0, 20.0, 16.0, 22.0, 24.0, 14.0, 26.0]
const SPIKE_SIDE := 2.4
## No tree this near beside it (x), nor this far toward the camera (y).
const SPIKE_CLEAR := Vector2(1.5, 5.0)
## As the light comes back the view rests on the spike SPIKE_LOOK s (it
## SPIKE_LOW below the middle of the screen), then goes back to the lord.
const SPIKE_LOOK := 3.5
const SPIKE_LOW := 0.08
## The head on it, a letter a pixel (SPIKE_INK: the colours of the captain's
## own sprite - grey hair, its lit side, skin, its shade - and the fights'
## blood; the outline is drawn round it). Facing us, no eyes, no mouth, blood
## at the bottom (the user, 2026-12-27).
const SPIKE_HEAD := [
	".hHHh..",
	"hHHhhh.",
	"hhssshh",
	"hsssssh",
	"hsssSSh",
	"hhsSShh",
	"hhHhhhh",
	"h.hHh.h",
	"h.rrR.h",
	"..r.R..",
	"..R....",
]
const SPIKE_INK := {"h": Color("847e75"), "H": Color("ede3d2"), "s": Color("f7be73"), "S": Color("846d4a"),
	"r": FightFx.BLOOD[1], "R": FightFx.BLOOD[0]}
const SPIKE_SINK := 4
## Riding on, the war band sees him off: up to SEE_OFF_MAX of them in a
## line SEE_OFF_GAP apart, SEE_OFF_SIDE beside his way out SEE_OFF_AT
## (walked) from the fire. He rides by within SEE_OFF_NEAR: they call out;
## SEE_OFF_GONE past them, they go to their post (_men_stay).
const SEE_OFF_AT := 22.0
const SEE_OFF_GAP := 1.5
const SEE_OFF_SIDE := 2.2
const SEE_OFF_MAX := 10
const SEE_OFF_NEAR := 9.0
const SEE_OFF_GONE := 22.0
## Riding on after a fall at the camp: Harl's word this long out of the
## village.
const LUCKY_AFTER := 7.0
## Neskon's word on his valley: this long out of the village (s), held up
## this long.
const VALLEY_AFTER := 10.0
const VALLEY_HOLD := 5.0
## Who came here with the lord, not of the village born: a spearman of
## theirs who stays says it is his home now, not that his mother is here.
const NOT_BORN_HERE := ["Bram", "Ilse", "Tobin", "Marit", "Jon", "Ulf", "Wido", "Gerd", "Alma", "Rike", "Lenz"]
## Words for counts in lines ("Four men?").
const COUNT_WORDS := ["No", "One", "Two", "Three", "Four", "Five", "Six", "Seven", "Eight", "Nine", "Ten"]
const ORDINALS := ["first", "second", "third", "fourth", "fifth"]
## A spearman fallen this near the camp counts as fallen in the attack.
const FALLEN_NEAR := 70.0
## Riding on: his own road home (the user, 2026-12-15: the outlaws sat on
## it) - over the river, past the outlaws' burned camp (passed within
## CAMP_PASS of its middle), to the edge of the valley past it: the open
## ground farthest from the fire within OUT_FAN of straight on (fire to
## camp), at least OUT_PAST beyond the camp. No camp: toward the rim, not
## back the way he came (OUT_OFF_ROAD_IN from the road in's start), at
## least OUT_MIN out. There within EXIT_NEAR the chapter ends.
const CAMP_PASS := 18.0
const OUT_FAN := 60.0
const OUT_PAST := 20.0
const OUT_OFF_ROAD_IN := 70.0
const OUT_MIN := 50.0
const EXIT_NEAR := 8.0
## The edge arrow's way is worked out again once the lord moved this far.
const WAY_AGAIN := 6.0
const EVERY := 0.25

var story: RoadHome
var level: Chapter1
var map: Land
var camp: OutlawCamp
## The outlaws' band at the camp; their captain bound and the captive
## (figures of their own); the spike once it stands.
var band: Outlaws.Band
var captain: Travellers
var captive: Travellers
var spike: MeshInstance3D
## The march: the band ready, the argument had, the lord at the camp; their
## captain taken.
var _argued := false
var _arrived := false
var _taken := false
var _alarm_barked := false
## Felled at the camp: being carried home; how often.
var _carrying := false
var falls := 0
## The edge arrow's way, where it was worked out from and to.
var _way := PackedVector3Array()
var _way_from := Vector2.INF
var _way_to := Vector2.INF
## Wido leading (a figure of his own while he does), how far along; his
## speaker; his way from the village's edge to short of the camp, and how
## far along it each of its points lies.
var guide: Travellers
var _guiding := Guide.NONE
var _guide_v: RoadHome.Voice
var _route := PackedVector2Array()
var _route_at := PackedFloat32Array()
## He has stopped short of the camp and said so (the men's word on how it
## lies waits for it).
var _guide_said := false
## Riding on: where the valley is left; the burned camp passed on the way.
var _exit := Vector2.INF
var _passed := false
## Generic speakers for spearmen who are not Harl or Odo (by man).
var _voices := {}
## What the chapter remembers of the attack (docs/chapter_1_choices.md):
## the war band's men by the lord as he came up to the camp the last time
## (-1: never), whether they slept then (by night), and the band's men
## fallen in the attack - the men watched (last seen where) to count them.
var marched := -1
var by_night := false
var men_lost := 0
var _band_seen := {}
## Done: the chapter's end reached (for probes).
var ended := false
var _rng := RandomNumberGenerator.new()


func setup(p_story: RoadHome) -> void:
	story = p_story
	level = story.level
	map = story.map
	_rng.seed = map.generator.settings.world_seed + 7311
	level.player.fell.connect(_on_fell)


## The quest (a coroutine of its own: RoadHome starts it and goes on).
func run() -> void:
	if story.camp == null:
		push_warning("Assault: no outlaws' camp on this map - no attack, no end")
		return
	camp = story.camp
	var dev := ""
	if level.args.has("assault"):
		dev = String(level.args.assault)
		if dev == "":
			dev = "march"
		await _dev_start(dev)
	while not (story.flee != null and story.flee.camp_known):
		await get_tree().create_timer(EVERY, false).timeout
	if dev not in ["judge", "ride"]:
		_spawn()
		if dev == "camp":
			await _dev_at_camp()
		await _march()
		await _after_fight()
	if dev != "ride":
		await _judgment()
	await _ride_on()
	await _end()


# ---------------------------------------------------------------------------
# The march
# ---------------------------------------------------------------------------

## The band at the camp (asleep by night: the hour told first), the captive
## at his stake.
func _spawn() -> void:
	var ol := level.outlaws
	ol.time_of_day = level.day_night.time_of_day
	band = ol.spawn_band(OUTLAWS, camp.leader, camp.posts(OUTLAWS - 1), Array(camp.sleep))
	ol.leader_down.connect(_on_leader_down)
	ol.alarmed.connect(_on_alarmed)
	captive = _figure("Captive", CAPTIVE, camp.captive, camp.captive - camp.captive_face)


## The war band's goal, kept up to date until their captain is taken: the
## argument once the band is ready (in the village), the arrow, the hints,
## the camp's name tag.
func _march() -> void:
	story.arrow.push(OWNER, _way_to_camp)
	# SmithsFlee's scout labels the camp already (until it falls quiet); ours
	# only stands in for it when that never ran (dev starts).
	if not story.prompts.has(SmithsFlee.CAMP_KEY):
		story.prompts.put("camp", CAMP_LABEL, func() -> Variant:
			var near := level.player.map_position().distance_to(camp.site) < LABEL_NEAR
			return Vector3(camp.site.x, map.generator.surface_at(camp.site) + 2.4, camp.site.y) if near and not _taken else null, 0.0)
	while not _taken:
		_watch_band()
		var men := _band_men()
		var d := level.player.map_position().distance_to(camp.site)
		# (Wido leading him: once he has stopped and said so; felled: once
		# he is home.)
		if not _arrived and d < ARRIVE and not _carrying and not (_guiding in [Guide.LEAD, Guide.THERE] and not _guide_said and _with_guide()):
			_arrived = true
			_arrival_bark()
		_show_goal(men)
		if men >= BAND and not _argued and not _arrived and story.in_village() and not story.talk.busy():
			_argued = true
			story.hud.hint("", OWNER)
			await _argument()
			continue
		_hint(men, d)
		await get_tree().create_timer(EVERY, false).timeout
	_watch_band()
	_show_goal(_band_men())
	story.arrow.release(OWNER)
	story.prompts.remove("camp")
	story.hud.hint("", OWNER)


## The war band's men (Harl and Odo aside) watched while the attack is on:
## one gone from the spearmen (dead) last seen within FALLEN_NEAR of the
## camp fell in it (men_lost).
func _watch_band() -> void:
	var sp := map.spearmen()
	for s: Spearmen.Spearman in _band_seen.keys():
		if sp.index_of(s) < 0:
			if (_band_seen[s] as Vector2).distance_to(camp.site) < FALLEN_NEAR:
				men_lost += 1
			_band_seen.erase(s)
	var companions := story._men()
	for i in sp.count():
		if not companions.has(i):
			_band_seen[sp.man(i)] = sp.man(i).pos


func _show_goal(men: int) -> void:
	story.goal(OWNER, GOAL, [
		[BAND_STEP % [mini(men, BAND), BAND], men >= BAND],
		[MARCH_STEP, _arrived],
		[CAPTAIN_STEP, _taken],
	])


## The spearmen of the war band: all but Harl and Odo.
func _band_men() -> int:
	return map.spearmen().count() - story._men().size()


## Of them, those following the lord.
func _following() -> int:
	var sp := map.spearmen()
	var companions := story._men()
	var n := 0
	for i in sp.count():
		if not companions.has(i) and sp.man(i).charge == level.player:
			n += 1
	return n


func _hint(men: int, d: float) -> void:
	var text := ""
	var rank := 0
	if story.talk.busy():
		text = ""
	elif d < HINT_NEAR and not band.broken:
		text = ATTACK_HINT
		rank = 1
	elif story.in_village() and men < BAND:
		text = _train_hint()
	elif story.in_village() and _argued and _following() < mini(men, BAND):
		text = FOLLOW_HINT
	elif _guiding == Guide.WAIT:
		text = GUIDE_HINT
	elif _guiding == Guide.LEAD and not _ahead_of_guide():
		text = LEAD_HINT
	elif _argued and not _arrived and not story.in_village():
		text = MARCH_HINT
	if story.hud.hint_of(OWNER) != text:
		story.hud.hint(text, OWNER, rank)


## More men for the band: as TrainMen's hints (the camp, a trainer at it,
## spearmen queued, what holds them up).
func _train_hint() -> String:
	var vg := map.villagers()
	var tc: PlacedBuilding = null
	for b: PlacedBuilding in map.village().buildings:
		if b.def_id == "training_camp" and level.construction.site_info(b).is_empty():
			tc = b
	if tc == null:
		return TrainMen.CAMP_HINT
	if vg.drill_rate.is_valid() and float(vg.drill_rate.call(tc)) <= 0.0:
		return TrainMen.TRAINER_HINT
	var queued := 0
	for b: PlacedBuilding in vg.train_orders:
		queued += int(vg.train_orders[b].get("queued", 0))
	if queued == 0:
		return TrainMen.QUEUE_HINT
	match String(vg.training_info(tc).waiting):
		"villager":
			return TrainMen.NOBODY_HINT
		"wood":
			return TrainMen.WOOD_HINT % int(Villagers.SPEAR_COST.wood)
		"trainer":
			return TrainMen.TRAINER_HINT
	return ""


## Harl and Odo's word, the band ready: called over (from the training
## camp, or wherever he sent them), day against night, sent back. No
## choice is asked. One of them left: his word alone, short; none: Wido's.
func _argument() -> void:
	await story.talk.take_floor()
	var sp := map.spearmen()
	await sp.come_over(story._men(), level.player)
	if story._men().size() >= 2 and story._companion(0) != story._companion(1):
		await story._say(0, "The men are ready, my lord.")
		await story._say(1, "Then we go by night.")
		await story._say(1, "They'll be asleep.")
		await story._say(0, "The beasts won't be.")
		await story._say(0, "By day. We see what we strike.")
		await story._say(1, "And they see us coming.")
		await story._say(0, "Day or night. Your call.")
	else:
		await story._say(0, "The men are ready, my lord.")
		await story._say(0, "By night they sleep. By day we see.")
		await story._say(0, "Day or night. Your call.")
	var wido := await _guide_word()
	story.talk.end()
	for i in story._men():
		sp.send_back(i)
	if wido and _guide_out():
		_lead()


## The edge arrow's way to the camp: to Wido while he waits or leads (and
## the lord is not by him); else once the band is ready and they had their
## word, or once he is out of the village; none once he is there.
func _way_to_camp() -> PackedVector3Array:
	if _taken:
		return PackedVector3Array()
	if _guiding == Guide.WAIT or (_guiding == Guide.LEAD and not _ahead_of_guide()):
		var t: Travellers.Traveller = guide.people_list[0]
		if t.pos.distance_to(level.player.map_position()) < GUIDE_WAIT:
			return PackedVector3Array()
		return _way_ahead(t.pos)
	if _arrived or not (_argued or not story.in_village()):
		return PackedVector3Array()
	return _way_ahead(camp.site)


## The way from the lord to `to` (worked out again as he moves on, or it
## does), from the point of it nearest him.
func _way_ahead(to: Vector2) -> PackedVector3Array:
	var lord := level.player.map_position()
	if not _way_to.is_finite() or to.distance_to(_way_to) > 2.0 or lord.distance_to(_way_from) > WAY_AGAIN:
		_way_to = to
		_way_from = lord
		_way = story._path3(lord, to)
	var best := 0
	var best_d := INF
	for i in _way.size():
		var d := Vector2(_way[i].x, _way[i].z).distance_squared_to(lord)
		if d < best_d:
			best_d = d
			best = i
	return _way.slice(best)


## Coming up to the camp: how it lies (asleep or awake). Fewer of the war
## band with him than it asked for (BAND): first Harl's doubt ("Four men?
## Gods help us."). Who came and the hour are remembered (marched,
## by_night: the judgment, the Chronicle).
func _arrival_bark() -> void:
	marched = _by_lord()
	by_night = level.outlaws.asleep(band)
	if marched < BAND and _speaker(0) != null:
		var doubt := "Just us? Gods help us." if marched == 0 else \
			"%s %s? Gods help us." % [_count_word(marched), "man" if marched == 1 else "men"]
		_bark(0, doubt)
		await get_tree().create_timer(_hold(doubt) + 0.3, false).timeout
		if _taken:
			return
	if by_night:
		_bark(1, "They're asleep. Quiet now.")
	else:
		_bark(0, "They're awake. Stay close.")


## The war band's men (Harl and Odo aside) by the lord: following him, or
## within CARRIED of him.
func _by_lord() -> int:
	var sp := map.spearmen()
	var companions := story._men()
	var me := level.player.map_position()
	var n := 0
	for i in sp.count():
		if not companions.has(i) and (sp.man(i).charge == level.player or sp.man(i).pos.distance_to(me) < CARRIED * 0.5):
			n += 1
	return n


## "Four" for 4 (as a word up to ten).
static func _count_word(n: int) -> String:
	return COUNT_WORDS[n] if n >= 0 and n < COUNT_WORDS.size() else str(n)


func _on_alarmed(b: Outlaws.Band) -> void:
	if b != band or _alarm_barked or _taken:
		return
	_alarm_barked = true
	_bark(0, "They've seen us!")


func _on_leader_down(b: Outlaws.Band, _at: Vector2) -> void:
	if b != band or _taken:
		return
	_taken = true
	camp.fall_quiet()
	_bark(1, "Their captain's down!")


# ---------------------------------------------------------------------------
# Wido leads
# ---------------------------------------------------------------------------

## Wido's speaker on his village figure (null: he is not one of the
## village, or gone).
func _guide_voice() -> RoadHome.Voice:
	if story._villager(GUIDE) < 0:
		return null
	if _guide_v == null or not is_instance_valid(_guide_v):
		var v: RoadHome.Voice = story.flee._villager_voice(GUIDE) if story.flee else null
		_guide_v = v if v else _voice_for(Smiths.APPRENTICE, null)
	return story._figure_voice(GUIDE, _guide_v)


## Wido comes up (the floor held) and offers to lead; his speaker, null if
## he is not there.
func _guide_word() -> RoadHome.Voice:
	var v := _guide_voice()
	if v == null:
		return null
	v = await story._comes_up(GUIDE, v)
	if v == null:
		return null
	await story.talk.say(v, "I'll lead you there.")
	await story.talk.say(v, "Come when you're ready.")
	return v


## Wido's figure takes over from the villager (his own out of sight where
## he stands) and walks to the village's edge on the way. False: no way
## there to lead (the villager let go).
func _guide_out() -> bool:
	var vg := map.villagers()
	var i := story._villager(GUIDE)
	if i < 0 or not _plan_route():
		story._let_go(GUIDE)
		return false
	var at := vg.worker(i).pos
	if not vg.story_send(i, at, camp.site - at, true, false):
		story._let_go(GUIDE)
		return false
	vg.worker(i).sprite.visible = false
	guide = _figure("Guide", Smiths.APPRENTICE, at, at + (at - camp.site))
	var t: Travellers.Traveller = guide.people_list[0]
	guide.follow()
	guide.order_go(t, _route[0])
	_guiding = Guide.WAIT
	story.prompts.put("guide", GUIDE, t.sprite, 1.9)
	return true


## Wido's way: from GUIDE_EDGE out of the village (walked from the fire)
## to his stop short of the camp's middle (_lookout). False: none, or too
## short.
func _plan_route() -> bool:
	var fp := map.fire_position()
	var fire := Vector2(fp.x, fp.z)
	var way := map.player_paths.path(fire, camp.site)
	if way.size() < 2 or way[way.size() - 1].distance_to(camp.site) > 5.0:
		return false
	way.insert(0, fire)
	var acc := PackedFloat32Array([0.0])
	for k in range(1, way.size()):
		acc.append(acc[k - 1] + way[k - 1].distance_to(way[k]))
	var from := GUIDE_EDGE
	var to := acc[acc.size() - 1] - _lookout(way, acc)
	if to < from + 10.0:
		return false
	_route = PackedVector2Array([_at_walked(way, acc, from)])
	_route_at = PackedFloat32Array([0.0])
	for k in way.size():
		if acc[k] > from and acc[k] < to:
			_route.append(way[k])
			_route_at.append(acc[k] - from)
	_route.append(_at_walked(way, acc, to))
	_route_at.append(to - from)
	return true


## How far short of the camp's middle (walked) Wido stops on `way` (see
## LOOKOUT; metre by metre).
func _lookout(way: PackedVector2Array, acc: PackedFloat32Array) -> float:
	var total := acc[acc.size() - 1]
	var r := _ruin_r()
	var d := LOOKOUT_MAX
	while d >= LOOKOUT_MIN:
		var p := _at_walked(way, acc, total - d)
		var mask := map.sight_mask(PackedVector2Array([p]))
		if mask.is_empty():
			break
		if _clear_of_nests(p) and not map.unseen_near(mask, camp.site, r):
			return d
		d -= 1.0
	d = LOOKOUT
	while d <= LOOKOUT_MAX:
		if _clear_of_nests(_at_walked(way, acc, total - d)):
			return d
		d += 1.0
	return LOOKOUT


## The ruin's reach from the camp's middle (its gaps; CAMP_SEEN at least).
func _ruin_r() -> float:
	var r := CAMP_SEEN
	for g in camp.gaps:
		r = maxf(r, g.distance_to(camp.site))
	return r


## No nest within NEST_OFF of `p`.
func _clear_of_nests(p: Vector2) -> bool:
	for n in map.nests().list():
		if n.pos.distance_to(p) < NEST_OFF:
			return false
	return true


## The lord sees the ruin from where he is (FogOfWar's line of sight; no
## fog of war: once he is near enough to).
func _ruin_seen() -> bool:
	var me := level.player.map_position()
	var r := _ruin_r()
	if me.distance_to(camp.site) > FogOfWar.SIGHT_PLAYER + r + 1.0:
		return false
	var mask := map.sight_mask(PackedVector2Array([me]))
	return mask.is_empty() or not map.unseen_near(mask, camp.site, r)


## The point `d` along `way` (walked; `acc`: how far along each of its
## points lies).
static func _at_walked(way: PackedVector2Array, acc: PackedFloat32Array, d: float) -> Vector2:
	for k in range(1, way.size()):
		if acc[k] >= d:
			var seg := acc[k] - acc[k - 1]
			return way[k - 1].lerp(way[k], (d - acc[k - 1]) / seg if seg > 0.0 else 1.0)
	return way[way.size() - 1]


## Wido at the village's edge until the lord comes up to him; then on along
## his way, a few steps ahead at a time, standing while the lord is behind;
## short of the camp he stops (and says so). Over once their captain is
## taken, or the lord fell (_guide_home).
func _lead() -> void:
	var t: Travellers.Traveller = guide.people_list[0]
	var end := _route_at[_route_at.size() - 1]
	var s := 0.0
	var held := false
	while _guiding in [Guide.WAIT, Guide.LEAD] and not _taken and is_instance_valid(guide):
		var far := t.pos.distance_to(level.player.map_position())
		if _guiding == Guide.WAIT:
			if far < GUIDE_MEET and t.path_i >= t.path.size() and not story.talk.busy():
				_guiding = Guide.LEAD
				story.prompts.remove("guide")
				_guide_bark(t, "This way.")
		elif far > GUIDE_WAIT and not _ahead_of_guide():
			if not held:
				held = true
				guide.order_go(t, t.pos)
		else:
			var goal := _at_walked(_route, _route_at, s)
			if t.pos.distance_to(goal) < GUIDE_AHEAD * 0.5:
				if s >= end:
					_guiding = Guide.THERE
					break
				s = minf(s + GUIDE_AHEAD * 0.5, end)
				guide.order_go(t, _at_walked(_route, _route_at, s))
			elif held:
				guide.order_go(t, goal)
			held = false
		await get_tree().create_timer(EVERY, false).timeout
	if _guiding != Guide.THERE:
		return
	# At his stop, he says so once the lord by him sees the ruin too (or
	# has gone on past him).
	while not _taken and is_instance_valid(guide) and not (t.path_i >= t.path.size() and \
			((_with_guide() and _ruin_seen()) or _ahead_of_guide())):
		await get_tree().create_timer(EVERY, false).timeout
	if _taken or not is_instance_valid(guide):
		_guide_said = true
		return
	_guide_bark(t, "There. Their camp.")
	await get_tree().create_timer(_hold("There. Their camp.") + 0.4, false).timeout
	# No man with the lord to say how it lies (_arrival_bark): Wido does.
	if is_instance_valid(guide) and not _taken and _speaker(0) == null:
		var how := "They're asleep." if level.outlaws.asleep(band) else "They're awake."
		_guide_bark(t, how)
		await get_tree().create_timer(_hold(how) + 0.4, false).timeout
	if is_instance_valid(guide) and not _taken:
		_guide_bark(t, "I'll wait here.")
		await get_tree().create_timer(_hold("I'll wait here.") + 0.4, false).timeout
	_guide_said = true


## The lord by Wido (within GUIDE_WAIT of his figure).
func _with_guide() -> bool:
	return is_instance_valid(guide) and \
		guide.people_list[0].pos.distance_to(level.player.map_position()) < GUIDE_WAIT


## The lord gone on past Wido, nearer the camp than he is (he walks on to
## his stop then, not waiting; the arrow points to the camp).
func _ahead_of_guide() -> bool:
	if not is_instance_valid(guide):
		return true
	var me := level.player.map_position()
	return not _with_guide() and me.distance_to(camp.site) < guide.people_list[0].pos.distance_to(camp.site)


## Wido shouts it (nothing stops for it).
func _guide_bark(t: Travellers.Traveller, text: String) -> void:
	if is_instance_valid(guide) and t.voice:
		story.talk.bark(t.voice, text, _hold(text))


## How long a shout stays up.
static func _hold(text: String) -> float:
	return RoadHome.BARK_HOLD + RoadHome.BARK_PER_CHAR * text.length()


## Wido home: the villager's own figure again at `at` (where his stood, if
## not given), back at his work; his figure gone.
func _guide_home(at := Vector2.INF) -> void:
	_guiding = Guide.HOME
	story.prompts.remove("guide")
	if guide == null or not is_instance_valid(guide):
		return
	var t: Travellers.Traveller = guide.people_list[0]
	var i := story._villager(GUIDE)
	if i >= 0:
		var vg := map.villagers()
		var p := at if at.is_finite() else t.pos
		vg.story_send(i, map.player_paths.walkable_position(p), p - level.player.map_position(), true, false)
		vg.story_release(i)
	guide.queue_free()
	guide = null


# ---------------------------------------------------------------------------
# After the fight
# ---------------------------------------------------------------------------

## The band broken: their captain's words where he lies, bound; the captive
## cut loose and his; both follow the lord home.
func _after_fight() -> void:
	var ol := level.outlaws
	var waited := 0.0
	while ol.standing(band) > 0 and waited < SETTLE:
		await get_tree().create_timer(EVERY, false).timeout
		waited += EVERY
	await get_tree().create_timer(AFTER, false).timeout
	# Fewer than the band asked for, and it was enough: Odo says so.
	if marched >= 0 and marched < BAND:
		_bark(1, "Just us. And it was enough." if marched == 0 else "%s was enough." % _count_word(marched))
	story.goal(OWNER, HOME_GOAL, [[FREE_STEP, false], [LEAD_STEP, false]])
	var leader := band.leader
	# Ride up to him (he lies where he was beaten).
	story.prompts.put("captain", CAPTAIN.name, leader.sprite, 1.0)
	while level.player.map_position().distance_to(leader.pos) > TALK_NEAR or story.talk.busy():
		_set_hint("" if story.talk.busy() else CAPTAIN_HINT)
		await get_tree().create_timer(EVERY, false).timeout
	_set_hint("")
	story.prompts.remove("captain")
	await story.talk.take_floor()
	var voice := _voice_for(CAPTAIN, leader.sprite)
	# No man by the lord: the captain's words alone (the lord's no a pause).
	var alone := _speaker(0) == null
	await _said(0, "Their captain. Alive.")
	await story.talk.say(voice, "Alone? Then finish it." if alone else "Then finish it.")
	if alone:
		await story.talk.pause(1.2)
	await _said(1, "Not here. The village judges you.")
	await story.talk.say(voice, "You think we're the worst out here?")
	await story.talk.say(voice, "We ran from worse.")
	await _said(0, "From what?")
	await story.talk.say(voice, "Our lord fell. His army didn't.")
	await story.talk.say(voice, "It's coming back. This way.")
	await _said(0, "Bind him.")
	story.talk.end()
	# Bound: on his feet, a figure of his own from here on.
	var at := leader.pos
	ol.remove(leader)
	voice.queue_free()
	captain = _figure("Captain", CAPTAIN, at, at - (level.player.map_position() - at))
	# The captive, tied at his stake: the lord rides up, he is cut loose.
	var neskon := captive.people_list[0]
	story.prompts.put("captive", "Captive", neskon.sprite, 1.9)
	while level.player.map_position().distance_to(neskon.pos) > NEAR or story.talk.busy():
		_set_hint("" if story.talk.busy() else CAPTIVE_HINT)
		await get_tree().create_timer(EVERY, false).timeout
	_set_hint("")
	story.prompts.remove("captive")
	await story.talk.take_floor()
	alone = _speaker(1) == null
	await _said(1, "Cut him loose.")
	await story.talk.say(neskon.voice, "You beat them? Alone?" if alone else "You beat them? All of them?")
	await _said(0, "Who are you?")
	await story.talk.say(neskon.voice, "Neskon. From over the hills.")
	await story.talk.say(neskon.voice, "My father sent me for help.")
	await story.talk.say(neskon.voice, "They caught me on the road.")
	await story.talk.say(neskon.voice, "The beasts are in our valley too.")
	await story.talk.say(neskon.voice, "My people are waiting.")
	story.talk.end()
	captive.follow()
	captain.follow()
	await _lead_home()


## Home with them (both on foot behind him, and Wido): the arrow to the
## fire, a word if they fall behind.
func _lead_home() -> void:
	var fp := map.fire_position()
	var fire := Vector2(fp.x, fp.z)
	var cap := captain.people_list[0]
	_guiding = Guide.HOME
	if is_instance_valid(guide):
		story.prompts.remove("guide")
		guide.clear_orders()
	story.arrow.push(OWNER, func() -> PackedVector3Array:
		return PackedVector3Array() if story.in_village() else _way_ahead(fire))
	var lag := false
	while not (story.in_village() and cap.pos.distance_to(fire) < RoadHome.IN_VILLAGE):
		story.goal(OWNER, HOME_GOAL, [[FREE_STEP, true], [LEAD_STEP, false]])
		var far := cap.pos.distance_to(level.player.map_position()) > RoadHome.LAG
		if far and not lag:
			lag = true
			_bark(0, "They can't keep up, my lord!", true)
			_set_hint(LAG_HINT)
		elif not far and lag:
			lag = false
			_set_hint("")
		await get_tree().create_timer(EVERY, false).timeout
	_set_hint("")
	story.arrow.release(OWNER)
	story.goal(OWNER, HOME_GOAL, [[FREE_STEP, true], [LEAD_STEP, true]])
	if is_instance_valid(guide):
		var w: Travellers.Traveller = guide.people_list[0]
		var me := level.player.map_position()
		_guide_home(w.pos if w.pos.distance_to(fire) < RoadHome.IN_VILLAGE else me + (me - fire).normalized() * 3.0)


# ---------------------------------------------------------------------------
# The judgment
# ---------------------------------------------------------------------------

## In the village: the captain led to the fire, the folk round him, Hedda
## and Ulf come up; the lord leaves it to them. To black: his head on a
## spike at the village's edge.
func _judgment() -> void:
	await story.talk.take_floor()
	story.hud.goal_done(OWNER)
	var fp := map.fire_position()
	var fire := Vector2(fp.x, fp.z)
	var cap := captain.people_list[0]
	var lord := level.player.map_position()
	var side := (lord - fire).normalized() if lord.distance_to(fire) > 0.5 else Vector2.DOWN
	var dock := map.player_paths.walkable_position(fire + side.rotated(1.1) * DOCK)
	captain.order_go(cap, dock)
	var crowd := _gather(dock)
	var hedda := await story._comes_up(RoadHome.KEEPER.name, story.keeper_voice())
	var ulf := await _smith()
	await _line(hedda, null, "Their captain.")
	await _line(ulf, hedda, "He took our iron. Twice." if ulf else "He took the smiths' iron.")
	await _line(hedda, ulf, "He burned our homes.")
	# What else is laid at his door: the dead at the wagon (named by one of
	# the travellers), the war band's fallen.
	var mourner := await _wagon_dead()
	if men_lost > 0:
		await _line(hedda, ulf, "%s of ours died for this." % _count_word(men_lost))
	# The lord says nothing: he leaves it to them.
	await _line(hedda, ulf, "What's to be done, my lord?")
	await story.talk.pause(1.2)
	await _line(ulf, hedda, "He leaves it to us.")
	await _line(ulf, hedda, "His head.")
	await _line(hedda, ulf, "On a spike. For all to see.")
	# Felled at his camp once, the lord came again.
	if falls > 0:
		await story.talk.say(cap.voice, "You came back. Stubborn.")
	await story.talk.say(cap.voice, "Get it over with.")
	story.talk.end()
	# The floor kept through the black (no other word cuts in).
	await story.talk.take_floor()
	level.cutscene(true)
	await story.hud.fade(true, 1.6)
	(level.audio as AudioManager).hit_at(cap.pos)
	_place_spike()
	captain.queue_free()
	captain = null
	for i in crowd:
		map.villagers().story_release(i)
	story._let_go(RoadHome.KEEPER.name)
	story._let_go(SMITH)
	if mourner != "":
		story._let_go(mourner)
	_exit = _way_out() # (worked out in the dark: a moment's work)
	# The light comes back on the spike (the view eases over in the dark),
	# rests there, then goes back to the lord - the user, 2026-12-15: "I
	# never even saw it proper!"
	var rig := level.rig
	var at := Vector2(spike.global_position.x, spike.global_position.z) if is_instance_valid(spike) else Vector2.INF
	var t := 0.0
	var dark := 1.4
	var faded := false
	rig.unframe()
	while at.is_finite() and t < dark + SPIKE_LOOK * (0.3 if story.talk.auto else 1.0):
		# (A cutscene: nothing lets go of it - a mouse resting at the
		# screen's edge would.)
		if rig.panned_off():
			rig.unframe()
		rig.frame(at, SPIKE_LOW)
		if t >= dark and not faded:
			faded = true
			story.hud.fade(false, 1.8) # (not awaited: the view stays on it meanwhile)
		await get_tree().process_frame
		t += get_process_delta_time()
	rig.unframe()
	if faded:
		await get_tree().create_timer(maxf(0.0, dark + 1.8 - t), false).timeout
	else:
		await get_tree().create_timer(maxf(0.0, dark - t), false).timeout
		await story.hud.fade(false, 1.8)
	level.cutscene(false)
	story.talk.end()


## One of the travellers saved at the wagon names those who died there
## (RoadHome.wagon_lost), come up to the lord: "For Marit. And Tobin." None
## of them left in the village: Harl says it. Who came up ("": nobody).
func _wagon_dead() -> String:
	var lost: Array[String] = story.wagon_lost
	if lost.is_empty():
		return ""
	var who := story.wagon_survivor()
	var v: RoadHome.Voice = null
	if who != "":
		v = await story._comes_up(who, story.traveller_voice(who))
	if v == null:
		await story._say(0, "And the travellers at the wagon.")
		return ""
	var line := "For %s." % lost[0]
	for k in range(1, lost.size()):
		line += " %s%s." % ["And " if k == lost.size() - 1 else "", lost[k]]
	await story.talk.say(v, line)
	return who


## The village's folk gather round `dock` to see (CROWD at most, Hedda and
## Ulf aside: they come up to the lord): their indices.
func _gather(dock: Vector2) -> Array[int]:
	var vg := map.villagers()
	var out: Array[int] = []
	var i := 0
	while vg.worker(i) != null and out.size() < CROWD:
		var w := vg.worker(i)
		if w.name not in [RoadHome.KEEPER.name, SMITH]:
			var a := TAU * out.size() / float(CROWD) + 0.4
			var at := map.player_paths.walkable_position(dock + Vector2.from_angle(a) * RING)
			if vg.story_send(i, at, dock, false, false):
				out.append(i)
		i += 1
	return out


## Ulf, the master smith, come up to the lord (null: he is not one of the
## village, or gone).
func _smith() -> RoadHome.Voice:
	if story._villager(SMITH) < 0:
		return null
	var m: Travellers.Traveller = story.smiths.master() if story.smiths else null
	var v: RoadHome.Voice = m.voice if m else _voice_for(Smiths.MASTER, null)
	return await story._comes_up(SMITH, v)


## The head on its spike: by the road in at the village's edge (SPIKE_AT
## from the fire, beside the road on the camera's side where it can be), on
## open ground, no tree by it or in front of it if there is such a place.
## There for the rest of the game.
func _place_spike() -> void:
	var v := map.village()
	var fp := map.fire_position()
	var fire := Vector2(fp.x, fp.z)
	var paths := map.player_paths
	var yaw := deg_to_rad(Chapter1.START_YAW)
	var to_cam := Vector2(sin(yaw), cos(yaw))
	var at := Vector2.INF
	var second := Vector2.INF # (open, but a tree in the way)
	if not v.road_in_line.is_empty():
		for dist: float in SPIKE_AT:
			var t := 1.0
			while t > 0.3 and (v.road_in_at(t)[0] as Vector2).distance_to(fire) < dist:
				t -= 0.002
			var on: Array = v.road_in_at(t)
			var side: Vector2 = (on[1] as Vector2).orthogonal()
			if side.dot(to_cam) < 0.0:
				side = -side
			for s: float in [1.0, -1.0]:
				var q: Vector2 = (on[0] as Vector2) + side * s * SPIKE_SIDE
				if not _open(q):
					continue
				if _in_sight(q, to_cam):
					at = q
					break
				if not second.is_finite():
					second = q
			if at.is_finite():
				break
	if not at.is_finite():
		at = second
	if not at.is_finite():
		at = paths.walkable_position(fire + to_cam.rotated(0.8) * float(SPIKE_AT[0]))
	spike = v.place_item("spike", at, _rng.randf_range(-0.6, 0.6))
	spike.name = "Spike"
	_set_head(spike, SPIKE_HEAD)


## The captain's head (`rows`: SPIKE_HEAD) on the point of `on`: a sprite in
## the figures' own pixels, lit and outlined as they are, SPIKE_SINK of its
## rows below the point.
static func _set_head(on: MeshInstance3D, rows: Array) -> void:
	var img := Image.create_empty((rows[0] as String).length() + 2, rows.size() + 2, false, Image.FORMAT_RGBA8)
	for y in rows.size():
		var row: String = rows[y]
		for x in row.length():
			if SPIKE_INK.has(row[x]):
				img.set_pixel(x + 1, y + 1, SPIKE_INK[row[x]])
	var s := Sprite3D.new()
	s.name = "Head"
	s.texture = ImageTexture.create_from_image(Villagers.outlined(img, img.get_width(), img.get_height()))
	s.pixel_size = CameraController.SPRITE_PIXEL
	s.centered = false
	s.offset = Vector2(-img.get_width() * 0.5, -SPIKE_SINK)
	s.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	s.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	s.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
	s.shaded = true
	s.double_sided = true
	Villagers.lit(s)
	var tip: Vector3 = BuildingGen.item("spike").get_meta("tip")
	s.position = tip
	s.scale = Vector3.ONE / on.scale # (the spike is scaled, a sprite's pixel not)
	on.add_child(s)


## No tree right by the spike at `q`, nor on the camera's side of it
## (`to_cam`) where its trunk would hide the head.
func _in_sight(q: Vector2, to_cam: Vector2) -> bool:
	for tree: Vector2 in map.find_props("tree", q + to_cam * SPIKE_CLEAR.y * 0.5, SPIKE_CLEAR.y):
		var off := tree - q
		var toward := off.dot(to_cam)
		if toward > -SPIKE_CLEAR.x and toward < SPIKE_CLEAR.y and absf(off.dot(to_cam.orthogonal())) < SPIKE_CLEAR.x:
			return false
	return true


## Open ground for the spike: walkable, dry, off the road, clear of the
## buildings.
func _open(q: Vector2) -> bool:
	var gen := map.generator
	if map.player_paths.walkable_position(q).distance_to(q) > 0.3 or gen.is_water(q, 0.4):
		return false
	if gen.road_distance(q) < 1.2:
		return false
	for b: PlacedBuilding in map.village().buildings:
		if is_instance_valid(b.node) and Vector2(b.node.global_position.x, b.node.global_position.z).distance_to(q) < 3.0:
			return false
	return true


# ---------------------------------------------------------------------------
# Riding on
# ---------------------------------------------------------------------------

## Hedda and Ulf lead the village now; the captive shows the way on. The
## spearmen stay; Harl, Odo and the captive follow the lord out of the
## valley.
func _ride_on() -> void:
	await get_tree().create_timer(2.5, false).timeout
	await story.talk.take_floor()
	# Harl and Odo go with him: called over, wherever he sent them (they
	# walk up while the others talk).
	var sp := map.spearmen()
	for i in story._men():
		sp.call_over(i, level.player)
	# One of the war band comes too: he has his say on staying.
	var stayer := _stayer()
	if stayer:
		sp.call_over(sp.index_of(stayer), level.player)
	var hedda := await story._comes_up(RoadHome.KEEPER.name, story.keeper_voice())
	var ulf := await _smith()
	var neskon := captive.people_list[0]
	await _line(hedda, ulf, "So you ride on.")
	# The promise kept (the homecoming's "Will you stay?" - "Until you are
	# safe."; the user, 2026-12-15: riding on must not go without saying).
	await story.talk.say(level.player, "You are safe now.")
	await _line(hedda, ulf, "You kept your word.")
	# The war band all came home.
	if marched > 0 and men_lost == 0 and ulf:
		await story.talk.say(ulf, "Not one of ours lost.")
	# The village owes him (the user, 2026-12-15: meta progression - the
	# villages he helped; the Chronicle keeps it: _chronicle).
	await _line(hedda, ulf, "We owe you, my lord.")
	await _line(ulf, hedda, "Send word, and we come.")
	await _line(ulf, hedda, "We'll lead them. Hedda and I." if ulf and hedda else "We'll lead them.")
	await _line(hedda, ulf, "People must group up.")
	await _line(ulf, hedda, "Grim times ahead.")
	# The smiths' folk who ran to the reed folk, never fetched.
	var gerd := await _kin_left()
	# The way out: on along his own road, past the outlaws' burned camp.
	var by_camp := camp != null and camp.site.is_finite()
	# The spearmen stay - why, and that it hurts (the user, 2026-12-15:
	# "random: neither emotional nor explained"): the village asks for them
	# (the captain's warning), they are its own, Harl and Odo let them go.
	if hedda or ulf:
		await _line(hedda, ulf, "His army's coming. Leave us the spears.")
		await story._say(0, "She's right, my lord." if hedda else "He's right, my lord.")
		await story.talk.say(level.player, "They stay.") # (his word: granted, not taken for granted)
	elif story._companion(0):
		await story._say(0, "The men stay. To guard the village.")
	var sv := _man_voice(stayer, 2) if stayer and sp.index_of(stayer) >= 0 and \
		stayer.pos.distance_to(level.player.map_position()) < SPEAK_NEAR else null
	if sv:
		await story.talk.say(sv, "This is my home now, my lord." if NOT_BORN_HERE.has(stayer.name) else "My mother's here, my lord.")
	if story._companion(0):
		await story._say(0, "They belong here. Not with us.")
		await story._say(1, "Just us again, then.")
	story.talk.end()
	story._let_go(RoadHome.KEEPER.name)
	story._let_go(SMITH)
	if gerd != "":
		story._let_go(gerd)
	story._follow_me(story._men())
	if not _exit.is_finite():
		_exit = _way_out()
	var pass_at := camp.site if by_camp else _exit
	_see_off(pass_at) # (goes on beside the ride out)
	# The arrow: over the river to the burned camp first (by the bridge or
	# round: the paths choose), on to the way out once by it (the way out is
	# bare ground: in view, the arrow points down at it).
	_passed = not by_camp
	story.arrow.push(OWNER, func() -> PackedVector3Array: return _way_ahead(_exit if _passed else pass_at), true)
	var lag := false
	# Out of the village LUCKY_AFTER s, after a fall at the camp: Harl's word.
	var out_for := 0.0
	var lucky := falls == 0
	# His valley: a detour off the lord's road, said once they are on their way
	# (playtest 2026-12-27: in the farewell it was clicked past) - the choice
	# (his valley or the straight road to Aremol) comes in an interlude.
	var valley := false
	while level.player.map_position().distance_to(_exit) > EXIT_NEAR:
		if not story.in_village():
			out_for += EVERY
		if not lucky and out_for > LUCKY_AFTER and not story.talk.busy():
			lucky = true
			story._bark(0, "Second time lucky, my lord." if falls == 1 else "Third time lucky, my lord." if falls == 2 else "Lucky at last, my lord.")
		if not valley and lucky and out_for > VALLEY_AFTER and not story.talk.busy() and not story.talk.shouting() \
				and neskon.pos.distance_to(level.player.map_position()) < SPEAK_NEAR:
			valley = true
			story.talk.bark(neskon.voice, "My valley lies off your road.", VALLEY_HOLD)
		if not _passed and level.player.map_position().distance_to(pass_at) < CAMP_PASS:
			_passed = true
		var names: Array = []
		for i in story._men():
			names.append(map.spearmen().man(i).name)
		names.append(CAPTIVE.name)
		story.goal(OWNER, RIDE_GOAL, [[WITH_STEP % RoadHome._and(names), _with_him()], [OUT_STEP if by_camp else OUT_STEP_ANY, _passed and by_camp]])
		var far := neskon.pos.distance_to(level.player.map_position()) > RoadHome.LAG
		if far and not lag:
			lag = true
			_bark(0, "Neskon can't keep up, my lord!")
		elif not far and lag:
			lag = false
		_set_hint("" if story.talk.busy() else (LAG_HINT if lag else OUT_HINT))
		await get_tree().create_timer(EVERY, false).timeout
	_set_hint("")
	story.arrow.release(OWNER)


## Harl, Odo (those living) and the captive are with him.
func _with_him() -> bool:
	var me := level.player.map_position()
	var sp := map.spearmen()
	for i in story._men():
		if sp.man(i).charge != level.player:
			return false
	return captive.people_list[0].pos.distance_to(me) < RoadHome.LAG


## The spearmen of the war band stay: they guard the village (its training
## camp, else the building nearest the fire).
func _men_stay() -> void:
	var sp := map.spearmen()
	var fp := map.fire_position()
	var fire := Vector2(fp.x, fp.z)
	var post: PlacedBuilding = null
	var best := INF
	for b: PlacedBuilding in map.village().buildings:
		if not is_instance_valid(b.node):
			continue
		var d := Vector2(b.node.global_position.x, b.node.global_position.z).distance_to(fire)
		if b.def_id == "training_camp":
			d -= 1000.0
		if d < best:
			best = d
			post = b
	if post == null:
		return
	var companions := story._men()
	for i in sp.count():
		if not companions.has(i):
			sp.assign(i, post)


## The war band's man who has his say on staying: one born in the village
## if there is one (NOT_BORN_HERE aside), the nearest to the lord (null: no
## man of the band).
func _stayer() -> Spearmen.Spearman:
	var sp := map.spearmen()
	var companions := story._men()
	var me := level.player.map_position()
	var best: Spearmen.Spearman = null
	var best_d := INF
	for i in sp.count():
		if companions.has(i):
			continue
		var s := sp.man(i)
		var d := s.pos.distance_to(me) + (1000.0 if NOT_BORN_HERE.has(s.name) else 0.0)
		if d < best_d:
			best_d = d
			best = s
	return best


## Riding on with the smiths' folk who ran to the reed folk still there
## (SmithsFlee: no bridge, never fetched home): Gerd comes up and says so,
## Hedda (or Ulf) answers. Who came up ("": nobody).
func _kin_left() -> String:
	var fl := story.flee
	if fl == null or fl.fled.is_empty() or fl.kin_home:
		return ""
	var g := String(SmithsFlee.GERD.name)
	var v := fl._villager_voice(g)
	if v == null:
		return ""
	v = await story._comes_up(g, v)
	if v == null:
		return ""
	await story.talk.say(v, "%s's still up there, my lord." % fl.fled[0])
	var hedda := story._figure_voice(RoadHome.KEEPER.name, story.keeper_voice())
	var ulf: RoadHome.Voice = null
	if story._villager(SMITH) >= 0 and story.smiths and story.smiths.master():
		ulf = story._figure_voice(SMITH, story.smiths.master().voice)
	if hedda or ulf:
		await _line(hedda, ulf, "We'll fetch them.")
	return g


## The war band sees him off (riding on): up to SEE_OFF_MAX of them in a
## line beside his way out of the village (SEE_OFF_AT along it, on the
## camera's side); as he rides by, two of them call out; once he is on past
## them, they go to their post (_men_stay). No way out: straight there.
## `to`: the first point of his way out (the burned camp, else the exit).
func _see_off(to: Vector2) -> void:
	var sp := map.spearmen()
	var companions := story._men()
	var men: Array[Spearmen.Spearman] = []
	for i in sp.count():
		if not companions.has(i) and men.size() < SEE_OFF_MAX:
			men.append(sp.man(i))
	var fp := map.fire_position()
	var fire := Vector2(fp.x, fp.z)
	var way := map.player_paths.path(fire, to) if to.is_finite() else PackedVector2Array()
	if men.is_empty() or way.size() < 2:
		_men_stay()
		return
	way.insert(0, fire)
	var acc := PackedFloat32Array([0.0])
	for k in range(1, way.size()):
		acc.append(acc[k - 1] + way[k - 1].distance_to(way[k]))
	var d := minf(SEE_OFF_AT, acc[acc.size() - 1] * 0.5)
	var at := _at_walked(way, acc, d)
	var dir := _at_walked(way, acc, d + 1.0) - at
	dir = dir.normalized() if dir.length() > 0.01 else (to - fire).normalized()
	var yaw := deg_to_rad(Chapter1.START_YAW)
	var side := dir.orthogonal()
	if side.dot(Vector2(sin(yaw), cos(yaw))) < 0.0:
		side = -side
	# Each man guards a mark of his own (Spearmen.assign), set so that his
	# spot round it (slot 0) falls in the line.
	var off := Vector2.from_angle(0.6) * Spearmen.GUARD_DIST
	var marks: Array[Node3D] = []
	for k in men.size():
		var want := map.player_paths.walkable_position(at + dir * (k - (men.size() - 1) * 0.5) * SEE_OFF_GAP + side * SEE_OFF_SIDE)
		var m := Node3D.new()
		m.name = "SeeOff%d" % k
		map.add_child(m)
		m.position = Vector3(want.x - off.x, 0.0, want.y - off.y)
		marks.append(m)
		sp.assign(sp.index_of(men[k]), m)
	var called := false
	while is_inside_tree() and not ended:
		var me := level.player.map_position()
		if not called and me.distance_to(at) < SEE_OFF_NEAR:
			called = true
			await _see_off_calls(men, me)
			continue
		if me.distance_to(at) > SEE_OFF_GONE and me.distance_to(fire) > at.distance_to(fire):
			break
		await get_tree().create_timer(EVERY, false).timeout
	_men_stay()
	for m in marks:
		m.queue_free()


## The two of the line nearest the lord call out as he rides by.
func _see_off_calls(men: Array[Spearmen.Spearman], me: Vector2) -> void:
	var sp := map.spearmen()
	var near := men.filter(func(s: Spearmen.Spearman) -> bool: return sp.index_of(s) >= 0)
	near.sort_custom(func(a: Spearmen.Spearman, b: Spearmen.Spearman) -> bool: return a.pos.distance_to(me) < b.pos.distance_to(me))
	var lines := ["Safe road, my lord.", "We'll hold it."]
	for k in mini(near.size(), lines.size()):
		var text: String = lines[k]
		story.talk.bark(_man_voice(near[k], k), text, _hold(text))
		await get_tree().create_timer(_hold(text) * 0.7, false).timeout


## Where he leaves the valley: on along his road home, past the outlaws'
## burned camp, to the open ground past it farthest from the fire (within
## OUT_FAN of straight on, at least OUT_PAST beyond it, walkable to). No
## camp: _way_out_any.
func _way_out() -> Vector2:
	if camp == null or not camp.site.is_finite():
		return _way_out_any()
	var paths := map.player_paths
	var fp := map.fire_position()
	var fire := Vector2(fp.x, fp.z)
	var h := paths.walkable_position(camp.site)
	var on := (h - fire).angle()
	var best := Vector2.INF
	var best_d := -INF
	for k in range(-6, 7):
		var last := _open_to(h, on + deg_to_rad(OUT_FAN) * k / 6.0, 4.0)
		if not last.is_finite() or last.distance_to(h) < OUT_PAST:
			continue
		var way := paths.path(h, last)
		if way.size() < 2 or way[way.size() - 1].distance_to(last) > 5.0:
			continue
		if last.distance_to(fire) > best_d:
			best_d = last.distance_to(fire)
			best = last
	return best if best.is_finite() else _way_out_any()


## The last open (walkable) ground from `from` along angle `a` before the
## valley ends (off the playable land, or its rim); INF: none.
func _open_to(from: Vector2, a: float, r0: float) -> Vector2:
	var gen := map.generator
	var paths := map.player_paths
	var last := Vector2.INF
	var r := r0
	while r < 600.0:
		var q := from + Vector2.from_angle(a) * r
		var id := gen.cell_at(q)
		if id < 0 or not gen.cells[id].playable or gen.cells[id].rim:
			break
		if paths.walkable_position(q).distance_to(q) < 0.5:
			last = q
		r += 4.0
	return last


## No camp: the farthest open ground toward the rim, not back down the
## road in - the nearest such way out (walked), at least OUT_MIN from the
## fire.
func _way_out_any() -> Vector2:
	var paths := map.player_paths
	var v := map.village()
	var fp := map.fire_position()
	var fire := Vector2(fp.x, fp.z)
	var came := (v.road_in_line[0] - fire).angle() if not v.road_in_line.is_empty() else INF
	var best := Vector2.INF
	var best_l := INF
	for k in 16:
		var a := TAU * k / 16.0
		if came != INF and absf(angle_difference(a, came)) < deg_to_rad(OUT_OFF_ROAD_IN):
			continue
		var last := _open_to(fire, a, 10.0)
		if not last.is_finite() or last.distance_to(fire) < OUT_MIN:
			continue
		var way := paths.path(fire, last)
		if way.size() < 2 or way[way.size() - 1].distance_to(last) > 5.0:
			continue
		var l := 0.0
		for i in way.size() - 1:
			l += way[i].distance_to(way[i + 1])
		if l < best_l:
			best_l = l
			best = last
	if not best.is_finite():
		# None: back out the way he came.
		best = paths.walkable_position(v.road_in_line[0]) if not v.road_in_line.is_empty() else fire + Vector2(OUT_MIN, 0.0)
	return best


## The end: to black, the card, Chapter I finished (its entry written in
## the Chronicle: _chronicle), the Chronicle.
func _end() -> void:
	story.goal(OWNER, "")
	level.cutscene(true)
	await story.hud.fade(true, 2.0)
	await story.hud.card("End of Chapter I", "The Road Home", 4.0, false)
	ended = true
	# The village owes him: kept for later chapters (meta progression).
	Campaign.owe(&"chapter_1_village", _owed())
	Campaign.write_entry(&"chapter_1", _chronicle())
	Campaign.finish(&"chapter_1")
	Campaign.open_book()


## The chapter's entry in the Chronicle: how it went, in a chronicler's few
## lines - the wagon, the bridge, the smiths' folk, the camp (by day or
## night, with how many, at which try, the fallen), the spike
## (docs/chapter_1_choices.md).
func _chronicle() -> String:
	var out: Array[String] = []
	var lost: Array[String] = story.wagon_lost
	var saved := Travellers.PEOPLE.size() - lost.size()
	if lost.is_empty():
		out.append("All four travellers at the wagon saved.")
	elif saved <= 0:
		out.append("The four travellers at the wagon lost to the beasts.")
	else:
		out.append("%s of four travellers saved at the wagon; %s buried by the road." % [_count_word(saved), RoadHome._and(lost)])
	var sm := story.smiths
	if sm and sm.found:
		out.append("The burned bridge rebuilt." if sm.crossing == Vector2.INF else "The burned bridge left as it lay.")
	var fl := story.flee
	if fl and not fl.fled.is_empty():
		out.append(("%s brought home from the reed folk." if fl.kin_home else "%s left with the reed folk.") % RoadHome._and(fl.fled))
	var line := "The outlaws' camp taken by %s" % ("night" if by_night else "day")
	if marched == 0:
		line += ", with none of the village's spearmen"
	elif marched > 0 and marched < BAND:
		line += ", with only %s %s" % [_count_word(marched).to_lower(), "spearman" if marched == 1 else "spearmen"]
	if falls > 0:
		line += ", at the %s try" % (ORDINALS[falls] if falls < ORDINALS.size() else "last")
	line += "; not a man lost." if men_lost == 0 else "; %s fell." % _count_word(men_lost).to_lower()
	out.append(line)
	out.append("Their captain's head set on a spike by the road.")
	var owed := _owed()
	out.append("The village owes him: %s %s, %d folk." % [_count_word(owed.spears).to_lower(),
		"spearman" if owed.spears == 1 else "spearmen", owed.folk])
	return " ".join(out)


## What the village could send him later (Campaign.owe): the spearmen who
## stayed (all but Harl and Odo) and its folk.
func _owed() -> Dictionary:
	return {
		"chapter": "chapter_1",
		"spears": maxi(0, map.spearmen().count() - story._men().size()),
		"folk": map.villagers().villager_count(),
	}


# ---------------------------------------------------------------------------
# Felled at the camp
# ---------------------------------------------------------------------------

## The lord fell with the war band out (RoadHome._fell takes him home): the
## men out with him are carried home too, the band at the camp left as it
## is - its wounded rest, the dead stay dead. Tried again when he likes.
func _on_fell() -> void:
	if band == null or _taken or _carrying:
		return
	_carrying = true
	falls += 1
	_arrived = false
	_alarm_barked = false
	level.outlaws.lord_stop()
	var sp := map.spearmen()
	var at := level.player.map_position()
	var out: Array[Spearmen.Spearman] = []
	for i in sp.count():
		if sp.man(i).pos.distance_to(at) < CARRIED:
			out.append(sp.man(i))
	# (RoadHome's fade, then he is home: the men with him.)
	await get_tree().create_timer(RoadHome.FALL_FADE + 0.2, false).timeout
	var me := level.player.map_position()
	for k in out.size():
		var i := sp.index_of(out[k])
		if i >= 0:
			sp.put(i, me + Vector2.from_angle(0.8 + k * 1.3) * (RoadHome.WAKE_OFF + 0.4 * floorf(k / 3.0)))
	# Wido home too (he showed the way once: the arrow does now).
	if _guiding != Guide.NONE:
		_guide_home(me + Vector2.from_angle(-0.6) * (RoadHome.WAKE_OFF + 1.6))
	_calm(band)
	await get_tree().create_timer(3.0, false).timeout
	# The men carried home with him say it, else Wido; none by him: nothing.
	await story.talk.take_floor()
	if _speaker(0):
		await _said(0, "Their camp still stands.")
		await _said(1, "Rest. Then we go again.")
	else:
		var w := _guide_near()
		if w:
			await story.talk.say(w, "Their camp still stands.")
			await story.talk.say(w, "Rest first, my lord.")
	story.talk.end()
	_carrying = false


## The band back at its places, its wounded rested.
func _calm(b: Outlaws.Band) -> void:
	b.alarm = false
	b.calm_t = 0.0
	for o in b.men:
		if o.state in [Outlaws.St.FIGHT, Outlaws.St.STRIKE, Outlaws.St.RISE]:
			o.state = Outlaws.St.GUARD
			o.target = null
			o.goal = Vector2.INF
			o.path = PackedVector2Array()
			o.path_i = 0
		if o.state not in [Outlaws.St.DOWN, Outlaws.St.GONE, Outlaws.St.FLEE]:
			o.health = o.max_health


# ---------------------------------------------------------------------------
# Speakers, figures
# ---------------------------------------------------------------------------

## A figure of its own (Travellers: one person, `d` as Travellers.PEOPLE)
## at `at`, looking at the lord.
func _figure(n: String, d: Dictionary, at: Vector2, away_from: Vector2) -> Travellers:
	var g := Travellers.new()
	g.name = n
	map.add_child(g)
	g.setup(level, at, away_from, [d], false)
	return g


## A speaker on `sprite` with `d`'s voice and tint.
func _voice_for(d: Dictionary, sprite: Sprite3D) -> RoadHome.Voice:
	var v := RoadHome.Voice.new()
	v.name = "Voice" + String(d.name).replace(" ", "")
	v.figure = sprite
	v.process_priority = -10
	v.set_meta("voice", d.voice)
	v.set_meta("bubble", d.bubble)
	level.add_child(v)
	return v


## Who speaks for the men by the lord: Harl (k 0) or Odo (1) if he is with
## him (RoadHome._companion) and near, else the other, else the spearman
## nearest him - not Harl or Odo: sent off, they say nothing (null: none
## near).
func _speaker(k: int) -> Node3D:
	var me := level.player.map_position()
	for i in [k, 1 - k]:
		var v := story._companion(i)
		if v and v.sprite() and Vector2(v.sprite().global_position.x, v.sprite().global_position.z).distance_to(me) < SPEAK_NEAR:
			return v
	var sp := map.spearmen()
	var companions := story._men()
	var best: Spearmen.Spearman = null
	for i in sp.count():
		var s := sp.man(i)
		if companions.has(i):
			continue
		if s.pos.distance_to(me) < SPEAK_NEAR and (best == null or s.pos.distance_to(me) < best.pos.distance_to(me)):
			best = s
	if best == null:
		return null
	return _man_voice(best, k)


## A speaker on spearman `s` (not Harl or Odo), made the first time (its
## bubble tinted by `k`).
func _man_voice(s: Spearmen.Spearman, k: int) -> RoadHome.Voice:
	if not _voices.has(s) or not is_instance_valid(_voices[s]):
		var v := RoadHome.Voice.new()
		v.name = "Voice" + s.name
		v.man = s
		v.process_priority = -10
		v.set_meta("voice", 1.0)
		v.set_meta("bubble", RoadHome.BUBBLES[k % RoadHome.BUBBLES.size()])
		v.set_meta("portrait", map.spearmen().talk_face(s))
		level.add_child(v)
		_voices[s] = v
	return _voices[s]


## One of the men by the lord says it (a talk line), if one is near.
func _said(k: int, text: String) -> void:
	var v := _speaker(k)
	if v:
		await story.talk.say(v, text)


## One of the men by the lord shouts it (nothing stops for it) - else
## Wido, if `or_guide` and he is by him.
func _bark(k: int, text: String, or_guide := false) -> void:
	var v := _speaker(k)
	if v == null and or_guide:
		v = _guide_near()
	if v:
		story.talk.bark(v, text, RoadHome.BARK_HOLD + RoadHome.BARK_PER_CHAR * text.length())


## Wido's speaker if he went out with the lord and is by him (SPEAK_NEAR):
## his figure while he leads or walks home with him, else the villager's
## own (null: neither).
func _guide_near() -> Node3D:
	if _guiding == Guide.NONE:
		return null
	var me := level.player.map_position()
	if is_instance_valid(guide):
		var t: Travellers.Traveller = guide.people_list[0]
		return t.voice if t.voice and t.pos.distance_to(me) < SPEAK_NEAR else null
	var v := _guide_voice()
	if v and v.sprite() and Vector2(v.sprite().global_position.x, v.sprite().global_position.z).distance_to(me) < SPEAK_NEAR:
		return v
	return null


## `v` says it - else `alt`, else one of the men by the lord.
func _line(v: Node3D, alt: Node3D, text: String) -> void:
	var who: Node3D = v if v else alt
	if who:
		await story.talk.say(who, text)
	else:
		await _said(0, text)


func _set_hint(text: String) -> void:
	if story.hud.hint_of(OWNER) != text:
		story.hud.hint(text, OWNER)


# ---------------------------------------------------------------------------
# Dev starts (--assault: see the top)
# ---------------------------------------------------------------------------

func _dev_start(stage: String) -> void:
	var sp := map.spearmen()
	if level.args.has("assault-hour"):
		story._set_day(float(level.args["assault-hour"]))
	for i in int(level.args.get("assault-men", str(BAND))):
		sp.recruit(level.player, level.player.map_position())
	if story.flee:
		story.flee.camp_known = true
	var fp := map.fire_position()
	var fire := Vector2(fp.x, fp.z)
	var me := level.player.map_position()
	# Ulf and Wido one of the village (as after SmithsFlee), if not yet.
	if story._villager(SMITH) < 0 and story._villager(GUIDE) < 0:
		map.villagers().join_all([{"name": SMITH, "craft": "smith"},
			{"name": GUIDE}], fire + Vector2(2.0, 1.0))
	match stage:
		"judge":
			_taken = true
			captive = _figure("Captive", CAPTIVE, map.player_paths.walkable_position(me + Vector2(1.6, 1.0)), fire)
			captain = _figure("Captain", CAPTAIN, map.player_paths.walkable_position(me + Vector2(-1.4, 1.2)), fire)
			captive.follow()
			captain.follow()
			await get_tree().create_timer(1.0, false).timeout
		"ride":
			_taken = true
			captive = _figure("Captive", CAPTIVE, map.player_paths.walkable_position(me + Vector2(1.6, 1.0)), fire)
			captive.follow()
			_place_spike()
			_exit = _way_out()


## (--assault=camp) The lord and his men where the march ends - Wido's
## lookout on the way there from the village (_lookout) - ready to go in.
## (Not outside the gap nearest the village: that one may not be reached
## from outside - the way in can be round the ruin, and the lord, planning
## on the land he has seen, rode a long way round before he found it.)
## No way there: outside the gap nearest the village, as before.
func _dev_at_camp() -> void:
	var fp := map.fire_position()
	var fire := Vector2(fp.x, fp.z)
	var paths := map.player_paths
	var at := Vector2.INF
	var way := paths.path(fire, camp.site)
	if way.size() >= 2 and way[way.size() - 1].distance_to(camp.site) <= 5.0:
		way.insert(0, fire)
		var acc := PackedFloat32Array([0.0])
		for j in range(1, way.size()):
			acc.append(acc[j - 1] + way[j - 1].distance_to(way[j]))
		var total := acc[acc.size() - 1]
		var to := total - _lookout(way, acc)
		# Ridden up the last stretch, a frame a step, so he has seen it (the
		# lord plans on the land he has seen).
		var d := maxf(to - 60.0, 0.0)
		while d < to:
			level.player.teleport(_at_walked(way, acc, d))
			await get_tree().process_frame
			d += 2.0
		at = _at_walked(way, acc, to)
	if not at.is_finite():
		var k := 0
		for i in camp.gaps.size():
			if camp.gaps[i].distance_to(fire) < camp.gaps[k].distance_to(fire):
				k = i
		at = paths.walkable_position(camp.gaps[k] + camp.gap_out[k] * 24.0)
	level.player.teleport(at)
	_argued = true
	var sp := map.spearmen()
	for i in sp.count():
		sp.put(i, paths.walkable_position(at + Vector2.from_angle(i * 2.39996) * (1.6 + 0.35 * i)))
		sp.assign(i, level.player)
	print("ASSAULT dev camp: lord at %s, camp at %s (%.0f m), %d spearmen" % [at, camp.site, at.distance_to(camp.site), sp.count()])
