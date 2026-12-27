class_name Smiths
extends Node
## Chapter I (RoadHome): the bog-iron smiths across the eastern river, and
## the tools trade. A quest of its own beside the rest (it overlaps the
## rebuild, Jon and the apprentice):
##
##   1. Word of them (told): once the farm and the woodcutter's camp stand
##      and Jon has been fetched - or as soon as the tools run low
##      (ToolWear.is_low) - Hedda comes up: the village used to trade food
##      with the smiths for tools. Harl and Odo offer to ride along (called
##      over if they aren't by him: _guards_come); every talk of the trip has
##      its version without them (guards_near: the lord may send them home).
##   2. The trade: PRICE_FOOD food on the lord's horse (his pack:
##      StorageVisit), brought to their master (MASTER), who takes it in the
##      talk and gives TOOLS_FOR tools onto the horse (StorageVisit.receive).
##      At the first meeting the raid comes first (the outlaws struck them
##      too, took their iron), the deal after. The last tools for a while;
##      the outlaws are still near - "Train men, my lord." (the war band's
##      quest, TrainMen, starts from here).
##   3. Home: the tools into a storage (the pack's put back). The quest ends.
##
## On the way the lord finds their road's bridge burned (the outlaws'): Odo
## is for the way round (through the woods at the river's head, past the
## swamp's nests - dusk hastened to fall there: the night out, the nests by
## the way waking as he comes near), Harl for the village rebuilding it. Not
## a choice: the goal's steps turn into "Find a new path to the smiths" or
## "Or rebuild the bridge (optional)" - either, both, the bridge later too.
## From then on a peg stands in the river (Zones.extra_spots): ordered like
## any building (LMB, the ring), a building site goes up by the bank
## (Buildings "bridge": helpers carry the wood, the carpenter puts it up),
## the bridge laid once it stands (Land.rebuild_bridge). The edge arrow
## points straight at the smiths from then on (it picks no way).
## The quest's goal (StoryHud.goal "smiths"), hints (owner "smiths",
## "bridge") and arrow (owner "smiths") are its own, beside the others'.
##
## Their place, their road and its burned bridge are laid as the story
## starts (plan); they stand there, and the lord riding up to the master
## talks. price() names what the master waits for, for the
## pack's hints (PackLesson).
## Dev: --smiths (with --beat=errand) tells of them at once.

## Who they are (as Travellers.PEOPLE): the master smith and the apprentice
## he is training.
const MASTER := {"name": "Ulf", "craft": "", "look": [Color("4e4640"), Color("2a221c")], "voice": 0.74, "bubble": Color("3a2414")}
const APPRENTICE := {"name": "Wido", "craft": "", "look": [Color("7a5636"), Color("b8743a")], "voice": 1.18, "bubble": Color("4a3018")}
## The old deal: this much food (a full pack) for TOOLS_FOR tools.
const PRICE_FOOD := 5
const TOOLS_FOR := 3
## The lord this close to the master: they talk; this far again: he left.
const NEAR := 3.2
const FAR := 7.0
## Their place (plan): this far from the fire (best at SITE_BEST), to the
## north-east (SITE_NE: the least dot with that way); the way round ACROSS
## times their road or longer; the road's river crossing (the burned bridge)
## CROSS_MIN from the fire or further (found on the way, not seen from home).
const SITE_DIST := Vector2(75.0, 125.0)
const SITE_BEST := 95.0
const SITE_NE := 0.5
const ACROSS := 1.6
const CROSS_MIN := 45.0
const DRY := [Cell.Terrain.MEADOW, Cell.Terrain.FIELD, Cell.Terrain.FLOWERS]
## The apprentice stands this far from the master.
const APPRENTICE_OFF := Vector2(1.5, 0.6)
## How often the quest looks again (s).
const EVERY := 0.25
## Called over as Hedda told of the smiths (_guards_come): each says his
## offer (a shout) once within OFFER_NEAR, for at most OFFER_WAIT s.
const OFFER_NEAR := 6.0
const OFFER_WAIT := 40.0
const OFFERS := ["To Ulf? We ride with you!", "We come with you, my lord!"]
## The burned bridge found alone (no Harl or Odo by him): a note, the goal's
## steps tell the ways.
const ALONE_NOTE := "The bridge is burned down"

## The lord this close to the burned bridge: found (Harl's word).
const BRIDGE_NEAR := 9.0
## Going round, with no nest by the way: dusk falls about this share of the
## way round, the clock hastened if it would come later.
const DUSK_AT := 0.5
## The rebuild's peg by the bank: this far back from the water along the
## road (tried in turn), beside it.
const YARD_BACK := [4.0, 6.0, 8.0, 11.0, 14.0]
const YARD_SIDE := 2.0

const TOLD_GOAL := "Trade with Ulf, the smith"
const FOOD_STEP := "Food on your horse %d/%d"
const RIDE_STEP := "Ride to Ulf, over the river"
const PATH_STEP := "Find a new path to the smiths"
## By the burned bridge (within HINT_NEAR, not ordered): the hint - both
## ways while the trade is wanted, the rebuild after.
const BRIDGE_HINT := "[LMB] The peg: rebuild the bridge [SEP] [RMB] The far bank: ride round"
const PEG_HINT := "[LMB] The peg in the river: rebuild the bridge"
const HINT_NEAR := 25.0
## Their name tag shows this near them (the edge arrow points the way).
const LABEL_NEAR := 40.0
## Riding round: once the lord has left the bridge (LEAVE) and is within
## ROUND_NEAR of the way round where it leaves the road (ROAD_OFF from it),
## Odo's word and dusk hastened to fall as he reaches the nests by the
## river's head (the nest nearest the way, within NEST_SEEK; else DUSK_AT
## of the way) - riding at about RIDE_SPEED times his speed, the clock at
## most HASTE_MAX times as fast. At night the nests within NEST_WAY of the
## way wake as he comes within ROUSE_NEAR (Nests.rouse).
const ROUND_NEAR := 10.0
const LEAVE := 15.0
const ROAD_OFF := 12.0
const NEST_SEEK := 30.0
const RIDE_SPEED := 1.07
const HASTE_MAX := 6.0
const NEST_WAY := 15.0
const ROUSE_NEAR := 20.0
## The edge arrow's way is worked out again once the lord moved this far.
const WAY_AGAIN := 6.0
const HOME_GOAL := "Bring the tools home"
## Brought within BRING_NEAR of a storage's door (none built: of the fire) the
## tools come off the horse by themselves (playtest 2026-12-27: nobody found
## the click on the pack, which still works).
const PUT_HINT := "Ride to the storage: the tools go in"
const NO_STORE_HINT := "Ride to the fire: the tools go down there"
const BRING_NEAR := 6.0
const AT_FIRE := 9.0

## Not told of yet; told (the trade wanted); traded (the tools on the
## horse); home (in a storage: the ask stands).
enum Stage { AWAY, TOLD, TRADED, HOME }

var story: RoadHome
var group: Travellers
var site := Vector2.INF
## Their road (road graph edges) and its burned bridge (its middle; INF
## once rebuilt, or none).
var road := PackedInt32Array()
var crossing := Vector2.INF
var stage := Stage.AWAY
## The lord has talked with the master at least once.
var met := false
## The burned bridge: found (Harl's word), its rebuild ordered (the site).
var found := false
var ordered := false
var _yard: PlacedBuilding
## The rebuild's peg in the river (Zones.extra_spots; NONE: not offered).
var _peg := BuildSpots.NONE
## A flag on each bank where the bridge will land, over the river from each
## other: up from the peg's offer until its first wood comes (BridgeSite).
var _bank_flags: Array[Node3D] = []
## The edge arrow's way (_way_ahead), where and for what it was worked out.
var _way := PackedVector3Array()
var _way_from := Vector2.INF
var _way_key := ""
## The way round's length (m), and how much faster the clock runs while dusk
## is hastened (1: not).
var _round := 0.0
var _haste := 1.0
## The lord set out on the way round (_watch_round): the bridge's hint no
## longer offers it.
var _rounding := false
## The trade's goods are in the air (off the horse, onto it).
var _trading := false
## Their smithy round the site, the two at work there (Smithy).
var smithy: Smithy


## Lays their place, road and burned bridge (plan) and places them (none
## on a map with no place for them).
func setup(p_story: RoadHome) -> void:
	story = p_story
	var at := plan(story.map)
	if at.is_empty():
		return
	site = at.site
	road = at.road
	crossing = at.crossing
	_round = at.round
	story.level.construction.site_finished.connect(_on_site_finished)
	story.level.construction.site_started.connect(_on_site_started)
	var fp := story.map.fire_position()
	group = Travellers.new()
	group.name = "Smiths"
	story.map.add_child(group)
	group.setup(story.level, site, Vector2(fp.x, fp.z), [MASTER, APPRENTICE], false)
	group.protect = false
	var paths := story.map.player_paths
	group.people_list[1].pos = paths.walkable_position(site + APPRENTICE_OFF)
	smithy = Smithy.new()
	smithy.name = "Smithy"
	add_child(smithy)
	smithy.setup(self)


## The master (null: none).
func master() -> Travellers.Traveller:
	return group.people_list[0] if group else null


## What the master waits for now ({resource: units}, else {}): the old deal's
## food while the trade is wanted - for the pack's hints (PackLesson).
func price() -> Dictionary:
	return {"food": PRICE_FOOD} if stage == Stage.TOLD else {}


## Who is paid (the hints' name).
func payee() -> String:
	return MASTER.name


## The quest (a coroutine of its own: RoadHome starts it and goes on).
func run() -> void:
	if group == null:
		return
	await _word()
	_watch_bridge()
	_show_trade()
	var m := master()
	story.prompts.put("smiths", "The smiths", func() -> Variant:
		var near := is_instance_valid(m.sprite) and story.level.player.map_position().distance_to(m.pos) < LABEL_NEAR
		return m.sprite.global_position if near else null, 1.9)
	story.arrow.push("smiths", _way_ahead)
	while stage == Stage.TOLD:
		await _rides_up()
		await _visit()
	story.prompts.remove("smiths")
	while _trading:
		await get_tree().create_timer(EVERY, false).timeout
	story.goal("smiths", HOME_GOAL)
	while int(story.level.player.cargo.get("tools", 0)) > 0:
		_put_hint(true)
		var store := _tool_store()
		var lord := story.level.player.map_position()
		if not story.talk.busy() and lord.distance_to(_tools_to()) < (BRING_NEAR if store else AT_FIRE):
			var visit := story.map.get_node_or_null("StorageVisit") as StorageVisit
			if visit:
				await visit.bring_in(ToolWear.RES, store)
		await get_tree().create_timer(EVERY, false).timeout
	_put_hint(false)
	stage = Stage.HOME
	story.arrow.release("smiths")
	story.hud.goal_done("smiths")


## The trade's goal and its steps, kept up to date while it is wanted.
func _show_trade() -> void:
	while stage == Stage.TOLD:
		if _trading:
			# (The food flying off the horse to him: the count stays put.)
			await get_tree().create_timer(EVERY, false).timeout
			continue
		var have := mini(int(story.level.player.cargo.get("food", 0)), PRICE_FOOD)
		var lines: Array = [[FOOD_STEP % [have, PRICE_FOOD], have >= PRICE_FOOD]]
		if found:
			lines.append([PATH_STEP, met])
		else:
			lines.append([RIDE_STEP, met])
		story.goal("smiths", TOLD_GOAL, lines)
		await get_tree().create_timer(EVERY, false).timeout


## Word of the smiths: once the farm and the woodcutter's camp stand and Jon
## is home (Hedda's thanks said), or the tools run low - never before her
## thanks are said; then Hedda tells him, in the village, by day (an
## errand: RoadHome._meet).
func _word() -> void:
	var tools := story.map.villagers().tools
	while not (story.level.args.has("smiths") or tools.is_low() or (_built(["farm", "woodcamp"]) and story.brother_home())) \
			or story.thanks_due():
		await get_tree().create_timer(EVERY, false).timeout
	var keeper := await story._meet(RoadHome.KEEPER.name, story.keeper_voice(), true)
	if keeper:
		await story.talk.say(keeper, "My lord, a word.")
		if tools.is_low():
			await story.talk.say(keeper, "Our tools are nearly gone.")
		else:
			await story.talk.say(keeper, "Our tools are wearing out.")
		await story.talk.say(keeper, "Ulf the smith made them.")
		await story.talk.say(keeper, "Over the river, north-east.")
		await story.talk.say(keeper, "We paid in food. Five for three.")
		await story.talk.say(keeper, "Will you take him food?")
		if guards_near():
			if not (_follows(0) and _follows(1)): # (both ride with him anyway: nothing to offer)
				await guard_line(0, "To Ulf? We ride with you.")
				await guard_line(1, "We come with you, my lord.")
			# (Said by him: his escort from now on - off the training camp
			# or whatever they guarded, the one away coming over too.)
			story._follow_me(story._men())
	else:
		# (Hedda gone: Harl and Odo tell of the smiths - called over for it.)
		await story.map.spearmen().come_over(story._men(), story.level.player)
		await guard_line(0, "Our tools are wearing out.")
		await guard_line(0, "A smith over the river trades them.")
		if not (_follows(0) and _follows(1)):
			await guard_line(1, "We come with you, my lord.")
	story.talk.end()
	story._let_go(RoadHome.KEEPER.name)
	stage = Stage.TOLD
	if keeper and not guards_near():
		_guards_come()


## Harl and Odo, not by the lord as Hedda told of the smiths: they come
## over to ride along (his escort from now on: Spearmen.assign) and say so
## as they reach him. The lord may send them off again - the trip's talks
## have their versions without them (_guards).
func _guards_come() -> void:
	var sp := story.map.spearmen()
	var lord := story.level.player
	var said: Array[bool] = [_follows(0), _follows(1)]
	var men := story._men()
	if men.is_empty():
		return
	story._follow_me(men)
	var t := 0.0
	while t < OFFER_WAIT and not (said[0] and said[1]):
		for k in 2:
			if said[k] or not _guard_alive(k):
				said[k] = true
				continue
			var s := story._man(k)
			if s.charge != lord:
				said[k] = true # (sent elsewhere meanwhile)
			elif s.pos.distance_to(lord.map_position()) < OFFER_NEAR and not story.talk.busy():
				said[k] = true
				story._bark(k, OFFERS[k])
		await get_tree().create_timer(EVERY, false).timeout
		t += EVERY


## Harl (k 0) or Odo (k 1) is alive.
func _guard_alive(k: int) -> bool:
	return k < story._voices.size() and story._voices[k].sprite() != null and story._man(k) != null


## Harl (k 0) or Odo (k 1) follows the lord already: his escort.
func _follows(k: int) -> bool:
	return _guard_alive(k) and story._man(k).charge == story.level.player


## Harl (k 0) or Odo (k 1) is with the lord: alive and going with him
## (RoadHome._with_lord: his escort, off at a beast from his side, or near).
func _guard_near(k: int) -> bool:
	return _guard_alive(k) and story._with_lord(k)


## One of them is with the lord: the talks' lines with them, else their
## versions without (the lord sent them home, or they fell).
func guards_near() -> bool:
	return _guard_near(0) or _guard_near(1)


## Guard k's line in a talk - the other's if only he is by the lord; none
## if neither is. (The other quests' talks use it too: TrainMen.)
func guard_line(k: int, text: String) -> void:
	for i in [k, 1 - k]:
		if _guard_near(i):
			await story.talk.say(story._voices[i], text)
			return


## Wido, the apprentice, at their place (null: gone).
func _apprentice_voice() -> RoadHome.Voice:
	if group.people_list.size() < 2:
		return null
	var t := group.people_list[1]
	return t.voice if t.voice and t.voice.sprite() != null else null


## Until the lord stands by the master (no other talk on).
func _rides_up() -> void:
	var m := master()
	while story.level.player.map_position().distance_to(m.pos) > NEAR or story.talk.busy():
		await get_tree().create_timer(EVERY, false).timeout


## A talk with the master: the trade if the food is on the horse, else the
## deal named. Then until the lord has left again (FAR).
func _visit() -> void:
	var ulf := master().voice
	var wido := _apprentice_voice()
	var lord := story.level.player
	var food := int(lord.cargo.get("food", 0)) >= PRICE_FOOD
	var first := not met
	await story.talk.take_floor()
	if first:
		# The raid first: they were struck days ago - no deal before that.
		met = true
		story.prompts.remove("bridge") # (the peg stays)
		await story.talk.say(ulf, "Riders! Stay back!")
		await guard_line(0, "Easy! We're from the village.")
		await story.talk.say(ulf, "My lord. Forgive me.")
		await story.talk.say(ulf, "Outlaws were here.")
		await story.talk.say(ulf, "They took our iron. All of it.")
		if wido:
			await story.talk.say(wido, "They beat Gerd half dead.")
		await story.talk.say(ulf, "Your village burned too?")
		if guards_near():
			await guard_line(1, "It did. Hedda sent us.")
			await story.talk.say(ulf, "Hedda lives? Good.")
		else:
			await story.talk.say(ulf, "I saw the smoke. Days of it.")
		await story.talk.say(ulf, "I have three tools left.")
	if food:
		await story.talk.say(ulf, "Five food? They're yours." if first else "Food! They're yours.")
		_trade()
		await story.talk.say(ulf, "The last for a while.")
		await story.talk.say(ulf, "Those outlaws are still near.")
		await story.talk.say(ulf, "They'll come for you too.")
		await story.talk.say(ulf, "Train men, my lord. Arm them.")
		if guards_near():
			await guard_line(0, "Spears we can cut ourselves.")
			await guard_line(1, "We'll train them, my lord.")
		stage = Stage.TRADED
	else:
		await story.talk.say(ulf, "Five food for them. As ever." if first else "Five food for three tools.")
		await story.talk.say(ulf, "Bring it on your horse.")
	story.talk.end()
	if stage == Stage.TOLD:
		while lord.map_position().distance_to(master().pos) < FAR:
			await get_tree().create_timer(EVERY, false).timeout


## The burned bridge, while it stands burned: found once the lord comes near
## it on the trade trip (or after) - Harl and Odo's word; its peg in the
## river stands from then on.
func _watch_bridge() -> void:
	var lord := story.level.player
	while crossing != Vector2.INF and (lord.map_position().distance_to(crossing) > BRIDGE_NEAR or story.talk.busy()):
		await get_tree().create_timer(EVERY, false).timeout
	if crossing != Vector2.INF and not found:
		await _at_bridge()


## At the burned bridge: Harl and Odo take sides - Odo for riding round,
## Harl for rebuilding it - and Harl ends it: or both. No choice in the
## talk: the lord does one, the other or both, now or later - the peg in the
## river (LMB, the ring) and the ride round (_watch_round).
func _at_bridge() -> void:
	await story.talk.take_floor()
	found = true
	var offered := _offer_bridge()
	if _guard_near(0) and _guard_near(1):
		# (The smiths' road is his own road home: 2026-12-15.)
		await guard_line(0, "Our road, my lord. Burned.")
		await guard_line(1, "The outlaws, my lord.")
		await guard_line(1, "We can ride round. Up the river.")
		await guard_line(0, "Round? Are you mad?")
		await guard_line(0, "Swamp up there. Nests, surely.")
		await guard_line(0, "%s could build it anew." % _builder())
		await guard_line(1, "That takes days.")
		await guard_line(1, "And the village's wood.")
		await guard_line(0, "Or both, my lord.")
	elif guards_near():
		# (One of them along: both ways, in his words.)
		var k := 0 if _guard_near(0) else 1
		await guard_line(k, "Our road, my lord. Burned.")
		await guard_line(k, "We could ride round. Up the river.")
		await guard_line(k, "Past the nests, though.")
		var who := _builder()
		await guard_line(k, "Or %s builds it anew." % (who if who == "Bram" else who.to_lower()))
	else:
		story.hud.note(ALONE_NOTE) # (alone: the goal's steps tell the rest)
	story.talk.end()
	if offered:
		_bridge_hint()
	_watch_round()


## Who would build the bridge, in Harl's words: Bram if he is in the
## village, else "A carpenter".
func _builder() -> String:
	return "Bram" if story._villager("Bram") >= 0 else "A carpenter"


## The hint by the burned bridge while it is not ordered: within HINT_NEAR
## of it, no talk on (its own: owner "bridge").
func _bridge_hint() -> void:
	var lord := story.level.player
	while crossing != Vector2.INF and not ordered and _peg != BuildSpots.NONE:
		var text := ""
		if lord.map_position().distance_to(crossing) < HINT_NEAR and not story.talk.busy():
			text = BRIDGE_HINT if stage == Stage.TOLD and not met and not _rounding else PEG_HINT
		if story.hud.hint_of("bridge") != text:
			story.hud.hint(text, "bridge", 1) # (about where he is: over the others)
		await get_tree().create_timer(EVERY, false).timeout
	story.hud.hint("", "bridge")


## Riding round while the bridge stands burned and the trade is wanted:
## once the lord has left the bridge along the way round (where it leaves
## the road, ROAD_OFF from it, LEAVE from the bridge on), Odo's word and
## dusk hastened to fall as he reaches the nests by the river's head - and
## the nests by the way wake at night as he passes (_rouse_nests). Once.
func _watch_round() -> void:
	var lord := story.level.player
	var gen := story.map.generator
	var way := story.map.player_paths.path(lord.map_position(), site)
	if way.size() < 2:
		return
	var line := _road_line(gen, road)
	var start := -1
	var along := 0.0
	for i in way.size():
		if i > 0:
			along += way[i - 1].distance_to(way[i])
		if along > LEAVE and _off_line(way[i], line) > ROAD_OFF:
			start = i
			break
	if start < 0:
		return
	# Where dusk should fall: by the nest nearest the way round (the swamp
	# at the river's head), else DUSK_AT of the way.
	var at := -1
	var best := NEST_SEEK
	var nests := story.map.nests()
	for i in range(start, way.size()):
		var n := nests.nearest(way[i]) if nests else null
		if n and n.alive and n.pos.distance_to(way[i]) < best:
			best = n.pos.distance_to(way[i])
			at = i
	if at < 0:
		at = _index_along(way, DUSK_AT)
	while crossing != Vector2.INF and not ordered and stage == Stage.TOLD and not met:
		var me := lord.map_position()
		var k := _nearest_index(way, me)
		if k >= start and way[k].distance_to(me) < ROUND_NEAR:
			_rounding = true
			story._bark(1, "Round it is. Stay close.")
			_hasten_dusk(_length(way, k, maxi(at, k)))
			_rouse_nests(way.slice(start))
			return
		await get_tree().create_timer(EVERY, false).timeout


## At night on the way round (until the trade or the lord is past them),
## the nests within NEST_WAY of `way` wake as he comes within ROUSE_NEAR:
## their monsters out at him (Nests.rouse) - each once.
func _rouse_nests(way: PackedVector2Array) -> void:
	var nests := story.map.nests()
	if nests == null:
		return
	var near: Array[Nests.Nest] = []
	for n in nests.list():
		if n.alive and _off_line(n.pos, way) < NEST_WAY:
			near.append(n)
	var lord := story.level.player
	while not near.is_empty() and stage == Stage.TOLD and not met:
		var t := story.level.day_night.time_of_day
		if t >= Monsters.RISE_AT or t < Monsters.HIDE_AT:
			for n in near.duplicate():
				if lord.map_position().distance_to(n.pos) < ROUSE_NEAR:
					nests.rouse(n)
					near.erase(n)
		await get_tree().create_timer(EVERY, false).timeout


## How far `p` is from the line through `pts`.
static func _off_line(p: Vector2, pts: PackedVector2Array) -> float:
	var best := INF
	for i in pts.size() - 1:
		best = minf(best, p.distance_to(Geometry2D.get_closest_point_to_segment(p, pts[i], pts[i + 1])))
	return best if pts.size() > 1 else (p.distance_to(pts[0]) if pts.size() == 1 else INF)


## The index of `pts`' point nearest `p`.
static func _nearest_index(pts: PackedVector2Array, p: Vector2) -> int:
	var best := 0
	var best_d := INF
	for i in pts.size():
		var d := pts[i].distance_squared_to(p)
		if d < best_d:
			best_d = d
			best = i
	return best


## The index of the point `share` of the way along `pts`.
static func _index_along(pts: PackedVector2Array, share: float) -> int:
	var want := _length(pts, 0, pts.size() - 1) * share
	var l := 0.0
	for i in range(1, pts.size()):
		l += pts[i - 1].distance_to(pts[i])
		if l >= want:
			return i
	return pts.size() - 1


## The way's length from point a to point b (a <= b).
static func _length(pts: PackedVector2Array, a: int, b: int) -> float:
	var l := 0.0
	for i in range(a, b):
		l += pts[i].distance_to(pts[i + 1])
	return l


## The edge arrow's way while the trade is on: to the smiths - along their
## road until the burned bridge is found, then the walk there (round it,
## while it is burned) - and home with the tools. From where the lord is.
func _way_ahead() -> PackedVector3Array:
	var lord := story.level.player.map_position()
	var key := "%d %s %s" % [stage, found, crossing == Vector2.INF]
	if key != _way_key or lord.distance_to(_way_from) > WAY_AGAIN:
		_way_key = key
		_way_from = lord
		var gen := story.map.generator
		if stage == Stage.TOLD and not found:
			_way = PackedVector3Array()
			for q in _road_line(gen, road):
				_way.append(Vector3(q.x, gen.surface_at(q) + 0.2, q.y))
			_way.append(Vector3(site.x, gen.surface_at(site) + 0.2, site.y))
		elif stage == Stage.TOLD:
			# The bridge found: straight at them - the way is his to find.
			_way = PackedVector3Array()
		else:
			_way = story._path3(lord, _tools_to())
	if _way.is_empty():
		var gen := story.map.generator
		return PackedVector3Array([Vector3(lord.x, gen.surface_at(lord) + 0.2, lord.y),
			Vector3(site.x, gen.surface_at(site) + 0.2, site.y)])
	var best := 0
	var best_d := INF
	for i in _way.size():
		var d := Vector2(_way[i].x, _way[i].z).distance_to(lord)
		if d < best_d:
			best_d = d
			best = i
	return _way.slice(best)


## The rebuild's peg: in the river where the bridge stood, a size bigger
## (Zones.extra_spots); a click on it opens the ring with the bridge, built
## at its timber yard by the bank on the village's side (beside the road,
## YARD_BACK from the water). False if the yard fits nowhere there.
func _offer_bridge() -> bool:
	var gen := story.map.generator
	var line := _road_line(gen, road)
	var k := 0
	var best := INF
	for j in line.size():
		var dd := line[j].distance_to(crossing)
		if dd < best:
			best = dd
			k = j
	for back: float in YARD_BACK:
		# Back along the road toward the village (the line starts there).
		var j := k
		var gone := 0.0
		while j > 0 and gone < back:
			gone += line[j].distance_to(line[j - 1])
			j -= 1
		var d := (line[mini(j + 1, line.size() - 1)] - line[j]).normalized()
		for side: float in [1.0, -1.0]:
			var p := line[j] + d.orthogonal() * YARD_SIDE * side
			var cell := gen.cell_at(p)
			if cell < 0 or gen.is_water(p, 0.3):
				continue
			var at := Vector3(p.x, p.y, atan2(-d.y, d.x))
			if story.map.village().fits_at(cell, "bridge", at):
				var a := line[maxi(k - 1, 0)]
				var e := line[mini(k + 1, line.size() - 1)]
				_peg = Vector3(crossing.x, crossing.y, atan2(-(e - a).y, (e - a).x))
				story.level.zones.extra_spots[_peg] = {"id": "bridge", "site": at}
				story.level.spots.invalidate()
				var wi := story.level.world_input as MapControls
				var top := Vector3(crossing.x, gen.surface_at(crossing), crossing.y)
				# (Not over the ring while it is open on the peg.)
				story.prompts.put("bridge", "Bridge", func() -> Variant:
					return null if wi and wi.zone_ring.is_open() else top, 1.6)
				_bank_flags_up(line, k)
				return true
	return false


## The bridge's bank flags: along the road from the crossing (line[k]) both
## ways to where the water ends, a step on - one each side of the river.
const BANK_STEP := 0.8


func _bank_flags_up(line: PackedVector2Array, k: int) -> void:
	_bank_flags_down()
	var gen := story.map.generator
	for dir: int in [-1, 1]:
		var j := k
		while j + dir >= 0 and j + dir < line.size() and gen.is_water(line[j], 0.3):
			j += dir
		var a := line[j]
		var back := line[clampi(j - dir, 0, line.size() - 1)]
		var p := a + (a - back).normalized() * BANK_STEP if a.distance_to(back) > 0.01 else a
		p = story.map.player_paths.walkable_position(p)
		var f := Zones.make_flag(Zones.building_color("bridge"))
		f.name = "BridgeBankFlag"
		story.map.add_child(f)
		f.global_position = Vector3(p.x, gen.surface_at(p), p.y)
		f.scale = Vector3(1.0, 0.05, 1.0)
		f.create_tween().tween_property(f, "scale", Vector3.ONE, 0.35) \
			.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		_bank_flags.append(f)


func _bank_flags_down() -> void:
	for f in _bank_flags:
		if is_instance_valid(f):
			f.queue_free()
	_bank_flags.clear()


## A site went up: the bridge's (ordered on its peg) - its peg and label
## gone (its own panel counts the wood: no goal for it, the user, 2026-12-27).
func _on_site_started(b: PlacedBuilding) -> void:
	if b.def_id != "bridge" or ordered:
		return
	ordered = true
	_yard = b
	var up := BridgeSite.raise(story.map, story.level.construction, b, crossing) # (seen on both banks)
	if up:
		up.begun.connect(_bank_flags_down)
	story.level.zones.extra_spots.erase(_peg)
	_peg = BuildSpots.NONE
	story.level.spots.invalidate.call_deferred()
	story.prompts.remove("bridge")
	story.hud.hint("", "bridge")
	story._bark(0, "%s will see to it." % _builder())


## A site stood: the bridge's - it is laid over the river, the way short.
func _on_site_finished(b: PlacedBuilding) -> void:
	if b.def_id != "bridge" or crossing == Vector2.INF:
		return
	story.map.rebuild_bridge(crossing)
	story.prompts.remove("bridge")
	_bank_flags_down()
	# (The yard's planks are the bridge now: nothing left on the bank.)
	story.map.village().remove_building(b)
	_yard = null
	story.level.spots.invalidate.call_deferred()
	var near := story.level.player.map_position().distance_to(crossing) < LABEL_NEAR
	crossing = Vector2.INF
	if near and guards_near():
		story._bark(0, "The bridge stands again!")
	else:
		story.hud.note("The bridge stands again")


## Going round: dusk to fall as the lord has ridden `ahead` more metres (to
## the nests by the river's head) - the clock runs faster until it is
## night (at most HASTE_MAX times), if dusk would come later.
func _hasten_dusk(ahead: float) -> void:
	var dn := story.level.day_night
	var t := dn.time_of_day
	if t >= Monsters.RISE_AT or t < Monsters.HIDE_AT:
		return # night already
	var ride := maxf(ahead, 1.0) / (story.level.player.speed * RIDE_SPEED)
	var to_dusk := (Monsters.RISE_AT - t) * dn.day_length / dn.clock_rate()
	if to_dusk > ride:
		_haste = minf(to_dusk / ride, HASTE_MAX)


func _process(delta: float) -> void:
	if _haste <= 1.0 or story == null:
		return
	var dn := story.level.day_night
	if dn.paused:
		return
	if dn.time_of_day >= Monsters.RISE_AT or dn.time_of_day < Monsters.HIDE_AT:
		_haste = 1.0 # night
		return
	dn.time_of_day = minf(dn.time_of_day + delta * (_haste - 1.0) * dn.clock_rate() / dn.day_length, Monsters.RISE_AT)


## The old deal: the food off the horse to the master, the tools onto it.
func _trade() -> void:
	var visit := story.map.get_node_or_null("StorageVisit") as StorageVisit
	var lord := story.level.player
	var from := master().sprite
	if visit:
		_trading = true
		visit.hand_over("food", PRICE_FOOD, from)
		await get_tree().create_timer(PRICE_FOOD * StorageVisit.HAND_GAP + StorageVisit.FLY_TIME, false).timeout
		visit.receive(ToolWear.RES, TOOLS_FOR, from)
		await get_tree().create_timer(TOOLS_FOR * StorageVisit.HAND_GAP + StorageVisit.FLY_TIME + 0.1, false).timeout
		_trading = false
		return
	for k in PRICE_FOOD:
		lord.unpack("food")
	lord.carry(ToolWear.RES, TOOLS_FOR)


## The storage the tools go to (null: none stands).
func _tool_store() -> PlacedBuilding:
	return story.level.storage.storage_for(story.level.player.map_position(), ToolWear.RES)


## Where he brings them: its door, else the fire.
func _tools_to() -> Vector2:
	var store := _tool_store()
	var fp := story.map.fire_position()
	return Storage.door(store) if store else Vector2(fp.x, fp.z)


## The put-back hint while the tools are on the horse - or, with no
## storage for them, that one is needed (its own: owner "smiths"; not
## during a talk).
func _put_hint(on: bool) -> void:
	var text := ""
	if on and not story.talk.busy():
		text = PUT_HINT if _tool_store() else NO_STORE_HINT
	if story.hud.hint_of("smiths") != text:
		story.hud.hint(text, "smiths")


## All of `ids` stand in the village.
func _built(ids: Array) -> bool:
	var have := {}
	for b: PlacedBuilding in story.map.village().buildings:
		have[b.def_id] = true
	return ids.all(func(id: String) -> bool: return have.has(id))


## The smiths' place, their road and its burned bridge, laid on the map
## (once, as the story starts): a dry, open cell SITE_DIST from the fire
## (best SITE_BEST), north-east (SITE_NE), whose road from the village -
## the road graph's cheapest, crossings closer than CROSS_MIN to the fire
## and lakes barred - crosses one river; and whose way round (walking, that
## bridge burned) is ACROSS times that road or longer, the longer the
## better. The road is laid (Land.build_road) with its bridge burned
## (LandGenerator.burned_bridges). {site, road, crossing, round}, or {} if
## none fits.
static func plan(map: Land) -> Dictionary:
	var gen := map.generator
	var v := map.village()
	var fp := map.fire_position()
	var fire := Vector2(fp.x, fp.z)
	var ne := Vector2(1.0, -1.0).normalized()
	var barred := {}
	for e in gen.road_edge_line.size():
		for q in gen.road_edge_line[e]:
			var g := gen.surface_at(q)
			if g < gen.settings.water_level + 0.03 or (gen.water_at(q) > g and q.distance_to(fire) < CROSS_MIN):
				barred[e] = gen.road_edge_cost[e]
				gen.road_edge_cost[e] = INF
				break
	var best := {}
	var best_s := INF
	for c: Cell in gen.cells:
		if not c.playable or c.has_river or c.rim or not c.terrain in DRY or v.cells.has(c.id):
			continue
		var off := c.centroid - fire
		var d := off.length()
		var way := off.normalized().dot(ne)
		if d < SITE_DIST.x or d > SITE_DIST.y or way < SITE_NE:
			continue
		if not v.hamlet_ids.is_empty() and c.centroid.distance_to(v.hamlet_center) < SITE_DIST.x * 0.6:
			continue
		var round := _walk_len(map, fire, c.centroid)
		var road := gen.road_path(_node_toward(gen, fire, c.centroid), _node_toward(gen, c.centroid, fire))
		if road.is_empty():
			continue
		var wet := _river_runs(gen, road)
		if wet.size() != 1:
			continue
		var k := round / maxf(_road_len(gen, road), 1.0)
		if k < ACROSS:
			continue
		var s := absf(d - SITE_BEST) * 0.05 - way - minf(k, 3.0) * 0.4
		if s < best_s:
			best_s = s
			best = {"site": c.centroid, "road": road, "crossing": wet[0], "round": round}
	for e: int in barred:
		gen.road_edge_cost[e] = barred[e]
	if not best.is_empty():
		map.build_road(best.road, PackedVector2Array([best.crossing]))
	return best


## How far a walk from a to b is (INF if it can't get there).
static func _walk_len(map: Land, a: Vector2, b: Vector2) -> float:
	var pts := map.player_paths.path(a, b)
	if pts.size() < 2 or pts[pts.size() - 1].distance_to(b) > 3.0:
		return INF
	var l := 0.0
	for i in pts.size() - 1:
		l += pts[i].distance_to(pts[i + 1])
	return l


## The road graph's node within a cell of `from` nearest to `to` (as the
## village's roads start).
static func _node_toward(gen: LandGenerator, from: Vector2, to: Vector2) -> int:
	var r := gen.settings.cell_size * 0.8
	var best := -1
	var best_d := INF
	for i in gen.road_nodes.size():
		var q := gen.road_nodes[i]
		if q.distance_to(from) > r:
			continue
		var d := q.distance_to(to)
		if d < best_d:
			best_d = d
			best = i
	return best if best >= 0 else gen.nearest_road_node(from, r * 3.0)


## Where a road (edges, in order) crosses rivers: the middle of each wet
## run along it (runs less than RoadBoards.JOIN apart are one, as its
## bridges join them).
static func _river_runs(gen: LandGenerator, edges: PackedInt32Array) -> PackedVector2Array:
	const STEP := 0.5
	var out := PackedVector2Array()
	var run := PackedVector2Array()
	var dry := 0
	for q in LandGenerator._resample(_road_line(gen, edges), STEP):
		if gen.water_at(q) > gen.surface_at(q):
			run.append(q)
			dry = 0
		elif not run.is_empty():
			dry += 1
			if dry * STEP > RoadBoards.JOIN:
				out.append(run[run.size() / 2])
				run.clear()
	if not run.is_empty():
		out.append(run[run.size() / 2])
	return out


## A road's (edges, in order) line from end to end: each edge's line turned
## the way the road goes.
static func _road_line(gen: LandGenerator, edges: PackedInt32Array) -> PackedVector2Array:
	var out := PackedVector2Array()
	for i in edges.size():
		var line := gen.road_edge_line[edges[i]]
		var turn := false
		if out.is_empty():
			if edges.size() > 1:
				var next := gen.road_edge_line[edges[1]]
				var end := line[line.size() - 1]
				turn = minf(line[0].distance_to(next[0]), line[0].distance_to(next[next.size() - 1])) \
					< minf(end.distance_to(next[0]), end.distance_to(next[next.size() - 1]))
		else:
			var at := out[out.size() - 1]
			turn = line[line.size() - 1].distance_to(at) < line[0].distance_to(at)
		if turn:
			line = line.duplicate()
			line.reverse()
		out.append_array(line if out.is_empty() else line.slice(1))
	return out


static func _road_len(gen: LandGenerator, edges: PackedInt32Array) -> float:
	var l := 0.0
	for e in edges:
		var line := gen.road_edge_line[e]
		for k in line.size() - 1:
			l += line[k].distance_to(line[k + 1])
	return l
