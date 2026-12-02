@tool
class_name WorldVillage
extends Node3D
## The starting settlement (Buildings.START): the central fire cell with the
## Lord's Hall, three more settlement cells around it, a farm with field cells
## and a woodcutter in the woods.
##
## Two phases:
##   plan(gen)  - picks the cells, sets their gameplay type, buildings and the
##                terrain they show. Runs before the
##                vegetation is baked, so the painting follows the plan.
##   build(gen) - places the building models (+ clutter) inside their cells.

const FENCE := "res://meshes/buildings/1x2_fence.glb"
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
## Spots props must keep clear of (woodcutter in the forest): [[Vector2, r]].
var clear_spots: Array = []
## Walkable spots for villagers (settlement + farm cells): ids.
var settlement_cells := PackedInt32Array()
## Every placed building as its own selectable object.
var buildings: Array[WorldBuilding] = []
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
	# 2-4: settlement cells around the fire (closest first, flat ones preferred).
	for nb in _by_distance(gen.cells[hearth].neighbors, gen.cells[hearth].centroid):
		if ids.size() >= 4:
			break
		if _suitable(gen.cells[nb], true):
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
	# 6: woodland - forest next to the settlement if possible.
	var wood := _pick_adjacent(ids, taken, func(c: WorldCell) -> float:
		if not c.playable or c.terrain == WorldCell.Terrain.LAKE:
			return -1.0
		return 10.0 if c.terrain == WorldCell.Terrain.FOREST else 1.0)
	if wood >= 0:
		taken[wood] = true
		ids.append(wood)

	for i in ids.size():
		if i >= Buildings.START.size():
			break
		var c := gen.cells[ids[i]]
		var def: Dictionary = Buildings.START[i]
		c.cell_type = def.type
		for b: String in def.buildings:
			c.buildings.append(b)
		plan_ids.append(c.id)
		if def.type == Buildings.CellType.WOODLAND:
			c.terrain = WorldCell.Terrain.FOREST
		else:
			if c.id != hearth or not wetland_start:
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
			var farm_c := gen.cells[plan_ids[4]].centroid if plan_ids.size() > 4 else hc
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
	if hearth_cell < 0:
		return
	var s := gen.settings
	var rng := RandomNumberGenerator.new()
	rng.seed = s.world_seed + 4242
	var sc := s.cell_size / 6.0 * SCALE
	var placed: Array = [] # [Vector2 pos, float radius]
	for id in plan_ids:
		var c := gen.cells[id]
		var area := WorldOverlay._inset(c.outline, s.cell_size * 0.03)
		var base := (center - c.centroid).angle()
		if id == hearth_cell:
			# The hall stands at the back of the cell (-Z), the fire in front of
			# its entrance, both seen from the default camera.
			base = -PI * 0.5 + rng.randf_range(-0.3, 0.3)
			fire_pos = c.centroid - Vector2(cos(base), sin(base)) * s.cell_size * 0.2
			placed.append(_circle(fire_pos, s.cell_size * 0.14))
			spawn_pos = fire_pos - Vector2(cos(base), sin(base)) * s.cell_size * 0.32
			# Log benches around the fire, facing it.
			for k in 3:
				var a := base + PI * 0.5 + (k - 1) * 0.9 + rng.randf_range(-0.15, 0.15)
				var bp := fire_pos + Vector2(cos(a), sin(a)) * s.cell_size * 0.19
				if bp.distance_to(spawn_pos) > s.cell_size * 0.12:
					var look := fire_pos - bp
					_place("gen://bench", bp, atan2(look.x, look.y) + PI * 0.5, sc, placed, 0.3 * sc)
		var n := c.buildings.size()
		# Slots are spread evenly around the cell center; the first one points
		# toward the fire (or away from it, for the fire cell itself).
		# Biggest first, so they get the roomiest slot.
		var order := c.buildings.duplicate()
		order.sort_custom(func(x: String, y: String) -> bool:
			var fx: Vector2 = _footprint(Buildings.DEFS[x].mesh) * float(Buildings.DEFS[x].scale)
			var fy: Vector2 = _footprint(Buildings.DEFS[y].mesh) * float(Buildings.DEFS[y].scale)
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
			for side: bool in [false, true]:
				for shrink: float in [1.0, 0.9, 0.8]:
					p = _place_building(c, area, mesh_path, sc * def.scale * shrink, slot_angle, single, rng, placed, side)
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
			decorate.append([b, p])
			_contact_shadow(_last_node)
			var mesh_box := _last_node.mesh.get_aabb()
			buildings.append(WorldBuilding.new(b, id, _last_node, mesh_box,
				_rect(p as Vector2, _footprint(mesh_path) * _last_node.basis.get_scale().x, _last_node.rotation.y, 0.0)))
			if b == "farmhouse":
				_fence_around(p as Vector2, area, sc, rng, placed)
			elif b == "woodcutter":
				clear_spots.append([p, s.cell_size * 0.3])
		# Signature props next to their building, once every building has room.
		for dec: Array in decorate:
			for prop: String in Buildings.DEFS[dec[0]].get("props", []):
				var pp: Variant = _near(dec[1] as Vector2, area, s.cell_size * 0.16, rng)
				if pp != null and _free(pp as Vector2, 0.25 * sc, placed):
					_place(prop, pp as Vector2, rng.randf() * TAU, sc, placed, 0.25 * sc)
		if c.cell_type == Buildings.CellType.SETTLEMENT:
			# Light generic clutter only (barrels), so it doesn't blur the
			# per-type prop signatures.
			for _k in rng.randi_range(0, 2):
				var pv: Variant = _random_point(area, rng)
				if pv != null and _free(pv as Vector2, 0.35 * sc, placed):
					_place(Buildings.PROP["barrel"], pv as Vector2, rng.randf() * TAU, sc, placed, 0.35 * sc)


## Places a building in its slot (direction `slot_angle` from the cell center,
## pushed out as far as needed), facing the fire. Returns its position.
func _place_building(c: WorldCell, area: PackedVector2Array, path: String, sc: float,
		slot_angle: float, single: bool, rng: RandomNumberGenerator, placed: Array, allow_side := true) -> Variant:
	var size := _footprint(path) * sc
	# Collision radius from the short side: buildings may sit closer than their
	# diagonals suggest.
	var radius := minf(size.x, size.y) * 0.55
	var cs := gen.settings.cell_size
	for attempt in 48:
		var dist := 0.0 if single and attempt < 6 else cs * (0.12 + 0.03 * (attempt % 12))
		var a := slot_angle + (attempt / 12) * 0.35 * (1.0 if attempt % 2 == 0 else -1.0)
		var p := c.centroid + Vector2(cos(a), sin(a)) * dist
		# Front toward the camera with a little natural jitter; if it does not
		# fit, turned a bit further, then sideways - never the back side.
		var yaw := FRONT_YAW + rng.randf_range(-0.2, 0.2)
		for turn: float in ([0.0, 0.35, -0.35, PI * 0.5, -PI * 0.5] if allow_side else [0.0, 0.35, -0.35]):
			var rect := _rect(p, size, yaw + turn, 0.35)
			if _fits(area, p, size, yaw + turn) and _free_poly(rect, placed):
				_place(path, p, yaw + turn, sc, placed, -1.0, rect)
				return p
	# Fallback: sweep the whole cell (any direction, any rotation).
	for ring in 8:
		for k in 24:
			var a := TAU * k / 24.0
			var p := c.centroid + Vector2(cos(a), sin(a)) * cs * (0.05 + 0.05 * ring)
			for turn: float in ([0.0, 0.4, -0.4, 0.8, -0.8, PI * 0.5, -PI * 0.5] if allow_side else [0.0, 0.4, -0.4]):
				var yaw := FRONT_YAW + turn
				var rect := _rect(p, size, yaw, 0.2)
				if _fits(area, p, size, yaw) and _free_poly(rect, placed):
					_place(path, p, yaw, sc, placed, -1.0, rect)
					return p
	return null


func _fence_around(p: Vector2, area: PackedVector2Array, sc: float, rng: RandomNumberGenerator, placed: Array) -> void:
	for k in 4:
		var a := TAU * k / 4.0 + rng.randf_range(-0.2, 0.2)
		var q := p + Vector2(cos(a), sin(a)) * 3.2 * sc / 2.6
		if Geometry2D.is_point_in_polygon(q, area):
			_place(FENCE, q, a + PI * 0.5, sc, placed, 0.1)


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


## All four footprint corners inside the (inset) cell outline.
static func _fits(area: PackedVector2Array, p: Vector2, size: Vector2, yaw: float) -> bool:
	var ax := Vector2(cos(yaw), -sin(yaw)) * size.x * 0.5
	var az := Vector2(sin(yaw), cos(yaw)) * size.y * 0.5
	for corner in [p + ax + az, p + ax - az, p - ax + az, p - ax - az]:
		if not Geometry2D.is_point_in_polygon(corner, area):
			return false
	return true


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
	mi.name = path.get_file().get_basename()
	mi.mesh = mesh
	mi.transform = Transform3D(basis, Vector3(p.x, y - 0.05, p.y))
	add_child(mi)
	_last_node = mi
	if footprint.is_empty():
		footprint = _circle(p, radius) if radius > 0.0 else _rect(p, Vector2(bb.size.x, bb.size.z) * sc, yaw, 0.1)
	placed.append(footprint)
