class_name Villagers
extends Node3D
## The settlement's workers: every production building (each one placed, so
## two woodcamps have two crews; huts only house) gets its workers, who live
## in the houses, walk to work in the morning, run their job cycle all day -
## gather at a source, carry the goods (visible on their heads) to where they
## are delivered, which adds to the stock - and go home at dusk.
##
##   woodcutter  a tree near camp, in    -> wood  -> woodcamp     +2 wood
##               three phases: fell it,     a log per load
##               cut it into logs, carry
##               them off (Timber)
##   farmer      field cells             -> grain -> clan hall    +1 food
##   gatherer    mushrooms in the woods  -> food  -> clan hall    +1 food
##   fisher      water's edge near hut   -> fish  -> clan hall    +1 food
##   reedcutter  water's edge near camp  -> reed  -> reedcamp     +1 reed
##               (a camp's one cutter)
##   digger      the bog pit             -> mud   -> clan hall    +1 mud
##               (or bog ore, as the lord picks: set_dig)      or +1 ore
##               every third load is peat (PEAT_EVERY)          or +1 turf
## At the source each job has its own work animation (WORK: a tool drawn
## into the NPC frames - axe, hoe, rod, sickle, spade - or picking by hand),
## turned toward what they work at: the woodcutter chops at a real tree
## (Vegetation.find, claimed so two don't share one) until it falls away
## from them (TIMBER: watching it come down), chops the lying trunk into
## logs and carries those off one by one (PICK: bending down for one) -
## trees helpers felled come first, the gatherer picks a mushroom (it grows back later),
## fisher and reedcutter face the water - the fisher's line runs to a float
## on it - and the digger faces into the pit. Each strike throws a few bits
## (chips, clods, reed, a splash).
##   sawyer      wood at the camp (-2 wood) -> wood -> sawmill, works,
##               then planks -> clan hall                         +1 planks
## Building materials (Buildings.STORED: wood, reed, mud, planks ...) go to
## the nearest storage with room instead (Storage); without one they are
## set down loose where they would have gone (the camp, the clan hall) - the
## starting stock lies loose in front of the hall. The sawyer fetches wood
## wherever there is some.
##   water       well                    -> water -> clan hall    +1 water
## (Sawyer and water carrier only work if their sawmill / well exists; no
## building has those yet.)
##   recruit     spearmen queued at a training camp: a free villager
##               fetches wood for a spear (SPEAR_COST), drills at one of
##               the camp's straw dummies (TRAIN_TIME) and joins the
##               spearmen guarding the camp (trained), keeping their bed
##
## People & professions: those jobs are Folk work (any villager, hired from
## the helpers) or Trained (the spearmen). Crafts (Buildings.CRAFTS) need a
## specialist - a master or an apprentice (`craft`, `rank`, `taught`), drawn
## as the lord's clan (CLAN_TUNIC) in their craft's hat (CRAFT_SHEET):
##   carpenter   the only builders: hammer in what helpers set down at the
##               sites (Construction), from wherever they wait - their
##               workshop if it stands, else the home fire
##   mason       stone at the quarry's rim -> stone -> storage (else loose
##               at the quarry)                                      +1 stone
##   boatwright  boats queued at the boatyard (boat_orders): fetches the
##               materials there and hammers the boat together
##   smith       tools at the forge (TOOL_COST: bog ore + peat, fetched from
##               the stock), while the store holds fewer than TOOL_CAP: the
##               bellows, the anvil (sparks, `forged`), the tool carried to
##               the store - their apprentice works the bellows and the
##               coals meanwhile (_smith_learn)                    +1 tools
## A master unlocks their craft's building (can_unlock): one without a
## workplace may have one ordered, is kept for its site and moves in once it
## stands; a new or arriving master takes an empty one. Without one they
## wait by the home fire in work hours. Each craft building has a master's
## and an apprentice's seat: asked for (queue_apprentice), the nearest free
## helper comes to learn beside the master (LEARN: the motions, nothing
## made; the master works TEACH_SPEED meanwhile) for the craft's teach_days
## of work, then is a master too - who unlocks another building of the
## craft and works beside the teacher until it stands. Past halfway an
## apprentice keeps the building going alone (STAND_IN_SPEED) while there
## is no master. A craft lost comes back only through an apprentice, a
## recruit the lord brings home (join) or a place with one joining - no
## master walks in from the map's edge (the user, 2026-12-21: "I don't think
## it makes sense to spawn a new carpenter out of nowhere at all"; all
## crafts, every map).
##
## Carried goods are the resource icons (sprites/icons/icon_<res>.png),
## stamped into copies of the NPC sprite sheet (pixel exact, carried on the
## head in each walk frame, on a widened canvas so they fit). They walk A* paths
## (WalkPaths) around buildings and water, preferring roads, and carry a
## torch from dusk to
## morning (a flame + light at the stick's tip, and a lit circle in the
## night darkening, see torch_points).
##
## Attacked (the user, 2026-12-27: "They should either flee if attacked and heal
## at home or die if overwhelmed. Only special narrative NPCs are never
## dying."): a hit makes a villager drop what they carry and run home (flee_home;
## without a bed to the clan hall, else the fire), where they rest until they
## are whole again. At 0 health they die, there and then (_die).
##
## Down, not dead - a story's own people only (spared): at 0 health they fall and
## lie where they were (DOWN, drawn lying, the health bar at nothing) until
## dawn - out of work, no torch, left alone by the monsters (not out and
## about: outdoor). The lord can carry them home (carry_home: a right click
## on them - he rides over, takes them up across the horse's back), and at
## night one sleeping by the home fire (no bed) wakes and fetches those lying
## near it (RESCUE_REACH), carrying them on their shoulders (PERSON). Laid down in
## their bed - else the clan hall, else by the fire - they rest (resting)
## until RECOVER of their health is back. Nobody came by the morning
## (WORK_START): they come round by themselves (_dawn).

## A hit that took health, including a lethal hit.
signal damaged(pos: Vector2)
## One of `spared` fell (0 health): `person` lies at `pos`, down until dawn
## unless someone carries them home.
signal fell(person: String, pos: Vector2)
## A villager died (_die).
signal died(person: String, pos: Vector2)

signal chop(pos: Vector2)
## A spade bites at a story's errand (story_send: earth onto a fire), or one
## of dig_at's: the thud of the earth thrown.
signal dug(pos: Vector2)
signal delivered(resource: String, amount: int, pos: Vector2)
## Villager count or beds changed (newcomer, new house).
signal population_changed
## The selected villager changed (index into the villagers, -1 = none).
signal selected_changed(index: int)
## The transport boat the player picked or hovers changed (Boats; the boat
## is passed, null: none picked) - forwarded, as Boats is made anew with
## every map.
signal boat_selected(boat: Object)
## A hammer strike lands, at map position `at`: a carpenter's at a site
## (where the load lies), a boatwright's at a boat, an apprentice's beside
## them.
signal hammered(at: Vector2)
## A mallet's knock at a bench or a boat (CraftSteps): heard as a hammer, but
## no builders' dust.
signal knocked(at: Vector2)
## A smith's hammer lands on the anvil of a forge at map position `at`
## (sparks fly there: the clang's cue, AudioManager.clang).
signal forged(at: Vector2)
## A saw goes through a trunk at map position `at`, once a stroke: pushed by a
## woodcutter at the trestle, or the river mill's coming down (`mill`).
signal sawed(at: Vector2, mill: bool)
## A recruit finished training at `camp` and left the villagers at `pos`, to
## be a spearman named `person` (Spearmen.enlist); their bed is free.
## `arm`: what they were trained with (KITS).
signal trained(person: String, pos: Vector2, camp: PlacedBuilding, arm: String)
## An archer recruit looses an arrow at their dummy (world points: the bow,
## the dummy's middle).
signal arrow_loosed(from: Vector3, to: Vector3)
## No wood to spare for the torches (builds first: spare_wood): they go out
## (`lit` false) - or are lit again.
signal torches_changed(lit: bool)
## Food ran out (`on`): everyone goes hungry (HUNGER_PER_DAY) - or has food
## again.
signal hunger_changed(on: bool)
## Building `b` was upgraded: its model is `mesh` now, its fixed parts `parts`
## (Land: BuildingDamage.remodel).
signal remade(b: PlacedBuilding, mesh: Mesh, parts: Mesh)

## How fast spearman recruits drill at a training camp: (camp:
## PlacedBuilding) -> float, 1 = as usual, 0 = they stand and wait
## (training_info: "trainer"). Unset = 1. The level's: a veteran spearman
## must teach (Spearmen.trains_at; Chapter I: Odo at the camp).
var drill_rate: Callable
## The same for recruits of the other arms: (camp, arm) -> float - a
## veteran of that arm. Unset = 1.
var arm_rate: Callable
## Bows and archers are in play (a level's call: Chapter1._limit_town):
## carpenters can be switched to bows and shields, training camps train
## archers and shield-bearers.
var archery := false
## Huts can be made town houses (a level's call: Chapter1._limit_town).
var town_houses := true
## Logs on their way to the sawmills.
const LOG_DRIVE := preload("res://scripts/core/village/log_drive.gd")
var logs: LOG_DRIVE
## Woodcamps can be upgraded to saw their logs (saw_camp); a level may hold it back.
var sawing := true
## Lays a finished battering ram down, or stands a trebuchet there: (by the
## workshop, place, way: Vector2, good: String) -> void (Chapter1; unset: none
## are made).
var ram_out := Callable()
## Open ground to make one on (map point by the workshop, good): [place, the way
## its head points].
var ram_room := Callable()

## Rows of FRAMES frames: 0 walk, 1 put down (bending down to set a load on
## the ground; played forward with the load, back without it to stand up).
const SHEET := "res://sprites/characters/npc_spritesheet.png"
## The specialists' body (Craft: masters and apprentices): the lord
## on foot (sprites/characters/player_on_foot.png) without his sword, a
## little taller than Folk, in SPEC_W x SPEC_H frames with SHEET's rows. Its
## frames stand on the same floor as SHEET's, centered the same, with the
## hands drawn where WORK's fall then (so the work rows fit both); the tunic
## is drawn in TUNIC_KEY, the clan's colour, dressed otherwise for those not
## of the clan (_craft_sheets). This one is bare-headed: for a craft without
## a sheet of its own (CRAFT_SHEET).
const SPECIALIST_SHEET := "res://sprites/characters/specialist_spritesheet.png"
## A craft's specialists (masters and apprentices alike): SPECIALIST_SHEET
## with the craft's hat on in every frame - the carpenter's green felt cap
## (brim forward), the boatwright's mustard knit cap (its tip falling back),
## the mason's leather cap (a flap down the back of the neck). Hats are never
## dressed; a load is carried on top of one.
const CRAFT_SHEET := "res://sprites/characters/specialist_%s_spritesheet.png"
## Frame size in SPECIALIST_SHEET, and the rows under the top of the figure
## where its arms are looked for (_arms: the shoulders, not a hand swung
## low) - Folk's: anywhere.
const SPEC_W := 12
const SPEC_H := 13
const SPEC_ARMS := 6
const SILHOUETTE := preload("res://shaders/villager_silhouette.gdshader")
const VILLAGER_MASK := preload("res://shaders/villager_mask.gdshader")
const SPRITE_LIT := preload("res://shaders/sprite_lit.gdshader")
const SPRITE_FLAT := preload("res://shaders/sprite_flat.gdshader")
const ICON := "res://sprites/icons/icon_%s.png"
const FRAMES := 4
const ROW_PUT := 1
## Frame size in SHEET (Folk's).
const SRC_W := 10
const SRC_H := 10
## Frame width / extra top rows of the built sheets (room for the icons and
## the tools held out while working).
const FRAME_W := 20
const PAD_TOP := 9
## Resources workers carry (icon names).
const CARRIED := ["wood", "grain", "water", "planks", "food", "reed", "mud", "stone", "turf", "fish", "mushrooms",
	"tools", "ore", "coal", "herbs", "rope", "nets", "bows", "shields", "battle_axes", "loose reed", "cut grain", "rough stone"]
## Carried goods drawn with another resource's icon (or an image path): food
## as a loaf (icon_food shows all of bread, fish and mushrooms), mushrooms as
## the one that grows in the woods. "loose reed", "cut grain": as they come
## from the bank and the field, not yet worked on in the yard (RAW);
## "rough stone": as it comes off the quarry's face.
const CARRY_ICON := {"reed": "grain", "planks": "planks_out", "food": "bread", "mushrooms": Vegetation.MUSHROOM_TEXTURE,
	"grain": "res://sprites/crafts/grain_sack.png", "loose reed": "res://sprites/crafts/reed_loose.png",
	"cut grain": "res://sprites/crafts/grain_cut.png",
	"rough stone": "res://sprites/crafts/stone_rough.png"}
const RAW := {"reed": "loose reed", "grain": "cut grain", "stone": "rough stone"}

## HELPER: a free villager (a bed but no job). Helpers first fell the
## trees standing where a site goes (FELL), then fetch its building material
## from the nearest storage or loose pile on their way and set it down at
## the site (Construction.deliver); with nothing to fetch they carry loose
## goods - what the producers left by their workplaces (_leaves_here), first
## of all - to a workshop that needs them (_needed_haul), else into storages
## with room (Storage.take_haul), else idle by the hall. A finished production building takes its crew from the helpers.
## CARPENTER: the carpenter craft - the only ones who build: they go to a
## unit lying at a site and hammer it in (Construction.take_build / built),
## else wait by their workshop (the home fire while it does not stand).
## The workshop is kept for a master without a workplace as soon as it is
## ordered, so they build it themselves.
## BOATWRIGHT / MASON / SMITH: the boatwright (boats at the boatyard), the
## mason (stone at the quarry) and the smith (tools at the forge) crafts.
## TRAINEE: a helper who took up a spearman queued at a training camp.
## SAWYER: saws the logs that reach a sawmill (LogDrive).
## BURNER: the charburner (coal at the clamp, _burn_task).
## ROPEMAKER: the ropemaker (rope of reed at the ropewalk, _rope_task).
## HEALER: the healer craft; treats the hurt lying in the healer's hut (healer_on); nobody there:
## out picking herbs for it, as the gatherers do.
## IDLER: a child, or someone too old to work: they eat, sleep and are about
## the fire, nothing more (Guests brings them; Worker.old: which).
enum Job { WOODCUTTER, FARMER, SAWYER, WATER, GATHERER, FISHER, REEDCUTTER, DIGGER, HELPER, TRAINEE, CARPENTER,
	BOATWRIGHT, MASON, SMITH, CAPTAIN, DRIVER, IDLER, BURNER, HEALER, ROPEMAKER }
## PUT: arrived with a load, bending down to set it on the ground (handed in
## at the bottom), then standing up again.
## (CRAFT: a woodcutter at the trestle, sawing their log: Worker.saws.)
## FELL: a helper chopping down a tree that stands where a site goes.
## TIMBER: the tree they felled is coming down; they watch, axe lowered.
## PICK: a woodcutter bending down for a log, coming up with it.
## LEARN: an apprentice beside their master at work, going through the same
## motions (nothing made).
## DOWN: fallen at 0 health, lying where they were until dawn. CARRIED: taken
## up, carried home (out of sight: on the lord's horse, on a helper's
## shoulders). FETCH / BRING: one from the home fire on their way to someone
## lying down / carrying them home. TO_STORY / STORY: sent by a level's
## story (story_send) and kept at it, a spade going, until let go.
enum St { HOME, TO_SOURCE, GATHER, TO_WORKSHOP, CRAFT, TO_DROP, WAIT, TO_HOME, PUT, FELL, TIMBER, PICK, LEARN,
	DOWN, CARRIED, FETCH, BRING, TO_STORY, STORY }
## A woodcutter's phase of the tree they work (Timber): felling it,
## cutting it into logs, carrying the logs off.
enum Step { FELL, CUT, CARRY, TRUNK }
## Seconds of the put-down: bending down, crouched (the load is handed in
## halfway), standing up again.
const PUT_DOWN := 0.45
const PUT_HOLD := 0.3
const PUT_UP := 0.35
## Carpenters work a unit in: crouched at it (the put-down row) the lower
## part of the row played over and over, a lift and a strike each (frames of
## ROW_PUT).
const HAMMER_STRIKES := 5
const HAMMER_STRIKE := 0.36
const HAMMER_FRAMES := [2, 1, 2, 3]
## Felling: seconds of chopping per tree, seconds between strikes, and how
## far from the trunk the helper stands (on the site's side - the tree
## falls away from it).
## (Doubled, the user, 2026-12-30: "increase tree fell duration"; a
## woodcutter's CHOP_TIME and a soldier's, SoldierBuilders.FELL_TIME, too.)
const FELL_TIME := 6.4
## A woodcutter chopping at a standing tree till it falls (s): always the whole
## of it, what their rounds take comes off cutting it up (_gather_time).
const CHOP_TIME := 8.0
## A helper cutting one unit of wood by hand (s; _cut_by_hand).
const HAND_CUT := 9.0
## Helpers with nothing to build or carry cut reed at the water's edge and dig
## mud out of river beds (the user, 2026-12-30: "make helpers collect reed as
## well, also mud should be fetched simply from river-beds by helpers. Make them
## more inefficient!"), where the camp and the pit cost planks (Buildings.planks):
## one unit a trip, this many seconds each (a reed cutter or digger: CARRY_LOAD
## at 5 s each), HAND_MOST of them at each good, while the store holds fewer
## than HAND_KEEP of it.
const HAND_GATHER := 14.0
const HAND_KEEP := 10
const HAND_MOST := 2
## How far (cells) from the nearest own building, and the tool drawn for each.
const HAND_REACH := 3.0
const HAND_TOOL := {"reed": "sickle", "mud": "spade"}
## The places for it are looked for again after this long (ms).
const HAND_MEMO := 30000
const FELL_REACH := 0.75
## Seconds the feller watches the tree come down (InstanceFader: it tips
## over and lies there).
const TIMBER_TIME := 1.5
## Woodcutters: seconds chopping a felled tree into logs, how far from a log
## they bend down for it, and how far from the camp (cell sizes) they go for
## a felled tree (farther than for a standing one - helpers fell them).
const CUT_TIME := 4.5
const PICK_REACH := 0.35
const TIMBER_REACH := 2.5
## How far from a mushroom the gatherer crouches.
const MUSHROOM_REACH := 0.3
## A story errand's tool (story_send: dirt on a fire).
const STORY_TOOL := "spade"

## Work animations: one 4-frame row per kind after the source rows, built
## from body frames with the tool drawn at the hand (facing right). Per
## frame: [source row, source frame, hand (x, y in SHEET's frame; the
## specialists' frames have theirs where these fall, SPECIALIST_SHEET), tool
## tip (from the hand), extra] - extra: "mushroom" / "dirt" / "fish" pixels.
const WORK := {
	"axe": [ # raised overhead, swung over, into the trunk, follow-through
		[2, 2, Vector2i(8, 0), Vector2i(0, -3), ""], [2, 1, Vector2i(8, 2), Vector2i(2, -2), ""],
		[2, 3, Vector2i(9, 3), Vector2i(3, 0), ""], [2, 0, Vector2i(8, 4), Vector2i(2, 2), ""]],
	"hoe": [ # lifted, swung forward, into the soil, pulled back
		[1, 0, Vector2i(8, 6), Vector2i(2, -3), ""], [1, 1, Vector2i(8, 7), Vector2i(3, -1), ""],
		[1, 2, Vector2i(8, 8), Vector2i(2, 0), ""], [1, 1, Vector2i(8, 7), Vector2i(3, 0), ""]],
	"pick": [ # reaching down to the mushroom, twisting it off, up to the basket
		[1, 1, Vector2i(8, 7), Vector2i.ZERO, ""], [1, 2, Vector2i(9, 7), Vector2i.ZERO, ""],
		[1, 2, Vector2i(9, 7), Vector2i.ZERO, "mushroom"], [1, 1, Vector2i(8, 6), Vector2i.ZERO, "mushroom"]],
	"rod": [ # waiting (the tip dips), the strike, the fish on the line
		[2, 0, Vector2i(8, 4), Vector2i(5, -5), ""], [2, 0, Vector2i(8, 4), Vector2i(5, -4), ""],
		[2, 1, Vector2i(8, 2), Vector2i(3, -6), ""], [2, 1, Vector2i(8, 2), Vector2i(3, -6), "fish"]],
	"sickle": [ # bent low: drawn back, the cut, through, back
		[1, 1, Vector2i(8, 7), Vector2i(0, -1), ""], [1, 2, Vector2i(8, 8), Vector2i(1, 0), ""],
		[1, 2, Vector2i(8, 8), Vector2i(2, 0), ""], [1, 1, Vector2i(8, 7), Vector2i(0, -1), ""]],
	"spade": [ # pushed into the ground, lifted with earth, tossed, back
		[2, 0, Vector2i(8, 4), Vector2i(0, 3), ""], [1, 2, Vector2i(8, 8), Vector2i(3, 0), "dirt"],
		[2, 1, Vector2i(8, 2), Vector2i(2, -2), ""], [2, 0, Vector2i(8, 4), Vector2i(2, 2), ""]],
	"spear": [ # drilling at a dummy: on guard, drawn back, the thrust, recovering
		[2, 0, Vector2i(8, 4), Vector2i(3, -1), ""], [2, 0, Vector2i(7, 4), Vector2i(3, -1), ""],
		[2, 3, Vector2i(9, 3), Vector2i(4, 0), ""], [2, 0, Vector2i(8, 4), Vector2i(3, -1), ""]],
	"bow": [ # drilling with the bow: held low, raised and nocked, drawn, loosed
		[2, 0, Vector2i(9, 5), Vector2i.ZERO, ""], [2, 3, Vector2i(10, 3), Vector2i.ZERO, "nock"],
		[2, 3, Vector2i(10, 3), Vector2i.ZERO, "full"], [2, 3, Vector2i(10, 3), Vector2i.ZERO, ""]],
	"trestle": [ # the woodcutter's: pushed through the log, drawn back
		[2, 3, Vector2i(9, 3), Vector2i(3, 1), ""], [2, 0, Vector2i(8, 4), Vector2i(3, 1), ""],
		[2, 0, Vector2i(7, 4), Vector2i(3, 1), ""], [2, 0, Vector2i(8, 4), Vector2i(3, 1), ""]],
	"carriage": [ # the sawyer's: the log on its carriage pushed on through the saw
		[2, 3, Vector2i(9, 3), Vector2i.ZERO, ""], [2, 0, Vector2i(8, 4), Vector2i.ZERO, ""],
		[2, 3, Vector2i(9, 3), Vector2i.ZERO, ""], [2, 0, Vector2i(8, 4), Vector2i.ZERO, ""]],
	"pickaxe": [ # the mason's: raised overhead, swung over, into the rock, pulled back
		[2, 2, Vector2i(8, 0), Vector2i(0, -3), ""], [2, 1, Vector2i(8, 2), Vector2i(2, -2), ""],
		[2, 3, Vector2i(9, 3), Vector2i(3, 1), ""], [2, 0, Vector2i(8, 4), Vector2i(2, 2), ""]],
	# At a bench or a boat (CraftSteps):
	# (Where each tip lands: CraftSteps.TOUCH - change both together.)
	"saw": [ # drawn back, pushed through, on, back
		[2, 0, Vector2i(8, 4), Vector2i(3, 0), ""], [2, 3, Vector2i(9, 3), Vector2i(4, 1), ""],
		[2, 3, Vector2i(9, 3), Vector2i(4, 1), ""], [2, 0, Vector2i(8, 4), Vector2i(4, 0), ""]],
	"shave": [ # the drawknife: reached out, set on, pulled in, up
		[2, 3, Vector2i(9, 3), Vector2i(1, 1), ""], [2, 3, Vector2i(9, 3), Vector2i(1, 1), ""],
		[2, 0, Vector2i(8, 4), Vector2i(1, 0), ""], [2, 0, Vector2i(8, 4), Vector2i(1, -1), ""]],
	"bmallet": [ # at bench height: raised, coming down, the knock, lifted
		[2, 1, Vector2i(8, 2), Vector2i(1, -3), ""], [2, 1, Vector2i(8, 2), Vector2i(3, -1), ""],
		[2, 3, Vector2i(9, 3), Vector2i(3, 1), ""], [2, 1, Vector2i(8, 2), Vector2i(2, -2), ""]],
	"btie": [ # at bench height: set on, round, hauled tight, let go
		[2, 3, Vector2i(9, 3), Vector2i(2, 1), ""], [2, 0, Vector2i(8, 4), Vector2i(3, 0), ""],
		[2, 1, Vector2i(8, 2), Vector2i(3, 2), ""], [2, 0, Vector2i(8, 4), Vector2i(3, 0), ""]],
	"mallet": [ # raised, coming down, the knock, lifted
		[2, 1, Vector2i(8, 2), Vector2i(1, -3), ""], [2, 0, Vector2i(8, 4), Vector2i(2, -2), ""],
		[1, 1, Vector2i(8, 6), Vector2i(3, 0), ""], [2, 0, Vector2i(8, 4), Vector2i(2, -2), ""]],
	"tie": [ # bent to the lashing, the cord round, hauled tight, let go
		[1, 2, Vector2i(9, 7), Vector2i(2, 1), ""], [1, 1, Vector2i(8, 6), Vector2i(3, 2), ""],
		[1, 0, Vector2i(8, 4), Vector2i(4, 4), ""], [1, 1, Vector2i(8, 6), Vector2i(3, 2), ""]],
	"brush": [ # dipped, up the side, over, down again
		[1, 1, Vector2i(8, 7), Vector2i(2, 1), ""], [2, 0, Vector2i(8, 4), Vector2i(3, 0), ""],
		[2, 1, Vector2i(8, 2), Vector2i(3, 0), ""], [2, 0, Vector2i(8, 4), Vector2i(3, 0), ""]],
	# In the other yards and at the source (CraftSteps.ROUNDS):
	"split": [ # an axe on what lies knee-high: raised, over, into it, freed
		[2, 2, Vector2i(8, 0), Vector2i(0, -3), ""], [2, 1, Vector2i(8, 2), Vector2i(2, -2), ""],
		[2, 0, Vector2i(8, 4), Vector2i(3, 1), ""], [2, 0, Vector2i(8, 4), Vector2i(2, -1), ""]],
	"chisel": [ # the chisel set, the mallet back, down on it, back
		[2, 1, Vector2i(8, 2), Vector2i(1, -3), ""], [2, 1, Vector2i(8, 2), Vector2i(3, -1), ""],
		[2, 3, Vector2i(9, 3), Vector2i(3, 1), ""], [2, 1, Vector2i(8, 2), Vector2i(2, -2), ""]],
	"stir": [ # a long spoon, round and round
		[2, 0, Vector2i(8, 4), Vector2i(2, 1), ""], [2, 0, Vector2i(8, 4), Vector2i(3, 1), ""],
		[2, 3, Vector2i(9, 3), Vector2i(2, 2), ""], [2, 3, Vector2i(9, 3), Vector2i(1, 2), ""]],
	"hang": [ # taken out, reached up with, tied on, the hand empty again
		[1, 1, Vector2i(8, 7), Vector2i.ZERO, "herb"], [2, 0, Vector2i(8, 4), Vector2i.ZERO, "herb"],
		[2, 1, Vector2i(8, 2), Vector2i(1, 0), "herb"], [2, 1, Vector2i(8, 2), Vector2i(1, 0), ""]],
	"fhang": [
		[1, 1, Vector2i(8, 7), Vector2i.ZERO, "onefish"], [2, 0, Vector2i(8, 4), Vector2i.ZERO, "onefish"],
		[2, 1, Vector2i(8, 2), Vector2i(1, 0), "onefish"], [2, 1, Vector2i(8, 2), Vector2i(1, 0), ""]],
	"knife": [ # set on, drawn along, through, back
		[2, 0, Vector2i(8, 4), Vector2i(1, 0), ""], [2, 0, Vector2i(8, 4), Vector2i(2, 0), ""],
		[2, 0, Vector2i(8, 4), Vector2i(2, 1), ""], [2, 0, Vector2i(8, 4), Vector2i(1, 1), ""]],
	"flail": [ # swung up, over, down flat on the sheaves, lifted
		[2, 2, Vector2i(8, 0), Vector2i(0, -4), ""], [2, 1, Vector2i(8, 2), Vector2i(3, -2), ""],
		[1, 1, Vector2i(8, 6), Vector2i(4, 2), ""], [2, 0, Vector2i(8, 4), Vector2i(3, -1), ""]],
	"rake": [ # reached out, down, drawn in, lifted
		[2, 0, Vector2i(8, 4), Vector2i(4, 2), ""], [1, 1, Vector2i(8, 7), Vector2i(4, 1), ""],
		[1, 0, Vector2i(8, 6), Vector2i(3, 2), ""], [2, 0, Vector2i(8, 4), Vector2i(3, 2), ""]],
	"pat": [ # turf on the spade, up, patted on, back
		[1, 2, Vector2i(8, 8), Vector2i(3, 0), "dirt"], [2, 0, Vector2i(8, 4), Vector2i(3, 0), "dirt"],
		[1, 0, Vector2i(8, 6), Vector2i(3, 0), ""], [2, 0, Vector2i(8, 4), Vector2i(3, 0), ""]],
	"lay": [ # a billet in both hands, down, laid, up without it
		[2, 0, Vector2i(8, 4), Vector2i(1, 0), "billet"], [1, 1, Vector2i(8, 6), Vector2i(1, 0), "billet"],
		[1, 2, Vector2i(9, 7), Vector2i(1, 0), "billet"], [1, 1, Vector2i(8, 6), Vector2i.ZERO, ""]],
	"dip": [ # the hot iron over the tub, in, held, out
		[2, 0, Vector2i(8, 4), Vector2i(2, 1), "hot"], [1, 1, Vector2i(8, 6), Vector2i(2, 0), "hot"],
		[1, 1, Vector2i(8, 6), Vector2i(2, 1), ""], [2, 0, Vector2i(8, 4), Vector2i(2, 1), ""]],
	"light": [ # a burning stick held to it
		[2, 0, Vector2i(8, 4), Vector2i(2, -1), "flame"], [1, 1, Vector2i(8, 6), Vector2i(2, 0), "flame"],
		[1, 1, Vector2i(8, 6), Vector2i(3, 0), "flame"], [1, 1, Vector2i(8, 6), Vector2i(2, 0), "flame"]],
	"bowl": [ # a bowl in both hands, held out, taken back
		[2, 0, Vector2i(8, 4), Vector2i(1, 0), "bowl"], [2, 0, Vector2i(8, 4), Vector2i(1, 0), "bowl"],
		[2, 3, Vector2i(9, 3), Vector2i(1, 0), "bowl"], [2, 3, Vector2i(9, 3), Vector2i(1, 0), "bowl"]],
	# The charburner's, in the yard (_burn_act):
	"heft": [ # down to the pile, billets taken, up with them
		[1, 1, Vector2i(8, 6), Vector2i.ZERO, ""], [1, 2, Vector2i(9, 7), Vector2i(1, 0), ""],
		[1, 2, Vector2i(9, 7), Vector2i(1, 0), "billet"], [2, 0, Vector2i(8, 4), Vector2i(1, 0), "billet"]],
	"prop": [ # a long one: held across, raised, leaned on the stack, let go
		[2, 0, Vector2i(8, 4), Vector2i.ZERO, "long0"], [2, 1, Vector2i(8, 2), Vector2i(0, 1), "long1"],
		[2, 3, Vector2i(9, 3), Vector2i.ZERO, "long2"], [2, 3, Vector2i(9, 3), Vector2i.ZERO, ""]],
	"clad": [ # turf on the spade, up, patted on high, back
		[1, 2, Vector2i(8, 8), Vector2i(3, 0), "dirt"], [2, 0, Vector2i(8, 4), Vector2i(3, -1), "dirt"],
		[2, 1, Vector2i(8, 2), Vector2i(3, -1), ""], [2, 0, Vector2i(8, 4), Vector2i(3, -1), ""]],
	"push": [ # both hands to it: leaning in, shoving, a step after it
		[1, 1, Vector2i(8, 6), Vector2i.ZERO, ""], [2, 3, Vector2i(9, 3), Vector2i.ZERO, ""],
		[2, 3, Vector2i(9, 3), Vector2i.ZERO, ""], [1, 1, Vector2i(8, 6), Vector2i.ZERO, ""]],
	"haul": [ # a rope: reached up for, gripped, hauled down, up it again
		[2, 1, Vector2i(8, 2), Vector2i.ZERO, ""], [2, 0, Vector2i(8, 4), Vector2i.ZERO, ""],
		[1, 1, Vector2i(8, 6), Vector2i.ZERO, ""], [2, 0, Vector2i(8, 4), Vector2i.ZERO, ""]],
}
const WORK_KINDS := ["axe", "hoe", "pick", "rod", "sickle", "spade", "spear", "pickaxe", "bow",
	"saw", "shave", "mallet", "tie", "brush", "push", "bmallet", "btie",
	"split", "chisel", "stir", "hang", "fhang", "knife", "flail", "rake", "pat", "lay", "dip", "light", "bowl",
	"heft", "prop", "clad", "trestle", "carriage", "haul"]
## Seconds per frame of each kind and the frame its strike lands on ("rod"
## is played by the bite instead, see _work_frame).
const WORK_TIMES := {
	"axe": [[0.3, 0.07, 0.24, 0.16], 2], "hoe": [[0.26, 0.1, 0.26, 0.18], 2],
	"pick": [[0.3, 0.32, 0.26, 0.3], 2], "rod": [[0.55, 0.55, 0.3, 0.5], 2],
	"sickle": [[0.24, 0.12, 0.18, 0.16], 1], "spade": [[0.3, 0.26, 0.22, 0.24], 2],
	"spear": [[0.32, 0.22, 0.2, 0.22], 2], "pickaxe": [[0.34, 0.08, 0.28, 0.2], 2],
	"bow": [[0.9, 0.35, 0.55, 0.4], 3],
	"saw": [[0.14, 0.12, 0.14, 0.12], 2], "shave": [[0.16, 0.14, 0.22, 0.14], 2],
	"mallet": [[0.2, 0.06, 0.16, 0.1], 2], "tie": [[0.26, 0.2, 0.34, 0.16], 2],
	"bmallet": [[0.2, 0.06, 0.16, 0.1], 2], "btie": [[0.26, 0.2, 0.34, 0.16], 2],
	"brush": [[0.2, 0.2, 0.24, 0.2], 2], "push": [[0.24, 0.3, 0.2, 0.24], 1],
	"split": [[0.3, 0.07, 0.24, 0.16], 2], "chisel": [[0.18, 0.06, 0.14, 0.1], 2], "stir": [[0.26, 0.26, 0.26, 0.26], 2],
	"hang": [[0.24, 0.18, 0.34, 0.14], 2], "fhang": [[0.24, 0.18, 0.34, 0.14], 2], "knife": [[0.16, 0.16, 0.22, 0.14], 2],
	"flail": [[0.3, 0.07, 0.22, 0.18], 2], "rake": [[0.2, 0.2, 0.3, 0.16], 1], "pat": [[0.3, 0.22, 0.24, 0.18], 2],
	"lay": [[0.24, 0.18, 0.26, 0.2], 2], "dip": [[0.24, 0.2, 0.5, 0.3], 2],
	"light": [[0.3, 0.24, 0.5, 0.24], 2], "bowl": [[0.4, 0.4, 0.6, 0.5], 2],
	"heft": [[0.16, 0.2, 0.22, 0.2], 2], "prop": [[0.22, 0.2, 0.22, 0.16], 2], "clad": [[0.26, 0.2, 0.24, 0.16], 2],
	"trestle": [[0.2, 0.1, 0.2, 0.1], 0], "carriage": [[0.5, 0.4, 0.5, 0.4], 0], "haul": [[0.26, 0.16, 0.4, 0.16], 2],
}
const JOB_WORK := {
	Job.WOODCUTTER: "axe", Job.FARMER: "hoe", Job.GATHERER: "pick", Job.FISHER: "rod",
	Job.REEDCUTTER: "sickle", Job.DIGGER: "spade", Job.HELPER: "axe", Job.TRAINEE: "spear",
	Job.MASON: "pickaxe", Job.SMITH: "pickaxe", Job.BURNER: "spade",
	Job.HEALER: "pick",
}
## Jobs whose strokes wear tools out (ToolWear; which strokes: _tool_work),
## and what the worker calls the tool worn out (_tool_note). Not the smith:
## their own hammer and tongs (they make the others).
const TOOL_JOBS := {
	Job.WOODCUTTER: "axe", Job.FARMER: "hoe", Job.REEDCUTTER: "sickle", Job.DIGGER: "spade",
	Job.MASON: "pick", Job.CARPENTER: "hammer", Job.BOATWRIGHT: "hammer", Job.HELPER: "axe",
	Job.SAWYER: "carriage",
}
## The last seconds of a fisher's wait: the bite, struck (frame 2) and
## landed (frame 3, the float gone).
const ROD_CATCH := 0.8
const TOOL_WOOD := Color(0.56, 0.39, 0.2)
const TOOL_METAL := Color(0.78, 0.8, 0.84)
const TOOL_ROD := Color(0.7, 0.56, 0.32)
## The mushroom's cap (sprites/mushroom.png).
const MUSHROOM_CAP := Color8(0xd9, 0xa0, 0x66)
const FISH := Color(0.64, 0.74, 0.82)
## The bits a strike throws.
const BIT_CHIPS := Color(0.86, 0.72, 0.48)
const BIT_DIRT := Color(0.36, 0.26, 0.16)
const BIT_REED := Color(0.7, 0.72, 0.36)
const BIT_HERB := Color(0.46, 0.62, 0.34)
const BIT_SPLASH := Color(0.82, 0.9, 0.96)
const BIT_STONE := Color("bebab2") # (icon_stone's)
## Bog ore off a digger's spade (rust-red), peat off a digger's or a smith's.
const BIT_ORE := Color(0.62, 0.32, 0.16)
const BIT_PEAT := Color(0.16, 0.14, 0.13)
const CORD := Color(0.8, 0.7, 0.46)
const PITCH := Color(0.17, 0.13, 0.12)

const CraftSteps := preload("res://scripts/core/village/craft_steps.gd")
## A piece worked at in steps (CraftSteps) as it is seen: on the bench, on the
## stocks.
var _pieces: CraftSteps

## Building id -> [job, workers]: a crew per placed building (huts: none).
## A craft's building (Buildings.craft_of) is no Folk crew's: its one
## worker is the master in its seat (and an apprentice beside them, see
## seat_info) - nobody is hired for it from the helpers. A farm's crew is
## one farmer per field instead (_crew_size).
const STAFF := {
	"woodcamp": [Job.WOODCUTTER, 1], "farm": [Job.FARMER, 2],
	"gatherers": [Job.GATHERER, 2], "fishers": [Job.FISHER, 2],
	"reedcamp": [Job.REEDCUTTER, 1], "digpit": [Job.DIGGER, 2],
	"sawmill": [Job.SAWYER, 1], "well": [Job.WATER, 1],
	"carpenter": [Job.CARPENTER, 1], "boatyard": [Job.BOATWRIGHT, 1], "quarry": [Job.MASON, 1],
	"forge": [Job.SMITH, 1], "charcoal": [Job.BURNER, 1], "ox_station": [Job.DRIVER, 1],
	"healer": [Job.HEALER, 1], "ropewalk": [Job.ROPEMAKER, 1],
}
## Each craft's job (Buildings.CRAFTS id -> Job).
const CRAFT_JOBS := {"carpenter": Job.CARPENTER, "boatwright": Job.BOATWRIGHT, "mason": Job.MASON,
	"smith": Job.SMITH, "charburner": Job.BURNER, "healer": Job.HEALER, "ropemaker": Job.ROPEMAKER}
## Forage around a gatherers' hut at `at` (the user, 2026-12-21: shown as
## it is placed and on its panel, every map): mushrooms within the
## gatherers' middle reach (cell sizes) - FORAGE_WOODS or more: full loads;
## FORAGE_SOME: a few; none: they forage the open ground, one find a trip.
const FORAGE_REACH := 1.6
## What a gatherers' hut gathers (the lord's pick in its panel, set_forage;
## the user, 2026-12-29; only on maps with LandSettings.wild_finds): as
## YIELD's, and the kind of prop picked (Vegetation.find). Herbs grow back,
## loose stones don't. None in reach: they pick mushrooms meanwhile.
const FORAGES := {
	"food": ["mushrooms", "food", 1, "hall", 6.0],
	"herbs": ["herbs", "herbs", 1, "hall", 7.0],
	"stone": ["stone", "stone", 2, "hall", 9.0], # (two a stone: they are few)
}
const FORAGE_KIND := {"food": "mushroom", "herbs": "herb", "stone": "stone"}
## How far they go for it (cell sizes).
const FORAGE_FAR := 2.5
## A healer's hut (the user, 2026-12-29: "I would add a special hut for that!")
## with its healer and herbs in the store: the hurt rest there instead of at
## home, SICKBEDS at a time, and heal HERB_PACE times as fast while the healer is
## at it (the user, the same day: "They run back, work at the bed, and healing
## only counts while they're there", "they walk out to tend villagers and
## soldiers lying hurt outside": _treat_task); one herb is used up per
## HERB_HEALS more health. With HERB_STORE of them the healer stops picking
## more. (Measured in
## the Sandbox: 5 s for 8 wood gained nothing over not sawing.)
const SICKBEDS := 3
const HERB_STORE := 20
## By day the healer goes out to the hurt within TREAT_FAR of the hut, no foe
## within TREAT_FOES of them; soldiers from below TREAT_HURT of their health, till
## they are whole. A bout beside someone: TREAT_BOUT s, no farther than TREAT_BY.
const TREAT_FAR := 32.0
const TREAT_FOES := 11.0
const TREAT_HURT := 0.8
const TREAT_BOUT := 2.6
const TREAT_BY := 1.5
const HERB_PACE := 2.0
const HERB_HEALS := 5.0
const FORAGE_WOODS := 8
const FORAGE_SOME := 2


## Gathering jobs: [carried icon, resource, amount, delivered to] - "camp" is
## the worker's own building, "hall" the clan hall - and seconds at the source.
## Food and reed come one a trip (some 3-5 trips a day): a food worker feeds
## three or four (FOOD_PER_DAY), a reedcutter keeps up with what gets built.
## Wood five, a log (was three; the user, 2026-12-22: "increase wood
## production") - some 7-10 logs a day while the trees stand near; it thins
## out on its own as the woodcutter has to go further for them.
const YIELD := {
	Job.WOODCUTTER: ["wood", "wood", 5, "camp", 5.5],
	Job.FARMER: ["grain", "food", 1, "hall", 5.0],
	Job.GATHERER: ["mushrooms", "food", 1, "hall", 6.0],
	Job.FISHER: ["fish", "food", 1, "hall", 7.0],
	Job.REEDCUTTER: ["reed", "reed", 1, "camp", 5.0],
	Job.DIGGER: ["mud", "mud", 1, "hall", 5.0],
	Job.WATER: ["water", "water", 1, "hall", 3.0],
	Job.MASON: ["stone", "stone", 1, "camp", 6.5],
	Job.SAWYER: ["planks", "planks", MILL_PLANKS, "camp", MILL_TIME], # (its own round: _mill_task)
	Job.BURNER: ["coal", "coal", CLAMP_COAL, "camp", CLAMP_ROUND], # (its own round: _burn_task)
	Job.HEALER: ["herbs", "herbs", 1, "hall", 7.0],
	Job.ROPEMAKER: ["rope", "rope", ROPE_MAKES, "camp", 5.0], # (its own round: _rope_task)
}
## Whoever makes a good carries CARRY_LOAD of it a trip (the user,
## 2026-12-15): the producers gather on at the source until they hold that
## many (held, _gather_more), then carry them off together - a woodcutter's
## log is that much wood; the smith brings that many tools to the store at
## once (_tool_done), sooner while the store runs low.
const CARRY_LOAD := 3
## What a bog pit's diggers dig (the lord's pick in its panel, set_dig; a
## pit digs mud until told otherwise): as YIELD's. Bog ore is harder going.
const DIGS := {
	"mud": ["mud", "mud", 1, "hall", 5.0],
	"ore": ["ore", "ore", 1, "hall", 7.0],
	Economy.PEAT: ["turf", "turf", 1, "hall", 5.0],
}
## Peat comes along with whatever a bog pit digs (the user, 2026-12-25:
## "Torf sollte ein Teilprodukt der selben Grube sein"): one load in so many
## is peat. Never the lord's pick (set_dig).
const PEAT_EVERY := 3
## Farms grow (Village fields): a farm ploughs its first field next to it
## at once, then a new one after every FIELD_HARVESTS harvests, up to
## Village.FIELDS_MAX. A field takes FIELD_WORK turns of ploughing (no crop
## from them). Each field has one farmer, the one being ploughed too - never
## more farmers than fields (_crew_size, _fit_crew).
const FIELD_HARVESTS := 8
const FIELD_WORK := 5
## Fresh soil: a field's first FRESH_HARVESTS harvests each bring
## FRESH_BONUS more (a farm pays off early, and each new field again).
const FRESH_HARVESTS := 12
const FRESH_BONUS := 1
## Fences round the ripe fields (Village.fences): a farmer walks along the
## field's edge, FENCE_STAND (m) in from the fence line, at FENCE_PACE of
## their walking speed, and the fence goes up beside them as they go - a
## whole run of it (Village.fence_run) in one walk, without a stop. One of a
## farm's crew at it at a time: taken up at a turn now and then
## (FENCE_TAKE), kept on at a while (FENCE_ON) - the fields come first.
const FENCE_STAND := 0.45
const FENCE_PACE := 0.55
## (A carpenter walks a palisade's line at the same pace, a knock of the
## hammer every WALL_KNOCK stakes.)
const WALL_KNOCK := 3
## A mason lays a stone wall slower than a carpenter sets stakes (share).
const STONE_PACE := 0.5
const FENCE_TAKE := 0.4
const FENCE_ON := 0.8
## (A town house: nine, the user, 2026-12-27; specialists first, _claim_houses.)
## Housing: only huts, town houses and the clan hall provide beds; workplaces house nobody.
## One without a bed (the beds all taken) never squeezes in anywhere: they
## spend the night out by the central fire (_fire_spot), lying down to sleep
## there (_asleep, torch out) - warm, but out where the monsters are, and
## they heal no faster there. The hall has beds for a few only, so the first
## hut is needed (the user, 2026-12-27; it was 8, all of Chapter I's people).
const BEDS := {"hut": 6, "town_house": 9, "clan_hall": 4}
## Around the fire, on its open side among the benches (cell sizes from it,
## and how far either way of the open direction, radians).
const FIRE_SIT := 0.24
const FIRE_SIT_SPREAD := 1.6
## Seconds at their spot by the fire before they lie down to sleep (_asleep),
## plus up to DOZE_SPREAD of their own (not all at once).
const DOZE_AFTER := 2.0
const DOZE_SPREAD := 4.0
## Boats (built by the boatwright at the boatyard, queued in its panel, a
## kind each): what one takes, fetched unit by unit from the stock, and the
## seconds of hammering at the yard - per kind in Boats.SPECS. The default
## kind (an order without one) and what a boat trip brings back (on top of a
## load from the bank: fish from the open lake, reed from the beds).
const BOAT_KIND := &"small"
const BOAT_COST := {"wood": 2, "reed": 5}
## Boat trips: the kind a job takes out (fishers and reedcutters alike a
## small boat, any free one - a shared pool), how far from its landing a worker goes to take one, seconds at
## work out there, units brought back.
const TRIP_KIND := {Job.FISHER: &"small", Job.REEDCUTTER: &"small"}
const TRIP_REACH := 40.0
const TRIP_SECS := {Job.FISHER: 14.0, Job.REEDCUTTER: 10.0}
const TRIP_HAUL := {Job.FISHER: 9, Job.REEDCUTTER: 6}
## With a net aboard (nets in play: every small boat has one).
const NET_HAUL := 18
## Spearmen (trained at a training camp, queued in its panel): the wood for
## a recruit's spear (fetched in one trip), seconds of drilling at a dummy,
## and how many recruits drill at one camp at a time. Recruits stand this
## far beside their dummy (model units, outside of it).
const SPEAR_COST := {"wood": 2}
const TRAIN_TIME := 30.0
const TRAINEES := 2
const DRILL_REACH := 0.2
## Archers (the same camp, its own queue): a bow from the stock each, drilled
## for as long, shooting at a dummy from this far in front of it, off to
## its outer side (model units; clear of the spearmen's drill). Up to
## TRAINEES of them beside as many spear recruits.
const ARCHER_COST := {"bows": 1}
## Shield-bearers (its own queue too): a shield from the stock each (the sword
## comes with it), drilled by any spearman, on the dummy's inner side.
const SHIELD_COST := {"shields": 1}
## Axemen: a battle-axe from the stock each (the smith's: FORGE_GOODS).
const AXE_COST := {"battle_axes": 1}
## What a camp trains, by arm: the kit's cost, the train_orders keys (queued,
## trained).
const KITS := {
	"spear": [SPEAR_COST, "queued", "trained", "Spears"],
	"shield": [SHIELD_COST, "shields", "shields_trained", "Shield-bearers"],
	"axe": [AXE_COST, "axes", "axes_trained", "Axemen"],
	"bow": [ARCHER_COST, "archers", "archers_trained", "Archers"],
}
const SHOOT_FRONT := 1.15
const SHOOT_SIDE := 0.5
## Arms: a carpenter's workshop the lord switched over to one of them
## (set_bench) makes those instead of building, until switched back: the
## wood one takes, the seconds of work and what one is called.
const BENCH := {
	"bows": {"wood": 3, "work": 14.0, "one": "a bow"},
	"shields": {"wood": 4, "work": 18.0, "one": "a shield"},
	# (A battering ram, Rams: one, laid down by the workshop - then back to
	# what they made before. Never in store.)
	"rams": {"wood": 8, "work": 40.0, "one": "a battering ram", "single": true},
	# (A trebuchet, Trebuchets: likewise, but only in a weapon workshop. Of
	# planks and iron, the user, 2026-12-30; rope from a ropemaker, 2026-12-31.)
	"trebuchets": {"planks": 16, "ore": 4, "rope": 3, "work": 330.0, "one": "a trebuchet", "single": true, "upgraded": true},
}
## With no other carpenter free to build, the one making arms builds in
## between: after each bow or shield up to so many units at the sites (the
## user, 2026-12-22: "making shields and bows should not fully stop all
## building").
const BENCH_BUILDS := 4
## What a BENCH good is made of (bench_cost), and how much of it the
## carpenter fetches at once.
const BENCH_STUFF: Array[String] = ["wood", "planks", "ore", "rope"]
const BENCH_LOAD := 8
## Upkeep per person (villager or spearman) and in-game day: food, eaten
## all day long; wood for the torches, burnt at this rate while they burn
## (night > TORCH_ON) - over a day that is TORCH_WOOD_PER_DAY x the share of
## the day they burn (_upkeep). Food halved, eating and making alike (the
## user, 2026-12-21, every map: "food loss is too strong"; FOOD_YIELD).
const FOOD_PER_DAY := 0.5
## Of what a farmer, gatherer or fisher hands in, this share reaches the
## stock (the rest of a whole one waits in _food_frac for the next load).
## Raised from half to three quarters, eating staying at half (the user,
## 2026-12-21, every map: the hill's store ran empty by day 6).
const FOOD_YIELD := 0.75
const TORCH_WOOD_PER_DAY := 1.0
const UPKEEP_USES := {"food": "Meals", "wood": "Torches", "herbs": "Healing"}
## Builds first (the user, 2026-12-15): the wood the building sites still
## need from the stock is never burned (spare_wood). The torches and the big
## fire (burn_fuel, Hearth) burn only what is left over: short, the torches
## go out first - with TORCH_KEEP spare or fewer, lit again at TORCH_KEEP +
## TORCH_RELIGHT (torches_lit) - and the fire burns the last of it, then
## sinks to embers.
const TORCH_KEEP := 3
const TORCH_RELIGHT := 2
## Hunger (the user, 2026-12-15: "hunger hurts"): food due and none left,
## everyone out and about loses this much health an in-game day (a full one
## falls after about a day and a half, and dies if nobody carries them home
## by the morning), and nobody heals; a spearman too, but only down to
## Spearmen.HUNGER_FLOOR (weak, never starved to death: Harl and Odo are
## spearmen). Food again: it stops.
const HUNGER_PER_DAY := 7.0
## The starting clan (start_crafts' specialists among them).
const STARTING_VILLAGERS := 4
## Work hours (time of day): out in the morning, home at dusk.
const WORK_START := 0.27
const WORK_END := 0.74
## When work ends on this map (a map may end it earlier: Splintered Bog, its
## beasts out at dusk).
var work_end := WORK_END
## Or each one's own end (worker -> time of day), if a map gives one: they
## stop at their own moment, not all at once (Splintered Bog).
var work_end_of: Callable
## They are up this much later this morning (share of a day; Guests: up too long
## with a singer).
var late_start := 0.0
## Newcomers, drawn by the free beds: each free bed adds this much to the
## daily rate (4 free beds: one newcomer a day); they come during work hours,
## out of a couple's house (or their new home while there is no couple).
const ARRIVALS_PER_BED := 0.25
## Faster while the settlement can feed and house them (the user, 2026-12-23): a
## free bed, and food in the stock for WELL_FED days of everyone's meals, the next
## one's too. Then so many a day come for each villager there is: slow at first,
## quicker as the village grows, whatever the beds (the user, 2026-12-30: it filled
## "too fast, especially in the beginning"); at least one, at most ARRIVALS_MOST.
const ARRIVALS_WELL := 0.2
const ARRIVALS_MOST := 8.0
const WELL_FED := 3.0
## Love: two villagers meet when they come within MEET_RADIUS of each other
## outdoors - again only after parting (beyond MEET_APART, or one going in).
const MEET_RADIUS := 1.2
const MEET_APART := 2.0
## Game seconds between checks for meetings.
const MEET_CHECK := 0.25
## Two single villagers fall in love once they have met this often, if each
## has met the other more than anyone else still single.
const LOVE_MEETINGS := 30
## Past this many meetings, hearts show every time two singles (or a couple)
## meet - a crush growing, love kept up.
const HEART_MEETINGS := 15
## The heart animation over a villager's head (drawn on heart_layer).
const HEART := preload("res://sprites/icons/icon_hearts_animation_spritesheet.png")
## Its frames (11 px each): grows, holds full, bursts into small hearts
## drifting up; seconds per frame.
const HEART_FRAMES := [0.08, 0.08, 0.6, 0.1, 0.1, 0.12, 0.12, 0.12]
const HEART_W := 11

## Professions: a master teaching an apprentice works at this share of
## their speed; an apprentice standing in (past half their teach_days, no
## master) at this one.
const TEACH_SPEED := 0.75
const STAND_IN_SPEED := 0.5
## How fast an apprentice learns whose master is gone before halfway, and how
## near the workplace they practise (_practise).
const ALONE_SPEED := 0.5
const PRACTISE_REACH := 2.0
## Every carpenter (master or apprentice) works this many times as fast:
## building, mending, fences, arms - the put-down at a site too, crouch
## and all (_put_pace), and along a wall; walking to and from the work stays
## as it is (the user, 2026-12-21: "make all carpenters work 2x as fast").
const CARPENTER_SPEED := 2.0
## An apprentice keeps within this far of their master (else walks over),
## standing this far to their side.
const LEARN_REACH := 1.3
const LEARN_SIDE := 0.55
## SPECIALIST_SHEET's tunic colour, the lord's magenta (its shadows a darker
## one): every pixel of that hue (_is_tunic_key) is tunic, dressed in
## another colour at its light relative to this one.
const TUNIC_KEY := Color8(184, 41, 109)
## The lord's faction colour: his clan wears his magenta - the specialists
## of every craft and the spearmen. It is the sheets' own key, so the clan's
## sheets are worn as drawn (other factions: another colour, dressed).
const CLAN_TUNIC := TUNIC_KEY
## Undyed cloth, worn by specialists not (yet) of the clan: the hamlet's
## recruit (HamletFolk). They take CLAN_TUNIC when they join at the fire.
const OUTSIDER_TUNIC := Color("8a7e68")
## The specialists' and spearmen's sprites are tinted this (Sprite3D
## modulate). Unit sprites (sprite_lit.gdshader: lit as if facing up, the
## light wrapped half way round) take the full sun and the ambient on top -
## some 3.5 times their sheet's colour in linear light - and AgX squeezes
## everything over mid-gray toward a pale cream, so their tunics came out
## pastel and their skin white. This lets about 70 % of that light in, which
## puts the lord's colours (SPECIALIST_SHEET, the spearmen's sheet) near
## their sheet's by day and keeps them readable by the fire and torches at
## night. Folk's sheet was drawn for the full light and stays white.
const SPEC_LIGHT := Color(0.85, 0.85, 0.85)
## Seconds a newcomer's news (a new master, a new captain) shows in their
## story.
const NEWS_TIME := 45.0
## What each craft's workplace is called in the stories.
const CRAFT_PLACES := {"carpenter": "workshop", "boatwright": "boatyard", "mason": "quarry", "smith": "forge", "charburner": "coal clamp",
	"healer": "healer's hut", "ropemaker": "ropewalk"}

## Walking speed on open ground (m/s; the ground's: VegetationMasks.walk_factor),
## and their walk's frames per meter of it.
@export var speed: float = 1.7
const WALK_FRAMES := 6.15
## The specialists of the starting clan (Buildings.CRAFTS ids, one master
## each), counted in STARTING_VILLAGERS. A level may set it before the
## villagers are built (build); Chapter I's story may start without one.
var start_crafts: Array[String] = ["carpenter"]
## How many start here, and where they stand when they do (by day; empty: at
## their work) - a place that joins (Land.join_place).
var start_people := STARTING_VILLAGERS
var start_spots := PackedVector2Array()
## Those with a bed wait (idle, in the evening) by it, not by the fire: where
## the fire burns away from the town (Splintered Bog: the circle's is the
## Watchtower's; the user, 2026-12-21: bed owners on the hill skip the sit).
var wait_by_bed := false
## Those without a bed sleep here instead of by the fire (a tent each;
## empty: by the fire), and `crowded`: more start than there are beds.
var sleep_spots := PackedVector2Array()
var crowded := false
## Kept indoors by a story (keep_in): nobody sees them, they do and eat nothing.
var kept_in := false
## The settlement whose people these are (build); the home village's alone
## answer the console's craft commands.
var town: Settlement
var dev_commands := true
## Set every frame from the day / night cycle.
var time_of_day := 0.4
## Firelight / night amount (0..1): torches burn above TORCH_ON.
var night := 0.0
const TORCH_ON := 0.25
const TORCH_RADIUS := 4.5
## Health: monster stings take it (hurt), it comes back slowly - faster while
## resting at home; at 0 the villager dies (`spared`: falls, see the top). A bar over
## the head shows it while they are hurt.
const MAX_HEALTH := 10.0
const REGEN := 0.02
const REGEN_HOME := 0.25
## Carried home, the fallen rest until this share of their health is back
## (from nothing in bed: 24 s), then go back to work; laid by the home fire
## (no bed, no clan hall) they mend at FIRE_REST of REGEN_HOME.
const RECOVER := 0.6
const FIRE_REST := 0.5
## Running from an attack (share of their walk; as Splintered Bog's hurt do).
const FLEE_PACE := 2.1
## At night one sleeping by the home fire wakes and fetches the fallen lying
## within this many cell sizes of it: its light (one ring of cells) and the
## near dark past it, among the huts.
const RESCUE_REACH := 2.5
## The lord takes someone up from this near (map units; he rides up to
## LORD_STAND beside them) and sets them down this near where they rest.
const LORD_REACH := 1.6
const LORD_STAND := 0.9
## In a village this near its fire or middle, or one of its buildings (m).
const VILLAGE_NEAR := 10.0
const HOUSE_NEAR := 4.0
## The load a helper carries someone home as: the fallen lying across the
## head and shoulders (the down frame stamped on, as the goods' icons).
const PERSON := "person"
## The walk frame turned on its side for the fallen (legs stretched out),
## and for a sleeper whose body has no sleep_art (legs together; drawn in
## the fallen's row, frame 1).
const LIE_FRAME := 1
const SLEEP_FRAME := 0
## Health bar art: inner width (one pixel per step) and height with the rim.
const BAR_W := 10
const BAR_H := 4

var gen: LandGenerator
var village: Village
var economy: Economy
## Construction sites the helpers work on (set by Land).
var construction: Construction:
	set(c):
		construction = c
		if c and not c.site_started.is_connected(_on_site_started):
			c.site_started.connect(_on_site_started)
			c.site_cancelled.connect(_on_site_cancelled)
## Buildings whose crew is hired (Folk crews; craft buildings once they stand).
var _staffed := {}
## Workplaces the lord stopped (set_stopped): no crew - theirs went back to
## helping. PlacedBuilding -> the crew's work spots, kept for the restart.
var stopped := {}
## Workplaces and homes beasts have badly damaged (set_broken): nobody works
## or sleeps there until they are mended. PlacedBuilding -> its crew's work
## spots, as above.
var broken := {}
## Craft buildings ordered and not standing yet (sites): a master without a
## workplace is kept for each (_assign_masters).
var _craft_sites: Array[PlacedBuilding] = []
## Craft buildings an apprentice was asked for and no helper took yet
## (PlacedBuilding -> true).
var _apprentice_wanted := {}
## Where the building materials are (storages, loose piles; set by Main).
var storage: Storage:
	set(s):
		storage = s
		tools.storage = s
## The village's tools: work wears them out (ToolWear; a story reads its
## count and signals).
var tools := ToolWear.new()
## Work targets (set by Main): Callable(kind "tree" / "mushroom", center,
## radius) -> Array of map positions (Land.find_props), Callable(tree,
## from) felling a tree away from `from` (Land.fell_tree_at) and
## Callable(pos) picking the mushroom there (Land.pick_mushroom_at).
var prop_finder: Callable
## Callable(pos) -> bool: within YARD_FROM_NEST of a living monster nest.
var by_nest: Callable
const YARD_FROM_NEST := 12.0
var tree_feller: Callable
var mushroom_picker: Callable
## Felled trees lying, their logs (set by Main: Land.timber).
var timber: Timber
## Where the hearts are drawn (set by Main): a 2D layer over the low-res image
## (PixelView.add_overlay) and the camera rendering that image. Drawn there,
## not in 3D, they keep the art's colors - the tonemapper mutes the world's.
var heart_layer: Node2D
var heart_camera: Camera3D
## Trees and mushrooms someone is working at (_prop_key -> true).
var _claims := {}
var _workers: Array[Worker] = []
## Boat orders per boatyard: PlacedBuilding -> {queued, kinds (the kind of
## each queued boat, front first: Boats.KINDS), built, need (units of the
## front one still to fetch, not yet taken by anyone), got (resource ->
## units at the yard), delivered}.
var boat_orders: Dictionary = {}
## The finished boats on the water (moored by their yards, out on trips).
var boats: Boats
## The ox carriers' carts (OxCarts; null: none on this map).
var carts: Node3D
## Those queued and trained per training camp: PlacedBuilding -> the KITS'
## keys.
var train_orders: Dictionary = {}
## Each forge's work (_forge): PlacedBuilding -> {ore, wood: the materials
## brought in for the next tool, work: seconds struck at it, made: tools
## made there}.
var forges: Dictionary = {}
## Each charburner's yard as it stands (_clamp): PlacedBuilding -> CharcoalYard.
var clamps: Dictionary = {}
## Each ropewalk's batch (_ropewalk): PlacedBuilding -> {reed: brought in,
## work: seconds into the rope under way (RopeWalks.STEPS; 0: none), made};
## what shows of them.
var ropewalks: Dictionary = {}
var _rope_lines: RopeWalks
## What each bog pit digs (PlacedBuilding -> a DIGS key; unset: mud).
var digs: Dictionary = {}
## What each gatherers' hut gathers (PlacedBuilding -> a FORAGES key; unset:
## food), and the health the herbs gave since the last one used up (/ HERB_HEALS).
var forages: Dictionary = {}
var _herbs_due := 0.0
var _heal_look := 0.0
## Loads begun at each bog pit (PlacedBuilding -> int): which are peat.
var pit_loads: Dictionary = {}
## Carpenters' workshops switched over to arms once (_bench): PlacedBuilding
## -> {makes: the BENCH good asked for ("": building), item: the one in hand
## or lying ready, got: good -> units brought in and not used up (a finished one
## takes its share), work: seconds at it, ready: made and not
## in store yet, made}.
var benches: Dictionary = {}
## The forges' fires (ForgeFire: the coals' glow, sparks off the anvil,
## smoke): PlacedBuilding -> ForgeFire, lit as each stands (_light_forge).
var _forge_fires: Dictionary = {}
## Beds nobody sleeps in yet (door positions).
var _free_beds: Array = []
## The soldiers the village feeds (house_guard). They are not in its
## population and take no bed (the user, 2026-12-23): they stand guard.
var _guards: Array[Spearmen.Spearman] = []
## Jobs of new buildings nobody took yet ([job, door, spots] per worker):
## the next helper with free hands takes one (_take_place), and newcomers
## fill them before becoming helpers.
var _open_jobs: Array = []
## In-game days counted toward the next newcomer.
var _arrival := 0.0
## Newcomers move in (_arrivals): a story may keep them away (Chapter I).
var arrivals := true
## Free beds kept for people a story brings (Chapter I: the smiths' folk
## fetched from the reed hamlet): newcomers (_arrivals) come only for the
## free beds beyond these.
var beds_kept := 0
## People never taken as an apprentice or a spearman recruit (their names:
## a story's own, the keeper of its village).
var never_learn := PackedStringArray()
## Names a story keeps for its own people (Chapter I: the smiths' folk, who
## join later): never given to a newcomer (_new_name).
var kept_names := PackedStringArray()
## A story's own people here, by name: they never die (hurt, _go_hungry).
var spared := PackedStringArray()
## The bodies' built sheets (_make_sheets): Folk's, and the specialists' per
## craft (craft -> Look; worn through _craft_sheets).
var _folk: Look
var _craft_looks: Dictionary = {}
## Folk's sheets: carried item ("" = none; "+t": with the torch) ->
## Texture2D, and their images (_folk's).
var _sheets: Dictionary = {}
var _sheet_imgs: Dictionary = {}
## The specialists' sheets dressed in another tunic than the clan's
## ("craft:tunic" -> {key -> Texture2D}, _craft_sheets), and the sheets of
## one carrying a fallen specialist (_person_sheet: "carrier>fallen"
## crafts, "+t" -> Texture2D).
var _tinted: Dictionary = {}
var _carrying: Dictionary = {}
## Rows in the built sheets (1 if the source sheet has no put-down row yet)
## and the height of one frame (source frame plus headroom for the icons).
var _rows := 1
var _frame_h := SRC_H
var _fields: PackedVector2Array
## Every crew's gathering spots (the walk grid must cover them).
var _work_spots: PackedVector2Array
var _doors: Dictionary = {} # building id -> door (first building of that type)
var _rng := RandomNumberGenerator.new()
var _paths := WalkPaths.new()
## The whole map's walk grid (the lord's, Land.player_paths) for a way with
## an end out past their own (round their buildings): set once they have
## work far out (ForwardFires: a fire in the wild). Unset: their own only.
var far_paths: WalkPaths
var _overlay: VegetationMasks
var _bounds := Rect2()
## First work row in the built sheets (WORK_KINDS follow in order), and the
## fishing rod's tip per frame of its row (texel in the frame, unflipped).
var _work_row0 := -1
var _rod_tips: Array[Vector2i] = []
## The fallen's row in the built sheets (the last; frame 0 lying, _lay_figure).
var _down_row := -1
## Lying figures for the lord to carry, cut from a sheet (sheet texture ->
## ImageTexture; _lying_texture).
var _lying_cache := {}
## The lord's errand (carry_home): the lord, the fallen he rides to and
## carries home (null: none), whether he has them up, where he takes them,
## and his walk orders as of our own last one (another count: he was sent
## elsewhere).
var _lord: PlayerRider
var _lord_ward: Worker
var _lord_has := false
var _lord_towns: Array[Settlement] = []
var _lord_in: Settlement # (the village he is in with them)
var _lord_orders := 0


## One body's built sheets (_make_look): Folk's from SHEET, a craft's
## specialists' from CRAFT_SHEET (or SPECIALIST_SHEET). All share the layout
## (_rows, _frame_h, _work_row0, _down_row).
class Look:
	## The source sheet's frame size, and where a source frame goes in a
	## built frame (standing on its floor, centered across).
	var cell := Vector2i(SRC_W, SRC_H)
	var at := Vector2i.ZERO
	## Rows under the top of the figure where the arms are looked for (0:
	## anywhere; _arms), and how far behind their middle the torch is held.
	var arm_rows := 0
	var back := 2
	## The sheets' images per carried item (keys as Villagers._sheets;
	## outlined) and the same as textures.
	var imgs := {}
	var sheets := {}
	## The sheet before any load, torch or outline, and the same without the
	## work rows' tools (where the head is looked for: _head) - and that
	## again bare-headed (where the arms are: _arms; `body` if no hat).
	var base: Image
	var body: Image
	var bare: Image
	## The tunic's pixels in the sheets (pixel index; the same in every
	## sheet) and their light relative to TUNIC_KEY; none on Folk.
	var tunic_px := PackedInt32Array()
	var tunic_luma := PackedFloat32Array()
	## Per sheet frame: where the torch stick starts (the arms, in the
	## sheet) and its tip (texel in the frame, unflipped).
	var arms: Array[Vector2i] = []
	var tips: Array[Vector2i] = []
	## The fallen's figure (the down row's, cropped; carried on others'
	## heads: PERSON) and its height in pixels.
	var lie_img: Image
	var lie_h := 6


class Worker:
	var sprite: Sprite3D
	var job: int
	var home := Vector2.ZERO
	var work := Vector2.ZERO
	## The building they work for (null: helpers, based at the clan hall)
	## and the one they sleep in (null: no bed left, they spend the night by
	## the fire).
	## Kept as references - door positions shift while a model bounces.
	var workplace: PlacedBuilding
	var house: PlacedBuilding
	## A digger's load in hand is peat (PEAT_EVERY).
	var peat := false
	## What else it is (a DIGS key), settled as the load is begun.
	var dig := "mud"
	## What a gatherer is after (a FORAGES key), settled likewise.
	var finds := "food"
	## Where this worker gathers (around their own building).
	var spots := PackedVector2Array()
	var state: int = St.HOME
	var target := Vector2.ZERO
	var path := PackedVector2Array()
	var path_i := 0
	var flame: CPUParticles3D
	var light: OmniLight3D
	var timer := 0.0
	var carry := ""
	## Helpers: the site and the unit they are fetching; carpenters: the site
	## and the unit lying there they work in.
	var site: Construction.Site
	var pile: Construction.Pile
	## Menders (helpers, a carpenter with nothing new to build): the mend they
	## stay at till it is whole (_mend_cycle), and how long they have waited
	## there with none of its material to be had (s).
	var mend: Construction.Site
	var mend_wait := 0.0
	var res := ""
	var anim := 0.0
	## Personal offset on the work hours, so they don't all move at once.
	var shift := 0.0
	## Their name, and (helpers) the building they are working on, kept
	## for describing them after the load is in.
	var name := ""
	var about := ""
	## Where the worker faces while putting down / hammering (map position).
	var face := Vector2.ZERO
	## On a story errand (story_send): working the spade there, or just
	## standing (a word with the lord).
	var story_work := true
	## There, not working: 0 standing, 1 sitting, 2 asleep; how fast they go
	## (share of their walk); and what their panel says ("": the usual).
	var story_pose := 0
	var story_pace := 1.0
	var story_line := ""
	## Helpers: where they fetch their unit (a storage or a loose pile,
	## Storage.source) / the tree they fell. Producers: the storage they
	## bring their load to (null: set down loose at their usual place).
	var from: Variant = null
	var tree := Vector2.INF
	var into: PlacedBuilding
	## Hauling (jobless villagers): carrying `haul_n` units of `res` from a
	## loose pile (`from`) into storage `into`.
	var haul := false
	var haul_n := 0
	## Of a load of food: the kind of each unit (Storage.FOOD).
	var kinds: Array[String] = []
	## Woodcutters / gatherers: the tree / mushroom they work at (claimed).
	var prop := Vector2.INF
	## A farmer's load from fresh soil: this much more than YIELD's.
	var fresh := 0
	## Whose they are (the settlement's people).
	var folk: Villagers
	## Producers: units gathered at the source and not carried off yet -
	## they gather on until they hold CARRY_LOAD (_gather_more).
	var held := 0
	## Helpers: the good they gather by hand ("reed", "mud"; _gather_by_hand).
	var gathers := ""
	## Farmers: the field cell they plough or harvest (-1: round the barn).
	var field := -1
	## Farmers: the fence run they walk putting it up (Village.fence_run, in
	## order; its first stretch in `fence`, kept after it as a sign they were
	## at it), whether they walk it now (else on their way to its start),
	## and how many of its stretches are up.
	var fence: Village.FencePiece
	var run: Array = []
	var running := false
	var run_up := 0
	## Woodcutters: the felled tree they work on (claimed by its stump, as
	## `prop`), their phase of it, and the log they went to pick up.
	var felled: Timber.Felled
	## Sawing: where they began, before they went along with the cut.
	var stood := Vector2.ZERO
	var step: int = Step.FELL
	var log_at := Vector2.INF
	## The work animation's last frame (a strike lands as its frame begins).
	var beat := -1
	## Boatwrights: at a boat for their yard (boat_orders) - fetching a unit
	## or hammering it together.
	var boat := false
	## Fishers / reedcutters on a boat trip (_trip_*): the boat (claimed on
	## the way to its landing), the trip's step (TRIP_*), where they work out
	## on the water.
	var trip: Boats.Boat
	var trip_step := 0
	var trip_to := Vector2.INF
	## Captains (Job.CAPTAIN): their boat (their workplace, Boats.CAPTAINED),
	## aboard at the stern, and their step ashore: "board" (on the way to
	## it), "fetch" / "stow" (loading: to the goods, back with them), "drop"
	## (unloading onto the bank); the place they load from, units in hand.
	var helm: Boats.Boat
	var aboard := false
	## Ox drivers (Job.DRIVER): out with their cart (OxCarts.Cart) - it moves
	## them until they are home again.
	var cart: Node3D
	var helm_step := ""
	var helm_from: Variant = null
	var helm_n := 0
	## Woodcutters: their log lies on the camp's trestle, or is on its way
	## there (saw_camp); its wood stays in `held` meanwhile.
	var saws := false
	## Getting it up there (LogDrive._heave): how they move, how far bent down.
	var heave := Heave.NONE
	var bent := 0.0
	## The whole log they take to a sawmill, or on its way there (LogDrive.way,
	## take_haul); {} none.
	var log := {}
	## Smiths: on the forge's round (_smith_task, _smith_learn) - fetching
	## its materials, carrying them in or a tool out, or at work in its yard:
	## `yard` the work there ("pump" the bellows, "pickaxe" the anvil,
	## "spade" the charcoal; "" none), `forge_step` their step of the round,
	## the strokes left in this bout at the anvil and the breath after it,
	## and the goods in hand (resource -> units).
	var smith := false
	var yard := ""
	var forge_step := 0
	var bout := 0
	var breath := 0.0
	var load := {}
	## Charburners: on the yard's round (_burn_task); `yard` the work there
	## ("unload", "stack", "tend", "rake"), the wood or coal in hand in `load`.
	var burner := false
	## The charburner's step in the yard (_burn_act: a WORK kind), the strokes
	## it still takes, the seconds till the last of them is through, the ring
	## it is at (null: the pile) and the billets in their arms.
	var act := ""
	var strokes := 0
	var follow := 0.0
	var ring: CharcoalYard.Ring
	var billets := 0
	## How far up the stack was clad as this step began (they stay where they
	## are till the stroke is through).
	var clad := 0
	## Ropemakers: on the ropewalk's round (_rope_task), the goods in hand in `load`.
	var roper := false
	## Professions: their craft (a Buildings.CRAFTS id, "" for Folk), rank
	## (RANK_MASTER / RANK_APPRENTICE, "" for Folk) and the days of work an
	## apprentice has learned (a master keeps the full course).
	var craft := ""
	var rank := ""
	## How well they work (share of the usual speed), what they eat (shares of
	## a villager's); an IDLER too old to work, not too young.
	var skill := 1.0
	var eats := 1.0
	var old := false
	## Where an IDLER is about by day (INF: the fire).
	var haunt := Vector2.INF
	var taught := 0.0
	## The craft building whose seat they hold - a master's (maybe still a
	## site, kept for them) or an apprentice's; null: none (a master without
	## a workplace, working beside their teacher or waiting by the fire).
	var seat: PlacedBuilding
	## Apprentices: they reached their master once (from then on they learn
	## and the master teaches).
	var seated := false
	## Seconds of hammering in this put-down (carpenters; slower while
	## teaching or standing in), and the full seconds of the work in hand (a
	## boat's hammering) for its progress.
	var hammer := 0.0
	var span := 0.0
	## Walking about / waiting with nothing to do (by their workplace, or by
	## the home fire without one); crouched there instead of standing.
	var idle := false
	## A carpenter with nothing to build, carrying for the sites (or into a
	## storage) as the helpers do (_carries) - until there is building again.
	var helping := false
	## A master taught here: the bench they learned at, held until they have
	## a workplace of their own - it takes no new apprentice before (_held_by).
	var learned_at: PlacedBuilding
	var crouch := false
	## Their sprite sheets (a specialist's body in their craft's hat and the
	## clan's tunic, _craft_sheets); empty: Folk's (_sheets).
	var sheets: Dictionary = {}
	## A line their story shows for a while (a new master, a new captain),
	## and the seconds left.
	var news := ""
	var news_t := 0.0
	## Recruits: the spear's wood is at the camp (fetched and handed in), the
	## drilling left from an earlier day (-1: none), the dummy they drill at
	## (index into the camp mesh's "dummies", -1: none yet).
	var paid := false
	## Recruits: what they train with (KITS).
	var arm := "spear"
	## Carpenters: on the round of making bows or shields (_bow_task).
	var bow := false
	## Units they may still build before the next one (BENCH_BUILDS).
	var build_turns := 0
	var drill_left := -1.0
	var dummy := -1
	## Fishers: where the float lies (map position), the float and the line.
	var water := Vector2.INF
	var bobber: Sprite3D
	var line: MeshInstance3D
	var health := MAX_HEALTH
	var bar: Sprite3D
	## Running home from an attack (flee_home), then resting there until whole; when
	## they were last struck (play time, s).
	var fleeing := false
	var struck_at := -INF
	## Down, not dead: in-game days left until dawn while they lie (DOWN);
	## resting after they were carried home (until RECOVER),
	## where they were laid down (a door: indoors; else by the fire) and
	## whether that is indoors.
	var dawn_in := 0.0
	var resting := false
	var rest_at := Vector2.ZERO
	var rest_in := false
	## The healer's hut they are treated in, or on their way to be (_rest_place).
	var sickbed: PlacedBuilding = null
	## A healer on their round (_treat_task), and whom they treat out there (a
	## Worker or a Spearman; null: those in the hut).
	var heals := false
	var treats: Object = null
	## Seconds at their spot by the fire tonight (no bed: _asleep); 0 in any
	## other state, and when a hit wakes them.
	var doze := 0.0
	## The "z" rising over them while they sleep (sleep_mark; made once
	## needed, a child of the sprite).
	var zz: Sprite3D
	## The no-tools mark over them while they work without a tool
	## (ToolWear.mark; made once needed, a child of the sprite).
	var tm: Sprite3D
	## One from the fire fetching someone lying down (FETCH, BRING, the
	## PUT that lays them down): whom.
	var ward: Worker
	## Love: their id, how often they met each other villager (id -> count),
	## the one they are in love with (id, -1: nobody), newcomers born to
	## them; the heart over the head (playing while heart_t >= 0).
	var uid := 0
	var met := {}
	var partner := -1
	var children := 0
	var heart: Sprite2D
	var heart_t := -1.0
	var pos: Vector2:
		get: return Vector2(sprite.position.x, sprite.position.z)
	## At a craft's steps (_craft_tick): the good, the spot they are at or going
	## to (CraftSteps.spot_of; {}: none), its name, the motion there, the way
	## still to go; `craft_off`: on it off the deck again (_go), then on along
	## `path`.
	var craft_good := ""
	var craft_spot := {}
	var craft_name := ""
	var craft_kind := ""
	var craft_way := PackedVector3Array()
	var craft_off := false
	## What they do with the load brought in (CraftSteps.ROUNDS; "": nothing
	## now), and whether this load has been through it.
	var round := ""
	var rounded := false
	## The place on the reed rack they stand their bundle in (_drying).
	var slot := 0
	## Seconds the ways to and about the yard cost them, taken off the next
	## gathering (_owed_off).
	var owed := 0.0
	## The task the spot was last worked out for, as the camera stood, and when.
	var task_key := ""
	var task_t := 0.0


func _ready() -> void:
	# Hearts go where the camera is as the frame is drawn (it moves late).
	RenderingServer.frame_pre_draw.connect(_place_hearts)
	if dev_commands:
		_add_dev_commands()


## `p_town`: the settlement whose people these are.
func build(p_gen: LandGenerator, p_village: Village, p_economy: Economy, overlay: VegetationMasks, p_town: Settlement) -> void:
	gen = p_gen
	village = p_village
	town = p_town
	economy = p_economy
	tools.economy = economy
	_overlay = overlay
	for c in get_children():
		c.queue_free()
	for w in _workers:
		if w.heart:
			w.heart.queue_free() # (on heart_layer)
	_workers.clear()
	boat_orders.clear()
	boats = Boats.new()
	boats.name = "Boats"
	add_child(boats)
	boats.setup(gen)
	boats.selection_changed.connect(func(b: Boats.Boat) -> void: boat_selected.emit(b))
	boats.buildings = func() -> Array: return village.buildings
	boats.obstacles = village.town_in_water
	boats.standable = func(p: Vector2) -> bool:
		if not _dry(p):
			return false
		for bd in village.buildings:
			if bd.footprint.size() > 2 and Geometry2D.is_point_in_polygon(p, bd.footprint):
				return false
		return true
	logs = LOG_DRIVE.new()
	add_child(logs)
	logs.setup(self)
	train_orders.clear()
	forges.clear()
	clamps.clear() # (their nodes went with the children)
	ropewalks.clear()
	_rope_lines = null # (likewise)
	digs.clear()
	forages.clear()
	_herbs_due = 0.0
	pit_loads.clear()
	benches.clear()
	_forge_fires.clear() # (their nodes went with the children)
	_doors.clear()
	_open_jobs.clear()
	stopped.clear()
	broken.clear()
	_claims.clear()
	_marker = null # freed with the other children
	if _lord_ward != null and is_instance_valid(_lord):
		_lord.carry_person(null)
	_lord_ward = null
	_lord_has = false
	if _selected >= 0:
		_selected = -1
		selected_changed.emit(-1)
	_arrival = 0.0
	late_start = 0.0
	meals = 1.0
	_by_uid.clear()
	_together.clear()
	_meet_t = 0.0
	_last_tod = -1.0
	_food_due = 0.0
	_wood_due = 0.0
	_guards.clear() # (the spearmen are rebuilt after us)
	_craft_sites.clear()
	_apprentice_wanted.clear()
	_rng.seed = gen.settings.world_seed + 99 + town.id * 1013
	if _sheets.is_empty():
		_make_sheets()
	for b in town.buildings():
		if not _doors.has(b.def_id):
			_doors[b.def_id] = _door(b)
		if b.def_id == "forge":
			_light_forge(b)
	_fields = _spots_in(town.field_ids(), 24)
	_farm_harvests.clear()
	_field_cells.clear()
	_field_crops.clear()
	if not village.field_changed.is_connected(_on_field_changed):
		village.field_changed.connect(_on_field_changed)
		village.field_ended.connect(_on_field_ended)
	if not village.fence_moved.is_connected(_on_fence_moved):
		village.fence_moved.connect(_on_fence_moved)
	# One crew per staffed building, gathering around that building (a
	# craft's building gets its master instead, below).
	var crews: Array = [] # [job, workers, door, spots, building]
	_work_spots = PackedVector2Array()
	_staffed.clear()
	for b in town.buildings():
		if not STAFF.has(b.def_id) or Buildings.craft_of(b.def_id) != "":
			continue
		var job: int = STAFF[b.def_id][0]
		var door := _door(b)
		var spots := _job_spots(job, door, b)
		crews.append([job, _crew_size(b), door, spots, b])
		_work_spots.append_array(spots)
	_build_paths()
	_free_beds = _beds()
	# The clan's specialists first (masters; they take a building of their
	# craft if one stands), then the crews, then helpers.
	# (Dev: --crafts=boatwright,... more masters at the start.)
	var crafts: Array[String] = start_crafts.duplicate()
	for c in String(Level.user_args().get("crafts", "")).split(",", false):
		crafts.append(c)
	for craft in crafts:
		if CRAFT_JOBS.has(craft) and Buildings.CRAFTS.has(craft):
			_spawn(CRAFT_JOBS[craft], _hall(), PackedVector2Array(), false, null, null, _start_spot(), craft, RANK_MASTER)
	for crew: Array in crews:
		for i in int(crew[1]):
			if _workers.size() < start_people and not _free_beds.is_empty():
				_spawn(crew[0], crew[2], crew[3], false, crew[4], null, _start_spot())
			else:
				_open_jobs.append([crew[0], crew[2], crew[3], crew[4]])
	# Start with a fixed population; newcomers fill the remaining beds over time.
	while _workers.size() < start_people and (crowded or not _free_beds.is_empty()):
		_spawn(Job.HELPER, _hall(), PackedVector2Array(), false, null, null, _start_spot())


## Where the next one of a place that joins stands (INF: at their work).
func _start_spot() -> Vector2:
	return start_spots[_workers.size()] if _workers.size() < start_spots.size() else Vector2.INF


## A new villager with a job, a workplace and the nearest free bed (or none
## if no bed is left: nights by the fire). `at_home`: a newcomer, who steps out of
## their new home instead of starting at work - or out of `born_at` (a
## couple's house; their bed then the free one nearest to it). `place`: the
## building they work for (null for helpers). `appear_at`: where they
## start instead, if it is work time (the dev console's spawn, join).
## `craft` / `rank`: a specialist (the job then is their craft's; where they
## work follows from their seat, _settle); `who`: their name (else a free
## one from NAMES).
func _spawn(job: int, work: Vector2, spots: PackedVector2Array, at_home := false, place: PlacedBuilding = null,
		born_at: PlacedBuilding = null, appear_at := Vector2.INF, craft := "", rank := "", who := "") -> Worker:
	var w := Worker.new()
	w.folk = self
	w.job = job
	w.work = work
	w.spots = spots
	w.workplace = place
	w.uid = _next_uid
	_next_uid += 1
	_by_uid[w.uid] = w
	w.shift = _rng.randf_range(-0.012, 0.012)
	w.name = who if who != "" else _new_name()
	w.sprite = _sprite()
	add_child(w.sprite)
	w.bar = health_bar()
	add_child(w.bar)
	_add_torch(w)
	_workers.append(w)
	if craft != "":
		w.craft = craft
		w.rank = rank
		w.taught = _teach_days(craft) if rank == RANK_MASTER else 0.0
		w.sheets = _craft_sheets(craft)
		_assign_seats() # (a building of the craft without one may take them)
		_settle(w, false)
	w.house = _take_bed(_free_beds, _door(born_at) if born_at else w.work)
	w.home = _door(w.house) if w.house else _fire_spot(w)
	if _working_hours(w):
		var at := w.home if at_home else w.work + Vector2(_rng.randf_range(-0.5, 0.5), _rng.randf_range(-0.5, 0.5))
		if at_home and born_at:
			at = _door(born_at)
		if appear_at.is_finite():
			at = appear_at
		_place(w, at)
		_next_cycle(w)
	else:
		_place(w, w.home)
		w.state = St.HOME
		w.sprite.visible = w.house == null
	if craft != "":
		_claim_houses()
	population_changed.emit()
	return w


## Where `w`, without a bed, spends the night: their own place around the
## central fire, on its open side (where the benches are), spread by uid so
## nobody stands on another. No fire: outside the hall's door.
func _fire_spot(w: Worker) -> Vector2:
	if wait_by_bed and w.house != null and is_instance_valid(w.house.node):
		# (Their bed's door, a little to the side: not down to a far fire.)
		var d := _door(w.house)
		var a := fposmod(float(w.uid) * 0.618034, 1.0) * TAU
		return _paths.walkable_position(d + Vector2.from_angle(a) * (1.6 + fposmod(float(w.uid) * 0.377, 1.0) * 1.8))
	if not sleep_spots.is_empty():
		return _paths.walkable_position(sleep_spots[w.uid % sleep_spots.size()])
	var fire := town.fire_pos
	if not fire.is_finite():
		return _paths.walkable_position(_hall())
	var open := town.spawn_pos - fire
	open = open.normalized() if open.length() > 0.01 else Vector2(0, 1)
	var k := fposmod(float(w.uid) * 0.618034, 1.0)
	var r := gen.settings.cell_size * FIRE_SIT * (0.9 + 0.25 * fposmod(float(w.uid) * 0.377, 1.0))
	return _paths.walkable_position(fire + open.rotated((k * 2.0 - 1.0) * FIRE_SIT_SPREAD) * r)


## Dev (the console's `npc villager`): a newcomer helper at `at` - or, out
## of work hours, at home in bed at once.
func dev_spawn(at: Vector2) -> void:
	_spawn(Job.HELPER, _hall(), PackedVector2Array(), false, null, null, at)


## Newcomers move in over time, the faster the more beds are free (`days`:
## in-game days since the last frame; ARRIVALS_PER_BED); with food in plenty
## (well_fed) as fast as the village's size allows (ARRIVALS_WELL): each takes an open
## job of a new building first, else becomes a helper. They step out of a
## couple's house (_birthplace). One due at night comes in the morning.
## Beds a story keeps (beds_kept) don't count.
func _arrivals(days: float) -> void:
	var open := _free_beds.size() - beds_kept
	if open <= 0 or not arrivals:
		return
	var most := clampf(_workers.size() * ARRIVALS_WELL, 1.0, ARRIVALS_MOST)
	_arrival += days * (most if well_fed() else minf(open * ARRIVALS_PER_BED, most))
	if hungry:
		# Nobody moves in while the store has no food (the user, 2026-12-21,
		# every map); the one waiting comes once there is some again.
		_arrival = minf(_arrival, 1.0)
		return
	if _arrival < 1.0 or time_of_day < WORK_START or time_of_day > work_end:
		return
	_arrival = 0.0
	var born_at := _birthplace()
	var j := _take_open_job()
	if j.is_empty():
		_spawn(Job.HELPER, _hall(), PackedVector2Array(), true, null, born_at)
	else:
		_spawn(j[0], j[1], j[2], true, j[3], born_at)


## Food enough in the stock for one more to come (WELL_FED).
func well_fed() -> bool:
	return not hungry and economy.amount("food") >= (mouths() + 1) * FOOD_PER_DAY * WELL_FED


func _hall() -> Vector2:
	return _doors.get("clan_hall", town.fire_pos)


## Where a load of `res` is handed in: building materials at the nearest
## storage with room (remembered in w.into), else - like everything else -
## at `fallback` (where building materials then lie loose).
## What a producer made is left by their workplace for the helpers instead,
## while not too much lies there (_leaves_here).
func _drop_point(w: Worker, res: String, fallback: Vector2) -> Vector2:
	w.into = null
	if _leaves_here(w, res):
		var saw := SawPlace.of(w.workplace) if res == "planks" else null
		return _paths.walkable_position(saw.spot if saw != null else _door(w.workplace))
	if Buildings.STORED.has(res) and storage:
		var b := storage.storage_with_room(w.pos, res)
		if b:
			w.into = b
			return Storage.door(b)
	return fallback


## A helper heads for the nearest place holding their unit on the way to
## the site (a storage or a loose pile; other goods: the clan hall). False
## if no place has one.
func _fetch(w: Worker) -> bool:
	if not Buildings.STORED.has(w.res) or storage == null:
		w.from = null
		_go(w, St.TO_SOURCE, _hall())
		return true
	var src := storage.source(w.res, w.pos, _site_center(w.site))
	if src.is_empty():
		return _cut_by_hand(w)
	w.from = src[1]
	_go(w, St.TO_SOURCE, src[0])
	return true


## No wood in the store for the settlement's first workshop or woodcamp
## (Construction.by_hand): the helper goes to a tree near the site and cuts
## their unit there themselves (HAND_CUT s; the tree stays). False if it is
## not that, or no tree is near.
func _cut_by_hand(w: Worker) -> bool:
	if not construction.by_hand(economy, w.site, w.res):
		return false
	var cs := gen.settings.cell_size
	var at := _site_center(w.site)
	if not (_claim_prop(w, "tree", at, cs * 1.1, 6) or _claim_prop(w, "tree", at, cs * 5.0, 6)):
		return false
	w.from = null
	w.about = _site_title(w.site)
	_go(w, St.TO_SOURCE, _beside(w.prop, FELL_REACH, w.pos), true)
	return true


## Off to gather reed or mud by hand (HAND_GATHER), whichever there is less of.
## False if there is enough of both, or no place for it near.
func _gather_by_hand(w: Worker) -> bool:
	if not Buildings.planks or storage == null:
		return false
	var goods := HAND_TOOL.keys().filter(func(res: String) -> bool:
		if not economy.in_play(res):
			return false
		var at := _workers.filter(func(o: Worker) -> bool: return o != w and o.gathers == res).size()
		return at < HAND_MOST and economy.amount(res) + at < HAND_KEEP)
	goods.sort_custom(func(a: String, b: String) -> bool: return economy.amount(a) < economy.amount(b))
	for res: String in goods:
		var spots := _hand_spots(res).filter(func(q: Array) -> bool:
			return not _workers.any(func(o: Worker) -> bool: return o != w and o.gathers != "" and o.target.distance_to(q[0]) < 1.0))
		if spots.is_empty():
			continue
		var spot: Array = spots[_rng.randi() % mini(spots.size(), 4)]
		w.site = null
		w.gathers = res
		w.face = spot[1]
		_go(w, St.TO_SOURCE, spot[0], true)
		return true
	return false


## Whether helpers fetch `res` by hand when the store runs out of it
## (_gather_by_hand): there are helpers, and a place for it near.
func by_hand(res: String) -> bool:
	return Buildings.planks and storage != null and HAND_TOOL.has(res) and economy.in_play(res) \
			and _workers.any(func(w: Worker) -> bool: return w.job == Job.HELPER) and not _hand_spots(res).is_empty()


## Good -> [when to look again (ms), places] (_hand_spots).
var _hand_memo := {}


## Where helpers gather `res`: [where they stand, what they face], the nearest
## to the hall first. Reed: the edge of open water; mud: the bed of a river, dug
## from its bank.
func _hand_spots(res: String) -> Array:
	var known: Array = _hand_memo.get(res, [0, []])
	if Time.get_ticks_msec() < int(known[0]):
		return known[1]
	var hall := _hall()
	var reach := gen.settings.cell_size * HAND_REACH
	var own := PackedVector2Array()
	for b in town.buildings():
		if is_instance_valid(b.node):
			own.append(_door(b))
	var found := []
	for path in gen.river_paths:
		for k in range(2, path.size() - 2, 3):
			var q := path[k]
			var near := false
			for o in own:
				near = near or o.distance_to(q) < reach
			if not near:
				continue
			var side := (path[k + 1] - path[k - 1]).orthogonal().normalized()
			for d: Vector2 in [side, -side]:
				var s := 0.0
				while s < 6.0 and not _dry(q + d * s):
					s += 0.25
				var p := q + d * (s + 0.15)
				if s > 0.0 and s < 6.0 and _dry(p) and (res == "mud" or _at_water(p)):
					found.append([p, p - d * 0.8])
	if res == "reed": # (ponds too)
		for p in _spots_around(hall, 1.0, reach, 12, _at_water):
			found.append([p, p + _water_dir(p) * 0.8])
	found.sort_custom(func(a: Array, b: Array) -> bool:
		return hall.distance_squared_to(a[0]) < hall.distance_squared_to(b[0]))
	var out := []
	for f: Array in found:
		if _paths.walkable_position(f[0]).distance_to(f[0]) > 0.8 or not logs.reaches(hall, f[0]):
			continue
		out.append(f)
		if out.size() >= 8:
			break
	if not out.is_empty() and far_paths == null and village.foot_paths.is_valid():
		far_paths = village.foot_paths.call() # (out past their own grid)
	_hand_memo[res] = [Time.get_ticks_msec() + HAND_MEMO, out]
	return out


## What a helper gathered by hand goes into the stock where they stand.
func _hand_down(w: Worker) -> void:
	storage.deposit(w.gathers, 1, w.pos, w.into, false, "Helpers")
	delivered.emit(w.gathers, 1, w.pos)
	w.into = null
	w.carry = ""


## Takes the helper's unit where they stand (see _fetch).
func _take(w: Worker) -> bool:
	if not Buildings.STORED.has(w.res) or storage == null:
		return economy.take(w.res, 1, true)
	return storage.withdraw(w.from, w.res, 1, true)


## A load that has nowhere to go (its site was cancelled) is set down loose.
func _return_load(w: Worker) -> void:
	if Buildings.STORED.has(w.carry) and storage:
		storage.deposit(w.carry, 1, w.pos, null, true)
	else:
		economy.add(w.carry, 1, true)
	w.carry = ""


static func _site_center(s: Construction.Site) -> Vector2:
	var c := s.building.node.global_position
	return Vector2(c.x, c.z)


## A construction site became a building: a production building takes its
## crew from the free villagers (as many as there are; the next free hands
## or newcomers fill the rest), a craft's building its master (the one it was kept for, else one
## without a workplace), a house adds beds that newcomers move into over
## time (_arrivals).
func add_building(b: PlacedBuilding) -> void:
	if not _doors.has(b.def_id):
		_doors[b.def_id] = _door(b)
		if b.def_id == "clan_hall":
			# (Who waited at the fire for want of a hall: at its door now.)
			for w in _workers:
				if w.work == town.fire_pos:
					w.work = _doors[b.def_id]
	if b.def_id == "forge":
		_light_forge(b)
	if b.def_id == "sawmill":
		logs.add_mill(b)
	if Buildings.craft_of(b.def_id) != "":
		_staffed[b] = true
		_craft_sites.erase(b)
		_refresh_crafts()
	elif STAFF.has(b.def_id) and not _staffed.has(b):
		_staff(b)
	# New beds: newcomers move in over time (_arrivals).
	for i in beds_in(b):
		_free_beds.append(b)
	_build_paths(Land.cell_rect(gen, b.cell_id))
	# Dev: --fleet=small,big,... launches those boats at a new boatyard.
	if b.def_id == "boatyard" and boats and boats.boats_of(&"", b).is_empty():
		for k in String(Level.user_args().get("fleet", "")).split(",", false):
			boats.launch(b, Boats.kind_of(StringName(k))) # (old kinds: their new one)
	_relocate_homes()
	population_changed.emit()


## `b`, a `was` till now, is built up (Construction.upgraded): its people keep
## their beds, by its new door; the beds it has more of are free.
func house_upgraded(b: PlacedBuilding, was: String) -> void:
	for w in _workers:
		if w.house == b:
			w.home = _door(b)
			if w.state == St.TO_HOME:
				_go(w, St.TO_HOME, w.home)
	for i in 0 if broken.has(b) else int(BEDS.get(b.def_id, 0)) - int(BEDS.get(was, 0)):
		_free_beds.append(b)
	_build_paths(Land.cell_rect(gen, b.cell_id))
	_relocate_homes()
	population_changed.emit()


## Whether `b` can be upgraded here (Buildings.UPGRADES): it stands, is not
## upgraded or at it already, and the level has what it becomes - a weapon
## smithy or workshop where there are axemen (`archery`), town houses (`town_houses`), a
## sawing woodcamp (`sawing`).
func can_upgrade(b: PlacedBuilding) -> bool:
	if b == null or not Buildings.UPGRADES.has(b.def_id) or b.upgrade != "" or not _standing(b):
		return false
	if not {"forge": archery, "carpenter": archery, "woodcamp": sawing}.get(b.def_id, town_houses):
		return false
	return construction != null and construction.upgrade_info(b).is_empty()


## Whether a carpenter's workshop stands here (not a site, not badly damaged):
## without one a carpenter only builds that (Zones.NO_SHOP), and no upgrade is
## ordered, wherever it is (the user, 2026-12-30: "I
## could still do upgrades even though my carpenter did not have a workshop").
func has_workshop() -> bool:
	return town.buildings().any(func(b: PlacedBuilding) -> bool: return b.def_id == "carpenter" and _standing(b))


## A town house fits a specialist's standing (the user, 2026-12-27: "preferred
## by specialists over basic villagers"): whoever has a craft (apprentices too)
## and lives elsewhere takes the nearest free bed in one - else changes beds
## with somebody without a craft who lives there. What is left over is anyone's.
func _claim_houses() -> void:
	for w in _workers:
		if w.craft == "" or (w.house != null and w.house.def_id == FINE_HOME):
			continue
		var bed: PlacedBuilding = null
		var other: Worker = null
		var nearest := INF
		for b: PlacedBuilding in _free_beds:
			var d := _door(b).distance_squared_to(w.work)
			if b.def_id == FINE_HOME and d < nearest:
				bed = b
				nearest = d
		if bed == null:
			for o in _workers:
				if o.craft == "" and o.house != null and o.house.def_id == FINE_HOME:
					var d := _door(o.house).distance_squared_to(w.work)
					if d < nearest:
						bed = o.house
						other = o
						nearest = d
		if bed == null:
			return # (none to be had, for the others either)
		var old := w.house
		if other == null:
			_free_beds.erase(bed)
			if old:
				_free_beds.append(old)
		else:
			if old == null and not _free_beds.is_empty():
				old = _take_bed(_free_beds, other.work)
			_move_home(other, old)
		_move_home(w, bed)


const FINE_HOME := "town_house"


## `w` lives in `b` from now on (null: by the fire); on the way home, or there
## already, they walk over.
func _move_home(w: Worker, b: PlacedBuilding) -> void:
	w.house = b
	w.home = _door(b) if b else _fire_spot(w)
	if w.state == St.HOME and not w.resting: # (one resting moves once up)
		# Walk from the old home to the new one, even after dusk.
		w.sprite.visible = true
		_go(w, St.TO_HOME, w.home)
	elif w.state == St.TO_HOME:
		_go(w, St.TO_HOME, w.home)


## Hires `b`'s crew from the helpers (those empty-handed); the jobs no
## helper could take wait for newcomers. A farm raises its first field at
## once: its one farmer comes with it.
func _staff(b: PlacedBuilding) -> void:
	_staffed[b] = true
	var job: int = STAFF[b.def_id][0]
	var door := _door(b)
	var spots := _job_spots(job, door, b)
	_work_spots.append_array(spots)
	if b.def_id == "farm":
		_first_field(b)
	_hire(b, job, door, spots, _crew_size(b))


## Hires `need` more for `b`'s crew from the helpers (those empty-handed);
## the jobs no helper could take wait for newcomers.
func _hire(b: PlacedBuilding, job: int, door: Vector2, spots: PackedVector2Array, need: int) -> void:
	for w in _workers:
		if need == 0:
			break
		if w.job != Job.HELPER or w.carry != "":
			continue
		_drop_task(w)
		w.job = job
		w.work = door
		w.workplace = b
		w.spots = spots
		need -= 1
		if w.state != St.HOME and w.state != St.TO_HOME and not _held_up(w):
			_next_cycle(w)
	for i in need:
		_open_jobs.append([job, door, spots, b])


## How many a building's crew has: a farm one farmer per field (the one
## being ploughed too; none before its first); none while stopped.
func _crew_size(b: PlacedBuilding) -> int:
	if stopped.has(b) or broken.has(b):
		return 0
	if b.def_id == "farm": # (a farmer for each whole field's worth of slots)
		return ceili(village.farm_slots(b) / float(Village.FIELD_SLOTS))
	return int(STAFF[b.def_id][1])


## Who works at `b` (its Folk crew, not a craft's specialists).
func _crew_of(b: PlacedBuilding) -> Array[Worker]:
	var out: Array[Worker] = []
	for w in _workers:
		if w.workplace == b and w.craft == "":
			out.append(w)
	return out


## Fits `b`'s Folk crew to _crew_size (a farm's to its fields; none while
## stopped): short, helpers are hired (the places none could take left open
## for newcomers; `spots`: where they work, else the crew's own); over, the
## open places go first, then the newest of the crew go back to helping -
## the empty-handed at once, one bringing in a load once it is in
## (_next_cycle).
func _fit_crew(b: PlacedBuilding, spots := PackedVector2Array()) -> void:
	if not STAFF.has(b.def_id) or Buildings.craft_of(b.def_id) != "" \
			or not town.owns(b) or not _staffed.has(b):
		return
	var size := _crew_size(b)
	var crew := _crew_of(b)
	var open := 0
	for j: Array in _open_jobs:
		if j[3] == b:
			open += 1
	var over := crew.size() + open - size
	if over == 0:
		return
	if over < 0:
		if spots.is_empty():
			spots = _crew_spots(b)
		_hire(b, int(STAFF[b.def_id][0]), _door(b), spots, -over)
		population_changed.emit() # (the crew in the panel)
		return
	for i in range(_open_jobs.size() - 1, -1, -1):
		if over > 0 and _open_jobs[i][3] == b:
			_open_jobs.remove_at(i)
			over -= 1
	crew.reverse()
	for w in crew:
		if over > 0 and w.carry == "" and not w.running and w.cart == null:
			_to_helping(w)
			over -= 1
	population_changed.emit()


## Where `b`'s crew works (their spots): the crew's own, else those of its
## open places, else found anew.
func _crew_spots(b: PlacedBuilding) -> PackedVector2Array:
	for w in _crew_of(b):
		return w.spots
	for j: Array in _open_jobs:
		if j[3] == b:
			return j[2]
	return _job_spots(int(STAFF[b.def_id][0]), _door(b), b)


## Can the lord stop `b` (a Folk crew's workplace that stands; not a
## craft's)?
func can_stop(b: PlacedBuilding) -> bool:
	return not broken.has(b) and _folk_place(b)


func _folk_place(b: PlacedBuilding) -> bool:
	return b != null and STAFF.has(b.def_id) and Buildings.craft_of(b.def_id) == "" and _staffed.has(b)


## Stops workplace `b` (`on`) - its crew goes back to helping: the
## empty-handed at once, one carrying once the load is in - or starts it
## again: its crew hired from the helpers (_fit_crew).
func set_stopped(b: PlacedBuilding, on: bool) -> void:
	if not can_stop(b) or stopped.has(b) == on:
		return
	var spots := PackedVector2Array()
	if on:
		stopped[b] = _crew_spots(b)
	else:
		spots = stopped[b]
		stopped.erase(b)
	_fit_crew(b, spots)
	population_changed.emit()


## Beasts have badly damaged `b` (`on`; BuildingDamage): its crew goes back to
## helping as if it was stopped, a craft's people wait by the fire, no bed in
## it can be slept in (those asleep there come out), a storage takes nothing
## in, a camp trains nobody. Mended, all goes on as before.
func set_broken(b: PlacedBuilding, on: bool) -> void:
	if broken.has(b) == on:
		return
	var folk := _folk_place(b)
	var spots := PackedVector2Array()
	if on:
		spots = _crew_spots(b) if folk and not stopped.has(b) else PackedVector2Array()
		broken[b] = spots
		_empty_beds(b)
		for w in _workers:
			if w.workplace != b or folk or w.state in [St.HOME, St.TO_HOME, St.TO_STORY, St.STORY] or _held_up(w) \
					or (w.job == Job.CARPENTER and not w.bow):
				continue
			# (A craft's people, a recruit: what they were at is put down.)
			_drop_task(w)
			w.carry = ""
			w.state = St.WAIT
			w.timer = 1.0
	else:
		spots = broken[b]
		broken.erase(b)
		for i in beds_in(b):
			_free_beds.append(b)
		_relocate_homes()
	if folk:
		_fit_crew(b, spots)
	elif Buildings.craft_of(b.def_id) != "":
		_refresh_crafts()
	population_changed.emit()


## The first strike lands on `b` (Construction.take_down): what lies in it
## for its work goes back to the stock at its door - a yard's boats and a
## camp's recruits are off, a forge's and a workshop's materials given back.
func clear_out(b: PlacedBuilding) -> void:
	var boats_due := int(boat_orders.get(b, {}).get("queued", 0))
	if boats_due > 0:
		queue_boat(b, -boats_due)
	for arm: String in KITS:
		if _queued(b, arm) > 0:
			queue_training(b, -_queued(b, arm), arm)
	var back := {}
	if b.def_id in ["woodcamp", "sawmill"]:
		back["wood"] = logs.remove(b)
	if forges.has(b):
		var f: Dictionary = forges[b]
		for res: String in ["ore", Economy.PEAT, "coal"]:
			back[res] = int(f.get(res, 0))
		back[f.item] = int(back.get(f.item, 0)) + _ready_tools(b)
		forges.erase(b)
	if benches.has(b):
		var k: Dictionary = benches[b]
		for res: String in k.got:
			back[res] = int(k.got[res])
		back[k.item] = int(back.get(k.item, 0)) + int(k.ready)
		benches.erase(b)
	if ropewalks.has(b):
		var r: Dictionary = ropewalks[b]
		back["reed"] = int(back.get("reed", 0)) + int(r.reed) + (ROPE_REED if float(r.work) > 0.0 else 0)
		ropewalks.erase(b)
	for res: String in back:
		if int(back[res]) > 0:
			if storage and Buildings.STORED.has(res):
				storage.deposit(res, int(back[res]), _door(b), null, true)
			else:
				economy.add(res, int(back[res]), true)


## `b` is gone (Construction.taken_down): nobody works, sleeps or brings
## anything there any more. Its people left as it was ordered (set_broken).
func remove_building(b: PlacedBuilding) -> void:
	clear_out(b)
	_empty_beds(b)
	_staffed.erase(b)
	_open_jobs = _open_jobs.filter(func(j: Array) -> bool: return j[3] != b)
	for w in _workers:
		if w.seat == b:
			w.seat = null
			w.seated = false
		if w.workplace == b and w.craft == "":
			_to_helping(w)
		elif w.into == b:
			if w.haul:
				_drop_task(w)
				if w.state != St.HOME and w.state != St.TO_HOME and not _held_up(w):
					_next_cycle(w)
			w.into = null
	for d: Dictionary in [stopped, broken, _apprentice_wanted, digs, forages, pit_loads, boat_orders, _farm_harvests]:
		d.erase(b)
	if Buildings.craft_of(b.def_id) != "":
		_refresh_crafts()
	if _doors.get(b.def_id, Vector2.INF) == _door(b):
		_doors.erase(b.def_id)
		for o in town.buildings():
			if o.def_id == b.def_id:
				_doors[b.def_id] = _door(o)
				break
	population_changed.emit()


## Field `id` is open ground again (its farm taken down).
func _on_field_ended(id: int) -> void:
	if _field_cells.erase(id):
		_field_crops.erase(id)
		_build_paths.call_deferred(Land.cell_rect(gen, id))


## Nobody sleeps in `b` any more: who has their bed there takes a free one
## elsewhere, else spends the night by the fire. One asleep in it comes out;
## one resting in it lies before its door.
func _empty_beds(b: PlacedBuilding) -> void:
	_free_beds = _free_beds.filter(func(x: PlacedBuilding) -> bool: return x != b)
	var door := _door(b)
	for w in _workers:
		if w.resting and w.rest_in and w.rest_at.distance_to(door) < 0.5:
			w.rest_in = false
			w.sprite.visible = true
		if w.house != b:
			continue
		w.house = null
		w.home = _fire_spot(w)
		if w.state == St.HOME and not w.resting:
			w.sprite.visible = true
			_place(w, door)
			_go(w, St.TO_HOME, w.home)
		elif w.state == St.TO_HOME:
			_go(w, St.TO_HOME, w.home)
	_relocate_homes()


## One of a crew no longer wanted (a workplace stopped, a farm's field
## gone) takes an open place at another workplace first (the user,
## 2026-12-15: a stopped workplace's crew goes where hands are missing),
## else goes back to helping (Job.HELPER); off to it at once if out and
## about (`restart`).
func _to_helping(w: Worker, restart := true) -> void:
	_drop_task(w)
	_drop_held(w) # (while it is still known what that is)
	var j := _open_job_elsewhere(w.workplace)
	w.job = Job.HELPER if j.is_empty() else int(j[0])
	w.workplace = null if j.is_empty() else j[3]
	w.work = _hall() if j.is_empty() else j[1]
	w.spots = PackedVector2Array() if j.is_empty() else j[2]
	w.field = -1
	w.fence = null
	w.run = []
	w.running = false
	if restart and w.state != St.HOME and w.state != St.TO_HOME and not _held_up(w):
		_next_cycle(w)


## Farm `b`'s first field (its one farmer comes with it), if it has none
## yet: false if there is no room for one (_check_farms tries again).
func _first_field(b: PlacedBuilding) -> bool:
	if not village.fields_of(b).is_empty():
		return true
	if village.raise_field(b) < 0:
		return false
	_farm_harvests[b] = 0
	return true


## Every FARM_CHECK seconds: a farm without a field raises its first once
## there is room, and each farm's crew follows its fields, however they
## came or went (_fit_crew).
const FARM_CHECK := 1.0
var _farm_check := 0.0


func _check_farms(delta: float) -> void:
	_farm_check -= delta
	if _farm_check > 0.0 or village == null:
		return
	_farm_check = FARM_CHECK
	for b in town.buildings():
		if b.def_id == "farm" and not (construction != null and construction.coming_down(b)):
			_first_field(b)
			_fit_crew(b)


## An open place at a workplace other than `except` that still lacks
## hands (not stopped), taken off the list: [job, door, spots, building];
## empty: none (_to_helping).
func _open_job_elsewhere(except: PlacedBuilding) -> Array:
	for i in _open_jobs.size():
		var j: Array = _open_jobs[i]
		var b: PlacedBuilding = j[3]
		if b != null and b != except and not stopped.has(b) and town.owns(b) \
				and _crew_of(b).size() < _crew_size(b):
			_open_jobs.remove_at(i)
			return j
	return []


## Helper `w`, their hands free, takes an open place at a workplace short of
## its crew (somebody died, or all had their hands full as it was finished).
## Nobody is kept back to carry: with no helper left the carpenter fetches
## for his sites himself (the user, 2026-12-25). Not from a mend they have
## taken up, nor while a boat waits for one of them as its captain
## (_hire_captains).
func _take_place(w: Worker) -> bool:
	if _open_jobs.is_empty() or w.mend != null or w.craft != "" or w.trip != null:
		return false
	if boats != null and not never_learn.has(w.name) and boats.fleet.any(func(b: Boats.Boat) -> bool:
			return Boats.captained(b) and (b.captain == null or not _workers.has(b.captain))):
		return false
	var j := _open_job_elsewhere(null)
	if j.is_empty():
		return false
	_drop_task(w)
	w.job = int(j[0])
	w.work = j[1]
	w.spots = j[2]
	w.workplace = j[3]
	w.field = -1
	population_changed.emit()
	return true


## The next open place a newcomer takes (empty: none) - one whose
## workplace is still short of its crew (places left over from a field a
## farm lost, or at a stopped workplace, are dropped).
func _take_open_job() -> Array:
	while not _open_jobs.is_empty():
		var j: Array = _open_jobs.pop_front()
		var b: PlacedBuilding = j[3]
		if b == null or _crew_of(b).size() < _crew_size(b):
			return j
	return []


## Harvests each farm brought in since it last raised a field (or tried):
## PlacedBuilding -> int; and the field cells the walk grid knows.
var _farm_harvests: Dictionary = {}
var _field_cells: Dictionary = {}
## Harvests taken from each field (cell id -> int): fresh soil while under
## FRESH_HARVESTS.
var _field_crops: Dictionary = {}
## A farm's crop not yet a whole unit (fields under a whole field's worth a farmer).
var _farm_frac: Dictionary = {}


## Harvests before the farm's next field: FIELD_HARVESTS after a whole
## field, so much less after a small one (the user, 2026-12-22: "a small
## farm should take more smaller fields instead!" - it grows about as fast
## in slots as one on whole fields).
func _field_due(farm: PlacedBuilding) -> int:
	var own := village.fields_of(farm)
	if own.is_empty():
		return FIELD_HARVESTS
	return maxi(roundi(FIELD_HARVESTS * village.field_size(own[own.size() - 1]) / float(Village.FIELD_SLOTS)), 1)


## Where a farmer works next: the field their farm is ploughing (half of
## them, once it has a ripe field too), else one of its ripe fields, else
## round the barn (-1). Raises the farm's next field when it is due.
func _farm_field(w: Worker) -> int:
	var farm := w.workplace
	if farm == null:
		return -1
	var rising := village.rising_field(farm)
	if rising < 0 and int(_farm_harvests.get(farm, FIELD_HARVESTS)) >= _field_due(farm) \
			and village.farm_slots(farm) < Village.FARM_SLOTS:
		_farm_harvests[farm] = 0
		rising = village.raise_field(farm)
		if rising >= 0:
			_fit_crew(farm) # (a farmer more for it)
	var ripe := village.ripe_fields(farm)
	if rising >= 0 and (ripe.is_empty() or _rng.randf() < 0.5):
		return rising
	if ripe.is_empty():
		return -1
	# (The bigger the field, the more often worked: Village.field_size;
	# whole fields alike, as ever.)
	var all := 0
	for id in ripe:
		all += village.field_size(id)
	if all == ripe.size() * Village.FIELD_SLOTS:
		return ripe[_rng.randi() % ripe.size()]
	var pick := _rng.randi() % maxi(all, 1)
	for id in ripe:
		pick -= village.field_size(id)
		if pick < 0:
			return id
	return ripe[0]


## A spot to work in field `id`, away from its edge.
func _field_spot(id: int) -> Vector2:
	var area := VegetationMasks._inset(village.field_area(id), gen.settings.cell_size * (0.2 if village.field_size(id) >= Village.FIELD_SLOTS else 0.1))
	var p: Variant = Village._random_point(area, _rng)
	return _paths.walkable_position(p if p != null else village.field_mid(id))


## A turn of ploughing done: the field spreads (no crop from it yet). (Its
## farmer came with the field: _farm_field.)
func _ploughed(w: Worker) -> void:
	village.plough(w.field, 1.0 / FIELD_WORK * Village.FIELD_SLOTS / float(village.field_size(w.field)))
	if _working_hours(w):
		_next_cycle(w)
	else:
		_go(w, St.TO_HOME, w.home)


## A run of their farm's fence for a farmer to walk putting it up now
## (Village.fence_run), or empty: one of the crew at it at a time, taken up
## now and then and kept on at a while.
func _fence_job(w: Worker) -> Array:
	var farm := w.workplace
	if farm == null or not village.fences.has(farm):
		return []
	if _rng.randf() > (FENCE_ON if w.fence != null else FENCE_TAKE):
		return []
	for o in _workers:
		if o != w and o.workplace == farm and o.fence != null and o.state == St.TO_SOURCE:
			return []
	return village.fence_run(farm)


## The line a fencer walks along a run: beside the fence, FENCE_STAND in
## from it, a point by each post (one leg per stretch).
func _fence_line(run: Array) -> PackedVector2Array:
	var line := PackedVector2Array()
	for i in run.size():
		var p: Village.FencePiece = run[i]
		if i == 0:
			line.append((p.b if p.from_b else p.a) + p.inside * FENCE_STAND)
		var inside := p.inside
		if i + 1 < run.size():
			inside = (p.inside + (run[i + 1] as Village.FencePiece).inside).normalized()
		line.append((p.a if p.from_b else p.b) + inside * FENCE_STAND)
	return line


## At the start of their run: off along it, the fence going up beside them
## (_fence_walked); at its end: the run is up.
func _fence_arrive(w: Worker) -> void:
	if w.running:
		_fence_walked(w)
		if w.running:
			_fence_end(w)
		return
	if w.run.is_empty() or (w.run[0] as Village.FencePiece).gone:
		_fence_end(w)
		return
	w.path = _fence_line(w.run)
	w.path_i = 0
	w.target = w.path[w.path.size() - 1]
	w.running = true
	w.run_up = 0


## Walking the run: the stretch they are beside goes up as far as they
## got along it, those behind them are up. A stretch taken out of the fence
## (laid anew) ends the walk, and so does the evening (at a post).
func _fence_walked(w: Worker) -> void:
	var k := w.path_i - 1
	if w.path_i >= w.path.size():
		k = w.run.size()
	while w.run_up < mini(k, w.run.size()):
		var done: Village.FencePiece = w.run[w.run_up]
		village.put_fence(done, 1.0)
		w.run_up += 1
		if done.gone or not _working_hours(w):
			_fence_end(w)
			return
	if k < 0 or k >= w.run.size():
		return
	var p: Village.FencePiece = w.run[k]
	if p.gone:
		_fence_end(w)
		return
	var a := w.path[k]
	var leg := a.distance_to(w.path[k + 1])
	village.put_fence(p, clampf(a.distance_to(w.pos) / maxf(leg, 0.01), 0.0, 0.999))


## Done walking the fence (or stopped): on with the next turn (home after
## hours).
func _fence_end(w: Worker) -> void:
	w.running = false
	w.run = []
	if _working_hours(w):
		_next_cycle(w)
	else:
		_go(w, St.TO_HOME, w.home)


## A stretch of fence went up (or a fence was laid anew): walkers weigh it.
func _on_fence_moved(area: Rect2) -> void:
	_paths.refresh(area)


## A farm raised a field: its ground joins the walk grid (a frame later:
## the field's ground is repainted this one).
func _on_field_changed(id: int) -> void:
	if not town.owns_field(id):
		return
	if _field_cells.has(id):
		return
	_field_cells[id] = true
	_fields.append_array(_spots_in(PackedInt32Array([id]), 6))
	_build_paths.call_deferred(Land.cell_rect(gen, id))


## A farm's fields for its panel: how many (ripe of them), the most it
## raises, the field being ploughed (0..1, -1: none), whether there is room
## for another, harvests until the next is started and fresh-soil harvests
## left (_fresh_left).
func farm_info(b: PlacedBuilding) -> Dictionary:
	var rising := village.rising_field(b)
	# (Counted in slots: a whole field is Village.FIELD_SLOTS of them.)
	# (ploughed: the slots of its ripe fields - the one being ploughed counts
	# once it is done, so the panel never says 9 / 9 while ploughing.)
	var ploughed := 0
	for id in village.ripe_fields(b):
		ploughed += village.field_size(id)
	return {"fields": village.farm_slots(b), "ploughed": ploughed, "ripe": village.ripe_fields(b).size(),
		"max": Village.FARM_SLOTS, "ploughing": float(village.field_work[rising]) if rising >= 0 else -1.0,
		"room": village.field_room(b), "fence": village.fence_count(b),
		"next": maxi(_field_due(b) - int(_farm_harvests.get(b, FIELD_HARVESTS)), 0),
		"fresh": _fresh_left(b)}


## How well a camp gathers where it stands, for its panel: [1..3, words]
## (_yield_at), of the good it is after.
func camp_yield(b: PlacedBuilding) -> Array:
	if b == null or not is_instance_valid(b.node) or gen == null or not YIELD_GOODS.has(b.def_id):
		return []
	if b.def_id == "digpit":
		return iron_words(iron_left(b), "none", "left") if economy.in_play("ore") else []
	var door := _door(b)
	return _yield_at(forage_of(b) if b.def_id == "gatherers" else String(YIELD_GOODS[b.def_id]),
		Vector2(b.node.global_position.x, b.node.global_position.z),
		func(p: Vector2) -> bool: return _in_reach(door, p))


## What a building lives off that it gathers round it (camp_yield).
const YIELD_GOODS := {"gatherers": "food", "woodcamp": "wood", "fishers": "fish", "reedcamp": "reed", "healer": "herbs", "digpit": "ore"}


## The same for a `kind` of building yet to be placed at `at` in cell `id`
## (the user, 2026-12-30: "when placing a hut we can show how good the spots
## are"): [[good, 1..3, words], ...] - a gatherers' hut's for all it can
## gather. Not counted: what goes with the ground it takes, and what its
## people couldn't walk to.
func spot_yields(kind: String, id: int, at: Vector2) -> Array:
	if gen == null or not YIELD_GOODS.has(kind):
		return []
	if kind == "digpit":
		# (Iron under grass isn't given away.)
		return [["ore"] + iron_words(BogIron.left(gen, id, true), "only mud in sight", "iron")] if economy.in_play("ore") else []
	var goods: Array = [YIELD_GOODS[kind]]
	if kind == "gatherers":
		goods = FORAGES.keys().filter(func(res: String) -> bool: return forage_reason(res) == "")
	var ways: WalkPaths = null
	if kind not in ["fishers", "reedcamp"]:
		ways = WalkPaths.new()
		var far := 0.0
		for good: String in goods:
			far = maxf(far, float(YIELD_FAR.get(good, FORAGE_FAR)) * gen.settings.cell_size + 1.0)
		ways.build(gen, village, Rect2(at, Vector2.ZERO).grow(far), SPOT_STEP) # (slow ground is no matter here)
	var takes := village.site_clears(id, kind, at)
	var out := []
	for good: String in goods:
		var y := _yield_at(good, at, func(p: Vector2) -> bool: return not takes.call(p) and ways.reaches(at, p))
		if not y.is_empty():
			out.append([good, y[0], y[1]])
	return out


## Lumps of bog ore from which on a pit has much / some of it.
const IRON_MUCH := 90
const IRON_SOME := 35

## How much `n` lumps of bog ore are: [0..3, words] (as _yield_at), `none`
## said if there are none (the user, 2026-12-30: "Can we do the same for bog pit?").
static func iron_words(n: int, none: String, what: String) -> Array:
	return [0, none] if n <= 0 else [1, "little " + what] if n < IRON_SOME else [2, "some " + what] if n < IRON_MUCH else [3, "much " + what]


## The walk grid spot_yields looks on (m a point): coarse, it is made for
## every spot the cursor comes to.
const SPOT_STEP := 0.8
## How far round what counts for a good lies (cell sizes; else FORAGE_FAR).
const YIELD_FAR := {"wood": 1.1, "food": FORAGE_REACH}


## How much of `good` there is round `at`: [1..3, words], [] if it can't be
## told. Mushrooms, herbs, loose stones and trees by those in reach (`there`:
## Callable(p) -> bool, whether one counts), fish and reed by how near the
## water is (the bank they work from).
func _yield_at(good: String, at: Vector2, there: Callable) -> Array:
	var cs := gen.settings.cell_size
	if good in ["fish", "reed"]:
		# (Their bank: as Job.FISHER's spots - within 0.9 cells, else 1.4.)
		for r: Array in [[cs * 0.9, 3, "water close"], [cs * 1.4, 2, "water a walk away"]]:
			var full := 0.0
			var seen := 0
			for k in 24:
				for f: float in [0.35, 0.65, 1.0]:
					var p := at + Vector2.from_angle(TAU * k / 24.0) * float(r[0]) * f
					if _at_water(p):
						if good == "reed":
							return [r[1], r[2]]
						full += fish_left(p)
						seen += 1
			if seen > 0:
				full /= seen
				return [1, "hardly a fish left"] if full < 0.3 else [mini(r[1], 2), "fewer fish now"] if full < 0.6 else [r[1], r[2]]
		return [1, "no water near"]
	if not prop_finder.is_valid():
		return []
	var far := float(YIELD_FAR.get(good, FORAGE_FAR))
	var n := (prop_finder.call(FORAGE_KIND.get(good, "tree"), at, cs * far) as Array).filter(there).size()
	match good:
		"wood":
			return [3, "thick woods"] if n >= 12 else [2, "some trees"] if n >= 4 else [1, "few trees"]
		"food":
			return [3, "many mushrooms"] if n >= FORAGE_WOODS else [2, "a few mushrooms"] if n >= FORAGE_SOME else [1, "hardly a mushroom"]
	var what := "herbs" if good == "herbs" else "loose stones"
	return [3, "many " + what] if n >= 15 else [2, "some " + what] if n >= 5 else [1, "few " + what if n > 0 else "no " + what]


## Fresh-soil harvests left on the farm's ripe fields (FRESH_HARVESTS each).
func _fresh_left(b: PlacedBuilding) -> int:
	var n := 0
	for id in village.ripe_fields(b):
		n += maxi(FRESH_HARVESTS - int(_field_crops.get(id, 0)), 0)
	return n


## A site was laid out: a craft's building is kept at once for a master of
## the craft without a workplace (who unlocked it; the carpenters build
## their own workshop).
func _on_site_started(b: PlacedBuilding) -> void:
	if Buildings.craft_of(b.def_id) != "" and not _craft_sites.has(b):
		_craft_sites.append(b)
		_refresh_crafts()
		population_changed.emit() # (the roster)


## A site was cancelled: a crew hired for it goes back to helping, the
## master it was kept for has no workplace again.
func _on_site_cancelled(b: PlacedBuilding) -> void:
	if _craft_sites.has(b):
		_craft_sites.erase(b)
		for w in _workers:
			if w.seat == b:
				w.seat = null
		_refresh_crafts()
		population_changed.emit()
		return
	stopped.erase(b)
	broken.erase(b)
	if not _staffed.has(b):
		return
	_staffed.erase(b)
	_open_jobs = _open_jobs.filter(func(j: Array) -> bool: return j[3] != b)
	for w in _workers:
		if w.workplace != b:
			continue
		_drop_task(w)
		w.job = Job.HELPER
		w.workplace = null
		w.work = _hall()
		w.spots = PackedVector2Array()
		if w.state != St.HOME and w.state != St.TO_HOME and not _held_up(w):
			_next_cycle(w)
	population_changed.emit()


## A helper gives back the unit they reserved but did not pick up yet (or
## one in hand, to the stock), a carpenter the one lying at a site they were
## going to work in; a woodcutter / gatherer the tree / mushroom they were
## working at.
func _drop_task(w: Worker) -> void:
	_drop_log(w)
	if w.gathers != "":
		if w.carry != "":
			_hand_down(w)
		w.gathers = ""
	if w.cart != null:
		carts.let_go(w) # (the cart stays where it is)
	_end_trip(w) # (aboard: back on the bank first, the boat home)
	_drop_held(w) # (a producer's gatherings, not carried off yet)
	# A helper called away (a story errand, a new job) with a site's unit in
	# hand: it goes back on the site's list and into the stock - else the site
	# waits for it forever (the unit was taken off its list when reserved).
	if _carries(w) and not w.haul and not w.boat and w.site != null and w.carry != "" and w.carry != PERSON:
		if construction:
			construction.release(w.site, w.res, w.tree)
		_return_load(w)
		w.site = null # (given back: not a second time below)
		w.res = ""
	if w.pile != null:
		if construction and w.site != null:
			construction.release_build(w.site, w.pile)
		w.pile = null
	_unclaim(w)
	if w.haul:
		if storage:
			storage.cancel_haul(w.from if w.carry == "" else null, w.res, w.haul_n, w.into)
			if w.carry != "":
				storage.drop_loose(w.carry, w.haul_n, w.pos, w.kinds)
				w.carry = ""
		w.haul = false
		w.haul_n = 0
		w.into = null
	elif w.site != null and w.carry == "" and construction:
		construction.release(w.site, w.res, w.tree)
	elif w.boat:
		# A unit reserved for the boat but not picked up yet goes back on
		# the list (one carried is delivered first: the evening waits for it).
		var order: Dictionary = boat_orders.get(w.workplace, {})
		if w.carry == "" and w.res != "" and not order.is_empty() and int(order.queued) > 0:
			(order.need as Array).append(w.res)
		w.boat = false
	if w.job == Job.TRAINEE and w.state == St.CRAFT:
		w.drill_left = w.timer # (drilling goes on from there next time)
	if (w.smith or w.burner or w.roper) and (w.carry != "" or w.burner and not w.load.is_empty()):
		_smith_drop(w)
		w.carry = ""
	if w.bow and w.carry != "":
		_bow_drop(w)
	elif w.bow:
		w.load = {} # (only on the way to fetch it)
	w.bow = false
	w.smith = false
	w.burner = false
	w.roper = false
	w.saws = false
	w.heals = false
	w.treats = null
	w.yard = ""
	_burn_let_go(w)
	w.round = ""
	w.breath = 0.0
	w.load = {}
	w.site = null
	w.res = ""
	w.from = null
	w.tree = Vector2.INF


# ---------------------------------------------------------------------------
# Behaviour
# ---------------------------------------------------------------------------

func _process(delta: float) -> void:
	if gen == null:
		return
	var days := _days_passed()
	_check_farms(delta)
	_fish_come_back(days)
	_arrivals(days)
	_upkeep(days)
	tools.tick(days)
	_meetings(delta)
	for b: PlacedBuilding in _shunned.keys():
		_shunned[b] -= days
		if _shunned[b] <= 0.0:
			_shunned.erase(b)
	_dawn(days)
	_rescues()
	_lord_errand()
	var cam := get_viewport().get_camera_3d()
	for w in _workers:
		_think(w, delta)
		_learn(w, days)
		_animate(w, delta, cam)
		_update_fishing(w, cam)
		_sync_ghost(w)
		_update_torch(w, cam)
		_heal(w, delta)
		_update_bar(w, cam)
		_update_heart(w, delta)
		_wear_tools(w, delta, cam)
		if w.news_t > 0.0:
			w.news_t -= delta
	_call_healers(delta)
	_hire_captains(delta)
	_update_forges()
	_update_clamps(delta)
	_update_pieces()
	_update_ropewalks(delta, cam)
	_update_marker(cam)



func _working_hours(w: Worker) -> bool:
	return _by_day(w) or (w.job == Job.HEALER and _watches_over(w)) # (up at night for those in the hut)


func _by_day(w: Worker) -> bool:
	var end := float(work_end_of.call(w)) if work_end_of.is_valid() else work_end + w.shift
	return time_of_day > WORK_START + late_start + w.shift and time_of_day < end


func _think(w: Worker, delta: float) -> void:
	if w.trip != null and w.trip_step != TRIP_WALK:
		_trip_tick(w, delta) # (aboard: the boat carries them)
		return
	if w.job == Job.CAPTAIN and w.aboard:
		_helm_tick(w, delta) # (at the stern of their boat)
		return
	if w.cart != null and w.state != St.DOWN and w.state != St.CARRIED:
		carts.drive(w, delta) # (out with the ox, day and night)
		return
	if w.craft_off:
		if w.state in [St.DOWN, St.CARRIED, St.HOME, St.PUT] or _craft_walk(w, delta):
			_craft_leave(w)
		return
	var day := _working_hours(w)
	if w.state != St.HOME:
		w.doze = 0.0 # (up and about: awake)
	match w.state:
		St.HOME:
			# (Resting after a bad night: until they are up again, _heal.)
			if day and not w.resting:
				w.sprite.visible = true
				_place(w, w.home)
				_next_cycle(w)
			elif w.house == null and not w.resting:
				w.doze += delta # (lying down to sleep by the fire: _asleep)
			return
		St.TO_HOME:
			if _walk(w, delta):
				if w.fleeing:
					_rest(w) # (until whole: _heal)
					return
				w.state = St.HOME
				# Indoors - or, without a bed, out by the fire all night.
				w.sprite.visible = w.house == null
			return
		St.DOWN, St.CARRIED:
			return # (lying until someone comes; carried: moved by who carries them)
		St.TO_STORY:
			if _walk(w, delta):
				w.state = St.STORY
				w.anim = 0.0
			return
		St.STORY:
			return # (at it day and night, until story_release)
		St.FETCH, St.BRING:
			_rescue_step(w, delta)
			return
	# Evening: finish the delivery in hand, then go home - one still
	# gathering brings in what they hold first.
	if not day and w.held > 0 and w.carry == "" and w.state in [St.GATHER, St.TO_SOURCE]:
		_unclaim(w)
		_carry_off(w)
		return
	if not day and w.carry == "" and not w.saws and w.state not in [St.TO_DROP, St.PUT, St.FELL, St.TIMBER, St.PICK] \
			and not _captain_away(w):
		_drop_task(w)
		_go(w, St.TO_HOME, w.home)
		return
	# Idle helpers (waiting, or wandering by the hall) take up new work the
	# moment there is some, instead of finishing their idle round first:
	# building, else carrying loose goods into a storage. One still on the
	# way to a pile drops the haul for building work.
	if w.job == Job.HELPER and w.site == null and w.carry == "" and w.log.is_empty() \
			and (w.state == St.WAIT or w.state == St.TO_SOURCE):
		var build := construction != null and (construction.has_task(economy) or construction.has_build(BASICS))
		var recruit := not never_learn.has(w.name) and _camp_wanting_recruit(w.pos) != null
		if build or recruit or not _apprentice_wanted.is_empty() \
				or (not w.haul and _can_haul(w)):
			_drop_task(w)
			_next_cycle(w)
			return
	# Idle carpenters (those who build) go to work the moment a unit lies
	# at a site - one carrying for the sites drops that on the way to pick
	# up (not with a load in hand) - and with nothing to build take up
	# carrying the moment there is some.
	if w.job == Job.CARPENTER and _builds(w) and w.carry == "" and construction != null \
			and (w.state == St.WAIT or w.state == St.TO_SOURCE) and (w.site == null or w.helping) \
			and (construction.has_build() or (w.idle and _carry_work(w))):
		_drop_task(w)
		_next_cycle(w)
		return
	match w.state:
		St.TO_SOURCE, St.TO_WORKSHOP, St.TO_DROP:
			if w.rounded and w.round != "brew" and (w.state == St.TO_DROP or w.round != ""):
				w.owed += delta
			if _walk(w, delta):
				_arrive(w)
			elif w.running:
				if w.pile != null and w.pile.stretch != null:
					_wall_walked(w)
				else:
					_fence_walked(w)
		St.GATHER, St.CRAFT, St.WAIT, St.TIMBER, St.LEARN:
			if w.job == Job.SMITH and w.yard != "" and (w.state == St.CRAFT or w.state == St.LEARN):
				if w.state == St.CRAFT and w.yard == "pickaxe" and not _forge_hand(w):
					_task_tick(w, delta)
				_yard_tick(w, delta) # (the forge's yard: bellows, anvil, coals)
				return
			if w.burner and w.state == St.GATHER:
				_burn_tick(w, delta)
				return
			if w.state in [St.GATHER, St.CRAFT, St.LEARN] and not w.bow and not w.boat and w.job not in [Job.SMITH, Job.CARPENTER, Job.BOATWRIGHT]:
				if not _task_tick(w, delta) and w.round != "":
					w.owed += delta
					return # (between two places in the yard: no work done)
			if w.bow and w.state == St.CRAFT:
				_bow_tick(w, delta)
				return
			if w.roper and w.state == St.GATHER:
				_rope_tick(w, delta)
				return
			if w.boat and w.state == St.CRAFT:
				_boat_tick(w, delta)
			elif w.state == St.LEARN and w.craft_good not in ["", "task"]:
				_craft_tick(w, w.craft_good, 0.0, delta, true)
			# (The axe's chop sound comes with its strikes, _work_hit.)
			if w.saws:
				_saw_along(w)
			w.timer -= delta * (_drill_rate(w.workplace, w.arm) if w.state == St.CRAFT and w.job == Job.TRAINEE else 1.0)
			if w.timer <= 0.0:
				_done_working(w)
		St.FELL:
			_task_tick(w, delta)
			w.timer += delta * _work_speed(w)
			if w.timer >= FELL_TIME:
				if construction.alive(w.site):
					construction.fell_done(w.site, w.tree)
				w.site = null
				w.res = ""
				w.tree = Vector2.INF
				w.state = St.TIMBER
				w.timer = TIMBER_TIME
		St.PICK:
			# Bent down, the log comes up with them (gone from the ground).
			w.timer += delta
			if w.step == Step.TRUNK:
				_trunk_pick(w)
				return
			if w.log_at != Vector2.INF and w.timer >= PUT_DOWN + PUT_HOLD * 0.5:
				if _timber_alive(w) and timber.take_log(w.felled, w.log_at):
					w.carry = "wood"
				w.log_at = Vector2.INF
			if w.timer >= PUT_DOWN + PUT_HOLD + PUT_UP:
				if w.carry != "":
					_carry_off(w)
				else:
					_next_cycle(w) # someone else's, or cleared away
		St.PUT:
			# (w.timer runs at _put_pace: carpenters crouch, hammer and rise
			# faster - PUT_* and _hammer_time count in its time.)
			var pace := _put_pace(w)
			w.timer += delta * pace
			if w.carry != "" and w.timer >= PUT_DOWN + PUT_HOLD * 0.5:
				_set_down(w)
			# A carpenter's unit goes in as the hammering starts (the site
			# rises over it, in seconds).
			if w.pile != null and w.timer >= PUT_DOWN + PUT_HOLD * 0.5:
				construction.built(w.site, w.pile, (PUT_HOLD * 0.5 + _hammer_time(w)) / pace)
				w.pile = null
			# Each strike lands as the swing reaches the bottom frame.
			if _hammer_time(w) > 0.0:
				var strike := _hammer_time(w) / HAMMER_STRIKES
				var land := strike * (1.0 - 1.0 / HAMMER_FRAMES.size())
				for k in HAMMER_STRIKES:
					var t := PUT_DOWN + PUT_HOLD + k * strike + land
					if w.timer >= t and w.timer - delta * pace < t:
						var d := w.face - w.pos
						hammered.emit(w.pos + (d.normalized() * 0.3 if d.length() > 0.01 else Vector2.ZERO))
			if w.timer >= PUT_DOWN + PUT_HOLD + _hammer_time(w) + PUT_UP:
				w.haul = false
				w.haul_n = 0
				w.ward = null # (laid down to rest)
				w.site = null
				if _working_hours(w):
					_next_cycle(w)
				else:
					_go(w, St.TO_HOME, w.home)


## Start of a work cycle: head for the source of the job.
func _next_cycle(w: Worker) -> void:
	if w.haul:
		_drop_task(w) # (a haul still open: its load set down loose, its share freed)
	w.log = {}
	w.gathers = ""
	_drop_held(w) # (none normally: carried off before a new round)
	w.carry = ""
	w.idle = false
	w.helping = false
	w.bow = false
	w.round = ""
	w.rounded = false
	if _raise_own(w):
		return
	# Apprentices learn beside their master (or, past halfway with no
	# master, stand in: the master's round, slower).
	if w.rank == RANK_APPRENTICE and not _stands_in(w):
		_learn_cycle(w)
		return
	# More of a crew than its workplace wants now (a farm lost a field, the
	# lord stopped it): back to helping, now the load is in (_fit_crew).
	if w.workplace != null and w.craft == "" and STAFF.has(w.workplace.def_id) \
			and _crew_of(w.workplace).size() > _crew_size(w.workplace):
		_to_helping(w, false)
		_next_cycle(w)
		return
	# An apprentice asked for and no helper there to be one: this one goes.
	if _crew_may_learn(w) and not _apprentice_wanted.is_empty() and not _any_helper_learns():
		var bench := _bench_wanting_apprentice(w.pos)
		if bench != null:
			var left := w.workplace
			w.job = Job.HELPER
			w.workplace = null
			w.spots = PackedVector2Array()
			w.field = -1
			w.fence = null
			w.run = []
			w.running = false
			_make_apprentice(w, bench, false)
			_fit_crew(left) # (their place is open again)
			_next_cycle(w)
			return
	match w.job:
		Job.IDLER:
			# About the fire: a few steps, a while there.
			w.site = null
			w.idle = true
			var fire := w.haunt if w.haunt.is_finite() else town.fire_pos if town.fire_pos.is_finite() else w.work
			_go(w, St.TO_SOURCE, _paths.walkable_position(fire + Vector2.from_angle(_rng.randf() * TAU) * _rng.randf_range(1.8, 4.5)))
		Job.HELPER:
			# An apprentice asked for at a craft's building comes first (they
			# go and learn there), then a spearman queued at a training camp
			# (they go and train). Else reserve the next unit a site needs and
			# fetch it from the stock; with nothing to build, loiter by the
			# hall. Trees in a site's way come down first (Construction).
			var bench := _bench_wanting_apprentice(w.pos) if not never_learn.has(w.name) else null
			if bench != null:
				_make_apprentice(w, bench, false)
				_next_cycle(w)
				return
			# (Never the story's keepers, never_learn: they keep the village.)
			var camp := _camp_wanting_recruit(w.pos) if not never_learn.has(w.name) else null
			if camp != null:
				_make_recruit(w, camp)
				_next_cycle(w)
				return
			# A workplace short of hands: they join its crew.
			if _take_place(w):
				_next_cycle(w)
				return
			# A unit lying at a site anyone builds (left there, a carpenter's
			# or a helper's who went home): worked in.
			if w.mend == null and _take_unit(w, BASICS):
				return
			# A mend taken up, or one to take up (_mend_cycle), else carrying.
			if _mend_cycle(w):
				return
			if not _carry_cycle(w) and not _gather_by_hand(w):
				# Nothing to carry: loitering by the hall.
				w.site = null
				var a := _rng.randf() * TAU
				_go(w, St.TO_SOURCE, w.work + Vector2(cos(a), sin(a)) * _rng.randf_range(0.8, 2.5))
		Job.FARMER:
			# Now and then a stretch of the fence round the fields, else
			# the field being ploughed or a harvest.
			var run := _fence_job(w)
			w.fence = run[0] if not run.is_empty() else null
			if w.fence != null:
				w.field = -1
				_go(w, St.TO_SOURCE, _fence_line(run)[0], true)
				w.run = run
			else:
				w.field = _farm_field(w)
				_go(w, St.TO_SOURCE, _field_spot(w.field) if w.field >= 0 else w.work)
		Job.WOODCUTTER:
			# A tree in three phases: fell, cut into logs, carry them off one
			# by one (Timber). Carrying on with their tree, else one lying
			# felled already (by helpers, or left last evening), else a
			# standing one among the nearest around the camp (the clearing
			# grows out from it), stood beside; none in reach: deadwood in
			# the woods.
			var cs := gen.settings.cell_size
			if _timber_alive(w) or _claim_felled(w, w.work, cs * TIMBER_REACH, 3):
				_to_felled(w)
			elif _claim_yard_tree(w, cs * TIMBER_REACH) or _claim_prop(w, "tree", w.work, cs * 1.1, 3):
				w.step = Step.FELL
				_go(w, St.TO_SOURCE, _beside(w.prop, FELL_REACH, w.pos), true)
			else:
				_go(w, St.TO_SOURCE, _pick(w.spots, w.work))
		Job.GATHERER:
			# A mushroom near the hut (farther out if there is none close by);
			# none anywhere in reach: foraging the open ground.
			# Herbs and stones likewise, if it is those they are after.
			var cs := gen.settings.cell_size
			w.finds = forage_of(w.workplace)
			var found := _claim_find(w, cs)
			if not found and w.finds != "food":
				w.finds = "food"
				found = _claim_find(w, cs)
			if found:
				_go(w, St.TO_SOURCE, _beside(w.prop, MUSHROOM_REACH, w.pos), true)
			else:
				_go(w, St.TO_SOURCE, _pick(w.spots, w.work))
		Job.HEALER:
			# The hurt first; none: herbs for the store, else by the hut.
			w.finds = "herbs"
			if w.workplace != null and _treat_task(w):
				return
			w.heals = false
			w.treats = null
			if w.workplace == null or economy.amount("herbs") >= HERB_STORE or not _claim_find(w, gen.settings.cell_size):
				_idle(w)
			else:
				_go(w, St.TO_SOURCE, _beside(w.prop, MUSHROOM_REACH, w.pos), true)
		Job.FISHER, Job.REEDCUTTER:
			# A free boat of theirs moored at a yard near: out on the water
			# (_start_trip); else the bank by their hut.
			if not _start_trip(w):
				_go(w, St.TO_SOURCE, _shore_spot(w), true)
		Job.MASON:
			# Stone at the quarry's rim; without a quarry (or one they work
			# beside their teacher), waiting by the fire.
			if w.workplace == null:
				_idle(w)
			else:
				_go(w, St.TO_SOURCE, _pick(w.spots, w.work))
		Job.CAPTAIN:
			_captain_cycle(w)
		Job.DRIVER:
			# Out with the ox and its cart; else waiting by the station.
			if carts == null or w.workplace == null or not carts.cycle(w):
				_idle(w)
		Job.BOATWRIGHT:
			# A boat queued at the yard: fetching its materials, hammering
			# it together; else waiting by the yard (by the fire without one).
			if w.workplace == null or not _boat_task(w):
				_idle(w)
		Job.SMITH:
			# Tools at the forge: its materials fetched from the stock, the
			# bellows, the anvil, the tool to the store; with enough tools in
			# store or nothing to make one of, waiting by the forge (by the
			# fire without one).
			if w.workplace != null and _forge_hand(w):
				_smith_learn(w) # (a second smith there: the bellows and coals)
			elif w.workplace == null or not _smith_task(w):
				_idle(w)
		Job.BURNER:
			if w.workplace == null or not _burn_task(w):
				_idle(w)
		Job.ROPEMAKER:
			if w.workplace == null or not _rope_task(w):
				_idle(w)
		Job.CARPENTER:
			# The next unit lying at a site (the oldest site first), stood
			# where the helper set it down; none: helping out as the helpers
			# do (felling a site's trees, carrying for the sites), else
			# waiting by the workshop (by the fire while there is none).
			# Their workshop switched over to arms: those first; with nobody
			# else to build, by turns (BENCH_BUILDS), and whenever the bench
			# has nothing to do.
			# No new building under way at all (_builds_new): mending
			# (_mend_cycle); else carrying for the sites.
			var turn := w.build_turns > 0 and _at_bows(w) and construction != null and construction.has_build() \
				and not free_builder()
			if not turn and _bow_task(w):
				return
			var job: Array = construction.take_build(w.pos) if construction else []
			if not job.is_empty():
				w.build_turns = maxi(w.build_turns - 1, 0)
				_leave_mend(w) # (new work first: the helpers mend on)
				w.site = job[0]
				w.pile = job[1]
				w.about = _site_title(w.site)
				_go(w, St.TO_DROP, _paths.walkable_position(w.pile.stand), true)
				return
			if _builds_new():
				_leave_mend(w)
			elif _mend_cycle(w):
				return
			w.helping = true
			if not _carry_cycle(w):
				w.helping = false
				_idle(w)
		Job.SAWYER:
			if w.workplace == null or not _mill_task(w):
				_idle(w)
		Job.TRAINEE:
			# The wood for a spear (else a bow, a shield) first (from the nearest place holding
			# enough, else wait for some), then drilling at the camp.
			if broken.has(w.workplace):
				w.state = St.WAIT # (the camp: until it is mended)
				w.timer = 3.0
				return
			if w.paid:
				_go(w, St.TO_WORKSHOP, _drill_spot(w)[0], true)
				return
			var res := _kit(w.arm)
			var n := _kit_units(w.arm)
			var src: Array = storage.source(res, w.pos, w.work, n) if storage else []
			if src.is_empty() and (storage != null or economy.amount(res) < n):
				w.state = St.WAIT
				w.timer = 3.0
				return
			w.from = src[1] if not src.is_empty() else null
			_go(w, St.TO_SOURCE, src[0] if not src.is_empty() else _hall())
		_:
			_go(w, St.TO_SOURCE, _pick(w.spots, w.work))


## What villager `index` can be told to build, as Buildings.builder_of has it
## (BuildBar): anyone the basics, a craft's people their own too; children,
## the old, and who lies fallen nothing.
func trades_of(index: int) -> Array[String]:
	var out: Array[String] = []
	var w := worker(index)
	if w == null or w.job == Job.IDLER or is_down(index):
		return out
	out.append(Buildings.ANYONE)
	if w.craft != "":
		out.append(w.craft)
	return out


## The sites helpers build at themselves (Buildings.BUILT_BY).
const BASICS: Array[String] = [Buildings.ANYONE]


## The next unit lying at a new site of `trades`, to work in: `w` goes
## there. False if there is none.
func _take_unit(w: Worker, trades: Array[String]) -> bool:
	var job: Array = construction.take_build(w.pos, null, trades) if construction else []
	if job.is_empty():
		return false
	w.site = job[0]
	w.pile = job[1]
	w.about = _site_title(w.site)
	_go(w, St.TO_DROP, _paths.walkable_position(w.pile.stand), true)
	return true


## A mason or smith builds their craft's own (Buildings.BUILT_BY:
## the workplace, a mason's stone towers and walls) before their usual work: the next
## unit helpers set down there. A master, or whoever learns the craft if no
## master is left.
func _raise_own(w: Worker) -> bool:
	if w.craft == "" or w.job == Job.CARPENTER or (w.rank != RANK_MASTER and _has_master(w.craft)):
		return false
	var own: Array[String] = [w.craft]
	return _take_unit(w, own)


## The helpers' round (also a carpenter's with nothing to build: the
## user, 2026-12-15, "they could help themselves"): reserve the next unit a
## site needs and fetch it from the stock - trees in a site's way come down
## first (Construction) - else carry loose goods to a workshop that needs
## them, else into a storage. False if
## there is none of that.
func _carry_cycle(w: Worker) -> bool:
	w.haul = false
	var task: Array = construction.take_task(economy, w.pos) if construction else []
	var haul: Array = []
	if task.is_empty() and storage:
		haul = _needed_haul(w)
		if haul.is_empty() and _log_haul(w):
			return true
		if haul.is_empty():
			haul = storage.take_haul(w.pos)
		else:
			storage.reserve(haul[0], haul[1], haul[2])
	if not haul.is_empty():
		# Nothing to build: carry loose goods where they are needed, else
		# into a storage.
		w.site = null
		w.haul = true
		w.from = haul[0]
		w.res = haul[1]
		w.haul_n = haul[2]
		w.into = haul[3]
		_go(w, St.TO_SOURCE, Storage.approach(haul[0], w.pos))
	elif task.is_empty():
		return false
	else:
		_start_task(w, task)
	return true


## Off to a site's task (Construction.take_task): its tree to fell, or a
## unit to fetch for it.
func _start_task(w: Worker, task: Array) -> void:
	if task[1] == "fell":
		w.site = task[0]
		w.res = "fell"
		w.tree = task[2]
		w.about = _site_title(w.site)
		var to_site := _site_center(w.site) - w.tree
		var dir := to_site.normalized() if to_site.length() > 0.01 else Vector2.RIGHT
		_go(w, St.TO_SOURCE, _paths.walkable_position(w.tree + dir * FELL_REACH))
	else:
		w.site = task[0]
		w.res = task[1]
		if not _fetch(w):
			_drop_task(w)
			w.state = St.WAIT
			w.timer = 3.0

## Work for a carpenter helping out: a site's tree to fell, a unit a site
## needs, or loose goods to carry on.
func _carry_work(w: Worker) -> bool:
	return construction.has_task(economy) or _can_haul(w)


## Loose goods to carry on: into a storage, or to a workshop needing them.
func _can_haul(w: Worker) -> bool:
	return storage != null and (storage.can_haul() or logs.can_haul() or not _needed_haul(w).is_empty())


## Carries as a helper does (a helper, or a carpenter helping out).
func _carries(w: Worker) -> bool:
	return w.job == Job.HELPER or w.helping


## Units of `res` haulers have in hand now, on the way to a storage (still
## in the stock's count: Storage's count check).
func hauled(res: String) -> int:
	var n := 0
	for w in _workers:
		if w.haul and w.carry == res:
			n += w.haul_n
	return n


func _arrive(w: Worker) -> void:
	if not w.log.is_empty():
		_log_arrive(w)
		return
	if _carries(w):
		_helper_arrive(w)
		return
	if w.round != "" and w.state == St.TO_SOURCE:
		_start_round(w)
		return
	if w.idle and w.state == St.TO_SOURCE:
		_wait_idle(w)
		return
	if w.pile != null and w.job != Job.CARPENTER: # (_raise_own)
		_carpenter_arrive(w)
		return
	if w.smith:
		_smith_arrive(w)
		return
	if w.burner:
		_burn_arrive(w)
		return
	if w.roper:
		_rope_arrive(w)
		return
	if w.heals and w.state == St.TO_WORKSHOP:
		_treat_arrive(w)
		return
	if w.bow:
		_bow_arrive(w)
		return
	if w.rank == RANK_APPRENTICE and w.state == St.TO_SOURCE and not _stands_in(w):
		# Caught up with the master (or they went home meanwhile).
		var m := _master_of(w.seat)
		if m != null and _master_out(m):
			_learn_here(w, m)
		elif _on_their_own(w):
			_practise_here(w)
		else:
			_idle(w)
		return
	if w.job == Job.CARPENTER:
		_carpenter_arrive(w)
		return
	if w.boat:
		_boat_arrive(w)
		return
	if w.trip != null:
		_trip_board(w)
		return
	if w.job == Job.CAPTAIN:
		_captain_arrive(w)
		return
	if w.job == Job.TRAINEE:
		_recruit_arrive(w)
		return
	match w.state:
		St.TO_SOURCE:
			_start_work(w)
		St.TO_WORKSHOP:
			w.carry = ""
			w.state = St.CRAFT
			w.timer = 6.0
		St.TO_DROP:
			_put(w)


## At the source: turned toward what they work at (the tree, the mushroom, the
## water, into the pit; else side-on), the work animation from its start; a
## fisher casts the float onto the water.
func _start_work(w: Worker) -> void:
	if w.job == Job.FARMER and w.fence != null:
		_fence_arrive(w)
		return
	if w.job == Job.WOODCUTTER and w.felled != null:
		_start_timber_work(w)
		return
	if w.job == Job.DIGGER and w.held <= 0:
		w.peat = _peat_next(w.workplace)
		w.dig = dig_of(w.workplace)
	w.state = St.GATHER
	w.timer = _gather_time(w) * _rng.randf_range(0.8, 1.2) / _work_speed(w)
	w.span = w.timer
	w.anim = 0.0
	w.beat = -1
	w.water = Vector2.INF
	var side := _screen_side() * (1.0 if _rng.randf() < 0.5 else -1.0)
	w.face = w.pos + side
	match w.job:
		Job.WOODCUTTER, Job.GATHERER, Job.HEALER:
			if w.prop != Vector2.INF:
				w.face = w.prop
		Job.FISHER, Job.REEDCUTTER:
			var d := _water_dir(w.pos)
			if d != Vector2.ZERO:
				w.face = w.pos + d
				if w.job == Job.FISHER:
					w.water = _float_spot(w.pos, d)
			if w.job == Job.FISHER: # (the fewer fish, the longer the wait)
				w.timer *= lerpf(FISH_SLOW, 1.0, clampf(fish_left(_fished_at(w)) * 2.0, 0.0, 1.0))
				w.span = w.timer
		Job.DIGGER, Job.MASON:
			if w.workplace and is_instance_valid(w.workplace.node):
				w.face = Vector2(w.workplace.node.position.x, w.workplace.node.position.z)
				if w.workplace.node.has_meta("face_way"):
					w.face = w.pos + (w.workplace.node.get_meta("face_way") as Vector2)
	_turn_to(w, w.face)


## Seconds of one gathering: what the load's round in the yard takes comes
## off it, so a load takes as long as ever.
func _gather_time(w: Worker) -> float:
	if w.job == Job.WOODCUTTER and w.prop != Vector2.INF:
		return CHOP_TIME
	var t := float(_yield(w)[4])
	return _owed_off(w, t if w.job == Job.FARMER and village.field_work.has(w.field) else t - _round_off(w))


## `t` seconds of work less what they walked for the last load's round: that
## makes nobody slower than they were without it. (Never below QUICKEST.)
const QUICKEST := 0.4
func _owed_off(w: Worker, t: float) -> float:
	var off := clampf(w.owed * _work_speed(w), 0.0, t * (1.0 - QUICKEST))
	w.owed -= off / _work_speed(w)
	return t - off


func _round_off(w: Worker) -> float:
	var key := _round_for(w)
	if key == "":
		return 0.0
	return float(CraftSteps.ROUNDS[key][0]) / (2.0 if w.job == Job.WOODCUTTER else float(CARRY_LOAD))


## The round (CraftSteps.ROUNDS) the load `w` gathers goes through in their
## yard ("": none, or no yard there).
func _round_for(w: Worker) -> String:
	if w.workplace == null or _shunned.has(w.workplace) or w.job not in [Job.WOODCUTTER, Job.FARMER, Job.GATHERER, Job.FISHER, Job.REEDCUTTER, Job.DIGGER, Job.MASON, Job.HEALER]:
		return ""
	var key: String = _yield(w)[0]
	if not CraftSteps.ROUNDS.has(key) or (key == "stone" and w.job != Job.MASON):
		return ""
	return key if _yard_at(w.workplace, CraftSteps.ROUNDS[key][1][0][1]).is_finite() else ""


## Off to the yard with the load for its round; false: it goes straight on.
func _take_round(w: Worker) -> bool:
	if w.rounded or not _working_hours(w) or stopped.has(w.workplace) or broken.has(w.workplace):
		return false
	var key := _round_for(w)
	if key == "":
		return false
	if w.job == Job.WOODCUTTER and w.felled != null and timber.next_log(w.felled, w.pos) != Vector2.INF:
		return false # (the last log of a tree)
	w.rounded = true
	if w.held <= 0:
		_gathered(w)
	if w.held <= 0:
		return false
	w.carry = ""
	_unclaim(w)
	_go_round(w, key)
	return true


func _go_round(w: Worker, key: String) -> void:
	w.round = key
	if key == "reed":
		w.slot = _rack_slot(w)
	var on := _yard_at(w.workplace, CraftSteps.ROUNDS[key][1][0][1])
	if key != "brew":
		# (All the way by the yard counts, _think, less the straight way they
		# had before: to where the load is handed in.)
		var y: Array = _yield(w)
		var long := 0.0
		var from := w.pos
		for q in _way(w.pos, _drop_point(w, y[1], w.work if y[3] == "camp" else _doors.get("clan_hall", w.work))):
			long += from.distance_to(q)
			from = q
		w.into = null
		w.owed = clampf(w.owed, 0.0, 12.0) - long / speed
		if w.job != Job.WOODCUTTER: # (a part load: its round was not paid for in full)
			w.owed += maxf(float(CARRY_LOAD - w.held), 0.0) * _round_off(w) / _work_speed(w)
	if key == "stone" and w.craft_good == "task" and QuarryCrane.of(w.workplace) != null:
		_start_round(w) # (up out of the pit and along its edge to the crane: _craft_route)
		return
	_go(w, St.TO_SOURCE, _paths.walkable_position(Vector2(on.x, on.z)), true)


## Where the bundles stand to dry by each reed cutters' hut: building -> when
## each place on the rack was filled (a running number; 0: empty). A new one
## goes to an empty place, else to the oldest one's, which is dry and goes to
## the store instead: a bundle stands there for as long as it takes to tie
## the next ones.
const RACK_SLOTS := 3
## Of the time at the rack: the dry one is out, the new one stands (share).
const RACK_OUT := 0.72
const RACK_IN := 0.86
var _drying := {}
var _bundles := 0


func _rack_slot(w: Worker) -> int:
	if not _drying.has(w.workplace):
		var empty: Array[int] = []
		empty.resize(RACK_SLOTS)
		empty.fill(0)
		_drying[w.workplace] = empty
	var rack: Array[int] = _drying[w.workplace]
	var best := 0
	var least := INF
	for i in RACK_SLOTS:
		var taken := _workers.any(func(o: Worker) -> bool: return o != w and o.workplace == w.workplace and o.round == "reed" and o.slot == i)
		var when := rack[i] + (1e9 if taken else 0.0)
		if when < least:
			least = when
			best = i
	return best


## The bundles on the racks, greenest first cut (CraftSteps.show_rack).
func _update_racks() -> void:
	for b: PlacedBuilding in _drying.keys():
		if not is_instance_valid(b.node):
			_drying.erase(b)
			continue
		var rack: Array[int] = _drying[b]
		var cells := []
		for i in RACK_SLOTS:
			var newer := rack.filter(func(n: int) -> bool: return n > rack[i]).size()
			cells.append(mini(newer, 2) if rack[i] > 0 else -1)
		for w in _workers:
			if w.workplace == b and w.round == "reed" and w.state == St.GATHER:
				var share := 1.0 - w.timer / maxf(w.span, 0.01)
				if share >= RACK_OUT:
					cells[w.slot] = 0 if share >= RACK_IN else -1
		_pieces.show_rack(b, cells, func(i: int) -> Vector3: return _yard_at(b, "stand%d" % i), storage._tint if storage else Color.WHITE)


func _start_round(w: Worker) -> void:
	w.state = St.GATHER
	w.timer = float(CraftSteps.ROUNDS[w.round][0]) / _work_speed(w)
	w.span = w.timer
	w.anim = 0.0
	w.beat = -1


## The yards laid out by the workplaces (YardGen): building -> its node (null:
## no room for one).
var _yards := {}
## Yards someone was driven off by an attack: left alone for so many days yet.
const SHUN_DAYS := 0.8
var _shunned := {}
const YardGen := preload("res://scripts/core/village/yard_gen.gd")


## Lays the yards still missing, one a call.
func _lay_yards() -> void:
	if SaveGame.loading != null:
		return # (the save's own: SaveLife)
	for b: PlacedBuilding in _yards.keys():
		if not is_instance_valid(b.node):
			_yards.erase(b)
	for b in town.buildings():
		if _yards.has(b) or not YardGen.OF.has(b.def_id) or not _standing(b) or b.node.has_meta("face_spots"):
			continue
		var land := get_parent() as Land
		var door := _paths.walkable_position(_door(b))
		var trees: Array = Array(prop_finder.call("tree", door, 11.0)) if prop_finder.is_valid() else []
		# (Clear of the trees, and none before it as the camera looks now, whose
		# branches would hide it; closer if need be.)
		var cam := get_viewport().get_camera_3d()
		var front := Vector2(cam.global_basis.z.x, cam.global_basis.z.z).normalized() if cam else Vector2.ZERO
		for off: float in [1.9, 1.0, 0.9]: # (0.9: on uneven ground too)
			var before := front * (6.0 if off > 1.0 else 0.0)
			_yards[b] = village.lay_yard(b, "yard_" + b.def_id, door, func(p: Vector2) -> bool:
				return _dry(p) and (off < 1.0 or not by_nest.is_valid() or not by_nest.call(p)) and _paths.walkable_position(p).distance_to(p) < 0.5 \
					and gen.road_distance(p) > 0.9 and trees.all(func(t: Vector2) -> bool: return Geometry2D.get_closest_point_to_segment(t, p, p + before).distance_to(t) > off), off < 1.0)
			if _yards[b] != null:
				break
		if land and _yards[b] != null:
			var bare := Geometry2D.offset_polygon((_yards[b] as Node).get_meta("deco_rect"), 0.45)
			land.clear_low(bare[0])
		refresh_paths(b.cell_id)
		return


## Place `place` of `b`'s yard in the world (INF: it has none).
func _yard_at(b: PlacedBuilding, place: String) -> Vector3:
	if b == null or not is_instance_valid(b.node):
		return Vector3.INF
	if place == "hook":
		var crane := QuarryCrane.of(b)
		return crane.block_at() if crane else Vector3.INF
	if place == "banker" and QuarryCrane.of(b) != null:
		return QuarryCrane.of(b).bench_at()
	for mi: MeshInstance3D in [b.node as MeshInstance3D, _yards.get(b)]:
		if not is_instance_valid(mi) or mi.mesh == null:
			continue
		var at: Dictionary = mi.mesh.get_meta("yard", {})
		var key := "rack" if place == "beam" and at.has("rack") else place
		if not at.has(key):
			continue
		var p: Vector3 = at[key]
		var out := mi.global_transform * p
		if mi != b.node or key == "cauldron": # (laid onto the ground: Village._drape)
			out.y = gen.surface_at(Vector2(out.x, out.z)) + p.y * mi.global_basis.get_scale().y
		return out
	return Vector3.INF


## Where `w` works at something and with what motion, so that it meets it as
## the camera sees it: [name, spot (CraftSteps._spot)]; []: nothing there to
## meet (or they stand well as they are).
func _task_of(w: Worker, cam: Basis) -> Array:
	var side := float(w.craft_spot.get("side", 0.0))
	if side == 0.0:
		side = -1.0 if w.sprite.flip_h else 1.0
	var who := w
	if w.state == St.LEARN: # (beside the master at the same thing)
		who = _master_of(w.seat) if w.seat != null else null
		if who == null or who.craft_good != "task" or who.state not in [St.GATHER, St.CRAFT]:
			return []
		side = -float(who.craft_spot.get("side", 1.0))
	var others := _workers.filter(func(o: Worker) -> bool: return o != w and o.craft_good == "task" and o.craft_spot.has("at") and o.workplace == who.workplace)
	var crane := QuarryCrane.of(who.workplace) if who.round == "stone" else null
	var room := func(at: Vector3) -> float:
		var p := Vector2(at.x, at.z)
		var bad := maxf(_paths.walkable_position(p).distance_to(p) - 0.4, 0.0) + (0.0 if _dry(p) else 3.0)
		if crane != null: # (not over the pit)
			bad += crane.over_pit(p) * 4.0
		for o: Worker in others:
			if Vector2(o.craft_spot.at.x, o.craft_spot.at.z).distance_to(p) < 0.5:
				bad += 1.5
		return bad
	if who.burner:
		return _burn_spot(who, side, cam)
	var b := who.workplace
	var hit := Vector3.INF
	var kind := ""
	var bite := 1.0
	var key := ""
	var round := who.round
	if round != "":
		if who.state != St.GATHER or not CraftSteps.ROUNDS.has(round):
			return []
		var share := clampf(1.0 - who.timer / maxf(who.span, 0.01), 0.0, 1.0)
		var step := CraftSteps.round_step(round, share)
		hit = _yard_at(b, step[1] if step[1] != "stand" else "stand%d" % who.slot)
		if not hit.is_finite():
			return []
		kind = step[2]
		key = "%s/%s/%s" % [round, step[1], kind]
		match String(step[1]):
			"block":
				hit += cam.y * 5.0 * CraftSteps.PX
				bite = 0.0
			"board", "heap":
				hit += cam.y * 1.5 * CraftSteps.PX
				bite = -3.0
			"banker":
				hit += cam.y * 3.0 * CraftSteps.PX
				bite = -4.0
			"floor":
				hit += cam.y * 1.5 * CraftSteps.PX
				bite = -1.0
			"stand":
				hit += cam.y * 5.0 * CraftSteps.PX
				bite = -1.5
				key += str(who.slot)
			"rack", "beam":
				var n := clampi(int(share * 6.0), 0, 5) if round != "herbs" else int(share * 3.0) + 2
				var off := (n - 3.5) * 2.0 if round != "herbs" else float(n - 3) * CraftSteps.BUNDLE_STEP
				hit += cam.x * off * CraftSteps.PX - Vector3(0, 0.05, 0)
				key += str(n)
	elif who.state == St.FELL and who.tree != Vector2.INF:
		kind = "axe"
		hit = _trunk_at(who.tree, kind, cam)
	elif who.state == St.GATHER and who.felled != null and _timber_alive(who):
		var part := clampi(int((1.0 - who.timer / maxf(who.span, 0.01)) * 3.0), 0, 2)
		kind = "split"
		key = "cut%d" % part
		var p := who.felled.along([0.3, 0.5, 0.68][part])
		hit = Vector3(p.x, gen.surface_at(p) + who.felled.radius * 1.4, p.y)
	elif who.state == St.GATHER and who.prop != Vector2.INF:
		if who.job == Job.GATHERER or who.job == Job.HEALER:
			kind = "pick"
			hit = Vector3(who.prop.x, gen.surface_at(who.prop) + 0.1, who.prop.y)
		else:
			kind = "axe"
			hit = _trunk_at(who.prop, kind, cam)
	elif who.state == St.GATHER and who.job in [Job.DIGGER, Job.MASON] and b != null and is_instance_valid(b.node) and (b.node as MeshInstance3D).mesh.has_meta("pit"):
		# (Down in the pit: on its floor, the mason at the bed of stone there.)
		var pit: Dictionary = (b.node as MeshInstance3D).mesh.get_meta("pit")
		var xf := b.node.global_transform
		if others.any(func(o: Worker) -> bool: return o.craft_kind == "spade" and o.craft_spot.get("side", 0.0) == side):
			side = -side
		hit = xf * (pit.floor as Vector3)
		var spot := {}
		if who.job == Job.MASON:
			var bed := _yard_at(b, "cut0")
			var end := _yard_at(b, "cut1")
			if end.distance_to(w.sprite.position) < bed.distance_to(w.sprite.position):
				bed = end
			spot = CraftSteps.at_work(bed, "pickaxe", side, hit.y, func(_at: Vector3) -> float: return 0.0, cam, 0.0)
		else:
			spot = CraftSteps.at_work(hit, "spade", side, hit.y, func(_at: Vector3) -> float: return 0.0, cam, -1.5)
		var via: Array[Vector3] = []
		for q: Vector3 in pit.via:
			via.append(xf * q)
		spot["via"] = via
		spot["bank"] = xf * (pit.bank as Vector3)
		return ["pit", spot]
	elif who.state == St.CRAFT and who.job == Job.SMITH and who.yard == "pickaxe":
		var left := float(_forge_good(b).work) - float(_forge(b).work)
		kind = "dip" if left <= CraftSteps.QUENCH else "pickaxe"
		key = kind
		hit = _yard_at(b, "tub" if kind == "dip" else "anvil")
		bite = 0.0 if kind == "dip" else -1.0
	elif who.state == St.CRAFT and who.job == Job.TRAINEE and who.arm != "bow" and _drill_rate(b, who.arm) > 0.0:
		kind = "spear" if who.arm == "spear" else "axe"
		var at: Vector2 = _drill_spot(who)[1]
		hit = Vector3(at.x, gen.walk_at(at) + 0.4, at.y)
	if kind == "" or not hit.is_finite():
		return []
	var ground := gen.walk_at(Vector2(hit.x, hit.z))
	var spot := CraftSteps.at_work(hit, kind, side, ground, room, cam, bite)
	var at: Vector3 = spot.at
	at.y = gen.walk_at(Vector2(at.x, at.z))
	spot["at"] = at
	if crane != null:
		spot["crane"] = crane
	return [kind + key, spot]


## The trunk of a tree at `p`, where an axe swung level meets it.
func _trunk_at(p: Vector2, kind: String, cam: Basis) -> Vector3:
	return Vector3(p.x, gen.surface_at(p) + float(CraftSteps.TOUCH[kind][1]) * CraftSteps.PX / cam.y.y, p.y)


## How often a task's place is worked out anew (s): the camera turns.
const TASK_LOOK := 0.4


## Keeps `w` where their strokes meet what they work at (_task_of). False
## while they are on their way there.
func _task_tick(w: Worker, delta: float) -> bool:
	var cam := get_viewport().get_camera_3d()
	if cam == null or not w.sprite.visible:
		return true
	w.task_t -= delta
	if w.craft_good == "task" and not w.craft_spot.has("at"):
		w.craft_good = "" # (loaded: a place with a yard or a crane to it is not saved)
	var key := "%s%s%s%s%d" % [w.state, w.round, w.yard, w.felled, int((1.0 - w.timer / maxf(w.span, 0.01)) * 12.0)]
	if w.burner:
		key = _burn_key(w)
	if w.task_t > 0.0 and key == w.task_key and w.craft_good == "task":
		_craft_at(w, delta)
		return w.craft_way.is_empty()
	w.task_t = TASK_LOOK
	var task := _task_of(w, cam.global_basis)
	w.task_key = key
	if task.is_empty():
		if w.craft_good == "task":
			_craft_leave(w)
		return true
	_craft_to(w, "task", task[0], task[1], task[1].kind)
	_craft_at(w, delta)
	return w.craft_way.is_empty()


## One gathering at the source done: its yield joins what `w` holds (a
## farmer's harvest counts toward the farm's next field, fresh soil adds
## FRESH_BONUS).
func _gathered(w: Worker) -> void:
	var fresh := 0
	if w.job == Job.DIGGER and not w.peat and w.dig == "ore" and w.workplace:
		if _dig_iron(w.workplace):
			w.held += 1
		return
	if w.job == Job.FARMER and w.workplace:
		_farm_harvests[w.workplace] = int(_farm_harvests.get(w.workplace, 0)) + 1
		if w.field >= 0:
			var taken := int(_field_crops.get(w.field, 0))
			_field_crops[w.field] = taken + 1
			if taken < roundi(FRESH_HARVESTS * village.field_size(w.field) / float(Village.FIELD_SLOTS)):
				fresh = FRESH_BONUS # (a small field's fresh soil: so much less of it)
		# Fewer slots of fields than its farmers could work: so much less
		# (whole fields: all of it).
		var share := minf(village.farm_slots(w.workplace) / float(Village.FIELD_SLOTS * maxi(_crew_size(w.workplace), 1)), 1.0)
		if share < 1.0:
			var got := float(int(_yield(w)[2]) + fresh) * share + float(_farm_frac.get(w.workplace, 0.0))
			w.held += floori(got)
			_farm_frac[w.workplace] = got - floori(got)
			return
	if w.job == Job.FISHER:
		_take_fish(_fished_at(w), 1.0)
	w.held += int(_yield(w)[2]) + fresh


## Not a full load yet (CARRY_LOAD): on at it - again on the spot, a
## gatherer at the next mushroom near - while it is work time and they are
## still wanted at their workplace. False: off with what they hold.
func _gather_more(w: Worker) -> bool:
	if not _working_hours(w) or w.workplace == null or stopped.has(w.workplace) or broken.has(w.workplace) \
			or (STAFF.has(w.workplace.def_id) and _crew_of(w.workplace).size() > _crew_size(w.workplace)):
		return false
	match w.job:
		Job.GATHERER, Job.HEALER:
			if not _claim_prop(w, FORAGE_KIND[w.finds], w.pos, gen.settings.cell_size * 0.9, 3):
				return false
			_go(w, St.TO_SOURCE, _beside(w.prop, MUSHROOM_REACH, w.pos), true)
			return true
		Job.FISHER, Job.REEDCUTTER, Job.DIGGER, Job.MASON:
			if w.job == Job.DIGGER and w.held > 0 and not w.peat and w.dig == "ore" and iron_left(w.workplace) <= 0:
				return false # (the last of the iron: off with what there is)
			if w.job == Job.FISHER and fish_left(_fished_at(w)) < FISH_THIN:
				# (Hardly a fish left here: along the bank to a better place.)
				var on := _shore_spot(w)
				if fish_left(_cast_from(on)) > fish_left(_fished_at(w)) + 0.2:
					_go(w, St.TO_SOURCE, on, true)
					return true
			_start_work(w)
			return true
		Job.FARMER:
			if w.fence != null or (w.field >= 0 and not village.fields_of(w.workplace).has(w.field)):
				return false
			_start_work(w)
			return true
	return false


## What `w` gathered and still holds goes down loose where they stand (in
## the stock: haulers take it on) - called away before carrying it off.
func _drop_held(w: Worker) -> void:
	if w.held <= 0 or w.carry != "":
		return
	var res: String = _yield(w)[1]
	var activity := _workplace_activity(w)
	if Buildings.STORED.has(res) and storage:
		storage.deposit(res, w.held, w.pos, null, false, activity, _all_of(_yield(w)[0], w.held))
	else:
		economy.add(res, w.held, false, activity)
	w.held = 0


## Done at the source: off with the load to where it is handed in.
func _carry_off(w: Worker) -> void:
	w.round = ""
	if _take_round(w):
		return
	var y: Array = _yield(w)
	if w.held <= 0:
		_gathered(w) # (one load as it comes: a woodcutter's log)
		if w.held <= 0 and w.job in [Job.FARMER, Job.DIGGER]: # (a small field's share, not a unit yet; no iron left)
			_next_cycle(w)
			return
	w.carry = y[0]
	_go(w, St.TO_DROP, _drop_point(w, y[1], w.work if y[3] == "camp" else _doors.get("clan_hall", w.work)))


## Sawing (the user, 2026-12-30: "let's keep sawmill for planks as well as the saw
## upgrade"): a trunk (LogDrive) becomes planks, at the river's mill or, slower
## and fewer, on the trestle of an upgraded woodcamp (Buildings.UPGRADES). How
## many, sawn in how long (s; before it the trunk is heaved up, LogDrive._heave).
## No more are wanted with PLANKS_ENOUGH in stock, or with less than WOOD_FIRST
## wood (the fires', the plain buildings'). (First guesses.)
const MILL_PLANKS := 16
const MILL_TIME := 10.0
const SAWN_PLANKS := 10
const SAW_TIME := 14.0
const PLANKS_ENOUGH := 60
const WOOD_FIRST := 25
## A trunk as plain wood, when it gets nowhere.
const TRUNK_WOOD := 10
## Worker.carry with a trunk in tow, and how fast they go then.
const TRUNK := "trunk"
const TRUNK_PACE := 0.6
## What who heaves a trunk up is at.
enum Heave { NONE, WALK, BEND, PUSH }
## How far from the trestle the woodcutter stands.
const SAW_STAND := 0.5


## Whether a trunk is wanted for planks now - else the tree is all cut up.
func wants_sawn() -> bool:
	return Buildings.planks and economy.amount("planks") < PLANKS_ENOUGH and economy.amount("wood") >= WOOD_FIRST


## Why not, in words.
func why_unsawn() -> String:
	return "Planks enough: trees become wood." if economy.amount("planks") >= PLANKS_ENOUGH else "Little wood: trees become wood."


## The sawyer's round: a trunk out of the water (or off the deck), up on the
## carriage, on through the saw.
func _mill_task(w: Worker) -> bool:
	if not _standing(w.workplace):
		return false
	w.log = logs.feed(w.workplace)
	if w.log.is_empty():
		return false
	_go(w, St.TO_SOURCE, w.log.fetch, true)
	return true


## A helper off to haul a trunk from a camp to a mill. False: none to haul.
func _log_haul(w: Worker) -> bool:
	w.log = logs.take_haul(w.pos)
	if w.log.is_empty():
		return false
	w.site = null
	w.res = ""
	_go(w, St.TO_SOURCE, w.log.fetch, true)
	return true


func _log_arrive(w: Worker) -> void:
	if w.state == St.TO_SOURCE:
		# Bent down to the trunk's end (_trunk_pick).
		w.step = Step.TRUNK
		w.state = St.PICK
		w.anim = 0.0
		w.timer = 0.0
		var t: Object = w.log.get("trunk")
		w.face = w.log_at if t == null else Vector2(t.xf.origin.x, t.xf.origin.z)
		_turn_to(w, w.face)
	elif w.log.to in ["saw", "trestle"]:
		_saw_trunk(w)
	else:
		_put(w, w.log.face)


## Halfway down they have hold of it.
func _trunk_pick(w: Worker) -> void:
	if w.carry == "" and w.timer >= PUT_DOWN + PUT_HOLD * 0.5 and not w.log.is_empty():
		var cut := timber.take_trunk(w.felled) if w.log.get("trunk") == null and _timber_alive(w) else {}
		if logs.hook(w, cut):
			w.carry = TRUNK
		else:
			w.log = {}
	if w.timer < PUT_DOWN + PUT_HOLD + PUT_UP:
		return
	if w.carry == TRUNK:
		_go(w, St.TO_WORKSHOP if w.log.to in ["saw", "trestle"] else St.TO_DROP, w.log.stand, true)
	else:
		_next_cycle(w) # someone else's, or cleared away


## Up under the saw with it (LogDrive._heave), then sawing.
func _saw_trunk(w: Worker) -> void:
	var here: bool = w.workplace != null and _standing(w.workplace) and (w.log.to != "trestle" or _saws_at(w.workplace))
	if not here or not logs._all.has(w.log.get("trunk")):
		_drop_log(w)
		_next_cycle(w)
		return
	w.carry = ""
	w.saws = true
	w.state = St.CRAFT
	w.anim = 0.0
	w.beat = -1
	w.stood = w.pos
	var up := 0.0
	if w.log.to == "saw":
		up = logs.mount_mill(w.log.trunk, w, w.log.mill)
	else:
		# (On from the side its other end is on.)
		var saw := _saw_xf(w.workplace)
		var t: LOG_DRIVE.Trunk = w.log.trunk
		var on := saw.basis.x if (t.nose - t.xf.origin).dot(saw.basis.x) >= 0.0 else -saw.basis.x
		var flat := Vector2(on.x, on.z).normalized()
		up = logs.mount(t, w, saw.origin, on, true, t.length * 0.5 + 0.16, w.stood + flat * t.length * 0.5)
	w.timer = (MILL_TIME if w.job == Job.SAWYER else SAW_TIME) / _work_speed(w) + up
	w.face = w.log.face
	_turn_to(w, w.face)


## While it is sawn they go along: the sawyer pushing it on, the woodcutter
## with the cut.
func _saw_along(w: Worker) -> void:
	var t: LOG_DRIVE.Trunk = w.log.get("trunk")
	if t == null or t.ease_t < 1.0:
		return
	var out := Vector2(t.out.x, t.out.z)
	if t.fixed:
		w.face = logs.cut_at(t)
		_place(w, w.stood + out * t.length * (0.5 - t.done))
	else:
		_place(w, logs.push_on(t))
		w.face = Vector2(t.blade.x, t.blade.z)


## The trunk is let go of: in the river, at the camp, at the mill - or, the mill
## gone meanwhile, plain wood where they stand.
func _log_down(w: Worker) -> void:
	if not logs.set_down(w.log):
		_trunk_to_wood(w)
	w.log = {}
	w.held = 0
	w.carry = ""


func _trunk_to_wood(w: Worker) -> void:
	logs._free(w.log.trunk)
	if storage:
		storage.deposit("wood", TRUNK_WOOD, w.pos, null, true)


## Called away with a trunk: it stays there as plain wood; a sawyer's goes back
## on the mill's deck.
func _drop_log(w: Worker) -> void:
	if w.log.is_empty():
		return
	if (w.carry == TRUNK or w.saws) and logs._all.has(w.log.get("trunk")):
		if w.log.to != "saw" or not logs.put_back(w.log):
			_trunk_to_wood(w)
	if w.carry == TRUNK:
		w.carry = ""
	w.saws = false
	w.heave = Heave.NONE
	w.held = 0
	w.log = {}


## Woodcamp `b` saws from now on: a place for it is laid beside it (_lay_saws).
func saw_camp(b: PlacedBuilding) -> void:
	if b == null or b.def_id != "woodcamp" or b.upgrade != "" or not is_instance_valid(b.node):
		return
	b.upgrade = "saw"
	var key: String = Buildings.UPGRADES[b.def_id].mesh
	remade.emit(b, BuildingGen.mesh(key), BuildingGen.attached(key))


func _saws_at(b: PlacedBuilding) -> bool:
	return b != null and b.def_id == "woodcamp" and b.upgrade != "" and _standing(b) and SawPlace.of(b) != null


## The saw places (SawPlace) still missing by the sawing woodcamps, a saved
## game's made of what lies there.
func _lay_saws() -> void:
	for b in town.buildings():
		if b.def_id != "woodcamp" or b.upgrade == "" or not _standing(b) or SawPlace.of(b) != null:
			continue
		if SawPlace.rack_by(b) == null:
			var c := Vector2(b.node.global_position.x, b.node.global_position.z)
			var trees: Array = Array(prop_finder.call("tree", c, 12.0)) if prop_finder.is_valid() else []
			var trunks := logs._pile(b) if logs.at_camp(b) > 0 else Vector2.INF
			var ground := village.lay_saw(b, trees, func(p: Vector2) -> bool:
				return gen.road_distance(p) > 0.5 and p.distance_to(trunks) > 0.9)
			var land := get_parent() as Land
			if land:
				var area := Rect2(ground[0], Vector2.ZERO)
				for q in ground:
					area = area.expand(q)
				land.clear_plants(area.grow(0.1), func(p: Vector2) -> bool: return Geometry2D.is_point_in_polygon(p, ground))
				land._timber.clear_in(ground)
			refresh_paths(b.cell_id)
		var place := SawPlace.new()
		place.setup(b, self)


## Woodcamp `b`'s trestle: its top, x the way the boards go.
func _saw_xf(b: PlacedBuilding) -> Transform3D:
	return SawPlace.of(b).top


func _saw_spot(b: PlacedBuilding) -> Vector2:
	var p := _saw_xf(b).origin
	return Vector2(p.x, p.z)


## Where who saws there stands: on the side away from the boards.
func trestle_stand(b: PlacedBuilding) -> Vector2:
	var z := _saw_xf(b).basis.z
	return _saw_spot(b) + Vector2(z.x, z.z).normalized() * SAW_STAND


## Producers leave what they make by their workplace and the helpers carry it
## on when there is nothing to build or mend (the user, 2026-12-23: "a lower
## prio job for helper where they carry produced goods to storage or to where
## they are needed. The producers only do that themselves if produced goods
## stack up"): with STACK_UP units of it lying there a producer takes their
## load to the storage themselves - so too when a storage is hardly farther
## than the workplace (LEAVE_DETOUR, m).
const STACK_UP := 9
const LEAVE_DETOUR := 4.0
## Goods this near a workplace's door lie by it.
const LEFT_REACH := 4.0


## Whether `w`'s load of `res` is set down by their workplace, for a helper
## to carry on. (No storage has room for it: they lie there too, until they
## stack up.)
func _leaves_here(w: Worker, res: String) -> bool:
	if storage == null or w.workplace == null or not is_instance_valid(w.workplace.node) or not Buildings.STORED.has(res):
		return false
	var saw := SawPlace.of(w.workplace) if res == "planks" else null
	if saw != null: # (sawn boards always go on the pole first, as long as there is room)
		return storage.on_rack(saw.spot) + w.held <= SawPlace.HOLDS
	var door := _door(w.workplace)
	var store := storage.storage_with_room(w.pos, res)
	if store != null and w.pos.distance_to(Storage.door(store)) <= w.pos.distance_to(door) + LEAVE_DETOUR:
		return false
	return storage.lying(res, door, LEFT_REACH) < STACK_UP


## What workshop `b` could use now, less what helpers are bringing already
## (_coming): good -> units. A forge the materials of this tool and the next,
## a boatyard what the boat in progress lacks, a carpenter's workshop making
## arms the wood for one more. {} if nobody works there.
func _wanted(b: PlacedBuilding) -> Dictionary:
	var out := {}
	var craft := Buildings.craft_of(b.def_id)
	if craft not in ["smith", "boatwright", "carpenter"] or not _standing(b) \
			or not _workers.any(func(o: Worker) -> bool: return o.workplace == b and o.craft == craft):
		return out
	match craft:
		"smith":
			if not _forge_full(b):
				var cost: Dictionary = _forge_good(b).cost
				for r: String in cost:
					out[r] = 2 * int(cost[r]) - int(_forge(b).get(r, 0))
		"boatwright":
			var order: Dictionary = boat_orders.get(b, {})
			if int(order.get("queued", 0)) > 0:
				for r: String in order.need:
					out[r] = int(out.get(r, 0)) + 1
		"carpenter":
			if bench_of(b) != "":
				out = _bench_wants(b)
	for r: String in out.keys():
		out[r] = int(out[r]) - _coming(b, r)
		if int(out[r]) <= 0:
			out.erase(r)
	return out


## Units of `res` helpers are bringing to workshop `b`.
func _coming(b: PlacedBuilding, res: String) -> int:
	var n := 0
	for o in _workers:
		if o.haul and o.into == b and o.res == res:
			n += o.haul_n
	return n


## Loose goods a workshop needs, the nearest to `w`: [Pile, good, units,
## workshop] (as Storage.take_haul), nothing reserved yet - or [].
func _needed_haul(w: Worker) -> Array:
	var best := []
	var best_d := INF
	if storage == null:
		return best
	for b in town.buildings():
		var wants := _wanted(b)
		for r: String in wants:
			var pile := storage.nearest_pile(r, w.pos)
			if pile != null and w.pos.distance_to(pile.pos) < best_d:
				best_d = w.pos.distance_to(pile.pos)
				best = [pile, r, mini(Storage.HAUL_LOAD, mini(pile.available(r), int(wants[r]))), b]
	return best


## A helper's load reaches the workshop that needed it: out of the stock and
## in, as far as it can still use it; the rest lies loose there.
func _hand_in(w: Worker) -> void:
	var b := w.into
	var res := w.carry
	var n := 0
	var activity := ""
	if b != null and _standing(b):
		var most := mini(w.haul_n, economy.amount(res))
		match Buildings.craft_of(b.def_id):
			"smith":
				var f := _forge(b)
				n = clampi(2 * int((_forge_good(b).cost as Dictionary).get(res, 0)) - int(f.get(res, 0)), 0, most)
				f[res] = int(f.get(res, 0)) + n
				activity = "Forge"
			"boatwright":
				var order: Dictionary = boat_orders.get(b, {})
				if int(order.get("queued", 0)) > 0:
					n = mini((order.need as Array).count(res), most)
					for i in n:
						(order.need as Array).erase(res)
					order.got[res] = int(order.got.get(res, 0)) + n
					order.delivered = int(order.delivered) + n
				activity = "Boatbuilding"
			"carpenter":
				var k := _bench(b)
				n = clampi(int(_bench_wants(b).get(res, 0)), 0, most)
				k.got[res] = int(k.got.get(res, 0)) + n
				activity = _bench_item(k).capitalize()
	if n > 0:
		economy.take(res, n, false, activity)
	if n < w.haul_n:
		storage.drop_loose(res, w.haul_n - n, w.pos)


## Arrived with a load: bend down and set it on the ground (PUT), facing
## `face` (map position) if given.
func _put(w: Worker, face: Variant = null) -> void:
	w.state = St.PUT
	w.timer = 0.0
	w.anim = 0.0
	w.face = face if face != null else w.pos
	# Who works a unit in hammers it (a carpenter longer while teaching,
	# standing in) - a mender, or a helper at a site anyone builds, also the
	# last one they bring, where they set it down (_set_down).
	w.hammer = HAMMER_STRIKES * HAMMER_STRIKE * _put_pace(w) / _work_speed(w) if w.pile != null or _works_in(w) else 0.0
	if w.pile != null and w.site != null and w.site.strip:
		w.hammer *= Construction.PRY_TIME # (apart is quicker than together)
	if face != null:
		_turn_to(w, face)


## The load `w` brings is worked in where they set it down: a mender's at
## their mend, anyone's at a site of the basics (Construction.Site.anyones).
func _works_in(w: Worker) -> bool:
	return _carries(w) and not w.haul and w.carry != "" and w.site != null and not w.site.wall \
		and (w.mend == w.site or w.site.anyones())


## Turns the sprite toward `at` (map position) as seen by the camera (the
## put-down row bends to the right, the swing hits to the right).
func _turn_to(w: Worker, at: Vector2) -> void:
	_face(w, at, get_viewport().get_camera_3d())


func _face(w: Worker, at: Vector2, cam: Camera3D) -> void:
	if cam:
		var to := at - w.pos
		var sx := to.x * cam.global_basis.x.x + to.y * cam.global_basis.x.z
		if absf(sx) > 0.05:
			w.sprite.flip_h = sx < 0.0


## How long a worker hammers in this put-down, crouched at a unit
## (carpenters only: set as it starts, _put), counted in the put-down's
## time (_put_pace: seconds divided by it).
static func _hammer_time(w: Worker) -> float:
	return w.hammer


## How fast a put-down's time runs for `w` (St.PUT): CARPENTER_SPEED for
## carpenters, 1 for everyone else.
static func _put_pace(w: Worker) -> float:
	return CARPENTER_SPEED if w.job == Job.CARPENTER else 1.0


## The load touches the ground: into the stock, or worked into the site - or
## the one carried home is laid down to rest (_rest).
func _set_down(w: Worker) -> void:
	if not w.log.is_empty():
		_log_down(w)
		return
	if w.carry == PERSON:
		if w.ward != null and _workers.has(w.ward) and w.ward.state == St.CARRIED:
			_rest(w.ward)
		w.carry = ""
		return
	if w.gathers != "":
		_hand_down(w)
		return
	if _carries(w) and w.haul:
		# Hauled into the storage (w.haul stays set until standing up: no
		# hammering).
		if w.into != null and not Buildings.is_storage(w.into.def_id):
			_hand_in(w) # (at the workshop that needed it)
		else:
			storage.put_away(w.into, w.carry, w.haul_n, w.pos, w.kinds)
		w.into = null
	elif _carries(w):
		if construction.alive(w.site):
			# It lies there, a little toward the site, for a carpenter - the
			# mender bringing the last one works on from it (the hammering: _put).
			var d := w.face - w.pos
			var at := w.pos + (d.normalized() * 0.3 if d.length() > 0.01 else Vector2.ZERO)
			var on := _works_in(w)
			construction.deliver(w.site, w.carry, w.pos, at)
			economy.record_construction_use(w.carry, w.site.building.display_name())
			if on:
				var job := construction.take_build(w.pos, w.site)
				w.pile = job[1] if not job.is_empty() else null
				if w.pile == null:
					w.hammer = 0.0 # (more to come first: Construction.Site.ready)
		else:
			_return_load(w) # the plan was cancelled
		if w.pile == null:
			w.site = null
		w.res = ""
		w.from = null
	elif w.job == Job.SMITH and w.smith:
		_smith_set_down(w)
		return
	elif w.burner:
		_burn_set_down(w)
		return
	elif w.roper:
		_rope_set_down(w)
		return
	elif w.bow:
		_bow_set_down(w)
		return
	else:
		var y := _yield(w)
		var res: String = y[1]
		var n: int = w.held if w.held > 0 else int(y[2])
		w.held = 0
		w.fresh = 0
		if w.job == Job.DIGGER and DIGS.has(w.carry):
			res = DIGS[w.carry][1] # (what they dug, whatever the pit digs now)
		var activity := _workplace_activity(w)
		if res == "food": # (FOOD_YIELD: three quarters of it, whole ones only)
			_food_frac += n * FOOD_YIELD
			n = floori(_food_frac)
			_food_frac -= n
		if n <= 0:
			pass
		elif Buildings.STORED.has(res) and storage:
			# Into the storage as far as it has room, else loose right here.
			storage.deposit(res, n, w.pos, w.into, false, activity, _all_of(w.carry, n))
		else:
			economy.add(res, n, false, activity)
		w.into = null
		if n > 0:
			delivered.emit(res, n, w.pos)
	w.carry = ""


## `n` units of food of the kind `what` is (Storage.FOOD; none: no food).
static func _all_of(what: String, n: int) -> Array[String]:
	var out: Array[String] = []
	if Storage.FOOD.has(what):
		out.resize(n)
		out.fill(what)
	return out


## What `w` is seen carrying (CARRIED; "": nothing): reed and grain on the way
## to the yard still as they were cut, a load of food as the kind it is.
func _carried_look(w: Worker) -> String:
	if w.running and w.job in [Job.CARPENTER, Job.MASON] and w.pile != null and w.pile.res != "":
		return w.pile.res # (setting stakes: the wood for them on the shoulder)
	if w.burner and w.state == St.GATHER:
		return _burn_load(w) # (between the stack and the pile)
	if w.round == "stone" and w.state == St.TO_SOURCE:
		return "" # (the crane brings it up)
	if w.round != "" and w.held > 0 and w.state == St.TO_SOURCE:
		var raw: String = _yield(w)[0]
		return RAW.get(raw, raw)
	if w.carry == "food" and not w.kinds.is_empty():
		return Storage._most(w.kinds)
	if RAW.has(w.carry) and not w.rounded and w.job in [Job.FARMER, Job.REEDCUTTER]:
		return RAW[w.carry]
	if w.carry == TRUNK:
		return "" # (dragged along behind them: LogDrive)
	return w.carry


static func _workplace_activity(w: Worker) -> String:
	return w.workplace.display_name() if w.workplace != null else JOB_TITLES.get(w.job, "Worker")


## What `w` gathers (YIELD's entry): a bog pit's diggers what it digs
## (DIGS, set_dig).
func _yield(w: Worker) -> Array:
	if w.job == Job.DIGGER and w.workplace != null:
		return DIGS[Economy.PEAT if w.peat else w.dig]
	if w.job == Job.GATHERER:
		return FORAGES[w.finds]
	if w.carry == "planks" and w.job == Job.WOODCUTTER:
		return PLANKS_YIELD
	return YIELD[w.job]


## A load of planks (YIELD's; how many: Worker.held).
const PLANKS_YIELD := ["planks", "planks", SAWN_PLANKS, "camp", SAW_TIME]


## A new load begun at bog pit `b`: whether it is peat (PEAT_EVERY).
func _peat_next(b: PlacedBuilding) -> bool:
	if b == null or economy == null or not economy.in_play(Economy.PEAT):
		return false
	pit_loads[b] = int(pit_loads.get(b, 0)) + 1
	return int(pit_loads[b]) % PEAT_EVERY == 0


## Buildings that can produce this resource, before any deliveries arrive.
static func resource_producers(resource: String) -> PackedStringArray:
	var names := PackedStringArray()
	if resource == "planks":
		names.append(String(Buildings.UPGRADES.woodcamp.name))
	for id: String in STAFF:
		var job: int = STAFF[id][0]
		if Buildings.DEFS.has(id) and YIELD.has(job) and YIELD[job][1] == resource:
			names.append(Buildings.building_name(id))
	for d: String in DIGS:
		var name := Buildings.building_name("digpit")
		if DIGS[d][1] == resource and not names.has(name):
			names.append(name)
	if FORAGES.has(resource) and resource != "food":
		names.append(Buildings.building_name("gatherers"))
	if FORGE_GOODS.has(resource):
		names.append(Buildings.building_name("forge"))
	if resource == "nets":
		names.append(Buildings.building_name("ropewalk"))
	if BENCH.has(resource):
		names.append(Buildings.building_name("carpenter"))
	if Buildings.planks and HAND_TOOL.has(resource):
		names.append("Helpers")
	return names


## Helpers: at the stock take the reserved unit (or give the task back if
## it ran out), at the site set it down (PUT: delivered as it touches the
## ground).
func _helper_arrive(w: Worker) -> void:
	if w.gathers != "":
		if w.state == St.TO_DROP:
			_put(w, w.pos + _screen_side())
			return
		w.state = St.GATHER
		w.timer = HAND_GATHER * _rng.randf_range(0.8, 1.2) / _work_speed(w)
		w.anim = 0.0
		w.beat = -1
		_turn_to(w, w.face)
		return
	if w.haul:
		_haul_arrive(w)
		return
	match w.state:
		St.TO_SOURCE:
			if w.site == null:
				w.state = St.WAIT
				w.timer = _rng.randf_range(2.5, 5.0)
			elif not construction.alive(w.site):
				_drop_task(w)
				_next_cycle(w)
			elif w.res == "fell":
				w.state = St.FELL
				w.timer = 0.0
				w.anim = 0.0
				w.beat = -1
				w.face = w.tree
				_turn_to(w, w.tree)
			elif w.prop != Vector2.INF: # (_cut_by_hand)
				w.state = St.GATHER
				w.timer = HAND_CUT / _work_speed(w)
				w.anim = 0.0
				w.beat = -1
				w.face = w.prop
				_turn_to(w, w.prop)
			elif _take(w):
				w.carry = w.res
				w.about = _site_title(w.site)
				# Each helper its own spot around the site (never inside it).
				_go(w, St.TO_DROP, _paths.walkable_position(construction.take_spot(w.site)))
			elif not _fetch(w):
				# Someone took the last one here first and none is left.
				_drop_task(w)
				w.state = St.WAIT
				w.timer = 3.0
		St.TO_DROP:
			if w.pile != null and w.pile.stretch != null:
				_wall_arrive(w) # (a mender at a breach's stretch)
			elif w.pile != null and construction.alive(w.site):
				_put(w, w.pile.at) # (a mender at a unit lying there)
			elif construction.alive(w.site):
				_put(w, construction.face_of(w.site, w.pos))
			else:
				_return_load(w) # the plan was cancelled
				_drop_task(w)
				_next_cycle(w)


## Carpenters: by the workshop wait a while; at a unit lying at a site
## crouch and hammer it in (PUT).
func _carpenter_arrive(w: Worker) -> void:
	match w.state:
		St.TO_SOURCE:
			w.state = St.WAIT
			w.timer = _rng.randf_range(2.5, 5.0)
		St.TO_DROP:
			if w.pile != null and w.pile.stretch != null:
				_wall_arrive(w)
			elif w.pile != null and construction.alive(w.site):
				_put(w, w.pile.at)
			else:
				_drop_task(w)
				_next_cycle(w)


## A palisade's stretch (Construction.Stretch): at the wood laid down for it
## the carpenter takes it up and walks the line, from its nearer end, the
## stakes going up beside them - all the stretch in one walk, as a farmer
## does the fields' fence. At its end: the stretch is up.
func _wall_arrive(w: Worker) -> void:
	if w.running:
		_wall_walked(w)
		if w.running:
			construction.built(w.site, w.pile)
			w.pile = null
			_wall_end(w)
		return
	var st := w.pile.stretch
	if st.gone or not construction.alive(w.site):
		_wall_end(w)
		return
	construction.take_up(w.pile)
	w.path = st.line.duplicate()
	w.run = st.stakes.duplicate()
	if w.pos.distance_squared_to(w.path[-1]) < w.pos.distance_squared_to(w.path[0]):
		w.path.reverse()
		w.run.reverse()
	w.path_i = 0
	w.target = w.path[-1]
	w.running = true
	w.run_up = 0


## Walking the line: the stakes they have come to go up (or are put back, in
## a breach), a knock every few. The wall laid anew without this stretch ends
## the walk.
func _wall_walked(w: Worker) -> void:
	if w.pile == null or w.pile.stretch.gone or not construction.alive(w.site):
		_wall_end(w)
		return
	while w.run_up < mini(w.path_i, w.run.size()):
		var s: Palisades.Stake = w.run[w.run_up]
		w.run_up += 1
		if s.plan or s.hurt > 0.0:
			if s.plan:
				village.palisades.set_stake(s)
			elif village.palisades.under_ram(s.p):
				village.palisades.struck = true # (a ram at it: ordered mended again later)
			else:
				village.palisades.mend_stake(s)
			if w.run_up % WALL_KNOCK == 0:
				hammered.emit(s.p)
		if not w.running: # (called off by the last one)
			return


## Done with the stretch (or it was called off): on to the next work, home
## after hours.
func _wall_end(w: Worker) -> void:
	w.running = false
	w.run = []
	if w.pile != null:
		construction.release_build(w.site, w.pile)
		w.pile = null
	w.site = null
	if _working_hours(w):
		_next_cycle(w)
	else:
		_go(w, St.TO_HOME, w.home)


## The walk grid reaches all the palisade still to build.
func reach_walls() -> void:
	if gen == null or village == null or construction == null:
		return
	var box := _paths.bounds().grow(-2.0)
	for p in construction.wall_points():
		if not box.has_point(p):
			_build_paths()
			return


## Hauling: at the pile pick the goods up and take them to the storage, at
## the storage set them down (PUT).
func _haul_arrive(w: Worker) -> void:
	match w.state:
		St.TO_SOURCE:
			if storage.pick_up(w.from, w.res, w.haul_n):
				w.kinds = storage.taken
				w.carry = w.res
				w.from = null
				_go(w, St.TO_DROP, _paths.walkable_position(Storage.door(w.into)))
			else:
				# Gone before we got there (the pile's share is released).
				storage.cancel_haul(null, w.res, w.haul_n, w.into)
				w.haul = false
				w.into = null
				_next_cycle(w)
		St.TO_DROP:
			var c := w.into.node.global_position if w.into and is_instance_valid(w.into.node) else Vector3(w.pos.x, 0, w.pos.y)
			_put(w, Vector2(c.x, c.z))


# ---------------------------------------------------------------------------
# Boats: the boatwright builds the boats queued at the boatyard
# ---------------------------------------------------------------------------

## Queues `n` boats of `kind` (Boats.KINDS) at a boatyard (n < 0: takes the
## last queued ones off, whatever their kind; taking off the one in
## progress gives back its materials, left at the yard). Other buildings
## take no boats.
func queue_boat(b: PlacedBuilding, n := 1, kind: StringName = BOAT_KIND) -> void:
	kind = Boats.kind_of(kind)
	if b == null or Buildings.craft_of(b.def_id) != "boatwright" or not Boats.SPECS.has(kind):
		return
	if n > 0 and not boat_shortfall(b, n, kind).is_empty():
		return # can't afford them
	var order: Dictionary = boat_orders.get_or_add(b, {"queued": 0, "kinds": [], "built": 0, "need": [], "got": {}, "delivered": 0})
	var kinds: Array = order.kinds
	var was := kinds.size()
	if n > 0:
		for i in n:
			kinds.append(kind)
	else:
		for i in mini(-n, kinds.size()):
			kinds.pop_back()
	order.queued = kinds.size()
	if was == 0 and order.queued > 0:
		order.need = _boat_units(kinds[0])
		order.got = {}
		order.delivered = 0
	elif order.queued == 0 and was > 0:
		_boat_refund(b, order)
		order.need = []


## Takes the last boat of `kind` off a yard's queue (its card in the panel,
## right-clicked), wherever it stands in the queue. The one in progress
## going: what was fetched for it goes back to the store, the next one
## starts from scratch.
func unqueue_boat(b: PlacedBuilding, kind: StringName) -> void:
	var order: Dictionary = boat_orders.get(b, {})
	var kinds: Array = order.get("kinds", [])
	var at := kinds.rfind(Boats.kind_of(kind))
	if at < 0:
		return
	if at == kinds.size() - 1:
		queue_boat(b, -1)
		return
	kinds.remove_at(at)
	order.queued = kinds.size()
	if at == 0:
		_boat_refund(b, order)
		order.need = _boat_units(kinds[0])


## What was fetched for the boat in progress goes back to the store.
func _boat_refund(b: PlacedBuilding, order: Dictionary) -> void:
	var door := _door(b)
	for res: String in order.got:
		if int(order.got[res]) > 0:
			if storage and Buildings.STORED.has(res):
				storage.deposit(res, int(order.got[res]), door, null, true)
			else:
				economy.add(res, int(order.got[res]), true)
	order.got = {}
	order.delivered = 0
	order.work = 0.0


## The kind of the boat in progress at a yard's order (BOAT_KIND if none).
static func _front_kind(order: Dictionary) -> StringName:
	var kinds: Array = order.get("kinds", [])
	return kinds[0] if not kinds.is_empty() else BOAT_KIND


## A boatyard's boats for its panel: {queued, kinds (queued, front first),
## built, delivered, total, crafting, progress (of the boat in progress,
## 0..1: materials fetched, then the hammering), waiting (resource the next
## unit lacks, "" if none), builder (a boatwright works there who can build
## them: a master, or an apprentice standing in), fleet (kind -> boats of
## this yard on the water)}.
func boat_info(b: PlacedBuilding) -> Dictionary:
	var order: Dictionary = boat_orders.get(b, {})
	var total := _boat_units(_front_kind(order)).size()
	var info := {"queued": int(order.get("queued", 0)), "kinds": (order.get("kinds", []) as Array).duplicate(),
		"built": int(order.get("built", 0)), "delivered": int(order.get("delivered", 0)), "total": total,
		"crafting": false, "waiting": "", "builder": false, "fleet": {}}
	if boats:
		for bt in boats.boats_of(&"", b):
			info.fleet[bt.kind] = int(info.fleet.get(bt.kind, 0)) + 1
	var craft := float(order.get("work", 0.0))
	for w in _workers:
		if w.workplace == b and w.job == Job.BOATWRIGHT and (w.rank != RANK_APPRENTICE or _stands_in(w)):
			info.builder = true
		if w.workplace == b and w.boat and w.state == St.CRAFT:
			info.crafting = true
			craft = clampf(1.0 - w.timer / maxf(w.span, 0.01), 0.0, 1.0)
	# The boat in progress: fetching its materials is the first 60 %, the
	# hammering at the hut the rest.
	info.progress = 0.0 if info.queued <= 0 else \
		0.6 * float(info.delivered) / maxf(total, 1) + 0.4 * craft
	if info.queued > 0 and not info.crafting:
		for res: String in order.get("need", []):
			if economy.amount(res) <= 0:
				info.waiting = res
				break
	return info


## What the stock lacks to queue `n` more boats of `kind` at b, on top of
## what its queued boats still need: resource -> units missing ({} if
## affordable). Boatyards don't reserve stock, so helpers may still use it
## up.
func boat_shortfall(b: PlacedBuilding, n := 1, kind: StringName = BOAT_KIND) -> Dictionary:
	var order: Dictionary = boat_orders.get(b, {})
	var kinds: Array = order.get("kinds", [])
	var want := {}
	var all: Array = kinds.slice(1)
	for i in n:
		all.append(kind)
	for k: StringName in all:
		var cost := boat_cost(k)
		for res: String in cost:
			want[res] = int(want.get(res, 0)) + int(cost[res])
	for res: String in order.get("need", []):
		want[res] = int(want.get(res, 0)) + 1
	var out := {}
	for res: String in want:
		var short := int(want[res]) - economy.amount(res)
		if short > 0:
			out[res] = short
	return out


## What a boat of `kind` takes on this map: where there is no rope
## (Economy.left_out), two reed for each; where there are no nets, none.
func boat_cost(kind: StringName) -> Dictionary:
	var cost: Dictionary = Boats.SPECS[kind].cost if Boats.SPECS.has(kind) else BOAT_COST
	if economy != null and cost.has("nets") and not economy.in_play("nets"):
		cost = cost.duplicate()
		cost.erase("nets")
	if not cost.has("rope") or economy == null or economy.in_play("rope"):
		return cost
	cost = cost.duplicate()
	cost["reed"] = int(cost.get("reed", 0)) + ROPE_REED / ROPE_MAKES * int(cost.rope)
	cost.erase("rope")
	return cost


## One boat's materials, a unit per entry (wood, wood, reed, reed ...).
func _boat_units(kind: StringName = BOAT_KIND) -> Array:
	var out: Array = []
	var cost := boat_cost(kind)
	for res: String in cost:
		for i in int(cost[res]):
			out.append(res)
	return out


## Start of a boatwright's cycle at their yard: builds a boat if one is
## queued there - fetches the next unit there is stock of (two boatwrights
## fetch side by side), or hammers once everything is there (one of them).
## False: nothing to do (nothing queued, the last units on their way, the
## other one hammering, or no material in stock).
func _boat_task(w: Worker) -> bool:
	var order: Dictionary = boat_orders.get(w.workplace, {})
	if order.is_empty() or int(order.queued) <= 0:
		return false
	var need: Array = order.need
	if need.is_empty():
		if int(order.delivered) < _boat_units(_front_kind(order)).size():
			return false # the last units are on their way
		for o in _workers:
			if o != w and o.boat and o.workplace == w.workplace:
				return false # someone hammers it together already
		w.boat = true
		w.res = ""
		_go(w, St.TO_WORKSHOP, w.work)
		return true
	for i in need.size():
		var res: String = need[i]
		var src: Array = storage.source(res, w.pos, w.work) if storage and Buildings.STORED.has(res) else []
		if src.is_empty() and (storage and Buildings.STORED.has(res) or economy.amount(res) <= 0):
			continue
		if need.count(res) <= _coming(w.workplace, res):
			continue # (helpers are bringing the rest of it)
		need.remove_at(i)
		w.boat = true
		w.res = res
		w.from = src[1] if not src.is_empty() else null
		w.about = "boat"
		_go(w, St.TO_SOURCE, src[0] if not src.is_empty() else _doors.get("clan_hall", w.work))
		return true
	return false


func _boat_arrive(w: Worker) -> void:
	var order: Dictionary = boat_orders.get(w.workplace, {})
	var wanted := not order.is_empty() and int(order.queued) > 0
	match w.state:
		St.TO_SOURCE:
			if not wanted:
				w.boat = false
				w.res = ""
				_next_cycle(w)
				return
			var activity := "Boatbuilding"
			var ok := storage.withdraw(w.from, w.res, 1, false, activity) if w.from != null \
					else economy.take(w.res, 1, false, activity)
			if ok:
				w.carry = w.res
				w.res = ""
				w.from = null
				_go(w, St.TO_WORKSHOP, w.work)
			else:
				# Taken first by someone else: back on the list, wait a while.
				(order.need as Array).append(w.res)
				w.res = ""
				w.from = null
				w.boat = false
				w.state = St.WAIT
				w.timer = 2.0
		St.TO_WORKSHOP:
			if w.carry != "":
				if wanted:
					order.got[w.carry] = int(order.got.get(w.carry, 0)) + 1
					order.delivered = int(order.delivered) + 1
				elif storage and Buildings.STORED.has(w.carry):
					storage.deposit(w.carry, 1, w.pos, null, true) # cancelled meanwhile
				else:
					economy.add(w.carry, 1, true)
				w.carry = ""
			if wanted and (order.need as Array).is_empty() and int(order.delivered) >= _boat_units(_front_kind(order)).size():
				# Everything is there: hammer the boat together at the yard
				# (slower while teaching, standing in).
				w.state = St.CRAFT
				# (On from where it was left last evening.)
				w.span = float(Boats.SPECS[_front_kind(order)].craft) / _work_speed(w)
				w.timer = w.span * (1.0 - float(order.get("work", 0.0)))
				w.anim = 0.0
				w.beat = -1
				var c := w.workplace.node.global_position if w.workplace and is_instance_valid(w.workplace.node) else Vector3(w.pos.x, 0, w.pos.y)
				w.face = Vector2(c.x, c.z)
				_turn_to(w, w.face)
			else:
				w.boat = false
				_next_cycle(w)


## At the boat: how far it is (kept over the night), and its steps.
func _boat_tick(w: Worker, delta: float) -> void:
	var order: Dictionary = boat_orders.get(w.workplace, {})
	if order.is_empty() or int(order.queued) <= 0:
		return
	order.work = clampf(1.0 - w.timer / maxf(w.span, 0.01), 0.0, 1.0)
	_craft_tick(w, "boat", float(order.work), delta)


# ---------------------------------------------------------------------------
# A craft's steps (CraftSteps): from place to place in the yard, at each its
# own motion
# ---------------------------------------------------------------------------

## `w` at `good`, `share` of its work done (`mate`: an apprentice beside the
## master, at a place and motion of their own): on to the step's place, or at
## it there. Nothing without places in the yard's model.
func _craft_tick(w: Worker, good: String, share: float, delta: float, mate := false) -> void:
	var step: Array = CraftSteps.MATE[good] if mate else (CraftSteps.STEPS[good][CraftSteps.step_at(good, share)] as Array).slice(1)
	var part := 0
	if good == "rams" and not mate:
		part = CraftSteps.ram_part(share)
	elif good == "trebuchets" and not mate:
		part = Trebuchets.part_at(share).y
	var step_name := "%s%d" % [step[0], part]
	var spot := _craft_place(w, good, share, step, part, mate)
	if spot.is_empty():
		return
	if _craft_to(w, good, step_name, spot, step[1]):
		_craft_at(w, delta)


## `w` works at `spot` from now on, or still (`good`, `step_name`: at what);
## off to it if they are not there. False: nothing more to do with their hands.
func _craft_to(w: Worker, good: String, step_name: String, spot: Dictionary, work: String) -> bool:
	if w.craft_good != good or w.craft_name != step_name:
		w.craft_way = _craft_route(w, spot)
		w.craft_good = good
		w.craft_name = step_name
		w.craft_spot = spot
		w.anim = 0.0
		w.beat = -1
	elif spot.get("kind", "") == CraftSteps.REST:
		w.craft_kind = CraftSteps.REST # (where they stood when it slipped from their hands)
		return false
	elif (spot.at as Vector3).distance_to(w.craft_spot.at) > 0.04:
		# (The piece got shorter, or the camera turned: after it.)
		if w.craft_way.is_empty():
			if w.craft_kind not in ["push", CraftSteps.REST]: # (that one goes along with it)
				w.craft_way = _craft_route(w, spot) if spot.has("yard") or spot.has("crane") else PackedVector3Array([spot.at])
		else:
			w.craft_way[w.craft_way.size() - 1] = spot.at
		w.craft_spot = spot
	else:
		w.craft_spot = spot
	w.craft_kind = spot.get("kind", work)
	return true


## On the way to their spot, or at it.
func _craft_at(w: Worker, delta: float) -> void:
	var spot := w.craft_spot
	if not w.craft_way.is_empty():
		if _craft_walk(w, delta):
			w.anim = 0.0
			w.beat = -1
	if w.craft_way.is_empty():
		w.sprite.position = (spot.at as Vector3) + Vector3(0, 0.03, 0) + (spot.get("lift", Vector3.ZERO) as Vector3)
	var face: Vector3 = spot.face
	w.face = Vector2(face.x, face.z)


## Where `w` stands for `step` (CraftSteps.STEPS' spot and motion), so that
## the stroke meets the piece as the camera sees it.
func _craft_place(w: Worker, good: String, share: float, step: Array, part: int, mate: bool) -> Dictionary:
	var b := w.seat if mate else w.workplace
	var cam := get_viewport().get_camera_3d()
	if b == null or cam == null or not is_instance_valid(b.node):
		return {}
	var look := cam.global_basis
	if good == "boat":
		return CraftSteps.pier_spot(b, step[0], CraftSteps.WAYS.get(step[1], [step[1]]), _front_kind(boat_orders.get(b, {})), share, boats, look)
	var at := b.node.global_position
	var floor_y := gen.walk_at(Vector2(at.x, at.z))
	if mate:
		return CraftSteps.mate_spot(b, step[1], floor_y, look)
	if good == "trebuchets":
		var lies: Array = _bench(b).get("lies", [])
		return {} if lies.is_empty() else CraftSteps.trebuchet_spot(share, lies[0], lies[1], step[1], gen, look)
	if good == "rams":
		var lies: Array = _bench(b).get("lies", [])
		return {} if lies.is_empty() else CraftSteps.ram_spot(step[0], part, lies[0], lies[1], step[1], gen, look)
	return CraftSteps.bench_spot(b, good, share, step[1], step[0] != "shave", floor_y, look)


## The way there from where `w` is: along the decks, round a trunk or the
## bench, not through them.
func _craft_route(w: Worker, spot: Dictionary) -> PackedVector3Array:
	var way := CraftSteps.way(w.craft_spot, spot)
	var here := Vector2(w.sprite.position.x, w.sprite.position.z)
	var there := Vector2(spot.at.x, spot.at.z)
	if spot.has("trunk"):
		var by := CraftSteps.round_trunk(spot.trunk, here, there)
		for i in by.size():
			way.insert(i, Vector3(by[i].x, gen.walk_at(by[i]), by[i].y))
	elif spot.has("yard"): # (round the charburner's rings)
		var by := (spot.yard as CharcoalYard).way_round(here, there)
		for i in by.size():
			way.insert(i, Vector3(by[i].x, gen.walk_at(by[i]), by[i].y))
	elif spot.has("crane") and is_instance_valid(spot.crane): # (round the quarry's pit)
		var last := way.size() - 1
		var from := Vector2(way[last - 1].x, way[last - 1].z) if last > 0 else here
		var by := (spot.crane as QuarryCrane).way_round(from, there)
		for i in by.size():
			way.insert(last + i, Vector3(by[i].x, gen.walk_at(by[i]), by[i].y))
	elif spot.has("round") and w.craft_spot.has("round") and here.distance_to(there) > 0.8:
		way.insert(0, Vector3(spot.round.x, spot.at.y, spot.round.z))
	return way


## Along `craft_way`, at their walk; true at its end.
func _craft_walk(w: Worker, delta: float) -> bool:
	var left := speed * delta
	while not w.craft_way.is_empty():
		var to := w.craft_way[0] + Vector3(0, 0.03, 0)
		var gap := Vector2(to.x - w.sprite.position.x, to.z - w.sprite.position.z).length()
		if gap > left:
			w.sprite.position = w.sprite.position.lerp(to, left / gap)
			return false
		w.sprite.position = to
		left -= gap
		w.craft_way.remove_at(0)
	return true


## No longer at a craft's steps.
func _craft_leave(w: Worker) -> void:
	w.craft_good = ""
	w.craft_name = ""
	w.craft_kind = ""
	w.craft_spot = {}
	w.craft_way = PackedVector3Array()
	w.craft_off = false


## What lies on the benches and the stocks (CraftSteps).
func _update_pieces() -> void:
	if _pieces == null:
		_pieces = CraftSteps.new()
		_pieces.name = "CraftPieces"
		add_child(_pieces)
	_pieces.sweep()
	_lay_yards()
	if SaveGame.loading == null:
		_lay_saws()
	_update_lying()
	_update_racks()
	for b: PlacedBuilding in boat_orders:
		if _standing(b) and town.owns(b):
			_pieces.show_hull(b, _front_kind(boat_orders[b]), float(boat_orders[b].get("work", 0.0)), boats)
		else:
			_pieces.clear(b)
	for b: PlacedBuilding in benches:
		if _standing(b) and town.owns(b):
			var k: Dictionary = benches[b]
			_pieces.show_bench(b, k.item, float(k.work) > 0.0 or bench_short(k, k.item).is_empty(), float(k.work) / float(BENCH[k.item].work), int(k.ready),
				storage._tint if storage else Color.WHITE, gen, k.get("lies", []))
		else:
			_pieces.clear(b)


## What lies in the yards while they work on it (CraftSteps.LYING).
func _update_lying() -> void:
	var at := {}
	for w in _workers:
		var b := w.workplace
		if b == null or not _standing(b):
			continue
		if w.state == St.CRAFT and w.job == Job.SMITH and w.yard == "pickaxe" and not _forge_hand(w):
			var all := float(_forge_good(b).work)
			var done := float(_forge(b).work)
			at[b] = ["iron", 2.0 if all - done <= CraftSteps.QUENCH else done / all] # (2: off to the tub)
		elif w.state == St.GATHER and w.round != "":
			var share := clampf(1.0 - w.timer / maxf(w.span, 0.01), 0.0, 1.0)
			if w.round == "stone":
				_haul(w, share)
				if share <= 0.0 and QuarryCrane.of(b) != null:
					QuarryCrane.of(b).fetch()
			if not at.has(b) or float(at[b][1]) < share:
				at[b] = [w.round, share]
		elif w.job == Job.MASON and w.held > 0 and not at.has(b) and (w.round == "stone" or (w.state == St.GATHER and not w.rounded)):
			if QuarryCrane.of(b) != null:
				QuarryCrane.of(b).fetch()
			at[b] = ["stone", 0.0] # (broken loose, for the crane)
	for b: PlacedBuilding in at:
		_pieces.show_lying(b, at[b][0], at[b][1], func(place: String) -> Vector3: return _yard_at(b, place),
			storage._tint if storage else Color.WHITE)
	for b: PlacedBuilding in _pieces._lying.keys():
		if not at.has(b):
			_pieces.clear_lying(b)


## `w` at the rope of their quarry's crane, `share` of their round done: it goes
## on with every pull, as far as there are pulls in the time for it.
func _haul(w: Worker, share: float) -> void:
	var crane := QuarryCrane.of(w.workplace)
	var step: Array = CraftSteps.ROUNDS.stone[1][0]
	if crane == null or share >= float(step[0]) or w.craft_kind != "haul" or not w.craft_way.is_empty():
		return
	var times: Array = WORK_TIMES.haul[0]
	var cycle := 0.0
	for t: float in times:
		cycle += t
	var pulls := maxi(floori(w.span * float(step[0]) / cycle), 1)
	var down := float(times[0]) + float(times[1])
	var part := clampf((fmod(w.anim, cycle) - down) / float(times[2]), 0.0, 1.0)
	crane.haul(minf((floorf(w.anim / cycle) + part) / pulls, 1.0))


## The boat is built: one off the queue, the next one's materials listed.
func _boat_done(w: Worker) -> void:
	var order: Dictionary = boat_orders.get(w.workplace, {})
	w.boat = false
	if not order.is_empty() and int(order.queued) > 0:
		var kinds: Array = order.kinds
		var kind: StringName = kinds.pop_front() if not kinds.is_empty() else BOAT_KIND
		order.queued = kinds.size()
		order.built = int(order.built) + 1
		order.work = 0.0
		order.got = {}
		order.delivered = 0
		order.need = _boat_units(kinds[0]) if not kinds.is_empty() else []
		economy.add("boat", 1, false, _workplace_activity(w))
		# The boat goes into the water, moored by the yard.
		if boats and w.workplace and is_instance_valid(w.workplace.node):
			if (w.workplace.node as MeshInstance3D).mesh.has_meta("stocks"):
				var off := CraftSteps.hull_at(w.workplace, kind, 1.0, boats) # (as it slid off the stocks)
				boats.launch(w.workplace, kind, Vector2(off.origin.x, off.origin.z), Vector2(off.basis.z.x, off.basis.z.z).normalized())
			else:
				boats.launch(w.workplace, kind)
	_next_cycle(w)


# ---------------------------------------------------------------------------
# Boat trips: fishers row a small boat out onto the open water, reedcutters
# take one to the reed beds in the shallows - walk to the boat's landing,
# aboard, out, work there, back, and the load carried off as from the bank
# ---------------------------------------------------------------------------

## A trip's steps: walking to the landing, out on the water, at work there,
## on the way back.
const TRIP_WALK := 0
const TRIP_OUT := 1
const TRIP_WORK := 2
const TRIP_BACK := 3

## Takes a free boat of `w`'s job's kind (TRIP_KIND) moored within
## TRIP_REACH of their workplace and sets off for its landing. False: none
## free, or no water to work out there.
func _start_trip(w: Worker) -> bool:
	if boats == null or not TRIP_KIND.has(w.job) or w.workplace == null or not _working_hours(w):
		return false
	var bt := boats.free_boat(TRIP_KIND[w.job], w.work, TRIP_REACH, w.workplace)
	if bt == null:
		return false
	var from := bt.off_beach if bt.beached and bt.off_beach.is_finite() else bt.berth
	var to := _net_spot(w, from) if w.job == Job.FISHER else boats.shallows_spot(from)
	if not to.is_finite():
		return false
	bt.user = w
	w.trip = bt
	w.trip_step = TRIP_WALK
	w.trip_to = to
	w.held = 0
	_go(w, St.TO_SOURCE, _paths.walkable_position(bt.landing), true)
	return true


## At the landing: aboard, and out onto the water.
func _trip_board(w: Worker) -> void:
	var bt := w.trip
	if bt.sailing or not boats.sail(bt, w.trip_to):
		_end_trip(w)
		_go(w, St.TO_SOURCE, _shore_spot(w), true)
		return
	w.trip_step = TRIP_OUT
	w.state = St.WAIT
	w.timer = 0.0
	w.anim = 0.0


## Aboard, each frame: where the boat is; out there, at work until the haul
## is in (or the evening calls them back), then back to the landing.
func _trip_tick(w: Worker, delta: float) -> void:
	var bt := w.trip
	if not is_instance_valid(bt.node):
		_end_trip(w)
		_next_cycle(w)
		return
	w.sprite.visible = true
	w.sprite.position = boats.seat(bt, 1 if Boats.model_of(bt.kind) != &"punt" else 0)
	match w.trip_step:
		TRIP_OUT:
			if bt.arrived:
				bt.arrived = false
				w.trip_step = TRIP_WORK
				w.state = St.GATHER
				w.timer = float(TRIP_SECS[w.job]) * _rng.randf_range(0.85, 1.15) / _work_speed(w)
				w.span = w.timer
				w.anim = 0.0
				w.beat = -1
				# Side-on to the camera, over the side of the boat.
				var side := _screen_side() * (1.0 if _rng.randf() < 0.5 else -1.0)
				w.face = w.pos + side
				w.water = w.pos + side * 1.5 if w.job == Job.FISHER else Vector2.INF
				_turn_to(w, w.face)
		TRIP_WORK:
			w.timer -= delta
			if w.timer <= 0.0 or not _working_hours(w):
				# Called back early: as much as they got so far.
				var done := 1.0 - clampf(w.timer / maxf(w.span, 0.01), 0.0, 1.0)
				if w.job == Job.FISHER:
					var most := NET_HAUL if economy.in_play("nets") else int(TRIP_HAUL[w.job])
					w.held = maxi(1, _net_fish(w.pos, roundi(most * done)))
				else:
					w.held = maxi(1, roundi(float(TRIP_HAUL[w.job]) * done))
				w.water = Vector2.INF
				w.trip_step = TRIP_BACK
				w.state = St.WAIT
				# Back to their own place with it, if it has room there: a
				# fishers hut's pier, a reed camp's bank (shared boats move
				# to where they are used).
				var st: PlacedBuilding = w.workplace
				if st and Boats.STATION_CAP.has(st.def_id) and bt.yard != st and boats.has_room(st, bt):
					boats.rehome(bt, st)
				if not boats.sail(bt, bt.berth):
					_trip_landed(w)
		TRIP_BACK:
			if bt.arrived:
				_trip_landed(w)


## Back at the berth: ashore at the landing, the boat free again, the haul
## carried off.
func _trip_landed(w: Worker) -> void:
	_end_trip(w)
	if w.held > 0:
		_carry_off(w)
	elif _working_hours(w):
		_next_cycle(w)
	else:
		_go(w, St.TO_HOME, w.home)


## Ends `w`'s trip wherever it stands: aboard, they are set ashore at the
## landing and the boat goes home to its berth on its own; the boat is free.
func _end_trip(w: Worker) -> void:
	var bt := w.trip
	if bt == null:
		return
	w.trip = null
	w.water = Vector2.INF
	if bt.user == w:
		bt.user = null
	if w.trip_step != TRIP_WALK:
		_place(w, _paths.walkable_position(bt.landing))
		if w.state == St.GATHER:
			w.state = St.WAIT
		if bt.pos.distance_to(bt.berth) > 0.3 and boats:
			boats.sail(bt, bt.berth)
	bt.arrived = false
	w.trip_step = TRIP_WALK


# ---------------------------------------------------------------------------
# Captains: a transport boat (Boats.CAPTAINED) is a workplace - a free
# helper takes it on as its captain and steers it as the player orders
# (boat_order): over the water, landing on a shore (spearmen step off, the
# goods are carried down onto the bank, loose), loading from a storage or
# a loose pile by the water (carried aboard a few units at a time)
# ---------------------------------------------------------------------------

## Units a captain carries aboard / ashore at a time.
const CAPTAIN_LOAD := 4
var _hire_t := 0.0

## Every so often: a free helper becomes the captain of each transport
## boat that has none (the boat is their workplace).
func _hire_captains(delta: float) -> void:
	_hire_t -= delta
	if _hire_t > 0.0 or boats == null:
		return
	_hire_t = 1.5
	for b in boats.fleet:
		if not Boats.captained(b) or (b.captain != null and _workers.has(b.captain)):
			continue
		b.captain = null
		var best: Worker = null
		for w in _workers:
			if w.job == Job.HELPER and w.craft == "" and w.carry == "" and w.site == null and not w.haul \
					and w.trip == null and not never_learn.has(w.name) \
					and w.state in [St.WAIT, St.TO_SOURCE, St.HOME] and not _lying(w) \
					and (best == null or w.pos.distance_to(b.landing) < best.pos.distance_to(b.landing)):
				best = w
		if best == null:
			return
		best.job = Job.CAPTAIN
		best.helm = b
		best.aboard = false
		best.helm_step = ""
		best.idle = false
		best.news = "Took on the %s as its captain." % String(Boats.SPECS[b.kind].name).to_lower()
		best.news_t = 12.0
		b.captain = best
		if best.state != St.HOME:
			_next_cycle(best)
		population_changed.emit()


## A captain's boat is gone, or they are: the boat waits for another.
func _let_go_helm(w: Worker) -> void:
	if w.helm and w.helm.captain == w:
		w.helm.captain = null
	w.helm = null
	w.aboard = false
	w.helm_step = ""


## Ashore and busy with the boat's goods, or their boat lies away from its
## berth (they stay with it at night).
func _captain_away(w: Worker) -> bool:
	if w.job != Job.CAPTAIN or w.helm == null:
		return false
	return w.helm_step in ["fetch", "stow", "drop"] or not boats.at_berth(w.helm)


## Start of a captain's round: to their boat, wherever it lies by a bank.
func _captain_cycle(w: Worker) -> void:
	var b := w.helm
	if b == null or not boats.fleet.has(b):
		_let_go_helm(w)
		w.job = Job.HELPER
		_next_cycle(w)
		return
	var at := boats.landing_of(b)
	if not at.is_finite():
		at = b.landing # (out on the water without them: wait at its berth)
	w.helm_step = "board"
	_go(w, St.TO_SOURCE, _paths.walkable_position(at), true)


func _captain_arrive(w: Worker) -> void:
	var b := w.helm
	if b == null or not boats.fleet.has(b):
		_captain_cycle(w)
		return
	match w.helm_step:
		"fetch":
			var res := w.res
			var n := w.helm_n
			if res != "" and storage and storage.withdraw(w.helm_from, res, n, false, "Loading a boat"):
				w.kinds = storage.taken
				w.carry = res
				w.helm_step = "stow"
				_go(w, St.TO_SOURCE, _paths.walkable_position(boats.landing_of(b)), true)
			else:
				_load_next(w)
		"stow":
			if w.carry != "":
				b.cargo[w.carry] = int(b.cargo.get(w.carry, 0)) + w.helm_n
				if w.carry == "food":
					b.food.append_array(w.kinds)
				boats.refresh_deck(b)
			w.carry = ""
			w.helm_n = 0
			_load_next(w)
		"drop":
			if w.carry != "":
				if storage:
					storage.deposit(w.carry, w.helm_n, w.pos, null, false, "Unloading a boat", w.kinds)
				else:
					economy.add(w.carry, w.helm_n, false, "Unloading a boat")
			w.carry = ""
			w.helm_n = 0
			_unload_next(w)
		_:
			var at := boats.landing_of(b)
			if at.is_finite() and w.pos.distance_to(at) < 2.5:
				_step_aboard(w)
			else:
				w.state = St.WAIT # (not there yet: again in a moment)
				w.timer = 2.0
				w.helm_step = ""


func _step_aboard(w: Worker) -> void:
	w.aboard = true
	w.helm_step = ""
	w.carry = ""
	w.idle = false
	w.state = St.WAIT
	w.timer = 0.0


## Ashore from the boat, at its landing.
func _step_ashore(w: Worker) -> void:
	w.aboard = false
	_place(w, _paths.walkable_position(boats.landing_of(w.helm)))


## Aboard, each frame: at the stern; the player's order taken up, the boat
## sailed; landed, the spearmen step off and the goods go ashore; in the
## evening, moored at the berth with nothing aboard, home.
func _helm_tick(w: Worker, _delta: float) -> void:
	var b := w.helm
	if b == null or not boats.fleet.has(b):
		w.aboard = false
		_captain_cycle(w)
		return
	w.sprite.visible = true
	w.sprite.position = boats.seat(b, 0)
	w.state = St.WAIT
	if not b.order.is_empty() and not bool(b.order.get("started", false)):
		_start_order(b)
	if b.sailing:
		return
	if b.arrived:
		b.arrived = false
		var o := b.order
		b.order = {}
		match String(o.get("kind", "")):
			"land":
				b.landed = o.landing
				boats.unload_riders(b, b.landed)
				if boats.cargo_total(b) > 0:
					_step_ashore(w)
					_unload_next(w)
					return
			"load":
				b.landed = o.landing
				w.helm_from = o.get("target")
				_step_ashore(w)
				_load_next(w)
				return
			"home":
				b.landed = Vector2.INF
	if not _working_hours(w) and boats.at_berth(b) and b.riders.is_empty() and b.order.is_empty():
		_step_ashore(w)
		_go(w, St.TO_HOME, w.home)


## The player's order for transport boat `b` (Boats.CAPTAINED): "sail" (to
## water point `to`), "land" (on the shore by `to`: whoever is aboard steps
## off, goods are set down on the bank), "load" (from `target` - a storage
## or a loose Storage.Pile - by `to`), "dock" (at boatyard `target`: into its
## slip, else alongside; at its own: home). Waits for the captain aboard.
## False if it can't be done (no captain, no water near, no room).
func boat_order(b: Boats.Boat, kind: String, to: Vector2, target: Variant = null) -> bool:
	if not can_order(b, kind, to):
		return false
	b.order = {"kind": kind, "to": to, "target": target}
	var w: Worker = b.captain
	if w.aboard:
		_start_order(b)
	return true


## Whether boat_order(b, kind, to) would be taken (the cursor asks it).
func can_order(b: Boats.Boat, kind: String, to: Vector2) -> bool:
	if not Boats.captained(b) or b.captain == null:
		return false
	if kind == "load" and boats.cargo_room(b) <= 0:
		return false
	if kind == "dock":
		var yard := boats.yard_at(to, 0.5)
		return yard != null and not boats.dock(b, yard, false).is_empty()
	# (No water near enough to land there, or no way to it over the water.)
	var stop := boats.shore_stop(b, to) if kind != "sail" else [to]
	return not stop.is_empty() and not boats.water_path(b.pos, stop[0]).is_empty()


func _start_order(b: Boats.Boat) -> void:
	var o := b.order
	o.started = true
	var to: Vector2 = o.to
	match String(o.kind):
		"sail":
			o.kind = "home" if to.distance_to(b.berth) < 2.0 else "sail"
			if not boats.sail(b, to):
				b.order = {}
				return
		"dock":
			var yard: PlacedBuilding = o.get("target")
			if yard == null or not is_instance_valid(yard.node):
				yard = boats.yard_at(to, 0.5)
			if yard == b.yard:
				o.kind = "home"
			var spot := boats.dock(b, yard) if yard else []
			if spot.is_empty():
				b.order = {}
				return
			if yard != b.yard:
				o.kind = "land"
				o.landing = spot[1]
		"land", "load":
			var stop := boats.shore_stop(b, to)
			if stop.is_empty() or not boats.sail(b, stop[0], stop[2]):
				b.order = {}
				return
			o.landing = stop[1]
	b.landed = Vector2.INF


## Loading: the next units from the place (most of what it has, as much as
## there is room for), or - full, or nothing left - aboard again.
func _load_next(w: Worker) -> void:
	var b := w.helm
	var place: Variant = w.helm_from
	var room := boats.cargo_room(b)
	var pick := ""
	var most := 0
	if storage and room > 0 and place != null and _working_hours(w) and b.order.is_empty():
		var items: Dictionary = {}
		if place is PlacedBuilding and is_instance_valid((place as PlacedBuilding).node):
			items = storage.contents(place)
		elif place is Storage.Pile and storage.has_pile(place):
			for r: String in (place as Storage.Pile).items:
				items[r] = (place as Storage.Pile).available(r)
		for r: String in items:
			if int(items[r]) > most:
				most = int(items[r])
				pick = r
	if pick == "":
		w.helm_from = null
		w.helm_step = "board"
		_go(w, St.TO_SOURCE, _paths.walkable_position(boats.landing_of(b)), true)
		return
	w.res = pick
	w.helm_n = mini(mini(CAPTAIN_LOAD, most), room)
	w.helm_step = "fetch"
	var at: Vector2 = Storage.door(place) if place is PlacedBuilding else Storage.approach(place, w.pos)
	_go(w, St.TO_SOURCE, at, true)


## Unloading: the next units off the deck, set down loose on the bank a
## little inland; the deck empty, aboard again.
func _unload_next(w: Worker) -> void:
	var b := w.helm
	for r: String in Buildings.STORED:
		var n := int(b.cargo.get(r, 0))
		if n <= 0:
			continue
		var k := mini(n, CAPTAIN_LOAD)
		b.cargo[r] = n - k
		if int(b.cargo[r]) <= 0:
			b.cargo.erase(r)
		if r == "food":
			w.kinds = b.food.slice(0, k)
			b.food = b.food.slice(k)
		boats.refresh_deck(b)
		w.carry = r
		w.helm_n = k
		w.helm_step = "drop"
		var land := boats.landing_of(b)
		var inland := (land - b.pos).normalized()
		_go(w, St.TO_SOURCE, _paths.walkable_position(land + inland * 1.6))
		return
	w.helm_step = "board"
	_go(w, St.TO_SOURCE, _paths.walkable_position(boats.landing_of(b)), true)


## What a captain is up to (their panel's story).
func _captain_line(w: Worker, v: int) -> String:
	var b := w.helm
	if b == null:
		return "Looking for a boat to captain."
	var boat := "the " + String(Boats.SPECS[b.kind].name).to_lower()
	if w.aboard:
		if b.sailing:
			return _variant(["At the helm of %s, under way." % boat, "Steering %s across the water." % boat], v)
		return _variant(["Aboard %s, waiting for orders." % boat, "At the stern of %s, ready to cast off." % boat], v)
	match w.helm_step:
		"fetch":
			return "Fetching goods to load onto %s." % boat
		"stow":
			return "Carrying %s aboard %s." % [LOADS.get(w.carry, "a load"), boat]
		"drop":
			return "Unloading %s onto the bank." % boat
		"board":
			return "Off to %s." % boat
	return "Captain of %s." % boat


# ---------------------------------------------------------------------------
# The forge: the smith makes tools, or battle-axes
# ---------------------------------------------------------------------------

## What one tool takes (the smith fetches it from the stock: bog ore from a
## bog pit, peat for the heat: the user, 2026-12-25), seconds of strokes at the anvil for one,
## and how many tools the store holds before the smith rests.
const TOOL_COST := {"ore": 1, Economy.PEAT: 1}
const FORGE_WORK := 9.0
const TOOL_CAP := 10
## What a forge makes: tools; upgraded to a weapon smithy (arm_forge, the
## user, 2026-12-27; where there are axemen, `archery`) battle-axes or, picked
## in its panel (set_forge), still tools (the user, 2026-12-28). Tools take peat for the heat (a pit digging ore yields two of it to
## one peat), battle-axes coal - peat on a map without coal (forge_good). `cap`: the store
## holds that many, then the smith rests; 0: no end (the user, 2026-12-22).
const FORGE_GOODS := {
	"tools": {"cost": TOOL_COST, "work": FORGE_WORK, "cap": TOOL_CAP, "one": "a tool", "many": "tools"},
	"battle_axes": {"cost": {"ore": 2, "coal": 1}, "work": 14.0, "cap": 0, "one": "a battle-axe", "many": "battle-axes"},
}
## The smith at the bellows before the anvil (no apprentice working them):
## seconds of it; bends over the lever a second (each one flares the coals).
const PUMP_TIME := Vector2(2.5, 4.0)
const PUMP_RATE := 0.75
## Strokes in a bout at the anvil and the breath after one (s).
const BOUT := Vector2i(4, 7)
const BREATH := Vector2(1.2, 2.2)
## The apprentice's round in the yard (_smith_learn): at the bellows (s),
## shovelling peat, feeding it onto the coals - the steps in that order.
const YARD_PUMP := Vector2(5.0, 9.0)
const YARD_SHOVEL := 2.6
const YARD_STOKE := 1.4
enum Yard { PUMP, SHOVEL, STOKE }
## Within this far of a spot in the yard they walk straight to it (the
## forge's spots lie inside its footprint, which the paths keep off).
const YARD_STRAIGHT := 2.5
## Sparks spring off the anvil's face this far up.
const SPARK_LIFT := 0.06


## A forge's work (forges): its materials in, the strokes struck, the
## tools made.
func _forge(b: PlacedBuilding) -> Dictionary:
	return forges.get_or_add(b, {"ore": 0, Economy.PEAT: 0, "work": 0.0, "made": 0, "ready": 0,
		"item": ToolWear.RES})


## The FORGE_GOODS good forge `b` is to make.
func forge_of(b: PlacedBuilding) -> String:
	if b == null or b.upgrade == "":
		return ToolWear.RES
	return String(_forge(b).get("makes", "battle_axes"))


## Weapon smithy `b` makes `item` (a FORGE_GOODS good) from now on: what is
## begun on the anvil is finished first, what lies there taken to the store.
func set_forge(b: PlacedBuilding, item: String) -> void:
	if b != null and b.def_id == "forge" and b.upgrade != "" and FORGE_GOODS.has(item):
		_forge(b)["makes"] = item


## Forge `b` is a weapon smithy now: another model, its fire under the taller
## chimney; what is begun on the anvil is finished first.
func arm_forge(b: PlacedBuilding) -> void:
	if b == null or b.def_id != "forge" or b.upgrade != "" or not is_instance_valid(b.node):
		return
	b.upgrade = "arms"
	var key: String = Buildings.UPGRADES[b.def_id].mesh
	remade.emit(b, BuildingGen.mesh(key), BuildingGen.attached(key))
	if _forge_fires.has(b):
		(_forge_fires[b] as Node).queue_free()
		_forge_fires.erase(b)
	_light_forge(b)


## FORGE_GOODS' entry of `item` as it is made on this map: without coal
## (Economy.left_out) peat does.
func forge_good(item: String) -> Dictionary:
	var good: Dictionary = FORGE_GOODS[item]
	if not good.cost.has("coal") or economy.in_play("coal"):
		return good
	good = good.duplicate(true)
	good.cost[Economy.PEAT] = good.cost.coal
	good.cost.erase("coal")
	return good


## The good in hand at forge `b`, or lying ready there - the one asked for
## once there is none.
func _forge_item(b: PlacedBuilding) -> String:
	var f := _forge(b)
	if float(f.work) <= 0.0 and int(f.ready) == 0:
		f.item = forge_of(b)
	return f.item


func _forge_good(b: PlacedBuilding) -> Dictionary:
	return forge_good(_forge_item(b))


## The store (and what lies ready at forge `b`) holds enough of its good
## (never, for a good without a cap).
func _forge_full(b: PlacedBuilding) -> bool:
	var cap := int(_forge_good(b).cap)
	return cap > 0 and economy.amount(_forge_item(b)) + _ready_tools(b) >= cap


## Tools made at forge `b` and lying by the anvil until the smith carries
## them to the store (CARRY_LOAD at a time: _tool_done).
func _ready_tools(b: PlacedBuilding) -> int:
	return int(_forge(b).get("ready", 0))


## Whether forge `b` can make another tool now: the store (and what lies
## ready at the forge) under TOOL_CAP, and its materials in or in stock.
func _forge_more(b: PlacedBuilding) -> bool:
	var f := _forge(b)
	if _forge_full(b) or _forge_item(b) != forge_of(b):
		return false
	var cost: Dictionary = _forge_good(b).cost
	for r: String in cost:
		var need := int(cost[r]) - int(f.get(r, 0))
		if need > 0 and economy.amount(r) < need:
			return false
	return true


## Whether forge `b` has what the next tool takes.
func _forge_ready(b: PlacedBuilding) -> bool:
	var f := _forge(b)
	var cost: Dictionary = _forge_good(b).cost
	for r: String in cost:
		if int(f.get(r, 0)) < int(cost[r]):
			return false
	return true


## The forge's spots (map positions, from its model's meta,
## forge_gen.gd): smith (at the anvil), blower (at the bellows), bellows (the
## lever), coaler (by the charcoal), coal, stoker (before the hearth),
## hearth; anvil3 the anvil's face (world space). {} if `b` has none.
func _forge_spots(b: PlacedBuilding) -> Dictionary:
	if b == null or not is_instance_valid(b.node):
		return {}
	var mi := b.node as MeshInstance3D
	if mi == null or mi.mesh == null or not mi.mesh.has_meta("anvil"):
		return {}
	var xf := mi.global_transform
	var out := {"anvil3": xf * (mi.mesh.get_meta("anvil") as Vector3)}
	for k: String in ["smith", "blower", "bellows", "coaler", "coal", "stoker", "hearth"]:
		var p: Vector3 = xf * (mi.mesh.get_meta(k) as Vector3)
		out[k] = Vector2(p.x, p.z)
	return out


## A forge for its panel: {makes: the good asked for, item: the one in hand,
## stock: of `makes` in store, cap: of it, made: goods made here, progress: the tool in hand (0..1, its strokes), making: a
## smith at it now (the bellows or the anvil), waiting: "ore" / "turf" (the
## stock has none of what the next tool still lacks), "full" (the store
## holds its cap: they rest) or "", smith: one works here who can make
## them (a master, or an apprentice standing in), got: {ore, turf} in}.
func forge_info(b: PlacedBuilding) -> Dictionary:
	var f := _forge(b)
	var makes := forge_of(b)
	var good := _forge_good(b)
	var info := {"makes": makes, "item": String(f.item), "stock": economy.amount(makes), "cap": int(forge_good(makes).cap), "made": int(f.made), "ready": _ready_tools(b),
		"progress": clampf(float(f.work) / float(good.work), 0.0, 1.0), "making": false, "waiting": "", "smith": false,
		"got": {"ore": int(f.ore), Economy.PEAT: int(f[Economy.PEAT])}}
	for w in _workers:
		if w.workplace == b and w.job == Job.SMITH and (w.rank != RANK_APPRENTICE or _stands_in(w)):
			info.smith = true
			if w.state == St.CRAFT and w.yard != "":
				info.making = true
	if not info.making and float(f.work) <= 0.0 and _forge_full(b):
		info.waiting = "full"
	elif not _forge_ready(b):
		for r: String in good.cost:
			if int(f.get(r, 0)) < int(good.cost[r]) and economy.amount(r) < int(good.cost[r]) - int(f.get(r, 0)):
				info.waiting = r
				break
	return info


## Start of a smith's round at their forge: a tool to make if the store
## holds fewer than its cap - with its materials in, to the bellows (unless
## their apprentice works them) and the anvil; else off to the nearest place
## holding what is missing. False: nothing to do (enough tools, or none of
## what is missing in stock).
func _smith_task(w: Worker) -> bool:
	var b := w.workplace
	var f := _forge(b)
	var cost: Dictionary = _forge_good(b).cost
	# Goods lying ready: to the store once there are CARRY_LOAD, the store
	# runs low, or no more can be made now.
	var ready := _ready_tools(b)
	if ready > 0 and float(f.work) <= 0.0 \
			and (ready >= CARRY_LOAD or (tools.is_low() and _forge_item(b) == ToolWear.RES) or not _forge_more(b)):
		_smith_carry(w)
		return true
	if _forge_ready(b):
		if float(f.work) <= 0.0 and _forge_full(b):
			return false # (enough in store: rest)
		_smith_to_work(w)
		return true
	if _forge_full(b):
		return false
	for r: String in cost:
		var need := int(cost[r]) - int(f.get(r, 0))
		if need <= 0 or need <= _coming(b, r): # (in, or helpers are bringing it)
			continue
		var src: Array = storage.source(r, w.pos, w.work, need) if storage and Buildings.STORED.has(r) else []
		if src.is_empty() and (storage != null or economy.amount(r) < need):
			continue
		w.smith = true
		w.idle = false
		w.yard = ""
		w.res = r
		w.from = src[1] if not src.is_empty() else null
		_go(w, St.TO_SOURCE, src[0] if not src.is_empty() else _hall())
		return true
	return false


## The materials in: to the bellows first (none at them - their apprentice
## works them, or a tool is begun already), else on at the anvil.
func _smith_to_work(w: Worker) -> void:
	var sp := _forge_spots(w.workplace)
	if sp.is_empty():
		_idle(w)
		return
	if float(_forge(w.workplace).work) <= 0.0 and _bellows_boy(w.workplace) == null:
		w.forge_step = Yard.PUMP
		_yard_walk(w, sp.blower, "pump", sp.bellows)
	else:
		_yard_walk(w, sp.smith, "pickaxe", Vector2(sp.anvil3.x, sp.anvil3.z))


## The one working the forge's bellows and coals (null: none): its
## apprentice, or a smith taught there working beside their teacher.
func _bellows_boy(b: PlacedBuilding) -> Worker:
	for w in _workers:
		if w.workplace == b and w.smith and _forge_hand(w) and w.yard != "" \
				and (w.state == St.LEARN or w.state == St.CRAFT or w.state == St.TO_WORKSHOP):
			return w
	return null


## Whether smith `w` is the forge's hand, not its smith: an apprentice
## learning (not standing in), or a master working beside the one whose
## seat it is (taught there, no forge of their own yet) - the bellows and
## the coals (_smith_learn); the anvil is the seat's master's.
func _forge_hand(w: Worker) -> bool:
	if w.rank == RANK_APPRENTICE:
		return not _stands_in(w)
	var m := _master_of(w.workplace)
	return m != null and m != w


## Off across the forge's yard to `to`, to work there at `kind` facing
## `face` on arrival (_yard_start): straight when near (the spots lie in
## the footprint the paths keep off), else along the paths and in.
func _yard_walk(w: Worker, to: Vector2, kind: String, face: Vector2) -> void:
	w.smith = true
	w.idle = false
	if w.craft_good == "task":
		_craft_leave(w)
	w.yard = kind
	w.face = face
	if w.pos.distance_to(to) < YARD_STRAIGHT:
		w.running = false
		w.state = St.TO_WORKSHOP
		w.target = to
		w.path = PackedVector2Array([to])
		w.path_i = 0
	else:
		_go(w, St.TO_WORKSHOP, to, true)


## At a spot in the yard: the work there begins - a master's (or one
## standing in) is the forge's own (CRAFT), an apprentice's learning
## (LEARN, for its step's time).
func _yard_start(w: Worker) -> void:
	w.anim = 0.0
	w.beat = -1
	w.breath = 0.0
	_turn_to(w, w.face)
	if _forge_hand(w):
		if w.rank == RANK_APPRENTICE:
			w.seated = true
		w.state = St.LEARN if w.rank == RANK_APPRENTICE else St.CRAFT
		match w.forge_step:
			Yard.SHOVEL:
				w.timer = YARD_SHOVEL
			Yard.STOKE:
				w.timer = YARD_STOKE
			_:
				w.timer = _rng.randf_range(YARD_PUMP.x, YARD_PUMP.y)
		return
	w.state = St.CRAFT
	if w.yard == "pump":
		w.timer = _rng.randf_range(PUMP_TIME.x, PUMP_TIME.y)
	else:
		w.bout = _rng.randi_range(BOUT.x, BOUT.y)


## At work in the yard: the anvil's strokes add up toward the tool (not
## while catching breath); the bellows and the apprentice's steps run for
## their time, then on to the next.
func _yard_tick(w: Worker, delta: float) -> void:
	var hand := _forge_hand(w)
	if w.state == St.CRAFT and w.yard == "pickaxe" and not hand:
		if w.breath > 0.0:
			w.breath -= delta
			return
		var f := _forge(w.workplace)
		f.work = float(f.work) + delta * _work_speed(w)
		if float(f.work) >= float(_forge_good(w.workplace).work):
			_tool_done(w)
		return
	w.timer -= delta
	if w.timer > 0.0:
		return
	if hand:
		_next_cycle(w) # (the hand's next step: _smith_learn)
		return
	# Done at the bellows: on to the anvil.
	var sp := _forge_spots(w.workplace)
	if sp.is_empty():
		_next_cycle(w)
	else:
		_yard_walk(w, sp.smith, "pickaxe", Vector2(sp.anvil3.x, sp.anvil3.z))


## The frame of the yard's work now (advanced by `delta`): bent over the
## bellows' lever and up again (each bend flares the coals), the anvil's
## strokes (standing to catch breath between bouts), the shovel.
func _yard_frame(w: Worker, delta: float) -> int:
	if w.yard == "pump":
		if _rows <= ROW_PUT:
			return 0
		w.anim += delta
		var b := int(w.anim * PUMP_RATE * 2.0) % 2
		if b != w.beat:
			w.beat = b
			if b == 1:
				var fire: ForgeFire = _forge_fires.get(w.workplace)
				if fire:
					fire.blow()
		return ROW_PUT * FRAMES + b
	if w.breath > 0.0:
		return 0
	return (_work_row0 + WORK_KINDS.find(w.yard)) * FRAMES + _work_frame(w, w.yard, delta)


## A stroke on the anvil: sparks fly off it (and `forged`, the clang); a
## bout done, a breath.
func _anvil_strike(w: Worker) -> void:
	var sp := _forge_spots(w.workplace)
	if not sp.is_empty():
		var fire: ForgeFire = _forge_fires.get(w.workplace)
		var at: Vector3 = sp.anvil3
		if fire:
			fire.strike(at + Vector3(0, SPARK_LIFT, 0))
		forged.emit(Vector2(at.x, at.z))
	w.bout -= 1
	if w.bout <= 0:
		w.breath = _rng.randf_range(BREATH.x, BREATH.y)
		w.bout = _rng.randi_range(BOUT.x, BOUT.y)


## A tool (or a battle-axe) is made: its materials used up, the tool carried to the store.
func _tool_done(w: Worker) -> void:
	var f := _forge(w.workplace)
	var cost: Dictionary = _forge_good(w.workplace).cost
	for r: String in cost:
		f[r] = maxi(int(f.get(r, 0)) - int(cost[r]), 0)
	f.work = 0.0
	f.made = int(f.made) + 1
	f.ready = _ready_tools(w.workplace) + 1
	w.yard = ""
	w.breath = 0.0
	# It lies by the anvil; on to the next while fewer than CARRY_LOAD lie
	# there (to the store at once while it runs low, _smith_task).
	w.smith = false
	_next_cycle(w)


## The tools lying ready at the forge, all of them, carried to the store.
func _smith_carry(w: Worker) -> void:
	var f := _forge(w.workplace)
	var item := _forge_item(w.workplace)
	var n := _ready_tools(w.workplace)
	f.ready = 0
	w.idle = false
	w.yard = ""
	w.smith = true
	w.carry = item
	w.load = {item: n}
	_go(w, St.TO_DROP, _drop_point(w, item, _doors.get("clan_hall", w.work)))


func _smith_arrive(w: Worker) -> void:
	match w.state:
		St.TO_SOURCE:
			_smith_take(w)
		St.TO_WORKSHOP:
			if w.carry != "":
				# The materials in: set down by the forge.
				var c := w.workplace.node.global_position if w.workplace and is_instance_valid(w.workplace.node) \
					else Vector3(w.pos.x, 0, w.pos.y)
				_put(w, Vector2(c.x, c.z))
			elif w.yard != "":
				_yard_start(w)
			else:
				w.smith = false
				_next_cycle(w)
		St.TO_DROP:
			_put(w)
		_:
			w.smith = false
			_next_cycle(w)


## At the store: what the forge lacks is taken (the other good too, if the
## same place holds it: one trip for both), then back to the forge with it.
func _smith_take(w: Worker) -> void:
	if w.workplace == null:
		w.smith = false
		_next_cycle(w)
		return
	var f := _forge(w.workplace)
	var took := {}
	var cost: Dictionary = _forge_good(w.workplace).cost
	for r: String in cost:
		var need := int(cost[r]) - int(f.get(r, 0))
		if need <= 0:
			continue
		var place: Variant = w.from
		if r != w.res:
			# Only from the same place.
			if place == null or storage == null:
				continue
			var s: Array = storage.source(r, w.pos, w.work, need)
			if s.is_empty() or s[1] != place:
				continue
		var ok := storage.withdraw(place, r, need, false, "Forge") if storage and place != null \
			else economy.take(r, need, false, "Forge")
		if ok:
			took[r] = need
	w.res = ""
	w.from = null
	if took.is_empty():
		# Taken first by someone else: a moment, then look again.
		w.smith = false
		w.state = St.WAIT
		w.timer = 2.0
		return
	w.load = took
	w.carry = "ore" if took.has("ore") else String(took.keys()[0])
	w.yard = ""
	_go(w, St.TO_WORKSHOP, w.work)


## The load touches the ground: a tool into the store (or loose there), the
## materials into the forge.
func _smith_set_down(w: Worker) -> void:
	if FORGE_GOODS.has(w.carry):
		var item := w.carry
		var n := int(w.load.get(item, 1))
		if storage:
			storage.deposit(item, n, w.pos, w.into, false, "Forge")
		else:
			economy.add(item, n, false, "Forge")
		delivered.emit(item, n, w.pos)
	elif w.workplace != null and forges.has(w.workplace):
		var f := _forge(w.workplace)
		for r: String in w.load:
			f[r] = int(f.get(r, 0)) + int(w.load[r])
	else:
		_smith_drop(w)
	w.into = null
	w.load = {}
	w.carry = ""
	w.smith = false


## The forge's goods in hand go back into the stock where `w` stands (a
## fall, a story's errand, the forge gone).
func _smith_drop(w: Worker) -> void:
	var load := w.load if not w.load.is_empty() else ({w.carry: 1} if w.carry != "" and w.carry != PERSON else {})
	for r: String in load:
		if storage and Buildings.STORED.has(r):
			storage.deposit(r, int(load[r]), w.pos, null, true)
		else:
			economy.add(r, int(load[r]), true)
	w.load = {}
	w.carry = ""


## The forge hand's round (_forge_hand: an apprentice while their master
## is out, _learn_cycle; a second smith there): the bellows, a few shovels
## of charcoal, onto the coals, back to the bellows - an apprentice learning
## the craft at it (LEARN), whatever the master does.
func _smith_learn(w: Worker) -> void:
	var at := w.workplace if w.workplace != null else w.seat
	var sp := _forge_spots(at)
	if sp.is_empty() or not _standing(at):
		_idle(w)
		return
	if (w.state == St.LEARN or w.state == St.CRAFT) and w.yard != "":
		w.forge_step = (w.forge_step + 1) % 3 # (the step done: on to the next)
	elif not w.smith:
		w.forge_step = Yard.PUMP
	match w.forge_step:
		Yard.SHOVEL:
			_yard_walk(w, sp.coaler, "spade", sp.coal)
		Yard.STOKE:
			_yard_walk(w, sp.stoker, "pump", sp.hearth)
		_:
			_yard_walk(w, sp.blower, "pump", sp.bellows)


## The forge's fire as forge `b` stands: the coals' glow and smoke (hidden
## while no smith works there).
func _light_forge(b: PlacedBuilding) -> void:
	if _forge_fires.has(b) or not is_instance_valid(b.node):
		return
	var mi := b.node as MeshInstance3D
	if mi == null or mi.mesh == null or not mi.mesh.has_meta("hearth"):
		return
	var xf := mi.global_transform
	var hearth: Vector3 = xf * (mi.mesh.get_meta("hearth") as Vector3)
	var f := ForgeFire.new()
	f.name = "ForgeFire"
	add_child(f)
	var more: Array = []
	for o: Array in mi.mesh.get_meta("fires", []):
		more.append([xf * (o[0] as Vector3), xf * (o[1] as Vector3)])
	f.build(hearth, xf * (mi.mesh.get_meta("chimney", mi.mesh.get_meta("hearth")) as Vector3), hash(hearth), more)
	_forge_fires[b] = f


## The forges' fires: glowing as the night goes, burning while a smith
## works there (or their apprentice); gone with their forge.
func _update_forges() -> void:
	for b: PlacedBuilding in _forge_fires.keys():
		var f: ForgeFire = _forge_fires[b]
		if not is_instance_valid(b.node) or not town.owns(b):
			f.queue_free()
			_forge_fires.erase(b)
			continue
		f.night = night
		f.visible = _workers.any(func(w: Worker) -> bool: return w.workplace == b and w.job == Job.SMITH)


## What a smith on the forge's round is up to (`line`: their usual one).
func _smith_line(w: Worker, v: int, line: String) -> String:
	var apprentice := _forge_hand(w)
	match w.state:
		St.TO_SOURCE:
			var stock := storage.place_name(w.from) if storage and w.from != null else "the stock"
			return "Off to %s for %s for the forge." % [stock, "bog ore" if w.res == "ore" else Economy.good_name(w.res)]
		St.TO_WORKSHOP:
			if w.carry != "":
				return "Carrying %s to the forge." % ("ore and fuel" if w.load.size() > 1 else LOADS.get(w.carry, "a load"))
			match w.yard:
				"pickaxe":
					return "Going to the anvil."
				"spade":
					return "Off to the peat heap."
				"pump":
					return "Off to feed the coals." if apprentice and w.forge_step == Yard.STOKE else "Going to the bellows."
			return line
		St.TO_DROP:
			return "Carrying %s to %s." % [LOADS.get(w.carry, "a new tool"), _drop_place(w)]
		St.PUT:
			return "Setting down %s." % LOADS.get(w.carry, "a new tool") if FORGE_GOODS.has(w.carry) else "Setting down the forge's goods."
		St.CRAFT, St.LEARN:
			match w.yard:
				"pump":
					if apprentice and w.forge_step == Yard.STOKE:
						return "Feeding peat onto the coals."
					return _variant(["Working the bellows - the coals flare.", "Pumping the bellows, keeping the fire hot."], v)
				"spade":
					return "Shovelling peat for the forge."
				"pickaxe":
					if w.breath > 0.0:
						return "Catching breath by the anvil."
					return _variant(WORK_LINES[Job.SMITH] if _forge_item(w.workplace) == ToolWear.RES \
						else ["Drawing out an axe's edge, sparks flying.", "Beating a battle-axe into shape."], v) \
						+ " (%d%%)" % roundi(clampf(float(_forge(w.workplace).work) / float(_forge_good(w.workplace).work), 0.0, 1.0) * 100.0)
	return line


## A smith waiting at the forge: why.
func _smith_idle_line(w: Worker, v: int) -> String:
	if w.workplace == null:
		return ""
	var info := forge_info(w.workplace)
	match String(info.waiting):
		"full":
			return _variant(["Resting at the forge - the store holds enough %s.", "Idle by the anvil: %s enough for now."], v) % FORGE_GOODS[info.makes].many
		"ore":
			return "Waiting at the forge for bog ore - a pit by red water could dig some."
		Economy.PEAT:
			return "Waiting at the forge for peat - every bog pit digs some."
		"coal":
			return "Waiting at the forge for coal - a charburner makes it."
	return "Waiting a moment at the forge."


# ---------------------------------------------------------------------------
# The charburner's yard: coal of wood
# ---------------------------------------------------------------------------

## A charburner (the user, 2026-12-27: "Charburner to create coal!") has up to
## three stacks going (the user, 2026-12-30; CharcoalYard): fetches CLAMP_WOOD
## wood, sets it up billet by billet in an empty ring, clads it in turf and
## lights it. It burns CLAMP_BURN s - by night too, whoever is there - while
## they build the next; then it is broken open and CLAMP_COAL coal raked out
## and carried to the store, which holds CLAMP_CAP before they rest.
## CLAMP_ROUND: working seconds from one lighting to the next, so that two
## stacks a day are lit - as much coal as the single clamp made before; what
## they are quicker they tend the one that burns.
const CLAMP_WOOD := 4
const CLAMP_COAL := 3
const CLAMP_BURN := 50.0
const CLAMP_ROUND := 55.0
const CLAMP_DAY := 2 ## (stacks lit a working day, at the most)
## (The share of the round that goes slower with a slow hand, _work_speed.)
const CLAMP_HANDS := 11.0
const CLAMP_CAP := 12
## Wood left in the store for the fires.
const CLAMP_LEAVES := 6
## Strokes a step takes; billets carried from the pile at once.
const BURN_STROKES := {"heft": 1, "lay": 1, "prop": 1, "pat": 2, "clad": 2, "light": 2, "rake": 2, "spade": 2}
const BURN_ARMFUL := 5
const BURN_TEND := 4 ## (pats in a bout of tending)


func _clamp(b: PlacedBuilding) -> CharcoalYard:
	if not clamps.has(b) or not is_instance_valid(clamps[b]):
		var y := CharcoalYard.new()
		y.name = "CharcoalYard%d" % b.cell_id
		add_child(y)
		y.setup(b, gen)
		clamps[b] = y
	return clamps[b]


## Yard `b` for its panel: {burning: how far the one longest lit is (-1: none
## burns), building: how far the one going up is (-1), ready: how many are out,
## waiting: "wood", "full" or ""}.
func clamp_info(b: PlacedBuilding) -> Dictionary:
	var info := {"burning": -1.0, "building": -1.0, "ready": 0, "waiting": ""}
	if not _standing(b):
		return info
	var y := _clamp(b)
	for r in y.rings:
		if r.left > 0.0:
			info.burning = maxf(info.burning, 1.0 - r.left / CLAMP_BURN)
		elif r.ready:
			info.ready += 1
		elif r.building():
			info.building = float(r.logs + r.clad) / float(CharcoalYard.Gen.LOGS + CharcoalYard.Gen.COVER)
	if info.building < 0.0 and info.ready == 0:
		if _coal_enough(y):
			info.waiting = "full"
		elif not _clamp_wood_to_hand():
			info.waiting = "wood"
	return info


func _coal_enough(y: CharcoalYard) -> bool:
	return economy.amount("coal") + y.to_come(CLAMP_COAL) >= CLAMP_CAP


func _clamp_wood_to_hand() -> bool:
	return spare_wood() >= CLAMP_WOOD + CLAMP_LEAVES


## What the yard needs next: "stack" (one is going up), "rake" (one is out),
## "tend" (one burns and nothing else is to do, or the next is not to be lit
## yet), "" (wood for a new one, or nothing).
func _burn_kind(y: CharcoalYard) -> String:
	var on := y.in_making()
	var waits := on != null and on.clad >= CharcoalYard.Gen.COVER and not y.may_light(CLAMP_DAY)
	if on != null and not waits:
		return "stack"
	if y.to_rake() != null:
		return "rake"
	if waits:
		return "tend"
	if y.free_ring() != null and not _coal_enough(y) and _clamp_wood_to_hand():
		return ""
	return "tend" if y.burning() != null else ""


## The next piece of a charburner's round. False: nothing to do.
func _burn_task(w: Worker) -> bool:
	var y := _clamp(w.workplace)
	var kind := _burn_kind(y)
	if kind != "":
		w.burner = true
		w.yard = kind
		if w.craft_spot.get("yard") == y:
			_burn_begin(w) # (in the yard already)
		else:
			_go(w, St.TO_WORKSHOP, _pick(w.spots, w.work), true)
		return true
	if y.free_ring() == null or _coal_enough(y) or not _clamp_wood_to_hand():
		return false
	var src: Array = storage.source("wood", w.pos, w.work, CLAMP_WOOD) if storage else []
	if src.is_empty() and storage != null:
		return false
	w.burner = true
	w.yard = ""
	w.res = "wood"
	w.from = src[1] if not src.is_empty() else null
	_go(w, St.TO_SOURCE, src[0] if not src.is_empty() else _hall())
	return true


func _burn_arrive(w: Worker) -> void:
	if w.workplace == null:
		_drop_task(w)
		_next_cycle(w)
		return
	match w.state:
		St.TO_SOURCE:
			var activity := _workplace_activity(w)
			var ok := storage.withdraw(w.from, "wood", CLAMP_WOOD, false, activity) if storage and w.from != null \
				else economy.take("wood", CLAMP_WOOD, false, activity)
			w.res = ""
			w.from = null
			if not ok: # (taken first by someone else)
				w.burner = false
				w.state = St.WAIT
				w.timer = 2.0
				return
			w.carry = "wood"
			w.load = {"wood": CLAMP_WOOD}
			_go(w, St.TO_WORKSHOP, w.work)
		St.TO_WORKSHOP:
			if w.carry == "wood":
				w.yard = "unload"
			_burn_begin(w)
		_:
			_put(w)


## At it in the yard: `yard` says what.
func _burn_begin(w: Worker) -> void:
	w.state = St.GATHER
	w.timer = 1.0
	w.span = 1.0
	w.billets = 0
	w.task_key = ""
	var y := _clamp(w.workplace)
	match w.yard:
		"stack":
			w.ring = y.in_making()
		"rake":
			w.ring = y.to_rake()
		"tend":
			w.ring = y.burning() if y.burning() != null else y.in_making()
		_:
			w.ring = null
	_burn_act(w)


## Their next step at it (`act`, with the strokes it takes); "": through.
func _burn_act(w: Worker) -> void:
	var y := _clamp(w.workplace)
	var r := w.ring
	var was := w.act
	w.act = ""
	w.clad = r.clad if r != null else 0
	match w.yard:
		"unload":
			w.act = "lay" if was != "lay" else ""
		"stack" when r != null and r.building():
			if r.logs < CharcoalYard.Gen.LOGS:
				w.act = "heft" if w.billets <= 0 else "lay" if r.logs < CharcoalYard.Gen.HEART else "prop"
			elif r.clad < CharcoalYard.Gen.COVER:
				w.act = "pat" if r.clad < CharcoalYard.Gen.COVER / 2 else "clad"
			elif y.may_light(CLAMP_DAY):
				w.act = "light"
		"tend" when r != null and was == "":
			w.act = "pat"
		"rake" when r != null and r.ready:
			w.act = "rake" if r.raked < CharcoalYard.Gen.OPEN else "spade"
	w.strokes = BURN_TEND if w.yard == "tend" else int(BURN_STROKES.get(w.act, 0))
	w.follow = 0.0


## Nothing of the yard's in hand any more (billets go back on the pile: they
## count there till they are set).
func _burn_let_go(w: Worker) -> void:
	w.act = ""
	w.strokes = 0
	w.follow = 0.0
	w.ring = null
	w.billets = 0


func _burn_tick(w: Worker, delta: float) -> void:
	if w.workplace == null or not _standing(w.workplace):
		_drop_task(w)
		_next_cycle(w)
		return
	if w.act == "":
		_burn_done(w)
		return
	if not _task_tick(w, delta) or w.strokes > 0:
		return
	w.follow -= delta
	if w.follow <= 0.0:
		_burn_act(w)
		if w.act == "":
			_burn_done(w)


## A stroke has landed: what it does to the stack.
func _burn_stroke(w: Worker) -> void:
	if w.strokes <= 0 or w.workplace == null:
		return
	w.strokes -= 1
	if w.strokes > 0:
		return
	# (The rest of the motion, then on.)
	var times: Array = WORK_TIMES[w.act][0]
	for f in range(int(WORK_TIMES[w.act][1]), FRAMES):
		w.follow += float(times[f])
	var y := _clamp(w.workplace)
	var r := w.ring
	match w.act:
		"heft":
			w.billets = mini(BURN_ARMFUL, CharcoalYard.Gen.LOGS - r.logs)
			if r.logs < CharcoalYard.Gen.HEART: # (the short ones first)
				w.billets = CharcoalYard.Gen.HEART - r.logs
		"lay" when w.yard == "unload":
			y.feed()
			w.carry = ""
			w.load = {}
		"lay": # (a course at a time)
			var n := mini(2 - r.logs % 2, w.billets)
			r.logs += n
			w.billets -= n
		"prop":
			r.logs += 1
			w.billets -= 1
		"pat", "clad" when w.yard == "stack":
			r.clad += 1
		"light":
			y.light(r, CLAMP_BURN)
			y.lit += 1
			y.due = clampf(y.due, -25.0, 0.0) + CLAMP_ROUND + CLAMP_HANDS / maxf(_work_speed(w), 0.2) - CLAMP_HANDS
		"rake":
			r.raked += 1
		"spade":
			y.emptied(r)
			y.made += CLAMP_COAL
			w.load = {"coal": CLAMP_COAL}


## Through with it in the yard: off with the coal, or on to the next.
func _burn_done(w: Worker) -> void:
	var coal := w.load.has("coal")
	w.yard = ""
	_burn_let_go(w)
	if coal:
		w.carry = "coal"
		_go(w, St.TO_DROP, _drop_point(w, "coal", w.work))
		return
	w.burner = false
	_next_cycle(w)


## Coal handed in (or what they carried laid down, their yard gone).
func _burn_set_down(w: Worker) -> void:
	if w.carry == "coal":
		var n := int(w.load.get("coal", 0))
		if storage:
			storage.deposit("coal", n, w.pos, w.into, false, _workplace_activity(w))
		else:
			economy.add("coal", n, false, _workplace_activity(w))
		delivered.emit("coal", n, w.pos)
	else:
		_smith_drop(w)
	w.into = null
	w.load = {}
	w.carry = ""
	w.burner = false


## On their shoulder from place to place in the yard.
func _burn_load(w: Worker) -> String:
	return "" if w.craft_way.is_empty() else "wood" if w.billets > 0 else w.carry


## Changes with every step that has another place or motion.
func _burn_key(w: Worker) -> String:
	return "%s/%s/%d" % [w.yard, w.act, w.clad]


## Where the charburner `who` stands for their step and with what motion, from
## `side` of it if there is room: as _task_of's.
func _burn_spot(who: Worker, side: float, cam: Basis) -> Array:
	if who.act == "" or who.workplace == null or not is_instance_valid(who.workplace.node):
		return []
	var y := _clamp(who.workplace)
	var r := who.ring
	var at_pile := r == null or who.act == "heft"
	if not at_pile and who.act in ["pat", "clad"] and who.yard == "stack" and who.clad == CharcoalYard.Gen.COVER / 2 and not who.craft_name.ends_with(str(who.clad)):
		side = -side # (round to its other side)
	# How high they reach (model units), how far from its middle that is (m).
	var up := 0.08
	var out := 0.0
	match who.act:
		"heft", "lay" when at_pile:
			out = 0.13 * y.size
		"lay":
			up = 0.13
			out = CharcoalYard.Gen.RING_R * 0.6 * y.size
		"prop":
			up = 0.42
			out = y.thick(up)
		"pat", "clad":
			up = (who.clad + 0.5) / CharcoalYard.Gen.COVER * CharcoalYard.Gen.CLAD if who.yard == "stack" else 0.24
			out = y.thick(up)
		"light":
			out = y.thick(up)
		"rake", "spade":
			out = CharcoalYard.Gen.RING_R * 0.55 * y.size
	var mid := y.pile if at_pile else r.at
	var hit := mid + Vector3(0, up * y.size, 0)
	var foot := who.workplace.footprint
	var room := func(at: Vector3) -> float:
		var p := Vector2(at.x, at.z)
		var bad := y.crowded(p, null if at_pile else r) + (0.0 if _dry(p) else 3.0)
		if not Geometry2D.is_point_in_polygon(p, foot):
			bad += maxf(_paths.walkable_position(p).distance_to(p) - 0.4, 0.0)
		return bad
	var spot := CraftSteps.at_work(hit, who.act, side, gen.walk_at(Vector2(hit.x, hit.z)), room, cam, (0.0 if who.act == "lay" else 2.0) - out / CraftSteps.PX)
	var at: Vector3 = spot.at
	at.y = gen.walk_at(Vector2(at.x, at.z))
	spot["at"] = at
	spot["yard"] = y
	return ["%s%d%s%d" % [who.act, y.rings.find(r), who.yard, who.clad], spot]


## The yards burn on, smoking, with nobody there too.
func _update_clamps(delta: float) -> void:
	for b in town.buildings():
		if b.def_id == "charcoal" and not clamps.has(b) and _standing(b):
			_clamp(b)
	for b: PlacedBuilding in clamps.keys():
		var y: CharcoalYard = clamps[b]
		if not is_instance_valid(b.node) or not town.owns(b) or (construction != null and construction.coming_down(b)):
			_close_clamp(b, y)
			continue
		var m := _master_of(b)
		if m != null and not _working_hours(m):
			y.lit = 0 # (the next day's to come)
		if y.due > 0.0 and m != null and _working_hours(m) or y.due <= 0.0 and y.due > -25.0 and y.in_making() != null:
			y.due -= delta
		y.update(delta, CLAMP_BURN, ForgeFire.smoke_tint(night))


## Taken down: the wood not burned yet and the coal in the rings lie there.
func _close_clamp(b: PlacedBuilding, y: CharcoalYard) -> void:
	clamps.erase(b)
	if not is_instance_valid(y):
		return
	for r in y.rings:
		if storage != null and (r.ready or r.building()):
			storage.drop_loose("coal" if r.ready else "wood", CLAMP_COAL if r.ready else CLAMP_WOOD, _paths.walkable_position(Vector2(r.at.x, r.at.z)))
	y.close()


## What a charburner on their round is up to.
func _burn_line(w: Worker, v: int, line: String) -> String:
	match w.state:
		St.TO_SOURCE:
			return "Off to fetch wood for a stack."
		St.TO_WORKSHOP:
			return "Carrying wood to the stacks." if w.carry != "" else "Going to the stacks."
		St.TO_DROP:
			return "Carrying coal to %s." % _drop_place(w)
		St.GATHER:
			match [w.yard, w.act]:
				["tend", _]:
					return _variant(WORK_LINES[Job.BURNER], v)
				["stack", "pat"], ["stack", "clad"]:
					return "Covering the stack with turf and earth."
				["stack", "light"]:
					return "Lighting the stack."
				["stack", _]:
					return "Stacking billets in the ring, one by one."
				["rake", _]:
					return "Raking out the coal."
				_:
					return "Setting down wood for a stack."
	return line


# ---------------------------------------------------------------------------
# The ropewalk: the ropemaker makes rope of reed
# ---------------------------------------------------------------------------

## A ropemaker (the user, 2026-12-30: "create a ropemaker", "reed -> rope ->
## ships") brings ROPE_REED reed to the ropewalk, spins it into three strands
## walking backwards down the lane, lays them into one rope and coils it up
## (RopeWalks.STEPS): ROPE_MAKES rope, what one big boat takes. The store holds
## ROPE_CAP before they rest; ROPE_LEAVES reed in it stay for the roofs. (All
## first guesses.)
## Or nets, as the lord picks (set_ropewalk; the user, 2026-12-31: "Let the
## ropemaker make nets as well"): the same reed spun, then knotted into a net
## for a fishing boat. What is begun is finished first.
const RopeWalks := preload("res://scripts/core/village/rope_walks.gd")
const ROPE_REED := 6
const ROPE_MAKES := 3
const ROPE_CAP := 9
## good -> [made of one batch, enough in store].
const ROPE_GOODS := {"rope": [ROPE_MAKES, ROPE_CAP], "nets": [1, 3]}
const ROPE_LEAVES := 6


func _ropewalk(b: PlacedBuilding) -> Dictionary:
	return ropewalks.get_or_add(b, {"reed": 0, "work": 0.0, "made": 0, "makes": "rope", "item": "rope"})


## What ropewalk `b` makes next, and what is on its lane.
func ropewalk_makes(b: PlacedBuilding) -> String:
	return String(_ropewalk(b).get("makes", "rope"))


func _on_lane(b: PlacedBuilding) -> String:
	var k := _ropewalk(b)
	return String(k.get("item", "rope")) if float(k.work) > 0.0 else ropewalk_makes(b)


func set_ropewalk(b: PlacedBuilding, item: String) -> void:
	if b != null and b.def_id == "ropewalk" and ROPE_GOODS.has(item) and economy.in_play(item):
		_ropewalk(b)["makes"] = item


func _rope_enough(b: PlacedBuilding) -> bool:
	var item := ropewalk_makes(b)
	return economy.amount(item) >= int(ROPE_GOODS[item][1])


## Ropewalk `b` for its panel: _ropewalk's, `progress` (0..1) and `waiting`:
## "reed", "full" or "".
func ropewalk_info(b: PlacedBuilding) -> Dictionary:
	var info := _ropewalk(b).duplicate()
	info["makes"] = ropewalk_makes(b)
	info["item"] = _on_lane(b)
	info["progress"] = float(info.work) / RopeWalks.total(info.item)
	info["waiting"] = ""
	if float(info.work) <= 0.0:
		if _rope_enough(b):
			info.waiting = "full"
		elif int(info.reed) < ROPE_REED and economy.amount("reed") < ROPE_REED - int(info.reed) + ROPE_LEAVES:
			info.waiting = "reed"
	return info


## The next piece of a ropemaker's round. False: nothing to do (or another of
## them is on the lane: it takes one).
func _rope_task(w: Worker) -> bool:
	for o in _workers:
		if o != w and o.roper and o.workplace == w.workplace:
			return false
	var k := _ropewalk(w.workplace)
	if float(k.work) > 0.0 or int(k.reed) >= ROPE_REED:
		return _to_lane(w)
	var need := ROPE_REED - int(k.reed)
	if _rope_enough(w.workplace) or economy.amount("reed") < need + ROPE_LEAVES:
		return false
	var src: Array = storage.source("reed", w.pos, w.work, need) if storage else []
	if src.is_empty() and storage != null:
		# (No place holds that many: what the nearest has.)
		src = storage.source("reed", w.pos, w.work)
		if src.is_empty():
			return false
		need = 1
	w.roper = true
	w.idle = false
	w.res = "reed"
	w.load = {"reed": need}
	w.from = src[1] if not src.is_empty() else null
	_go(w, St.TO_SOURCE, src[0] if not src.is_empty() else _hall())
	return true


## Onto the lane, to where the rope under way was left.
func _to_lane(w: Worker) -> bool:
	var lane := RopeWalks.lane(w.workplace)
	if lane.is_empty():
		return false
	w.roper = true
	w.idle = false
	var p: Vector3 = (lane[0] as Vector3).lerp(lane[1], RopeWalks.at(float(_ropewalk(w.workplace).work), _on_lane(w.workplace)).at)
	_yard_way(w, Vector2(p.x, p.z))
	return true


## To a spot in a yard: straight when near (it lies in the footprint the paths
## keep off, as _yard_walk's), else along the paths and in.
func _yard_way(w: Worker, to: Vector2, state := St.TO_WORKSHOP) -> void:
	if w.pos.distance_to(to) < YARD_STRAIGHT:
		w.running = false
		w.state = state
		w.target = to
		w.path = PackedVector2Array([to])
		w.path_i = 0
	else:
		_go(w, state, to, true)


func _rope_arrive(w: Worker) -> void:
	if w.workplace == null:
		_drop_task(w)
		_next_cycle(w)
		return
	match w.state:
		St.TO_SOURCE:
			var n := int(w.load.get("reed", 0))
			var activity := _workplace_activity(w)
			var ok := storage.withdraw(w.from, "reed", n, false, activity) if storage and w.from != null \
				else economy.take("reed", n, false, activity)
			w.res = ""
			w.from = null
			if not ok: # (taken first by someone else)
				w.load = {}
				w.roper = false
				w.state = St.WAIT
				w.timer = 2.0
				return
			w.carry = "reed"
			_go(w, St.TO_WORKSHOP, w.work)
		St.TO_WORKSHOP when w.carry == "":
			w.state = St.GATHER
			w.timer = 1.0 # (runs on RopeWalks.STEPS, _rope_tick)
			w.anim = 0.0
			w.beat = -1
		_:
			_put(w, Vector2(w.workplace.node.position.x, w.workplace.node.position.z) if w.carry == "reed" else null)


## On the lane: the batch goes on, the ropemaker where it has them.
func _rope_tick(w: Worker, delta: float) -> void:
	var lane := RopeWalks.lane(w.workplace)
	if lane.is_empty():
		_drop_task(w)
		_next_cycle(w)
		return
	var k := _ropewalk(w.workplace)
	if float(k.work) <= 0.0:
		if int(k.reed) < ROPE_REED:
			_drop_task(w)
			_next_cycle(w)
			return
		k.reed = int(k.reed) - ROPE_REED
		k.item = ropewalk_makes(w.workplace)
	var item := String(k.get("item", "rope"))
	k.work = float(k.work) + delta * _work_speed(w)
	var done := float(k.work) >= RopeWalks.total(item)
	var p: Vector3 = (lane[0] as Vector3).lerp(lane[1], 1.0 if done else float(RopeWalks.at(float(k.work), item).at))
	w.pos = Vector2(p.x, p.z)
	if not done:
		return
	k.work = 0.0
	var n := int(ROPE_GOODS[item][0])
	k.made = int(k.made) + n
	w.carry = item
	w.load = {item: n}
	_go(w, St.TO_DROP, _drop_point(w, item, w.work))


## Walking the lane: always turned to the hooks - so backwards while a strand
## is spun -, but for the coiling, toward the far post.
func _rope_pose(w: Worker, delta: float, cam: Camera3D) -> void:
	var lane := RopeWalks.lane(w.workplace)
	if lane.is_empty():
		w.sprite.frame = 0
		return
	var now := RopeWalks.at(float(_ropewalk(w.workplace).work), _on_lane(w.workplace))
	var to: Vector3 = lane[1] if now.kind in ["coil", "roll"] else lane[0]
	var from: Vector3 = lane[0] if now.kind in ["coil", "roll"] else lane[1]
	# (Past the end they stand at: turned the same way right up to it.)
	w.face = Vector2(to.x, to.z) + Vector2(to.x - from.x, to.z - from.z).normalized()
	_face(w, w.face, cam)
	w.anim += delta * WALK_FRAMES * float(now.pace) * (to - from).length() * _work_speed(w)
	var f := int(w.anim) % FRAMES
	w.sprite.frame = FRAMES - 1 - f if now.kind == "spin" else f


func _rope_set_down(w: Worker) -> void:
	if ROPE_GOODS.has(w.carry):
		var n := int(w.load.get(w.carry, 0))
		if storage:
			storage.deposit(w.carry, n, w.pos, w.into, false, _workplace_activity(w))
		else:
			economy.add(w.carry, n, false, _workplace_activity(w))
		delivered.emit(w.carry, n, w.pos)
	elif w.workplace != null:
		var k := _ropewalk(w.workplace)
		k.reed = int(k.reed) + int(w.load.get("reed", 0))
	else:
		_smith_drop(w)
	w.into = null
	w.load = {}
	w.carry = ""
	w.roper = false


## An apprentice while the master `m` is on the lane: at the wheel, turning it.
## False: nothing to turn now.
func _rope_learn(w: Worker, m: Worker) -> bool:
	if not (m.roper and m.state == St.GATHER and m.workplace != null):
		return false
	var at := RopeWalks.spot(m.workplace, "turner")
	if not at.is_finite():
		return false
	if w.pos.distance_to(at) > 0.2:
		_yard_way(w, at, St.TO_SOURCE) # (as beside a master: _learn_cycle again once there)
		return true
	w.seated = true
	w.idle = false
	w.state = St.LEARN
	w.timer = _rng.randf_range(2.5, 4.5)
	w.face = RopeWalks.spot(m.workplace, "wheel")
	_turn_to(w, w.face)
	return true


func _update_ropewalks(delta: float, cam: Camera3D) -> void:
	if ropewalks.is_empty():
		return
	if _rope_lines == null:
		_rope_lines = RopeWalks.new()
		_rope_lines.name = "RopeWalks"
		add_child(_rope_lines)
	for b: PlacedBuilding in ropewalks.keys():
		if not is_instance_valid(b.node) or not town.owns(b):
			_rope_lines.clear(b)
			ropewalks.erase(b)
			continue
		var by: Worker = null
		for w in _workers:
			if w.roper and w.workplace == b and w.state == St.GATHER:
				by = w
		_rope_lines.show_walk(b, float(ropewalks[b].work), _on_lane(b), by != null, by.sprite.global_position if by != null else Vector3.ZERO, delta, cam)
	for b: PlacedBuilding in _rope_lines.shown():
		if not ropewalks.has(b):
			_rope_lines.clear(b)


## What a ropemaker on their round is up to.
func _rope_line(w: Worker, line: String) -> String:
	match w.state:
		St.TO_SOURCE:
			return "Off to fetch reed for the ropewalk."
		St.TO_WORKSHOP:
			return "Carrying reed to the ropewalk." if w.carry != "" else "Going to the ropewalk."
		St.TO_DROP:
			if w.carry == "nets":
				return "Bringing a new net to %s." % _drop_place(w)
			return "Carrying rope to %s." % _drop_place(w) if w.into != null else "Putting the coil down by the ropewalk."
		St.GATHER:
			match String(RopeWalks.at(float(_ropewalk(w.workplace).work), _on_lane(w.workplace)).kind) if w.workplace != null else "":
				"spin":
					return "Spinning reed into a strand, walking backwards."
				"back":
					return "Going back for the next strand."
				"lay":
					return "Laying three strands into one rope."
				"coil":
					return "Coiling up the rope."
				"knot":
					return "Knotting a net, mesh by mesh."
				"roll":
					return "Rolling up the net."
	return line


# ---------------------------------------------------------------------------
# Bows, shields: a carpenter's workshop switched over from building
# ---------------------------------------------------------------------------

## Workshop `b`'s making of arms (benches).
func _bench(b: PlacedBuilding) -> Dictionary:
	return benches.get_or_add(b, {"makes": "", "item": "bows", "got": {}, "work": 0.0, "ready": 0, "made": 0})


## What one BENCH good `item` takes, good -> units: planks are wood where
## nobody saws, a good out of play is left out.
func bench_cost(item: String) -> Dictionary:
	var out := {}
	for res in BENCH_STUFF:
		var n := int(BENCH[item].get(res, 0))
		var of := "wood" if res == "planks" and not Buildings.planks else res
		if n > 0 and economy.in_play(of):
			out[of] = int(out.get(of, 0)) + n
	return out


## What bench `k` still lacks for one `item`, good -> units ({}: all there).
func bench_short(k: Dictionary, item: String) -> Dictionary:
	var out := {}
	var cost := bench_cost(item)
	for res: String in cost:
		var n := int(cost[res]) - int(k.got.get(res, 0))
		if n > 0:
			out[res] = n
	return out


## What helpers may bring workshop `b` for the next good asked for - beside
## what the one in hand uses up -, good -> units.
func _bench_wants(b: PlacedBuilding) -> Dictionary:
	var makes := bench_of(b)
	if makes == "":
		return {}
	var k := _bench(b)
	var item := _bench_item(k)
	var in_hand: Dictionary = bench_cost(item) if float(k.work) > 0.0 else {}
	if not in_hand.is_empty() and item == makes and BENCH[item].get("single", false):
		return {} # (just the one)
	var out := {}
	var cost := bench_cost(makes)
	for res: String in cost:
		var n := int(cost[res]) + int(in_hand.get(res, 0)) - int(k.got.get(res, 0))
		if n > 0:
			out[res] = n
	return out


## The BENCH good carpenter's workshop `b` is switched over to ("": it
## builds).
func bench_of(b: PlacedBuilding) -> String:
	return String(benches[b].makes) if archery and b != null and benches.has(b) else ""


## Switches carpenter's workshop `b` over to BENCH good `item`, or back to
## building (""): its carpenter ends what they have in hand first (one begun
## is finished).
func set_bench(b: PlacedBuilding, item: String) -> void:
	if not archery or b == null or b.def_id != "carpenter" or (item != "" and not BENCH.has(item)):
		return
	if item != "" and BENCH[item].get("upgraded", false) and b.upgrade == "":
		return
	if item != "" and BENCH[item].get("single", false):
		if not ram_out.is_valid():
			return
		# (Back to bows or shields after it, never to another such one.)
		var was: String = _bench(b).makes
		if was == "" or not BENCH[was].get("single", false):
			_bench(b)["then"] = was
	_bench(b).makes = item
	population_changed.emit() # (who builds changed)


## Carpenter's workshop `b` is a weapon workshop now (Buildings.UPGRADES):
## another model; what is begun on the bench goes on there.
func arm_workshop(b: PlacedBuilding) -> void:
	if b == null or b.def_id != "carpenter" or b.upgrade != "" or not is_instance_valid(b.node):
		return
	b.upgrade = "siege"
	var key: String = Buildings.UPGRADES[b.def_id].mesh
	remade.emit(b, BuildingGen.mesh(key), BuildingGen.attached(key))
	population_changed.emit()


## The carpenter running their own standing workshop (its master, or an
## apprentice standing in) - one working beside their teacher builds on.
func _runs_bench(w: Worker) -> bool:
	return w.job == Job.CARPENTER and w.workplace != null and w.seat == w.workplace and _standing(w.seat) \
		and (w.rank != RANK_APPRENTICE or _stands_in(w))


## A carpenter whose workshop is switched over to arms: they build only in
## between (BENCH_BUILDS).
func _at_bows(w: Worker) -> bool:
	return _runs_bench(w) and bench_of(w.seat) != ""


## The good in hand at bench `k` - the one asked for, once nothing of the
## last one is left there.
static func _bench_item(k: Dictionary) -> String:
	# (What was brought in for the last one stays there: the next takes of it.)
	if String(k.makes) != "" and int(k.ready) == 0 and float(k.work) <= 0.0:
		k.item = k.makes
	return k.item


## Someone builds only (no arms).
func free_builder() -> bool:
	return _workers.any(_builds)


## How many carpenters make arms.
func bowyer_count() -> int:
	var n := 0
	for w in _workers:
		if _at_bows(w):
			n += 1
	return n


## A workshop's arms for its panel: {makes: the good asked for, item: the one
## in hand, stock (of `makes`), made, ready, progress (0..1, the one in
## hand), making: at it now, waiting: the good it lacks or ""}.
func bench_info(b: PlacedBuilding) -> Dictionary:
	var k: Dictionary = benches.get(b, {"makes": "", "item": "bows", "got": {}, "work": 0.0, "ready": 0, "made": 0})
	var makes := bench_of(b)
	var item := _bench_item(k)
	var info := {"makes": makes, "item": item, "stock": economy.amount(makes), "made": int(k.made),
		"ready": int(k.ready), "progress": clampf(float(k.work) / float(BENCH[item].work), 0.0, 1.0),
		"making": _workers.any(func(w: Worker) -> bool: return w.workplace == b and w.bow and w.state == St.CRAFT),
		"waiting": ""}
	# (No resting at a full store: he makes them until the workshop is
	# switched back - the user, 2026-12-22: "He builds until the building is
	# toggled off.")
	if makes != "" and not info.making:
		info.waiting = _bench_lacks(k, makes)
	return info


## The good that is missing for one `item` at bench `k`, neither there nor in
## stock enough ("": none is).
func _bench_lacks(k: Dictionary, item: String) -> String:
	if float(k.work) > 0.0 and k.item == item:
		return ""
	var short := bench_short(k, item)
	for res: String in short:
		if economy.amount(res) < int(short[res]):
			return res
	return ""


## Start of a carpenter's round of arms making: those lying ready to the
## store (CARRY_LOAD at a time, sooner when it holds none or no more can be
## made), else on with the next - what it is made of fetched first. False: nothing of
## that to do.
func _bow_task(w: Worker) -> bool:
	if not _runs_bench(w) or not benches.has(w.seat):
		return false
	var k := _bench(w.seat)
	var item := _bench_item(k)
	var makes := bench_of(w.seat)
	var short := bench_short(k, item)
	var begun := float(k.work) > 0.0 or (makes == item and short.is_empty())
	var more := makes == item and (begun or _bench_lacks(k, item) == "")
	if int(k.ready) > 0 and float(k.work) <= 0.0 \
			and (int(k.ready) >= CARRY_LOAD or not more or economy.amount(item) <= 0):
		w.bow = true
		w.carry = item
		w.load = {item: int(k.ready)}
		k.ready = 0
		var drop := _drop_point(w, item, w.work)
		_go(w, St.TO_DROP, drop if w.into != null else _bench_heap(w))
		return true
	if begun:
		w.bow = true
		if w.craft_good != "" and not w.craft_off:
			w.state = St.CRAFT # (at the bench already: on with the next)
		else:
			_go(w, St.TO_WORKSHOP, w.work, true)
		return true
	if not more:
		return false
	for res: String in short:
		var n := int(short[res]) - _coming(w.seat, res)
		if n <= 0:
			continue # (helpers are on their way with it)
		n = mini(n, BENCH_LOAD)
		var src: Array = []
		while storage != null and n > 0: # (no one place has that much: less, and again)
			src = storage.source(res, w.pos, w.work, n)
			if not src.is_empty():
				break
			n /= 2
		if storage != null and src.is_empty():
			continue
		w.bow = true
		w.res = res
		w.load = {res: n}
		w.from = src[1] if not src.is_empty() else null
		_go(w, St.TO_SOURCE, src[0] if not src.is_empty() else _hall())
		return true
	return false


func _bow_arrive(w: Worker) -> void:
	var item := _bench_item(_bench(w.workplace))
	match w.state:
		St.TO_SOURCE:
			var res := w.res
			var n := int(w.load.get(res, 0))
			var ok := n > 0 and (storage.withdraw(w.from, res, n, false, item.capitalize()) if storage \
				else economy.take(res, n, false, item.capitalize()))
			w.from = null
			w.res = ""
			if ok:
				w.carry = res
				_go(w, St.TO_WORKSHOP, w.work, true)
			else:
				w.load = {}
				w.bow = false
				w.state = St.WAIT # taken first by someone else
				w.timer = 2.0
		St.TO_WORKSHOP:
			if w.carry != "":
				var got: Dictionary = _bench(w.workplace).got
				got[w.carry] = int(got.get(w.carry, 0)) + int(w.load.get(w.carry, 0))
				w.carry = ""
				w.load = {}
				if not _bench_ready(w.workplace): # (off for the rest of it)
					_next_cycle(w)
					return
			w.state = St.CRAFT
			w.anim = 0.0
			w.beat = -1
			w.face = Vector2(w.workplace.node.position.x, w.workplace.node.position.z)
			_turn_to(w, w.face)
		St.TO_DROP:
			_put(w)


## Where finished arms go with no store for them: beside the workshop, off the
## bench ("heap" of its model); at its door if something stands there.
func _bench_heap(w: Worker) -> Vector2:
	var mi := w.workplace.node as MeshInstance3D if w.workplace and is_instance_valid(w.workplace.node) else null
	if mi == null or mi.mesh == null or not mi.mesh.has_meta("heap"):
		return w.work
	var at: Vector3 = mi.global_transform * (mi.mesh.get_meta("heap") as Vector3)
	var p := Vector2(at.x, at.z)
	return p if storage == null or storage._clear(p) else w.work


## Whether there is something to work at on workshop `b`'s bench.
func _bench_ready(b: PlacedBuilding) -> bool:
	var k := _bench(b)
	return float(k.work) > 0.0 or bench_short(k, _bench_item(k)).is_empty()


## At the bench: the work adds up (kept over the night); one done, the next.
func _bow_tick(w: Worker, delta: float) -> void:
	if not _standing(w.workplace) or not _bench_ready(w.workplace):
		_next_cycle(w)
		return
	var k := _bench(w.workplace)
	var item := _bench_item(k)
	var good: Dictionary = BENCH[item]
	if good.get("single", false) and (float(k.work) <= 0.0 or not k.has("lies")) and ram_room.is_valid():
		k["lies"] = ram_room.call(w.work, item)
	k.work = float(k.work) + delta * _work_speed(w)
	_craft_tick(w, item, float(k.work) / float(good.work), delta)
	if float(k.work) < float(good.work):
		return
	k.work = 0.0
	var used := bench_cost(item)
	for res: String in used:
		k.got[res] = maxi(int(k.got.get(res, 0)) - int(used[res]), 0)
	k.made = int(k.made) + 1
	if good.get("single", false):
		if ram_out.is_valid():
			# (Where it was made: it stays lying there.)
			var lies: Array = k.get("lies", [Vector2.INF, Vector2.ZERO])
			ram_out.call(w.work, lies[0], lies[1], item)
		k.erase("lies")
		if k.makes == item:
			k.makes = k.get("then", "")
			population_changed.emit()
	else:
		k.ready = int(k.ready) + 1
	w.build_turns = BENCH_BUILDS
	_next_cycle(w)


## The bows or shields touch the ground: into the store (or loose by the workshop).
func _bow_set_down(w: Worker) -> void:
	var item := w.carry
	var n := int(w.load.get(item, 1))
	if storage:
		storage.deposit(item, n, w.pos, w.into, false, "Carpenter")
	else:
		economy.add(item, n, false, "Carpenter")
	delivered.emit(item, n, w.pos)
	w.into = null
	w.load = {}
	w.carry = ""
	w.bow = false


## Called away with wood or arms in hand: they go loose where `w` stands.
func _bow_drop(w: Worker) -> void:
	var n := int(w.load.get(w.carry, 1))
	if storage:
		storage.deposit(w.carry, n, w.pos, null, true)
	else:
		economy.add(w.carry, n, true)
	w.load = {}
	w.carry = ""
	w.bow = false


## `res` in a sentence.
static func stuff_name(res: String) -> String:
	return "bog ore" if res == "ore" else Economy.good_name(res)


## What a carpenter making arms is up to.
func _bow_line(w: Worker, v: int) -> String:
	var k := _bench(w.workplace)
	var item := _bench_item(k)
	var one: String = BENCH[item].one
	match w.state:
		St.TO_SOURCE:
			return "Off to %s for %s for %s." % [storage.place_name(w.from) if storage and w.from != null else "the stock", stuff_name(w.res), one]
		St.TO_WORKSHOP:
			return "Carrying %s to the workshop for %s." % [stuff_name(w.carry), one] if w.carry != "" else "Going to the workbench."
		St.TO_DROP, St.PUT:
			return "Bringing new %s to %s." % [w.carry if w.carry != "" else item, _drop_place(w)]
	return String(CraftSteps.STEPS[item][CraftSteps.step_at(item, float(k.work) / float(BENCH[item].work))][3]) \
		+ " (%d%%)" % roundi(clampf(float(k.work) / float(BENCH[item].work), 0.0, 1.0) * 100.0)


# ---------------------------------------------------------------------------
# Bog pits: mud or bog ore
# ---------------------------------------------------------------------------

## What bog pit `b` digs: "mud" or "ore" (bog ore).
## With the iron in its reach dug out it is back to mud.
func dig_of(b: PlacedBuilding) -> String:
	var res := String(digs.get(b, "mud"))
	return "mud" if res == "ore" and iron_left(b) <= 0 else res


## The lumps of bog ore left in bog pit `b`'s reach: its cell and those
## beside it (BogIron), also what lies unseen under grass.
func iron_left(b: PlacedBuilding) -> int:
	return BogIron.left(gen, b.cell_id) if b != null else 0


## Bog pit `b` was on bog ore until there was none left.
func iron_dug_out(b: PlacedBuilding) -> bool:
	return digs.get(b, "") == "ore" and iron_left(b) <= 0


## One lump dug at pit `b` (false: none left); the red of its ground clears
## in IRON_STEPS steps as the cell is dug out.
const IRON_STEPS := 8

func _dig_iron(b: PlacedBuilding) -> bool:
	var id := BogIron.take(gen, b.cell_id)
	if id < 0:
		return false
	var c := gen.cells[id]
	var full := maxi(c.iron_full, 1)
	if _overlay != null and ceili(float(c.iron) * IRON_STEPS / full) != ceili(float(c.iron + 1) * IRON_STEPS / full):
		_overlay.paint_iron(id)
	return true


## Bog pit `b` digs `res` from now on ("mud" or "ore"; as dig_reason
## allows): its diggers bring in what they have in hand first.
func set_dig(b: PlacedBuilding, res: String) -> void:
	if b == null or b.def_id != "digpit" or not DIGS.has(res) or res == Economy.PEAT or dig_reason(res, b) != "":
		return
	digs[b] = res


## Why bog pit `b` can't dig `res` now ("" if it can): bog ore only where
## there is iron, and once a smith is about (one of the village, or a forge) or a
## weapon workshop stands (its trebuchets take some).
func dig_reason(res: String, b: PlacedBuilding) -> String:
	if res == "ore" and iron_left(b) <= 0:
		return "The iron here is dug out" if iron_dug_out(b) else "No iron in the ground here"
	if res == "ore" and not has_smiths() \
			and not town.buildings().any(func(o: PlacedBuilding) -> bool: return o.def_id == "carpenter" and o.upgrade != ""):
		return "Only a smith or a weapon workshop has a use for bog ore"
	return ""


## What gatherers' hut `b` gathers (a FORAGES key).
func forage_of(b: PlacedBuilding) -> String:
	return String(forages.get(b, "food"))


## Gatherers' hut `b` gathers `res` from now on: its gatherers carry off what
## they hold first.
func set_forage(b: PlacedBuilding, res: String) -> void:
	if b != null and b.def_id == "gatherers" and FORAGES.has(res) and forage_reason(res) == "":
		forages[b] = res


## Why `res` can't be gathered on this map ("" if it can).
func forage_reason(res: String) -> String:
	return "" if res == "food" or gen.settings.wild_finds and economy.in_play(res) else "Not found here"


## None of what hut `b` is after lies in reach now (they pick mushrooms).
func forage_gone(b: PlacedBuilding) -> bool:
	if forage_of(b) == "food" or not prop_finder.is_valid():
		return false
	var at := Vector2(b.node.global_position.x, b.node.global_position.z)
	var door := _door(b)
	return not (prop_finder.call(FORAGE_KIND[forage_of(b)], at, gen.settings.cell_size * FORAGE_FAR) as Array).any(
		func(p: Vector2) -> bool: return _in_reach(door, p))


## The healer of hut `b`, up and about - its master, or an apprentice standing in
## (null: none).
func healer_of(b: PlacedBuilding) -> Worker:
	for w in _workers:
		if w.workplace == b and w.job == Job.HEALER and w.state != St.DOWN and w.state != St.CARRIED \
				and (w.rank != RANK_APPRENTICE or _stands_in(w)):
			return w
	return null


## Whether the hurt are treated at healer's hut `b` now.
func healer_on(b: PlacedBuilding) -> bool:
	return economy != null and economy.amount("herbs") > 0 and is_instance_valid(b.node) \
		and not broken.has(b) and not stopped.has(b) and healer_of(b) != null


## Whether a healer is at it with `who` just now (a Worker, a Spearman): bent
## over them out there, or by the hut they lie in - with herbs.
func treated(who: Object) -> bool:
	if economy == null or economy.amount("herbs") <= 0:
		return false
	var bed: PlacedBuilding = (who as Worker).sickbed if who is Worker and (who as Worker).resting else null
	for h in _workers:
		if h.heals and h.state == St.GATHER and (h.treats == who or (h.treats == null and bed != null and h.workplace == bed)):
			return true
	return false


## Whether healer `w` has someone to look after in their hut, day or night.
func _watches_over(w: Worker) -> bool:
	return w.workplace != null and (w.rank != RANK_APPRENTICE or _stands_in(w)) and healer_on(w.workplace) \
		and not patients(w.workplace).is_empty()


## Whom healer `w` should see to now: [whether there is anyone, who (null: those
## in the hut)]. The fallen out there come first, then the hut, then the others.
func _hurt_for(w: Worker) -> Array:
	if hungry or w.workplace == null or not healer_on(w.workplace):
		return [false, null]
	var out: Array = _hurt_outside(w) if _by_day(w) else [null, null]
	if out[0] != null:
		return [true, out[0]]
	if not patients(w.workplace).is_empty():
		return [true, null]
	return [out[1] != null, out[1]]


## The nearest to `w` who lies fallen out there, and the nearest otherwise hurt
## (resting in the open, or a soldier at his post) - no other healer's.
func _hurt_outside(w: Worker) -> Array:
	var best: Array = [null, null]
	var near := [INF, INF]
	for p in _workers:
		if p != w and (p.state == St.DOWN or (p.state == St.HOME and p.resting and not p.rest_in and p.health < MAX_HEALTH)):
			_nearer(w, p, p.pos, 0 if p.state == St.DOWN else 1, best, near)
	for s in _guards:
		var least := s.max_health * (0.99 if s == w.treats else TREAT_HURT)
		if s.down and not s.carried:
			_nearer(w, s, s.pos, 0, best, near)
		elif not s.down and s.health < least and s.state == Spearmen.St.GUARD and not s.moving and s.prey == null and s.perch == null:
			_nearer(w, s, s.pos, 1, best, near)
	return best


func _nearer(w: Worker, who: Object, at: Vector2, k: int, best: Array, near: Array) -> void:
	var d := at.distance_to(w.pos)
	if d >= near[k] or at.distance_to(w.work) > TREAT_FAR:
		return
	for h in _workers:
		if h != w and h.heals and h.treats == who:
			return
	if _foes_by(at):
		return
	near[k] = d
	best[k] = who


## Whether a foe is within TREAT_FOES of `at`.
func _foes_by(at: Vector2) -> bool:
	var land := get_parent() as Land
	if land == null:
		return false
	if land.monsters() != null and land.monsters().first_near(at, TREAT_FOES) != null:
		return true
	if land.beasts() != null and land.beasts().threat_near(at, TREAT_FOES):
		return true
	var men := land.spearmen()
	return men != null and men.outlaws != null and men.outlaws.fighter_near(at, TREAT_FOES) != null


static func _where_is(who: Object) -> Vector2:
	return (who as Worker).pos if who is Worker else (who as Spearmen.Spearman).pos


## Healer `w` goes and treats whoever needs it (_hurt_for): in the hut by turns at
## the cauldron and by the door, out there beside them. False: nobody.
func _treat_task(w: Worker) -> bool:
	var hurt_one := _hurt_for(w)
	if not hurt_one[0]:
		return false
	var again: bool = w.heals and w.treats == hurt_one[1]
	w.heals = true
	w.treats = hurt_one[1]
	var to := Vector2.ZERO
	if w.treats != null:
		w.face = _where_is(w.treats)
		if again and w.pos.distance_to(w.face) <= TREAT_BY:
			_treat_here(w)
			return true
		to = _paths.walkable_position(_beside(w.face, 0.55, w.pos))
	else:
		var hut := w.workplace.node
		var door := Vector2(hut.global_position.x, hut.global_position.z)
		w.yard = "door" if w.yard == "cauldron" else "cauldron"
		if w.yard == "cauldron" and _yard_at(w.workplace, "cauldron").is_finite():
			_go_round(w, "brew") # (its own steps: CraftSteps.ROUNDS)
			return true
		w.face = door
		to = w.work
		var mesh := BuildingGen.mesh("healer")
		if w.yard == "cauldron" and mesh.has_meta("cauldron"):
			var c := hut.global_transform * (mesh.get_meta("cauldron") as Vector3)
			w.face = Vector2(c.x, c.z)
			to = _paths.walkable_position(w.face + (w.face - door).normalized() * 0.5)
	_go(w, St.TO_WORKSHOP, to, true)
	return true


func _treat_arrive(w: Worker) -> void:
	if w.treats != null:
		if not is_instance_valid(w.treats) or _where_is(w.treats).distance_to(w.pos) > TREAT_BY:
			# (Gone from there, or out of reach: a breath, then whoever is next.)
			w.heals = false
			w.treats = null
			w.state = St.WAIT
			w.timer = 1.5
			return
		w.face = _where_is(w.treats)
	_treat_here(w)


func _treat_here(w: Worker) -> void:
	w.state = St.GATHER
	w.timer = TREAT_BOUT * (2.0 if w.treats == null else 1.0) * _rng.randf_range(0.85, 1.15)
	w.span = w.timer
	w.anim = 0.0
	w.beat = -1
	_turn_to(w, w.face)


## Someone hurt came in, or lies out there: a healer out picking or waiting
## leaves it and goes (looked at twice a second).
func _call_healers(delta: float) -> void:
	_heal_look -= delta
	if _heal_look > 0.0:
		return
	_heal_look = 0.5
	for w in _workers:
		if w.job != Job.HEALER or w.heals or w.workplace == null or w.carry != "" or w.resting or w.fleeing \
				or w.state not in [St.TO_SOURCE, St.GATHER, St.WAIT] or (w.rank == RANK_APPRENTICE and not _stands_in(w)):
			continue
		if _working_hours(w) and _hurt_for(w)[0]:
			_unclaim(w)
			_next_cycle(w)


## Who lies in healer's hut `b`.
func patients(b: PlacedBuilding) -> Array[Worker]:
	var out: Array[Worker] = []
	for w in _workers:
		if w.resting and w.sickbed == b:
			out.append(w)
	return out


## The healer's hut for the hurt `w`: theirs already, else the nearest at work
## with a bed free (null: none).
func _free_sickbed(w: Worker) -> PlacedBuilding:
	if w.sickbed != null and is_instance_valid(w.sickbed.node) and not broken.has(w.sickbed):
		return w.sickbed
	var best: PlacedBuilding = null
	for h in _workers:
		var b := h.workplace
		if h.job != Job.HEALER or b == null or not healer_on(b):
			continue
		var taken := 0
		for o in _workers:
			if o != w and o.sickbed == b:
				taken += 1
		if taken < SICKBEDS and (best == null or h.work.distance_to(w.pos) < _door(best).distance_to(w.pos)):
			best = b
	return best


static func _sickbed_at(place: Array) -> PlacedBuilding:
	var b: PlacedBuilding = place[1]
	return b if b != null and b.def_id == "healer" else null


## `step` of health coming back to someone hurt who is treated, with the store's
## herbs on it: more, and they get used up.
func with_herbs(step: float) -> float:
	if economy == null or economy.amount("herbs") <= 0:
		return step
	var more := step * (HERB_PACE - 1.0)
	_herbs_due = _consume("herbs", _herbs_due + more / HERB_HEALS)
	return step + more


## Whether the village has a smith (master or apprentice) or a forge.
func has_smiths() -> bool:
	if _workers.any(func(w: Worker) -> bool: return w.craft == "smith"):
		return true
	if village:
		for b in town.buildings():
			if b.def_id == "forge":
				return true
	return false


# ---------------------------------------------------------------------------
# A level's say: goods out of play, folk joining together
# ---------------------------------------------------------------------------

## Takes good `res` out of play on this map (a level's call - Chapter I:
## leave_out("stone")): what lies of it in the piles and storages goes, the
## stock holds none from now on (and on a new map: Economy.left_out), the
## buildings making it aren't offered (in_play: no quarry, so no mason).
func leave_out(res: String) -> void:
	if economy == null:
		return
	if storage:
		var hall := _hall()
		for i in 64:
			if economy.amount(res) <= 0:
				break
			var src := storage.source(res, hall, hall, 1)
			if src.is_empty():
				break
			var place: Variant = src[1]
			var n := 1
			if place is Storage.Pile:
				n = (place as Storage.Pile).available(res)
			elif place is PlacedBuilding:
				n = int(storage.contents(place).get(res, 1))
			if not storage.withdraw(place, res, maxi(n, 1)):
				break
	economy.leave_out(res)


## Whether `building_id` belongs on this map: not one whose work brings a
## good left out (Economy.left_out: Chapter I's stone - no quarry).
func in_play(building_id: String) -> bool:
	if economy == null:
		return true
	if building_id == "sawmill" and gen.river_paths.is_empty():
		return false
	if building_id == "healer" and not gen.settings.wild_finds:
		return false # (no herbs grow here)
	var staff: Array = STAFF.get(building_id, [])
	if staff.is_empty() or not YIELD.has(staff[0]):
		return true
	return economy.in_play(String(YIELD[staff[0]][1]))


## A group joins the village at once (a story's: Chapter I's smiths and
## their folk, come as refugees): each of `people` a Dictionary {name,
## craft (a Buildings.CRAFTS id; "" or none: Folk), rank (RANK_MASTER /
## RANK_APPRENTICE; a craft's default: master), taught (an apprentice's
## days learned already; optional), health (the share of their health they
## come with, 0..1: wounded; optional)}, appearing round `at` (map
## position, spread over walkable ground). Each joins as join() tells: a
## free bed (none: nights by the fire); a master of a craft with no
## building of it unlocks it (a smith: the forge) and waits by the fire;
## out of work hours they walk to bed. Returns their indices (worker(i);
## -1 for one who could not join).
func join_all(people: Array, at: Vector2) -> PackedInt32Array:
	var out := PackedInt32Array()
	for k in people.size():
		var p: Dictionary = people[k]
		var a := TAU * k / maxf(people.size(), 1.0) + 0.4
		var spot := at + Vector2(cos(a), sin(a)) * (0.0 if people.size() == 1 else 0.7)
		if _paths:
			spot = _paths.walkable_position(spot)
		var craft := String(p.get("craft", ""))
		var i := join(String(p.get("name", "")), craft, String(p.get("rank", RANK_MASTER if craft != "" else "")), spot)
		out.append(i)
		var w := worker(i)
		if w == null:
			continue
		if w.rank == RANK_APPRENTICE and p.has("taught"):
			w.taught = clampf(float(p.taught), 0.0, _teach_days(w.craft) - 0.01)
		if p.has("health"):
			w.health = MAX_HEALTH * clampf(float(p.health), 0.05, 1.0)
	population_changed.emit()
	return out


# ---------------------------------------------------------------------------
# Training camps: villagers become spearmen, shield-bearers, axemen or archers
# ---------------------------------------------------------------------------

## What a recruit's weapon takes from the stock: the good, how much of it.
static func _kit(arm: String) -> String:
	return String((KITS[arm][0] as Dictionary).keys()[0])


static func _kit_units(arm: String) -> int:
	return int(KITS[arm][0][_kit(arm)])


## The recruits asked for at camp `b` and not trained yet.
func _queued(b: PlacedBuilding, arm: String) -> int:
	return int(train_orders.get(b, {}).get(KITS[arm][1], 0))


## Queue `n` more men of `arm` at training camp b (negative: take some off the
## queue - recruits beyond it go back to building).
func queue_training(b: PlacedBuilding, n := 1, arm := "spear") -> void:
	if n > 0 and ((arm != "spear" and not archery) or not training_shortfall(b, n, arm).is_empty()):
		return # can't afford their spears
	var order: Dictionary = train_orders.get_or_add(b, {"queued": 0, "trained": 0, "archers": 0, "archers_trained": 0,
		"shields": 0, "shields_trained": 0, "axes": 0, "axes_trained": 0})
	var key: String = KITS[arm][1]
	order[key] = maxi(int(order[key]) + n, 0)
	_release_recruits(b, arm)


## A camp's training of men of `arm` for its panel: {queued, trained, recruits ([villager
## index, name] of those training there), progress (0..1, the one furthest
## along), waiting ("wood", "bows", "shields": a recruit waits for their kit, "villager": no
## free villager to take it up, "trainer": drilling waits (drill_rate 0),
## else "")}.
func training_info(b: PlacedBuilding, arm := "spear") -> Dictionary:
	var order: Dictionary = train_orders.get(b, {})
	var info := {"queued": _queued(b, arm), "trained": int(order.get(KITS[arm][2], 0)),
		"recruits": [], "progress": 0.0, "waiting": ""}
	var helpers := 0
	for i in _workers.size():
		var w := _workers[i]
		if w.job == Job.HELPER:
			helpers += 1
		elif w.job == Job.TRAINEE and w.workplace == b and w.arm == arm:
			info.recruits.append([i, w.name])
			info.progress = maxf(info.progress, _drill_progress(w))
			if w.state == St.WAIT and not w.paid:
				info.waiting = _kit(arm)
	if int(info.queued) > 0 and (info.recruits as Array).is_empty() and helpers == 0:
		info.waiting = "villager"
	elif not (info.recruits as Array).is_empty() and info.waiting == "" and _drill_rate(b, arm) <= 0.0:
		info.waiting = "trainer"
	return info


## drill_rate at `camp` (1 if unset); for the other arms arm_rate.
func _drill_rate(camp: PlacedBuilding, arm := "spear") -> float:
	if arm != "spear":
		return float(arm_rate.call(camp, arm)) if arm_rate.is_valid() else 1.0
	return float(drill_rate.call(camp)) if drill_rate.is_valid() else 1.0


## What the stock lacks for the spears (bows) of `n` more recruits at b, on top of
## those queued whose wood is not fetched yet: resource -> units missing
## ({} if affordable). Nothing is reserved, so helpers may still use it up.
func training_shortfall(b: PlacedBuilding, n := 1, arm := "spear") -> Dictionary:
	var unpaid := _queued(b, arm) + n
	for w in _recruits(b, arm):
		if w.paid or w.carry != "":
			unpaid -= 1
	var out := {}
	var cost: Dictionary = KITS[arm][0]
	for res: String in cost:
		var short := int(cost[res]) * unpaid - economy.amount(res)
		if short > 0:
			out[res] = short
	return out


func _recruits(b: PlacedBuilding, arm := "spear") -> Array[Worker]:
	var out: Array[Worker] = []
	for w in _workers:
		if w.job == Job.TRAINEE and w.workplace == b and w.arm == arm:
			out.append(w)
	return out


## Camp `b` wants another recruit: more queued than are training there,
## TRAINEES at most of each kind.
func _wants_recruit(b: PlacedBuilding, arm: String) -> bool:
	return not broken.has(b) and _recruits(b, arm).size() < mini(_queued(b, arm), TRAINEES)


## The training camp nearest to `from` that wants another recruit
## (_wants_recruit); null if none.
func _camp_wanting_recruit(from: Vector2) -> PlacedBuilding:
	var best: PlacedBuilding = null
	var best_d := INF
	for b: PlacedBuilding in train_orders:
		if not is_instance_valid(b.node):
			continue
		if not KITS.keys().any(func(arm: String) -> bool: return _wants_recruit(b, arm)):
			continue
		var d := from.distance_to(_door(b))
		if d < best_d:
			best = b
			best_d = d
	return best


## A helper takes up a man queued at `camp` (KITS' order: a spearman first).
func _make_recruit(w: Worker, camp: PlacedBuilding) -> void:
	_drop_task(w)
	w.arm = "spear"
	for arm: String in KITS:
		if _wants_recruit(camp, arm):
			w.arm = arm
			break
	w.job = Job.TRAINEE
	w.workplace = camp
	w.work = _door(camp)
	w.spots = PackedVector2Array()
	w.paid = false
	w.drill_left = -1.0
	w.dummy = -1


## Recruits beyond the camp's queue (it was shortened) go back to building,
## those least far along first; the wood of their spear is left there.
func _release_recruits(b: PlacedBuilding, arm := "spear") -> void:
	var list := _recruits(b, arm)
	var keep := _queued(b, arm)
	if list.size() <= keep:
		return
	list.sort_custom(func(x: Worker, y: Worker) -> bool: return _drill_progress(x) > _drill_progress(y))
	for i in range(keep, list.size()):
		var w := list[i]
		var wood := w.carry != "" and w.carry != PERSON # (someone carried home stays carried)
		if w.paid or wood:
			var n := _kit_units(arm)
			if storage:
				storage.deposit(_kit(arm), n, w.pos if wood else w.work, null, true)
			else:
				economy.add(_kit(arm), n, true)
		if wood:
			w.carry = ""
		w.from = null
		w.job = Job.HELPER
		w.workplace = null
		w.work = _hall()
		w.paid = false
		w.drill_left = -1.0
		w.dummy = -1
		if w.state != St.HOME and w.state != St.TO_HOME and not _held_up(w):
			_next_cycle(w)


## How far along a recruit's drilling is (0..1).
func _drill_progress(w: Worker) -> float:
	var left := w.timer if w.state == St.CRAFT else w.drill_left
	return clampf(1.0 - left / TRAIN_TIME, 0.0, 1.0) if left >= 0.0 else 0.0


## Where a recruit drills: beside one of the camp's dummies that no other
## recruit of their kind has (on its outer side, facing in; archers: off in
## front of it): [where they stand, the dummy] (map positions).
func _drill_spot(w: Worker) -> Array:
	var b := w.workplace
	var mi := b.node as MeshInstance3D
	var dummies: PackedVector3Array = mi.mesh.get_meta("dummies", PackedVector3Array()) \
			if mi and mi.mesh else PackedVector3Array()
	if dummies.is_empty():
		return [w.work, Vector2(b.node.position.x, b.node.position.z)]
	var taken: Array[int] = []
	for o in _recruits(b, w.arm):
		if o != w and o.dummy >= 0:
			taken.append(o.dummy)
	if w.dummy < 0 or w.dummy >= dummies.size() or taken.has(w.dummy):
		w.dummy = 0
		for i in dummies.size():
			if not taken.has(i):
				w.dummy = i
				break
	var p := dummies[w.dummy]
	var side := -1.0 if p.x < 0.0 else 1.0
	var reach := -DRILL_REACH if w.arm == "shield" else DRILL_REACH # (clear of the spear recruits)
	var stand := b.node.transform * (p + Vector3(side * reach, 0, 0.03))
	var at := b.node.transform * p
	if w.arm == "axe":
		stand = b.node.transform * (p + Vector3(0, 0, 0.3)) # (before it)
	if w.arm == "bow":
		stand = b.node.transform * (p + Vector3(side * SHOOT_SIDE, 0, SHOOT_FRONT))
		return [_paths.walkable_position(Vector2(stand.x, stand.z)), Vector2(at.x, at.z)]
	return [Vector2(stand.x, stand.z), Vector2(at.x, at.z)]


func _recruit_arrive(w: Worker) -> void:
	match w.state:
		St.TO_SOURCE:
			var res := _kit(w.arm)
			var n := _kit_units(w.arm)
			var use := String(KITS[w.arm][3])
			var ok := storage.withdraw(w.from, res, n, false, use) if storage \
					else economy.take(res, n, false, use)
			w.from = null
			if ok:
				w.carry = res
				_go(w, St.TO_WORKSHOP, _drill_spot(w)[0], true)
			else:
				w.state = St.WAIT # taken first by someone else
				w.timer = 2.0
		St.TO_WORKSHOP:
			# The wood is their spear now: drill at the dummy.
			w.carry = ""
			w.paid = true
			w.face = _drill_spot(w)[1]
			_turn_to(w, w.face)
			w.state = St.CRAFT
			w.timer = w.drill_left if w.drill_left > 0.0 else TRAIN_TIME
			w.drill_left = -1.0
			w.anim = 0.0
			w.beat = -1


## Training done: one off the camp's queue, and the recruit leaves the
## villagers to be a spearman (trained) - their bed goes with them, so the
## population stays the same and no newcomer takes their place.
func _graduate(w: Worker) -> void:
	if not _workers.has(w) or w.job != Job.TRAINEE:
		return
	var camp := w.workplace
	var order: Dictionary = train_orders.get(camp, {})
	if not order.is_empty():
		var key: String = KITS[w.arm][1]
		var done: String = KITS[w.arm][2]
		order[key] = maxi(int(order[key]) - 1, 0)
		order[done] = int(order[done]) + 1
	var person := w.name
	var at := w.pos
	_leave(w, false) # (house_guard announces the population)
	_relocate_homes() # (one by the fire takes the bed)
	trained.emit(person, at, camp, w.arm)


func _done_working(w: Worker) -> void:
	match w.state:
		St.WAIT, St.LEARN:
			_next_cycle(w)
		St.GATHER:
			if w.round != "" and w.round != "brew":
				if w.round == "reed":
					_bundles += 1
					_drying[w.workplace][w.slot] = _bundles
				w.round = ""
				_carry_off(w)
				return
			w.round = ""
			if w.heals:
				if _working_hours(w):
					_next_cycle(w) # (on with it, while they are hurt)
				else:
					_drop_task(w)
					_go(w, St.TO_HOME, w.home)
				return
			if w.gathers != "":
				w.carry = w.gathers
				_go(w, St.TO_DROP, _drop_point(w, w.gathers, _hall()))
				return
			if _carries(w): # (_cut_by_hand: off to the site with it)
				_unclaim(w)
				if not construction.alive(w.site):
					_drop_task(w)
					_next_cycle(w)
					return
				w.carry = w.res
				_go(w, St.TO_DROP, _paths.walkable_position(construction.take_spot(w.site)))
				return
			if w.job == Job.WOODCUTTER and (w.felled != null or w.prop != Vector2.INF):
				_timber_done(w)
				return
			if (w.job == Job.GATHERER or w.job == Job.HEALER) and w.prop != Vector2.INF and mushroom_picker.is_valid():
				mushroom_picker.call(w.prop, FORAGE_KIND[w.finds])
			if w.job == Job.FARMER and village.field_work.has(w.field):
				_ploughed(w)
				return
			_unclaim(w)
			_gathered(w)
			if w.held < CARRY_LOAD and _gather_more(w):
				return
			_carry_off(w)
		St.TIMBER:
			if w.job == Job.WOODCUTTER and _timber_alive(w):
				_to_felled(w) # on to cutting it up
			elif w.job != Job.HELPER and not w.helping:
				_carry_off(w)
			elif _working_hours(w):
				_next_cycle(w)
			else:
				_go(w, St.TO_HOME, w.home)
		St.CRAFT:
			if w.boat:
				_boat_done(w)
				return
			if w.job == Job.TRAINEE:
				_graduate.call_deferred(w) # (not while _process walks the workers)
				return
			if w.saws:
				w.saws = false
				if w.log.has("trunk"):
					logs.sawn(w.log.trunk)
				economy.record_sawn(TRUNK_WOOD, _workplace_activity(w) if w.job == Job.WOODCUTTER else Buildings.building_name("woodcamp"))
				w.log = {}
				w.held = MILL_PLANKS if w.job == Job.SAWYER else SAWN_PLANKS
				w.carry = "planks"
				_go(w, St.TO_DROP, _drop_point(w, w.carry, w.work))
				return
			_next_cycle(w)


## Sets off for `to` (a little off it, so a crowd spreads - unless `exact`:
## a spot beside a tree or mushroom, at the water's edge).
func _go(w: Worker, state: int, to: Vector2, exact := false) -> void:
	w.running = false # (a fence walk ends with any new way)
	w.fleeing = false
	w.state = state
	w.target = to if exact else to + Vector2(_rng.randf_range(-0.25, 0.25), _rng.randf_range(-0.25, 0.25))
	# (Up on a yard's deck: off it first, the way they came.)
	var off := CraftSteps.way(w.craft_spot, {}) if not w.craft_spot.is_empty() else PackedVector3Array()
	var here := w.pos
	var by := PackedVector2Array()
	if not off.is_empty():
		if w.job == Job.DIGGER: # (out of the pit)
			w.owed += (_way_long(w.sprite.position, off) * 2.0) / speed
		w.craft_way = off
		w.craft_off = true
		here = Vector2(off[off.size() - 1].x, off[off.size() - 1].z)
	else:
		if not w.craft_spot.is_empty(): # (on from where they stand in the yard)
			var from: Vector3 = w.craft_spot.at if w.craft_way.is_empty() else w.sprite.position
			here = Vector2(from.x, from.z)
			w.pos = here
			by = CraftSteps.round_trunk(w.craft_spot.trunk, here, w.target) if w.craft_spot.has("trunk") else by
			if w.craft_spot.has("yard") and is_instance_valid(w.craft_spot.yard):
				# (Out of the charburner's yard on the side they are bound for.)
				var out := _paths.walkable_position(here + (w.target - here).limit_length(2.6))
				by = (w.craft_spot.yard as CharcoalYard).way_round(here, out)
				by.append(out)
		_craft_leave(w)
	w.path = _way(here if by.is_empty() else by[by.size() - 1], w.target)
	if not by.is_empty():
		by.append_array(w.path)
		w.path = by
	w.path_i = 0


static func _way_long(from: Vector3, way: PackedVector3Array) -> float:
	var long := 0.0
	for p in way:
		long += Vector2(p.x - from.x, p.z - from.z).length()
		from = p
	return long


## The way from `a` to `b`: on their own walk grid - or on far_paths (if
## set) with an end out past it, or where theirs ends short (the way round
## runs outside it), if that leads closer.
func _way(a: Vector2, b: Vector2) -> PackedVector2Array:
	var own := _paths.path(a, b)
	if far_paths == null:
		return own
	var box := _paths.bounds().grow(-1.5)
	var inside := box.has_point(a) and box.has_point(b)
	var miss := own[own.size() - 1].distance_to(b) if not own.is_empty() else INF
	if inside and miss < 1.0:
		return own
	var far := far_paths.path(a, b)
	if not inside and box.has_point(a) and (far.is_empty() or far[far.size() - 1].distance_to(b) > 1.0):
		# (Shut in between the huts, as the coarser far grid sees it: out to
		# the middle of the village on their own one first.)
		var mid := far_paths.walkable_position(town.spawn_pos)
		var on := far_paths.path(mid, b)
		if not on.is_empty() and on[on.size() - 1].distance_to(b) <= 1.0:
			var out := _paths.path(a, mid)
			out.append_array(on)
			return out
	if far.is_empty() or (inside and far[far.size() - 1].distance_to(b) >= miss):
		return own
	return far



## Follows the path; true on arrival.
func _walk(w: Worker, delta: float) -> bool:
	var here := w.pos
	var step := speed * delta * (_overlay.walk_factor(here) if _overlay else 1.0) * _pace(w)
	while w.path_i < w.path.size():
		var to := w.path[w.path_i] - here
		var d := to.length()
		if d > step:
			_place(w, here + to / d * step)
			return false
		here = w.path[w.path_i]
		step -= d
		w.path_i += 1
	_place(w, here)
	return true


## Walking speed (share): slow along a fence or a wall going up beside them
## - a carpenter as slow as their work goes (_work_speed: no tools).
func _pace(w: Worker) -> float:
	if w.state == St.TO_STORY:
		return w.story_pace
	if w.fleeing or (w.heals and w.state == St.TO_WORKSHOP and w.pos.distance_to(w.target) > 2.0):
		return FLEE_PACE # (a healer runs to the hurt)
	if w.carry == TRUNK:
		return TRUNK_PACE
	if not w.running:
		return 1.0
	if w.pile != null and w.job == Job.MASON:
		return FENCE_PACE * STONE_PACE * _work_speed(w)
	return FENCE_PACE * (_work_speed(w) if w.job == Job.CARPENTER else 1.0)


## Refreshes the walk grid in a cell, e.g. after a site was laid out there.
func refresh_paths(cell_id: int) -> void:
	if gen and village:
		_build_paths(Land.cell_rect(gen, cell_id))


## (Re)builds the walk grid, e.g. after a road was built.
func rebuild_paths() -> void:
	if gen and village:
		_build_paths()


## Rebuilds the walk grid; with `changed` (map space) only that area is
## recomputed, as long as the grid still covers everything.
func _build_paths(changed := Rect2()) -> void:
	var pts := PackedVector2Array(_doors.values())
	pts.append_array(_work_spots)
	pts.append_array(_fields)
	for b in town.buildings():
		pts.append(Vector2(b.node.position.x, b.node.position.z))
	# Construction sites: helpers walk there, and around them, not through.
	for fp in town.site_shapes():
		pts.append_array(fp)
	if construction:
		pts.append_array(construction.wall_points())
	if pts.is_empty() and town.fire_pos.is_finite(): # (a home village without a building: by its fire)
		pts.append(town.fire_pos)
	if pts.is_empty():
		return
	_bounds = Rect2(pts[0], Vector2.ZERO)
	for p in pts:
		_bounds = _bounds.expand(p)
	_bounds = _bounds.grow(6.0)
	if changed.has_area() and _paths.bounds().encloses(_bounds):
		_paths.refresh(changed)
		return
	_paths.build(gen, village, _bounds, WalkPaths.STEP, _overlay)


func _place(w: Worker, p: Vector2) -> void:
	var y := gen.walk_at(p)
	if w.job == Job.SAWYER: # (on the mill's deck)
		y = maxf(y, logs.floor_at(p))
	w.sprite.position = Vector3(p.x, y + 0.03, p.y)


func _animate(w: Worker, delta: float, cam: Camera3D) -> void:
	if not w.sprite.visible:
		return
	w.sprite.modulate = Color.WHITE if is_same(_look(w), _folk) else SPEC_LIGHT
	var key := _carried_look(w) + ("+t" if _torch_on() else "")
	var sheets := w.sheets if not w.sheets.is_empty() else _sheets
	var asleep := _asleep(w)
	_update_sleep_mark(w, asleep, cam)
	if _lying(w) or asleep:
		# Fallen (or resting by the fire): on their side, no torch. Asleep
		# by the fire: so too, the head away from it, the feet to the warmth.
		w.sprite.texture = sheets[""]
		w.sprite.frame = (_down_row * FRAMES + (1 if asleep else 0)) if _down_row >= 0 else ROW_PUT * FRAMES + FRAMES - 1
		if asleep and w.state == St.STORY:
			_face(w, w.pos * 2.0 - w.face, cam)
		elif asleep and town.fire_pos.is_finite():
			_face(w, w.pos * 2.0 - town.fire_pos, cam)
		return
	if w.carry == PERSON:
		w.sprite.texture = _person_sheet(w, _torch_on())
	else:
		w.sprite.texture = sheets.get(key, sheets[""])
	if not w.craft_way.is_empty() and (w.craft_off or w.state in [St.CRAFT, St.LEARN, St.GATHER, St.FELL]):
		# Between two places in their yard (or off its deck).
		w.anim += delta * WALK_FRAMES * speed
		w.sprite.frame = int(w.anim) % FRAMES
		if cam:
			var sx := (w.craft_way[0] - w.sprite.position).dot(cam.global_basis.x)
			if absf(sx) > 0.05:
				w.sprite.flip_h = sx < 0.0
		return
	if w.craft_kind != "" and w.state in [St.CRAFT, St.LEARN, St.GATHER, St.FELL, St.TIMBER] and _work_row0 >= 0:
		if w.craft_spot.has("side"):
			w.sprite.flip_h = float(w.craft_spot.side) < 0.0
		if w.craft_kind == CraftSteps.REST or (w.breath > 0.0 and w.job == Job.SMITH):
			w.sprite.frame = 0
			return
		w.sprite.frame = (_work_row0 + WORK_KINDS.find(w.craft_kind)) * FRAMES + _work_frame(w, w.craft_kind, delta)
		return
	var walking := w.state in [St.TO_SOURCE, St.TO_WORKSHOP, St.TO_DROP, St.TO_HOME, St.FETCH, St.BRING, St.TO_STORY]
	if walking:
		w.anim += delta * WALK_FRAMES * speed * _pace(w)
		w.sprite.frame = int(w.anim) % FRAMES
		var to := (w.path[w.path_i] if w.path_i < w.path.size() else w.target) - w.pos
		if cam and to.length() > 0.05:
			var sx := to.x * cam.global_basis.x.x + to.y * cam.global_basis.x.z
			if absf(sx) > 0.05:
				w.sprite.flip_h = sx < 0.0
	elif w.saws and w.heave in [Heave.WALK, Heave.BEND]:
		_face(w, w.face, cam)
		if w.heave == Heave.WALK:
			w.anim += delta * WALK_FRAMES * speed * TRUNK_PACE
			w.sprite.frame = int(w.anim) % FRAMES
		else:
			w.sprite.frame = ROW_PUT * FRAMES + clampi(int(w.bent * FRAMES), 0, FRAMES - 1)
	elif w.state == St.STORY:
		# A story's errand (story_send): the spade going, turned to the work
		# (or just standing there).
		_face(w, w.face, cam)
		if not w.story_work:
			w.sprite.frame = ROW_PUT * FRAMES + 1 if w.story_pose == 1 and _rows > ROW_PUT \
				else int(w.anim) % FRAMES if w.story_pose == 3 else 0 # (3: on a ladder, Lookouts)
		elif _work_row0 >= 0:
			w.sprite.frame = (_work_row0 + WORK_KINDS.find(STORY_TOOL)) * FRAMES + _work_frame(w, STORY_TOOL, delta)
		else:
			w.anim += delta * 3.2
			w.sprite.frame = (int(w.anim) % 2) * 2 + 1
	elif w.roper and w.state == St.GATHER:
		_rope_pose(w, delta, cam)
	elif w.job == Job.ROPEMAKER and w.state == St.LEARN and _rows > ROW_PUT:
		# An apprentice at the wheel's handle: down with it and up again.
		_face(w, w.face, cam)
		w.anim += delta
		w.sprite.frame = ROW_PUT * FRAMES + int(w.anim * PUMP_RATE * 2.0) % 2
	elif w.job == Job.SMITH and w.yard != "" and (w.state == St.CRAFT or w.state == St.LEARN) and _work_row0 >= 0:
		# In the forge's yard: bent over the bellows' lever and up again (the
		# coals flare), the anvil in bouts with a breath between, the
		# charcoal shovelled.
		_face(w, w.face, cam)
		w.sprite.frame = _yard_frame(w, delta)
	elif w.state == St.CRAFT and w.job == Job.TRAINEE and _drill_rate(w.workplace, w.arm) <= 0.0:
		# A recruit with no trainer at the camp (drill_rate 0): standing at
		# their dummy, turned to it, waiting.
		_face(w, w.face, cam)
		w.sprite.frame = 0
	elif (w.state in [St.GATHER, St.FELL, St.TIMBER, St.LEARN] or (w.state == St.CRAFT and (w.job == Job.TRAINEE or w.saws))) \
			and _work_row0 >= 0 and JOB_WORK.has(w.job):
		# Working: the job's own animation, turned toward the work (again
		# each frame: the camera may turn).
		_face(w, w.face, cam)
		# (A carpenter helping fell a site's tree swings an axe too.)
		if w.job == Job.FARMER and w.field >= 0 and not village.field_work.has(w.field):
			w.sprite.frame = (_work_row0 + WORK_KINDS.find("sickle")) * FRAMES + _work_frame(w, "sickle", delta) # (ripe: cut)
			return
		var kind: String = JOB_WORK[Job.HELPER] if w.helping and w.state in [St.FELL, St.TIMBER] else JOB_WORK[w.job]
		if w.job == Job.TRAINEE and w.arm != "spear":
			kind = "bow" if w.arm == "bow" else "axe"
		if w.saws:
			kind = "carriage" if w.job == Job.SAWYER else "trestle"
		if w.gathers != "":
			kind = HAND_TOOL[w.gathers]
		w.sprite.frame = (_work_row0 + WORK_KINDS.find(kind)) * FRAMES + _work_frame(w, kind, delta)
	elif (w.state == St.LEARN or (w.state == St.CRAFT and (w.boat or w.bow))) and _rows > ROW_PUT:
		# Hammering on and on, crouched (a boat at the yard; an apprentice
		# beside a carpenter or boatwright at work).
		_face(w, w.face, cam)
		w.sprite.frame = ROW_PUT * FRAMES + _hammer_frame(w, delta)
	elif w.state == St.WAIT and w.craft != "" and (_at_fire(w) or (w.rank == RANK_APPRENTICE and not w.idle)):
		# Waiting by the fire, turned to it (some crouched, warming their
		# hands); an apprentice turned to their master.
		var fire := _at_fire(w)
		var to: Vector2 = town.fire_pos if fire else w.face
		if to.is_finite():
			_face(w, to, cam)
		w.sprite.frame = ROW_PUT * FRAMES + 1 if fire and w.crouch and _rows > ROW_PUT else 0
	elif w.state == St.HOME:
		# Out by the fire for the night (no bed), not asleep yet: standing,
		# turned to it.
		if town.fire_pos.is_finite():
			_face(w, town.fire_pos, cam)
		w.sprite.frame = 0
	elif w.state in [St.GATHER, St.CRAFT, St.FELL, St.TIMBER]:
		# Others (sawyer, water carrier): a steady two-frame swing.
		w.anim += delta * 3.2
		w.sprite.frame = (int(w.anim) % 2) * 2 + 1
	elif (w.state == St.PUT or w.state == St.PICK) and _rows > ROW_PUT:
		# Down through the row with the load, crouched, (helpers: a few
		# strikes,) back up without it.
		var t := w.timer
		var hammer := _hammer_time(w)
		var f := FRAMES - 1
		if t < PUT_DOWN:
			f = int(t / PUT_DOWN * FRAMES)
		elif t >= PUT_DOWN + PUT_HOLD and t < PUT_DOWN + PUT_HOLD + hammer:
			var strike := hammer / HAMMER_STRIKES
			var k := fmod(t - PUT_DOWN - PUT_HOLD, strike) / strike
			f = HAMMER_FRAMES[mini(int(k * HAMMER_FRAMES.size()), HAMMER_FRAMES.size() - 1)]
		elif t >= PUT_DOWN + PUT_HOLD + hammer:
			f = FRAMES - 1 - int((t - PUT_DOWN - PUT_HOLD - hammer) / PUT_UP * FRAMES)
		w.sprite.frame = ROW_PUT * FRAMES + clampi(f, 0, FRAMES - 1)
	else:
		w.sprite.frame = 0


# ---------------------------------------------------------------------------
# Work: animation, strikes, the fisher's float, what they work at
# ---------------------------------------------------------------------------

## Frame of work animation `kind` now (advanced by `delta`); the strike
## lands as its frame begins. Fishers wait, the rod tip dipping, until the
## bite in their last ROD_CATCH seconds: struck, then landed. Watching a
## tree fall: the axe lowered.
func _work_frame(w: Worker, kind: String, delta: float) -> int:
	if w.state == St.TIMBER:
		return FRAMES - 1
	w.anim += delta
	var timing: Array = WORK_TIMES[kind]
	var times: Array = timing[0]
	var f := 0
	if kind == "rod":
		if w.timer < ROD_CATCH:
			f = 2 if w.timer > ROD_CATCH * 0.55 else 3
		else:
			f = int(w.anim / float(times[0])) % 2
	else:
		var cycle := 0.0
		for d: float in times:
			cycle += d
		var t := fmod(w.anim, cycle)
		while f < FRAMES - 1 and t >= float(times[f]):
			t -= float(times[f])
			f += 1
	if f != w.beat:
		if f == int(timing[1]):
			_work_hit(w, kind)
		w.beat = f
	return f


## A strike lands on what they work at (_task_of): its bits fly off that very
## place. False: as any other (_work_hit).
func _task_hit(w: Worker, kind: String) -> bool:
	var hit: Vector3 = w.craft_spot.hit + (w.craft_spot.lift as Vector3)
	var at := Vector2(hit.x, hit.z)
	if w.burner and w.state == St.GATHER:
		_burn_stroke(w)
	match kind:
		"axe" when w.job == Job.TRAINEE:
			_burst_at(hit, BIT_REED, 3)
		"axe", "split":
			chop.emit(at)
			_burst_at(hit, BIT_CHIPS, 4)
		"spear":
			_burst_at(hit, BIT_REED, 3)
		"pick":
			_burst_at(hit, BIT_DIRT, 2)
		"pickaxe" when w.job != Job.SMITH:
			_burst_at(hit, BIT_STONE, 4)
		"chisel":
			knocked.emit(at)
			_burst_at(hit, BIT_STONE, 2)
		"flail", "tie":
			_burst_at(hit, CORD, 3 if kind == "flail" else 1)
		"rake", "pat", "clad":
			_burst_at(hit, BIT_PEAT if w.peat or w.job == Job.BURNER and kind == "rake" else BIT_DIRT, 2)
		"dip":
			_burst_at(hit, BIT_SPLASH, 6)
		"hang", "fhang", "knife", "stir", "bowl", "light", "lay", "push", "heft", "prop", "haul":
			pass
		_:
			return false
	return true


## A strike lands: the axe's chop (sound) and chips off the trunk, clods
## from hoe and spade, cut reed, a crumb of earth off the mushroom, straw off a
## training dummy, the splash of a fish.
func _work_hit(w: Worker, kind: String) -> void:
	var to := w.face - w.pos
	var dir := to.normalized() if to.length() > 0.01 else Vector2.ZERO
	if w.craft_good == "task" and w.craft_spot.has("hit") and _task_hit(w, kind):
		return
	match kind:
		"axe" when w.job == Job.TRAINEE:
			_burst(w.pos + dir * to.length() * 0.85, 0.3, BIT_REED, 3) # (straw off the dummy)
		"axe" when w.craft_kind != "" and w.craft_spot.has("hit"):
			var at: Vector3 = w.craft_spot.hit
			chop.emit(Vector2(at.x, at.z))
			_burst_at(at + (w.craft_spot.lift as Vector3), BIT_CHIPS, 4)
		"axe":
			chop.emit(w.pos)
			var low := w.felled != null # cutting up a trunk on the ground
			_burst(w.pos + dir * minf(to.length(), FELL_REACH) * 0.8, 0.12 if low else 0.35, BIT_CHIPS, 4)
		"hoe":
			_burst(w.pos + dir * 0.4, 0.04, BIT_DIRT, 4)
		"spade":
			# Earth (bog ore: rust-red lumps); peat, a smith's too.
			var col := BIT_DIRT
			if w.job == Job.SMITH or w.job == Job.BURNER:
				col = BIT_PEAT
			elif w.job == Job.DIGGER and w.peat:
				col = BIT_PEAT
			elif w.job == Job.DIGGER and _yield(w)[1] == "ore":
				col = BIT_ORE
			_burst(w.pos + dir * 0.35, 0.15, col, 5)
			if w.state == St.STORY:
				dug.emit(w.pos)
		"sickle":
			_burst(w.pos + dir * 0.4, 0.1, BIT_REED, 3)
		"trestle", "carriage":
			_burst(w.face, 0.3, BIT_CHIPS, 2)
			if kind == "trestle" and w.heave == Heave.NONE:
				sawed.emit(w.face, false)
		"pick" when w.heals:
			_burst(w.pos + dir * minf(to.length(), 0.6), 0.3, BIT_HERB, 3)
		"pick":
			_burst(w.pos + dir * minf(to.length(), MUSHROOM_REACH), 0.05, BIT_DIRT, 2)
		"spear":
			# Straw flying off the dummy.
			_burst(w.pos + dir * to.length() * 0.85, 0.3, BIT_REED, 3)
		"bow":
			var ground := gen.surface_at(w.face)
			arrow_loosed.emit(w.sprite.position + Vector3(0, 0.35, 0), Vector3(w.face.x, ground + 0.25, w.face.y))
		"pickaxe":
			if w.job == Job.SMITH and w.yard == "pickaxe":
				_anvil_strike(w) # (sparks off the anvil, a breath after a bout)
				return
			# Grit off the rock (an apprentice's practice strokes too).
			_burst(w.pos + dir * 0.4, 0.15, BIT_STONE, 4)
		"saw", "shave", "mallet", "bmallet", "tie", "btie", "brush", "push":
			# (Off the very place the stroke lands at.)
			var hit: Vector3 = w.craft_spot.get("hit", w.sprite.position) + (w.craft_spot.get("lift", Vector3.ZERO) as Vector3)
			if kind == "mallet" or kind == "bmallet":
				knocked.emit(Vector2(hit.x, hit.z))
			if kind == "tie" or kind == "btie":
				if w.job == Job.BOATWRIGHT:
					_burst_at(hit, BIT_REED, 2)
			elif kind != "brush" and kind != "push":
				_burst_at(hit, BIT_CHIPS, 3 if kind == "shave" else 2)
		"rod":
			if w.water != Vector2.INF:
				_burst_at(Vector3(w.water.x, _water_y(w.water), w.water.y), BIT_SPLASH, 6)


func _burst(p: Vector2, h: float, col: Color, n: int) -> void:
	_burst_at(Vector3(p.x, gen.surface_at(p) + h, p.y), col, n)


## A few pixel bits thrown up from `at` that fall back and are gone in half
## a second (chips, clods, cut reed, a splash).
func _burst_at(at: Vector3, col: Color, n: int) -> void:
	var b := CPUParticles3D.new()
	b.emitting = false # only once it stands in place
	b.one_shot = true
	b.explosiveness = 0.95
	b.amount = n
	b.lifetime = 0.5
	var q := QuadMesh.new()
	q.size = Vector2.ONE * CameraController.SPRITE_PIXEL
	q.material = _bit_material()
	b.mesh = q
	b.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	b.emission_sphere_radius = 0.05
	b.direction = Vector3.UP
	b.spread = 60.0
	b.gravity = Vector3(0, -5.0, 0)
	b.initial_velocity_min = 0.8
	b.initial_velocity_max = 1.4
	b.color = col
	add_child(b)
	b.position = at
	b.emitting = true
	b.finished.connect(b.queue_free)


static var _bit_mat: StandardMaterial3D

static func _bit_material() -> StandardMaterial3D:
	if _bit_mat == null:
		_bit_mat = StandardMaterial3D.new()
		_bit_mat.vertex_color_use_as_albedo = true
		_bit_mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
		_bit_mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	return _bit_mat


## A fisher's float on the water and the line to it from the rod's tip,
## while they wait for a bite (slack, the float bobbing; taut and pulled
## under on the strike; gone once the fish is out).
func _update_fishing(w: Worker, cam: Camera3D) -> void:
	var on := w.job == Job.FISHER and w.state == St.GATHER and w.round == "" and w.water != Vector2.INF and cam != null \
		and w.sprite.visible and w.timer > ROD_CATCH * 0.55 and not _rod_tips.is_empty()
	if w.bobber == null:
		if not on:
			return
		w.bobber = _float_sprite()
		add_child(w.bobber)
		w.line = _line_mesh()
		add_child(w.line)
	w.bobber.visible = on
	w.line.visible = on
	if not on:
		return
	var bite := w.timer < ROD_CATCH
	var bob := sin(Time.get_ticks_msec() * 0.0026 + w.shift * 900.0) * 0.012 - (0.04 if bite else 0.0)
	var fp := Vector3(w.water.x, _water_y(w.water) + bob, w.water.y)
	w.bobber.position = fp
	# The rod's tip in this frame (billboard space, like the torch's).
	var tip: Vector2i = _rod_tips[w.sprite.frame % FRAMES]
	var px := CameraController.SPRITE_PIXEL
	var x := float(tip.x) + 0.5 - FRAME_W * 0.5
	if w.sprite.flip_h:
		x = -x
	var b := cam.global_basis
	var rp := w.sprite.position + b.x * x * px + CameraController.upright(cam) * (float(_frame_h - tip.y) - 0.5) * px + b.z * 0.05
	var sag := 0.0 if bite else rp.distance_to(fp) * 0.12
	var im := w.line.mesh as ImmediateMesh
	im.clear_surfaces()
	im.surface_begin(Mesh.PRIMITIVE_LINE_STRIP)
	for k in 9:
		var u := k / 8.0
		im.surface_add_vertex(rp.lerp(fp, u) - Vector3(0.0, sag * sin(PI * u), 0.0))
	im.surface_end()


## The float: a red-topped pixel billboard, sitting a pixel deep.
static func _float_sprite() -> Sprite3D:
	var rows := [".D.", "DRD", "DWD", ".D."]
	var img := Image.create_empty(3, rows.size(), false, Image.FORMAT_RGBA8)
	var cols := {"D": Color(0.07, 0.05, 0.04), "R": Color(0.85, 0.16, 0.12), "W": Color(0.92, 0.9, 0.84)}
	for y in rows.size():
		for x in 3:
			var ch: String = rows[y][x]
			if cols.has(ch):
				img.set_pixel(x, y, cols[ch])
	var s := Sprite3D.new()
	s.texture = ImageTexture.create_from_image(img)
	s.pixel_size = CameraController.SPRITE_PIXEL
	s.centered = false
	s.offset = Vector2(-1.5, -1.0)
	s.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	s.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	s.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
	s.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	s.visible = false
	return s


## The fishing line (redrawn every frame, _update_fishing).
static func _line_mesh() -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = ImmediateMesh.new()
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = Color(0.86, 0.85, 0.78)
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.visible = false
	return mi


## Water surface height at `p` (a lake's level, or the river's).
func _water_y(p: Vector2) -> float:
	return maxf(gen.settings.water_level, gen.water_at(p))


## Direction from `p` to the water close by (the mean of the probe
## directions that find it), ZERO if there is none within 1.4.
func _water_dir(p: Vector2) -> Vector2:
	var sum := Vector2.ZERO
	for k in 16:
		var d := Vector2.from_angle(TAU * k / 16.0)
		for r: float in [0.7, 1.1, 1.5]:
			if _open_water(p + d * r):
				sum += d
				break
	return sum.normalized() if sum.length() > 0.01 else Vector2.ZERO


## Where the float lands: cast out along `d` from the bank - well out (so
## the line shows even when the water lies straight ahead of the camera),
## nearer where the water is narrow - on open water (INF if there is none).
func _float_spot(at: Vector2, d: Vector2) -> Vector2:
	for dist: float in [2.2, 1.9, 1.6, 1.3, 1.0, 0.8]:
		var p := at + d * dist
		if _open_water(p, 0.12):
			return p
	return Vector2.INF


## The camera's screen-right on the ground (map space).
func _screen_side() -> Vector2:
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return Vector2.RIGHT
	var s := Vector2(cam.global_basis.x.x, cam.global_basis.x.z)
	return s.normalized() if s.length() > 0.01 else Vector2.RIGHT


## Where to stand to work at `at` (a trunk, a mushroom): `reach` from it to the
## left or right as the camera sees it, so the stroke reads side-on - the
## side nearer `from`, unless only the other is dry.
func _beside(at: Vector2, reach: float, from: Vector2) -> Vector2:
	var s := _screen_side() * reach
	var a := at + s
	var b := at - s
	if a.distance_to(from) > b.distance_to(from):
		var t := a
		a = b
		b = t
	return a if _dry(a) or not _dry(b) else b


# Fish thin out where they are caught and come back in time, so that nobody
# can go to the same spot over and over (the user, 2026-12-31: "as if they
# would have to regrow there"). The water is counted in patches; all numbers
# are first guesses.

## A patch's side (m), the fish in a full one, the days an empty one takes to
## fill up again.
const FISH_PATCH := 5.0
const FISH_FULL := 6.0
const FISH_BACK := 1.5
## Under this share of its fish a bank fisher looks for a better place; how
## many times longer the wait is at one with none.
const FISH_THIN := 0.34
const FISH_SLOW := 3.0
## A boat isn't taken out for fewer fish than this.
const NET_LEAST := 4.0
## Patch -> fish missing there.
var _fished := {}


static func _patch(p: Vector2) -> Vector2i:
	return Vector2i((p / FISH_PATCH).floor())


## How many fish are left round `p`, 0 .. 1.
func fish_left(p: Vector2) -> float:
	return 1.0 - float(_fished.get(_patch(p), 0.0)) / FISH_FULL


func _take_fish(p: Vector2, n: float) -> void:
	var k := _patch(p)
	_fished[k] = minf(float(_fished.get(k, 0.0)) + n, FISH_FULL)


func _fish_come_back(days: float) -> void:
	for k: Vector2i in _fished.keys():
		var gone := float(_fished[k]) - days * FISH_FULL / FISH_BACK
		if gone <= 0.0:
			_fished.erase(k)
		else:
			_fished[k] = gone


## The water a fisher standing at `p` casts into; where `w`'s float is.
func _cast_from(p: Vector2) -> Vector2:
	var at := _float_spot(p, _water_dir(p))
	return at if at.is_finite() else p


func _fished_at(w: Worker) -> Vector2:
	return w.water if w.water.is_finite() else w.pos


## The place on the bank with the most fish, nobody else's; of like ones the
## best side-on (as _shore_spot).
func _fishing_spot(w: Worker) -> Vector2:
	var side := _screen_side()
	var best := w.work
	var best_k := -INF
	for p in w.spots:
		if not _in_reach(w.work, p):
			continue
		var at := _cast_from(p)
		var k := fish_left(at) * 2.0 + absf(_water_dir(p).dot(side)) * 0.4 + _rng.randf() * 0.4
		if _workers.any(func(o: Worker) -> bool: return o != w and o.job == Job.FISHER and o.trip == null \
				and (o.state == St.GATHER and _patch(_fished_at(o)) == _patch(at) or o.state == St.TO_SOURCE and o.target.distance_to(p) < 1.5)):
			k -= 1.0
		if k > best_k:
			best_k = k
			best = p
	return best


## The patches a net cast at `p` reaches: that one and those round it, as
## far as they are water: [patch, fish there].
func _net_patches(p: Vector2) -> Array:
	var out := []
	for y in range(-1, 2):
		for x in range(-1, 2):
			var k := _patch(p) + Vector2i(x, y)
			var n := FISH_FULL - float(_fished.get(k, 0.0))
			if n > 0.0 and (k == _patch(p) or _wet(k)):
				out.append([k, n])
	return out


## Whether there is water in patch `k` (looked at once: water stays).
var _wet_memo := {}
func _wet(k: Vector2i) -> bool:
	if not _wet_memo.has(k):
		_wet_memo[k] = [Vector2(0.5, 0.5), Vector2(0.2, 0.2), Vector2(0.8, 0.2), Vector2(0.2, 0.8), Vector2(0.8, 0.8)].any(
			func(o: Vector2) -> bool: return gen.is_water((Vector2(k) + o) * FISH_PATCH))
	return _wet_memo[k]


func _net_count(p: Vector2) -> float:
	return _net_patches(p).reduce(func(sum: float, e: Array) -> float: return sum + float(e[1]), 0.0)


## Where `w`'s boat goes to fish: of a few places out from `from` the one with
## the most fish, not by another boat. INF: hardly any anywhere.
func _net_spot(w: Worker, from: Vector2) -> Vector2:
	var best := Vector2.INF
	var most := NET_LEAST
	for i in 4:
		var p := boats.open_water_spot(from)
		if not p.is_finite(): # (a river: what room there is)
			p = boats.open_water_spot(from, 8.0, 26.0, 1.2)
			if not p.is_finite():
				break
		var n := _net_count(p)
		if _workers.any(func(o: Worker) -> bool: return o != w and o.trip != null and o.job == Job.FISHER \
				and o.trip_to.distance_to(p) < FISH_PATCH * 2.0):
			n *= 0.3
		if n >= most:
			most = n
			best = p
	return best


## Up to `n` fish into the net at `p`, from all the patches it reaches alike;
## how many it got.
func _net_fish(p: Vector2, n: int) -> int:
	var all := _net_patches(p)
	var there := _net_count(p)
	var got := mini(n, floori(there))
	for e: Array in all:
		_fished[e[0]] = float(_fished.get(e[0], 0.0)) + float(e[1]) / there * got
	return got


## A spot on the bank to fish / cut reed at: of a few picks the one whose
## water lies most to the side as the camera sees it (the line, the cut
## read best side-on).
func _shore_spot(w: Worker) -> Vector2:
	if w.job == Job.FISHER:
		return _fishing_spot(w)
	var side := _screen_side()
	var best := _pick(w.spots, w.work)
	var best_k := -1.0
	for i in 6:
		var p := _pick(w.spots, w.work)
		var k := absf(_water_dir(p).dot(side))
		if k > best_k:
			best = p
			best_k = k
	return best


## Whether they can walk from `from` to `to` (WalkPaths.reaches): what lies
## across a river with no way over is out of reach, however near.
func _in_reach(from: Vector2, to: Vector2) -> bool:
	return _paths.reaches(from, to)


## Where `w`'s ways to what they gather start: their workplace (work done,
## they go back there), else where they are.
func _reach_from(w: Worker) -> Vector2:
	return w.work if w.workplace != null else w.pos


## Claims a tree / mushroom (`kind`) for the worker: at random among the `among`
## nearest to `center` within `radius` that they can walk to and nobody else
## works at. False if there is none.
func _claim_prop(w: Worker, kind: String, center: Vector2, radius: float, among: int) -> bool:
	_unclaim(w)
	if not prop_finder.is_valid():
		return false
	var free: Array = (prop_finder.call(kind, center, radius) as Array).filter(func(p: Vector2) -> bool:
		return not _claims.has(_prop_key(p)) and _dry(p))
	if free.is_empty():
		return false
	free.sort_custom(func(a: Vector2, b: Vector2) -> bool:
		return a.distance_squared_to(center) < b.distance_squared_to(center))
	var from := _reach_from(w)
	while not free.is_empty():
		var i := _rng.randi() % mini(among, free.size())
		if _in_reach(from, free[i]):
			w.prop = free[i]
			_claims[_prop_key(w.prop)] = true
			return true
		free.remove_at(i)
	return false


## The nearest rings first: what gatherer `w` is after (Worker.finds).
func _claim_find(w: Worker, cs: float) -> bool:
	for far: float in [0.9, 1.6, FORAGE_FAR]:
		if _claim_prop(w, FORAGE_KIND[w.finds], w.work, cs * far, 6):
			return true
	return false


## A tree standing in the settlement's yards (SettledGround.yard_tree), if
## one is within `radius` of the woodcutter's camp: those go first, so the
## village opens up and every one of them is wood. False if there is none.
func _claim_yard_tree(w: Worker, radius: float) -> bool:
	if _overlay == null or _overlay.settled == null or not prop_finder.is_valid():
		return false
	var ground := _overlay.settled
	var free: Array = (prop_finder.call("tree", w.work, radius) as Array).filter(func(p: Vector2) -> bool:
		return ground.at(p) > ground.yard_tree and not _claims.has(_prop_key(p)) and _dry(p) and _in_reach(w.work, p))
	if free.is_empty():
		return false
	free.sort_custom(func(a: Vector2, b: Vector2) -> bool:
		return a.distance_squared_to(w.work) < b.distance_squared_to(w.work))
	_unclaim(w)
	w.prop = free[0]
	_claims[_prop_key(w.prop)] = true
	return true


func _unclaim(w: Worker) -> void:
	if w.prop != Vector2.INF:
		_claims.erase(_prop_key(w.prop))
	w.prop = Vector2.INF
	w.felled = null
	w.log_at = Vector2.INF


## Claims a felled tree (Timber) for the woodcutter: at random among the
## `among` nearest to `center` within `radius` nobody else works on (claimed
## by its stump, like a standing tree). False if there is none.
func _claim_felled(w: Worker, center: Vector2, radius: float, among: int) -> bool:
	_unclaim(w)
	if timber == null:
		return false
	var free := timber.find(center, radius).filter(func(f: Timber.Felled) -> bool:
		return not _claims.has(_prop_key(f.base)) and _dry(f.along(0.45)) and _in_reach(_reach_from(w), f.along(0.45)))
	if free.is_empty():
		return false
	w.felled = free[_rng.randi() % mini(among, free.size())]
	w.prop = w.felled.base
	_claims[_prop_key(w.prop)] = true
	return true


## The woodcutter's felled tree is still there (not cleared away under a new
## building, not carried off to the last log); if not, they let it go.
func _timber_alive(w: Worker) -> bool:
	if w.felled != null and timber != null and timber.alive(w.felled):
		return true
	if w.felled != null:
		_unclaim(w)
	return false


## Off to the next phase of the woodcutter's felled tree: beside the trunk
## to cut it into logs, or to the nearest log to carry it off.
func _to_felled(w: Worker) -> void:
	var f := w.felled
	if not f.cut:
		w.step = Step.CUT
		_go(w, St.TO_SOURCE, _paths.walkable_position(timber.cut_spot(f, w.pos)), true)
		return
	if f.trunk != null:
		# The trunk first, by its nearer end, where a saw wants it (still).
		if w.log.is_empty():
			w.log = logs.way(w)
		if w.log.is_empty():
			timber.chop_trunk(f)
		else:
			w.step = Step.TRUNK
			var xf: Transform3D = f.trunk
			var ends: Array[Vector2] = []
			for s: float in [-0.5, 0.5]:
				var p := xf.origin + xf.basis.x * s
				ends.append(Vector2(p.x, p.z))
			w.log_at = ends[0] if ends[0].distance_to(w.log.stand) < ends[1].distance_to(w.log.stand) else ends[1]
			var past := (w.log_at - Vector2(xf.origin.x, xf.origin.z)).normalized()
			_go(w, St.TO_SOURCE, _paths.walkable_position(w.log_at + past * PICK_REACH), true)
			return
	w.log = {}
	w.step = Step.CARRY
	w.log_at = timber.next_log(f, w.pos)
	if w.log_at == Vector2.INF:
		_unclaim(w)
		_go(w, St.TO_SOURCE, _pick(w.spots, w.work))
		return
	var off := w.pos - w.log_at
	var stand := w.log_at + (off.normalized() if off.length() > 0.01 else Vector2.RIGHT) * PICK_REACH
	_go(w, St.TO_SOURCE, _paths.walkable_position(stand), true)


## At the felled tree: chopping the trunk into logs (GATHER, the axe), or
## bending down for a log (PICK).
func _start_timber_work(w: Worker) -> void:
	if not _timber_alive(w):
		_next_cycle(w)
		return
	w.anim = 0.0
	w.beat = -1
	w.timer = 0.0
	if w.step == Step.CARRY:
		w.state = St.PICK
		w.face = w.log_at
	else:
		w.state = St.GATHER
		w.timer = _owed_off(w, CUT_TIME - _round_off(w)) * _rng.randf_range(0.85, 1.15) / _work_speed(w)
		w.face = w.felled.along(0.45)
	_turn_to(w, w.face)


## The woodcutter's chopping is done: the standing tree falls (they watch it
## come down, TIMBER), or the felled one lies cut into logs (off to the first).
func _timber_done(w: Worker) -> void:
	if w.felled != null:
		w.log = logs.way(w) if _timber_alive(w) and not w.felled.cut else {}
		if _timber_alive(w) and timber.cut(w.felled, not w.log.is_empty()):
			_to_felled(w)
		else:
			_next_cycle(w)
		return
	# The last strike: the tree falls away from them.
	var f: Timber.Felled = tree_feller.call(w.prop, w.pos) if tree_feller.is_valid() else null
	if f == null and timber:
		f = timber.at(w.prop) # a helper felled it first
	if f == null:
		_unclaim(w)
		_next_cycle(w)
		return
	w.felled = f # (still claimed by its stump, w.prop)
	w.step = Step.CUT
	w.state = St.TIMBER
	w.timer = TIMBER_TIME


static func _prop_key(p: Vector2) -> Vector2i:
	return Vector2i(roundi(p.x * 20.0), roundi(p.y * 20.0))


# ---------------------------------------------------------------------------
# Health
# ---------------------------------------------------------------------------

## A villager takes `amount` damage (anyone else, e.g. the player, is
## ignored) and runs home (flee_home); at 0 health they die, one of `spared`
## falls (_fall). One lying down or carried takes no more.
func hurt(target: Object, amount: float) -> void:
	if amount <= 0.0 or not (target is Worker) or not _workers.has(target):
		return
	var w: Worker = target
	if w.state == St.DOWN or w.state == St.CARRIED:
		return
	w.health -= amount
	w.doze = 0.0 # (woken: up on their feet)
	w.struck_at = PauseMenu.play_time()
	damaged.emit(w.pos) # (Splintered Bog's people run for the nearest shelter: raid_shelter.gd)
	if w.health <= 0.0:
		_struck_down(w)
	else:
		flee_home(w)


## At 0 health: dead where they stand - one of `spared` falls instead.
func _struck_down(w: Worker) -> void:
	_fall(w)
	if not spared.has(w.name):
		_animate(w, 0.0, get_viewport().get_camera_3d()) # (drawn lying: the body stays so)
		_die(w)


## `w` drops what they carry and runs home (_rest_place) to heal. Not one on a
## boat or with the ox, on a story's errand, or indoors already.
func flee_home(w: Worker) -> void:
	if w.fleeing or w.resting or not w.sprite.visible or w.aboard or w.cart != null \
			or (w.trip != null and w.trip_step != TRIP_WALK) or w.state in [St.TO_STORY, St.STORY]:
		return
	if w.round != "" and w.round != "brew":
		_shunned[w.workplace] = SHUN_DAYS
	_end_rescue(w)
	_drop_load(w)
	w.idle = false
	w.crouch = false
	var place := _rest_place(w)
	w.sickbed = _sickbed_at(place)
	_go(w, St.TO_HOME, place[0])
	w.fleeing = true


## One at 0 health falls where they stand and lies there (DOWN) until dawn,
## out of the day's round: what they carry falls with them
## (_drop_load) - one they were carrying home is laid down beside them.
func _fall(w: Worker) -> void:
	_end_rescue(w)
	_drop_load(w)
	w.health = 0.0
	w.resting = false
	w.sickbed = null
	w.idle = false
	w.crouch = false
	w.fleeing = false
	_lay_down(w, w.pos)
	if spared.has(w.name):
		fell.emit(w.name, w.pos)
	# (for the log: who fell, where and when - "why did he die?")
	print("FELL %s (%s) at (%.0f, %.0f), time %.2f%s" % [w.name,
		w.craft if w.craft != "" else String(JOB_TITLES.get(w.job, "villager")),
		w.pos.x, w.pos.y, time_of_day, ", hungry" if hungry else ""])


## What `w` carries falls where they stand and their task is dropped
## (_drop_task): a helper's unit (back on its site's list) and a boat's
## unit (back on the boat's list) lie there loose, a haul is dropped loose;
## a producer's load is lost.
func _drop_load(w: Worker) -> void:
	if w.carry != "" and w.carry != PERSON and not w.haul:
		if _carries(w) and w.site != null:
			if construction:
				construction.release(w.site, w.res, w.tree)
			_return_load(w)
			w.site = null
		elif w.boat:
			var order: Dictionary = boat_orders.get(w.workplace, {})
			if not order.is_empty() and int(order.queued) > 0:
				(order.need as Array).append(w.carry)
			_return_load(w)
		elif w.bow:
			_bow_drop(w)
		elif w.smith or w.burner or w.roper:
			_smith_drop(w) # (the forge's, clamp's or ropewalk's goods in hand: loose where they fell)
		else:
			w.held = 0 # (a producer's load in hand: lost)
	_drop_task(w)
	w.carry = ""


## A villager dies: what they carry falls where they stood (_drop_load);
## their bed and job are free again for a newcomer.
func _die(w: Worker) -> void:
	if not _workers.has(w):
		return
	_end_rescue(w)
	_drop_load(w)
	died.emit(w.name, w.pos)
	if w.state == St.DOWN and w.sprite and w.sprite.visible:
		# The dead stay where they lay (FightFx keeps the body).
		var land := get_parent() as Land
		if land and land.spearmen() and land.spearmen().fx:
			w.sprite.set_meta("who", w.name) # (the living know whose body it is)
			land.spearmen().fx.lay(w.sprite)
	_leave(w)


## A villager is gone from the village (died, or left to be a spearman -
## who takes their bed along, _graduate): their task is dropped, their bed
## and Folk job are free again for a newcomer; a specialist's seat for
## another of the craft (a master without a workplace takes an empty
## building, an apprentice past halfway stands in). `announce`:
## population_changed.
func _leave(w: Worker, announce := true) -> void:
	var i := _workers.find(w)
	if i < 0:
		return
	_end_rescue(w)
	_drop_task(w)
	if w.helm != null:
		_let_go_helm(w)
	if w.house:
		_free_beds.append(w.house)
	if w.workplace and STAFF.has(w.workplace.def_id) and w.craft == "":
		_open_jobs.append([w.job, w.work, w.spots, w.workplace])
	for n: Node in [w.sprite, w.bar, w.flame, w.light, w.bobber, w.line, w.heart]:
		if n:
			n.queue_free()
	_by_uid.erase(w.uid)
	var partner: Worker = _by_uid.get(w.partner)
	if partner:
		partner.partner = -1 # (free to fall in love again)
	_workers.remove_at(i)
	if _selected == i:
		_selected = -1
		selected_changed.emit(-1)
	elif _selected > i:
		_selected -= 1
		selected_changed.emit(_selected)
	# A bed freed goes to one sleeping by the fire first.
	_relocate_homes()
	if w.craft != "":
		w.seat = null
		_refresh_crafts()
	if announce:
		population_changed.emit()


## Health comes back: slowly out and about, faster at home in bed - and for
## the fallen carried home while they rest (REGEN_HOME indoors, FIRE_REST of
## it by the fire), until they are up again (_get_up). Lying down or carried
## nobody mends, nor anyone while the village goes hungry.
func _heal(w: Worker, delta: float) -> void:
	if w.sickbed != null and (not is_instance_valid(w.sickbed.node) or broken.has(w.sickbed)):
		# (The healer's hut is gone: lying before where its door was.)
		w.sickbed = null
		if w.resting:
			w.rest_in = false
			w.sprite.visible = true
	if w.health < MAX_HEALTH and w.state != St.DOWN and w.state != St.CARRIED and not hungry:
		var rate := REGEN
		if w.resting:
			rate = REGEN_HOME if w.rest_in else REGEN_HOME * FIRE_REST
		elif (w.state == St.HOME and w.house != null) or (w.state == St.STORY and not w.sprite.visible): # (hiding indoors)
			rate = REGEN_HOME
		w.health = minf(MAX_HEALTH, w.health + (with_herbs(delta * rate) if w.resting and treated(w) else delta * rate))
	elif w.state == St.DOWN and treated(w):
		# (Tended where they lie: up again, and off to the hut.)
		w.health += with_herbs(delta * REGEN_HOME)
		if w.health >= MAX_HEALTH * RECOVER:
			w.state = St.WAIT
			w.timer = 0.0
			flee_home(w)
	# (One who fled rests until whole; hungry nobody mends: up again then.)
	# (Treated by a healer: until whole too.)
	var kept := (w.sickbed != null and not hungry and healer_on(w.sickbed)) or treated(w)
	if w.resting and (w.health >= MAX_HEALTH or w.fleeing and hungry \
			or not w.fleeing and not kept and w.health >= MAX_HEALTH * RECOVER):
		_get_up(w)


## The bar over a hurt villager's head (shown while out and below full; over
## the fallen, lying, at nothing).
func _update_bar(w: Worker, cam: Camera3D) -> void:
	w.bar.visible = cam != null and w.sprite.visible and w.health < MAX_HEALTH
	if not w.bar.visible:
		return
	w.bar.texture = health_bar_texture(w.health, MAX_HEALTH)
	w.bar.position = w.sprite.position + CameraController.upright(cam) * _bar_lift(w) * CameraController.SPRITE_PIXEL


## Pixels from the feet to the bottom of the bar: just over the head, or over
## the load carried on it - or over one lying down.
func _bar_lift(w: Worker) -> float:
	if _lying(w):
		return _look(w).lie_h + 1.0
	return _look(w).cell.y + 1.0 + (PAD_TOP - 1.0 if w.carry != "" else 0.0)


## Bar art for `health` of `max_health`: a pixel per step, at least one
## while alive.
## `enemy`: an enemy's bar (monster nests), in its own color.
static func health_bar_texture(health: float, max_health: float, enemy := false) -> Texture2D:
	return _bar_textures(enemy)[clampi(ceili(health / max_health * BAR_W), 1, BAR_W)]


static var _bars: Array[ImageTexture] = []
static var _enemy_bars: Array[ImageTexture] = []

## Bar art for 0..BAR_W filled steps: a dark rim, the fill over an empty
## slot - for friends green, gold at half, red at a quarter; for enemies
## always UIPalette.ENEMY (never mistaken for a friend's).
static func _bar_textures(enemy := false) -> Array[ImageTexture]:
	var bars := _enemy_bars if enemy else _bars
	if bars.is_empty():
		for n in BAR_W + 1:
			var img := Image.create(BAR_W + 2, BAR_H, false, Image.FORMAT_RGBA8)
			img.fill(UIPalette.INK)
			var f := float(n) / BAR_W
			var fill := UIPalette.HP if f > 0.5 else (UIPalette.GOLD if f > 0.25 else UIPalette.XP)
			if enemy:
				fill = UIPalette.ENEMY
			for x in BAR_W:
				for y in range(1, BAR_H - 1):
					img.set_pixel(x + 1, y, fill if x < n else UIPalette.SLOT)
			bars.append(ImageTexture.create_from_image(img))
	return bars


## The sleepers' "z" (villagers asleep by the fire, spearmen at rest): its
## letter (pale, no outline - small beside the sleeper; # rows), how far it
## rises from the head (pixels), the seconds from one to the next and the
## share of them it shows (fading in and out), and its strongest alpha.
const SLEEP_Z := ["####", "..#.", ".#..", "####"]
const SLEEP_Z_COLOR := Color(0.82, 0.88, 1.0)
const SLEEP_Z_RISE := 5.0
const SLEEP_Z_PERIOD := 3.2
const SLEEP_Z_SHOWN := 0.5
const SLEEP_Z_ALPHA := 0.8
static var _sleep_z_tex: Texture2D


## A sleeper's "z" (billboard, unshaded so it reads at night, hidden),
## anchored at its bottom center; a child of the sleeper's sprite, moved by
## place_sleep_mark.
static func sleep_mark() -> Sprite3D:
	if _sleep_z_tex == null:
		var w: int = (SLEEP_Z[0] as String).length()
		var img := Image.create_empty(w, SLEEP_Z.size(), false, Image.FORMAT_RGBA8)
		for y in SLEEP_Z.size():
			for x in w:
				if (SLEEP_Z[y] as String)[x] == "#":
					img.set_pixel(x, y, SLEEP_Z_COLOR)
		_sleep_z_tex = ImageTexture.create_from_image(img)
	var s := Sprite3D.new()
	s.texture = _sleep_z_tex
	s.pixel_size = CameraController.SPRITE_PIXEL
	s.centered = false
	s.offset = Vector2(-_sleep_z_tex.get_width() * 0.5, 0)
	s.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	s.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	s.shaded = false
	s.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	s.visible = false
	return s


## Shows (`on`) a sleep_mark rising from `head` (pixels from the sleeper's
## feet: right of their middle, up; mirrored when `flip`), drifting a little
## the head's way; `phase` (0..1) keeps sleepers side by side out of step.
static func place_sleep_mark(z: Sprite3D, on: bool, head: Vector2, flip: bool, phase: float, cam: Camera3D) -> void:
	var t := fposmod(Time.get_ticks_msec() * 0.001 / SLEEP_Z_PERIOD + phase, 1.0) / SLEEP_Z_SHOWN
	z.visible = on and cam != null and t < 1.0
	if not z.visible:
		return
	var side := -1.0 if flip else 1.0
	var x := roundf((head.x + t * 2.0) * side)
	var y := roundf(head.y + 1.0 + t * SLEEP_Z_RISE)
	var px := CameraController.SPRITE_PIXEL
	var b := cam.global_basis
	z.position = b.x * x * px + CameraController.upright(cam) * y * px + b.z * 0.06
	z.modulate.a = clampf(minf(t * 5.0, (1.0 - t) * 3.0), 0.0, 1.0) * SLEEP_Z_ALPHA


## A pixel health bar (billboard, unshaded, hidden), anchored at its bottom
## center; give it a health_bar_texture. Villagers' and the player's (and
## the monster nests', in enemy colors).
static func health_bar() -> Sprite3D:
	var s := Sprite3D.new()
	s.pixel_size = CameraController.SPRITE_PIXEL
	s.centered = false
	s.offset = Vector2(-(BAR_W + 2) * 0.5, 0)
	s.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	s.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	s.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
	s.shaded = false
	s.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	s.visible = false
	return s


# ---------------------------------------------------------------------------
# Down, not dead: the fallen lie until dawn unless carried home (see the top)
# ---------------------------------------------------------------------------

## Drawn lying: fallen (DOWN), carried (then out of sight), or resting by
## the home fire.
func _lying(w: Worker) -> bool:
	return w.state == St.DOWN or w.state == St.CARRIED or (w.resting and w.state == St.HOME)


## Asleep by the home fire: a night out there without a bed (HOME, no
## house, not resting), lain down DOZE_AFTER (and their own bit of
## DOZE_SPREAD) after they got there - drawn lying, feet to the fire, torch
## out, a "z" rising (sleep_mark). Still out where the monsters are: a hit
## wakes them (hurt), as does one falling near the fire (_rescues).
func _asleep(w: Worker) -> bool:
	if w.state == St.STORY:
		return not w.story_work and w.story_pose == 2
	return w.state == St.HOME and w.house == null and not w.resting \
		and w.doze >= DOZE_AFTER + DOZE_SPREAD * fposmod(float(w.uid) * 0.291, 1.0)


## The "z" over `w` while asleep, rising from the head (the lying figure's
## right end, unflipped).
func _update_sleep_mark(w: Worker, asleep: bool, cam: Camera3D) -> void:
	if w.zz == null:
		if not asleep:
			return
		w.zz = sleep_mark()
		w.sprite.add_child(w.zz)
	var head := Vector2(_look(w).cell.y * 0.5 - 1.0, _look(w).lie_h)
	place_sleep_mark(w.zz, asleep, head, w.sprite.flip_h, float(w.uid) * 0.37, cam)


## Out of the day's round for now - lying down or carried (DOWN, CARRIED),
## or fetching someone who is (FETCH, BRING): nobody sends them off to work
## meanwhile.
static func _held_up(w: Worker) -> bool:
	return w.state in [St.DOWN, St.CARRIED, St.FETCH, St.BRING]


## Out and about: shown and on their feet (not lying down, not resting by
## the fire) - whom the monsters go for, who has a torch lit, who meets.
func _about(w: Worker) -> bool:
	return w.sprite.visible and not _lying(w)


## `w` lies down at `at` (DOWN) until dawn (WORK_START) - unless someone
## carries them home first.
func _lay_down(w: Worker, at: Vector2) -> void:
	w.state = St.DOWN
	w.path = PackedVector2Array()
	w.path_i = 0
	w.dawn_in = fposmod(WORK_START - time_of_day, 1.0)
	if w.dawn_in < 0.001:
		w.dawn_in = 1.0
	w.sprite.visible = true
	_place(w, at)


## The fallen (`spared`) nobody reached by the morning (WORK_START; `days`:
## in-game days since the last frame) come round and get up.
func _dawn(days: float) -> void:
	if days <= 0.0:
		return
	for w in _workers.duplicate():
		if w.state == St.DOWN:
			w.dawn_in -= days
			if w.dawn_in <= 0.0:
				w.health = MAX_HEALTH * RECOVER
				w.state = St.WAIT
				w.timer = 0.0
				_next_cycle(w)


## Where the fallen `w` is laid to rest: [map position, the building they
## rest in (null: by the fire)] - their bed (the house's door), else the clan
## hall (on its floor), else their own spot by the home fire.
func _rest_place(w: Worker) -> Array:
	if w == null: # (a newcomer: no bed yet)
		return [town.fire_pos if town.fire_pos.is_finite() else town.center, null]
	var ill := _free_sickbed(w)
	if ill != null:
		return [_door(ill), ill]
	if w.house != null and is_instance_valid(w.house.node):
		return [_door(w.house), w.house]
	var hall := _hall_building()
	if hall != null:
		return [_door(hall), hall]
	return [_fire_spot(w), null]


## The clan hall (null: none stands).
func _hall_building() -> PlacedBuilding:
	if village == null:
		return null
	for b in town.buildings():
		if b.def_id == "clan_hall" and is_instance_valid(b.node) and not broken.has(b):
			return b
	return null


## The fallen `w` is laid to rest where they were carried (_rest_place):
## indoors out of sight, else lying by the fire - until RECOVER of their
## health is back (_heal, _get_up).
func _rest(w: Worker) -> void:
	var place := _rest_place(w)
	w.state = St.HOME
	w.resting = true
	w.rest_at = place[0]
	w.rest_in = place[1] != null
	w.sickbed = _sickbed_at(place)
	w.path = PackedVector2Array()
	w.path_i = 0
	_place(w, w.rest_at)
	w.sprite.visible = not w.rest_in


## Rested enough: back on their feet - in work hours out to work from where
## they rested; else home for the night (staying in their bed, or out by the
## fire without one).
func _get_up(w: Worker) -> void:
	w.resting = false
	w.sickbed = null
	w.fleeing = false
	if _working_hours(w):
		w.sprite.visible = true
		_place(w, w.rest_at)
		_next_cycle(w)
	elif w.rest_at.distance_to(w.home) > 0.5:
		w.sprite.visible = true
		_place(w, w.rest_at)
		_go(w, St.TO_HOME, w.home)
	else:
		w.sprite.visible = w.house == null


## At night those by the home fire (no bed; asleep or not yet, not hurt
## themselves) fetch the fallen lying within RESCUE_REACH of it: the nearest
## of them wakes and goes for each, torch lit - unless someone (the lord too)
## is on the way already.
func _rescues() -> void:
	if night <= TORCH_ON or village == null or not town.fire_pos.is_finite():
		return
	var reach := gen.settings.cell_size * RESCUE_REACH
	for d in _workers:
		if d.state != St.DOWN or d == _lord_ward or d.pos.distance_to(town.fire_pos) > reach \
				or _bearer(d) != null:
			continue
		var best: Worker = null
		for w in _workers:
			if w.state == St.HOME and w.house == null and not w.resting and w.health >= MAX_HEALTH * RECOVER \
					and (best == null or w.pos.distance_to(d.pos) < best.pos.distance_to(d.pos)):
				best = w
		if best == null:
			return
		best.ward = d
		best.idle = false
		best.crouch = false
		best.sprite.visible = true
		_go(best, St.FETCH, _paths.walkable_position(_beside(d.pos, 0.45, best.pos)), true)


## Who from the fire is on their way to `d` or carrying them home (null:
## nobody).
func _bearer(d: Worker) -> Worker:
	for w in _workers:
		if w.ward == d:
			return w
	return null


## One from the fire fetching the fallen (ward): out to them (FETCH) - given
## up if the lord or someone else took them up first, or they are gone -
## takes them up onto the shoulders (PERSON), carries them home (BRING) to
## where they rest (_rest_place) and lays them down there (PUT, _set_down).
func _rescue_step(w: Worker, delta: float) -> void:
	var d := w.ward
	var there := d != null and _workers.has(d)
	if w.state == St.FETCH:
		if not there or d.state != St.DOWN:
			_rescue_done(w)
		elif _walk(w, delta):
			d.state = St.CARRIED
			d.sprite.visible = false
			w.carry = PERSON
			var place := _rest_place(d)
			d.sickbed = _sickbed_at(place) # (kept free for them)
			var to: Vector2 = place[0]
			if place[1] == null:
				to = _paths.walkable_position(_beside(to, 0.5, w.pos)) # (beside their spot by the fire)
			_go(w, St.BRING, to, true)
		return
	if not there or d.state != St.CARRIED or w.carry != PERSON:
		# Let go of on the way (or gone): lying where they are now.
		if there and d.state == St.CARRIED:
			_lay_down(d, w.pos)
		w.carry = ""
		_rescue_done(w)
		return
	var arrived := _walk(w, delta)
	_place(d, w.pos) # (carried along, out of sight)
	if arrived:
		var place := _rest_place(d)
		var b: PlacedBuilding = place[1]
		_put(w, Vector2(b.node.position.x, b.node.position.z) if b != null else place[0])


## `w` stops fetching someone (fell, died, left): one they carry is laid
## down beside them.
func _end_rescue(w: Worker) -> void:
	var d := w.ward
	w.ward = null
	if w.carry != PERSON:
		return
	w.carry = ""
	if d != null and _workers.has(d) and d.state == St.CARRIED:
		_lay_down(d, _paths.walkable_position(w.pos + _screen_side() * 0.45))


## Done fetching (or given up): back to work in work hours, else home to
## the fire for the night.
func _rescue_done(w: Worker) -> void:
	w.ward = null
	if _working_hours(w):
		_next_cycle(w)
	else:
		_go(w, St.TO_HOME, w.home)


## Whether villager `index` lies fallen (DOWN), waiting for help: a right
## click on them sends the lord to carry them home (carry_home).
func is_down(index: int) -> bool:
	var w := worker(index)
	return w != null and w.state == St.DOWN


## Whether villager `index` runs from an attack: home, or for a level's shelter.
func is_fleeing(index: int) -> bool:
	var w := worker(index)
	return w != null and w.sprite.visible and PauseMenu.play_time() - w.struck_at < 15.0 \
		and (w.fleeing and w.state == St.TO_HOME or w.state == St.TO_STORY)


## Whether somebody is on the way to the fallen villager `index`: the lord, or
## one from the fire.
func help_coming(index: int) -> bool:
	var w := worker(index)
	return w != null and (w == _lord_ward or _bearer(w) != null)


## Sends `lord` to pick the fallen villager `index` up: he rides up beside them
## and takes them up across the horse's back (PlayerRider.carry_person), then
## rides wherever he is sent; in the next village he reaches (`towns`: all of
## his; empty: only this one) they are laid down to rest (the user, 2026-12-23:
## "To whereever you go, it's dropped when in the next village you reach").
## Another village than their own: they live there from then on (move_to), or
## they'd walk back alone. With one village only, or in one already, he rides
## for where they rest unless told otherwise. False if they are not down.
func carry_home(index: int, lord: PlayerRider, towns: Array[Settlement] = []) -> bool:
	var w := worker(index)
	if w == null or w.state != St.DOWN or lord == null:
		return false
	_end_errand()
	_lord = lord
	_lord_ward = w
	_lord_has = false
	_lord_in = null
	_lord_towns = towns if not towns.is_empty() else ([town] as Array[Settlement])
	var away := lord.map_position() - w.pos
	lord.walk_to(w.pos + (away.normalized() if away.length() > 0.01 else Vector2.RIGHT) * LORD_STAND)
	_lord_orders = lord.walk_orders
	return true


## The lord's errand (carry_home), each frame: beside the fallen he takes
## them up; in a village he comes to, near where they rest there, or once he
## stops or rides out again, they are laid down to rest. Over when he was
## sent elsewhere or stopped short before he had them, was thrown back to the
## fire (they lie where he was), or someone else took them up first.
func _lord_errand() -> void:
	var w := _lord_ward
	if w == null:
		return
	if not is_instance_valid(_lord) or not _workers.has(w):
		_end_errand()
		return
	var here := _lord.map_position()
	if not _lord_has:
		if w.state != St.DOWN or _lord.walk_orders != _lord_orders:
			_end_errand()
		elif here.distance_to(w.pos) <= LORD_REACH:
			_lord_take_up(w)
		elif not _lord.is_moving():
			_end_errand() # (he could not get to them)
		return
	if here.distance_to(w.pos) > LORD_REACH * 3.0:
		_end_errand() # (thrown back to the fire: they fell off where he was)
		return
	_place(w, here) # (carried along, out of sight)
	var t := _village_at(here)
	if t == null and _lord_in == null:
		return
	var to := t if t != null else _lord_in
	if t == null or to != _lord_in and _lord_in != null or not _lord.is_moving() \
			or here.distance_to(to.villagers._rest_place(w if to == town else null)[0]) <= LORD_REACH * 2.0:
		_lord_lay_down(w, _lord_in if _lord_in != null else to)
		return
	_lord_in = to


## The village of his that `p` is in: by its fire or middle, or right by one
## of its buildings (null: none).
func _village_at(p: Vector2) -> Settlement:
	for t: Settlement in _lord_towns:
		if p.distance_to(t.center) < VILLAGE_NEAR or t.fire_pos.is_finite() and p.distance_to(t.fire_pos) < VILLAGE_NEAR:
			return t
		for b: PlacedBuilding in t.buildings():
			if is_instance_valid(b.node) and p.distance_to(Vector2(b.node.global_position.x, b.node.global_position.z)) < HOUSE_NEAR:
				return t
	return null


func _lord_lay_down(w: Worker, t: Settlement) -> void:
	_lord.carry_person(null)
	_lord_ward = null
	_lord_has = false
	_lord_in = null
	if t == town:
		_rest(w)
		return
	var n := move_to(w, t.villagers)
	if n != null:
		t.villagers._rest(n)


## `w` lives with `other`'s people from now on, with their craft - an
## apprentice whose craft has no master there as its master. Returns them there.
func move_to(w: Worker, other: Villagers) -> Worker:
	var rank := w.rank
	if w.craft != "" and int(other.craft_counts().get(w.craft, {}).get("masters", 0)) == 0:
		rank = RANK_MASTER
	var was := [w.name, w.craft, w.pos, w.health, w.taught]
	_leave(w)
	var n := other.worker(other.join(was[0], was[1], rank, was[2]))
	if n != null:
		n.health = was[3]
		n.taught = was[4]
	return n


## The lord takes the fallen `w` up across the horse's back (their sheet's
## down frame).
func _lord_take_up(w: Worker) -> void:
	w.state = St.CARRIED
	w.sprite.visible = false
	_lord_has = true
	var sheets := w.sheets if not w.sheets.is_empty() else _sheets
	_lord.carry_person(sheets[""], FRAMES, _rows, _down_row * FRAMES)
	if _lord_towns.size() <= 1 or _village_at(w.pos) == town:
		_lord.walk_to(_rest_place(w)[0])


## The lord's errand ends: one he has up is laid down where they are (DOWN
## again: still waiting for help).
func _end_errand() -> void:
	var w := _lord_ward
	var had := _lord_has
	_lord_ward = null
	_lord_has = false
	_lord_in = null
	if not had:
		return
	if is_instance_valid(_lord):
		_lord.carry_person(null)
	if w != null and _workers.has(w) and w.state == St.CARRIED:
		_lay_down(w, w.pos)


## What the fallen and those fetching them are up to (describe), "" for
## anyone else: lying down (the lord or someone from the fire on the way),
## carried, laid down, resting.
func _fallen_line(w: Worker, v: int) -> String:
	match w.state:
		St.DOWN:
			var b := _bearer(w)
			if w == _lord_ward:
				return "Down and hurt - the lord is riding to help."
			if b != null:
				return "Down and hurt - %s is coming with a torch." % b.name
			if night > TORCH_ON:
				return _variant(["Down in the dark, waiting for help.",
					"Lying hurt in the dark, hoping someone comes."], v)
			return _variant(["Lying where they fell, waiting for help.",
				"Down and hurt - someone must carry them home."], v)
		St.CARRIED:
			if w == _lord_ward:
				return "Carried by the lord to the next village."
			var bearer := _bearer(w)
			return "Carried home by %s." % bearer.name if bearer != null else "Carried home."
		St.FETCH:
			if w.ward != null:
				return "Hurrying out with a torch to fetch %s, who lies hurt." % w.ward.name
		St.BRING:
			if w.ward != null:
				return "Carrying %s home out of the dark." % w.ward.name
		St.PUT:
			if w.ward != null:
				return "Laying %s down to rest." % w.ward.name
	if w.fleeing and w.state == St.TO_HOME and w.sickbed != null:
		return "Hurt - running to the healer!"
	if w.fleeing and w.state == St.TO_HOME:
		return "Hurt - running for home!"
	if w.resting:
		if w.sickbed != null and not hungry and not treated(w):
			return "Lying in the healer's hut, waiting for the healer."
		if treated(w) and not hungry:
			return _variant(["Herbs on the wounds. They sting.", "Getting a cup of bitter herbs down."], v)
		if not w.rest_in:
			return "Lying by the fire, getting their strength back."
		return _variant(["Resting after a bad night.", "Laid up, getting their strength back."], v)
	return ""


# ---------------------------------------------------------------------------
# Love: villagers who meet often fall in love; newcomers are born to couples
# ---------------------------------------------------------------------------

var _next_uid := 1
var _by_uid := {} # uid -> Worker
## Pairs near each other right now (key: _pair_key): met, not parted yet.
var _together := {}
var _meet_t := 0.0


static func _pair_key(a: Worker, b: Worker) -> int:
	return mini(a.uid, b.uid) * 65536 + maxi(a.uid, b.uid)


## Every MEET_CHECK: pairs coming close outdoors meet (once, until they part).
func _meetings(delta: float) -> void:
	_meet_t += delta
	if _meet_t < MEET_CHECK:
		return
	_meet_t = 0.0
	for i in _workers.size():
		var a := _workers[i]
		for j in range(i + 1, _workers.size()):
			var b := _workers[j]
			var key := _pair_key(a, b)
			var was := _together.has(key)
			var near := _about(a) and _about(b) and not _asleep(a) and not _asleep(b) \
				and a.pos.distance_to(b.pos) < (MEET_APART if was else MEET_RADIUS)
			if near and not was:
				_together[key] = true
				_meet(a, b)
			elif was and not near:
				_together.erase(key)


## `a` and `b` met: one more meeting - hearts over both heads once they met
## often (HEART_MEETINGS; not with someone in love with another); two singles
## who met each other most (and often enough) fall in love.
func _meet(a: Worker, b: Worker) -> void:
	var n := int(a.met.get(b.uid, 0)) + 1
	a.met[b.uid] = n
	b.met[a.uid] = n
	var single := a.partner < 0 and b.partner < 0
	if n > HEART_MEETINGS and (single or a.partner == b.uid):
		_show_heart(a)
		_show_heart(b)
	if not single or n < LOVE_MEETINGS:
		return
	if not _met_most(a, b.uid, n) or not _met_most(b, a.uid, n):
		return
	a.partner = b.uid
	b.partner = a.uid
	_show_heart(a)
	_show_heart(b)


## Whether `w` met nobody single (other than `uid`) more than `n` times.
func _met_most(w: Worker, uid: int, n: int) -> bool:
	for other: int in w.met:
		var o: Worker = _by_uid.get(other)
		if other != uid and o and o.partner < 0 and int(w.met[other]) > n:
			return false
	return true


## Where the next newcomer steps out: the house of the couple with the fewest
## newcomers born to them so far (a free bed of theirs if they have one);
## null while there is no couple.
func _birthplace() -> PlacedBuilding:
	var best: Worker = null
	for w in _workers:
		var p: Worker = _by_uid.get(w.partner)
		if p == null or w.uid > p.uid or (w.house == null and p.house == null):
			continue
		if best == null or w.children < best.children:
			best = w
	if best == null:
		return null
	var p: Worker = _by_uid[best.partner]
	best.children += 1
	p.children += 1
	var houses := [best.house, p.house].filter(func(h: PlacedBuilding) -> bool: return h != null)
	for h: PlacedBuilding in houses:
		if _free_beds.has(h):
			return h
	return houses[0]


## The heart animation plays over `w`'s head (from the start, if it was
## still playing). Needs heart_layer.
func _show_heart(w: Worker) -> void:
	if heart_layer == null or heart_camera == null:
		return
	if w.heart == null:
		w.heart = Sprite2D.new()
		w.heart.texture = HEART
		w.heart.hframes = HEART_FRAMES.size()
		w.heart.centered = false
		# Anchored at its bottom center.
		w.heart.offset = Vector2(-floorf(HEART_W * 0.5), -HEART.get_height())
		w.heart.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		heart_layer.add_child(w.heart)
	w.heart_t = 0.0
	_update_heart(w, 0.0)
	_place_heart(w)


## Frame by frame; hidden indoors and once played.
func _update_heart(w: Worker, delta: float) -> void:
	if w.heart == null or w.heart_t < 0.0:
		return
	w.heart_t += delta
	var frame := 0
	var t := w.heart_t
	while frame < HEART_FRAMES.size() and t >= float(HEART_FRAMES[frame]):
		t -= float(HEART_FRAMES[frame])
		frame += 1
	if frame >= HEART_FRAMES.size():
		w.heart_t = -1.0
		w.heart.visible = false
		return
	w.heart.frame = frame
	w.heart.visible = w.sprite.visible


## Before each frame is drawn: the playing hearts onto the heads.
func _place_hearts() -> void:
	for w in _workers:
		if w.heart and w.heart.visible:
			_place_heart(w)


## Over the head (above the health bar if it shows), on whole pixels of the
## low-res image.
func _place_heart(w: Worker) -> void:
	var cam := heart_camera
	var lift := _bar_lift(w) + 1.0 + (BAR_H + 1.0 if w.bar.visible else 0.0)
	var at := w.sprite.position + cam.global_basis.y * lift * CameraController.SPRITE_PIXEL
	w.heart.position = cam.unproject_position(at).round()


# ---------------------------------------------------------------------------
# Upkeep

## Time of day last frame (-1: not yet), and what is eaten / burnt but not
## taken out yet (stock goes by whole units).
var _last_tod := -1.0
var _food_due := 0.0
var _wood_due := 0.0
## The torches burn (spare wood for them: TORCH_KEEP), and the village is
## hungry (food due, none left: HUNGER_PER_DAY).
var torches_lit := true
var hungry := false
## How much of the usual food they need (salted food keeps longer: Guests).
var meals := 1.0
## The share of a food not yet handed in whole (FOOD_YIELD).
var _food_frac := 0.0
## Health the hungry lost this frame (Spearmen takes it off his men too).
var hunger_step := 0.0


## In-game days passed since the last frame (by time_of_day; 0 on the first
## frame and when the clock was set by hand).
func _days_passed() -> float:
	var d := fposmod(time_of_day - _last_tod, 1.0)
	var first := _last_tod < 0.0
	_last_tod = time_of_day
	return 0.0 if first or d >= 0.5 else d


## Food and torch wood (FOOD_PER_DAY, TORCH_WOOD_PER_DAY) for `days` passed:
## running consumption (Economy.flowed). Everyone eats and carries a
## torch: the villagers and the spearmen (mouths).
func _upkeep(days: float) -> void:
	var n := mouths()
	var eaters := float(_guards.size())
	for w in _workers:
		eaters += w.eats
	_food_due = _consume("food", _food_due + eaters * meals * FOOD_PER_DAY * days)
	_set_hungry(n > 0 and _food_due >= 1.0)
	hunger_step = 0.0
	if hungry:
		_go_hungry(days)
	# Builds first: the torches only from wood no site needs, and only
	# while some is left for the fire (TORCH_KEEP).
	var spare := spare_wood()
	if torches_lit and spare <= TORCH_KEEP:
		_set_torches(false)
	elif not torches_lit and spare >= TORCH_KEEP + TORCH_RELIGHT:
		_set_torches(true)
	if night > TORCH_ON and torches_lit:
		_wood_due = _consume("wood", _wood_due + n * TORCH_WOOD_PER_DAY * days)
	elif not torches_lit:
		_wood_due = 0.0


## Takes the whole units of `due` of `res` out of the stock (from the store
## nearest the clan hall; wood only what no site needs, spare_wood); returns
## what is still due - at most one unit while there is none (no debt piling
## up, the next one goes at once).
func _consume(res: String, due: float) -> float:
	var activity: String = UPKEEP_USES[res]
	while due >= 1.0:
		var ok := (res != "wood" or spare_wood() >= 1) \
			and _take_one(res, _doors.get("clan_hall", Vector2.ZERO), activity)
		if not ok:
			return minf(due, 1.0)
		due -= 1.0
	return due


## One unit of `res` out of the stock: from the store or pile nearest `at`
## (stored goods), else straight off the count. False: none.
func _take_one(res: String, at: Vector2, activity: String) -> bool:
	if Buildings.STORED.has(res) and storage:
		var src := storage.source(res, at, at)
		return not src.is_empty() and storage.withdraw(src[1], res, 1, false, activity)
	return economy.take(res, 1, false, activity)


## What the stock lacks of `cost` (resource -> units; {}: nothing).
func lacking(cost: Dictionary) -> Dictionary:
	var out := {}
	for res: String in cost:
		var short := int(cost[res]) - economy.amount(res)
		if short > 0:
			out[res] = short
	return out


## Takes `cost` out of the stores and piles nearest `at`.
func pay(cost: Dictionary, at: Vector2, activity: String) -> void:
	for res: String in cost:
		for k in int(cost[res]):
			_take_one(res, at, activity)


## Wood in the stock that no building site needs (builds first): all of it
## less the units still on the sites' lists and those a carrier is on the
## way to fetch.
func spare_wood() -> int:
	return maxi(economy.amount("wood") - promised("wood"), 0) if economy else 0


## Units of `res` promised to the building sites: still on their lists
## (Construction.needed), or reserved by a carrier on the way to fetch them
## (still in the stock).
func promised(res: String) -> int:
	var n := construction.needed(res) if construction else 0
	for w in _workers:
		if _carries(w) and w.site != null and w.res == res and w.carry == "":
			n += 1
	return n


## What a fire burns next: wood or peat, whichever there is more of (the user,
## 2026-12-25) - of the wood only what no site needs (builds first). "": none.
func next_fuel() -> String:
	var wood := spare_wood()
	var peat := economy.amount(Economy.PEAT) if economy else 0
	if maxi(wood, peat) < 1:
		return ""
	return Economy.PEAT if peat > wood else "wood"


## One wood or peat (next_fuel) for a fire at `at` (Hearth: the big fire),
## from the store or pile nearest it. False: none to spare.
func burn_fuel(at: Vector2, activity := "Fire") -> bool:
	var fuel := next_fuel()
	if fuel == "":
		return false
	if _take_one(fuel, at, activity):
		return true
	# (All of it in haulers' hands just now: the other, if there is any.)
	var other := "wood" if fuel == Economy.PEAT else Economy.PEAT
	return (other != "wood" or spare_wood() >= 1) and _take_one(other, at, activity)


## The settlement's big fire (set by the level), for shortage_notes.
var hearth: Hearth


## What goes on with good `res` now, for the resource bar's tooltip
## (ResourceBar.notes): [[text, kind ("info", "warn", "bad"), icon], ...].
func shortage_notes(res: String) -> Array:
	var out := []
	match res:
		"wood":
			var kept := promised("wood")
			if kept > 0:
				out.append(["%d kept for building" % kept, "info", "planks"])
			if hearth != null and is_instance_valid(hearth) and hearth.word() != "":
				out.append([hearth.word(), "bad", "charcoal"])
			if not torches_lit:
				out.append(["Torches are out", "bad", "torch_out"])
			elif spare_wood() <= TORCH_KEEP + TORCH_RELIGHT:
				out.append(["Torches go out soon", "warn", "torch_lit"])
		"ore":
			if digs.keys().any(func(b: PlacedBuilding) -> bool: return is_instance_valid(b.node) and iron_dug_out(b)) \
					and not digs.keys().any(func(b: PlacedBuilding) -> bool: return dig_of(b) == "ore"):
				out.append(["The iron is dug out", "warn", "bog_ore"])
		"food":
			if hungry:
				out.append(["Nobody heals, all lose health", "bad", "heart"])
	return out


func _set_torches(lit: bool) -> void:
	if lit != torches_lit:
		torches_lit = lit
		torches_changed.emit(lit)


func _set_hungry(on: bool) -> void:
	if on != hungry:
		hungry = on
		hunger_changed.emit(on)


## Hunger for `days`: everyone out and about loses HUNGER_PER_DAY a day;
## at nothing they die (as from a sting: _struck_down). At home or lying down they
## lose nothing more - but nobody heals while hungry (_heal).
func _go_hungry(days: float) -> void:
	var loss := HUNGER_PER_DAY * days
	hunger_step = loss
	if loss <= 0.0:
		return
	# Specialists last (the user, 2026-12-21: "make sure everyone else starves
	# to death first before specialists"): a master or an apprentice (`craft`)
	# goes hungry only once nobody without a craft is left alive.
	var plain_left := _workers.any(func(o: Worker) -> bool: return o.craft == "")
	for w in _workers.duplicate():
		if not _about(w) or w.resting or w.state == St.DOWN or w.state == St.CARRIED:
			continue
		if plain_left and w.craft != "":
			continue
		w.health -= loss
		if w.health <= 0.0:
			_struck_down(w)


# ---------------------------------------------------------------------------
# Tools (ToolWear): strokes wear them out; none left, tool work goes slowly
# ---------------------------------------------------------------------------

## At work that wears a tool (TOOL_JOBS): the strokes at the source
## (GATHER: felling, cutting, hoeing, cutting reed, digging, breaking stone),
## a helper felling a tree for a site (FELL), a carpenter hammering a unit in
## (PUT while hammering), a boat hammered together or planks sawn (CRAFT).
## Not walking, carrying, watching a tree fall, learning (LEARN) or a
## story's errand.
func _tool_work(w: Worker) -> bool:
	if not TOOL_JOBS.has(w.job):
		return false
	match w.state:
		St.GATHER, St.FELL, St.CRAFT:
			return true
		St.TO_DROP:
			return w.running and w.pile != null and w.job in [Job.CARPENTER, Job.MASON] # (at a wall)
		St.PUT:
			return w.hammer > 0.0 and w.timer >= PUT_DOWN + PUT_HOLD and w.timer < PUT_DOWN + PUT_HOLD + w.hammer
	return false


## The strokes of this frame wear the village's tools; with none left, the
## mark shows over the worker (ToolWear.mark, over the head and the health
## bar).
func _wear_tools(w: Worker, delta: float, cam: Camera3D) -> void:
	var at_work := _tool_work(w)
	if at_work:
		tools.wear(delta, _tool_activity(w), w.pos)
	var on := at_work and tools.is_out() and cam != null and w.sprite.visible
	if w.tm == null:
		if not on:
			return
		w.tm = ToolWear.mark()
		w.sprite.add_child(w.tm)
	w.tm.visible = on
	if on:
		var lift := _bar_lift(w) + 1.0 + (BAR_H + 1.0 if w.bar.visible else 0.0)
		w.tm.position = CameraController.upright(cam) * lift * CameraController.SPRITE_PIXEL + cam.global_basis.z * 0.06


## Who wore the tools, as the resource bar's tooltip lists it.
func _tool_activity(w: Worker) -> String:
	match w.job:
		Job.CARPENTER:
			return _bench_item(_bench(w.workplace)).capitalize() if w.bow and w.workplace != null else ("Clearing sites" if w.helping else "Building")
		Job.HELPER:
			return "Gathering by hand" if w.gathers != "" else "Clearing sites"
		Job.BOATWRIGHT:
			return "Boatbuilding"
	return _workplace_activity(w)


## The selected worker's word on it while there are no tools.
func _tool_note(w: Worker) -> String:
	if not TOOL_JOBS.has(w.job) or not tools.is_out() or w.rank == RANK_APPRENTICE and not _stands_in(w):
		return ""
	return " No tools left in the store. Slow work with a worn-out %s." % HAND_TOOL.get(w.gathers, TOOL_JOBS[w.job])


func _cmd_tools(args: PackedStringArray) -> String:
	if not args.is_empty() and args[0].is_valid_int():
		return tools.dev_set(maxi(int(args[0]), 0), _hall())
	return tools.describe()


# ---------------------------------------------------------------------------
# Torches
# ---------------------------------------------------------------------------

## Torches burn now: dark enough (TORCH_ON) and wood to spare for them
## (torches_lit: builds first).
func _torch_on() -> bool:
	return night > TORCH_ON and torches_lit


func _add_torch(w: Worker) -> void:
	w.flame = torch_flame()
	add_child(w.flame)
	w.light = torch_light()
	add_child(w.light)


## A carried torch's flame (particles; villagers', spearmen's).
static func torch_flame() -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.amount = 8
	p.lifetime = 0.3
	p.local_coords = true
	var q := QuadMesh.new()
	q.size = Vector2.ONE * CameraController.SPRITE_PIXEL * 1.6
	q.material = CentralFire._particle_mat(false)
	p.mesh = q
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	p.emission_sphere_radius = 0.04
	p.direction = Vector3.UP
	p.spread = 15.0
	p.gravity = Vector3(0, 1.2, 0)
	p.initial_velocity_min = 0.2
	p.initial_velocity_max = 0.5
	p.color_ramp = CentralFire._ramp([[0.0, Color(1.0, 0.88, 0.45, 1.0)], [0.4, Color(1.0, 0.55, 0.12, 1.0)],
		[1.0, Color(0.6, 0.12, 0.03, 0.0)]])
	return p


## A carried torch's light.
static func torch_light() -> OmniLight3D:
	var l := OmniLight3D.new()
	l.light_color = Color(1.0, 0.62, 0.28)
	l.omni_range = 5.0
	l.omni_attenuation = 0.6
	l.shadow_enabled = false
	return l


## Flame + light at the stick's tip (billboard space, so it follows the
## sprite's pixels from any camera angle); only while lit and outdoors (not
## for the fallen).
func _update_torch(w: Worker, cam: Camera3D) -> void:
	var lit := _torch_on() and _about(w) and not _asleep(w)
	w.flame.emitting = lit
	w.flame.visible = lit
	w.light.visible = lit
	var tips: Array[Vector2i] = _look(w).tips
	if not lit or cam == null or tips.is_empty():
		return
	var tip: Vector2i = tips[w.sprite.frame % tips.size()]
	var px := CameraController.SPRITE_PIXEL
	var x := float(tip.x) + 0.5 - FRAME_W * 0.5
	if w.sprite.flip_h:
		x = -x
	var y := float(_frame_h - tip.y) - 0.5
	var b := cam.global_basis
	var p := w.sprite.position + b.x * x * px + b.y * y * px + b.z * 0.08
	w.flame.position = p + (CameraController.upright(cam) - b.y) * y * px
	w.light.position = p + Vector3(0, 0.2, 0)
	w.light.light_energy = lerpf(0.6, 1.6, clampf((night - TORCH_ON) / 0.5, 0.0, 1.0))


## Lit circles for the night darkening: [Vector4(x, z, radius, strength)] -
## the torches of those out and about (none for the fallen, nor for those
## asleep by the fire: its own light is there).
func torch_points() -> Array:
	var out := []
	if not _torch_on():
		return out
	var s := clampf((night - TORCH_ON) / 0.5, 0.0, 1.0) * 0.75
	for w in _workers:
		if _about(w) and not _asleep(w):
			out.append(Vector4(w.pos.x, w.pos.y, TORCH_RADIUS, s))
	return out


## The villager at `index` (as picked / selected), or null.
func worker(index: int) -> Worker:
	return _workers[index] if index >= 0 and index < _workers.size() else null


## Is this villager still alive (one of ours)?
func has_worker(w: Object) -> bool:
	return _workers.has(w)


func index_of_worker(w: Object) -> int:
	return _workers.find(w)


## The villagers who are out (not at home) and on their feet: villager ->
## map position. The fallen lying down (and those resting by the fire) are
## not: the monsters leave them alone.
func outdoor() -> Dictionary:
	var out := {}
	if kept_in:
		return out
	for w in _workers:
		if _about(w):
			out[w] = w.pos
	return out


## Dev: map position of the first visible worker with this job name (and
## state name, if given).
func worker_position(job_name: String, state_name := "") -> Variant:
	var s := worker_sprite(job_name, state_name)
	return Vector2(s.position.x, s.position.z) if s else null


## Dev: the sprite of that worker (for the camera to follow), or null.
func worker_sprite(job_name: String, state_name := "") -> Sprite3D:
	for w in _workers:
		if Job.keys()[w.job] == job_name and w.sprite.visible \
				and (state_name == "" or St.keys()[w.state] == state_name):
			return w.sprite
	return null


## Folk's whole sheet (the walk, the work rows - frames as the villagers':
## FRAMES across, sheet_rows() down) in `tunic` and `hair`, dyed as
## HamletFolk dresses its folk (the hair the figure's top 3 rows, the tunic
## the 4 under them; skin and tools as they are), outlined. For figures that
## aren't the village's but work like it (RoadHome's travellers).
func folk_sheet(tunic: Color, hair: Color) -> ImageTexture:
	if _sheets.is_empty():
		_make_sheets()
	var id := "folk:%s:%s" % [tunic.to_html(), hair.to_html()]
	if _tinted.has(id):
		return _tinted[id]
	var body := _folk.body
	var base := _folk.base
	var img := base.duplicate() as Image
	var hair_ref := HamletFolk.HAIR_BROWN.get_luminance()
	var tunic_ref := HamletFolk.TUNIC_BROWN.get_luminance()
	for r in _rows:
		if r == _down_row:
			continue
		for f in FRAMES:
			var o := Vector2i(f * FRAME_W, r * _frame_h)
			var top := _frame_h
			for y in _frame_h:
				for x in FRAME_W:
					if body.get_pixel(o.x + x, o.y + y).a > 0.5:
						top = y
						break
				if top < _frame_h:
					break
			for y in range(top, mini(top + 7, _frame_h)):
				for x in FRAME_W:
					var c := body.get_pixel(o.x + x, o.y + y)
					if c.a < 0.5 or c.to_html(false) == HamletFolk.SKIN or base.get_pixel(o.x + x, o.y + y) != c:
						continue # (no figure, skin, or a tool over it)
					var d := hair * (c.get_luminance() / hair_ref) if y < top + 3 else tunic * (c.get_luminance() / tunic_ref)
					d = d.clamp()
					d.a = 1.0
					img.set_pixel(o.x + x, o.y + y, d)
	var tex := ImageTexture.create_from_image(outlined(img, FRAME_W, _frame_h))
	_tinted[id] = tex
	return tex


## Rows in the villagers' sheets (folk_sheet's too).
func sheet_rows() -> int:
	if _sheets.is_empty():
		_make_sheets()
	return _rows


## The sheet frame of `kind`'s work (WORK_KINDS) at `anim` s into it, and
## its frame in the row (WORK_TIMES' hit frame: the stroke lands) - for
## figures working as the villagers do (folk_sheet). [-1, 0] without work
## rows.
func work_frame_at(kind: String, anim: float) -> Array:
	if _sheets.is_empty():
		_make_sheets()
	if _work_row0 < 0:
		return [-1, 0]
	var times: Array = WORK_TIMES[kind][0]
	var cycle := 0.0
	for d: float in times:
		cycle += d
	var t := fmod(anim, cycle)
	var f := 0
	while f < FRAMES - 1 and t >= float(times[f]):
		t -= float(times[f])
		f += 1
	return [(_work_row0 + WORK_KINDS.find(kind)) * FRAMES + f, f]


## The frame of `kind`'s stroke landing (WORK_TIMES).
static func work_hit_frame(kind: String) -> int:
	return int(WORK_TIMES[kind][1])


## A stroke of `kind` (WORK_KINDS) landing for a figure working as the
## villagers do (folk_sheet: others' folk, HamletFolk) at map position `p`,
## toward `to`: its bits as a villager's (chips, clods, cut reed, a crumb
## of earth), and the axe's chop (heard).
func work_hit_at(kind: String, p: Vector2, to: Vector2) -> void:
	var d := to - p
	var dir := d.normalized() if d.length() > 0.01 else Vector2.ZERO
	match kind:
		"axe":
			chop.emit(p)
			_burst(p + dir * minf(d.length(), FELL_REACH) * 0.8, 0.35, BIT_CHIPS, 4)
		"hoe":
			_burst(p + dir * 0.4, 0.04, BIT_DIRT, 4)
		"sickle":
			_burst(p + dir * 0.4, 0.1, BIT_REED, 3)
		"pick":
			_burst(p + dir * minf(d.length(), MUSHROOM_REACH), 0.05, BIT_DIRT, 2)
		"spade":
			_burst(p + dir * 0.35, 0.15, BIT_DIRT, 5)


## Earth off a spade at map position `p`, thrown toward `to`: the clods
## (as a villager's) and the thud (dug).
func dig_at(p: Vector2, to: Vector2) -> void:
	var v := to - p
	_burst(p + (v.normalized() if v.length() > 0.01 else Vector2.ZERO) * 0.35, 0.15, BIT_DIRT, 5)
	dug.emit(p)


## Dev: the work animation rows of the plain sheet (no load, no torch).
func work_sheet() -> Image:
	if _sheets.is_empty():
		_make_sheets()
	var img := (_sheets[""] as Texture2D).get_image()
	return img.get_region(Rect2i(0, 0, img.get_width(), img.get_height()))


## Dev: "job:state:carry" per worker ("job/rank" for a specialist, an
## apprentice's days learned too).
func debug_states() -> PackedStringArray:
	var out := PackedStringArray()
	for w in _workers:
		var job: String = Job.keys()[w.job]
		if w.rank != "":
			job += "/" + w.rank + ("%.2f" % w.taught if w.rank == RANK_APPRENTICE else "")
		out.append("%s:%s:%s@%.1f,%.1f" % [job, St.keys()[w.state], w.carry, w.pos.x, w.pos.y])
	return out


# ---------------------------------------------------------------------------
# Places
# ---------------------------------------------------------------------------

## A point just in front of a building's entrance (+Z side).
static func _door(b: PlacedBuilding) -> Vector2:
	var mi := b.node as MeshInstance3D
	var depth := 1.0
	if mi and mi.mesh:
		depth = (mi.mesh.get_meta("footprint", Vector2(1, mi.mesh.get_aabb().size.z)) as Vector2).y
	if b.def_id == "fire":
		depth = 2.0
	var p := b.node.transform * Vector3(0, 0, depth * 0.5 + 0.35)
	return Vector2(p.x, p.z)


## The beds in `b` when whole: its own number (PlacedBuilding.own_beds: the
## old tower), else its kind's (BEDS).
static func beds_in(b: PlacedBuilding) -> int:
	return b.own_beds if b.own_beds >= 0 else int(BEDS.get(b.def_id, 0))


## Beds: one entry (the building) per bed in every housing building.
func _beds() -> Array:
	var out := []
	for b in town.buildings():
		for i in 0 if broken.has(b) else beds_in(b):
			out.append(b)
	return out


## Move into closer free beds after housing or workplaces change. Releasing
## the old bed lets another worker improve their commute on the next pass.
## Specialists have the first claim on town houses, and don't leave one for a
## nearer hut.
func _relocate_homes() -> void:
	_claim_houses()
	var changed := true
	while changed:
		changed = false
		for w in _workers:
			var best := -1
			var distance := w.home.distance_squared_to(w.work) if w.house else INF
			var stays := w.craft != "" and w.house != null and w.house.def_id == FINE_HOME
			for i in _free_beds.size():
				if stays and _free_beds[i].def_id != FINE_HOME:
					continue
				var d := _door(_free_beds[i]).distance_squared_to(w.work)
				if d + 0.01 < distance:
					best = i
					distance = d
			if best < 0:
				continue
			var old := w.house
			_move_home(w, _free_beds.pop_at(best))
			if old:
				_free_beds.append(old)
			changed = true


## The building of the nearest free bed to the workplace (null if none is
## left: the worker sleeps at work).
func _take_bed(beds: Array, work: Vector2) -> PlacedBuilding:
	if beds.is_empty():
		return null
	var best := 0
	var best_d := INF
	for i in beds.size():
		var d := _door(beds[i]).distance_to(work)
		if d < best_d:
			best = i
			best_d = d
	var b: PlacedBuilding = beds[best]
	beds.remove_at(best)
	return b


## One of a crew's `spots`, at random, that can be walked to from their
## workplace (`fallback`: there, if none can).
func _pick(spots: PackedVector2Array, fallback: Vector2) -> Vector2:
	if spots.is_empty():
		return fallback
	var i := _rng.randi() % spots.size()
	for k in spots.size():
		var p := spots[(i + k) % spots.size()]
		if _in_reach(fallback, p):
			return p
	return fallback


func _spots_in(cell_ids: PackedInt32Array, n: int) -> PackedVector2Array:
	var out := PackedVector2Array()
	if cell_ids.is_empty():
		return out
	for i in n:
		var id := cell_ids[i % cell_ids.size()]
		var area := VegetationMasks._inset(village.field_area(id), gen.settings.cell_size * 0.15)
		var p: Variant = Village._random_point(area, _rng)
		out.append(p if p != null else village.field_mid(id))
	return out


## Where a job gathers around its building (door `at`): forest for the
## woodcutter, open dry land for the gatherer, the water's edge for fisher and
## reedcutter, the pit's rim for the digger, the quarry's for the mason.
## Farmers use the field cells and the sawyer / water carrier their own
## building, so they get none (nor do carpenter and boatwright).
func _job_spots(job: int, at: Vector2, b: PlacedBuilding) -> PackedVector2Array:
	var cs := gen.settings.cell_size
	match job:
		Job.WOODCUTTER:
			return _spots_around(at, cs * 0.3, cs * 1.1, 14, func(p: Vector2) -> bool:
				return _overlay.sample_biome(p).r > 0.45 and _dry(p))
		Job.GATHERER, Job.HEALER:
			return _spots_around(at, cs * 0.25, cs * 0.9, 12, _dry)
		Job.FISHER, Job.REEDCUTTER:
			var shore := _spots_around(at, 0.6, cs * 0.9, 12, _at_water)
			if shore.is_empty():
				shore = _spots_around(at, 0.6, cs * 1.4, 12, _at_water)
			return shore if not shore.is_empty() else PackedVector2Array([at])
		Job.DIGGER, Job.MASON, Job.BURNER:
			# (A quarry cut into a rock wall: along its face.)
			if b.node.has_meta("face_spots"):
				return b.node.get_meta("face_spots")
			# Around the pit / quarry (the building's middle), at about its rim.
			var mid := Vector2(b.node.position.x, b.node.position.z)
			var r := maxf(mid.distance_to(at) - 0.3, 0.6)
			var rim := PackedVector2Array()
			for k in 6:
				var a := TAU * k / 6.0
				var p := mid + Vector2(cos(a), sin(a)) * r
				if _dry(p):
					rim.append(p)
			return rim if not rim.is_empty() else PackedVector2Array([at])
		Job.WATER:
			return PackedVector2Array([at])
	return PackedVector2Array()


## Up to n random points between r0 and r1 from c that pass `ok`.
func _spots_around(c: Vector2, r0: float, r1: float, n: int, ok: Callable) -> PackedVector2Array:
	var out := PackedVector2Array()
	for _t in 400:
		var a := _rng.randf() * TAU
		var p := c + Vector2(cos(a), sin(a)) * _rng.randf_range(r0, r1)
		if ok.call(p):
			out.append(p)
			if out.size() >= n:
				break
	return out


func _dry(p: Vector2) -> bool:
	return gen.surface_at(p) > gen.settings.water_level + 0.2 and not gen.is_water(p, 0.05)


## Dry ground with open water right beside it.
func _at_water(p: Vector2) -> bool:
	if not _dry(p):
		return false
	for k in 8:
		var a := TAU * k / 8.0
		if _open_water(p + Vector2(cos(a), sin(a)) * 1.1):
			return true
	return false


## Water deep enough to show (gen.is_water also counts the banks the
## river's surface field barely reaches).
func _open_water(p: Vector2, depth := 0.08) -> bool:
	return gen.is_water(p, -depth)


# ---------------------------------------------------------------------------
# Sprites
# ---------------------------------------------------------------------------

func _sprite() -> Sprite3D:
	var s := Sprite3D.new()
	s.texture = _sheets[""]
	s.hframes = FRAMES
	s.vframes = _rows
	s.pixel_size = CameraController.SPRITE_PIXEL
	s.centered = false
	s.offset = Vector2(-FRAME_W * 0.5, 0)
	s.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	s.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	s.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
	s.shaded = true
	s.double_sided = true
	lit(s)
	s.add_child(blob_shadow(0.7))
	s.add_child(_copy(s, "Mask", VILLAGER_MASK, 0))
	s.add_child(_copy(s, "Ghost", SILHOUETTE, 1))
	return s


## The gray silhouette a villager shows through what hides them (tree
## crowns, roofs - not grass at their feet, not other villagers): "Ghost", a
## copy of their sprite drawn only where it is covered
## (villager_silhouette.gdshader); "Mask", an invisible copy marking where
## they are in front, so no other villager's silhouette shows over them
## (villager_mask.gdshader, drawn first: lower render priority). Both kept in
## step by _sync_ghost.
static func _copy(s: Sprite3D, node_name: String, shader: Shader, priority: int) -> Sprite3D:
	var g := Sprite3D.new()
	g.name = node_name
	g.hframes = s.hframes
	g.vframes = s.vframes
	g.pixel_size = s.pixel_size
	g.centered = s.centered
	g.offset = s.offset
	g.billboard = s.billboard
	g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var m := ShaderMaterial.new()
	m.shader = shader
	m.render_priority = priority
	g.material_override = m
	return g


func _sync_ghost(w: Worker) -> void:
	for n in ["Mask", "Ghost"]:
		var g := w.sprite.get_node(n) as Sprite3D
		if g.texture != w.sprite.texture:
			g.texture = w.sprite.texture
			(g.material_override as ShaderMaterial).set_shader_parameter("sheet", g.texture)
		g.frame = w.sprite.frame
		g.flip_h = w.sprite.flip_h


## The bodies' sheets (_make_look): Folk's from SHEET (_sheets,
## _sheet_imgs) and each craft's specialists' (_craft_looks) from its
## CRAFT_SHEET, else bare-headed from SPECIALIST_SHEET (Folk's if that is
## missing or has other rows). The layout follows SHEET: its rows, one work
## row per WORK_KINDS (if it has the put-down and stab rows), the fallen's
## row last; a frame as tall as the taller body plus PAD_TOP. share_looks:
## the ones another settlement's people wear already.
func share_looks(from: Villagers) -> void:
	if from._sheets.is_empty():
		from._make_sheets()
	for v: String in ["_folk", "_craft_looks", "_sheets", "_sheet_imgs", "_tinted", "_carrying", "_frame_h",
			"_work_row0", "_rows", "_down_row"]:
		set(v, from.get(v))


func _make_sheets() -> void:
	var src := rgba(load(SHEET))
	var src_rows := maxi(1, src.get_height() / SRC_H)
	var bare := _spec_source(SPECIALIST_SHEET, src_rows)
	_frame_h = (maxi(SRC_H, SPEC_H) if bare != null else SRC_H) + PAD_TOP
	# The work rows are made of put-down and stab frames (rows 1 and 2).
	_work_row0 = src_rows if src_rows > 2 else -1
	_rows = src_rows + (WORK_KINDS.size() if _work_row0 >= 0 else 0) + 1
	_down_row = _rows - 1
	_folk = _make_look(src, Vector2i(SRC_W, SRC_H), 0, 2, null, null, sleep_art(SHEET))
	_craft_looks.clear()
	var plain: Look = null
	for craft: String in Buildings.CRAFTS:
		# (Who they carry home is Folk here; a specialist: _person_sheet.)
		var own := _spec_source(CRAFT_SHEET % craft, src_rows) if bare != null else null
		if own != null:
			_craft_looks[craft] = _make_look(own, Vector2i(SPEC_W, SPEC_H), SPEC_ARMS, 3, _folk.lie_img, bare,
				sleep_art(CRAFT_SHEET % craft))
			continue
		if plain == null:
			plain = _make_look(bare, Vector2i(SPEC_W, SPEC_H), SPEC_ARMS, 3, _folk.lie_img, null,
				sleep_art(SPECIALIST_SHEET)) \
				if bare != null else _folk
		_craft_looks[craft] = plain
	_sheets = _folk.sheets
	_sheet_imgs = _folk.imgs
	_tinted.clear()
	_carrying.clear()


## A specialists' source sheet at `path` (SPEC_W x SPEC_H frames in `rows`
## rows, as SHEET's); null if it is missing or has other rows.
func _spec_source(path: String, rows: int) -> Image:
	if not ResourceLoader.exists(path):
		return null
	var img := rgba(load(path))
	if img.get_height() / SPEC_H != rows or img.get_width() < FRAMES * SPEC_W:
		push_warning("%s does not have the rows of %s." % [path, SHEET])
		return null
	return img


## One body's sheets, from `src` (SHEET's rows in frames of `cell`; the
## arms looked for in `arm_rows` under the top of the figure, 0: anywhere;
## the torch held `back` pixels behind their middle): the plain sheet and
## one copy per carried resource - its icon carried on the head (placed from
## the arms, the widest row of pixels) in every walk frame; in the put-down
## row lowered with the head, then on the ground in front of the hands
## (behind the figure) - each also with the torch (_load_sheets). Someone
## carried home (PERSON) is carried the same way: `person` lying (null: this
## body's own fallen, the last row, _lay_figure). A hat drawn on `src` is
## worn in every row; `bare_src` is the same body bare-headed (null: `src`
## is), where the arms are looked for.
func _make_look(src: Image, cell: Vector2i, arm_rows: int, back: int, person: Image, bare_src: Image,
		sleep: Image = null) -> Look:
	var look := Look.new()
	look.cell = cell
	look.arm_rows = arm_rows
	look.back = back
	# Widen every frame (figure centered, on the frame's floor) and add
	# headroom, so a whole icon fits.
	look.at = Vector2i((FRAME_W - cell.x) / 2, _frame_h - cell.y)
	var base := _frame_sheet(src, cell, look.at)
	# Work rows: body frames with the tool at the hand (WORK's hands are in
	# SHEET's frames, placed as Folk's: `hand`). `body` has them without
	# (where the head is looked for).
	var hand := Vector2i((FRAME_W - SRC_W) / 2, _frame_h - SRC_H)
	var body := base.duplicate() as Image
	_rod_tips.clear()
	for k in (WORK_KINDS.size() if _work_row0 >= 0 else 0):
		var kind: String = WORK_KINDS[k]
		var r: int = _work_row0 + k
		for f in FRAMES:
			var c: Array = WORK[kind][f]
			var o := Vector2i(f * FRAME_W, r * _frame_h) + hand
			_draw_tool(base, kind, o + c[2], c[3], c[4], Rect2i(f * FRAME_W, r * _frame_h, FRAME_W, _frame_h))
			if kind == "rod":
				var tip: Vector2i = o + c[2] + c[3]
				_rod_tips.append(Vector2i(tip.x - f * FRAME_W, tip.y - r * _frame_h))
	_lay_figure(look, src, base, sleep)
	look.base = base
	look.body = body
	look.bare = body if bare_src == null else _frame_sheet(bare_src, cell, look.at)
	_find_tunic(look)
	# The torch: a stick held up in the other hand, `back` pixels behind the
	# middle of the arms.
	for i in FRAMES * _rows:
		var f := i % FRAMES
		var r := i / FRAMES
		if r == _down_row:
			look.arms.append(Vector2i(-1, -1))
			look.tips.append(Vector2i(FRAME_W >> 1, _frame_h - 1)) # (the fallen hold no torch)
			continue
		var arms := _arms(look.bare, f, r, arm_rows)
		var x := f * FRAME_W + clampi(arms.x - back, 0, FRAME_W - 1)
		look.arms.append(Vector2i(x, arms.y))
		look.tips.append(Vector2i(x - f * FRAME_W, maxi(arms.y - 4 - r * _frame_h, 0)))
	var lying := person if person != null else look.lie_img
	var keys: Array = [""]
	keys.append_array(CARRIED)
	if lying != null:
		keys.append(PERSON)
	for key: String in keys:
		var icon: Image = null
		if key == PERSON:
			icon = lying
		elif key != "":
			var icon_name: String = CARRY_ICON.get(key, key)
			icon = rgba(load(icon_name if icon_name.begins_with("res://") else ICON % icon_name))
			icon = icon.get_region(icon.get_used_rect())
		var imgs := _load_sheets(look, icon)
		for t in imgs.size():
			var k := key + ("+t" if t == 1 else "")
			look.imgs[k] = imgs[t]
			look.sheets[k] = ImageTexture.create_from_image(imgs[t])
	return look


## `src`'s frames (SHEET's rows in frames of `cell`) laid out in the built
## sheets' frames at `at`, and the work rows' body frames (WORK's put-down
## and stab frames) - no tools, loads or outline yet.
func _frame_sheet(src: Image, cell: Vector2i, at: Vector2i) -> Image:
	var img := Image.create_empty(FRAMES * FRAME_W, _rows * _frame_h, false, Image.FORMAT_RGBA8)
	for r in maxi(1, src.get_height() / cell.y):
		for f in FRAMES:
			img.blit_rect(src, Rect2i(f * cell.x, r * cell.y, cell.x, cell.y),
				Vector2i(f * FRAME_W, r * _frame_h) + at)
	for k in (WORK_KINDS.size() if _work_row0 >= 0 else 0):
		var kind: String = WORK_KINDS[k]
		for f in FRAMES:
			var c: Array = WORK[kind][f]
			img.blit_rect(src, Rect2i(int(c[1]) * cell.x, int(c[0]) * cell.y, cell.x, cell.y),
				Vector2i(f * FRAME_W, (_work_row0 + k) * _frame_h) + at)
	return img


## `look`'s sheet carrying `icon` (null: nothing; placed as _make_look
## tells) and the same with the torch stick: [sheet, torch sheet], outlined.
func _load_sheets(look: Look, icon: Image) -> Array[Image]:
	var img := look.base.duplicate() as Image
	if icon != null:
		var sz := icon.get_size()
		for f in FRAMES:
			var arms := _arms(look.bare, f, 0, look.arm_rows)
			# Carried on the head (resting on its top pixel), bobbing with the
			# walk - on a hat, on top of its crown.
			var at := Vector2i(f * FRAME_W + arms.x - sz.x / 2, arms.y - 3 - sz.y)
			if _hatted(look, f, 0):
				at.y = _head(look.body, f, 0).y - sz.y
			at.x = clampi(at.x, f * FRAME_W + 1, (f + 1) * FRAME_W - 1 - sz.x)
			at.y = maxi(at.y, 0)
			img.blend_rect(icon, Rect2i(Vector2i.ZERO, sz), at)
		if _rows > ROW_PUT:
			var top := ROW_PUT * _frame_h
			for f in FRAMES:
				var head := _head(look.bare, f, ROW_PUT)
				if _hatted(look, f, ROW_PUT):
					head.y = _head(look.body, f, ROW_PUT).y - 1 # (on top of the crown)
				var last := f == FRAMES - 1
				# Lowered with the head; at the bottom set on the ground in front.
				var at := Vector2i(f * FRAME_W + head.x - sz.x / 2 + (2 if last else 1),
					top + _frame_h - sz.y if last else head.y + 1 - sz.y)
				at.x = clampi(at.x, f * FRAME_W + 1, (f + 1) * FRAME_W - 1 - sz.x)
				at.y = maxi(at.y, top)
				if last:
					_blend_behind(img, icon, at)
				else:
					img.blend_rect(icon, Rect2i(Vector2i.ZERO, sz), at)
	var ti := img.duplicate() as Image
	for i in look.arms.size():
		var at: Vector2i = look.arms[i]
		if at.x < 0:
			continue
		var top := i / FRAMES * _frame_h
		for dy in 4:
			if at.y - dy >= top:
				ti.set_pixel(at.x, at.y - dy, Color(0.28, 0.19, 0.12))
	var out: Array[Image] = [outlined(img, FRAME_W, _frame_h), outlined(ti, FRAME_W, _frame_h)]
	return out


## Whether `look`'s figure wears a hat in frame `frame` of sheet row `row`
## (its top above the bare head's: Look.bare).
func _hatted(look: Look, frame: int, row: int) -> bool:
	return _head(look.bare, frame, row).y > _head(look.body, frame, row).y


## The tunic's pixels in `look`'s sheets (look.tunic_px, tunic_luma): those
## of its base in the tunic key's hue (_is_tunic_key) - not where a tool is
## drawn over them. Folk's sheet has none.
func _find_tunic(look: Look) -> void:
	var ref := TUNIC_KEY.get_luminance()
	var width := look.base.get_width()
	for y in look.base.get_height():
		for x in width:
			var c := look.base.get_pixel(x, y)
			if _is_tunic_key(c):
				look.tunic_px.append(y * width + x)
				look.tunic_luma.append(c.get_luminance() / ref)


## The fallen's pose (row _down_row, frame 0): walk frame LIE_FRAME turned
## on its side, head to the right, lying on the frame's floor, centered
## across. The figure is kept for carriers' heads (look.lie_img: PERSON) and
## its height (look.lie_h) for the health bar over it. Frame 1 of the row: a
## sleeper (_asleep) - their own pose (`sleep`: sleep_art) on the floor,
## centered, else walk frame SLEEP_FRAME laid down so.
func _lay_figure(look: Look, src: Image, base: Image, sleep: Image = null) -> void:
	if _down_row < 0:
		return
	var low := _lay_frame(look.cell, src, base, LIE_FRAME, 0)
	if low.x < 0:
		return
	look.lie_h = low.x - low.y + 1
	var frame := base.get_region(Rect2i(0, _down_row * _frame_h, FRAME_W, _frame_h))
	look.lie_img = frame.get_region(frame.get_used_rect())
	if sleep == null:
		_lay_frame(look.cell, src, base, SLEEP_FRAME, 1)
		return
	var at := Vector2i(FRAME_W + (FRAME_W - sleep.get_width()) / 2, _down_row * _frame_h + _frame_h - sleep.get_height())
	base.blend_rect(sleep, Rect2i(Vector2i.ZERO, sleep.get_size()), at)


## Walk frame `from` of `src` (cells of `size`) turned on its side into frame
## `to` of _down_row in `base`: head to the right, on the floor, centered
## across. Returns (lowest, highest) pixel column of the figure ((-1, _):
## an empty frame).
func _lay_frame(size: Vector2i, src: Image, base: Image, from: int, to: int) -> Vector2i:
	var cell := Rect2i(from * size.x, 0, size.x, size.y)
	var low := -1
	var high := size.x
	for y in size.y:
		for x in size.x:
			if src.get_pixelv(cell.position + Vector2i(x, y)).a > 0.5:
				high = mini(high, x)
				low = maxi(low, x)
	if low < 0:
		return Vector2i(low, high)
	var at := Vector2i(to * FRAME_W + (FRAME_W - size.y) / 2, _down_row * _frame_h + _frame_h - 1 - low)
	for y in size.y:
		for x in size.x:
			var c := src.get_pixelv(cell.position + Vector2i(x, y))
			if c.a > 0.5:
				base.set_pixelv(at + Vector2i(size.y - 1 - y, x), c)
	return Vector2i(low, high)


## A body's sleeping pose, drawn beside its sheet (<name>_sleep.png: on
## the back, head to the right, a knee up; not outlined) - null if there is
## none.
static func sleep_art(sheet: String) -> Image:
	var path := sheet.replace("_spritesheet.png", "_sleep.png")
	return rgba(load(path)) if ResourceLoader.exists(path) else null


## Is `c` of the tunic key's hue (TUNIC_KEY and its shade: red and blue well
## over green - no other colour of the specialists' sheet, the tools or the
## loads is)?
static func _is_tunic_key(c: Color) -> bool:
	return c.a > 0.5 and c.r - c.g > 0.3 and c.b - c.g > 0.12


## Dresses `img` (cut from SPECIALIST_SHEET's art, not outlined) in `tunic`:
## every tunic key pixel at its light relative to TUNIC_KEY - not the hats.
## (HamletFolk's recruit, not of the clan yet.)
static func dress_tunic(img: Image, tunic: Color) -> void:
	var ref := TUNIC_KEY.get_luminance()
	for y in img.get_height():
		for x in img.get_width():
			var c := img.get_pixel(x, y)
			if _is_tunic_key(c):
				var d := (tunic * (c.get_luminance() / ref)).clamp()
				d.a = 1.0
				img.set_pixel(x, y, d)


## The sheets of a specialist of `craft` (masters and apprentices alike):
## the craft's body (_craft_looks: its hat on) in `tunic` - every load and
## the torch alike. The clan's (CLAN_TUNIC) are the body's own; another
## tunic is dressed once per craft. Folk (craft ""): Folk's sheets.
func _craft_sheets(craft: String, tunic := CLAN_TUNIC) -> Dictionary:
	var look: Look = _craft_looks.get(craft)
	if look == null or is_same(look, _folk):
		return _sheets
	if tunic == CLAN_TUNIC:
		return look.sheets
	var id := craft + ":" + tunic.to_html()
	if _tinted.has(id):
		return _tinted[id]
	var out := {}
	for key: String in look.imgs:
		out[key] = ImageTexture.create_from_image(_dressed(look, look.imgs[key], tunic))
	_tinted[id] = out
	return out


## A copy of `img` (one of `look`'s sheets, or built like them) in `tunic`:
## look's tunic pixels at their light - those still as in its plain sheet
## (a pixel covered by a load or the torch stick stays as it is).
static func _dressed(look: Look, img: Image, tunic: Color) -> Image:
	var plain: PackedByteArray = (look.imgs[""] as Image).get_data()
	var data := img.get_data()
	for i in look.tunic_px.size():
		var at := look.tunic_px[i] * 4
		if data[at] != plain[at] or data[at + 1] != plain[at + 1] or data[at + 2] != plain[at + 2]:
			continue
		var c := (tunic * look.tunic_luma[i]).clamp()
		data[at] = c.r8
		data[at + 1] = c.g8
		data[at + 2] = c.b8
		data[at + 3] = 255
	return Image.create_from_data(img.get_width(), img.get_height(), false, Image.FORMAT_RGBA8, data)


## The body `w` is drawn with: their craft's if they wear its sheets
## (_craft_sheets), else Folk's.
func _look(w: Worker) -> Look:
	if w.sheets.is_empty() or is_same(w.sheets, _sheets):
		return _folk
	return _craft_looks.get(w.craft, _folk)


## The sheet of `w` carrying their ward home (PERSON; `torch`: the one with
## the torch): the fallen's own figure across the shoulders. A fallen Folk
## is on w's sheets already; a fallen specialist (their craft's hat on) is
## laid on w's body once per pair of crafts (_carrying). Both are of the
## clan (villagers), in the clan's tunic as drawn.
func _person_sheet(w: Worker, torch: bool) -> Texture2D:
	var sheets := w.sheets if not w.sheets.is_empty() else _sheets
	var key := PERSON + ("+t" if torch else "")
	var d := w.ward
	if d == null or is_same(_look(d), _folk) or _look(d).lie_img == null:
		return sheets.get(key, sheets[""])
	var mine := _look(w)
	var id := "%s>%s" % ["" if is_same(mine, _folk) else w.craft, d.craft]
	if not _carrying.has(id):
		var imgs := _load_sheets(mine, _look(d).lie_img)
		for t in imgs.size():
			_carrying[id + ("+t" if t == 1 else "")] = ImageTexture.create_from_image(imgs[t])
	return _carrying[id + ("+t" if torch else "")]


## Draws `kind`'s tool into `img`, clipped to the frame `clip`: the handle
## from the hand to hand + tip, the head there (axe blade, hoe blade, spade
## plate, sickle hook - on the handle's clockwise side); the rod is all
## handle, the spear a shaft held in both hands with a metal point, picking by
## hand has none. `extra`: a mushroom in the hand, earth on the spade, a fish
## on the line.
static func _draw_tool(img: Image, kind: String, hand: Vector2i, tip: Vector2i, extra: String, clip: Rect2i) -> void:
	var px := func(p: Vector2i, c: Color) -> void:
		if clip.has_point(p):
			img.set_pixel(p.x, p.y, c)
	if kind in ["push", "carriage", "haul"]:
		return # (bare hands)
	if kind == "bow":
		var pull := {"nock": 1, "full": 2}.get(extra, 0) as int
		var bow := bow_image(0.0, pull, pull > 0, 3.0, 1.0) # (small: so are Folk)
		for y in bow.get_height():
			for x in bow.get_width():
				var c := bow.get_pixel(x, y)
				if c.a > 0.5:
					px.call(hand + Vector2i(x, y) - Vector2i.ONE * BOW_GRIP, c)
		return
	if kind == "prop":
		# (sprites/crafts/billet_long.png: a frame for each, the hand at (2, 6).)
		if extra != "":
			var long := rgba(load("res://sprites/crafts/billet_long.png"))
			for y in long.get_height():
				for x in long.get_width() / 3:
					var c := long.get_pixel(int(extra.right(1)) * (long.get_width() / 3) + x, y)
					if c.a > 0.5:
						px.call(hand + tip + Vector2i(x - 2, y - 6), c)
		return
	if kind in ["hang", "fhang", "lay", "bowl", "heft"]:
		# (Bare hands, and what is in them.)
		var at := hand + tip
		var in_hand: Dictionary = {"herb": [["hh", "hh", "pp"], 0], "onefish": [["f", "f", "w", "f"], 0], "billet": [["BBB", "bb."], 0],
			"block": [["mmm", "mmm"], 0], "bowl": [["l.l", "lll"], 0], "mushroom": [["n"], 0]}
		var rows: Array = in_hand[extra][0] if in_hand.has(extra) else []
		for y in rows.size():
			for x in String(rows[y]).length():
				var paint: Dictionary = {"p": Color("b98ad6"), "h": Color("5f9148"),
					"B": Color("805c44"), "b": Color("5b3d35")} # (billets: as billet_long.png)
				var c: Color = paint.get(rows[y][x], CraftSteps.PAINT.get(rows[y][x], Color.TRANSPARENT))
				if c.a > 0.5:
					px.call(at + Vector2i(x, y), c)
		return
	var end := hand + tip
	# Along the handle (8-way) and across it.
	var f := Vector2i(signi(tip.x), signi(tip.y))
	if absi(tip.x) > 2 * absi(tip.y):
		f.y = 0
	elif absi(tip.y) > 2 * absi(tip.x):
		f.x = 0
	var s := Vector2i(-f.y, f.x)
	for p in _line(hand, end):
		if p != hand:
			px.call(p, TOOL_ROD if kind in ["rod", "stir", "light"] else TOOL_METAL if kind == "dip" else CORD if kind in ["tie", "btie"] else TOOL_METAL if kind == "saw" else TOOL_WOOD)
	# Heads on a diagonal handle are solid blocks (stepped ones break up
	# into a checkerboard once outlined).
	var diag := f.x != 0 and f.y != 0
	var sx := Vector2i(s.x, 0)
	var head: Array[Vector2i] = []
	match kind:
		"axe", "split":
			head.assign([end + sx, end + Vector2i(0, s.y), end + s] if diag else [end + s, end + s - f])
		"hoe":
			head.assign([end + sx, end + s] if diag else [end + s, end + s * 2])
		"spade", "pat", "clad":
			if diag:
				for i in [1, 2]:
					for j in [1, 2]:
						head.append(end + Vector2i(f.x * i, f.y * j))
			else:
				head.assign([end + f, end + f + s, end + f * 2, end + f * 2 + s])
		"sickle":
			head.assign([end + f, end + f * 2, end + f * 2 + s, end + f + s * 2])
		"trestle":
			# All blade but the grip.
			for p in _line(hand, end):
				if p != hand:
					head.append(p)
		"pickaxe":
			# A pick across the handle's end, its points bent back.
			var sy := Vector2i(0, s.y)
			head.assign([end + sx, end + sy, end - sx, end - sy] if diag else [end + s, end - s, end + s - f, end - s - f])
		"saw":
			for p in _line(hand + Vector2i(1, 1), end + Vector2i(-1, 0)): # (the blade, broad at the grip)
				px.call(p, TOOL_METAL)
			px.call(hand, TOOL_WOOD)
		"shave":
			head.assign([end, end + Vector2i(0, 1)])
			px.call(hand + Vector2i(0, -1), TOOL_WOOD)
		"knife":
			head.assign([end, end + f])
		"flail":
			for p in [end, end - f]:
				px.call(p, TOOL_ROD)
		"rake":
			for p in [end + Vector2i(0, 1), end + Vector2i(1, 1), end + Vector2i(-1, 1)]:
				px.call(p, TOOL_WOOD)
		"dip":
			if extra == "hot":
				px.call(end, Color(1.0, 0.8, 0.35))
				px.call(end - f, Color(1.0, 0.45, 0.12))
		"light":
			px.call(end, Color(1.0, 0.8, 0.35))
			px.call(end + Vector2i(0, -1), Color(1.0, 0.45, 0.12))
		"mallet", "bmallet", "chisel":
			if kind == "chisel": # (held to the stone with the other hand)
				var set_on := Vector2i(clip.position.x, 0) + Vector2i(0, hand.y)
				set_on.x = hand.x + 4 if tip == Vector2i(3, 1) else hand.x + 5
				set_on.y = hand.y + (2 if tip == Vector2i(3, 1) else 3)
				px.call(set_on, TOOL_METAL)
				px.call(set_on + Vector2i(-1, 0), TOOL_METAL)
			for p: Vector2i in ([end, end + sx, end + Vector2i(0, s.y), end + s] if diag else [end, end + s, end - s, end + f, end + f + s, end + f - s]):
				px.call(p, TOOL_ROD)
		"brush":
			px.call(end, PITCH)
			px.call(end + Vector2i(0, 1), PITCH)
		"spear":
			# Held in both hands: the butt end runs back past the hand.
			for p in [hand - f, hand - f * 2]:
				px.call(p, TOOL_WOOD)
			head.assign([end, end + f])
	for p: Vector2i in head:
		px.call(p, TOOL_METAL)
	match extra:
		"mushroom":
			px.call(hand, MUSHROOM_CAP)
		"dirt":
			# Heaped on the plate.
			for p: Vector2i in head:
				if not head.has(p + Vector2i(0, -1)):
					px.call(p + Vector2i(0, -1), BIT_DIRT)
		"fish":
			px.call(end + Vector2i(0, 1), Color(0.78, 0.77, 0.7))
			for y in range(2, 5):
				px.call(end + Vector2i(0, y), FISH)
			px.call(end + Vector2i(-1, 5), FISH.darkened(0.25))
			px.call(end + Vector2i(1, 5), FISH.darkened(0.25))


## A bow drawn in BOW_PX x BOW_PX pixels, its grip at (BOW_GRIP, BOW_GRIP),
## aimed right and `angle` degrees up: the string drawn back `pull` pixels
## (0: at rest), an arrow on it if `nocked`. `half`: from the grip to a tip,
## `bend`: how far the tips lie back.
const BOW_PX := 11
const BOW_GRIP := 5
const BOW_STRING := Color(0.87, 0.84, 0.77)

static func bow_image(angle: float, pull := 0, nocked := false, half := 4.0, bend := 2.0) -> Image:
	var img := Image.create_empty(BOW_PX, BOW_PX, false, Image.FORMAT_RGBA8)
	var turn := -deg_to_rad(angle)
	var at := func(x: float, y: float) -> Vector2i:
		var p := Vector2(x, y).rotated(turn)
		return Vector2i(roundi(p.x), roundi(p.y)) + Vector2i.ONE * BOW_GRIP
	var stroke := func(pts: Array, c: Color) -> void:
		for i in pts.size() - 1:
			for p in _line(pts[i], pts[i + 1]):
				if Rect2i(0, 0, BOW_PX, BOW_PX).has_point(p):
					img.set_pixel(p.x, p.y, c)
	var top: Vector2i = at.call(-bend, -half)
	var low: Vector2i = at.call(-bend, half)
	stroke.call([top, at.call(-bend - pull, 0.0), low], BOW_STRING)
	if nocked:
		stroke.call([at.call(-bend - pull, 0.0), at.call(half - 1.0, 0.0)], TOOL_ROD)
		stroke.call([at.call(half - 1.0, 0.0), at.call(half, 0.0)], TOOL_METAL)
	stroke.call([top, at.call(0.0, -half * 0.5), at.call(0.0, half * 0.5), low], TOOL_WOOD)
	return img


## Pixels of the straight line from a to b (both ends included).
static func _line(a: Vector2i, b: Vector2i) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	var d := b - a
	var n := maxi(absi(d.x), absi(d.y))
	for i in n + 1:
		var t := float(i) / maxf(n, 1.0)
		out.append(Vector2i(roundi(a.x + d.x * t), roundi(a.y + d.y * t)))
	return out


## Icon pixels where the image is still empty (the icon behind the figure).
static func _blend_behind(img: Image, icon: Image, at: Vector2i) -> void:
	for y in icon.get_height():
		for x in icon.get_width():
			var c := icon.get_pixel(x, y)
			var q := at + Vector2i(x, y)
			if c.a > 0.5 and q.x < img.get_width() and q.y < img.get_height() and img.get_pixel(q.x, q.y).a < 0.5:
				img.set_pixel(q.x, q.y, c)


static func rgba(tex: Texture2D) -> Image:
	var img := tex.get_image()
	if img.is_compressed():
		img.decompress()
	img.convert(Image.FORMAT_RGBA8)
	return img


## A dark 1 px outline around the figure (within each frame_w x frame_h
## frame), so workers read against any ground. Part of the sprite, so
## whatever stands in front of a worker covers the outline too. (Also the
## spearmen's.) Worked on the bytes for a plain RGBA8 image (the sheets:
## several times faster, the same pixels), pixel by pixel otherwise.
static func outlined(src: Image, frame_w: int, frame_h: int) -> Image:
	var dark := Color(0.07, 0.05, 0.04)
	if src.get_format() == Image.FORMAT_RGBA8 and not src.has_mipmaps():
		var dot := Image.create_empty(1, 1, false, Image.FORMAT_RGBA8)
		dot.set_pixel(0, 0, dark)
		var ink := dot.get_data()
		var w := src.get_width()
		var h := src.get_height()
		var data := src.get_data()
		var out := data.duplicate()
		var stride := w * 4
		for y in h:
			var fy := y % frame_h
			var up := fy > 0
			var down := fy + 1 < frame_h and y + 1 < h
			var i := y * stride
			for x in w:
				# Clear (alpha <= 0.5) beside an opaque pixel of the same frame.
				if data[i + 3] < 128:
					var fx := x % frame_w
					if (fx + 1 < frame_w and x + 1 < w and data[i + 7] > 127) or (fx > 0 and data[i - 1] > 127) \
							or (down and data[i + stride + 3] > 127) or (up and data[i - stride + 3] > 127):
						for k in 4:
							out[i + k] = ink[k]
				i += 4
		return Image.create_from_data(w, h, false, Image.FORMAT_RGBA8, out)
	var img := src.duplicate() as Image
	for y in src.get_height():
		for x in src.get_width():
			if src.get_pixel(x, y).a > 0.5:
				continue
			var f := x / frame_w
			var r := y / frame_h
			for o: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
				var q := Vector2i(x, y) + o
				if q.x < 0 or q.y < 0 or q.x >= src.get_width() or q.y >= src.get_height() \
						or q.x / frame_w != f or q.y / frame_h != r:
					continue
				if src.get_pixel(q.x, q.y).a > 0.5:
					img.set_pixel(x, y, dark)
					break
	return img


## (center x within the frame, image y) of the widest opaque row of frame
## `frame` in sheet row `row` - the arms; with `rows` (> 0) only among that
## many rows from the top of the figure.
func _arms(img: Image, frame: int, row: int, rows := 0) -> Vector2i:
	var best := Vector2i(FRAME_W >> 1, row * _frame_h + 6)
	var best_n := 0
	var end := (row + 1) * _frame_h
	if rows > 0:
		end = mini(end, _head(img, frame, row).y + rows)
	for y in range(row * _frame_h, end):
		var n := 0
		var sx := 0
		for x in FRAME_W:
			if img.get_pixel(frame * FRAME_W + x, y).a > 0.5:
				n += 1
				sx += x
		if n > best_n:
			best_n = n
			best = Vector2i(roundi(float(sx) / n - 0.5), y)
	return best


## (center x within the frame, image y) of the topmost opaque row of frame
## `frame` in sheet row `row` - the top of the head.
func _head(img: Image, frame: int, row: int) -> Vector2i:
	for y in range(row * _frame_h, (row + 1) * _frame_h):
		var n := 0
		var sx := 0
		for x in FRAME_W:
			if img.get_pixel(frame * FRAME_W + x, y).a > 0.5:
				n += 1
				sx += x
		if n > 0:
			return Vector2i(roundi(float(sx) / n - 0.5), y)
	return Vector2i(FRAME_W >> 1, row * _frame_h + PAD_TOP)


## Lights a (billboard) unit sprite the same from every side - not darkened
## when the camera looks toward the sun (sprite_lit.gdshader). Its texture
## follows the sprite's. Returns the material (its material_override).
static func lit(s: Sprite3D) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = SPRITE_LIT
	s.material_override = m
	var sync := func() -> void: m.set_shader_parameter("sheet", s.texture)
	sync.call()
	s.texture_changed.connect(sync)
	return m


static var _flats := {} # texture -> ShaderMaterial

## An unlit pixel sprite standing in the world (goods, glowing eyes), layered
## as if upright like the figures (sprite_flat.gdshader) - so it lies right
## before or behind them. One material a texture.
static func flat(s: Sprite3D) -> void:
	var sync := func() -> void: s.material_override = flat_material(s.texture)
	sync.call()
	s.texture_changed.connect(sync)


static func flat_material(tex: Texture2D) -> ShaderMaterial:
	if tex == null:
		return null
	if not _flats.has(tex):
		var m := ShaderMaterial.new()
		m.shader = SPRITE_FLAT
		m.set_shader_parameter("sheet", tex)
		_flats[tex] = m
	return _flats[tex]


## Small dark blob under a sprite, so tiny pixel figures read against the ground.
static func blob_shadow(width: float) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = "Shadow"
	var q := QuadMesh.new()
	q.size = Vector2(width, width * 0.45)
	q.orientation = PlaneMesh.FACE_Y
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_color = Color(0.05, 0.03, 0.02, 0.5)
	var g := Gradient.new()
	g.offsets = PackedFloat32Array([0.0, 0.7, 1.0])
	g.colors = PackedColorArray([Color(1, 1, 1, 1), Color(1, 1, 1, 0.8), Color(1, 1, 1, 0)])
	var tex := GradientTexture2D.new()
	tex.gradient = g
	tex.fill = GradientTexture2D.FILL_RADIAL
	tex.fill_from = Vector2(0.5, 0.5)
	tex.fill_to = Vector2(1.0, 0.5)
	tex.width = 16
	tex.height = 16
	m.albedo_texture = tex
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	q.material = m
	mi.mesh = q
	mi.position.y = 0.04
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi


## The settlement's population: its villagers. Soldiers are not counted, they
## come and go (the user, 2026-12-23) and take no bed. They still eat (mouths).
func population() -> int:
	return _workers.size()


## Everyone the settlement feeds: the villagers and the soldiers living here.
func mouths() -> int:
	return _workers.size() + _guards.size()


## How many work at what: job's name -> people (PlayLog).
func jobs_count() -> Dictionary:
	var out := {}
	for w in _workers:
		var job: String = String(Job.keys()[w.job]).to_lower()
		out[job] = int(out.get(job, 0)) + 1
	return out


## How many without a craft work at `b` (PlayLog).
func crew_count(b: PlacedBuilding) -> int:
	return _crew_of(b).size()


## The villagers (workers) alone; worker(i) goes up to this.
func villager_count() -> int:
	return _workers.size()


## The spearmen living in the settlement (house_guard).
func guard_count() -> int:
	return _guards.size()


## Those of them with `arm` (KITS).
func arm_count(arm: String) -> int:
	return _guards.filter(func(s: Spearmen.Spearman) -> bool: return s.arm == arm).size()


## A soldier joins the village (Spearmen): it feeds him.
func house_guard(s: Spearmen.Spearman) -> void:
	if not _guards.has(s):
		_guards.append(s)
		population_changed.emit()


## A soldier died, or is not the village's to feed (a story's men).
func unhouse_guard(s: Spearmen.Spearman) -> void:
	if _guards.has(s):
		_guards.erase(s)
		population_changed.emit()


## Total beds in all housing buildings.
func housing() -> int:
	return _beds().size() if village else 0


## How many have no bed (they sleep by the fire).
func homeless() -> int:
	return _workers.filter(func(w: Worker) -> bool: return w.house == null).size()


## Beds nobody sleeps in yet (kept ones too: beds_kept).
func free_beds() -> int:
	return _free_beds.size()


## Units of `res` that helpers took off building `b`'s site list and have not
## picked up yet: still in the stock, yet no longer on the list (a story's
## count of what a site has, e.g. Chapter I's mud for the forge).
func site_reserved(b: PlacedBuilding, res: String) -> int:
	var n := 0
	for w in _workers:
		if w.site != null and w.site.building == b and w.res == res and w.carry == "" \
				and not w.haul and w.pile == null:
			n += 1
	return n


## Details for the building panel: {job, workers, max_workers, residents,
## beds, crew, people, guards, craft} - job "" when the building has no crew
## (the clan hall lists the helpers, who have no limit: max_workers 0); crew
## / people are [villager index, name] of its workers / villager residents,
## guards [spearman, name] of the spearmen with a bed there (residents
## counts both). A craft's building (craft: its Buildings.CRAFTS id, else
## ""): job is the craft's name, max_workers its two seats (master and
## apprentice; nobody is hired for them - seat_info has who sits where),
## crew its master first, then whoever works there with them (the
## apprentice, a new master beside their teacher) - or, while a site, the
## master it is kept for.
func building_info(b: PlacedBuilding) -> Dictionary:
	var info := {"job": "", "workers": 0, "max_workers": 0,
		"residents": 0, "beds": 0 if broken.has(b) else beds_in(b), "crew": [], "people": [], "craft": ""}
	var helpers := b.def_id == "clan_hall"
	var craft := Buildings.craft_of(b.def_id)
	if craft != "":
		info.craft = craft
		info.job = Buildings.craft_name(craft)
		info.max_workers = 2
		var m := _master_of(b)
		if m != null:
			info.crew.append([_workers.find(m), m.name])
	elif STAFF.has(b.def_id):
		info.job = JOB_TITLES.get(int(STAFF[b.def_id][0]), "Worker")
		info.max_workers = _crew_size(b)
		info.stopped = stopped.has(b)
		info.can_stop = can_stop(b)
	elif helpers:
		info.job = JOB_TITLES[Job.HELPER]
	for i in _workers.size():
		var w := _workers[i]
		if craft != "" and w.seat == b and w.rank == RANK_MASTER:
			continue # (listed first)
		if w.workplace == b or (helpers and w.job == Job.HELPER) or (craft != "" and w.seat == b):
			info.crew.append([i, w.name])
		if w.house == b:
			info.people.append([i, w.name])
	info.workers = info.crew.size()
	info.residents = info.people.size()
	return info


## How many carpenters can build (the only ones who do): the masters, and
## apprentices standing in for a master who is gone. Those making arms count
## only when nobody else is left to: then they build in between.
func carpenter_count() -> int:
	var n := 0
	for w in _workers:
		if w.job == Job.CARPENTER and _builds(w):
			n += 1
	return n if n > 0 else bowyer_count()


## Who is who here, for the HUD's people panel (WorkplacesPanel): one row
## {building (null: none), craft ("": none), title, who: [[index, name,
## apprentice]]} per workplace in the order they were first staffed - a craft's
## people without a workplace in a row of their own, the helpers last ("Helper").
func roster() -> Array:
	var rows := {} # workplace, craft id (no workplace) or null (helpers) -> row
	for i in _workers.size():
		var w := _workers[i]
		var place: Variant = null if w.job == Job.HELPER else "idle" if w.job == Job.IDLER else w.workplace
		if place is PlacedBuilding and not is_instance_valid((place as PlacedBuilding).node):
			place = null
		if w.craft != "" and place == null:
			place = w.craft
		if not rows.has(place):
			var title: String = Buildings.craft_name(w.craft) if w.craft != "" else JOB_TITLES.get(w.job, "Worker")
			rows[place] = {"building": place if place is PlacedBuilding else null, "craft": w.craft,
				"title": "Away to learn" if w.job == Job.IDLER and w.state in [St.TO_STORY, St.STORY] else "Young and old" if w.job == Job.IDLER else title if place != null else "Helper", "who": []}
		(rows[place].who as Array).append([i, w.name, w.rank == RANK_APPRENTICE])
	var free: Variant = rows.get(null)
	rows.erase(null)
	var out := rows.values()
	if free != null:
		out.append(free)
	return out


## The soldiers living here by arm, as roster's rows: {arm, title, who:
## [[Spearman, name, nights fought (0: no veteran)]]}.
func soldier_roster() -> Array:
	var out := []
	var titles := {"spear": "Spearman", "shield": "Shield-bearer", "axe": "Axeman", "bow": "Archer"}
	for arm: String in titles:
		var who := []
		for s in _guards:
			if s.arm == arm:
				who.append([s, s.name, s.nights if s.veteran else 0])
		if not who.is_empty():
			out.append({"arm": arm, "title": titles[arm], "who": who})
	return out


# ---------------------------------------------------------------------------
# Selection: pick a villager, a marker over their head, what they are up to
# ---------------------------------------------------------------------------

const NAMES := ["Maren", "Tobin", "Edda", "Rurik", "Silke", "Harl", "Ysolde", "Bram", "Wenna", "Odo",
	"Fenna", "Garrick", "Ilse", "Jory", "Kesta", "Lom", "Mira", "Nils", "Ora", "Pell", "Runa",
	"Sigge", "Tilda", "Ulf", "Vesna", "Wido", "Yrsa", "Arn", "Brit", "Corin", "Dagny", "Eskel"]
const JOB_TITLES := {
	Job.WOODCUTTER: "Woodcutter", Job.FARMER: "Farmer", Job.SAWYER: "Sawyer", Job.CARPENTER: "Carpenter",
	Job.WATER: "Water Carrier", Job.GATHERER: "Gatherer", Job.FISHER: "Fisher",
	Job.REEDCUTTER: "Reed Cutter", Job.DIGGER: "Digger", Job.HELPER: "Helper",
	Job.TRAINEE: "Recruit", Job.BOATWRIGHT: "Boatwright", Job.MASON: "Mason", Job.SMITH: "Smith", Job.BURNER: "Charburner",
	Job.HEALER: "Healer", Job.ROPEMAKER: "Ropemaker",
	Job.CAPTAIN: "Captain", Job.DRIVER: "Ox Driver", Job.IDLER: "Child",
}
## What a load of each good is called in the descriptions.
const LOADS := {
	"wood": "an armful of wood", "reed": "a bundle of reed", "grain": "a sack of grain",
	"loose reed": "an armful of loose reed", "cut grain": "a sheaf of grain",
	"food": "a basket of food", "mud": "a load of mud", "water": "a bucket of water",
	"planks": "a stack of planks", TRUNK: "a trunk", "stone": "a load of stone", "turf": "a stack of peat",
	"fish": "a string of fish", "mushrooms": "a basket of mushrooms",
	"ore": "a lump of bog ore", "herbs": "a bunch of herbs", "coal": "a basket of coal", "rope": "a coil of rope", "nets": "a new net", "tools": "a new tool", "bows": "new bows", "shields": "new shields", "battle_axes": "new battle-axes",
}
## Heading out to work / at work, per job (a villager keeps one variant).
const OUT_LINES := {
	Job.WOODCUTTER: ["Heading into the trees, axe on the shoulder.", "Off to find a good tree to fell."],
	Job.FARMER: ["Walking out to the fields.", "Off to tend the crops."],
	Job.GATHERER: ["Off to forage in the woods.", "Out looking for mushrooms."],
	Job.FISHER: ["Heading down to the water.", "Off to the shore with a line."],
	Job.REEDCUTTER: ["Off to cut reed by the water.", "Wading out toward the reed beds."],
	Job.DIGGER: ["Going down to the dig pit.", "Off to dig, spade in hand."],
	Job.WATER: ["Off to the well with a bucket."],
	Job.SAWYER: ["Off to the saw."],
	Job.MASON: ["Off to the quarry face, pick on the shoulder.", "Heading to the rock for the next block."],
	Job.SMITH: ["Off to the forge.", "Heading to the forge to light the coals."],
	Job.BURNER: ["Off to the coal clamp."],
	Job.HEALER: ["Out looking for herbs."],
	Job.ROPEMAKER: ["Off to the ropewalk."],
}
const WORK_LINES := {
	Job.WOODCUTTER: ["Felling a tree, chips flying.", "Chopping wood with steady swings."],
	Job.FARMER: ["Working the furrows.", "Bent over the crops, pulling weeds."],
	Job.GATHERER: ["Picking mushrooms off the forest floor.", "Crouched over a mushroom, twisting it free."],
	Job.FISHER: ["Fishing at the water's edge.", "Watching the float, waiting for a bite."],
	Job.REEDCUTTER: ["Cutting reed in the shallows.", "Sickle in hand, gathering reed."],
	Job.DIGGER: ["Digging mud out of the pit.", "Knee-deep in the dig pit."],
	Job.WATER: ["Drawing water at the well."],
	Job.SAWYER: ["Pushing a log through the saw."],
	Job.MASON: ["Breaking stone at the quarry, grit flying.", "Working a block loose with the pick."],
	Job.SMITH: ["Hammering out a tool at the anvil, sparks flying.", "Beating red iron into shape."],
	Job.HEALER: ["Picking herbs, root and all.", "Sniffing at a herb before it goes in the basket."],
	Job.ROPEMAKER: ["Walking backwards all day. It's the job."],
	Job.BURNER: ["Shovelling earth over a smoking spot.", "Watching the smoke. White is good, blue is bad."],
}

var _selected := -1
var _marker: Sprite3D


## A name from NAMES nobody here has yet; any once all are taken.
func _new_name() -> String:
	var used := {}
	for w in _workers:
		used[w.name] = true
	for n in kept_names:
		used[n] = true
	var free: Array = NAMES.filter(func(n: String) -> bool: return not used.has(n))
	var pool: Array = free if not free.is_empty() else NAMES
	return pool[_rng.randi() % pool.size()]


## The visible villager under a ray (world space; `up`: the camera's up, the
## direction the sprites stand in), nearest to the camera, or -1.
func pick_worker(origin: Vector3, dir: Vector3, up: Vector3) -> int:
	var px := CameraController.SPRITE_PIXEL
	var best := -1
	var best_t := INF
	for i in _workers.size():
		var w := _workers[i]
		if not w.sprite.visible:
			continue
		# The figure: the bottom of the frame, as tall as their body's
		# source frame (Look.cell), a little wider.
		var size := _look(w).cell
		var c := w.sprite.position + up * (size.y * 0.5 * px)
		var t := (c - origin).dot(dir)
		var off := (c - origin) - dir * t
		if absf(off.dot(up)) < size.y * 0.6 * px and (off - up * off.dot(up)).length() < size.x * 0.5 * px \
				and t < best_t:
			best = i
			best_t = t
	return best


func select_worker(index: int) -> void:
	if index == _selected:
		return
	_selected = index if index < _workers.size() else -1
	selected_changed.emit(_selected)


func selected_worker() -> int:
	return _selected


## Story errands (a level's script, e.g. Chapter I's fires): villager
## `index` drops their work, goes to `at` and works the spade there (its
## dirt flying toward `face`) - day and night, whatever else is going on -
## until story_release. `now`: there at once, at it (no walk); not
## `work`: they just stand there, turned to `face` (a word with the lord).
## False if they can't (lying down, carried, busy with someone fallen).
func story_send(index: int, at: Vector2, face: Vector2, now := false, work := true) -> bool:
	var w := worker(index)
	if w == null or _lying(w) or w.state in [St.DOWN, St.CARRIED, St.FETCH, St.BRING]:
		return false
	if w.state not in [St.TO_STORY, St.STORY]:
		_drop_task(w)
	w.sprite.visible = true
	w.face = face
	w.story_work = work
	w.story_pose = 0
	w.story_pace = 1.0
	w.story_line = ""
	_go(w, St.TO_STORY, at, true)
	if now:
		_place(w, at)
		w.path = PackedVector2Array()
		w.state = St.STORY
		w.anim = 0.0
	return true


## A story's people who have not come out yet: all of them indoors, the place
## still - until let out again (then story_send can have them step out).
func keep_in(on: bool) -> void:
	kept_in = on
	visible = not on
	process_mode = PROCESS_MODE_DISABLED if on else PROCESS_MODE_INHERIT


## Where those without a bed sleep from now on (sleep_spots).
func sleep_at(spots: PackedVector2Array) -> void:
	sleep_spots = spots
	for w in _workers:
		if w.house == null:
			w.home = _fire_spot(w)


## On a story errand: 0 no, 1 on the way, 2 at it.
func story_state(index: int) -> int:
	var w := worker(index)
	if w == null:
		return 0
	return 2 if w.state == St.STORY else (1 if w.state == St.TO_STORY else 0)


## Lets villager `index` go from their story errand: back to their work.
func story_release(index: int) -> void:
	var w := worker(index)
	if w == null or w.state not in [St.TO_STORY, St.STORY]:
		return
	w.state = St.WAIT
	w.timer = 0.0
	_next_cycle(w)


## A gold pixel arrow bobbing over the selected villager's head (over the
## health bar of one lying down).
func _update_marker(cam: Camera3D) -> void:
	var w: Worker = _workers[_selected] if _selected >= 0 and _selected < _workers.size() else null
	if w == null or not w.sprite.visible or cam == null:
		if _marker:
			_marker.visible = false
		return
	if _marker == null:
		_marker = selection_marker()
		add_child(_marker)
	_marker.visible = true
	var bob := roundf(sin(Time.get_ticks_msec() * 0.006) * 1.0)
	var px := CameraController.SPRITE_PIXEL
	var tall := _look(w).cell.y + 4.0
	var lift := maxf(tall, _bar_lift(w) + BAR_H + 2.0) if w.bar.visible else tall
	if _lying(w):
		lift = _bar_lift(w) + (BAR_H + 2.0 if w.bar.visible else 2.0)
	_marker.position = w.sprite.position + CameraController.upright(cam) * (lift + bob) * px


## The gold pixel arrow over a selected unit (villagers, spearmen).
static func selection_marker() -> Sprite3D:
	var rows := ["DDDDDDD", "DGGGGGD", ".DGGGD.", "..DGD..", "...D..."]
	var img := Image.create_empty(7, rows.size(), false, Image.FORMAT_RGBA8)
	for y in rows.size():
		for x in 7:
			var ch: String = rows[y][x]
			if ch != ".":
				img.set_pixel(x, y, UIPalette.INK if ch == "D" else UIPalette.GOLD)
	var s := Sprite3D.new()
	s.name = "SelectMarker"
	s.texture = ImageTexture.create_from_image(img)
	s.pixel_size = CameraController.SPRITE_PIXEL
	s.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	s.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	s.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
	s.shaded = false
	return s


## Name, job and a line of what the villager is up to, for the HUD: {name,
## job, text, craft, rank}. A specialist's job line names craft and rank
## ("Carpenter · Master", "Mason · Apprentice, 1 of 3 days"; a master with
## no workplace: "Mason · Master, no quarry"); craft / rank are "" for Folk.
func describe(index: int) -> Dictionary:
	if index < 0 or index >= _workers.size():
		return {}
	var w := _workers[index]
	return {"name": w.name, "job": _job_line(w), "text": _story(w, index) + _tool_note(w), "craft": w.craft,
		"rank": w.rank}


## The job line of describe.
func _job_line(w: Worker) -> String:
	if w.job == Job.IDLER and w.old:
		return "Elder"
	if w.job == Job.IDLER and w.state in [St.TO_STORY, St.STORY]: # (send_to_learn)
		return "Away to learn"
	if w.craft == "":
		return JOB_TITLES.get(w.job, "Villager")
	var line := Buildings.craft_name(w.craft) + " · "
	if w.rank == RANK_APPRENTICE:
		line += "Apprentice, %d of %d days" % [floori(w.taught), roundi(_teach_days(w.craft))]
		if w.seat == null:
			line += ", no master"
		return line
	line += "Master"
	if w.seat == null:
		line += ", no " + _place_word(w.craft)
	return line


## What a carpenter is up to (working, or waiting by the workshop - by the
## fire while there is none).
func _carpenter_line(w: Worker, v: int) -> String:
	var site := _site_named(w.about) if w.about != "" else "the building site"
	if w.bow:
		return _bow_line(w, v)
	if w.state == St.TO_DROP and w.site != null and w.site.wall:
		if w.site.mends:
			return ("Closing the breach." if w.site.building.def_id == Zones.STONE_WALL else "Putting the broken stakes back up.") \
				if w.running else "Off to mend %s." % _site_named(w.site.building.display_name())
		return _variant(["Walking the line, setting stake after stake.", "Putting up the palisade."], v) if w.running \
			else "Off to the palisade with hammer and wedges."
	if w.about.begins_with(TAKING) and w.state in [St.TO_DROP, St.PUT]:
		if w.state == St.TO_DROP:
			return "Off to take down %s." % site
		return _variant(["Prying %s apart, board by board." % site, "Taking %s down, piece by piece." % site], v)
	match w.state:
		St.TO_DROP:
			if w.mend != null and w.site == w.mend:
				return "Off to mend %s." % site
			return "Off to %s to work in what the helpers brought." % site
		St.PUT:
			return _variant(["Hammering away at %s." % site, "Fitting the next piece into %s." % site], v)
		St.WAIT:
			if w.mend != null and w.site == w.mend:
				return "Waiting at %s for %s." % [site, w.mend.stuff]
	# Idle: why - nothing ordered, or the sites' materials not in store.
	# (They help out themselves whenever there is felling or carrying.)
	var short := _sites_short()
	var why := "nothing to build" if short == "" else "no %s in store for the sites" % short
	if _at_bows(w):
		var makes := bench_of(w.seat)
		var lacks := _bench_lacks(_bench(w.seat), makes)
		why = "%s enough in store" % makes if lacks == "" else "not enough %s for %s" % [stuff_name(lacks), BENCH[makes].one]
	if w.workplace == null:
		if w.state == St.TO_SOURCE:
			return "Off to the fire to wait - %s." % why
		return _variant(["Waiting by the fire - %s." % why, "Warming up by the fire - %s." % why], v)
	return _variant(["Waiting by the workshop - %s." % why, "Idle by the workshop - %s." % why], v)


## The first good a building site still needs that the store has none of
## ("": every site has what it needs, or there are none).
func _sites_short() -> String:
	if construction == null:
		return ""
	for b in construction.repairs() + construction.sites():
		for r: String in construction.site_info(b).get("todo", construction.repair_info(b).get("todo", [])):
			if economy.amount(r) <= 0:
				return r
	return ""


## What a specialist is up to, where it differs from their job's usual
## lines ("": those): learning beside their master, waiting by the fire for
## a workplace (standing in and teaching are added on, _craft_note).
func _craft_line(w: Worker, v: int) -> String:
	if w.helping:
		return "" # (carrying for the sites: a helper's lines)
	var place := _place_word(w.craft)
	var trade := Buildings.craft_name(w.craft).to_lower()
	if w.rank == RANK_APPRENTICE and not _stands_in(w):
		var m := _master_of(w.seat) if w.seat else null
		if w.seat == null:
			return "Waiting by the fire for a master %s to learn from." % trade if _at_fire(w) \
				else "Off to the fire - no master to learn from."
		if m == null and _on_their_own(w):
			return _variant(["No master left - practising the %s's craft alone." % trade,
				"Learning on alone at the %s, slowly." % place], v)
		if m == null:
			return "Waiting at the %s - no master to learn from until someone comes." % place
		if not w.seated:
			return "Off to the %s to learn the %s's craft from %s." % [place, trade, m.name]
		if w.job == Job.SMITH and w.smith:
			return _smith_line(w, v, "")
		match w.state:
			St.LEARN:
				return _variant(["Learning beside %s, copying every stroke." % m.name,
					"Working along with %s, learning the %s's craft." % [m.name, trade]], v)
			St.TO_SOURCE:
				return "Following %s, learning the craft." % m.name if not w.idle else "Waiting at the %s for %s." % [place, m.name]
		return _variant(["Watching %s at work, learning the craft." % m.name, "At %s's side, learning." % m.name], v)
	var line := ""
	if w.heals:
		var who := ""
		if w.treats != null:
			who = String(w.treats.get("name"))
		else:
			var lying := patients(w.workplace) if w.workplace != null else ([] as Array[Worker])
			who = lying[0].name if not lying.is_empty() else "the next one"
		if w.state == St.TO_WORKSHOP:
			line = "Running to %s with herbs." % who
		else:
			line = "Boiling herbs for %s." % who if w.treats == null and w.yard == "cauldron" else "Dressing %s's wounds." % who
	elif w.job == Job.CARPENTER:
		line = _carpenter_line(w, v)
	elif _at_fire(w) or (w.idle and w.workplace == null):
		if w.seat != null and construction != null and construction.coming_down(w.seat):
			line = "Waiting by the fire - the %s is being taken down." % place
		elif w.seat != null:
			line = "Waiting by the fire for the %s to be %s." % [place, "mended" if broken.has(w.seat) else "built"]
		else:
			line = _variant(["Waiting by the fire for a %s to work in." % place,
				"Sitting by the fire - a %s without a %s." % [trade, place]], v)
	elif w.job == Job.BOATWRIGHT and w.idle:
		line = _variant(["Waiting at the boatyard for a boat to be ordered.", "Idle by the slipway - no boat ordered."], v)
	elif w.job == Job.SMITH and w.idle:
		line = _smith_idle_line(w, v)
	elif w.job == Job.BURNER and w.idle:
		line = "Resting: the store holds enough coal." if economy.amount("coal") >= CLAMP_CAP else "Waiting at the coal clamp for wood."
	elif w.job == Job.ROPEMAKER and w.idle and w.workplace != null:
		line = ("Resting: the store holds enough %s." % ropewalk_makes(w.workplace)) if _rope_enough(w.workplace) else "Waiting at the ropewalk for reed."
	elif w.job == Job.HEALER and w.idle and w.workplace != null:
		line = "Tying herbs into bundles by the hut."
	elif w.state == St.WAIT:
		line = "Waiting a moment at the %s." % place
	return line


## Said after a specialist's line: a master teaching their apprentice, an
## apprentice standing in ("" for neither).
func _craft_note(w: Worker) -> String:
	if _stands_in(w):
		return " Standing in for the master - slow going."
	if w.rank == RANK_MASTER and w.seat != null:
		var a := _apprentice_of(w.seat)
		if a != null and a.seated:
			return " Teaching %s." % a.name
	return ""


## A building site in a sentence, by its building's name.
static func _site_named(building: String) -> String:
	if building.begins_with(DAMAGED):
		return "the " + building
	if building.begins_with(FEEDING): # (wood for a fire: Construction.start_feed)
		return "the " + building.trim_prefix(FEEDING).to_lower()
	if building.begins_with(TAKING): # (Construction.take_down)
		return "the " + building.trim_prefix(TAKING).to_lower()
	if building == Buildings.building_name(Zones.PALISADE):
		return "the palisade"
	return "the stone wall" if building == Buildings.building_name(Zones.STONE_WALL) else "the new " + building


const DAMAGED := "damaged "
const FEEDING := "feeding "
const TAKING := "taking down "


static func _site_title(s: Construction.Site) -> String:
	if s.feed.is_valid():
		return FEEDING + s.building.display_name()
	if s.strip:
		return TAKING + s.building.display_name()
	return (DAMAGED if s.repair.is_valid() else "") + s.building.display_name()


func _story(w: Worker, v: int) -> String:
	var fallen := _fallen_line(w, v)
	if fallen != "":
		return fallen + _love_note(w)
	var load: String = LOADS.get(_carried_look(w) if w.carry != "" else w.res, "a load")
	var logs := w.job == Job.WOODCUTTER and w.felled != null # a tree's three phases
	if logs and w.carry == "wood":
		load = "a log"
	if not w.log.is_empty():
		if w.state == St.TO_SOURCE:
			return "Off to pull a trunk out of the river." if w.log.get("wet", false) else "Off to fetch a trunk for the saw."
		if w.state == St.PICK:
			return "Pulling a trunk out of the river." if w.log.get("wet", false) else "Getting hold of a trunk."
		match String(w.log.to):
			"river":
				return "Dragging a trunk to the river." if w.state == St.TO_DROP else "Rolling a trunk into the river."
			"camp":
				return "Leaving a trunk at the woodcamp for the mill."
			"saw", "trestle":
				if w.saws:
					return _variant(["Sawing a trunk into planks.", "Minding the saw, up and down."] if w.job == Job.SAWYER \
						else ["Sawing a trunk on the trestle.", "Sawing, with dust up to the elbows."], v)
				return "Dragging a trunk to the saw."
		return "Dragging a trunk to the mill."
	var site := _site_named(w.about) if w.about != "" else "the building site"
	var helper := _carries(w)
	var line := ""
	if w.round != "" and w.state in [St.TO_SOURCE, St.GATHER]:
		if w.state == St.TO_SOURCE:
			return "Off to see to the hurt." if w.round == "brew" else "Bringing %s in to work on." % LOADS.get(_carried_look(w), "a load")
		return CraftSteps.round_step(w.round, clampf(1.0 - w.timer / maxf(w.span, 0.01), 0.0, 1.0))[3]
	if w.pile != null and w.mend == null and w.job != Job.CARPENTER: # (_raise_own, _take_unit)
		if w.site != null and w.site.wall:
			return "Laying stone on stone, all along the line." if w.running else "Off to lay the stone wall."
		return ("Off to build %s." if w.state == St.TO_DROP else "Building %s.") % site
	if w.job == Job.IDLER and w.state in [St.TO_SOURCE, St.WAIT]:
		return _variant(["Sitting with the others by the fire.", "Telling anyone who listens about the bog."], v) if w.old \
			else _variant(["Chasing something small through the grass.", "Asking everyone what they are doing."], v)
	if w.state in [St.TO_STORY, St.STORY] and not w.story_work:
		return w.story_line if w.story_line != "" else "Wants a word with the lord."
	if w.job == Job.CAPTAIN and w.state not in [St.HOME, St.TO_HOME]:
		return _captain_line(w, v)
	if w.cart != null or (w.job == Job.DRIVER and carts != null and w.state in [St.WAIT, St.TO_SOURCE]):
		return carts.line(w)
	if w.trip != null:
		var fish := w.job == Job.FISHER
		var boat := "the boat"
		match w.trip_step:
			TRIP_WALK:
				return "Off to %s." % boat
			TRIP_OUT:
				return "Rowing out onto the open water." if fish else "Rowing out to the reed beds."
			TRIP_WORK:
				return _variant(["Out on the lake, hauling in the nets.", "Casting the net from the boat."], v) if fish \
					else _variant(["Cutting reed out in the beds.", "Bundling reed in the boat."], v)
			TRIP_BACK:
				return "Rowing home with a boat full of fish." if fish else "Rowing home with a load of reed."
	if w.state in [St.TO_STORY, St.STORY]:
		return _variant(["Throwing dirt on the fire.", "Fighting the fire with a spade."], v) \
			if w.state == St.STORY else "Running to the fire."
	match w.state:
		St.HOME:
			if w.house == null and _asleep(w):
				line = _variant(["Asleep by the fire - every bed is taken.", "No bed left: sleeping out by the fire."], v)
			elif w.house == null:
				line = "No bed left: lying down by the fire for the night."

			else:
				line = _variant(["Asleep at home.", "Resting at home until morning.", "Dozing by the hearth."], v)
		St.TO_HOME:
			if w.house == null:
				line = "Done for the day - off to the fire, with no bed to go to."
			else:
				line = _variant(["Heading home for the night.", "Walking home as the light fades.", "Done for the day, going home."], v)
		St.TO_SOURCE:
			if w.gathers != "":
				line = "Off to the water to cut some reed." if w.gathers == "reed" else "Off to the river to dig some mud."
			elif helper and w.haul:
				line = "Off to %s to carry %s to %s." % [storage.place_name(w.from), load, _haul_place(w)]
			elif helper and w.site and w.res == "fell":
				line = "Off to fell a tree where the new %s will stand." % w.site.building.display_name()
			elif helper and w.site and w.prop != Vector2.INF:
				line = "No wood left - off to cut some by hand for %s." % site
			elif helper and w.site:
				var stock := storage.place_name(w.from) if storage and Buildings.STORED.has(w.res) else "the stock at the clan hall"
				line = "Off to %s to fetch %s for %s." % [stock, load, _site_named(w.site.building.display_name()) if w.site.wall else "the new " + w.site.building.display_name()]
			elif helper:
				line = _variant(["Wandering by the clan hall, looking for something to do.", "Idling near the clan hall."], v)
			elif logs and w.step == Step.CUT:
				line = "Off to cut up a felled tree."
			elif logs:
				line = "Going for the next log."
			elif w.job == Job.FARMER and w.running:
				line = "Walking the field's edge, putting up the fence."
			elif w.job == Job.FARMER and w.fence != null:
				line = "Off to put up the fence round the fields."
			elif w.job == Job.FARMER and village.field_work.has(w.field):
				line = "Off to drain the bog for a new field." if village.field_drained.has(w.field) else "Off to plough the new field."
			elif w.job == Job.FARMER and w.field < 0:
				line = "Off to tend the patch by the barn."
			elif w.job == Job.GATHERER and w.finds != "food":
				line = "Out looking for herbs." if w.finds == "herbs" else "Out looking for loose stones."
			else:
				line = _variant(OUT_LINES.get(w.job, ["Heading out to work."]), v)
		St.GATHER, St.CRAFT:
			if w.gathers != "":
				line = "Cutting reed by hand, slowly." if w.gathers == "reed" else "Digging mud out of the river bed, slowly."
			elif helper and w.state == St.GATHER:
				line = "Cutting wood by hand for %s." % site
			elif w.saws and w.job == Job.SAWYER:
				line = _variant(["Pushing a log through the saw.", "Minding the saw, up and down."], v)
			elif w.saws:
				line = _variant(["Sawing a log on the trestle.", "Sawing, with dust up to the elbows."], v)
			elif logs:
				line = "Cutting up the felled tree."
			elif w.job == Job.FARMER and village.field_work.has(w.field):
				if village.field_drained.has(w.field):
					line = _variant(["Digging a ditch to drain the bog.", "Heaping up drained ground for a field."], v)
				else:
					line = _variant(["Ploughing a new field.", "Breaking up the meadow for a new field."], v)
			elif w.job == Job.DIGGER and w.peat:
				line = _variant(["Cutting peat out of the pit.", "Slicing dark peat into blocks."], v)
			elif w.job == Job.DIGGER and _yield(w)[1] == "ore":
				line = _variant(["Cutting bog ore out of the pit.", "Prising rust-red lumps from the bog."], v)
			elif w.job == Job.GATHERER and w.finds != "food":
				line = _variant(["Picking herbs, root and all.", "Sniffing at a herb before it goes in the basket."] if w.finds == "herbs" \
					else ["Prising a stone out of the ground.", "Picking up loose stones."], v)
			else:
				line = _variant(WORK_LINES.get(w.job, ["Hard at work."]), v)
		St.PICK:
			line = "Lifting a log onto the shoulder."
		St.FELL:
			line = "Felling a tree to make room for %s." % site
		St.TIMBER:
			line = "Timber! Watching the tree come down."
		St.TO_WORKSHOP:
			line = ("Rolling a log to the saw." if w.job == Job.SAWYER else "Carrying a log to the trestle.") if w.saws else "Carrying wood to the workshop."
		St.TO_DROP:
			if w.mend != null and w.site == w.mend and w.carry == "":
				line = ("Closing the breach." if w.site.building.def_id == Zones.STONE_WALL else "Putting the broken stakes back up.") if w.running else "Off to mend %s." % site
			elif w.gathers != "":
				line = "Carrying %s to %s." % [load, "the storage" if w.into != null else "the clan hall"]
			else:
				line = "Carrying %s to %s." % [load, _haul_place(w) if w.haul else (site if helper else _drop_place(w))]
		St.PUT:
			if w.gathers != "":
				line = "Putting %s down." % load
			elif helper and w.haul:
				line = "Putting %s down at %s." % [load, _haul_place(w)]
			elif w.mend != null and w.site == w.mend:
				line = _variant(["Mending %s." % site, "Working %s into %s." % [load, site]], v) if w.carry != "" \
					else _variant(["Mending %s." % site, "Patching up %s." % site], v)
			elif helper:
				line = "Setting %s down at %s for the carpenters." % [load, site] if w.carry != "" \
					else "Standing up from %s." % site
			else:
				line = "Dropping off %s at %s." % [load, _drop_place(w)]
		St.WAIT:
			line = "Waiting at %s for %s." % [site, w.mend.stuff] if w.mend != null and w.site == w.mend \
				else ("Waiting for trunks." if wants_sawn() else why_unsawn()) if w.job == Job.SAWYER \
				else _variant(["Waiting by the clan hall for work.", "Taking a breather by the clan hall."], v)
	if w.boat:
		match w.state:
			St.TO_SOURCE:
				var stock := storage.place_name(w.from) if storage and w.from != null else "the stock"
				line = "Off to %s to fetch %s for a boat." % [stock, load]
			St.TO_WORKSHOP:
				line = "Carrying %s to the boatyard for a boat." % load if w.carry != "" else "Going to the boatyard to build a boat."
			St.CRAFT:
				line = String(CraftSteps.STEPS["boat"][CraftSteps.step_at("boat", 1.0 - w.timer / maxf(w.span, 0.01))][3])
	if w.job == Job.SMITH and w.smith:
		line = _smith_line(w, v, line)
	if w.burner:
		line = _burn_line(w, v, line)
	if w.roper:
		line = _rope_line(w, line)
	if w.job == Job.TRAINEE:
		match w.state:
			St.TO_SOURCE:
				var stock := storage.place_name(w.from) if storage and w.from != null else "the stock"
				line = "Off to %s to fetch %s." % [stock, {"bow": "a bow", "shield": "a shield", "axe": "a battle-axe"}.get(w.arm, "wood for a spear")]
			St.TO_WORKSHOP:
				line = "Carrying %s to the training camp." % {"bow": "a bow", "shield": "a shield", "axe": "a battle-axe"}.get(w.arm, "wood for a spear") if w.carry != "" \
					else "Going to the training camp to drill."
			St.CRAFT:
				line = _variant(["Shooting at a straw dummy.", "Nock, draw, loose - again and again."] if w.arm == "bow" \
					else ["Hacking at a straw dummy over the shield's rim.", "Shield up, sword down - again and again."] if w.arm == "shield" \
					else ["Swinging the axe all the way round.", "Round and round with the axe - keep clear."] if w.arm == "axe" \
					else ["Drilling with the spear at a straw dummy.", "Thrusting the spear at a dummy, again and again."], v) \
					+ " (%d%% trained)" % roundi(_drill_progress(w) * 100.0)
			St.WAIT:
				line = {"bow": "Waiting for a bow.", "shield": "Waiting for a shield.", "axe": "Waiting for a battle-axe."}.get(w.arm, "Waiting for wood to make a spear.")
	if w.craft != "" and w.state not in [St.HOME, St.TO_HOME]:
		var c := _craft_line(w, v)
		line = (c if c != "" else line) + _craft_note(w)
	if w.news_t > 0.0 and w.news != "" and w.state not in [St.HOME, St.TO_HOME]:
		line = w.news
	if night > TORCH_ON and w.state != St.HOME:
		line += " A torch lights the way." if torches_lit else " No wood to spare for a torch."
	return line + _love_note(w)


## Said last in a villager's story: whom they are in love with ("" if
## nobody).
func _love_note(w: Worker) -> String:
	var partner: Worker = _by_uid.get(w.partner)
	return " In love with %s." % partner.name if partner else ""


func _haul_place(w: Worker) -> String:
	if w.into == null or Buildings.is_storage(w.into.def_id):
		return "the storage"
	return "the " + w.into.display_name().to_lower()


func _drop_place(w: Worker) -> String:
	if w.into != null:
		return "the storage"
	if w.workplace != null and is_instance_valid(w.workplace.node) and (w.target.distance_to(_door(w.workplace)) < 2.0 \
			or (w.carry == "planks" and SawPlace.of(w.workplace) != null)):
		return "the " + w.workplace.display_name().to_lower() # (left there for the helpers)
	if w.job == Job.SAWYER:
		return "the sawmill"
	if YIELD.has(w.job) and YIELD[w.job][3] == "camp":
		if w.job == Job.MASON:
			return "the quarry"
		return "the reedcamp" if w.job == Job.REEDCUTTER else "the woodcamp"
	return "the clan hall"


static func _variant(lines: Array, v: int) -> String:
	return lines[v % lines.size()]


# ---------------------------------------------------------------------------
# Professions (people & professions): the API the zone ring, the panels, the
# HUD and the hamlet's recruits use, and the rules behind it (told at the
# top). Crafts and their buildings are Buildings.CRAFTS.
# ---------------------------------------------------------------------------

## A specialist's rank: a master works their craft's building alone and can
## teach; an apprentice learns beside a master.
const RANK_MASTER := "master"
const RANK_APPRENTICE := "apprentice"


## A master of `craft` is here (the mason, for a stone tower).
func has_master(craft: String) -> bool:
	return _has_master(craft)


## Whether `building_id` can be ordered now as far as people go: a building
## of no craft always; a craft's building (Buildings.craft_of) only while a
## master of that craft has no workplace.
func can_unlock(building_id: String) -> bool:
	var craft := Buildings.craft_of(building_id)
	return craft == "" or _free_master(craft) != null


## Why `building_id` can't be ordered for want of a specialist ("Needs a
## mason"; "Needs another mason" while every one of them has a workplace);
## "" when it can.
func unlock_reason(building_id: String) -> String:
	if can_unlock(building_id):
		return ""
	var craft := Buildings.craft_of(building_id)
	var noun := Buildings.craft_name(craft).to_lower()
	if _has_master(craft):
		return "Needs another " + noun
	return "Needs %s %s" % ["an" if noun.left(1) in ["a", "e", "i", "o", "u"] else "a", noun]


## The seats of a craft's building `b`, for its panel: {} for a building of
## no craft, else {craft, master: [index, name] or [], apprentice: [index,
## name, taught_days, teach_days] or [], queued: an apprentice is asked for
## and not there yet, can_queue: one can be asked for now, stand_in: the
## apprentice runs it alone (no master), alone: they have no master any
## more (standing in, or learning on alone)}. The apprentice shows once they
## reached the master; on their way they count as queued.
func seat_info(b: PlacedBuilding) -> Dictionary:
	var craft := Buildings.craft_of(b.def_id) if b != null else ""
	if craft == "":
		return {}
	var m := _master_of(b)
	var a := _apprentice_of(b)
	var info := {"craft": craft, "master": [], "apprentice": [], "queued": false, "can_queue": false,
		"stand_in": false}
	if m != null:
		info.master = [_workers.find(m), m.name]
	if a != null and a.seated:
		info.apprentice = [_workers.find(a), a.name, a.taught, _teach_days(craft)]
	info.queued = _apprentice_wanted.has(b) or (a != null and not a.seated)
	info.stand_in = a != null and _stands_in(a)
	info.alone = a != null and _on_their_own(a)
	info.can_queue = a == null and not info.queued and _can_teach(b) \
		and (_learner_for(b, _door(b), true) != null or _workers.any(_crew_may_learn))
	var held := _held_by(b)
	info.held_by = held.name if held != null else ""
	info.place = _place_word(craft)
	return info


## Asks for an apprentice at `b`: the nearest free helper takes the seat
## (an apprentice of the craft without one first) and walks over; with
## nobody free now, the next helper to look for work does. Only where a
## master teaches and the seat is free.
func queue_apprentice(b: PlacedBuilding) -> void:
	if b == null or Buildings.craft_of(b.def_id) == "" or not _can_teach(b) or _apprentice_of(b) != null \
			or _apprentice_wanted.has(b):
		return
	var w := _learner_for(b, _door(b))
	if w != null:
		_make_apprentice(w, b)
	else:
		_apprentice_wanted[b] = true
		population_changed.emit()


## Takes back an apprentice asked for at `b` and not there yet, or sends
## the one there back to helping.
func cancel_apprentice(b: PlacedBuilding) -> void:
	if b == null:
		return
	if _apprentice_wanted.has(b):
		_apprentice_wanted.erase(b)
		population_changed.emit()
		return
	var a := _apprentice_of(b)
	if a == null:
		return
	_drop_task(a)
	a.job = Job.HELPER
	a.craft = ""
	a.rank = ""
	a.taught = 0.0
	a.seat = null
	a.seated = false
	a.idle = false
	a.workplace = null
	a.work = _hall()
	a.spots = PackedVector2Array()
	a.sheets = {}
	if a.state != St.HOME and a.state != St.TO_HOME and not _held_up(a):
		_next_cycle(a)
	population_changed.emit()


## The helpers' names (free villagers: they fell what stands in a site's
## way and fetch its materials), for the HUD's people strip - Folk only
## (a specialist helping out counts with their craft, craft_counts).
func helper_names() -> Array:
	var out := []
	for w in _workers:
		if w.job == Job.HELPER and w.craft == "":
			out.append(w.name)
	return out


## Specialists by craft, for the HUD's people strip: craft id -> {masters,
## apprentices, empty: workplaces of that craft standing without a master,
## names: their names}. Every craft in Buildings.CRAFTS is listed (zeros if
## the village has none).
func craft_counts() -> Dictionary:
	var out := {}
	for craft: String in Buildings.CRAFTS:
		out[craft] = {"masters": 0, "apprentices": 0, "empty": 0, "names": [], "play": in_play(Buildings.CRAFTS[craft].building)}
	for w in _workers:
		if not out.has(w.craft):
			continue
		var c: Dictionary = out[w.craft]
		if w.rank == RANK_APPRENTICE:
			c.apprentices = int(c.apprentices) + 1
		else:
			c.masters = int(c.masters) + 1
		(c.names as Array).append(w.name)
	if village:
		for b in town.buildings():
			var craft := Buildings.craft_of(b.def_id)
			if out.has(craft) and _master_of(b) == null:
				out[craft].empty = int(out[craft].empty) + 1
	return out


## A recruit joins the village: a new villager named `person_name` at map
## position `at` (by the home fire), of `craft` (a Buildings.CRAFTS id, ""
## for Folk) and `rank` (RANK_MASTER / RANK_APPRENTICE). Returns their index
## (worker(index)), -1 if they could not join.
## They take the free bed nearest their work (none left: nights by the
## fire). A master takes an empty building of the craft (else waits by the
## fire: one without a workplace, who unlocks it); an apprentice a free seat
## where a master of the craft teaches (else waits by the fire); Folk take
## an open job of a new building, else help. Out of work hours they walk
## from `at` to bed.
func join(person_name: String, craft: String, rank: String, at: Vector2) -> int:
	if gen == null or village == null or (craft != "" and not CRAFT_JOBS.has(craft)):
		return -1
	if craft != "" and rank != RANK_APPRENTICE:
		rank = RANK_MASTER
	var w: Worker
	var j: Array = _take_open_job() if craft == "" else []
	if craft != "":
		w = _spawn(CRAFT_JOBS[craft], _hall(), PackedVector2Array(), false, null, null, at, craft, rank, person_name)
	elif not j.is_empty():
		w = _spawn(j[0], j[1], j[2], false, j[3], null, at, "", "", person_name)
	else:
		w = _spawn(Job.HELPER, _hall(), PackedVector2Array(), false, null, null, at, "", "", person_name)
	if not _working_hours(w):
		w.sprite.visible = true
		_place(w, at)
		_go(w, St.TO_HOME, w.home)
	return _workers.find(w)


## A child (`old`: an elder) joins: an IDLER, drawn in `sheet` (none: Folk's).
func join_idler(person_name: String, at: Vector2, old := false, sheet: Texture2D = null) -> int:
	if gen == null or village == null:
		return -1
	var w := _spawn(Job.IDLER, _hall(), PackedVector2Array(), false, null, null, at, "", "", person_name)
	w.old = old
	if sheet != null:
		w.sheets = {"": sheet}
	if not _working_hours(w):
		w.sprite.visible = true
		_place(w, at)
		_go(w, St.TO_HOME, w.home)
	population_changed.emit()
	return _workers.find(w)


## Whether villager `index` could be sent elsewhere to learn a craft
## (CraftVillages): "" or why not.
func learn_reason(index: int) -> String:
	var w := worker(index)
	if w == null:
		return "Nobody is selected"
	if w.craft != "":
		return "%s is a %s already" % [w.name, Buildings.craft_name(w.craft).to_lower()]
	if w.job == Job.IDLER or w.job == Job.TRAINEE or w.job == Job.CAPTAIN or w.job == Job.DRIVER or w.cart != null \
			or never_learn.has(w.name):
		return "%s can't leave their work" % w.name if w.job != Job.IDLER else "%s can't go" % w.name
	if _lying(w) or w.resting or w.fleeing or w.aboard or w.trip != null \
			or w.state in [St.DOWN, St.CARRIED, St.FETCH, St.BRING, St.TO_STORY, St.STORY]:
		return "%s can't go now" % w.name
	return ""


## The helper nearest to `at` who could be sent to learn (learn_reason; -1: none).
func free_learner(at: Vector2) -> int:
	var best := -1
	for i in _workers.size():
		var w := _workers[i]
		if w.job == Job.HELPER and learn_reason(i) == "" \
				and (best < 0 or w.pos.distance_squared_to(at) < _workers[best].pos.distance_squared_to(at)):
			best = i
	return best


## Villager `index` leaves their work for someone else and walks to `at`, out of
## every day's round until learned() - an IDLER meanwhile: no job takes them.
func send_to_learn(index: int, at: Vector2, face: Vector2) -> Worker:
	if learn_reason(index) != "":
		return null
	var w := worker(index)
	var place := w.workplace
	var post := [w.job, w.work, w.spots, place]
	_to_helping(w, false)
	w.job = Job.IDLER
	w.workplace = null
	w.work = _hall()
	w.spots = PackedVector2Array()
	w.idle = false
	if place != null and STAFF.has(place.def_id):
		_open_jobs.append(post)
	story_send(index, at, face, false, false)
	population_changed.emit()
	return w


## Back from there: a master of `craft` now, or ("": called home) a helper again.
func learned(w: Worker, craft: String) -> void:
	if not _workers.has(w):
		return
	w.sprite.visible = true
	w.job = CRAFT_JOBS.get(craft, Job.HELPER)
	if craft != "":
		w.craft = craft
		w.rank = RANK_MASTER
		w.taught = _teach_days(craft)
		w.sheets = _craft_sheets(craft)
		_refresh_crafts()
		_claim_houses()
	if w.state in [St.TO_STORY, St.STORY]:
		if _working_hours(w):
			story_release(_workers.find(w))
		else:
			_go(w, St.TO_HOME, w.home)
	population_changed.emit()


## They are a soldier from now on (MercenaryCamps): out of the villagers, their
## bed with them.
func to_arms(w: Worker) -> void:
	_leave(w, false)
	_relocate_homes()


## A child is grown: a helper from now on, as everyone else.
func grow_up(w: Worker) -> void:
	if w.job != Job.IDLER:
		return
	w.job = Job.HELPER
	w.sheets = {}
	w.idle = false
	if w.state in [St.WAIT, St.TO_SOURCE]:
		_next_cycle(w)
	population_changed.emit()


## They leave the village for good or for a while (they go as they are: who
## calls has their figure walk off); a crew place is another's.
func send_off(w: Worker) -> void:
	_drop_load(w)
	_leave(w)


## A free bed in a house of its own (Buildings.is_home, not the clan hall's floor).
func free_huts() -> int:
	return _free_beds.filter(func(b: PlacedBuilding) -> bool: return Buildings.is_home(b.def_id)).size()


## A specialist is one no longer: a helper as everyone else.
func demote(w: Worker) -> void:
	if w.craft == "" or not _workers.has(w):
		return
	_drop_task(w)
	w.job = Job.HELPER
	w.craft = ""
	w.rank = ""
	w.taught = 0.0
	w.seat = null
	w.seated = false
	w.idle = false
	w.workplace = null
	w.work = _hall()
	w.spots = PackedVector2Array()
	w.sheets = {}
	if w.state != St.HOME and w.state != St.TO_HOME and not _held_up(w):
		_next_cycle(w)
	_refresh_crafts()
	population_changed.emit()


## `w`, a helper, goes to learn at the first building of a craft where a
## master teaches (teaching_craft); "" if there is none.
func learn_here(w: Worker) -> String:
	for b in town.buildings():
		if Buildings.craft_of(b.def_id) != "" and _can_teach(b) and _apprentice_of(b) == null:
			_make_apprentice(w, b, false)
			if w.state in [St.WAIT, St.TO_SOURCE]:
				_next_cycle(w)
			population_changed.emit()
			return w.craft
	return ""


## The first craft taught here with its apprentice's seat free ("": none).
func teaching_craft() -> String:
	for b in town.buildings():
		if Buildings.craft_of(b.def_id) != "" and _can_teach(b) and _apprentice_of(b) == null:
			return Buildings.craft_of(b.def_id)
	return ""


## Those two are a couple from now on.
func pair(a: Worker, b: Worker) -> void:
	for w: Worker in [a, b]:
		var before: Worker = _by_uid.get(w.partner)
		if before:
			before.partner = -1
	a.partner = b.uid
	b.partner = a.uid
	_show_heart(a)
	_show_heart(b)


# --- seats and workplaces ---------------------------------------------------

## The full course of a craft (in-game days of work an apprentice learns).
static func _teach_days(craft: String) -> float:
	return float(Buildings.CRAFTS.get(craft, {}).get("teach_days", 3.0))


## What the craft's workplace is called in the stories ("quarry").
static func _place_word(craft: String) -> String:
	if CRAFT_PLACES.has(craft):
		return CRAFT_PLACES[craft]
	var id: String = Buildings.CRAFTS.get(craft, {}).get("building", "")
	return Buildings.building_name(id).to_lower() if id != "" else "workplace"


## Whether `b` stands (built, not a site, nor badly damaged): a workplace to
## work in.
func _standing(b: PlacedBuilding) -> bool:
	return b != null and village != null and is_instance_valid(b.node) and town.owns(b) and not broken.has(b)


## The master in `b`'s seat (null: none).
func _master_of(b: PlacedBuilding) -> Worker:
	if b == null:
		return null
	for w in _workers:
		if w.seat == b and w.rank == RANK_MASTER:
			return w
	return null


## The apprentice in `b`'s seat, there or on their way (null: none).
func _apprentice_of(b: PlacedBuilding) -> Worker:
	if b == null:
		return null
	for w in _workers:
		if w.seat == b and w.rank == RANK_APPRENTICE:
			return w
	return null


## Whether the village has a master of `craft`.
func _has_master(craft: String) -> bool:
	return _workers.any(func(w: Worker) -> bool: return w.craft == craft and w.rank == RANK_MASTER)


## A master of `craft` without a workplace of their own (no seat), null if
## there is none.
func _free_master(craft: String) -> Worker:
	for w in _workers:
		if w.craft == craft and w.rank == RANK_MASTER and w.seat == null:
			return w
	return null


## A master teaches at `b` (it stands and has one, and the last master it
## taught has a workplace of their own): an apprentice may sit there.
func _can_teach(b: PlacedBuilding) -> bool:
	return _standing(b) and _master_of(b) != null and _held_by(b) == null


## The master taught at `b` who has no workplace of their own yet (null:
## none) - until they have, `b` takes no new apprentice: each new master
## needs a workplace before the next is taught (no endless apprentices).
func _held_by(b: PlacedBuilding) -> Worker:
	for w in _workers:
		if w.learned_at == b and w.rank == RANK_MASTER and w.seat == null:
			return w
	return null


## An apprentice standing in: past half their course, in the seat of a
## standing building with no master - they keep it going alone.
func _stands_in(w: Worker) -> bool:
	return w.rank == RANK_APPRENTICE and w.taught >= _teach_days(w.craft) * 0.5 and _on_their_own(w)


## An apprentice with a workplace (a carpenter's may be badly damaged) and
## no master there any more: before halfway they practise on alone
## (_practise, _learn: ALONE_SPEED), after it they stand in.
func _on_their_own(w: Worker) -> bool:
	return w.rank == RANK_APPRENTICE and w.seat != null \
		and (_standing(w.seat) or (w.job == Job.CARPENTER and broken.has(w.seat))) and _master_of(w.seat) == null


## A carpenter who builds: a master, or an apprentice standing in - not one
## whose workshop is switched over to arms (set_bench).
func _builds(w: Worker) -> bool:
	return w.job == Job.CARPENTER and (w.rank != RANK_APPRENTICE or _stands_in(w)) and not _at_bows(w)


## How fast `w` works (share of the usual speed): a master whose apprentice
## sits beside them TEACH_SPEED, an apprentice standing in STAND_IN_SPEED,
## everyone else 1 - times the tools', and CARPENTER_SPEED for carpenters.
func _work_speed(w: Worker) -> float:
	return _skill_speed(w) * (tools.speed() if TOOL_JOBS.has(w.job) else 1.0) \
		* (CARPENTER_SPEED if w.job == Job.CARPENTER else 1.0)


## Teaching, learning and standing in (the part of _work_speed that is not
## the tools').
func _skill_speed(w: Worker) -> float:
	return w.skill * _rank_speed(w)


func _rank_speed(w: Worker) -> float:
	if w.rank == RANK_APPRENTICE:
		return STAND_IN_SPEED if _stands_in(w) else 1.0
	if w.rank == RANK_MASTER and w.seat != null:
		var a := _apprentice_of(w.seat)
		if a != null and a.seated:
			return TEACH_SPEED
	return 1.0


## A specialist with nothing to do and no workplace: waiting by the home
## fire (or on the way there).
func _at_fire(w: Worker) -> bool:
	return w.craft != "" and w.idle and w.workplace == null


## Seats for those without one: every craft building without a master
## (standing ones first, then the sites, oldest first) takes a master of
## its craft without a workplace - one working there beside their teacher
## first; an apprentice without a seat takes a free one where a master
## teaches (one asked for first).
func _assign_seats() -> void:
	if village == null:
		return
	var places: Array[PlacedBuilding] = []
	for b in town.buildings():
		if Buildings.craft_of(b.def_id) != "" and is_instance_valid(b.node):
			places.append(b)
	for b in _craft_sites:
		if is_instance_valid(b.node):
			places.append(b)
	for b in places:
		if _master_of(b) != null:
			continue
		var craft := Buildings.craft_of(b.def_id)
		var best: Worker = null
		for w in _workers:
			if w.craft == craft and w.rank == RANK_MASTER and w.seat == null \
					and (best == null or (w.workplace == b and best.workplace != b)):
				best = w
		if best != null:
			best.seat = b
	for w in _workers:
		if w.rank != RANK_APPRENTICE or w.seat != null:
			continue
		var bench: PlacedBuilding = null
		for b in places:
			if Buildings.craft_of(b.def_id) == w.craft and _can_teach(b) and _apprentice_of(b) == null \
					and (bench == null or _apprentice_wanted.has(b)):
				bench = b
		if bench != null:
			_apprentice_wanted.erase(bench)
			w.seat = bench
			w.seated = false


## Seats may have changed (a building stood, a site was laid out or
## cancelled, someone joined, left or became a master): seats assigned,
## every specialist where their seat puts them (_settle).
func _refresh_crafts() -> void:
	_assign_seats()
	for w in _workers:
		if w.craft != "":
			_settle(w)


## Where specialist `w` works: their seat's building once it stands; a
## master whose own is not built yet (or who has none) keeps to the one of
## the craft they work in now - beside their teacher - while it stands;
## else nowhere (they wait by the home fire, `work` there). Moved and idle:
## off to the new place at once (`restart`).
func _settle(w: Worker, restart := true) -> void:
	var place: PlacedBuilding = null
	if _standing(w.seat):
		place = w.seat
	elif w.rank == RANK_MASTER and _standing(w.workplace) and Buildings.craft_of(w.workplace.def_id) == w.craft:
		place = w.workplace
	var moved := place != w.workplace
	w.workplace = place
	if place == null:
		w.work = _fire_spot(w)
		w.spots = PackedVector2Array()
	elif moved or w.spots.is_empty():
		w.work = _door(place)
		w.spots = _job_spots(w.job, w.work, place)
		_work_spots.append_array(w.spots)
	if moved and restart and w.state in [St.WAIT, St.TO_SOURCE, St.LEARN] and w.carry == "" \
			and w.site == null and not w.boat and not w.bow:
		_next_cycle(w)


## The craft building nearest `from` an apprentice was asked for at that
## still wants one (a master teaching there, the seat free); null if none.
## Asks gone stale are dropped.
func _bench_wanting_apprentice(from: Vector2) -> PlacedBuilding:
	var best: PlacedBuilding = null
	var best_d := INF
	for b: PlacedBuilding in _apprentice_wanted.keys():
		if not _can_teach(b) or _apprentice_of(b) != null:
			_apprentice_wanted.erase(b)
			continue
		var d := from.distance_to(_door(b))
		if d < best_d:
			best = b
			best_d = d
	return best


## Who would take the apprentice's seat at `b`: an apprentice of its craft
## without a seat, else the helper nearest `near` with empty hands
## (`loaded`: also one carrying something, who could come once it is set
## down). Null if nobody.
func _learner_for(b: PlacedBuilding, near: Vector2, loaded := false) -> Worker:
	var craft := Buildings.craft_of(b.def_id)
	for w in _workers:
		if w.craft == craft and w.rank == RANK_APPRENTICE and w.seat == null:
			return w
	var best: Worker = null
	var best_d := INF
	for w in _workers:
		if w.job == Job.HELPER and (loaded or w.carry == "") and not _held_up(w) and not never_learn.has(w.name):
			var d := w.pos.distance_to(near)
			if d < best_d:
				best = w
				best_d = d
	return best


## With no helper left to learn a craft (they take the open places,
## _take_place) one of a workplace's crew does, their hands empty
## (_next_cycle): else the apprentice Chapter I asks for could never come.
func _crew_may_learn(w: Worker) -> bool:
	return w.craft == "" and w.cart == null and _folk_place(w.workplace) and not never_learn.has(w.name) \
		and w.state != St.DOWN and w.state != St.CARRIED


func _any_helper_learns() -> bool:
	return _workers.any(func(w: Worker) -> bool: return w.job == Job.HELPER and not never_learn.has(w.name))


## `w` (a helper, or an apprentice of the craft without a seat) takes the
## apprentice's seat at `b` and walks over to learn (`restart`: at once,
## unless they are home); they put on the craft's hat and the clan's tunic.
func _make_apprentice(w: Worker, b: PlacedBuilding, restart := true) -> void:
	_apprentice_wanted.erase(b)
	var craft := Buildings.craft_of(b.def_id)
	_drop_task(w)
	if w.craft != craft:
		w.taught = 0.0
	w.job = CRAFT_JOBS.get(craft, w.job)
	w.craft = craft
	w.rank = RANK_APPRENTICE
	w.seat = b
	w.seated = false
	w.idle = false
	w.sheets = _craft_sheets(craft)
	_settle(w, false)
	_claim_houses()
	if restart and w.state != St.HOME and w.state != St.TO_HOME and not _held_up(w):
		_next_cycle(w)
	population_changed.emit()


# --- learning ----------------------------------------------------------------

## An apprentice's round (not standing in): with their master while the
## master is out - beside them while they work, going through the same
## motions (LEARN; nothing made), after them when they move off; else
## waiting by the workplace (by the fire, without a seat).
func _learn_cycle(w: Worker) -> void:
	var m := _master_of(w.seat)
	if m == null and _on_their_own(w):
		_practise(w)
		return
	if m == null or not _master_out(m):
		_idle(w)
		return
	if w.job == Job.SMITH:
		_smith_learn(w) # (the bellows and the coals, not at the master's side)
		return
	if w.job == Job.ROPEMAKER and _rope_learn(w, m):
		return
	if m.craft_good not in ["", "task"] and m.state == St.CRAFT:
		# At a craft's steps: up to the yard, then at a place of their own there.
		if w.craft_good == "" and w.pos.distance_to(m.work) > LEARN_REACH:
			_go(w, St.TO_SOURCE, m.work, true)
			return
	elif w.pos.distance_to(m.pos) > LEARN_REACH:
		_go(w, St.TO_SOURCE, _beside_master(w, m), true)
		return
	_learn_here(w, m)


## Their master gone before halfway: practising alone by the workplace (a
## smith: at the bellows and the coals, as before) - nothing made.
func _practise(w: Worker) -> void:
	if w.job == Job.SMITH:
		w.seated = true
		_smith_learn(w)
		return
	var at := _door(w.seat)
	if w.pos.distance_to(at) > PRACTISE_REACH:
		var a := _rng.randf() * TAU
		_go(w, St.TO_SOURCE, _paths.walkable_position(at + Vector2(cos(a), sin(a)) * _rng.randf_range(0.6, 1.4)), true)
		return
	_practise_here(w)


## A bout of it (LEARN), then a breath. Seated from now on, had they never
## reached the master.
func _practise_here(w: Worker) -> void:
	w.seated = true
	w.idle = false
	w.anim = 0.0
	w.beat = -1
	var bout := w.state != St.LEARN
	w.state = St.LEARN if bout else St.WAIT
	w.timer = _rng.randf_range(3.5, 6.0) if bout else _rng.randf_range(1.0, 2.5)
	w.face = Vector2(w.seat.node.position.x, w.seat.node.position.z)
	_turn_to(w, w.face)


## The master is out (not at home, nor on the way there, nor lying down or
## fetching someone).
static func _master_out(m: Worker) -> bool:
	return m.sprite.visible and m.state != St.HOME and m.state != St.TO_HOME and not _held_up(m)


## Beside the master: working along while they work (LEARN), else waiting a
## moment, turned to them. From the first time on they are seated.
func _learn_here(w: Worker, m: Worker) -> void:
	w.seated = true
	w.idle = false
	w.anim = 0.0
	w.beat = -1
	if _master_busy(m):
		w.state = St.LEARN
		w.timer = _rng.randf_range(2.5, 4.5)
		w.face = m.face
		if m.craft_good not in ["", "task"] and m.state == St.CRAFT:
			_craft_tick(w, m.craft_good, 0.0, 0.0, true)
	else:
		w.state = St.WAIT
		w.timer = _rng.randf_range(0.6, 1.4)
		w.face = m.pos
	_turn_to(w, w.face)


## The master is at the work itself (stone, a unit hammered in, a boat).
static func _master_busy(m: Worker) -> bool:
	return m.state == St.GATHER or m.state == St.CRAFT or (m.state == St.PUT and m.hammer > 0.0)


## A spot LEARN_SIDE beside the master, on whichever side (as the camera
## sees it) is nearer `w`.
func _beside_master(w: Worker, m: Worker) -> Vector2:
	var s := _screen_side() * LEARN_SIDE
	var a := m.pos + s
	var b := m.pos - s
	return _paths.walkable_position(a if a.distance_to(w.pos) <= b.distance_to(w.pos) else b)


## Frame (of the put-down row) of hammering on and on, crouched; each
## strike lands as the swing reaches the bottom (`hammered`). Slower for a
## master teaching, one standing in.
func _hammer_frame(w: Worker, delta: float) -> int:
	var strike := HAMMER_STRIKE / maxf(_work_speed(w), 0.1)
	w.anim += delta
	var k := mini(int(fmod(w.anim, strike) / strike * HAMMER_FRAMES.size()), HAMMER_FRAMES.size() - 1)
	if k != w.beat:
		if k == HAMMER_FRAMES.size() - 1:
			var d := w.face - w.pos
			hammered.emit(w.pos + (d.normalized() * 0.3 if d.length() > 0.01 else Vector2.ZERO))
		w.beat = k
	return HAMMER_FRAMES[k]


## An apprentice out at work learns (`days` in-game days passed; a full
## day's work hours count one day): beside their master, or standing in -
## and, their master gone before halfway, alone at ALONE_SPEED (else the
## craft would be lost with its only master, for a carpenter all building).
## The craft's whole course (teach_days) makes them a master.
func _learn(w: Worker, days: float) -> void:
	if w.rank != RANK_APPRENTICE or w.seat == null or not w.seated or days <= 0.0:
		return
	if not _working_hours(w) or w.state == St.HOME or w.state == St.TO_HOME or _held_up(w):
		return
	var alone := _master_of(w.seat) == null
	if alone and not _on_their_own(w):
		return
	w.taught += days / (WORK_END - WORK_START) * (ALONE_SPEED if alone and not _stands_in(w) else 1.0)
	if w.taught >= _teach_days(w.craft):
		_master_up(w)


## An apprentice is taught: a master now (dressed as one already). Their seat
## is free again - though the bench takes no new apprentice until they have
## a workplace of their own (_held_by); they keep working where they learned
## (beside their teacher, or alone if there is none: they take the master's
## seat) and, having no workplace of their own, may have one ordered
## (can_unlock).
func _master_up(w: Worker) -> void:
	w.rank = RANK_MASTER
	w.taught = _teach_days(w.craft)
	w.learned_at = w.seat
	w.seat = null
	w.seated = false
	w.sheets = _craft_sheets(w.craft)
	w.news = "A master %s now - ready for a %s of their own." % [Buildings.craft_name(w.craft).to_lower(), _place_word(w.craft)]
	w.news_t = NEWS_TIME
	_refresh_crafts()
	population_changed.emit()


# --- idling ------------------------------------------------------------------

## Nothing to do: a while by their workplace (a spot near its door), or -
## without one - by the home fire, each at their own place among the
## benches (_fire_spot).
func _idle(w: Worker) -> void:
	w.site = null
	w.idle = true
	w.smith = false
	w.burner = false
	w.roper = false
	w.heals = false
	w.treats = null
	w.yard = ""
	_burn_let_go(w)
	if w.workplace != null:
		var a := _rng.randf() * TAU
		_go(w, St.TO_SOURCE, _paths.walkable_position(w.work + Vector2(cos(a), sin(a)) * _rng.randf_range(0.6, 1.6)))
		return
	var spot := _fire_spot(w)
	if w.pos.distance_to(spot) < 0.4:
		_wait_idle(w)
	else:
		_go(w, St.TO_SOURCE, spot, true)


## The menders (the user, 2026-12-22: "let normal villagers do the
## repairs!"): a helper - or the carpenter with nothing new to build - takes
## up a mend (Construction.mend_sites: the one put first, the badly damaged,
## then the light ones and the palisade's breaches), at most MENDERS at one,
## and stays till it is whole (the user, 2026-12-21: "Mend in one go"): a
## tree in its way felled, the units of its material fetched and laid down -
## worked in once all are there (the user, 2026-12-27: "Wait for all of it";
## Construction.Site.ready) - a breach's stakes put back along its stretch,
## each as its wood comes (_wall_arrive).
## They let go once it is whole or the rest of it is in others' hands, after
## MEND_PATIENCE by it with none of its material to be had, or for the mend
## put first (Mend first) while it has room. While new sites wait for units
## in stock, no more than half the helpers (at least one) take one up. Each
## takes one up as their own round ends - not all at once. True: at it.
const MENDERS := 2
## Each helper takes up a new mend once it has waited their own while, up
## to this long (s; from their shift): not all in one moment.
const MEND_STAGGER := 10.0
const MEND_LOOK := 2.0
const MEND_PATIENCE := 20.0
## Out of its material, they wait by it only if this near (m); farther (from
## home, say) they let go at once.
const MEND_NEAR := 8.0


func _mend_cycle(w: Worker) -> bool:
	if construction == null or _at_bows(w):
		_leave_mend(w)
		return false
	var s := w.mend
	if s != null and (not construction.alive(s) or not s.mending() or w.mend_wait > MEND_PATIENCE
			or (s.todo.is_empty() and s.piles.is_empty() and s.fell.is_empty())):
		_leave_mend(w)
		s = null
	var first := construction.first_mend()
	if first != null and s != first and _menders(first) < MENDERS and construction.mend_work(first, economy):
		_leave_mend(w)
		s = first
	if s == null:
		s = _pick_mend(w)
		if s == null:
			return false
	w.mend = s
	w.about = _site_title(s)
	var job := construction.take_build(w.pos, s)
	if not job.is_empty():
		w.mend_wait = 0.0
		w.site = s
		w.pile = job[1]
		_go(w, St.TO_DROP, _paths.walkable_position(w.pile.stand), true)
		return true
	var task := construction.take_task(economy, w.pos, true, s)
	if not task.is_empty():
		w.mend_wait = 0.0
		w.helping = w.job == Job.CARPENTER # (fetching as the helpers do)
		_start_task(w, task)
		return true
	if w.pos.distance_to(_site_center(s)) > MEND_NEAR:
		_leave_mend(w)
		return false
	w.site = s # (not idle: no other work calls them off)
	w.res = ""
	w.state = St.WAIT
	w.timer = MEND_LOOK
	w.mend_wait += MEND_LOOK
	return true


## New building under way, for a carpenter to see to before mending: a
## unit lying at a new site or being brought to one, a tree to fell or a
## unit in stock for one (a fire's wood counts: carrying for it).
func _builds_new() -> bool:
	if construction == null:
		return false
	if construction.has_build() or construction.has_task(economy):
		return true
	for o in _workers:
		if _carries(o) and o.site != null and o.res != "" and not o.haul and not o.site.mending() and not o.site.kept:
			return true
	return false


## The next mend for `w` to take up (null: none, or enough helpers at it
## while new sites wait for units: _mend_cycle).
func _pick_mend(w: Worker) -> Construction.Site:
	if w.job == Job.HELPER and construction.has_task(economy):
		var helpers := 0
		var mending := 0
		for o in _workers:
			if o.job == Job.HELPER:
				helpers += 1
				if o.mend != null and o != w:
					mending += 1
		if mending >= maxi(1, floori(helpers * 0.5)):
			return null
	var stagger := (w.shift + 0.012) / 0.024 * MEND_STAGGER
	for s in construction.mend_sites():
		if _menders(s) < MENDERS and construction.mend_work(s, economy) and construction.waited(s) >= stagger:
			return s
	return null


## How many stay at mend `s` (helpers and carpenters).
func _menders(s: Construction.Site) -> int:
	var n := 0
	for o in _workers:
		if o.mend == s and (o.job == Job.HELPER or o.job == Job.CARPENTER):
			n += 1
	return n


func _leave_mend(w: Worker) -> void:
	w.mend = null
	w.mend_wait = 0.0


## Where they wait: a few seconds (by the fire now and then crouching down
## or standing up), then they look for work again.
func _wait_idle(w: Worker) -> void:
	w.state = St.WAIT
	w.timer = _rng.randf_range(3.0, 6.0)
	if w.workplace == null and _rng.randf() < 0.35:
		w.crouch = not w.crouch


# --- dev console ---------------------------------------------------------------

## The dev console's commands (DevConsole; they go with us):
## craftsman, apprentice, learn, lose, crafts, down.
func _add_dev_commands() -> void:
	var con := get_node_or_null("/root/Console")
	if con == null or not con.has_method("add_command"):
		return
	var crafts := func(i: int, _args: PackedStringArray) -> PackedStringArray:
		return PackedStringArray(Buildings.CRAFTS.keys()) if i == 0 else PackedStringArray()
	con.add_command("craftsman", _cmd_craftsman,
		"A specialist joins at the home fire: a master of the craft (apprentice: an apprentice).",
		"craftsman <craft> [apprentice]", func(i: int, args: PackedStringArray) -> PackedStringArray:
			return PackedStringArray(["apprentice", "master"]) if i == 1 else crafts.call(i, args), self)
	con.add_command("apprentice", _cmd_apprentice,
		"Asks for an apprentice at the first building of the craft where a master teaches.",
		"apprentice <craft>", crafts, self)
	con.add_command("learn", _cmd_learn, "Every apprentice learns this many days at once (default 1).",
		"learn [days]", Callable(), self)
	con.add_command("lose", _cmd_lose, "The villager of that name dies (a lost master: stand-ins).",
		"lose <name>", func(i: int, _args: PackedStringArray) -> PackedStringArray:
			return PackedStringArray(_workers.map(func(w: Worker) -> String: return w.name)) if i == 0 \
				else PackedStringArray(), self)
	con.add_command("tools", _cmd_tools,
		"The village's tools and their wear; with a number, sets the stock to it (0: none, work slows).",
		"tools [count]", Callable(), self)
	con.add_command("crafts", _cmd_crafts, "Lists the specialists by craft and every craft building's seats.",
		"crafts", Callable(), self)
	con.add_command("down", _cmd_down,
		"The villager of that name falls (none named: the first one out): down until dawn unless carried home.",
		"down [name]", func(i: int, _args: PackedStringArray) -> PackedStringArray:
			return PackedStringArray(_workers.map(func(w: Worker) -> String: return w.name)) if i == 0 \
				else PackedStringArray(), self)


func _cmd_craftsman(args: PackedStringArray) -> String:
	if args.is_empty() or not CRAFT_JOBS.has(args[0]):
		return "Which craft? One of: " + ", ".join(PackedStringArray(CRAFT_JOBS.keys()))
	var rank := RANK_APPRENTICE if args.size() > 1 and args[1].begins_with("a") else RANK_MASTER
	var spot := _paths.walkable_position(town.fire_pos + Vector2(0.6, 0.6)) if village else Vector2.ZERO
	var i := join("", args[0], rank, spot)
	var w := worker(i)
	return "%s joins: %s." % [w.name, _job_line(w)] if w else "Nobody could join."


func _cmd_apprentice(args: PackedStringArray) -> String:
	if args.is_empty() or not CRAFT_JOBS.has(args[0]):
		return "Which craft? One of: " + ", ".join(PackedStringArray(CRAFT_JOBS.keys()))
	for b in town.buildings():
		if Buildings.craft_of(b.def_id) == args[0] and _can_teach(b) and _apprentice_of(b) == null:
			queue_apprentice(b)
			return "Asked for an apprentice at the %s: %s" % [b.display_name(), seat_info(b)]
	return "No %s with a master and a free seat." % _place_word(args[0])


func _cmd_learn(args: PackedStringArray) -> String:
	var days := float(args[0]) if not args.is_empty() else 1.0
	var out := PackedStringArray()
	for w in _workers.duplicate():
		if w.rank == RANK_APPRENTICE:
			w.taught += days
			if w.taught >= _teach_days(w.craft):
				_master_up(w)
			out.append("%s: %s" % [w.name, _job_line(w)])
	return "No apprentices." if out.is_empty() else "; ".join(out)


func _cmd_lose(args: PackedStringArray) -> String:
	for w in _workers:
		if not args.is_empty() and w.name.to_lower() == args[0].to_lower():
			_die(w)
			return "%s is gone." % w.name
	return "Nobody of that name."


## Dev: `down [name]` - that villager (none named: the first one out and
## about) falls where they are.
func _cmd_down(args: PackedStringArray) -> String:
	for w in _workers:
		if (args.is_empty() and _about(w)) or (not args.is_empty() and w.name.to_lower() == args[0].to_lower()):
			if w.state == St.DOWN or w.state == St.CARRIED:
				return "%s is down already." % w.name
			_fall(w)
			return "%s falls at %s: down until dawn (%.2f days) unless carried home." % [w.name, w.pos.round(), w.dawn_in]
	return "Nobody of that name out." if not args.is_empty() else "Nobody out."


func _cmd_crafts(_args: PackedStringArray) -> String:
	var out := PackedStringArray()
	var counts := craft_counts()
	for craft: String in counts:
		var c: Dictionary = counts[craft]
		out.append("%s: %d masters, %d apprentices, %d empty %s; %s" % [craft, c.masters, c.apprentices, c.empty,
			_place_word(craft), ", ".join(PackedStringArray(c.names))])
	for b in town.buildings() + _craft_sites:
		if Buildings.craft_of(b.def_id) != "":
			out.append("%s%s: %s" % [b.display_name(), "" if _standing(b) else " (site)", seat_info(b)])
	for w in _workers:
		if w.craft != "":
			out.append("%s - %s - %s" % [w.name, _job_line(w), _story(w, 0)])
	return "\n".join(out)
