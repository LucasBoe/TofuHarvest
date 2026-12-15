extends SceneTree
## Dev look at the outlaws' camp (OutlawCamp) in Chapter I, in a window:
##   godot --path . --script res://tools/outlaw_camp_look.gd -- --beat=errand
##       [--camp-band=8] [--camp-hour=0.9] [--run] [--camp-view=far] [--nofow]
## The level as usual (its own args too); the camp planned unless the story
## lays it already (RoadHome.camp) - then its fires' light kept from the
## beasts (Monsters.lights) as the story would. The lord is set down on the
## way in, CAMP_LORD (m) short of it, the camera on both.
##   --camp-band=n    a band of n men on its places (Outlaws.spawn_band)
##   --camp-hour=t    the time of day (0..1: 0.35 morning, 0.9 night), held
##                    unless --run
##   --camp-view=far  the camera on the village and the camp both, zoomed out
##                    (its smoke trail from the village)
##   --camp-quiet=s   after s seconds the camp falls quiet (fall_quiet)

## The lord this far short of the camp on the walk there (m): out of the
## band's sight by day (Outlaws.SIGHT_DAY).
const CAMP_LORD := 16.0
const ZOOM := 22.0

var lv: Chapter1


func _initialize() -> void:
	lv = (load("res://scenes/levels/chapter_1.tscn") as PackedScene).instantiate()
	root.add_child(lv)
	current_scene = lv
	_look.call_deferred()


func _look() -> void:
	var args := Level.user_args()
	var t0 := Time.get_ticks_msec()
	while (lv.story == null or lv.story.smiths == null) and Time.get_ticks_msec() - t0 < 60000:
		await process_frame
	if lv.story == null:
		push_warning("outlaw_camp_look: no story (--beat=errand)")
		return
	await create_timer(0.5).timeout
	var map := lv.map
	var camp: OutlawCamp = lv.story.get("camp") if "camp" in lv.story else null
	if camp == null:
		camp = OutlawCamp.plan(map, lv.story.smiths.site)
		if camp == null:
			push_warning("outlaw_camp_look: no place for the camp")
			return
		var lights: Callable = map.monsters().lights
		map.monsters().lights = func() -> PackedVector4Array:
			var l: PackedVector4Array = lights.call() if lights.is_valid() else PackedVector4Array()
			l.append_array(camp.lights())
			return l
	print("CAMP at %s, walks %s, nests %d" % [camp.site, camp.walks, camp.nests.size()])
	if args.has("camp-hour"):
		lv.day_night.time_of_day = float(args["camp-hour"])
		lv.day_night.paused = not args.has("run")
	var fp := map.fire_position()
	var fire := Vector2(fp.x, fp.z)
	var way := camp.way_from(fire)
	var lord := camp.site
	var left := CAMP_LORD
	for i in range(way.size() - 1, 0, -1):
		var seg := way[i].distance_to(way[i - 1])
		if seg >= left:
			lord = way[i].lerp(way[i - 1], left / seg)
			break
		left -= seg
	lv.player.teleport(map.player_paths.walkable_position(lord))
	if args.has("camp-band"):
		var n := maxi(1, int(args["camp-band"]))
		lv.outlaws.time_of_day = lv.day_night.time_of_day
		lv.outlaws.spawn_band(n, camp.leader, camp.posts(n - 1), Array(camp.sleep))
	if String(args.get("camp-view", "")) == "far":
		var mid := (fire + camp.site) * 0.5
		lv.rig.set_view(Vector3(mid.x, 0.0, mid.y), deg_to_rad(Chapter1.START_YAW), fire.distance_to(camp.site) * 1.15)
	else:
		var mid := (lord + camp.site) * 0.5
		lv.rig.set_view(Vector3(mid.x, 0.0, mid.y), deg_to_rad(Chapter1.START_YAW), ZOOM)
	if args.has("camp-quiet"):
		await create_timer(float(args["camp-quiet"])).timeout
		camp.fall_quiet()
		print("CAMP quiet")
