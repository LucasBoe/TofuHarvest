class_name Assault
extends Node
## Chapter I (RoadHome): the attack on the outlaws' camp and the chapter's
## end (docs/chapter_1_review/second_half_options.md, "The story
## (decided)"; the lines: docs/chapter_1_review/lines_assault.md).
##
##   The march. Once the camp is known (SmithsFlee.camp_known) the band is
##     at the ruin in the swamp (Outlaws.spawn_band on the OutlawCamp's
##     places: by night most of them asleep, by day all awake) and a captive
##     stands tied at its stake. The goal (StoryHud.goal OWNER): a war band
##     of BAND spearmen (Harl and Odo aside), march on the camp, take their
##     captain alive. With the band ready, in the village, Harl and Odo have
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
##     the village's edge, by the road in, there for the rest of the game.
##   Riding on. Hedda and Ulf lead the village together ("Grim times
##     ahead"); the captive will show the way to his valley. The spearmen
##     stay; Harl, Odo and the captive follow the lord out of the valley,
##     north through the reed folk's hamlet (the goal, the arrow there and
##     on to the way out past it). There: the end card, Chapter I finished
##     (Campaign.finish), the Chronicle.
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
## (their captain among them).
const BAND := 6
const OUTLAWS := 8
const GOAL := "Strike the outlaws' camp"
const BAND_STEP := "A war band: spearmen %d/%d"
const MARCH_STEP := "March on the camp"
const CAPTAIN_STEP := "Take their captain alive"
const HOME_GOAL := "Back to the village"
const FREE_STEP := "Free the captive at the stake"
const LEAD_STEP := "Bring their captain to the village"
const RIDE_GOAL := "Ride on"
const WITH_STEP := "%s with you"
const OUT_STEP := "Ride north, past the reed folk"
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
## Riding on: north through the reed folk's hamlet (passed within
## HAMLET_PASS of its middle) to the edge of the valley past it - the open
## ground farthest from the fire within OUT_FAN of straight on (fire to
## hamlet), at least OUT_PAST beyond the hamlet. No hamlet: toward the rim,
## not back the way he came (OUT_OFF_ROAD_IN from the road in's start), at
## least OUT_MIN out. There within EXIT_NEAR the chapter ends.
const HAMLET_PASS := 14.0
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
## Riding on: where the valley is left; the hamlet passed on the way.
var _exit := Vector2.INF
var _passed := false
## Generic speakers for spearmen who are not Harl or Odo (by man).
var _voices := {}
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
		await get_tree().create_timer(EVERY).timeout
	if dev not in ["judge", "ride"]:
		_spawn()
		if dev == "camp":
			_dev_at_camp()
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
		await get_tree().create_timer(EVERY).timeout
	_show_goal(_band_men())
	story.arrow.release(OWNER)
	story.prompts.remove("camp")
	story.hud.hint("", OWNER)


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


## Coming up to the camp: how it lies (asleep or awake).
func _arrival_bark() -> void:
	if level.outlaws.asleep(band):
		_bark(1, "They're asleep. Quiet now.")
	else:
		_bark(0, "They're awake. Stay close.")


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
		await get_tree().create_timer(EVERY).timeout
	if _guiding != Guide.THERE:
		return
	# At his stop, he says so once the lord by him sees the ruin too (or
	# has gone on past him).
	while not _taken and is_instance_valid(guide) and not (t.path_i >= t.path.size() and \
			((_with_guide() and _ruin_seen()) or _ahead_of_guide())):
		await get_tree().create_timer(EVERY).timeout
	if _taken or not is_instance_valid(guide):
		_guide_said = true
		return
	_guide_bark(t, "There. Their camp.")
	await get_tree().create_timer(_hold("There. Their camp.") + 0.4).timeout
	# No man with the lord to say how it lies (_arrival_bark): Wido does.
	if is_instance_valid(guide) and not _taken and _speaker(0) == null:
		var how := "They're asleep." if level.outlaws.asleep(band) else "They're awake."
		_guide_bark(t, how)
		await get_tree().create_timer(_hold(how) + 0.4).timeout
	if is_instance_valid(guide) and not _taken:
		_guide_bark(t, "I'll wait here.")
		await get_tree().create_timer(_hold("I'll wait here.") + 0.4).timeout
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
		await get_tree().create_timer(EVERY).timeout
		waited += EVERY
	await get_tree().create_timer(AFTER).timeout
	story.goal(OWNER, HOME_GOAL, [[FREE_STEP, false], [LEAD_STEP, false]])
	var leader := band.leader
	# Ride up to him (he lies where he was beaten).
	story.prompts.put("captain", CAPTAIN.name, leader.sprite, 1.0)
	while level.player.map_position().distance_to(leader.pos) > TALK_NEAR or story.talk.busy():
		_set_hint("" if story.talk.busy() else CAPTAIN_HINT)
		await get_tree().create_timer(EVERY).timeout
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
		await get_tree().create_timer(EVERY).timeout
	_set_hint("")
	story.prompts.remove("captive")
	await story.talk.take_floor()
	alone = _speaker(1) == null
	await _said(1, "Cut him loose.")
	await story.talk.say(neskon.voice, "You beat them? Alone?" if alone else "You beat them? All of them?")
	await _said(0, "Who are you?")
	await story.talk.say(neskon.voice, "Neskon. From over the hills.")
	await story.talk.say(neskon.voice, "Another valley. Burned, like this one.")
	await story.talk.say(neskon.voice, "The beasts came down by the hundred.")
	await story.talk.say(neskon.voice, "No lord came. No king.")
	await story.talk.say(neskon.voice, "It's not just here.")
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
		await get_tree().create_timer(EVERY).timeout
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
	story.goal(OWNER, "")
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
	# The lord says nothing: he leaves it to them.
	await _line(hedda, ulf, "What's to be done, my lord?")
	await story.talk.pause(1.2)
	await _line(ulf, hedda, "He leaves it to us.")
	await _line(ulf, hedda, "His head.")
	await _line(hedda, ulf, "On a spike. For all to see.")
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
	_exit = _way_out() # (worked out in the dark: a moment's work)
	await get_tree().create_timer(1.4).timeout
	await story.hud.fade(false, 1.8)
	level.cutscene(false)
	story.talk.end()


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
## open ground. There for the rest of the game.
func _place_spike() -> void:
	var v := map.village()
	var fp := map.fire_position()
	var fire := Vector2(fp.x, fp.z)
	var paths := map.player_paths
	var yaw := deg_to_rad(Chapter1.START_YAW)
	var to_cam := Vector2(sin(yaw), cos(yaw))
	var at := Vector2.INF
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
				if _open(q):
					at = q
					break
			if at.is_finite():
				break
	if not at.is_finite():
		at = paths.walkable_position(fire + to_cam.rotated(0.8) * float(SPIKE_AT[0]))
	spike = v.place_item("spike", at, _rng.randf_range(-0.6, 0.6))
	spike.name = "Spike"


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
	await get_tree().create_timer(2.5).timeout
	await story.talk.take_floor()
	# Harl and Odo go with him: called over, wherever he sent them (they
	# walk up while the others talk).
	var sp := map.spearmen()
	for i in story._men():
		sp.call_over(i, level.player)
	var hedda := await story._comes_up(RoadHome.KEEPER.name, story.keeper_voice())
	var ulf := await _smith()
	var neskon := captive.people_list[0]
	await _line(hedda, ulf, "So you ride on.")
	await _line(ulf, hedda, "We'll lead them. Hedda and I." if ulf and hedda else "We'll lead them.")
	await _line(hedda, ulf, "People must group up.")
	await _line(ulf, hedda, "Grim times ahead.")
	var v := map.village()
	var hamlet := not v.hamlet_ids.is_empty()
	await story.talk.say(neskon.voice, "My valley is past the hills.")
	if hamlet:
		await _line(hedda, ulf, "North, then. Past the reed folk.")
	await story.talk.say(neskon.voice, "I'll show you the way.")
	if story._companion(0):
		await story._say(0, "The men stay. To guard the village.")
		await story._say(1, "Just us again, then.")
	else:
		await _line(ulf, hedda, "Your spearmen stay with us.")
	story.talk.end()
	story._let_go(RoadHome.KEEPER.name)
	story._let_go(SMITH)
	_men_stay()
	story._follow_me(story._men())
	if not _exit.is_finite():
		_exit = _way_out()
	# The arrow: to the reed folk's hamlet first, on to the way out once by it.
	_passed = not hamlet
	story.arrow.push(OWNER, func() -> PackedVector3Array: return _way_ahead(_exit if _passed else v.hamlet_center))
	var lag := false
	while level.player.map_position().distance_to(_exit) > EXIT_NEAR:
		if not _passed and level.player.map_position().distance_to(v.hamlet_center) < HAMLET_PASS:
			_passed = true
			if neskon.alive and not neskon.gone:
				story.talk.bark(neskon.voice, "Now over the hills.", _hold("Now over the hills."))
		var names: Array = []
		for i in story._men():
			names.append(map.spearmen().man(i).name)
		names.append(CAPTIVE.name)
		story.goal(OWNER, RIDE_GOAL, [[WITH_STEP % RoadHome._and(names), _with_him()], [OUT_STEP if hamlet else OUT_STEP_ANY, false]])
		var far := neskon.pos.distance_to(level.player.map_position()) > RoadHome.LAG
		if far and not lag:
			lag = true
			_bark(0, "Neskon can't keep up, my lord!")
		elif not far and lag:
			lag = false
		_set_hint("" if story.talk.busy() else (LAG_HINT if lag else OUT_HINT))
		await get_tree().create_timer(EVERY).timeout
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


## Where he leaves the valley: north through the reed folk's hamlet, to
## the open ground past it farthest from the fire (within OUT_FAN of
## straight on, at least OUT_PAST beyond it, walkable to). No hamlet:
## _way_out_any.
func _way_out() -> Vector2:
	var v := map.village()
	if v.hamlet_ids.is_empty():
		return _way_out_any()
	var paths := map.player_paths
	var fp := map.fire_position()
	var fire := Vector2(fp.x, fp.z)
	var h := v.hamlet_center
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


## No hamlet: the farthest open ground toward the rim, not back down the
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


## The end: to black, the card, Chapter I finished, the Chronicle.
func _end() -> void:
	story.goal(OWNER, "")
	level.cutscene(true)
	await story.hud.fade(true, 2.0)
	await story.hud.card("End of Chapter I", "The Road Home", 4.0, false)
	ended = true
	Campaign.finish(&"chapter_1")
	Campaign.open_book()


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
	await get_tree().create_timer(RoadHome.FALL_FADE + 0.2).timeout
	var me := level.player.map_position()
	for k in out.size():
		var i := sp.index_of(out[k])
		if i >= 0:
			sp.put(i, me + Vector2.from_angle(0.8 + k * 1.3) * (RoadHome.WAKE_OFF + 0.4 * floorf(k / 3.0)))
	# Wido home too (he showed the way once: the arrow does now).
	if _guiding != Guide.NONE:
		_guide_home(me + Vector2.from_angle(-0.6) * (RoadHome.WAKE_OFF + 1.6))
	_calm(band)
	await get_tree().create_timer(3.0).timeout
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
	if not _voices.has(best) or not is_instance_valid(_voices[best]):
		var v := RoadHome.Voice.new()
		v.name = "Voice" + best.name
		v.man = best
		v.process_priority = -10
		v.set_meta("voice", 1.0)
		v.set_meta("bubble", RoadHome.BUBBLES[k % RoadHome.BUBBLES.size()])
		v.set_meta("portrait", RoadHome.SPEARMAN_PORTRAIT)
		level.add_child(v)
		_voices[best] = v
	return _voices[best]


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
			await get_tree().create_timer(1.0).timeout
		"ride":
			_taken = true
			captive = _figure("Captive", CAPTIVE, map.player_paths.walkable_position(me + Vector2(1.6, 1.0)), fire)
			captive.follow()
			_place_spike()
			_exit = _way_out()


## (--assault=camp) The lord and his men outside the camp's gap nearest the
## village, ready to go in.
func _dev_at_camp() -> void:
	var fp := map.fire_position()
	var fire := Vector2(fp.x, fp.z)
	var k := 0
	for i in camp.gaps.size():
		if camp.gaps[i].distance_to(fire) < camp.gaps[k].distance_to(fire):
			k = i
	var paths := map.player_paths
	var at := paths.walkable_position(camp.gaps[k] + camp.gap_out[k] * 24.0)
	level.player.teleport(at)
	_argued = true
	var sp := map.spearmen()
	for i in sp.count():
		sp.put(i, at + Vector2.from_angle(i * 2.39996) * (1.6 + 0.35 * i))
		sp.assign(i, level.player)
	print("ASSAULT dev camp: lord at %s, camp at %s (%.0f m), %d spearmen" % [at, camp.site, at.distance_to(camp.site), sp.count()])
