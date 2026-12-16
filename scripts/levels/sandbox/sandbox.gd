class_name Sandbox
extends Chapter1
## The sandbox: the core game - Chapter I's setup (Chapter1: the land, the
## village, its folk, the monsters) - with no story, on a map of the
## standard size, a new one each start. Started from the chronicle's last
## line (CampaignBook, Campaign.SANDBOX); it counts for nothing in the
## campaign.
##
## Its scene (scenes/levels/sandbox.tscn) inherits chapter_1.tscn and gives
## the Land settings of its own: LandSettings' defaults (map_radius 7.5, no
## road in), the map Chapter I had before its story.
##
## Command line (after `--`): Chapter I's dev options (--shot, --perf,
## --seed=n: that map instead of a random one ...); --sandbox and --beat do
## nothing here. N rolls a new map, as in Chapter I's free play.


## A new map each start: a random seed, set before the Land generates in
## its own _ready (with --seed=n Chapter1._make_ground takes that one).
func _enter_tree() -> void:
	var opts: Dictionary = Level.next_args if Level.next_args is Dictionary else Level.user_args()
	if opts.has("seed"):
		return
	var land := get_node("Land") as Land
	# (A copy: the scene's own settings stay as saved.)
	land.settings = land.settings.duplicate() as LandSettings
	land.settings.world_seed = randi() % 1000000


## Never a story: the player starts by the village's fire.
func story_on() -> bool:
	return false


## Palisades round whole cells (a prototype) are tried out here only.
func palisades_on() -> bool:
	return true


## No story beats here (the console's `beat` says so).
func dev_beats() -> PackedStringArray:
	return PackedStringArray()
