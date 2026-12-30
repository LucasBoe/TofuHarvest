class_name Zones
extends Node3D
## Building orders: the lord picks a building for a cell, the folk build it.
##
## The bar at the bottom (BuildBar) lists every building of the map by who
## builds it (menu); one picked there (`placing`) shows its pegs
## (BuildSpots), and a click on one orders it (MapControls; the user,
## 2026-12-27: "Ring goes away and pegs only show when a building has been
## selected for placement"). Each building's terrain tags decide where it
## fits (a zoned cell only takes buildings of its type) - and the folk
## whether it can be ordered at all (people_reason: whoever builds it,
## Buildings.BUILT_BY, a craft's master free). One nobody is there for shows
## in the bar all the same, locked, with why ("Needs a smith"); the first
## time it opens up on a map the bar says so and pulses it (unlocked,
## _watch_unlocks).
##
## A palisade (Palisades) is ordered from the same bar, round the whole of
## a cell (PALISADE; one there: PALISADE_OFF pulls it down) - by the rules of
## any building: it needs a carpenter, lies within their range and costs wood
## (WallWorks: by its length); its line is marked till it stands.
##
## Shown in the world (the cells in reach around the lord are not marked):
##   preview:  a band in the building's color while it is being placed -
##             around the ground it would stand on at the peg a click would
##             take, else (no peg) along the cell's edge
##   planned:  the band + outline in the building's color around each site
##             until it is built (Construction puts the sites down, each
##             marked by a flag in this color - make_flag - until building
##             starts; carpenters build) - the site alone, not its cell
##   empty seat: a hollow figure over a craft's building that stands
##             without a master (until one takes it)

signal changed
## A craft's building can be ordered for the first time on this map (its
## master joined: the forge once a smith is here) - once per building.
## The bar (BuildBar.announce_unlock, by BAR_GROUP) notes it by itself.
signal unlocked(building: String)
## Something the level held back shows now (held_back).
signal limits_changed
## Another settlement is the one building now (take).
signal chose(town: Settlement)

const LINE_SHADER := preload("res://shaders/grid_lines.gdshader")

## Per placeable building (Buildings.PLACEABLE ids).
const COLORS := {
	"hut": Color("c9a06a"),
	"reedcamp": Color("b8c45a"),
	"farm": Color("e0a83a"),
	"gatherers": Color("93cf4c"),
	"fishers": Color("4aa6cf"),
	"woodcamp": Color("4f9a3a"),
	"digpit": Color("a06a44"),
	"storage": Color("b3a68e"),
	"food_storage": Color("c4a765"),
	"training_camp": Color("c8584a"),
	"carpenter": Color("b07a3c"),
	"campfire": Color("e0783a"),
	"boatyard": Color("3f9a94"),
	"sawmill": Color("5f8f6a"),
	"quarry": Color("a8a59c"),
	"forge": Color("b4583c"),
	"charcoal": Color("6f6a78"),
	"ox_station": Color("a8703f"),
	"stone_tower": Color("a8a59c"),
	"lookout": Color("c9b27a"),
	"healer": Color("a98bd0"),
	"ropewalk": Color("d0b070"),
	"palisade": Color("d8b47a"),
	"stone_wall": Color("a8a59c"),
	"palisade_off": Color("c8584a"),
}
## The options for a cell's palisade (not buildings): put one round it,
## pull it down.
const PALISADE := "palisade"
## Of stone instead (the mason's), round an open cell or a palisade's.
const STONE_WALL := "stone_wall"
const PALISADE_OFF := "palisade_off"
## Fallback color (building_color of an unknown id).
const REACH_COLOR := Color(1.0, 0.94, 0.80)
const OX_CARTS := preload("res://scripts/core/village/ox_carts.gd")
## Why what the carpenter builds can't be ordered while the village has none.
const NO_BUILDER := "No carpenter to build it"
## ... and while no carpenter's workshop stands: a carpenter then builds only
## that (the user, 2026-12-30: "without any workshop, all carpenters cant do
## carpentry work (except their own workshop ...)"; Construction.lacks_shop).
const NO_SHOP := "Needs a carpenter's workshop"
## Why a building that avoids the swamp can't go there.
const SOLID := "Needs solid ground"
## Why a farm can't go on a cell with slots left.
const TIGHT := "Too tight here"
## The build bar's group (BuildBar): told of buildings opening up.
const BAR_GROUP := "build_bar"

var gen: LandGenerator
var grid: GridOverlay
var village: Village
## The folk (set by Main), for who could put a building up: nothing is
## ordered without a carpenter, and a craft's building only while a master
## of that craft has no workplace (people_reason). Null: no such checks.
var villagers: Villagers
## The map and its settlements (set by Main): `villagers` and `construction`
## are those of the one that would build on the cell in hand (take).
var map: Land
## The crafts' buildings as last looked at (_watch_unlocks): id -> locked
## for want of people; announced: those already said to be open.
var _locked := {}
var _announced := {}
## options() asked for a peg (options_at took the settlement by it).
var _at_peg := false
## The palisades round whole cells (set by Main; null: none offered).
var palisades: Palisades
## Buildings the campaign holds back for now: Callable(id) -> bool (the
## level's, BuildingLimits; unset: none), and which were at the last look.
var held_back := Callable()
var _held := {}
## Puts down / removes the construction sites of a plan (set by Main).
var construction: Construction
## Planned cells: cell id -> building id (Buildings.PLACEABLE).
var planned: Dictionary = {}
## The cell the lord stands in (-1: none).
var lord_cell := -1
## Nearby cells with zone options (locked or not, or a plan to cancel).
## Ordering does not require proximity.
var reach: PackedInt32Array = PackedInt32Array()
## The building being placed (picked in the bar; "" none).
var placing := ""
## The player's soldiers would build it (some are selected, MapControls):
## no carpenter needed for what they put up (Buildings.SOLDIERS_BUILD).
var soldiers := false
## options() of this building alone (option_for).
var _only := ""
## A story's own order (RoadHome: the campfire in the clearing): while set,
## the bar offers only this building, on `story_spots` (Vector3(x, z, yaw);
## BuildSpots shows just those pegs) - a `wild` one too
## (Buildings.PLACEABLE), never offered otherwise. With no
## story_spots: on any peg (or cell) where the usual rules let it go, still
## only this building (RoadHome: the carpenter's workshop first).
var story_building := ""
var story_spots := PackedVector3Array()
## With story_spots: the building goes on the usual pegs too (where the
## usual rules let it), story_spots being extra ones where it always may
## (RoadHome: the workshop rebuilt on a ruin, or anywhere it fits).
var story_anywhere := false
## Extra pegs a story adds beside the usual ones, each for one building:
## Vector3(x, z, yaw) -> {id, site: Vector3(x, z, yaw) where it is built}
## (Smiths: a peg in the river at the burned bridge, its timber yard on the
## bank). While it is placed they show as pegs, a size bigger (BuildSpots),
## and take only that building (a `wild` one too); every other peg keeps its
## usual rules. BuildSpots.invalidate() after a change.
var extra_spots := {}
## Wild buildings (Buildings.PLACEABLE `wild`) this map offers on any cell,
## whatever stands there and out of the usual range (the campfire, a forward
## fire - ForwardFires). Ordered on a cell without a
## peg, one goes up in the cell's middle if it fits there.
var wild_offered := PackedStringArray()
## Why such a one can't go on cell `id` though the usual rules let it
## (Callable(id: int, at: Vector2) -> String, "" if it can): the map's own
## (ForwardFires: no way there on foot). Unset: none.
var wild_reason := Callable()

var _plan_fill: MeshInstance3D
var _plan_lines: Node3D
## The line of the palisades still to put up.
var _wall_line: MeshInstance3D
## Empty-seat marks: craft building (PlacedBuilding) -> its Sprite3D.
var _seat_marks := {}
## The marks' texture (_seat_texture, made with the first mark).
var _seat_tex: Texture2D
## Seconds until the next look at the seats (SEAT_REFRESH).
var _seat_timer := 0.0
var _preview: MeshInstance3D
## The preview's outline (around a footprint only).
var _preview_line: MeshInstance3D


func setup(p_gen: LandGenerator, p_grid: GridOverlay, p_village: Village) -> void:
	gen = p_gen
	grid = p_grid
	village = p_village
	if _plan_fill == null:
		_build_nodes()
	reset()


func _build_nodes() -> void:
	var fill_mat := GridOverlay._flat_mat(Color.WHITE)
	fill_mat.render_priority = 1
	_plan_fill = _instance("PlannedFill", fill_mat)
	_preview = _instance("Preview", fill_mat)
	_preview_line = MeshInstance3D.new()
	_preview_line.name = "PreviewLine"
	_preview_line.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_preview_line)
	_plan_lines = Node3D.new()
	_plan_lines.name = "PlannedLines"
	add_child(_plan_lines)
	_wall_line = _instance("PlannedWalls", _line_mat(COLORS[PALISADE], 5))


## New map: forget all orders.
func reset() -> void:
	for m: Node3D in _seat_marks.values():
		m.queue_free()
	_seat_marks.clear()
	planned.clear()
	lord_cell = -1
	reach = PackedInt32Array()
	placing = ""
	_locked.clear()
	_announced.clear()
	_held.clear()
	if _plan_fill:
		_preview.mesh = null
		_preview_line.mesh = null
		_wall_line.mesh = null
		_rebuild_planned()


## Called every frame with the lord's map position; refreshes the reach when
## he enters another cell.
func set_lord_position(p: Vector2) -> void:
	if gen == null:
		return
	var id := gen.cell_at(p)
	if id == lord_cell:
		return
	lord_cell = id
	_refresh_reach()


func in_reach(id: int) -> bool:
	return id in reach


## The settlements ([] before the map's are known).
func towns() -> Array[Settlement]:
	return map.settlements if map else ([] as Array[Settlement])


## The settlement that builds on cell `id` (on the peg `at`, else its
## middle) is taken in hand: one at work there already, else the one whose
## carpenter's workshop reaches it (the nearest), else the closest fire's.
func take(id: int, at := Vector3.INF) -> void:
	if towns().size() < 2 or id < 0:
		return
	var p := gen.cells[id].centroid if at == Vector3.INF else Vector2(at.x, at.y)
	var t := map.town_near(p)
	var best := BuildRange.radius(self)
	for o in towns():
		for a in BuildRange.anchors(self, "", o):
			if a.distance_to(p) <= best:
				best = a.distance_to(p)
				t = o
	for o in towns():
		if o.construction.has_sites(id):
			t = o
	if t.construction == construction:
		return
	villagers = t.villagers
	construction = t.construction
	chose.emit(t)


## The settlement in hand (take).
func town() -> Settlement:
	for t in towns():
		if t.construction == construction:
			return t
	return null


## The cell can be ordered at all (not the wild rim, a pond or the
## neighbouring hamlet): options() lists its buildings.
func orderable(id: int) -> bool:
	if id < 0 or id >= gen.cells.size():
		return false
	var c := gen.cells[id]
	return c.playable and not c.rim and c.terrain != Cell.Terrain.LAKE and not village.foreign(id) and not c.kept


## The buildings the bar lists for settlement `t` (null: the one in hand),
## those its people can't build too: [{id, by (Buildings.builder_of), reason
## ("": can be placed)}]. While a story wants one building, only that.
func menu(t: Settlement = null) -> Array:
	var folk := t.villagers if t else villagers
	var out: Array = []
	for b: String in Buildings.PLACEABLE:
		var extra := extra_spots.values().any(func(e: Dictionary) -> bool: return e.id == b)
		if b == story_building or (story_building == "" and (extra or offered(b, t))):
			out.append({"id": b, "by": Buildings.builder_of(b),
				"reason": "" if b == story_building and Buildings.is_wild(b) else menu_reason(b, t)})
	if palisades != null and story_building == "":
		for w: String in [PALISADE, STONE_WALL]:
			if _is_held(w):
				continue
			out.append({"id": w, "by": Buildings.builder_of(w), "reason": people_reason(w, folk)})
	return out


func _is_held(b: String) -> bool:
	return held_back.is_valid() and bool(held_back.call(b))


## Why settlement `t` (null: the one in hand) can't order `b` whatever the spot.
func menu_reason(b: String, t: Settlement = null) -> String:
	var why := people_reason(b, t.villagers if t else villagers)
	return OX_CARTS.reason(map, t if t else town()) if why == "" and b == OX_CARTS.STATION else why


## Whether this map has building `b` to order at all by now, for settlement `t`
## (null: the one in hand).
func offered(b: String, t: Settlement = null) -> bool:
	if Buildings.is_wild(b) and not wild_offered.has(b):
		return false # (only a story offers it: _story_options)
	var folk := t.villagers if t else villagers
	if folk != null and not folk.in_play(b):
		return false # (its good is out of play here)
	return not _is_held(b)


## Whether building `b` can go on cell `id`, on the peg `at` (INF: anywhere
## in the cell): its entry of options(), or one saying why not. A palisade's
## says PALISADE_OFF where one stands.
func option_for(id: int, b: String, at := Vector3.INF) -> Dictionary:
	_only = b
	var opts := options(id) if at == Vector3.INF else options_at(id, at)
	_only = ""
	for o: Dictionary in opts:
		if o.id == b or (b in [PALISADE, STONE_WALL] and o.id == PALISADE_OFF):
			return o
	return {"id": b, "ok": false, "reason": "Nothing can be built here"}


## Building options for a cell: [{id, ok, reason, slots, max_slots}] in ring
## order (`id`: Buildings.PLACEABLE key), or empty if the cell can't be
## ordered at all (wild rim, pond, the neighbouring hamlet). Storage also fits the hall and fields.
## Whom it takes comes before where it goes: without a carpenter every
## building is locked (NO_BUILDER), a craft's building without a free master
## of its craft too (people_reason) - whatever the terrain would say.
## `needs_people`: locked only for want of its craft's master (the ground
## and the cell's slots would take it).
func options(id: int) -> Array:
	if not orderable(id) or (story_building != "" and not story_spots.is_empty() and not story_anywhere):
		return []
	if not _at_peg:
		take(id)
	var c := gen.cells[id]
	var zoned := c.cell_type != Buildings.CellType.NONE
	var tags := _terrain_tags(c)
	var used := village.slots_used(c) # (a field on part of it too)
	var out: Array = []
	for b: String in Buildings.PLACEABLE:
		if (_only != "" and b != _only) or not offered(b):
			continue
		if Buildings.is_wild(b):
			out.append(_wild_option(id))
			continue
		var def: Dictionary = Buildings.PLACEABLE[b]
		var needs: Array = def.needs
		var reason := ""
		if Buildings.is_storage(b):
			if c.has_river:
				reason = "Cannot build storage on a river cell"
		elif id == village.hearth_cell or (zoned and Buildings.slots(c.cell_type) == 0):
			continue
		elif zoned and def.type != c.cell_type:
			reason = "This is a %s cell" % Buildings.type_name(c.cell_type)
		else:
			reason = _ground_reason(def, tags)
			if reason == "" and b == OX_CARTS.STATION:
				reason = OX_CARTS.reason(map, town())
		var people := people_reason(b)
		var waits := people != "" and not people in [NO_BUILDER, NO_SHOP] and reason == "" \
			and not (zoned and used >= Buildings.slots(c.cell_type))
		if people != "":
			reason = people
		# Building slots that really fit on the cell's dry land (a river
		# through the cell can leave fewer than the type has); each order
		# fills the next free one. Only searched for a building not ruled
		# out already (the search is slow, the shore one very).
		var cap := 0
		var free := 0
		if Buildings.is_storage(b):
			# Only where one really fits (own_slots), the free ones counted
			# beside what stands and is planned.
			cap = village.own_slots(c, b).size() if reason == "" else 0
			free = village.free_own_slots(c, b).size() if cap > 0 else 0
		elif reason == "" and b == "farm":
			# (A farm is bigger than the huts the slots are laid for: only
			# where one really fits beside what stands, Village.slots_for.)
			cap = village.slot_capacity(c, def.type)
			free = mini(village.slots_for(c, b).size(), maxi(cap - used, 0)) if cap > 0 else 0
		elif reason == "":
			cap = village.slot_capacity(c, def.type)
			free = maxi(cap - used, 0)
		if reason == "" and b == "fishers" and not village.fits_on_shore(c):
			reason = "Needs open water at the bank"
		if reason == "" and b == "boatyard" and free > 0 and not village.fits_yard_on_shore(c):
			reason = "No room on the shore for a slip"
		if reason == "" and b == "sawmill" and not _at_peg and not village.fits_mill_on_shore(c):
			reason = "Needs a river bank people can walk to"
		# Full or no room, the ground would take it.
		var full := reason == "" and free == 0
		if full:
			reason = "No room for buildings" if cap == 0 else (TIGHT if b == "farm" and cap > used else "All slots taken")
		# Out of the carpenters' range (BuildRange - here on the cell's
		# middle; options_at on the peg): shown greyed, with why.
		var far := reason == "" and not BuildRange.allows(self, b, c.centroid)
		if far:
			reason = BuildRange.reason(b)
		out.append({"id": b, "ok": reason == "", "reason": reason,
			"slots": free, "max_slots": cap, "needs_people": waits, "far": far, "full": full})
	if palisades != null and (_only == "" or _only in [PALISADE, STONE_WALL]): # (its cost takes a while)
		var has := palisades.has_cell(id)
		var stone := palisades.is_stone(id)
		if has and (_only != STONE_WALL or stone):
			out.append({"id": PALISADE_OFF, "ok": true, "reason": "", "slots": 0, "max_slots": 0,
				"cost": map.wall_works.cost(id, false) if map else {}})
		for w: String in [PALISADE, STONE_WALL]:
			if (_only != "" and w != _only) or stone or (has and w == PALISADE) or _is_held(w):
				continue
			var why := people_reason(w)
			if why == "" and not BuildRange.allows(self, "", c.centroid):
				why = BuildRange.REASON
			out.append({"id": w, "ok": why == "", "reason": why, "slots": 0, "max_slots": 0,
				"needs_people": why != "", "cost": map.wall_works.cost(id, true, w == STONE_WALL) if map else {}})
	if story_building != "":
		out = out.filter(func(o: Dictionary) -> bool: return o.id == story_building)
	return out


## A wild building (the campfire) on cell `id`: by the usual ground rules,
## whatever else stands in the cell, if it fits (in its middle, options_at:
## on the peg) and the map lets it (wild_reason).
func _wild_option(id: int) -> Dictionary:
	var c := gen.cells[id]
	var b: String = _only if _only != "" else wild_offered[0]
	var reason := _ground_reason(Buildings.PLACEABLE[b], _terrain_tags(c))
	if reason == "" and c.deck:
		reason = "Not on the wooden decks"
	if reason == "":
		reason = people_reason(b)
	if reason == "" and not _at_peg and not village.fits_at(id, b, Vector3(c.centroid.x, c.centroid.y, 0.0)):
		reason = "No room in the middle of this cell"
	if reason == "" and wild_reason.is_valid():
		reason = wild_reason.call(id, c.centroid)
	return {"id": b, "ok": reason == "", "reason": reason, "slots": 1, "max_slots": 1}


## Why the folk couldn't put `building` up now, "" if they could: whoever
## builds it (Buildings.builder_of) is missing - the carpenter (NO_BUILDER; NO_SHOP: his workshop),
## a mason, anyone at all - or for a craft's building there is no master of
## that craft without a workplace (Villagers.unlock_reason: "Needs a mason").
func people_reason(building: String, villagers := self.villagers) -> String:
	if villagers == null or (soldiers and Buildings.SOLDIERS_BUILD.has(building)):
		return ""
	var by := Buildings.builder_of(building)
	if by == Buildings.ANYONE:
		return "" if villagers.villager_count() > 0 else "Nobody to build it"
	if by != "carpenter" and Buildings.craft_of(building) == "":
		return "" if villagers.has_master(by) else "Needs a " + Buildings.craft_name(by).to_lower()
	if by == "carpenter" and villagers.carpenter_count() == 0:
		return "The carpenter is making arms" if villagers.bowyer_count() > 0 else NO_BUILDER
	if by == "carpenter" and building != "carpenter" and not Buildings.is_wild(building) and not villagers.has_workshop():
		return NO_SHOP
	if villagers.can_unlock(building):
		return ""
	var why := villagers.unlock_reason(building)
	return why if why != "" else "Needs a " + Buildings.craft_name(Buildings.craft_of(building)).to_lower()


## Terrain tags a cell has (see Buildings.PLACEABLE).
func _terrain_tags(c: Cell) -> Array:
	var tags: Array = []
	match c.terrain:
		Cell.Terrain.MEADOW, Cell.Terrain.FLOWERS, Cell.Terrain.FIELD:
			tags.append("meadow")
		Cell.Terrain.SWAMP:
			tags.append("swamp")
		Cell.Terrain.FOREST, Cell.Terrain.LUSH_FOREST:
			tags.append("forest")
	var wet := village.wet_share(c)
	if wet >= 0.03 and wet <= 0.55:
		tags.append("shore")
		if BogIron.on_shore(gen, c):
			tags.append("iron shore")
	if c.stone_at != Vector3.INF:
		tags.append("bare rock")
	if village != null and village.on_river(c):
		tags.append("river")
	return tags


## Why a building (its PLACEABLE `def`) can't stand on ground with these
## terrain `tags`, "" if it can: a tag it needs is missing, or one it
## avoids holds (no workshop in the swamp).
func _ground_reason(def: Dictionary, tags: Array) -> String:
	var needs: Array = def.needs
	if not needs.has("any") and not needs.any(func(n: String) -> bool: return tags.has(n)):
		return "Needs " + " or ".join(needs.map(func(n: String) -> String: return Buildings.NEED_NAMES.get(n, n)))
	var bad: Array = (def.get("avoid", []) as Array).filter(func(n: String) -> bool: return tags.has(n))
	if not bad.is_empty():
		return SOLID if bad.has("swamp") else "Cannot be built on " + Buildings.NEED_NAMES.get(bad[0], bad[0])
	return ""


## ground_reason for building `b` on cell `id`.
func ground_reason(id: int, b: String) -> String:
	return _ground_reason(Buildings.PLACEABLE[b], _terrain_tags(gen.cells[id]))


## options() for one spot peg (`at`: Vector3(x, z, yaw), BuildSpots): a
## building that would fit the cell but not exactly on this spot is locked.
func options_at(id: int, at: Vector3) -> Array:
	take(id, at)
	var extra := extra_at(at)
	if extra != "":
		return _extra_options(id, at, extra)
	if story_building != "" and not story_spots.is_empty() and (not story_anywhere or is_story_spot(at)):
		return _story_options(id, at)
	_at_peg = true
	var out := options(id)
	_at_peg = false
	var spot := Vector2(at.x, at.y)
	for o: Dictionary in out:
		# A storage or pantry: the cell's own spots for one (own_slots) don't
		# matter here, only whether it fits by this peg.
		# So too where the cell has no slot of its own but this peg (one on the
		# bank), and for a farm too big for the others.
		if o.get("full", false) and (Buildings.is_storage(o.id) or o.max_slots == 0 or (o.id == "farm" and o.reason == TIGHT)):
			o.full = false
			o.ok = true
			o.reason = ""
		# The carpenters' range on the peg itself (options: the cell's middle;
		# a palisade goes round all the cell: the middle counts).
		if o.get("far", false) or (o.ok and o.id != "" and not is_palisade(o.id)):
			o.far = not BuildRange.allows(self, o.id, spot)
			o.ok = not o.far
			o.reason = BuildRange.reason(o.id) if o.far else ""
		# A quarry: only on the peg where the rock comes up.
		if o.id == "quarry" and (o.ok or o.get("needs_people", false)) and not on_rock(id, spot):
			o.ok = false
			o.needs_people = false
			o.reason = "Needs " + Buildings.NEED_NAMES["bare rock"]
		if (o.ok or o.get("needs_people", false)) and o.id != "" and not is_palisade(o.id) \
				and village.fit_near(id, o.id, at) == Vector3.INF:
			o.ok = false
			o.needs_people = false
			o.full = true # (shown greyed, with why: not hidden)
			o.reason = "Does not fit on this spot"
	return out


## Whether the peg at `p` in cell `id` is the one by its bare rock
## (Cell.stone_at; ROCK_NEAR: a building may shift a little off its slot).
const ROCK_NEAR := 2.2
func on_rock(id: int, p: Vector2) -> bool:
	var r := gen.cells[id].stone_at
	return r != Vector3.INF and Vector2(r.x, r.y).distance_to(p) < ROCK_NEAR


## Whether `at` (Vector3(x, z, yaw)) is one of the story's own pegs.
func is_story_spot(at: Vector3) -> bool:
	for sp: Vector3 in story_spots:
		if Vector2(sp.x, sp.y).distance_to(Vector2(at.x, at.y)) < 0.05:
			return true
	return false


## The building of the extra peg at `at` (extra_spots), "" if none is there.
func extra_at(at: Vector3) -> String:
	var e := _extra(at)
	return String(e.get("id", ""))


## Where the building of the extra peg at `at` goes up (its site), else `at`.
func extra_site(at: Vector3) -> Vector3:
	return _extra(at).get("site", at)


func _extra(at: Vector3) -> Dictionary:
	for sp: Vector3 in extra_spots:
		if Vector2(sp.x, sp.y).distance_to(Vector2(at.x, at.y)) < 0.05:
			return extra_spots[sp]
	return {}


## What goes on an extra peg (extra_spots): only its building - who is to
## build it counts (the village's carpenter), and that it fits at its site.
func _extra_options(id: int, at: Vector3, b: String) -> Array:
	if gen.cell_at(Vector2(at.x, at.y)) != id:
		return []
	var site := extra_site(at)
	var reason := people_reason(b)
	var waits := not reason in ["", NO_BUILDER, NO_SHOP]
	if (reason == "" or waits) and not village.fits_at(gen.cell_at(Vector2(site.x, site.y)), b, site):
		reason = "Does not fit on this spot"
		waits = false
	return [{"id": b, "ok": reason == "", "reason": reason, "slots": 1, "max_slots": 1, "needs_people": waits}]


## What goes on a story peg (story_spots): only the story's building - its
## ground and who is to build it count (not for a wild one: the story's own
## people put it up where it stands).
func _story_options(id: int, at: Vector3) -> Array:
	if not is_story_spot(at) or gen.cell_at(Vector2(at.x, at.y)) != id:
		return []
	var reason := ""
	var waits := false
	if not Buildings.is_wild(story_building):
		reason = ground_reason(id, story_building)
		if reason == "":
			reason = people_reason(story_building)
			waits = not reason in ["", NO_BUILDER, NO_SHOP]
	if (reason == "" or waits) and not village.fits_at(id, story_building, at):
		reason = "Does not fit on this spot"
		waits = false
	return [{"id": story_building, "ok": reason == "", "reason": reason, "slots": 1, "max_slots": 1,
		"needs_people": waits}]


## Plans a cell for a building.
## Each order puts one construction site right away: exactly on `at` (the
## spot peg it was ordered on), else in the next free slot.
func plan(id: int, building: String, at := Vector3.INF) -> void:
	if building == "quarry" and at == Vector3.INF:
		at = gen.cells[id].stone_at
	if village != null and (building == "farm" or (at != Vector3.INF and extra_at(at) == "" and Village.shifts(building))):
		# (Bigger than the slots: about where the slot is, Village.fit_near.)
		if at == Vector3.INF:
			var spots := village.slots_for(gen.cells[id], building)
			if not spots.is_empty():
				at = spots[0]
		elif gen.cell_at(Vector2(at.x, at.y)) == id:
			var near := village.fit_near(id, building, at)
			if near != Vector3.INF:
				at = near
	if is_palisade(building):
		if palisades != null:
			if building != PALISADE_OFF:
				take(id)
				palisades.add_cell(id, town().id if town() else -1, building == STONE_WALL)
			else:
				palisades.remove_cell(id)
		changed.emit()
		return
	if at != Vector3.INF and extra_at(at) != "":
		# An extra peg: built at its site (the bridge's yard on the bank).
		at = extra_site(at)
		id = gen.cell_at(Vector2(at.x, at.y))
	if at == Vector3.INF and wild_offered.has(building):
		# (On the cell: in its middle, its light round it - ForwardFires.)
		var mid := gen.cells[id].centroid
		if village.fits_at(id, building, Vector3(mid.x, mid.y, 0.0)):
			at = Vector3(mid.x, mid.y, 0.0)
	take(id, at)
	if construction and not construction.start(id, building, at):
		return # nothing fits after all
	planned[id] = building
	_rebuild_planned()
	_refresh_reach()
	changed.emit()


## Meta on a site the story can't do without: no calling it off.
const NO_CANCEL := &"no_cancel"


## Calls off the site of `b` (its panel's button): what lies there goes back
## into the stock.
func cancel_site(b: PlacedBuilding) -> void:
	var c := map.town_of(b).construction
	c.cancel(b.cell_id, b)
	if not c.has_sites(b.cell_id):
		planned.erase(b.cell_id)
	_rebuild_planned()
	_refresh_reach()
	changed.emit()


## All of the cell's buildings are built: the plan (band, pennant) is done.
func finish_cell(id: int) -> void:
	if not planned.has(id):
		return
	planned.erase(id)
	_rebuild_planned()
	_refresh_reach()
	changed.emit()


## Shows the building's color band while it is being placed: around
## the ground it would stand on when ordered on the spot peg `at`, else along
## the cell's edge (building "" or id -1: no preview).
func preview(id: int, building: String, at := Vector3.INF) -> void:
	if at != Vector3.INF and extra_at(at) != "":
		at = extra_site(at)
		id = gen.cell_at(Vector2(at.x, at.y))
	_preview_line.mesh = null
	if id < 0 or not COLORS.has(building):
		_preview.mesh = null
		return
	var col: Color = COLORS[building]
	if is_palisade(building):
		# The cell, and the wall's line as it would run with it in (or out).
		_preview.mesh = _band_mesh([[id, col]], 0.45)
		if palisades != null:
			var ids: Array = []
			var lines := {}
			for w in palisades.preview_lines(id, building != PALISADE_OFF,
					building == STONE_WALL or (building == PALISADE_OFF and palisades.is_stone(id))):
				var line := PackedVector3Array()
				for p in w:
					line.append(Vector3(p.x, GridOverlay._Ribbons._ground(gen, p) + GridOverlay.LIFT, p.y))
				lines[ids.size()] = line
				ids.append(ids.size())
			_preview_line.mesh = GridLines._lines_mesh(ids, lines)
			_preview_line.material_override = _line_mat(col, 6)
		return
	if at != Vector3.INF and village and extra_at(at) == "":
		var near := village.fit_near(id, building, at) # (where plan puts it)
		if near != Vector3.INF:
			at = near
	var foot := village.site_footprint(id, building, at) if at != Vector3.INF and village else PackedVector2Array()
	if foot.size() >= 3:
		_preview.mesh = _footprint_mesh([[foot, col]], 0.7)
		_preview_line.mesh = _outline_mesh(foot, id)
		_preview_line.material_override = _line_mat(col, 6)
	else:
		_preview.mesh = _band_mesh([[id, col]], 0.7)


## A palisade option (PALISADE, STONE_WALL, PALISADE_OFF), not a building.
static func is_palisade(id: String) -> bool:
	return id == PALISADE or id == PALISADE_OFF or id == STONE_WALL


## What the bar calls an option: a building's name, or the palisade's.
static func option_name(id: String) -> String:
	if id == PALISADE:
		return "Palisade"
	if id == PALISADE_OFF:
		return "Pull Down Wall"
	return Buildings.building_name(id)


static func building_color(building: String) -> Color:
	return COLORS.get(building, REACH_COLOR)


## Zoned or planned cell type (NONE if neither).
func zone_of(id: int) -> int:
	if planned.has(id):
		var b: String = planned[id]
		if Buildings.is_storage(b) or Buildings.is_wild(b):
			return gen.cells[id].cell_type
		return Buildings.PLACEABLE[b].type
	return gen.cells[id].cell_type


func _refresh_reach() -> void:
	reach = PackedInt32Array()
	if lord_cell >= 0:
		var ids := PackedInt32Array([lord_cell])
		ids.append_array(gen.cells[lord_cell].neighbors)
		for id in ids:
			if orderable(id): # (= options() not empty, without its slot searches)
				reach.append(id)


## A site was built: its mark goes (the rest of its cell's plan keeps theirs).
func on_site_finished(_b: PlacedBuilding) -> void:
	_rebuild_planned()


## The planned sites' marks: a band and an outline around each unfinished
## site's ground in its building's color.
func _rebuild_planned() -> void:
	for n in _plan_lines.get_children():
		n.queue_free()
	var marks: Array = [] # [[footprint, Color, cell id], ...]
	for t in towns():
		for b: PlacedBuilding in t.construction.sites() if t.construction else []:
			if planned.has(b.cell_id) and b.footprint.size() >= 3:
				marks.append([b.footprint, COLORS.get(b.def_id, REACH_COLOR), b.cell_id])
	_plan_fill.mesh = _footprint_mesh(marks, 0.45) if not marks.is_empty() else null
	for m: Array in marks:
		var mi := MeshInstance3D.new()
		mi.material_override = _line_mat(m[1], 5)
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.mesh = _outline_mesh(m[0], m[2])
		_plan_lines.add_child(mi)


## The palisades ordered: a line on the ground where stakes are still to go
## up (Construction.wall_changed).
func mark_walls() -> void:
	if _wall_line == null:
		return
	var ids: Array = []
	var lines := {}
	for t in towns():
		for site: Construction.Site in t.construction.wall_sites() if t.construction else []:
			if site.mends:
				continue
			for st in site.stretches:
				var pts := PackedVector3Array()
				for s: Palisades.Stake in st.stakes:
					pts.append(Vector3(s.p.x, GridOverlay._Ribbons._ground(gen, s.p) + GridOverlay.LIFT, s.p.y))
				if pts.size() >= 2:
					lines[ids.size()] = pts
					ids.append(ids.size())
	_wall_line.mesh = GridLines._lines_mesh(ids, lines) if not ids.is_empty() else null


## Tinted band along the inside of each cell's edge, fading toward the middle:
## [[cell id, Color], ...], `alpha` at the edge. A full-cell fill would tint the
## ground under the grass and make every (untinted) blade stand out.
const BAND_STEPS := [[0.25, 1.0], [0.55, 0.55], [0.9, 0.25]] # [inset, alpha factor]
const BAND_HALF := 0.17


func _band_mesh(items: Array, alpha: float) -> ArrayMesh:
	var st := GridOverlay._Ribbons.new()
	for it: Array in items:
		var shape: PackedVector2Array = grid.full_shapes.get(it[0], PackedVector2Array())
		if shape.size() < 3:
			continue
		for step: Array in BAND_STEPS:
			var inset := Geometry2D.offset_polygon(shape, -float(step[0]), Geometry2D.JOIN_ROUND)
			if inset.is_empty():
				continue
			st.loop(gen, GridOverlay._ccw(inset[0]), BAND_HALF, Color(it[1], alpha * float(step[1])))
	return st.commit()


## Around a building's footprint: bands stepping outward from its edge
## [outset, alpha factor], each FOOT_HALF wide either side, fading out; the
## planned outline FOOT_LINE out (clear of the walls going up).
const FOOT_STEPS := [[0.14, 1.0], [0.34, 0.5], [0.56, 0.2]]
const FOOT_HALF := 0.1
const FOOT_LINE := 0.06


## Tinted bands around building footprints (map space): [[footprint, Color],
## ...], `alpha` next to the footprint.
func _footprint_mesh(items: Array, alpha: float) -> ArrayMesh:
	var st := GridOverlay._Ribbons.new()
	for it: Array in items:
		for step: Array in FOOT_STEPS:
			var grown := Geometry2D.offset_polygon(it[0], float(step[0]), Geometry2D.JOIN_ROUND)
			if grown.is_empty():
				continue
			st.loop(gen, GridOverlay._ccw(grown[0]), FOOT_HALF, Color(it[1], alpha * float(step[1])))
	return st.commit()


## The line FOOT_LINE outside a footprint (cell `id`'s), on the ground.
func _outline_mesh(foot: PackedVector2Array, id: int) -> ArrayMesh:
	var grown := Geometry2D.offset_polygon(foot, FOOT_LINE, Geometry2D.JOIN_ROUND)
	return GridLines._lines_mesh([id], {id: _drape(grown[0])}) if not grown.is_empty() else null


## A closed polyline laid on the ground (world space), like the grid's.
func _drape(poly: PackedVector2Array) -> PackedVector3Array:
	var out := PackedVector3Array()
	for p in GridOverlay._Ribbons._densify(poly):
		out.append(Vector3(p.x, GridOverlay._Ribbons._ground(gen, p) + GridOverlay.LIFT, p.y))
	if not out.is_empty():
		out.append(out[0])
	return out


## Height of the flag's post.
const FLAG_HEIGHT := 2.6


## A wooden post with a pennant in the zone's color (base at the origin):
## marks where a building is planned.
static func make_flag(col: Color) -> Node3D:
	var root := Node3D.new()
	root.name = "Flag"
	var wood := StandardMaterial3D.new()
	wood.albedo_color = Color("5a3b1e")
	var post := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = Vector3(0.16, FLAG_HEIGHT, 0.16)
	post.mesh = box
	post.material_override = wood
	post.position.y = FLAG_HEIGHT * 0.5
	root.add_child(post)
	# Pennant: a flat triangle off the top of the post, seen from both sides.
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.add_vertex(Vector3(0.08, 2.55, 0.0))
	st.add_vertex(Vector3(0.08, 1.85, 0.0))
	st.add_vertex(Vector3(1.3, 2.2, 0.0))
	st.generate_normals()
	var flag := MeshInstance3D.new()
	flag.mesh = st.commit()
	var cloth := StandardMaterial3D.new()
	cloth.albedo_color = col
	cloth.cull_mode = BaseMaterial3D.CULL_DISABLED
	flag.material_override = cloth
	root.add_child(flag)
	return root


func _line_mat(col: Color, priority: int) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = LINE_SHADER
	m.render_priority = priority
	m.set_shader_parameter("line_color", col)
	m.set_shader_parameter("rest_mode", false)
	return m


func _instance(n: String, m: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = n
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	return mi


# ---------------------------------------------------------------------------
# Empty seats: a mark over each craft's building standing without a master
# ---------------------------------------------------------------------------

## The mark: a figure from the chest up, dark inside a gold rim (an ink
## line around it is added) - the master's seat, empty.
const SEAT_FIGURE := [
	"..GGG..",
	".GDDDG.",
	".GDDDG.",
	".GDDDG.",
	"..GDG..",
	"GGDDDGG",
	"GDDDDDG",
	"GDDDDDG",
	"GDDDDDG",
	"GGGGGGG",
]
## Seconds between looks at who sits where.
const SEAT_REFRESH := 0.5
## World pixels from the building's top to the mark's foot.
const SEAT_LIFT := 3.0
## The mark hops a pixel for SEAT_HOP_UP of every SEAT_HOP seconds.
const SEAT_HOP := 1.6
const SEAT_HOP_UP := 0.25


## Looks at the seats (and what the folk could build) now and then; the
## marks hop.
func _process(delta: float) -> void:
	_seat_timer -= delta
	if _seat_timer <= 0.0:
		_seat_timer = SEAT_REFRESH
		_refresh_seats()
		_watch_unlocks()
	if _seat_marks.is_empty():
		return
	var up := fmod(Time.get_ticks_msec() * 0.001, SEAT_HOP) < SEAT_HOP_UP
	for m: Sprite3D in _seat_marks.values():
		m.global_position = (m.get_meta("rest") as Vector3) + Vector3.UP * (CameraController.SPRITE_PIXEL if up else 0.0)


## A craft's building that waited for a master of its craft at the last
## look and can be ordered now (Ulf the smith joined: the forge; a second
## carpenter: another workshop) is announced, the first time on this map
## only: `unlocked`, and the bar's note and pulse (BuildBar.announce_unlock).
## Not when the first carpenter comes (everything opens: the arrival is the
## news) nor for the building a story step is about (story_building: the
## story tells). The first look after a new map only takes note of how
## things stand.
func _watch_unlocks() -> void:
	if villagers == null or village == null:
		return
	_watch_limits()
	for t in towns():
		_watch_town(t.id, t.villagers)


## A building the campaign no longer holds back is announced too, if somebody
## here can build it (else the bar shows it with why not, as ever).
func _watch_limits() -> void:
	var opened: Array[String] = []
	for b: String in Buildings.PLACEABLE.keys() + [PALISADE, STONE_WALL]:
		var held := _is_held(b)
		if bool(_held.get(b, false)) and not held:
			opened.append(b)
		_held[b] = held
	if opened.is_empty():
		return
	limits_changed.emit()
	for b in opened:
		if not _announced.has(b) and towns().any(func(t: Settlement) -> bool: return menu_reason(b, t) == ""):
			_announced[b] = true
			unlocked.emit(b)
			if is_inside_tree():
				get_tree().call_group(BAR_GROUP, "announce_unlock", b)


func _watch_town(town_id: int, villagers: Villagers) -> void:
	for c: String in Buildings.CRAFTS:
		var b: String = Buildings.CRAFTS[c].building
		if not Buildings.PLACEABLE.has(b) or Buildings.is_wild(b) or not villagers.in_play(b):
			continue
		var why := people_reason(b, villagers)
		var key := "%s%d" % [b, town_id]
		var locked := not why in ["", NO_BUILDER, NO_SHOP]
		# (Never the carpenter's workshop: the first carpenter is no unlock
		# - nothing is built without one - and another is no news: a second
		# carpenter works beside the first. The user, 2026-12-15.)
		if why == "" and bool(_locked.get(key, false)) and not _announced.has(b) and story_building != b \
				and b != "carpenter":
			_announced[b] = true
			unlocked.emit(b)
			if is_inside_tree():
				get_tree().call_group(BAR_GROUP, "announce_unlock", b)
		_locked[key] = locked


## Puts a mark over each standing craft's building without a master
## (Villagers.seat_info), takes it away once one sits there.
func _refresh_seats() -> void:
	var want := {}
	if villagers and village:
		for b: PlacedBuilding in village.buildings:
			if Buildings.craft_of(b.def_id) == "" or not is_instance_valid(b.node):
				continue
			var seats := (map.folk_at(b) if map else villagers).seat_info(b)
			if not seats.is_empty() and (seats.master as Array).is_empty():
				want[b] = true
	for b: PlacedBuilding in _seat_marks.keys():
		if not want.has(b):
			(_seat_marks[b] as Node3D).queue_free()
			_seat_marks.erase(b)
	for b: PlacedBuilding in want:
		if not _seat_marks.has(b):
			_seat_marks[b] = _seat_mark(b)


## A mark floating over `b`'s top (billboard, in the world's pixels).
func _seat_mark(b: PlacedBuilding) -> Sprite3D:
	if _seat_tex == null:
		_seat_tex = _seat_texture()
	var s := Sprite3D.new()
	s.name = "EmptySeat"
	s.texture = _seat_tex
	s.pixel_size = CameraController.SPRITE_PIXEL
	s.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	s.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	s.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
	s.shaded = false
	s.no_depth_test = true # (seen through the roofs and trees in front, like the hamlet's "!")
	s.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(s)
	var box := b.local_box
	var c := box.get_center()
	var top := b.node.global_transform * Vector3(c.x, box.end.y, c.z)
	var rest := top + Vector3.UP * (SEAT_LIFT + _seat_tex.get_height() * 0.5) * CameraController.SPRITE_PIXEL
	s.set_meta("rest", rest)
	s.global_position = rest
	return s


## SEAT_FIGURE as a texture: gold rim, dark inside, an ink line around.
static func _seat_texture() -> Texture2D:
	var w: int = SEAT_FIGURE[0].length()
	var h: int = SEAT_FIGURE.size()
	var img := Image.create_empty(w + 2, h + 2, false, Image.FORMAT_RGBA8)
	for y in h:
		for x in w:
			if SEAT_FIGURE[y][x] != ".":
				for d: Vector2i in [Vector2i(-1, 0), Vector2i(1, 0), Vector2i(0, -1), Vector2i(0, 1)]:
					img.set_pixelv(Vector2i(x + 1, y + 1) + d, UIPalette.INK)
	for y in h:
		for x in w:
			var ch: String = SEAT_FIGURE[y][x]
			if ch != ".":
				img.set_pixel(x + 1, y + 1, UIPalette.GOLD if ch == "G" else UIPalette.BG)
	return ImageTexture.create_from_image(img)
