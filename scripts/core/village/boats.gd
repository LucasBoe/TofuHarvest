class_name Boats
extends Node3D
## The boats the boatwright builds (Villagers' boat queue): each a thing on
## the water, moored by the yard that built it, kept in `fleet` (plain data:
## kind, yard, berth, where it lies, its heading - to_data / from_data, so
## an autosave can carry them). Four kinds (SPECS, after the user's sheet):
##   punt     small, poled - a reedcutter poles out to the reed beds in the
##            shallows along the far shores: more reed a trip
##   fisher   nets and traps - a fisher rows out onto the open water, nets,
##            rows back with far more fish than a day on the bank
##   cargo    a plank deck - carries stock across the water (not yet)
##   war      shields, spears, oars - carries spearmen across (not yet)
##
## Boats move on water only: a grid over the map (NAV_STEP) of the cells
## deep enough to float in, a little off every shore (NAV_DEPTH, the shore
## cells dropped), A* over it, the path pulled straight where the water is
## open. Villagers drives who takes a boat and what they do with it
## (_trip_*); this keeps the boats themselves: where they are, sailing them
## (sail -> arrived), the meshes.
##
## The meshes are BoatGen's (scripts/core/village/boat_gen.gd, a parallel
## session) once that file exists - _mesh() picks it up by itself; until
## then a stand-in plank hull.

const BOAT_GEN := "res://scripts/core/village/boat_gen.gd"

## Per kind: its name, what one costs (the boatwright fetches it unit by
## unit), seconds of hammering at the yard, its length on the water (world
## units, the mesh scaled to it), speed (units/s), how fast it swings round
## (radians/s: the bigger, the slower - the user, 2026-12-17: "slow down
## boat turn speed"), and a line for its panel.
## Costs rise with the size, mostly reed (the user, 2026-12-16). The big boat
## takes rope (the user, 2026-12-30: "reed -> rope -> ships"): as much reed in
## all as before, two for each rope; the small one a net (the
## user, 2026-12-31: "Nets on boats"). (Where there are none: Villagers.boat_cost.)
## Two kinds (the user, 2026-12-17): small boats - a shared pool the
## fishers and reedcutters take out (BoatGen's fishing boat, always alike) -
## and big boats for transport and fighting: a captain, goods, spearmen
## (BoatGen's cargo boat). "model": the BoatGen hull each is built as.
const SPECS := {
	&"small": {"name": "Small boat", "model": &"fisher", "cost": {"wood": 2, "reed": 5, "nets": 1}, "craft": 14.0, "length": 7.9,
		"speed": 2.2, "turn": 0.6,
		"tip": "With a net aboard fishers row it out onto the open lake, reedcutters to the reed beds: far more each trip than from the bank. Moors at a fishers hut's pier, or pulled up on the bank by a reed camp."},
	&"big": {"name": "Big boat", "model": &"cargo", "cost": {"wood": 4, "reed": 3, "rope": 3}, "craft": 26.0, "length": 9.9,
		"speed": 2.0, "turn": 0.4,
		"tip": "A captain steers it where you send it: stock across the water, and spearmen to where they must fight. Moors at the boatyard."},
}
const KINDS: Array[StringName] = [&"small", &"big"]
## Transport boats: a captain each, steered by the player; how many units of
## goods each takes on deck.
const CAPTAINED: Array[StringName] = [&"big"]
const CARGO_CAP := {&"big": 24}
## Seats (the captain's too) where a kind takes more than its model's crew
## spots: the big boat the lord and three men.
const SEATS := {&"big": 5}
## Where small boats lie when not at the yard: how many a building keeps
## (a fishers hut at its pier, a reed camp pulled up on its bank - one per
## worker there), and whether they are beached there.
const STATION_CAP := {"fishers": 2, "reedcamp": 1}
const BEACHED_AT := ["reedcamp"]


## The kind an old save's (or a dev arg's) kind stands for now: punt and
## fishing boat - small; cargo and war boat - big.
static func kind_of(k: StringName) -> StringName:
	if SPECS.has(k):
		return k
	return &"big" if k in [&"cargo", &"war", &"transport"] else &"small"


## The BoatGen hull `kind` is built as.
static func model_of(kind: StringName) -> StringName:
	return SPECS[kind].model if SPECS.has(kind) else kind


## The boat the player picked (LMB) and the one under the cursor; either
## changing: selection_changed (outlines, the boat's panel).
signal selection_changed(boat: Boat)
var selected: Boat
var hovered: Boat
## The spearmen (set by the level; boarding and landing them).
var spearmen: Spearmen
## The lord (set by the level's controls): the boat he is aboard (null:
## none), and the one he is riding to (board_lord) with his walk order then.
var lord: PlayerRider
var lord_boat: Boat
var _lord_to: Boat
var _lord_order := -1

## The water grid: its cell side (world units) and how deep a cell must lie
## under the water to float in (LandGenerator.is_water's margin, negative).
const NAV_STEP := 0.8
const NAV_DEPTH := 0.06
## Berths: how far out from the yard's shore (at least), the gap between
## boats moored side by side.
const BERTH_OUT := 0.5
const BERTH_GAP := 3.4
## Water a hull keeps between its middle line and any bank (world units:
## the widest hull's half beam and a little).
const CLEARANCE := 1.6
const RIVER_CLEARANCE := 1.2
## Rocking on the water: height (units) and roll (radians) of the swell.
const BOB := 0.025
## Oar strokes a second at full way (Boat.stroke runs 0..1 a stroke); the
## sweep fore and aft (radians each way about the oarlock), how high the
## blade lifts on the way back, and how far the punt's pole swings and slides
## up its hands (model units) to be planted again.
const STROKE_RATE := 0.55
const OAR_SWEEP := 0.42
const OAR_LIFT := 0.2
const POLE_SWING := 0.35
const POLE_SLIDE := 0.5
## How far the punt's pole is pushed off to the side in a hard turn (radians).
const POLE_STEER := 0.55
const ROLL := 0.035

class Boat:
	var kind: StringName
	var yard: PlacedBuilding
	## Where it is moored (open water by its yard) and the dry spot by it
	## where people step aboard.
	var berth := Vector2.ZERO
	var landing := Vector2.ZERO
	var pos := Vector2.ZERO
	## Heading on the map (bow direction).
	var dir := Vector2(0, 1)
	var path := PackedVector2Array()
	var path_i := 0
	## Sailing (on a path), and arrived at its end (cleared by who sails it).
	var sailing := false
	var arrived := false
	## Who has it now (a Villagers worker on a trip; null: free, moored).
	var user: Object
	var node: MeshInstance3D
	var phase := 0.0
	## Its heading at the berth (bow out), and the one it swings round to
	## once it stops (at the berth that one; alongside a bank, along it).
	var home_dir := Vector2(0, 1)
	var rest_dir := Vector2.ZERO
	## Strokes (oars / pole) while sailing: 0..1 cycling.
	var stroke := 0.0
	## Way made now (units/s; 0 at rest), the oars on it (their nodes and the
	## mesh's oars entries, BoatGen; none: no oars to row).
	var speed := 0.0
	var oars: Array[MeshInstance3D] = []
	## How far into rowing the oars are (0 at rest .. 1 rowing).
	var rowing := 0.0
	## How hard it is swinging round now, eased (-1..1; > 0: the bow toward
	## the hull's +X side): the inner side's oars push then (_row).
	var steer := 0.0
	## Transport boats (CAPTAINED): their captain (a Villagers worker; the
	## boat is their workplace - without one it stays where it is), the
	## player's order waiting for them ({} none: Villagers.boat_order), the
	## goods on deck (resource -> units: off the stock while afloat), the
	## spearmen aboard, and where it lies landed (the dry spot by it; INF:
	## out on the water, or at its berth).
	var captain: Object
	var order := {}
	var cargo := {}
	var food: Array[String] = [] # (the kind of each unit of food in it: Storage.FOOD)
	var riders: Array = []
	var landed := Vector2.INF
	var deck: Array[Sprite3D] = []
	## Moored in its yard's slip (the dock's covered berth, BoatGen "berth"
	## meta): it lies bow in, leaves backing out, comes home bow first.
	var slip := false
	## Backing off the bank to here before it turns (INF: not).
	var astern := Vector2.INF
	## In narrow water (_tight): under way stern first, where on its path it
	## has room to turn round (INF: nowhere, or no need to), and the side it is
	## swinging round to there now (-1 / 1; 0: it isn't).
	var aback := false
	var turn_at := Vector2.INF
	var spin := 0.0
	## The way on once it has backed out of its slip (_back_out; empty: none).
	var after := PackedVector2Array()
	## How far the oars have gone over to backing (0..1, eased).
	var backing := 0.0
	## The slip it lies in now (_slip's dict; {}: none) - its own, or any
	## yard's it was sent into (dock) - and the one it is going into.
	var lying_in := {}
	var into := {}
	## Pulled up on the bank at its berth (a reed camp's), not afloat; the
	## water just off it it pushes off from and comes in to.
	var beached := false
	var off_beach := Vector2.INF

	## The way it makes headway: its bow's, or the stern's going astern.
	func way_dir() -> Vector2:
		return -dir if aback else dir

var gen: LandGenerator
var fleet: Array[Boat] = []
## Where people can stand ashore: Callable(p: Vector2) -> bool (dry, clear of
## buildings - Villagers sets it); landings are put on such ground.
var standable: Callable
## The buildings standing on the map: Callable() -> Array of PlacedBuilding
## (Villagers sets it). Their footprints over the water are blocked for the
## boats, the way the banks are - no hull parks through a pier.
var buildings: Callable
## What else stands or lies in the water, not the clan's: Callable() -> Array
## of PackedVector2Array outlines (Aremol's huts and moorings), blocked too.
var obstacles: Callable
## Another town's boats (HamletFolk's, Aremol): they keep their moorings, no
## moving on to where there is room.
var settled := false

var _nav: AStarGrid2D
## The grid's region in cells (map position = (cell + 0.5) * NAV_STEP).
var _rect := Rect2i()
var _meshes := {}
var _rng := RandomNumberGenerator.new()
## The boats' size on the water (times BoatGen's settlement scale; the user,
## 2026-12-17: "about 30% smaller"; --boatlook=size:... overrides).
var size_scale := 0.7
## The water's answer: bow waves, wakes, oar rings (one mesh, all boats).
var wakes: BoatWakes


func setup(p_gen: LandGenerator) -> void:
	gen = p_gen
	_rng.seed = gen.settings.world_seed + 4242
	_look_args()
	if wakes == null:
		wakes = BoatWakes.new()
		add_child(wakes)
	_nav = null
	for b in fleet:
		if is_instance_valid(b.node):
			b.node.queue_free()
	fleet.clear()


# ---------------------------------------------------------------------------
# The fleet
# ---------------------------------------------------------------------------

## A new boat of `kind`, built at `yard`: moored on the water beside it.
## `from` (Vector2.INF: none): where it floats off the stocks, heading `dir` -
## it rows to its berth from there, if there is a way.
func launch(yard: PlacedBuilding, kind: StringName, from := Vector2.INF, dir := Vector2.ZERO) -> Boat:
	kind = kind_of(kind)
	var b := Boat.new()
	b.kind = kind
	b.yard = yard
	_make_node(b)
	var spot := _berth_for(yard, b)
	b.berth = spot[0]
	b.landing = spot[1]
	b.pos = b.berth
	b.dir = spot[2] # bow out onto the water, side by side (in the slip: in)
	b.slip = spot.size() > 3 and bool(spot[3])
	if b.slip:
		b.lying_in = _slip(yard)
	b.home_dir = b.dir
	b.rest_dir = b.dir
	b.phase = _rng.randf() * TAU
	fleet.append(b)
	_place(b, 0.0)
	# A small boat goes on to the nearest fishers hut with room at its pier;
	# none: it waits at the yard.
	if from.is_finite():
		b.pos = from
		b.dir = dir
		b.lying_in = {}
		_place(b, 0.0)
	if kind == &"small":
		_place_small(b)
	if from.is_finite() and not b.sailing and not sail(b, b.berth):
		b.pos = b.berth
		b.dir = b.home_dir
		if b.slip:
			b.lying_in = _slip(yard)
		_place(b, 0.0)
	return b


## A boat of another town's (settled), moored at `station`'s pier: at the
## `nth` of its model's spots, or the next that floats. Null if none does.
func launch_moored(station: PlacedBuilding, kind: StringName, nth := 0) -> Boat:
	var b := Boat.new()
	b.kind = kind
	_make_node(b)
	var spot := _moor_for(station, b, nth)
	if spot.is_empty():
		b.node.queue_free()
		return null
	b.yard = station
	b.berth = spot[0]
	b.landing = spot[1]
	b.pos = b.berth
	b.dir = spot[2]
	b.home_dir = b.dir
	b.rest_dir = b.dir
	b.phase = _rng.randf() * TAU
	fleet.append(b)
	_place(b, 0.0)
	return b


## The outline `b` takes up at its mooring.
func berth_shape(b: Boat) -> PackedVector2Array:
	var l := b.home_dir * hull_length(b) * 0.5
	var s := b.home_dir.orthogonal() * hull_beam(b) * 0.5
	return PackedVector2Array([b.berth - l - s, b.berth + l - s, b.berth + l + s, b.berth - l + s])


## An idle small boat lying at a yard goes on to the nearest fishers hut
## with room at its pier, else to a reed camp with room on its bank.
func _place_small(b: Boat) -> void:
	if b.kind != &"small" or b.user != null or b.sailing or (b.yard and b.yard.def_id != "boatyard"):
		return
	# Stations with no boat at all first (a reed camp before a hut's second),
	# fishers huts before reed camps, the nearest.
	var to: PlacedBuilding = null
	for empty_only: bool in [true, false]:
		for def_id: String in ["fishers", "reedcamp"]:
			var st := _station_with_room(b.pos, def_id, empty_only)
			if st and (to == null):
				to = st
		if to:
			break
	if to:
		rehome(b, to)


## Now and then: small boats waiting at a yard go where they are used (a
## fishers hut or reed camp built since, or with room again); a station
## gone, its boats back to the nearest yard.
var _spread_t := 0.0
func _spread_small(delta: float) -> void:
	_spread_t -= delta
	if _spread_t > 0.0 or not buildings.is_valid():
		return
	_spread_t = 3.0
	var standing: Array = buildings.call()
	for b in fleet:
		if b.kind != &"small":
			continue
		if b.yard != null and not standing.has(b.yard) and b.user == null and not b.sailing:
			var yard: PlacedBuilding = null
			for bd: PlacedBuilding in standing:
				if bd.def_id == "boatyard" and (yard == null or _yard_pos(bd).distance_to(b.pos) < _yard_pos(yard).distance_to(b.pos)):
					yard = bd
			if yard:
				rehome(b, yard)
			continue
		_place_small(b)
		# A building put up since by its berth (or one not yet counted when
		# it was placed): a clear one there instead.
		if b.yard and b.yard.def_id != "boatyard" and not b.sailing and b.pos.distance_to(b.berth) < 0.5 \
				and (not _berth_clear(b, b.berth, b.home_dir, b.yard) or _moor_moved(b)):
			var st := b.yard
			b.yard = null
			rehome(b, st)


## The nearest building of `def_id` keeping fewer small boats than it has
## room for (STATION_CAP), or null.
func _station_with_room(near: Vector2, def_id: String, empty_only := false) -> PlacedBuilding:
	if not buildings.is_valid():
		return null
	var best: PlacedBuilding = null
	for bd: PlacedBuilding in buildings.call():
		if bd.def_id != def_id or not is_instance_valid(bd.node) or not has_room(bd):
			continue
		if empty_only and not boats_of(&"", bd).is_empty():
			continue
		# (Only by water a boat gets out onto the lake from: a hut built
		# inland, or by a pond cut off, keeps none.)
		var wc := _nearest_open(_cell(_yard_pos(bd)), 38 if def_id in BEACHED_AT else 10)
		if wc.x == -99999 or not _joined(_center(wc)):
			continue
		if best == null or _yard_pos(bd).distance_to(near) < _yard_pos(best).distance_to(near):
			best = bd
	return best


## Whether station `bd` (a fishers hut, a reed camp) has room for one more
## small boat (`b`, if it is one of its own already, counts as room).
func has_room(bd: PlacedBuilding, b: Boat = null) -> bool:
	if b != null and b.yard == bd:
		return true
	return boats_of(&"", bd).size() < int(STATION_CAP.get(bd.def_id, 0))


## `b`'s home is now `station` (a yard, a fishers hut, a reed camp): its
## berth there - at a reed camp pulled up on the bank - and, lying idle,
## it goes there (on its own: delivered). Its user sails it there instead.
func rehome(b: Boat, station: PlacedBuilding) -> void:
	if station == null or station == b.yard:
		return
	b.yard = null # (not counted at the old one, nor the new, while placed)
	b.slip = false
	var spot := _beach_for(station, b) if station.def_id in BEACHED_AT else _moor_for(station, b)
	if spot.is_empty():
		spot = _berth_for(station, b, station.def_id == "boatyard")
	b.yard = station
	b.berth = spot[0]
	b.landing = spot[1]
	b.home_dir = spot[2]
	b.slip = spot.size() > 3 and bool(spot[3])
	b.beached = station.def_id in BEACHED_AT
	b.off_beach = spot[4] if b.beached else Vector2.INF
	if b.user == null and b.captain == null and not b.sailing:
		sail(b, b.berth)


## A mooring the building's model gives (mesh meta "moor": [Vector4(x, z,
## heading x, heading z), ...] in model units - a fishers hut's spots along
## its pier) not taken by another of its boats: [berth, landing, heading];
## [] if it gives none.
func _moor_for(station: PlacedBuilding, b: Boat, first := 0) -> Array:
	var mi := station.node as MeshInstance3D if is_instance_valid(station.node) else null
	if mi == null or mi.mesh == null or not mi.mesh.has_meta("moor"):
		return []
	var xf := mi.global_transform
	var c := _yard_pos(station)
	var spots: Array = mi.mesh.get_meta("moor")
	for k in spots.size():
		var m: Vector4 = spots[(k + first) % spots.size()]
		var w := xf * Vector3(m.x, 0.0, m.y)
		var at := Vector2(w.x, w.z)
		var taken := false
		for o in boats_of(&"", station):
			taken = taken or (o != b and o.berth.distance_to(at) < 0.5)
		if taken:
			continue
		var h := xf.basis * Vector3(m.z, 0.0, m.w)
		var dir := Vector2(h.x, h.z).normalized()
		# (Against its own pier by design; never into another building.) The
		# hut's water may lie on one side of its pier only: stern, middle and
		# bow all afloat.
		var hl := hull_length(b) * 0.45
		if not (gen.is_water(at, -0.02) and gen.is_water(at + dir * hl, -0.02) and gen.is_water(at - dir * hl, -0.02)):
			continue
		if not _berth_clear(b, at, dir, station):
			continue
		return [at, ashore(at.lerp(c, 0.5), (c - at).normalized()), dir]
	return []


## `b` moored at a spot its place's model gives that is no longer where the
## model puts it now (placed while the building was still growing in), or
## a spot freed up while it lies alongside instead.
func _moor_moved(b: Boat) -> bool:
	var mi := b.yard.node as MeshInstance3D if is_instance_valid(b.yard.node) else null
	if mi == null or mi.mesh == null or not mi.mesh.has_meta("moor"):
		return false
	var want := _moor_for(b.yard, b)
	return not want.is_empty() and (want[0] as Vector2).distance_to(b.berth) > 0.05


## A spot on `station`'s bank to pull a boat up on: the bow up on the bank,
## the stern still in the water - [berth, landing, heading (bow inland),
## false, the water off it] - beside the others pulled up there.
func _beach_for(station: PlacedBuilding, b: Boat) -> Array:
	_ensure_nav()
	var c := _yard_pos(station)
	var l := hull_length(b)
	var n := boats_of(&"", station).size()
	# The open water nearest the camp a boat can reach (reed camps stand by
	# marshy water too narrow to row in), and the bank between them.
	var cell := _nearest_open(_cell(c), int(ceil(30.0 / NAV_STEP)))
	if cell.x == -99999:
		return _berth_for(station, b, false) + [Vector2.INF]
	var o := _center(cell)
	var out := (o - c).normalized() if o.distance_to(c) > 0.01 else _out_dir(c)
	var side := out.orthogonal()
	var base := (n / 2) * (hull_beam(b) + 1.2) * (1.0 if n % 2 == 0 else -1.0)
	var shore := o
	var at := o
	var water := o
	for k in 17:
		# Along the bank, either way, until the hull lies clear of buildings
		# (the camp's own aside) and of the other boats.
		var off := base + (k + 1) / 2 * 1.5 * (1.0 if k % 2 == 1 else -1.0) if k > 0 else base
		shore = o + side * off
		for i in 200:
			var p := o + side * off - out * (i * 0.15)
			if not gen.is_water(p, 0.0):
				shore = p + out * 0.15
				break
		# Near half the hull pulled up on the bank.
		at = shore + out * (l * 0.5 - l * 0.6)
		water = shore + out * (l * 0.5 + 1.2)
		for i in 30:
			if _open(_cell(water)):
				break
			water += out * 0.4
		if _open(_cell(water)) and _berth_clear(b, at, -out, station):
			break
	if not _open(_cell(water)):
		water = o
	return [at, ashore(shore - out * 0.6, -out), -out, false, water]


## The boats of `kind` (all kinds: &"") at `yard` (any: null).
func boats_of(kind: StringName = &"", yard: PlacedBuilding = null) -> Array[Boat]:
	var out: Array[Boat] = []
	for b in fleet:
		if (kind == &"" or b.kind == kind) and (yard == null or b.yard == yard):
			out.append(b)
	return out


## A free moored boat of `kind` whose landing is within `reach` of `near`
## (the nearest; one homed at `home` before any), or null.
func free_boat(kind: StringName, near: Vector2, reach := INF, home: PlacedBuilding = null) -> Boat:
	var best: Boat = null
	var best_d := reach
	# One of `home`'s own first (a fishers hut's, a reed camp's).
	for b in fleet:
		if home != null and b.yard == home and b.kind == kind and b.user == null and not b.sailing:
			return b
	for b in fleet:
		if b.kind != kind or b.user != null or b.sailing:
			continue
		var d := b.landing.distance_to(near)
		if d < best_d:
			best = b
			best_d = d
	return best


## A boatyard is gone: its boats are let go of (they sink out of sight).
func remove_yard(yard: PlacedBuilding) -> void:
	for b in fleet.duplicate():
		if b.yard == yard and b.user == null:
			if is_instance_valid(b.node):
				b.node.queue_free()
			fleet.erase(b)


## The fleet as plain data (for a save): [{kind, yard (its cell id),
## pos, dir}, ...]. from_data puts it back (boats on their berths).
func to_data() -> Array:
	var out := []
	for b in fleet:
		out.append({"kind": String(b.kind), "yard": b.yard.cell_id if b.yard else -1,
			"pos": [b.pos.x, b.pos.y], "dir": [b.dir.x, b.dir.y]})
	return out


func from_data(data: Array, yards: Array) -> void:
	for d: Dictionary in data:
		for y: PlacedBuilding in yards:
			if y.cell_id == int(d.get("yard", -2)):
				launch(y, StringName(d.get("kind", "fisher")))
				break


# ---------------------------------------------------------------------------
# Sailing
# ---------------------------------------------------------------------------

## Sends `b` over the water to `to` (the nearest water it can reach there);
## `b.arrived` turns true there. False if there is no way.
func sail(b: Boat, to: Vector2, rest := Vector2.ZERO, into := {}) -> bool:
	_ensure_nav()
	var home := to.distance_to(b.berth) < 0.5
	if home and b.slip:
		into = _slip(b.yard)
	# Plain sailing: the spot kept clear of buildings, whichever way it lies.
	if into.is_empty() and rest == Vector2.ZERO and not home:
		to = clear_spot(b, to)
	var from := b.pos
	var astern := Vector2.INF
	# Out of a slip: back out past its mouth first, and on stern first until
	# there is room to turn (_plan_turn).
	var lead := 0.0
	var leaving := not b.lying_in.is_empty() and not (not into.is_empty() and (into.inner as Vector2).distance_to(b.lying_in.inner) < 0.1)
	if leaving and b.pos.distance_to(_slip_spot(b, b.lying_in)) < 1.5:
		from = (_lanes(b, b.lying_in) as Array)[0]
		lead = b.pos.distance_to(from)
	var p: PackedVector2Array
	if home and b.beached and b.off_beach.is_finite():
		# Up onto its bank: in from the water off it, bow first.
		p = water_path(from, b.off_beach)
		if p.is_empty() and from.distance_to(b.off_beach) < 1.0:
			p = PackedVector2Array([from])
		if not p.is_empty():
			p.append(b.berth)
	elif not into.is_empty():
		# Into it: lined up off its mouth, then bow first up the slip.
		var lanes := _lanes(b, into)
		p = PackedVector2Array() if not leaving and b.pos.distance_to(lanes[1]) < 0.01 else water_path(from, lanes[1])
		if p.is_empty() and from.distance_to(lanes[1]) < 0.5:
			p = PackedVector2Array([from])
		if not p.is_empty():
			p.append(lanes[0])
			p.append(to)
		if rest == Vector2.ZERO:
			rest = -(into.dir as Vector2)
	elif b.beached and b.off_beach.is_finite() and b.pos.distance_to(b.berth) < 1.0:
		# Pushed off the bank first, stern first out onto the water.
		astern = b.off_beach
		p = water_path(b.off_beach, to)
	else:
		p = water_path(from, to)
		if p.is_empty() and lead > 0.0:
			# (No open water off the slip's mouth: rowed straight out.)
			lead = 0.0
			p = water_path(b.pos, to)
		# Home to a berth inside its place's footprint (a fishers hut's pier,
		# blocked to the water grid): the last stretch straight in.
		if home and not p.is_empty() and p[p.size() - 1].distance_to(to) > 0.05:
			p.append(to)
	b.arrived = false
	b.rest_dir = rest if rest != Vector2.ZERO else (b.home_dir if home else Vector2.ZERO)
	if p.is_empty():
		return false
	b.astern = astern
	if leaving:
		b.lying_in = {}
	b.into = into
	if astern == Vector2.INF and p[0].distance_to(b.pos) > 0.01:
		p.insert(0, b.pos)
	b.path = p
	b.path_i = 0
	b.sailing = true
	b.after = PackedVector2Array()
	_plan_turn(b, lead)
	if lead > 0.0:
		_back_out(b, to)
	return true


## Where `b` would lie in slip `sl`: bow in, just short of its inner end.
func _slip_spot(b: Boat, sl: Dictionary) -> Vector2:
	return (sl.inner as Vector2) + (sl.dir as Vector2) * (hull_length(b) * 0.5 + 0.25)


## `p`'s water joined to open, deep water somewhere (cached per nav cell).
var _joined_memo := {}
func _joined(p: Vector2) -> bool:
	var c := _nearest_open(_cell(p), 6)
	if c.x == -99999:
		return false
	if not _joined_memo.has(c):
		_joined_memo[c] = open_water_spot(_center(c), 8.0, 30.0).is_finite() or _river_runs(c)
	return _joined_memo[c]


## `c` lies on a river a boat gets RIVER_RUN along.
const RIVER_RUN := 16.0
func _river_runs(c: Vector2i) -> bool:
	if gen.water_at(_center(c)) <= gen.settings.water_level + 0.1:
		return false
	var seen := {c: true}
	var next: Array[Vector2i] = [c]
	while not next.is_empty():
		var q: Vector2i = next.pop_back()
		if Vector2(q - c).length() * NAV_STEP >= RIVER_RUN:
			return true
		for o: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			if not seen.has(q + o) and _open(q + o):
				seen[q + o] = true
				next.append(q + o)
	return false


## Sends `b` to boatyard `yard` (any, not only its own): into its slip if
## that is free and the hull fits, else to a berth alongside the yard (at
## its own yard: its berth). [the spot, the landing by it, the heading] -
## or [] if there is no way.
func dock(b: Boat, yard: PlacedBuilding, go := true) -> Array:
	_ensure_nav()
	if yard == b.yard and not b.sailing and b.pos.distance_to(b.berth) < 0.5:
		return [b.berth, b.landing, b.home_dir] # (lying there already)
	if yard == b.yard:
		var lanes_ok := not b.slip or not water_path(b.pos, (_lanes(b, _slip(b.yard)) as Array)[1]).is_empty() or b.pos.distance_to(b.berth) < 1.5
		if not lanes_ok:
			return []
		if go and not sail(b, b.berth):
			return []
		if not go and not b.slip and water_path(b.pos, b.berth).is_empty():
			return []
		return [b.berth, b.landing, b.home_dir]
	var sl := _slip(yard)
	if not sl.is_empty() and _slip_free(yard, sl, b) and hull_beam(b) + 0.1 <= float(sl.width) \
			and hull_length(b) <= float(sl.length) * 2.0:
		var at := _slip_spot(b, sl)
		var lanes := _lanes(b, sl)
		if water_path(b.pos, lanes[1]).is_empty() and b.pos.distance_to(lanes[1]) > 0.5:
			return []
		if go and not sail(b, at, -(sl.dir as Vector2), sl):
			return []
		return [at, ashore((sl.inner as Vector2) - (sl.dir as Vector2) * 0.3, -(sl.dir as Vector2)), -(sl.dir as Vector2)]
	var spot := _berth_for(yard, b, false)
	if water_path(b.pos, spot[0]).is_empty():
		return []
	if go and not sail(b, spot[0], spot[2]):
		return []
	return [spot[0], spot[1], spot[2]]


## No other boat lies in `yard`'s slip `sl` or has it as its berth.
func _slip_free(yard: PlacedBuilding, sl: Dictionary, b: Boat) -> bool:
	for o in fleet:
		if o == b:
			continue
		if o.slip and o.yard == yard:
			return false
		for d: Dictionary in [o.lying_in, o.into]:
			if not d.is_empty() and (d.inner as Vector2).distance_to(sl.inner) < 0.1:
				return false
	return true


## The boatyard whose footprint holds `p` (or lies within `margin` of it),
## else null.
func yard_at(p: Vector2, margin := 0.0) -> PlacedBuilding:
	if not buildings.is_valid():
		return null
	for bd: PlacedBuilding in buildings.call():
		if bd.def_id == "boatyard" and _poly_dist(bd.footprint, p) <= margin:
			return bd
	return null


## The building whose footprint holds `p` (the nearest if several), or null.
func building_at(p: Vector2) -> PlacedBuilding:
	if not buildings.is_valid():
		return null
	for bd: PlacedBuilding in buildings.call():
		if bd.footprint.size() > 2 and Geometry2D.is_point_in_polygon(p, bd.footprint):
			return bd
	return null


## Distance from `p` to polygon `poly` (0 inside it; INF: no polygon).
static func _poly_dist(poly: PackedVector2Array, p: Vector2) -> float:
	if poly.size() < 3:
		return INF
	if Geometry2D.is_point_in_polygon(p, poly):
		return 0.0
	var best := INF
	for i in poly.size():
		var q := Geometry2D.get_closest_point_to_segment(p, poly[i], poly[(i + 1) % poly.size()])
		best = minf(best, p.distance_to(q))
	return best


## How near `p` comes to any building's footprint (INF: none about).
func building_dist(p: Vector2, ignore: PlacedBuilding = null) -> float:
	var best := INF
	if buildings.is_valid():
		for bd: PlacedBuilding in buildings.call():
			if bd != ignore:
				best = minf(best, _poly_dist(bd.footprint, p))
	if obstacles.is_valid():
		for fp: PackedVector2Array in obstacles.call():
			best = minf(best, _poly_dist(fp, p))
	return best


## `to`, or - with a building so near that `b`'s hull could reach into it,
## whichever way it lies - the nearest open water clear of them all.
func clear_spot(b: Boat, to: Vector2) -> Vector2:
	var need := hull_length(b) * 0.5 + 0.3
	if building_dist(to) >= need:
		return to
	for r in range(1, 24):
		var best := Vector2.INF
		for k in 24:
			var q := to + Vector2.from_angle(TAU * k / 24.0) * (r * 0.6)
			if _open(_cell(q)) and building_dist(q) >= need and (not best.is_finite() or q.distance_to(to) < best.distance_to(to)):
				best = q
		if best.is_finite():
			return best
	return to


func _process(delta: float) -> void:
	if gen == null:
		return
	for b in fleet:
		if b.sailing:
			_step(b, delta)
		elif b.rest_dir != Vector2.ZERO:
			var turn: float = float(SPECS[b.kind].turn) * 0.7 * delta
			b.dir = b.dir.rotated(clampf(b.dir.angle_to(b.rest_dir), -turn, turn)).normalized()
			b.aback = false
		_place(b, delta)
		_place_deck(b)
		if lord_boat == b and is_instance_valid(lord):
			lord.ride_at(seat(b, room(b) - 1)) # (the last seat, at the bow end)
	if not settled:
		_spread_small(delta)
	if wakes:
		wakes.update(self, delta)
	_lord_boarding()


## The lord rides to transport boat `b`'s landing to go aboard (the seat
## kept for him: the last). False if it lies out on the water or is full.
func board_lord(b: Boat, p_lord: PlayerRider) -> bool:
	lord = p_lord
	var at := landing_of(b)
	if not captained(b) or not at.is_finite() or lord_boat != null or free_seats(b) - _coming(b) <= 0:
		return false
	lord.walk_to(at)
	_lord_to = b
	_lord_order = lord.walk_orders
	return true


## On his way aboard: at the landing he steps on - sent elsewhere
## meanwhile (a new walk order), or it cast off, he doesn't.
func _lord_boarding() -> void:
	if _lord_to == null or not is_instance_valid(lord):
		return
	var b := _lord_to
	if lord.walk_orders != _lord_order or not fleet.has(b):
		_lord_to = null
		return
	if lord.is_moving():
		return
	_lord_to = null
	var at := landing_of(b)
	if at.is_finite() and lord.map_position().distance_to(at) < 3.0 and free_seats(b) > 0:
		lord_boat = b


## The lord off his boat onto the bank at `at`.
func lord_off(at: Vector2) -> void:
	if lord_boat == null or not is_instance_valid(lord):
		lord_boat = null
		return
	lord_boat = null
	lord.step_off(at)


# ---------------------------------------------------------------------------
# The player's boats: selecting, people and goods aboard
# ---------------------------------------------------------------------------

func select(b: Boat) -> void:
	if b == selected:
		return
	selected = b
	selection_changed.emit(b)


func set_hovered(b: Boat) -> void:
	if b == hovered:
		return
	hovered = b
	selection_changed.emit(selected)


static func captained(b: Boat) -> bool:
	return b != null and CAPTAINED.has(b.kind)


## The transport boat under screen point `screen` (window pixels, seen
## through `cam`): within its hull's outline as the camera sees it - the
## line from stern to bow, as wide as its beam (and a little slack).
func pick(screen: Vector2, cam: Camera3D, slack := 4.0) -> Boat:
	var best: Boat = null
	var best_d := INF
	for b in fleet:
		if not captained(b) or not is_instance_valid(b.node):
			continue
		var y := b.node.position.y + 0.2
		var half := hull_length(b) * 0.5
		var a3 := Vector3(b.pos.x - b.dir.x * half, y, b.pos.y - b.dir.y * half)
		var c3 := Vector3(b.pos.x + b.dir.x * half, y, b.pos.y + b.dir.y * half)
		if cam.is_position_behind(a3) or cam.is_position_behind(c3):
			continue
		var a := cam.unproject_position(a3)
		var c := cam.unproject_position(c3)
		var mid := Vector3(b.pos.x, y, b.pos.y)
		var side := Vector3(b.dir.y, 0, -b.dir.x) * hull_beam(b) * 0.5
		var w := cam.unproject_position(mid + side).distance_to(cam.unproject_position(mid))
		var q := Geometry2D.get_closest_point_to_segment(screen, a, c)
		var d := q.distance_to(screen)
		if d <= w + slack and d < best_d:
			best = b
			best_d = d
	return best


## Moored at its berth (not sailing).
func at_berth(b: Boat) -> bool:
	return not b.sailing and b.pos.distance_to(b.berth) < 1.0


## Where people step aboard `b` now: its landing, wherever it lies against
## a bank; INF while out on the water.
func landing_of(b: Boat) -> Vector2:
	if b.sailing:
		return Vector2.INF
	if b.landed.is_finite():
		return b.landed
	return b.landing if at_berth(b) else Vector2.INF


## Spearmen `indices` go aboard transport boat `b` (as many as it has
## seats for): they walk to its landing, then step on (task "boat").
## How many go; 0 if it lies out on the water or is full.
func board_men(b: Boat, indices: Array) -> int:
	if spearmen == null or not captained(b):
		return 0
	var at := landing_of(b)
	if not at.is_finite():
		return 0
	if not spearmen.task_done.is_connected(_on_task_done):
		spearmen.task_done.connect(_on_task_done)
	var seats := free_seats(b) - _coming(b)
	var n := 0
	for i: int in indices:
		if n >= seats:
			break
		var s := spearmen.man(i)
		if s == null or spearmen.riding(i):
			continue
		_boarding[s] = b
		spearmen.put(i, s.pos) # (out of a drill or a chase: free for the task)
		spearmen.work(i, [["walk", at]], "boat")
		n += 1
	return n


## Spearmen on their way aboard: Spearman -> Boat.
var _boarding := {}


func _coming(b: Boat) -> int:
	var n := 0
	for s: Object in _boarding:
		if _boarding[s] == b:
			n += 1
	return n


func _on_task_done(index: int, tag: String) -> void:
	if tag != "boat":
		return
	var s := spearmen.man(index)
	var b: Boat = _boarding.get(s)
	_boarding.erase(s)
	if b == null or not fleet.has(b) or free_seats(b) <= 0:
		return
	var at := landing_of(b)
	if not at.is_finite() or s.pos.distance_to(at) > 8.0:
		return # (it cast off meanwhile)
	b.riders.append(s)
	spearmen.board(index, func() -> Vector3:
		var k := b.riders.find(s)
		return seat(b, 1 + maxi(k, 0)))


## Everyone aboard steps off onto the bank by `at`, a little apart.
func unload_riders(b: Boat, at: Vector2) -> void:
	if spearmen == null:
		b.riders.clear()
		if lord_boat == b:
			lord_off(at)
		return
	var k := 0
	for s: Object in b.riders:
		var i := spearmen.index_of(s)
		if i < 0:
			continue
		spearmen.step_off(i, _off_spot(b, at, k))
		k += 1
	b.riders.clear()
	if lord_boat == b:
		lord_off(_off_spot(b, at, k))


## Where the `k`th one aboard steps off by landing `at`: a little apart,
## inland from the boat, on ground they can stand on (a town deck's planks,
## not the water beside them).
func _off_spot(b: Boat, at: Vector2, k: int) -> Vector2:
	var inland := (at - b.pos).normalized()
	var side := inland.orthogonal()
	for r: float in [0.0, 0.4, 0.8, 1.2]:
		var q := at + inland * (0.5 + r) + side * (float(k) - 1.0) * 0.7
		if not standable.is_valid() or standable.call(q):
			return q
	return at


## Seats for people: 0 the captain's (the stern), the rest for riders.
func free_seats(b: Boat) -> int:
	return maxi(room(b) - 1 - b.riders.size() - (1 if lord_boat == b else 0), 0)


func cargo_total(b: Boat) -> int:
	var n := 0
	for r: String in b.cargo:
		n += int(b.cargo[r])
	return n


func cargo_room(b: Boat) -> int:
	return maxi(int(CARGO_CAP.get(b.kind, 0)) - cargo_total(b), 0)


## Where `b` stops to reach `ground` from the water: [the water spot, the
## dry spot by it where people step ashore, the heading it lies at -
## alongside the bank], or [] if no water is near enough.
func shore_stop(b: Boat, ground: Vector2, reach := 18.0) -> Array:
	_ensure_nav()
	var cell := _nearest_open(_cell(ground), int(ceil(reach / NAV_STEP)))
	if cell.x == -99999:
		return []
	var open := _center(cell)
	var to := ground - open
	if to.length() < 0.01:
		return [open, ground, b.dir]
	var d := to.normalized()
	# The bank on the way in.
	var bank := ground
	for i in 200:
		var p := open + d * (i * 0.15)
		if not gen.is_water(p, 0.0):
			bank = p
			break
	# Alongside it: the hull's middle half a beam and a little off the bank
	# (not closer in than the water lets it float), turned along the bank.
	# (A town deck's rim has its mooring posts out to ~0.9 off the planks:
	# the hull lies outside them.)
	var deck := gen.on_deck(bank + d * 0.3)
	var stop := bank - d * (hull_beam(b) * 0.5 + (1.0 if deck else 0.35))
	if not gen.is_water(stop, -0.02):
		stop = open
	var along := d.orthogonal()
	if along.dot(b.dir) < 0.0:
		along = -along
	# The bank bends: out from it until bow and stern float too.
	var half := hull_length(b) * 0.45
	for i in 16:
		if gen.is_water(stop + along * half, -0.01) and gen.is_water(stop - along * half, -0.01):
			break
		stop -= d * 0.3
	# Not with bow, middle or stern in a building's footprint (a pier).
	var room := hull_beam(b) * 0.5 + 0.15
	var tries := 0
	while tries < 30 and (building_dist(stop) < room or building_dist(stop + along * half) < room or building_dist(stop - along * half) < room):
		stop = stop.move_toward(open, 0.3) if stop.distance_to(open) > 0.3 else clear_spot(b, open)
		tries += 1
		if stop.distance_to(open) < 0.01:
			stop = clear_spot(b, open)
			break
	return [stop, ashore(bank + d * (0.6 if deck else 0.35), d), along]


## The goods on deck as icon stacks (Storage's), refreshed when they change.
func refresh_deck(b: Boat) -> void:
	for sp in b.deck:
		if is_instance_valid(sp):
			sp.queue_free()
	b.deck.clear()
	for r: String in Buildings.STORED:
		var n := int(b.cargo.get(r, 0))
		if n <= 0:
			continue
		var sp := Sprite3D.new()
		sp.texture = Storage._stack_texture(r, clampi(ceili(n / 4.0), 1, 4), b.food if r == "food" else [])
		sp.pixel_size = CameraController.SPRITE_PIXEL
		sp.centered = false
		sp.offset = Vector2(-sp.texture.get_width() * 0.5, 0)
		sp.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		sp.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
		sp.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
		sp.double_sided = true
		Villagers.flat(sp)
		add_child(sp)
		b.deck.append(sp)


func _place_deck(b: Boat) -> void:
	if b.deck.is_empty():
		return
	var l := hull_length(b)
	var n := b.deck.size()
	var floor_y := seat(b, 0).y
	for i in n:
		var t := (float(i) + 0.5) / n - 0.5 # along the middle, stern to bow
		var p := b.pos + b.dir * (t * l * 0.45)
		b.deck[i].position = Vector3(p.x, floor_y, p.y)


func _step(b: Boat, delta: float) -> void:
	if b.astern == Vector2.INF and (b.spin != 0.0 or _tight(b)):
		_step_tight(b, delta)
		return
	b.aback = b.astern != Vector2.INF
	b.backing = move_toward(b.backing, float(b.aback), delta * 1.6)
	var full: float = float(SPECS[b.kind].speed) * delta
	var step := full
	var turn: float = float(SPECS[b.kind].turn) * delta
	var moved := 0.0
	# The bow swings round at most `turn` a second and the hull goes on along
	# it - a wide arc - slowing hard while the way lies off the bow (so it
	# comes round in its own length instead of circling a waypoint). A turn
	# never takes it off the open water: there it follows the path's line.
	var turned := false
	var swung := 0.0
	if b.astern != Vector2.INF:
		# Backing water: along the slip, the bow kept as it lies.
		var to := b.astern - b.pos
		var go := minf(full * 0.45, to.length())
		b.pos += to.normalized() * go if to.length() > 0.0 else Vector2.ZERO
		moved = go
		step = 0.0
		if b.pos.distance_to(b.astern) < 0.01:
			b.astern = Vector2.INF
	while b.path_i < b.path.size() and step > 0.0:
		var to := b.path[b.path_i] - b.pos
		var d := to.length()
		var last := b.path_i == b.path.size() - 1
		# Waypoints on the way count as passed a little before them (the arc
		# cuts the corner); the last one is reached exactly.
		if d < 0.001 or (not last and d < 1.0):
			b.path_i += 1
			continue
		var want := to / d
		if not turned:
			swung = clampf(b.dir.angle_to(want), -turn, turn)
			b.dir = b.dir.rotated(swung).normalized()
			turned = true
		var go := minf(step * clampf((b.dir.dot(want) - 0.1) * 1.25, 0.12, 1.0), d)
		var move := want
		if not (last and d < hull_length(b) * 0.6):
			move = (b.dir * 0.7 + want * 0.3).normalized()
			if move.dot(want) < 0.2 or not _open(_cell(b.pos + move * (go + 0.5))):
				move = want
		if move == want and d <= go:
			b.pos = b.path[b.path_i]
			b.path_i += 1
		else:
			b.pos += move * go
		moved += go
		step = 0.0
	# The oars keep time with the way it makes - or with the swing: turning
	# on the spot is hard rowing too. (A heading turned +a on the map swings
	# the bow toward the hull's -X side: Basis(UP, atan2(dir.x, dir.y)).)
	var hard := -swung / maxf(turn, 0.0001) if turn > 0.0 else 0.0
	b.steer = move_toward(b.steer, hard, delta * 1.6)
	b.speed = moved / maxf(delta, 0.0001)
	var pace := maxf(moved / maxf(full, 0.0001), absf(b.steer))
	b.stroke = fmod(b.stroke + delta * STROKE_RATE * clampf(pace, 0.35, 1.0), 1.0)
	if b.path_i >= b.path.size():
		_arrive(b)


## Narrow water (a small river, a slip; the user, 2026-12-29: "boats stop
## swinging over banks"): the hull lies along its way, bow and stern both on
## the line it follows. Facing the wrong way it goes stern first, up to where
## its whole length has room to turn (_plan_turn).
const TIGHT_ROOM := 1.5
const ABACK := 0.6
func _step_tight(b: Boat, delta: float) -> void:
	var full: float = float(SPECS[b.kind].speed) * delta
	var turn: float = float(SPECS[b.kind].turn) * delta
	var along := _chord(b)
	var swung := 0.0
	var moved := 0.0
	if b.spin != 0.0:
		var left := fposmod(b.dir.angle_to(along) * b.spin, TAU)
		if left > TAU - 0.3:
			left = 0.0 # (just past it)
		swung = minf(turn, left) * b.spin
		b.dir = b.dir.rotated(swung).normalized()
		b.aback = false
		if left <= turn:
			b.spin = 0.0
	else:
		b.aback = b.dir.dot(along) < 0.0
		var off := b.dir.angle_to(-along if b.aback else along)
		swung = clampf(off, -turn, turn)
		b.dir = b.dir.rotated(swung).normalized()
		var step := full * (ABACK if b.aback else 1.0) * clampf(1.0 - (absf(off) - 0.1) * 2.5, 0.12, 1.0)
		while b.path_i < b.path.size() and step > 0.0:
			var at := b.path[b.path_i]
			var d := b.pos.distance_to(at)
			var go := minf(step, d)
			b.pos = at if d <= step else b.pos.move_toward(at, go)
			moved += go
			step -= go
			if d > go:
				break
			b.path_i += 1
			if at == b.turn_at:
				b.turn_at = Vector2.INF
				if b.aback:
					b.spin = _swing_side(b, b.pos, b.dir, _chord(b))
				if b.spin != 0.0:
					break
	b.backing = move_toward(b.backing, float(b.aback), delta * 1.6)
	b.steer = move_toward(b.steer, -swung / maxf(turn, 0.0001) if turn > 0.0 else 0.0, delta * 1.6)
	b.speed = moved / maxf(delta, 0.0001)
	var pace := maxf(moved / maxf(full, 0.0001), absf(b.steer))
	b.stroke = fmod(b.stroke + delta * STROKE_RATE * clampf(pace, 0.35, 1.0), 1.0)
	if b.path_i >= b.path.size() and b.spin == 0.0:
		_arrive(b)


## Too little water round `b` to swing about freely: _step_tight's.
func _tight(b: Boat) -> bool:
	return not _room_round(b.pos, hull_length(b) * 0.5 + TIGHT_ROOM)


## Water (no pier or slip in it) all round `p` within `r`.
func _room_round(p: Vector2, r: float) -> bool:
	for k in 12:
		var out := Vector2.from_angle(TAU * k / 12.0) * r
		if not _afloat(p + out) or not _afloat(p + out * 0.55):
			return false
	return true


func _afloat(p: Vector2) -> bool:
	return gen.is_water(p, 0.0) and not _dry.has(_cell(p))


## The line from a point of `b`'s way just behind it to one just ahead (its
## ends lie on them), as a direction.
func _chord(b: Boat) -> Vector2:
	var r := hull_length(b) * 0.4
	var ahead := b.pos
	var last := Vector2.ZERO
	var left := r
	var i := b.path_i
	while i < b.path.size() and left > 0.0:
		var to := b.path[i] - ahead
		var d := to.length()
		if d > 0.001:
			last = to / d
			ahead += last * minf(d, left)
			left -= d
		i += 1
	if left > 0.0:
		if last == Vector2.ZERO: # (at its end: as it came)
			last = b.way_dir()
		ahead += last * left
	var behind := b.pos
	left = r
	i = mini(b.path_i, b.path.size()) - 1
	while i >= 0 and left > 0.0:
		var to := b.path[i] - behind
		var d := to.length()
		if d > 0.001:
			behind += to / d * minf(d, left)
			left -= d
		i -= 1
	if left > 0.0: # (before its start: as it lay)
		behind -= (b.dir if b.dir.dot(ahead - behind) >= 0.0 else -b.dir) * left
	var line := ahead - behind
	return line.normalized() if line.length() > 0.01 else b.dir


## `b`'s hull at `p`, its bow toward `dir`: all of it over water.
func _hull_fits(b: Boat, p: Vector2, dir: Vector2) -> bool:
	var l := hull_length(b) * 0.5
	var w := hull_beam(b) * 0.5
	var side := dir.orthogonal()
	for e: Vector2 in [Vector2(0.95, 0.0), Vector2(0.65, 0.7), Vector2(0.3, 1.0)]:
		for s: float in [-1.0, 1.0]:
			if not _afloat(p + dir * l * e.x + side * w * e.y * s) or not _afloat(p - dir * l * e.x + side * w * e.y * s):
				return false
	return true


## The side (-1 / 1, the shorter way first) `b` can swing round to at `p`,
## from heading `from` to `to`, with no end over a bank; 0: neither.
func _swing_side(b: Boat, p: Vector2, from: Vector2, to: Vector2) -> float:
	var a := from.angle_to(to)
	for turn: float in [a, a - signf(a) * TAU if a != 0.0 else TAU]:
		# (Halfway round first: it is there that it mostly fails.)
		if not _hull_fits(b, p, from.rotated(turn * 0.5)):
			continue
		var n := ceili(absf(turn) / 0.2)
		var fits := true
		for k in range(1, n):
			if not _hull_fits(b, p, from.rotated(turn * k / n)):
				fits = false
				break
		if fits:
			return signf(turn)
	return 0.0


## `b`, its path just laid, faces away from it: finds the first place on it
## (past `lead`, out of its slip) with room to turn round, and has it turn
## there. None, or a short way: it goes stern first all along.
const TURN_FOR := 9.0
const TURN_ASIDE: Array[float] = [0.0, 1.6, -1.6, 3.2, -3.2, 4.8, -4.8]
func _plan_turn(b: Boat, lead: float) -> void:
	b.turn_at = Vector2.INF
	b.spin = 0.0
	if b.astern != Vector2.INF or b.path.size() < 2 or b.dir.dot(_chord(b)) >= 0.0:
		return
	var total := 0.0
	for i in b.path.size() - 1:
		total += b.path[i].distance_to(b.path[i + 1])
	if total - lead < TURN_FOR and b.into.is_empty():
		return
	# (Lined up for a slip it can no longer turn.)
	var last := b.path.size() - (2 if not b.into.is_empty() else 1)
	var went := 0.0
	for i in last:
		var a := b.path[i]
		var d := a.distance_to(b.path[i + 1])
		if d < 0.01:
			continue
		var t := (b.path[i + 1] - a) / d
		var s := 0.0
		while s < d:
			if went + s >= lead:
				var p := a + t * s
				# (Its way keeps to the inner bank: also out beside it.)
				for off: float in TURN_ASIDE:
					var q := p + t.orthogonal() * off
					if off != 0.0 and (not _open(_cell(q)) or not _clear(p, q)):
						continue
					if _swing_side(b, q, -t, t) == 0.0:
						continue
					b.turn_at = q
					if off == 0.0:
						b.path.insert(i + 1, q)
						return
					# Out to it at a slant, and as gently back.
					var from := a + t * maxf(s - absf(off) * 1.5, 0.0)
					var on := a + t * minf(s + absf(off) * 1.5, d)
					if went + maxf(s - absf(off) * 1.5, 0.0) < lead or not _clear(from, q):
						from = p
					if not _clear(q, on):
						on = p
					b.path.insert(i + 1, on)
					b.path.insert(i + 1, q)
					b.path.insert(i + 1, from)
					return
			s += NAV_STEP
		went += d


## Out of its slip into a narrow river `b` backs away from where it is going,
## as a cart out of a yard, then goes on bow first - rather than stern first
## for long (no room to turn on the first BACK_FAR of its way).
const BACK_FAR := 12.0
func _back_out(b: Boat, to: Vector2) -> void:
	var out := b.path[1] # (off the slip's mouth: sail)
	if b.path.size() < 3 or _room_round(out, hull_length(b) * 0.5 + TIGHT_ROOM) \
			or b.turn_at.is_finite() and b.turn_at.distance_to(out) < BACK_FAR:
		return
	var on := b.path[b.path.size() - 1]
	for i in range(2, b.path.size()):
		if b.path[i].distance_to(out) > 2.0:
			on = b.path[i]
			break
	var away := (out - on).normalized()
	for far: float in [6.0, 5.0, 4.2]:
		for k in 9:
			var q := out + away.rotated(ceilf(k * 0.5) * 0.16 * (1.0 if k % 2 == 0 else -1.0)) * far
			if not _open(_cell(q)) or not _clear(out, q):
				continue
			var way := water_path(q, to)
			if way.size() < 2:
				continue
			if not b.into.is_empty() or b.path[b.path.size() - 1].distance_to(way[way.size() - 1]) > 0.05:
				# (Its last stretch, into a slip or a berth, is not the grid's.)
				way = water_path(q, out)
				way.append_array(b.path.slice(2))
			b.path = PackedVector2Array([b.path[0], out, q])
			b.after = way
			b.turn_at = Vector2.INF
			return


func _arrive(b: Boat) -> void:
	if not b.after.is_empty():
		b.path = b.after
		b.after = PackedVector2Array()
		b.path_i = 0
		_plan_turn(b, 0.0)
		return
	if b.sailing:
		b.sailing = false
		b.arrived = true
		# In a tight spot, or in a slip, it lies the way it came if it can't
		# swing round to how it should.
		if b.rest_dir != Vector2.ZERO and b.dir.dot(b.rest_dir) < 0.0 and (not b.into.is_empty() \
				or _tight(b) and _swing_side(b, b.pos, b.dir, b.rest_dir) == 0.0):
			b.rest_dir = -b.rest_dir
		b.spin = 0.0
		b.turn_at = Vector2.INF
		b.lying_in = b.into
		b.into = {}
		b.speed = 0.0
		b.steer = 0.0


## The boat on the water: at its spot, turned along its heading, rocking.
func _place(b: Boat, delta: float) -> void:
	b.phase += delta * (1.6 if b.sailing else 1.0)
	var y := water_y(b.pos) + sin(b.phase) * BOB
	var basis := Basis(Vector3.UP, atan2(b.dir.x, b.dir.y))
	# Pulled up on the bank: still, its bow lifted onto the ground (eased in
	# over the last stretch up).
	var up := 0.0
	if b.beached:
		up = clampf(1.0 - b.pos.distance_to(b.berth) / 1.5, 0.0, 1.0)
	if up > 0.0:
		y = lerpf(y, maxf(water_y(b.pos), gen.surface_at(b.pos + b.dir * hull_length(b) * 0.25) - 0.05) + 0.1, up)
		basis = basis * Basis(Vector3.RIGHT, -0.12 * up) \
			* Basis(Vector3.FORWARD, sin(b.phase * 0.8 + 1.0) * ROLL * (1.0 - up))
	else:
		basis = basis * Basis(Vector3.FORWARD, sin(b.phase * 0.8 + 1.0) * ROLL) \
			* Basis(Vector3.RIGHT, sin(b.phase * 0.6) * ROLL * 0.5)
	var s := _scale(b)
	b.node.transform = Transform3D(basis.scaled(Vector3.ONE * s), Vector3(b.pos.x, y, b.pos.y))
	_row(b, delta)


## Where a person aboard stands or sits (world position of their feet):
## spot `i` of the mesh's "crew" (BoatGen; wrapping round), else along the
## middle from the stern forward.
func seat(b: Boat, i := 0) -> Vector3:
	var crew := crew_spots(b)
	if crew.is_empty():
		var l := hull_length(b)
		var p := b.pos + b.dir * (-l * 0.22 + i * l * 0.22)
		return Vector3(p.x, water_y(b.pos) + 0.05 + sin(b.phase) * BOB, p.y)
	return b.node.transform * crew[i % crew.size()]


## The mesh's crew spots (model units; empty for the stand-in). A kind
## seating more than its model has spots (SEATS) gets the rest between
## them, sitting two abreast.
func crew_spots(b: Boat) -> PackedVector3Array:
	var m := b.node.mesh if b.node else null
	var spots: PackedVector3Array = m.get_meta("crew", PackedVector3Array()) if m and m.has_meta("crew") else PackedVector3Array()
	var want := int(SEATS.get(b.kind, 0))
	if spots.size() < 2 or spots.size() >= want:
		return spots
	if not _seat_memo.has(m):
		var out := PackedVector3Array(spots)
		var i := 0
		while out.size() < want:
			var a := spots[1 + i % (spots.size() - 1) - 1]
			var c := spots[1 + i % (spots.size() - 1)]
			var mid := a.lerp(c, 0.5)
			mid.x += 0.11 * (1.0 if i % 2 == 0 else -1.0) * (1.0 + i / (spots.size() - 1))
			out.insert(out.size() - 1, mid) # (the last spot stays the bow's)
			i += 1
		_seat_memo[m] = out
	return _seat_memo[m]


var _seat_memo := {}


## How many people a boat takes (its crew spots; the stand-in: 2).
func room(b: Boat) -> int:
	var n := crew_spots(b).size()
	return n if n > 0 else 2


## Hull length / beam on the water (world units).
func hull_length(b: Boat) -> float:
	var m := b.node.mesh
	return (float(m.get_meta("length")) if m.has_meta("length") else m.get_aabb().size.z) * _scale(b)


func hull_beam(b: Boat) -> float:
	var m := b.node.mesh
	return (float(m.get_meta("beam")) if m.has_meta("beam") else m.get_aabb().size.x) * _scale(b)


func water_y(p: Vector2) -> float:
	return maxf(gen.settings.water_level, gen.water_at(p))


# ---------------------------------------------------------------------------
# Where boats go
# ---------------------------------------------------------------------------

## Open water out from `from` to fish at: well off the shore, `near`..`far`
## away, reachable, with `room` m of water all round. INF if there is none.
func open_water_spot(from: Vector2, near := 8.0, far := 26.0, room := 2.5) -> Vector2:
	_ensure_nav()
	# (From deep in a slip or a narrow inlet: out from the nearest open water.)
	if _nearest_open(_cell(from), 6).x == -99999:
		var c := _nearest_open(_cell(from), 16)
		if c.x != -99999:
			from = _center(c)
	for tries in 40:
		var a := _rng.randf() * TAU
		var p := from + Vector2.from_angle(a) * _rng.randf_range(near, far)
		if _deep(p, room) and not water_path(from, p).is_empty():
			return p
	return Vector2.INF


## Shallows by a shore `near`..`far` from `from` (the reed beds): water a
## boat floats in with land close by. INF if there is none.
func shallows_spot(from: Vector2, near := 6.0, far := 24.0) -> Vector2:
	_ensure_nav()
	for tries in 60:
		var a := _rng.randf() * TAU
		var p := from + Vector2.from_angle(a) * _rng.randf_range(near, far)
		var c := _cell(p)
		if not _open(c) or _deep(p, 2.4):
			continue
		if not water_path(from, p).is_empty():
			return _center(c)
	return Vector2.INF


## Water all round `p` within `r`.
func _deep(p: Vector2, r: float) -> bool:
	if not _open(_cell(p)):
		return false
	for k in 8:
		if not _open(_cell(p + Vector2.from_angle(TAU * k / 8.0) * r)):
			return false
	return true


## The way over the water from `a` to `b` (each snapped to the nearest
## open cell), pulled straight where the water is open; empty if none.
func water_path(a: Vector2, b: Vector2) -> PackedVector2Array:
	_ensure_nav()
	var ca := _nearest_open(_cell(a), 6)
	var cb := _nearest_open(_cell(b), 6)
	if ca.x == -99999 or cb.x == -99999:
		return PackedVector2Array()
	var ids := _nav.get_id_path(ca, cb)
	if ids.is_empty():
		return PackedVector2Array()
	var pts := PackedVector2Array([a])
	for c in ids:
		pts.append(_center(c))
	# The last stretch in to the bank (alongside it) may leave the open
	# grid: still water it floats in.
	if _open(_cell(b)) or (gen.is_water(b, -0.02) and pts[pts.size() - 1].distance_to(b) < 4.0 and building_dist(b) > 1.0):
		pts.append(b)
	# Pull it straight: from each point on to the farthest one in sight.
	var out := PackedVector2Array([pts[0]])
	var i := 0
	while i < pts.size() - 1:
		var j := pts.size() - 1
		while j > i + 1 and not _clear(pts[i], pts[j]):
			j -= 1
		out.append(pts[j])
		i = j
	return out


func _clear(a: Vector2, b: Vector2) -> bool:
	var n := int(ceil(a.distance_to(b) / (NAV_STEP * 0.4)))
	for k in range(1, n):
		if not _open(_cell(a.lerp(b, float(k) / n))):
			return false
	return true


## A berth on open water out from `yard`'s shore (beside the other boats
## moored there) and the dry spot on the bank by it: [berth, landing].
func _berth_for(yard: PlacedBuilding, b: Boat, slip_ok := true) -> Array:
	_ensure_nav()
	# The yard's slip, while free and the hull fits in it.
	var sl := _slip(yard) if slip_ok else {}
	if not sl.is_empty():
		var taken := false
		for o in boats_of(&"", yard):
			taken = taken or o.slip
		var half_l := hull_length(b) * 0.5
		# (Its stern may stick out past the mouth - the user, 2026-12-17 -
		# its sides only clear of the piers; the oars rest across the decks.)
		var lanes := _lanes(b, sl)
		# (Its mouth on water joined to the open lake, not a pocket cut off.)
		var reach := _open(_cell(lanes[1])) and _nearest_open(_cell(lanes[0]), 6).x != -99999 \
				and _joined(lanes[1])
		if not taken and reach and hull_length(b) <= float(sl.length) * 2.0 and hull_beam(b) + 0.1 <= float(sl.width):
			var d: Vector2 = sl.dir
			var at: Vector2 = sl.inner + d * (half_l + 0.25)
			var landing := ashore(sl.inner - d * 0.3, -d)
			return [at, landing, -d, true]
	var c := _yard_pos(yard)
	var out := _out_dir(c)
	# The shore along that way.
	var shore := c
	for k in 120:
		shore = c + out * (k * 0.15)
		if gen.is_water(shore, 0.0):
			break
	# Side by side along the bank, alternating left and right, clear of the
	# yard's own front; each bow out, its stern just off the bank, where
	# people step aboard.
	var n := 0
	for o in boats_of(&"", yard):
		if not o.slip:
			n += 1
	var side := out.orthogonal()
	var yard_half := _yard_half(yard, side)
	var beam := hull_beam(b)
	var k := n / 2
	var off := (yard_half + beam * 0.5 + 0.6 + k * BERTH_GAP) * (1.0 if n % 2 == 0 else -1.0)
	# Clear of the boat in the slip too (its stern sticks out past the yard).
	for o in boats_of(&"", yard):
		if o.slip:
			var sx := (o.berth - c).dot(side)
			var need := hull_beam(o) * 0.5 + beam * 0.5 + 1.0
			if absf(off - sx) < need:
				off = sx + need * signf(off if off != 0.0 else 1.0)
	var half := hull_length(b) * 0.5
	var sgn := 1.0 if off >= 0.0 else -1.0
	var along := shore
	var berth := shore
	for attempt in 12:
		along = shore + side * off
		# The bank right there (it bends): from inland out to the water.
		for i in 80:
			var p := along + out * (i * 0.15 - 4.0)
			if gen.is_water(p, 0.0):
				along = p
				break
		# Out until the whole hull floats: stern, middle and bow on open water.
		berth = along + out * (half + BERTH_OUT)
		for i in 30:
			if _open(_cell(berth)) and _open(_cell(berth + out * half * 0.8)) and gen.is_water(berth - out * half, -0.02):
				break
			berth += out * 0.4
		# Its hull clear of the other boats lying there (the slip's stern
		# sticking out too) and of the buildings: else further along.
		if _berth_clear(b, berth, out):
			break
		off += sgn * 1.2
	# (Never left on land: a bank that bends away, a yard by a narrow
	# inlet - the nearest open water instead.)
	if not gen.is_water(berth, -0.02) or _nearest_open(_cell(berth), 3).x == -99999:
		var oc := _nearest_open(_cell(berth), 20)
		if oc.x != -99999:
			berth = _center(oc)
	if not _berth_clear(b, berth, out):
		berth = clear_spot(b, berth)
	# The landing: the last dry ground walking back from the stern, moved
	# along the bank off any building (the yard's piers).
	var landing := along - out * 0.4
	var stern := berth - out * half
	for i in 60:
		var p := stern - out * (i * 0.15)
		if not gen.is_water(p, 0.05):
			landing = p - out * 0.3
			break
	return [berth, ashore(landing, out), out]


## `b` lying at `at` heading `dir`: its hull clear of every other boat's
## (where it lies, or its berth if it is out) and of the buildings.
func _berth_clear(b: Boat, at: Vector2, dir: Vector2, ignore: PlacedBuilding = null) -> bool:
	var h := hull_length(b) * 0.5
	var a0 := at - dir * h
	var a1 := at + dir * h
	for k in 5:
		if building_dist(at + dir * h * (k - 2) * 0.45, ignore) < hull_beam(b) * 0.5 + 0.2:
			return false
	for o in fleet:
		if o == b:
			continue
		var op := o.pos if not o.sailing else o.berth
		var od := o.dir if not o.sailing else o.home_dir
		var oh := hull_length(o) * 0.5
		var need := (hull_beam(o) + hull_beam(b)) * 0.5 + 0.5
		if _seg_dist(a0, a1, op - od * oh, op + od * oh) < need:
			return false
	return true


static func _seg_dist(p0: Vector2, p1: Vector2, q0: Vector2, q1: Vector2) -> float:
	if Geometry2D.segment_intersects_segment(p0, p1, q0, q1) != null:
		return 0.0
	return minf(minf(p0.distance_to(Geometry2D.get_closest_point_to_segment(p0, q0, q1)),
		p1.distance_to(Geometry2D.get_closest_point_to_segment(p1, q0, q1))),
		minf(q0.distance_to(Geometry2D.get_closest_point_to_segment(q0, p0, p1)),
		q1.distance_to(Geometry2D.get_closest_point_to_segment(q1, p0, p1))))


## A spot people can stand on near `p` (standable), searched in rings round
## it - first inland along `inland` - else `p`.
func ashore(p: Vector2, inland := Vector2.ZERO) -> Vector2:
	if not standable.is_valid() or standable.call(p):
		return p
	for r: float in [0.5, 1.0, 1.5, 2.0, 3.0, 4.0, 5.0, 6.5, 8.0]:
		if inland != Vector2.ZERO and standable.call(p + inland * r):
			return p + inland * r
		for k in 12:
			var q := p + Vector2.from_angle(TAU * k / 12.0) * r
			if standable.call(q):
				return q
	return p


## From `c` toward the most open water a boat floats in (the lake, not a
## stream beside it): the direction whose ray runs longest over open cells.
func _out_dir(c: Vector2) -> Vector2:
	var best := Vector2(1, 0)
	var best_n := -1
	for k in 36:
		var d := Vector2.from_angle(TAU * k / 36.0)
		var n := 0
		var started := false
		for i in 60:
			var open := _open(_cell(c + d * (i * 0.5)))
			if open:
				started = true
				n += 1
			elif started:
				break
			elif i > 24:
				break
		if n > best_n:
			best_n = n
			best = d
	return best


## Half the yard's width along its bank (world units): its footprint
## measured along `along` (any way: the longer side).
func _yard_half(yard: PlacedBuilding, along := Vector2.ZERO) -> float:
	var mi := yard.node as MeshInstance3D if yard and is_instance_valid(yard.node) else null
	if mi == null or mi.mesh == null:
		return 2.0
	var fp: Vector2 = mi.mesh.get_meta("footprint", Vector2(mi.mesh.get_aabb().size.x, mi.mesh.get_aabb().size.z))
	if along == Vector2.ZERO:
		return maxf(fp.x, fp.y) * 0.5 * mi.global_basis.get_scale().x
	var bx := mi.global_basis.x
	var bz := mi.global_basis.z
	return absf(Vector2(bx.x, bx.z).dot(along)) * fp.x * 0.5 + absf(Vector2(bz.x, bz.z).dot(along)) * fp.y * 0.5


## The yard's slip in world units (the building's "berth" meta, the
## shipyard session's dock): {inner, mouth (on its middle line), dir (inner
## -> mouth), length, width}; {} if it has none.
func _slip(yard: PlacedBuilding) -> Dictionary:
	var mi := yard.node as MeshInstance3D if yard and is_instance_valid(yard.node) else null
	if mi == null or mi.mesh == null or not mi.mesh.has_meta("berth"):
		return {}
	var m: Vector4 = mi.mesh.get_meta("berth")
	var xf := mi.global_transform
	var a := xf * Vector3(m.x, 0.0, m.y)
	var z := xf * Vector3(m.x, 0.0, m.z)
	var inner := Vector2(a.x, a.z)
	var mouth := Vector2(z.x, z.z)
	var w := (xf.basis * Vector3(m.w, 0, 0)).length()
	if inner.distance_to(mouth) < 0.5:
		return {}
	return {"inner": inner, "mouth": mouth, "dir": (mouth - inner).normalized(),
		"length": inner.distance_to(mouth), "width": w}


## The way in and out of slip `sl` for `b`: [just off its mouth, further
## out where it lines up] (open water).
func _lanes(b: Boat, sl: Dictionary) -> Array:
	_ensure_nav()
	var d: Vector2 = sl.dir
	var near: Vector2 = (sl.mouth as Vector2) + d * (hull_length(b) * 0.55 + 0.4)
	# A small river: only out to its middle, and round there.
	if not _open(_cell(near)):
		for i in range(1, 12):
			var q := near - d * (i * 0.4)
			if _open(_cell(q)):
				return [q, q]
	var far := near + d * (hull_length(b) * 0.6 + 1.5)
	for i in 8:
		if not gen.is_water(near.lerp(far, i / 7.0), 0.0):
			return [near, near] # (the other bank)
	for i in 20:
		if _open(_cell(far)):
			break
		far += d * 0.6
	return [near, far]


func _yard_pos(yard: PlacedBuilding) -> Vector2:
	if yard and is_instance_valid(yard.node):
		return Vector2(yard.node.global_position.x, yard.node.global_position.z)
	return Vector2.ZERO


# ---------------------------------------------------------------------------
# The water grid
# ---------------------------------------------------------------------------

## The water within `area` changed (a slip dug, YardSlip): the grid there, or
## all of it when next asked for if it doesn't reach so far.
func waters_changed(area: Rect2) -> void:
	_joined_memo.clear()
	if _nav == null:
		return
	var c0 := _cell(area.position)
	var c1 := _cell(area.end)
	if not _rect.encloses(Rect2i(c0, c1 - c0 + Vector2i.ONE)):
		_nav = null
		_dry = {}
		_blocks_sig = []
		return
	for y in range(c0.y, c1.y + 1):
		for x in range(c0.x, c1.x + 1):
			var c := Vector2i(x, y)
			if gen.is_water(_center(c), -NAV_DEPTH):
				_wet[c] = true
			else:
				_wet.erase(c)
	_blocks_sig = [] # (what stands in the water is looked at again)
	for y in range(c0.y - 2, c1.y + 3):
		for x in range(c0.x - 2, c1.x + 3):
			var c := Vector2i(x, y)
			if _rect.has_point(c):
				_nav.set_point_solid(c, not _clear_round(_wet, c))


func _ensure_nav() -> void:
	if _nav == null:
		_build_nav()
	_sync_blocks()


## The cells covered by buildings standing in the water (dry to the boats)
## and what they were made from (so a change is seen).
var _wet := {}
var _dry := {}
var _blocks_sig := []


## Buildings' footprints into the water grid: their cells dry, the ones
## round them (CLEARANCE) closed - again whenever the buildings change.
func _sync_blocks() -> void:
	if _nav == null or not buildings.is_valid():
		return
	var sig := []
	var shapes: Array[PackedVector2Array] = []
	for bd: PlacedBuilding in buildings.call():
		shapes.append(bd.footprint)
	if obstacles.is_valid():
		shapes.append_array(obstacles.call())
	for fp in shapes:
		if fp.size() > 2:
			sig.append([fp[0], fp.size()])
	if sig == _blocks_sig:
		return
	_blocks_sig = sig
	_joined_memo.clear()
	var old := _dry
	_dry = {}
	var box := Rect2()
	var any := false
	for fp in shapes:
		if fp.size() < 3:
			continue
		var r := Rect2(fp[0], Vector2.ZERO)
		for q in fp:
			r = r.expand(q)
		var c0 := _cell(r.position)
		var c1 := _cell(r.end)
		for y in range(c0.y, c1.y + 1):
			for x in range(c0.x, c1.x + 1):
				var c := Vector2i(x, y)
				if _wet.has(c) and _poly_dist(fp, _center(c)) <= NAV_STEP * 0.5:
					_dry[c] = true
	for c: Vector2i in _dry:
		box = Rect2(Vector2(c), Vector2.ZERO) if not any else box.expand(Vector2(c))
		any = true
	for c: Vector2i in old:
		box = Rect2(Vector2(c), Vector2.ZERO) if not any else box.expand(Vector2(c))
		any = true
	if not any:
		return
	var m := int(ceil(CLEARANCE / NAV_STEP)) + 1
	for y in range(int(box.position.y) - m, int(box.end.y) + m + 1):
		for x in range(int(box.position.x) - m, int(box.end.x) + m + 1):
			var c := Vector2i(x, y)
			if _rect.has_point(c):
				_nav.set_point_solid(c, not _clear_round(_wet, c))


func _build_nav() -> void:
	var r := gen.terrain_radius()
	var lo := Vector2i(floori(-r / NAV_STEP), floori(-r / NAV_STEP))
	var side := int(ceil(2.0 * r / NAV_STEP))
	# Water cells, then the ones next to dry land dropped (off the shore).
	var wet := {}
	var minc := Vector2i(1 << 30, 1 << 30)
	var maxc := Vector2i(-(1 << 30), -(1 << 30))
	for y in side:
		for x in side:
			var c := lo + Vector2i(x, y)
			if gen.is_water(_center(c), -NAV_DEPTH):
				wet[c] = true
				minc = Vector2i(mini(minc.x, c.x), mini(minc.y, c.y))
				maxc = Vector2i(maxi(maxc.x, c.x), maxi(maxc.y, c.y))
	_nav = AStarGrid2D.new()
	if wet.is_empty():
		_rect = Rect2i(0, 0, 1, 1)
		_nav.region = _rect
		_nav.update()
		_nav.set_point_solid(Vector2i.ZERO, true)
		return
	_wet = wet
	_rect = Rect2i(minc, maxc - minc + Vector2i.ONE)
	_nav.region = _rect
	_nav.cell_size = Vector2.ONE
	_nav.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	_nav.default_compute_heuristic = AStarGrid2D.HEURISTIC_OCTILE
	_nav.default_estimate_heuristic = AStarGrid2D.HEURISTIC_OCTILE
	_nav.update()
	for y in range(_rect.position.y, _rect.end.y):
		for x in range(_rect.position.x, _rect.end.x):
			var c := Vector2i(x, y)
			_nav.set_point_solid(c, not _clear_round(wet, c))


## Water all round cell `c` within CLEARANCE.
func _clear_round(wet: Dictionary, c: Vector2i) -> bool:
	if not wet.has(c) or _dry.has(c):
		return false
	# (Small rivers: a hull just fits, RIVER_CLEARANCE.)
	var wide := RIVER_CLEARANCE if gen.water_at(_center(c)) > gen.settings.water_level + 0.1 else CLEARANCE
	var r := int(ceil(wide / NAV_STEP))
	var r2 := wide * wide / (NAV_STEP * NAV_STEP) + 0.01
	for dy in range(-r, r + 1):
		for dx in range(-r, r + 1):
			var q := c + Vector2i(dx, dy)
			if dx * dx + dy * dy <= r2 and (not wet.has(q) or _dry.has(q)):
				return false
	return true


func _cell(p: Vector2) -> Vector2i:
	return Vector2i(floori(p.x / NAV_STEP), floori(p.y / NAV_STEP))


func _center(c: Vector2i) -> Vector2:
	return (Vector2(c) + Vector2(0.5, 0.5)) * NAV_STEP


func _open(c: Vector2i) -> bool:
	return _nav != null and _rect.has_point(c) and not _nav.is_point_solid(c)


## The open cell nearest to `c` within `r` cells (x = -99999: none).
func _nearest_open(c: Vector2i, r: int) -> Vector2i:
	if _open(c):
		return c
	var best := Vector2i(-99999, 0)
	var best_d := INF
	for dy in range(-r, r + 1):
		for dx in range(-r, r + 1):
			var q := c + Vector2i(dx, dy)
			var d := float(dx * dx + dy * dy)
			if d < best_d and _open(q):
				best = q
				best_d = d
	return best


# ---------------------------------------------------------------------------
# Looks
# ---------------------------------------------------------------------------

func _make_node(b: Boat) -> void:
	var mi := MeshInstance3D.new()
	mi.mesh = _mesh(b.kind)
	mi.name = "Boat_%s" % b.kind
	add_child(mi)
	b.node = mi
	_make_oars(b)


## The oars (or the punt's pole) as their own pieces, children of the hull
## node (model units, hull space): BoatGen's mesh meta "oars" - [{pivot,
## rest, side}] - and BoatGen.build_oar(kind). Neither there: none (the
## hull has its oars built in then).
func _make_oars(b: Boat) -> void:
	var m := b.node.mesh
	var entries: Array = m.get_meta("oars", []) if m and m.has_meta("oars") else []
	if entries.is_empty():
		return
	var oar := _oar_mesh(b.kind)
	if oar == null:
		return
	for e: Dictionary in entries:
		var o := MeshInstance3D.new()
		o.name = "Oar"
		o.mesh = oar
		o.set_meta("oar", e)
		o.set_meta("row", _row_pose(e))
		b.node.add_child(o)
		b.oars.append(o)
	_row(b, 0.0)


## One oar (or pole) for `kind` (BoatGen.build_oar; cached), or null.
func _oar_mesh(kind: StringName) -> Mesh:
	var key := StringName("oar_%s" % kind)
	if not _meshes.has(key):
		var m: Mesh = null
		if ResourceLoader.exists(BOAT_GEN):
			var gen_script: Script = load(BOAT_GEN)
			if gen_script and (gen_script as GDScript).has_method("build_oar"):
				m = gen_script.call("build_oar", model_of(kind), 0)
		_meshes[key] = m
	return _meshes[key]


## Where an oar is swung out to row from (hull space): a shipped one - lying
## along the boat, the blade past the stern (fisher, cargo) - out over its
## side and down to the water as the war boat's lie; the punt's pole stood
## steeply down aft, to be planted. One already out (war): its rest.
func _row_pose(e: Dictionary) -> Basis:
	var rest: Basis = e.get("rest", Basis.IDENTITY)
	var tip := rest * Vector3(0, 0, -1)
	var side := int(e.get("side", 0))
	var to: Vector3
	if side == 0:
		to = Vector3(signf(tip.x) * 0.15, -0.8, -0.55)
	elif absf(tip.x) < 0.5 * absf(tip.z):
		to = Vector3(side * 0.84, -0.44, -0.3)
	else:
		return rest
	return Basis(Quaternion(tip.normalized(), to.normalized())) * rest


## The stroke on each oar: under way they row - the blade dips in and pulls
## aft, lifts, swings forward again, both sides in time - and the punt's
## pole is planted, pushed aft and drawn up to plant again; at rest they
## ease back to their rest (BoatGen's "rest"; _row_pose: swung out first). Strokes keep pace with the
## way it makes (_step).
func _row(b: Boat, delta: float) -> void:
	if b.oars.is_empty():
		return
	var want := clampf(maxf(b.speed / maxf(float(SPECS[b.kind].speed) * 0.3, 0.01), absf(b.steer) * 2.0), 0.0, 1.0) if b.sailing else 0.0
	b.rowing = move_toward(b.rowing, want, delta * 1.5) if delta > 0.0 else want
	var t := b.stroke
	for o in b.oars:
		var e: Dictionary = o.get_meta("oar")
		# Out from its rest to row, back to it when the way is off.
		var rest: Basis = (e.get("rest", Basis.IDENTITY) as Basis).orthonormalized() \
			.slerp((o.get_meta("row") as Basis).orthonormalized(), smoothstep(0.0, 1.0, b.rowing))
		var pivot: Vector3 = e.get("pivot", Vector3.ZERO)
		var tip := rest * Vector3(0, 0, -1) # (shaft along -Z: the blade end)
		var turn := Basis.IDENTITY
		var slide := Vector3.ZERO
		if int(e.get("side", 0)) == 0:
			# Pole: planted and pushed aft (0..0.6), then drawn up through the
			# hands while it swings forward (0.6..1).
			var sw: float
			var up := 0.0
			if t < 0.6:
				sw = lerpf(-1.0, 1.0, smoothstep(0.0, 1.0, t / 0.6))
			else:
				var u := (t - 0.6) / 0.4
				sw = lerpf(1.0, -1.0, smoothstep(0.0, 1.0, u))
				up = sin(u * PI)
			sw *= 1.0 - 2.0 * b.backing
			turn = Basis(Vector3.RIGHT, sw * POLE_SWING * b.rowing)
			# Turning, it pushes off to the side away from the turn: the
			# pole's foot out to the outer side (about UP: a foot down aft
			# goes to -X turning the positive way).
			turn = Basis(Vector3.UP, b.steer * POLE_STEER * b.rowing) * turn
			slide = -tip.normalized() * up * POLE_SLIDE * b.rowing
		else:
			# Oar: the blade aft through the water (0..0.45), out (..0.55),
			# forward in the air (..0.92), in again.
			var sw: float
			var lift: float
			if t < 0.45:
				sw = lerpf(-1.0, 1.0, smoothstep(0.0, 1.0, t / 0.45))
				lift = -0.15
			elif t < 0.55:
				sw = 1.0
				lift = lerpf(-0.15, 1.0, (t - 0.45) / 0.1)
			elif t < 0.92:
				sw = lerpf(1.0, -1.0, smoothstep(0.0, 1.0, (t - 0.55) / 0.37))
				lift = 1.0
			else:
				sw = -1.0
				lift = lerpf(1.0, -0.15, (t - 0.92) / 0.08)
			# Aft is -Z (the bow is +Z): a blade out to +X goes aft turning
			# about UP the positive way, one out to -X the other way.
			var out := Vector3(tip.x, 0, tip.z)
			var side_sign := signf(tip.x) if absf(tip.x) > 0.001 else float(e.get("side", 1))
			# Swinging round, the inner side (the one the bow turns to) backs
			# water: the same stroke run the other way - the blade forward
			# through the water, aft in the air - while the outer side pulls.
			# Eased in by how hard it turns; halfway the blade only dips and
			# lifts in place, so it never jumps.
			# (Under way stern first both sides back.)
			var back := maxf(smoothstep(0.2, 0.85, b.steer * side_sign), b.backing)
			sw *= 1.0 - 2.0 * back
			turn = Basis(Vector3.UP, sw * OAR_SWEEP * side_sign * b.rowing)
			if out.length() > 0.001:
				# Up about the level line across the shaft: the blade rises.
				var across := out.normalized().cross(Vector3.UP)
				turn = turn * Basis(across, lift * OAR_LIFT * b.rowing)
		o.transform = Transform3D(turn * rest, pivot + slide)


## Dev (--boatlook=wall:0.4,wet:0.7,top:0.55,size:0.7): look trials - the
## wall thickness, the soaked lower hull (BoatGen) and the size on the water.
func _look_args() -> void:
	var a := Level.user_args()
	if not a.has("boatlook"):
		return
	var look := {"wall": 0.5, "wet": 1.0, "top": 0.7}
	for part in String(a.boatlook).split(","):
		var kv := part.split(":")
		if kv.size() != 2:
			continue
		if kv[0] == "size":
			size_scale = float(kv[1])
		elif look.has(kv[0]):
			look[kv[0]] = float(kv[1])
	if ResourceLoader.exists(BOAT_GEN):
		var gen_script: Script = load(BOAT_GEN)
		if gen_script and (gen_script as GDScript).has_method("set_look"):
			gen_script.call("set_look", look.wall, look.wet, look.top)
	_meshes.clear()


## Model units to world: BoatGen's hulls at the settlement's scale (as the
## buildings, cell_size / 6 * Village.SCALE - a villager stands ~0.6 model
## units); the stand-in brought to its kind's length.
func _scale(b: Boat) -> float:
	var m := b.node.mesh
	if m and m.has_meta("crew"):
		return model_scale()
	var l := m.get_aabb().size.z if m else 1.0
	return float(SPECS[b.kind].length) / maxf(l, 0.01)


## BoatGen's model units on the water.
func model_scale() -> float:
	return gen.settings.cell_size / 6.0 * Village.SCALE * size_scale


## The hull for `kind`: BoatGen's once it exists (a parallel session
## writes it), else a stand-in. The one place to switch over.
func _mesh(kind: StringName) -> Mesh:
	if not _meshes.has(kind):
		var m: Mesh = null
		if ResourceLoader.exists(BOAT_GEN):
			var gen_script: Script = load(BOAT_GEN)
			if gen_script:
				m = gen_script.call("build", model_of(kind), 0)
		_meshes[kind] = m if m != null else _stand_in(model_of(kind))
	return _meshes[kind]


## A plain reed-coloured hull, bow toward +Z, waterline at y = 0: the
## stand-in until BoatGen's meshes are there.
static func _stand_in(kind: StringName) -> Mesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var reed := Color(0.62, 0.5, 0.26)
	var dark := Color(0.28, 0.2, 0.12)
	var beam := {&"punt": 0.24, &"fisher": 0.3, &"cargo": 0.4, &"war": 0.36}.get(kind, 0.3) as float
	var n := 14
	var rim: Array[Vector3] = []
	var keel: Array[Vector3] = []
	for i in n:
		var a := TAU * i / n
		var x := sin(a) * beam * (1.0 - 0.4 * absf(cos(a)))
		var z := cos(a) * 0.5
		var up := 0.06 * absf(cos(a)) * absf(cos(a)) # bow and stern swept up
		rim.append(Vector3(x, 0.12 + up, z))
		keel.append(Vector3(x * 0.55, -0.05, z * 0.85))
	for i in n:
		var j := (i + 1) % n
		var nrm := ((rim[i] + rim[j]) * 0.5 * Vector3(1, 0, 1)).normalized()
		st.set_color(reed)
		st.set_normal(nrm)
		for v: Vector3 in [keel[i], keel[j], rim[j], keel[i], rim[j], rim[i]]:
			st.add_vertex(v)
		st.set_color(dark)
		st.set_normal(Vector3.UP)
		for v: Vector3 in [Vector3(0, 0.05, 0), rim[i] - Vector3(0, 0.03, 0), rim[j] - Vector3(0, 0.03, 0)]:
			st.add_vertex(v)
	var m := st.commit()
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.roughness = 0.9
	m.surface_set_material(0, mat)
	return m
