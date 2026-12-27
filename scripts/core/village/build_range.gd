class_name BuildRange
extends RefCounted
## Where the village can build: within CELLS cells of a carpenter's
## workshop, standing or still a site (the user, 2026-12-15: the carpenters
## define the range - a second workshop widens it). A workshop may also go
## within it of the village's fire (where the first one goes), and so may
## what others than the carpenter build (Buildings.BUILT_BY, 2026-12-27:
## they need no carpenter). Not bound
## by it: a story's own pegs (Zones.story_spots, extra_spots) and wild
## buildings (the road's campfire). A palisade (round a whole cell): the
## cell's middle lies in it (Zones.options).
##   BuildRange.allows(zones, building, map_point)
##   BuildRange.anchors(zones, building)   the points it is measured from
##   BuildRange.all_anchors(zones, building)   those of every settlement
##   BuildRange.mesh(zones, anchors)       its edge as soft bands on the ground

## The range: this many cells (LandSettings.cell_size) round each workshop.
const CELLS := 3.0
## A place high up builds only up there.
## Why a building can't go on a peg out of it (the bar's word).
const REASON := "Too far from a carpenter's workshop"
const REASON_FIRE := "Too far from the village"
## The edge on the ground (mesh): a circle of SEGMENTS round each anchor,
## the circles merged; bands stepping inward [inset, alpha factor], each
## BAND_HALF wide either side, in COLOR at ALPHA.
const SEGMENTS := 64
const BAND_STEPS := [[0.2, 1.0], [0.55, 0.5], [1.0, 0.22]]
const BAND_HALF := 0.16
const COLOR := Color(1.0, 0.9, 0.62)
const ALPHA := 0.55


static func radius(zones: Zones) -> float:
	return zones.gen.settings.cell_size * CELLS


## Whether `building` may go at map point `p` ("": any building - the
## workshops' range alone).
static func allows(zones: Zones, building: String, p: Vector2) -> bool:
	if not binds(building):
		return true
	var r := radius(zones)
	for a: Vector2 in anchors(zones, building):
		if a.distance_to(p) <= r:
			return true
	return false


## Why `building` can't go out of its range.
static func reason(building: String) -> String:
	return REASON_FIRE if by_fire(building) else REASON


## Whether `building` may go round the village's fire too.
static func by_fire(building: String) -> bool:
	return building == "carpenter" or (building != "" and not Zones.is_palisade(building) \
		and (Buildings.builder_of(building) != "carpenter" or Buildings.SOLDIERS_BUILD.has(building)))


## Whether the range binds `building` at all (not a wild one, not a
## palisade).
static func binds(building: String) -> bool:
	return not (building != "" and (Buildings.is_wild(building) or Zones.is_palisade(building)))


## The points `building`'s range is measured from: every carpenter's
## workshop, standing or a site - for a workshop also the village's fire.
## Those of settlement `town` (null: the one in hand, Zones.take).
static func anchors(zones: Zones, building := "", town: Settlement = null) -> PackedVector2Array:
	var out := PackedVector2Array()
	if zones == null or zones.village == null:
		return out
	if town == null:
		town = zones.town()
	var builders := town.construction if town else zones.construction
	var shops: Array[PlacedBuilding] = []
	for b: PlacedBuilding in zones.village.buildings:
		if b.def_id == "carpenter" and (town == null or b.town == town.id):
			shops.append(b)
	if builders:
		for b: PlacedBuilding in builders.sites():
			if b.def_id == "carpenter":
				shops.append(b)
	for b in shops:
		if is_instance_valid(b.node):
			out.append(Vector2(b.node.global_position.x, b.node.global_position.z))
	if by_fire(building):
		out.append(fire(zones, town))
		if town == null or town.id == 0:
			out.append_array(zones.village.first_shop_from)
	return out


## Every settlement's workshops: any building may go within range of them.
static func shops(zones: Zones) -> PackedVector2Array:
	var towns: Array = zones.towns() if zones.towns().size() > 0 else [null]
	var out := PackedVector2Array()
	for t: Settlement in towns:
		out.append_array(anchors(zones, "", t))
	return out


## Every settlement's: its workshops, or where it has none yet (and any
## building is asked for) its fire - the first one goes there.
static func all_anchors(zones: Zones, building := "") -> PackedVector2Array:
	var towns: Array = zones.towns() if zones.towns().size() > 0 else [null]
	var out := PackedVector2Array()
	for t: Settlement in towns:
		var own := anchors(zones, building, t)
		out.append_array(anchors(zones, "carpenter", t) if own.is_empty() and building == "" else own)
	return out


## The village's fire (map point), or settlement `town`'s.
static func fire(zones: Zones, town: Settlement = null) -> Vector2:
	if town and town.id > 0:
		return town.fire_pos
	var v := zones.village
	if v.fire_pos.is_finite():
		return v.fire_pos
	return zones.gen.cells[v.hearth_cell].centroid if v.hearth_cell >= 0 else Vector2.ZERO


## The range's edge round `points` as soft bands laid on the ground, fading
## inward (null for none).
static func mesh(zones: Zones, points: PackedVector2Array) -> ArrayMesh:
	if points.is_empty():
		return null
	var r := radius(zones)
	var shapes: Array[PackedVector2Array] = []
	for a: Vector2 in points:
		var circle := PackedVector2Array()
		for i in SEGMENTS:
			circle.append(a + Vector2.from_angle(TAU * i / SEGMENTS) * r)
		# Merged into every shape it overlaps (they become one).
		var merged := circle
		var rest: Array[PackedVector2Array] = []
		for s in shapes:
			var m := Geometry2D.merge_polygons(merged, s)
			var outer := m.filter(func(q: PackedVector2Array) -> bool: return not Geometry2D.is_polygon_clockwise(q))
			if outer.size() == 1:
				merged = outer[0]
			else:
				rest.append(s)
		rest.append(merged)
		shapes = rest
	var st := GridOverlay._Ribbons.new()
	for s in shapes:
		for step: Array in BAND_STEPS:
			var inset := Geometry2D.offset_polygon(s, -float(step[0]), Geometry2D.JOIN_ROUND)
			if inset.is_empty():
				continue
			st.loop(zones.gen, GridOverlay._ccw(inset[0]), BAND_HALF, Color(COLOR, ALPHA * float(step[1])))
	return st.commit()
