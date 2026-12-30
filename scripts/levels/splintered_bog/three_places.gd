extends Node3D
## The look of three places on Splintered Bog (Chapter II), over the
## settlements the Land plans there (LandSettings.places), and what makes life
## hard at each:
##   Quarry      its stone comes out of the rock wall behind it: a stepped cut,
##               scaffold, crane, blocks. A sett of Badgehorns lies near by
##               (SETT): by night they come for whoever is out.
##   Watchtower  the home village (LandSettings.town_*): those who fled live
##               crowded in the old tower, its hall, with a few tents by the
##               fire. The tower is seen across the dark map from the start;
##               once the place is the player's it sees far round, its beacon
##               burns at night, and soldiers can climb it
##   Refuge      more people than beds: tents, lean-tos and carts, before the
##               wall too. Who has no bed sleeps there, out of the fire's
##               light, where the Stingers find them
## A tent nobody needs any more is taken down.
##
## For the story (free play needs none of it): the Quarry can be lost at
## first (set_lost), its people gone and the beasts' den in its yard; won
## back, its other sett comes to live near by as in free play. And the
## Watchtower is not the player's until he gets there: shut_home as the story
## starts, people_come_out once he is there.
##
## A child of the Land: lays itself on every map it makes (Land.generated).
## Every spot is counted from its place's middle (map metres), so a place that
## moves (LandSettings.places `at`) takes all of it along: each spot goes to
## free ground near by, the cut to the rock wall behind the quarry, a den to
## wild ground round about.

const THINGS := preload("res://scripts/levels/splintered_bog/place_things.gd")
const PLACES := preload("res://scripts/core/village/places.gd")
const OLD_TOWER := preload("res://scripts/levels/splintered_bog/old_tower.gd")
const CUT_SHADER := preload("res://shaders/quarry_cut.gdshader")
const UNIT := 9.8 / 6.0 * 1.1
const VIEW := deg_to_rad(30.0)
## The last beast of those holding the lost Quarry's yard is dead or gone.
signal quarry_free

## All below is counted from the place's middle.
## Lost: the den in the Quarry's yard and what lies about there.
const YARD_DEN := Vector2(-4.55, -3.78)
## The colony in and round the yard (Badgehorns.add_colony): many small
## ones (the user, 2026-12-20).
const YARD_COLONY := {"reach": 12.0, "setts": 5, "each": 3, "young": 1, "size": "small"}
## Those along the road from the Quarry to the Refuge, which is always risky:
## one gets by at the right moment, and where a sett is wiped out others move
## in after two evenings (the user, 2026-12-20: pushed back, never cleared for
## good). From where to where, from the Quarry's middle: so laid that no way
## past keeps 3 m off them all (light sleepers hear as far as 4.2 m). Look
## again if the ground or the road there changes: the dens shift with it.
const ROAD_COLONY := {"setts": 5, "each": 3, "young": 1, "size": "small", "back": 2}
const ROAD_FROM := Vector2(32.8, -4.6)
const ROAD_TO := Vector2(80.4, -9.2)
const WRECKS := [["cart", Vector2(-7.95, 0.52), 140, 1.1], ["bundle", Vector2(-5.95, 2.12), 30, 1.0],
	["bundle", Vector2(1.85, -5.68), 70, 1.0], ["sledge", Vector2(-0.55, -5.88), 80, 1.0]]
## A den keeps this far off the other places and the home fire.
const DEN_CLEAR := 32.0

## To the camera, and to the right on the screen (map).
const DOWN := Vector2(0.5, 0.866)
const RIGHT := Vector2(0.866, -0.5)

## The Quarry: the cut's middle along the wall, its width (m); the den of the
## Badgehorns and how many.
const CUT := Vector2(-0.95, -11.78)
const CUT_WIDE := 8.6
const CUT_STEP := 0.72
const SETT := Vector2(21.95, -9.6) # (off the road)
## The tunnel mouth: so far beside the cut's middle (m, + right on the
## screen), at the wall's foot - the first clear of the place's buildings.
const TUNNEL_AT := [-6.2, 7.4, -8.0, 9.0, -10.0]
const SETT_OF := 3
const SETT_SIZE := "small"
## [kind, right, down (m from the cut's middle on the screen), turn, size, solid]
const QUARRY := [
	["scaffold", 4.6, 1.3, -14, 1.0, 0.9], ["crane", -3.4, 3.6, 30, 1.0, 1.0],
	["blocks", 1.0, 4.4, 8, 1.0, 0.8], ["blocks", 3.1, 5.2, -14, 0.9, 0.8], ["sledge", -0.9, 6.2, 24, 1.0, 0.7],
	["blocks", 6.4, 3.6, 20, 0.85, 0.7],
]

## The Watchtower: where the old tower stands, the stumps of its yard wall
## [right, down, turn], how far it is seen when not the player's and how far
## it sees when it is; its tents (as TENTS), by the fire's light, each for
## one who has no bed in the tower, and what else lies about.
const TOWER := Vector2(-4.0, -6.93) # (its door to the fire)
const STUMPS := [[-6.6, 0.8, 78], [-5.8, 5.0, 40], [7.2, -1.0, -82], [6.8, 4.4, -48]]
const HALL_ROOM := 5.0 # (kept free round it)
const COMING_OUT := 0.3 # (s between two who step out of it)
const TOWER_SEEN := 5.0
const TOWER_SEES := 44.0
## Two of them down the hill, nearer the Last Watch ("low": not level with the
## fire; the user, 2026-12-21: not all at the bottom of the tower).
## (All just outside the Last Watch's circle on the fire's side, 2.5-4 m out:
## the run to the stones is short when a tent is broken; the user, 2026-12-21.)
const HOME_TENTS := [[Vector2(-16.5, 17.1), 34, "low"], [Vector2(-20.2, 10.6), 40, "low"],
	[Vector2(-16.0, 20.9), 50, "low"], [Vector2(-16.6, 12.9), 20, "low"], [Vector2(-16.5, 24.7), 14, "low"]]
const HILL_TENTS := preload("res://scripts/levels/splintered_bog/hill_tents.gd")
const LAST_WATCH := preload("res://scripts/levels/splintered_bog/last_watch.gd")
## (Round the tower's yard - from its middle, across and down the screen: the
## hill has no fire of its own, the circle's is the place's; the user,
## 2026-12-21.)
const HOME_CAMP := [["cart", Vector2(-4.5, 1.0), 70, 1.1, 0.7], ["bundle", Vector2(-2.5, 2.6), 30, 1.0, 0.0],
	["bundle", Vector2(3.2, 1.6), -20, 1.0, 0.0], ["bundle", Vector2(-4.0, -0.8), 60, 1.1, 0.0],
	["line", Vector2(0.8, 3.8), -18, 1.0, 0.0], ["firewood", Vector2(4.2, -0.6), 50, 1.0, 0.4]]

## The Refuge: tents by those who have no bed (a spot each), in the town and
## before the wall; and what else stands about, in the town and out. [kind, at, turn, size, solid]
const TENTS := [
	[Vector2(10.79, 0.47), -30], [Vector2(-4.01, 9.87), 20], [Vector2(0.99, -7.13), 30], [Vector2(12.79, -9.73), 10],
	[Vector2(-0.61, 12.47), -12], [Vector2(8.19, -4.13), 20], [Vector2(16.59, -4.53), -36], [Vector2(-7.81, 12.67), 64],
]
const CAMP := [
	["lean_to", Vector2(2.79, 8.27), 18, 1.0, 0.8], ["lean_to", Vector2(10.39, 6.67), -10, 1.0, 0.8],
	["tent", Vector2(-3.21, 15.67), 34, 1.0, 0.9], ["tent", Vector2(-7.41, 8.87), 48, 1.0, 0.9],
	["tent", Vector2(2.79, 15.07), 8, 1.0, 0.9], ["tent", Vector2(6.79, 14.47), -24, 0.95, 0.9], ["lean_to", Vector2(17.19, -2.13), -40, 0.95, 0.8],
	["bundle", Vector2(4.59, 8.07), 0, 1.1, 0.0],
	["bundle", Vector2(9.59, 3.27), 30, 1.0, 0.0], ["bundle", Vector2(5.99, -2.53), -20, 1.0, 0.0],
	["bundle", Vector2(14.99, -0.13), 50, 1.0, 0.0], ["cart", Vector2(-9.81, 5.87), 60, 1.1, 0.7],
	["cart", Vector2(4.79, 12.07), -30, 1.1, 0.7], ["cart", Vector2(11.79, 3.27), 15, 1.0, 0.7],
	["bundle", Vector2(-5.51, 11.47), 10, 1.0, 0.0], ["bundle", Vector2(0.99, 14.67), 40, 1.1, 0.0],
	["bundle", Vector2(-9.41, 10.47), 80, 1.0, 0.0], ["line", Vector2(-1.21, 8.97), -24, 1.0, 0.0],
	["line", Vector2(7.19, 7.47), 12, 1.0, 0.0], ["line", Vector2(15.19, -5.13), 30, 0.95, 0.0],
	["firewood", Vector2(-2.01, 17.47), 60, 1.0, 0.4], ["drying_rack", Vector2(-5.81, 15.27), 40, 1.0, 0.4],
]
## Their cooking fires: burning by day; nobody has the wood to keep them
## through the night.
const COOKFIRES := [Vector2(-5.21, 12.07), Vector2(3.19, 12.67)]

var land: Land
var _gen: LandGenerator
var _rng := RandomNumberGenerator.new()
var _mat: Material
var _solid: Array[PackedVector2Array] = []
var _clear: Array = [] # no trees: [middle, radius]
var _marks := PackedVector3Array() # no grass: x, z, radius
var _cloths: Array = []
## The tents for those without a bed: [node, spot they sleep at, its ground,
## whose (title)].
var _tents: Array = []
## Small loose things that give way to a building (the user's word on the
## tower's ground, 2026-12-22: "it looks very buildable so it should be
## buildable"): [node, ground]. Not in the slot search's footprints; a site
## laid over one takes it away (_give_way).
var _loose: Array = []
const LOOSE := ["stump", "cart", "bundle", "firewood", "line", "drying_rack", "sledge"]
## Kept open before the tower's door (m): no building on it.
const DOOR_KEEP := 1.3
var _hooked := {} # Construction -> true (site_started connected)
var _fires: Array[WatchFire] = []
var _beacon: WatchFire
var _tower: OLD_TOWER
var _tunnel := Vector2.INF
## Places lost (title -> true), what lies about there (nodes), the colony in
## the Quarry's yard.
var _lost := {}
var _wrecks := {}
var _yard_sett: Object
var _won_back := false
var _near_sett: Object
var _road: Object # (Badgehorns.Colony along the road)
## The Watchtower is not the player's yet (shut_home).
var _shut := false
var _look_in := 0.0
var _t := 0.0


func _enter_tree() -> void:
	land = get_parent() as Land
	# The Watchtower has no fire of its own: the Last Watch's in the circle is
	# its (the user, 2026-12-21: "protective circles becomes their central
	# fire"). Its rules are the home fire's (Land.home_fire_at); the look is
	# the Last Watch's own small fire (last_watch.gd follows it once ours).
	land.home_fire_at = LAST_WATCH.spot(LAST_WATCH.FIRE)
	land.generated.connect(func(_s: Dictionary) -> void: build())


## The place `title`: one of the Village's, or the home village put as one.
func _place_of(title: String) -> Dictionary:
	var v := land.village()
	if title == land.settings.town_title and v.hearth_cell >= 0:
		return {"title": title, "center": v.center, "ids": v.plan_ids, "buildings": v.buildings, "joined": true}
	for pl in land.village().places:
		if pl.title == title:
			return pl
	return {}


func build() -> void:
	if land.central_fire():
		land.central_fire().visible = false # (the rules only: the look is the Last Watch's)
	var old := get_node_or_null("HillTents")
	if old:
		remove_child(old) # (its name for the new one at once)
		old.queue_free()
	for c in get_children():
		c.queue_free()
	_cloths.clear()
	_tents.clear()
	_loose.clear()
	_fires.clear()
	_beacon = null
	_tower = null
	_wrecks.clear()
	_yard_sett = null
	_near_sett = null
	_road = null
	_won_back = false
	_gen = land.generator
	_rng.seed = hash("three places")
	_mat = BuildingGen.material()
	for what: Array in [["Quarry", _quarry], ["Watchtower", _watchtower], ["Swamp Village", _refuge]]:
		var pl := _place_of(what[0])
		if pl.is_empty():
			continue
		_solid.clear()
		_clear.clear()
		_marks.clear()
		(what[1] as Callable).call(pl)
		_settle_in()
	for title: String in _lost:
		_lose.call_deferred(title)
	_setts.call_deferred()
	_road_beasts.call_deferred()


## Trees and grass off the ground of what was laid down, the dirt painted,
## the walkers' ways round it (as neskons_village.gd).
func _settle_in() -> void:
	if _clear.is_empty():
		return
	var village := land.village()
	var box := Rect2(_clear[0][0], Vector2.ZERO)
	for c: Array in _clear:
		box = box.merge(Rect2(c[0] - Vector2.ONE * float(c[1]), Vector2.ONE * float(c[1]) * 2.0))
	village.deco_footprints.append_array(_solid)
	for s in _solid:
		if not _loose.any(func(l: Array) -> bool: return l[1] == s):
			_foot(s, true)
	village.clear_spots.append_array(_clear)
	var clear := _clear.duplicate()
	var marks := _marks.duplicate()
	var solid := _solid.duplicate()
	land.overlay.repaint(box.grow(2.0), true)
	Vegetation.hide_instances(land.get_node("Props"), box, func(p: Vector2) -> bool:
		return clear.any(func(c: Array) -> bool: return p.distance_to(c[0]) < c[1]))
	Vegetation.hide_instances(land.get_node("Grass"), box, func(p: Vector2) -> bool:
		for k in marks:
			if Vector2(k.x, k.y).distance_to(p) < k.z:
				return true
		return solid.any(func(s: PackedVector2Array) -> bool: return Geometry2D.is_point_in_polygon(p, s)))
	land._refresh_paths(box.grow(1.0))


## A site laid over small loose things (_loose): they are cleared away.
func _give_way(b: PlacedBuilding) -> void:
	if b == null or b.footprint.size() < 3:
		return
	for l: Array in _loose.duplicate():
		if Geometry2D.intersect_polygons(b.footprint, l[1]).is_empty():
			continue
		_loose.erase(l)
		land.village().deco_footprints.erase(l[1])
		if is_instance_valid(l[0]):
			(l[0] as Node).queue_free()


## A tent's or a thing's footprint the slot search keeps off (it tests the
## cells' cliff_footprints, not deco_footprints): no hut ordered onto a tent.
## Added or taken away again; the cells it touches search their slots anew.
func _foot(shape: PackedVector2Array, add: bool) -> void:
	var ids := {}
	var mid := Vector2.ZERO
	for q in shape:
		mid += q
		ids[_gen.cell_at(q)] = true
	ids[_gen.cell_at(mid / maxf(shape.size(), 1))] = true
	for id: int in ids:
		if id < 0:
			continue
		var feet: Array = _gen.cliff_footprints.get_or_add(id, [])
		if add:
			feet.append(shape)
		else:
			feet.erase(shape)
			if feet.is_empty():
				_gen.cliff_footprints.erase(id)
		land.village().forget_slots(_gen.cells[id])


func _mesh(mesh: ArrayMesh, at: Vector3, yaw: float, k: float, parent: Node3D = self) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = _mat
	mi.transform = Transform3D(Basis(Vector3.UP, yaw).scaled(Vector3.ONE * UNIT * k), at)
	parent.add_child(mi)
	return mi


func _thing(kind: String, p: Vector2, yaw: float, k: float, solid: float) -> MeshInstance3D:
	var xf := Transform3D(Basis(Vector3.UP, yaw).scaled(Vector3.ONE * UNIT * k), Vector3(p.x, _gen.surface_at(p) - 0.03, p.y))
	var mesh := THINGS.make(kind, _rng.randi())
	if kind not in ["scaffold", "tunnel"]: # (those lean on the wall, stiff)
		mesh = land.village()._drape(mesh, xf)
	var mi := _mesh(mesh, xf.origin, yaw, k)
	mi.name = kind
	if solid > 0.0:
		_solid.append(Village._circle(p, solid))
		if LOOSE.has(kind):
			_loose.append([mi, _solid[-1]])
	_clear.append([p, 1.8])
	_clear.append([p + DOWN * 2.2, 1.8]) # (nor a crown before it)
	_marks.append(Vector3(p.x, p.y, maxf(solid, 0.5 * k)))
	if kind == "line":
		for i in 4:
			var t := (i + 0.6) / 4.4
			var c := _mesh(THINGS.make("cloth", _rng.randi()), Vector3.ZERO, 0.0, 1.0 / UNIT, mi)
			c.position = Vector3(lerpf(-0.8, 0.88, t), 0.65 - sin(t * PI) * 0.07, 0)
			_cloths.append([c, _rng.randf() * TAU])
	return mi


## Round a broken tent no grass stands (m): its spill shows.
const TRAMPLED := 2.8
## A tent the night's beasts broke (hill_tents.gd): it stays down, as one.
func break_tent(node: MeshInstance3D) -> void:
	if not is_instance_valid(node):
		return
	var xf := node.global_transform
	xf.basis = Basis(Vector3.UP, xf.basis.get_euler().y).scaled(Vector3.ONE * xf.basis.get_scale().x)
	node.scale = Vector3.ONE * xf.basis.get_scale().x
	node.mesh = land.village()._drape(THINGS.make("tent_down_bd", hash(Vector2i(xf.origin.x * 10.0, xf.origin.z * 10.0))), xf)
	# Trampled flat round it: no grass or reeds over what was thrown out.
	var at := Vector2(xf.origin.x, xf.origin.z)
	var box := Rect2(at - Vector2.ONE * TRAMPLED, Vector2.ONE * TRAMPLED * 2.0)
	for layer: String in ["Grass", "Props"]:
		var n := land.get_node_or_null(layer)
		if n:
			Vegetation.hide_instances(n, box, func(q: Vector2) -> bool: return q.distance_to(at) < TRAMPLED and (layer == "Grass" or q.distance_to(at) < 2.0))


func _yard(p: Vector2, r: float) -> void:
	_gen.trodden_yards.append(Vector3(p.x, p.y, r))


func _way(a: Vector2, b: Vector2) -> void:
	_gen.trodden.append(a)
	_gen.trodden.append(b)


## Free ground of radius r at p or near by (INF: none): dry, level, off the
## buildings, the palisade and its gates, `off`: [middle, radius] kept open.
func _free_near(p: Vector2, r: float, off: Array = []) -> Vector2:
	var walls := land.palisades()
	var shapes: Array = land.village()._placed_shapes() + land.village().deco_footprints + _solid
	var level := _gen.surface_at(p)
	for ring in 8:
		for k in (1 if ring == 0 else 10):
			var q := p + Vector2.from_angle(TAU * k / 10.0) * 0.45 * ring
			var shape := Village._circle(q, r)
			var ok := land.village()._dry(shape) and land.village()._free_poly(shape, shapes) \
				and absf(_gen.surface_at(q) - level) < 0.8
			for s in shape:
				ok = ok and not walls.bars(q, q + (s - q) * 1.5)
			for o: Array in off:
				ok = ok and q.distance_to(o[0]) > float(o[1]) + r
			if ok:
				return q
	return Vector2.INF


## Free ground of radius r at `want` (from the place's middle), else the
## nearest to it round the middle, no lower than the place lies (INF: none).
func _free_by(pl: Dictionary, want: Vector2, r: float, off: Array = []) -> Vector2:
	var level := _gen.surface_at(pl.center) - 1.5
	var to: Vector2 = pl.center + want
	var p := _free_near(to, r, off)
	if p.is_finite() and _gen.surface_at(p) > level:
		return p
	for far: float in [6.0, 8.0, 10.0, 12.0, 14.0]:
		var best := Vector2.INF
		for k in 20:
			var q := _free_near(pl.center + Vector2.from_angle(TAU * k / 20.0) * far, r, off)
			if q.is_finite() and _gen.surface_at(q) > level and q.distance_to(to) < best.distance_to(to):
				best = q
		if best.is_finite():
			return best
	return Vector2.INF


# ---------------------------------------------------------------------------
# The Quarry
# ---------------------------------------------------------------------------

func _quarry(pl: Dictionary) -> void:
	var b: PlacedBuilding = null
	for x: PlacedBuilding in pl.buildings:
		if x.def_id == "quarry":
			b = x
	var mid := _wall_foot(pl.center + CUT)
	if b and (not mid.is_finite() or mid.distance_to(b.footprint[0]) > 12.0):
		mid = _wall_foot(_behind(b))
	if b == null or not mid.is_finite() or mid.distance_to(pl.center) > 25.0:
		return
	var n := int(CUT_WIDE / CUT_STEP)
	var flat := PackedVector2Array()
	for i in n:
		var f := _wall_foot(mid + RIGHT * (i - (n - 1) * 0.5) * CUT_STEP)
		flat.append(f if f.is_finite() else (flat[-1] + RIGHT * CUT_STEP if i > 0 else mid - RIGHT * CUT_WIDE * 0.5))
	for pass_i in 3: # (the cut runs straighter than the wall)
		var was := flat.duplicate()
		for i in range(1, n - 1):
			flat[i] = (was[i - 1] + was[i] * 2.0 + was[i + 1]) * 0.25
	var foot := PackedVector3Array()
	var out := PackedVector3Array()
	var rise := INF
	for i in n:
		var along := (flat[mini(i + 1, n - 1)] - flat[maxi(i - 1, 0)]).normalized()
		var o := Vector2(-along.y, along.x)
		if o.dot(DOWN) < 0.0:
			o = -o
		out.append(Vector3(o.x, 0, o.y))
		var y := _gen.surface_at(flat[i] + o * 1.2)
		foot.append(Vector3(flat[i].x, y - 0.06, flat[i].y))
		rise = minf(rise, _gen.surface_at(flat[i] - o * 2.2) - y)
	var cut := _mesh(THINGS.cut(foot, out, maxf(rise, 3.0) * 0.94, 77), Vector3.ZERO, 0.0, 1.0 / UNIT)
	var fresh := ShaderMaterial.new()
	fresh.shader = CUT_SHADER
	cut.material_override = fresh
	cut.name = "Cut"
	# Solid where the benches stand; the mason along their front.
	var spots := PackedVector2Array()
	var front := PackedVector2Array()
	for i in n:
		var s := absf(i - (n - 1) * 0.5) / (n * 0.5)
		var p := flat[i] + Vector2(out[i].x, out[i].z) * (0.5 + 2.2 * (1.0 - s * s))
		front.append(p)
		if i > 1 and i < n - 2:
			spots.append(p + Vector2(out[i].x, out[i].z) * 0.75)
		_marks.append(Vector3(p.x, p.y, 1.6))
	var shape := front.duplicate()
	for i in range(n - 1, -1, -1):
		shape.append(flat[i] - Vector2(out[i].x, out[i].z) * 0.8)
	_solid.append(shape)
	for q: Array in QUARRY:
		var p: Vector2 = mid + RIGHT * float(q[1]) + DOWN * float(q[2])
		var free := p if q[0] == "scaffold" else _free_near(p, maxf(q[5], 0.5))
		if free.is_finite():
			_thing(q[0], free, VIEW + deg_to_rad(q[3]), q[4], q[5])
	# A tunnel mouth in the wall beside the cut (quarry_steps.gd: its people
	# sleep in there while they have no beds).
	var mouth := Vector2.INF
	var feet: Array = pl.buildings.map(func(x: PlacedBuilding) -> PackedVector2Array: return x.footprint)
	for along: float in TUNNEL_AT:
		var f := _wall_foot(mid + RIGHT * along)
		if f.is_finite() and Village._free_poly(Village._circle(f + DOWN * 0.8, 2.2), feet):
			mouth = f
			break
	if not mouth.is_finite():
		mouth = flat[0] - RIGHT * 1.4
	_thing("tunnel", mouth + DOWN * 0.12, VIEW, 1.0, 0.0)
	_solid.append(Village._circle(mouth + DOWN * 0.5, 1.1))
	_tunnel = mouth + DOWN * 1.3 # (the walkers' ways find the ground before it)
	_yard(mid + DOWN * 3.6, 5.0)
	_yard(mid + DOWN * 5.0 + RIGHT * 3.0, 3.4)
	_way(mid + DOWN * 5.0, pl.center)
	_clear.append([mid + DOWN * 3.0, 6.5])
	_clear.append([mid + DOWN * 8.0, 5.0])
	b.node.set_meta("face_spots", spots)
	b.node.set_meta("face_way", -DOWN)


## Where one stands before the Quarry's tunnel mouth, to go in (INF: none).
func tunnel_mouth() -> Vector2:
	return _tunnel


## The middle of the rock wall behind the quarry `b`.
func _behind(b: PlacedBuilding) -> Vector2:
	var best := Vector2(b.node.position.x, b.node.position.z)
	var long := 0.0
	for s: Array in PLACES.wall_foot(land.village(), _gen.cells[b.cell_id]):
		var l := (s[0] as Vector2).distance_to(s[1])
		if l > long:
			long = l
			best = ((s[0] as Vector2) + s[1]) * 0.5
	return best + DOWN * 1.5


## The foot of the rock wall up the screen from p (INF: none within 5 m).
func _wall_foot(p: Vector2) -> Vector2:
	for k in range(-25, 26):
		var q := p - DOWN * 0.2 * k
		if _gen.surface_at(q - DOWN * 0.9) > _gen.surface_at(q) + 1.4:
			return q
	return Vector2.INF


## The beasts' den, by the way to the pass.
func _setts() -> void:
	if _lost.has("Quarry"):
		return
	var pl := _place_of("Quarry")
	var beasts := land.get_node_or_null("Badgehorns")
	if pl.is_empty() or beasts == null or beasts.setts().has(_near_sett):
		return
	var den := _den_by(pl, Vector2(19.0, 30.0), pl.center + SETT)
	if den.is_finite():
		_near_sett = beasts.add_sett(den, SETT_OF, SETT_SIZE)


## The beasts along the road to the Refuge, Quarry lost or not.
func _road_beasts() -> void:
	var beasts := land.get_node_or_null("Badgehorns")
	var pl := _place_of("Quarry")
	if _road != null or beasts == null or pl.is_empty():
		return
	var way := land.cart_paths().path(pl.center + ROAD_FROM, pl.center + ROAD_TO) # (that keeps to the road)
	if way.size() < 2:
		push_warning("ThreePlaces: no road for the beasts")
		return
	_road = beasts.add_colony(ROAD_COLONY.merged({"along": way}))


## The beasts along the road (Badgehorns.Colony; null: none). Not those that
## hold the Quarry (quarry_sett).
func road_beasts() -> Object:
	return _road


## Wild ground for a den `far` (least, most) from place `pl`, off the other
## places, from where the beasts can walk there: at `want` if that will do,
## else the best round about, rather in the woods (INF: none).
func _den_by(pl: Dictionary, far: Vector2, want := Vector2.INF) -> Vector2:
	var tries: Array[Vector2] = []
	if want.is_finite():
		tries.append(want)
	var woods: Array[Vector2] = []
	var open: Array[Vector2] = []
	for ring in 4:
		for k in 16:
			var p: Vector2 = pl.center + Vector2.from_angle(TAU * (k + ring * 0.5) / 16.0) * lerpf(far.x, far.y, ring / 3.0)
			var id := _gen.cell_at(p)
			if id < 0 or not _gen.cells[id].playable or _gen.cells[id].terrain == Cell.Terrain.SWAMP:
				continue
			(woods if _gen.cells[id].terrain in [Cell.Terrain.FOREST, Cell.Terrain.LUSH_FOREST] else open).append(p)
	tries.append_array(woods)
	tries.append_array(open)
	var ways := land.beast_paths()
	var homes: Array[Vector2] = [land.village().fire_pos]
	for o in land.village().places:
		if o.title != pl.title:
			homes.append(o.center)
	for p in tries:
		var q: Vector2 = ways.walkable_position(p)
		if q.distance_to(p) > 2.0 or Array(pl.ids).any(func(id: int) -> bool: return q.distance_to(_gen.cells[id].centroid) < far.x * 0.9) \
				or homes.any(func(h: Vector2) -> bool: return q.distance_to(h) < DEN_CLEAR):
			continue
		var way := ways.path(q, pl.center)
		if way.size() > 1 and way[-1].distance_to(pl.center) < 6.0 and _long(way) < far.y * 2.0:
			return q
	return Vector2.INF


static func _long(way: PackedVector2Array) -> float:
	var l := 0.0
	for i in range(1, way.size()):
		l += way[i - 1].distance_to(way[i])
	return l


# ---------------------------------------------------------------------------
# Lost places (the story)
# ---------------------------------------------------------------------------

## The Quarry (`title`) is lost, or won back. Won: call this before it joins
## (Chapter1.join_place), so that its people find it so.
func set_lost(title: String, lost: bool) -> void:
	if lost == _lost.has(title) or title != "Quarry":
		return
	if lost:
		_lost[title] = true
		if _gen:
			_lose(title)
		return
	_lost.erase(title)
	if _gen == null:
		return
	for w: Node3D in _wrecks.get(title, []):
		w.queue_free()
	_wrecks.erase(title)
	_yard_sett = null
	_won_back = true


func is_lost(title: String) -> bool:
	return _lost.has(title)


## The beasts holding the lost Quarry (Badgehorns.Colony; null: none).
func quarry_sett() -> Object:
	return _yard_sett


func _lose(title: String) -> void:
	var pl := _place_of(title)
	if pl.is_empty() or _wrecks.has(title) or not _lost.has(title):
		return
	_solid.clear()
	_clear.clear()
	_marks.clear()
	var left: Array = []
	for w: Array in WRECKS:
		var p := _free_near(pl.center + w[1], 0.6)
		if p.is_finite():
			left.append(_thing(w[0], p, VIEW + deg_to_rad(w[2]), w[3], 0.0))
	var beasts := land.get_node_or_null("Badgehorns")
	if beasts:
		if _near_sett != null:
			beasts.drop(_near_sett)
			_near_sett = null
		var off := left.map(func(w: Node3D) -> Array: return [Vector2(w.position.x, w.position.z), 2.0])
		off.append_array(_other_heights(pl.center + YARD_DEN))
		_yard_sett = beasts.add_colony(YARD_COLONY.merged({"at": pl.center + YARD_DEN, "no_dens": off}))
	_wrecks[title] = left
	_settle_in()


## The ground round `p` that lies higher or lower than it, as no_dens for a
## colony: its dens stay on the yard's own height.
func _other_heights(p: Vector2) -> Array:
	var out := []
	var level := _gen.surface_at(p)
	for x in range(-12, 13):
		for z in range(-12, 13):
			var q := p + Vector2(x, z) * 2.0
			if absf(_gen.surface_at(q) - level) > 1.8:
				out.append([q, 1.8])
	return out


## The yard's beasts watched; once the Quarry is won another sett comes to
## live near by (SETT), where nobody looks.
func _watch_beasts() -> void:
	var beasts := land.get_node_or_null("Badgehorns")
	if beasts == null:
		return
	if _yard_sett != null and beasts.beasts_of(_yard_sett).is_empty():
		_yard_sett = null
		quarry_free.emit()
	if _won_back and not _lost.has("Quarry") and not _seen(_place_of("Quarry").center + SETT):
		_won_back = false
		_setts()


func _seen(p: Vector2) -> bool:
	var cam := get_viewport().get_camera_3d()
	return cam != null and cam.is_position_in_frustum(Vector3(p.x, _gen.surface_at(p), p.y))


# ---------------------------------------------------------------------------
# The Watchtower
# ---------------------------------------------------------------------------

func _watchtower(pl: Dictionary) -> void:
	var p := _free_by(pl, TOWER, OLD_TOWER.FREE)
	if not p.is_finite():
		push_warning("ThreePlaces: no room for the old tower")
		return
	var y := _gen.surface_at(p) - 0.08
	_tower = OLD_TOWER.new()
	_tower.raise(_gen, p, self, _mat)
	_gen.rocks.append(_tower)
	var r := OLD_TOWER.SOLID
	_solid.append(_tower.footprint)
	_clear.append([p, 6.5])
	_clear.append([p + DOWN * 7.0, 4.5])
	_marks.append(Vector3(p.x, p.y, r + 0.9))
	for s: Array in STUMPS:
		var q: Vector2 = p + RIGHT * float(s[0]) + DOWN * float(s[1])
		var yaw := VIEW + deg_to_rad(s[2])
		var shape := Village._rect(q, Vector2(2.5, 0.7) * UNIT, yaw, 0.0)
		if land.village()._free_poly(shape, land.village()._placed_shapes() + land.village().deco_footprints) and absf(_gen.surface_at(q) - y) < 0.8:
			var stump := _thing("stump", q, yaw, 1.0, 0.0)
			_solid.append(shape)
			_loose.append([stump, shape])
	_yard(p + DOWN * 5.2, 3.4)
	_way(p + DOWN * 5.2, pl.center)
	_beacon = WatchFire.new()
	_beacon.name = "Beacon"
	add_child(_beacon)
	_beacon.build(_tower.fire, _tower.fire_size, 5)
	_beacon._want = 0.0
	_beacon._burn = 0.0
	_beacon.go_out()
	_beacon._apply()
	land.lookouts[self] = Vector3(p.x, p.y, TOWER_SEEN)
	_tower.open(land, pl) # (the place's hall)
	_foot(Village._circle(Villagers._door(_tower.hall), DOOR_KEEP), true)
	land.village().first_shop_from = PackedVector2Array([p]) # (or by the circle's fire)
	var off: Array = [[p, HALL_ROOM], [land.village().spawn_pos, 1.6], [land.village().fire_pos, 2.6]]
	var folk := land.settlements[0].villagers
	var beds := folk.villager_count() - Villagers.beds_in(_tower.hall)
	var spots := _pitch(pl, HOME_TENTS.slice(0, maxi(beds, 0)), off)
	var yard := pl.duplicate()
	yard.center = p + DOWN * 5.2
	_lay_about(yard, HOME_CAMP.map(func(th: Array) -> Array:
		var q: Vector2 = th[1]
		return [th[0], RIGHT * q.x + DOWN * q.y, th[2], th[3], th[4]]), off)
	folk.wait_by_bed = true # (its fire is the circle's, 36 m off: the tower's wait up here)
	if not spots.is_empty():
		folk.sleep_at(spots)
	# Who sleeps in them and what the night's beasts do to them (hill_tents.gd).
	var hill := HILL_TENTS.new()
	hill.name = "HillTents"
	add_child(hill)
	var lv: Node = land
	while lv and not lv is Level:
		lv = lv.get_parent()
	hill.setup(lv as Level, land)
	hill.set_tents(_tents.filter(func(e: Array) -> bool: return e[3] == pl.title))


## The story starts: the Watchtower's people are in the tower, unseen, and
## nothing there goes on (hill_tents.gd then lets the tents' people out by
## their tents at the Last Watch; the tower's stay in). (The level's show_settlement(false) keeps its
## orders and its top bar away.)
func shut_home() -> void:
	_shut = true
	land.villagers().keep_in(true)
	land.monsters().raids = false


## Whether the Watchtower is still shut.
func is_shut() -> bool:
	return _shut


## The one call that makes the Watchtower's people the player's: they come out
## of the tower's door, one after the other (the tents' people from where they
## are), and go about their day; the beacon burns. (The level's show_settlement(true) goes with it.)
func people_come_out() -> void:
	if not _shut:
		return
	_shut = false
	# From now on the Last Watch's fire shows how the home fire burns.
	for walls: Node in get_tree().get_nodes_in_group(&"old_walls"):
		if walls.has_method("follow"):
			walls.call("follow", land.central_fire())
	var folk := land.villagers()
	folk.keep_in(false)
	land.monsters().raids = true
	var door := Villagers._door(_tower.hall) if _tower else land.village().fire_pos
	var out: Array = range(folk.villager_count()).map(func(i: int) -> Object: return folk.worker(i))
	# The tents' people are out at the Last Watch already: they just go about
	# their day from there (hill_tents.gd); the tower's come out of its door.
	var hill := get_node_or_null("HillTents")
	var camp: Array = hill.camp_folk() if hill else []
	for w: Villagers.Worker in camp:
		out.erase(w)
		folk.story_release(folk.index_of_worker(w))
	for w: Villagers.Worker in out:
		w.sprite.visible = false
	for w: Villagers.Worker in out:
		var i := folk.index_of_worker(w)
		if i >= 0:
			folk.story_send(i, door, land.village().fire_pos, true, false)
			folk.story_release(i)
		await get_tree().create_timer(COMING_OUT, false).timeout




# ---------------------------------------------------------------------------
# The Refuge
# ---------------------------------------------------------------------------

func _refuge(pl: Dictionary) -> void:
	# Kept open: the ground of the fire it gets as it joins, and the gates.
	var off: Array = [[PLACES._fire_spot(land.village(), pl), 3.4]]
	for g: Vector2 in land.palisades().gates_in(Rect2(pl.center - Vector2.ONE * 40.0, Vector2.ONE * 80.0)):
		off.append([g, 2.2])
	var spots := _pitch(pl, TENTS, off)
	_lay_about(pl, CAMP, off)
	for c: Vector2 in COOKFIRES:
		var p := _free_near(pl.center + c, 0.8, off)
		if p.is_finite():
			_thing("cookfire", p, VIEW, 1.1, 0.5)
			_yard(p, 2.6)
			var f := WatchFire.new()
			f.name = "CookFire"
			add_child(f)
			f.build(Vector3(p.x, _gen.surface_at(p), p.y), 0.3, _fires.size(), _gen)
			_fires.append(f)
	if not spots.is_empty():
		pl["sleep_spots"] = spots


# ---------------------------------------------------------------------------
# Tents
# ---------------------------------------------------------------------------

## `tents` ([at, turn]) at place `pl`, off `off`; returns where one sleeps in
## each.
func _pitch(pl: Dictionary, tents: Array, off: Array) -> PackedVector2Array:
	var spots := PackedVector2Array()
	if SaveGame.loading != null: # (where they stood, whatever was built since)
		for t: Array in SaveGame.loading.tents(pl.title):
			spots.append(_pitch_at(pl, t[1], t[2]))
		return spots
	for t: Array in tents:
		var p := _free_near(pl.center + t[0], 1.35, off)
		if not p.is_finite() or not (_level_with(pl, p) or t.size() > 2 and t[2] == "low"):
			continue
		var yaw := VIEW + deg_to_rad(t[1])
		if t.size() > 2 and t[2] == "low" and land.ward.radius > 0.0:
			var d := land.ward.middle - p # (the bed side to the circle: a short run)
			yaw = atan2(d.x, d.y)
		spots.append(_pitch_at(pl, p, yaw))
	return spots


func _pitch_at(pl: Dictionary, p: Vector2, yaw: float) -> Vector2:
	var node := _thing("tent", p, yaw, 1.0, 0.95)
	var bed := p + Village._turned(Vector2(0, 1), yaw) * 1.9
	_tents.append([node, bed, _solid[-1], pl.title])
	_yard(p.lerp(bed, 0.6), 1.6)
	return bed


## Not down a cliff from place `pl`.
func _level_with(pl: Dictionary, p: Vector2) -> bool:
	return absf(_gen.surface_at(p) - _gen.surface_at(pl.center)) < 2.0


## What else lies about at `pl`: [kind, at, turn, size, solid].
func _lay_about(pl: Dictionary, things: Array, off: Array) -> void:
	for t: Array in things:
		var p := _free_near(pl.center + t[1], maxf(t[4], 0.55), off)
		if p.is_finite() and _level_with(pl, p):
			_thing(t[0], p, VIEW + deg_to_rad(t[2]), t[3], t[4])


## Tents whose sleeper has a bed now come down.
func _strike_tents() -> void:
	if _tents.is_empty() or SaveGame.loading != null: # (a saved game says which)
		return
	var beds := {} # title -> where those without a bed sleep
	var hill := get_node_or_null("HillTents")
	for t in land.settlements:
		beds[t.title] = PackedVector2Array()
		for i in t.villagers.villager_count():
			var w := t.villagers.worker(i)
			if w.house == null:
				beds[t.title].append(w.home)
	for t: Array in _tents.duplicate():
		if not beds.has(t[3]):
			continue # (not the player's yet)
		if hill and hill.keeps(t[0]):
			continue # (someone asleep in it yet, or a wreck: it stays)
		var used := false
		for b: Vector2 in beds[t[3]]:
			used = used or b.distance_to(t[1]) < 1.6
		if not used:
			strike(t)


## Tent `t` (of _tents) is taken away.
func strike(t: Array) -> void:
	_tents.erase(t)
	(t[0] as Node3D).queue_free()
	land.village().deco_footprints.erase(t[2])
	_foot(t[2], false)
	land._refresh_paths(Rect2(t[1] - Vector2.ONE * 3.0, Vector2.ONE * 6.0))


func _process(delta: float) -> void:
	if land == null or _gen == null:
		return
	_t += delta
	if not _loose.is_empty():
		for town in land.settlements:
			if town.construction and not _hooked.has(town.construction):
				_hooked[town.construction] = true
				town.construction.site_started.connect(_give_way)
	if _beacon:
		_beacon.visible = _beacon.lit or _beacon.burning()
	for c: Array in _cloths:
		if is_instance_valid(c[0]):
			(c[0] as Node3D).rotation.x = sin(_t * 1.3 + c[1]) * 0.16 + sin(_t * 2.9 + c[1]) * 0.05
	var night := land.heat().night
	for f in _fires:
		f.night = night
		if f.lit and night > 0.55:
			f.go_out()
		elif not f.lit and night < 0.2:
			f.kindle()
	_look_in -= delta
	if _look_in > 0.0:
		return
	_look_in = 1.0
	_strike_tents()
	_watch_beasts()
	if _beacon:
		var ours := not _shut
		var at: Vector3 = land.lookouts[self]
		land.lookouts[self] = Vector3(at.x, at.y, TOWER_SEES if ours else TOWER_SEEN)
		_beacon.night = 1.0
		if ours and night > 0.3 and not _beacon.lit:
			_beacon.kindle()
		elif _beacon.lit and night < 0.15:
			_beacon.go_out()
