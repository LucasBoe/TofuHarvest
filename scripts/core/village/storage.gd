class_name Storage
extends Node3D
## Where stored goods (Buildings.STORED) are, and what that looks
## like. Each unit is either in a storage (up to CAPACITY units each, stacked
## on its deck) or lying loose on the ground in a pile: the starting stock in
## front of the clan hall, whatever is brought in while no storage has room
## (left at the bringer's camp or the hall), wood from felled trees - until
## jobless villagers carry it into a storage with room (take_haul ->
## pick_up -> put_away: goods only move, the totals stay). The
## totals stay the settlement's stock (Economy): every change of a
## building material goes through deposit / withdraw here, which keep both
## in step. Food uses its own round storage room; water stays at the hall.
##
## Goods show as the resource icons (sprites/icons), cropped to the picture
## and outlined like the goods the villagers carry, standing as billboards:
## one stack per material on a deck (taller the more there is), piles of
## stacks on the ground.

## Units a storage holds.
const CAPACITY := 100
## Units one villager carries per haul from a loose pile into a storage.
const HAUL_LOAD := 2
const ICON := "res://sprites/icons/icon_%s.png"
const ICON_FILE := {"reed": "grain"}
## Food in the world always looks like what it is (the user, 2026-12-30: "the
## general food icon is ONLY for the UI"): its kinds and their pictures. The
## stock counts them all as food; what lies where is remembered by kind
## (food_in), whatever nobody named is bread.
const FOOD := {"bread": "res://sprites/icons/icon_bread.png", "fish": "res://sprites/icons/icon_fish.png",
	"mushrooms": Vegetation.MUSHROOM_TEXTURE, "grain": "res://sprites/crafts/grain_sack.png"}
const PLAIN_FOOD := "bread"
## Units per icon, and the most icons one stack shows (loose piles grow more
## stacks instead).
const PER_ICON := 4
## The same on a storage's deck, which holds far more than a pile.
const PER_DECK_ICON := 12
const MAX_STACK := 4
## Pixels each icon sits above the one below it, and the sideways nudge of
## each layer (so a stack reads as a pile, not a column).
const STEP := 4
const NUDGE := [0, 1, -1, 1]
## Stacks per row on a deck: the back row fills first, the front row sits
## staggered in front of it.
const PER_ROW := 3
## Pixels each item in the lord's pack sits above the one below (pack_texture:
## tighter than a stack, it shows every item - up to PlayerRider.CARRY_MAX).
const PACK_STEP := 3
## Loose goods set down this close to a pile join it.
const PILE_RADIUS := 1.4
## Spacing of the stacks in a loose pile (world units).
const PILE_GAP := 0.62
## The starting piles keep this far from the fire (folk gather around it).
const FIRE_CLEAR := 3.2
const OUTLINE := Color(0.07, 0.05, 0.04)
## Seconds between the checks that the stock's count matches the goods.
const COUNT_CHECK := 1.0
## The icons are unshaded (lit like a billboard facing the camera they would
## go dark against the sun): tinted by day, dimmed blue at night instead.
const DAY_TINT := Color(0.9, 0.87, 0.82)
const NIGHT_TINT := Color(0.3, 0.33, 0.45)


## Goods lying loose on the ground.
class Pile:
	var pos := Vector2.ZERO
	var items := {} # resource -> units
	## Units promised to haulers on their way (resource -> units).
	var reserved := {}
	## The kind of each unit of food there (FOOD).
	var food: Array[String] = []

	func available(res: String) -> int:
		return int(items.get(res, 0)) - int(reserved.get(res, 0))

	func total() -> int:
		var n := 0
		for r: String in items:
			n += int(items[r])
		return n


var village: Village
## Whose goods these are.
var town: Settlement
var economy: Economy
var gen: LandGenerator
## Units of a good haulers have in hand right now: Callable(res: String) ->
## int (Villagers.hauled); they stay in the stock's count while carried.
var in_hands: Callable
## Storage building -> {resource: units}
var _held := {}
var _piles: Array[Pile] = []
## Storage building -> the kind of each unit of food in it (as Pile.food).
var _food := {}
## The kinds of the food last taken out (withdraw, pick_up).
var taken: Array[String] = []
## Storage building -> units haulers are bringing (room promised to them).
var _incoming := {}
## Icon stacks, reused on every refresh (extra ones hidden).
var _sprites: Array[Sprite3D] = []
## Poles sawn boards lean on (SawPlace), by where planks are set down for
## them: the planks loose there show as its boards.
var racks := {}
## Planks set down this near a rack go on it.
const RACK_NEAR := 1.3
## The loose piles' stacks as last drawn: [sprite index, Pile, resource]
## (pile_stack_at: the lord picks them up).
var _pile_stacks: Array = []
## Units lying at building sites (site_unit): an icon each, freed by
## Construction once worked in.
var _site_sprites: Array[Sprite3D] = []
var _dirty := false
var _tint := DAY_TINT
## The stock check (_check_count): seconds to the next, and the gap each
## good had at the last (count minus the goods there are).
var _check_in := COUNT_CHECK
var _gap := {}

static var _textures: Dictionary = {}
static var _icons: Dictionary = {}


## New map: no storage yet, the starting stock in piles in front of the hall.
func setup(p_village: Village, p_economy: Economy, p_gen: LandGenerator, p_town: Settlement) -> void:
	village = p_village
	town = p_town
	economy = p_economy
	gen = p_gen
	_held.clear()
	_food.clear()
	_piles.clear()
	_incoming.clear()
	_gap.clear()
	for b in town.buildings():
		if Buildings.is_storage(b.def_id):
			_held[b] = {}
	_start_piles()
	_dirty = true


## A building was finished: a new storage is ready to take goods.
func building_added(b: PlacedBuilding) -> void:
	if Buildings.is_storage(b.def_id):
		_held[b] = {}
		_dirty = true


## Storage `b` is cleared out (it is taken down): what it holds lies loose
## by its door, and it is no storage any more. Nothing else has any there.
func clear_out(b: PlacedBuilding) -> void:
	if not _held.has(b):
		return
	var held: Dictionary = _held[b]
	var kinds := food_in(b)
	_held.erase(b)
	_food.erase(b)
	_incoming.erase(b)
	for r: String in held:
		if int(held[r]) > 0:
			drop_loose(r, int(held[r]), door(b), kinds)
	_dirty = true


## From the day / night cycle (0 day .. 1 night).
func set_night(night: float) -> void:
	var t := DAY_TINT.lerp(NIGHT_TINT, night)
	if t.is_equal_approx(_tint):
		return
	_tint = t
	for s in _sprites:
		s.modulate = _tint
	for i in range(_site_sprites.size() - 1, -1, -1):
		if is_instance_valid(_site_sprites[i]):
			_site_sprites[i].modulate = _tint
		else:
			_site_sprites.remove_at(i) # (worked in)


func _process(delta: float) -> void:
	if _dirty:
		_dirty = false
		_refresh()
	_check_in -= delta
	if _check_in <= 0.0:
		_check_in = COUNT_CHECK
		_check_count()


## The stock's count of each stored good should be what lies in the
## storages and piles plus what haulers carry. A gap that holds over two
## checks (not a step half done) is a bug somewhere: it is warned about (the
## log) and the count set to the goods there are, so no one waits for goods
## that are not there (and none lie about uncounted).
func _check_count() -> void:
	if economy == null or not in_hands.is_valid():
		return
	for r: String in Buildings.STORED:
		var n := int(in_hands.call(r))
		for b in storages():
			n += int((_held[b] as Dictionary).get(r, 0))
		for pile in _piles:
			n += int(pile.items.get(r, 0))
		var gap := economy.amount(r) - n
		if gap != 0 and int(_gap.get(r, 0)) == gap:
			push_warning("Stock count off: %d %s counted, %d there - count corrected" % [economy.amount(r), r, n])
			if gap > 0:
				economy.take(r, gap, true)
			else:
				economy.add(r, -gap, true)
			gap = 0
		_gap[r] = gap


# ---------------------------------------------------------------------------
# Where the goods are
# ---------------------------------------------------------------------------

## The finished storages (in the order they were built).
func storages() -> Array[PlacedBuilding]:
	var out: Array[PlacedBuilding] = []
	for b: PlacedBuilding in _held:
		if is_instance_valid(b.node):
			out.append(b)
	return out


## What storage `b` holds: {resource: units}, in display order.
func contents(b: PlacedBuilding) -> Dictionary:
	var held: Dictionary = _held.get(b, {})
	var out := {}
	for r: String in Buildings.STORED:
		if int(held.get(r, 0)) > 0:
			out[r] = held[r]
	return out


func stored(b: PlacedBuilding) -> int:
	var n := 0
	var held: Dictionary = _held.get(b, {})
	for r: String in held:
		n += int(held[r])
	return n


## (A badly damaged one takes nothing in until it is mended; what it holds can
## be fetched.)
func room(b: PlacedBuilding) -> int:
	if town and town.villagers and town.villagers.broken.has(b):
		return 0
	return CAPACITY - stored(b) if _held.has(b) else 0


## Room not yet promised to haulers on their way.
func free_room(b: PlacedBuilding) -> int:
	return room(b) - int(_incoming.get(b, 0))


## The storage with free room nearest to `from`, or null.
func storage_with_room(from: Vector2, res := "wood") -> PlacedBuilding:
	var best: PlacedBuilding = null
	var best_d := INF
	for b in storages():
		if not Buildings.storage_accepts(b.def_id, res) or free_room(b) <= 0:
			continue
		var d := from.distance_to(door(b))
		if d < best_d:
			best_d = d
			best = b
	return best


## Where `res` goes from `from`: the nearest storage with room for it, else
## the nearest that takes it at all (full: set down loose by its door, for
## the haulers - deposit), or null if none takes it.
func storage_for(from: Vector2, res: String) -> PlacedBuilding:
	var best := storage_with_room(from, res)
	if best:
		return best
	var best_d := INF
	for b in storages():
		if Buildings.storage_accepts(b.def_id, res) and from.distance_to(door(b)) < best_d:
			best_d = from.distance_to(door(b))
			best = b
	return best


## Where goods are handed in / taken out at storage `b`.
static func door(b: PlacedBuilding) -> Vector2:
	return Villagers._door(b)


## The kind of each unit of food in `place` (a storage or a Pile): as many as
## are counted there.
func food_in(place: Variant) -> Array[String]:
	var n := 0
	var kinds: Array[String] = []
	if place is Pile:
		n = int((place as Pile).items.get("food", 0))
		kinds = (place as Pile).food
	else:
		n = int((_held.get(place, {}) as Dictionary).get("food", 0))
		if not _food.has(place):
			_food[place] = kinds
		kinds = _food[place]
	while kinds.size() < n:
		kinds.append(PLAIN_FOOD)
	if kinds.size() > n:
		kinds.resize(n)
	return kinds


## `n` units of `res` more in `place`, food of `kinds` (fewer: the rest plain).
func _put_in(place: Variant, res: String, n: int, kinds: Array[String]) -> void:
	var items: Dictionary = (place as Pile).items if place is Pile else _held[place]
	if res == "food":
		var there := food_in(place)
		for i in n:
			there.append(kinds[i] if i < kinds.size() else PLAIN_FOOD)
	items[res] = int(items.get(res, 0)) + n


## `n` units of `res` out of `place` (`taken`: the food's kinds; `kind` first
## of all, else of what there is most of).
func _take_out(place: Variant, res: String, n: int, kind := "") -> void:
	var items: Dictionary = (place as Pile).items if place is Pile else _held[place]
	taken = []
	if res == "food":
		var there := food_in(place)
		for i in n:
			var pick := kind
			if not there.has(pick):
				pick = PLAIN_FOOD
				for k: String in FOOD:
					if there.count(k) > there.count(pick):
						pick = k
			there.erase(pick)
			taken.append(pick)
	items[res] = int(items.get(res, 0)) - n
	if int(items[res]) <= 0:
		items.erase(res)


## `n` units of `res` arrive at `at`: into storage `into` as far as it has
## room, the rest set down loose there (joining a pile close by).
## `building`: a load coming back from a building site (Economy.add); `kinds`:
## of the food (FOOD).
func deposit(res: String, n: int, at: Vector2, into: PlacedBuilding = null, building := false,
		activity := "", kinds: Array[String] = []) -> void:
	if n <= 0:
		return
	economy.add(res, n, building, activity)
	if into != null and _held.has(into) and Buildings.storage_accepts(into.def_id, res):
		var k := mini(n, room(into))
		if k > 0:
			_put_in(into, res, k, kinds)
			n -= k
			kinds = kinds.slice(k)
	if n > 0:
		_put_in(_pile_at(at, res), res, n, kinds)
	_dirty = true


## The ground within `shape` is dug up (YardSlip): loose piles there go to the
## nearest clear ground beside it.
func make_way(shape: PackedVector2Array) -> void:
	var grown := Geometry2D.offset_polygon(shape, 0.7)
	var off := grown[0] if not grown.is_empty() else shape
	for pile in _piles:
		if not Geometry2D.is_point_in_polygon(pile.pos, off):
			continue
		var to := Vector2.INF
		for ring in range(1, 16):
			for a in 16:
				var p := pile.pos + Vector2.from_angle(TAU * a / 16.0) * (ring * 0.7)
				if not Geometry2D.is_point_in_polygon(p, off) and _clear(p) \
						and _piles.all(func(q: Pile) -> bool: return q == pile or q.pos.distance_to(p) > PILE_RADIUS):
					to = p
					break
			if to.is_finite():
				break
		if to.is_finite():
			pile.pos = to
			_dirty = true


## Where the loose piles lie.
func pile_spots() -> PackedVector2Array:
	var out := PackedVector2Array()
	for pile in _piles:
		out.append(pile.pos)
	return out


## Units of `res` a villager could fetch right now: in the storages and
## loose piles (not promised to haulers), never more than the stock counts
## (withdraw takes from both). Goods in a hauler's hands count in the stock
## but are not to be had until they are set down.
func available(res: String) -> int:
	var n := 0
	for b in storages():
		n += int((_held[b] as Dictionary).get(res, 0))
	for pile in _piles:
		n += maxi(pile.available(res), 0)
	return mini(n, economy.amount(res)) if economy else n


## The place holding `res` (at least `n` units of it) on the shortest way
## from `from` to `to`: [walk-to position, place (a storage PlacedBuilding or
## a Pile)], or [] if none has that many.
func source(res: String, from: Vector2, to: Vector2, n := 1) -> Array:
	var best := []
	var best_d := INF
	for b in storages():
		if int((_held[b] as Dictionary).get(res, 0)) >= n:
			var p := door(b)
			var d := from.distance_to(p) + p.distance_to(to)
			if d < best_d:
				best_d = d
				best = [p, b]
	for pile in _piles:
		if pile.available(res) >= n:
			var p := approach(pile, from)
			var d := from.distance_to(p) + p.distance_to(to)
			if d < best_d:
				best_d = d
				best = [p, pile]
	return best


## Takes `n` units of `res` from `place` (a storage or a Pile, from source());
## false (and nothing taken) if it does not hold that many any more.
## `building`: material for a building site (Economy.take).
func withdraw(place: Variant, res: String, n := 1, building := false, activity := "", kind := "") -> bool:
	var items: Dictionary
	if place is Pile:
		if not _piles.has(place) or (place as Pile).available(res) < n:
			return false
		items = (place as Pile).items
	elif place is PlacedBuilding and _held.has(place):
		items = _held[place]
	else:
		return false
	if int(items.get(res, 0)) < n or not economy.take(res, n, building, activity):
		return false
	_take_out(place, res, n, kind)
	if place is Pile and (place as Pile).total() <= 0:
		_piles.erase(place)
	_dirty = true
	return true


## A copy of the top icon of storage b's stack of `res`, where it lies on the
## deck (null if b holds none), to show one item carried off: added here, the
## caller moves it (its position is the icon's bottom middle) and frees it.
func lift_item(b: PlacedBuilding, res: String) -> Sprite3D:
	var held := contents(b)
	var k := held.keys().find(res)
	if k < 0:
		return null
	var deck: Vector3 = (b.node as MeshInstance3D).mesh.get_meta("deck", Vector3(1.7, 0.15, 1.15))
	var s := _sprite()
	s.texture = _stack_texture(res, 1, [_most(food_in(b))] if res == "food" else [])
	s.offset = Vector2(-s.texture.get_width() * 0.5, 0)
	var position_on_deck: Vector3 = (b.node as MeshInstance3D).mesh.get_meta("food_landing") if b.def_id == "food_storage" else _slots(held.size(), deck)[k]
	s.position = _rest_transform(b) * position_on_deck
	# Up the (billboard) stack to its top layer, nudged as it is.
	var top := clampi(ceili(float(held[res]) / PER_DECK_ICON), 1, MAX_STACK) - 1
	var cam := get_viewport().get_camera_3d()
	if cam:
		var px := CameraController.SPRITE_PIXEL
		s.position += cam.global_basis.y * (top * STEP * px) + cam.global_basis.x * (int(NUDGE[top % NUDGE.size()]) * px)
	add_child(s)
	return s


## One item of `res` as the storages draw it (an icon, its position the
## bottom middle), added here: the caller moves it and frees it (the lord
## putting an item back, StorageVisit).
func item_sprite(res: String, kind := "") -> Sprite3D:
	var s := _sprite()
	s.texture = _stack_texture(res, 1, [kind] if kind != "" else [])
	s.offset = Vector2(-s.texture.get_width() * 0.5, 0)
	s.set_meta("res", res)
	Villagers.flat(s)
	add_child(s)
	return s


## The loose pile's stack under screen point `screen` (window pixels, seen
## through `cam`; within `slack` px of its icons): [Pile, resource, where
## the stack stands (world), of which food (FOOD; "")] - [] if none, or none of it is free (haulers
## have it all promised). The lord picks it up (StorageVisit.pick_up).
func pile_stack_at(screen: Vector2, cam: Camera3D, slack := 4.0) -> Array:
	if _dirty:
		_refresh()
		_dirty = false
	var sprites := []
	for e: Array in _pile_stacks:
		sprites.append(_sprites[int(e[0])])
	var i := UnitPicking.nearest(screen, sprites, cam, slack)
	if i < 0:
		return _rack_at(screen, cam)
	var pile: Pile = _pile_stacks[i][1]
	var res: String = _pile_stacks[i][2]
	if not _piles.has(pile) or pile.available(res) <= 0:
		return []
	return [pile, res, (sprites[i] as Sprite3D).global_position, _pile_stacks[i][3]]


## pile_stack_at for the boards on a rack: those have no icons.
func _rack_at(screen: Vector2, cam: Camera3D) -> Array:
	for pile in _piles:
		var rack := _rack_of(pile)
		if rack == null or pile.available("planks") <= 0:
			continue
		var box := rack.screen_box(cam)
		if box.has_point(screen):
			return [pile, "planks", Vector3(pile.pos.x, gen.surface_at(pile.pos) + 0.8, pile.pos.y), ""]
	return []


## Whether `pile` still lies (a loose pile, not picked up or hauled away).
func has_pile(pile: Pile) -> bool:
	return _piles.has(pile)


## Where a villager coming from `from` stands to reach into a pile.
static func approach(pile: Pile, from: Vector2) -> Vector2:
	var away := from - pile.pos
	return pile.pos + (away.normalized() * 0.5 if away.length() > 0.01 else Vector2.ZERO)


# ---------------------------------------------------------------------------
# Hauling: jobless villagers carry loose goods into storages with room
# ---------------------------------------------------------------------------

## Is there loose goods a storage has room for?
func can_haul() -> bool:
	for pile in _piles:
		for r: String in pile.items:
			if pile.available(r) > 0 and storage_with_room(pile.pos, r) != null:
				return true
	return false


## A haul for a villager at `from`, reserved for them: the nearest loose
## goods and the storage with room nearest to them, [Pile, resource, units,
## storage], or [] if there is none.
func take_haul(from: Vector2) -> Array:
	var best: Pile = null
	var best_res := ""
	var best_d := INF
	for pile in _piles:
		var d := from.distance_to(pile.pos)
		if d >= best_d:
			continue
		for r: String in Buildings.STORED:
			if pile.available(r) > 0 and storage_with_room(pile.pos, r) != null:
				best = pile
				best_res = r
				best_d = d
				break
	if best == null:
		return []
	var into := storage_with_room(best.pos, best_res)
	if into == null:
		return []
	var n := mini(HAUL_LOAD, mini(best.available(best_res), free_room(into)))
	best.reserved[best_res] = int(best.reserved.get(best_res, 0)) + n
	_incoming[into] = int(_incoming.get(into, 0)) + n
	return [best, best_res, n, into]


## Units of `res` lying loose within `reach` of `at`, not promised to haulers.
func lying(res: String, at: Vector2, reach: float) -> int:
	var n := 0
	for pile in _piles:
		if pile.pos.distance_to(at) <= reach:
			n += maxi(pile.available(res), 0)
	return n


## Planks on the rack at `spot`.
func on_rack(spot: Vector2) -> int:
	var n := 0
	for pile in _piles:
		if _same(pile.pos, spot):
			n += int(pile.items.get("planks", 0))
	return n


## The loose pile nearest to `from` with some `res` free (null: none).
func nearest_pile(res: String, from: Vector2) -> Pile:
	var best: Pile = null
	for pile in _piles:
		if pile.available(res) > 0 and (best == null or from.distance_to(pile.pos) < from.distance_to(best.pos)):
			best = pile
	return best


## Promises `n` units of `res` in `pile` to a hauler (pick_up, cancel_haul).
func reserve(pile: Pile, res: String, n: int) -> void:
	pile.reserved[res] = int(pile.reserved.get(res, 0)) + n


## The hauler picks the reserved goods up (they stay in the stock while
## carried). False if the pile is gone (the reservation is dropped).
func pick_up(pile: Pile, res: String, n: int) -> bool:
	if not _piles.has(pile):
		return false
	pile.reserved[res] = maxi(int(pile.reserved.get(res, 0)) - n, 0)
	var k := mini(n, int(pile.items.get(res, 0)))
	if k < n:
		return false
	_take_out(pile, res, n)
	if pile.total() <= 0:
		_piles.erase(pile)
	_dirty = true
	return true


## The hauler sets the goods down at storage `into` (anything it has no room
## for after all lies loose at `at`).
func put_away(into: PlacedBuilding, res: String, n: int, at: Vector2, kinds: Array[String] = []) -> void:
	_incoming[into] = maxi(int(_incoming.get(into, 0)) - n, 0)
	var k := mini(n, room(into)) if _held.has(into) and Buildings.storage_accepts(into.def_id, res) else 0
	if k > 0:
		_put_in(into, res, k, kinds)
	if n - k > 0:
		_put_in(_pile_at(at, res), res, n - k, kinds.slice(k))
	_dirty = true


## A haul given up: before pick-up (`pile` set) its goods are free again;
## the storage's promised room in any case.
func cancel_haul(pile: Pile, res: String, n: int, into: PlacedBuilding) -> void:
	if pile != null and _piles.has(pile):
		pile.reserved[res] = maxi(int(pile.reserved.get(res, 0)) - n, 0)
	if into != null:
		_incoming[into] = maxi(int(_incoming.get(into, 0)) - n, 0)


## The icon of a unit a helper set down at a building site (no longer in
## the stock: Construction holds it until a carpenter works it in and frees
## the icon).
func site_unit(res: String, at: Vector2) -> Node3D:
	var s := _sprite()
	s.texture = _stack_texture(res, 1)
	s.offset = Vector2(-s.texture.get_width() * 0.5, 0)
	add_child(s)
	s.position = Vector3(at.x, gen.surface_at(at) + 0.02, at.y)
	Villagers.flat(s)
	_site_sprites.append(s)
	return s


## Loose goods of `res` ("": all) put straight into storages with room for
## them, no hauler (a story's start: RoadHome - the burned village's food
## in the food storage that stood). Units moved.
func stow_loose(res := "") -> int:
	var moved := 0
	for pile in _piles.duplicate():
		for r: String in pile.items.keys():
			if res != "" and r != res:
				continue
			while pile.available(r) > 0:
				var into := storage_with_room(pile.pos, r)
				if into == null:
					break
				var n := mini(pile.available(r), free_room(into))
				_take_out(pile, r, n)
				_put_in(into, r, n, taken)
				moved += n
			if int(pile.items.get(r, 0)) <= 0:
				pile.items.erase(r)
		if pile.total() <= 0:
			_piles.erase(pile)
	_dirty = true
	return moved


## Goods a villager had in hand set down loose at `at` (still in the stock).
func drop_loose(res: String, n: int, at: Vector2, kinds: Array[String] = []) -> void:
	_put_in(_pile_at(at, res), res, n, kinds)
	_dirty = true


## How a place reads in a villager's story.
func place_name(place: Variant) -> String:
	if place is PlacedBuilding:
		return "the pantry" if place.def_id == "food_storage" else "the storage"
	if place is Pile:
		var hall := _hall()
		if hall and (place as Pile).pos.distance_to(door(hall)) < 6.0:
			return "the pile by the clan hall"
		return "a pile on the ground"
	return "the stock"


## The rack planks set down at `at` go on: its place (INF: none near).
func rack_near(at: Vector2) -> Vector2:
	for spot: Vector2 in racks:
		if is_instance_valid(racks[spot]) and spot.distance_to(at) <= RACK_NEAR:
			return spot
	return Vector2.INF


## The rack `pile` leans on (null: it lies on the ground).
func _rack_of(pile: Pile) -> SawPlace:
	for spot: Vector2 in racks:
		if is_instance_valid(racks[spot]) and _same(spot, pile.pos):
			return racks[spot]
	return null


## (A saved game's rack stands a hair off.)
static func _same(a: Vector2, b: Vector2) -> bool:
	return a.distance_squared_to(b) < 0.01


## The pile within PILE_RADIUS of `at` (the nearest), or a new one there.
## Planks by a rack are its own pile; nothing else goes on that.
func _pile_at(at: Vector2, res: String) -> Pile:
	var best: Pile = null
	var best_d := PILE_RADIUS
	var rack := rack_near(at) if res == "planks" else Vector2.INF
	if rack.is_finite():
		at = rack
	for pile in _piles:
		if _rack_of(pile) != null and (not rack.is_finite() or not _same(pile.pos, rack)):
			continue
		if rack.is_finite() and not _same(pile.pos, rack):
			continue
		var d := pile.pos.distance_to(at)
		if d < best_d:
			best_d = d
			best = pile
	if best == null:
		best = Pile.new()
		best.pos = at
		_piles.append(best)
	return best


func _hall() -> PlacedBuilding:
	for b in town.buildings():
		if b.def_id == "clan_hall":
			return b
	return null


## The starting stock: one pile per material in front of the clan hall,
## beside the way to its door on the side away from the fire (the folk
## gather there), clear of the buildings.
func _start_piles() -> void:
	var hall := _hall()
	if hall == null:
		if town.id > 0:
			_pile_up(_round_fire(), town.fire_pos + Vector2(0.0, FIRE_CLEAR))
		return
	var front := door(hall)
	var c := Vector2(hall.node.global_position.x, hall.node.global_position.z)
	var fwd := (front - c).normalized()
	var side := Vector2(-fwd.y, fwd.x)
	if (town.fire_pos - front).dot(side) > 0.0:
		side = -side
	var spots: Array[Vector2] = []
	for sides: Array in [[1.4, 2.6, 3.8], [-1.4, -2.6, -3.8]]:
		for row: float in [1.8, 3.0, 4.2]:
			for s: float in sides:
				var p := front + fwd * row + side * s
				if _clear(p):
					spots.append(p)
	_pile_up(spots, front)


## Clear spots round the fire, nearest first (a place without a hall).
func _round_fire() -> Array[Vector2]:
	var spots: Array[Vector2] = []
	for ring in 5:
		for a in 12:
			var p := town.fire_pos + Vector2.from_angle(TAU * a / 12.0) * (FIRE_CLEAR + 0.3 + ring * 1.2)
			if _clear(p) and spots.all(func(q: Vector2) -> bool: return q.distance_to(p) > PILE_RADIUS):
				spots.append(p)
	return spots


## One pile of each good in the stock, on `spots` in turn. With fewer spots
## than goods (water or buildings close by) the rest share the piles laid;
## with none, all lie at `fallback`. None may be left out: the stock counts
## only what lies somewhere (_check_count).
func _pile_up(spots: Array[Vector2], fallback: Vector2) -> void:
	if spots.is_empty():
		spots = [fallback]
	var laid: Array[Pile] = []
	var k := 0
	for r: String in Buildings.STORED:
		var n := economy.amount(r)
		if n <= 0:
			continue
		if k < spots.size():
			var pile := Pile.new()
			pile.pos = spots[k]
			laid.append(pile)
			_piles.append(pile)
		laid[k % spots.size()].items[r] = n
		k += 1


## Open ground for a pile: dry, off the buildings and away from the fire.
func _clear(p: Vector2) -> bool:
	if gen.water_at(p) > -INF or p.distance_to(town.fire_pos) < FIRE_CLEAR:
		return false
	for b in village.buildings:
		var grown := Geometry2D.offset_polygon(b.footprint, 0.5)
		if not grown.is_empty() and Geometry2D.is_point_in_polygon(p, grown[0]):
			return false
	return true


# ---------------------------------------------------------------------------
# Looks
# ---------------------------------------------------------------------------

func _refresh() -> void:
	var used := 0
	for b in storages():
		var held := contents(b)
		var deck: Vector3 = (b.node as MeshInstance3D).mesh.get_meta("deck", Vector3(1.7, 0.15, 1.15))
		var xf := _rest_transform(b)
		var slots := _slots(held.size(), deck)
		if b.def_id == "food_storage" and not held.is_empty():
			slots = PackedVector3Array([(b.node as MeshInstance3D).mesh.get_meta("food_landing", Vector3(0, deck.y, deck.z * 0.4))])
		var k := 0
		for r: String in held:
			var n := clampi(ceili(float(held[r]) / PER_DECK_ICON), 1, MAX_STACK)
			_place_stack(used, r, n, xf * slots[k], food_in(b) if r == "food" else [])
			used += 1
			k += 1
	_pile_stacks.clear()
	for pile in _piles:
		# Every material in stacks of up to MAX_STACK icons, gathered around
		# the pile's spot: the biggest share in the middle.
		var stacks := []
		for r: String in Buildings.STORED:
			var kinds: Array = FOOD.keys() if r == "food" else [""]
			for kind: String in kinds: # (each food in stacks of its own)
				var n: int = food_in(pile).count(kind) if kind != "" else int(pile.items.get(r, 0))
				if r == "planks" and _rack_of(pile) != null:
					n -= SawPlace.HOLDS # (those stand there as boards)
				var icons := ceili(float(n) / PER_ICON)
				while icons > 0:
					stacks.append([r, mini(icons, MAX_STACK), kind])
					icons -= MAX_STACK
		for j in stacks.size():
			var p := pile.pos + _pile_offset(j, pile.pos)
			_place_stack(used, stacks[j][0], stacks[j][1], Vector3(p.x, gen.surface_at(p), p.y), [stacks[j][2]], true)
			_pile_stacks.append([used, pile, stacks[j][0], stacks[j][2]])
			used += 1
	for i in range(used, _sprites.size()):
		_sprites[i].visible = false


## Stack `i` of the pool, showing `count` icons of `res` at `at` (world).
## `open`: out in the open, layered as if upright like the people about it
## (under a roof a stack leans back, or it would stick out through it).
func _place_stack(i: int, res: String, count: int, at: Vector3, kinds: Array = [], open := false) -> void:
	while _sprites.size() <= i:
		var s := _sprite()
		add_child(s)
		_sprites.append(s)
	var s := _sprites[i]
	s.visible = true
	s.texture = _stack_texture(res, count, kinds)
	s.material_override = Villagers.flat_material(s.texture) if open else null
	s.offset = Vector2(-s.texture.get_width() * 0.5, 0)
	s.position = at


## Where stack `j` of a loose pile stands relative to its spot: the first in
## the middle, then around it in widening rings (a little uneven).
static func _pile_offset(j: int, seed_pos: Vector2) -> Vector2:
	if j == 0:
		return Vector2.ZERO
	var ring := 1
	var first := 1
	while j >= first + ring * 6:
		first += ring * 6
		ring += 1
	var k := j - first
	var a := TAU * k / (ring * 6) + ring * 0.6 + float(hash(Vector2i(roundi(seed_pos.x * 8.0), roundi(seed_pos.y * 8.0))) & 0xFF) / 255.0
	return Vector2(cos(a), sin(a) * 0.8) * PILE_GAP * ring


## Where the stacks stand on a deck (model units, on its top): the back row
## first, then the front row staggered in front of it.
static func _slots(n: int, deck: Vector3) -> PackedVector3Array:
	var out := PackedVector3Array()
	var gap := deck.x / (PER_ROW + 0.4)
	var rows := [mini(n, PER_ROW), maxi(n - PER_ROW, 0)]
	var zs := [-deck.z * 0.22, deck.z * 0.22]
	for row in 2:
		var m: int = rows[row]
		for i in m:
			out.append(Vector3((i - (m - 1) * 0.5) * gap, deck.y, zs[row]))
	return out


## The storage's transform at rest (its scale may still bounce from the
## last delivery right after it was finished).
func _rest_transform(b: PlacedBuilding) -> Transform3D:
	var sc := gen.settings.cell_size / 6.0 * Village.SCALE * Village._style_scale(b.def_id)
	return Transform3D(Basis(Vector3.UP, b.node.rotation.y).scaled(Vector3.ONE * sc), b.node.position)


func _sprite() -> Sprite3D:
	var s := Sprite3D.new()
	s.pixel_size = CameraController.SPRITE_PIXEL
	s.centered = false
	s.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	s.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	s.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
	s.shaded = false
	s.modulate = _tint
	s.double_sided = true
	s.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	s.add_child(Villagers.blob_shadow(0.75))
	return s


## A pile of `count` icons of `res`, bottom up, each outlined (the outline of
## one over the icon below keeps them apart).
## `kinds`: of the food in it (FOOD, a unit each): so many icons of each as is
## its share, the most at the bottom.
static func _stack_texture(res: String, count: int, kinds: Array = []) -> Texture2D:
	var layers: Array[String] = []
	if res == "food" and not kinds.is_empty():
		kinds = kinds.duplicate()
		kinds.sort_custom(func(a: String, b: String) -> bool:
			return kinds.count(a) > kinds.count(b) if kinds.count(a) != kinds.count(b) else a < b)
	for k in count:
		layers.append(res if res != "food" or kinds.is_empty() else "food:" + kinds[(2 * k + 1) * kinds.size() / (2 * count)])
	return _layers_texture(layers)


## The kind there is most of in `kinds` ("": none).
static func _most(kinds: Array) -> String:
	var best := ""
	for k: String in kinds:
		if best == "" or kinds.count(k) > kinds.count(best):
			best = k
	return best


## What the lord carries ({resource: units}) as one pile on his horse's back:
## an icon per item (in display order), PACK_STEP apart.
## `food`: the kind of each unit of food among it.
static func pack_texture(cargo: Dictionary, food: Array[String] = []) -> Texture2D:
	var layers: Array[String] = []
	for r: String in Buildings.STORED:
		for k in int(cargo.get(r, 0)):
			layers.append("food:" + food[k] if r == "food" and k < food.size() else r)
	return _layers_texture(layers, PACK_STEP)


## Icons piled bottom up, one per layer (a resource each), `step` pixels
## apart, each outlined and centered over the one below, nudged a little
## sideways.
static func _layers_texture(layers: Array[String], step := STEP) -> Texture2D:
	var key := "%d:%s" % [step, ",".join(layers)]
	if _textures.has(key):
		return _textures[key]
	var w := 1
	var h := 1
	for k in layers.size():
		var icon := _icon(layers[k])
		w = maxi(w, icon.get_width() + 2)
		h = maxi(h, icon.get_height() + k * step)
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	for k in layers.size():
		var icon := _icon(layers[k])
		var at := Vector2i((w - icon.get_width()) / 2 + int(NUDGE[k % NUDGE.size()]), h - icon.get_height() - k * step)
		img.blend_rect(icon, Rect2i(Vector2i.ZERO, icon.get_size()), at)
	var tex := ImageTexture.create_from_image(img)
	_textures[key] = tex
	return tex


## The resource's icon cropped to its picture, with a dark 1 px outline.
static func _icon(res: String) -> Image:
	if _icons.has(res):
		return _icons[res]
	var path: String = ICON % ("planks_out" if res == "planks" else ICON_FILE.get(res, res)) # (calmer than in the UI)
	if res.begins_with("food"):
		path = FOOD[res.trim_prefix("food:") if res != "food" else PLAIN_FOOD]
	var src: Image
	if ResourceLoader.exists(path):
		src = Villagers.rgba(load(path))
		var used := src.get_used_rect()
		if used.size.x > 0:
			src = src.get_region(used)
	else:
		src = Image.create(6, 6, false, Image.FORMAT_RGBA8)
		src.fill(Color(0.6, 0.5, 0.4))
	var out := outlined(src)
	_icons[res] = out
	return out


## `src` with a dark 1 px outline round it.
static func outlined(src: Image) -> Image:
	var img := Image.create(src.get_width() + 2, src.get_height() + 2, false, Image.FORMAT_RGBA8)
	img.blit_rect(src, Rect2i(Vector2i.ZERO, src.get_size()), Vector2i.ONE)
	var out := img.duplicate() as Image
	for y in img.get_height():
		for x in img.get_width():
			if img.get_pixel(x, y).a > 0.5:
				continue
			for o: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
				var q := Vector2i(x, y) + o
				if q.x >= 0 and q.y >= 0 and q.x < img.get_width() and q.y < img.get_height() \
						and img.get_pixel(q.x, q.y).a > 0.5:
					out.set_pixel(x, y, OUTLINE)
					break
	return out
