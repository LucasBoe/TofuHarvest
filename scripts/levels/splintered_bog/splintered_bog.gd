extends Sandbox
## Chapter II on Splintered Bog: the Sandbox's setup on this map, with the
## chapter's story on top (opening.gd, `opening`). Chapter I's own story
## (Chapter1.story, RoadHome) stays off: story_on() is false here, and what
## Chapter1 asks of it is asked of `opening` below.
##
## Played from the Chronicle (or run bare) the story plays. With --sandbox,
## or any option but the story's own (STORY_ARGS), it is the free map with
## everything his from the start: the Chronicle's "Splintered Bog, free play".
##   --beat=journey|village|watch|night|morning|tower|hill   the story from there on
##   --autotalk   it plays itself: he rides where it wants him, lines pass
##   --fast=4     (with --autotalk) the game's speed meanwhile
##   --film=dir   (with --autotalk) a picture of every beat, then quit

const OPENING := preload("res://scripts/levels/splintered_bog/opening.gd")
## The Badgehorns that come to the hill village every night.
const NIGHT_PACK := preload("res://scripts/levels/splintered_bog/night_pack.gd")
const CIRCLE := preload("res://scripts/levels/splintered_bog/circle_refuge.gd")
## Campfires he has built out in the wild, kept burning by night.
const STORY_ARGS := ["beat", "autotalk", "fast", "film", "nofow", "dream"]

var opening: OPENING
## A night in the Last Watch's circle (night_offer() for the story's goals).
var circle: CIRCLE
var night_pack: NIGHT_PACK


## Whether the chapter's story plays (before _level_ready makes it too).
func tells() -> bool:
	if args.has("beat"):
		return true
	return args.keys().all(func(k: Variant) -> bool: return STORY_ARGS.has(String(k)))


## Chapter II's limits while its story plays (BuildingLimits).
func limits() -> Dictionary:
	return LIMITS.LIMITS[&"splintered_bog"] if tells() else {}


func limit_reached(point: String) -> bool:
	if opening == null:
		return false
	match point:
		"home":
			return opening.home
		"refuge":
			return opening._town("Swamp Village") != null
		"quarry":
			return opening._town("Quarry") != null
	return false


## In free play the Swamp Village has a charburner: its smith's battle-axes
## take coal there (and no guests bring one: Sandbox.guests_on).
func _enter_tree() -> void:
	super()
	var opts: Dictionary = Level.next_args if Level.next_args is Dictionary else Level.user_args()
	if opts.has("beat") or opts.keys().all(func(k: Variant) -> bool: return STORY_ARGS.has(String(k))):
		return
	var land := get_node("Land") as Land
	var places := land.settings.places.duplicate(true)
	for pl in places:
		if pl.title == "Swamp Village":
			pl.crafts.append("charburner")
	land.settings.places = places


## A Mireworm guards the mire between Neskon's village and the Refuge, in the
## story and in free play (mireworm.gd, guard; the user, 2026-12-20).
func _add_beasts() -> void:
	super()
	map.get_node("Mireworms").guard()
	map.damage.on = true # (beasts break buildings here, and nowhere else)
	night_pack = NIGHT_PACK.new()
	night_pack.name = "NightPack"
	add_child(night_pack)
	night_pack.setup(self)
	# Folk call out when beasts strike their buildings (strike_barks.gd).
	var calls: Node = load("res://scripts/levels/splintered_bog/strike_barks.gd").new()
	calls.name = "StrikeBarks"
	add_child(calls)
	calls.setup(self)


func spawn_point() -> Vector2:
	return OPENING.start_point(map, String(args.get("beat", "journey"))) if tells() else super()


func _frame_start() -> void:
	if not tells():
		super()
		return
	var p := player.map_position()
	rig.set_view(Vector3(p.x, 0.0, p.y), deg_to_rad(START_YAW), START_ZOOM)
	rig.follow(player)


func _level_ready() -> void:
	super()
	_clear_tails()
	map.generated.connect(func(_s: Dictionary) -> void: _clear_tails())
	circle = CIRCLE.new()
	circle.name = "CircleRefuge"
	if not tells():
		add_child(circle)
		circle.setup(self)
		return
	opening = OPENING.new()
	opening.name = "Opening"
	add_child(opening)
	opening.setup(self)
	add_child(circle)
	circle.setup(self)
	# (The pin on the view's edge keeps clear of the story's words.)
	for c in get_children():
		if c is FocusMarker:
			c.setup(self, PlayerPortrait.PORTRAIT, opening.hud.view_band, opening.hud.edge_room)


## Grass and trees off the road's track out past the edge (road_tails).
func _clear_tails() -> void:
	for line in map.generator.road_tails:
		var pts := LandGenerator._resample(line, 0.5)
		var box := Rect2(pts[0], Vector2.ZERO)
		for p in pts:
			box = box.expand(p)
		for it: Array in [["Grass", 1.0], ["Props", 1.6]]:
			Vegetation.hide_instances(map.get_node(it[0]), box.grow(2.0), func(q: Vector2) -> bool:
				for p in pts:
					if p.distance_squared_to(q) < it[1] * it[1]:
						return true
				return false)


func _process(delta: float) -> void:
	super(delta)
	if opening and opening.quiet:
		map.monsters().time_of_day = 0.5 # (none comes, whatever the hour)


## In the story each place is won by its quest (opening.gd), not by riding in.
func _arrive() -> void:
	if opening == null:
		super()


func _night_goal() -> void:
	if opening == null or day_night == null:
		return
	var t := day_night.time_of_day
	var out := t >= Monsters.RISE_AT or t < Monsters.HIDE_AT
	opening.hud.urgent(NIGHT_GOAL if out and opening.home and not opening.night_shown() else "")


func takedown_reason(b: PlacedBuilding) -> String:
	return opening.needs_building(b) if opening != null else super(b)


func can_lose() -> bool:
	return opening == null and super()


func leaving_loses() -> String:
	return "This chapter will start over." if opening != null else super()


func _unhandled_input(event: InputEvent) -> void:
	var k := event as InputEventKey
	if opening and k and k.physical_keycode == KEY_N:
		return # (the story is laid out on this map)
	super(event)


func dev_beats() -> PackedStringArray:
	return PackedStringArray(OPENING.BEATS + [OPENING.HEAD_START, OPENING.FREED_START])
