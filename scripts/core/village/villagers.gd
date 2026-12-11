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
##   farmer      field cells             -> grain -> clan hall    +2 food
##   gatherer    mushrooms in the woods  -> food  -> clan hall    +1 food
##   fisher      water's edge near hut   -> fish  -> clan hall    +2 food
##   reedcutter  water's edge near camp  -> reed  -> reedcamp     +2 reed
##   digger      the dig pit             -> mud   -> clan hall    +1 mud
## At the source each job has its own work animation (WORK: a tool drawn
## into the NPC frames - axe, hoe, rod, sickle, spade - or picking by hand),
## turned toward what they work at: the woodcutter chops at a real tree
## (Vegetation.find, claimed so two don't share one) until it falls away
## from them (TIMBER: watching it come down), chops the lying trunk into
## logs and carries those off one by one (PICK: bending down for one) -
## trees builders felled come first, the gatherer picks a mushroom (it grows back later),
## fisher and reedcutter face the water - the fisher's line runs to a float
## on it - and the digger faces into the pit. Each strike throws a few bits
## (chips, clods, reed, a splash).
##   carpenter   wood at the camp (-2 wood) -> wood -> workshop, works,
##               then planks -> clan hall                         +1 planks
## Building materials (Buildings.STORED: wood, reed, mud, planks ...) go to
## the nearest storage with room instead (Storage); without one they are
## set down loose where they would have gone (the camp, the clan hall) - the
## starting stock lies loose in front of the hall. The carpenter fetches wood
## wherever there is some.
##   water       well                    -> water -> clan hall    +1 water
## (Carpenter and water carrier only work if their workshop / well exists;
## no building has those yet.)
##   recruit     spearmen queued at a training camp: a free villager
##               fetches wood for a spear (SPEAR_COST), drills at one of
##               the camp's straw dummies (TRAIN_TIME) and joins the
##               spearmen guarding the camp (trained), keeping their bed
##
## Carried goods are the resource icons (sprites/icons/icon_<res>.png),
## stamped into copies of the NPC sprite sheet (pixel exact, carried on the
## head in each walk frame, on a widened canvas so they fit). They walk A* paths
## (WalkPaths) around buildings and water, preferring roads, and carry a
## torch from dusk to
## morning (a flame + light at the stick's tip, and a lit circle in the
## night darkening, see torch_points).

## A hit that took health, including a lethal hit.
signal damaged(pos: Vector2)

signal chop(pos: Vector2)
signal delivered(resource: String, amount: int, pos: Vector2)
## Villager count or beds changed (newcomer, new house).
signal population_changed
## The selected villager changed (index into the villagers, -1 = none).
signal selected_changed(index: int)
## A builder's hammer strike lands, at map position `at` (where the load lies).
signal hammered(at: Vector2)
## A recruit finished training at `camp` and left the villagers at `pos`, to
## be a spearman named `person` (Spearmen.enlist) - still sleeping in
## `bed` (null: they had none), which house_guard gives him.
signal trained(person: String, pos: Vector2, camp: PlacedBuilding, bed: PlacedBuilding)

## Rows of FRAMES frames: 0 walk, 1 put down (bending down to set a load on
## the ground; played forward with the load, back without it to stand up).
const SHEET := "res://sprites/characters/npc_spritesheet.png"
const SILHOUETTE := preload("res://shaders/villager_silhouette.gdshader")
const VILLAGER_MASK := preload("res://shaders/villager_mask.gdshader")
const SPRITE_LIT := preload("res://shaders/sprite_lit.gdshader")
const ICON := "res://sprites/icons/icon_%s.png"
const FRAMES := 4
const ROW_PUT := 1
## Frame size in the source sheet.
const SRC_W := 10
const SRC_H := 10
## Frame width / extra top rows of the built sheets (room for the icons and
## the tools held out while working).
const FRAME_W := 20
const PAD_TOP := 9
## Resources workers carry (icon names).
const CARRIED := ["wood", "grain", "water", "planks", "food", "reed", "mud", "stone", "turf", "fish", "mushrooms"]
## Carried goods drawn with another resource's icon (or an image path): food
## as a loaf (icon_food shows all of bread, fish and mushrooms), mushrooms as
## the one that grows in the woods.
const CARRY_ICON := {"reed": "grain", "food": "bread", "mushrooms": Vegetation.MUSHROOM_TEXTURE}

## BUILDER: a free villager (a bed but no job). Builders first fell the
## trees standing where a site goes (FELL), then fetch its building material
## from the nearest storage or loose pile on their way and work it into
## construction; with nothing to build they carry loose goods into storages
## with room (hauling, Storage.take_haul), else idle by the hall. A
## finished production building takes its crew from the builders.
## TRAINEE: a builder who took up a spearman queued at a training camp.
enum Job { WOODCUTTER, FARMER, CARPENTER, WATER, GATHERER, FISHER, REEDCUTTER, DIGGER, BUILDER, TRAINEE }
## PUT: arrived with a load, bending down to set it on the ground (handed in
## at the bottom), then standing up again.
## FELL: a builder chopping down a tree that stands where a site goes.
## TIMBER: the tree they felled is coming down; they watch, axe lowered.
## PICK: a woodcutter bending down for a log, coming up with it.
enum St { HOME, TO_SOURCE, GATHER, TO_WORKSHOP, CRAFT, TO_DROP, WAIT, TO_HOME, PUT, FELL, TIMBER, PICK }
## A woodcutter's phase of the tree they work (Timber): felling it,
## cutting it into logs, carrying the logs off.
enum Step { FELL, CUT, CARRY }
## Seconds of the put-down: bending down, crouched (the load is handed in
## halfway), standing up again.
const PUT_DOWN := 0.45
const PUT_HOLD := 0.3
const PUT_UP := 0.35
## Builders then work the load in: the lower part of the put-down row played
## over a few times, a lift and a strike each (frames of ROW_PUT).
const HAMMER_STRIKES := 3
const HAMMER_STRIKE := 0.36
const HAMMER_FRAMES := [2, 1, 2, 3]
## Felling: seconds of chopping per tree, seconds between strikes, and how
## far from the trunk the builder stands (on the site's side - the tree
## falls away from it).
const FELL_TIME := 3.2
const FELL_REACH := 0.75
## Seconds the feller watches the tree come down (InstanceFader: it tips
## over and lies there).
const TIMBER_TIME := 1.5
## Woodcutters: seconds chopping a felled tree into logs, how far from a log
## they bend down for it, and how far from the camp (cell sizes) they go for
## a felled tree (farther than for a standing one - builders fell them).
const CUT_TIME := 4.5
const PICK_REACH := 0.35
const TIMBER_REACH := 2.5
## How far from a mushroom the gatherer crouches.
const MUSHROOM_REACH := 0.3

## Work animations: one 4-frame row per kind after the source rows, built
## from NPC body frames with the tool drawn at the hand (facing right). Per
## frame: [source row, source frame, hand (x, y in the source frame), tool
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
}
const WORK_KINDS := ["axe", "hoe", "pick", "rod", "sickle", "spade", "spear"]
## Seconds per frame of each kind and the frame its strike lands on ("rod"
## is played by the bite instead, see _work_frame).
const WORK_TIMES := {
	"axe": [[0.3, 0.07, 0.24, 0.16], 2], "hoe": [[0.26, 0.1, 0.26, 0.18], 2],
	"pick": [[0.3, 0.32, 0.26, 0.3], 2], "rod": [[0.55, 0.55, 0.3, 0.5], 2],
	"sickle": [[0.24, 0.12, 0.18, 0.16], 1], "spade": [[0.3, 0.26, 0.22, 0.24], 2],
	"spear": [[0.32, 0.22, 0.2, 0.22], 2],
}
const JOB_WORK := {
	Job.WOODCUTTER: "axe", Job.FARMER: "hoe", Job.GATHERER: "pick", Job.FISHER: "rod",
	Job.REEDCUTTER: "sickle", Job.DIGGER: "spade", Job.BUILDER: "axe", Job.TRAINEE: "spear",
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
const BIT_SPLASH := Color(0.82, 0.9, 0.96)

## Building id -> [job, workers]: a crew per placed building (huts: none).
const STAFF := {
	"woodcamp": [Job.WOODCUTTER, 2], "farm": [Job.FARMER, 2],
	"gatherers": [Job.GATHERER, 2], "fishers": [Job.FISHER, 2],
	"reedcamp": [Job.REEDCUTTER, 2], "digpit": [Job.DIGGER, 2],
	"carpenter": [Job.CARPENTER, 1], "well": [Job.WATER, 1],
}
## Gathering jobs: [carried icon, resource, amount, delivered to] - "camp" is
## the worker's own building, "hall" the clan hall - and seconds at the source.
const YIELD := {
	Job.WOODCUTTER: ["wood", "wood", 2, "camp", 5.5],
	Job.FARMER: ["grain", "food", 2, "hall", 5.0],
	Job.GATHERER: ["mushrooms", "food", 1, "hall", 6.0],
	Job.FISHER: ["fish", "food", 2, "hall", 7.0],
	Job.REEDCUTTER: ["reed", "reed", 2, "camp", 5.0],
	Job.DIGGER: ["mud", "mud", 1, "hall", 5.0],
	Job.WATER: ["water", "water", 1, "hall", 3.0],
}
## Housing: only huts and the clan hall provide beds; workplaces house nobody.
const BEDS := {"hut": 6, "clan_hall": 8}
## Boats (built by fishers at their hut, queued in its panel): what one
## takes, fetched unit by unit from the stock, and the hammering at the hut.
const BOAT_COST := {"wood": 3, "reed": 2}
const BOAT_CRAFT := 12.0
## Spearmen (trained at a training camp, queued in its panel): the wood for
## a recruit's spear (fetched in one trip), seconds of drilling at a dummy,
## and how many recruits drill at one camp at a time. Recruits stand this
## far beside their dummy (model units, outside of it).
const SPEAR_COST := {"wood": 2}
const TRAIN_TIME := 30.0
const TRAINEES := 2
const DRILL_REACH := 0.2
## Upkeep per person (villager or spearman) and in-game day: food, eaten
## all day long; wood for the torches, burnt at this rate while they burn
## (night > TORCH_ON) - over a day that is TORCH_WOOD_PER_DAY x the share of
## the day they burn (_upkeep).
const FOOD_PER_DAY := 1.0
const TORCH_WOOD_PER_DAY := 1.0
const UPKEEP_USES := {"food": "Meals", "wood": "Torches"}
const STARTING_VILLAGERS := 4
## Work hours (time of day): out in the morning, home at dusk.
const WORK_START := 0.27
const WORK_END := 0.74
## Newcomers, drawn by the free beds: each free bed adds this much to the
## daily rate (4 free beds: one newcomer a day); they come during work hours,
## out of a couple's house (or their new home while there is no couple).
const ARRIVALS_PER_BED := 0.25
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

@export var speed: float = 1.3
## Set every frame from the day / night cycle.
var time_of_day := 0.4
## Firelight / night amount (0..1): torches burn above TORCH_ON.
var night := 0.0
const TORCH_ON := 0.25
const TORCH_RADIUS := 4.5
## Health: monster stings take it (hurt), it comes back slowly - faster while
## resting at home; at 0 the villager dies. A bar over the head shows it
## while they are hurt.
const MAX_HEALTH := 10.0
const REGEN := 0.02
const REGEN_HOME := 0.25
## Health bar art: inner width (one pixel per step) and height with the rim.
const BAR_W := 10
const BAR_H := 4

var gen: LandGenerator
var village: Village
var economy: Economy
## Construction sites the builders work on (set by Land).
var construction: Construction
## Where the building materials are (storages, loose piles; set by Main).
var storage: Storage
## Work targets (set by Main): Callable(kind "tree" / "mushroom", center,
## radius) -> Array of map positions (Land.find_props), Callable(tree,
## from) felling a tree away from `from` (Land.fell_tree_at) and
## Callable(pos) picking the mushroom there (Land.pick_mushroom_at).
var prop_finder: Callable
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
## Boat orders per fishers hut: PlacedBuilding -> {queued, built, need
## (units still to fetch, not yet taken by anyone), got (resource -> units
## at the hut), delivered}.
var boat_orders: Dictionary = {}
## Spearmen queued per training camp: PlacedBuilding -> {queued, trained}.
var train_orders: Dictionary = {}
## Beds nobody sleeps in yet (door positions).
var _free_beds: Array = []
## Spearmen live in the village too (house_guard): Spearmen.Spearman ->
## his bed (null: none was free). They count toward the population and its
## limit, the beds - though they stand guard rather than sleep in them.
var _guard_beds: Dictionary = {}
## Jobs of new buildings nobody took yet ([job, door, spots] per worker):
## newcomers fill them before becoming builders.
var _open_jobs: Array = []
## In-game days counted toward the next newcomer.
var _arrival := 0.0
var _sheets: Dictionary = {} # carried item ("" = none) -> Texture2D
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
var _overlay: VegetationMasks
var _bounds := Rect2()
## Torch stick tip per walk frame (texel in the frame, unflipped).
var _tips: Array[Vector2i] = []
## First work row in the built sheets (WORK_KINDS follow in order), and the
## fishing rod's tip per frame of its row (texel in the frame, unflipped).
var _work_row0 := -1
var _rod_tips: Array[Vector2i] = []


class Worker:
	var sprite: Sprite3D
	var job: int
	var home := Vector2.ZERO
	var work := Vector2.ZERO
	## The building they work for (null: builders, based at the clan hall)
	## and the one they sleep in (null: no bed left, they sleep at work).
	## Kept as references - door positions shift while a model bounces.
	var workplace: PlacedBuilding
	var house: PlacedBuilding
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
	## Builders: the site and the unit they are fetching / working in.
	var site: Construction.Site
	var res := ""
	var anim := 0.0
	## Personal offset on the work hours, so they don't all move at once.
	var shift := 0.0
	## Their name, and (builders) the building they are working on, kept
	## for describing them after the load is in.
	var name := ""
	var about := ""
	## Where the worker faces while putting down / hammering (map position).
	var face := Vector2.ZERO
	## Builders: where they fetch their unit (a storage or a loose pile,
	## Storage.source) / the tree they fell. Producers: the storage they
	## bring their load to (null: set down loose at their usual place).
	var from: Variant = null
	var tree := Vector2.INF
	var into: PlacedBuilding
	## Hauling (jobless villagers): carrying `haul_n` units of `res` from a
	## loose pile (`from`) into storage `into`.
	var haul := false
	var haul_n := 0
	## Woodcutters / gatherers: the tree / mushroom they work at (claimed).
	var prop := Vector2.INF
	## Woodcutters: the felled tree they work on (claimed by its stump, as
	## `prop`), their phase of it, and the log they went to pick up.
	var felled: Timber.Felled
	var step: int = Step.FELL
	var log_at := Vector2.INF
	## The work animation's last frame (a strike lands as its frame begins).
	var beat := -1
	## Fishers: building a boat for their hut (boat_orders) instead of fishing.
	var boat := false
	## Recruits: the spear's wood is at the camp (fetched and handed in), the
	## drilling left from an earlier day (-1: none), the dummy they drill at
	## (index into the camp mesh's "dummies", -1: none yet).
	var paid := false
	var drill_left := -1.0
	var dummy := -1
	## Fishers: where the float lies (map position), the float and the line.
	var water := Vector2.INF
	var bobber: Sprite3D
	var line: MeshInstance3D
	var health := MAX_HEALTH
	var bar: Sprite3D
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


func _ready() -> void:
	# Hearts go where the camera is as the frame is drawn (it moves late).
	RenderingServer.frame_pre_draw.connect(_place_hearts)


func build(p_gen: LandGenerator, p_village: Village, p_economy: Economy, overlay: VegetationMasks) -> void:
	gen = p_gen
	village = p_village
	economy = p_economy
	_overlay = overlay
	for c in get_children():
		c.queue_free()
	for w in _workers:
		if w.heart:
			w.heart.queue_free() # (on heart_layer)
	_workers.clear()
	boat_orders.clear()
	train_orders.clear()
	_doors.clear()
	_open_jobs.clear()
	_claims.clear()
	_marker = null # freed with the other children
	if _selected >= 0:
		_selected = -1
		selected_changed.emit(-1)
	_arrival = 0.0
	_by_uid.clear()
	_together.clear()
	_meet_t = 0.0
	_last_tod = -1.0
	_food_due = 0.0
	_wood_due = 0.0
	_guard_beds.clear() # (the spearmen are rebuilt after us)
	_rng.seed = gen.settings.world_seed + 99
	if _sheets.is_empty():
		_make_sheets()
	for b in village.buildings:
		if not _doors.has(b.def_id):
			_doors[b.def_id] = _door(b)
	_fields = _spots_in(village.field_ids, 24)
	# One crew per staffed building, gathering around that building.
	var crews: Array = [] # [job, workers, door, spots, building]
	_work_spots = PackedVector2Array()
	for b in village.buildings:
		if not STAFF.has(b.def_id):
			continue
		var job: int = STAFF[b.def_id][0]
		var door := _door(b)
		var spots := _job_spots(job, door, b)
		crews.append([job, int(STAFF[b.def_id][1]), door, spots, b])
		_work_spots.append_array(spots)
	_build_paths()
	_free_beds = _beds()
	for crew: Array in crews:
		for i in int(crew[1]):
			if _workers.size() < STARTING_VILLAGERS and not _free_beds.is_empty():
				_spawn(crew[0], crew[2], crew[3], false, crew[4])
			else:
				_open_jobs.append([crew[0], crew[2], crew[3], crew[4]])
	# Start with a fixed population; newcomers fill the remaining beds over time.
	while _workers.size() < STARTING_VILLAGERS and not _free_beds.is_empty():
		_spawn(Job.BUILDER, _hall(), PackedVector2Array())


## A new villager with a job, a workplace and the nearest free bed (or the
## workplace if no bed is left). `at_home`: a newcomer, who steps out of
## their new home instead of starting at work - or out of `born_at` (a
## couple's house; their bed then the free one nearest to it). `place`: the
## building they work for (null for builders). `appear_at`: where they
## start instead, if it is work time (the dev console's spawn).
func _spawn(job: int, work: Vector2, spots: PackedVector2Array, at_home := false, place: PlacedBuilding = null,
		born_at: PlacedBuilding = null, appear_at := Vector2.INF) -> Worker:
	var w := Worker.new()
	w.job = job
	w.work = work
	w.spots = spots
	w.workplace = place
	w.uid = _next_uid
	_next_uid += 1
	_by_uid[w.uid] = w
	w.house = _take_bed(_free_beds, _door(born_at) if born_at else w.work)
	w.home = _door(w.house) if w.house else w.work
	w.shift = _rng.randf_range(-0.012, 0.012)
	w.name = _new_name()
	w.sprite = _sprite()
	add_child(w.sprite)
	w.bar = health_bar()
	add_child(w.bar)
	_add_torch(w)
	_workers.append(w)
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
		w.sprite.visible = false
	population_changed.emit()
	return w


## Dev (the console's `npc villager`): a newcomer builder at `at` - or, out
## of work hours, at home in bed at once.
func dev_spawn(at: Vector2) -> void:
	_spawn(Job.BUILDER, _hall(), PackedVector2Array(), false, null, null, at)


## Newcomers move in over time, the faster the more beds are free (`days`:
## in-game days since the last frame; ARRIVALS_PER_BED): each takes an open
## job of a new building first, else becomes a builder. They step out of a
## couple's house (_birthplace). One due at night comes in the morning.
func _arrivals(days: float) -> void:
	if _free_beds.is_empty():
		return
	_arrival += days * _free_beds.size() * ARRIVALS_PER_BED
	if _arrival < 1.0 or time_of_day < WORK_START or time_of_day > WORK_END:
		return
	_arrival = 0.0
	var born_at := _birthplace()
	if _open_jobs.is_empty():
		_spawn(Job.BUILDER, _hall(), PackedVector2Array(), true, null, born_at)
	else:
		var j: Array = _open_jobs.pop_front()
		_spawn(j[0], j[1], j[2], true, j[3], born_at)


func _hall() -> Vector2:
	return _doors.get("clan_hall", village.fire_pos)


## Where a load of `res` is handed in: building materials at the nearest
## storage with room (remembered in w.into), else - like everything else -
## at `fallback` (where building materials then lie loose).
func _drop_point(w: Worker, res: String, fallback: Vector2) -> Vector2:
	w.into = null
	if Buildings.STORED.has(res) and storage:
		var b := storage.storage_with_room(w.pos, res)
		if b:
			w.into = b
			return Storage.door(b)
	return fallback


## A builder heads for the nearest place holding their unit on the way to
## the site (a storage or a loose pile; other goods: the clan hall). False
## if no place has one.
func _fetch(w: Worker) -> bool:
	if not Buildings.STORED.has(w.res) or storage == null:
		w.from = null
		_go(w, St.TO_SOURCE, _hall())
		return true
	var src := storage.source(w.res, w.pos, _site_center(w.site))
	if src.is_empty():
		return false
	w.from = src[1]
	_go(w, St.TO_SOURCE, src[0])
	return true


## Takes the builder's unit where they stand (see _fetch).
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
## crew from the free villagers (as many as there are; newcomers fill the
## rest), a house adds beds that newcomers move into over time (_arrivals).
func add_building(b: PlacedBuilding) -> void:
	if not _doors.has(b.def_id):
		_doors[b.def_id] = _door(b)
	if STAFF.has(b.def_id):
		var job: int = STAFF[b.def_id][0]
		var door := _door(b)
		var spots := _job_spots(job, door, b)
		_work_spots.append_array(spots)
		var need := int(STAFF[b.def_id][1])
		for w in _workers:
			if need == 0:
				break
			if w.job != Job.BUILDER or w.carry != "":
				continue
			_drop_task(w)
			w.job = job
			w.work = door
			w.workplace = b
			w.spots = spots
			need -= 1
			if w.state != St.HOME and w.state != St.TO_HOME:
				_next_cycle(w)
		# Jobs no builder could take wait for newcomers.
		for i in need:
			_open_jobs.append([job, door, spots, b])
	# New beds: newcomers move in over time (_arrivals).
	for i in int(BEDS.get(b.def_id, 0)):
		_free_beds.append(b)
	_build_paths(Land.cell_rect(gen, b.cell_id))
	_relocate_homes()
	population_changed.emit()


## A builder gives back the unit they reserved but did not pick up yet; a
## woodcutter / gatherer the tree / mushroom they were working at.
func _drop_task(w: Worker) -> void:
	_unclaim(w)
	if w.haul:
		if storage:
			storage.cancel_haul(w.from if w.carry == "" else null, w.res, w.haul_n, w.into)
			if w.carry != "":
				storage.drop_loose(w.carry, w.haul_n, w.pos)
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
	_arrivals(days)
	_upkeep(days)
	_meetings(delta)
	var cam := get_viewport().get_camera_3d()
	for w in _workers:
		_think(w, delta)
		_animate(w, delta, cam)
		_update_fishing(w, cam)
		_sync_ghost(w)
		_update_torch(w, cam)
		_heal(w, delta)
		_update_bar(w, cam)
		_update_heart(w, delta)
	_update_marker(cam)



func _working_hours(w: Worker) -> bool:
	return time_of_day > WORK_START + w.shift and time_of_day < WORK_END + w.shift


func _think(w: Worker, delta: float) -> void:
	var day := _working_hours(w)
	match w.state:
		St.HOME:
			if day:
				w.sprite.visible = true
				_place(w, w.home)
				_next_cycle(w)
			return
		St.TO_HOME:
			if _walk(w, delta):
				w.state = St.HOME
				w.sprite.visible = false
			return
	# Evening: finish the delivery in hand, then go home.
	if not day and w.carry == "" and w.state not in [St.TO_DROP, St.PUT, St.FELL, St.TIMBER, St.PICK]:
		_drop_task(w)
		_go(w, St.TO_HOME, w.home)
		return
	# Idle builders (waiting, or wandering by the hall) take up new work the
	# moment there is some, instead of finishing their idle round first:
	# building, else carrying loose goods into a storage. One still on the
	# way to a pile drops the haul for building work.
	if w.job == Job.BUILDER and w.site == null and w.carry == "" \
			and (w.state == St.WAIT or w.state == St.TO_SOURCE):
		var build := construction != null and construction.has_task(economy)
		if build or _camp_wanting_recruit(w.pos) != null \
				or (not w.haul and storage != null and storage.can_haul()):
			_drop_task(w)
			_next_cycle(w)
			return
	match w.state:
		St.TO_SOURCE, St.TO_WORKSHOP, St.TO_DROP:
			if _walk(w, delta):
				_arrive(w)
		St.GATHER, St.CRAFT, St.WAIT, St.TIMBER:
			# (The axe's chop sound comes with its strikes, _work_hit.)
			w.timer -= delta
			if w.timer <= 0.0:
				_done_working(w)
		St.FELL:
			w.timer += delta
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
			w.timer += delta
			if w.carry != "" and w.timer >= PUT_DOWN + PUT_HOLD * 0.5:
				_set_down(w)
			# Each strike lands as the swing reaches the bottom frame.
			if w.job == Job.BUILDER and not w.haul:
				var land := HAMMER_STRIKE * (1.0 - 1.0 / HAMMER_FRAMES.size())
				for k in HAMMER_STRIKES:
					var t := PUT_DOWN + PUT_HOLD + k * HAMMER_STRIKE + land
					if w.timer >= t and w.timer - delta < t:
						var d := w.face - w.pos
						hammered.emit(w.pos + (d.normalized() * 0.3 if d.length() > 0.01 else Vector2.ZERO))
			if w.timer >= PUT_DOWN + PUT_HOLD + _hammer_time(w) + PUT_UP:
				w.haul = false
				w.haul_n = 0
				if _working_hours(w):
					_next_cycle(w)
				else:
					_go(w, St.TO_HOME, w.home)


## Start of a work cycle: head for the source of the job.
func _next_cycle(w: Worker) -> void:
	w.carry = ""
	match w.job:
		Job.BUILDER:
			# A spearman queued at a training camp comes first: they go and
			# train. Else reserve the next unit a site needs and fetch it
			# from the stock; with nothing to build, loiter by the hall.
			# Trees in a site's way come down first (Construction).
			var camp := _camp_wanting_recruit(w.pos)
			if camp != null:
				_make_recruit(w, camp)
				_next_cycle(w)
				return
			w.haul = false
			var task: Array = construction.take_task(economy, w.pos) if construction else []
			var haul: Array = storage.take_haul(w.pos) if task.is_empty() and storage else []
			if not haul.is_empty():
				# Nothing to build: carry loose goods into a storage.
				w.site = null
				w.haul = true
				w.from = haul[0]
				w.res = haul[1]
				w.haul_n = haul[2]
				w.into = haul[3]
				_go(w, St.TO_SOURCE, Storage.approach(haul[0], w.pos))
			elif task.is_empty():
				w.site = null
				var a := _rng.randf() * TAU
				_go(w, St.TO_SOURCE, w.work + Vector2(cos(a), sin(a)) * _rng.randf_range(0.8, 2.5))
			elif task[1] == "fell":
				w.site = task[0]
				w.res = "fell"
				w.tree = task[2]
				w.about = w.site.building.display_name()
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
		Job.FARMER:
			_go(w, St.TO_SOURCE, _pick(_fields, w.work))
		Job.WOODCUTTER:
			# A tree in three phases: fell, cut into logs, carry them off one
			# by one (Timber). Carrying on with their tree, else one lying
			# felled already (by builders, or left last evening), else a
			# standing one among the nearest around the camp (the clearing
			# grows out from it), stood beside; none in reach: deadwood in
			# the woods.
			var cs := gen.settings.cell_size
			if _timber_alive(w) or _claim_felled(w, w.work, cs * TIMBER_REACH, 3):
				_to_felled(w)
			elif _claim_prop(w, "tree", w.work, cs * 1.1, 3):
				w.step = Step.FELL
				_go(w, St.TO_SOURCE, _beside(w.prop, FELL_REACH, w.pos), true)
			else:
				_go(w, St.TO_SOURCE, _pick(w.spots, w.work))
		Job.GATHERER:
			# A mushroom near the hut (farther out if there is none close by);
			# none anywhere in reach: foraging the open ground.
			var cs := gen.settings.cell_size
			if _claim_prop(w, "mushroom", w.work, cs * 0.9, 6) or _claim_prop(w, "mushroom", w.work, cs * 1.6, 6) \
					or _claim_prop(w, "mushroom", w.work, cs * 2.5, 6):
				_go(w, St.TO_SOURCE, _beside(w.prop, MUSHROOM_REACH, w.pos), true)
			else:
				_go(w, St.TO_SOURCE, _pick(w.spots, w.work))
		Job.FISHER, Job.REEDCUTTER:
			if w.job == Job.FISHER and _boat_task(w):
				return
			_go(w, St.TO_SOURCE, _shore_spot(w), true)
		Job.CARPENTER:
			var src: Array = storage.source("wood", w.pos, w.work) if storage else []
			w.from = src[1] if not src.is_empty() else null
			_go(w, St.TO_SOURCE, src[0] if not src.is_empty() else _doors.get("woodcamp", w.work))
		Job.TRAINEE:
			# The wood for a spear first (from the nearest place holding
			# enough, else wait for some), then drilling at the camp.
			if w.paid:
				_go(w, St.TO_WORKSHOP, _drill_spot(w)[0], true)
				return
			var n := int(SPEAR_COST.wood)
			var src: Array = storage.source("wood", w.pos, w.work, n) if storage else []
			if src.is_empty() and (storage != null or economy.amount("wood") < n):
				w.state = St.WAIT
				w.timer = 3.0
				return
			w.from = src[1] if not src.is_empty() else null
			_go(w, St.TO_SOURCE, src[0] if not src.is_empty() else _hall())
		_:
			_go(w, St.TO_SOURCE, _pick(w.spots, w.work))


func _arrive(w: Worker) -> void:
	if w.job == Job.BUILDER:
		_builder_arrive(w)
		return
	if w.boat:
		_boat_arrive(w)
		return
	if w.job == Job.TRAINEE:
		_recruit_arrive(w)
		return
	match w.state:
		St.TO_SOURCE:
			if w.job == Job.CARPENTER:
				# Fetch wood from the woodcutter's pile, or wait for some.
				var activity := _workplace_activity(w)
				if (storage.withdraw(w.from, "wood", 2, false, activity) if storage
						else economy.take("wood", 2, false, activity)):
					w.carry = "wood"
					_go(w, St.TO_WORKSHOP, w.work)
				else:
					w.state = St.WAIT
					w.timer = 4.0
				return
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
	if w.job == Job.WOODCUTTER and w.felled != null:
		_start_timber_work(w)
		return
	w.state = St.GATHER
	w.timer = float(YIELD[w.job][4]) * _rng.randf_range(0.8, 1.2)
	w.anim = 0.0
	w.beat = -1
	w.water = Vector2.INF
	var side := _screen_side() * (1.0 if _rng.randf() < 0.5 else -1.0)
	w.face = w.pos + side
	match w.job:
		Job.WOODCUTTER, Job.GATHERER:
			if w.prop != Vector2.INF:
				w.face = w.prop
		Job.FISHER, Job.REEDCUTTER:
			var d := _water_dir(w.pos)
			if d != Vector2.ZERO:
				w.face = w.pos + d
				if w.job == Job.FISHER:
					w.water = _float_spot(w.pos, d)
		Job.DIGGER:
			if w.workplace and is_instance_valid(w.workplace.node):
				w.face = Vector2(w.workplace.node.position.x, w.workplace.node.position.z)
	_turn_to(w, w.face)


## Done at the source: off with the load to where it is handed in.
func _carry_off(w: Worker) -> void:
	var y: Array = YIELD[w.job]
	w.carry = y[0]
	_go(w, St.TO_DROP, _drop_point(w, y[1], w.work if y[3] == "camp" else _doors.get("clan_hall", w.work)))


## Arrived with a load: bend down and set it on the ground (PUT), facing
## `face` (map position) if given.
func _put(w: Worker, face: Variant = null) -> void:
	w.state = St.PUT
	w.timer = 0.0
	w.anim = 0.0
	w.face = face if face != null else w.pos
	if face != null:
		_turn_to(w, face)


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


## Seconds a worker hammers after setting a load down (builders only).
static func _hammer_time(w: Worker) -> float:
	return HAMMER_STRIKES * HAMMER_STRIKE if w.job == Job.BUILDER and not w.haul else 0.0


## The load touches the ground: into the stock, or worked into the site.
func _set_down(w: Worker) -> void:
	if w.job == Job.BUILDER and w.haul:
		# Hauled into the storage (w.haul stays set until standing up: no
		# hammering).
		storage.put_away(w.into, w.carry, w.haul_n, w.pos)
		w.into = null
	elif w.job == Job.BUILDER:
		if construction.alive(w.site):
			# The new pieces go up while the load is hammered in.
			construction.deliver(w.site, PUT_HOLD * 0.5 + _hammer_time(w))
			economy.record_construction_use(w.carry, w.site.building.display_name())
		else:
			_return_load(w) # the plan was cancelled
		w.site = null
		w.res = ""
		w.from = null
	else:
		var res: String = "planks" if w.job == Job.CARPENTER else YIELD[w.job][1]
		var n: int = 1 if w.job == Job.CARPENTER else YIELD[w.job][2]
		var activity := _workplace_activity(w)
		if Buildings.STORED.has(res) and storage:
			# Into the storage as far as it has room, else loose right here.
			storage.deposit(res, n, w.pos, w.into, false, activity)
		else:
			economy.add(res, n, false, activity)
		w.into = null
		delivered.emit(res, n, w.pos)
	w.carry = ""


static func _workplace_activity(w: Worker) -> String:
	return w.workplace.display_name() if w.workplace != null else JOB_TITLES.get(w.job, "Worker")


## Buildings that can produce this resource, before any deliveries arrive.
static func resource_producers(resource: String) -> PackedStringArray:
	var names := PackedStringArray()
	for id: String in STAFF:
		var job: int = STAFF[id][0]
		if Buildings.DEFS.has(id) and YIELD.has(job) and YIELD[job][1] == resource:
			names.append(Buildings.building_name(id))
	return names


## Builders: at the stock take the reserved unit (or give the task back if
## it ran out), at the site set it down (PUT: delivered as it touches the
## ground).
func _builder_arrive(w: Worker) -> void:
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
			elif _take(w):
				w.carry = w.res
				w.about = w.site.building.display_name()
				# Each builder its own spot around the site (never inside it).
				_go(w, St.TO_DROP, _paths.walkable_position(construction.take_spot(w.site)))
			elif not _fetch(w):
				# Someone took the last one here first and none is left.
				_drop_task(w)
				w.state = St.WAIT
				w.timer = 3.0
		St.TO_DROP:
			if construction.alive(w.site):
				var c := w.site.building.node.global_position
				_put(w, Vector2(c.x, c.z))
			else:
				_return_load(w) # the plan was cancelled
				_drop_task(w)
				_next_cycle(w)


## Hauling: at the pile pick the goods up and take them to the storage, at
## the storage set them down (PUT).
func _haul_arrive(w: Worker) -> void:
	match w.state:
		St.TO_SOURCE:
			if storage.pick_up(w.from, w.res, w.haul_n):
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
# Boats: fishers build the boats queued at their hut instead of fishing
# ---------------------------------------------------------------------------

## Queues `n` boats at a fishers hut (n < 0: takes queued ones off; taking
## off the one in progress gives back its materials, left at the hut).
func queue_boat(b: PlacedBuilding, n := 1) -> void:
	if n > 0 and not boat_shortfall(b, n).is_empty():
		return # can't afford them
	var order: Dictionary = boat_orders.get_or_add(b, {"queued": 0, "built": 0, "need": [], "got": {}, "delivered": 0})
	var was := int(order.queued)
	order.queued = maxi(was + n, 0)
	if was == 0 and order.queued > 0:
		order.need = _boat_units()
		order.got = {}
		order.delivered = 0
	elif order.queued == 0 and was > 0:
		var door := _door(b)
		for res: String in order.got:
			if int(order.got[res]) > 0:
				if storage and Buildings.STORED.has(res):
					storage.deposit(res, int(order.got[res]), door, null, true)
				else:
					economy.add(res, int(order.got[res]), true)
		order.need = []
		order.got = {}
		order.delivered = 0


## A hut's boats for its panel: {queued, built, delivered, total, crafting,
## progress (of the boat in progress, 0..1: materials fetched, then the
## hammering),
## waiting (resource the next unit lacks, "" if none)}.
func boat_info(b: PlacedBuilding) -> Dictionary:
	var order: Dictionary = boat_orders.get(b, {})
	var total := _boat_units().size()
	var info := {"queued": int(order.get("queued", 0)), "built": int(order.get("built", 0)),
		"delivered": int(order.get("delivered", 0)), "total": total, "crafting": false, "waiting": ""}
	var craft := 0.0
	for w in _workers:
		if w.workplace == b and w.boat and w.state == St.CRAFT:
			info.crafting = true
			craft = clampf(1.0 - w.timer / BOAT_CRAFT, 0.0, 1.0)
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


## What the stock lacks to queue `n` more boats at b, on top of what its
## queued boats still need: resource -> units missing ({} if affordable).
## Fishers huts don't reserve stock, so builders may still use it up.
func boat_shortfall(b: PlacedBuilding, n := 1) -> Dictionary:
	var order: Dictionary = boat_orders.get(b, {})
	var queued := int(order.get("queued", 0))
	var want := {}
	for res: String in BOAT_COST:
		want[res] = int(BOAT_COST[res]) * (n + maxi(queued - 1, 0))
	for res: String in order.get("need", []):
		want[res] = int(want.get(res, 0)) + 1
	var out := {}
	for res: String in want:
		var short := int(want[res]) - economy.amount(res)
		if short > 0:
			out[res] = short
	return out


## One boat's materials, a unit per entry (wood, wood, wood, reed, reed).
static func _boat_units() -> Array:
	var out: Array = []
	for res: String in BOAT_COST:
		for i in int(BOAT_COST[res]):
			out.append(res)
	return out


## Start of a fisher's cycle: builds a boat if one is queued at their hut and
## no one else of the crew is at it - fetches the next unit there is stock
## of, or hammers once everything is there. False: go fishing (nothing
## queued, a crewmate builds, or no material in stock).
func _boat_task(w: Worker) -> bool:
	var order: Dictionary = boat_orders.get(w.workplace, {})
	if order.is_empty() or int(order.queued) <= 0:
		return false
	for o in _workers:
		if o != w and o.boat and o.workplace == w.workplace:
			return false
	var need: Array = order.need
	if need.is_empty():
		if int(order.delivered) < _boat_units().size():
			return false # the last units are on their way
		w.boat = true
		w.res = ""
		_go(w, St.TO_WORKSHOP, w.work)
		return true
	for i in need.size():
		var res: String = need[i]
		var src: Array = storage.source(res, w.pos, w.work) if storage and Buildings.STORED.has(res) else []
		if src.is_empty() and (storage and Buildings.STORED.has(res) or economy.amount(res) <= 0):
			continue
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
				# Taken first by someone else: back on the list, fish meanwhile.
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
			if wanted and (order.need as Array).is_empty() and int(order.delivered) >= _boat_units().size():
				# Everything is there: hammer the boat together at the hut.
				w.state = St.CRAFT
				w.timer = BOAT_CRAFT
				w.anim = 0.0
				w.beat = -1
				var c := w.workplace.node.global_position if w.workplace and is_instance_valid(w.workplace.node) else Vector3(w.pos.x, 0, w.pos.y)
				w.face = Vector2(c.x, c.z)
				_turn_to(w, w.face)
			else:
				w.boat = false
				_next_cycle(w)


## The boat is built: one off the queue, the next one's materials listed.
func _boat_done(w: Worker) -> void:
	var order: Dictionary = boat_orders.get(w.workplace, {})
	w.boat = false
	if not order.is_empty() and int(order.queued) > 0:
		order.queued = int(order.queued) - 1
		order.built = int(order.built) + 1
		order.got = {}
		order.delivered = 0
		order.need = _boat_units() if int(order.queued) > 0 else []
		economy.add("boat", 1, false, _workplace_activity(w))
	_next_cycle(w)


# ---------------------------------------------------------------------------
# Training camps: villagers become spearmen
# ---------------------------------------------------------------------------

## Queue `n` more spearmen at training camp b (negative: take some off the
## queue - recruits beyond it go back to building).
func queue_training(b: PlacedBuilding, n := 1) -> void:
	if n > 0 and not training_shortfall(b, n).is_empty():
		return # can't afford their spears
	var order: Dictionary = train_orders.get_or_add(b, {"queued": 0, "trained": 0})
	order.queued = maxi(int(order.queued) + n, 0)
	_release_recruits(b)


## A camp's training for its panel: {queued, trained, recruits ([villager
## index, name] of those training there), progress (0..1, the one furthest
## along), waiting ("wood": a recruit waits for spear wood, "villager": no
## free villager to take it up, else "")}.
func training_info(b: PlacedBuilding) -> Dictionary:
	var order: Dictionary = train_orders.get(b, {})
	var info := {"queued": int(order.get("queued", 0)), "trained": int(order.get("trained", 0)),
		"recruits": [], "progress": 0.0, "waiting": ""}
	var builders := 0
	for i in _workers.size():
		var w := _workers[i]
		if w.job == Job.BUILDER:
			builders += 1
		elif w.job == Job.TRAINEE and w.workplace == b:
			info.recruits.append([i, w.name])
			info.progress = maxf(info.progress, _drill_progress(w))
			if w.state == St.WAIT and not w.paid:
				info.waiting = "wood"
	if int(info.queued) > 0 and (info.recruits as Array).is_empty() and builders == 0:
		info.waiting = "villager"
	return info


## What the stock lacks for the spears of `n` more spearmen at b, on top of
## those queued whose wood is not fetched yet: resource -> units missing
## ({} if affordable). Nothing is reserved, so builders may still use it up.
func training_shortfall(b: PlacedBuilding, n := 1) -> Dictionary:
	var unpaid := int(train_orders.get(b, {}).get("queued", 0)) + n
	for w in _recruits(b):
		if w.paid or w.carry != "":
			unpaid -= 1
	var out := {}
	for res: String in SPEAR_COST:
		var short := int(SPEAR_COST[res]) * unpaid - economy.amount(res)
		if short > 0:
			out[res] = short
	return out


func _recruits(b: PlacedBuilding) -> Array[Worker]:
	var out: Array[Worker] = []
	for w in _workers:
		if w.job == Job.TRAINEE and w.workplace == b:
			out.append(w)
	return out


## The training camp nearest to `from` that wants another recruit (more
## spearmen queued than are training there, TRAINEES at most); null if none.
func _camp_wanting_recruit(from: Vector2) -> PlacedBuilding:
	var best: PlacedBuilding = null
	var best_d := INF
	for b: PlacedBuilding in train_orders:
		if not is_instance_valid(b.node):
			continue
		if _recruits(b).size() >= mini(int(train_orders[b].queued), TRAINEES):
			continue
		var d := from.distance_to(_door(b))
		if d < best_d:
			best = b
			best_d = d
	return best


## A builder takes up a spearman queued at `camp`.
func _make_recruit(w: Worker, camp: PlacedBuilding) -> void:
	_drop_task(w)
	w.job = Job.TRAINEE
	w.workplace = camp
	w.work = _door(camp)
	w.spots = PackedVector2Array()
	w.paid = false
	w.drill_left = -1.0
	w.dummy = -1


## Recruits beyond the camp's queue (it was shortened) go back to building,
## those least far along first; the wood of their spear is left there.
func _release_recruits(b: PlacedBuilding) -> void:
	var list := _recruits(b)
	var keep := int(train_orders.get(b, {}).get("queued", 0))
	if list.size() <= keep:
		return
	list.sort_custom(func(x: Worker, y: Worker) -> bool: return _drill_progress(x) > _drill_progress(y))
	for i in range(keep, list.size()):
		var w := list[i]
		if w.paid or w.carry != "":
			var n := int(SPEAR_COST.wood)
			if storage:
				storage.deposit("wood", n, w.pos if w.carry != "" else w.work, null, true)
			else:
				economy.add("wood", n, true)
		w.carry = ""
		w.from = null
		w.job = Job.BUILDER
		w.workplace = null
		w.work = _hall()
		w.paid = false
		w.drill_left = -1.0
		w.dummy = -1
		if w.state != St.HOME and w.state != St.TO_HOME:
			_next_cycle(w)


## How far along a recruit's drilling is (0..1).
func _drill_progress(w: Worker) -> float:
	var left := w.timer if w.state == St.CRAFT else w.drill_left
	return clampf(1.0 - left / TRAIN_TIME, 0.0, 1.0) if left >= 0.0 else 0.0


## Where a recruit drills: beside one of the camp's dummies that no other
## recruit has (on its outer side, facing in): [where they stand, the dummy]
## (map positions).
func _drill_spot(w: Worker) -> Array:
	var b := w.workplace
	var mi := b.node as MeshInstance3D
	var dummies: PackedVector3Array = mi.mesh.get_meta("dummies", PackedVector3Array()) \
			if mi and mi.mesh else PackedVector3Array()
	if dummies.is_empty():
		return [w.work, Vector2(b.node.position.x, b.node.position.z)]
	var taken: Array[int] = []
	for o in _recruits(b):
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
	var stand := b.node.transform * (p + Vector3(side * DRILL_REACH, 0, 0.03))
	var at := b.node.transform * p
	return [Vector2(stand.x, stand.z), Vector2(at.x, at.z)]


func _recruit_arrive(w: Worker) -> void:
	match w.state:
		St.TO_SOURCE:
			var n := int(SPEAR_COST.wood)
			var ok := storage.withdraw(w.from, "wood", n, false, "Spears") if storage \
					else economy.take("wood", n, false, "Spears")
			w.from = null
			if ok:
				w.carry = "wood"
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
		order.queued = maxi(int(order.queued) - 1, 0)
		order.trained = int(order.trained) + 1
	var person := w.name
	var at := w.pos
	var bed := w.house
	w.house = null
	_leave(w, false) # (house_guard announces the population, unchanged)
	trained.emit(person, at, camp, bed)


func _done_working(w: Worker) -> void:
	match w.state:
		St.WAIT:
			_next_cycle(w)
		St.GATHER:
			if w.job == Job.WOODCUTTER and (w.felled != null or w.prop != Vector2.INF):
				_timber_done(w)
				return
			if w.job == Job.GATHERER and w.prop != Vector2.INF and mushroom_picker.is_valid():
				mushroom_picker.call(w.prop)
			_unclaim(w)
			_carry_off(w)
		St.TIMBER:
			if w.job == Job.WOODCUTTER and _timber_alive(w):
				_to_felled(w) # on to cutting it up
			elif w.job != Job.BUILDER:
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
			w.carry = "planks"
			_go(w, St.TO_DROP, _drop_point(w, "planks", _doors.get("clan_hall", w.work)))


## Sets off for `to` (a little off it, so a crowd spreads - unless `exact`:
## a spot beside a tree or mushroom, at the water's edge).
func _go(w: Worker, state: int, to: Vector2, exact := false) -> void:
	w.state = state
	w.target = to if exact else to + Vector2(_rng.randf_range(-0.25, 0.25), _rng.randf_range(-0.25, 0.25))
	w.path = _paths.path(w.pos, w.target)
	w.path_i = 0



## Follows the path; true on arrival.
func _walk(w: Worker, delta: float) -> bool:
	var here := w.pos
	var step := speed * delta * (_overlay.walk_factor(here) if _overlay else 1.0)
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
	for b in village.buildings:
		pts.append(Vector2(b.node.position.x, b.node.position.z))
	# Construction sites: builders walk there, and around them, not through.
	for fp in village.site_shapes():
		pts.append_array(fp)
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
	w.sprite.position = Vector3(p.x, gen.surface_at(p) + 0.03, p.y)


func _animate(w: Worker, delta: float, cam: Camera3D) -> void:
	if not w.sprite.visible:
		return
	var key := w.carry + ("+t" if night > TORCH_ON else "")
	w.sprite.texture = _sheets.get(key, _sheets[""])
	var walking := w.state in [St.TO_SOURCE, St.TO_WORKSHOP, St.TO_DROP, St.TO_HOME]
	if walking:
		w.anim += delta * 8.0
		w.sprite.frame = int(w.anim) % FRAMES
		var to := (w.path[w.path_i] if w.path_i < w.path.size() else w.target) - w.pos
		if cam and to.length() > 0.05:
			var sx := to.x * cam.global_basis.x.x + to.y * cam.global_basis.x.z
			if absf(sx) > 0.05:
				w.sprite.flip_h = sx < 0.0
	elif (w.state in [St.GATHER, St.FELL, St.TIMBER] or (w.state == St.CRAFT and w.job == Job.TRAINEE)) \
			and _work_row0 >= 0 and JOB_WORK.has(w.job):
		# Working: the job's own animation, turned toward the work (again
		# each frame: the camera may turn).
		_face(w, w.face, cam)
		var kind: String = JOB_WORK[w.job]
		w.sprite.frame = (_work_row0 + WORK_KINDS.find(kind)) * FRAMES + _work_frame(w, kind, delta)
	elif w.state in [St.GATHER, St.CRAFT, St.FELL, St.TIMBER]:
		# Others (carpenter, water carrier): a steady two-frame swing.
		w.anim += delta * 3.2
		w.sprite.frame = (int(w.anim) % 2) * 2 + 1
	elif (w.state == St.PUT or w.state == St.PICK) and _rows > ROW_PUT:
		# Down through the row with the load, crouched, (builders: a few
		# strikes,) back up without it.
		var t := w.timer
		var hammer := _hammer_time(w)
		var f := FRAMES - 1
		if t < PUT_DOWN:
			f = int(t / PUT_DOWN * FRAMES)
		elif t >= PUT_DOWN + PUT_HOLD and t < PUT_DOWN + PUT_HOLD + hammer:
			var k := fmod(t - PUT_DOWN - PUT_HOLD, HAMMER_STRIKE) / HAMMER_STRIKE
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


## A strike lands: the axe's chop (sound) and chips off the trunk, clods
## from hoe and spade, cut reed, a crumb of earth off the mushroom, straw off a
## training dummy, the splash of a fish.
func _work_hit(w: Worker, kind: String) -> void:
	var to := w.face - w.pos
	var dir := to.normalized() if to.length() > 0.01 else Vector2.ZERO
	match kind:
		"axe":
			chop.emit(w.pos)
			var low := w.felled != null # cutting up a trunk on the ground
			_burst(w.pos + dir * minf(to.length(), FELL_REACH) * 0.8, 0.12 if low else 0.35, BIT_CHIPS, 4)
		"hoe":
			_burst(w.pos + dir * 0.4, 0.04, BIT_DIRT, 4)
		"spade":
			_burst(w.pos + dir * 0.35, 0.15, BIT_DIRT, 5)
		"sickle":
			_burst(w.pos + dir * 0.4, 0.1, BIT_REED, 3)
		"pick":
			_burst(w.pos + dir * minf(to.length(), MUSHROOM_REACH), 0.05, BIT_DIRT, 2)
		"spear":
			# Straw flying off the dummy.
			_burst(w.pos + dir * to.length() * 0.85, 0.3, BIT_REED, 3)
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
	var on := w.job == Job.FISHER and w.state == St.GATHER and w.water != Vector2.INF and cam != null \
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
	var rp := w.sprite.position + b.x * x * px + b.y * (float(_frame_h - tip.y) - 0.5) * px + b.z * 0.05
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


## A spot on the bank to fish / cut reed at: of a few picks the one whose
## water lies most to the side as the camera sees it (the line, the cut
## read best side-on).
func _shore_spot(w: Worker) -> Vector2:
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


## Claims a tree / mushroom (`kind`) for the worker: at random among the `among`
## nearest to `center` within `radius` that nobody else works at. False if
## there is none.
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
	w.prop = free[_rng.randi() % mini(among, free.size())]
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
		return not _claims.has(_prop_key(f.base)) and _dry(f.along(0.45)))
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
		w.timer = CUT_TIME * _rng.randf_range(0.85, 1.15)
		w.face = w.felled.along(0.45)
	_turn_to(w, w.face)


## The woodcutter's chopping is done: the standing tree falls (they watch it
## come down, TIMBER), or the felled one lies cut into logs (off to the first).
func _timber_done(w: Worker) -> void:
	if w.felled != null:
		if _timber_alive(w) and timber.cut(w.felled):
			_to_felled(w)
		else:
			_next_cycle(w)
		return
	# The last strike: the tree falls away from them.
	var f: Timber.Felled = tree_feller.call(w.prop, w.pos) if tree_feller.is_valid() else null
	if f == null and timber:
		f = timber.at(w.prop) # a builder felled it first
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
## ignored); at 0 health they die.
func hurt(target: Object, amount: float) -> void:
	if amount <= 0.0 or not (target is Worker) or not _workers.has(target):
		return
	var w: Worker = target
	w.health -= amount
	damaged.emit(w.pos)
	if w.health <= 0.0:
		_die(w)


## A villager dies: a builder's unit falls where they stood (and goes back on
## its site's list), a haul is dropped loose (a producer's load is lost);
## their bed and job are free again for a newcomer.
func _die(w: Worker) -> void:
	if not _workers.has(w):
		return
	if w.job == Job.BUILDER and not w.haul and w.site != null and w.carry != "":
		if construction:
			construction.release(w.site, w.res, w.tree)
		_return_load(w)
		w.site = null
	_leave(w)


## A villager is gone from the village (died, or left to be a spearman -
## who takes their bed along, _graduate): their task is dropped, their bed
## and job are free again for a newcomer. `announce`: population_changed.
func _leave(w: Worker, announce := true) -> void:
	var i := _workers.find(w)
	if i < 0:
		return
	_drop_task(w)
	if w.house:
		_free_beds.append(w.house)
	if w.workplace and STAFF.has(w.workplace.def_id):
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
	if announce:
		population_changed.emit()


func _heal(w: Worker, delta: float) -> void:
	if w.health < MAX_HEALTH:
		w.health = minf(MAX_HEALTH, w.health + delta * (REGEN_HOME if w.state == St.HOME else REGEN))


## The bar over a hurt villager's head (shown while out and below full).
func _update_bar(w: Worker, cam: Camera3D) -> void:
	w.bar.visible = cam != null and w.sprite.visible and w.health < MAX_HEALTH
	if not w.bar.visible:
		return
	w.bar.texture = health_bar_texture(w.health, MAX_HEALTH)
	w.bar.position = w.sprite.position + cam.global_basis.y * _bar_lift(w) * CameraController.SPRITE_PIXEL


## Pixels from the feet to the bottom of the bar: just over the head, or over
## the load carried on it.
func _bar_lift(w: Worker) -> float:
	return SRC_H + 1.0 + (PAD_TOP - 1.0 if w.carry != "" else 0.0)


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
			var near := a.sprite.visible and b.sprite.visible \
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


## In-game days passed since the last frame (by time_of_day; 0 on the first
## frame and when the clock was set by hand).
func _days_passed() -> float:
	var d := fposmod(time_of_day - _last_tod, 1.0)
	var first := _last_tod < 0.0
	_last_tod = time_of_day
	return 0.0 if first or d >= 0.5 else d


## Food and torch wood (FOOD_PER_DAY, TORCH_WOOD_PER_DAY) for `days` passed:
## running consumption (Economy.flowed). Everyone eats and carries a
## torch: the villagers and the spearmen (population).
func _upkeep(days: float) -> void:
	var n := population()
	_food_due = _consume("food", _food_due + n * FOOD_PER_DAY * days)
	if night > TORCH_ON:
		_wood_due = _consume("wood", _wood_due + n * TORCH_WOOD_PER_DAY * days)


## Takes the whole units of `due` of `res` out of the stock (wood from the
## store nearest the clan hall); returns what is still due - at most one
## unit while there is none (no debt piling up, the next one goes at once).
func _consume(res: String, due: float) -> float:
	var activity: String = UPKEEP_USES[res]
	while due >= 1.0:
		var ok := false
		if Buildings.STORED.has(res) and storage:
			var hall: Vector2 = _doors.get("clan_hall", Vector2.ZERO)
			var src := storage.source(res, hall, hall)
			ok = not src.is_empty() and storage.withdraw(src[1], res, 1, false, activity)
		else:
			ok = economy.take(res, 1, false, activity)
		if not ok:
			return minf(due, 1.0)
		due -= 1.0
	return due


# ---------------------------------------------------------------------------
# Torches
# ---------------------------------------------------------------------------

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
## sprite's pixels from any camera angle); only while lit and outdoors.
func _update_torch(w: Worker, cam: Camera3D) -> void:
	var lit := night > TORCH_ON and w.sprite.visible
	w.flame.emitting = lit
	w.flame.visible = lit
	w.light.visible = lit
	if not lit or cam == null or _tips.is_empty():
		return
	var tip: Vector2i = _tips[w.sprite.frame % _tips.size()]
	var px := CameraController.SPRITE_PIXEL
	var x := float(tip.x) + 0.5 - FRAME_W * 0.5
	if w.sprite.flip_h:
		x = -x
	var y := float(_frame_h - tip.y) - 0.5
	var b := cam.global_basis
	var p := w.sprite.position + b.x * x * px + b.y * y * px + b.z * 0.08
	w.flame.position = p
	w.light.position = p + Vector3(0, 0.2, 0)
	w.light.light_energy = lerpf(0.6, 1.6, clampf((night - TORCH_ON) / 0.5, 0.0, 1.0))


## Lit circles for the night darkening: [Vector4(x, z, radius, strength)].
func torch_points() -> Array:
	var out := []
	if night <= TORCH_ON:
		return out
	var s := clampf((night - TORCH_ON) / 0.5, 0.0, 1.0) * 0.75
	for w in _workers:
		if w.sprite.visible:
			out.append(Vector4(w.pos.x, w.pos.y, TORCH_RADIUS, s))
	return out


## The villager at `index` (as picked / selected), or null.
func worker(index: int) -> Worker:
	return _workers[index] if index >= 0 and index < _workers.size() else null


## Is this villager still alive (one of ours)?
func has_worker(w: Object) -> bool:
	return _workers.has(w)


## The villagers who are out (not at home): villager -> map position.
func outdoor() -> Dictionary:
	var out := {}
	for w in _workers:
		if w.sprite.visible:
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


## Dev: the work animation rows of the plain sheet (no load, no torch).
func work_sheet() -> Image:
	if _sheets.is_empty():
		_make_sheets()
	var img := (_sheets[""] as Texture2D).get_image()
	return img.get_region(Rect2i(0, 0, img.get_width(), img.get_height()))


## Dev: "job:state:carry" per worker.
func debug_states() -> PackedStringArray:
	var out := PackedStringArray()
	for w in _workers:
		out.append("%s:%s:%s@%.1f,%.1f" % [Job.keys()[w.job], St.keys()[w.state], w.carry, w.pos.x, w.pos.y])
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


## Beds: one entry (the building) per bed in every housing building.
func _beds() -> Array:
	var out := []
	for b in village.buildings:
		for i in int(BEDS.get(b.def_id, 0)):
			out.append(b)
	return out


## Move into closer free beds after housing or workplaces change. Releasing
## the old bed lets another worker improve their commute on the next pass.
func _relocate_homes() -> void:
	var changed := true
	while changed:
		changed = false
		for w in _workers:
			var best := -1
			var distance := w.home.distance_squared_to(w.work) if w.house else INF
			for i in _free_beds.size():
				var d := _door(_free_beds[i]).distance_squared_to(w.work)
				if d + 0.01 < distance:
					best = i
					distance = d
			if best < 0:
				continue
			var old := w.house
			w.house = _free_beds.pop_at(best)
			w.home = _door(w.house)
			if old:
				_free_beds.append(old)
			if w.state == St.HOME:
				# Walk from the old home to the new one, even after dusk.
				w.sprite.visible = true
				_go(w, St.TO_HOME, w.home)
			elif w.state == St.TO_HOME:
				_go(w, St.TO_HOME, w.home)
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


func _pick(spots: PackedVector2Array, fallback: Vector2) -> Vector2:
	return spots[_rng.randi() % spots.size()] if not spots.is_empty() else fallback


func _spots_in(cell_ids: PackedInt32Array, n: int) -> PackedVector2Array:
	var out := PackedVector2Array()
	if cell_ids.is_empty():
		return out
	for i in n:
		var c := gen.cells[cell_ids[i % cell_ids.size()]]
		var area := VegetationMasks._inset(c.outline, gen.settings.cell_size * 0.15)
		var p: Variant = Village._random_point(area, _rng)
		out.append(p if p != null else c.centroid)
	return out


## Where a job gathers around its building (door `at`): forest for the
## woodcutter, open dry land for the gatherer, the water's edge for fisher and
## reedcutter, the pit's rim for the digger. Farmers use the field cells and
## the carpenter / water carrier their own building, so they get none.
func _job_spots(job: int, at: Vector2, b: PlacedBuilding) -> PackedVector2Array:
	var cs := gen.settings.cell_size
	match job:
		Job.WOODCUTTER:
			return _spots_around(at, cs * 0.3, cs * 1.1, 14, func(p: Vector2) -> bool:
				return _overlay.sample_biome(p).r > 0.45 and _dry(p))
		Job.GATHERER:
			return _spots_around(at, cs * 0.25, cs * 0.9, 12, _dry)
		Job.FISHER, Job.REEDCUTTER:
			var shore := _spots_around(at, 0.6, cs * 0.9, 12, _at_water)
			if shore.is_empty():
				shore = _spots_around(at, 0.6, cs * 1.4, 12, _at_water)
			return shore if not shore.is_empty() else PackedVector2Array([at])
		Job.DIGGER:
			# Around the pit (the building's middle), at about its rim.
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


## The NPC sheet plus one copy per carried resource: its icon carried on the
## head (placed from the arms, the widest row of pixels) in every walk frame;
## in the put-down row lowered with the head, then on the ground in front of
## the hands (behind the figure).
func _make_sheets() -> void:
	var src := rgba(load(SHEET))
	var src_rows := maxi(1, src.get_height() / SRC_H)
	_frame_h = SRC_H + PAD_TOP
	# The work rows are made of put-down and stab frames (rows 1 and 2).
	_work_row0 = src_rows if src_rows > 2 else -1
	_rows = src_rows + (WORK_KINDS.size() if _work_row0 >= 0 else 0)
	# Widen every frame (figure centered) and add headroom, so a whole icon fits.
	var base := Image.create_empty(FRAMES * FRAME_W, _rows * _frame_h, false, Image.FORMAT_RGBA8)
	var ox := (FRAME_W - SRC_W) / 2
	for r in src_rows:
		for f in FRAMES:
			base.blit_rect(src, Rect2i(f * SRC_W, r * SRC_H, SRC_W, SRC_H),
				Vector2i(f * FRAME_W + ox, r * _frame_h + PAD_TOP))
	# Work rows: body frames with the tool at the hand. `body` has them
	# without (where arms and head are looked for).
	var body := base.duplicate() as Image
	_rod_tips.clear()
	for k in (WORK_KINDS.size() if _work_row0 >= 0 else 0):
		var kind: String = WORK_KINDS[k]
		var r: int = _work_row0 + k
		for f in FRAMES:
			var c: Array = WORK[kind][f]
			var o := Vector2i(f * FRAME_W + ox, r * _frame_h + PAD_TOP)
			var cell := Rect2i(int(c[1]) * SRC_W, int(c[0]) * SRC_H, SRC_W, SRC_H)
			base.blit_rect(src, cell, o)
			body.blit_rect(src, cell, o)
			_draw_tool(base, kind, o + c[2], c[3], c[4], Rect2i(f * FRAME_W, r * _frame_h, FRAME_W, _frame_h))
			if kind == "rod":
				var tip: Vector2i = o + c[2] + c[3]
				_rod_tips.append(Vector2i(tip.x - f * FRAME_W, tip.y - r * _frame_h))
	var keys: Array = [""]
	keys.append_array(CARRIED)
	for key: String in keys:
		var img := base.duplicate() as Image
		if key != "":
			var icon_name: String = CARRY_ICON.get(key, key)
			var icon := rgba(load(icon_name if icon_name.begins_with("res://") else ICON % icon_name))
			icon = icon.get_region(icon.get_used_rect())
			var sz := icon.get_size()
			for f in FRAMES:
				var arms := _arms(body, f, 0)
				# Carried on the head (resting on its top pixel), bobbing with the walk.
				var at := Vector2i(f * FRAME_W + arms.x - sz.x / 2, arms.y - 3 - sz.y)
				at.x = clampi(at.x, f * FRAME_W + 1, (f + 1) * FRAME_W - 1 - sz.x)
				at.y = maxi(at.y, 0)
				img.blend_rect(icon, Rect2i(Vector2i.ZERO, sz), at)
			if _rows > ROW_PUT:
				var top := ROW_PUT * _frame_h
				for f in FRAMES:
					var head := _head(body, f, ROW_PUT)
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
		_sheets[key] = ImageTexture.create_from_image(outlined(img, FRAME_W, _frame_h))
		# Torch variant: a stick held up in the other hand.
		var ti := img.duplicate() as Image
		_tips.clear()
		for i in FRAMES * _rows:
			var f := i % FRAMES
			var r := i / FRAMES
			var arms := _arms(body, f, r)
			var x := f * FRAME_W + clampi(arms.x - 2, 0, FRAME_W - 1)
			for dy in 4:
				var y := arms.y - dy
				if y >= r * _frame_h:
					ti.set_pixel(x, y, Color(0.28, 0.19, 0.12))
			_tips.append(Vector2i(x - f * FRAME_W, maxi(arms.y - 4 - r * _frame_h, 0)))
		_sheets[key + "+t"] = ImageTexture.create_from_image(outlined(ti, FRAME_W, _frame_h))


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
			px.call(p, TOOL_ROD if kind == "rod" else TOOL_WOOD)
	# Heads on a diagonal handle are solid blocks (stepped ones break up
	# into a checkerboard once outlined).
	var diag := f.x != 0 and f.y != 0
	var sx := Vector2i(s.x, 0)
	var head: Array[Vector2i] = []
	match kind:
		"axe":
			head.assign([end + sx, end + Vector2i(0, s.y), end + s] if diag else [end + s, end + s - f])
		"hoe":
			head.assign([end + sx, end + s] if diag else [end + s, end + s * 2])
		"spade":
			if diag:
				for i in [1, 2]:
					for j in [1, 2]:
						head.append(end + Vector2i(f.x * i, f.y * j))
			else:
				head.assign([end + f, end + f + s, end + f * 2, end + f * 2 + s])
		"sickle":
			head.assign([end + f, end + f * 2, end + f * 2 + s, end + f + s * 2])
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
## spearmen's.)
static func outlined(src: Image, frame_w: int, frame_h: int) -> Image:
	var img := src.duplicate() as Image
	var dark := Color(0.07, 0.05, 0.04)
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
## `frame` in sheet row `row` - the arms.
func _arms(img: Image, frame: int, row: int) -> Vector2i:
	var best := Vector2i(FRAME_W >> 1, row * _frame_h + 6)
	var best_n := 0
	for y in range(row * _frame_h, (row + 1) * _frame_h):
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


## Everyone living in the settlement: the villagers and the spearmen. Each
## takes a bed, so the beds (housing) are the population limit.
func population() -> int:
	return _workers.size() + _guard_beds.size()


## The villagers (workers) alone; worker(i) goes up to this.
func villager_count() -> int:
	return _workers.size()


## The spearmen living in the settlement (house_guard).
func guard_count() -> int:
	return _guard_beds.size()


## A spearman moves in (Spearmen): into `bed` (a recruit's own, kept)
## or else the free one nearest `near` - none if every bed is taken (the dev
## console's extra ones; he is over the limit then).
func house_guard(s: Spearmen.Spearman, near: Vector2, bed: PlacedBuilding = null) -> void:
	if _guard_beds.has(s):
		return
	_guard_beds[s] = bed if bed else _take_bed(_free_beds, near)
	population_changed.emit()


## A spearman died: his bed is free for a newcomer.
func unhouse_guard(s: Spearmen.Spearman) -> void:
	if not _guard_beds.has(s):
		return
	var bed: PlacedBuilding = _guard_beds[s]
	_guard_beds.erase(s)
	if bed:
		_free_beds.append(bed)
	population_changed.emit()


## Total beds in all housing buildings.
func housing() -> int:
	return _beds().size() if village else 0


## Details for the building panel: {job, workers, max_workers, residents,
## beds, crew, people, guards} - job "" when the building has no crew (the
## clan hall lists the builders, who have no limit: max_workers 0); crew /
## people are [villager index, name] of its workers / villager residents,
## guards [spearman, name] of the spearmen with a bed there (residents
## counts both).
func building_info(b: PlacedBuilding) -> Dictionary:
	var info := {"job": "", "workers": 0, "max_workers": 0,
		"residents": 0, "beds": int(BEDS.get(b.def_id, 0)), "crew": [], "people": [], "guards": []}
	var builders := b.def_id == "clan_hall"
	if STAFF.has(b.def_id):
		info.job = JOB_TITLES.get(int(STAFF[b.def_id][0]), "Worker")
		info.max_workers = int(STAFF[b.def_id][1])
	elif builders:
		info.job = JOB_TITLES[Job.BUILDER]
	for i in _workers.size():
		var w := _workers[i]
		if w.workplace == b or (builders and w.job == Job.BUILDER):
			info.crew.append([i, w.name])
		if w.house == b:
			info.people.append([i, w.name])
	for s: Spearmen.Spearman in _guard_beds:
		if _guard_beds[s] == b:
			info.guards.append([s, s.name])
	info.workers = info.crew.size()
	info.residents = info.people.size() + info.guards.size()
	return info


## Who works where (the HUD's population tooltip): one row per workplace,
## [place name, job title, [villager names]] - builders under the clan hall,
## as in building_info - in the order the places were first staffed; the
## spearmen last.
func roster() -> Array:
	var rows := {} # workplace (null: builders) -> row
	for w in _workers:
		var place: PlacedBuilding = null if w.job == Job.BUILDER else w.workplace
		if not rows.has(place):
			var where := Buildings.building_name("clan_hall")
			if place != null:
				where = place.display_name() if is_instance_valid(place.node) else "Nowhere"
			rows[place] = [where, JOB_TITLES.get(w.job, "Worker"), []]
		(rows[place][2] as Array).append(w.name)
	var out := rows.values()
	if not _guard_beds.is_empty():
		var names := []
		for s: Spearmen.Spearman in _guard_beds:
			names.append(s.name)
		out.append(["On guard", "Spearman", names])
	return out


# ---------------------------------------------------------------------------
# Selection: pick a villager, a marker over their head, what they are up to
# ---------------------------------------------------------------------------

const NAMES := ["Maren", "Tobin", "Edda", "Rurik", "Silke", "Harl", "Ysolde", "Bram", "Wenna", "Odo",
	"Fenna", "Garrick", "Ilse", "Jory", "Kesta", "Lom", "Mira", "Nils", "Ora", "Per", "Runa",
	"Sigge", "Tilda", "Ulf", "Vesna", "Wido", "Yrsa", "Arn", "Brit", "Corin", "Dagny", "Eskel"]
const JOB_TITLES := {
	Job.WOODCUTTER: "Woodcutter", Job.FARMER: "Farmer", Job.CARPENTER: "Carpenter",
	Job.WATER: "Water Carrier", Job.GATHERER: "Gatherer", Job.FISHER: "Fisher",
	Job.REEDCUTTER: "Reed Cutter", Job.DIGGER: "Digger", Job.BUILDER: "Builder",
	Job.TRAINEE: "Recruit",
}
## What a load of each good is called in the descriptions.
const LOADS := {
	"wood": "an armful of wood", "reed": "a bundle of reed", "grain": "a sheaf of grain",
	"food": "a basket of food", "mud": "a load of mud", "water": "a bucket of water",
	"planks": "a stack of planks", "stone": "a load of stone", "turf": "a stack of turf",
	"fish": "a string of fish", "mushrooms": "a basket of mushrooms",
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
	Job.CARPENTER: ["Fetching wood from the woodcamp."],
}
const WORK_LINES := {
	Job.WOODCUTTER: ["Felling a tree, chips flying.", "Chopping wood with steady swings."],
	Job.FARMER: ["Working the furrows.", "Bent over the crops, pulling weeds."],
	Job.GATHERER: ["Picking mushrooms off the forest floor.", "Crouched over a mushroom, twisting it free."],
	Job.FISHER: ["Fishing at the water's edge.", "Watching the float, waiting for a bite."],
	Job.REEDCUTTER: ["Cutting reed in the shallows.", "Sickle in hand, gathering reed."],
	Job.DIGGER: ["Digging mud out of the pit.", "Knee-deep in the dig pit."],
	Job.WATER: ["Drawing water at the well."],
	Job.CARPENTER: ["Sawing planks at the workshop."],
}

var _selected := -1
var _marker: Sprite3D


func _new_name() -> String:
	var used := {}
	for w in _workers:
		used[w.name] = true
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
		# The figure: the bottom SRC_H pixels of the frame, a little wider.
		var c := w.sprite.position + up * (SRC_H * 0.5 * px)
		var t := (c - origin).dot(dir)
		var off := (c - origin) - dir * t
		if absf(off.dot(up)) < SRC_H * 0.6 * px and (off - up * off.dot(up)).length() < SRC_W * 0.5 * px \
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


## A gold pixel arrow bobbing over the selected villager's head.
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
	var lift := maxf(SRC_H + 4.0, _bar_lift(w) + BAR_H + 2.0) if w.bar.visible else SRC_H + 4.0
	_marker.position = w.sprite.position + cam.global_basis.y * (lift + bob) * px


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


## Name, job and a line of what the villager is up to, for the HUD.
func describe(index: int) -> Dictionary:
	if index < 0 or index >= _workers.size():
		return {}
	var w := _workers[index]
	return {"name": w.name, "job": JOB_TITLES.get(w.job, "Villager"), "text": _story(w, index)}


func _story(w: Worker, v: int) -> String:
	var load: String = LOADS.get(w.carry if w.carry != "" else w.res, "a load")
	var logs := w.job == Job.WOODCUTTER and w.felled != null # a tree's three phases
	if logs and w.carry == "wood":
		load = "a log"
	var site := "the new " + w.about if w.about != "" else "the building site"
	var builder := w.job == Job.BUILDER
	var line := ""
	match w.state:
		St.HOME:
			line = _variant(["Asleep at home.", "Resting at home until morning.", "Dozing by the hearth."], v)
		St.TO_HOME:
			line = _variant(["Heading home for the night.", "Walking home as the light fades.", "Done for the day, going home."], v)
		St.TO_SOURCE:
			if builder and w.haul:
				line = "Off to %s to carry %s into the storage." % [storage.place_name(w.from), load]
			elif builder and w.site and w.res == "fell":
				line = "Off to fell a tree where the new %s will stand." % w.site.building.display_name()
			elif builder and w.site:
				var stock := storage.place_name(w.from) if storage and Buildings.STORED.has(w.res) else "the stock at the clan hall"
				line = "Off to %s to fetch %s for %s." % [stock, load, "the new " + w.site.building.display_name()]
			elif builder:
				line = _variant(["Wandering by the clan hall, looking for something to do.", "Idling near the clan hall."], v)
			elif logs and w.step == Step.CUT:
				line = "Off to cut a felled tree into logs."
			elif logs:
				line = "Going for the next log."
			else:
				line = _variant(OUT_LINES.get(w.job, ["Heading out to work."]), v)
		St.GATHER, St.CRAFT:
			if logs:
				line = "Cutting the felled tree into logs."
			else:
				line = _variant(WORK_LINES.get(w.job, ["Hard at work."]), v)
		St.PICK:
			line = "Lifting a log onto the shoulder."
		St.FELL:
			line = "Felling a tree to make room for %s." % site
		St.TIMBER:
			line = "Timber! Watching the tree come down."
		St.TO_WORKSHOP:
			line = "Carrying wood to the workshop."
		St.TO_DROP:
			line = "Carrying %s to %s." % [load, "the storage" if w.haul else (site if builder else _drop_place(w))]
		St.PUT:
			if builder and w.haul:
				line = "Putting %s away in the storage." % load
			elif builder:
				line = "Setting %s down at %s." % [load, site] if w.carry != "" \
					else "Working the material into %s." % site
			else:
				line = "Dropping off %s at %s." % [load, _drop_place(w)]
		St.WAIT:
			line = "Waiting for wood." if w.job == Job.CARPENTER \
				else _variant(["Waiting by the clan hall for work.", "Taking a breather by the clan hall."], v)
	if w.boat:
		match w.state:
			St.TO_SOURCE:
				var stock := storage.place_name(w.from) if storage and w.from != null else "the stock"
				line = "Off to %s to fetch %s for a boat." % [stock, load]
			St.TO_WORKSHOP:
				line = "Carrying %s to the hut for a boat." % load if w.carry != "" else "Going to the hut to build a boat."
			St.CRAFT:
				line = _variant(["Building a boat at the hut.", "Hammering planks onto a new boat."], v)
	if w.job == Job.TRAINEE:
		match w.state:
			St.TO_SOURCE:
				var stock := storage.place_name(w.from) if storage and w.from != null else "the stock"
				line = "Off to %s to fetch wood for a spear." % stock
			St.TO_WORKSHOP:
				line = "Carrying wood for a spear to the training camp." if w.carry != "" \
					else "Going to the training camp to drill."
			St.CRAFT:
				line = _variant(["Drilling with the spear at a straw dummy.", "Thrusting the spear at a dummy, again and again."], v) \
					+ " (%d%% trained)" % roundi(_drill_progress(w) * 100.0)
			St.WAIT:
				line = "Waiting for wood to make a spear."
	if night > TORCH_ON and w.state != St.HOME:
		line += " A torch lights the way."
	var partner: Worker = _by_uid.get(w.partner)
	if partner:
		line += " In love with %s." % partner.name
	return line


func _drop_place(w: Worker) -> String:
	if w.into != null:
		return "the storage"
	if w.job != Job.CARPENTER and YIELD.has(w.job) and YIELD[w.job][3] == "camp":
		return "the reedcamp" if w.job == Job.REEDCUTTER else "the woodcamp"
	return "the clan hall"


static func _variant(lines: Array, v: int) -> String:
	return lines[v % lines.size()]
