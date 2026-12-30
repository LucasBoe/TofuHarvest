extends RefCounted
## Dev (--mills): a sawmill at work from the start, to look at - a woodcamp
## whose logs drift down to it, one whose logs helpers haul, and a sawing
## woodcamp that saws its own. Plenty of hands and food, no beasts, no fog.

const DRIVE := preload("res://scripts/core/village/log_drive.gd")


static func lay(level: Chapter1) -> void:
	var map := level.map
	var v := map.village()
	var gen := map.generator
	var folk := map.villagers()
	var con := level.construction
	var cs := gen.settings.cell_size
	map.monsters().prey = func() -> Dictionary: return {}
	map.monsters().process_mode = Node.PROCESS_MODE_DISABLED
	map.fog_of_war().polo = true
	var woods := gen.cells.filter(func(c: Cell) -> bool:
		return c.playable and not c.rim and c.buildings.is_empty() \
			and c.terrain in [Cell.Terrain.FOREST, Cell.Terrain.LUSH_FOREST] \
			and c.centroid.distance_to(v.fire_pos) < cs * 5.0 and not v._site_spot(c.id, "woodcamp").is_empty())
	# The tightest group: mill, a camp upstream by the bank, one that must haul, one more.
	var best := []
	var best_d := INF
	for c in gen.cells:
		if not c.playable or c.rim or not c.buildings.is_empty() or c.centroid.distance_to(v.fire_pos) > cs * 4.0:
			continue
		var peg := v._mill_peg(c)
		if peg == Vector3.INF or v._site_spot(c.id, "sawmill").is_empty():
			continue
		var p := Vector2(peg.x, peg.y)
		var at := DRIVE.nearest(gen, p)
		var near := woods.filter(func(w: Cell) -> bool: return w.id != c.id and w.centroid.distance_to(p) < cs * 4.0)
		near.sort_custom(func(a: Cell, b: Cell) -> bool: return a.centroid.distance_to(p) < b.centroid.distance_to(p))
		var drift: Cell = null
		var haul: Cell = null
		for w: Cell in near:
			if not DRIVE.bank(gen, w.centroid, at[0], at[1], cs * 1.0).is_empty():
				# (Well up the river: nearer than that they would just walk.)
				if drift == null and w.centroid.distance_to(p) > cs * 2.0 and folk.logs.reaches(v.fire_pos, w.centroid):
					drift = w
			elif haul == null and w.centroid.distance_to(p) > cs * 1.4 and folk.logs.reaches(w.centroid, p + Vector2(sin(peg.z), cos(peg.z)) * 2.4):
				haul = w
		if drift == null or haul == null:
			continue
		var own: Cell = null
		for w: Cell in near:
			if w != drift and w != haul:
				own = w
				break
		if own == null:
			continue
		var d := drift.centroid.distance_to(p) + haul.centroid.distance_to(p) + own.centroid.distance_to(p) + v.fire_pos.distance_to(p)
		if d < best_d:
			best_d = d
			best = [c.id, drift.id, haul.id, own.id]
	print("MILLS ", best, " ", best_d)
	if best.is_empty():
		push_warning("--mills: no place for it on this map, try another --seed")
		return
	var stand := {}
	for i in 4:
		var b := "sawmill" if i == 0 else "woodcamp"
		if con.start(best[i], b):
			con.finish_now(best[i])
		for wb in folk.town.buildings():
			if wb.def_id == b and not stand.values().has(wb) and gen.cell_at(Vector2(wb.node.position.x, wb.node.position.z)) == best[i]:
				stand[i] = wb
	if stand.has(3):
		folk.logs.stay[stand[3]] = true
		folk.saw_camp(stand[3])
	level.day_night.time_of_day = 0.27 # (a whole day of light ahead)
	folk.storage.deposit("food", 250, v.fire_pos, null, true)
	folk.storage.deposit("tools", 24, v.fire_pos, null, true)
	var people := []
	for n in ["Wenna", "Tobin", "Marek", "Isa", "Jorun", "Pavel", "Lene", "Birger"]:
		people.append({"name": n})
	folk.join_all(people, v.fire_pos + Vector2(1.5, 1.5))
	# (Sites that take planks, and their carpenter.)
	var free := gen.cells.filter(func(c: Cell) -> bool:
		return c.playable and not c.rim and c.buildings.is_empty() and not best.has(c.id))
	free.sort_custom(func(p: Cell, q: Cell) -> bool:
		return p.centroid.distance_to(v.fire_pos) < q.centroid.distance_to(v.fire_pos))
	for b: String in ["carpenter", "gatherers", "lookout", "training_camp", "healer"]:
		for c: Cell in free:
			if v._site_spot(c.id, b).is_empty() or not con.start(c.id, b):
				continue
			free.erase(c)
			if b == "carpenter":
				con.finish_now(c.id)
				folk.join("Hanno", "carpenter", Villagers.RANK_MASTER, v.fire_pos)
			print("MILLS site ", b, " cell ", c.id, " ", Buildings.cost(b))
			break
	for i: int in stand:
		print("MILLS ", ["mill", "drifts", "hauled", "saws itself"][i], " ", stand[i].node.position, " crew ", folk._crew_of(stand[i]).size())
	if stand.has(0):
		var at: Vector3 = stand[0].node.position
		level.rig.follow(null)
		level.rig.set_view(Vector3(at.x, 0.0, at.z), deg_to_rad(30.0), 16.0)
