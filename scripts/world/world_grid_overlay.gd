@tool
class_name WorldGridOverlay
extends Node3D
## The cell grid, draped on the terrain:
##   outlines:  each cell's rounded shape as a 3D polyline (resting shape kept
##              away from the border; full shape for hover / selection). They
##              are drawn as depth-tested 1 px GL lines by
##              WorldGridLines, which reads `rest_lines`, `full_lines` and the
##              cursor / hover / selection state from here.
##   fills:     translucent draped meshes for the hovered and selected cell.

const LIFT := 0.07          # above the terrain surface
const SAMPLE := 0.5         # max segment length when draping on the terrain

var gen: WorldGenerator
## Rounded cell shapes (CCW), by cell id: the drawn outline (kept away from
## the border) and the full size used by hover / selection.
var shapes: Dictionary = {}
var full_shapes: Dictionary = {}
## Draped closed polylines (world space) by cell id.
var rest_lines: Dictionary = {}
var full_lines: Dictionary = {}
## Map-space centroid per drawn cell (for the reveal radius).
var centers: Dictionary = {}

var cursor := Vector3(0, 0, 1e6)
var show_all_lines := false
## Placement mode (e.g. the road tool): the grid is needed, so it shows.
var placement := false
var hovered_id := -1
var selected_id := -1
var reveal_radius := 14.0
## Bumped on every build, so line renderers know to rebuild their meshes.
var version := 0

var _hover: MeshInstance3D
var _select: MeshInstance3D


func _ensure() -> void:
	if _hover:
		return
	_hover = _make("Hover", _flat_mat(Color(1.0, 0.94, 0.80, 1)))
	_select = _make("Selection", _flat_mat(Color(0.98, 0.72, 0.30, 1)))
	# Draped fills clash with the grass: hover fill only while the grid is
	# shown, no selection fill (the selection is its outline).
	_hover.visible = grid_shown()
	_select.visible = false


func _make(n: String, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = n
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	return mi


static func _flat_mat(col: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.vertex_color_use_as_albedo = true
	m.albedo_color = col
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	return m


func build(p_gen: WorldGenerator) -> void:
	_ensure()
	gen = p_gen
	var s := gen.settings
	var half := s.grid_line_width * 0.5
	shapes.clear()
	full_shapes.clear()
	rest_lines.clear()
	full_lines.clear()
	centers.clear()
	for c in gen.cells:
		if not c.playable or c.outline.size() < 3:
			continue
		# Shape boundary sits `half` inside the shared border, so the ribbons of
		# two neighbors (each `half` wide to either side) exactly touch.
		var full := rounded_shape(c.outline, half, s.corner_radius)
		if full.size() < 3:
			continue
		full_shapes[c.id] = full
		# Resting outline: pulled in by the gap, so neighbors' lines never touch.
		var shape := rounded_shape(c.outline, half + s.grid_cell_gap, maxf(s.corner_radius - s.grid_cell_gap * 0.5, 0.0))
		if shape.size() < 3:
			shape = full
		shapes[c.id] = shape
		rest_lines[c.id] = _drape(shape)
		full_lines[c.id] = _drape(full)
		centers[c.id] = c.centroid
	_hover.mesh = null
	_select.mesh = null
	hovered_id = -1
	selected_id = -1
	reveal_radius = s.cell_size * 2.4
	version += 1


## Closed polygon -> densified 3D polyline on the ground (first point repeated).
func _drape(poly: PackedVector2Array) -> PackedVector3Array:
	var pts := _Ribbons._densify(poly)
	var out := PackedVector3Array()
	for p in pts:
		out.append(Vector3(p.x, _Ribbons._ground(gen, p) + LIFT, p.y))
	if not out.is_empty():
		out.append(out[0])
	return out


## Inset by `inset`, with corners rounded to radius r (morphological opening
## via Clipper: shrink by inset + r, grow back by r with round joins).
## Radius and inset shrink automatically if a cell is too small for them.
static func rounded_shape(outline: PackedVector2Array, inset: float, r: float) -> PackedVector2Array:
	var shrunk: Array = []
	for _try in 8:
		shrunk = Geometry2D.offset_polygon(outline, -(inset + r), Geometry2D.JOIN_MITER)
		if not shrunk.is_empty():
			break
		r *= 0.5
		inset *= 0.8
	if shrunk.is_empty():
		return PackedVector2Array()
	# Keep the largest piece if the shrink split a thin cell.
	var best: PackedVector2Array = shrunk[0]
	for poly: PackedVector2Array in shrunk:
		if absf(WorldGenerator.polygon_area(poly)) > absf(WorldGenerator.polygon_area(best)):
			best = poly
	if r <= 0.0:
		return _ccw(best)
	var grown := Geometry2D.offset_polygon(best, r, Geometry2D.JOIN_ROUND)
	if grown.is_empty():
		return PackedVector2Array()
	return _ccw(grown[0])


static func _ccw(poly: PackedVector2Array) -> PackedVector2Array:
	if WorldGenerator.polygon_area(poly) < 0.0:
		poly = poly.duplicate()
		poly.reverse()
	return poly


func set_cursor(p: Variant) -> void:
	cursor = p if p != null else Vector3(0, 0, 1e6)


func show_all() -> bool:
	return show_all_lines


## The grid (resting outlines, hover) only shows on demand: G toggles it, and
## placement modes turn it on. Otherwise only the selected cell is outlined.
func grid_shown() -> bool:
	return show_all_lines or placement


func set_placement(on: bool) -> void:
	placement = on
	_ensure()
	_hover.visible = grid_shown()


func set_show_all(on: bool) -> void:
	show_all_lines = on
	_ensure()
	_hover.visible = grid_shown()


func set_hovered(c: WorldCell) -> void:
	_ensure()
	_hover.mesh = _highlight(c, 0.42) if c else null
	hovered_id = c.id if c else -1


func set_selected(c: WorldCell) -> void:
	_ensure()
	_select.mesh = _highlight(c, 0.38) if c else null
	selected_id = c.id if c else -1


## Draped translucent fill of the full cell shape (its outline is a 1 px line).
func _highlight(c: WorldCell, fill_a: float) -> ArrayMesh:
	var shape: PackedVector2Array = full_shapes.get(c.id, PackedVector2Array())
	var st := _Ribbons.new()
	if shape.size() >= 3:
		st.fill(gen, shape, Color(1, 1, 1, fill_a))
	return st.commit()


## Draped translucent fills of several cells' full shapes: [[cell id, Color], ...].
func fill_mesh(items: Array) -> ArrayMesh:
	var st := _Ribbons.new()
	for it: Array in items:
		var shape: PackedVector2Array = full_shapes.get(it[0], PackedVector2Array())
		if shape.size() >= 3:
			st.fill(gen, shape, it[1])
	return st.commit()


static func _first(polys: Array) -> PackedVector2Array:
	return polys[0] if not polys.is_empty() else PackedVector2Array()


## Ribbon / fill builder draped on the terrain surface.
class _Ribbons:
	var v := PackedVector3Array()
	var c := PackedColorArray()
	var uv := PackedVector2Array()
	## Written into UV.x so the line shader can hide the hovered cell's line.
	var cell_id := -1

	## Closed band of half width `half` centered on the polygon boundary.
	func loop(gen: WorldGenerator, poly: PackedVector2Array, half: float, col: Color, extra_lift := 0.0) -> void:
		var pts := _densify(poly)
		var n := pts.size()
		if n < 3:
			return
		var outer := PackedVector3Array()
		var inner := PackedVector3Array()
		for k in n:
			var prev := pts[(k - 1 + n) % n]
			var nxt := pts[(k + 1) % n]
			var t := (nxt - prev).normalized()
			var inward := Vector2(-t.y, t.x) # CCW polygon: left is inside
			var po := pts[k] - inward * half
			var pi := pts[k] + inward * half
			outer.append(Vector3(po.x, _ground(gen, po) + LIFT + extra_lift, po.y))
			inner.append(Vector3(pi.x, _ground(gen, pi) + LIFT + extra_lift, pi.y))
		for k in n:
			var k2 := (k + 1) % n
			v.append_array([outer[k], outer[k2], inner[k2], outer[k], inner[k2], inner[k]])
			for _i in 6:
				c.append(col)
				uv.append(Vector2(cell_id, 0))

	## Filled polygon, tessellated in rings toward its centroid so it follows
	## the terrain.
	func fill(gen: WorldGenerator, poly: PackedVector2Array, col: Color) -> void:
		var pts := _densify(poly)
		var n := pts.size()
		if n < 3:
			return
		var center := WorldGenerator.polygon_centroid(pts)
		var rings := 4
		var prev_ring := PackedVector3Array()
		for j in rings + 1:
			var f := 1.0 - float(j) / rings
			var ring := PackedVector3Array()
			for k in n:
				var p := center + (pts[k] - center) * f
				ring.append(Vector3(p.x, _ground(gen, p) + LIFT + 0.01, p.y))
			if j > 0:
				for k in n:
					var k2 := (k + 1) % n
					v.append_array([prev_ring[k], prev_ring[k2], ring[k2], prev_ring[k], ring[k2], ring[k]])
					for _i in 6:
						c.append(col)
						uv.append(Vector2(cell_id, 0))
			prev_ring = ring

	## Terrain, or the water surface where ponds / rivers cover it.
	static func _ground(gen: WorldGenerator, p: Vector2) -> float:
		return maxf(maxf(gen.surface_at(p), gen.settings.water_level), gen.water_at(p))

	static func _densify(poly: PackedVector2Array) -> PackedVector2Array:
		var out := PackedVector2Array()
		var n := poly.size()
		for k in n:
			var a := poly[k]
			var b := poly[(k + 1) % n]
			var steps := maxi(int(ceil(a.distance_to(b) / SAMPLE)), 1)
			for j in steps:
				out.append(a.lerp(b, float(j) / steps))
		return out

	func commit() -> ArrayMesh:
		var mesh := ArrayMesh.new()
		if v.is_empty():
			return mesh
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = v
		arrays[Mesh.ARRAY_COLOR] = c
		arrays[Mesh.ARRAY_TEX_UV] = uv
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		return mesh
