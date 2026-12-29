extends Node
## The opening of Chapter II (docs/chapter_2_structure.md, the user
## 2026-12-19), from the ride in to the first morning - as Chapter I's
## RoadHome tells its own: LevelTalk for the talks, StoryHud for the goals.
##   journey   the old road from the west; Odo, Harl and Neskon behind him
##   village   Neskon's village, empty: table, door, the drag path. Nobody
##             says where to go then: a trail of feet leads out of it, and
##             only on it do they wonder where it goes
##   watch     the Last Watch, late in the day: old stones and a small fire,
##             a handful of defenders who won't last another night; where his
##             father went; he lights their fire, the defenders go to the three
##             ways in, and Veit tells him how things stand while it gets
##             dark (it stays dark on the map until he is there)
##   night     wings, horns and small worms, wave after wave from the three
##             ways (never the Mireworm: that one stays in the swamp). Only
##             once they are among the people does the circle wake and throw
##             them out; more come till dawn, and none gets in.
##   morning   daylight comes by itself (nobody sleeps); they take him for a
##             wizard: the defenders are his soldiers now
##   tower     up to the old tower on the hill: its people come out, it is
##             his. Two goals from there on, side by side and never put as a
##             choice: rebuild on the hill, reach the Refuge
##             (place_marks.gd shows where the places lie)
## Nobody says what the runes are or why they woke: nobody knows.
## Only people near the lord speak (or call out to him).

const BEATS := ["journey", "village", "watch", "night", "morning", "tower"]
## Dev: a start after them all, the hill's first three stages built (HeadStart).
const HEAD_START := "hill"
## Dev: the same, four shield-bearers more and the quarry just won.
const FREED_START := "quarry"
const HeadStart := preload("res://scripts/levels/splintered_bog/head_start.gd")
const TOWER := "Watchtower"

const VILLAGE := preload("res://scripts/levels/splintered_bog/neskons_village.gd")
const WATCH := preload("res://scripts/levels/splintered_bog/last_watch.gd")
const MARKS := preload("res://scripts/levels/splintered_bog/place_marks.gd")
## The freed Quarry's own steps (carpenter, people and beds, ox, stone).
const RECRUITING := preload("res://scripts/levels/splintered_bog/recruiting.gd")
const HUNT := preload("res://scripts/levels/splintered_bog/refuge_hunt.gd")
const QUARRY_STEPS := preload("res://scripts/levels/splintered_bog/quarry_steps.gd")
const SPEARMAN_PORTRAIT := preload("res://sprites/characters/spearman_portrait.png")

const HARL := 0
const ODO := 1
const NESKON := 2
## His men: name (its look in lower case), arm, voice, bubble (as they are in
## Chapter I). Neskon fights with an axe.
const MEN := [["Harl", "bow", 0.9, Color("5a2620")], ["Odo", "spear", 1.12, Color("1f4a40")],
	["Neskon", "axe", 1.06, Color("33402a")]]
const CAPTAIN := ["Veit", 0.84, Color("3a3f4a")]
## Two of the defenders, from Neskon's village; more of them without a word to
## say, with shields; and the archers up on the old tower's gallery.
const FOLK := [["Ebba", 1.2, Color("4a3040")], ["Cord", 0.96, Color("40382a")]]
const MORE := 0 # (2 till 2026-12-22, and 3 archers; the user: "Overall decrease
## the number of starting soldiers")
const ARCHERS := 1
## Who speaks for the people in the tower.
const KEEPER := ["Hild", 1.12, Color("4a3a24")]

## How far in from the old road's end he starts; what share of the way to the
## village he has ridden when Neskon points ahead.
const START_IN := 4.0
const RISE_AT := 0.42
## How near counts as there: the green, something to look at, the first call
## from the Last Watch, the yard, a fire to light, a man at his post.
const AT_GREEN := 13.0
const LOOK_NEAR := 3.4
const CALL_NEAR := 19.0
## The view's right and near side on the ground.
const ACROSS := Vector2(0.866, -0.5)
const NEARER := Vector2(0.5, 0.866)
const YARD_NEAR := 4.0
const AT_TOWER := 15.0
const LIGHT_NEAR := 3.2
const HEAR := 13.0
## What there is to see in the village (VILLAGE.at), and the way out of it
## uphill.
const TABLE := Vector2(-1.9, -2.6)
const DOOR := Vector2(5.2, 4.9)
const DRAG := Vector2(11.2, -1.4)
const WAY_OUT := Vector2(-3.2, 9.4)
## On the trail of feet up to the Last Watch: this near it, and so far along it
## (m, from the table) when one of them wonders, and when Neskon knows.
const TRAIL_NEAR := 5.0
const WONDER_AT := 23.0
const KNOWS_AT := 38.0
## Hours (DayNightCycle.time_of_day).
const T_START := 0.60
const T_VILLAGE := 0.645
const T_WATCH := 0.69
const T_NIGHT := 0.88
const T_MORNING := 1.36 # (the next day's 0.36)
const DAYBREAK := 16.0
const NIGHTFALL := 26.0
## The beasts of the first night, wave by wave: [from which ways (posts:
## 0 the coast, 1 the mire, 2 the quarry), Stingers, pairs of Badgehorns,
## Miregrubs, s till the next]. The circle wakes at nightfall, before the
## first (the user, 2026-12-21: nothing else may seem to wake it); they are
## thrown back at its edge, try again and circle it; the men hold inside and
## strike what reaches the edge (_prey_spot, _man_posts).
const WAVES := [[[0], 10, 0, 0, 6.0], [[1], 5, 0, 5, 5.0], [[2], 5, 3, 0, 6.0], [[0, 1, 2], 12, 2, 4, 0.0],
	[[0, 1, 2], 9, 2, 3, 8.0], [[0, 1, 2], 8, 2, 3, 8.0], [[0, 1, 2], 5, 0, 0, 7.0]]
const AMONG := 11.0
## The posts: so far inside the circle's edge (within a spear's reach of it).
const POST_IN := 2.0
## How far outside the circle they come out of the dark (those on foot are
## slower: nearer), and how far to the sides of their way.
const WINGS_FROM := Vector2(9.0, 16.0)
const HORNS_FROM := 8.0
const WORMS_FROM := 4.0
const WAY_WIDE := 0.6
## The circle wakes: the signs from the edge in, then the stone (s); then it
## reaches from the stone out to the edge, over so long; the view stays back so
## long in all.
const WAKE := 2.6
const REACH_OUT := 0.7
const WAKE_VIEW := 6.0
## What Veit tells him while it gets dark (the user's facts,
## 2026-12-20; the three ways are where the posts are).
const TELLS := [["Worms and wings, out of the south."], ["Horns, down from the quarry."],
	["The weak hide in the tower."], ["The rest sleep in tents. Not for long."]] # (picked by the user, 2026-12-22)
## What rebuilding on the hill asks for, in stages (the user,
## 2026-12-21: carpenter + wood; homes + farms + palisades; soldiers to free
## the quarry; stone for towers), each shown once the one before is done:
## [what (_have), line, how many (0: all who live there)]. The workshop
## first: without one nothing else can be ordered (BuildRange). The palisade's
## counts the buildings within it, and is open again once a new one stands
## outside (2026-12-20). A farm is counted, not its fields (2026-12-21).
## Stage 3 is the way to more soldiers as the game has it (the user,
## 2026-12-21): a second carpenter (the first one builds), his workshop
## switched to bows, a camp, an archer there to drill the recruits: Harl
## can (a veteran, as all the lord's companions). Archers to hold the hill,
## then shield-bearers to take the quarry (the user, 2026-12-22: "Archers are
## great for defense, shield-bearers are best for attacking the quarry!"): a
## stage each. A quarry freed without them closes its stage all the same.
const HILL_STAGES := [
	[["carpenter", "Build a carpenter's workshop", 1], ["woodcamp", "Build a woodcamp", 1],
		["reedcamp", "Build a reedcamp", 1]], # (the user, 2026-12-22: huts, farms and most mending take reed)
	[["beds", "A bed for everyone", 0], ["farm", "Build a farm", 1], ["wall", "Put up some palisades", 3]],
	[["bows", "Make bows", 4], ["training_camp", "Build a training camp", 1], ["archers", "Train archers", 4]],
	[["shields", "Make shields", 4], ["shield_bearers", "Train shield-bearers", 4], ["quarry", "Free the quarry", 1]],
	[["stone_tower", "Build a stone tower", 1]]] # (its stone: the Quarry's own steps, quarry_steps.gd)
## Left out of the list as obvious or optional (the user, 2026-12-22: "too
## many steps in step 3"): the apprentice, the second workshop, the soldier
## sent to drill; the talk (NEXT) and the click lessons still tell of them.
const UNLISTED := {2: [["apprentice", 1], ["trainer", 1]], 3: [["shield_trainer", 1]]}
## What is said as each stage opens - the one before all done - once, by one
## of his soldiers or the hill's people near him (the user, 2026-12-22: "add
## dialogues inbetween that explain the next step!", then "when you finished
## all parts of a group not inbetween as you often build them in parallel"):
## by day, NEXT_AFTER s after it opened, never over the build ring or an alarm.
## One line of each is a hint how to play it well (the user, 2026-12-22: "you
## can also add hint's like 'hut's close to their workplaces'"): only true ones -
## the workshop's range (BuildRange), the free bed nearest a workplace, the
## Badgehorns' sleep by day, the longer shot from up high (Spearmen._high).
const NEXT := [
	["A carpenter's workshop first.", "Keep it central. We build around it.",
		"Then wood and reed.", "There's a bog just east of the tower."],
	["Our people need beds, and a farm.", "Put the huts close to their work.",
		"And palisades. Horns break houses otherwise."],
	["Now archers, to hold this hill.",
		"A second carpenter could make bows.", "Harl can teach at a training camp."],
	["For towers we need stones from the quarry. Horned beasts hold it.", "Bows won't stop the horns. Shields will.",
		"A veteran shield-bearer can teach.", "If we go by day, they might still sleep."],
	["A stone tower would help to hold the hill.",
		"Two archers on top. A few of those, and we hold."]]
## The last stage's goal, on its own.
const TOWER_GOAL := "Hold the hill"
const NEXT_AFTER := 5.0
const NEXT_DAY := Vector2(0.28, 0.66)
## The clicks of stages 3 and 4 no one teaches before (ClickGuide; "apprentice" is
## Chapter I's own lesson, taught once).
const LESSONS := {2: ["apprentice", "bows", "trainer", "archers"],
	3: ["shields", "shield_trainer", "shield_bearers"]} # (by stage, from 0)
## The stone tower's building (the tower chat's: 8 stone, 6 wood; Splintered Bog only).
const STONE_TOWER := "stone_tower"
## The two ways to the Refuge.
const ROUTES := [["North: the long road past the horned beasts", false], ["Or south: through the mire", false]]
## What he is told on the way to a place, by Veit - or by Neskon, out of
## Veit's earshot (TOLD_NEAR).
const TOLD_NEAR := 24.0
const QUARRY_NEAR := 48.0
const NEAR_QUARRY := "The horned ones sleep by day. Keep off them."
const IN_MIRE := "Careful in the mire. We lost nine to the beast."
## So near the old tower or the circle the shelter is offered at night (the
## Refuge lies 33 m from the tower).
const HILL_NEAR := 28.0
const BARK_HOLD := 2.2
const BARK_PER_CHAR := 0.05

var level: Chapter1
var map: Land
var talk: LevelTalk
var hud: StoryHud
var prompts: WorldPrompts
var arrow: EdgeArrow
var emotes: EmoteBubbles
var guide: ClickGuide
var beat := ""
## No beast comes while this holds (the level's script reads it).
var quiet := true
## The tower and its people are his.
var home := false

var _men: Array[RoadHome.Voice] = []
var _veit: RoadHome.Voice
var _folk: Array[RoadHome.Voice] = []
var _guards: Array[Spearmen.Spearman] = []
var _walls: WATCH
## Of the Last Watch: its fire, where they gather to talk, and the posts round
## it ({at, out}: the south one first).
var _fire := Vector2.ZERO
var _yard := Vector2.ZERO
var _posts: Array[Dictionary] = []
var _keeper: RoadHome.Voice
var _day := T_START
var _day_to := T_START
var _day_rate := 0.01
var _falling := false
var _kept := {} # (the villagers' settings while the story holds them)
var _shots := 0
var _marks: MARKS
var _quarry_steps: QUARRY_STEPS
var recruiting: RECRUITING
var hunt: HUNT
var _places: Node # (three_places.gd)


## Where he is when beat `from` starts.
static func start_point(p_map: Land, from: String) -> Vector2:
	match from:
		"village": return VILLAGE.GREEN + Vector2(-21.0, 2.0)
		"watch": return VILLAGE.at(WAY_OUT.x, WAY_OUT.y + 3.0)
		"night", "morning", "tower", "hill", "quarry": return p_map.player_paths.walkable_position(WATCH.HEART + Vector2(3.7, 2.4))
	return road_start(p_map)


## On the old road where it comes onto the map (its track goes on out there:
## Land's road_tails), a little way in toward the village.
static func road_start(p_map: Land) -> Vector2:
	var tails := p_map.generator.road_tails
	var end: Vector2 = tails[0][0] if not tails.is_empty() else VILLAGE.GREEN + Vector2(-57.0, -6.0)
	var way := p_map.player_paths.path(p_map.player_paths.walkable_position(end), VILLAGE.GREEN)
	var left := START_IN
	for i in way.size() - 1:
		var d := way[i].distance_to(way[i + 1])
		if d >= left:
			return way[i].lerp(way[i + 1], left / d)
		left -= d
	return p_map.player_paths.walkable_position(end)


func setup(p_level: Chapter1) -> void:
	level = p_level
	map = level.map
	_walls = map.get_node("LastWatch") as WATCH
	_find_watch()
	talk = LevelTalk.add_to(level)
	talk.auto = level.args.has("autotalk")
	hud = StoryHud.new()
	level.add_child(hud)
	hud.auto_fold = true
	hud.top_bar = level.ui.get_node_or_null("ResourceBar") as Control
	prompts = WorldPrompts.new()
	prompts.setup(level, hud.view_band)
	level.add_child(prompts)
	arrow = EdgeArrow.add_to(level, prompts, hud.view_band)
	emotes = EmoteBubbles.add_to(level)
	guide = ClickGuide.new()
	guide.name = "ClickGuide"
	add_child(guide)
	guide.setup(level, prompts, arrow)
	var vg := map.villagers()
	_kept = {"arrivals": vg.arrivals}
	vg.arrivals = false
	for n: String in MEN.map(func(m: Array) -> String: return m[0]) + FOLK.map(func(m: Array) -> String: return m[0]) + [CAPTAIN[0], KEEPER[0]]:
		if not vg.kept_names.has(n):
			vg.kept_names.append(n)
	if not vg.spared.has(KEEPER[0]):
		vg.spared.append(KEEPER[0]) # (the story's own: never dies)
	level.world_input.settle = false
	level.show_settlement(false)
	level.day_night.paused = true
	map.spearmen().awake_while = func() -> bool: return not home or talk.busy()
	_places = map.get_node_or_null("ThreePlaces")
	if _places:
		_places.set_lost("Quarry", true)
		_places.shut_home()
	_marks = MARKS.new()
	_marks.setup(level, func() -> Rect2:
		var b := hud.view_band()
		var bar := hud.top_bar.get_global_rect().end.y if hud.top_bar and hud.top_bar.is_visible_in_tree() else 0.0
		var cut := clampf(bar - b.position.y, 0.0, b.size.y)
		return Rect2(b.position.x, b.position.y + cut, b.size.x, b.size.y - cut), hud.edge_room)
	level.add_child(_marks)
	_quarry_steps = QUARRY_STEPS.new()
	_quarry_steps.name = "QuarrySteps"
	add_child(_quarry_steps)
	_quarry_steps.setup(self)
	recruiting = RECRUITING.new()
	recruiting.name = "Recruiting"
	add_child(recruiting)
	recruiting.setup(self)
	recruiting.wanted = _quarry_steps.wanted
	hunt = HUNT.new()
	hunt.name = "RefugeHunt"
	add_child(hunt)
	hunt.setup(self)
	_hide_watch()
	_walls.awake = 0.0
	_meet_men()
	_meet_watch()
	level.player.respawn = false
	level.player.fell.connect(_fell)
	hud._black.modulate.a = 1.0
	_run.call_deferred(String(level.args.get("beat", "journey")))


func _run(from: String) -> void:
	if talk.auto and level.args.has("fast"):
		Engine.time_scale = float(level.args.fast)
	var freed := from == FREED_START
	var ahead := from == HEAD_START or freed
	var i := BEATS.size() - 1 if ahead else maxi(BEATS.find(from), 0)
	_found = i >= 3
	if i < 3 and _embers():
		_embers().go_out()
	map.ward.on = i >= 4 # (no circle yet: it wakes in the night)
	_set_day([T_START, T_VILLAGE, T_WATCH, T_WATCH, T_NIGHT, T_MORNING][i])
	if i >= 3:
		_gather(true)
	if i >= 4:
		_walls.awake = 1.0
	if i >= 5:
		_take_command()
	level.world_input.select_player()
	if ahead:
		_man_gallery()
		_hand_over()
		level.player.teleport(map.player_paths.walkable_position(_place("Quarry").center if freed else _tower_at() + Vector2(4.0, 5.0)))
		for k in _men.size():
			_put(_men[k].man, _me() + Vector2.from_angle(0.8 + k * 2.0) * 2.2)
		_call_men()
		await _wait(0.5) # (the village's own stock is laid by then)
		HeadStart.build(self, freed)
		_ask()
		hud.fade(false, 1.2)
		print("BEAT done")
		return
	for b: String in BEATS.slice(i):
		beat = b
		print("BEAT ", b)
		if b == from and b != "journey":
			hud.fade(false, 1.2)
		await call("_" + b)
	beat = ""
	print("BEAT done")
	if level.args.has("film"):
		await _wait(3.0)
		await _shot("end")
		get_tree().quit()


# ---------------------------------------------------------------------------
# The ride in
# ---------------------------------------------------------------------------

func _journey() -> void:
	var i := Campaign.index_of(level.scene_file_path)
	await hud.card(Campaign.full_name(i) if i >= 0 else "Chapter II", "", 2.5)
	await _say(ODO, "This swamp smells different.")
	_shot("ride")
	await _say(HARL, "Already full reedfolk, are you? Looks like any other to me.")
	await _say(HARL, "We're further north now.")
	talk.end()
	hud.objective("Ride to Neskon's village")
	hud.hint("[RMB] Ride along the road")
	_point(VILLAGE.GREEN)
	var from := _me()
	var all := maxf(from.distance_to(VILLAGE.GREEN), 1.0)
	var said := false
	_go(VILLAGE.GREEN + Vector2(-9.0, 1.0))
	while _me().distance_to(VILLAGE.GREEN) > AT_GREEN:
		await get_tree().process_frame
		if _me().distance_to(from) > 9.0:
			hud.hint("")
		_hour(lerpf(T_START, T_VILLAGE, _share(from, all)))
		if not said and _share(from, all) > RISE_AT:
			said = true
			_bark(_men[NESKON], "Over that rise. My hometown, you will see!")
			_shot("rise", 1.5)
	hud.hint("")


# ---------------------------------------------------------------------------
# The empty village
# ---------------------------------------------------------------------------

func _village() -> void:
	_hour(T_VILLAGE)
	arrow.route = Callable()
	hud.objective("")
	# Nothing, for a moment.
	await _wait(2.5)
	_bark(_men[NESKON], "Hello?")
	await _wait(3.0)
	_bark(_men[NESKON], "...Father?")
	_shot("empty", 1.5)
	await _wait(4.5)
	_bark(_men[NESKON], "...Anyone?")
	await _wait(3.0)
	hud.objective("Search the village")
	var left := {"table": [TABLE, "Look at the table"], "door": [DOOR, "Look at the open door"], "drag": [DRAG, "Look at the ground"]}
	var all := left.duplicate()
	var village := map.get_node("NeskonsVillage") as VILLAGE
	while true:
		village.look_spots(left.keys())
		hud.tasks(all.keys().map(func(k: String) -> Array: return [all[k][1], not left.has(k)]))
		if left.is_empty():
			break
		for k: String in left:
			prompts.put(k, "[RMB] Look", _over(VILLAGE.at(left[k][0].x, left[k][0].y)), 1.8)
		var found := ""
		_go(VILLAGE.at(left.values()[0][0].x, left.values()[0][0].y))
		while found == "":
			await get_tree().process_frame
			for k: String in left:
				if _me().distance_to(VILLAGE.at(left[k][0].x, left[k][0].y)) < LOOK_NEAR:
					found = k
		left.erase(found)
		prompts.remove_all()
		village.look_spots([])
		await _come()
		match found:
			"table":
				await _say(HARL, "Looks like they left in a hurry.")
			"door":
				await _say(NESKON, "My father's door.")
				await _say(NESKON, "He never leaves it open.")
			"drag":
				await _say(ODO, "What in all seven realms leaves such tracks?")
				_shot("drag")
				await talk.say(level.player, "Worms. But I've never seen them this big...")
		talk.end()
	await _wait(0.8)
	await _come()
	await _say(HARL, "Where is everybody?")
	talk.end()


# ---------------------------------------------------------------------------
# The Last Watch
# ---------------------------------------------------------------------------

## Nothing says where to go (the user, 2026-12-20): the goal has no step and no
## arrow. Only once he follows the trail do they wonder, and Neskon knows on the
## way.
func _arrive_at_watch() -> void:
	hud.objective("Find where the villagers have gone")
	var gate := _posts[0].at as Vector2
	var trail := (map.get_node("NeskonsVillage") as VILLAGE)._up
	var wondered := false
	var known := false
	_follow(trail)
	var far := maxf(_me().distance_to(gate), CALL_NEAR + 1.0)
	while _me().distance_to(gate) > CALL_NEAR:
		await get_tree().process_frame
		_hour(lerpf(T_VILLAGE, T_WATCH, 1.0 - clampf((_me().distance_to(gate) - CALL_NEAR) / (far - CALL_NEAR), 0.0, 1.0)))
		var along := _along(trail)
		if not wondered and along > WONDER_AT:
			wondered = true
			_bark(_men[HARL], "Where does this lead?")
			_shot("trail", 0.5)
		elif not known and along > KNOWS_AT:
			known = true
			_bark(_men[NESKON], "The Last Watch...")
			await _wait(BARK_HOLD + 0.8)
			_bark(_men[NESKON], "Old stones. Nobody goes there.")
	_hour(T_WATCH)
	if not known: # (he came up some other way)
		_bark(_men[NESKON], "The Last Watch...")
		await _wait(BARK_HOLD + 0.5)
	_bark(_veit, "Riders! Come here!")
	emotes.pop(_veit)
	_shot("riders", 1.5)
	_show_watch()
	_point(_yard)
	await _wait(1.5)
	_gather(false)
	while _me().distance_to(_yard) > YARD_NEAR:
		await get_tree().process_frame
	arrow.route = Callable()
	hud.objective("")
	await talk.take_floor()
	await _come([_veit])


## (--autotalk: up along the trail.)
func _follow(way: PackedVector2Array) -> void:
	if talk.auto:
		for i in range(way.size() / 3, way.size(), 8):
			_go(way[i])
			while _me().distance_to(map.player_paths.walkable_position(way[i])) > 1.5:
				await get_tree().process_frame
		_go(_yard + NEARER * 1.5)


## How far along `way` he is (m; 0: not on it).
func _along(way: PackedVector2Array) -> float:
	var gone := 0.0
	var best := TRAIL_NEAR
	var at := 0.0
	for i in way.size() - 1:
		var q := Geometry2D.get_closest_point_to_segment(_me(), way[i], way[i + 1])
		if q.distance_to(_me()) < best:
			best = q.distance_to(_me())
			at = gone + way[i].distance_to(q)
		gone += way[i].distance_to(way[i + 1])
	return at


func _watch() -> void:
	await _arrive_at_watch()
	_shot("watch")
	emotes.pop(_men[NESKON])
	await _say(NESKON, "Ebba? Cord!")
	if _there(_folk[0]):
		await talk.say(_folk[0], "Neskon! We thought you dead.")
	await _say(NESKON, "Where is my father?")
	if _there(_folk[0]):
		await talk.say(_folk[0], "Gone east, to help the swamp village.")
	if _there(_folk[1]):
		await talk.say(_folk[1], "Their folk needed him more.")
	await _say(NESKON, "That is him.")
	await talk.say(_veit, "But even up here we barely hold up.")
	await talk.say(_veit, "Every night.")
	if _there(_folk[1]):
		await talk.say(_folk[1], "We won't last another.")
	await talk.say(_veit, "Help us, my lord. Light the fire.")
	talk.end()
	await _ready_up()


## The one thing left to do before dark: the small fire is out, he lights it.
func _ready_up() -> void:
	_man_posts()
	hud.objective("Light the fire")
	# Outlined and pulsing gold, as a click to learn (ClickGuide; the user,
	# 2026-12-21: "light the fire need outline as well"); the plain prompt if
	# the guide is busy or the stones aren't found.
	var stones := _fire_stones()
	var guided := stones != null and guide.take(LIGHT_LESSON)
	if guided:
		guide.point("[RMB] Light the fire", stones, 1.6)
	else:
		prompts.put("fire", "[RMB] Light the fire", _over(_fire), 1.6)
	var by := map.player_paths.walkable_position(_fire + NEARER * 2.0)
	_go(by)
	while _me().distance_to(_fire) > maxf(LIGHT_NEAR, by.distance_to(_fire) + 0.6):
		await get_tree().process_frame
	if guided:
		guide.clear()
		guide.release(LIGHT_LESSON)
	prompts.remove_all()
	level.audio.play("plop_high")
	if _embers():
		_embers().kindle()
	hud.objective("Survive the night")
	hud.objective_urgent() # (red every night, the first too: the user)
	_shot("lit", 2.0)
	await _wait(1.5)


const LIGHT_LESSON := "light_watch_fire"


## The ring of stones the small fire burns in (last_watch.gd: "FireStones",
## else the mesh standing where the fire is).
func _fire_stones() -> Node3D:
	var named := _walls.get_node_or_null("FireStones") as Node3D
	if named:
		return named
	for c in _walls.get_children():
		if c is MeshInstance3D and Vector2(c.position.x, c.position.z).distance_to(_walls.fire_at) < 0.1:
			return c
	return null


## The small fire of the stones (null: none, as the village it was).
func _embers() -> WatchFire:
	return _walls.get_node_or_null("Fire") as WatchFire


## The defenders out at the three ways in, Veit and Cord stay by the fire.
## They hold there (the player's hold: nothing beyond their reach) - a step
## inside the circle's edge, never out of it (the user, 2026-12-21: the
## people use the protection).
func _man_posts() -> void:
	var sp := map.spearmen()
	var out: Array = [_guards[1]] + _guards.slice(3)
	for k in mini(out.size(), _posts.size()):
		if sp.index_of(out[k]) >= 0:
			sp.send([sp.index_of(out[k])], _inside(WATCH.HEART + (_posts[k].out as Vector2) * (WATCH.SIGN - POST_IN)), true)
	for g: Spearmen.Spearman in [_guards[0], _guards[2]]: # (Veit and Cord by the fire)
		if sp.index_of(g) >= 0:
			sp.send([sp.index_of(g)], _inside(g.pos), true)


## Walkable ground at `q`, pulled in toward the middle until it lies inside
## the circle (POST_IN short of its edge at most).
func _inside(q: Vector2) -> Vector2:
	var at := map.player_paths.walkable_position(q)
	var r := WATCH.SIGN - POST_IN
	while at.distance_to(WATCH.HEART) > WATCH.SIGN - 1.0 and r > 1.0:
		r -= 1.0
		at = map.player_paths.walkable_position(WATCH.HEART + (q - WATCH.HEART).normalized() * minf(r, q.distance_to(WATCH.HEART)))
	return at


# ---------------------------------------------------------------------------
# The night
# ---------------------------------------------------------------------------

func _night() -> void:
	hud.objective("Survive the night")
	hud.objective_urgent()
	_day_to = T_NIGHT
	_day_rate = (T_NIGHT - _day) / NIGHTFALL
	_man_posts()
	_look_out()
	# (Nobody is spared that night but his own three: what falls, dies - the
	# user, 2026-12-21: "the dead people should actually die".)
	for part: Array in TELLS:
		for line: String in part:
			_bark(_veit, line)
			await _wait(BARK_HOLD + BARK_PER_CHAR * line.length() + (0.2 if line != part[-1] else 1.0))
	while _day < T_NIGHT - 0.01:
		await get_tree().process_frame
	var thrown := {}
	map.ward.repelled.connect(func(bt: Object, kind: StringName, _at: Vector2) -> void: thrown[bt] = kind)
	await _runes_wake()
	_bark(_men[HARL], "I hear wings.")
	_shot("waiting", 0.5)
	quiet = false # (the night's own come too)
	_rng.seed = 7
	await _wait(2.0)
	_bark(_veit, "Hold!")
	_hold_men(true)
	var tents := _tents()
	if tents:
		tents.caller = _veit.man # (he calls those of a broken tent over: hill_tents.gd)
	for k in WAVES.size():
		_wave_comes(WAVES[k])
		match k:
			2: _later(3.0, func() -> void: _bark(_men[ODO], "Horns! From the quarry!"))
			4: _later(3.0, func() -> void: _bark(_veit, "Why can't they reach us?"))
			3: _shot("overrun", 8.0)
		await _wait(WAVES[k][4] + 2.0)
	print("NIGHT thrown back ", thrown.size(), " among them ", _among(), " lowest fps ", _slowest)


## His own men (Harl, Odo, Neskon) hold by him through the night: they strike
## what reaches them and chase nothing out (Spearman.hold); free again by day.
func _hold_men(on: bool) -> void:
	for v in _men:
		if is_instance_valid(v.man):
			v.man.hold = on


## How many of the night's beasts are among the people now.
func _among() -> int:
	var n := 0
	for g in _guests:
		n += _spots(g).filter(func(p: Vector2) -> bool: return p.distance_to(WATCH.HEART) < AMONG).size()
	return n


## Where the beasts of guest `g` are.
func _spots(g: Array) -> Array:
	if "beasts" in g[1]:
		return g[1].beasts.map(func(b: Object) -> Vector2: return b.pos)
	if g[0] == map.monsters():
		return [g[1].pos] if map.monsters().alive(g[1]) else []
	return [g[1].pos] if g[1].state != g[0].St.DUG else []


func _later(secs: float, what: Callable) -> void:
	await _wait(secs)
	what.call()


var _rng := RandomNumberGenerator.new()


## One wave (WAVES) out of the dark, each beast for a spot of its own among the
## people.
func _wave_comes(wave: Array) -> void:
	var horns := level.find_child("Badgehorns", true, false)
	var grubs := level.find_child("Miregrubs", true, false)
	if grubs:
		for q in _ways_in(wave[3], WATCH.SIGN + WORMS_FROM, wave[0]):
			_guests.append([grubs, grubs.send(q, _prey_spot())])
	if horns:
		for q in _ways_in(wave[2], WATCH.SIGN + HORNS_FROM, wave[0]):
			var tent := _horn_tent()
			if tent.is_finite():
				_guests.append([horns, horns.raid(q, PackedVector2Array([tent]), _town(TOWER), 2, "small")])
				horns_went.tents += 1
			else:
				_guests.append([horns, horns.send(q, _prey_spot(), 2, "small")])
				horns_went.circle += 1
	for i: int in wave[1]:
		for tries in 8:
			var out: Vector2 = _posts[wave[0][i % wave[0].size()]].out
			var q := _out_there(out.angle() + _rng.randf_range(-WAY_WIDE, WAY_WIDE), WATCH.SIGN + _rng.randf_range(WINGS_FROM.x, WINGS_FROM.y))
			if q.is_finite():
				_guests.append([map.monsters(), map.monsters().send(q, _prey_spot())])
				break
		await _wait(0.12)


## Somewhere near one of the people: one outside the circle first (he or his
## men, if they go out); else one inside it - the beast is thrown back at the
## edge and tries again.
func _prey_spot() -> Vector2:
	var men: Array = _guards.map(func(s: Spearmen.Spearman) -> Vector2: return s.pos) + _men.map(func(v: RoadHome.Voice) -> Vector2: return v.man.pos) + [_me()]
	var out := men.filter(func(p: Vector2) -> bool: return not map.ward.near(p, 1.0))
	if not out.is_empty():
		men = out
	var at: Vector2 = men[_rng.randi() % men.size()]
	return map.player_paths.walkable_position(at + Vector2.from_angle(_rng.randf() * TAU) * _rng.randf_range(0.5, 2.5))


## Horned beasts go for the tents still standing, all of them (the user,
## 2026-12-21: "badgehorns should really target the tents instead of running
## into the circle"): a raid on the old tower's place by way of one
## (Badgehorns.raid: they strike what they find there). Only with no tent up
## do they test the circle's edge (INF: _prey_spot).
func _horn_tent() -> Vector2:
	var tents := _tents()
	var up: Array = tents.standing() if tents else []
	if up.is_empty() or _town(TOWER) == null:
		return Vector2.INF
	return up[_rng.randi() % up.size()]


## Pairs of horned beasts sent that night: at tents, at the circle (a count
## for the checks).
var horns_went := {"tents": 0, "circle": 0}


## The hill's tents (hill_tents.gd; rebuilt with the map: looked up each time).
func _tents() -> Node:
	return map.get_node_or_null("ThreePlaces/HillTents")


## The beasts of that night: [their kind's node, Monster, Sett or Grub].
var _guests: Array = []


## `n` spots `r` off the middle of the circle, spread over the ways `by`
## (posts), with no detour on foot (cliffs, water) to the circle; from
## anywhere round it if those ways have none.
func _ways_in(n: int, r: float, by: Array) -> PackedVector2Array:
	var out := PackedVector2Array()
	if n <= 0:
		return out
	if not _straight.has(r):
		_straight[r] = range(SIDES).map(_straight_in.bind(r)).filter(func(q: Vector2) -> bool: return q.is_finite())
	var all: Array = _straight[r]
	var good := all.filter(func(q: Vector2) -> bool:
		return by.any(func(k: int) -> bool: return absf((_posts[k].out as Vector2).angle_to(q - WATCH.HEART)) < WAY_WIDE * 1.4))
	if good.is_empty():
		good = all
	for i in mini(n, good.size() * 2):
		var q: Vector2 = good[int((i + 0.5) * good.size() / n) % good.size()]
		out.append(map.player_paths.walkable_position(q + Vector2.from_angle(_rng.randf() * TAU) * 0.8))
	return out


const SIDES := 48
var _straight := {} # (_ways_in: r -> spots)


## The spot `r` off the middle on side `i` (of SIDES), if the way in from
## there is straight (INF: not).
func _straight_in(i: int, r: float) -> Vector2:
	var q := _out_there(TAU * i / SIDES, r)
	if not q.is_finite():
		return q
	var way := map.beast_paths().path(q, WATCH.HEART)
	var long := 0.0
	for k in way.size() - 1:
		if way[k].distance_to(WATCH.HEART) < WATCH.SIGN:
			break
		long += way[k].distance_to(way[k + 1])
	return q if long > 0.0 and long < (r - WATCH.SIGN) * 1.6 + 3.0 else Vector2.INF


## Finds those spots while it gets dark, one side a frame (no hitch later).
func _look_out() -> void:
	for r: float in [WATCH.SIGN + WORMS_FROM, WATCH.SIGN + HORNS_FROM]:
		var good := []
		for i in SIDES:
			var q := _straight_in(i, r)
			if q.is_finite():
				good.append(q)
			await get_tree().process_frame
		_straight[r] = good


## Open ground `r` off the middle of the circle, way `a` (INF: none).
func _out_there(a: float, r: float) -> Vector2:
	var q := WATCH.HEART + Vector2.from_angle(a) * r
	var id := map.generator.cell_at(q)
	if id < 0 or not map.cells[id].playable:
		return Vector2.INF
	q = map.player_paths.walkable_position(q)
	return Vector2.INF if q.distance_to(WATCH.HEART) < WATCH.SIGN + 1.0 else q


## The first night's beasts turn away at daybreak (_morning): what will not go
## by itself with the light is sent.
func _send_off() -> void:
	for g: Array in _guests:
		if g[1] == null or not is_instance_valid(g[0]):
			continue
		if "beasts" in g[1]:
			# (Home to the quarry: where they came out of the dark is in plain
			# view by day.)
			g[0].leave(g[1], map.beast_paths().walkable_position(_place("Quarry").center))
		else:
			g[0].leave(g[1])


## The day by when every beast of the first night left by itself (Monsters
## hide by HIDE_AT + half HIDE_SPREAD, Badgehorns go home from DAWN), and
## how long the morning waits on top for the last of them to go out of sight.
const GONE_BY := 0.31
const GONE_WAIT := 20.0
## The talk waits (GONE_WAIT at most) while one is this near past the
## circle's edge, or twice that from him.
const LEFT_NEAR := 8.0


func _guest_near(g: Array) -> bool:
	return _spots(g).any(func(p: Vector2) -> bool: return p.distance_to(WATCH.HEART) < WATCH.SIGN + LEFT_NEAR or p.distance_to(_me()) < LEFT_NEAR * 2.0)


## That night's beasts are gone by day, each once it is off the
## screen or nobody sees it.
func _clear_guests() -> void:
	for g: Array in _guests.duplicate():
		if _spots(g).any(_on_screen):
			continue
		g[0].drop(g[1])
		_guests.erase(g)


## The Last Watch comes out of the dark (the fog of war) as he gets there:
## until then nobody up there sees anything for him.
func _hide_watch() -> void:
	var all: Callable = map.fog_of_war().sources
	map.fog_of_war().sources = func() -> Dictionary:
		var s: Dictionary = all.call()
		if home:
			return s
		# Before the old tower is his, only he and his men see - and, once he
		# found it, those at the Last Watch (its defenders, its tent people):
		# no building, lookout or Watchtower person anywhere else (the user,
		# 2026-12-21: "why is the tower already revealed").
		var tents := _tents()
		var camp: Array = tents.camp_folk() if tents and tents.has_method("camp_folk") else []
		for k: Variant in s.keys():
			if k == level.player or _men.any(func(v: RoadHome.Voice) -> bool: return v.man == k):
				continue
			var at := Vector2(s[k].x, s[k].y) if s[k] is Vector3 else Vector2.INF
			if not _found or _archers.has(k) or k is PlacedBuilding or (k is Villagers.Worker and not camp.has(k)) \
					or at.distance_to(WATCH.HEART) > WATCH.SIGN + WATCH_SEEN:
				s.erase(k)
		return s


## Those this far outside the circle's edge still count as at the Last Watch
## (its tents stand 2.5-4 m out).
const WATCH_SEEN := 6.0


func _show_watch() -> void:
	_found = true


var _found := false


## The signs come up out of the dark, from the edge in to the stone in the
## middle; then the circle reaches from the stone out, and every beast in it is
## flung out. The view draws back to see it. Nobody falls meanwhile.
func _runes_wake() -> void:
	_me_stop()
	level.cutscene(true)
	var mid := get_viewport().get_visible_rect().size * 0.5
	var was := level.rig._zoom_step
	level.rig._set_zoom_step(level.rig._step_for(27.0), mid)
	var t := 0.0
	var said := false
	while t < WAKE_VIEW:
		level.rig.frame(WATCH.HEART, 0.0)
		_walls.awake = smoothstep(0.0, 1.0, clampf(t / WAKE, 0.0, 1.0))
		if not said and t > WAKE * 0.4:
			said = true
			_bark(_folk[0], "Look, the ground!")
			_shot("runes")
		if t >= WAKE:
			if not map.ward.on:
				map.ward.on = true
				_shot("flung", REACH_OUT * 0.8)
			map.ward.radius = WATCH.SIGN * clampf((t - WAKE) / REACH_OUT, 0.02, 1.0)
		else:
			level.player.health = maxf(level.player.health, 6.0)
			for v in _men:
				v.man.health = maxf(v.man.health, 6.0)
		await get_tree().process_frame
		t += get_process_delta_time()
	_walls.awake = 1.0
	map.ward.radius = WATCH.SIGN
	level.rig.unframe()
	level.rig._set_zoom_step(was, mid)
	level.rig.follow(level.player)
	level.cutscene(false)


# ---------------------------------------------------------------------------
# The first morning
# ---------------------------------------------------------------------------

func _morning() -> void:
	# Nobody sleeps. The last ones go with the light; then they come to him,
	# wherever he stands.
	quiet = true
	var tents := _tents()
	if tents:
		tents.caller = null
	_day_to = T_MORNING
	_day_rate = (T_MORNING - _day) / DAYBREAK
	# The beasts go with the light, in sight, back into the dark (the user,
	# 2026-12-21: "the beasts did not leave"): the raids called off, the
	# worms off to their holes; the wings hide and the horns go home by
	# themselves as the day comes (Monsters.HIDE_AT, Badgehorns.DAWN). The
	# men hold till then; the talk waits till they are gone or out of sight.
	_send_off()
	while _day < 1.0 + GONE_BY:
		await get_tree().process_frame
	var t := 0.0
	while _guests.any(_guest_near) and t < GONE_WAIT:
		await get_tree().process_frame
		t += get_process_delta_time()
	# (None is ever taken away in sight: _clear_guests.)
	for s in _guards:
		s.spared = false
	_hold_men(false)
	hud.objective("")
	_call_men()
	_gather(false, _me() if _me().distance_to(WATCH.HEART) < WATCH.SIGN else _yard)
	await talk.take_floor()
	await _come([_veit] + _men)
	await _veit_says("We should be dead. All of us.")
	_shot("morning")
	if _there(_folk[1]):
		await talk.say(_folk[1], "It was you, my lord!")
	if _there(_folk[0]):
		await talk.say(_folk[0], "He's a wizard.")
	await talk.say(level.player, "I'm no wizard, but if I can help you, I will!")
	_take_command()
	hud.note("The defenders follow you")
	level.audio.play("builder_placing")
	await _veit_says("Come up to the tower to meet the rest.")
	talk.end()


## The defenders are his soldiers: they come along.
func _take_command() -> void:
	var sp := map.spearmen()
	for s in _guards:
		sp.not_ours.erase(s)
		if sp.index_of(s) >= 0:
			sp.assign(sp.index_of(s), level.player)


# ---------------------------------------------------------------------------
# The tower
# ---------------------------------------------------------------------------

## Up the hill; its people come out and it is his. Then the two goals.
func _tower() -> void:
	_call_men()
	_man_gallery()
	var to := _tower_at()
	hud.objective("Ride up to the old tower")
	_point(to)
	_go(to)
	while _me().distance_to(to) > AT_TOWER:
		await get_tree().process_frame
	arrow.route = Callable()
	hud.objective("")
	_bark(_veit, "Come out! We live!")
	await _wait(1.6)
	_hand_over()
	_shot("out", 2.0)
	await _wait(4.5) # (one after the other, out of the door)
	_meet_keeper()
	var late := PauseMenu.play_time() + 12.0
	while _there(_keeper) and _flat(_keeper.sprite().global_position).distance_to(_me()) > 4.0 \
			and PauseMenu.play_time() < late:
		await get_tree().process_frame
	await talk.take_floor()
	await _come_near([_veit] + _men)
	await _keeper_says("Veit? You live!")
	_shot("keeper")
	await _veit_says("The Last Watch, the ground started glowing.")
	if _there(_folk[1]):
		await talk.say(_folk[1], "It was because of him, he saved us!")
	await _keeper_says("You came to help us?")
	await _keeper_says("We need to rebuild, up here!")
	await _veit_says("But we need fortifications.")
	await _veit_says("They'll come again. Every night.")
	await talk.say(level.player, "Then we start today.")
	await _say(NESKON, "My father is in the swamp village, my lord.")
	await talk.say(level.player, "We will make sure to find him.")
	talk.end()
	_let_keeper_go()
	_ask()
	_shot("quests", 1.0)
	await _wait(1.2)


## Archers up on the tower's gallery; his with the tower (_hand_over).
func _man_gallery() -> void:
	var sp := map.spearmen()
	var tower: Object = _places._tower if _places else null
	if tower == null:
		return
	for k in mini(ARCHERS, tower.ways.size()):
		var foot: Vector3 = tower.ways[k][0]
		var s := sp.post(Vector2(foot.x, foot.z), "bow")
		_archers.append(s)
		sp.not_ours.append(s)
		sp.assign(sp.index_of(s), tower)
		if sp._start_climb(s):
			s.way_at = s.way_len - 0.05 # (up there already)


var _archers: Array = [] # (Spearmen.Spearman)


## The old tower (its hall), not the home fire: that one may burn in the
## circle (the user, 2026-12-21: the circle becomes their central fire).
func _tower_at() -> Vector2:
	var tower: Object = _places.get("_tower") if _places else null
	var hall: PlacedBuilding = tower.get("hall") if tower else null
	if hall and is_instance_valid(hall.node):
		return _flat(hall.node.global_position)
	var t := _town(TOWER)
	return t.center if t else _flat(map.fire_position())


func _keeper_says(text: String) -> void:
	if _there(_keeper):
		await talk.say(_keeper, text)


## One of those who came out, to speak for them; the nearest few stand round
## the lord meanwhile.
func _meet_keeper() -> void:
	_keeper = _voice(KEEPER[0], KEEPER[1], KEEPER[2])
	var t := _town(TOWER)
	if t == null:
		return
	var vg := t.villagers
	var near: Array = range(vg.villager_count()).filter(func(i: int) -> bool: return vg.worker(i).craft == "" and vg.worker(i).sprite.visible)
	near.sort_custom(func(a: int, b: int) -> bool: return vg.worker(a).pos.distance_to(_me()) < vg.worker(b).pos.distance_to(_me()))
	near = near.slice(0, 5)
	var from := _me() + Vector2.UP # (they come from the door: his side of them)
	if not near.is_empty():
		from = vg.worker(near[0]).pos
	for k in near.size():
		var way := (from - _me()).angle() + (k * 0.5 * (1 if k % 2 == 0 else -1))
		vg.story_send(near[k], map.player_paths.walkable_position(_me() + Vector2.from_angle(way) * (2.4 if k == 0 else 3.4)), _me(), false, false)
	if not near.is_empty():
		var w := vg.worker(near[0])
		w.name = KEEPER[0]
		_keeper.figure = w.sprite


func _let_keeper_go() -> void:
	var t := _town(TOWER)
	if t:
		for i in t.villagers.villager_count():
			t.villagers.story_release(i)


## The tower is his: its people, its stock, the clock - and the nights are
## nights again (the circle still throws the beasts back: Land.ward).
func _hand_over() -> void:
	home = true
	quiet = false
	var vg := map.villagers()
	vg.arrivals = _kept.arrivals
	level.world_input.settle = true
	level.day_night.paused = false
	for i in vg.villager_count():
		vg.story_release(i)
	if _places:
		_places.people_come_out()
	for s in _archers:
		map.spearmen().not_ours.erase(s)
	level.show_settlement(true)
	level.player.set_home(_home_spot())
	level.audio.play("builder_placing")
	hud.note("The Watchtower is yours")
	hud.objective("")
	_marks.put(TOWER, _over(_tower_at()))
	_marks.put("Last Watch", _over(_fire))


func _home_spot() -> Vector2:
	return map.village().spawn_pos


# ---------------------------------------------------------------------------
# The two goals
# ---------------------------------------------------------------------------

## Goals not reached yet: "hill", "Swamp Village" -> true; what of the hill's is done
## (a thing done stays done).
var _asked := {}
var _built := {}
var _told_goals := false


func _place(title: String) -> Dictionary:
	for pl: Dictionary in map.village().places:
		if String(pl.title) == title:
			return pl
	return {}


## Both at once, in no order: nothing here waits for the other.
func _ask() -> void:
	_asked = {"hill": true, "Swamp Village": true}
	_told_goals = true
	_marks.put("Quarry", _over(_place("Quarry").center), true)
	_marks.put("Swamp Village", _over(_place("Swamp Village").center), true)
	_step()


## The goal whose place he is nearest stands open in the list, the others show
## their line only (StoryHud.auto_fold); another only once it is FOCUS_BY m
## nearer, so it does not flicker between two.
func _focus_goal() -> void:
	var me := _me()
	var hill := _town(TOWER)
	if hill == null:
		return
	var at := {"hill": hill.center, "Swamp Village": _place("Swamp Village").center, HUNT.KEY: _place("Swamp Village").center,
		"quarry": _place("Quarry").center, QUARRY_STEPS.KEY: _place("Quarry").center}
	var best := ""
	for k: String in at:
		if hud.goal_text(k) != "" and (best == "" or me.distance_to(at[k]) < me.distance_to(at[best])):
			best = k
	var now := hud.focus
	if best != "" and (hud.goal_text(now) == "" or not at.has(now) or me.distance_to(at[best]) < me.distance_to(at[now]) - FOCUS_BY):
		hud.focus = best


const FOCUS_BY := 10.0


func _step() -> void:
	_focus_goal()
	_quarry_step()
	if _asked.has("hill") and _hill_step():
		_asked.erase("hill")
		hud.goal_done("hill")
	if _asked.has("Swamp Village"):
		var pl := _place("Swamp Village")
		hud.goal("Swamp Village", "Reach the swamp village", ROUTES)
		if _take(pl):
			_asked.erase("Swamp Village")
			hud.goal_done("Swamp Village")


## The quarry is his once no horned beast holds it and he is there.
func _quarry_step() -> void:
	var pl := _place("Quarry")
	if pl.joined:
		return
	var left := _horns().filter(func(b: Object) -> bool: return map.get_node("Badgehorns").alive(b)).size()
	_horns_most = maxi(_horns_most, left)
	_horns_left = left
	if left == 0 and _me().distance_to(pl.center) < Chapter1.JOIN_NEAR:
		if _places:
			_places.set_lost("Quarry", false)
		if _quarry_steps:
			_quarry_steps.take(pl, _take)
		else:
			_take(pl)


## Place `pl` is his if he is there. True once it is.
func _take(pl: Dictionary) -> bool:
	if pl.joined:
		return true
	if _me().distance_to(pl.center) >= Chapter1.JOIN_NEAR:
		return false
	level.join_place(map.village().places.find(pl))
	hud.note("The %s is yours" % pl.title)
	_marks.put(pl.title, _over(pl.center))
	return true


func _hill_step() -> bool:
	var t := _town(TOWER)
	if t == null:
		return false
	_count_stone(t)
	_count_made(t, "bows", 2)
	_count_made(t, "shields", 3)
	for need: Array in UNLISTED.get(_stage, []): # (for the lessons)
		_built[need[0]] = _built.get(need[0], false) or _have(t, need[0]) >= need[1]
	var lines: Array = []
	var all := true
	for need: Array in HILL_STAGES[_stage]:
		var most: int = need[2] if need[2] > 0 else maxi(t.villagers.villager_count(), 1) # (soldiers take no bed)
		var n := mini(_have(t, need[0]), most)
		_built[need[0]] = _built.get(need[0], false) or n >= most
		var done: bool = _built[need[0]]
		var line: String = need[1]
		if need[0] == "quarry":
			if not done and _horns_most > 0:
				line += " %d/%d" % [_horns_most - _horns_left, _horns_most]
		elif most > 1:
			line += " %d/%d" % [most if done else n, most]
		lines.append([line, done])
		all = all and done
		if need[0] == "quarry" and done:
			all = true # (freed: what was to help with it is not asked for any more)
	var last := HILL_STAGES.size() - 1
	if all and _stage == last - 1 and not _quarry_steps._done:
		# The tower waits till the quarry is rebuilt (the user, 2026-12-22:
		# "start the tower quest only once you've rebuilt the quarry").
		if hud.goal_text("hill") != "":
			hud.goal("hill", "Rebuild the village on the hill %d/%d" % [last, last], lines)
			hud.goal_done("hill")
		return false
	if all and _stage < last:
		_stage += 1 # (the next stage's steps show at once)
		return _hill_step()
	hud.goal("hill", TOWER_GOAL if _stage == last else "Rebuild the village on the hill %d/%d" % [_stage + 1, last], lines + _help_lines())
	_teach(t)
	if not all:
		_tell_next(t)
	return all


var _next := -1 # (the stage open)
var _next_since := 0.0
var _next_told := {} # stage -> true
var _telling := false


## Says once what the open stage is about (NEXT).
func _tell_next(t: Settlement) -> void:
	var now := PauseMenu.play_time()
	if _stage != _next:
		_next = _stage
		_next_since = now
	if _telling or _next_told.has(_stage) or now - _next_since < NEXT_AFTER:
		return
	var day := level.day_night.time_of_day
	if day < NEXT_DAY.x or day > NEXT_DAY.y or talk.busy() or level.in_cutscene:
		return
	var controls := level.world_input as MapControls
	if controls and (controls.map == null or controls.map.road_tool or controls.placing()):
		return
	var shelter := level.find_child("RaidShelter", true, false)
	if shelter and shelter.get("alarm"):
		return
	var who := _soldier_near()
	var folk := who == null
	if folk:
		who = _villager_near(t)
	if who == null:
		return # (nobody near him yet)
	_telling = true
	_next_told[_stage] = true
	for line: String in NEXT[_stage]:
		if _there(who):
			await talk.say(who, line)
	talk.end()
	if folk:
		who.queue_free()
	_telling = false


## Veit, or another of the defenders, near him (null: none).
func _soldier_near() -> RoadHome.Voice:
	for v: RoadHome.Voice in [_veit] + _folk:
		if _there(v) and is_instance_valid(v.man) and v.man.health > 0.0 \
				and _flat(v.sprite().global_position).distance_to(_me()) < TOLD_NEAR:
			return v
	return null


## A voice for the nearest of `t`'s people in sight near him (null: none);
## freed by who asked.
func _villager_near(t: Settlement) -> RoadHome.Voice:
	var best := -1
	var vg := t.villagers
	for i in vg.villager_count():
		var w := vg.worker(i)
		if w.sprite.visible and w.pos.distance_to(_me()) < TOLD_NEAR \
				and (best < 0 or w.pos.distance_to(_me()) < vg.worker(best).pos.distance_to(_me())):
			best = i
	if best < 0:
		return null
	var who := _voice(vg.worker(best).name, 1.05, Color("4a3a24"))
	who.figure = vg.worker(best).sprite
	return who


var _stage := 0
var _stone_got := 0
var _stone_last := -1


## Bows and shields made (`what`): what lies in the store when stage `stage`
## opens and comes into it from then on, and what recruits took out of it
## since (none are counted twice: a kit taken is gone from the store).
func _count_made(t: Settlement, what: String, stage: int) -> void:
	if _stage < stage:
		return
	var now := t.economy.amount(what)
	_made[what] = int(_made.get(what, 0)) + maxi(now - int(_made_last.get(what, 0)), 0)
	_made_last[what] = now


var _made := {}
var _made_last := {}


## Whether `s` can teach arm `arm` at a camp: a veteran of it, and his.
func _teacher(s: Spearmen.Spearman, arm: String) -> bool:
	return s.arm == arm and s.veteran and not map.spearmen().not_ours.has(s)


## The hill's training camps (`arm`: only those one who can teach it is sent
## to).
func _camp(t: Settlement, arm := "") -> Array:
	var sp := map.spearmen()
	return t.buildings().filter(func(b: PlacedBuilding) -> bool:
		if b.def_id != "training_camp":
			return false
		if arm == "":
			return true
		for i in sp.count():
			if sp.man(i).charge == b and _teacher(sp.man(i), arm):
				return true
		return false)


## The first time, the click of an open step of stage 3 that wants one
## (LESSONS, the first whose thing stands) shows on the thing, pulsing; one
## lesson at a time.
func _teach(t: Settlement) -> void:
	var shops := t.buildings().filter(func(b: PlacedBuilding) -> bool: return b.def_id == "carpenter")
	var camps := _camp(t)
	# (A bench set to it is the click learned, not the goods made: the user,
	# 2026-12-22, on the hint still up: "Already making shields....")
	for k: String in ["bows", "shields"]:
		if shops.any(func(b: PlacedBuilding) -> bool: return t.villagers.bench_of(b) == k):
			ClickGuide.learn(k)
	var ready := {"apprentice": not shops.is_empty(), "bows": shops.size() >= 2,
		"trainer": not camps.is_empty() and _teacher_near(camps[0], "bow") >= 0, "archers": _built.get("trainer", false) and _built.get("bows", false),
		"shields": shops.size() >= 2,
		"shield_trainer": not camps.is_empty() and _teacher_near(camps[0], "shield") >= 0,
		"shield_bearers": _built.get("shield_trainer", false) and _built.get("shields", false)}
	var key := ""
	for k: String in LESSONS.get(_stage, []): # (the first open one whose thing stands)
		if not _built.get(k, false) and ready[k] and not ClickGuide.learned(k):
			key = k
			break
	if hunt and hunt.wants_guide:
		key = ""
	if _teaching != "" and _teaching != key:
		if _built.get(_teaching, false):
			ClickGuide.learn(_teaching)
		guide.release(_teaching)
		_teaching = ""
	if key == "" or ClickGuide.learned(key) or not guide.take(key):
		return
	_teaching = key
	var details := level.ui.get_node_or_null("BuildingDetails") as BuildingDetails
	var shown: PlacedBuilding = details.shown_building() if details else null
	match key:
		"apprentice":
			if shown in shops and details.action_rect("queue").has_area():
				guide.point_ui("[LMB] Take an apprentice", func() -> Rect2: return details.action_rect("queue"))
			elif not shops.is_empty():
				guide.point("[LMB] The workshop", shops[0].node, 1.5)
		"bows", "shields":
			if shown in shops and details.action_rect("bench:" + key).has_area():
				guide.point_ui("[LMB] " + key.capitalize(), func() -> Rect2: return details.action_rect("bench:" + key))
			elif not shops.is_empty():
				guide.point("[LMB] A workshop", shops[-1].node, 1.5)
		"trainer", "shield_trainer":
			var arm := "bow" if key == "trainer" else "shield"
			var sp := map.spearmen()
			var near := _teacher_near(camps[0], arm)
			if sp.selected() >= 0 and _teacher(sp.man(sp.selected()), arm):
				guide.point("[RMB] Train recruits here", camps[0].node, 1.5)
			else:
				var who := sp.man(near)
				guide.point("[LMB] Select %s" % (who.name if who.name != "" else ("an archer" if arm == "bow" else "a shield-bearer")), who.sprite, 1.9)
		"archers", "shield_bearers":
			var arm := "bow" if key == "archers" else "shield"
			if shown in camps and details.train_rect(arm).has_area():
				guide.point_ui("[LMB] Train archer" if key == "archers" else "[LMB] Train shield-bearer", func() -> Rect2: return details.train_rect(arm))
			elif not camps.is_empty():
				guide.point("[LMB] The training camp", camps[0].node, 1.5)


var _teaching := ""


## The one nearest `camp` who can teach arm `arm` (-1: none).
func _teacher_near(camp: PlacedBuilding, arm: String) -> int:
	var sp := map.spearmen()
	var at := _flat(camp.node.global_position)
	var near := -1
	for i in sp.count():
		if _teacher(sp.man(i), arm) and (near < 0 or sp.man(i).pos.distance_to(at) < sp.man(near).pos.distance_to(at)):
			near = i
	return near


## Stone that comes into the hill's store once the last stage is open (what
## is spent on building does not count against it).
func _count_stone(t: Settlement) -> void:
	var now := t.storage.available("stone") if t.storage else 0
	if _stage == HILL_STAGES.size() - 1 and _stone_last >= 0 and now > _stone_last:
		_stone_got += now - _stone_last
	_stone_last = now


## The running goal that needs building `b` ("": none): the last of a kind
## the hill's open stage asks for (the camp while its men are trained), a bed
## of those it or the Quarry's goal counts, the Quarry's ox carriers
## (Chapter1.takedown_reason).
func needs_building(b: PlacedBuilding) -> String:
	var t := map.town_of(b)
	var key := ""
	var kinds: Array = []
	if t == _town(TOWER):
		key = "hill"
		kinds = HILL_STAGES[_stage].map(func(n: Array) -> String: return n[0])
		if _stage in [2, 3]:
			kinds.append("training_camp")
	elif t == _town("Quarry"):
		key = QUARRY_STEPS.KEY
		kinds = ["beds", "ox_station"]
	if key == "" or hud.goal_text(key) == "":
		return ""
	var beds := int(Villagers.BEDS.get(b.def_id, 0))
	if (kinds.has(b.def_id) and level.last_of_kind(b)) \
			or (kinds.has("beds") and beds > 0 and t.villagers.housing() - beds < t.villagers.villager_count()):
		return hud.goal_text(key)
	return ""


## How much the hill's village `t` has of `what` (HILL_STAGES).
func _have(t: Settlement, what: String) -> int:
	match what:
		"wall":
			return _palisades_up()
		"beds":
			return t.villagers.housing()
		"quarry":
			return 1 if _place("Quarry").joined else 0
		"stone":
			return _stone_got
		"apprentice":
			var c: Dictionary = t.villagers.craft_counts().get("carpenter", {})
			return int(c.get("masters", 0)) + int(c.get("apprentices", 0)) - 1
		"carpenters":
			return t.buildings().filter(func(b: PlacedBuilding) -> bool: return b.def_id == "carpenter").size()
		"bows", "shields":
			return int(_made.get(what, 0))
		"trainer", "shield_trainer":
			return 1 if not _camp(t, "bow" if what == "trainer" else "shield").is_empty() else 0
		"archers", "shield_bearers":
			var n := 0
			for b in _camp(t):
				n += int(t.villagers.training_info(b, "bow" if what == "archers" else "shield").trained)
			return n
		"stone_tower":
			what = STONE_TOWER
	return 1 if t.buildings().any(func(b: PlacedBuilding) -> bool: return b.def_id == what) else 0


## Palisades standing finished, anywhere, whatever they hold (the user,
## 2026-12-21: "put up some palisades (0/3) no matter where"): one for each
## cell he ordered walled (Zones; one click while placing), counted once its
## wall stands all round it. Not the walls a map lays itself (town -1).
func _palisades_up() -> int:
	var walls: Palisades = map.wall_works.walls if map.wall_works else null
	if walls == null:
		return 0
	var mine: Dictionary = walls.get("_cells")
	return mine.keys().filter(func(id: int) -> bool: return int(mine[id]) >= 0 and walls.stands_round(id)).size()


## By night, near the hill or the circle: its people can take shelter in the
## circle (level.circle). Never asked of him.
func _shelter_step() -> void:
	var circle: Object = level.get("circle")
	if circle == null or not circle.has_method("night_offer"):
		return
	var o: Dictionary = circle.call("night_offer")
	var near := minf(_me().distance_to(_tower_at()), _me().distance_to(WATCH.HEART)) < HILL_NEAR
	if o.offered and (near or o.called):
		# One quest (the user, 2026-12-21): "Survive the night", the circle a
		# step of it; the red night line (splintered_bog.gd) gives way to it.
		_sheltering = true
		# Only how many sought protection there, no "of so many" (the user,
		# 2026-12-21): all the village's people inside the circle, called or
		# fled to it from a broken tent.
		var line := "Call the people to the holed stone (optional)"
		if o.called:
			line = "In the circle: %d (optional)" % _sheltered()
		# "Survive the night", red, once the beasts come (Monsters.RISE_AT; the
		# user, 2026-12-21: "When beasts come"); before, a calm "Before dark".
		var dark := level.day_night.time_of_day >= Monsters.RISE_AT or level.day_night.time_of_day < Monsters.HIDE_AT
		hud.goal("circle", "Survive the night" if dark else "Before dark", [[line, o.done]])
		hud.goal_urgent("circle", dark) # (red, as the night's line always was)
	elif _sheltering:
		_sheltering = false
		hud.goal("circle", "")


var _sheltering := false


## The village's people in the circle now.
func _sheltered() -> int:
	var vg := map.villagers()
	var n := 0
	for i in vg.villager_count():
		if vg.worker(i).pos.distance_to(WATCH.HEART) < WATCH.SIGN:
			n += 1
	return n


## The night's goal shows as the circle's quest now (_shelter_step): the red
## night line keeps out of its way.
func night_shown() -> bool:
	return _sheltering


## What Neskon's village below can help the hill out with, as an optional line
## under the hill's goal (the user, 2026-12-22: "show the goal as optional
## (sub-goal of the build farm quest or another active hill quest) but only
## until you actually produce your own. We can do the same thing actually for
## other ressource when they run low and the village offers a solution."):
## good -> how little in store counts as low; food by days (LOW_DAYS). Once
## up it stays till all is fetched or the hill makes its own.
const HELP := {"food": 0, "wood": 5, "tools": 1}
const LOW_DAYS := 2.0
## Whose work makes the good (Economy.flowed's activity); food: anyone's but
## what an ox (ox_carts.gd, ACTIVITY) or the lord brings in.
const MAKES := {"wood": "woodcamp", "tools": ""}
const HELP_SAY := {"food": "We have food down in the old village.", # (the user's words, 2026-12-21)
	"wood": "There's wood down in the old village.", "tools": "There were some tools left down in the old village."}

var _own := {} # good -> made on the hill itself
var _help := {} # good -> all there was as its line came up
var _hears: Economy


func _help_step() -> void:
	var t := _town(TOWER)
	var v := map.get_node_or_null("NeskonsVillage") as VILLAGE
	if t == null or v == null:
		return
	if _hears != t.economy:
		_hears = t.economy
		_hears.flowed.connect(_on_flow)
	for res: String in HELP:
		if _help.has(res) or _own.has(res) or v.left(res) <= 0 or hud.goal_text("hill") == "":
			continue
		var low: int = HELP[res]
		if res == "food":
			low = ceili(t.villagers.villager_count() * Villagers.FOOD_PER_DAY * LOW_DAYS)
		if t.economy.amount(res) <= low:
			_help[res] = v.left(res)
			_help_say(t, HELP_SAY[res])


func _on_flow(res: String, n: int, activity: String, _construction: bool) -> void:
	if n <= 0 or not HELP.has(res) or activity in ["", "Ox Carriers", StorageVisit.ACTIVITY]:
		return
	var by: String = MAKES.get(res, "*")
	if by == "*" or activity == (Buildings.building_name(by) if by != "" else "Forge"):
		_own[res] = true


## The optional lines: [text, done] each.
func _help_lines() -> Array:
	var v := map.get_node_or_null("NeskonsVillage") as VILLAGE
	var out := []
	for res: String in _help:
		if _own.has(res):
			continue
		var all: int = _help[res]
		var left := mini(v.left(res), all)
		out.append(["Fetch %s from the old village %d/%d (optional)" % [res, all - left, all], left <= 0])
	return out


## Said as such a line comes: by Neskon - his village - if he is with the
## lord, else by one of the hill's people near him; nobody near, nothing said.
func _help_say(t: Settlement, line: String) -> void:
	while talk.busy():
		await get_tree().process_frame
	var who: RoadHome.Voice = null
	if _there(_men[NESKON]) and _flat(_men[NESKON].sprite().global_position).distance_to(_me()) < TOLD_NEAR:
		who = _men[NESKON]
	else:
		who = _villager_near(t)
	if who == null:
		return
	await talk.say(who, line)
	talk.end()
	if who != _men[NESKON]:
		who.queue_free()


func _town(title: String) -> Settlement:
	for t: Settlement in map.settlements:
		if t.title == title:
			return t
	return null


## A warning on the way to a place, once.
func _tell_on_the_way() -> void:
	if talk.busy():
		return
	var mire := Geometry2D.is_point_in_polygon(_me() / map.settings.cell_size, map.settings.marsh_shape)
	for w: Array in [["quarry", NEAR_QUARRY, not _place("Quarry").joined and _me().distance_to(_place("Quarry").center) < QUARRY_NEAR],
			["mire", IN_MIRE, mire and not _place("Swamp Village").joined and not map.get_node("Mireworms").slain]]:
		if _warned.has(w[0]) or not w[2]:
			continue
		var line: String = w[1]
		for who: RoadHome.Voice in [_veit, _men[NESKON]]:
			if _there(who) and who.sprite().global_position.distance_to(level.player.global_position) < TOLD_NEAR:
				_warned[w[0]] = true
				talk.bark(who, line if who == _veit else line.replace("We lost", "They lost"), BARK_HOLD + BARK_PER_CHAR * line.length() + 1.5)
				return


var _warned := {}


var _horns_most := 0
var _horns_left := 0


## The Badgehorns that hold the lost quarry.
func _horns() -> Array:
	var sett: Object = _places.quarry_sett() if _places else null
	return map.get_node("Badgehorns").beasts_of(sett) if sett else []


# ---------------------------------------------------------------------------
# People
# ---------------------------------------------------------------------------

func _meet_men() -> void:
	var sp := map.spearmen()
	while sp.count() < MEN.size():
		sp.assign(sp.index_of(sp.post(_me() + Vector2(-2.0, 1.5), MEN[sp.count()][1])), level.player)
	for k in MEN.size():
		var s := sp.man(k)
		s.name = MEN[k][0]
		s.arm = MEN[k][1]
		s.spared = true
		s.companion = true
		s.max_health = Spearmen.SPARED_HEALTH
		s.health = s.max_health
		map.villagers().unhouse_guard(s)
		sp.dress(k, String(MEN[k][0]).to_lower())
		var v := _voice(MEN[k][0], MEN[k][2], MEN[k][3])
		v.man = s
		v.set_meta("portrait", sp.portrait(k))
		_men.append(v)


## Where the Last Watch's fire, yard and posts are (last_watch.gd).
func _find_watch() -> void:
	_fire = _walls.fire_at
	_yard = _walls.talk_at
	_posts = _walls.posts


## The defenders: Veit at the south post, two more at the others, Ebba and
## Cord by the fire. None of them his to order yet.
func _meet_watch() -> void:
	var sp := map.spearmen()
	var spots: Array[Vector2] = [_posts[0].at, _yard + ACROSS * 1.4, _yard - ACROSS * 1.2]
	for k in MORE:
		spots.append(_posts[k + 1].at)
	for at in spots:
		# (Veit a veteran shield-bearer, who can teach others: the user, 2026-12-22.)
		var s := sp.post(at, "shield" if _guards.is_empty() or _guards.size() > FOLK.size() else "spear")
		if _guards.is_empty():
			s.nights = Spearmen.VETERAN_NIGHTS
		_put(s, at)
		_guards.append(s)
		sp.not_ours.append(s)
	var told: Array = [CAPTAIN] + FOLK
	for k in told.size():
		_guards[k].name = told[k][0]
		var v := _voice(told[k][0], told[k][1], told[k][2])
		v.man = _guards[k]
		v.set_meta("portrait", sp.talk_face(_guards[k]))
		if k == 0:
			_veit = v
		else:
			_folk.append(v)


func _voice(title: String, pitch: float, bubble: Color) -> RoadHome.Voice:
	var v := RoadHome.Voice.new()
	v.name = "Voice" + title
	v.process_priority = -10 # (in place before the talk frames it)
	v.set_meta("voice", pitch)
	v.set_meta("bubble", bubble)
	level.add_child(v)
	return v


func _there(v: RoadHome.Voice) -> bool:
	return v != null and v.sprite() != null


## The defenders in a half ring round `mid`, Veit before them (`now`: at once).
func _gather(now: bool, mid := _yard) -> void:
	var sp := map.spearmen()
	for k in _guards.size():
		var a := (-NEARER).angle() + PI * 0.7 * ((k + 0.5) / _guards.size() - 0.5)
		var at := map.player_paths.walkable_position(mid + (Vector2.from_angle(a) * 2.8 if k > 0 else -ACROSS * 2.2))
		if sp.index_of(_guards[k]) < 0:
			continue
		sp.send([sp.index_of(_guards[k])], at)
		if now:
			sp.put(sp.index_of(_guards[k]), at)


func _call_men() -> void:
	for v in _men:
		map.spearmen().assign(map.spearmen().index_of(v.man), level.player)


func _put(s: Spearmen.Spearman, at: Vector2) -> void:
	map.spearmen().put(map.spearmen().index_of(s), at)


## These (his men, if none are named) come up to him before a word is said.
func _come(who: Array = _men) -> void:
	var sp := map.spearmen()
	var there := who.filter(func(v: RoadHome.Voice) -> bool: return _there(v) and is_instance_valid(v.man) and sp.index_of(v.man) >= 0)
	await sp.come_over(there.map(func(v: RoadHome.Voice) -> int: return sp.index_of(v.man)), level.player)


## As _come, but the talk goes on once Veit is near, or after so long: the
## old tower is a long walk up from the circle.
const COME_WAIT := 4.0
const VEIT_NEAR := 7.0


func _come_near(who: Array) -> void:
	_come(who) # (on their way; not waited for)
	var t := 0.0
	while t < COME_WAIT and _there(_veit) and _flat(_veit.sprite().global_position).distance_to(_me()) > VEIT_NEAR:
		await get_tree().process_frame
		t += get_process_delta_time()


## Veit's line - or, with him dead, the first of the defenders still there
## says it; with none, it goes unsaid.
func _veit_says(text: String) -> void:
	for v: RoadHome.Voice in [_veit] + _folk:
		if _there(v) and is_instance_valid(v.man) and v.man.health > 0.0:
			await talk.say(v, text)
			return


func _say(k: int, text: String) -> void:
	if _there(_men[k]): # (unconscious: it goes unsaid)
		await talk.say(_men[k], text)


## Called out in passing, if he is near enough to hear it.
func _bark(v: RoadHome.Voice, text: String) -> void:
	if _there(v) and v.sprite().global_position.distance_to(level.player.global_position) < maxf(HEAR, CALL_NEAR + (8.0 if v == _veit else 0.0) if v == _veit or _men.has(v) else 0.0):
		talk.bark(v, text, BARK_HOLD + BARK_PER_CHAR * text.length())


# ---------------------------------------------------------------------------
# He falls
# ---------------------------------------------------------------------------

## To black, and from the start of the beat he was in; once the tower is his he
## comes to by its fire.
func _fell() -> void:
	if _falling:
		return
	_falling = true
	level.cutscene(true)
	await hud.fade(true, 0.8)
	if not home:
		var a := {"beat": beat if beat != "" else "journey"}
		for k: String in ["autotalk", "fast", "film"]:
			if level.args.has(k):
				a[k] = level.args[k]
		Level.next_args = a
		LoadingScreen.swap(level.scene_file_path, "A bad dream")
		return
	level.player.teleport(_home_spot())
	for k in _men.size():
		_men[k].man.health = maxf(_men[k].man.health, _men[k].man.max_health * 0.5)
		_put(_men[k].man, _me() + Vector2.from_angle(0.8 + k * 2.0) * 2.2)
	_call_men()
	await _wait(0.6)
	await hud.fade(false, 1.6)
	level.cutscene(false)
	_falling = false
	_bark(_men[HARL], "We carried you home, my lord.")


# ---------------------------------------------------------------------------
# Small things
# ---------------------------------------------------------------------------

## How much of the way (`all`, straight) to the village he has ridden (0..1).
func _share(_from: Vector2, all: float) -> float:
	return clampf(1.0 - _me().distance_to(VILLAGE.GREEN) / all, 0.0, 1.0)


func _me_stop() -> void:
	level.player.walk_to(_me())


func _me() -> Vector2:
	return level.player.map_position()


## A world point on the ground plane (map).
static func _flat(p: Vector3) -> Vector2:
	return Vector2(p.x, p.z)


func _wait(secs: float) -> void:
	await get_tree().create_timer(secs, false).timeout


## Could the player see a beast at `p`? With room to spare round the view: a
## flier shows well above its ground (2026-12-22, the user: "monsters just
## despawned in front of my eyes!").
func _on_screen(p: Vector2) -> bool:
	var cam: Camera3D = level.rig.camera
	var at := _over(p)
	return map.fog_of_war().seen(p) and not cam.is_position_behind(at) \
			and get_viewport().get_visible_rect().grow(90.0).has_point(cam.unproject_position(at))


func _over(p: Vector2) -> Vector3:
	return Vector3(p.x, map.generator.surface_at(p), p.y)


## The arrow on the view's edge shows the way to `to`.
func _point(to: Vector2) -> void:
	arrow.route = func() -> PackedVector3Array:
		var out := PackedVector3Array()
		for p in map.player_paths.path(_me(), to):
			out.append(Vector3(p.x, map.generator.surface_at(p) + 0.2, p.y))
		return out


## (--autotalk: he rides there by himself.)
func _go(to: Vector2) -> void:
	if talk.auto:
		level.player.walk_to(map.player_paths.walkable_position(to))


## The light goes on to hour `t`, a little at a time, never back.
func _hour(t: float) -> void:
	_day_to = maxf(_day_to, t)
	_day_rate = 0.006


func _set_day(t: float) -> void:
	_day = t
	_day_to = t
	level.day_night.time_of_day = fposmod(t, 1.0)
	level.day_night._apply()


func _process(delta: float) -> void:
	if level == null:
		return
	if not home and _day < _day_to:
		_day = move_toward(_day, _day_to, _day_rate * delta)
		level.day_night.time_of_day = fposmod(_day, 1.0)
		level.day_night._apply()
	if not _asked.is_empty() or (home and not _place("Quarry").joined and not talk.busy()):
		_step()
		_tell_on_the_way()
	if _told_goals and Engine.get_process_frames() % 20 == 0:
		_shelter_step()
		_help_step()
		_focus_goal()
	if not _guests.is_empty() and not (_day > T_NIGHT - 0.01 and _day < 1.2):
		_clear_guests()
	elif beat == "morning":
		# (Gone to ground already: not up again.)
		for g: Array in _guests.filter(func(g: Array) -> bool: return _spots(g).is_empty()):
			g[0].drop(g[1])
			_guests.erase(g)
	if beat == "night" and not _guests.is_empty() and level.args.has("film"):
		_slowest = mini(_slowest, int(Engine.get_frames_per_second()))
		if Engine.get_process_frames() % 60 == 0:
			print("NIGHT fps %d beasts %d among %d lord %.0f men %s" % [Engine.get_frames_per_second(), _guests.size(), _among(), level.player.health,
				(_men.map(func(v: RoadHome.Voice) -> int: return int(v.man.health)) + _guards.map(func(g: Spearmen.Spearman) -> int: return int(g.health)))])
	if level.args.has("film") and Engine.get_process_frames() % 300 == 0:
		print("AT %s %s '%s' moving %s fps %d" % [beat, _me().round(), hud.objective_text(), level.player.is_moving(), Engine.get_frames_per_second()])


var _slowest := 999


## (--film: what it looks like at `what`, after `secs`.)
func _shot(what: String, secs := 0.0) -> void:
	if not level.args.has("film"):
		return
	_shots += 1
	var path := "%s/%02d_%s.png" % [level.args.film, _shots, what]
	await get_tree().create_timer(maxf(secs, 0.12), false).timeout
	RenderingServer.force_draw() # (covered windows are not drawn by themselves)
	get_viewport().get_texture().get_image().save_png(path)
	print("FILM %s t=%.3f at %s" % [what, level.day_night.time_of_day, _me()])
