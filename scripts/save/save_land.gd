extends RefCounted
## The ground of a saved game: cells, roads, buildings, fields, trees and what
## was cleared, the wear of feet, the fog. Written by take(); put back in two
## steps while Land makes the same map again (Land.regenerate): plan() once the
## village's own buildings stand, before anything is grown or laid round them,
## and settle() at the end.

const VILLAGE := ["cells", "field_ids", "clear_spots", "open_spots", "settlement_cells",
	"field_slots", "farm_fields", "field_farm", "field_work", "field_drained", "field_was", "fallow", "fences"]
const GENERATOR := ["roads", "burned_bridges", "trodden", "trodden_yards", "field_parts"]
const LAND := ["_fields_seen", "_field_ease", "_scar_ease"]
const CELL := ["terrain", "cell_type", "buildings", "field_grow", "forest_scar", "iron", "kept"]
const WORN := ["_wear", "bytes", "blocks", "_order", "_next", "_days"]

var codec: SaveCodec
var land: Land
## The other places that were his (Village.places, in the order he got them).
var joined: Array = []
var _d := {}
## The numbers of the map's own pieces among the save's buildings.
var _own := {}


func _init(p_codec: SaveCodec, p_land: Land) -> void:
	codec = p_codec
	land = p_land


# --- writing -----------------------------------------------------------------

## (The buildings themselves: buildings(), once everything that may point at
## one is written.)
func take() -> Dictionary:
	var v := land.village()
	for b in v.buildings:
		codec.add_building(b)
	for b in v.hamlet_buildings:
		codec.add_building(b)
	var cells := []
	for c in land.generator.cells:
		cells.append(CELL.map(func(f: String) -> Variant: return codec.encode(c.get(f)).v if f == "buildings" else c.get(f)))
	var out := {
		"standing": v.buildings.size(),
		"cells": cells,
		"village": codec.take(v, VILLAGE),
		"gen": codec.take(land.generator, GENERATOR),
		"land": codec.take(land, LAND),
		"props": land.vegetation().standing(),
		"regrow": land.vegetation().regrowing(),
		"felled": codec.encode(land.timber()._felled),
		"stumps": land.timber()._stumps.duplicate(true),
		"worn": codec.take(land.worn, WORN),
		"seen": land.fog_of_war()._seen_ever,
		"yards": [],
	}
	for y in land.settled._yards:
		out.yards.append([codec.encode(y.b), y.days])
	return out


## The buildings the codec came by, as they stand.
func buildings() -> Array:
	var v := land.village()
	var out := []
	var i := 0
	while i < codec.buildings.size(): # (more may turn up on the way)
		out.append(_building(codec.buildings[i], v))
		i += 1
	return out


func _building(b: PlacedBuilding, v: Village) -> Dictionary:
	var out := {"kind": "gone", "def": b.def_id, "cell": b.cell_id, "town": b.town, "ground": b.footprint}
	var node := b.node as MeshInstance3D if is_instance_valid(b.node) else null
	if is_instance_valid(b.node):
		out.xf = b.node.transform
	if v.hamlet_buildings.has(b):
		out.kind = "hamlet"
		out.nth = v.hamlet_buildings.find(b)
		return out
	if b.def_id != "fire" and node != null and path_of(b) == "":
		out.kind = "own" # (the map's own piece, there again by itself: the old tower)
		return out
	if v.buildings.has(b):
		out.kind = "stands"
	elif b.def_id in [Zones.PALISADE, Zones.STONE_WALL]:
		out.kind = "wall"
		return out
	elif node != null and _in_work(b):
		out.kind = "site"
	else:
		return out
	out.merge({"upgrade": b.upgrade, "own_beds": b.own_beds, "unbreakable": b.unbreakable})
	if node == null:
		return out # (a fire)
	out.path = path_of(b)
	out.deco = []
	for d: Array in node.get_meta("deco", []):
		if is_instance_valid(d[0]) and (d[0] as Node).has_meta("item"):
			out.deco.append([(d[0] as Node).get_meta("item"), (d[0] as Node3D).transform, d[1]])
	if node.has_meta("slip_water"):
		out.slip = node.get_meta("slip_water")
	return out


func _in_work(b: PlacedBuilding) -> bool:
	return land.settlements.any(func(t: Settlement) -> bool:
		return t.construction != null and t.construction.sites().has(b))


## The model building `b` is, whole.
func path_of(b: PlacedBuilding) -> String:
	var node := b.node as MeshInstance3D
	var h: Object = land.damage._hurt.get(b)
	var mesh: Mesh = h.whole if h != null and h.stage > 0 else node.mesh
	if mesh != null and mesh.has_meta("gen_key"):
		return "gen://" + String(mesh.get_meta("gen_key"))
	return String(node.get_meta("site_path", node.get_meta("model_path", node.get_meta("placed_path", ""))))


# --- putting back ------------------------------------------------------------

## Cells, buildings and fields as they were, on the map just planned anew.
func plan(d: Dictionary, saved: Array) -> void:
	var gen := land.generator
	var v := land.village()
	codec.cells = gen.cells
	# (Theirs are among his own from here on: Land.join_place later.)
	for k in joined.size():
		Places.join(v, v.places[joined[k]], k + 1)
		v.places[joined[k]].joined = false
	var changed := {}
	for i in mini(gen.cells.size(), (d.cells as Array).size()):
		var c := gen.cells[i]
		var row: Array = d.cells[i]
		if c.terrain != row[0] or c.field_grow != row[3] or c.forest_scar != row[4]:
			changed[i] = c.terrain != row[0]
	_stand(d, saved)
	for i in mini(gen.cells.size(), (d.cells as Array).size()):
		var c := gen.cells[i]
		for k in CELL.size():
			if CELL[k] == "buildings":
				c.buildings.assign(d.cells[i][k])
			else:
				c.set(CELL[k], d.cells[i][k])
	codec.put(gen, d.gen)
	for i: int in changed:
		if changed[i]:
			gen.update_type_borders(i)
	codec.fill(["FencePiece"])
	codec.put(v, d.village)
	for id: int in v.field_drained:
		changed[id] = true
	for i: int in changed:
		var rect := Land.cell_rect(gen, i)
		for nb in gen.cells[i].neighbors:
			rect = rect.merge(Land.cell_rect(gen, nb))
		land.overlay.repaint(rect, true)
		if gen.cells[i].forest_scar > 0.0:
			land.overlay.repaint_scar(Land.cell_rect(gen, i))
	land.overlay.paint_iron()
	land.vegetation().laid = d.props


## The buildings of the save: those the new map has already are kept, the
## others put where they stood, what is gone since goes.
func _stand(d: Dictionary, saved: Array) -> void:
	var v := land.village()
	var here := v.buildings.duplicate()
	codec.buildings.clear()
	for r: Dictionary in saved:
		var b: PlacedBuilding = null
		match String(r.kind):
			"hamlet":
				b = v.hamlet_buildings[r.nth] if int(r.nth) < v.hamlet_buildings.size() else null
			"stands", "site":
				if r.has("path"):
					b = _same(here, r) if r.kind == "stands" else null
					if b != null:
						here.erase(b)
						_match_deco(b, r.deco)
					else:
						b = _put(r)
			"wall":
				var node := Node3D.new()
				node.name = "PalisadeSite"
				land.add_child(node)
				node.transform = r.xf
				b = PlacedBuilding.new(r.def, r.cell, node, AABB(Vector3(-1.0, 0.0, -0.3), Vector3(2.0, 1.8, 0.6)), PackedVector2Array())
		if b == null:
			b = PlacedBuilding.new(r.def, r.cell, null, AABB(), r.ground)
		b.town = r.town
		if r.has("upgrade"):
			b.upgrade = r.upgrade
			b.own_beds = r.own_beds
			b.unbreakable = r.unbreakable
		if r.kind == "own":
			_own[codec.buildings.size()] = true
		codec.buildings.append(b)
	for b: PlacedBuilding in here:
		v.remove_building(b)


func _same(here: Array, r: Dictionary) -> PlacedBuilding:
	for b: PlacedBuilding in here:
		if b.def_id == r.def and b.node.position.distance_to((r.xf as Transform3D).origin) < 0.02 \
				and (path_of(b) == r.path or not String(r.path).begins_with("gen://")):
			return b
	return null


## Building `r` put exactly where it stood (Village.add_site, finish_site).
func _put(r: Dictionary) -> PlacedBuilding:
	var v := land.village()
	var xf: Transform3D = r.xf
	var path: String = r.path
	if path == "": # (nothing to make it from: better no such building than none at all)
		push_warning("SaveGame: %s without a model" % r.def)
		path = Buildings.DEFS[r.def].mesh
	v._place(path, Vector2(xf.origin.x, xf.origin.z), xf.basis.get_euler().y, xf.basis.get_scale().x, [], -1.0, r.ground)
	var node := v._last_node
	node.transform = xf
	var mesh: String = Buildings.DEFS[r.def].mesh
	var roof := Buildings.roof_material(r.def)
	if roof and Buildings.ROOF_SURFACE.has(mesh):
		node.set_surface_override_material(Buildings.ROOF_SURFACE[mesh], roof)
	node.set_meta("site_path", path)
	if r.has("slip"):
		node.set_meta("slip_water", r.slip)
	var b := PlacedBuilding.new(r.def, r.cell, node, node.mesh.get_aabb(), r.ground)
	if r.kind == "site":
		v._site_shapes.append(r.ground)
		if r.def == "quarry":
			QuarryDig.raise(node, v, b)
		return b
	if Village.PITS.has(r.def):
		v._fit_pit(node, r.def)
	v._solid.append(r.ground)
	v._add_attached(path, node)
	v._contact_shadow(node)
	v.buildings.append(b)
	for it: Array in r.deco:
		_put_deco(node, it)
	return b


## What lies round a building the map has already, as in the save: a work yard
## laid since, a thing that had to go.
func _match_deco(b: PlacedBuilding, saved: Array) -> void:
	var v := land.village()
	var own: Array = b.node.get_meta("deco", [])
	var keys := own.map(func(it: Array) -> String: return (it[0] as Node).get_meta("item", "") if is_instance_valid(it[0]) else "")
	for it: Array in saved:
		var k := keys.find(it[0])
		if k < 0:
			_put_deco(b.node, it)
		else:
			keys[k] = ""
	own = b.node.get_meta("deco", [])
	for k in range(keys.size() - 1, -1, -1):
		if keys[k] != "":
			(own[k][0] as Node).queue_free()
			v._solid.erase(own[k][1])
			v.deco_footprints.erase(own[k][1])
			own.remove_at(k)
	b.node.set_meta("deco", own)


func _put_deco(node: MeshInstance3D, it: Array) -> void:
	var v := land.village()
	var xf: Transform3D = it[1]
	var mesh := BuildingGen.item(it[0])
	v._place_item(it[0], mesh, Vector2(xf.origin.x, xf.origin.z), xf.basis.get_euler().y, xf.basis.get_scale().x)
	var mi := v.get_child(v.get_child_count() - 1) as MeshInstance3D
	if mesh.has_meta("yard"):
		mi.mesh.set_meta("yard", mesh.get_meta("yard"))
	mi.set_meta("deco_rect", it[2])
	v._solid.append(it[2])
	v.deco_footprints.append(it[2])
	var own: Array = node.get_meta("deco", [])
	own.append([mi, it[2]])
	node.set_meta("deco", own)


## The map is made: what lies felled, what grows again, the wear, the fog.
func settle(d: Dictionary) -> void:
	var v := land.village()
	_d = d
	match_fires()
	codec.put(land, d.land)
	for b in v.buildings:
		if b.footprint.size() > 2 and b.def_id != "fire" and is_instance_valid(b.node):
			land.stone_ground.site_started(b)
			land.stone_ground.building_added(b)
			if b.node.has_meta("slip_water"):
				land._slips.flood(b)
	_lay_felled(d)
	land.vegetation().regrow(d.regrow)
	codec.put(land.worn, d.worn)
	land.worn._dirty = true
	land.settled._yards.clear()
	for y: Array in d.yards:
		var b: PlacedBuilding = codec.decode(y[0])
		if b != null and b.footprint.size() > 2 and v.buildings.has(b):
			land.settled._add(b)
			land.settled._yards[-1].days = y[1]
	var fog := land.fog_of_war()
	if (d.seen as PackedByteArray).size() == fog._seen_ever.size():
		fog._seen_ever = d.seen
		for i in fog._seen_ever.size():
			if fog._seen_ever[i] > 0:
				var at := Vector2i(i % fog._w, i / fog._w)
				fog._box_lo = fog._box_lo.min(at)
				fog._box_hi = fog._box_hi.max(at)
		fog._paint_explored()
		fog.explored_reset.emit()


## What went on while the level was being set up, put right.
func again() -> void:
	# (What the map's own places cleared was in the save already.)
	codec.put(land.village(), _d.village, ["clear_spots"])
	land._props.clear_spots = land.village().clear_spots
	codec.put(land.generator, _d.gen, ["trodden", "trodden_yards"])
	for i in mini(land.generator.cells.size(), (_d.cells as Array).size()):
		land.generator.cells[i].field_grow = _d.cells[i][3]
		land.generator.cells[i].forest_scar = _d.cells[i][4]
	codec.put(land, _d.land, ["_field_ease", "_scar_ease"])
	codec.put(land.worn, _d.worn)
	land.worn._dirty = true
	for r: Array in _d.yards:
		var b: PlacedBuilding = codec.decode(r[0])
		for y: Object in land.settled._yards:
			if y.b == b:
				y.days = r[1]


## The settlements' fires stand now, as the save's own; the register in the
## save's order again. (Once more when the joined places have theirs.)
func match_fires() -> void:
	var v := land.village()
	var order: Array[PlacedBuilding] = []
	var own := v.buildings.filter(func(b: PlacedBuilding) -> bool:
		return b.def_id == "fire" or (is_instance_valid(b.node) and path_of(b) == ""))
	for i in int(_d.standing):
		var b := codec.buildings[i] as PlacedBuilding
		if b.def_id == "fire" or _own.has(i):
			for f: PlacedBuilding in own:
				if f.town == b.town and f.def_id == b.def_id:
					b = f
					codec.buildings[i] = f
		if v.buildings.has(b):
			order.append(b)
	for b in v.buildings:
		if not order.has(b):
			order.append(b)
	v.buildings.assign(order)


func _lay_felled(d: Dictionary) -> void:
	var timber := land.timber()
	codec.fill(["Felled"])
	var felled: Array = codec.decode(d.felled)
	for f: Timber.Felled in felled:
		if f.cut:
			continue
		var now := land.vegetation().fell(f.base, f.base - f.dir)
		if now != null:
			f.lying = now.lying
	for it: Array in land._fader._items:
		it[3] = float(it[3]) - 60.0 # (they lay there already)
	timber._felled.assign(felled)
	timber._stumps = d.stumps
	timber._refill()
