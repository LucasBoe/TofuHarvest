extends Node3D
## Trunks on their way from the tree to a saw (the user, 2026-12-30: "make sure
## we can really follow the trunk all the way from tree right into the saw").
## The lower half of a felled tree (Timber) stays one trunk while a saw wants
## it; what is cut off above is plain wood. The woodcutter drags it to the
## river (or to the mill, if that is nearer), it drifts slowly down to the sawmill, where a floating boom holds it;
## the sawyer pulls it out and saws it. Where neither is near it is left
## at the woodcamp for the helpers, who take it to the mill or a farther bank; a sawing woodcamp saws it itself.
## It is one Trunk all the way, in its tree's bark, thickness and length: only
## where it lies changes. Trunks are no good of the stock.
## By river or straight to the mill: the way with less dragging by hand (the
## user, 2026-12-30: "Shortest haul wins"), for woodcutters and helpers alike.

const GEN := preload("res://scripts/core/village/sawmill_gen.gd")
const MILL := "sawmill"
## Trunks waiting at a mill or on their way to it, at most: with that many the
## woodcutters cut the whole tree up.
const KEEP := 5
## Trunks left at one camp for the helpers, at most.
const CAMP_KEEP := 3
## The current (m/s; the water shader's FLOW).
const SPEED := 0.6
## How far (cells) a woodcutter drags a trunk to the bank or straight to a mill.
const REACH := 1.3
## How far (cells) the helpers haul, to a mill or to a bank up the river from it.
const HAUL_REACH := 5.0
## Seconds a trunk takes: rolling into the water, on to the saw, on to a heap.
const ROLL_TIME := 1.8
const MOUNT_PACE := 0.8 # (m/s; pushing it on along the bed is slower)
const PUSH_PACE := 0.55
const BEND_TIME := 0.5
## Who does it: this far behind the trunk's end, this far beside it on the deck.
const AT_END := 0.17
const BESIDE := 0.24
const DOWN_TIME := 0.8
## Of a dragged trunk: how high its front end hangs, how far behind who drags it.
const HANG := 0.26
const BEHIND := 0.22
## Strokes of the saw a second.
const STROKES := 1.6
## Ways are looked for again after this long (ms).
const MEMO_MS := 15000

enum At { DRAGGED, HEAP, DRIFTS, BOOM, SAW }


class Trunk:
	var at := At.HEAP
	var length := 1.5
	var radius := 0.15
	var bark := Color(0, 0, 0, 0)
	var xf := Transform3D.IDENTITY # (x: its length, thick end at -x)
	# On its way from one place to the next (ease_t < 1): from there.
	var from := Transform3D.IDENTITY
	var ease_t := 1.0
	var ease_time := 1.0
	var arc := 0.0
	var goal := Transform3D.IDENTITY
	# DRAGGED: who, which end is in front (+1: x), the end behind.
	var by: Villagers.Worker
	var lead := 1.0
	var tail := Vector2.ZERO
	var nose := Vector3.ZERO
	# DRIFTS, BOOM: to which mill, where on the river.
	var mill: Mill
	var river := 0
	var k := 0.0
	var side := 0.0
	var splash := false
	# On its way: rolling over the ground into the water; heaved up on to the
	# saw, the front end first.
	var rolls := false
	var lifts := false
	var heave := {} # (_heave: the way of who lifts it)
	# SAW: the blade (map space), the way the boards go, how much is sawn.
	var blade := Vector3.ZERO
	var out := Vector3.RIGHT
	var done := 0.0
	var fixed := false # (a trestle: the trunk lies still, the cut goes along it)
	var boards: MeshInstance3D


class Mill:
	var b: PlacedBuilding
	var river := -1
	var k := 0 # (the river point by the boom)
	var deck := Vector3.ZERO
	var along := Vector3.RIGHT
	var wheel: MeshInstance3D
	var turn := 1.0
	var way := 1.0 # (+1: trunks go through toward local x; -1: SawmillGen flip)
	var gate: MeshInstance3D
	var stroke := 0.0
	var heap: Array[Trunk] = [] # (hauled here on foot)
	var pond: Array[Trunk] = [] # (held by the boom, the nearest to the bank first)
	# The boom: where it is tied to the bank, the way it runs out, the way up
	# the river, the floats [node, share].
	var tied := Vector2.ZERO
	var runs := Vector2.RIGHT
	var up := Vector2.RIGHT
	var long := 3.0
	var first := 0.4
	var boom: Array = []
	var fetch := Vector2.ZERO


var folk: Villagers
var gen: LandGenerator
## Woodcamps that keep their trunks (dev: mill_show.gd).
var stay := {}
var _mills: Array[Mill] = []
## Woodcamp -> the trunks lying there (Array).
var _camps := {}
var _all: Array[Trunk] = []
var _mmi: MultiMeshInstance3D
var _shade: MultiMeshInstance3D # (the dark under each)
var _memo := {}
var _bare: Material # (of what is sawn)
var _time := 0.0
static var _joins := {}


func setup(p_folk: Villagers) -> void:
	folk = p_folk
	gen = folk.gen
	name = "LogDrive"
	if folk.village != null and not folk.village.on_foot.is_valid():
		folk.village.on_foot = _on_foot
		_warm.call_deferred()
	# (The mesh, material and bark of Timber's logs.)
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.mesh = TreeCards.cut_log_mesh()
	_mmi = MultiMeshInstance3D.new()
	_mmi.multimesh = mm
	_mmi.material_override = TreeCards.log_material()
	_mmi.layers = Land.LAYER_PROPS
	add_child(_mmi)
	_shade = MultiMeshInstance3D.new()
	_shade.multimesh = MultiMesh.new()
	_shade.multimesh.transform_format = MultiMesh.TRANSFORM_3D
	_shade.multimesh.use_colors = true
	var blob := Villagers.blob_shadow(1.0)
	var quad := blob.mesh as QuadMesh
	quad.size = Vector2.ONE
	var m := quad.material as StandardMaterial3D
	m.vertex_color_use_as_albedo = true
	m.albedo_color = Color.WHITE
	m.render_priority = 1 # (over the water too)
	_shade.multimesh.mesh = quad
	_shade.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_shade)
	blob.free()


## The land's walk grid is made with the map, not when the build bar first
## asks where a mill fits (0.2 s).
func _warm() -> void:
	if folk.village.foot_paths.is_valid() and folk.in_play(MILL):
		folk.village.foot_paths.call()


# --- the rivers --------------------------------------------------------------

## Where each river runs into an earlier one: river -> [river, point] or [].
static func joins(g: LandGenerator) -> Array:
	var key := g.get_instance_id()
	if _joins.get("key") == key and (_joins.at as Array).size() == g.river_paths.size():
		return _joins.at
	var out := []
	for r in g.river_paths.size():
		var path := g.river_paths[r]
		var hit := []
		var best := 3.0
		for o in r:
			for k in g.river_paths[o].size():
				var d := g.river_paths[o][k].distance_to(path[path.size() - 1])
				if d < best:
					best = d
					hit = [o, k]
		out.append(hit)
	_joins = {"key": key, "at": out}
	return out


## Whether what is let go at point `k` of river `r` drifts past `to_k` of `to`.
static func runs_to(g: LandGenerator, r: int, k: int, to: int, to_k: int) -> bool:
	var next := joins(g)
	for i in 8:
		if r == to:
			return k < to_k
		if (next[r] as Array).is_empty():
			return false
		k = next[r][1]
		r = next[r][0]
	return false


## The river point nearest `p`: [river, point, distance], [-1, 0, INF] without.
static func nearest(g: LandGenerator, p: Vector2) -> Array:
	var out := [-1, 0, INF]
	for r in g.river_paths.size():
		var path := g.river_paths[r]
		for k in path.size():
			var d := path[k].distance_to(p)
			if d < float(out[2]):
				out = [r, k, d]
	return out


## Water deep enough to carry a trunk (is_water has the wet edge too, where the
## ground still shows).
static func afloat(g: LandGenerator, p: Vector2, deep := 0.36) -> bool:
	return g.is_water(p) and maxf(g.settings.water_level, g.water_at(p)) - g.surface_at(p) > deep


## Where someone at `p` rolls a log in that drifts to point `to_k` of river
## `to`: [stand, water, river, point] or [].
static func bank(g: LandGenerator, p: Vector2, to: int, to_k: int, reach: float) -> Array:
	var near := []
	for r in g.river_paths.size():
		var path := g.river_paths[r]
		for k in range(0, path.size() - 2, 2):
			var d := path[k].distance_to(p)
			if d <= reach + 2.0 and runs_to(g, r, k, to, to_k - 4):
				near.append([d, r, k])
	near.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	for i in mini(near.size(), 30):
		var r: int = near[i][1]
		var k: int = near[i][2]
		var q := g.river_paths[r][k]
		var out := (p - q).normalized()
		var s := 0.0
		while s < 5.0 and afloat(g, q + out * s):
			s += 0.2
		var edge := s
		while s < 5.0 and g.is_water(q + out * s):
			s += 0.2
		# (Nobody walks on the wet edge: from the last dry ground the trunk rolls
		# down it, but not across a whole marsh.)
		if edge <= 0.0 or s - edge > 3.0:
			continue
		var stand := q + out * (s + 0.3)
		if s >= 5.0 or s <= 0.0 or p.distance_to(stand) > reach:
			continue
		var dry := true
		var n := ceili(p.distance_to(stand) / 0.5)
		for j in range(1, n):
			if g.is_water(p.lerp(stand, float(j) / n)):
				dry = false
				break
		if dry:
			return [stand, q + out * maxf(edge - 0.6, 0.0), r, k]
	return []


## What a mill at `p` would be fed by, for the placement line: camps' logs, or
## with no camp yet those of the woods around.
func hint(p: Vector2) -> String:
	var at := nearest(gen, p)
	if int(at[0]) < 0:
		return ""
	var cs := gen.settings.cell_size
	var from := PackedVector2Array()
	for b in folk.town.buildings():
		if b.def_id == "woodcamp":
			from.append(_flat(b.node.global_position))
	if from.is_empty():
		for c in gen.cells:
			if c.playable and not c.rim and c.terrain in [Cell.Terrain.FOREST, Cell.Terrain.LUSH_FOREST] \
					and c.centroid.distance_to(p) < cs * HAUL_REACH:
				from.append(c.centroid)
	for q in from:
		if not bank(gen, q, at[0], at[1], cs * REACH).is_empty():
			return "Trunks drift here"
	return "Trunks must be hauled here"


# --- the mills ---------------------------------------------------------------

func add_mill(b: PlacedBuilding) -> void:
	if _mill(b) != null or not is_instance_valid(b.node):
		return
	var m := Mill.new()
	m.b = b
	var mesh := (b.node as MeshInstance3D).mesh
	var xf := b.node.global_transform
	var hub: Vector3 = xf * (mesh.get_meta("wheel") as Vector3)
	var at := nearest(gen, _flat(hub))
	m.river = at[0]
	m.k = at[1]
	m.deck = xf * (mesh.get_meta("logs") as Vector3)
	m.along = xf.basis.z.normalized()
	m.way = mesh.get_meta("way", 1.0)
	var sc := xf.basis.get_scale().x
	m.wheel = MeshInstance3D.new()
	m.wheel.mesh = BuildingGen.mesh("mill_wheel")
	b.node.add_child(m.wheel)
	# (Its foot in the river, however high the bank.)
	var level := _level(_flat(hub))
	m.wheel.position = mesh.get_meta("wheel") + Vector3(0, minf((level - hub.y) / sc + GEN.WHEEL_R * 0.8, GEN.WHEEL_UP), 0)
	m.gate = _part(b, "mill_gate")
	if m.river >= 0:
		var path := gen.river_paths[m.river]
		var t := path[mini(m.k + 2, path.size() - 1)] - path[maxi(m.k - 2, 0)]
		m.turn = signf(t.dot(Vector2(xf.basis.x.x, xf.basis.x.z)))
		if m.turn == 0.0:
			m.turn = 1.0
		_lay_boom(m, xf, sc)
	m.turn *= SPEED / (GEN.WHEEL_R * sc)
	_mills.append(m)
	# (The way to it may lead round outside the settlement's own grid.)
	if folk.far_paths == null and folk.village.foot_paths.is_valid():
		folk.far_paths = folk.village.foot_paths.call()
	_memo.clear()


func _part(b: PlacedBuilding, key: String) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.mesh = BuildingGen.mesh(key)
	b.node.add_child(node)
	return node


## The boom: a chain of thin floating logs, tied to the bank by the mill's log
## end and slanting out up the river, so that the current brings the trunks
## along it to the bank. Open at its far end, for boats.
func _lay_boom(m: Mill, xf: Transform3D, sc: float) -> void:
	var x := Vector2(xf.basis.x.x, xf.basis.x.z).normalized()
	var n := -Vector2(xf.basis.z.x, xf.basis.z.z).normalized()
	var here := _flat(xf.origin)
	# (By the log end, before the wheel.)
	m.up = -x * m.turn
	var base := here + m.up * 0.68 * sc
	var s := 0.0
	while s < 5.0 and not afloat(gen, base + n * s):
		s += 0.1
	m.tied = base + n * (s - 0.25)
	var wide := 0.0
	while wide < 10.0 and gen.is_water(m.tied + n * (0.4 + wide)):
		wide += 0.2
	m.runs = (n * 0.8 + m.up * 0.6).normalized()
	m.long = clampf(wide * 0.7 / 0.8, 1.8, 5.5)
	var past := nearest(gen, m.tied + n * wide * 0.4)
	if int(past[0]) == m.river:
		m.k = past[1]
	# The first trunk lies as near to the bank as it floats.
	m.first = 0.4
	while m.first < m.long * 0.7:
		var p := m.tied + m.runs * m.first
		if afloat(gen, p + m.up * 0.3, 0.55) and afloat(gen, p + m.up * 1.0, 0.55) and afloat(gen, p + m.up * 1.9, 0.55):
			break
		m.first += 0.1
	var side := m.tied + m.runs * m.first + m.up * 0.8
	for i in 40:
		if not afloat(gen, side):
			break
		side -= n * 0.1
	m.fetch = folk._paths.walkable_position(side - n * 0.25)
	var count := roundi(m.long / 0.62)
	for i in count:
		var node := MeshInstance3D.new()
		node.mesh = GEN.float_mesh()
		add_child(node)
		m.boom.append([node, (i + 0.5) / count])
	for end: float in [0.0, 1.0]: # (tied to a post on the bank, a stake in the river)
		var post := MeshInstance3D.new()
		post.mesh = GEN.stake_mesh()
		var p := m.tied + m.runs * m.long * end
		add_child(post)
		post.position = Vector3(p.x, (gen.surface_at(p) if end == 0.0 else _level(p)) + 0.18, p.y)
		m.boom.append([post, -1.0])
	_sway(m)


## The boom rides on the water, bellied a little by the current.
func _sway(m: Mill) -> void:
	for f: Array in m.boom:
		if float(f[1]) < 0.0:
			continue
		var s: float = f[1]
		var at := func(q: float) -> Vector2:
			return m.tied + m.runs * m.long * q - m.up * sin(q * PI) * (0.22 + 0.03 * sin(_time * 0.7 + q * 4.0))
		var p: Vector2 = at.call(s)
		var d: Vector2 = ((at.call(s + 0.05) as Vector2) - (at.call(s - 0.05) as Vector2)).normalized()
		(f[0] as Node3D).transform = Transform3D(Basis(Vector3(d.x, 0, d.y), Vector3.UP, Vector3(-d.y, 0, d.x)),
			Vector3(p.x, _level(p) + 0.03 + sin(_time * 1.3 + s * 9.0) * 0.012, p.y))


func _level(p: Vector2) -> float:
	return maxf(gen.settings.water_level, gen.water_at(p))


func _mill(b: PlacedBuilding) -> Mill:
	for m in _mills:
		if m.b == b:
			return m
	return null


## `b` (a mill or a camp) goes: the trunks lying there, or drifting to it, are
## given back as plain wood (the units).
func remove(b: PlacedBuilding) -> int:
	var gone: Array[Trunk] = []
	for t: Trunk in _camps.get(b, []):
		gone.append(t)
	_camps.erase(b)
	var m := _mill(b)
	if m != null:
		for t in _all:
			if t.mill == m and t.at in [At.HEAP, At.DRIFTS, At.BOOM] and not gone.has(t):
				gone.append(t)
		for part: Node in [m.wheel, m.gate]:
			if is_instance_valid(part):
				part.queue_free()
		for f: Array in m.boom:
			(f[0] as Node).queue_free()
		_mills.erase(m)
		for list: Array in _camps.values():
			for t in gone:
				list.erase(t)
	_memo.clear()
	for t in gone:
		_free(t)
	return gone.size() * Villagers.TRUNK_WOOD


func _free(t: Trunk) -> void:
	if t.boards != null:
		t.boards.queue_free()
		t.boards = null
	for m in _mills:
		m.heap.erase(t)
		m.pond.erase(t)
	for list: Array in _camps.values():
		list.erase(t)
	_all.erase(t)


func _works(m: Mill) -> bool:
	return is_instance_valid(m.b.node) and folk._standing(m.b) and not folk.stopped.has(m.b) \
		and not folk._crew_of(m.b).is_empty()


## Trunks at mill `m` and on their way to it.
func _due(m: Mill) -> int:
	var n := m.heap.size() + m.pond.size()
	for t in _all:
		if t.mill == m and t.at == At.DRIFTS:
			n += 1
	for w in folk._workers:
		if w.log.get("mill") == m and w.log.to in ["river", "mill"]:
			n += 1
	return n


## For the mill's panel: {logs: waiting, coming}.
func info(b: PlacedBuilding) -> Dictionary:
	var m := _mill(b)
	if m == null:
		return {}
	return {"logs": m.heap.size() + m.pond.size(), "coming": _due(m) - m.heap.size() - m.pond.size()}


## Trunks lying at camp `b` for the helpers.
func at_camp(b: PlacedBuilding) -> int:
	return (_camps.get(b, []) as Array).size()


## The next trunk for mill `b`'s sawyer: Worker.log, {} if none waits. Out of
## the water one is fetched first (`fetch`: from there).
func feed(b: PlacedBuilding) -> Dictionary:
	var m := _mill(b)
	if m == null:
		return {}
	var out := {"to": "saw", "mill": m, "stand": push_stand(b), "face": _flat(b.node.global_position)}
	for t in m.pond:
		if t.ease_t >= 1.0:
			out.merge({"trunk": t, "fetch": m.fetch, "wet": true})
			return out
	if m.heap.is_empty():
		return {}
	var top: Trunk = m.heap.back()
	out.merge({"trunk": top, "fetch": _deck_stand(m), "wet": false})
	return out


## ... and back on the deck, its sawyer called away.
func put_back(way: Dictionary) -> bool:
	var m: Mill = way.get("mill")
	if m == null or not _mills.has(m):
		return false
	var t: Trunk = way.trunk
	if t.boards != null:
		t.boards.queue_free()
		t.boards = null
	t.done = 0.0
	_heap(t, m.heap, m.deck, m.along, m)
	return true


# --- which way a trunk goes -----------------------------------------------------

## Where `w`, a woodcutter at a felled tree, takes its trunk: {to: "river" /
## "mill" / "trestle" (their own camp's) / "camp", stand, face, ...}; {}: no saw
## wants it, the tree is all cut up.
func way(w: Villagers.Worker) -> Dictionary:
	if not folk.wants_sawn():
		return {}
	var camp := w.workplace
	var reach := gen.settings.cell_size * REACH
	if not stay.has(camp):
		var best := {}
		var best_d := INF
		for m in _mills:
			if m.river < 0 or not _works(m) or _due(m) >= KEEP:
				continue
			var by := _shortest(w.pos, m, reach)
			if not by.is_empty() and float(by.drag) < best_d:
				best_d = by.drag
				best = by
		if not best.is_empty():
			return best
	if folk._saws_at(camp):
		for o in folk._workers:
			if o != w and o.log.get("camp") == camp and o.log.to == "trestle":
				return {}
		return {"to": "trestle", "camp": camp, "stand": folk.trestle_stand(camp), "face": folk._saw_spot(camp)}
	if stay.has(camp) or camp == null or not is_instance_valid(camp.node) or at_camp(camp) >= CAMP_KEEP \
			or not folk._workers.any(func(o: Villagers.Worker) -> bool: return o.job == Villagers.Job.HELPER):
		return {}
	var on := _way_on(camp, true)
	if on.is_empty():
		return {}
	var pile := _pile(camp)
	return {"to": "camp", "mill": on.mill, "camp": camp, "stand": folk._paths.walkable_position(pile + (w.pos - pile).normalized() * 0.6), "face": pile}


## The way from `p` to mill `m` with the least dragging by hand, at most `reach`:
## straight there, or to a bank the current runs to it from (and at the mill out
## of the water again). {to, mill, stand, face, drag, for a river: river, k}; {}.
func _shortest(p: Vector2, m: Mill, reach: float) -> Dictionary:
	var best := {}
	var walk := _walk(p, _deck_stand(m))
	if walk <= reach:
		best = {"to": "mill", "mill": m, "stand": _deck_stand(m), "face": _flat(m.deck), "drag": walk}
	if m.river < 0:
		return best
	var at := bank(gen, p, m.river, m.k - 6, reach)
	if at.is_empty():
		return best
	var drag := _walk(p, at[0]) + m.fetch.distance_to(push_stand(m.b))
	if drag < float(best.get("drag", INF)):
		best = {"to": "river", "mill": m, "stand": at[0], "face": at[1], "river": at[2], "k": at[3], "drag": drag}
	return best


## Where the helpers take a trunk from `camp`: _shortest to any mill, {} none
## (`more`: with room for another trunk besides those lying at the camps).
func _way_on(camp: PlacedBuilding, more := false) -> Dictionary:
	var best := {}
	var lying := 0
	if more:
		for list: Array in _camps.values():
			lying += list.size()
	for m in _mills:
		if not _works(m) or _due(m) + lying >= KEEP:
			continue
		var key := [camp, m]
		var known: Array = _memo.get(key, [0, {}])
		if Time.get_ticks_msec() > int(known[0]):
			known = [Time.get_ticks_msec() + MEMO_MS, _shortest(_pile(camp), m, gen.settings.cell_size * HAUL_REACH)]
			_memo[key] = known
		var by: Dictionary = known[1]
		if not by.is_empty() and float(by.drag) < float(best.get("drag", INF)):
			best = by
	return best


## Metres on foot from `a` to `b`, INF if there is no way.
func _walk(a: Vector2, b: Vector2) -> float:
	if a.distance_to(b) > gen.settings.cell_size * HAUL_REACH:
		return INF
	if not reaches(a, b):
		return INF
	var d := 0.0
	var here := a
	for p in folk._way(a, b):
		d += here.distance_to(p)
		here = p
	return d


## A way on foot at most this much longer than the straight line (times, plus
## metres) counts: not one all round a river's head.
const DETOUR := Vector2(1.5, 20.0)


func reaches(a: Vector2, b: Vector2, shut := PackedVector2Array()) -> bool:
	var most := a.distance_to(b) * DETOUR.x + DETOUR.y
	if folk.village.foot_paths.is_valid():
		return (folk.village.foot_paths.call() as WalkPaths).reaches_by(a, b, shut, most)
	return folk._paths.reaches_by(a, b, shut, most)


## Village.on_foot.
func _on_foot(land: Vector2, across: Vector2, shut: PackedVector2Array) -> bool:
	var home := folk.village.fire_pos
	return _known(home, land) and reaches(home, land, shut) \
		and (not _known(home, across) or reaches(home, across, shut))


## reaches as things stand, remembered a while for all within a few metres (a
## search that finds no way goes over the whole land).
func _known(home: Vector2, p: Vector2) -> bool:
	var key := Vector2i((p / 2.0).floor())
	var known: Array = _banks.get(key, [])
	if known.is_empty() or Time.get_ticks_msec() > int(known[1]):
		known = [reaches(home, p), Time.get_ticks_msec() + MEMO_MS]
		_banks[key] = known
	return known[0]


var _banks := {}


func _deck_stand(m: Mill) -> Vector2:
	return _stand_by(m.b, (GEN.LONG * -0.5 - 0.34) * m.way)


## Where the sawyer comes to with a trunk: before the bed's log end, so that it
## trails nearly in line with it.
func push_stand(b: PlacedBuilding) -> Vector2:
	return _stand_by(b, (GEN.LONG * -0.5 - 0.6) * _mill(b).way)


## Walkable ground before mill `b` (its landward side) at local `x`, or as near
## to it toward the mill's middle as there is some: never across the river.
func _stand_by(b: PlacedBuilding, x: float) -> Vector2:
	var xf := b.node.global_transform
	var best := Vector2.INF
	var best_d := INF
	for i in 7:
		for out: float in [0.16, 0.45, 0.75]:
			var want := _flat(xf * Vector3(x * (1.0 - i / 6.0), 0.0, GEN.DEEP * 0.5 + out))
			var at := folk._paths.walkable_position(want)
			var local := xf.affine_inverse() * Vector3(at.x, xf.origin.y, at.y)
			if local.z < GEN.DEEP * 0.4:
				continue # (behind it: the river, the other bank)
			var d := at.distance_to(want) * 3.0 + i * 0.35 + out
			if d < best_d:
				best_d = d
				best = at
	return best if best != Vector2.INF else folk._paths.walkable_position(_flat(xf * Vector3(0, 0, GEN.DEEP * 0.5 + 0.2)))


func can_haul() -> bool:
	for camp: PlacedBuilding in _camps:
		if _free_at(camp) != null and not _way_on(camp).is_empty():
			return true
	return false


## A trunk at `camp` no helper is on the way to fetch, null: none.
func _free_at(camp: PlacedBuilding) -> Trunk:
	var list: Array = _camps.get(camp, [])
	for i in range(list.size() - 1, -1, -1):
		var t: Trunk = list[i]
		if not folk._workers.any(func(w: Villagers.Worker) -> bool: return w.log.get("trunk") == t):
			return t
	return null


## The next trunk for a helper to haul: Worker.log, {} if there is none.
func take_haul(from: Vector2) -> Dictionary:
	var best := {}
	var best_d := INF
	for camp: PlacedBuilding in _camps:
		if not is_instance_valid(camp.node):
			continue
		var t := _free_at(camp)
		if t == null:
			continue
		var d := _pile(camp).distance_to(from)
		if d >= best_d:
			continue
		var on := _way_on(camp)
		if on.is_empty():
			continue
		best_d = d
		best = on.duplicate()
		best.trunk = t
		best.fetch = folk._paths.walkable_position(_pile(camp) + (from - _pile(camp)).normalized() * 0.6)
	return best


## `w` has a trunk by its end and drags it from now on: the one their way tells
## of, else (a woodcutter) their felled tree's, given as Timber.take_trunk did.
## False: gone.
func hook(w: Villagers.Worker, cut := {}) -> bool:
	var t: Trunk = w.log.get("trunk")
	if t == null:
		if cut.is_empty():
			return false
		t = Trunk.new()
		t.xf = cut.xf
		t.length = t.xf.basis.x.length()
		t.radius = t.xf.basis.y.length()
		t.bark = cut.bark
		_all.append(t)
		w.log["trunk"] = t
	elif not _all.has(t) or t.at not in [At.HEAP, At.BOOM]:
		return false
	for m in _mills:
		m.heap.erase(t)
		m.pond.erase(t)
	for list: Array in _camps.values():
		list.erase(t)
	t.at = At.DRAGGED
	t.ease_t = 1.0
	t.mill = null
	t.by = w
	var half := t.xf.basis.x * 0.5
	var a := t.xf.origin - half
	var b := t.xf.origin + half
	t.lead = 1.0 if _flat(b).distance_to(w.pos) < _flat(a).distance_to(w.pos) else -1.0
	t.nose = b if t.lead > 0.0 else a
	t.tail = _flat(a if t.lead > 0.0 else b)
	return true


## The trunk `way` tells of is let go of where it was dragged to. False: that
## place is gone.
func set_down(way: Dictionary) -> bool:
	var t: Trunk = way.get("trunk")
	if t == null or not _all.has(t):
		return true
	match String(way.to):
		"camp":
			var camp: PlacedBuilding = way.camp
			if not is_instance_valid(camp.node):
				return false
			var p := _pile(camp)
			var list: Array = _camps.get_or_add(camp, [])
			_heap(t, list, Vector3(p.x, gen.surface_at(p), p.y), camp.node.global_transform.basis.z.normalized(), null)
			return true
		"mill", "saw":
			return put_back(way)
	if not _mills.has(way.mill):
		return false
	# Rolled over the bank into the water, turning into the stream.
	t.at = At.DRIFTS
	t.by = null
	t.mill = way.mill
	t.river = way.river
	t.k = way.k
	var path := gen.river_paths[t.river]
	var dir := _stream(path, t.k)
	var on: Vector2 = way.face
	t.side = (on - path[int(t.k)]).dot(Vector2(-dir.y, dir.x))
	t.splash = true
	_ease(t, _lies(t, Vector3(on.x, _rest_y(t, on), on.y), Vector3(dir.x, 0, dir.y)),
		maxf(ROLL_TIME, _flat(t.xf.origin).distance_to(on) / 1.1), 0.0)
	t.rolls = true
	return true


## Trunk `t` on to the heap `list` at `at`: three below, two, one.
func _heap(t: Trunk, list: Array, at: Vector3, along: Vector3, m: Mill) -> void:
	if not list.has(t):
		list.append(t)
	var i := list.find(t)
	t.at = At.HEAP
	t.by = null
	t.mill = m
	var side := along.cross(Vector3.UP).normalized()
	var row := 0 if i < 3 else 1 if i < 5 else 2
	var col := i if i < 3 else i - 3 if i < 5 else 0
	var off := side * (col - (2 - row) * 0.5) * 0.36 + Vector3(0, t.radius + 0.3 * row, 0)
	_ease(t, _lies(t, at + off, along.rotated(Vector3.UP, sin(i * 2.7) * 0.06)), DOWN_TIME, 0.0)


## The trunk goes under the saw: `blade` where it cuts, `out` the way the boards
## go; `fixed`: it lies still over the blade's place (a trestle).
## Worker `w`, who has its front end in hand, does all of it (_heave), and then
## goes to `then` (INF: stays with the rear end). `bed`: how far before the blade
## the bed begins. Returns how long it takes (s).
func mount(t: Trunk, w: Villagers.Worker, blade: Vector3, out: Vector3, fixed: bool, bed: float, then := Vector2.INF) -> float:
	t.at = At.SAW
	t.by = w
	t.blade = blade + Vector3(0, t.radius, 0)
	t.out = out.normalized()
	t.fixed = fixed
	t.done = 0.0
	# (The end that came first goes in first.)
	var x := t.xf.basis.x.normalized()
	t.lead = 1.0 if x.dot(t.out) >= 0.0 else -1.0
	show_boards(t)
	var time := _plan(t, w, bed, then)
	_ease(t, _sawn_to(t), time, 0.0)
	t.lifts = true
	return time


## What is sawn off `t` so far, nothing at first (a saved game: again).
func show_boards(t: Trunk) -> void:
	t.boards = MeshInstance3D.new()
	t.boards.mesh = BuildingGen.mesh("mill_sawn")
	# (No outline: they are stretched from next to nothing, it would swell over
	# everything around.)
	if _bare == null:
		_bare = BuildingGen.material().duplicate()
		_bare.next_pass = null
	t.boards.material_override = _bare
	t.boards.visible = false
	add_child(t.boards)


## The mill's own: on its carriage.
func mount_mill(t: Trunk, w: Villagers.Worker, m: Mill) -> float:
	var xf := m.b.node.global_transform
	return mount(t, w, xf * Vector3(0, GEN.LOG_Y - GEN.LOG_R, 0), xf.basis.x * m.way, false, GEN.LONG * 0.5 - 0.12)


## The trunk is all boards.
func sawn(t: Trunk) -> void:
	_free(t)


## Where `t` lies with `done` of it sawn: up to the blade.
func _sawn_to(t: Trunk) -> Transform3D:
	var left := maxf(t.length * (1.0 - t.done), 0.02)
	var end := t.blade + (t.out * t.length * (0.5 - t.done) if t.fixed else Vector3.ZERO)
	return Transform3D(_basis(t.out * t.lead, left, t.radius), end - t.out * left * 0.5)


## Where the cut is now (map space): who saws goes along with it.
func cut_at(t: Trunk) -> Vector2:
	return _flat(t.blade) + (_flat(t.out) * t.length * (0.5 - t.done) if t.fixed else Vector2.ZERO)


func _saw(t: Trunk) -> void:
	var w := _sawyer(t)
	if w == null:
		return
	var time := (Villagers.MILL_TIME if w.job == Villagers.Job.SAWYER else Villagers.SAW_TIME)
	t.done = clampf(1.0 - w.timer * folk._work_speed(w) / time, 0.0, 1.0)
	if t.ease_t >= 1.0:
		t.xf = _sawn_to(t)
	var gone := t.length * t.done
	t.boards.visible = gone > 0.05
	if gone > 0.05:
		var end := t.blade + (t.out * t.length * (0.5 - t.done) if t.fixed else Vector3.ZERO)
		var fat := t.radius / GEN.LOG_R
		t.boards.transform = Transform3D(Basis(t.out * gone, Vector3.UP * fat, t.out.cross(Vector3.UP).normalized() * fat),
			end - Vector3(0, GEN.LOG_Y * fat, 0))


func _sawyer(t: Trunk) -> Villagers.Worker:
	for w in folk._workers:
		if w.log.get("trunk") == t:
			return w
	return null


# --- moving --------------------------------------------------------------------

func _process(delta: float) -> void:
	_time += delta
	for m in _mills:
		if not is_instance_valid(m.wheel):
			continue
		m.wheel.rotation.z = fposmod(m.wheel.rotation.z + m.turn * delta, TAU)
		var cuts := _all.any(func(t: Trunk) -> bool:
			return t.at == At.SAW and not t.fixed and t.done > 0.0 and t.done < 1.0 and _sawyer(t) != null and _sawyer(t).workplace == m.b)
		if cuts:
			var was := m.stroke
			m.stroke = fposmod(m.stroke + delta * STROKES * TAU, TAU)
			if fposmod(m.stroke - PI * 0.5, TAU) < fposmod(was - PI * 0.5, TAU): # (from the top, down again)
				folk.sawed.emit(_flat(m.gate.global_position), true)
		m.gate.position = Vector3(0, sin(m.stroke) * 0.09, 0)
		_sway(m)
	for t: Trunk in _all.duplicate():
		if t.ease_t < 1.0:
			t.ease_t = minf(t.ease_t + delta / t.ease_time, 1.0)
			var s := smoothstep(0.0, 1.0, t.ease_t)
			var len := lerpf(t.from.basis.x.length(), t.goal.basis.x.length(), s)
			var q := t.from.basis.orthonormalized().get_rotation_quaternion().slerp(t.goal.basis.orthonormalized().get_rotation_quaternion(), s)
			t.xf = Transform3D(Basis(q) * Basis.from_scale(Vector3(len, t.radius, t.radius)),
				t.from.origin.lerp(t.goal.origin, s) + Vector3(0, sin(t.ease_t * PI) * t.arc, 0))
			if t.rolls:
				_roll(t, s)
			elif t.lifts:
				_heave(t)
			if t.splash and t.ease_t > 0.7:
				t.splash = false
				folk._burst_at(t.goal.origin, Villagers.BIT_SPLASH, 12)
		match t.at:
			At.DRAGGED:
				_drag(t, delta)
			At.DRIFTS:
				if t.ease_t >= 1.0:
					_drift(t, delta)
			At.BOOM:
				_wait(t, delta)
			At.SAW:
				_saw(t)
	var mm := _mmi.multimesh
	if mm.instance_count != _all.size():
		mm.instance_count = _all.size()
	for i in _all.size():
		mm.set_instance_transform(i, _all[i].xf)
		mm.set_instance_custom_data(i, _all[i].bark)
	_shades()


## The dark under each trunk (afloat: a light rim): where it lies, or how high over the ground it is.
func _shades() -> void:
	var mm := _shade.multimesh
	if mm.instance_count != _all.size():
		mm.instance_count = _all.size()
	for i in _all.size():
		var t := _all[i]
		var c := t.xf.origin
		var half := t.xf.basis.x * 0.5
		var a := _under(_flat(c - half))
		var b := _under(_flat(c + half))
		var mid := (a + b) * 0.5
		var off := clampf((c.y - t.radius - mid.y) / 0.9, 0.0, 1.0)
		var x := b - a
		var z := x.cross(Vector3.UP).normalized()
		var wet := t.at in [At.BOOM, At.DRIFTS, At.DRAGGED] and afloat(gen, _flat(c), 0.06)
		var wide := t.radius * (2.5 if wet else 3.0)
		mm.set_instance_transform(i, Transform3D(Basis(x * (1.06 if wet else 1.12 if x.length() > 0.01 else 0.0), Vector3.UP, z * wide), mid + Vector3(0, 0.045, 0)))
		# (Up on the mill its deck is under it, not the ground.)
		var dark := 0.0 if t.at == At.SAW and not t.fixed and t.ease_t > 0.85 else lerpf(0.62, 0.3, off)
		# (Afloat: no shadow, it would hover - the water's light rim round it.)
		mm.set_instance_color(i, Color(0.42, 0.5, 0.5, 0.34 + 0.08 * sin(_time * 1.6 + i)) if wet else Color(0.03, 0.03, 0.025, dark))


## The ground, or the water over it, at `p`.
func _under(p: Vector2) -> Vector3:
	var y := gen.surface_at(p)
	return Vector3(p.x, maxf(y, _level(p)) if gen.is_water(p) else y, p.y)


## How high the middle of `t` is, lying on the ground or afloat at `p`.
func _rest_y(t: Trunk, p: Vector2) -> float:
	var y := gen.surface_at(p) + t.radius * 0.8
	return maxf(y, _level(p) + _draught(t)) if gen.is_water(p) else y


## Rolling: both ends on the ground all the way down, turning over as it goes.
func _roll(t: Trunk, s: float) -> void:
	var c := _flat(t.xf.origin)
	var x := t.xf.basis.x
	var half := Vector2(x.x, x.z).normalized() * t.length * 0.5
	var a := Vector3(c.x - half.x, _rest_y(t, c - half), c.y - half.y)
	var b := Vector3(c.x + half.x, _rest_y(t, c + half), c.y + half.y)
	var turns := roundf(t.from.origin.distance_to(t.goal.origin) / (t.radius * TAU)) * TAU
	var way := signf((b - a).cross(Vector3.UP).dot(t.goal.origin - t.from.origin))
	var on := (a + b) * 0.5
	# (Out of the hands that held it: down from where it hung.)
	on.y = lerpf(t.from.origin.y, on.y, smoothstep(0.0, 0.15, t.ease_t))
	t.xf = Transform3D(_basis(b - a, t.length, t.radius) * Basis(Vector3.RIGHT, -turns * s * way), on)


## How `w` gets `t` up, all of it with their own hands: the front end on to the
## bed's end, along the trunk to the other end, that one up, round until it lies
## in line, and on to the blade. Returns how long (s).
func _plan(t: Trunk, w: Villagers.Worker, bed: float, then: Vector2) -> float:
	var goal := _sawn_to(t)
	var out := _flat(t.out).normalized()
	var front := goal.origin + t.out * t.length * 0.5
	var rest := _flat(front) - out * (bed - 0.04)
	var side := out.orthogonal()
	if side.dot(w.pos - _flat(t.blade)) < 0.0:
		side = -side
	var h := {"y": goal.origin.y, "out": out, "side": side, "rest": rest, "front": _flat(front), "p0": w.pos, "nose": t.nose,
		"p1": rest - out * 0.16 + side * BESIDE, "then": then}
	t.tail = _flat(t.xf.origin - t.xf.basis.x * 0.5 * t.lead)
	# (Where its tail comes to lie as the front is brought there: _trail.)
	var tail := t.tail
	for i in 21:
		var n := _nose_at(h, i / 20.0)
		tail = _trail(tail, Vector2(n.x, n.z), t.length)
	h["tail"] = tail
	var away := (tail - rest).normalized()
	h["p2"] = tail + away * AT_END
	h["turn"] = away.angle_to(-out)
	var times := [
		maxf((h.p1 as Vector2).distance_to(w.pos) / MOUNT_PACE, 0.7),
		(h.p2 as Vector2).distance_to(h.p1) / MOUNT_PACE,
		BEND_TIME, BEND_TIME * 1.4,
		absf(h.turn) * (t.length + AT_END) / MOUNT_PACE,
		rest.distance_to(_flat(front)) / PUSH_PACE,
		0.0 if then == Vector2.INF else then.distance_to(_flat(goal.origin) - out * (t.length * 0.5 + AT_END)) / MOUNT_PACE]
	h["times"] = times
	t.heave = h
	var all := 0.0
	for x: float in times:
		all += x
	return all


## The front end in their hands, `u` of the way to the bed.
static func _nose_at(h: Dictionary, u: float) -> Vector3:
	var nose: Vector3 = h.nose
	var rest: Vector2 = h.rest
	return Vector3(lerpf(nose.x, rest.x, u), lerpf(nose.y, h.y, smoothstep(0.35, 1.0, u)), lerpf(nose.z, rest.y, u))


static func _trail(tail: Vector2, nose: Vector2, long: float) -> Vector2:
	var away := tail - nose
	return nose + (away.normalized() if away.length() > 0.01 else Vector2.RIGHT) * long


## Where who pushes the trunk stands, `rear` its rear end: behind it - and beside
## the bed once that end is over it.
func _push_at(t: Trunk, rear: Vector2) -> Vector2:
	var h := t.heave
	var out: Vector2 = h.out
	var over := smoothstep(-0.3, 0.0, (rear - (h.rest as Vector2)).dot(out))
	return rear - out * AT_END + (h.side as Vector2) * BESIDE * lerpf(0.5, 1.0, over)


## Heaved up (_plan): worker and trunk move as one.
func _heave(t: Trunk) -> void:
	var h := t.heave
	var w := t.by
	var times: Array = h.times
	var now := t.ease_t * t.ease_time
	var k := 0
	while k < times.size() - 1 and now > float(times[k]):
		now -= float(times[k])
		k += 1
	var u := clampf(now / maxf(times[k], 0.001), 0.0, 1.0)
	var out: Vector2 = h.out
	var rest: Vector2 = h.rest
	var front := Vector3(rest.x, h.y, rest.y)
	var p1: Vector2 = h.p1
	var p2: Vector2 = h.p2
	var at := p2
	var pose := Villagers.Heave.WALK
	var bent := 0.0
	var tail: Vector2 = h.tail
	var low := _rest_y(t, tail)
	var rear := Vector3(tail.x, low, tail.y)
	match k:
		0: # the front end up on to the bed
			at = (h.p0 as Vector2).lerp(p1, u)
			front = _nose_at(h, u)
			t.tail = _trail(t.tail, _flat(front), t.length)
			rear = Vector3(t.tail.x, _rest_y(t, t.tail), t.tail.y)
		1: # along it to the other end
			var by := (p2 - p1).orthogonal().normalized()
			if by.dot(p1 - rest) < 0.0:
				by = -by
			at = p1.lerp(p2, u) + by * sin(u * PI) * 0.16
		2: # down to it
			pose = Villagers.Heave.BEND
			bent = u
		3: # up with it
			pose = Villagers.Heave.BEND
			bent = 1.0 - u
			rear.y = lerpf(low, h.y, smoothstep(0.1, 1.0, u))
		4: # round, until it lies in line
			var a := (tail - rest).rotated(float(h.turn) * u)
			at = rest + a + a.normalized() * AT_END + (h.side as Vector2) * BESIDE * 0.5 * u
			rear = Vector3(rest.x + a.x, h.y, rest.y + a.y)
		5, 6: # on to the blade
			var goal := h.front as Vector2
			var on := rest.lerp(goal, u if k == 5 else 1.0)
			front = Vector3(on.x, h.y, on.y)
			var r := on - out * t.length
			rear = Vector3(r.x, h.y, r.y)
			at = _push_at(t, r)
			pose = Villagers.Heave.PUSH
			if k == 6 and (h.then as Vector2) != Vector2.INF:
				pose = Villagers.Heave.WALK
				at = at.lerp(h.then, u)
	var x := (front - rear).normalized()
	t.xf = Transform3D(_basis(x * t.lead, t.length, t.radius), front - x * t.length * 0.5)
	if w == null or w.log.get("trunk") != t:
		return
	var step := at - w.pos
	w.heave = pose
	w.bent = bent
	if pose != Villagers.Heave.WALK:
		w.face = _flat(front)
	elif step.length() > 0.002:
		w.face = at + step.normalized()
	folk._place(w, at)
	if t.ease_t >= 1.0:
		w.heave = Villagers.Heave.NONE


## Who saws at a mill keeps to the trunk's rear end, pushing it on.
func push_on(t: Trunk) -> Vector2:
	return _push_at(t, _flat(t.blade) - _flat(t.out).normalized() * t.length * (1.0 - t.done))


## The deck of a mill, if `p` is on one (else far down).
func floor_at(p: Vector2) -> float:
	for m in _mills:
		if not is_instance_valid(m.b) or not is_instance_valid(m.b.node):
			continue
		var xf := m.b.node.global_transform
		var at := xf.affine_inverse() * Vector3(p.x, xf.origin.y, p.y)
		if absf(at.x) < GEN.LONG * 0.5 and absf(at.z) < GEN.DEEP * 0.5:
			return xf.origin.y + GEN.FLOOR
	return -INF


func _ease(t: Trunk, goal: Transform3D, time: float, arc: float) -> void:
	t.from = t.xf
	t.goal = goal
	t.ease_time = time
	t.ease_t = 0.0
	t.arc = arc
	t.rolls = false
	t.lifts = false


## `t` lying at `at`, along `along` - the way round that turns it least.
func _lies(t: Trunk, at: Vector3, along: Vector3) -> Transform3D:
	var x := along.normalized()
	return Transform3D(_basis(x if x.dot(t.xf.basis.x) >= 0.0 else -x, t.length, t.radius), at)


static func _basis(x: Vector3, long: float, r: float) -> Basis:
	x = x.normalized()
	var z := x.cross(Vector3.UP).normalized()
	return Basis(x * long, z.cross(x) * r, z * r)


## How far over the water's level a floating trunk's middle is: most of it under.
static func _draught(t: Trunk) -> float:
	return t.radius * -0.5


## Behind who drags it: the front end off the ground, the other trailing.
func _drag(t: Trunk, delta: float) -> void:
	var w := t.by
	if w == null or not folk._workers.has(w) or w.log.get("trunk") != t:
		# (Let go of, whatever became of them: it is plain wood there.)
		var p := _flat(t.xf.origin)
		_free(t)
		folk.storage.deposit("wood", Villagers.TRUNK_WOOD, folk._paths.walkable_position(p), null, true)
		return
	var back := (t.tail - w.pos).normalized()
	var want := w.pos + back * BEHIND
	var hand := Vector3(want.x, gen.walk_at(w.pos) + HANG, want.y)
	t.nose = t.nose.move_toward(hand, delta * 3.0) if t.nose.distance_to(hand) > 0.05 else hand
	var nose := _flat(t.nose)
	var away := t.tail - nose
	t.tail = nose + (away.normalized() if away.length() > 0.01 else Vector2.RIGHT) * t.length
	var low := _rest_y(t, t.tail)
	var tail := Vector3(t.tail.x, low, t.tail.y)
	var x := (t.nose - tail) * t.lead
	t.xf = Transform3D(_basis(x, t.length, t.radius), (t.nose + tail) * 0.5)


static func _stream(path: PackedVector2Array, k: float) -> Vector2:
	var i := int(k)
	return (path[mini(i + 3, path.size() - 1)] - path[clampi(i - 2, 0, path.size() - 2)]).normalized()


func _drift(t: Trunk, delta: float) -> void:
	var m := t.mill
	var path := gen.river_paths[t.river]
	if t.river != m.river and t.k >= path.size() - 2:
		var next: Array = joins(gen)[t.river]
		t.river = next[0]
		t.k = next[1]
		t.side = 0.0
		path = gen.river_paths[t.river]
	var i := clampi(int(t.k), 0, path.size() - 2)
	t.k += delta * SPEED / maxf(path[i].distance_to(path[i + 1]), 0.05)
	i = clampi(int(t.k), 0, path.size() - 2)
	# Near the boom: along it to its place.
	if t.river == m.river and (path[i] - m.tied).dot(m.up) < _berth_off(t) + 4.2 and i > m.k - 24:
		t.at = At.BOOM
		m.pond.append(t)
		return
	var dir := _stream(path, t.k)
	t.side = move_toward(t.side, 0.0, delta * 0.12)
	var p := path[i].lerp(path[i + 1], clampf(t.k - i, 0.0, 1.0)) + Vector2(-dir.y, dir.x) * t.side
	_float(t, p, dir.rotated(sin(t.k * 0.11 + t.length * 9.0) * 0.3), delta, SPEED * 1.5)


static func _berth_off(t: Trunk) -> float:
	return t.length * 0.5


## Held by the boom: side by side, noses against it; as one is pulled out the
## next ones move up.
func _wait(t: Trunk, delta: float) -> void:
	var m := t.mill
	var i := m.pond.find(t)
	if i < 0:
		return
	var along := minf(m.first + i * 0.5, m.long - 0.2)
	var nose := m.tied + m.runs * along - m.up * sin(along / m.long * PI) * 0.22 + m.up * 0.14
	var to := nose + m.up * t.length * 0.5
	var far := _flat(t.xf.origin).distance_to(to)
	_float(t, to, m.up.rotated(sin(i * 2.3 + 1.0) * 0.07 + sin(_time * 0.5 + i) * 0.02), delta, SPEED if far > 0.6 else SPEED * 0.6)


## Afloat: on to `to` at most `speed` m/s, turning slowly to lie along `dir`.
func _float(t: Trunk, to: Vector2, dir: Vector2, delta: float, speed: float) -> void:
	var p := _flat(t.xf.origin).move_toward(to, speed * delta)
	var x := t.xf.basis.x.normalized()
	var want := Vector3(dir.x, 0, dir.y)
	if want.dot(x) < 0.0:
		want = -want
	x = x.slerp(want, 1.0 - exp(-0.9 * delta)) if x.dot(want) < 0.9999 else want
	x.y = 0.0
	t.xf = Transform3D(_basis(x, t.length, t.radius),
		Vector3(p.x, _rest_y(t, p) + sin(_time * 1.1 + t.length * 20.0) * 0.015, p.y))


## Where camp `b`'s trunks lie: past the end of its log heap.
func _pile(b: PlacedBuilding) -> Vector2:
	var x := b.node.global_transform.basis.x
	return _flat(b.node.global_position) + Vector2(x.x, x.z) * 2.15


## Whether a trunk lies on camp `b`'s trestle.
func on_trestle(b: PlacedBuilding) -> bool:
	return folk._workers.any(func(w: Villagers.Worker) -> bool:
		return w.saws and w.workplace == b and w.log.get("to") == "trestle")


static func _flat(v: Vector3) -> Vector2:
	return Vector2(v.x, v.z)
