extends RefCounted
## Dev start `--beat=hill` (console: `beat hill`): the hill village with the
## first three stages of its goal done (Opening.HILL_STAGES), the fourth just
## open - workshops, woodcamp, reedcamp, farm, beds, palisades, a training camp
## and four trained archers stand, built with the game's own rules (Zones).
## `--beat=quarry`: the fourth done as well - four trained shield-bearers, the
## beasts of the Quarry gone and the lord there with his men: it is his at once.
## Not part of the story: it only saves playing up to there.

## The stage open at the start (from 0).
const STAGE := 3
const ARCHERS := 4
const SHIELDS := 4
## What is built, in order: [building, the cells to try first]; then the
## nearest cell to the tower that takes it.
const PLAN := [["carpenter", [2, 0]], ["woodcamp", [14, 3, 7]], ["reedcamp", [30]], ["farm", [8, 17]],
	["food_storage", [6]], ["storage", [2]], ["training_camp", [17, 28]], ["carpenter", [28, 2]]]
const HUTS := [4, 8, 6, 28, 10, 0]
const MOST_HUTS := 8
const WALLS := 3
const STOCK := {"wood": 40, "reed": 20, "mud": 14, "food": 70, "tools": 5}


## `o`: the Opening, its village just handed over. `freed`: the Quarry won too.
static func build(o: Node, freed := false) -> void:
	var map: Land = o.map
	var t: Settlement = o._town(o.TOWER)
	var z: Zones = (o.level.world_input as MapControls).zones
	var vg := t.villagers
	var recruits := ARCHERS + (SHIELDS if freed else 0)
	var at := map.player_paths.walkable_position(o._tower_at() + Vector2(3.0, 3.0))
	var pack: Node = o.level.find_child("NightPack", true, false)
	if pack:
		# (As many beasts as would come by now: the first night's size stays.)
		pack.size = clampi(map.spearmen().count(), pack.FEWEST, pack.MOST)
	vg.join("", "carpenter", "", at)
	var built := {}
	for p: Array in PLAN:
		var id := _raise(map, t, z, p[0], p[1])
		if id < 0:
			push_warning("Head start: no room for " + String(p[0]))
		built[p[0]] = id
	for k in MOST_HUTS:
		if vg.housing() >= vg.villager_count() + recruits + 2:
			break
		_raise(map, t, z, "hut", HUTS)
	for k in recruits: # (who comes for the new beds, in place of those who train)
		vg.join("", "", "", at)
	var camps: Array = o._camp(t)
	if not camps.is_empty():
		_train(t, camps[0], "bow", "bows", ARCHERS)
		if freed:
			_train(t, camps[0], "shield", "shields", SHIELDS)
	for b in t.buildings():
		if b.def_id == "farm":
			for k in 12:
				var f := map.village().rising_field(b) # (its first is raised with it)
				if f < 0:
					f = map.village().raise_field(b)
				if f < 0:
					break
				map.village().plough(f, 1.0)
	var walls: Palisades = map.wall_works.walls
	var round := 0
	for id: int in [built.farm, built.carpenter, built.training_camp] + HUTS:
		if round < WALLS and id >= 0 and not walls.has_cell(id):
			z.plan(id, Zones.PALISADE)
			round += 1
	walls.finish_now()
	for good: String in STOCK: # (at least so much; into the store: the economy only mirrors it)
		var more := int(STOCK[good]) - t.economy.amount(good)
		if more > 0:
			t.storage.deposit(good, more, at)
	for s in STAGE:
		o._next_told[s] = true
	o._stage = STAGE
	if freed:
		o._next_told[STAGE] = true
		for k in ["shields", "shield_trainer", "shield_bearers"]:
			o._built[k] = true
		var sett: Object = o._places.quarry_sett()
		if sett:
			for s in sett.setts.duplicate():
				map.get_node("Badgehorns").drop(s)


## Building `b` finished on the first of `first`, else on the cell nearest the
## tower, that takes it; returns the cell (-1: none).
static func _raise(map: Land, t: Settlement, z: Zones, b: String, first: Array) -> int:
	var cells := map.generator.cells
	var ids := range(cells.size())
	ids.sort_custom(func(x: int, y: int) -> bool:
		return cells[x].centroid.distance_squared_to(t.center) < cells[y].centroid.distance_squared_to(t.center))
	for id: int in first + ids.slice(0, 60):
		if not z.options(id).any(func(e: Dictionary) -> bool: return e.id == b and e.ok):
			continue
		var had := t.buildings().size()
		z.plan(id, b)
		t.construction.finish_now(id)
		if t.buildings().size() > had:
			return id
	return -1


## `n` of the helpers come out of camp `camp` with `arm` (its good: `good`).
static func _train(t: Settlement, camp: PlacedBuilding, arm: String, good: String, n: int) -> void:
	var vg := t.villagers
	t.economy.add(good, n)
	vg.queue_training(camp, n, arm)
	for i in range(vg.villager_count() - 1, -1, -1):
		var w := vg.worker(i)
		if n > 0 and w.job in [Villagers.Job.HELPER, Villagers.Job.TRAINEE]:
			vg._drop_task(w)
			w.job = Villagers.Job.TRAINEE
			w.workplace = camp
			w.arm = arm
			vg._graduate(w)
			n -= 1
	t.economy.add(good, -t.economy.amount(good))
