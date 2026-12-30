extends Node
## The carpenters at the palisades: what a wall (Palisades) has still to be
## put up or mended becomes a site of its settlement's Construction, like any
## building's. It is worked stretch by stretch (Construction.Stretch), STRETCH
## m of wall each, all the way round from the gate:
## - a helper brings one wood for each and lays it down by the line;
## - the carpenter walks the line on the inside, without a stop, and the
##   stakes go up beside them (Villagers._wall_walked).
## A wall moved a little (a hut in its way) or joined to another uses the
## stakes that come free again: only what is longer costs wood (wood_for).
## Trees on the line are felled first, as on any site.
## A stone wall is the mason's, a stone to each STRETCH_STONE; its breaches
## the helpers mend like a palisade's.
##
## Beasts butt stakes down in the night (Palisades.butt): by day each breach
## is a mend of its own (Construction.mend_sites): the helpers bring its wood
## and walk the line themselves, the carpenter too with nothing new to build
## (Villagers._mend_cycle) - one wood for a stretch with stakes missing, none
## where they only lean.
##
## Whose: the settlement that ordered it, else (a wall that stood from the
## start) the nearest one, up to FAR from its fire (m) - never a neighbouring
## town's (Village.foreign): nobody's wall goes up by itself, and a breach in
## it stays. Made by Land.

const STRETCH := 4.2
## A stone wall's, a stone each: some 25 round one cell (the numbers are mine).
const STRETCH_STONE := 1.4
const FAR := 45.0
## The carpenter walks this far in from the stakes (m).
const STAND := 0.6
## Breaches are looked for this often (s), by day (Land.heat().night).
const EVERY := 1.5
const DARK := 0.3
## Struck stakes this near each other (m along the wall) are one breach.
const BREACH := 3.0

var land: Land
var walls: Palisades
var _in := 0.0


func setup(p_land: Land, p_walls: Palisades) -> void:
	land = p_land
	walls = p_walls
	walls.owner_of = _owner
	walls.laid.connect(_on_laid)


## What a palisade round cell `id` costs now (`add`; else what pulling it
## down does: the wall between it and the next cell).
## (`stone`: a stone wall round it.)
func cost(id: int, add: bool, stone := false) -> Dictionary:
	var work := walls.preview_work(id, add, stone)
	var out := {}
	for k in 2:
		var n := units_for(work[k].x, work[k].y, k == 1)
		if n > 0:
			out["stone" if k == 1 else "wood"] = n
	return out


## The wood (or stone) for `stakes` new ones while `free` standing ones are
## used again.
static func units_for(stakes: int, free: int, stone := false) -> int:
	return ceili(maxi(stakes - free, 0) * Palisades.SPACING / (STRETCH_STONE if stone else STRETCH))


## How many of settlement `town`'s finished buildings stand inside a finished
## palisade (x), and how many it has (y; the fire is none of them) - of the
## kinds `kinds` only, if given (def_ids: Splintered Bog's goal counts the
## homes, ["hut"]: the user, 2026-12-21). A breach beaten into the wall doesn't
## take it back, and while a wall is made longer the older one still counts
## (Palisades.stands_round).
func within(town: int, kinds: Array = []) -> Vector2i:
	var all := _counted(town, kinds).size()
	return Vector2i(all - outside(town, kinds).size(), all)


## Those of them that don't yet.
func outside(town: int, kinds: Array = []) -> Array[PlacedBuilding]:
	return _counted(town, kinds).filter(func(b: PlacedBuilding) -> bool: return not walls.stands_round(b.cell_id))


func _counted(town: int, kinds: Array) -> Array[PlacedBuilding]:
	if town < 0 or town >= land.settlements.size():
		return []
	return land.settlements[town].buildings().filter(func(b: PlacedBuilding) -> bool:
		return b.def_id != "fire" and is_instance_valid(b.node) and (kinds.is_empty() or kinds.has(b.def_id)))


func _owner(cell: int, p: Vector2) -> int:
	if land.village().foreign(cell):
		return -1
	var best := -1
	var d := FAR
	for t in land.settlements:
		if t.fire_pos.is_finite() and t.fire_pos.distance_to(p) < d:
			d = t.fire_pos.distance_to(p)
			best = t.id
	return best


## The wall was laid anew: stretches it no longer has are called off, new
## ones ordered - from the site at that enclosure, else a new one.
func _on_laid(reused_wood: int, reused_stone: int) -> void:
	var reused := [reused_wood, reused_stone]
	var held := {} # (stake -> its site)
	for t in land.settlements:
		if t.construction == null:
			continue
		for site: Construction.Site in t.construction.wall_sites():
			for st: Construction.Stretch in site.stretches.duplicate():
				if not st.stakes.any(_wanted):
					t.construction.drop_stretch(site, st)
					continue
				for s: Palisades.Stake in st.stakes:
					held[s] = site
	# (Vector2i(settlement, 1: of stone) -> {the loop or its site: stretches})
	var parts := {}
	var count := {}
	for loop: Array in walls._loops:
		var line := _from_gate(loop)
		var site_by := {}
		for s: Palisades.Stake in line:
			if held.has(s) and not (held[s] as Construction.Site).mends:
				site_by[Vector2i((held[s] as Construction.Site).building.town, int(s.stone))] = held[s]
		var runs := _runs(line, func(s: Palisades.Stake) -> bool: return s.plan and not held.has(s))
		for run: Array in runs:
			var town: int = (run[0] as Palisades.Stake).town
			if town < 0 or town >= land.settlements.size() or land.settlements[town].construction == null:
				continue
			var whose := Vector2i(town, int((run[0] as Palisades.Stake).stone))
			if not parts.has(whose):
				parts[whose] = {}
				count[whose] = 0
			var key: Variant = site_by.get(whose, loop)
			if not parts[whose].has(key):
				parts[whose][key] = []
			(parts[whose][key] as Array).append_array(_split(run))
			count[whose] += run.size()
	for whose: Vector2i in parts:
		# The longest stretches cost the wood, stakes used again do the rest.
		var all: Array = []
		for list: Array in parts[whose].values():
			all.append_array(list)
		var wood := units_for(count[whose], reused[whose.y], whose.y == 1)
		reused[whose.y] = maxi(int(reused[whose.y]) - int(count[whose]), 0)
		all.sort_custom(func(a: Construction.Stretch, b: Construction.Stretch) -> bool:
			return a.stakes.size() > b.stakes.size())
		for i in all.size():
			(all[i] as Construction.Stretch).wood = i < wood
		var work := land.settlements[whose.x].construction
		for key: Variant in parts[whose]:
			var list: Array = parts[whose][key]
			if key is Construction.Site:
				work.add_stretches(key, list, _trees(list))
			else:
				work.start_wall(_mark(list, whose.x), list, _trees(list))


## A stake the carpenter still has something to do at.
static func _wanted(s: Palisades.Stake) -> bool:
	return not s.gone and (s.plan or s.hurt > 0.0)


## By day each breach beaten into a settlement's wall is ordered mended.
func _process(delta: float) -> void:
	_in -= delta
	if _in > 0.0 or walls == null or not walls.struck or walls.under_ram() or land.heat().night > DARK:
		return
	_in = EVERY
	var held := {}
	for t in land.settlements:
		if t.construction:
			for site: Construction.Site in t.construction.wall_sites():
				for st: Construction.Stretch in site.stretches:
					for s: Palisades.Stake in st.stakes:
						held[s] = true
	var falling := false
	for loop: Array in walls._loops:
		var line := _from_gate(loop)
		var last := -1
		var first := -1
		var join := ceili(BREACH / Palisades.SPACING)
		for i in line.size() + 1:
			var s: Palisades.Stake = line[i] if i < line.size() else null
			if s != null and s.down and s.h > 0.0:
				falling = true
			var hit := s != null and s.hurt > 0.0 and not held.has(s)
			if first >= 0 and (s == null or (hit and i - last > join)):
				_order_mending(line.slice(first, last + 1))
				first = -1
			if hit:
				if first < 0:
					first = i
				last = i
	walls.struck = falling # (one still going over: looked at again)


func _order_mending(run: Array) -> void:
	var town := walls.town_of(run[0])
	if town < 0 or land.settlements[town].construction == null:
		return
	# (A breach where stakes and stone meet: one of each.)
	for stone: bool in [false, true]:
		var part := run.filter(func(s: Palisades.Stake) -> bool: return s.stone == stone)
		if part.is_empty():
			continue
		var list := _split(part)
		for st: Construction.Stretch in list:
			st.wood = st.stakes.any(func(s: Palisades.Stake) -> bool: return s.down)
		land.settlements[town].construction.start_wall(_mark(list, town), list, [], true)


## The loop from its first gate on that has still to go up, else its first.
static func _from_gate(loop: Array) -> Array:
	var n := loop.size()
	var at := -1
	for i in n:
		var a: Palisades.Stake = loop[i]
		var b: Palisades.Stake = loop[(i + 1) % n]
		if a.gate and b.gate and (at < 0 or (a.plan and not (loop[at] as Palisades.Stake).plan)):
			at = i
	return loop if at <= 0 else loop.slice(at) + loop.slice(0, at)


## The runs of neighbours in `line` that `yes` says yes to: broken where the
## wall is (water), and where another settlement's or stone begins.
static func _runs(line: Array, yes: Callable) -> Array:
	var out: Array = []
	var run: Array = []
	for s: Palisades.Stake in line:
		if not yes.call(s):
			if not run.is_empty():
				out.append(run)
			run = []
			continue
		if not run.is_empty():
			var l: Palisades.Stake = run[-1]
			var far := Palisades.GATE_W * 1.5 if l.gate and s.gate else Palisades.SPACING * 2.6
			if l.p.distance_to(s.p) > far or l.town != s.town or l.stone != s.stone:
				out.append(run)
				run = []
		run.append(s)
	if not run.is_empty():
		out.append(run)
	return out


## A run in stretches of STRETCH (stone: STRETCH_STONE) at most, all about
## as long.
static func _split(run: Array) -> Array:
	var stone := (run[0] as Palisades.Stake).stone
	var n := ceili(run.size() * Palisades.SPACING / (STRETCH_STONE if stone else STRETCH))
	var out: Array = []
	for k in n:
		var st := Construction.Stretch.new()
		st.res = "stone" if stone else "wood"
		st.stakes = run.slice(roundi(float(run.size()) * k / n), roundi(float(run.size()) * (k + 1) / n))
		var stakes := st.stakes
		for i in stakes.size():
			# (Smoothed over the neighbours: a walk, not the stakes' zigzag.)
			var sum := Vector2.ZERO
			var inward := Vector2.ZERO
			var c := 0
			for j in range(maxi(i - 2, 0), mini(i + 3, stakes.size())):
				sum += (stakes[j] as Palisades.Stake).p
				inward += (stakes[j] as Palisades.Stake).inward
				c += 1
			st.line.append(sum / c + inward.normalized() * STAND)
		out.append(st)
	return out


## The trees on these stretches' line.
func _trees(list: Array) -> Array:
	var out: Array = []
	for st: Construction.Stretch in list:
		var box := Rect2(st.line[0], Vector2.ZERO)
		for q in st.line:
			box = box.expand(q)
		for t: Vector2 in land.find_props("tree", box.get_center(), box.size.length() * 0.5 + 1.5):
			if not out.has(t) and st.stakes.any(func(s: Palisades.Stake) -> bool:
					return s.p.distance_to(t) < Palisades.CLEAR_PROPS):
				out.append(t)
	return out


## What stands for the wall among the sites (tag, flag, whose it is): by its
## first stretch - the gate, the breach.
func _mark(list: Array, town: int) -> PlacedBuilding:
	var first: Construction.Stretch = list[0]
	var a: Palisades.Stake = first.stakes[0]
	var b: Palisades.Stake = first.stakes[1] if a.gate and first.stakes.size() > 1 else first.stakes[first.stakes.size() / 2]
	var p := (a.p + b.p) * 0.5
	var node := Node3D.new()
	node.name = "PalisadeSite"
	land.add_child(node)
	node.position = Vector3(p.x, land.generator.surface_at(p), p.y)
	var d := b.p - a.p
	node.rotation.y = -d.angle()
	var mark := PlacedBuilding.new(Zones.STONE_WALL if a.stone else Zones.PALISADE, walls._cell_by(p, a.stone), node,
		AABB(Vector3(-1.0, 0.0, -0.3), Vector3(2.0, 1.8, 0.6)), PackedVector2Array())
	mark.town = town
	return mark
