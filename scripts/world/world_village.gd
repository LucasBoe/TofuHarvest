@tool
class_name WorldVillage
extends Node3D
## The starting settlement (Buildings.START): the central fire cell with the
## clan hall, three more settlement cells around it (huts, the gatherers hut,
## the digpit), a farm with field cells, a woodcamp in the woods and a shore
## cell at the water (fishers hut, reedcamp).
##
## Two phases:
##   plan(gen)  - picks the cells, sets their gameplay type, buildings and the
##                terrain they show. Runs before the
##                vegetation is baked, so the painting follows the plan.
##   build(gen) - places the building models (+ clutter) inside their cells.

## Buildings turn their front (+Z, the entrance side) toward the default
## camera, which looks from +Z (yaw 0, CameraController default).
const FRONT_YAW := 0.0
## Model scale relative to cell_size / 6 (models are ~1 unit per tile).
const SCALE := 1.1

var gen: WorldGenerator
## Cells without trees / rocks (settlement + farm + fields): id -> true.
var cells: Dictionary = {}
## Planned cells in START order (then the field cells).
var plan_ids := PackedInt32Array()
var field_ids := PackedInt32Array()
var center := Vector2.ZERO
## The central cell with the fire, and where in it the fire burns.
var hearth_cell: int = -1
var fire_pos := Vector2.ZERO
## Open ground next to the fire (opposite the hall) for the player to start on.
var spawn_pos := Vector2.ZERO
## Spots props must keep clear of (woodcamp in the forest): [[Vector2, r]].
var clear_spots: Array = []
## Walkable spots for villagers (settlement + farm cells): ids.
var settlement_cells := PackedInt32Array()
## Every placed building as its own selectable object.
var buildings: Array[WorldBuilding] = []
## Round holes cut into the terrain (dig pits): x, z, radius in world units.
var holes := PackedVector3Array()
## Footprints of the placed deco items (grass and paths keep clear of them).
var deco_footprints: Array[PackedVector2Array] = []
## What deco must not overlap: building footprints without the spacing
## margin buildings keep among themselves, the fire, benches, other deco.
var _solid: Array[PackedVector2Array] = []
var _last_node: MeshInstance3D


# ---------------------------------------------------------------------------
# Plan
# ---------------------------------------------------------------------------

func plan(p_gen: WorldGenerator) -> void:
	gen = p_gen
	cells.clear()
	plan_ids = PackedInt32Array()
	field_ids = PackedInt32Array()
	settlement_cells = PackedInt32Array()
	hearth_cell = -1
	for c in gen.cells:
		c.cell_type = Buildings.CellType.NONE
		c.buildings.clear()
	var taken := {}

	# 1: a dry hearth close to the map center, with room for the settlement.
	var wetland_start := gen.settings.swamp_amount > 0.0
	var hearth := -1
	var best := INF
	for c in gen.cells:
		var score := c.centroid.length()
		if score >= best or not _suitable(c, false):
			continue
		if wetland_start:
			var room := 0
			for nb in c.neighbors:
				if _suitable(gen.cells[nb], true):
					room += 1
			score += maxi(0, 3 - room) * gen.settings.cell_size * 2.0
		elif c.terrain != WorldCell.Terrain.MEADOW and c.terrain != WorldCell.Terrain.FLOWERS:
			continue
		if score < best:
			best = score
			hearth = c.id
	if hearth < 0:
		return
	if wetland_start:
		gen.shape_starting_wetland(gen.cells[hearth])
	taken[hearth] = true
	var ids: Array[int] = [hearth]
	var roles: Array[int] = [0] # START entry per picked cell
	# 2-4: settlement cells around the fire (closest first, flat ones preferred).
	for nb in _by_distance(gen.cells[hearth].neighbors, gen.cells[hearth].centroid):
		if ids.size() >= 4:
			break
		if _suitable(gen.cells[nb], true):
			roles.append(ids.size())
			ids.append(nb)
			taken[nb] = true
	# 5: farm - next to the settlement, with room for fields around it.
	var farm := _pick_adjacent(ids, taken, func(c: WorldCell) -> float:
		if not _suitable(c, true):
			return -1.0
		return float(_free_neighbors(c, taken)))
	if farm >= 0:
		taken[farm] = true
		ids.append(farm)
		roles.append(4)
	# 6: woodland - forest next to the settlement if possible.
	var wood := _pick_adjacent(ids, taken, func(c: WorldCell) -> float:
		if not c.playable or c.terrain == WorldCell.Terrain.LAKE:
			return -1.0
		return 10.0 if c.terrain == WorldCell.Terrain.FOREST else 1.0)
	if wood >= 0:
		taken[wood] = true
		ids.append(wood)
		roles.append(5)
	# 7: shore - a cell at the water next to the village (fishers, reeds),
	# with dry ground for the buildings; else any free cell beside it.
	var shore := _pick_adjacent(ids, taken, func(c: WorldCell) -> float:
		if not c.playable or c.terrain == WorldCell.Terrain.LAKE:
			return -1.0
		var wet := _wet_share(c)
		if wet > 0.55:
			return -1.0
		if wet < 0.03:
			return 0.5 if _suitable(c, true) else -1.0
		# Keep both shore buildings near water with room for their footprints.
		return 5.0 - wet)
	if shore >= 0:
		taken[shore] = true
		ids.append(shore)
		roles.append(6)

	for i in ids.size():
		var c := gen.cells[ids[i]]
		var def: Dictionary = Buildings.START[roles[i]]
		c.cell_type = def.type
		for b: String in def.buildings:
			c.buildings.append(b)
		plan_ids.append(c.id)
		if def.type == Buildings.CellType.WOODLAND:
			c.terrain = WorldCell.Terrain.FOREST
		else:
			var hearth_swamp := wetland_start and c.id == hearth
			var shore_swamp: bool = def.type == Buildings.CellType.SHORE and c.terrain == WorldCell.Terrain.SWAMP
			if not (hearth_swamp or shore_swamp):
				c.terrain = WorldCell.Terrain.MEADOW
			cells[c.id] = true
			settlement_cells.append(c.id)
	hearth_cell = hearth
	center = gen.cells[hearth].centroid
	fire_pos = center

	# Fields around the farm.
	if farm >= 0:
		for nb in _by_distance(gen.cells[farm].neighbors, gen.cells[farm].centroid):
			if field_ids.size() >= Buildings.START_FIELDS:
				break
			var c := gen.cells[nb]
			if taken.has(nb) or not c.playable or c.has_river or c.terrain == WorldCell.Terrain.LAKE:
				continue
			taken[nb] = true
			c.cell_type = Buildings.CellType.FIELDS
			c.terrain = WorldCell.Terrain.FIELD
			field_ids.append(nb)
			cells[nb] = true
	if wetland_start:
		_add_meadow_clearings(taken)
	# Repaint borders between the (changed) cell types.
	# Trampled paths from the fire cell to every other village cell (before
	# the vegetation bake, so the ground and grass follow them).
	gen.trodden = PackedVector2Array()
	gen.trodden_yards.clear()
	if hearth_cell >= 0:
		var hc := gen.cells[hearth_cell].centroid
		# Bare, trampled yards: the fire cell the most, the others less.
		for id in plan_ids:
			var cc := gen.cells[id].centroid
			var r := gen.settings.cell_size * (0.52 if id == hearth_cell else 0.3)
			gen.trodden_yards.append(Vector3(cc.x, cc.y, r))
		for id in plan_ids:
			if id != hearth_cell:
				gen.trodden.append(hc)
				gen.trodden.append(gen.cells[id].centroid)
		for id in field_ids:
			var farm_c := gen.cells[farm].centroid if farm >= 0 else hc
			gen.trodden.append(farm_c)
			gen.trodden.append(gen.cells[id].centroid.lerp(farm_c, 0.35))
	gen._build_type_borders()


func _suitable(c: WorldCell, relaxed: bool) -> bool:
	if not c.playable or c.has_river or c.terrain == WorldCell.Terrain.LAKE:
		return false
	var lo := INF
	var hi := -INF
	for p in c.outline:
		var h := gen.surface_at(p.lerp(c.centroid, 0.3))
		lo = minf(lo, h)
		hi = maxf(hi, h)
	return lo > gen.settings.water_level + 0.3 and hi - lo < gen.settings.cell_size * (0.25 if relaxed else 0.18)


func _add_meadow_clearings(taken: Dictionary) -> void:
	var origins: Array[int] = []
	for id in settlement_cells:
		origins.append(id)
	var clearings: Array[int] = []
	for i in 3:
		var meadow := _pick_adjacent(origins, taken, func(c: WorldCell) -> float:
			if not _suitable(c, false):
				return -1.0
			var score := 0.5 if c.terrain == WorldCell.Terrain.FOREST else 1.0
			for nb in c.neighbors:
				if clearings.has(nb):
					return score - 0.25
			return score)
		if meadow < 0:
			break
		taken[meadow] = true
		clearings.append(meadow)
		gen.cells[meadow].terrain = WorldCell.Terrain.MEADOW


## Water at p: a lake (below the water level) or a river over the ground.
func _wet(p: Vector2) -> bool:
	var g := gen.surface_at(p)
	return g < gen.settings.water_level + 0.08 or gen.water_at(p) > g - 0.05


## Share of a cell's area that is water (sampled between center and outline).
func _wet_share(c: WorldCell) -> float:
	var n := 0
	var wet := 0
	for p in c.outline:
		for k: float in [0.25, 0.55, 0.85]:
			n += 1
			if _wet(c.centroid.lerp(p, k)):
				wet += 1
	return float(wet) / maxf(n, 1)


## Direction from a cell's center toward its water (ZERO if dry).
func _wet_dir(c: WorldCell) -> Vector2:
	var sum := Vector2.ZERO
	for p in c.outline:
		for k: float in [0.4, 0.7, 1.0]:
			var q := c.centroid.lerp(p, k)
			if _wet(q):
				sum += (q - c.centroid).normalized()
	return sum.normalized() if sum.length() > 0.01 else Vector2.ZERO


func _by_distance(ids: PackedInt32Array, from: Vector2) -> Array:
	var arr := Array(ids)
	arr.sort_custom(func(a: int, b: int) -> bool:
		return gen.cells[a].centroid.distance_to(from) < gen.cells[b].centroid.distance_to(from))
	return arr


func _free_neighbors(c: WorldCell, taken: Dictionary) -> int:
	var n := 0
	for nb in c.neighbors:
		var o := gen.cells[nb]
		if not taken.has(nb) and o.playable and not o.has_river and o.terrain != WorldCell.Terrain.LAKE:
			n += 1
	return n


## Best-scoring free cell adjacent to any of `ids` (score < 0 = unusable).
func _pick_adjacent(ids: Array[int], taken: Dictionary, score: Callable) -> int:
	var best := -1
	var best_s := -1.0
	for id in ids:
		for nb in gen.cells[id].neighbors:
			if taken.has(nb):
				continue
			var s: float = score.call(gen.cells[nb])
			# Prefer cells close to the fire on ties.
			s -= gen.cells[nb].centroid.distance_to(gen.cells[ids[0]].centroid) * 0.001
			if s > best_s:
				best_s = s
				best = nb
	return best if best_s >= 0.0 else -1


# ---------------------------------------------------------------------------
# Build
# ---------------------------------------------------------------------------

func build(p_gen: WorldGenerator) -> void:
	gen = p_gen
	for c in get_children():
		c.queue_free()
	clear_spots.clear()
	buildings.clear()
	holes.clear()
	deco_footprints.clear()
	_solid.clear()
	if hearth_cell < 0:
		return
	var s := gen.settings
	var rng := RandomNumberGenerator.new()
	rng.seed = s.world_seed + 4242
	var sc := s.cell_size / 6.0 * SCALE
	fire_pos = Vector2.INF
	var placed: Array = [] # [Vector2 pos, float radius]
	for id in plan_ids:
		var c := gen.cells[id]
		var area := WorldOverlay._inset(c.outline, s.cell_size * 0.03)
		var base := (center - c.centroid).angle()
		var n := c.buildings.size()
		# At the shore the slots start toward the water, and buildings go as
		# close to it as the dry ground allows.
		var shore := c.cell_type == Buildings.CellType.SHORE
		if shore:
			var wd := _wet_dir(c)
			if wd != Vector2.ZERO:
				base = wd.angle()
		# Slots are spread evenly around the cell center; the first one points
		# toward the fire (or away from it, for the fire cell itself).
		# Biggest first, so they get the roomiest slot.
		var order := c.buildings.duplicate()
		order.sort_custom(func(x: String, y: String) -> bool:
			var fx: Vector2 = _footprint(Buildings.DEFS[x].mesh) * _style_scale(x)
			var fy: Vector2 = _footprint(Buildings.DEFS[y].mesh) * _style_scale(y)
			return fx.x * fx.y > fy.x * fy.y)
		var decorate: Array = [] # [building id, position] - props after all buildings
		for bi in n:
			var b: String = order[bi]
			var def: Dictionary = Buildings.DEFS[b]
			var slot_angle := base + TAU * bi / maxf(n, 1)
			var single := n == 1 and id != hearth_cell
			var mesh_path: String = def.mesh
			if def.has("variants"):
				mesh_path += "/%d" % rng.randi_range(0, int(def.variants) - 1)
			# Crowded cell: retry a little smaller before giving up.
			# Front to the camera matters more than size: try front-facing at
			# full and reduced size before allowing a sideways turn.
			var p: Variant = null
			# Three-quarter view: turned left or right (the hall one fixed way).
			var st: Resource = BuildingGen.style(b)
			var turn: float = (st.yaw if st else 0.0) * (1.0 if b == "clan_hall" or rng.randf() < 0.5 else -1.0)
			var bsc := sc * _style_scale(b)
			if id == hearth_cell and b == "clan_hall":
				p = _place_hall(c, area, mesh_path, bsc, turn, rng, placed)
			else:
				for side: bool in [false, true]:
					for shrink: float in [1.0, 0.9, 0.8]:
						p = _place_building(c, area, mesh_path, bsc * shrink, slot_angle, single, rng, placed, side, turn, shore)
						if p != null:
							break
					if p != null:
						break
			if p == null:
				push_warning("Village: no room for %s in cell %d" % [b, id])
				continue
			var roof := Buildings.roof_material(b)
			if roof and Buildings.ROOF_SURFACE.has(def.mesh):
				_last_node.set_surface_override_material(Buildings.ROOF_SURFACE[def.mesh], roof)
			if b == "digpit":
				_fit_pit(_last_node)
			_solid.append(_shape(mesh_path, p as Vector2, _last_node.basis.get_scale().x, _last_node.rotation.y, 0.0))
			_add_attached(mesh_path, _last_node)
			decorate.append([b, p, mesh_path, _last_node])
			_contact_shadow(_last_node)
			var mesh_box := _last_node.mesh.get_aabb()
			buildings.append(WorldBuilding.new(b, id, _last_node, mesh_box,
				_shape(mesh_path, p as Vector2, _last_node.basis.get_scale().x, _last_node.rotation.y, 0.0)))
			if b == "woodcamp":
				clear_spots.append([p, s.cell_size * 0.3])
		if id == hearth_cell and fire_pos == Vector2.INF:
			# No room for the hall: the fire in the middle of the cell.
			_fire_place(c.centroid, Vector2(0, 1), sc, rng, placed)
		# Signature props next to their building, once every building has room.
		for dec: Array in decorate:
			for prop: String in Buildings.DEFS[dec[0]].get("props", []):
				var pp: Variant = _near(dec[1] as Vector2, area, s.cell_size * 0.16, rng)
				if pp != null and _free(pp as Vector2, 0.25 * sc, placed):
					_place(prop, pp as Vector2, rng.randf() * TAU, sc, placed, 0.25 * sc)
		# Deco from each building's pool where the cell still has room.
		for dec: Array in decorate:
			_place_pool(area, dec[0], dec[2], dec[3], rng, placed)


## Places a building in its slot (direction `slot_angle` from the cell center,
## pushed out as far as needed), front toward the camera, turned by `facing`
## (three-quarter view), on dry ground. `far`: as far out along the slot as
## it fits (shore buildings, right at the water). Returns its position.
func _place_building(c: WorldCell, area: PackedVector2Array, path: String, sc: float,
		slot_angle: float, single: bool, rng: RandomNumberGenerator, placed: Array, allow_side := true,
		facing := 0.0, far := false) -> Variant:
	var cs := gen.settings.cell_size
	for attempt in 48:
		var step := 11 - attempt % 12 if far else attempt % 12
		var dist := 0.0 if single and attempt < 6 and not far else cs * (0.12 + 0.03 * step)
		var a := slot_angle + (attempt / 12) * 0.35 * (1.0 if attempt % 2 == 0 else -1.0)
		var p := c.centroid + Vector2(cos(a), sin(a)) * dist
		# Front toward the camera with a little natural jitter; if it does not
		# fit, turned a bit further, then sideways - never the back side.
		var yaw := FRONT_YAW + facing + rng.randf_range(-0.12, 0.12)
		for turn: float in ([0.0, 0.35, -0.35, PI * 0.5, -PI * 0.5] if allow_side else [0.0, 0.35, -0.35]):
			var rect := _shape(path, p, sc, yaw + turn, 0.35)
			if _inside(area, _shape(path, p, sc, yaw + turn, 0.0)) and _dry(rect) and _free_poly(rect, placed):
				_place(path, p, yaw + turn, sc, placed, -1.0, rect)
				return p
	# Fallback: sweep the whole cell (any direction, any rotation).
	for ring in 8:
		for k in 24:
			var a := TAU * k / 24.0
			var p := c.centroid + Vector2(cos(a), sin(a)) * cs * (0.05 + 0.05 * ring)
			for turn: float in ([0.0, 0.4, -0.4, 0.8, -0.8, PI * 0.5, -PI * 0.5] if allow_side else [0.0, 0.4, -0.4]):
				var yaw := FRONT_YAW + facing + turn
				var rect := _shape(path, p, sc, yaw, 0.2)
				if _inside(area, _shape(path, p, sc, yaw, 0.0)) and _dry(rect) and _free_poly(rect, placed):
					_place(path, p, yaw, sc, placed, -1.0, rect)
					return p
	return null


## The clan hall in the fire cell: roughly in the middle of the cell, its L
## around the yard (mesh meta "yard") where the fire burns, the yard open to
## the camera. Places the fire and its benches too. Returns the hall's
## position, null if it does not fit.
func _place_hall(c: WorldCell, area: PackedVector2Array, path: String, sc: float, facing: float,
		rng: RandomNumberGenerator, placed: Array) -> Variant:
	var cs := gen.settings.cell_size
	var yard: Vector2 = WorldProps.model_mesh(path).get_meta("yard", Vector2.ZERO)
	for shrink: float in [1.0, 0.94, 0.88]:
		for ring in 6:
			for k in (1 if ring == 0 else 8):
				var off := Vector2.from_angle(TAU * k / 8.0) * cs * 0.05 * ring
				var p := c.centroid + Vector2(0, -cs * 0.03) + off
				for turn: float in [0.0, 0.12, -0.12]:
					var yaw := FRONT_YAW + facing + turn
					var shape := _shape(path, p, sc * shrink, yaw, 0.0)
					var fire := p + _turned(yard, yaw) * sc * shrink
					if _inside(area, shape) and _dry(shape) and Geometry2D.is_point_in_polygon(fire, area) \
							and _free_poly(shape, placed):
						_place(path, p, yaw, sc * shrink, placed, -1.0, _shape(path, p, sc * shrink, yaw, 0.3))
						var hall := _last_node
						_fire_place(fire, _turned(Vector2(0, 1), yaw), sc, rng, placed)
						_last_node = hall # the benches are placed after it
						return p
	return null


## The central fire at p and log benches around it on its open side (`open`:
## the direction the yard opens to), the player starting in front of it.
func _fire_place(p: Vector2, open: Vector2, sc: float, rng: RandomNumberGenerator, placed: Array) -> void:
	var cs := gen.settings.cell_size
	fire_pos = p
	spawn_pos = p + open * cs * 0.3
	var benches: Array[PackedVector2Array] = []
	for k in 3:
		var dir := open.rotated((k - 1) * 0.95 - 0.35 + rng.randf_range(-0.12, 0.12))
		var bp := p + dir * cs * 0.19
		var look := p - bp
		var foot := _circle(bp, 0.3 * sc)
		if bp.distance_to(spawn_pos) > cs * 0.1 and _free_poly(foot, placed):
			benches.append(foot)
			_place("gen://bench", bp, atan2(look.x, look.y) + PI * 0.5, sc, [], 0.3 * sc)
	placed.append(_circle(p, cs * 0.14))
	placed.append_array(benches)
	_solid.append(_circle(p, cs * 0.12))
	_solid.append(_circle(spawn_pos, cs * 0.06))
	_solid.append_array(benches)


## A building type's size from its style (1 without one).
static func _style_scale(id: String) -> float:
	var st: Resource = BuildingGen.style(id)
	return float(st.scale) if st else 1.0


static func _turned(q: Vector2, yaw: float) -> Vector2:
	return Vector2(q.x * cos(yaw) + q.y * sin(yaw), -q.x * sin(yaw) + q.y * cos(yaw))


## No water under a footprint (its corners, edge middles and center).
func _dry(poly: PackedVector2Array) -> bool:
	var mid := Vector2.ZERO
	for q in poly:
		mid += q
	mid /= maxf(poly.size(), 1)
	if _wet(mid):
		return false
	for i in poly.size():
		if _wet(poly[i].lerp(mid, 0.15)) or _wet((poly[i] + poly[(i + 1) % poly.size()]) * 0.5):
			return false
	return true


## Footprint outline of a building placed at p: its rotated rectangle, or the
## mesh's own outline (meta "footprint_poly", e.g. the clan hall's L), grown
## by `margin`.
func _shape(path: String, p: Vector2, sc: float, yaw: float, margin: float) -> PackedVector2Array:
	var mesh := WorldProps.model_mesh(path)
	var outline: PackedVector2Array = mesh.get_meta("footprint_poly", PackedVector2Array()) if mesh else PackedVector2Array()
	if outline.is_empty():
		return _rect(p, _footprint(path) * sc, yaw, margin)
	var out := PackedVector2Array()
	for q in outline:
		out.append(p + _turned(q, yaw) * sc)
	if margin > 0.0:
		var grown := Geometry2D.offset_polygon(out, margin)
		if not grown.is_empty():
			return grown[0]
	return out


static func _inside(area: PackedVector2Array, poly: PackedVector2Array) -> bool:
	for q in poly:
		if not Geometry2D.is_point_in_polygon(q, area):
			return false
	return true


## The digpit is a real hole: its walls follow the ground around the rim, and
## the terrain is cut away above it (`holes`, passed to the terrain shader).
func _fit_pit(node: MeshInstance3D) -> void:
	var t := node.transform
	var sc := t.basis.get_scale().x
	var st: Resource = BuildingGen.style("digpit")
	var n: int = st.sides
	var r: float = st.radius
	var rim := PackedFloat32Array()
	for i in n:
		var a := TAU * i / n
		var w := t * (Vector3(cos(a), 0, sin(a)) * r)
		rim.append((gen.surface_at(Vector2(w.x, w.z)) - t.origin.y) / sc)
	node.mesh = BuildingGen.pit_mesh(rim)
	holes.append(Vector3(t.origin.x, t.origin.z, r * sc - 0.03))


## Holes for the terrain shader's fixed array (unused ones zero).
func terrain_holes() -> PackedVector3Array:
	var out := holes.duplicate()
	out.resize(4)
	return out


## The parts fixed to a building (BuildingGen.attached: awnings, pools,
## winches ...) as their own node with it, not part of the building itself
## (no selection outline).
func _add_attached(path: String, node: MeshInstance3D) -> void:
	if not path.begins_with("gen://"):
		return
	var am := BuildingGen.attached(path.trim_prefix("gen://"))
	if am == null:
		return
	var mi := MeshInstance3D.new()
	mi.name = String(node.name) + "_attached"
	mi.mesh = _drape(am, node.transform)
	mi.transform = node.transform
	add_child(mi)


## Free-standing deco from a building's pool (its style's deco entries: item
## and chance), in order, around it wherever the cell still has room: inside
## the cell, on dry ground, clear of everything placed and of the way to its
## door. Mostly in front and to the sides, where the camera sees it.
func _place_pool(area: PackedVector2Array, id: String, path: String, node: MeshInstance3D,
		rng: RandomNumberGenerator, placed: Array) -> void:
	var sc := node.basis.get_scale().x
	var yaw := node.rotation.y
	var at := Vector2(node.position.x, node.position.z)
	var fp := _footprint(path)
	var reach := fp.length() * 0.5
	var st: Resource = BuildingGen.style(id)
	if st == null:
		return
	for entry: Resource in st.deco:
		if entry == null or rng.randf() > float(entry.chance):
			continue
		var key: String = entry.item
		var mesh := BuildingGen.item(key)
		var size: Vector2 = mesh.get_meta("footprint", Vector2(0.3, 0.3))
		for attempt in 64:
			# Close by first, then further out.
			var phi := rng.randf_range(-2.0, 2.0) if attempt % 4 != 3 else rng.randf_range(-PI, PI)
			var spread := 1.1 + 0.6 * float(attempt) / 64.0
			var local := Vector2(sin(phi), cos(phi)) * (reach * rng.randf_range(0.55, spread) + size.length() * 0.5 + 0.08)
			if absf(local.x) < 0.35 + size.x * 0.5 and local.y > 0.0 and local.y < fp.y * 0.5 + 1.0:
				continue # the way to the door
			var p := at + _turned(local, yaw) * sc
			var iyaw := yaw + rng.randf_range(-0.6, 0.6)
			var rect := _rect(p, size * sc, iyaw, 0.0)
			if not (_inside(area, rect) and _dry(rect) and _free_poly(_rect(p, size * sc, iyaw, 0.08), _solid)):
				continue
			_place_item(key, mesh, p, iyaw, sc)
			placed.append(rect)
			_solid.append(rect)
			deco_footprints.append(rect)
			break


func _place_item(key: String, mesh: ArrayMesh, p: Vector2, yaw: float, sc: float) -> void:
	var xf := Transform3D(Basis(Vector3.UP, yaw).scaled(Vector3.ONE * sc), Vector3(p.x, gen.surface_at(p) - 0.03, p.y))
	var mi := MeshInstance3D.new()
	mi.name = key
	mi.mesh = _drape(mesh, xf)
	mi.transform = xf
	add_child(mi)


## A copy of a deco mesh laid onto the ground: every vertex lifted by the
## terrain height under it (above the building's base), so gardens, pools
## and piles follow slopes instead of sinking in; poles stay upright.
func _drape(mesh: ArrayMesh, xf: Transform3D) -> ArrayMesh:
	var arr := mesh.surface_get_arrays(0)
	var verts: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
	var sc := xf.basis.get_scale().x
	for i in verts.size():
		var w := xf * verts[i]
		verts[i].y += (gen.surface_at(Vector2(w.x, w.z)) - xf.origin.y - 0.02) / sc
	arr[Mesh.ARRAY_VERTEX] = verts
	var out := ArrayMesh.new()
	out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	out.surface_set_material(0, mesh.surface_get_material(0))
	return out


func _near(p: Vector2, area: PackedVector2Array, r: float, rng: RandomNumberGenerator) -> Variant:
	for _t in 10:
		var q := p + Vector2(rng.randf_range(-1, 1), rng.randf_range(-1, 1)) * r
		if Geometry2D.is_point_in_polygon(q, area):
			return q
	return null


## Soft dark patch on the ground under a building (ambient occlusion where it
## meets the terrain), so it sits in the world instead of floating on it.
func _contact_shadow(node: MeshInstance3D) -> void:
	var f: Vector2 = node.mesh.get_meta("footprint", Vector2(node.mesh.get_aabb().size.x, node.mesh.get_aabb().size.z))
	var mi := MeshInstance3D.new()
	mi.name = "ContactShadow"
	var q := QuadMesh.new()
	q.orientation = PlaneMesh.FACE_Y
	q.size = f * 1.45
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_color = Color(0.05, 0.06, 0.04, 0.42)
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	var g := Gradient.new()
	g.offsets = PackedFloat32Array([0.0, 0.55, 1.0])
	g.colors = PackedColorArray([Color(1, 1, 1, 1), Color(1, 1, 1, 0.7), Color(1, 1, 1, 0)])
	var tex := GradientTexture2D.new()
	tex.gradient = g
	tex.fill = GradientTexture2D.FILL_SQUARE
	tex.fill_from = Vector2(0.5, 0.5)
	tex.fill_to = Vector2(1.0, 0.5)
	tex.width = 32
	tex.height = 32
	m.albedo_texture = tex
	q.material = m
	mi.mesh = q
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.add_child(mi)
	mi.position = Vector3(0, 0.12 / maxf(node.basis.get_scale().x, 0.01), 0)


## Model footprint (x, z) at scale 1.
static func _footprint(path: String) -> Vector2:
	var bb := WorldProps.model_mesh(path).get_aabb()
	var m := WorldProps.model_mesh(path)
	# Procedural buildings know their core (walls without roof overhang and
	# clutter): neighbors' eaves and woodpiles may reach over each other.
	if m.has_meta("footprint"):
		return m.get_meta("footprint")
	return Vector2(bb.size.x, bb.size.z)


## Occupied footprints are polygons (rotated rectangles for buildings,
## octagons for round things). `placed` holds them.
static func _free(p: Vector2, radius: float, placed: Array) -> bool:
	return _free_poly(_circle(p, radius), placed)


static func _free_poly(poly: PackedVector2Array, placed: Array) -> bool:
	for q: PackedVector2Array in placed:
		if not Geometry2D.intersect_polygons(poly, q).is_empty():
			return false
	return true


static func _circle(p: Vector2, r: float) -> PackedVector2Array:
	var out := PackedVector2Array()
	for k in 8:
		out.append(p + Vector2(cos(TAU * k / 8.0), sin(TAU * k / 8.0)) * r)
	return out


## Rotated footprint rectangle (+ margin) of a model placed at p.
static func _rect(p: Vector2, size: Vector2, yaw: float, margin: float) -> PackedVector2Array:
	var ax := Vector2(cos(yaw), -sin(yaw)) * (size.x * 0.5 + margin)
	var az := Vector2(sin(yaw), cos(yaw)) * (size.y * 0.5 + margin)
	return PackedVector2Array([p + ax + az, p + ax - az, p - ax - az, p - ax + az])


static func _random_point(poly: PackedVector2Array, rng: RandomNumberGenerator) -> Variant:
	var lo := poly[0]
	var hi := poly[0]
	for p in poly:
		lo = lo.min(p)
		hi = hi.max(p)
	for _try in 30:
		var p := Vector2(rng.randf_range(lo.x, hi.x), rng.randf_range(lo.y, hi.y))
		if Geometry2D.is_point_in_polygon(p, poly):
			return p
	return null


func _place(path: String, p: Vector2, yaw: float, sc: float, placed: Array, radius := -1.0,
		footprint := PackedVector2Array()) -> void:
	var mesh := WorldProps.model_mesh(path)
	var bb := mesh.get_aabb()
	# Sit on the lowest ground under the footprint so nothing floats.
	var basis := Basis(Vector3.UP, yaw).scaled(Vector3(sc, sc, sc))
	var y := INF
	for cx in [-0.5, 0.5]:
		for cz in [-0.5, 0.5]:
			var off := basis * Vector3(bb.position.x + bb.size.x * (cx + 0.5), 0, bb.position.z + bb.size.z * (cz + 0.5))
			y = minf(y, gen.surface_at(p + Vector2(off.x, off.z)))
	y = minf(y, gen.surface_at(p))
	var mi := MeshInstance3D.new()
	mi.name = path.trim_prefix("gen://").replace("/", "_") if path.begins_with("gen://") else path.get_file().get_basename()
	mi.mesh = mesh
	mi.transform = Transform3D(basis, Vector3(p.x, y - 0.05, p.y))
	add_child(mi)
	_last_node = mi
	if footprint.is_empty():
		footprint = _circle(p, radius) if radius > 0.0 else _rect(p, Vector2(bb.size.x, bb.size.z) * sc, yaw, 0.1)
	placed.append(footprint)
