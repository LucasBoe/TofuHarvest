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
	# (scripts/world/styles/).
	# (The PixelPoly3D clan house is still in meshes/buildings/clan_house/:
	# mesh "res://meshes/buildings/clan_house/clan_house.obj", scale 0.13.)
	"clan_hall": {"name": "Clan Hall", "mesh": "gen://clan_hall", "roof": [], "props": []},
	"hut": {"name": "Hut", "mesh": "gen://hut", "variants": 4, "roof": [], "props": []},
	"gatherers": {"name": "Gatherers Hut", "mesh": "gen://gatherers", "roof": [], "props": []},
	"digpit": {"name": "Digpit", "mesh": "gen://digpit", "roof": [], "props": []},
	"farm": {"name": "Farm", "mesh": "gen://farm", "roof": [], "props": []},
	"woodcamp": {"name": "Woodcamp", "mesh": "gen://woodcamp", "roof": [], "props": []},
	"fishers": {"name": "Fishers Hut", "mesh": "gen://fishers", "roof": [], "props": []},
	"reedcamp": {"name": "Reedcamp", "mesh": "gen://reedcamp", "roof": [], "props": []},
	"food_storage": {"name": "Food Storage", "mesh": "gen://food_storage", "roof": [], "props": []},
	"storage": {"name": "Storage", "mesh": "gen://storage", "roof": [], "props": []},
	"training_camp": {"name": "Training Camp", "mesh": "gen://training_camp", "roof": [], "props": []},
}
## Buildings the lord can order (zone ring, WorldZones), in ring order:
## id -> {type: the cell type the cell becomes, needs: terrain tags, any one
## of which must hold}. Tags: "meadow" (meadow, wildflowers, golden field),
## "swamp", "forest" (dark or lush), "shore" (cell at a water's edge), "any".
## The folk build as many of it as fit the cell's slots. `cost`: what builders
## carry from the stock to the site, one unit per trip, per building.
const PLACEABLE := {
	"hut": {"type": CellType.SETTLEMENT, "needs": ["meadow", "swamp", "shore"], "cost": {"wood": 8, "reed": 4}},
	"reedcamp": {"type": CellType.SHORE, "needs": ["swamp", "shore"], "cost": {"wood": 6}},
	"farm": {"type": CellType.AGRICULTURE, "needs": ["meadow"], "cost": {"wood": 10, "reed": 4}},
	"gatherers": {"type": CellType.SETTLEMENT, "needs": ["any"], "cost": {"wood": 6, "reed": 2}},
	"fishers": {"type": CellType.SHORE, "needs": ["shore"], "cost": {"wood": 8, "reed": 2}},
	"woodcamp": {"type": CellType.WOODLAND, "needs": ["forest"], "cost": {"wood": 6}},
	"digpit": {"type": CellType.SETTLEMENT, "needs": ["swamp"], "cost": {"wood": 4}},
	"storage": {"type": CellType.SETTLEMENT, "needs": ["any"], "cost": {"wood": 6}},
	"food_storage": {"type": CellType.SETTLEMENT, "needs": ["any"], "cost": {"wood": 8, "reed": 4}},
	"training_camp": {"type": CellType.SETTLEMENT, "needs": ["any"], "cost": {"wood": 8, "reed": 2}},
}
## Goods kept in their matching storages (WorldStorage) once there is one -
## producers bring them there and builders fetch them from there; before
## that, loose piles hold stock near the clan hall. Water stays at the hall.
## Display order on the storage deck.
const STORED := ["wood", "planks", "reed", "stone", "turf", "mud", "food"]
## Storage categories share placement rules but keep their goods separate.
static func is_storage(id: String) -> bool:
	return id in ["storage", "food_storage"]


static func storage_count(ids: Array[String]) -> int:
	return ids.count("storage") + ids.count("food_storage")


static func storage_accepts(id: String, res: String) -> bool:
	return res == "food" if id == "food_storage" else id == "storage" and STORED.has(res) and res != "food"


## Display names of the terrain tags (for "Needs meadow or swamp").
const NEED_NAMES := {
	"meadow": "meadow", "swamp": "swamp", "forest": "forest", "shore": "a water's edge",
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
## many building slots a cell really has (WorldVillage._slot_set).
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
	return DEFS[id].name if DEFS.has(id) else id
