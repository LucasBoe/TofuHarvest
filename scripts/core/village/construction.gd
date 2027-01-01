class_name Construction
extends Node
## Construction sites for the buildings the lord orders (Zones).
##
## Each order puts one site in the cell's next free slot
## (Village.add_site): at first only a flag in the zone's color marks
## where the building will stand. Two trades work on it (Villagers):
## - helpers (free villagers) ask for a task (take_task), fetch one unit of
##   the building's cost from the stock, carry it to a spot around the site
##   and set it down there (deliver): it lies at the site, a pile of one
##   (`piles`, its icon from `pile_icon`);
## - carpenters (the craft: a master carpenter, or an apprentice standing in
##   for one; their workshop need not stand) take a unit lying at a site
##   (take_build), go there and hammer it in (built): the site goes up by
##   its share. When the last unit is in, the site becomes a real building
##   (Village.finish_site) and `site_finished` fires (its crew moves in,
##   paths and grass update).
## Who works a site's units in is the site's `trade` (Buildings.builder_of,
## the user, 2026-12-27): the carpenter for most; a craft's own master for
## their workplace (the mason for stone buildings); anyone for the basics (the
## helpers, a carpenter too). With nobody of its trade the materials pile up
## and nothing goes up.
## One after the other (the user, 2026-12-27: "All materials should have to
## be there in order for the carpenter to be able to start so we get clear
## phases"): nothing is worked in before all it takes lies there
## (Site.ready), the flag up until then. Meanwhile the carpenter builds at
## the oldest site that is ready, else fells and carries for the others as
## the helpers do. A story's own crew keeps to it too (keep), and the menders
## of a damaged building; a palisade goes up piece by piece, each stretch
## with its own wood.
##
## Before any material comes, the trees standing where the site clears its
## ground (Land.trees_to_fell, via `tree_finder`) are felled: helpers
## take them as tasks first, chop each down (it falls away from the site,
## `tree_felled`) and only then start bringing the materials - nothing falls
## on a building going up.
##
## A settlement's first woodcamp, and the carpenter's workshop it needs near,
## can always be built (by_hand): with no wood in the store its helpers cut
## it by hand off the trees nearby - else a store run dry before a woodcamp
## stood would end all building for good.
##
## The model goes up piece by piece (BuildingGen build timeline, shown with
## the `build_progress` instance parameter, which only the sites' material
## has: BuildingGen.site_material, worn until the building stands): each unit hammered in moves the
## goal on by its share of the cost, and the shown progress follows it over
## the time the carpenter hammers. Dust puffs only where one strikes
## (hammer_puff). Models without a timeline rise from flat. A cancelled
## site's piles go back into the stock where they lie (`refund`).
##
## A palisade (WallWorks) is a site too, without a model or a cell: `wall`,
## its work in stretches of wall (Stretch), one unit of wood each. The
## carpenter walks a stretch instead of hammering at one spot
## (Villagers._wall_walked); it is done with its last one (wall_finished).
##
## A building beasts have damaged (BuildingDamage) is mended as a site too
## (start_repair), its units of its material (Site.stuff: reed, mud, stone,
## wood) worked in like any other's, once all are there - but it is no site of sites(): it
## stands. Mending (Site.mending: those and a palisade's breaches) is no
## work for the carriers or the carpenter's build: helpers take it up
## themselves (mend_sites; Villagers._mend_cycle), fetch its units and work
## them in, the carpenter too with nothing new to build (the user,
## 2026-12-22: "let normal villagers do the repairs!"). Badly damaged
## buildings come first; lightly damaged ones (`light`) and the palisade's
## breaches after them (the user, 2026-12-21: "Scratches can wait").
##
## The lord can put one site first (put_first): it goes ahead of the rest,
## the placing order too, until it stands or another is put first (the
## user, 2026-12-21: "Put a site first"). Mending has its own first, ahead
## of the other mends - a damaged building's or a breach in a palisade - till
## it is whole (the user, 2026-12-22: "I wanna prioritize what is mended as
## well, not only what's build new"): Build first for the carpenter's new
## work, Mend first for the menders.
##
## A finished building can be taken down again (take_down; the user,
## 2026-12-27: "Can't deconstruct already built buildings"): it closes at
## once - its crew and residents leave - and a carpenter takes it apart, a
## unit of its cost at a time, in half the time it takes to hammer one in,
## the model coming down as it went up. Every unit goes back into the stock
## where it lies, fewer from a damaged one (units_back). It can be called
## off until the first strike (keep_up). Such a site (Site.strip) is no site
## of sites(): the building still stands.

##
## A standing building is upgraded (Buildings.UPGRADES) as a site too
## (start_upgrade): like a repair it is no site of sites(), but new work, brought
## with the others' and built by a carpenter. A forge works on and is a weapon
## smithy with the last unit (upgraded). A hut stands, and its people keep their
## beds, while the goods are brought; with the first unit worked in it comes
## down and a town house goes up in its place (house_raised) - the same
## building all along.

signal site_finished(building: PlacedBuilding)
## An upgrade built anew was ordered or called off (its ground changed) / the old
## building is about to come down / an upgrade is done (`was`: its def_id before).
signal upgrade_laid(building: PlacedBuilding)
signal house_raised(building: PlacedBuilding)
signal upgraded(building: PlacedBuilding, was: String)
## A palisade's site is done (all of it up, or mended), or another stretch
## of it was ordered, set or called off.
signal wall_finished(building: PlacedBuilding)
## A damaged building is whole again (start_repair).
signal repaired(building: PlacedBuilding)
signal wall_changed
## A site was laid out / a unit hammered into it (`progress`: built share
## of its cost, 0..1) / removed (its plan cancelled) - the ground around it
## is cleared as the work goes on (Land).
signal site_started(building: PlacedBuilding)
signal site_progress(building: PlacedBuilding, progress: float)
signal site_cancelled(building: PlacedBuilding)
## A helper felled the tree at `pos` (map position) for this site.
signal tree_felled(building: PlacedBuilding, pos: Vector2)
## A site was laid out or removed in this cell (paths around it change).
signal sites_changed(cell_id: int)
## Every site of the cell is done.
signal cell_finished(cell_id: int)
## Building `building` is to be taken down (it closes) / called off again /
## the first strike lands on it (what is kept there is cleared out) / it is
## gone (already out of Village.buildings; its node goes this frame).
signal takedown_ordered(building: PlacedBuilding)
signal takedown_off(building: PlacedBuilding)
signal takedown_begun(building: PlacedBuilding)
signal taken_down(building: PlacedBuilding)

## Build dust: a 9-frame puff animation (24 px frames, white, tinted here).
const DUST_SHEET := preload("res://sprites/fx/build_dust.png")
const DUST_FRAMES := 9
const DUST_TINT := Color(0.58, 0.48, 0.36) # dirty brown
## Height of a fresh site (fraction of the finished model) - only for models
## without a build timeline.
const START_HEIGHT := 0.12
## Where helpers set their loads down: spots this far outside the footprint
## (clear of its blocked margin), about this far apart around it.
const SPOT_MARGIN := 0.55
const SPOT_GAP := 0.9

var village: Village
## Whose builders these are.
var town: Settlement
var _sites: Array[Site] = []
## The site the lord put first (put_first), null if none; the mend put
## first (Mend first), null if none.
var _first: Site
var _first_mend: Site
var _placed := 0
## Finished sites whose model is still catching up with its progress.
var _easing: Array[Site] = []
## Seconds of game time (the deliveries' hammering is timed on it).
var _clock := 0.0


class Site:
	var building: PlacedBuilding
	var cell := -1
	## Units still to fetch (one entry per unit, e.g. wood, wood, reed).
	var todo: Array[String] = []
	var total := 0
	## Units set down at the site, and of those hammered in.
	var delivered := 0
	var built := 0
	## The units lying at the site (a Pile each): not taken yet, and taken
	## by a carpenter on the way to it or hammering it in.
	var piles: Array[Pile] = []
	var taken: Array[Pile] = []
	var scale := 1.0
	## The entrance (where the first helper works), and the spots around
	## the site helpers take in turn (take_spot).
	var door := Vector2.ZERO
	var spots := PackedVector2Array()
	var next_spot := 0
	## True: a BuildingGen model with a build timeline.
	var timeline := false
	## Build progress shown (0..1), the one it moves toward, and when (on
	## the construction clock) it gets there: the end of the hammering.
	var shown := 0.0
	var goal := 0.0
	var until := 0.0
	var bounce_tween: Tween
	## Marks the planned building until all it takes is there (a palisade:
	## until its first load is set down).
	var flag: Node3D
	## Trees still to fell before the materials come (map positions), and
	## how many helpers are felling one right now.
	var fell: Array[Vector2] = []
	var felling := 0
	## A palisade's: the stretches still to put up, in order from the gate;
	## `mends`: a breach in one that stands.
	var wall := false
	var mends := false
	var stretches: Array[Stretch] = []
	## A damaged building's repair: told after each unit hammered in how many
	## are left, Callable(left: int).
	var repair := Callable()
	## A fire's wood (start_feed): told of each unit set down there,
	## Callable(res: String) - it goes on the fire, no carpenter works it in.
	var feed := Callable()
	## An upgrade's of a building that stands (start_upgrade): its UPGRADES
	## entry; of one built anew the new model and the ground it took before.
	var upgrade := {}
	var model := ""
	var old_ground := PackedVector2Array()
	## The building is taken down (take_down): its piles are the units still
	## to come off it (res "": a broken one, nothing comes back).
	var strip := false
	## A repair of a lightly damaged building, or a palisade's breach: mended
	## after the badly damaged ones (hurry moves a building's up once it is
	## badly damaged).
	var light := false
	## What a repair's units are (BuildingDamage.material_of); a fire's: wood.
	var stuff := "wood"
	## When a mend was ordered (construction clock): the helpers take it up
	## each after their own while (Villagers._pick_mend).
	var since := 0.0
	## Its place in the placing order (new sites and palisades).
	var order := 0
	## A site shown elsewhere than on its ground (BridgeSite): told of each
	## unit set down, Callable(p: Pile), to lay it where it belongs; and which
	## of its piles is worked in next, Callable() -> int (unset: the nearest).
	var landed := Callable()
	var pick := Callable()
	## Who works its units in (Buildings.builder_of): a craft, or ANYONE.
	var trade := "carpenter"
	## Kept for a story's own crew (keep): the village's helpers and
	## carpenters leave it alone.
	var kept := false

	## Whoever brings a unit works it in at once (a new building of ANYONE's).
	func anyones() -> bool:
		return trade == Buildings.ANYONE and not wall and not repair.is_valid() and not feed.is_valid() and upgrade.is_empty()

	func clearing() -> bool:
		return not fell.is_empty() or felling > 0

	## Can the units lying here be worked in: all it takes is there. One begun
	## goes on (a building struck again while it is mended), and a palisade's
	## stretch waits only for its own wood.
	func ready() -> bool:
		return wall or delivered >= total or built > 0

	## A damaged building's repair or a breach in a palisade: menders' work
	## (mend_sites), not the carriers' or the carpenter's build.
	func mending() -> bool:
		return repair.is_valid() or (wall and mends)


## A unit set down at a site: where the helper stood (a carpenter stands
## there too), where it lies (a little toward the site), what it is, its icon.
class Pile:
	var stand := Vector2.ZERO
	var at := Vector2.ZERO
	var res := ""
	var icon: Node3D
	## The stretch of wall it is for (a palisade's).
	var stretch: Stretch


## A few metres of a palisade, put up (or mended) in one walk along it: its
## stakes (Palisades.Stake) in order, where the carpenter walks beside each,
## whether it takes a wood, the wood laid down for it.
class Stretch:
	var stakes: Array = []
	var line := PackedVector2Array()
	var wood := true
	## What that is: wood, or a stone wall's stone.
	var res := "wood"
	var pile: Pile
	## A helper was sent here with its wood (take_spot).
	var told := false
	## Called off (the wall was laid anew without it).
	var gone := false


## Returns the trees a new site has to fell first: Callable(PlacedBuilding)
## -> Array of Vector2 (set by Main: Land.trees_to_fell).
var tree_finder: Callable
## The icon of a unit lying at a site: Callable(res: String, at: Vector2)
## -> Node3D (Storage.site_unit); none if unset.
var pile_icon: Callable
## A cancelled site's unit back into the stock where it lies:
## Callable(res: String, at: Vector2).
var refund: Callable
## Units of a material a helper could fetch now: Callable(res: String) -> int
## (Storage.available); unset: the stock's count. A unit counted but not to
## be had (in a hauler's hands) is passed over for the next site's, rather
## than every helper trying for it again and again.
var to_hand: Callable
## A tree on a palisade's line comes down, away from `from`:
## Callable(pos: Vector2, from: Vector2) (Land.fell_tree_at).
var wall_feller: Callable
## Why a building may not be taken down now, "" if it may (a running quest
## needs it): Callable(PlacedBuilding) -> String, set by the level.
var needed_by: Callable


## The sites' shaders were drawn once already (_warm).
static var _warmed := false


func _ready() -> void:
	if not _warmed:
		_warmed = true
		_warm()


## Draws a hut as a site not begun (nothing shows) for a moment, while the
## loading screen is still up: a shader's first draw compiles it, some 0.2 s
## that otherwise came with the first building ordered.
func _warm() -> void:
	var mi := MeshInstance3D.new()
	mi.mesh = BuildingGen.mesh("hut/0")
	mi.material_override = BuildingGen.site_material()
	mi.set_instance_shader_parameter("build_progress", 0.0)
	mi.extra_cull_margin = 16384.0 # (wherever the camera looks)
	add_child(mi)
	get_tree().create_timer(0.5, true, false, true).timeout.connect(mi.queue_free)


func setup(p_village: Village, p_town: Settlement) -> void:
	village = p_village
	town = p_town
	for s in _sites:
		_clear_piles(s)
		if s.wall and is_instance_valid(s.building.node):
			s.building.node.queue_free()
	_sites.clear()
	_easing.clear()


## Puts one site for b in the cell's next free slot (each order fills one
## slot; ordering again fills the next), or exactly on `at` (Vector3(x, z,
## yaw): the spot peg it was ordered on, BuildSpots). Returns false if it
## does not fit.
func start(cell_id: int, b: String, at := Vector3.INF) -> bool:
	var wb := village.add_site(cell_id, b, at)
	if wb == null:
		return false
	wb.town = town.id
	var s := Site.new()
	s.building = wb
	s.cell = cell_id
	s.trade = Buildings.builder_of(b)
	var cost := Buildings.cost(b)
	if cost.is_empty():
		cost = {"wood": 2}
	for res: String in cost:
		for k in int(cost[res]):
			s.todo.append(res)
	s.total = s.todo.size()
	s.scale = wb.node.basis.get_scale().x
	s.door = Villagers._door(wb)
	s.spots = _work_spots(wb.footprint, s.door)
	var mi := wb.node as MeshInstance3D
	s.timeline = mi != null and mi.mesh != null and mi.mesh.has_meta("build_pieces")
	if s.timeline:
		mi.material_override = BuildingGen.site_material()
		mi.set_instance_shader_parameter("build_progress", 0.0)
	else:
		_rise(s)
	# A flag in the zone's color where the building will stand.
	s.flag = Zones.make_flag(Zones.building_color(b))
	mi.get_parent().add_child(s.flag)
	s.flag.global_position = mi.global_position
	# It grows out of the spot's peg (peg height -> flag post), with a bounce.
	s.flag.scale = Vector3(1.0, BuildSpots.FLAG_FROM / Zones.FLAG_HEIGHT, 1.0)
	s.flag.create_tween().set_ignore_time_scale(true).tween_property(s.flag, "scale", Vector3.ONE, 0.35) \
		.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_placed += 1
	s.order = _placed
	_sites.insert(_new_at(), s)
	sites_changed.emit(cell_id)
	site_started.emit(wb)
	if tree_finder.is_valid() and not s.kept: # (kept in site_started: keep)
		s.fell.assign(tree_finder.call(wb))
	return true


## Keeps the site of `b` (one just started: call it from site_started) for a
## story's own crew (RoadHome: Harl and Odo build the campfire). The
## village's helpers and carpenters leave it alone and no trees are felled
## for it; the crew takes its units (take_unit), sets them down at its spots
## (take_spot, deliver) and works them in (take_build with `only`, built).
## Null if `b` has no site.
func keep(b: PlacedBuilding) -> Site:
	for s in _sites:
		if s.building == b:
			s.kept = true
			s.fell.clear()
			return s
	return null


## A kept site's crew is gone (soldiers called away): the village's own
## people go on with it.
func let_go(s: Site) -> void:
	if not _sites.has(s) or not s.kept:
		return
	s.kept = false
	if tree_finder.is_valid():
		s.fell.assign(tree_finder.call(s.building))


## The next unit kept site `s` still needs, taken ("" if none left).
func take_unit(s: Site) -> String:
	if not _sites.has(s) or s.todo.is_empty():
		return ""
	return s.todo.pop_back()


## Spots around a footprint (map space) where helpers set their loads
## down, ordered so helpers taking them in turn spread out: the one nearest
## the door first, then hopping around the site.
static func _work_spots(footprint: PackedVector2Array, door: Vector2) -> PackedVector2Array:
	var grown := Geometry2D.offset_polygon(footprint, SPOT_MARGIN)
	if grown.is_empty():
		return PackedVector2Array([door])
	var poly: PackedVector2Array = grown[0]
	var n := poly.size()
	var per := 0.0
	for i in n:
		per += poly[i].distance_to(poly[(i + 1) % n])
	var count := clampi(int(per / SPOT_GAP), 4, 10)
	# Evenly spaced along the outline.
	var pts := PackedVector2Array()
	var want := 0.0
	var walked := 0.0
	for i in n:
		var a := poly[i]
		var e := poly[(i + 1) % n]
		var l := a.distance_to(e)
		while want <= walked + l and pts.size() < count:
			pts.append(a.lerp(e, (want - walked) / maxf(l, 1e-4)))
			want += per / count
		walked += l
	var first := 0
	for i in pts.size():
		if pts[i].distance_to(door) < pts[first].distance_to(door):
			first = i
	var step := maxi(1, int(pts.size() * 0.38))
	while _gcd(step, pts.size()) != 1:
		step += 1
	var out := PackedVector2Array()
	for k in pts.size():
		out.append(pts[(first + k * step) % pts.size()])
	return out


static func _gcd(a: int, b: int) -> int:
	while b != 0:
		var t := b
		b = a % b
		a = t
	return a


## The next spot at the site for a helper to set a load down (a palisade:
## by its next stretch without any).
func take_spot(s: Site) -> Vector2:
	if s.wall:
		var open := _bare(s)
		if open.is_empty():
			return s.door
		if open.all(func(st: Stretch) -> bool: return st.told):
			for st in open:
				st.told = false
		for st in open:
			if not st.told:
				st.told = true
				return st.line[0]
	if s.spots.is_empty():
		return s.door
	var p := s.spots[s.next_spot % s.spots.size()]
	s.next_spot += 1
	return p


func _process(delta: float) -> void:
	_clock += delta
	for s: Site in _sites.duplicate():
		if _ease(s, delta) and s.strip and s.built >= s.total:
			_gone(s)
	for s in _easing.duplicate():
		if _ease(s, delta):
			_easing.erase(s)


## Moves the site's shown progress toward its goal, arriving when the
## hammering ends. True once it shows the finished building.
func _ease(s: Site, delta: float) -> bool:
	# (Checked before the cast: a finished building can be taken away - a
	# story's, Village.remove_building - while it still eases.)
	if not is_instance_valid(s.building.node) or not s.timeline:
		return true
	var node := s.building.node as MeshInstance3D
	if node == null:
		return true
	if s.strip:
		if s.shown > s.goal:
			var rest := s.until - _clock
			s.shown = s.goal if rest <= delta else s.shown + (s.goal - s.shown) * delta / rest
			for mi in _models(s.building):
				mi.set_instance_shader_parameter("build_progress", s.shown)
		return s.shown <= 0.0
	if s.shown < s.goal:
		var left := s.until - _clock
		s.shown = s.goal if left <= delta else s.shown + (s.goal - s.shown) * delta / left
		node.set_instance_shader_parameter("build_progress", s.shown)
	if s.shown < 1.0:
		return false
	node.material_override = null # finished: its own material, no parameter
	return true


## Takes the flag of site `s` down before its first load comes (BridgeSite:
## its posts mark it).
func drop_flag(s: Site) -> void:
	_remove_flag(s)


func _remove_flag(s: Site) -> void:
	if s.flag and is_instance_valid(s.flag):
		s.flag.queue_free()
	s.flag = null


## Removes the cell's unfinished sites - `only` that building's, if given -
## (finished buildings stay); the units lying there go back into the stock.
func cancel(cell_id: int, only: PlacedBuilding = null) -> void:
	for s in _sites.duplicate():
		if s.cell == cell_id and not _stands(s) and (only == null or s.building == only):
			_remove_flag(s)
			for p: Pile in s.piles + s.taken:
				if refund.is_valid() and not s.kept: # (not what a crew gathered out there)
					refund.call(p.res, p.at)
			_clear_piles(s)
			_sites.erase(s) # (gone before anyone hears of it: no new tasks there)
			site_cancelled.emit(s.building)
			village.remove_site(s.building)
			sites_changed.emit(cell_id)


## The unfinished sites' buildings, oldest first.
func sites() -> Array[PlacedBuilding]:
	var out: Array[PlacedBuilding] = []
	for s in _sites:
		if not _stands(s):
			out.append(s.building)
	return out


## A site for a building that stands (a repair, a fire's wood, an upgrade, one
## being taken down): no site of sites().
static func _stands(s: Site) -> bool:
	return s.repair.is_valid() or s.feed.is_valid() or s.strip or not s.upgrade.is_empty()


# --- upgrades (Buildings.UPGRADES) -------------------------------------

## Orders standing building `b` upgraded to what UPGRADES has for it: the
## helpers bring what it takes, a carpenter (Buildings.upgrader_of) works it in.
## False if there is none for it, it is at it already, or no carpenter's
## workshop stands (Villagers.has_workshop).
func start_upgrade(b: PlacedBuilding) -> bool:
	var up := Buildings.upgrade_of(b.def_id)
	if up.is_empty() or b.upgrade != "" or _upgrade_of(b) != null or coming_down(b):
		return false
	if town != null and town.villagers != null and not town.villagers.has_workshop():
		return false
	var s := Site.new()
	s.building = b
	s.cell = b.cell_id
	s.upgrade = up
	s.trade = Buildings.upgrader_of(b.def_id)
	for res: String in up.cost:
		for k in int(up.cost[res]):
			s.todo.append(res)
	s.total = s.todo.size()
	s.scale = b.node.basis.get_scale().x
	if up.has("to"): # (built anew, on ground of its own)
		var plan := village.house_plan(b)
		s.model = plan[0]
		s.old_ground = b.footprint
		village.set_ground(b, plan[1])
		upgrade_laid.emit(b)
	s.door = Villagers._door(b)
	s.spots = _work_spots(b.footprint, s.door)
	_placed += 1
	s.order = _placed
	_sites.insert(_new_at(), s)
	sites_changed.emit(s.cell)
	return true


func _upgrade_of(b: PlacedBuilding) -> Site:
	for s in _sites:
		if s.building == b and not s.upgrade.is_empty():
			return s
	return null


## Whether an upgrade can still be called off: one built anew only while the
## old building stands.
static func _can_drop(s: Site) -> bool:
	return s.model == "" or s.built == 0


## Calls `b`'s upgrade off: what lies there goes back into the stock.
func drop_upgrade(b: PlacedBuilding) -> void:
	var s := _upgrade_of(b)
	if s == null or not _can_drop(s):
		return
	drop_repair(s)
	if s.model != "":
		village.set_ground(b, s.old_ground)
		upgrade_laid.emit(b)
	sites_changed.emit(s.cell)


## The buildings being upgraded, oldest first.
func upgrades() -> Array[PlacedBuilding]:
	var out: Array[PlacedBuilding] = []
	for s in _sites:
		if not s.upgrade.is_empty():
			out.append(s.building)
	return out


## site_info of a building being upgraded (and `upgrade`: its UPGRADES entry,
## `droppable`: it can still be called off), {} without.
func upgrade_info(b: PlacedBuilding) -> Dictionary:
	var s := _upgrade_of(b)
	if s == null:
		return {}
	var out := _facts(s)
	out.upgrade = s.upgrade
	out.droppable = _can_drop(s)
	return out


## The old building comes down, the new one begins in its place.
func _raise_house(s: Site) -> void:
	house_raised.emit(s.building)
	village.swap_model(s.building, s.model)
	var mi := s.building.node as MeshInstance3D
	s.timeline = true
	mi.material_override = BuildingGen.site_material()
	mi.set_instance_shader_parameter("build_progress", 0.0)


func _finish_upgrade(s: Site) -> void:
	var was := s.building.def_id
	if s.upgrade.has("to"):
		village.become(s.building, s.upgrade.to)
	upgraded.emit(s.building, was)
	sites_changed.emit(s.cell)


# --- damaged buildings (BuildingDamage) --------------------------------

## The damaged buildings ordered mended, oldest first.
func repairs() -> Array[PlacedBuilding]:
	var out: Array[PlacedBuilding] = []
	for s in _sites:
		if s.repair.is_valid():
			out.append(s.building)
	return out


## Orders standing building `b` mended with `units` of `stuff`, the badly
## damaged first - `light` (lightly damaged): after them; `told`:
## Site.repair.
func start_repair(b: PlacedBuilding, units: int, told: Callable, light := false, stuff := "wood") -> Site:
	var s := Site.new()
	s.building = b
	s.mends = true
	s.light = light
	s.stuff = stuff
	s.since = _clock
	s.repair = told
	s.door = Villagers._door(b)
	s.spots = _work_spots(b.footprint, s.door)
	if light:
		_sites.append(s)
	else:
		_sites.insert(_mend_at(), s)
	more_repair(s, units)
	return s


## A light repair's building is badly damaged now: it goes ahead of the
## light ones, with the other badly damaged.
func hurry(s: Site) -> void:
	if not s.light or not _sites.has(s):
		return
	s.light = false
	if s == _first_mend:
		return # (put first: it stays there)
	_sites.erase(s)
	_sites.insert(_mend_at(), s)


## Where a badly damaged building's repair or a fire's wood goes in: after
## the one put first and those before it.
func _mend_at() -> int:
	var at := _front()
	while at < _sites.size() and _sites[at].mends and not _sites[at].light:
		at += 1
	return at


## Where a new site goes in: before the light repairs (after the one put
## first, even a light one).
func _new_at() -> int:
	for i in range(_front(), _sites.size()):
		if _sites[i].light:
			return i
	return _sites.size()


## The first place free for a repair: after the sites put first (a new one
## and a mend).
func _front() -> int:
	var n := 0
	while n < mini(_sites.size(), 2) and (_sites[n] == _first or _sites[n] == _first_mend):
		n += 1
	return n


# --- the site put first ------------------------------------------------

## Can `b`'s site be put first? A new building's or a palisade's going up,
## a damaged building's mending or a palisade's breach - not a story's own,
## not a fire's wood.
func can_put_first(b: PlacedBuilding) -> bool:
	return _site_of(b) != null


func _site_of(b: PlacedBuilding) -> Site:
	for s in _sites:
		if s.building == b and not s.kept and not s.feed.is_valid():
			return s
	return null


## Puts `b`'s site first: its trees, its units and its building before any
## other new work - or, a mend, its mending before any other mend. The one
## of its kind first till now goes back to its place (_back_at). False if
## it can't be (can_put_first).
func put_first(b: PlacedBuilding) -> bool:
	var s := _site_of(b)
	if s == null:
		return false
	var was := _first_mend if s.mending() else _first
	var old := was if was != null and _sites.has(was) else null
	if s.mending():
		_first_mend = s
	else:
		_first = s
	if old == s:
		return true
	_sites.erase(s)
	_sites.insert(0, s)
	if old != null:
		_sites.erase(old)
		_sites.insert(_back_at(old), old)
	if s.cell >= 0:
		sites_changed.emit(s.cell)
	return true


## Where the site put first till now goes back to: a new one by the placing
## order, before the light repairs; a badly damaged building's mending with
## the other such; a light one's or a breach at the end.
func _back_at(old: Site) -> int:
	if old.mends:
		return _sites.size() if old.light else _mend_at()
	for i in range(_front(), _sites.size()):
		if _sites[i].light or (not _sites[i].mends and _sites[i].order > old.order):
			return i
	return _sites.size()


## The new site put first, if it still waits (null if none).
func first_site() -> Site:
	return _first if _first != null and _sites.has(_first) else null


## The mend put first, if it still waits (null if none): menders at another
## go over to it (Villagers._mend_cycle).
func first_mend() -> Site:
	return _first_mend if _first_mend != null and _sites.has(_first_mend) else null


## Is `b`'s site one put first (Build first or Mend first)?
func is_first(b: PlacedBuilding) -> bool:
	return (first_site() != null and _first.building == b) or (first_mend() != null and _first_mend.building == b)


# --- the menders (Villagers._mend_cycle) ---------------------------------

## The mends (Site.mending) in the menders' order: the one put first, the
## badly damaged ones oldest first, then the light ones and the breaches -
## not a story's own.
func mend_sites() -> Array[Site]:
	var out: Array[Site] = []
	for s in _sites:
		if s.mending() and not s.kept:
			out.append(s)
	return out


## How long mend `s` has been ordered (s of the construction clock).
func waited(s: Site) -> float:
	return _clock - s.since


## Is there work at mend `s` for a mender now: units (all of them: ready) or
## a stretch lying there to work in, a tree to fell, or a unit in stock to fetch?
func mend_work(s: Site, economy: Economy) -> bool:
	if not _sites.has(s) or not s.mending():
		return false
	if (not s.piles.is_empty() and s.ready()) or not s.fell.is_empty():
		return true
	return s.todo.any(func(r: String) -> bool: return in_stock(economy, r))


## Struck again meanwhile (or a fire wanting more): `n` units more of its
## material.
func more_repair(s: Site, n: int) -> void:
	for i in n:
		s.todo.append(s.stuff)
	s.total += n


## Its building is gone, or whole again: the wood lying there goes back.
func drop_repair(s: Site) -> void:
	for p: Pile in s.piles + s.taken:
		_give_back(p)
	s.piles.clear()
	s.taken.clear()
	_sites.erase(s)


## site_info of a damaged building ordered mended, {} without.
func repair_info(b: PlacedBuilding) -> Dictionary:
	return _info(b, true)


# --- taking buildings down ----------------------------------------------

## A damaged building gives back less of its cost: this share is lost of a
## badly damaged one, of a damaged one its part of that.
const LOST_BROKEN := 0.5
## Prying a unit off takes this share of the time to hammer one in.
const PRY_TIME := 0.5


## The kinds of building the lord can have taken down: those he can order
## (not a camp in the wild, nor a story's bridge), and what they were built
## up to.
static func can_come_down(b: PlacedBuilding) -> bool:
	return b != null and not cost_of(b).is_empty() and not Buildings.is_wild(b.def_id)


## Why `b` can't be taken down now ("": it can).
func why_stays(b: PlacedBuilding) -> String:
	if not can_come_down(b) or not town.owns(b):
		return "It can't be taken down"
	if b.def_id == "carpenter" and not town.buildings().any(func(o: PlacedBuilding) -> bool:
			return o != b and o.def_id == "carpenter" and not coming_down(o)):
		return "Your last carpenter's workshop"
	var up := _upgrade_of(b)
	if up != null and not _can_drop(up): # (the old one is gone, the new one half up)
		return "Being built"
	var quest := String(needed_by.call(b)) if needed_by.is_valid() else ""
	if quest != "":
		return "Needed for: %s" % quest
	if town.villagers != null and town.villagers.carpenter_count() == 0:
		return "No carpenter to take it down"
	if town.villagers != null and b.def_id != "carpenter" and not town.villagers.has_workshop():
		return Zones.NO_SHOP
	return ""


## All the goods in `b` (good -> units): what it was built of, and its upgrade
## (Buildings.UPGRADES); {} for one the lord can't order.
static func cost_of(b: PlacedBuilding) -> Dictionary:
	var from := b.def_id
	var ups: Array[Dictionary] = []
	for id: String in Buildings.UPGRADES:
		var up := Buildings.upgrade_of(id)
		if up.get("to", "") == b.def_id:
			from = id
			ups.append(up)
		elif id == b.def_id and b.upgrade != "":
			ups.append(up)
	var out: Dictionary = Buildings.cost(from).duplicate()
	for up in ups:
		for res: String in up.cost:
			out[res] = int(out.get(res, 0)) + int(up.cost[res])
	return out


## The units building `b` gives back, `hurt` of it broken
## (BuildingDamage.hurt), in the order of its cost; "" for each one lost.
static func units_back(b: PlacedBuilding, hurt: float) -> Array[String]:
	var out: Array[String] = []
	var cost := cost_of(b)
	for res: String in cost:
		for k in int(cost[res]):
			out.append(res)
	var whole := roundi(out.size() * (1.0 - LOST_BROKEN * clampf(hurt, 0.0, 1.0)))
	var n := out.size()
	for i in n: # (those lost spread over the whole cost)
		if (i + 1) * whole / n == i * whole / n:
			out[i] = ""
	return out


## The same counted: good -> units.
static func goods_back(b: PlacedBuilding, hurt: float) -> Dictionary:
	var out := {}
	for res in units_back(b, hurt):
		if res != "":
			out[res] = int(out.get(res, 0)) + 1
	return out


## Orders `b` taken down, `hurt` of it broken. False if it can't be.
func take_down(b: PlacedBuilding, hurt := 0.0) -> bool:
	if coming_down(b) or why_stays(b) != "":
		return false
	drop_upgrade(b) # (what lies there for it goes back)
	for o: Site in _sites.duplicate():
		if o.building == b and o.repair.is_valid():
			drop_repair(o)
	for o: Site in _easing.duplicate(): # (only just finished)
		if o.building == b:
			_easing.erase(o)
	var s := Site.new()
	s.building = b
	s.strip = true
	s.scale = b.node.basis.get_scale().x
	s.door = Villagers._door(b)
	s.spots = _work_spots(b.footprint, s.door)
	var mi := b.node as MeshInstance3D
	s.timeline = mi != null and mi.mesh != null and mi.mesh.has_meta("build_pieces")
	s.shown = 1.0
	s.goal = 1.0
	var mid := Vector2(b.node.global_position.x, b.node.global_position.z)
	for res in units_back(b, hurt):
		var p := Pile.new()
		p.stand = take_spot(s)
		p.at = p.stand + (mid - p.stand).normalized() * 0.3
		p.res = res
		s.piles.append(p)
	s.total = s.piles.size()
	s.delivered = s.total
	_placed += 1
	s.order = _placed
	_sites.insert(_new_at(), s)
	takedown_ordered.emit(b)
	return true


## Can taking `b` down still be called off (nobody has struck yet)?
func can_keep_up(b: PlacedBuilding) -> bool:
	var s := _strip_of(b)
	return s != null and s.built == 0


## Calls taking `b` down off: it opens again.
func keep_up(b: PlacedBuilding) -> void:
	if not can_keep_up(b):
		return
	_sites.erase(_strip_of(b))
	takedown_off.emit(b)


## Is `b` to be taken down, or on its way down?
func coming_down(b: PlacedBuilding) -> bool:
	return _strip_of(b) != null


## The buildings to be taken down, oldest order first.
func takedowns() -> Array[PlacedBuilding]:
	var out: Array[PlacedBuilding] = []
	for s in _sites:
		if s.strip:
			out.append(s.building)
	return out


## How far taking `b` down is: {built (units off it), total, taken (being
## pried off now), back (good -> units still to come off), busy (somebody is
## at it or on the way)}; {} if it isn't.
func takedown_info(b: PlacedBuilding) -> Dictionary:
	var s := _strip_of(b)
	if s == null:
		return {}
	var back := {}
	for p: Pile in s.piles + s.taken:
		if p.res != "":
			back[p.res] = int(back.get(p.res, 0)) + 1
	return {"strip": true, "built": s.built, "delivered": s.built, "total": s.total, "taken": s.taken.size(), "back": back,
		"busy": not s.taken.is_empty() or s.until > _clock, "no_shop": lacks_shop(s)}


func _strip_of(b: PlacedBuilding) -> Site:
	for s in _sites:
		if s.strip and s.building == b:
			return s
	return null


## Unit `p` comes off the building over `work` seconds.
func _pried(s: Site, p: Pile, work: float) -> void:
	if s.built == 0:
		if s.timeline:
			for mi in _models(s.building):
				mi.material_override = BuildingGen.site_material()
				mi.set_instance_shader_parameter("build_progress", 1.0)
		takedown_begun.emit(s.building)
	s.built += 1
	s.goal = 1.0 - float(s.built) / s.total
	s.until = maxf(s.until, _clock + work)
	if p.res != "" and refund.is_valid():
		refund.call(p.res, p.at)
	if s.timeline:
		_bounce(s, 0.03)
	else:
		_rise(s)


## The building's model and the parts fixed to it (Village._add_attached).
static func _models(b: PlacedBuilding) -> Array[MeshInstance3D]:
	var out: Array[MeshInstance3D] = []
	if is_instance_valid(b.node) and b.node is MeshInstance3D:
		out.append(b.node as MeshInstance3D)
		if b.node.has_meta("attached_part") and is_instance_valid(b.node.get_meta("attached_part")):
			out.append(b.node.get_meta("attached_part") as MeshInstance3D)
	return out


## The last of it is off: the building is gone.
func _gone(s: Site) -> void:
	_sites.erase(s)
	village.remove_building(s.building)
	taken_down.emit(s.building)
	sites_changed.emit(s.building.cell_id)


## `b` is brought down by men (BuildingDamage): all work at it is off, what lay
## there for it given back, the goods in it laid down as when it is taken down
## - and it is gone, nothing of what it was built of left.
func wreck(b: PlacedBuilding) -> void:
	drop_upgrade(b)
	for s: Site in _sites.duplicate():
		if s.building != b:
			continue
		if s.strip:
			_sites.erase(s) # (its piles are the building itself)
		else:
			drop_repair(s)
	for s: Site in _easing.duplicate():
		if s.building == b:
			_easing.erase(s)
	takedown_begun.emit(b)
	var at := Vector2(b.node.global_position.x, b.node.global_position.z)
	_dust_emitter(village, Vector3(at.x, village.gen.surface_at(at) + 0.1, at.y), 0.3, 1.6, 26, 0.75)
	village.remove_building(b)
	taken_down.emit(b)
	sites_changed.emit(b.cell_id)


# --- a fire's wood (ForwardFires) --------------------------------------

## Orders `n` units of `fuel` (wood or peat) carried to standing building `b` (a fire out in the
## wild), with the repairs, before anything new is built; each one set down
## there goes on the fire at once (`told`: Site.feed) - no pile, no
## carpenter. more_repair orders more, drop_repair calls it off.
func start_feed(b: PlacedBuilding, n: int, told: Callable, fuel := "wood") -> Site:
	var s := Site.new()
	s.building = b
	s.mends = true
	s.feed = told
	s.stuff = fuel
	s.door = Villagers._door(b)
	s.spots = _work_spots(b.footprint, s.door)
	_sites.insert(_mend_at(), s)
	more_repair(s, n)
	return s


## What is still to be fetched for feed site `s` is `fuel` from now on.
func set_fuel(s: Site, fuel: String) -> void:
	s.stuff = fuel
	s.todo.fill(fuel)


## Units still on their way to feed site `s` (ordered, not set down yet).
func feed_coming(s: Site) -> int:
	return s.total - s.delivered if _sites.has(s) else 0


# --- palisades (WallWorks) ---------------------------------------------

## The palisades' sites.
func wall_sites() -> Array:
	return _sites.filter(func(s: Site) -> bool: return s.wall)


## A palisade's site: `b` stands for it (its node by the gate or the breach),
## `parts` its stretches, `trees` those on its line. A breach (`mends`) comes
## after the new sites, like a light repair.
func start_wall(b: PlacedBuilding, parts: Array, trees: Array, mends := false) -> Site:
	var s := Site.new()
	s.building = b
	s.wall = true
	s.mends = mends
	s.trade = Buildings.builder_of(b.def_id)
	s.since = _clock
	s.door = Vector2(b.node.position.x, b.node.position.z)
	if mends:
		s.light = true
		_sites.append(s)
	else:
		_placed += 1
		s.order = _placed
		_sites.insert(_new_at(), s)
		s.flag = Zones.make_flag(Zones.building_color(b.def_id))
		b.node.add_child(s.flag)
	add_stretches(s, parts, trees)
	return s


func add_stretches(s: Site, parts: Array, trees: Array) -> void:
	for st: Stretch in parts:
		s.stretches.append(st)
		s.total += 1
		if st.wood:
			s.todo.append(st.res)
		else:
			# (Nothing to bring: the carpenter can go at it at once.)
			s.delivered += 1
			_lay_at(s, st, "", st.line[0], st.line[0])
	for t: Vector2 in trees:
		if not s.fell.has(t):
			s.fell.append(t)
	wall_changed.emit()


## Stretch `st` is not wanted any more: its wood goes back into the stock,
## its site too with the last one.
func drop_stretch(s: Site, st: Stretch) -> void:
	st.gone = true
	s.stretches.erase(st)
	s.total -= 1
	if st.pile != null:
		s.delivered -= 1
		if s.piles.has(st.pile) or st.pile.icon != null: # (not taken up yet)
			s.piles.erase(st.pile)
			s.taken.erase(st.pile)
			_give_back(st.pile)
	elif st.wood:
		s.todo.erase(st.res) # (none left: a helper has it in hand - deliver)
	if s.stretches.is_empty():
		_end_wall(s)
	else:
		wall_changed.emit()


## Stretches that want wood and have none lying there.
func _bare(s: Site) -> Array[Stretch]:
	return s.stretches.filter(func(st: Stretch) -> bool: return st.wood and st.pile == null)


func _lay_at(s: Site, st: Stretch, res: String, stand: Vector2, at: Vector2) -> void:
	var p := Pile.new()
	p.stand = stand
	p.at = at
	p.res = res
	p.stretch = st
	p.icon = pile_icon.call(res, at) if res != "" and pile_icon.is_valid() else null
	st.pile = p
	s.piles.append(p)


func _give_back(p: Pile) -> void:
	_free_icon(p)
	if p.res != "" and refund.is_valid():
		refund.call(p.res, p.at)


func _end_wall(s: Site) -> void:
	_remove_flag(s)
	_clear_piles(s)
	_sites.erase(s)
	if is_instance_valid(s.building.node):
		s.building.node.queue_free()
	wall_changed.emit()


## The carpenter takes up the wood lying for the stretch they set out on.
func take_up(p: Pile) -> void:
	_free_icon(p)


## Where the stretches still to do run (map points: the walk grid is to
## reach them).
func wall_points() -> PackedVector2Array:
	var out := PackedVector2Array()
	for s in _sites:
		for st in s.stretches:
			out.append_array([st.line[0], st.line[st.line.size() / 2], st.line[-1]])
	return out


## What someone at `p` by site `s` is turned to: its middle (a palisade: its
## line there).
func face_of(s: Site, p: Vector2) -> Vector2:
	if not s.wall:
		return Vector2(s.building.node.global_position.x, s.building.node.global_position.z)
	var best := s.door
	for st in s.stretches:
		for k: Palisades.Stake in st.stakes:
			if k.p.distance_squared_to(p) < best.distance_squared_to(p):
				best = k.p
	return best


func has_sites(cell_id: int) -> bool:
	return _sites.any(func(s: Site) -> bool: return s.cell == cell_id and not _stands(s))


## Next task for the asking helper (at `from`), reserved for them: a tree
## a site has to fell first, [Site, "fell", Vector2 position] (the nearest),
## else a unit some site still needs, [Site, resource] - only once its trees
## are down. [] if there is nothing to do (or none of it to hand:
## in_stock). The one put first, then the oldest site - never a mend: its
## menders fetch for it themselves, `only` it (Villagers._mend_cycle).
func take_task(economy: Economy, from := Vector2.ZERO, fell := true, only: Site = null) -> Array:
	var list: Array[Site] = []
	if only != null:
		if _sites.has(only):
			list.append(only)
	else:
		if first_site() != null:
			list.append(_first)
		list.append_array(_sites)
	for s in list:
		if s.kept or (only == null and s.mending()):
			continue
		if not s.fell.is_empty() and not fell:
			continue # (no felling: a carpenter helping out)
		if not s.fell.is_empty():
			var best := 0
			for i in s.fell.size():
				if s.fell[i].distance_to(from) < s.fell[best].distance_to(from):
					best = i
			var pos := s.fell[best]
			s.fell.remove_at(best)
			s.felling += 1
			return [s, "fell", pos]
		if s.felling > 0:
			continue # the materials come once the ground is clear
		for i in s.todo.size():
			if in_stock(economy, s.todo[i]) or by_hand(economy, s, s.todo[i]):
				var res := s.todo[i]
				s.todo.remove_at(i)
				return [s, res]
	return []


## A reserved task that was not done (no stock left, evening): a unit, or
## the tree at `tree` ("fell").
func release(s: Site, res: String, tree := Vector2.INF) -> void:
	if not _sites.has(s):
		return
	if res == "fell":
		s.felling -= 1
		if tree != Vector2.INF:
			s.fell.append(tree)
	elif res != "":
		s.todo.append(res)


## A helper felled the tree at `pos` for site `s`.
func fell_done(s: Site, pos: Vector2) -> void:
	if not _sites.has(s):
		return
	s.felling -= 1
	if s.wall:
		if wall_feller.is_valid(): # (it falls out over the line)
			var by := face_of(s, pos)
			for st in s.stretches:
				for k: Palisades.Stake in st.stakes:
					if k.p == by:
						by = k.p + k.inward * 3.0
						break
			wall_feller.call(pos, by)
		return
	tree_felled.emit(s.building, pos)


func alive(s: Site) -> bool:
	return _sites.has(s)


## Units of `res` the sites still need from the stock (on their lists, not
## fetched yet) - not a kept site's: a story's own crew gathers for it.
## (Villagers.promised: builds first, no fire burns them.)
func needed(res: String) -> int:
	var n := 0
	for s in _sites:
		if not s.kept:
			n += s.todo.count(res)
	return n


## Is there a unit some site needs that is in stock? (Idle helpers check;
## not a mend's.)
func has_task(economy: Economy, fell := true) -> bool:
	for s in _sites:
		if s.kept or s.mending():
			continue
		if not s.fell.is_empty():
			if fell:
				return true
			continue
		if s.felling > 0:
			continue
		for res in s.todo:
			if in_stock(economy, res) or by_hand(economy, s, res):
				return true
	return false


## Is a unit of `res` for site `s` cut by hand (Villagers._cut_by_hand)? The
## wood for a settlement's first of each of HAND_BUILT, with none left in the
## store.
func by_hand(economy: Economy, s: Site, res: String) -> bool:
	return res == "wood" and economy != null and economy.amount("wood") <= 0 and _hand_built(s)


## No wood comes in without these two.
const HAND_BUILT: Array[String] = ["carpenter", "woodcamp"]


## The first of its kind (HAND_BUILT) going up in its settlement.
func _hand_built(s: Site) -> bool:
	return s.upgrade.is_empty() and not s.mends and not s.wall and not s.kept and HAND_BUILT.has(s.building.def_id) \
		and village != null and is_first_of(s.building.def_id, village.buildings, s.building.town)


## Whether settlement `town_id` has no building `id` standing among `standing`.
static func is_first_of(id: String, standing: Array[PlacedBuilding], town_id: int) -> bool:
	return not standing.any(func(b: PlacedBuilding) -> bool: return b.def_id == id and b.town == town_id)


## Can a helper fetch a unit of `res` now? (to_hand, else the stock's count.)
func in_stock(economy: Economy, res: String) -> bool:
	if to_hand.is_valid():
		return int(to_hand.call(res)) > 0
	return economy != null and economy.amount(res) > 0


## A helper standing at `stand` set a unit of `res` down at `at`: it lies
## there until a carpenter works it in (the flag comes down once all are
## there).
func deliver(s: Site, res: String, stand: Vector2, at: Vector2) -> void:
	if not _sites.has(s):
		return
	if s.feed.is_valid(): # (on the fire: start_feed)
		s.delivered += 1
		if s.delivered >= s.total:
			_sites.erase(s)
		s.feed.call(res)
		return
	if s.wall:
		var best: Stretch = null
		for st in _bare(s):
			if best == null or st.line[0].distance_squared_to(stand) < best.line[0].distance_squared_to(stand):
				best = st
		if best == null: # (the wall got shorter meanwhile)
			if refund.is_valid():
				refund.call(res, at)
			return
		s.delivered += 1
		_lay_at(s, best, res, stand, at)
		_remove_flag(s)
		return
	s.delivered += 1
	var p := Pile.new()
	p.stand = stand
	p.at = _beside(s, stand, at)
	p.res = res
	p.icon = pile_icon.call(res, p.at) if pile_icon.is_valid() else null
	s.piles.append(p)
	if s.landed.is_valid():
		s.landed.call(p)
	if s.ready():
		_remove_flag(s)


## Where a unit set down at `at` lies: more of them than spots around the site
## (all lie there before the building starts) - halfway to the next spot, not
## on top of the one there.
static func _beside(s: Site, stand: Vector2, at: Vector2) -> Vector2:
	var side := (at - stand).orthogonal().normalized() * SPOT_GAP * 0.5
	for shift: Vector2 in [Vector2.ZERO, side, -side]:
		if not s.piles.any(func(p: Pile) -> bool: return p.at.distance_to(at + shift) < SPOT_GAP * 0.3):
			return at + shift
	return at


## The sites a carpenter builds at: their own and the basics.
const CARPENTERS: Array[String] = ["carpenter", Buildings.ANYONE]


## Whether site `s` lies still because no carpenter's workshop stands: all a
## carpenter builds, upgrades or takes down but a workshop itself (Zones.NO_SHOP).
func lacks_shop(s: Site) -> bool:
	return s.trade == "carpenter" and s.building != null and s.building.def_id != "carpenter" and not s.kept \
			and not s.mending() and not Buildings.is_wild(s.building.def_id) \
			and town != null and town.villagers != null and not town.villagers.has_workshop()


## Is there a new site a carpenter can build at now (Site.ready)? (Idle
## carpenters check; mends are the menders'.) `trades`: whose sites count.
func has_build(trades := CARPENTERS) -> bool:
	return _sites.any(func(s: Site) -> bool:
		return not s.kept and not s.mending() and not s.piles.is_empty() and s.ready() and trades.has(s.trade) and not lacks_shop(s))


## Next unit for the asking carpenter (at `from`) to work in, reserved for
## them: [Site, Pile] - the oldest site that is ready first, there the unit
## nearest to them; never a mend's. [] if none lies anywhere. `only`: at that
## site alone (a kept one's crew: keep; a mender at their mend); else those of
## `trades`.
func take_build(from := Vector2.ZERO, only: Site = null, trades := CARPENTERS) -> Array:
	for s in _sites:
		if s.piles.is_empty() or not s.ready() or (only != null and s != only) \
				or (only == null and (s.kept or s.mending() or not trades.has(s.trade) or lacks_shop(s))):
			continue
		var best := 0
		for i in s.piles.size():
			if s.piles[i].stand.distance_to(from) < s.piles[best].stand.distance_to(from):
				best = i
		if s.pick.is_valid():
			best = s.pick.call()
		var p := s.piles[best]
		s.piles.remove_at(best)
		s.taken.append(p)
		return [s, p]
	return []


## A reserved unit not worked in (evening, called away): it lies there for
## the next carpenter.
func release_build(s: Site, p: Pile) -> void:
	if _sites.has(s) and s.taken.has(p):
		s.taken.erase(p)
		if p.stretch != null:
			if p.stretch.gone:
				return
			if p.icon == null and p.res != "" and pile_icon.is_valid():
				p.icon = pile_icon.call(p.res, p.at)
		s.piles.append(p)


## A carpenter has worked unit `p` in: the site goes up by its share over
## `work` seconds (the hammering); the last one finishes it.
func built(s: Site, p: Pile, work := 1.0) -> void:
	if not _sites.has(s) or not s.taken.has(p):
		return
	s.taken.erase(p)
	_free_icon(p)
	if s.strip:
		_pried(s, p, work)
		return
	if s.wall:
		s.stretches.erase(p.stretch)
		s.built += 1
		_remove_flag(s)
		wall_changed.emit()
		if s.stretches.is_empty():
			_end_wall(s)
			wall_finished.emit(s.building)
		return
	if s.repair.is_valid():
		s.built += 1
		var left := s.total - s.built
		if left <= 0:
			_sites.erase(s)
		s.repair.call(left)
		if left <= 0:
			repaired.emit(s.building)
		return
	_add_built(s, work)


func _add_built(s: Site, work: float) -> void:
	s.built += 1
	if not s.upgrade.is_empty() and s.model == "": # (it stands as it is until the last unit is in)
		if s.built >= s.total:
			_clear_piles(s)
			_sites.erase(s)
			_finish_upgrade(s)
		return
	if s.model != "" and not s.timeline:
		_raise_house(s)
	s.goal = maxf(s.goal, float(s.built) / s.total)
	site_progress.emit(s.building, float(s.built) / s.total)
	s.until = maxf(s.until, _clock + work)
	_remove_flag(s)
	if s.timeline:
		_bounce(s, 0.03)
	else:
		_rise(s)
	if s.built < s.total:
		return
	_clear_piles(s)
	_sites.erase(s)
	if s.timeline:
		_easing.append(s)
	if s.model != "":
		_finish_upgrade(s)
		return
	if s.timeline: # (what lies round it is laid to its true size, not mid-bounce)
		if s.bounce_tween:
			s.bounce_tween.kill()
		s.building.node.scale = Vector3.ONE * s.scale
	village.finish_site(s.building)
	if s.timeline:
		_bounce(s, 0.03)
	site_finished.emit(s.building)
	if not has_sites(s.cell):
		cell_finished.emit(s.cell)


## Dev: finishes the cell's sites at once (their trees felled, every unit
## delivered).
func finish_now(cell_id: int) -> void:
	for s in _sites.duplicate():
		if s.cell != cell_id:
			continue
		for t in s.fell:
			tree_felled.emit(s.building, t)
		s.fell.clear()
		s.felling = 0
		_clear_piles(s)
		s.delivered = s.total
		while _sites.has(s):
			_add_built(s, 0.0)


## Total progress of a cell's sites (0..1), -1 without sites.
func cell_progress(cell_id: int) -> float:
	var done := 0
	var total := 0
	for s in _sites:
		if s.cell == cell_id:
			done += s.built
			total += s.total
	return float(done) / total if total > 0 else -1.0


## Site of this building: {delivered, built, total, todo, trees, taken (units
## a carpenter is working in now), kept (a story's own crew builds it, not
## the carpenters: keep), ready (Site.ready), trade (who builds it)}, or {} if it is finished (the building details
## panel, the site tags).
func site_info(b: PlacedBuilding) -> Dictionary:
	return _info(b, false)


func _info(b: PlacedBuilding, repair: bool) -> Dictionary:
	for s in _sites:
		if s.building == b and s.repair.is_valid() == repair and not s.feed.is_valid() and s.upgrade.is_empty() and not s.strip:
			return _facts(s)
	return {}


func _facts(s: Site) -> Dictionary:
	return {"delivered": s.delivered, "built": s.built, "total": s.total,
		"todo": s.todo.duplicate(), "trees": s.fell.size() + s.felling, "taken": s.taken.size(),
		"kept": s.kept, "ready": s.ready(), "trade": s.trade, "no_shop": lacks_shop(s), "mends": s.mends, "stuff": s.stuff, "hand_built": _hand_built(s)}


## The units lying at a site go, icons and all (built, cancelled, new map).
func _clear_piles(s: Site) -> void:
	for p: Pile in s.piles + s.taken:
		_free_icon(p)
	s.piles.clear()
	s.taken.clear()


static func _free_icon(p: Pile) -> void:
	if p.icon != null and is_instance_valid(p.icon):
		p.icon.queue_free()
	p.icon = null


## Models without a build timeline: squashed flat, rising as it is built.
func _rise(s: Site) -> void:
	var up := float(s.built) / maxf(s.total, 1)
	var f := lerpf(START_HEIGHT, 1.0, 1.0 - up if s.strip else up)
	s.building.node.scale = Vector3(s.scale, s.scale * f, s.scale)


## Squash and stretch of the site's model (wider and lower, springing back).
func _bounce(s: Site, amount: float) -> void:
	var node := s.building.node
	if not is_instance_valid(node):
		return
	if s.bounce_tween:
		s.bounce_tween.kill()
	var rest := Vector3.ONE * s.scale
	node.scale = rest * Vector3(1.0 + amount, 1.0 - amount * 1.4, 1.0 + amount)
	s.bounce_tween = node.create_tween()
	s.bounce_tween.tween_property(node, "scale", rest, 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


## A carpenter's hammer strike at `at` (map position, where the material
## lies): a small puff of dust there - the only build dust.
func hammer_puff(at: Vector2) -> void:
	if village == null or village.gen == null:
		return
	_dust_emitter(village, Vector3(at.x, village.gen.surface_at(at) + 0.05, at.y), 0.0, 0.18, 3, 0.3, 1.3)


## The dust where something heavy comes down (a trebuchet's stone).
func thud_puff(at: Vector2) -> void:
	if village == null or village.gen == null:
		return
	_dust_emitter(village, Vector3(at.x, village.gen.surface_at(at) + 0.05, at.y), 0.9, 0.25, 9, 0.5, 1.6)


## A one-shot burst of dust under `parent` at `at` (world) that frees
## itself: puffs rise from a ring of radius r0..r1 around it, `size` scales
## them.
func _dust_emitter(parent: Node, at: Vector3, r0: float, r1: float, amount: int, size: float,
		lifetime := 2.0) -> void:
	var p := CPUParticles3D.new()
	p.emitting = false # only once it stands in place (else it spawns at the origin)
	p.one_shot = true
	p.explosiveness = 0.8
	p.amount = amount
	p.lifetime = lifetime
	var q := QuadMesh.new()
	q.size = Vector2.ONE * CameraController.SPRITE_PIXEL * 32.0
	q.material = _dust_mat()
	p.mesh = q
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_RING
	p.emission_ring_axis = Vector3.UP
	p.emission_ring_radius = r1
	p.emission_ring_inner_radius = r0
	p.emission_ring_height = 0.1
	p.direction = Vector3.UP
	p.spread = 35.0
	p.gravity = Vector3(0, 0.25, 0)
	p.initial_velocity_min = 0.3 * (0.4 + size)
	p.initial_velocity_max = 0.6 + 0.4 * size
	p.scale_amount_min = 0.6 + 0.3 * size
	p.scale_amount_max = 0.8 + 0.5 * size
	p.anim_speed_min = 1.0 # one full pass of the sheet per lifetime
	p.anim_speed_max = 1.0
	p.color = DUST_TINT
	# Slight per-puff hue shift (reddish to olive dirt).
	p.hue_variation_min = -0.06
	p.hue_variation_max = 0.06
	# Each puff its own opacity (random pick along this ramp)...
	var opacity := Gradient.new()
	opacity.set_color(0, Color(1, 1, 1, 0.3))
	opacity.set_color(1, Color(1, 1, 1, 0.85))
	p.color_initial_ramp = opacity
	# ...and all fade out over the last third of their life.
	var fade := Gradient.new()
	fade.add_point(0.65, Color.WHITE)
	fade.set_color(0, Color.WHITE)
	fade.set_color(fade.get_point_count() - 1, Color(1, 1, 1, 0))
	p.color_ramp = fade
	parent.add_child(p)
	p.global_position = at
	p.emitting = true
	p.finished.connect(p.queue_free)


static var _dust_material: StandardMaterial3D

static func _dust_mat() -> StandardMaterial3D:
	if _dust_material == null:
		var m := StandardMaterial3D.new()
		m.albedo_texture = DUST_SHEET
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
		m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
		m.particles_anim_h_frames = DUST_FRAMES
		m.particles_anim_v_frames = 1
		m.particles_anim_loop = false
		m.vertex_color_use_as_albedo = true
		_dust_material = m
	return _dust_material
