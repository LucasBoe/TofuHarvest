class_name Settlement
extends RefCounted
## One place the player runs, with everything that is its own: stock, people,
## building sites, stored goods, fire. Land.settlements holds them; number 0
## is the home village every map starts with, the others join later
## (Land.join_place). Nothing is shared: one running short takes nothing
## from another.
##
## The Village stays the map's one register of cells and buildings; each
## building says whose it is (PlacedBuilding.town = Settlement.id).
##   map.town_of(building)     whose it is
##   map.town_near(point)      the closest place
##   map.folk_of(villager)     the people they belong to
## Goods carried between places: take them out of one's `storage` and
## deposit them in the other's (the lord's pack does: StorageVisit).

var id := 0
var title := ""
var village: Village
var economy: Economy
var villagers: Villagers
var fire: CentralFire
## Made by the level (Chapter1.wire_town).
var storage: Storage
var construction: Construction
var hearth: Hearth
## Nodes that go when the map is made anew (not the home village's).
var nodes: Array[Node] = []

## Where the fire burns, where one stands by it, the place's middle, the
## fire's cell. The home village's are the Village's own.
var fire_pos: Vector2:
	get: return village.fire_pos if id == 0 else _fire_pos
var spawn_pos: Vector2:
	get: return village.spawn_pos if id == 0 else _spawn_pos
var center: Vector2:
	get: return village.center if id == 0 else _center
var hearth_cell: int:
	get: return village.hearth_cell if id == 0 else _hearth_cell
var _fire_pos := Vector2.INF
var _spawn_pos := Vector2.INF
var _center := Vector2.ZERO
var _hearth_cell := -1


func settle(p_fire: Vector2, p_spawn: Vector2, p_center: Vector2, cell: int) -> void:
	_fire_pos = p_fire
	_spawn_pos = p_spawn
	_center = p_center
	_hearth_cell = cell


## Its own finished buildings (the fire among them).
func buildings() -> Array[PlacedBuilding]:
	if not village.shared:
		return village.buildings
	return village.buildings.filter(func(b: PlacedBuilding) -> bool: return b.town == id)


func owns(b: PlacedBuilding) -> bool:
	return b != null and b.town == id and village.buildings.has(b)


## The ground of its unfinished sites.
func site_shapes() -> Array[PackedVector2Array]:
	if not village.shared or construction == null:
		return village.site_shapes()
	var out: Array[PackedVector2Array] = []
	for b in construction.sites():
		out.append(b.footprint)
	return out


## Its fields (cells).
func field_ids() -> PackedInt32Array:
	if not village.shared:
		return village.field_ids
	var out := PackedInt32Array()
	for f in village.field_ids:
		if owns_field(f):
			out.append(f)
	return out


func owns_field(field: int) -> bool:
	var farm: PlacedBuilding = village.field_farm.get(field)
	return farm.town == id if farm else id == 0
