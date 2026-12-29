extends Node
## Forward fires (every map with building, 2026-12-27: "Extra campfires
## everywhere by everyone, even soldiers"; Splintered Bog had them first): the campfire
## (Buildings.PLACEABLE, a wild one) is offered on any cell, out in the mire
## or by the Quarry road too (Zones.wild_offered: no carpenters' range; on a
## cell without a peg it goes up in the cell's middle). The helpers build
## it from their settlement's stock, soldiers with wood they gather there
## (SoldierBuilders). Once it stands it is
## a small fire of its own:
##   light  its own cell alone, while it burns at night (FireHeat.set_lone):
##          what the main fire's light does, on one cell - Stingers and
##          Miregrubs keep out of it, people standing in it are safe from
##          Stingers, the Mireworm minds it (it reads the WatchFire);
##          Badgehorns walk into fire (the user's rule).
##   wood   or peat, whichever its settlement has more of (Villagers.next_fuel).
##          A night burns NIGHT_WOOD (one as it is lit at dusk, one about
##          midnight); it holds that much (HOLDS) and comes with its first
##          night's. By day helpers carry what it lacks from its settlement's
##          stock (Construction.start_feed). With none left it goes out, its
##          light too, until wood comes. By day it smoulders low while it
##          holds wood; out cold without.
##   panel  wood for tonight or not, and what that waits for (rows_for,
##          BuildingDetails.more).
## Beasts don't strike it (a fire, like the village's).
## Console: `firewood [n]` sets every forward fire's wood (dev).

const ID := "campfire"
## Meta on a story's own campfire, whose flames it makes itself (Chapter I's
## camp on the road): none of these.
const OWN_FIRE := &"own_fire"
## Wood (or peat) a night burns, and what it holds (one night's).
const NIGHT_WOOD := 2
const HOLDS := 2
## Lit at dusk, a little before the Stingers rise (Monsters.RISE_AT 0.70);
## put out at dawn, once they have gone (Monsters.HIDE_AT 0.29).
const LIGHT_AT := 0.68
const DOUSE_AT := 0.30
## Hours one wood burns.
const PER_WOOD := (1.0 - LIGHT_AT + DOUSE_AT) * 24.0 / NIGHT_WOOD
## Its flames and warm light (WatchFire size: light about 7 m out).
const SIZE := 0.8
## A jump in the clock longer than this (h: a skip, a dev start) burns nothing.
const MAX_STEP := 3.0
## The ring's word for a cell the folk can't walk to (their way there ends
## farther off than WAY_END m).
const NO_WAY := "No way there on foot"
const WAY_END := 2.0

class Fire:
	var building: PlacedBuilding
	var flame: WatchFire
	var at := Vector2.ZERO
	var cell := -1
	## Wood held, and hours the wood on it now still burns.
	var wood := 0
	var burn := 0.0
	## Burning at night: its light is on.
	var lit := false
	## The flames as last shown: "full", "low", "out".
	var shown := ""
	## Wood on its way (Construction.start_feed), null if none.
	var feed: Construction.Site

var map: Land
var level: Node
var fires: Array[Fire] = []
var _known := {} # PlacedBuilding -> Fire
var _last := -1.0
var _look := 0.0


## For `p_level` (splintered_bog.gd, once its zones and panels are made).
func setup(p_level: Node) -> void:
	level = p_level
	map = p_level.get("map")
	var zones := p_level.get("zones") as Zones
	if zones and not zones.wild_offered.has(ID):
		zones.wild_offered.append(ID)
		zones.wild_reason = func(_id: int, at: Vector2) -> String:
			var t := zones.town()
			return NO_WAY if t and _way(t.fire_pos, at).is_empty() else ""
	var ui := p_level.get("ui") as CanvasLayer
	var details := ui.get_node_or_null("BuildingDetails") as BuildingDetails if ui else null
	if details:
		var before: Callable = details.more
		details.more = func(b: PlacedBuilding) -> Array:
			var rows: Array = before.call(b) if before.is_valid() else []
			return rows + rows_for(b)
	map.generated.connect(func(_s: Dictionary) -> void: _forget())
	var con := get_node_or_null("/root/Console") as DevConsole
	if con:
		con.add_command("firewood", func(a: PackedStringArray) -> String:
			var n := clampi(int(a[0]), 0, HOLDS) if not a.is_empty() else HOLDS
			for f in fires:
				f.wood = n
			return "%d forward fire(s) now hold %d wood." % [fires.size(), n],
			"Sets every forward fire's wood (0..%d)." % HOLDS, "firewood [n]", Callable(), self)


## Night for the fires (LIGHT_AT .. DOUSE_AT)?
static func night_at(t: float) -> bool:
	return t >= LIGHT_AT or t < DOUSE_AT


## The forward fire of building `b`, null if it is none.
func fire_of(b: PlacedBuilding) -> Fire:
	return _known.get(b)


func _process(delta: float) -> void:
	if map == null:
		return
	_look -= delta
	if _look <= 0.0:
		_look = 0.5
		_find_new()
	var dn: DayNightCycle = level.get("day_night")
	if dn == null or fires.is_empty():
		return
	var t := dn.time_of_day
	var hours := 0.0 if _last < 0.0 else fposmod(t - _last, 1.0) * 24.0
	_last = t
	if hours > MAX_STEP:
		hours = 0.0
	var night := night_at(t)
	for f: Fire in fires.duplicate():
		if not is_instance_valid(f.building.node) or not map.village().buildings.has(f.building):
			_gone(f)
			continue
		f.flame.night = dn.night
		if night:
			f.burn -= hours
			if f.burn <= 0.0:
				if f.wood > 0:
					f.wood -= 1
					f.burn = maxf(f.burn, 0.0) + PER_WOOD
					_light(f, true)
				else:
					f.burn = 0.0
					_light(f, false)
		else:
			f.burn = 0.0
			_light(f, false)
			_order(f)
		_show(f, "full" if f.lit else ("low" if not night and f.wood > 0 else "out"))


## Campfires that came to stand (built, or a story's) become forward fires.
## (And each settlement's builders are watched for a new campfire's site.)
func _find_new() -> void:
	for t in map.settlements:
		if t.construction and not t.construction.site_started.is_connected(_on_site):
			t.construction.site_started.connect(_on_site.bind(t))
	for b: PlacedBuilding in map.village().buildings:
		if b.def_id == ID and not _known.has(b) and not b.has_meta(OWN_FIRE) and is_instance_valid(b.node):
			_add(b)


## A campfire's site laid out: its folk walk out to it, far as it may be,
## on the whole map's grid (their own covers only round their buildings:
## helpers and the carpenter would stop at its edge).
func _on_site(b: PlacedBuilding, t: Settlement) -> void:
	if b.def_id == ID and t.villagers:
		t.villagers.far_paths = map.player_paths


## The way on foot from `from` to `to` (the lord's: the whole map's grid),
## empty if it ends short of it.
func _way(from: Vector2, to: Vector2) -> PackedVector2Array:
	var way := map.player_paths.path(from, to)
	if way.is_empty() or way[way.size() - 1].distance_to(to) > WAY_END:
		return PackedVector2Array()
	return way


func _add(b: PlacedBuilding) -> void:
	var f := Fire.new()
	f.building = b
	b.unbreakable = true # (a fire: beasts don't strike it, as the village's)
	f.at = Vector2(b.node.global_position.x, b.node.global_position.z)
	f.cell = map.generator.cell_at(f.at)
	if b.town >= 0 and b.town < map.settlements.size() and map.settlements[b.town].villagers:
		map.settlements[b.town].villagers.far_paths = map.player_paths # (feeding it: _on_site)
	f.wood = HOLDS # (built with its first night's)
	f.flame = WatchFire.new()
	f.flame.name = "ForwardFire%d" % fires.size()
	add_child(f.flame)
	f.flame.build(Vector3(f.at.x, map.generator.surface_at(f.at), f.at.y), SIZE, hash(f.at), map.generator)
	fires.append(f)
	_known[b] = f


## Its campfire was broken up: no flame, no light.
func _gone(f: Fire) -> void:
	_light(f, false)
	fires.erase(f)
	_known.erase(f.building)
	if is_instance_valid(f.flame):
		f.flame.queue_free()


## Its light on or off: its cell lit while any fire in it burns.
func _light(f: Fire, on: bool) -> void:
	if on == f.lit:
		return
	f.lit = on
	var any := fires.any(func(o: Fire) -> bool: return o.cell == f.cell and o.lit)
	map.heat().set_lone(map.generator, f.cell, any)
	var at := PackedVector2Array()
	for o in fires:
		if o.lit:
			at.append(o.at)
	map.village().small_fires = at


func _show(f: Fire, how: String) -> void:
	if how == f.shown:
		return
	var was := f.shown
	f.shown = how
	match how:
		"full":
			f.flame.kindle()
		"low":
			if was != "full":
				f.flame.kindle() # (its flames back, if it was out)
			f.flame.burn_low()
		"out":
			f.flame.go_out()


## By day: the fuel it lacks for tonight ordered carried to it (wood or peat;
## what is still to be fetched changes over if the store runs out of it).
func _order(f: Fire) -> void:
	var town := map.town_of(f.building)
	var c := town.construction
	if c == null:
		return
	var alive := f.feed != null and c.alive(f.feed)
	var short := HOLDS - f.wood - (c.feed_coming(f.feed) if alive else 0)
	if alive and not f.feed.todo.is_empty() and town.economy.amount(f.feed.stuff) <= 0:
		var other := town.villagers.next_fuel()
		if other != "" and other != f.feed.stuff:
			c.set_fuel(f.feed, other)
	if short <= 0:
		return
	if alive:
		c.more_repair(f.feed, short)
	else:
		f.feed = c.start_feed(f.building, short, func(_res: String) -> void: f.wood += 1,
				Economy.PEAT if town.villagers.next_fuel() == Economy.PEAT else "wood")


## Wood on its way to `f` (ordered, not there yet).
func _coming(f: Fire) -> int:
	var c := map.town_of(f.building).construction
	return c.feed_coming(f.feed) if c and f.feed != null else 0


## The details panel's rows for a forward fire ([] for any other building).
func rows_for(b: PlacedBuilding) -> Array:
	var f := fire_of(b)
	if f == null:
		return []
	var dn: DayNightCycle = level.get("day_night")
	var night := dn != null and night_at(dn.time_of_day)
	var out: Array = [["row", "Fuel", "%d / %d" % [f.wood, HOLDS], "wood"]]
	if night:
		if f.lit:
			out.append(["note", "Burning: its light keeps the beasts off its cell."])
			if f.wood == 0 and f.burn < PER_WOOD * 0.5:
				out.append(["warn", "Out of fuel soon"])
			elif f.wood == 0:
				out.append(["note", "Its last fuel is on - it goes out in the night."])
		else:
			out.append(["warn", "Out - no fuel"])
			out.append(["note", "It burns again once wood or peat is brought."])
	elif f.wood >= NIGHT_WOOD:
		out.append(["note", "Fuel for tonight."])
	else:
		out.append(["warn", "Not enough fuel for tonight" if f.wood > 0 else "No fuel for tonight"])
		var coming := _coming(f)
		var town := map.town_of(b)
		if coming > 0 and town.economy and town.economy.amount("wood") + town.economy.amount(Economy.PEAT) <= 0:
			out.append(["note", "Needs %d wood or peat - none in store." % coming])
		elif coming > 0:
			out.append(["note", "Helpers are bringing %d %s." % [coming, Economy.good_name(f.feed.stuff)]])
	out.append(["note", "Burns %d wood or peat a night; helpers bring it by day." % NIGHT_WOOD])
	return out


## A new map: every fire gone with the old one.
func _forget() -> void:
	for f in fires:
		if is_instance_valid(f.flame):
			f.flame.queue_free()
	fires.clear()
	_known.clear()
	_last = -1.0
	if map and map.village():
		map.village().small_fires = PackedVector2Array()
