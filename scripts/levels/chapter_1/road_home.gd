class_name RoadHome
extends Node
## Chapter I's story - "Chapter I - The Road Home" - beat by beat, each a
## coroutine (the lines: docs/chapter_1_transcript.md, drafts to rewrite).
## The chapter turns from a journey on the road into the settlement: the
## lord never stops being a figure in the world.
##   journey      Phase I. Into the swamplands on the long road in
##                (Village.road_in_line) with Harl and Odo, his two
##                spearmen. First the muster (learning to lead them): they
##                wait at a post by the road until he selects them - one,
##                then both - and orders them to follow him (right click on
##                himself), then takes the lead again. The light goes as he
##                rides on: the time of day
##                follows how far along the road he got. In the wood, as
##                the clearing by the road (Village.road_in_clearing) comes
##                up, Harl says to make camp there. The campfire is ordered
##                like any building - pegs, ring, flag (Zones.story_building:
##                only it, only on the clearing's pegs) - and built like one
##                (Construction, the site kept for them): they gather branches
##                from the trees round it, set them down at the site and
##                work them in, while he does as he likes. The light keeps
##                going meanwhile, to the last of the dusk (short of the
##                monsters' hour), and waits there for the fire: once it
##                burns, night falls, and a pack of monsters comes out of
##                the wood and circles the light. Resting by the fire, the night passes (a fade)
##                to morning.
##   travellers   Phase II. Further down the road, a nest in sight of it
##                back in the reeds, beasts swarming round it
##                (_set_back_wagon_nest), an overturned wagon
##                (WagonWreck) and four travellers (Travellers), refugees
##                from the war. Outlaws shot the nest (its arrows stick
##                out of it: WagonWreck.arrows) to set its beasts on them
##                and rob them meanwhile - this world's outlaws use the
##                beasts. The beasts are at them in broad daylight (kept
##                angry: Nests.rouse; a set brood, Monsters.brood); the
##                outlaws run off into the wood as the lord comes. Harl
##                hears them; once the
##                lord is there they can die. The scene is seen first, then
##                the fight teaches it - his own strike, his men sent at a
##                beast (shouts: LevelTalk.bark, the fight goes on). Beating
##                off the beasts at them ends it; the nest is too much for
##                them (struck, it sends more). The survivors ask to come
##                along and follow him on foot.
##   homecoming   Phase III. On to the first village on his long way home -
##                not his, a stranger's - half burned (Land.ruined:
##                ruins round the hearth, some still burning; its carpenter
##                died in the fire). The keeper of the fire tells what
##                happened (its headman is dead: she asks him to lead
##                them, and he stays until they are safe); Bram, if he
##                lived, turns out to be a carpenter.
##                The travellers and the keeper join at the fire, the clock
##                runs again; the carpenter's workshop goes up first (Bram
##                lost: she sends him for her brother Jon at once - the
##                errand's ride comes first), then the rest of the rebuild
##                is laid out (_rebuild_village).
##   errand       While it is built: the keeper asks him to fetch her
##                brother Jon, a carpenter, from the hamlet up the old road
##                (Village.hamlet_ids) - his first ride to another village.
##                Jon follows him home and joins at the fire; then the
##                workshop takes an apprentice (the craft's teaching). The
##                village standing again is a moment, not the end: the
##                chapter goes on with its quests (Smiths, beside it all
##                since the errand) - it ends once the outlaws are beaten
##                (still to come: until then it has no end).
## Felled on the way (PlayerRider.fell), it was a bad dream: he wakes by the
## camp's fire that morning - the chapter again from there (Level.next_args:
## beat travellers, dream, the camp's peg) - or, before there was a camp, at
## the start of the road. Home, he comes to at the village's fire as ever.
## Every line is short: the scene first, then a few words.
## Dev (after `--`): --beat=<name> starts at that beat, --autotalk picks
## every first answer. --sandbox (Chapter1) plays without the story.
## --jon (with --beat=errand): Jon already brought home (_dev_brother) -
## the story goes on from the keeper's thanks.

const BEATS := ["journey", "travellers", "homecoming", "errand"]
## The two spearmen riding with him (Spearmen's first two): their names,
## their voices (mumble pitch) and bubble tints.
const COMPANIONS := ["Harl", "Odo"]
## What they carry (Spearman.arm): Harl took up the bow on the road home (in
## the Prologue, on watch at the court, he still has a spear).
const COMPANION_ARMS := ["bow", "spear"]
## Click tutorials (ClickGuide; the first time only): their keys, and how
## high a prompt sits over a burning ruin (m; over a figure: FIGURE_LIFT).
const FIRE_LESSON := "fire"
const APPRENTICE_LESSON := "apprentice"
const FIRE_PROMPT_LIFT := 2.4
const VOICES := [0.9, 1.12]
## The spearmen's face in bubbles (Harl and Odo have their own:
## Spearmen.portrait).
const SPEARMAN_PORTRAIT := preload("res://sprites/characters/spearman_portrait.png")
const BUBBLES := [Color("5a2620"), Color("1f4a40")]
## Where on the road in (share of its length) the party starts.
const START_AT := 0.012
## The dev start for the homecoming (--beat=homecoming): this far (m) from
## the village's fire, on the road in.
const HOME_NEAR := 40.0
## The light along the ride: the time of day at the rim, at the camp's wood.
const DAY_START := 0.6
const DAY_AT_CAMP := 0.675
## From the camp call on the light keeps going: dusk to DAY_DUSK_END over
## CAMP_DUSK s - just short of the monsters' hour (Monsters.RISE_AT) - and
## it holds there until the fire burns; then night falls, to NIGHT over
## NIGHTFALL s. After the rest, morning (past every monster's hour to hide:
## Monsters.HIDE_AT).
const DAY_DUSK_END := Monsters.RISE_AT - 0.006
const CAMP_DUSK := 60.0
const NIGHT := 0.84
const NIGHTFALL := 20.0
const MORNING := 0.33
## The pack: once it is this dark, PACK monsters rise out of the wood round
## the camp, PACK_FROM away from it (map units), one every PACK_GAP s. Harl
## warns of them once the first is PACK_SEEN from the lord (or after
## PACK_WAIT s). Odo says to rest WATCH s after that, once the fire burns and
## the night has fallen.
const PACK_AT := 0.77
const PACK := 6
const PACK_FROM := Vector2(13.0, 17.0)
const PACK_GAP := 0.8
const PACK_SEEN := 12.0
const PACK_WAIT := 25.0
const WATCH := 10.0
## The muster: Harl and Odo wait at a post MUSTER_OFF off the road beside
## the start; riding off MUSTER_STRAY from it, they come along anyway.
const MUSTER_OFF := 4.5
const MUSTER_STRAY := 22.0
## Harl says to make camp this far (map units) before the clearing.
const CAMP_LEAD := 6.0
## The ride counts as on the road within this distance of it (map units).
const ON_ROAD := 14.0
## The road ahead for the edge arrow: a point every ROAD_STEP m.
const ROAD_STEP := 1.0
## The campfire's pegs (Zones.story_spots): the regular building spots in
## the clearing, PEG_INSIDE inside its edge, PEG_OFF_ROAD off the road.
const PEG_INSIDE := 1.8
const PEG_OFF_ROAD := 2.4
## A branch for it: the bend at a tree (GATHER_TIME s, AT_TREE from the
## trunk toward the camp; trees looked for within TREE_SEARCH of it), and
## working one in (HAMMER_TIME s, a puff of dust every PUFF_EVERY s).
const GATHER_TIME := 1.8
const AT_TREE := 0.8
const TREE_SEARCH := 16.0
const HAMMER_TIME := 2.4
const PUFF_EVERY := 0.6
## The flames on it (CentralFire, bare: the stones and branches are the
## building's), and the light that keeps the monsters out: its radius and
## the crowd that would brave it (none would: the fire is never braved).
const CAMPFIRE_SIZE := 0.6
const FIRE_LIGHT := 7.0
const FIRE_CROWD := 1000.0
## Resting: this close to the fire.
const REST_NEAR := 5.0
## Talk: how high over a companion his name prompt floats.
const FIGURE_LIFT := 1.7
## Phase II, the travellers: Harl hears them WAGON_HEAR (m) before the
## wagon; stings count once the lord is within ARRIVE of it. The stirred
## nest sends BROOD monsters at them and no more - unless it is struck
## again: then one more for every MORE_EVERY s of it. The fight's lessons,
## once he has seen the scene for LOOK s: his own strike; after TEACH_MEN s
## more (or his men sent) his men's.
const WAGON_HEAR := 28.0
const ARRIVE := 14.0
const BROOD := 4
const MORE_EVERY := 2.0
const LOOK := 3.0
const TEACH_MEN := 10.0
## On the way home the travellers walk: past LAG behind him, Harl says so.
const LAG := 24.0
## The light after the camp: morning, on to DAY_AT_HOME at the village (the
## clock runs again from there).
const DAY_AT_HOME := 0.45
## Phase III: the village's smoke is seen at SMOKE_SEEN of the road; he is
## home within HOME_REACH of the fire, and the keeper speaks HOME_LOOK s
## after. Bram speaks once the travellers are up (within TRAVELLERS_NEAR of
## him, or after TRAVELLERS_WAIT s).
const SMOKE_SEEN := 0.86
const HOME_REACH := 7.0
const HOME_LOOK := 1.2
const TRAVELLERS_NEAR := 9.0
const TRAVELLERS_WAIT := 25.0
## The outlaws at the wagon (Travellers, drawn as they are): they make off
## into the wood (OUTLAWS_RUN away) once the lord is within OUTLAWS_BOLT of
## it.
const OUTLAWS := [
	{"name": "Outlaw", "craft": "", "look": [Color("3b3a30"), Color("221e1a")], "voice": 0.8, "bubble": Color("1a1a16")},
	{"name": "Cutthroat", "craft": "", "look": [Color("4a3a2c"), Color("1e1a16")], "voice": 0.9, "bubble": Color("1a1a16")},
]
const OUTLAWS_BOLT := 18.0
const OUTLAWS_RUN := 16.0
## The keeper of the home fire, who meets him (a survivor; joins after),
## standing KEEPER_OFF from the fire toward the road.
const KEEPER := {"name": "Hedda", "craft": "", "look": [Color("6a5a48"), Color("dcd6cc")], "voice": 0.95, "bubble": Color("3e4a52")}
const KEEPER_OFF := 2.4
## Riding home, she runs out to meet him: the greeting once she is this
## near him (m).
const KEEPER_MEET := 3.2
## The ruins' fires burn down over this long once the first building stands.
const FIRES_OUT := 6.0
## Putting the ruins' fires out (_douse_fires): FIRE_WORK of work each -
## seconds of one villager or traveller at it (VILLAGER_WORK,
## TRAVELLER_WORK a second), a spearman's beat DOUSE_BEAT. CREW of the
## village fight them on their own, one fire after another (the one
## nearest the home fire first). They stand FIGHT_STAND off it, turned
## FIGHT_TURNS (rad) round from the side toward the camera; the men sent
## spread DOUSE_SPREAD, the travellers TRAVELLER_SPREAD, a step further
## out. A fire sinks to FIRE_LOW of its size as it is fought, then dies in
## FIRE_DIES s. Picked within FIRE_PICK window px of a point FIRE_LIFT over
## it. The talk of what
## happened waits AFTER_FIRES s once the last is out.
const FIRE_WORK := 90.0
## The rebuild after the workshop (_rebuild_village): homes, food, wood and
## a storage (only from one can the lord load his horse: StorageVisit) -
## new huts first (every home burned: one per Villagers.BEDS.hut people the
## hall has no bed for, Jon counted; one at least), then [building, task
## line].
const REBUILD := [["farm", "A farm"], ["storage", "A storage"]]
## The first step: the workshop and a woodcamp together (wood keeps coming
## while the rest is built - built last, the wood ran out before it).
const STEP1_GOAL := "Rebuild the workshop and woodcamp"
const STEP1_WORKSHOP := "The carpenter's workshop"
const STEP1_WOODCAMP := "A woodcutter's camp"
const WOODCAMP_HINT := "[LMB] Anyone [SEP] [KEY:B] Woodcamp [SEP] [LMB] a peg by the forest"
const CAMP_HINT := "[LMB] Harl or Odo [SEP] [KEY:B] Campfire [SEP] [LMB] a peg in the clearing"
const CAMP_PEG_HINT := "[LMB] Fireflies in the clearing"
## The rebuild's reed and wood are in store when it starts (the village
## kept that much from the fire): what its buildings cost, SPARE more.
const REED_SPARE := 4
const WOOD_SPARE := 6
const REBUILD_GOAL := "Rebuild the village"
## The keeper's word once all of it stands: a step, not the end - the
## outlaws named (2026-12-15 playtest: "stands again" read as the chapter done).
const REBUILT_LINE := "We have roofs again."
const OUTLAWS_BACK_LINE := "But the outlaws will be back."
## The errand (_errand): the keeper's brother, a carpenter. He waits at the
## hamlet's edge, BROTHER_OFF from its well toward the village and
## BROTHER_TURN (rad) aside (its own talker stands at the well, quiet
## meanwhile: HamletFolk.quiet), and talks once the lord is within
## BROTHER_NEAR. The keeper comes up to the lord first, to KEEPER_ASK from
## him (or as far as she got in KEEPER_COME s), ERRAND_BEAT s after the
## rebuild is laid out. Jon home: the keeper's thanks, Jon's shout
## THANKS_GAP s later; the apprentice's beat once another of the rebuild
## stands (or APPRENTICE_WAIT s), APPRENTICE_MIN s on at least.
const BROTHER := {"name": "Jon", "craft": "carpenter", "look": [Color("5e6e7e"), Color("a89880")], "voice": 0.8, "bubble": Color("1e2e5a")}
const BROTHER_OFF := 7.0
const BROTHER_TURN := 0.3
const BROTHER_NEAR := 3.2
const KEEPER_ASK := 1.8
const KEEPER_COME := 30.0
const ERRAND_BEAT := 3.0
const THANKS_GAP := 3.0
const APPRENTICE_MIN := 20.0
const APPRENTICE_WAIT := 60.0
## The dev start for the errand (--beat=errand): this far (m) from the
## village's fire; the rebuild's pegs are looked for within DEV_PEGS of it.
const ERRAND_START := 6.0
const DEV_PEGS := 40.0
const VILLAGER_WORK := 1.0
const TRAVELLER_WORK := 1.0
const TRAVELLER_SPREAD := 0.55
## Fire orders taken (_order_taken): the "!" over each one sent shows
## ORDER_EMOTE s.
const ORDER_EMOTE := 0.9
const DOUSE_BEAT := 2.0
const CREW := 3
const FIGHT_STAND := 2.0
const FIGHT_TURNS := [0.35, -0.55, 1.15, -1.35, 1.9, -2.1]
const DOUSE_SPREAD := 2.6
const FIRE_LOW := 0.35
const FIRE_DIES := 0.7
const FIRE_PICK := 44.0
const FIRE_LIFT := 1.0
const AFTER_FIRES := 1.5
## A shout holds BARK_HOLD s, and BARK_PER_CHAR more for each letter.
const BARK_HOLD := 2.2
const BARK_PER_CHAR := 0.05
## Harl and Odo speak in his talks only while with him: following him (or
## off at a beast from his side) or at least this near him (m). Sent home or
## posted somewhere, they say nothing there.
const WITH_LORD := 12.0
## The beasts are new to Harl and Odo: gone from the empire for years, wild
## in the bog. Each time beasts come within BEAST_SEEN of one of them (by the
## lord) after BEAST_QUIET s with none near, he says so - first in wonder
## (BEAST_FIRST, in order), then as men who've seen a few (BEAST_AGAIN, round
## and round, never sooner than BEAST_AGAIN_GAP s after the last). [speaker,
## line]: 0 Harl, 1 Odo.
const BEAST_SEEN := 9.0
const BEAST_QUIET := 15.0
## Nests this near the road in (m), before the camp's clearing, are taken
## off the map as the story starts (_clear_road_nests).
const ROAD_NESTS := 16.0
## No nest is left standing in sight by the road home past the wagon, nor by
## the smiths' road (within ROAD_NESTS): moved within its own swamp to where
## no road sees it (looked for every NEST_STEP m, up to NEST_LOOK off), or
## taken off the map (_hide_road_nests).
const NEST_STEP := 2.0
const NEST_LOOK := 60.0
const NEST_HIDDEN := 2.0
const NEST_SIGHT_STEP := 2.5
## The wagon's nest is set back from the roads (WAGON_NEST_OFF, m), in sight
## of the wagon, SWARM beasts about it day and night (_set_back_wagon_nest):
## plainly dangerous, but it lets be whoever stays on the road.
const WAGON_NEST_OFF := 14.0
const WAGON_NEST_LOOK := 26
const SWARM := 5
## Sent at a nest with fewer than NEST_SPEARS going at it (the lord counts),
## Harl and Odo warn him (NEST_WARN; by him only) - the attack goes on all
## the same. Not again for NEST_WARN_GAP s. [speaker, line]: 0 Harl, 1 Odo.
const NEST_SPEARS := 5
const NEST_WARN_GAP := 45.0
const NEST_WARN := [[0, "Too many, my lord!"], [1, "We need more spears."]]
## The first nest poked to pieces with them by him (docs/archive/chapter_1_review/barks.md 5.12).
const NEST_DOWN := [[1, "It's down! All of them!"], [0, "The swamp's gone quiet."]]
const BEAST_AGAIN_GAP := 30.0
const BEAST_FIRST := [
	[1, "What are those things?"],
	[0, "Beasts? I thought them gone."],
	[1, "Gods. They're real."],
	[0, "Not in the empire. Not for years."],
	[1, "This swamp breeds them."],
	[0, "Wild land, my lord."],
]
const BEAST_AGAIN := [
	[1, "More of them!"],
	[0, "Another one, my lord!"],
	[1, "They're everywhere out here."],
	[0, "Stay close, my lord."],
	[1, "I'll never get used to them."],
	[0, "Spears up!"],
]
## Felled: the fade to black, the loading screen's title (DREAM); he wakes
## WAKE_OFF from the camp's fire, his men as near him.
const FALL_FADE := 1.2
const DREAM := "A bad dream..."
const WAKE_OFF := 1.6
## In the village (the lord): this near its fire - a villager with a word
## comes up to him there (_meet).
const IN_VILLAGE := 25.0
## A word that sends him out (an errand) waits for the day: from WORK_START
## (Villagers) until this time of day (dusk near), else until morning.
const ERRANDS_UNTIL := 0.64
## The quests' own goals beside the story's (goal: keys, words).
const JON_GOAL := "Fetch Jon, Hedda's brother"
const JON_RIDE := "Ride to Jon, up the old road"
const JON_LEAD := "Lead Jon to the village"
const APPRENTICE_GOAL := "Take an apprentice at the workshop"

var level: Chapter1
var map: Land
var beat := ""
var talk: LevelTalk
var hud: StoryHud
var prompts: WorldPrompts
## At the view's edge, where the road ahead leaves it, while he rides it.
var arrow: EdgeArrow
## Little "!" bubbles: someone took an order (_order_taken).
var emotes: EmoteBubbles
## Each companion as a speaker for the talk (Voice), by COMPANIONS order.
var _voices: Array[Voice] = []
## The farthest share of the road in he has ridden to; where Harl says to
## make camp (share; before the clearing), and the clearing.
var _ride := 0.0
## The road in, a point about every ROAD_STEP m, with its heights (the
## arrow's route: _road_ahead).
var _road := PackedVector3Array()
var _camp_call := 0.42
var _clearing := Vector2.ZERO
var _clearing_r := 0.0
## The time of day the story holds (the cycle is paused while it tells).
var _day := DAY_START
## The camp: the fire's spot (INF until ordered), its site (Construction,
## kept for Harl and Odo), the flames once it is built.
var _camp := Vector2.INF
## The campfire's peg (Village slot: x, z, turn) - where he wakes after a
## bad dream.
var _camp_slot := Vector3.INF
var _site: Construction.Site
var _fire: CentralFire
## Trees round the camp for branches (nearest first) and the next to go to.
var _trees: Array[Vector2] = []
var _tree_next := 0
## Per companion: the branch he carries ([resource, where he sets it down]),
## the pile he works in, how long his hammering has left and the next puff.
var _carry: Array = [[], []]
var _pile: Array = [null, null]
var _hammer_left := [0.0, 0.0]
var _puff_in := [0.0, 0.0]
## The night: the camp was called (the light runs on), night fell, the pack
## came out, Harl warned of it.
var _camp_called := false
var _night := false
var _pack_out := false
var _warned := false
## The beast remarks (_watch_beasts): when beasts were last near the men,
## when one last spoke of them, how many remarks so far.
var _beasts_near_at := -INF
var _beasts_said_at := -INF
var _beasts_said := 0
## Phase II: the travellers, the nest they stirred up (kept angry while
## the fight is on), the wagon's spot.
var _party: Travellers
var _outlaws: Travellers
var _nest: Nests.Nest
var _fighting := false
var _wagon := Vector2.INF
## Who died at the wagon (in the order they fell), remembered later: named
## at the judgment, buried by the road (_bury_wagon_dead), the Chronicle
## (Assault; docs/chapter_1_choices.md).
var wagon_lost: Array[String] = []
## Phase III: the keeper of the fire, the carpenter the village lost, and
## home reached (the clock is the village's again).
var _keeper: Travellers
var _lost_carpenter := ""
var _home := false
## The rebuilt workshop; the new huts wanted and the huts there were
## (_rebuild_village); the keeper's brother (_errand); the way the edge
## arrow points along (_route_ahead).
var _workshop: PlacedBuilding
var _apprentice_over := false # (the workshop is needed no more: needs_building)
var _huts_need := -1
## The rebuild's tasks are being kept up to date (_show_rebuild).
var _rebuild_ticking := false
var _huts0 := 0
var _brother: Travellers
## Jon's errand is over (fetched, or no hamlet to fetch him from).
var _brother_back := false
## The smiths across the river and their tools trade (a quest beside the
## rest: Smiths).
var smiths: Smiths
## "They're still near": train men (after the smiths' tools are home).
var train_men: TrainMen
## The outlaws' camp: a ruined fort in the swamp past the smiths (laid on
## the map as the story starts; null if none fits).
var camp: OutlawCamp
## The smiths' second raid: they flee to the village, the forge, the scout.
var flee: SmithsFlee
## The attack on the outlaws' camp, the judgment, riding on.
var assault: Assault
## Click tutorials (the first time only): loading the horse (PackLesson),
## fighting a fire (_fire_lesson), taking an apprentice (_apprentice).
var guide: ClickGuide
var _route := PackedVector3Array()
## Putting out the fires: spearman index -> [fire, his place round it];
## each fire's work still to do (s); the fires marked (in order: fire ->
## true); the villagers at them (index -> fire); the "Fire" labels shown
## (key -> text); the men sent once (their hint done).
var _dousing := {}
## The last hiss at each fire (FireOut.beat): no more than one per BEAT_GAP s.
var _hissed := {}
## The "Can help" tags up now (_helper_marks): key -> figure.
var _help_tags := {}
var _fire_left := {}
var _fighters := {}
## The fire the village's own crew is at (_crew), and where (kept once it
## is out: they move on to the burning one nearest it).
var _crew_fire: CentralFire
var _crew_at := Vector2.ZERO
## Harl and Odo, the travellers sent to a fire by the player (the hint
## for them is done).
var _helped := false
var _party_sent := false
var _dreaming := false
## Nests struck at, last look (_watch_nests); the last warning's time; the
## first nest destroyed spoken of.
var _nests_at := {}
var _nest_warned_at := -INF
var _nest_down_said := false
## Hedda thanked him for Jon (a new favour only after: Smiths' word).
var _thanked := false
var _rng := RandomNumberGenerator.new()


## A speaker for LevelTalk: a Node3D at the feet of a companion (man) or
## of any figure's sprite (figure), with sprite().
class Voice extends Node3D:
	var man: Spearmen.Spearman
	var figure: Sprite3D

	func sprite() -> Sprite3D:
		if man:
			# (Unconscious: he says nothing, as one not there.)
			return man.sprite if is_instance_valid(man.sprite) and not man.down else null
		return figure if figure and is_instance_valid(figure) else null

	func _process(_delta: float) -> void:
		var s := sprite()
		if s:
			global_position = s.global_position


## Where the party starts: just in from the rim on the road in - or, for a
## later beat (--beat), past the camp, or (homecoming, a dev start) on the
## road HOME_NEAR from the village's fire.
static func start_point(p_map: Land, from := "journey") -> Vector2:
	var v := p_map.village()
	var t := START_AT
	match from:
		"travellers":
			t = v.road_in_clearing_at + 0.03
		"homecoming", "errand":
			var fp := p_map.fire_position()
			var near := HOME_NEAR if from == "homecoming" else ERRAND_START
			t = 1.0
			while t > 0.5 and (v.road_in_at(t)[0] as Vector2).distance_to(Vector2(fp.x, fp.z)) < near:
				t -= 0.002
	var at: Array = v.road_in_at(t)
	return p_map.player_paths.walkable_position(at[0])


func setup(p_level: Chapter1) -> void:
	level = p_level
	map = level.map
	_rng.seed = map.generator.settings.world_seed + 4242
	talk = LevelTalk.add_to(level)
	talk.auto = level.args.has("autotalk")
	hud = StoryHud.new()
	level.add_child(hud)
	hud.top_bar = level.ui.get_node_or_null("ResourceBar") as Control # (the goal under it)
	prompts = WorldPrompts.new()
	prompts.setup(level, hud.view_band)
	level.add_child(prompts)
	arrow = EdgeArrow.add_to(level, prompts, hud.view_band)
	emotes = EmoteBubbles.add_to(level)
	guide = ClickGuide.new()
	guide.name = "ClickGuide"
	add_child(guide)
	guide.setup(level, prompts, arrow, func(to: Vector3) -> PackedVector3Array:
		return _path3(level.player.map_position(), Vector2(to.x, to.z)))
	# The food stores stood through the fire: the village's food is in them
	# (not loose by the hall, where it would wait for idle haulers through
	# the whole rebuild - and the lord loads it from a storage).
	(func() -> void: level.storage.stow_loose("food")).call_deferred()
	# Loading the horse and paying (the smiths' price): its hints.
	var lesson := PackLesson.new()
	lesson.name = "PackLesson"
	lesson.story = self
	level.add_child(lesson)
	# The smiths across the river: their place, their road and its burned
	# bridge, there from the start (their quest begins with the errand).
	smiths = Smiths.new()
	smiths.name = "SmithsQuest"
	add_child(smiths)
	smiths.setup(self)
	camp = OutlawCamp.plan(map, smiths.site)
	train_men = TrainMen.new()
	train_men.name = "TrainMen"
	add_child(train_men)
	train_men.setup(self)
	flee = SmithsFlee.new()
	flee.name = "SmithsFlee"
	add_child(flee)
	flee.setup(self)
	assault = Assault.new()
	assault.name = "Assault"
	add_child(assault)
	assault.setup(self)
	# The hamlet has no recruit in this chapter: Jon is the one fetched there.
	level.hamlet_folk.recruiting = false
	# Newcomers never take a story person's name (two Harls at the fire).
	for n: String in COMPANIONS + [KEEPER.name, BROTHER.name, Smiths.MASTER.name, Smiths.APPRENTICE.name,
			Assault.CAPTIVE.name] + Travellers.PEOPLE.map(func(d: Dictionary) -> String: return d.name):
		if not map.villagers().kept_names.has(n):
			map.villagers().kept_names.append(n)
		if not map.villagers().spared.has(n):
			map.villagers().spared.append(n) # (the story's people never die)
	# The story's people only: no newcomers turn up on their own (until the
	# war band's training starts: TrainMen), and the keeper and her brother
	# are never taken as an apprentice.
	map.villagers().arrivals = false
	map.villagers().never_learn = PackedStringArray([KEEPER.name, BROTHER.name])
	# On the road there is no village to build for, and the clock is the
	# story's.
	level.world_input.settle = false
	level.show_settlement(false)
	level.day_night.paused = true
	_set_day(DAY_START)
	var v := map.village()
	for p in LandGenerator._resample(v.road_in_line, ROAD_STEP):
		_road.append(Vector3(p.x, map.generator.surface_at(p) + 0.2, p.y))
	_clearing = Vector2(v.road_in_clearing.x, v.road_in_clearing.y)
	_clearing_r = v.road_in_clearing.z
	_camp_call = v.road_in_clearing_at - (_clearing_r + CAMP_LEAD) / maxf(v.road_in_length(), 1.0)
	_clear_road_nests()
	_hide_road_nests()
	_set_back_wagon_nest()
	_meet_companions()
	map.spearmen().task_done.connect(_on_task_done)
	# Strokes at a burning fire: its hiss and steam (not a hammer).
	map.spearmen().struck.connect(func(kind: String, at: Vector2) -> void:
		if kind == "douse":
			_fire_stroke(at))
	map.villagers().dug.connect(_fire_stroke)
	# Harl and Odo don't lie down to sleep while a talk is on.
	map.spearmen().awake_while = func() -> bool: return talk != null and talk.busy()
	level.construction.site_finished.connect(_on_site_finished)
	# The camp's fire keeps the monsters off - they never brave it.
	var lights: Callable = map.monsters().lights
	map.monsters().lights = func() -> PackedVector4Array:
		var l: PackedVector4Array = lights.call()
		if _fire:
			l.append(Vector4(_camp.x, _camp.y, FIRE_LIGHT, FIRE_CROWD))
		if camp:
			l.append_array(camp.lights()) # (the outlaws' fires)
		return l
	# The travellers are out there for the monsters too, and their stings
	# hurt them (the chapter's own people: Chapter1).
	var prey: Callable = map.monsters().prey
	map.monsters().prey = func() -> Dictionary:
		var p: Dictionary = prey.call()
		if _party:
			p.merge(_party.people())
		return p
	map.monsters().stung.connect(func(target: Object, damage: float) -> void:
		if _party:
			_party.hurt(target, damage))
	if map.village().ruined:
		_lost_in_fire()
	# The story brings its specialists (no master walks in from the map's
	# edge: Villagers).
	# Felled on the way, it was a bad dream (_fell).
	level.player.respawn = false
	level.player.fell.connect(_fell)
	if not level.args.has("beat"):
		hud._black.modulate.a = 1.0 # (the opening card fades in from black)
	_run.call_deferred(String(level.args.get("beat", "journey")))


## No nest by the road in before the camp's clearing (within ROAD_NESTS
## of it): the first beasts Harl and Odo see are the pack round the camp
## that night (BEAST_FIRST: their wonder comes before any fight).
func _clear_road_nests() -> void:
	var v := map.village()
	for n in map.nests().list():
		var on := v.road_in_progress(n.pos)
		if n.alive and on.x < v.road_in_clearing_at and on.y < ROAD_NESTS:
			map.nests().remove(n)
			map.monsters().nest_destroyed(n)


## Past the wagon and on the smiths' road a nest by the way reads as one to
## destroy, and none is (the user, 2026-12-27): out of sight, or gone.
func _hide_road_nests() -> void:
	var v := map.village()
	var gen := map.generator
	var smiths_road := Smiths._road_line(gen, smiths.road) if smiths.site.is_finite() else PackedVector2Array()
	var looks := LandGenerator._resample(v.road_in_line, NEST_SIGHT_STEP)
	for e: int in gen.roads:
		looks.append_array(LandGenerator._resample(gen.road_edge_line[e], NEST_SIGHT_STEP))
	var seen := map.sight_mask(looks)
	for n in map.nests().list():
		if not n.alive or n.pos == v.road_in_wagon_nest:
			continue
		var on := v.road_in_progress(n.pos)
		if not (on.x > v.road_in_wagon_at and on.y < ROAD_NESTS) \
				and Smiths._off_line(n.pos, smiths_road) >= ROAD_NESTS:
			continue
		var to := _hidden_spot(n, seen)
		if to.is_finite():
			map.move_nest(n, to)
		else:
			map.nests().remove(n)
			map.monsters().nest_destroyed(n)


## The spot nearest nest `n` in the swamp it feeds that is out of `seen`
## (Land.sight_mask) and can be walked to (INF: none).
func _hidden_spot(n: Nests.Nest, seen: PackedByteArray) -> Vector2:
	var gen := map.generator
	var best := Vector2.INF
	var best_d := NEST_LOOK
	var k := int(NEST_LOOK / NEST_STEP)
	for x in range(-k, k + 1):
		for y in range(-k, k + 1):
			var p := n.pos + Vector2(x, y) * NEST_STEP
			var d := p.distance_to(n.pos)
			if d < best_d and _nest_ground(p) and n.cells.has(gen.cell_at(p)) and map.unseen_near(seen, p, NEST_HIDDEN):
				best = p
				best_d = d
	return best


## Dry enough for a nest at `p`, and to be walked to?
func _nest_ground(p: Vector2) -> bool:
	var id := map.generator.cell_at(p)
	return id >= 0 and map.generator.cells[id].terrain == Cell.Terrain.SWAMP and not map.generator.is_water(p, Nests.RADIUS) \
		and map.player_paths.walkable_position(p).distance_to(p) < 1.0


## The wagon's nest back in the reeds: the spot nearest the wagon that far
## off every road and still in sight from it. (The wagon stays where the
## nest by the road put it: Village.plan_road_in_wagon.)
func _set_back_wagon_nest() -> void:
	var v := map.village()
	if v.road_in_wagon.z <= 0.0:
		return
	var n := map.nests().nearest(v.road_in_wagon_nest)
	if n == null:
		return
	var wagon := Vector2(v.road_in_wagon.x, v.road_in_wagon.y)
	var seen := map.sight_mask(PackedVector2Array([wagon]))
	var best := Vector2.INF
	for x in range(-WAGON_NEST_LOOK, WAGON_NEST_LOOK + 1):
		for y in range(-WAGON_NEST_LOOK, WAGON_NEST_LOOK + 1):
			var p := wagon + Vector2(x, y)
			if (not best.is_finite() or p.distance_to(wagon) < best.distance_to(wagon)) \
					and map.generator.road_distance(p) >= WAGON_NEST_OFF \
					and not map.unseen_near(seen, p, 0.0) and _nest_ground(p):
				best = p
	if best.is_finite():
		map.move_nest(n, best)
		v.road_in_wagon_nest = best
	map.monsters().swarms[n] = SWARM
	map.monsters().brood_to[n] = wagon


## Harl and Odo: the first two spearmen, named, voiced, speakers for talks.
## The lord's own men, not the village's: no bed, not counted in its
## population. They don't die: they go down, and he carries them back
## (Spearmen.carry_back).
func _meet_companions() -> void:
	var sp := map.spearmen()
	sp.came_to.connect(func(index: int) -> void:
		if not _dreaming and _men().has(index) and _with_lord(_men().find(index)):
			_bark(_men().find(index), "They had me, my lord."))
	for i in mini(COMPANIONS.size(), sp.count()):
		var s := sp.man(i)
		s.name = COMPANIONS[i]
		s.spared = true
		s.arm = COMPANION_ARMS[i]
		s.max_health = Spearmen.SPARED_HEALTH
		s.health = s.max_health
		map.villagers().unhouse_guard(s)
		var v := Voice.new()
		v.name = "Voice" + COMPANIONS[i]
		v.man = s
		v.process_priority = -10 # (in place before the talk frames it)
		v.set_meta("voice", VOICES[i])
		v.set_meta("bubble", BUBBLES[i])
		# The lord's own men: their own looks (Spearmen.dress), the soldiers' face.
		sp.dress(i, COMPANIONS[i].to_lower())
		v.set_meta("portrait", sp.portrait(i))
		level.add_child(v)
		_voices.append(v)


func _run(from: String) -> void:
	_watch_beasts()
	_watch_nests()
	map.nests().destroyed.connect(_on_nest_destroyed)
	var i := maxi(BEATS.find(from), 0)
	for b: String in BEATS.slice(i):
		beat = b
		await call("_" + b)


# ---------------------------------------------------------------------------
# Phase I: the journey
# ---------------------------------------------------------------------------

func _journey() -> void:
	level.world_input.select_player()
	var post := _post_men()
	var i := Campaign.index_of(level.scene_file_path)
	await hud.card(Campaign.full_name(i) if i >= 0 else "Chapter I", "", 2.5)
	await talk.say(_voices[0], "Still a long road home, my lord.")
	await talk.say(_voices[1], "Say the word, and we follow.")
	talk.end()
	await _muster(post)
	hud.objective("Ride on")
	hud.hint("[RMB] Ride along the road")
	arrow.route = _road_ahead
	var start := level.player.map_position()
	# On along the road: the light goes with every stretch of it.
	while _ride < _camp_call:
		await get_tree().process_frame
		if hud.hint_text() != "" and level.player.map_position().distance_to(start) > 10.0:
			hud.hint("")
	hud.hint("")
	arrow.route = Callable()
	# In the wood, the clearing ahead: Harl says to make camp there.
	await talk.ask(_voices[0], "It's getting dark. Camp in the clearing?",
		["We make camp."])
	await talk.say(_voices[0], "Pick a spot. We'll fetch wood.")
	talk.end()
	# The light runs on from here: dusk, then night (_process).
	_camp_called = true
	_dusk(DAY_DUSK_END, CAMP_DUSK)
	await _make_camp()
	# Night round the fire, the pack out in the dark: Odo sends him to rest.
	while not (_warned and _fire != null and not _dusking):
		await get_tree().process_frame
	await get_tree().create_timer(WATCH, false).timeout
	await talk.say(_voices[1], "They keep off the fire. Rest, my lord.")
	talk.end()
	hud.objective("Rest by the fire")
	if level.player.map_position().distance_to(_camp) > REST_NEAR:
		hud.hint("[RMB] Ride to the fire")
	while level.player.map_position().distance_to(_camp) > REST_NEAR:
		await get_tree().process_frame
	hud.hint("")
	await _rest()
	level.player.set_home(_camp) # (felled on the way, he comes to by the camp's fire)
	hud.objective("Ride on")
	arrow.route = _road_ahead


## Harl and Odo wait at a post by the road (beside the start, off it):
## they guard it until he orders them along (_muster).
func _post_men() -> Node3D:
	var v := map.village()
	var at: Array = v.road_in_at(START_AT)
	var side: Vector2 = (at[1] as Vector2).orthogonal()
	var p := map.player_paths.walkable_position(level.player.map_position() + side * MUSTER_OFF)
	var post := Node3D.new()
	post.name = "MusterPost"
	level.add_child(post)
	post.position = Vector3(p.x, map.generator.surface_at(p), p.y)
	var sp := map.spearmen()
	for k in _voices.size():
		var idx := sp.index_of(_man(k))
		sp.assign(idx, post)
		sp.put(idx, p + Vector2.from_angle(0.6 + k * 2.4) * Spearmen.GUARD_DIST) # (pos only reads)
	return post


## The muster: learning to lead the men. The hint follows where he is -
## select one of them, then the other too (Shift, or a box round both),
## then a right click on himself: they follow him; then himself again (a
## click, or Space). Their names float over them meanwhile. Riding off
## without them (MUSTER_STRAY), Harl calls and they come along all the same.
## (--autotalk: they just follow.)
func _muster(post: Node3D) -> void:
	var sp := map.spearmen()
	var men: Array[int] = []
	for k in _voices.size():
		men.append(sp.index_of(_man(k)))
	if talk.auto:
		_follow_me(men)
		post.queue_free()
		return
	hud.objective("Lead your men")
	for k in _voices.size():
		prompts.put("name%d" % k, COMPANIONS[k], _voices[k], 2.4)
	var p0 := Vector2(post.position.x, post.position.z)
	while true:
		var following := men.all(func(m: int) -> bool: return sp.man(m).charge == level.player)
		if following and level.player.selected:
			break
		if not following and level.player.map_position().distance_to(p0) > MUSTER_STRAY:
			prompts.remove_all("name")
			hud.hint("")
			await talk.say(_voices[0], "Wait for us, my lord!")
			talk.end()
			_follow_me(men)
			break
		var chosen := men.filter(func(m: int) -> bool: return sp.is_selected(m)).size()
		if following:
			prompts.remove_all("name")
			hud.hint("[LMB] Click yourself [SEP] or [KEY:Space] to lead again")
		elif chosen == men.size():
			hud.hint("[RMB] Click yourself: they follow you")
		elif chosen > 0:
			hud.hint("[KEY:Shift] + [LMB] the other to add him [SEP] or [LMB] drag a box round both")
		else:
			hud.hint("[LMB] Click Harl or Odo to select him")
		await get_tree().process_frame
	hud.hint("")
	post.queue_free()


## The men follow him (guard him: his escort).
func _follow_me(men: Array[int]) -> void:
	for m in men:
		map.spearmen().assign(m, level.player)


## The camp: the campfire is ordered as any building is - its pegs in the
## clearing, the build bar with it alone - and Harl and Odo build its site
## (gathering the branches it takes, working them in) while the light keeps
## going; once built, it burns.
func _make_camp() -> void:
	hud.objective("Make camp in the clearing")
	var z := level.zones
	z.story_building = "campfire"
	z.story_spots = _camp_pegs()
	level.spots.invalidate()
	level.world_input.settle = true
	_teach_build("campfire", CAMP_HINT, CAMP_PEG_HINT, _camp_builder)
	var b: PlacedBuilding = null
	while b == null:
		var started: PlacedBuilding = await level.construction.site_started
		if started.def_id == "campfire":
			b = started
	# (Still in Construction.start: kept before any helper or tree is
	# assigned to it; the rest once the order is through.)
	b.set_meta(Chapter1.FORWARD_FIRES.OWN_FIRE, true) # (its flames are the story's: _fire)
	_site = level.construction.keep(b)
	_camp = Vector2(b.node.global_position.x, b.node.global_position.z)
	for s2: Vector3 in z.story_spots:
		if _camp_slot == Vector3.INF or Vector2(s2.x, s2.y).distance_to(_camp) < Vector2(_camp_slot.x, _camp_slot.y).distance_to(_camp):
			_camp_slot = s2
	_end_order.call_deferred()
	prompts.remove("clearing")
	hud.hint("")
	hud.objective("Wait for the fire")
	_trees = map.find_props("tree", _camp, TREE_SEARCH)
	_trees.sort_custom(func(a: Vector2, b2: Vector2) -> bool:
		return a.distance_squared_to(_camp) < b2.distance_squared_to(_camp))
	for k in _voices.size():
		_fetch(k)
	while _fire == null:
		await get_tree().process_frame


## Ordering a building goes through a person: Harl (Odo if he fell) for the
## camp, the carpenter for the workshop - [their figure, name], [] if they
## can't be clicked now.
func _camp_builder() -> Array:
	var v := _companion(0)
	return [v.sprite(), COMPANIONS[_voices.find(v)]] if v and v.sprite() and _voices.find(v) >= 0 else []


func _workshop_builder() -> Array:
	var folk := map.villagers()
	for i in folk.villager_count():
		var w := folk.worker(i)
		if w.craft == "carpenter" and w.sprite.visible and not folk.is_down(i):
			return [w.sprite, w.name]
	return []


## Ordering story building `id`, shown click by click (ClickGuide, once
## each): the person, "Build" in their panel, the building in the bar; then
## the hint `peg` where it goes. While no step can show, the hint `whole`.
## Over once the building is laid out (the bar no longer offers it alone).
func _teach_build(id: String, whole: String, peg: String, who: Callable) -> void:
	var key := "build_" + id
	var wi := level.world_input as MapControls
	var bar := wi.build_bar
	while level.zones.story_building == id:
		if _fetching: # (another to do first, with its own hints)
			guide.release(key)
			await get_tree().create_timer(0.1, false).timeout
			continue
		var hint := whole
		if level.zones.placing == id:
			hint = peg
			guide.release(key)
			if id == "campfire": # (not before: it would lie over "Select Harl")
				prompts.put("clearing", "Clearing",
						Vector3(_clearing.x, map.generator.surface_at(_clearing), _clearing.y), 0.6)
		elif not ClickGuide.learned(key) and guide.take(key):
			var one: Array = who.call()
			hint = ""
			if bar.is_open() and bar.offers(id):
				guide.point_ui("[LMB] " + Zones.option_name(id), bar.button_rect.bind(id))
			elif bar.offers(id):
				guide.point_ui("[LMB] Build", bar.tab_rect)
			elif not one.is_empty():
				guide.point("[LMB] Select %s" % one[1], one[0], FIGURE_LIFT)
			else:
				guide.clear()
				hint = whole
		if hud.hint_of("story") != hint:
			hud.hint(hint)
		await get_tree().create_timer(0.1, false).timeout
	guide.release(key)
	ClickGuide.learn(key)


## The order is through: building is off again, the lord selected.
func _end_order() -> void:
	var z := level.zones
	z.story_building = ""
	z.story_spots = PackedVector3Array()
	level.spots.invalidate()
	level.world_input.settle = false
	level.world_input.close_bar()
	level.world_input.select_player()


## The campfire's pegs: the building spots any open cell offers (its
## settlement slots, Village.free_slots - placed and spaced as everywhere)
## of the cells round the clearing that lie in it, off the road, on dry
## ground he can reach, where the campfire fits (Village.fits_at).
func _camp_pegs() -> PackedVector3Array:
	var out := PackedVector3Array()
	var gen := map.generator
	var v := map.village()
	var reach := _clearing_r - PEG_INSIDE
	var seen := {}
	for k in 25:
		var q := _clearing if k == 0 else _clearing + Vector2.from_angle(k * TAU / 24.0) * _clearing_r
		var id := gen.cell_at(q)
		if id < 0 or seen.has(id):
			continue
		seen[id] = true
		var c := gen.cells[id]
		if not c.playable or c.rim:
			continue
		v.slots_ready(c, Buildings.CellType.SETTLEMENT, 0)
		for s: Vector3 in v.free_slots(c, Buildings.CellType.SETTLEMENT):
			var p := Vector2(s.x, s.y)
			if p.distance_to(_clearing) > reach or gen.is_water(p, 0.6) or gen.road_distance(p) < PEG_OFF_ROAD:
				continue
			if map.player_paths.walkable_position(p).distance_to(p) > 0.3:
				continue
			if v.fits_at(id, "campfire", s):
				out.append(s)
	if out.is_empty():
		push_warning("RoadHome: no building spot in the clearing at %s" % _clearing)
	return out


## Companion k's next piece of work on the site: a unit it still needs - a
## branch from a tree round the camp (the nearest not yet taken; without
## trees, deadwood off the ground round it), set down at the site's next
## spot - else working in one lying there.
func _fetch(k: int) -> void:
	var c := level.construction
	if not c.alive(_site):
		return
	var res := c.take_unit(_site)
	if res == "":
		_work_in(k)
		return
	var face: Vector2
	var at: Vector2
	if _tree_next < _trees.size():
		face = _trees[_tree_next]
		at = face + (_camp - face).normalized() * AT_TREE
	else:
		face = _camp + Vector2.from_angle(_rng.randf() * TAU) * _rng.randf_range(4.0, 8.0)
		at = face
	_tree_next += 1
	var stand := map.player_paths.walkable_position(c.take_spot(_site))
	_carry[k] = [res, stand]
	_work(k, Spearmen.gather_steps(map.player_paths.walkable_position(at), face, stand, GATHER_TIME, res, _camp), "fetch")


## Companion k works in a unit lying at the site (Construction.take_build):
## walks to it, it goes in (the site rises), he hammers. Nothing lying yet
## (the other one still out fetching): he waits a moment.
func _work_in(k: int) -> void:
	var c := level.construction
	if not c.alive(_site):
		return
	var job := c.take_build(_man(k).pos, _site)
	if job.is_empty():
		if not (_site.todo.is_empty() and _site.piles.is_empty()) or not _site.taken.is_empty() \
				or (_carry[0] as Array).size() + (_carry[1] as Array).size() > 0:
			get_tree().create_timer(0.5, false).timeout.connect(_work_in.bind(k))
		return
	_pile[k] = job[1]
	_work(k, [["walk", (job[1] as Construction.Pile).stand]], "to_pile")


func _on_task_done(index: int, tag: String) -> void:
	if tag == "douse":
		_beaten(index)
		return
	var k := -1
	for i in _voices.size():
		if map.spearmen().index_of(_voices[i].man) == index:
			k = i
	if k < 0:
		return
	var c := level.construction
	match tag:
		"fetch":
			var load: Array = _carry[k]
			_carry[k] = []
			if c.alive(_site) and not load.is_empty():
				var stand: Vector2 = load[1]
				var d := _camp - stand
				c.deliver(_site, load[0], stand, stand + (d.normalized() * 0.3 if d.length() > 0.01 else Vector2.ZERO))
			_fetch(k)
		"to_pile":
			var p: Construction.Pile = _pile[k]
			if p == null or not c.alive(_site):
				return
			# It goes in as the hammering starts (the site rises over it).
			c.built(_site, p, HAMMER_TIME)
			_hammer_left[k] = HAMMER_TIME
			_puff_in[k] = PUFF_EVERY * 0.5
			_work(k, [["act", HAMMER_TIME, Spearmen.BUILD_FRAMES, Spearmen.BUILD_FPS, p.at, "hammer"]], "hammer")
		"hammer":
			_pile[k] = null
			_hammer_left[k] = 0.0
			_fetch(k)


func _man(k: int) -> Spearmen.Spearman:
	return _voices[k].man


func _work(k: int, steps: Array, tag: String) -> void:
	map.spearmen().work(map.spearmen().index_of(_man(k)), steps, tag)


## The campfire is built: it burns (once the last branch is worked in).
func _on_site_finished(b: PlacedBuilding) -> void:
	if _site == null or b != _site.building or _fire != null:
		return
	await get_tree().create_timer(HAMMER_TIME, false).timeout
	_fire = CentralFire.new()
	_fire.name = "Campfire"
	map.add_child(_fire)
	_fire.build(map.generator, map.generator.cell_at(_camp), _camp, CAMPFIRE_SIZE, true)
	level.audio.play("builder_placing")
	_begin_night()


# ---------------------------------------------------------------------------
# The night
# ---------------------------------------------------------------------------

## Night falls (the fire burns): the pack comes once it is dark enough.
func _begin_night() -> void:
	if _night:
		return
	_night = true
	_dusk(NIGHT, NIGHTFALL)
	while _day < PACK_AT:
		await get_tree().process_frame
	await _pack_comes()


## The pack rises out of the wood round the camp, one after another, and
## comes for the people in it (Monsters: they circle the edge of the light).
## Harl warns of them once the first comes near the lord.
func _pack_comes() -> void:
	_pack_out = true
	var gen := map.generator
	var from := _camp if _camp != Vector2.INF else _clearing
	for i in PACK:
		for tries in 16:
			var q := from + Vector2.from_angle(_rng.randf() * TAU) * _rng.randf_range(PACK_FROM.x, PACK_FROM.y)
			var cid := gen.cell_at(q)
			if cid >= 0 and gen.cells[cid].playable and not gen.is_water(q, 0.3) \
					and q.distance_to(level.player.map_position()) > PACK_FROM.x * 0.8:
				map.monsters().arrive(q, true)
				break
		await get_tree().create_timer(PACK_GAP, false).timeout
	var waited := 0.0
	while waited < PACK_WAIT:
		if map.monsters().first_near(level.player.map_position(), PACK_SEEN) != null:
			break
		await get_tree().process_frame
		waited += get_process_delta_time()
	await talk.take_floor()
	level.world_input.close_bar()
	_beasts_near_at = _now()
	_beasts_said_at = _now()
	_beasts_said = 2 # (these two lines are the first of BEAST_FIRST's kind)
	await talk.say(_voices[0], "Eyes in the trees!")
	await talk.say(_voices[1], "What are those?")
	await talk.say(_voices[0], "I never saw the like.")
	# (He grew up in this land; they never saw one. "Stingers": a stand-in
	# until the beasts' name is picked - docs/archive/chapter_1_review/barks.md 9.1.)
	await talk.say(level.player, "Stingers. Stay in the light.")
	talk.end()
	_warned = true


## The road in from the point on it nearest him on to its end (EdgeArrow:
## where it leaves the view).
func _road_ahead() -> PackedVector3Array:
	var me := level.player.map_position()
	var best := 0
	var best_d := INF
	for i in _road.size():
		var d := Vector2(_road[i].x, _road[i].z).distance_squared_to(me)
		if d < best_d:
			best_d = d
			best = i
	return _road.slice(best)


## The night by the fire passes: to black, morning, back.
func _rest() -> void:
	level.cutscene(true)
	await hud.fade(true, 1.6)
	hud.note("The night passes.", 1.6)
	await get_tree().create_timer(2.4, false).timeout
	_dusking = false
	_set_day(MORNING)
	_camp_burns_out()
	await get_tree().create_timer(0.6, false).timeout
	await hud.fade(false, 1.6)
	level.cutscene(false)


## The morning after: the campfire is down to embers and burns out
## (CentralFire.burn_out: the flames gone CAMP_OUT_AFTER s on, the embers
## and smoke over CAMP_OUT s more) - no light for the camp from here on.
const CAMP_OUT_AFTER := 10.0
const CAMP_OUT := 8.0


func _camp_burns_out() -> void:
	if _fire == null or not is_instance_valid(_fire):
		return
	var f := _fire
	_fire = null
	f.night = level.day_night.night
	f.burn_out(CAMP_OUT_AFTER, CAMP_OUT)


# ---------------------------------------------------------------------------
# Phase II: the travellers
# ---------------------------------------------------------------------------

func _travellers() -> void:
	if level.args.has("dream") or level.args.get("beat", "") == "travellers":
		await _wake(level.args.has("dream"))
	var v := map.village()
	if v.road_in_wagon.z <= 0.0:
		return # (no nest by the road on this map: nobody stranded)
	_wagon = Vector2(v.road_in_wagon.x, v.road_in_wagon.y)
	_stage_wagon()
	var lead := WAGON_HEAR / maxf(v.road_in_length(), 1.0)
	while _ride < v.road_in_wagon_at - lead and level.player.map_position().distance_to(_wagon) > WAGON_HEAR:
		await get_tree().process_frame
	# The nest is up: a brood of its monsters out at the travellers, by day.
	_nest = map.nests().nearest(v.road_in_wagon_nest)
	if _nest:
		map.monsters().brood[_nest] = BROOD
		_fighting = true
	_bark(0, "Screams! Up ahead!")
	hud.objective("Help the travellers")
	prompts.put("wagon", "Travellers", Vector3(_wagon.x, map.generator.surface_at(_wagon), _wagon.y), 1.6)
	while level.player.map_position().distance_to(_wagon) > ARRIVE:
		if _outlaws.mode != Travellers.Mode.FLEE and level.player.map_position().distance_to(_wagon) < OUTLAWS_BOLT:
			_outlaws_bolt()
		await get_tree().process_frame
	if _outlaws.mode != Travellers.Mode.FLEE:
		_outlaws_bolt()
	prompts.remove("wagon")
	_party.bars = true
	# (They take his orders from now on: led off from the wagon, or sent.)
	_command_party(true)
	if _nest:
		_hold_men(true)
		await _fight()
		_hold_men(false)
	_party.protect = false
	_fighting = false
	_party.bars = false
	hud.objective("")
	_calm_nest()
	# A breath, then the survivors speak.
	await get_tree().create_timer(1.6, false).timeout
	await _rescued()


## (Dev start, --beat=homecoming) The travellers following him, as if he
## had saved them all at the wagon.
func _join_party() -> void:
	var me := level.player.map_position()
	_party = Travellers.new()
	_party.name = "Travellers"
	map.add_child(_party)
	_party.setup(level, me, me + Vector2.UP, Travellers.PEOPLE, false)
	_party.led = true
	_party.died.connect(func(person: String, _pos: Vector2) -> void: hud.note("%s is dead." % person))
	_party.damaged.connect(func(pos: Vector2) -> void: level.audio.hit_at(pos))
	_party.follow()
	_command_party(true)


## The wreck on the road and its travellers round it.
func _stage_wagon() -> void:
	var v := map.village()
	var at: Array = v.road_in_at(v.road_in_wagon_at)
	var yaw := deg_to_rad(Village.ROAD_IN_VIEW_YAW)
	var wreck := WagonWreck.make(map.generator, _wagon, at[1], Vector2(sin(yaw), cos(yaw)),
		map.generator.settings.world_seed + 17)
	map.add_child(wreck)
	_party = Travellers.new()
	_party.name = "Travellers"
	map.add_child(_party)
	_party.setup(level, _wagon, v.road_in_wagon_nest)
	_party.led = true
	_party.died.connect(func(person: String, _pos: Vector2) -> void: hud.note("%s is dead." % person))
	_party.damaged.connect(func(pos: Vector2) -> void: level.audio.hit_at(pos))
	# The outlaws at the spilled load, and their arrows in the nest.
	var to_cam := Vector2(sin(yaw), cos(yaw))
	_outlaws = Travellers.new()
	_outlaws.name = "Outlaws"
	map.add_child(_outlaws)
	_outlaws.setup(level, _wagon + to_cam * 0.3, _wagon - to_cam, OUTLAWS)
	map.add_child(WagonWreck.arrows(map.generator, v.road_in_wagon_nest, to_cam, map.generator.settings.world_seed + 23))


## The outlaws make off into the wood: away from him and from the nest.
func _outlaws_bolt() -> void:
	var away := (_wagon - level.player.map_position()).normalized() \
		+ (_wagon - map.village().road_in_wagon_nest).normalized()
	_outlaws.flee(map.player_paths.walkable_position(_wagon + away.normalized() * OUTLAWS_RUN))
	_bark(1, "Outlaws! There!")


## Harl and Odo by his side hold back (Spearman.hold: only what comes within
## their reach) until he has given the fight's first order - else they go in
## by themselves as ever. Those he sent elsewhere keep his order.
func _hold_men(on: bool) -> void:
	for i in _men():
		var s := map.spearmen().man(i)
		if s.charge == level.player:
			s.hold = on


## The fight waits for him: until he strikes or sends a man, no traveller
## is hurt and his men hold (playtest 2026-12-27: it was over without the player).
## The scene first, then his own strike, then his men's - the
## hint follows what he has done, the shouts stop nothing (bark). Over once
## the nest's brood is beaten off (none of its monsters out, none left to
## send; or the nest fell, its monsters bursting), or nobody is left to
## save. Striking the nest only brings more of them.
func _fight() -> void:
	var mons := map.monsters()
	var t0 := _now()
	var hp := _nest.health
	var more_at := -INF
	var step := -1
	var warned := false
	var begun := false
	var wi := level.world_input as MapControls
	while not _party.living().is_empty() and _nest.alive \
			and (mons.defenders(_nest) > 0 or int(mons.brood.get(_nest, 0)) > 0):
		var t := _now() - t0
		var sent := _men().any(func(m: int) -> bool:
			var s := map.spearmen().man(m)
			return s.hunted or s.charge is Nests.Nest)
		if not begun and (sent or (wi and wi.lord and wi.lord.target != null)):
			begun = true
			_party.protect = false
			_hold_men(false)
		if not begun:
			# (One that dived at his men and fell is replaced: the fight is his to win.)
			mons.brood[_nest] = maxi(BROOD - mons.defenders(_nest), 0)
		if step == -1 and t > LOOK:
			step = 0
			hud.hint("[RMB] Click a beast: attack it")
			_bark(0, "At them, my lord!")
		elif step == 0 and (t > LOOK + TEACH_MEN or sent):
			step = 1
			if not sent:
				_bark(1, "Send us in, my lord!")
			hud.hint("[LMB] Select Harl and Odo [SEP] [RMB] a beast: they attack it")
		if _nest.health < hp:
			hp = _nest.health
			if _now() - more_at > MORE_EVERY:
				more_at = _now()
				mons.brood[_nest] = int(mons.brood.get(_nest, 0)) + 1
				if not warned:
					warned = true
					_bark(0, "Leave the nest! Too many!")
		await get_tree().process_frame
	hud.hint("")


## Once the nest has calmed down it is an ordinary one again (its brood
## no longer counted).
func _calm_nest() -> void:
	var n := _nest
	if n == null:
		return
	while n.alive and map.nests().angry(n):
		await get_tree().process_frame
	map.monsters().brood.erase(n)


## The fight is over: the survivors thank him and ask to come along, and
## follow him from here on foot. Nobody left: Harl says so.
func _rescued() -> void:
	wagon_lost.assign(_party.dead().map(func(t: Travellers.Traveller) -> String: return t.name))
	_bury_wagon_dead()
	var alive := _party.living()
	if alive.is_empty():
		await _say(0, "Too late for them, my lord.")
		talk.end()
		hud.objective("Ride on")
		return
	var head: Travellers.Traveller = alive[0]
	# Beasts by day: wrong, even to him (Bram's next lines answer it). Only
	# with Harl by him - without the question the answer has nothing to meet.
	if _with_lord(0):
		await talk.say(_voices[0], "Out by day?")
		await talk.say(level.player, "They never are. Something woke them.")
	await talk.say(head.voice, "Thank you, my lord!")
	var lost := _party.dead().map(func(t: Travellers.Traveller) -> String: return t.name)
	if not lost.is_empty():
		await talk.say(head.voice, "We lost %s." % _and(lost))
	await talk.say(head.voice, "Outlaws shot the nest, then robbed us.")
	await _say(0, "They let the beasts do their work.")
	await talk.ask(head.voice, "We fled the war. Can we come with you?", ["Come with us."])
	talk.end()
	_party.follow()
	_command_party(true)
	hud.objective("Lead them on")


# ---------------------------------------------------------------------------
# Phase III: the homecoming
# ---------------------------------------------------------------------------

func _homecoming() -> void:
	if level.args.get("beat", "") == "homecoming":
		# (A dev start near the village: the travellers along, as if saved.)
		_set_day(lerpf(MORNING, DAY_AT_HOME, 0.7))
		_follow_me(_men())
		level.player.set_home(level.player.map_position())
		_join_party()
	var fp := map.fire_position()
	var fire := Vector2(fp.x, fp.z)
	_stage_keeper(fire)
	if level.args.get("beat", "") == "homecoming" and level.args.has("fires-out"):
		await _dev_fires_out(fire)
	else:
		await _ride_home(fire)
	var keeper: Voice = _keeper.people_list[0].voice
	await get_tree().create_timer(AFTER_FIRES, false).timeout
	# He sent nobody to the fires (and had someone to send): she grumbles.
	if not _helped and not _party_sent and not level.args.has("fires-out") \
			and (not _men().is_empty() or (_party != null and not _party.living().is_empty())):
		await talk.say(keeper, "You just watched?")
	await talk.say(keeper, "Outlaws came in the night.")
	await talk.say(keeper, "They robbed us and set the roofs alight.")
	await _say(0, "The same dogs as at the wagon.")
	var lost := _lost_carpenter if _lost_carpenter != "" else "Our carpenter"
	await talk.say(keeper, "%s died, and three others. Nobody can build now." % lost)
	# Where they went: over the river - his own road home (the reason he
	# stays: the outlaws sit on it; the user, 2026-12-15).
	await talk.say(keeper, "They went over the river.")
	await _say(0, "Over our road, my lord.")
	var bram: Travellers.Traveller = _party.by_name("Bram") if _party else null
	if bram and bram.alive:
		talk.end()
		await _travellers_up()
		await talk.say(bram.voice, "I'm a carpenter, my lord.")
		await talk.say(bram.voice, "Give me wood. I'll rebuild.")
	# Harl and Odo take sides (both by him only): round the outlaws and on
	# home, or stay. Staying is the chapter, not a pick - they only argue.
	if _with_lord(0) and _with_lord(1):
		await talk.say(_voices[0], "We could go round them.")
		await talk.say(_voices[1], "And leave these folk to it?")
	# Only now, after the fires, she asks him to lead (a stranger's village:
	# the reason to take his orders). He stays - until they are safe (the
	# chapter's end: riding on). His word, said: no one-answer pick.
	await talk.say(keeper, "Our headman is dead.")
	await talk.say(keeper, "Please, lead us!")
	await talk.say(keeper, "Will you stay, my lord?")
	await talk.say(level.player, "We stay. Until you are safe.")
	# Bram lost: nobody to build, and no master walks in any more
	# (Villagers). She sends him for her brother at once (the user,
	# 2026-12-21: "Fetch Jon"; the errand's ride, _fetch_brother).
	var ask_jon := not (bram and bram.alive)
	if ask_jon:
		await talk.say(keeper, "My brother Jon is a carpenter.")
		await talk.say(keeper, "He lives with the reed folk. Up the old road.")
		await talk.say(keeper, "Will you bring him home?")
		if _companion(0):
			await _say(0, "We'll fetch him.")
		else:
			await talk.say(level.player, "I'll fetch him.")
	talk.end()
	# The newcomers and the keeper join the village at the fire.
	_keeper.home_open = true
	_keeper.follow()
	if _party:
		_command_party(false)
		_party.home_open = true
	# Bram walks up to the fire and joins. Without him: Jon is fetched now,
	# before the workshop (the errand's ride and Hedda's thanks; _errand
	# skips them then).
	while bram and bram.alive and not bram.gone:
		await get_tree().process_frame
	if map.villagers().carpenter_count() == 0:
		await _fetch_brother(ask_jon)
		await _brother_home()
	await _rebuild_workshop()
	_bark(0, "Now homes, food, a storage.")
	await _rebuild_village(true)


## The ride in, the keeper's greeting and the fires (_douse_fires): from
## the road to the fires out.
func _ride_home(fire: Vector2) -> void:
	_first_crew()
	if hud.objective_text() == "":
		hud.objective("Ride on")
	arrow.route = _road_ahead
	var smoke := false
	var lag := false
	# The keeper: her name over her from the smoke on (the arrow to her);
	# once he is in the village (IN_VILLAGE) she runs out to meet him - the
	# greeting wherever they meet (KEEPER_MEET), or at the fire.
	var hedda: Travellers.Traveller = _keeper.people_list[0]
	var coming := false
	var chase := 0.0
	while level.player.map_position().distance_to(fire) > HOME_REACH:
		var me := level.player.map_position()
		if hedda.alive and hedda.pos.distance_to(me) <= KEEPER_MEET:
			break
		if not smoke and _ride > SMOKE_SEEN:
			smoke = true
			_bark(1, "Smoke! A village burns!")
			hud.objective("Ride to the village")
			prompts.put("keeper", KEEPER.name, hedda.voice, FIGURE_LIFT)
			arrow.route = func() -> PackedVector3Array: return _path3(level.player.map_position(), hedda.pos)
		if not coming and me.distance_to(fire) < IN_VILLAGE:
			coming = true
			hedda.speed = Travellers.RUN_SPEED
		chase -= get_process_delta_time()
		if coming and chase <= 0.0:
			chase = 0.5 # (after him as he moves)
			_keeper._set_out(hedda, me + (hedda.pos - me).normalized() * (KEEPER_MEET * 0.6))
		if _lagging():
			if not lag:
				lag = true
				_bark(0, "They can't keep up, my lord!")
				hud.hint("[RMB] Wait for them: they follow on foot")
		elif lag and hud.hint_text() != "":
			hud.hint("")
		await get_tree().process_frame
	hud.hint("")
	arrow.route = Callable()
	prompts.remove("keeper")
	hud.objective("")
	_home = true
	# Home: felled from here on, he comes to at its fire - carried there
	# (_fell_home).
	level.player.set_home(fire)
	level.show_settlement(true)
	await get_tree().create_timer(HOME_LOOK, false).timeout
	level.world_input.close_bar()
	var keeper: Voice = _keeper.people_list[0].voice
	await talk.say(keeper, "A lord! Thank the gods!")
	# (No ask to lead yet: he earns it at the fires - asked after them.)
	if not _ruin_fires().is_empty():
		await talk.say(keeper, "Help us with the fires!")
	talk.end()
	# (Back to her place by the fire: the talk of what happened is there.)
	hedda.speed = Travellers.SPEED
	_keeper._set_out(hedda, fire + (hedda.pos - fire).normalized() * KEEPER_OFF)
	# Home: the village is his to command again (show_settlement), the
	# clock runs. The fires first - his people at one already; only then
	# the talk of what happened, who is lost and who can build, then the
	# carpenter's workshop: nothing else is built before it stands.
	level.day_night.paused = false
	await _douse_fires()
	map.village().ruins_fade = true # (the remains settle away from now on)


## A dev start (--beat=homecoming --fires-out): home at the fire, the fires
## already out - on to the talk of what happened.
func _dev_fires_out(fire: Vector2) -> void:
	_set_day(DAY_AT_HOME)
	_home = true
	level.player.set_home(fire)
	level.show_settlement(true)
	level.day_night.paused = false
	_fires_out()
	map.village().ruins_fade = true
	await get_tree().create_timer(HOME_LOOK, false).timeout


## The fires (after his greeting): the village's crew is at them on its
## own (_crew); he sends Harl and Odo (story_order: _douse) and the
## travellers he saved (story_command: _party_order) with a right click -
## they wait for his orders. Over once all are out (or nobody is left to
## fight them: they burn down).
func _douse_fires() -> void:
	if _ruin_fires().is_empty():
		return
	var wi := level.world_input as MapControls
	wi.story_target = _fire_at
	wi.story_order = _douse
	hud.objective("Put out the fires")
	_crew()
	var vs := map.villagers()
	while not _ruin_fires().is_empty():
		var dt := get_process_delta_time()
		for i: int in _fighters.keys(): # (a copy: a fire going out sends them on)
			var f: Variant = _fighters.get(i)
			if f != null and is_instance_valid(f) and _ruin_fires().has(f) and vs.story_state(i) == 2:
				_fire_work(f, dt * VILLAGER_WORK)
		if _party:
			for f in _ruin_fires():
				var n := _party.at_fire(f)
				if n > 0:
					_fire_work(f, dt * TRAVELLER_WORK * n)
		_fire_hint()
		_helper_marks(true)
		if _able().is_empty() and _men().is_empty() and (_party == null or _party.living().is_empty()):
			break
		await get_tree().process_frame
	_helper_marks(false)
	wi.story_target = Callable()
	wi.story_order = Callable()
	hud.hint("")
	hud.objective("") # (done: not on screen through the talk after)
	_crew_fire = null
	_crew() # (lets them go: back to their work)
	if _party:
		_party.clear_orders()
	if not _ruin_fires().is_empty():
		_fires_out()


## Everyone he can send to a fire and who isn't at one: a HELP_TAG over
## them (WorldPrompts, "help:<name>") while the fires burn - Harl and Odo,
## the travellers. (The village's own folk go by themselves.)
const HELP_TAG := "Can help"
const HELP_LIFT := 1.9


func _helper_marks(on: bool) -> void:
	var want := {}
	if on:
		for k in _voices.size():
			var s := _man(k)
			var spr := _voices[k].sprite()
			if s and spr and spr.is_visible_in_tree() and not _dousing.has(map.spearmen().index_of(s)):
				want["help:" + COMPANIONS[k]] = spr
		if _party:
			for t in _party.living():
				if t.order != Travellers.Order.FIRE and t.sprite and t.sprite.is_visible_in_tree():
					want["help:" + t.name] = t.sprite
	for key: String in _help_tags.keys():
		if not want.has(key) or want[key] != _help_tags[key]:
			prompts.remove(key)
	for key: String in want.keys():
		if not prompts.has(key):
			prompts.put(key, HELP_TAG, want[key], HELP_LIFT)
	_help_tags = want


## The ruins' fires still burning.
func _ruin_fires() -> Array[CentralFire]:
	var out: Array[CentralFire] = []
	for r: Dictionary in map.village().ruins:
		var f: CentralFire = r.fire
		if f != null and is_instance_valid(f):
			out.append(f)
	return out


## The ruin a fire burns on ({} if none).
func _ruin_of(f: Object) -> Dictionary:
	for r: Dictionary in map.village().ruins:
		if r.fire == f:
			return r
	return {}


## The burning ruin's fire under screen point `pos` (within FIRE_PICK), or
## null.
func _fire_at(pos: Vector2) -> Variant:
	var cam := level.rig.camera
	var best: Variant = null
	var best_d := FIRE_PICK
	for f in _ruin_fires():
		var at := f.global_position + Vector3.UP * FIRE_LIFT
		if cam.is_position_behind(at):
			continue
		var d := cam.unproject_position(at).distance_to(pos)
		if d < best_d:
			best_d = d
			best = f
	return best


## The villagers who can fight a fire (not lying down).
func _able() -> Array[int]:
	var vs := map.villagers()
	var out: Array[int] = []
	for i in vs.villager_count():
		if vs.worker(i) and not vs.is_down(i):
			out.append(i)
	return out


## The village's crew (CREW of them, those at it already first) at
## _crew_fire - once it is out, at the burning one nearest it (Villagers.
## story_send); with none (or _crew_fire cleared), all are let go
## (Villagers.story_release).
func _crew() -> void:
	var vs := map.villagers()
	var fires := _ruin_fires()
	if _crew_fire != null and (not is_instance_valid(_crew_fire) or not fires.has(_crew_fire)):
		_crew_fire = null
		var best_d := INF
		for f in fires:
			var d := (_ruin_of(f).pos as Vector2).distance_to(_crew_at)
			if d < best_d:
				best_d = d
				_crew_fire = f
	var next := {}
	if _crew_fire != null:
		var able := _able()
		able.sort_custom(func(a: int, b: int) -> bool: return _fighters.has(a) and not _fighters.has(b))
		var pool := able.slice(0, CREW)
		for k in pool.size():
			var i: int = pool[k]
			if _fighters.get(i) == _crew_fire or _send_fighter(i, _crew_fire, k):
				next[i] = _crew_fire
	for i: int in _fighters.keys():
		if not next.has(i):
			vs.story_release(i)
	_fighters = next


## Villager i to fire f, the k-th of its crew: FIGHT_STAND off it, on the
## side the camera looks from (behind the big flames they were lost),
## spread FIGHT_TURNS round from there.
func _send_fighter(i: int, f: CentralFire, k: int) -> bool:
	var r := _ruin_of(f)
	if r.is_empty():
		return false
	var p: Vector2 = r.pos
	_crew_at = p
	var dir := _front().rotated(FIGHT_TURNS[k % FIGHT_TURNS.size()])
	var stand := map.player_paths.walkable_position(p + dir * FIGHT_STAND)
	# (Before he is home they have been at it a while: there already.)
	return map.villagers().story_send(i, stand, p, not _home)


## Toward the camera on the ground (unit, map plane).
func _front() -> Vector2:
	var z := level.rig.camera.global_basis.z
	var d := Vector2(z.x, z.z)
	return d.normalized() if d.length() > 0.01 else Vector2.DOWN


## Work done on fire f: it dies down, and goes out when FIRE_WORK is done.
func _fire_work(f: CentralFire, amount: float) -> void:
	var left: float = float(_fire_left.get(f, FIRE_WORK)) - amount
	_fire_left[f] = left
	if left <= 0.0:
		_fire_dies(f)
	else:
		f.scale = Vector3.ONE * lerpf(FIRE_LOW, 1.0, left / FIRE_WORK)


## A stroke at map point `at` (a spade's earth, a spearman's beat): on the
## burning ruin's fire it lands on, a puff of steam and a short hiss
## (FireOut.beat) - one per BEAT_GAP s a fire, however many are at it.
const BEAT_GAP := 0.22
const STROKE_REACH := 4.0


func _fire_stroke(at: Vector2) -> void:
	var best: CentralFire = null
	var best_d := STROKE_REACH
	for f in _ruin_fires():
		var d := (_ruin_of(f).pos as Vector2).distance_to(at)
		if d < best_d:
			best_d = d
			best = f
	if best == null or _now() - float(_hissed.get(best, -INF)) < BEAT_GAP:
		return
	_hissed[best] = _now()
	var r := _ruin_of(best)
	var p: Vector2 = (r.pos as Vector2).lerp(at, 0.35)
	FireOut.beat(level, Vector3(p.x, map.generator.surface_at(p), p.y), 0.6)


## Fire f is out: a hiss and a burst of smoke (FireOut), it sinks away in
## FIRE_DIES s; the crew moves on to the next, those sent to it stand.
func _fire_dies(f: CentralFire) -> void:
	var r := _ruin_of(f)
	if r.is_empty():
		return
	if f == _crew_fire:
		_crew_at = r.pos
	r.fire = null
	var reach := 1.0
	for q: Vector2 in r.shape:
		reach = maxf(reach, q.distance_to(r.pos))
	FireOut.play(level, f.global_position, reach * 0.6)
	var tw := f.create_tween()
	tw.tween_property(f, "scale", Vector3.ONE * 0.01, FIRE_DIES)
	tw.finished.connect(f.queue_free)
	if _party:
		_party.fire_out(f) # (they wait there for his next order)
	_crew()


## Travellers `people` to fire f: in a row in front of it, a step behind
## the others (TRAVELLER_SPREAD apart).
func _travellers_to(people: Array[Travellers.Traveller], f: CentralFire) -> void:
	var p: Vector2 = _ruin_of(f).pos
	var n := people.size()
	for k in n:
		var dir := _front().rotated((k - (n - 1) * 0.5) * TRAVELLER_SPREAD)
		_party.order_fire(people[k], f, map.player_paths.walkable_position(p + dir * (FIGHT_STAND + 0.7)))


## The hint while the fires burn: how to send his people, until he has
## sent Harl and Odo and the travellers (those of them still there). The
## first time, a click tutorial instead until the first is sent
## (_fire_lesson).
func _fire_hint() -> void:
	if _fire_lesson():
		if hud.hint_text() != "":
			hud.hint("")
		return
	var men := not _helped and not _men().is_empty()
	var folk := not _party_sent and _party != null and not _party.living().is_empty()
	var want := ""
	if men and folk:
		want = "[LMB] Drag a box round your people [SEP] [RMB] A fire: they help"
	elif folk:
		want = "[LMB] Select the travellers too [SEP] [RMB] A fire: they help"
	elif men:
		want = "[LMB] Select Harl and Odo too [SEP] [RMB] A fire: they help"
	if hud.hint_text() != want:
		hud.hint(want)


## Fighting a fire, the first time (ClickGuide, FIRE_LESSON): one of his
## people pulses ("[LMB] Select Harl"), then, someone selected, the fire
## nearest him ("[RMB] Put it out") - until the first is sent. True while
## it shows.
func _fire_lesson() -> bool:
	if ClickGuide.learned(FIRE_LESSON):
		return false
	var fires := _ruin_fires()
	if _helped or _party_sent or fires.is_empty():
		if guide.lesson == FIRE_LESSON and (_helped or _party_sent):
			ClickGuide.learn(FIRE_LESSON)
		guide.release(FIRE_LESSON)
		return false
	if not guide.take(FIRE_LESSON):
		return false
	var wi := level.world_input as MapControls
	if not map.spearmen().selection().is_empty() or not wi.story_selected.is_empty():
		var me := level.player.map_position()
		var near: CentralFire = fires[0]
		for f in fires:
			if Vector2(f.global_position.x, f.global_position.z).distance_to(me) < Vector2(near.global_position.x, near.global_position.z).distance_to(me):
				near = f
		var ruin: Node3D = _ruin_of(near).get("node")
		guide.point("[RMB] Put it out", near, FIRE_PROMPT_LIFT, ruin if ruin and is_instance_valid(ruin) else near)
		return true
	# Someone to select: Harl (Odo if he fell), else a traveller.
	var who: Sprite3D = null
	var name_ := ""
	var v := _companion(0)
	if v and v.sprite() and _voices.find(v) >= 0:
		who = v.sprite()
		name_ = COMPANIONS[_voices.find(v)]
	if who == null and _party:
		for t in _party.living():
			if t.sprite and t.sprite.visible:
				who = t.sprite
				name_ = t.name
				break
	if who == null:
		guide.release(FIRE_LESSON)
		return false
	guide.point("[LMB] Select %s" % name_, who, FIGURE_LIFT)
	return true


## The selected spearmen go and beat out fire `f` (MapControls.story_order).
func _douse(f: Object, men: Array, _lord: bool) -> bool:
	if not f is CentralFire or men.is_empty():
		return false
	_helped = true
	var who: Array[Node3D] = []
	for k in men.size():
		_douse_beat(int(men[k]), f as CentralFire, k, true)
		for v in _voices:
			if v.man and map.spearmen().index_of(v.man) == int(men[k]):
				who.append(v)
	_order_taken(f as CentralFire, who)
	return true


## A fire order taken: the walk arrow drops onto the fire, a "!" pops over
## each one sent (`who`: speakers, Voice).
func _order_taken(f: CentralFire, who: Array[Node3D]) -> void:
	var p: Vector2 = _ruin_of(f).pos
	(level.world_input as MapControls).show_walk(Vector3(p.x, map.generator.surface_at(p), p.y))
	for v in who:
		emotes.pop(v, "!", ORDER_EMOTE)


## Spearman i at fire f: to his spot round it (k-th of those sent), then a
## beat at it (task_done "douse": _beaten).
func _douse_beat(i: int, f: CentralFire, k: int, first := false) -> void:
	var r := _ruin_of(f)
	var man := map.spearmen().man(i)
	if r.is_empty() or man == null:
		_dousing.erase(i)
		return
	_dousing[i] = [f, k]
	var p: Vector2 = r.pos
	var dir := _front().rotated((k - 0.5) * DOUSE_SPREAD) # (in front of the flames, as the villagers)
	var stand := map.player_paths.walkable_position(p + dir * FIGHT_STAND)
	var steps := []
	if first:
		steps.append(["walk", stand])
	steps.append(["act", DOUSE_BEAT, Spearmen.GATHER_FRAMES, Spearmen.GATHER_FPS * 1.4, p, "douse"])
	map.spearmen().work(i, steps, "douse")


## A beat done at a fire: DOUSE_BEAT of work on it - he beats on while it
## burns.
func _beaten(i: int) -> void:
	var job: Array = _dousing.get(i, [])
	_dousing.erase(i)
	if job.is_empty():
		return
	var fv: Variant = job[0]
	if not is_instance_valid(fv) or not _ruin_fires().has(fv):
		return # (out already)
	var f := fv as CentralFire
	_fire_work(f, DOUSE_BEAT)
	if _ruin_fires().has(f):
		_douse_beat(i, f, job[1])


## The travellers take his orders (MapControls.story_units / story_command)
## while they follow him; `on` false: no more (they join the village).
func _command_party(on: bool) -> void:
	var wi := level.world_input as MapControls
	if on and _party:
		wi.story_units = _party.figures
		wi.story_command = _party_order
	else:
		wi.story_units = Callable()
		wi.story_command = Callable()
		wi.story_selected.clear()
		if _party:
			_party.clear_orders()


## A right click with travellers selected (`picked`: their places in the
## party): onto a burning fire, they fight it (in a row in front of it, a
## step behind the others); onto him, they follow him again; onto the
## ground, they walk there and wait.
func _party_order(picked: Array, pos: Vector2) -> bool:
	if _party == null:
		return false
	var people: Array[Travellers.Traveller] = []
	for k: int in picked:
		if k < _party.people_list.size():
			var t := _party.people_list[k]
			if t.alive and not t.gone:
				people.append(t)
	if people.is_empty():
		return false
	var wi := level.world_input as MapControls
	var n := people.size()
	var f: Variant = _fire_at(pos) if wi.story_target.is_valid() else null
	if f != null:
		_party_sent = true
		_travellers_to(people, f)
		var who: Array[Node3D] = []
		for t in people:
			who.append(t.voice)
		_order_taken(f, who)
		return true
	if not wi.pick_unit(pos, ["player"]).is_empty():
		for t in people:
			_party.order_follow(t)
		return true
	var hit: Variant = wi.ground_at(pos)
	if hit == null:
		return false
	var at := Vector2((hit as Vector3).x, (hit as Vector3).z)
	for k in n:
		var off := Vector2.from_angle(k * 2.4) * (0.0 if k == 0 else 0.7 + 0.2 * k)
		_party.order_go(people[k], map.player_paths.walkable_position(at + off))
	wi.show_walk(Vector3(at.x, map.generator.surface_at(at), at.y))
	return true


## Rebuild the carpenter's workshop first: until it is ordered the bar
## offers only it (Zones.story_building): on the ruins, where the buildings
## stood (story_spots), or on any
## other peg where it fits (story_anywhere). The old one's ruin is marked;
## the chapter waits for it to stand.
const WORKSHOP_HINT := "[LMB] The carpenter [SEP] [KEY:B] Workshop [SEP] [LMB] a peg on solid ground"
const WORKSHOP_PEG_HINT := "[LMB] Fireflies on solid ground"


func _rebuild_workshop() -> void:
	var v := map.village()
	var old := Vector2.INF
	var spots := PackedVector3Array()
	for r: Dictionary in v.ruins:
		# Only on solid ground (the workshop is not built in the swamp).
		if level.zones.ground_reason(int(r.cell), "carpenter") != "":
			continue
		if r.building == "carpenter" and old == Vector2.INF:
			old = r.pos
		if r.has("slot") and v.fits_at(int(r.cell), "carpenter", r.slot):
			if r.building == "carpenter":
				spots.insert(0, r.slot)
			else:
				spots.append(r.slot)
	var z := level.zones
	var wi := level.world_input as MapControls
	wi.settle = true
	z.story_building = "carpenter"
	z.story_spots = spots
	z.story_anywhere = true
	level.spots.invalidate()
	if old != Vector2.INF:
		var at := Vector3(old.x, map.generator.surface_at(old), old.y)
		prompts.put("workshop", "Old workshop",
				at, 1.2)
	wi.build_bar.highlight = PackedStringArray(["carpenter"])
	_stock_rebuild()
	hud.objective(STEP1_GOAL)
	hud.tasks([[STEP1_WORKSHOP, false], [STEP1_WOODCAMP, _has_building("woodcamp")]])
	_teach_build("carpenter", WORKSHOP_HINT, WORKSHOP_PEG_HINT, _workshop_builder)
	var c := level.construction
	var laid: Array[PlacedBuilding] = []
	var on_laid := func(x: PlacedBuilding) -> void:
		if x.def_id == "carpenter":
			laid.append(x)
	c.site_started.connect(on_laid)
	while laid.is_empty():
		if _carpenter_lost():
			await _fetch_brother_now()
		await get_tree().process_frame
	c.site_started.disconnect(on_laid)
	var b := laid[0]
	b.set_meta(Zones.NO_CANCEL, true) # (the chapter waits for this very one)
	# Then the woodcamp (any peg its ground allows), both built together:
	# until it is laid out too the bar offers only it (nothing else first).
	var woodcamp_laid := func() -> bool:
		return _has_building("woodcamp") or c.sites().any(func(x: PlacedBuilding) -> bool: return x.def_id == "woodcamp")
	z.story_building = "" if woodcamp_laid.call() else "woodcamp"
	z.story_spots = _woodcamp_fallback(b) if z.story_building != "" else PackedVector3Array()
	z.story_anywhere = not z.story_spots.is_empty()
	level.spots.invalidate()
	prompts.remove("workshop")
	hud.hint("")
	_workshop = b
	while true:
		var ws := map.village().buildings.has(b)
		var wc := _has_building("woodcamp")
		var wc_laid: bool = woodcamp_laid.call()
		if wc_laid and z.story_building == "woodcamp":
			z.story_building = "" # (both laid out: the bar offers all again)
			z.story_spots = PackedVector3Array()
			z.story_anywhere = false
			level.spots.invalidate()
		hud.tasks([[STEP1_WORKSHOP, ws], [STEP1_WOODCAMP, wc]])
		wi.build_bar.highlight = PackedStringArray([] if wc_laid else ["woodcamp"])
		var want := "" if wc_laid else WOODCAMP_HINT
		if hud.hint_text() != want:
			hud.hint(want)
		if ws and wc:
			break
		if _carpenter_lost():
			await _fetch_brother_now()
		await get_tree().create_timer(0.5, false).timeout
	wi.build_bar.highlight = PackedStringArray()
	hud.hint("")
	hud.tasks([])


## The village's only carpenter died before the rebuild was laid out: nobody
## could lay out or build the rest, and the errand that brings Jon only
## comes after it.
func _carpenter_lost() -> bool:
	return _brother == null and not _brother_back and map.villagers().carpenter_count() == 0


## So Hedda sends him for Jon now, as when Bram was lost before the
## homecoming; the rebuild goes on with him (_errand skips the ride then).
## The hint where to build goes meanwhile: nobody could.
func _fetch_brother_now() -> void:
	_fetching = true
	hud.hint("")
	await _fetch_brother()
	await _brother_home()
	_fetching = false


var _fetching := false


## The woodcamp's pegs when the forest is out of the new workshop's range
## (BuildRange - it was put on the far side): the WOODCAMP_FALLBACK pegs
## nearest it on ground a woodcamp takes, as the story's own (not bound by
## the range). Empty when one in range will do.
const WOODCAMP_FALLBACK := 3


func _woodcamp_fallback(shop: PlacedBuilding) -> PackedVector3Array:
	var z := level.zones
	if shop == null or not is_instance_valid(shop.node):
		return PackedVector3Array()
	var at := Vector2(shop.node.global_position.x, shop.node.global_position.z)
	var r := BuildRange.radius(z)
	var found: Array[Vector3] = []
	for c in map.generator.cells:
		if not c.playable or c.rim or c.centroid.distance_to(at) > r * 3.0 or z.ground_reason(c.id, "woodcamp") != "":
			continue
		for s: Vector3 in level.spots.free_spots(c.id):
			if Vector2(s.x, s.y).distance_to(at) <= r:
				return PackedVector3Array() # (one in range)
			found.append(s)
	found.sort_custom(func(a: Vector3, b: Vector3) -> bool:
		return Vector2(a.x, a.y).distance_to(at) < Vector2(b.x, b.y).distance_to(at))
	return PackedVector3Array(found.slice(0, WOODCAMP_FALLBACK))


## Whether a `id` stands in the village.
func _has_building(id: String) -> bool:
	return map.village().buildings.any(func(x: PlacedBuilding) -> bool: return x.def_id == id)


## The rebuild's reed and wood in store as it starts: what the workshop,
## the woodcamp, REBUILD and the huts it asks for cost, REED_SPARE and
## WOOD_SPARE more (more reed comes from a Reedcamp, wood from the camp).
func _stock_rebuild() -> void:
	if _huts_need < 0:
		_count_huts()
	var ids: Array = ["carpenter", "woodcamp"]
	for r: Array in REBUILD:
		ids.append(r[0])
	for k in _huts_need:
		ids.append("hut")
	var need := {"reed": REED_SPARE, "wood": WOOD_SPARE}
	for id: String in ids:
		var cost: Dictionary = Buildings.PLACEABLE.get(id, {}).get("cost", {})
		for res: String in need.keys():
			need[res] = int(need[res]) + int(cost.get(res, 0))
	var eco := map.economy
	for res: String in need.keys():
		var short := int(need[res]) - eco.amount(res)
		if short > 0:
			eco.add(res, short)


## The rebuild (after the workshop): REBUILD's buildings and new huts for
## the newcomers (the travellers he brought home, and Jon from the hamlet)
## - each ticked in the goal's tasks once it stands. He places them as
## anything else (the bar offers all now). `laid_out`: over once each is
## laid out at least (a site: the errand comes then), else once all stand.
const PEG_HINT := "[LMB] Someone [SEP] [KEY:B] What they build [SEP] [LMB] the fireflies"


func _rebuild_village(laid_out := false) -> void:
	_show_rebuild()
	var c := level.construction
	var hinted := laid_out and c.sites().is_empty()
	if hinted:
		hud.hint(PEG_HINT)
	while true:
		if hinted and not c.sites().is_empty():
			hinted = false
			hud.hint("")
		var r := _rebuild_state()
		if r.done or (laid_out and r.placed):
			break
		if _carpenter_lost():
			await _fetch_brother_now()
			if hinted:
				hud.hint(PEG_HINT)
		await get_tree().create_timer(0.5, false).timeout
	hud.hint("")


## The rebuild's goal and its tasks shown (and kept ticking, the bar's
## wanted buildings with them) for as long as it is the goal - also while
## the story waits for something else (the keeper walking up, the work
## going on with Jon).
func _show_rebuild() -> void:
	if _huts_need < 0:
		_count_huts()
	hud.objective(REBUILD_GOAL)
	if _rebuild_ticking:
		return
	_rebuild_ticking = true
	var bar := (level.world_input as MapControls).build_bar
	while hud.objective_text() == REBUILD_GOAL:
		var r := _rebuild_state()
		bar.highlight = r.wanted
		hud.tasks(r.lines)
		await get_tree().create_timer(0.5, false).timeout
	bar.highlight = PackedStringArray()
	_rebuild_ticking = false


## How the rebuild stands: lines (its tasks: [text, done]; the huts' says how
## many have no bed), done (all stand), placed (all laid out at least) and
## wanted (the bar's buildings
## still to lay out).
func _rebuild_state() -> Dictionary:
	var v := map.village()
	var built := {}
	for b: PlacedBuilding in v.buildings:
		built[b.def_id] = int(built.get(b.def_id, 0)) + 1
	var planned := built.duplicate()
	for b: PlacedBuilding in level.construction.sites():
		planned[b.def_id] = int(planned.get(b.def_id, 0)) + 1
	var huts := mini(int(built.get("hut", 0)) - _huts0, _huts_need)
	var line := "A hut" if _huts_need == 1 else "Huts %d/%d" % [huts, _huts_need]
	var out := map.villagers().homeless()
	if huts < _huts_need and out > 0:
		line += ": %d %s no bed" % [out, "has" if out == 1 else "have"]
	var lines: Array = [[line, huts >= _huts_need]]
	var done := huts >= _huts_need
	var placed := int(planned.get("hut", 0)) - _huts0 >= _huts_need
	var wanted := PackedStringArray(["hut"] if not placed else [])
	for r: Array in REBUILD:
		var ok: bool = built.has(r[0])
		lines.append([r[1], ok])
		done = done and ok
		placed = placed and planned.has(r[0])
		if not planned.has(r[0]):
			wanted.append(r[0])
	return {"lines": lines, "done": done, "placed": placed, "wanted": wanted}


## The new huts wanted - one per Villagers.BEDS.hut people the standing
## homes have no bed for (Jon from the hamlet counted), one at least - and
## the huts standing now.
func _count_huts() -> void:
	var v := map.village()
	var people := map.villagers().villager_count() + (0 if v.hamlet_ids.is_empty() or _brother else 1)
	var beds := 0
	_huts0 = 0
	for b: PlacedBuilding in v.buildings:
		beds += Villagers.beds_in(b)
		if b.def_id == "hut":
			_huts0 += 1
	_huts_need = maxi(1, ceili(float(people - beds) / int(Villagers.BEDS.hut)))


# ---------------------------------------------------------------------------
# The errand: Jon from the hamlet, then an apprentice
# ---------------------------------------------------------------------------

func _errand() -> void:
	if level.args.get("beat", "") == "errand":
		await _dev_errand()
	# The smiths across the river: their quest runs beside the rest, and
	# the war band's after it.
	smiths.run()
	train_men.run()
	flee.run()
	assault.run()
	if not brother_home(): # (fetched at the homecoming if Bram was lost)
		await get_tree().create_timer(ERRAND_BEAT, false).timeout
		if level.args.get("beat", "") == "errand" and level.args.has("jon"):
			await _dev_brother()
		else:
			await _fetch_brother()
		await _brother_home()
	await _apprentice()
	_apprentice_over = true
	await _rebuild_village()
	# Not the end: the quests go on (the end comes with the outlaws).
	hud.objective("")
	_fires_out()
	# Said to him in the village (she waits for him there), not shouted.
	var keeper := await _meet(KEEPER.name, keeper_voice())
	if keeper:
		await talk.say(keeper, REBUILT_LINE)
		await talk.say(keeper, OUTLAWS_BACK_LINE)
		_let_go(KEEPER.name)
	else:
		await _say(0, REBUILT_LINE)
		await _say(0, OUTLAWS_BACK_LINE)
	# The promise (the homecoming's "Until you are safe."), kept in mind:
	# the chapter ends once they are (Assault's riding on pays it off).
	if _companion(0):
		await _say(0, "Then we stay, my lord?")
		await talk.say(level.player, "Till they're safe.")
	talk.end()


## The keeper comes up to him and asks for her brother; he rides up the
## old road to the hamlet (Jon waits there, aside from its well), they
## talk, and Jon follows him home on foot and joins at the fire (a master
## carpenter: a second builder). `asked`: Hedda asked already (Bram lost:
## _homecoming); with no carpenter at all she asks for one, not a second.
func _fetch_brother(asked := false) -> void:
	var v := map.village()
	if v.hamlet_ids.is_empty():
		_brother_back = true
		return
	var fp := map.fire_position()
	var fire := Vector2(fp.x, fp.z)
	var away := (fire - v.hamlet_center).normalized().rotated(BROTHER_TURN)
	var at := map.player_paths.walkable_position(v.hamlet_center + away * BROTHER_OFF)
	_brother = Travellers.new()
	_brother.name = "Brother"
	map.add_child(_brother)
	_brother.setup(level, at, at + away, [BROTHER], false)
	var jon: Travellers.Traveller = _brother.people_list[0]
	# The ask: the keeper walks up to him first (the scene, then the words) -
	# in the village, by day (an errand: not into the night).
	if not asked:
		var none := map.villagers().carpenter_count() == 0
		var keeper := await _meet(KEEPER.name, keeper_voice(), true)
		if keeper:
			await talk.say(keeper, "My lord, a word.")
			if none:
				await talk.say(keeper, "My brother Jon is a carpenter.")
			else:
				await talk.say(keeper, "One carpenter alone? This will take forever.")
				await talk.say(keeper, "My brother Jon is a carpenter too.")
			await talk.say(keeper, "He lives with the reed folk. Up the old road.")
			await talk.say(keeper, "Will you bring him home?")
		elif none:
			await _say(0, "Hedda's brother is a carpenter.")
		else:
			await _say(0, "One carpenter alone? This will take forever.")
			await _say(0, "Hedda's brother is a carpenter too.")
		await _say(0, "We'll fetch him.")
		talk.end()
		_let_go(KEEPER.name)
	# The ride: up the old road (the arrow along the way there) - a quest of
	# its own among the goals; the rebuild stays the story's goal.
	goal("jon", JON_GOAL, [[JON_RIDE, false], [JON_LEAD, false]])
	_route = _path3(level.player.map_position(), jon.pos)
	arrow.push("jon", _route_ahead)
	prompts.put("jon", "Jon", jon.sprite, 1.9)
	while level.player.map_position().distance_to(jon.pos) > BROTHER_NEAR or talk.busy():
		await get_tree().process_frame
	arrow.release("jon")
	prompts.remove("jon")
	await talk.take_floor()
	if _companion(0):
		await talk.say(jon.voice, "Riders? Who sent you?")
		await _say(0, "Hedda sent us. It burned.")
		await talk.say(jon.voice, "Is she alive?")
		await _say(0, "She is. She needs you.")
		await talk.say(jon.voice, "Then I'll come. For a while.")
	else:
		# (alone: Harl and Odo left behind - Jon reads it off him)
		await talk.say(jon.voice, "My lord? Alone, out here?")
		await talk.say(jon.voice, "We saw the smoke.")
		await talk.say(jon.voice, "Hedda sent you? Then she lives.")
		await talk.say(jon.voice, "I'll come. For a while.")
	await talk.say(jon.voice, "Lead on.")
	talk.end()
	# Home, Jon on foot behind him.
	_brother.follow()
	goal("jon", JON_GOAL, [[JON_RIDE, true], [JON_LEAD, false]])
	_route = _path3(jon.pos, fire)
	arrow.push("jon", _route_ahead)
	var lag := false
	while level.player.map_position().distance_to(fire) > HOME_REACH:
		var far := jon.alive and jon.pos.distance_to(level.player.map_position()) > LAG
		if far and not lag:
			lag = true
			_bark(0, "Jon can't keep up, my lord!")
			hud.hint("[RMB] Wait for him: he follows on foot", "jon")
		elif not far and lag:
			lag = false
			hud.hint("", "jon")
		await get_tree().process_frame
	hud.hint("", "jon")
	arrow.release("jon")
	hud.goal_done("jon")
	_brother.home_open = true
	while jon.alive and not jon.gone:
		await get_tree().process_frame
	_brother_back = true


## (Dev start, --beat=errand --jon) Jon already brought home: he comes
## in by the fire and joins (as after the ride, _fetch_brother).
func _dev_brother() -> void:
	var v := map.village()
	if v.hamlet_ids.is_empty():
		_brother_back = true
		return
	var fp := map.fire_position()
	var fire := Vector2(fp.x, fp.z)
	var at := map.player_paths.walkable_position(level.player.map_position() + Vector2(1.5, 0.5))
	_brother = Travellers.new()
	_brother.name = "Brother"
	map.add_child(_brother)
	_brother.setup(level, at, fire, [BROTHER], false)
	var jon: Travellers.Traveller = _brother.people_list[0]
	_brother.follow()
	_brother.home_open = true
	var waited := 0.0
	while jon.alive and not jon.gone and waited < 20.0:
		await get_tree().process_frame
		waited += get_process_delta_time()
	_brother_back = true


## Jon home (separate beats, the scene first): the keeper comes up to thank
## the lord; a little later Jon, off to the work, shouts there is still so
## much to do.
func _brother_home() -> void:
	if _brother == null:
		_thanked = true
		return
	_jon_to_workshop()
	await get_tree().create_timer(AFTER_FIRES, false).timeout
	var keeper := await _meet(KEEPER.name, keeper_voice())
	if keeper:
		await talk.say(keeper, "Thank you for bringing him.")
		await talk.say(keeper, "Now we stand a chance.")
		_let_go(KEEPER.name)
	talk.end()
	_thanked = true
	await get_tree().create_timer(THANKS_GAP, false).timeout
	var jon := _figure_voice("Jon", _brother.people_list[0].voice)
	if jon:
		talk.bark(jon, "Still so much to do.", BARK_HOLD + 1.0)


## Jon works beside the workshop's carpenter, not in a workshop of his own
## (the user, 2026-12-15): once he is one of the village and a workshop
## stands, it is his workplace too - he waits and sets out from there
## (Villagers._settle: a master beside another of the craft). Given up if he
## dies on the way.
func _jon_to_workshop() -> void:
	var vg := map.villagers()
	while true:
		var i := _villager(BROTHER.name)
		var shop: PlacedBuilding = null
		for b: PlacedBuilding in map.village().buildings:
			if b.def_id == "carpenter" and is_instance_valid(b.node) and (shop == null or b == _workshop):
				shop = b
		if i >= 0 and shop != null:
			var w := vg.worker(i)
			if w.seat == null and w.workplace != shop:
				w.workplace = shop
				vg._settle(w)
			return
		if i < 0 and (_brother == null or not is_instance_valid(_brother) \
				or not (_brother.people_list[0] as Travellers.Traveller).alive):
			return
		await get_tree().create_timer(0.5, false).timeout


## Speaker `voice` moved onto villager `person`'s figure (they joined: the
## village's figure is theirs now); null if they are gone.
func _figure_voice(person: String, voice: Voice) -> Voice:
	var i := _villager(person)
	if voice == null or i < 0:
		return null
	voice.figure = map.villagers().worker(i).sprite
	return voice


## Jon's errand is over, Hedda's thanks said (for the quests that wait on
## it: Smiths).
func brother_home() -> bool:
	return _brother_back and _thanked


## Jon is home and Hedda's thanks are still to come: no new favour asked
## meanwhile (Smiths).
func thanks_due() -> bool:
	return _brother_back and not _thanked


## The lord is in the village (within IN_VILLAGE of its fire).
func in_village() -> bool:
	var fp := map.fire_position()
	return level.player.map_position().distance_to(Vector2(fp.x, fp.z)) < IN_VILLAGE


## The day is young enough for an errand (not into dusk and the night).
func errand_time() -> bool:
	var t := level.day_night.time_of_day
	return t >= Villagers.WORK_START and t < ERRANDS_UNTIL


## Villager `person` (`voice`: their speaker) has a word for the lord: a
## "!" over them from then until they stand before him; while he is away
## from the village they stay at their work, "<person> wants a word" among
## the goals; once he is in it and no other talk is on, the floor is taken
## (LevelTalk.take_floor) and they come up to him (_comes_up). `errand`: a
## word that sends him out - it waits for the day too (errand_time). Their
## speaker, null if they are gone.
func _meet(person: String, voice: Voice, errand := false) -> Voice:
	var key := "word:" + person
	while _figure_voice(person, voice) != null:
		var here := in_village()
		emotes.hold(voice, true)
		if here and (not errand or errand_time()) and not talk.busy():
			break
		goal(key, "" if here else "%s wants a word" % person)
		await get_tree().create_timer(0.25, false).timeout
	goal(key, "")
	await talk.take_floor()
	var v := await _comes_up(person, voice)
	if voice:
		emotes.hold(voice, false)
	return v


## The keeper's voice (for _comes_up), null if she is gone.
func keeper_voice() -> Voice:
	return _keeper.people_list[0].voice if _keeper and not _keeper.people_list.is_empty() else null


## Traveller `person`'s speaker (one saved at the wagon) on their village
## figure (null: not one of them, or not of the village).
func traveller_voice(person: String) -> Voice:
	var t: Travellers.Traveller = _party.by_name(person) if _party else null
	return _figure_voice(person, t.voice) if t and t.alive else null


## The first of the travellers saved at the wagon still one of the village
## ("": none).
func wagon_survivor() -> String:
	if _party == null:
		return ""
	for t in _party.living():
		if _villager(t.name) >= 0:
			return t.name
	return ""


## The dead at the wagon are buried once the lord has ridden GRAVE_AWAY on:
## a grave each, side by side off the road beside where they lay (on the
## camera's side if it can be), GRAVE_GAP apart; the bodies gone.
const GRAVE_AWAY := 45.0
const GRAVE_GAP := 0.95
const GRAVE_OFF := [2.2, 2.8, 3.4, 4.2, 5.2]


func _bury_wagon_dead() -> void:
	var dead: Array[Travellers.Traveller] = []
	if _party:
		dead = _party.dead()
	if dead.is_empty():
		return
	while is_inside_tree() and level.player.map_position().distance_to(_wagon) < GRAVE_AWAY:
		await get_tree().create_timer(0.5, false).timeout
	if not is_inside_tree():
		return
	var v := map.village()
	var gen := map.generator
	var along: Vector2 = (v.road_in_at(v.road_in_wagon_at)[1] as Vector2).normalized()
	var yaw := deg_to_rad(Village.ROAD_IN_VIEW_YAW)
	var side := along.orthogonal()
	if side.dot(Vector2(sin(yaw), cos(yaw))) < 0.0:
		side = -side
	var mid := Vector2.ZERO
	for t in dead:
		mid += t.pos / dead.size()
	# Off the road: the nearest open ground beside it, this side or the other.
	var at := map.player_paths.walkable_position(mid + side * float(GRAVE_OFF[0]))
	var found := false
	for s: float in [1.0, -1.0]:
		for off: float in GRAVE_OFF:
			var q := mid + side * s * off
			if gen.road_distance(q) >= 1.3 and not gen.is_water(q, 0.5) \
					and map.player_paths.walkable_position(q).distance_to(q) < 0.3:
				at = q
				found = true
				break
		if found:
			break
	var grave_yaw := atan2(side.x, side.y)
	for k in dead.size():
		var p := map.player_paths.walkable_position(at + along * (k - (dead.size() - 1) * 0.5) * GRAVE_GAP)
		v.place_item("grave", p, grave_yaw + _rng.randf_range(-0.25, 0.25)).name = "Grave" + dead[k].name
		if dead[k].sprite:
			dead[k].sprite.visible = false


## A quest's goal beside the story's own (`key` names it; "" takes it
## away): stacked under it on the HUD (StoryHud.goal).
func goal(key: String, text: String, lines: Array = []) -> void:
	hud.goal(key, text, lines)


## The running quest that needs building `b` ("": none), by its goal: the
## last of what a goal asks for, the workshop until the apprentice is there,
## the beds promised to the smiths' folk (Chapter1.takedown_reason).
func needs_building(b: PlacedBuilding) -> String:
	if b == _workshop and not _apprentice_over:
		return APPRENTICE_GOAL
	var last := level.last_of_kind(b)
	var now := hud.objective_text()
	if now == STEP1_GOAL and b.def_id == "woodcamp" and last:
		return STEP1_GOAL
	if now == REBUILD_GOAL:
		if last and REBUILD.any(func(r: Array) -> bool: return r[0] == b.def_id):
			return REBUILD_GOAL
		if b.def_id == "hut":
			var huts := map.village().buildings.filter(func(o: PlacedBuilding) -> bool:
				return o.def_id == "hut" and not level.construction.coming_down(o)).size()
			if huts <= _huts0 + _huts_need:
				return REBUILD_GOAL
	if b.def_id == "training_camp" and last:
		for key: String in [TrainMen.OWNER, Assault.OWNER]:
			if hud.goal_text(key) != "":
				return hud.goal_text(key)
	if b.def_id in ["forge", "digpit"] and last and hud.goal_text(SmithsFlee.FORGE_KEY) != "":
		return hud.goal_text(SmithsFlee.FORGE_KEY)
	var vg := map.villagers()
	if vg.beds_kept > 0 and Villagers.BEDS.has(b.def_id) and vg.free_beds() - int(Villagers.BEDS[b.def_id]) < vg.beds_kept:
		return hud.goal_text(SmithsFlee.KIN_KEY)
	return ""


## Villager `person` lets go of the lord: back to their work.
func _let_go(person: String) -> void:
	var i := _villager(person)
	if i >= 0:
		map.villagers().story_release(i)


## Villager `person` (one who joined: the keeper, Bram) walks up to the
## lord, to KEEPER_ASK from him (following him as he moves), and stands
## there: `voice`, on their village figure (null: they are gone).
func _comes_up(person: String, voice: Voice) -> Voice:
	var vg := map.villagers()
	if _figure_voice(person, voice) == null:
		return null
	var sent_to := Vector2.INF
	var waited := 0.0
	while waited < KEEPER_COME:
		var i := _villager(person)
		if i < 0:
			return null
		var me := level.player.map_position()
		var w := vg.worker(i)
		voice.figure = w.sprite
		if vg.story_state(i) == 2 and w.pos.distance_to(me) < KEEPER_ASK + 1.0:
			break
		if sent_to == Vector2.INF or sent_to.distance_to(me) > 2.0:
			var side := (w.pos - me).normalized() if w.pos.distance_to(me) > 0.1 else Vector2.DOWN
			vg.story_send(i, map.player_paths.walkable_position(me + side * KEEPER_ASK), me, false, false)
			sent_to = me
		await get_tree().create_timer(0.25, false).timeout
		waited += 0.25
	return voice


## Villager `person`'s index in the village (-1: none such, or dead).
func _villager(person: String) -> int:
	var vg := map.villagers()
	var i := 0
	while vg.worker(i) != null:
		if vg.worker(i).name == person:
			return i
		i += 1
	return -1


## The apprentice (a beat of its own, once the work went on a while with
## Jon: another of the rebuild stands, or APPRENTICE_WAIT s): Bram, the
## workshop's master, comes up - with Jon to build, he can train an
## apprentice, for when Jon goes back to his clan. He takes one on there
## (its panel: Take an apprentice) - a helper sits down by the master to
## learn the craft (Villagers.queue_apprentice).
func _apprentice() -> void:
	var b := _workshop
	var vg := map.villagers()
	if b == null or not is_instance_valid(b.node) or not map.village().buildings.has(b):
		return
	var stood := map.village().buildings.size()
	var waited := 0.0
	while waited < APPRENTICE_MIN or (waited < APPRENTICE_WAIT and map.village().buildings.size() <= stood \
			and not level.construction.sites().is_empty()):
		await get_tree().create_timer(0.5, false).timeout
		waited += 0.5
	var info := vg.seat_info(b)
	var master: String = (info.master as Array)[1] if not (info.get("master", []) as Array).is_empty() else ""
	var bram: Travellers.Traveller = _party.by_name("Bram") if _party else null
	# Bram, the workshop's master, asks; without him, Jon (he'll go back).
	var teacher: Voice = null
	var by := ""
	if bram and master == "Bram":
		by = master
		teacher = await _meet(by, bram.voice)
	elif _brother and _villager(BROTHER.name) >= 0:
		by = BROTHER.name
		teacher = await _meet(by, _brother.people_list[0].voice)
	else:
		await talk.take_floor()
	if teacher and by == "Bram":
		await talk.say(teacher, "With Jon here, I can spare the time.")
		await talk.say(teacher, "Let me train an apprentice.")
		await talk.say(teacher, "For when Jon goes back.")
	elif teacher:
		await talk.say(teacher, "I'll teach someone.")
		await talk.say(teacher, "Before I go back.")
	else:
		await _say(0, "Now we can train an apprentice.")
	talk.end()
	if teacher:
		_let_go(by)
	goal("apprentice", APPRENTICE_GOAL)
	# The first time a click tutorial (ClickGuide): the workshop pulses, then
	# its panel's button; after that (or while another lesson has the guide)
	# the hint and the workshop's name tag.
	var teach := not ClickGuide.learned(APPRENTICE_LESSON)
	var details := level.ui.get_node_or_null("BuildingDetails") as BuildingDetails
	var guided := false
	var plain := false
	while true:
		info = vg.seat_info(b)
		if info.is_empty() or bool(info.queued) or not (info.apprentice as Array).is_empty():
			break
		if teach and guide.take(APPRENTICE_LESSON):
			guided = true
			if plain:
				plain = false
				hud.hint("", "apprentice")
				prompts.remove("workshop")
			if details and details.shown_building() == b and details.action_rect("queue").has_area():
				guide.point_ui("[LMB] Take an apprentice", func() -> Rect2: return details.action_rect("queue"))
			elif is_instance_valid(b.node):
				guide.point("[LMB] The workshop", b.node, 1.5)
		elif not plain:
			plain = true
			hud.hint("[LMB] The workshop · then: Take an apprentice", "apprentice")
			prompts.put("workshop", "Workshop", b.node, 1.5)
		await get_tree().create_timer(0.25, false).timeout
	if guided:
		ClickGuide.learn(APPRENTICE_LESSON)
	guide.release(APPRENTICE_LESSON)
	prompts.remove("workshop")
	hud.hint("", "apprentice")
	hud.goal_done("apprentice")
	if by == "Bram" and _figure_voice(by, bram.voice):
		const GOOD := "Good. When Jon goes, we're still two."
		talk.bark(bram.voice, GOOD, BARK_HOLD + BARK_PER_CHAR * GOOD.length())
	await get_tree().create_timer(AFTER_FIRES, false).timeout


## The way from `a` to `b` (the walk paths: roads where they are quicker),
## as world points for the edge arrow.
func _path3(a: Vector2, b: Vector2) -> PackedVector3Array:
	var out := PackedVector3Array()
	for p in map.player_paths.path(a, b):
		out.append(Vector3(p.x, map.generator.surface_at(p) + 0.2, p.y))
	return out


## _route from the point of it nearest him on.
func _route_ahead() -> PackedVector3Array:
	var me := level.player.map_position()
	var best := 0
	var best_d := INF
	for i in _route.size():
		var d := Vector2(_route[i].x, _route[i].z).distance_squared_to(me)
		if d < best_d:
			best_d = d
			best = i
	return _route.slice(best)


## (Dev start, --beat=errand) Home at once by the fire, the fires out,
## everyone joined, the workshop standing and the rest of the rebuild laid
## out on the pegs nearest the fire (their sites to build).
func _dev_errand() -> void:
	var fp := map.fire_position()
	var fire := Vector2(fp.x, fp.z)
	_set_day(DAY_AT_HOME)
	_follow_me(_men())
	_join_party()
	_stage_keeper(fire)
	_home = true
	level.player.set_home(fire)
	level.show_settlement(true)
	level.world_input.settle = true
	level.day_night.paused = false
	_fires_out()
	map.village().ruins_fade = true
	_command_party(false)
	_keeper.home_open = true
	_keeper.follow()
	_party.home_open = true
	var waited := 0.0
	while waited < 15.0 and (_party.living() + _keeper.living()).any(func(t: Travellers.Traveller) -> bool: return not t.gone):
		await get_tree().process_frame
		waited += get_process_delta_time()
	var c := level.construction
	_count_huts()
	for id: String in ["carpenter", "farm", "woodcamp", "storage", "hut"]:
		var at := _nearest_peg(id, fire)
		if at == Vector3.INF:
			continue
		var cell := map.generator.cell_at(Vector2(at.x, at.y))
		if not c.start(cell, id, at):
			continue
		if id == "carpenter":
			for b: PlacedBuilding in c.sites():
				if b.def_id == "carpenter":
					_workshop = b
			c.finish_now(cell)
		level.spots.invalidate()
		await get_tree().process_frame
	_show_rebuild() # (the goal, as when all is laid out)


## The free peg nearest `near` (within DEV_PEGS) where `id` may go.
func _nearest_peg(id: String, near: Vector2) -> Vector3:
	var best := Vector3.INF
	var best_d := INF
	var gen := map.generator
	for c in gen.cells.size():
		if gen.cells[c].centroid.distance_to(near) > DEV_PEGS:
			continue
		for at in level.spots.free_spots(c):
			var d := Vector2(at.x, at.y).distance_to(near)
			if d >= best_d:
				continue
			for o: Dictionary in level.zones.options_at(c, at):
				if o.id == id and o.ok:
					best = at
					best_d = d
	return best


## The keeper of the home fire: waiting by it, toward the road in.
func _stage_keeper(fire: Vector2) -> void:
	var road := map.village().road_in_line
	var toward := (road[road.size() - 1] - fire).normalized() if road.size() > 0 else Vector2.DOWN
	_keeper = Travellers.new()
	_keeper.name = "Keeper"
	map.add_child(_keeper)
	_keeper.setup(level, fire + toward * KEEPER_OFF, fire, [KEEPER], false)


## The travellers come up to him (or a while passes).
func _travellers_up() -> void:
	var waited := 0.0
	while waited < TRAVELLERS_WAIT:
		var me := level.player.map_position()
		if _party.living().all(func(t: Travellers.Traveller) -> bool:
				return t.gone or t.pos.distance_to(me) < TRAVELLERS_NEAR):
			return
		await get_tree().process_frame
		waited += get_process_delta_time()


## Following travellers left far behind him.
func _lagging() -> bool:
	if _party == null or _party.mode != Travellers.Mode.FOLLOW:
		return false
	var me := level.player.map_position()
	return _party.living().any(func(t: Travellers.Traveller) -> bool:
		return not t.gone and t.order == Travellers.Order.NONE and t.pos.distance_to(me) > LAG)


## His people at the fire nearest the village's own, from the start of
## the ride home: CREW of them, holding it (their work only counts once he
## is home, _douse_fires).
func _first_crew() -> void:
	var fires := _ruin_fires()
	if fires.is_empty():
		return
	var fp := map.fire_position()
	var home := Vector2(fp.x, fp.z)
	fires.sort_custom(func(a: CentralFire, b: CentralFire) -> bool:
		return _ruin_of(a).pos.distance_to(home) < _ruin_of(b).pos.distance_to(home))
	_crew_fire = fires[0]
	_crew()


## The ruins' fires burn down once the first building stands again.
func _fires_out() -> void:
	for r: Dictionary in map.village().ruins:
		var f: CentralFire = r.fire
		if f == null or not is_instance_valid(f):
			continue
		r.fire = null
		var tw := f.create_tween()
		tw.tween_property(f, "scale", Vector3.ONE * 0.01, FIRES_OUT * randf_range(0.7, 1.0))
		tw.finished.connect(f.queue_free)


## The village's carpenter died in the fire (Village.ruined): gone before
## the story starts - a craft it had and lost.
func _lost_in_fire() -> void:
	var vg := map.villagers()
	for i in vg.villager_count():
		var w := vg.worker(i)
		if w.craft == "carpenter":
			_lost_carpenter = w.name
			vg._die(w)
			return


# ---------------------------------------------------------------------------
# A bad dream
# ---------------------------------------------------------------------------

## He fell on the way: to black, and the chapter again from his last
## morning by the camp's fire (he wakes from a bad dream: _wake) - or,
## before there was a camp, from the start of the road. Once home, he
## comes to by its fire instead (_fell_home).
func _fell() -> void:
	if _dreaming:
		return
	if _home:
		_fell_home()
		return
	_dreaming = true
	level.cutscene(true)
	await hud.fade(true, FALL_FADE)
	var a := {}
	if level.args.has("autotalk"):
		a["autotalk"] = true
	if _camp_slot != Vector3.INF:
		a["beat"] = "travellers"
		a["dream"] = true
		a["camp"] = _camp_slot
	elif level.args.has("beat"):
		a["beat"] = level.args["beat"]
		a["dream"] = true
	Level.next_args = a
	LoadingScreen.swap(level.scene_file_path, DREAM)


## Felled once home (near it or out on a quest): to black, and he comes to
## by the village's fire, Harl and Odo by him - they carried him home.
func _fell_home() -> void:
	_dreaming = true
	level.cutscene(true)
	await hud.fade(true, FALL_FADE)
	var fp := map.fire_position()
	var fire := Vector2(fp.x, fp.z)
	var me := map.player_paths.walkable_position(fire + Vector2(1.0, 0.6).normalized() * WAKE_OFF * 2.0)
	level.player.teleport(me)
	for k in _voices.size():
		var s := _man(k)
		if s:
			map.spearmen().put(map.spearmen().index_of(s), me + Vector2.from_angle(0.8 + k * 2.2) * WAKE_OFF)
	_follow_me(_men())
	await get_tree().create_timer(0.6, false).timeout
	await hud.fade(false, 1.6)
	level.cutscene(false)
	_dreaming = false
	await talk.take_floor()
	await _say(0, "You fell, my lord.")
	await _say(1, "We carried you home.")
	talk.end()


## He wakes by the camp's fire the morning after, Harl and Odo by him -
## from a bad dream (`dream`: _fell), the campfire as he had it built; or
## (--beat=travellers) on the clearing's first peg.
func _wake(dream: bool) -> void:
	if dream:
		hud._black.modulate.a = 1.0
		level.cutscene(true)
	_set_day(MORNING)
	var me := level.player.map_position()
	var slot: Variant = level.args.get("camp")
	if not slot is Vector3:
		var pegs := _camp_pegs()
		slot = pegs[0] if not pegs.is_empty() else null
	if slot is Vector3:
		_camp_slot = slot
		_pitch_camp(slot)
		_camp_burns_out() # (morning: it burns out as on the morning he had)
		var road: Array = map.village().road_in_at(map.village().road_in_clearing_at)
		var toward := ((road[0] as Vector2) - _camp).normalized()
		me = map.player_paths.walkable_position(_camp + toward * WAKE_OFF)
		level.player.teleport(me)
	for k in _voices.size():
		var s := _man(k)
		if s:
			map.spearmen().put(map.spearmen().index_of(s), me + Vector2.from_angle(0.8 + k * 2.2) * WAKE_OFF)
	_follow_me(_men())
	hud.objective("Ride on")
	arrow.route = _road_ahead
	if not dream:
		return
	await get_tree().create_timer(0.6, false).timeout
	await hud.fade(false, 1.6)
	level.cutscene(false)
	await _say(0, "Bad dream, my lord?")
	talk.end()


## The campfire at peg `slot`, built and burning at once (no trees felled
## for it: kept).
func _pitch_camp(slot: Vector3) -> void:
	var p := Vector2(slot.x, slot.y)
	var cell := map.generator.cell_at(p)
	var c := level.construction
	var keep := func(b: PlacedBuilding) -> void:
		b.set_meta(Chapter1.FORWARD_FIRES.OWN_FIRE, true)
		c.keep(b)
	c.site_started.connect(keep)
	if cell >= 0 and c.start(cell, "campfire", slot):
		c.finish_now(cell)
	c.site_started.disconnect(keep)
	_camp = p
	_fire = CentralFire.new()
	_fire.name = "Campfire"
	map.add_child(_fire)
	_fire.build(map.generator, cell, _camp, CAMPFIRE_SIZE, true)


# ---------------------------------------------------------------------------
# Speakers
# ---------------------------------------------------------------------------

## Companion k's voice - the other's if he fell, null if both did.
func _companion(k: int) -> Voice:
	for i in [k, 1 - k]:
		if i < _voices.size() and _voices[i].sprite() != null and _with_lord(i):
			return _voices[i]
	return null


## Whether companion k goes with the lord now (WITH_LORD).
func _with_lord(k: int) -> bool:
	if k < 0 or k >= _voices.size():
		return false
	var s := _man(k)
	# (Dead: no longer among the spearmen - his charge may be freed too.)
	if s == null or map.spearmen().index_of(s) < 0:
		return false
	var c: Variant = s.charge
	if c != null and not is_instance_valid(c):
		c = null
	var b: Variant = s.before
	if b != null and not is_instance_valid(b):
		b = null
	if c == level.player or (c is Nests.Nest and b == level.player):
		return true
	return s.pos.distance_to(level.player.map_position()) <= WITH_LORD


## Harl and Odo on the beasts (BEAST_SEEN): runs for the whole chapter.
func _watch_beasts() -> void:
	while is_inside_tree():
		await get_tree().create_timer(0.25, false).timeout
		if level == null or _voices.is_empty():
			continue
		var near := -1
		var best := INF
		for k in _voices.size():
			var s := _man(k)
			if s == null or not _with_lord(k):
				continue
			var m := map.monsters().first_near(s.pos, BEAST_SEEN)
			if m != null:
				var d := s.pos.distance_to(m.pos)
				if d < best:
					best = d
					near = k
		if near < 0:
			continue
		var fresh := _now() - _beasts_near_at > BEAST_QUIET
		_beasts_near_at = _now()
		if not fresh or talk.busy() or level.in_cutscene:
			continue
		var line: Array
		if _beasts_said < BEAST_FIRST.size():
			line = BEAST_FIRST[_beasts_said]
		elif _now() - _beasts_said_at >= BEAST_AGAIN_GAP:
			line = BEAST_AGAIN[(_beasts_said - BEAST_FIRST.size()) % BEAST_AGAIN.size()]
		else:
			continue
		_beasts_said += 1
		_beasts_said_at = _now()
		# The one who saw them, if the line was the other's (both by him).
		var who := int(line[0]) if _with_lord(int(line[0])) else near
		var v := _voices[who] if who < _voices.size() else null
		if v and v.sprite():
			talk.bark(v, String(line[1]), BARK_HOLD + BARK_PER_CHAR * String(line[1]).length())


## Nests struck at (NEST_WARN): each one newly gone for by too few, a
## warning - runs for the whole chapter. (Not the wagon's in its fight: it
## has its own.)
func _watch_nests() -> void:
	while is_inside_tree():
		await get_tree().create_timer(0.25, false).timeout
		if level == null or _voices.is_empty():
			continue
		var at := _nest_strikers()
		for n: Nests.Nest in at.keys():
			if _nests_at.has(n) or not n.alive or int(at[n]) >= NEST_SPEARS:
				continue
			if (_fighting and n == _nest) or talk.busy() or level.in_cutscene \
					or _now() - _nest_warned_at < NEST_WARN_GAP:
				continue
			if _companion(0) == null:
				continue # (nobody by him to say it)
			if map.monsters().defenders(n) == 0:
				at.erase(n) # (none of them out yet: said once they are)
				continue
			_nest_warned_at = _now()
			_barks(NEST_WARN)
		_nests_at = at


## The nests being struck at -> how many go at each: the spearmen sent at
## it, the lord riding at it (LordStrike).
func _nest_strikers() -> Dictionary:
	var out := {}
	var sp := map.spearmen()
	for i in sp.count():
		var c: Variant = sp.man(i).charge
		if c is Nests.Nest:
			out[c] = int(out.get(c, 0)) + 1
	var wi := level.world_input as MapControls
	if wi and wi.lord and wi.lord.target is Nests.Nest:
		out[wi.lord.target] = int(out.get(wi.lord.target, 0)) + 1
	return out


## A nest poked to pieces: the first one with Harl or Odo by him, their word.
func _on_nest_destroyed(_n: Nests.Nest) -> void:
	if _nest_down_said or _companion(0) == null:
		return
	_nest_down_said = true
	await get_tree().create_timer(0.8, false).timeout # (the burst first)
	_barks(NEST_DOWN)


## Shouts in turn ([speaker, line] each: _bark), each held long enough to
## read before the next; a talk coming up ends them.
func _barks(lines: Array) -> void:
	for l: Array in lines:
		if talk.busy():
			return
		_bark(int(l[0]), String(l[1]))
		await get_tree().create_timer(BARK_HOLD + BARK_PER_CHAR * String(l[1]).length(), false).timeout


## Companion k says it (a talk line), if one of them is left to.
func _say(k: int, text: String) -> void:
	var v := _companion(k)
	if v:
		await talk.say(v, text)


## Companion k shouts it (LevelTalk.bark: nothing stops for it) - held
## long enough to read.
func _bark(k: int, text: String) -> void:
	var v := _companion(k)
	if v:
		talk.bark(v, text, BARK_HOLD + BARK_PER_CHAR * text.length())


## Harl's and Odo's indices among the spearmen (the living).
func _men() -> Array[int]:
	var out: Array[int] = []
	for k in _voices.size():
		var i := map.spearmen().index_of(_man(k))
		if i >= 0:
			out.append(i)
	return out


## "A", "A and B", "A, B and C".
static func _and(names: Array) -> String:
	if names.size() <= 1:
		return "" if names.is_empty() else String(names[0])
	return ", ".join(PackedStringArray(names.slice(0, names.size() - 1))) + " and " + String(names[-1])


func _now() -> float:
	return PauseMenu.play_time()


# ---------------------------------------------------------------------------
# The light
# ---------------------------------------------------------------------------

## A dusk under way (_dusk): from, to, over how long, how far.
var _dusking := false
var _dusk_from := 0.0
var _dusk_to := 0.0
var _dusk_time := 1.0
var _dusk_t := 0.0


## The light goes on to time of day `to` over `secs`.
func _dusk(to: float, secs: float) -> void:
	_dusk_from = _day
	_dusk_to = to
	_dusk_time = maxf(secs, 0.01)
	_dusk_t = 0.0
	_dusking = true


func _set_day(t: float) -> void:
	_day = t
	level.day_night.time_of_day = t
	level.day_night._apply()


func _process(delta: float) -> void:
	if level == null:
		return
	# How far along the road in he has got (near it; never back).
	var v := map.village()
	if not v.road_in_line.is_empty():
		var p := v.road_in_progress(level.player.map_position())
		if p.y < ON_ROAD:
			_ride = maxf(_ride, p.x)
	if _dusking:
		_dusk_t += delta
		_set_day(lerpf(_dusk_from, _dusk_to, smoothstep(0.0, 1.0, minf(_dusk_t / _dusk_time, 1.0))))
		if _dusk_t >= _dusk_time:
			_dusking = false # (the last of the dusk holds until the fire burns)
	elif beat == "journey" and not _camp_called and _day < DAY_AT_CAMP:
		# Riding on: the light goes with the road.
		var t := lerpf(DAY_START, DAY_AT_CAMP, clampf(_ride / _camp_call, 0.0, 1.0))
		if t > _day + 0.0005:
			_set_day(t)
	elif beat != "journey" and not _home:
		# The morning on toward midday, as he rides home.
		var from := v.road_in_clearing_at
		var t := lerpf(MORNING, DAY_AT_HOME, clampf((_ride - from) / maxf(1.0 - from, 0.01), 0.0, 1.0))
		if t > _day + 0.0005:
			_set_day(t)
	if _fighting and _nest and _nest.alive:
		map.nests().rouse(_nest) # (its monsters stay out until it falls)
	if _fire:
		_fire.night = level.day_night.night
	# The hammering's dust where they work a branch in.
	for k in _hammer_left.size():
		if _hammer_left[k] <= 0.0 or _pile[k] == null:
			continue
		_hammer_left[k] -= delta
		_puff_in[k] -= delta
		if _puff_in[k] <= 0.0:
			_puff_in[k] += PUFF_EVERY
			level.construction.hammer_puff((_pile[k] as Construction.Pile).at)
