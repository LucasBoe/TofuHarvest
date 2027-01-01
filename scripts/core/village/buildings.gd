@tool
class_name Buildings
extends RefCounted
## Gameplay data: cell types with their building slots, and the building
## definitions (name + which imported model represents it).

enum CellType { NONE, SETTLEMENT, AGRICULTURE, WOODLAND, FIELDS, SHORE }

const TYPE_NAMES := {
	CellType.NONE: "Wilderness",
	CellType.SETTLEMENT: "Settlement",
	CellType.AGRICULTURE: "Agriculture",
	CellType.WOODLAND: "Woodland",
	CellType.FIELDS: "Fields",
	CellType.SHORE: "Shore",
}
## Building slots per cell type.
const SLOTS := {
	CellType.NONE: 0, CellType.SETTLEMENT: 3, CellType.AGRICULTURE: 1,
	CellType.WOODLAND: 1, CellType.FIELDS: 0, CellType.SHORE: 2,
}

const PROP := {
	"sack": "res://meshes/decoration/sack.glb", "barrel": "res://meshes/decoration/barrel.glb",
	"box1": "res://meshes/decoration/1_box.glb", "box2": "res://meshes/decoration/2_box.glb",
	"plank1": "res://meshes/decoration/1_plank.glb", "plank2": "res://meshes/decoration/2_plank.glb",
	"wheel": "res://meshes/decoration/wagon_wheel.glb",
	"hay": "gen://hay",
}
## id -> {name, mesh, scale (relative to the standard building scale),
##        roof: [texture kind, tint], props: signature clutter placed next to it}
## Readability at low resolution comes from the roof (the biggest surface seen
## from above): every type gets its own roof color, plus size and a few props.
const DEFS := {
	# Procedural clan buildings (BuildingGen, "gen://kind/variant"); `variants`:
	# random variations picked per placement. Their look, size in the village,
	# three-quarter turn and deco pool are tweakable styles in res://buildings/
	# (scripts/core/village/styles/).
	# (The PixelPoly3D clan house is still in meshes/buildings/clan_house/:
	# mesh "res://meshes/buildings/clan_house/clan_house.obj", scale 0.13.)
	"clan_hall": {"name": "Clan Hall", "mesh": "gen://clan_hall", "roof": [], "props": []},
	"hut": {"name": "Hut", "mesh": "gen://hut", "variants": 4, "roof": [], "props": []},
	# What a hut is built up to (UPGRADES), never ordered by itself: its recipe
	# is TownHouseGen, its size what its ground has room for (Village.house_plan).
	"town_house": {"name": "Town House", "mesh": "gen://town_house", "roof": [], "props": []},
	"gatherers": {"name": "Gatherers Hut", "mesh": "gen://gatherers", "roof": [], "props": []},
	# Mud or bog ore, as the lord picks in its panel (Villagers.set_dig).
	"digpit": {"name": "Bog Pit", "mesh": "gen://digpit", "roof": [], "props": []},
	"farm": {"name": "Farm", "mesh": "gen://farm", "roof": [], "props": []},
	"woodcamp": {"name": "Woodcamp", "mesh": "gen://woodcamp", "roof": [], "props": []},
	"fishers": {"name": "Fishers Hut", "mesh": "gen://fishers", "roof": [], "props": []},
	"reedcamp": {"name": "Reedcamp", "mesh": "gen://reedcamp", "roof": [], "props": []},
	"food_storage": {"name": "Pantry", "mesh": "gen://food_storage", "roof": [], "props": []},
	"storage": {"name": "Storage", "mesh": "gen://storage", "roof": [], "props": []},
	"training_camp": {"name": "Training Camp", "mesh": "gen://training_camp", "roof": [], "props": []},
	"carpenter": {"name": "Carpenter", "mesh": "gen://carpenter", "roof": [], "props": []},
	"quarry": {"name": "Quarry", "mesh": "gen://quarry", "roof": [], "props": []},
	"boatyard": {"name": "Boatyard", "mesh": "gen://boatyard", "roof": [], "props": []},
	# An ox and its cart bring goods to the player's other places (OxCarts).
	"ox_station": {"name": "Ox Carriers", "mesh": "gen://ox_station", "roof": [], "props": []},
	# A small watch tower archers shoot from (StoneTowers).
	"stone_tower": {"name": "Stone Tower", "mesh": "gen://stone_tower", "roof": [], "props": []},
	# A platform on stilts: its village sees far from it (Chapter1's fog sources).
	"lookout": {"name": "Lookout", "mesh": "gen://lookout", "roof": [], "props": []},
	# The hurt rest and are treated with herbs in it (Villagers.healer_on);
	# only where herbs grow (LandSettings.wild_finds).
	"healer": {"name": "Healer's Hut", "mesh": "gen://healer", "roof": [], "props": []},
	# The ropemaker's: reed becomes rope for the big boats (Villagers' ROPEMAKER).
	"ropewalk": {"name": "Ropewalk", "mesh": "gen://ropewalk", "roof": [], "props": []},
	# By a river: trunks drift or are hauled to it and give the most planks (LogDrive).
	"sawmill": {"name": "Sawmill", "mesh": "gen://sawmill", "roof": [], "props": []},
	"campfire": {"name": "Campfire", "mesh": "gen://campfire", "roof": [], "props": []},
	"bridge": {"name": "Bridge", "mesh": "gen://bridge", "roof": [], "props": []},
	# The smith's (the smith craft): tools from bog ore and wood. Also the
	# heart of Chapter I's bog-iron smiths' own place (Village.add_outpost).
	"forge": {"name": "Forge", "mesh": "gen://forge", "roof": [], "props": []},
	# The charburner's: wood smoulders to coal in it (where there is coal,
	# Villagers.in_play). Also by the smiths' place in Chapter I.
	"charcoal": {"name": "Coal Clamp", "mesh": "gen://charcoal", "roof": [], "props": []},
}
## Buildings the lord can order (zone ring, Zones), in ring order:
## id -> {type: the cell type the cell becomes, needs: terrain tags, any one
## of which must hold}. Tags: "meadow" (meadow, wildflowers, golden field),
## "swamp", "forest" (dark or lush), "shore" (cell at a water's edge), "iron
## shore" (one whose water shows iron: the user, 2026-12-29), "bare rock"
## (where rock comes up, Cell.stone_at - and only on the peg there), "any".
## `avoid` (optional): tags none of which may hold (e.g. no swamp).
## The folk build as many of it as fit the cell's slots. `cost`: what helpers
## carry from the stock to the site, one unit per trip, per building.
## Half the reed for those the carpenter doesn't build (BUILT_BY; the user,
## 2026-12-30: "reduce reed cost for non carpenter buildings"; how much: a guess).
## `wild`: a camp out in the wild, offered only while a story asks for it
## (Zones.story_building, on its own pegs): the cell stays as it was - no
## zone, no settlement, its trees cleared only where it stands.
const PLACEABLE := {
	# Wattle and daub under reed (the user, 2026-12-21: every map).
	"hut": {"type": CellType.SETTLEMENT, "needs": ["meadow", "swamp", "shore"], "cost": {"reed": 3, "mud": 2, "wood": 2}},
	"reedcamp": {"type": CellType.SHORE, "needs": ["swamp", "shore"], "cost": {"wood": 6}},
	# Mostly mud and reed, a little wood (the user, 2026-12-21: every map).
	# One slot among the rest (the user, 2026-12-22: "Farm building only takes
	# one slot"): its fields take the free slots by it (Village.raise_field).
	"farm": {"type": CellType.SETTLEMENT, "needs": ["meadow"], "cost": {"mud": 6, "reed": 4, "wood": 2}},
	"gatherers": {"type": CellType.SETTLEMENT, "needs": ["any"], "cost": {"wood": 6, "reed": 1}},
	"fishers": {"type": CellType.SHORE, "needs": ["shore"], "cost": {"wood": 8, "reed": 2}},
	"boatyard": {"type": CellType.SHORE, "needs": ["shore"], "cost": {"wood": 10, "reed": 2}},
	"woodcamp": {"type": CellType.WOODLAND, "needs": ["forest"], "cost": {"wood": 6}},
	"sawmill": {"type": CellType.SHORE, "needs": ["river"], "cost": {"wood": 14, "mud": 4}},
	"digpit": {"type": CellType.SETTLEMENT, "needs": ["swamp", "iron shore"], "cost": {"wood": 4}},
	"quarry": {"type": CellType.SETTLEMENT, "needs": ["bare rock"], "cost": {"wood": 8, "reed": 1}},
	"ox_station": {"type": CellType.SETTLEMENT, "needs": ["any"], "avoid": ["swamp"], "cost": {"wood": 10, "reed": 4}},
	"stone_tower": {"type": CellType.SETTLEMENT, "needs": ["any"], "cost": {"stone": 8, "wood": 6}},
	"lookout": {"type": CellType.SETTLEMENT, "needs": ["any"], "cost": {"wood": 10, "reed": 2}},
	"healer": {"type": CellType.SETTLEMENT, "needs": ["any"], "cost": {"wood": 6, "mud": 4, "reed": 2}},
	"ropewalk": {"type": CellType.SETTLEMENT, "needs": ["any"], "cost": {"wood": 8, "reed": 2}},
	"storage": {"type": CellType.SETTLEMENT, "needs": ["any"], "cost": {"wood": 6}},
	# Mud-walled, reed-roofed: keeps food cool (the user, 2026-12-21: every map).
	"food_storage": {"type": CellType.SETTLEMENT, "needs": ["any"], "cost": {"mud": 4, "reed": 4, "wood": 4}},
	"training_camp": {"type": CellType.SETTLEMENT, "needs": ["any"], "cost": {"wood": 8, "reed": 2}},
	"carpenter": {"type": CellType.SETTLEMENT, "needs": ["any"], "avoid": ["swamp"], "cost": {"wood": 6, "reed": 2}},
	# A wattle shed over a clay hearth: mostly mud (the bog pit's).
	"forge": {"type": CellType.SETTLEMENT, "needs": ["any"], "avoid": ["swamp"], "cost": {"wood": 6, "mud": 10}},
	# Turf and earth over a pit, hardly any wood.
	"charcoal": {"type": CellType.SETTLEMENT, "needs": ["any"], "avoid": ["swamp"], "cost": {"mud": 4, "wood": 4}},
	"campfire": {"type": CellType.SETTLEMENT, "needs": ["any"], "cost": {"wood": 6}, "wild": true},
	# A burned bridge rebuilt (Chapter I: the smiths' road): its site the
	# timber yard by the bank; once it stands, the bridge is laid over the
	# river (Land.rebuild_bridge).
	"bridge": {"type": CellType.SETTLEMENT, "needs": ["any"], "cost": {"wood": 8}, "wild": true},
}

## Who puts a building up (the user, 2026-12-27: "they build their own
## workplace but masons also build stone buildings, helpers build basics,
## carpenters the rest", "Boatyard should be carpenter as well"): ANYONE (the helpers, a carpenter too), or a craft
## (CRAFTS); those not listed: the carpenter - the farm too (the user,
## 2026-12-30: "make farm into a plank + carpenter building").
const ANYONE := "anyone"
const BUILT_BY := {
	"hut": ANYONE, "gatherers": ANYONE, "woodcamp": ANYONE, "campfire": ANYONE,
	"quarry": "mason", "stone_tower": "mason", "stone_wall": "mason", "forge": "smith",
	"charcoal": "charburner", "healer": "healer", "ropewalk": "ropemaker",
}
## What a standing building can be made into, once, where it stands (the user,
## 2026-12-27: "building upgrades ... to increase efficiency or to specialize"):
## building -> {name, cost (as a PLACEABLE's; first guesses), and either
##   to: another building, built anew in its place;
##   mesh: only its model then changes}. A carpenter does it (upgrader_of).
## Ordered, brought and built the same way: Construction.start_upgrade; whether
## `b` can be now: Villagers.can_upgrade.
## The hut: "I wanna be able to upgrade the hut using stone into a proper
## town-house similar to the ones in aremol", "you need a carpenter for a
## townhouse". The forge: "forge only upgrade is weapon smith for now. Tools is
## the base one".
const UPGRADES := {
	"hut": {"name": "Town House", "to": "town_house", "cost": {"stone": 8, "wood": 6, "mud": 2}},
	"forge": {"name": "Weapon Smithy", "mesh": "forge/1", "cost": {"wood": 8, "mud": 8}},
	# "so it can also make Trebuchets / Catapults" (the user, 2026-12-30).
	"carpenter": {"name": "Weapon Workshop", "mesh": "carpenter/1", "cost": {"wood": 12, "mud": 6}},
	# Plain wood, so it never comes too late (the user, 2026-12-29).
	"woodcamp": {"name": "Sawing Woodcamp", "mesh": "woodcamp/1", "cost": {"wood": 8}},
}
## What soldiers ordered to build put up themselves (SoldierBuilders).
const SOLDIERS_BUILD := ["campfire", "training_camp"]


static func builder_of(id: String) -> String:
	return BUILT_BY.get(id, "carpenter")


## Trunks are sawn into planks, a good of their own (the user, 2026-12-30: "let's
## keep sawmill for planks as well as the saw upgrade"), and all but PLAIN_WOOD
## is built of them in place of wood - on maps where the saw can be had (set by
## the level, Chapter1._level_ready).
static var planks := false
## Built of plain wood even so (the user's list, 2026-12-29), with what makes
## the planks and the fires. Not the reed camp and bog pit (the user, 2026-12-30):
## till then helpers fetch reed and mud (Villagers.HAND_GATHER).
## Gatherers and the charcoal clamp are (the user, 2026-12-30: "make gatherer
## plain wood. He should be the default inefficient food source"); the farm no
## longer (the user, the same day: BUILT_BY).
const PLAIN_WOOD := ["hut", "woodcamp", "carpenter", "storage", "sawmill", "campfire",
	"gatherers", "charcoal"]


## What building `id` costs: PLACEABLE's, its wood in planks where they are used.
static func cost(id: String) -> Dictionary:
	return _in_planks(PLACEABLE.get(id, {}).get("cost", {}), not PLAIN_WOOD.has(id))


## `id`'s UPGRADES entry, its cost likewise (a woodcamp's saw: plain wood).
static func upgrade_of(id: String) -> Dictionary:
	var up: Dictionary = UPGRADES.get(id, {})
	if not planks or up.is_empty() or id == "woodcamp":
		return up
	up = up.duplicate()
	up["cost"] = _in_planks(up.cost, true)
	return up


static func _in_planks(cost: Dictionary, sawn: bool) -> Dictionary:
	if not planks or not sawn:
		return cost
	var out := {}
	for res: String in cost:
		out["planks" if res == "wood" else res] = cost[res]
	return out


## Who upgrades a building: always a carpenter, whoever built it (the user,
## 2026-12-30: "all upgrades should require carpenter").
static func upgrader_of(_id: String) -> String:
	return "carpenter"


## A house people live in, of their own (not the clan hall's floor).
static func is_home(id: String) -> bool:
	return id in ["hut", "town_house"]


## A camp out in the wild (PLACEABLE `wild`).
static func is_wild(id: String) -> bool:
	return PLACEABLE.get(id, {}).get("wild", false)


## Crafts (people & professions): trades only a specialist can work. A
## specialist unlocks their craft's building - without one it can't be
## ordered - and takes it by themselves once it stands; a master there can
## teach one apprentice at a time. Each builds their own workplace, the
## carpenter most of the rest (BUILT_BY).
## id -> {name: shown in the HUD and panels, building: the workplace it
## unlocks (a PLACEABLE id), teach_days: in-game days an apprentice learns
## for}. (They are drawn in the clan's tunic and their craft's hat:
## Villagers.CRAFT_SHEET.)
const CRAFTS := {
	"carpenter": {"name": "Carpenter", "building": "carpenter", "teach_days": 2.0},
	"boatwright": {"name": "Boatwright", "building": "boatyard", "teach_days": 3.0},
	"mason": {"name": "Mason", "building": "quarry", "teach_days": 3.0},
	"smith": {"name": "Smith", "building": "forge", "teach_days": 3.0},
	"charburner": {"name": "Charburner", "building": "charcoal", "teach_days": 2.0},
	# (The user, 2026-12-29: "Make it a craft like smith or mason, with apprentices".)
	"healer": {"name": "Healer", "building": "healer", "teach_days": 3.0},
	# (The user, 2026-12-30: "create a ropemaker", "reed -> rope -> ships".)
	"ropemaker": {"name": "Ropemaker", "building": "ropewalk", "teach_days": 3.0},
}


## The craft whose specialist `building_id` needs ("" for none).
static func craft_of(building_id: String) -> String:
	for c: String in CRAFTS:
		if CRAFTS[c].building == building_id:
			return c
	return ""


## A craft's name ("Mason"), or `craft` itself if unknown.
static func craft_name(craft: String) -> String:
	return CRAFTS[craft].name if CRAFTS.has(craft) else craft

## Goods kept in their matching storages (Storage) once there is one -
## producers bring them there and builders fetch them from there; before
## that, loose piles hold stock near the clan hall. Water stays at the hall.
## Tools too (ToolWear: worn ones are replaced from the nearest), and the
## bog ore the smith makes them from. Display order on the storage deck.
const STORED := ["wood", "planks", "reed", "rope", "nets", "stone", "turf", "mud", "ore", "coal", "herbs", "tools", "bows", "shields", "battle_axes", "food"]
## Storage categories share placement rules but keep their goods separate.
static func is_storage(id: String) -> bool:
	return id in ["storage", "food_storage"]


static func storage_count(ids: Array[String]) -> int:
	return ids.count("storage") + ids.count("food_storage")


static func storage_accepts(id: String, res: String) -> bool:
	return res == "food" if id == "food_storage" else id == "storage" and STORED.has(res) and res != "food"


## Display names of the terrain tags (for "Needs meadow or swamp").
const NEED_NAMES := {
	"meadow": "meadow", "swamp": "swamp", "forest": "forest", "river": "a river", "shore": "a water's edge", "iron shore": "a shore with iron",
	"bare rock": "a spot with bare rock",
}

## Which surface of each building model is its roof.
const ROOF_SURFACE := {
	"res://meshes/buildings/house_1x2.glb": 1, "res://meshes/buildings/house_2x2.glb": 2,
	"res://meshes/buildings/barn_2x3.glb": 1, "res://meshes/buildings/smith_1x2.glb": 3,
	"res://meshes/buildings/wagonMaker_1x2.glb": 3, "res://meshes/buildings/well_1x1.glb": 1,
}
const ROOF_TEXTURES := {
	"thatch": "res://materials/textures/ThatchedRoof.png",
	"shingles": "res://materials/textures/wooden_shingles.png",
}

static var _roof_cache: Dictionary = {}


## Roof material for a building type (cached per type).
static func roof_material(id: String) -> Material:
	if _roof_cache.has(id):
		return _roof_cache[id]
	var roof: Array = DEFS[id].get("roof", [])
	if roof.is_empty():
		return null
	var m := StandardMaterial3D.new()
	m.albedo_texture = load(ROOF_TEXTURES[roof[0]])
	m.albedo_color = roof[1]
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	_roof_cache[id] = m
	return m


## The starting settlement: only the central fire cell with the clan hall.
## Everything else the lord orders (PLACEABLE).
const START := [
	{"type": CellType.SETTLEMENT, "buildings": ["clan_hall"]},
]
## The fullest set of buildings a cell of each type holds: used to test how
## many building slots a cell really has (Village._slot_set).
const SLOT_SETS := [
	{"type": CellType.SETTLEMENT, "buildings": ["hut", "hut", "gatherers"]},
	{"type": CellType.SETTLEMENT, "buildings": ["hut", "hut", "digpit"]},
	{"type": CellType.AGRICULTURE, "buildings": ["farm"]},
	{"type": CellType.WOODLAND, "buildings": ["woodcamp"]},
	{"type": CellType.SHORE, "buildings": ["fishers", "reedcamp"]},
]


static func type_name(t: int) -> String:
	return TYPE_NAMES.get(t, "?")


static func slots(t: int) -> int:
	return SLOTS.get(t, 0)


static func building_name(id: String) -> String:
	return DEFS[id].name if DEFS.has(id) else String({"palisade": "Palisade", "stone_wall": "Stone Wall"}.get(id, id))
