extends Node
## Dev: the Sandbox with every workplace standing, staffed and supplied, to
## watch the work (CraftSteps). Play it with
##   Godot --path . res://tools/all_workplaces/all_workplaces.tscn -- --nofow --seed=7
## --count: says what stands, lets it run and says who did what, then quits.

const PLACES := ["carpenter", "forge", "charcoal", "quarry", "healer", "training_camp", "farm",
	"woodcamp", "gatherers", "gatherers", "reedcamp", "fishers", "boatyard", "digpit",
	"sawmill", "woodcamp", "ropewalk", "food_storage", "storage", "hut", "hut", "hut", "hut", "hut"]
const HELPERS := 22
const GOODS := {"wood": 60, "reed": 40, "stone": 30, "mud": 30, "ore": 20, "turf": 20, "coal": 20, "herbs": 10, "food": 80, "planks": 20}

var lvl: Node


func _ready() -> void:
	_go.call_deferred()


func _go() -> void:
	lvl = load("res://scenes/levels/sandbox.tscn").instantiate()
	get_tree().root.add_child(lvl)
	get_tree().current_scene = lvl
	while lvl.map == null or lvl.map.village() == null or lvl.map.village().buildings.size() < 2:
		await get_tree().process_frame
	for i in 30:
		await get_tree().process_frame
	var folk: Villagers = lvl.map.villagers()
	var vc: Vector2 = lvl.map.village_center()
	if lvl.map.monsters() and lvl.map.monsters().nests: # (nobody driven off their work)
		for n in lvl.map.monsters().nests.list().duplicate():
			lvl.map.monsters().nests.remove(n)
	for craft: String in Villagers.CRAFT_JOBS:
		folk.join("", craft, Villagers.RANK_MASTER, folk._paths.walkable_position(vc + Vector2(0.6, 0.6)))
	await get_tree().process_frame
	var missing := []
	for id: String in PLACES:
		if not _build(id, vc):
			missing.append(id)
		await get_tree().process_frame
	for i in HELPERS:
		folk.join("", "", "", folk._paths.walkable_position(vc + Vector2.from_angle(i) * 2.0))
	for res: String in GOODS:
		lvl.storage.deposit(res, GOODS[res], vc, null, true)
	var gathering := ["food", "herbs"]
	var camps := 0
	for b: PlacedBuilding in lvl.map.village().buildings:
		match b.def_id:
			"carpenter": folk.set_bench(b, "bows")
			"boatyard": folk.queue_boat(b, 2)
			"training_camp": folk.queue_training(b, 2)
			"woodcamp":
				camps += 1
				if camps == 2: # (the farther one saws its own trunks)
					folk.saw_camp(b)
			"gatherers":
				if not gathering.is_empty():
					var after: String = gathering.pop_front()
					if after != "food" and folk.has_method("set_forage"):
						folk.set_forage(b, after)
	await get_tree().create_timer(2.0).timeout
	var hurt := 0 # (patients for the healer)
	for w in folk._workers:
		if w.job == Villagers.Job.HELPER and w.workplace == null and hurt < 2:
			hurt += 1
			w.health = Villagers.MAX_HEALTH * 0.3
			folk.flee_home(w)
	print("ALL WORKPLACES standing: %d, no room for: %s" % [PLACES.size() - missing.size(), missing])
	if Level.user_args().has("count"):
		await _count(folk)


func _build(id: String, vc: Vector2) -> bool:
	var cells: Array = lvl.map.cells.duplicate()
	cells.sort_custom(func(p: Cell, q: Cell) -> bool: return p.centroid.distance_to(vc) < q.centroid.distance_to(vc))
	for c: Cell in cells:
		if not lvl.zones.options(c.id).any(func(o: Dictionary) -> bool: return o.ok and o.id == id):
			continue
		var had: bool = lvl.construction.has_sites(c.id)
		lvl.zones.plan(c.id, id)
		if had or not lvl.construction.has_sites(c.id):
			continue
		lvl.construction.finish_now(c.id)
		return true
	return false


func _count(folk: Villagers) -> void:
	Engine.time_scale = 8.0
	for b: PlacedBuilding in lvl.map.village().buildings:
		print("DONE yard ", b.def_id, " ", folk._yards.get(b) != null)
	var did := {}
	var end := Time.get_ticks_msec() + 40000
	while Time.get_ticks_msec() < end:
		await get_tree().process_frame
		for w in folk._workers:
			if w.workplace == null:
				continue
			var k: String = "%s (%s)" % [w.workplace.def_id, Villagers.Job.keys()[w.job]]
			if not did.has(k):
				did[k] = {}
			did[k][Villagers.St.keys()[w.state] + ("/" + w.round if w.round != "" else "")] = true
	for k: String in did:
		print("DONE ", k, " ", did[k].keys())
	print("DONE time ", folk.time_of_day, " stock ", folk.economy._stock if "_stock" in folk.economy else "")
	get_tree().quit()
