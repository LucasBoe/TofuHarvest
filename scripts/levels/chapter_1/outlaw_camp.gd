class_name OutlawCamp
extends Node
## Chapter I (RoadHome): the outlaws' camp - an old watch fort fallen to
## ruin across the eastern river, past the smiths, in the swamp among the
## nests (docs/chapter_1_review/second_half_options.md, "The story
## (decided)"). They keep its fires burning all night to hold the beasts
## off, and its smoke trail shows from far off, day and night: the scout and
## the lord find it by that. The war band marches there - by night more
## beasts are about (the nests' guards round it), by day fewer.
##
## It lies in a corner of its own, found only on purpose: off every way a
## rider takes by chance (the roads, the way round the river's head) and out
## of their sight and the smiths' place's - the way there leads on past the
## smiths' place (Wido followed them from there).
##
## Laid as the story starts (plan, after Smiths.setup: their place, road and
## burned bridge are known), and there from then on: its site picked by the
## ground, the sight from those ways and real walk lengths; a bog round it
## (Land.add_bog: the old fort on a firm rise in it), the camp itself
## (Land.add_camp: the ruin, its fires, the smoke trail, the places for its
## men; no loot), and nests round it - the swamps' own near it, more set
## down on the ways in (Land.add_nest) until NESTS stand round it. Nobody is
## in it yet: the war band's side puts the outlaws on its places.
##
## For the story:
##   site                       the yard's middle (the fire)
##   sleep, sleep_face          where its men sleep (the leader's furs
##                              first, lean-tos, bedrolls) and which way
##                              each lies (toward the fire)
##   guard, guard_face          one in each gap, looking out of it
##   leader, leader_face        the leader's place before the tower
##   captive, captive_face      the captive, tied to his stake (post)
##   posts(n)                   where n men stand by day: the gaps, then
##                              by the fire at the bedrolls
##   gaps, gap_out              the ways in, and which way is out of each
##   nests                      the nests round it (Nests.Nest)
##   fire_points(), lights()    its fires burning; lights() for
##                              Monsters.lights (never braved)
##   fall_quiet(), go_out()     the band beaten: its fires die down / out
##   way_from(p)                the walk there from p
##   walks                      the walk lengths at plan (m): from the
##                              smiths, by the bridge rebuilt, round by the
##                              river's head (Smiths' way round, then on)

## Past the smiths: farther from the fire than their place by PAST (m) at
## least, at least NEAR (m) from their place and at most REACH, best BEST;
## the walk there from their place no longer than WALK_REACH (m).
const PAST := 4.0
const NEAR := 30.0
const REACH := 75.0
const BEST := 45.0
const WALK_REACH := 110.0
## The ground looked at in steps of STEP (m). Room for it: everything within
## ROOM (m) of the site on playable land, dry, the ground rising and falling
## no more than FLAT (m).
const STEP := 2.0
const ROOM := 7.0
const FLAT := 1.2
## A corner of its own: OFF_WAYS (m) off every way a rider takes by chance
## - the roads (the road in, the road north, the road and bridge to the
## smiths) and the way round the river's head to the smiths - and nothing
## within HIDDEN (m) of the site (the ruin, the ground its clearing opens)
## in the lord's sight from any of them, looked from every SIGHT_STEP (m)
## along them, nor from the smiths' place (within SMITHS_YARD of it).
const OFF_WAYS := 30.0
const HIDDEN := 15.0
const SIGHT_STEP := 2.5
const SMITHS_YARD := 8.0
## No such place (another map): OFF_WAYS and HIDDEN eased by these shares in
## turn (the last: anywhere off the ways by ROAD_OFF, seen or not).
const EASED := [1.0, 0.5, 0.0]
const ROAD_OFF := 14.0
## Kept off the swamps' nests (NEST_KEEP: their guards -
## Monsters.GUARD_LEASH - must not reach its gaps).
const NEST_KEEP := 16.0
## In the swamp: the share of swamp ground within SWAMP_R (m) counts (the
## bog laid round it makes it swamp either way).
const SWAMP_R := 14.0
## The bog round it (Land.add_bog): out to about BOG.y (m), the fort on firm
## ground within BOG.x of the middle (its walls stand ~6 m out).
const BOG := Vector2(7.0, 24.0)
## The best SHORTLIST by the ground are walked (by real walk lengths).
const SHORTLIST := 16
## A walk's end this near the place it aims at (m) counts as there.
const ARRIVE := 5.0
## Nests round it: NESTS standing within RING (m) - from NEST_KEEP out:
## the nearest its fires' light allows - those missing set down on the ways in - ON_WAY (m) off one of them (the band passes within their
## guards' reach), NEST_APART from any other nest, NEST_WAY off the way round
## (Smiths.NEST_WAY: not roused on the first ride round), SMITHS_OFF from the
## smiths, NEST_ROAD off the roads.
const NESTS := 3
const RING := Vector2(NEST_KEEP, 34.0)
const ON_WAY := Vector2(3.5, 8.5)
const NEST_APART := 12.0
const NEST_WAY := 16.0
const SMITHS_OFF := 25.0
const NEST_ROAD := 8.0
## Its fires keep the monsters off, never braved (a crowd this big).
const NEVER_BRAVED := 99
## Falling quiet: its watch fires go out one after another, this far apart
## (s); the yard's fire burns low.
const QUIET_GAP := 5.0

var map: Land
var site := Vector2.INF
var sleep := PackedVector2Array()
var sleep_face := PackedVector2Array()
var guard := PackedVector2Array()
var guard_face := PackedVector2Array()
var leader := Vector2.INF
var leader_face := Vector2.ZERO
var captive := Vector2.INF
var captive_face := Vector2.ZERO
var post := Vector2.INF
var gaps := PackedVector2Array()
var gap_out := PackedVector2Array()
var nests: Array[Nests.Nest] = []
## The nests set down for it (the rest are the swamps' own).
var new_nests := 0
var walks := {}
## The camp as Village.add_camp laid it.
var camp := {}
## Gone quiet (fall_quiet) or out (go_out).
var quiet := false


## The camp laid on `map` as the story starts: past the smiths' place
## (`smiths`) across the river (null if there is no place for it, or no
## smiths). Added to the map.
static func plan(map: Land, smiths := Vector2.INF) -> OutlawCamp:
	if not smiths.is_finite():
		return null
	var gen := map.generator
	var fp := map.fire_position()
	var fire := Vector2(fp.x, fp.z)
	var paths := map.player_paths
	var way_round := paths.path(fire, smiths)
	var crossing: Vector2 = gen.burned_bridges[0] if not gen.burned_bridges.is_empty() else Vector2.INF
	var banks := _banks(gen, crossing)
	if banks.size() == 2 and _walk(map, fire, banks[1]) < _walk(map, fire, banks[0]):
		banks.reverse() # (the village's side first)
	# What a rider sees by chance: from the roads, the way round, the
	# smiths' place.
	var looks := PackedVector2Array()
	var ways: Array[PackedVector2Array] = [way_round]
	for e: int in gen.roads:
		ways.append(gen.road_edge_line[e])
	for w in ways:
		if w.size() > 1:
			looks.append_array(LandGenerator._resample(w, SIGHT_STEP))
	looks.append(smiths)
	for k in 8:
		looks.append(smiths + Vector2.from_angle(TAU * k / 8.0) * SMITHS_YARD)
	var seen := map.sight_mask(looks)
	var best := {}
	for ease: float in EASED:
		best = _best_site(map, fire, smiths, way_round, banks, seen, ease)
		if not best.is_empty():
			if ease < 1.0:
				push_warning("OutlawCamp: no hidden corner - eased to %.0f%%" % (ease * 100.0))
			break
	if best.is_empty():
		push_warning("OutlawCamp: no place for it")
		return null
	# The old fort on a rise in a bog (where the ground is not swamp
	# already, it becomes it).
	map.add_bog(best.site, BOG.y, BOG.x)
	var cp := map.add_camp(best.site, deg_to_rad(Chapter1.START_YAW))
	if cp.is_empty():
		return null
	var c := OutlawCamp.new()
	c.name = "OutlawCamp"
	c.map = map
	c.camp = cp
	c.site = cp.center
	c.sleep = cp.sleep
	c.sleep_face = cp.sleep_face
	c.guard = cp.guard
	c.guard_face = cp.guard_face
	c.leader = cp.leader
	c.leader_face = cp.leader_face
	c.captive = cp.captive
	c.captive_face = cp.captive_face
	c.post = cp.post
	c.gaps = cp.gaps
	c.gap_out = cp.gap_out
	map.add_child(c)
	# The walks again with the camp standing (its walls in the way, its
	# gaps the ways in), then the nests on them.
	c.walks = _walks(map, c.site, fire, smiths, banks)
	c.walks["fire"] = c.site.distance_to(fire)
	c.walks["smiths"] = c.site.distance_to(smiths)
	c._set_nests(fire, smiths, way_round, banks)
	return c


## The yard's fires burning (map space).
func fire_points() -> PackedVector2Array:
	var out := PackedVector2Array()
	for f: WatchFire in camp.get("fires", []):
		if is_instance_valid(f) and f.burning():
			out.append(Vector2(f.position.x, f.position.z))
	return out


## Its fires' light for Monsters.lights: Vector4(x, z, reach, NEVER_BRAVED)
## each, while it burns.
func lights() -> PackedVector4Array:
	var out := PackedVector4Array()
	for f: WatchFire in camp.get("fires", []):
		if is_instance_valid(f) and f.burning():
			out.append(Vector4(f.position.x, f.position.z, f.reach(), NEVER_BRAVED))
	return out


## The band beaten: nobody feeds the fires - the watch fires at the gaps
## go out one after another, the yard's burns low, the smoke trail thins to
## a wisp.
func fall_quiet() -> void:
	quiet = true
	var fires: Array = camp.get("fires", [])
	for i in fires.size():
		var f: WatchFire = fires[i]
		if i == 0:
			f.burn_low()
		else:
			f.go_out(QUIET_GAP * (i - 1))
	var plume: SmokePlume = camp.get("plume")
	if plume:
		plume.set_strength(1)


## Every fire out, the smoke trail gone (its last puffs drift off).
func go_out() -> void:
	quiet = true
	for f: WatchFire in camp.get("fires", []):
		f.go_out()
	var plume: SmokePlume = camp.get("plume")
	if plume:
		plume.set_strength(0)


## Where `n` men stand by day - Outlaws.spawn_band's guard spots (the
## leader's own is `leader`): one in each gap first, then the rest by the
## fire, each at a bedroll.
func posts(n: int) -> Array:
	var out: Array = []
	for p in guard:
		if out.size() < n:
			out.append(p)
	for i in range(1, sleep.size()): # (not the leader's furs)
		if out.size() < n:
			out.append(sleep[i])
	return out


## The walk to the camp from `p` (map space; empty if there is none).
func way_from(p: Vector2) -> PackedVector2Array:
	return map.player_paths.path(p, site)


## The nests round it: the swamps' own standing within RING, more set down
## until NESTS stand - on the ways in (ON_WAY off the walk there from the
## smiths, from the bridge's far bank, or round), apart from the others, off
## the way round to the smiths, the roads and the smiths' place; on swamp
## ground rather than not, spread round it.
func _set_nests(fire: Vector2, smiths: Vector2, way_round: PackedVector2Array, banks: Array) -> void:
	var all := map.nests()
	if all == null:
		return
	for n in all.list():
		var d := n.pos.distance_to(site)
		if n.alive and d >= RING.x and d <= RING.y:
			nests.append(n)
	var gen := map.generator
	var ways: Array[PackedVector2Array] = [way_from(smiths), way_from(fire)]
	if not banks.is_empty():
		ways.append(way_from(banks[1]))
	while nests.size() < NESTS:
		var best := Vector2.INF
		var best_s := INF
		for r: float in [RING.x + 1.0, RING.x + 4.0, RING.x + 7.0, RING.x + 10.0]:
			for k in 36:
				var a := TAU * k / 36.0
				var p := site + Vector2(cos(a), sin(a)) * r
				var id := gen.cell_at(p)
				if id < 0 or not gen.cells[id].playable or gen.cells[id].rim or gen.is_water(p, 0.1):
					continue
				if Smiths._off_line(p, way_round) < NEST_WAY or p.distance_to(smiths) < SMITHS_OFF \
						or gen.road_distance(p) < NEST_ROAD:
					continue
				var crowded := false
				for n in all.list():
					if n.alive and n.pos.distance_to(p) < NEST_APART:
						crowded = true
				if crowded or map.player_paths.walkable_position(p).distance_to(p) > Nests.CLEAR:
					continue
				var off := INF
				for w in ways:
					if w.size() > 1:
						off = minf(off, Smiths._off_line(p, w))
				var s := 0.0
				if off < ON_WAY.x or off > ON_WAY.y:
					s += 2.0 + absf(off - (ON_WAY.x + ON_WAY.y) * 0.5) * 0.1
				if gen.cells[id].terrain != Cell.Terrain.SWAMP:
					s += 0.6
				# Spread round it: away from the nests already round it.
				var spread := PI
				for n in nests:
					spread = minf(spread, absf(angle_difference((p - site).angle(), (n.pos - site).angle())))
				s -= spread * 0.4
				if s < best_s:
					best_s = s
					best = p
		if not best.is_finite():
			break
		nests.append(map.add_nest(best))
		new_nests += 1


## The best site (eased by `ease`: see EASED): the ground scored over the
## land past the smiths (_ground_score), out of `seen` (Land.sight_mask),
## the SHORTLIST walked - {site, walks}, {} if none.
static func _best_site(map: Land, fire: Vector2, smiths: Vector2, way_round: PackedVector2Array,
		banks: Array, seen: PackedByteArray, ease: float) -> Dictionary:
	var off := maxf(OFF_WAYS * ease, ROAD_OFF)
	var hidden := HIDDEN * ease
	var cands: Array = []
	var lo := smiths - Vector2.ONE * REACH
	var x := lo.x
	while x <= smiths.x + REACH:
		var y := lo.y
		while y <= smiths.y + REACH:
			var p := Vector2(x, y)
			var s := _ground_score(map, p, fire, smiths, way_round, off)
			if s < INF and (hidden <= 0.0 or map.unseen_near(seen, p, hidden)):
				cands.append([s, p])
			y += STEP
		x += STEP
	cands.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	var best := {}
	var best_s := INF
	for i in mini(SHORTLIST, cands.size()):
		var p: Vector2 = cands[i][1]
		var w := _walks(map, p, fire, smiths, banks)
		if w.is_empty() or w.from_smiths > WALK_REACH:
			continue
		var s: float = cands[i][0] + w.from_smiths * 0.01
		if s < best_s:
			best_s = s
			best = {"site": p, "walks": w}
	return best


## How good `p` is for the camp by the ground alone (lower: better; INF:
## not at all): across the river from the village, on the smiths' side,
## past their place, room for it, `off` (m) off the way round and the roads
## (the farther the better), off the swamps' nests; in the swamp, among the
## nests, flat.
static func _ground_score(map: Land, p: Vector2, fire: Vector2, smiths: Vector2, way_round: PackedVector2Array,
		off := OFF_WAYS) -> float:
	var gen := map.generator
	var id := gen.cell_at(p)
	if id < 0 or not gen.cells[id].playable or gen.cells[id].rim:
		return INF
	var ds := p.distance_to(smiths)
	if ds < NEAR or ds > REACH or p.distance_to(fire) < smiths.distance_to(fire) + PAST:
		return INF
	if _wet_between(gen, smiths, p) or not _wet_between(gen, fire, p):
		return INF
	var off_road := gen.road_distance(p) if not gen.roads.is_empty() else INF
	var off_round := Smiths._off_line(p, way_round) if way_round.size() > 1 else INF
	var off_ways := minf(off_road, off_round)
	if off_ways < off:
		return INF
	var near_nests := 0
	for n in map.nests().list():
		if not n.alive:
			continue
		var d := n.pos.distance_to(p)
		if d < NEST_KEEP:
			return INF
		if d <= RING.y:
			near_nests += 1
	var lo := INF
	var hi := -INF
	for r: float in [0.0, 2.5, 5.0, ROOM]:
		for k in (1 if r == 0.0 else 12):
			var q := p + Vector2.from_angle(TAU * k / 12.0 + r) * r
			var qid := gen.cell_at(q)
			if qid < 0 or not gen.cells[qid].playable or gen.cells[qid].rim or gen.is_water(q, 0.1):
				return INF
			var g := gen.surface_at(q)
			lo = minf(lo, g)
			hi = maxf(hi, g)
	if hi - lo > FLAT:
		return INF
	var swamp := 0
	var all := 0
	for r: float in [4.0, 8.0, SWAMP_R]:
		for k in 16:
			var q := p + Vector2.from_angle(TAU * k / 16.0) * r
			var qid := gen.cell_at(q)
			all += 1
			if qid >= 0 and gen.cells[qid].terrain == Cell.Terrain.SWAMP:
				swamp += 1
	return absf(ds - BEST) * 0.01 - float(swamp) / all - minf(near_nests, 2) * 0.3 \
		+ (hi - lo) - minf(off_ways, 50.0) * 0.04


## River water on the straight way from a to b?
static func _wet_between(gen: LandGenerator, a: Vector2, b: Vector2) -> bool:
	var n := maxi(1, ceili(a.distance_to(b)))
	for i in n + 1:
		var q := a.lerp(b, float(i) / n)
		if gen.water_at(q) > gen.surface_at(q) + 0.05:
			return true
	return false


## The walks to `p` (m): {from_smiths, by_bridge (INF: no bridge), round} -
## {} if it can't be walked to from the smiths or round. By the bridge: to
## its near bank, over it, from its far bank (`banks`; it stands burned
## until rebuilt, so walked in two).
static func _walks(map: Land, p: Vector2, fire: Vector2, smiths: Vector2, banks: Array) -> Dictionary:
	var from_smiths := _walk(map, smiths, p)
	var by_round := _walk(map, fire, p)
	if from_smiths == INF or by_round == INF:
		return {}
	var by_bridge := INF
	if not banks.is_empty():
		var near: Vector2 = banks[0]
		var far: Vector2 = banks[1]
		by_bridge = _walk(map, fire, near) + near.distance_to(far) + _walk(map, far, p)
	return {"from_smiths": from_smiths, "by_bridge": by_bridge, "round": by_round}


## How far the walk from a to b is (INF if it doesn't get within ARRIVE).
static func _walk(map: Land, a: Vector2, b: Vector2) -> float:
	var pts := map.player_paths.path(a, b)
	if pts.size() < 2 or pts[pts.size() - 1].distance_to(b) > ARRIVE:
		return INF
	var l := 0.0
	for i in pts.size() - 1:
		l += pts[i].distance_to(pts[i + 1])
	return l


## The burned bridge's banks at `crossing` (out along the road over it to
## dry ground both ways, a step past): [one side, the other]; [] if none.
static func _banks(gen: LandGenerator, crossing: Vector2) -> Array:
	if not crossing.is_finite():
		return []
	var best_d := INF
	var along := Vector2.ZERO
	for e: int in gen.roads:
		var line: PackedVector2Array = gen.road_edge_line[e]
		for k in line.size() - 1:
			var q := Geometry2D.get_closest_point_to_segment(crossing, line[k], line[k + 1])
			if q.distance_to(crossing) < best_d and line[k].distance_to(line[k + 1]) > 0.01:
				best_d = q.distance_to(crossing)
				along = (line[k + 1] - line[k]).normalized()
	if along == Vector2.ZERO:
		return []
	var out: Array = []
	for dir: float in [-1.0, 1.0]:
		var t := 1.0
		while t < 20.0 and gen.is_water(crossing + along * dir * t, 0.0):
			t += 0.5
		out.append(crossing + along * dir * (t + 1.0))
	return out
