class_name Sandbox
extends Chapter1
## The sandbox: the core game - Chapter I's setup (Chapter1: the land, the
## village, its folk, the monsters) with no story. Opened from the free-play
## rows of the Chronicle, independently of campaign progress.
##
## Its scene (scenes/levels/sandbox.tscn) inherits chapter_1.tscn and gives
## the Land its own settings. Maps that inherit Sandbox can supply a
## different landscape and a fixed starting seed.
##
## Command line (after `--`): Chapter I's dev options (--shot, --perf,
## --seed=n: that map instead of a random one ...); --sandbox and --beat do
## nothing here. N rolls a new map, as in Chapter I's free play.
## Splintered Bog (ROCKY_HIGHLANDS) accepts --cliff-relief=<CliffRelief name>, e.g. sheets_rim.
## Use --cliff-front=plain|buttresses|fallen_blocks|split_pairs for the cliff foot.
## Use --cliff-texture=<CliffTexture name>, e.g. mossy_slate, and
## --cliff-brightness=1.12 / --cliff-contrast=0.77 to preview the face material.
## Aremol (LAKE_TOWN): --deck=1.0 (decks' height over the water), --deck-cells=8.


@export var random_start_seed := true

## Those who come down the road to the fire (null: this map has none).
var guests: Guests
## The neutral places far out where one's people learn a craft or an arm (null:
## this map has none; LandSettings.craft_villages).
var craft_villages: CraftVillages
var camps: MercenaryCamps


## Set the seed before Land generates in its _ready.
func _enter_tree() -> void:
	var opts: Dictionary = Level.next_args if Level.next_args is Dictionary else Level.user_args()
	var land := get_node("Land") as Land
	land.settings = land.settings.duplicate() as LandSettings
	if opts.has("seed"):
		land.settings.world_seed = int(opts.seed)
	elif random_start_seed:
		land.settings.world_seed = randi() % 1000000
	# Aremol's decks: --deck=<rise over the water>, --deck-cells=n.
	if land.settings.map_type == LandSettings.MapType.LAKE_TOWN:
		if str(opts.get("deck", "")).is_valid_float():
			land.settings.deck_rise = float(opts.deck)
		if str(opts.get("deck-cells", "")).is_valid_int():
			land.settings.deck_cells = int(opts["deck-cells"])
	if land.settings.map_type != LandSettings.MapType.ROCKY_HIGHLANDS:
		return
	if opts.has("cliff-relief"):
		var relief := String(opts["cliff-relief"]).to_upper()
		if LandSettings.CliffRelief.has(relief):
			land.settings.cliff_relief = LandSettings.CliffRelief[relief]
		else:
			push_warning("Unknown cliff relief: %s" % opts["cliff-relief"])
	if opts.has("cliff-front"):
		var front := String(opts["cliff-front"]).to_upper()
		if LandSettings.CliffFront.has(front):
			land.settings.cliff_front = LandSettings.CliffFront[front]
		else:
			push_warning("Unknown cliff front: %s" % opts["cliff-front"])
	if opts.has("cliff-texture"):
		var texture := String(opts["cliff-texture"]).to_upper()
		if LandSettings.CliffTexture.has(texture):
			land.settings.cliff_texture = LandSettings.CliffTexture[texture]
		else:
			push_warning("Unknown cliff texture: %s" % opts["cliff-texture"])
	var brightness := str(opts.get("cliff-brightness", ""))
	var contrast := str(opts.get("cliff-contrast", ""))
	if brightness.is_valid_float():
		land.settings.cliff_brightness = clampf(float(brightness), 0.7, 1.3)
	if contrast.is_valid_float():
		land.settings.cliff_contrast = clampf(float(contrast), 0.65, 1.4)


func _make_ground() -> LevelGround:
	return LandGround.new(map)


func _frame_start() -> void:
	if map.settings.map_type != LandSettings.MapType.ROCKY_HIGHLANDS:
		super._frame_start()
		return
	var p := player.map_position()
	rig.set_view(Vector3(p.x, 0.0, p.y), deg_to_rad(START_YAW), 42.0)
	rig.follow(player)


func _level_ready() -> void:
	super()
	if guests_on():
		guests = Guests.new()
		guests.name = "Guests"
		map.add_child(guests)
		guests.setup(self)
	if map.settings.craft_villages:
		craft_villages = CraftVillages.new()
		craft_villages.name = "CraftVillages"
		map.add_child(craft_villages)
		craft_villages.setup(self)
		camps = MercenaryCamps.new()
		camps.name = "MercenaryCamps"
		map.add_child(camps)
		camps.setup(self)
	if args.has("mills"):
		preload("res://scripts/levels/sandbox/mill_show.gd").lay.call_deferred(self)


## Guests come to the fire (Guests) - in the free game only, on none of the
## campaign's maps (the user, 2026-12-25). `--guests`: here all the same;
## `--guest=<who>`: that one at once.
func guests_on() -> bool:
	return scene_file_path == "res://scenes/levels/sandbox.tscn" or args.has("guests") or args.has("guest")


## Never a story: the player starts by the village's fire.
func story_on() -> bool:
	return false


## An old fighter by the camp (GuestDeeds): recruits learn faster. A veteran is
## needed as ever.
func _trained_by(camp: PlacedBuilding, arm: String, folk: Villagers) -> float:
	var rate := super(camp, arm, folk)
	return rate * guests.deeds.drill_help() if guests != null else rate


## Every building from the start (BuildingLimits).
func limits() -> Dictionary:
	return {}


## Chapter II's beasts on foot: none on the map by itself, the console calls
## them (each kind's own command).
func _add_beasts() -> void:
	var grubs := preload("res://scripts/core/units/miregrub.gd").new()
	grubs.name = "Miregrubs"
	map.add_child(grubs)
	grubs.setup(self)
	var badgehorns := preload("res://scripts/core/units/badgehorn.gd").new()
	badgehorns.name = "Badgehorns"
	map.add_child(badgehorns)
	badgehorns.setup(self)
	var worms := preload("res://scripts/core/units/mireworm.gd").new()
	worms.name = "Mireworms"
	map.add_child(worms)
	worms.setup(self)


## No story beats here (the console's `beat` says so).
func dev_beats() -> PackedStringArray:
	return PackedStringArray()
