@tool
class_name Buildings
extends RefCounted
## Gameplay data: cell types with their building slots, and the building
## definitions (name + which imported model represents it).

enum CellType { NONE, SETTLEMENT, AGRICULTURE, WOODLAND, FIELDS }

const TYPE_NAMES := {
	CellType.NONE: "Wilderness",
	CellType.SETTLEMENT: "Settlement",
	CellType.AGRICULTURE: "Agriculture",
	CellType.WOODLAND: "Woodland",
	CellType.FIELDS: "Fields",
}
## Building slots per cell type.
const SLOTS := {
	CellType.NONE: 0, CellType.SETTLEMENT: 3, CellType.AGRICULTURE: 1,
	CellType.WOODLAND: 1, CellType.FIELDS: 0,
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
	# Procedural clan buildings (BuildingGen, "gen://kind/variant"): each type
	# has its own roof, footprint, walls, clutter, silhouette and quality.
	# `variants`: random variations picked per placement.
	# (The PixelPoly3D clan house is still in meshes/buildings/clan_house/:
	# mesh "res://meshes/buildings/clan_house/clan_house.obj", scale 0.13.)
	"lords_hall": {"name": "Lord's Hall", "mesh": "gen://hall", "scale": 0.95, "roof": [], "props": []},
	"cottage": {"name": "Cottage", "mesh": "gen://cottage", "variants": 4, "scale": 1.0, "roof": [], "props": []},
	"well": {"name": "Well", "mesh": "gen://well", "scale": 1.0, "roof": [], "props": []},
	"storehouse": {"name": "Granary", "mesh": "gen://granary", "variants": 2, "scale": 1.0, "roof": [], "props": []},
	"carpenter": {"name": "Carpenter's Workshop", "mesh": "gen://carpenter", "scale": 1.0, "roof": [], "props": []},
	"farmhouse": {"name": "Farmhouse", "mesh": "gen://farmhouse", "variants": 2, "scale": 1.0,
		"roof": [], "props": [PROP["hay"]]},
	"woodcutter": {"name": "Woodcutter's Hut", "mesh": "gen://woodcutter", "scale": 1.0, "roof": [], "props": []},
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


## The starting settlement (cell 1 is the central fire cell).
const START := [
	{"type": CellType.SETTLEMENT, "buildings": ["lords_hall"]},
	{"type": CellType.SETTLEMENT, "buildings": ["cottage", "cottage", "well"]},
	{"type": CellType.SETTLEMENT, "buildings": ["cottage", "storehouse", "carpenter"]},
	{"type": CellType.SETTLEMENT, "buildings": ["cottage", "cottage"]},
	{"type": CellType.AGRICULTURE, "buildings": ["farmhouse"]},
	{"type": CellType.WOODLAND, "buildings": ["woodcutter"]},
]
## Extra field cells around the farm.
const START_FIELDS := 3


static func type_name(t: int) -> String:
	return TYPE_NAMES.get(t, "?")


static func slots(t: int) -> int:
	return SLOTS.get(t, 0)


static func building_name(id: String) -> String:
	return DEFS[id].name if DEFS.has(id) else id
