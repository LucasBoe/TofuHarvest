@tool
class_name PavedFloor
extends MeshInstance3D
## The floor of a hand-built court (level_floor.gdshader): a big flat plane,
## paved inside the court's rectangle - rings of stones around a dais with
## light rays running out of it, staggered flagstones elsewhere - and in
## `more_courts` (a garden, passages) with small square slabs; planting
## `beds` of soil and grass in a stone curb; dark earth outside; all under
## fallen leaves (thicker along the edges and under every AutumnTree in the
## scene). Hides the parts of unit outlines it covers.
##
## With an `area` the floor covers just that rectangle, at the node's height:
## a raised terrace (it adds itself to the level's ground as a platform -
## wall its edges in), its corners cut off on the diagonal (`area_cut`) if
## it should be less of a box. Ponds (Pond nodes, group &"pond") are painted as
## water; `meadow` turns the ground outside the courts to grass.

## Where the corners are cut, the ground goes in strips this deep (m).
const CUT_STRIP := 0.5

@export var size := 90.0:
	set(v):
		size = v
		_refresh()
## Just this rectangle (world x, z) at the node's height; empty: `size`
## square around the node.
@export var area := Rect2():
	set(v):
		area = v
		_refresh()
## Holes in the area (world x, z): no floor there - a pit, a hall sunk
## below the terrace. Only with an `area`.
@export var holes: Array[Rect2] = []:
	set(v):
		holes = v
		_refresh()
## The area's corners cut off at 45 degrees, this far along each side:
## x = north-west, y = north-east, z = south-east, w = south-west (north =
## low z). Only with an `area`.
@export var area_cut := Vector4.ZERO:
	set(v):
		area_cut = v
		_refresh()
## Outside the courts: 0 = bare earth .. 1 = grass.
@export_range(0.0, 1.0) var meadow := 0.0:
	set(v):
		meadow = v
		_refresh()
## The paved court (world x, z).
@export var court := Rect2(-13, -12, 26, 26):
	set(v):
		court = v
		_refresh()
## The court's corners cut off at 45 degrees (an eight-sided court), this far
## along each side: x = the two north corners (low z), y = the two south.
@export var court_cut := Vector2.ZERO:
	set(v):
		court_cut = v
		_refresh()
## Further paved areas (world x, z): small square slabs. Up to 5.
@export var more_courts: Array[Rect2] = []:
	set(v):
		more_courts = v
		_refresh()
## Planting beds (world x, z): soil and grass in a curb. Up to 10.
@export var beds: Array[Rect2] = []:
	set(v):
		beds = v
		_refresh()
## The dais the rings and rays start from (its middle, radius and step).
@export var dais: NodePath:
	set(v):
		dais = v
		_refresh()
@export var ring_outer := 7.0:
	set(v):
		ring_outer = v
		_refresh()
@export_range(0, 16) var rays := 8:
	set(v):
		rays = v
		_refresh()
## Turn of the rays (degrees).
@export var ray_turn_deg := 0.0:
	set(v):
		ray_turn_deg = v
		_refresh()
@export var ray_reach := 12.0:
	set(v):
		ray_reach = v
		_refresh()
@export var ray_glow := 0.5:
	set(v):
		ray_glow = v
		_refresh()
@export var leaves := 0.05:
	set(v):
		leaves = v
		_refresh()
@export var trail_soil := Color(0.27, 0.21, 0.14):
	set(v):
		trail_soil = v
		_refresh()
## Scales the floor's colors (darker, cooler stone in a shaded court).
@export var tint := Color.WHITE:
	set(v):
		tint = v
		_refresh()

const SHADER := preload("res://shaders/level_floor.gdshader")
var _mat: ShaderMaterial


## The plane and its material are made in code: not saved with the scene.
func _validate_property(property: Dictionary) -> void:
	if property.name in [&"mesh", &"material_override"]:
		property.usage &= ~PROPERTY_USAGE_STORAGE


func _ready() -> void:
	add_to_group(&"outline_occluder")
	add_to_group(&"ground_shape")
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_refresh.call_deferred() # (the trees and the dais are ready by then)


func _refresh() -> void:
	if not is_inside_tree():
		return
	if area.has_area() and (not holes.is_empty() or area_cut != Vector4.ZERO):
		mesh = _holed_mesh()
	else:
		var pm := PlaneMesh.new()
		pm.size = Vector2(size, size)
		if area.has_area():
			pm.size = area.size
			var c := area.get_center()
			pm.center_offset = Vector3(c.x - global_position.x, 0, c.y - global_position.z)
		mesh = pm
	if _mat == null:
		_mat = ShaderMaterial.new()
		_mat.shader = SHADER
		material_override = _mat
	var areas := PackedVector4Array()
	for r: Rect2 in [court] + more_courts:
		areas.append(Vector4(r.position.x, r.position.y, r.end.x, r.end.y))
	_mat.set_shader_parameter("courts", areas)
	_mat.set_shader_parameter("court_count", mini(areas.size(), 6))
	_mat.set_shader_parameter("court_cut", court_cut)
	var bs := PackedVector4Array()
	for r in beds:
		bs.append(Vector4(r.position.x, r.position.y, r.end.x, r.end.y))
	_mat.set_shader_parameter("beds", bs)
	_mat.set_shader_parameter("bed_count", mini(bs.size(), 10))
	var d := get_node_or_null(dais) as RuneDais
	if d:
		var p := d.global_position
		_mat.set_shader_parameter("ring_center", Vector2(p.x, p.z))
		_mat.set_shader_parameter("ring_inner", d.radius + d.step_width + 0.05)
	_mat.set_shader_parameter("ring_outer", ring_outer)
	_mat.set_shader_parameter("rays", rays)
	_mat.set_shader_parameter("ray_turn", deg_to_rad(ray_turn_deg))
	_mat.set_shader_parameter("ray_reach", ray_reach)
	_mat.set_shader_parameter("ray_glow", ray_glow)
	_mat.set_shader_parameter("leaf_base", leaves)
	_mat.set_shader_parameter("meadow", meadow)
	_mat.set_shader_parameter("floor_tint", tint)
	var ps := PackedVector4Array()
	var outline := PackedVector2Array()
	var outline_bounds := Rect2()
	for p in get_tree().get_nodes_in_group(&"pond"):
		if not p is Pond or not _in_my_level(p) or absf(p.global_position.y - global_position.y) > 0.5:
			continue
		if p.shore.size() >= 3 and outline.is_empty():
			outline = p.world_shore()
			outline_bounds = Rect2(outline[0], Vector2.ZERO)
			for q in outline:
				outline_bounds = outline_bounds.expand(q)
		elif p.shore.size() < 3 and ps.size() < 4:
			ps.append(Vector4(p.global_position.x, p.global_position.z, p.radius.x, p.radius.y))
	_mat.set_shader_parameter("ponds", ps)
	_mat.set_shader_parameter("pond_count", ps.size())
	_mat.set_shader_parameter("pond_outline", outline)
	_mat.set_shader_parameter("pond_outline_count", outline.size())
	_mat.set_shader_parameter("pond_outline_bounds", Vector4(outline_bounds.position.x, outline_bounds.position.y, outline_bounds.end.x, outline_bounds.end.y))
	var trees := PackedVector3Array()
	for t in get_tree().get_nodes_in_group(&"autumn_tree"):
		# Trees drop leaves around them (not shrubs); as many as the shader takes.
		if trees.size() < 16 and t is AutumnTree and t.trunk and not t.bare and _in_my_level(t):
			var c: Vector3 = t.global_transform * t.crown_center()
			trees.append(Vector3(c.x, c.z, t.crown_radius * 1.5))
	_mat.set_shader_parameter("trees", trees)
	_mat.set_shader_parameter("tree_count", trees.size())
	# Trodden trails under worn stepping stones on this floor (their legs, as
	# many as the shader takes).
	var trails := PackedVector4Array()
	var widths := PackedFloat32Array()
	for n in get_tree().get_nodes_in_group(&"stepping_stones"):
		if not (n is SteppingStones and n.worn > 0.0 and _in_my_level(n)) \
				or absf(n.global_position.y - global_position.y) > 0.5:
			continue
		var pts: PackedVector2Array = n.points
		for i in pts.size() - 1:
			if trails.size() < 40:
				var a: Vector3 = n.global_transform * Vector3(pts[i].x, 0, pts[i].y)
				var b: Vector3 = n.global_transform * Vector3(pts[i + 1].x, 0, pts[i + 1].y)
				trails.append(Vector4(a.x, a.z, b.x, b.z))
				widths.append(n.worn)
	_mat.set_shader_parameter("trails", trails)
	_mat.set_shader_parameter("trail_width", widths)
	_mat.set_shader_parameter("trail_count", trails.size())
	_mat.set_shader_parameter("trail_soil", trail_soil)


## The area minus its holes, as rectangles (world x, z): the grid their
## edges make, less the cells inside a hole.
func _pieces() -> Array[Rect2]:
	if holes.is_empty():
		return [area]
	var xs: Array[float] = [area.position.x, area.end.x]
	var zs: Array[float] = [area.position.y, area.end.y]
	for h in holes:
		for x: float in [h.position.x, h.end.x]:
			if x > area.position.x and x < area.end.x and not x in xs:
				xs.append(x)
		for z: float in [h.position.y, h.end.y]:
			if z > area.position.y and z < area.end.y and not z in zs:
				zs.append(z)
	xs.sort()
	zs.sort()
	var out: Array[Rect2] = []
	for j in zs.size() - 1:
		for i in xs.size() - 1:
			var r := Rect2(xs[i], zs[j], xs[i + 1] - xs[i], zs[j + 1] - zs[j])
			var mid := r.get_center()
			var cut := false
			for h in holes:
				if h.has_point(mid):
					cut = true
					break
			if not cut:
				out.append(r)
	return out


func _holed_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var o := global_position
	var outline := _outline()
	for r in _pieces():
		var piece := PackedVector2Array([r.position, Vector2(r.end.x, r.position.y), r.end,
			Vector2(r.position.x, r.end.y)])
		for poly in Geometry2D.intersect_polygons(piece, outline):
			var tris := Geometry2D.triangulate_polygon(poly)
			for i in range(0, tris.size(), 3):
				var a := poly[tris[i]]
				var b := poly[tris[i + 1]]
				var c := poly[tris[i + 2]]
				# Facing up: clockwise seen from above (+x right, +z down).
				if (b - a).cross(c - a) < 0.0:
					var t := b
					b = c
					c = t
				for q in [a, b, c]:
					var v := Vector3(q.x - o.x, 0, q.y - o.z)
					st.set_normal(Vector3.UP)
					st.set_uv(Vector2(v.x, v.z))
					st.add_vertex(v)
	return st.commit()


## The area's outline (world x, z), its corners cut (area_cut).
func _outline() -> PackedVector2Array:
	var a := area.position
	var e := area.end
	var c := area_cut
	var pts := PackedVector2Array()
	for corner in [[a, c.x, Vector2(0, 1), Vector2(1, 0)], [Vector2(e.x, a.y), c.y, Vector2(-1, 0), Vector2(0, 1)],
			[e, c.z, Vector2(0, -1), Vector2(-1, 0)], [Vector2(a.x, e.y), c.w, Vector2(1, 0), Vector2(0, -1)]]:
		var p: Vector2 = corner[0]
		var cut: float = corner[1]
		if cut > 0.0:
			pts.append(p + corner[2] * cut)
			pts.append(p + corner[3] * cut)
		else:
			pts.append(p)
	return pts


## Where the cut outline spans at height z (world): its x from .. to.
func _span_at(z: float) -> Vector2:
	var c := area_cut
	var dn := z - area.position.y
	var ds := area.end.y - z
	return Vector2(area.position.x + maxf(0.0, maxf(c.x - dn, c.w - ds)),
		area.end.x - maxf(0.0, maxf(c.y - dn, c.z - ds)))


## The area as rectangles to stand on: its pieces, and where the corners are
## cut, strips along z (CUT_STRIP deep) inside the diagonal - a sliver short
## of it at most, which the wall along it keeps the rider from anyway.
func _ground_rects() -> Array[Rect2]:
	if area_cut == Vector4.ZERO:
		return _pieces()
	var out: Array[Rect2] = []
	for r in _pieces():
		var z := r.position.y
		var last := Rect2()
		while z < r.end.y - 0.001:
			var z2 := minf(z + CUT_STRIP, r.end.y)
			var s0 := _span_at(z)
			var s1 := _span_at(z2)
			var x0 := maxf(r.position.x, maxf(s0.x, s1.x))
			var x1 := minf(r.end.x, minf(s0.y, s1.y))
			if x1 > x0:
				var strip := Rect2(x0, z, x1 - x0, z2 - z)
				# The same span as the strip before: one rectangle.
				if last.has_area() and is_equal_approx(last.position.x, x0) and is_equal_approx(last.end.x, x1) \
						and is_equal_approx(last.end.y, z):
					last.size.y += z2 - z
					out[-1] = last
				else:
					out.append(strip)
					last = strip
			z = z2
	return out


## Only the trees of this floor's own level (an editor may hold several).
func _in_my_level(n: Node) -> bool:
	var root := owner if owner else get_parent()
	return root == null or root.is_ancestor_of(n)


## A floor with an `area` above the ground is a terrace: the player rides on
## it at its height.
func add_to_ground(g: GridGround) -> void:
	if area.has_area() and global_position.y > g.base_height + 0.01:
		for r in _ground_rects():
			g.add_raised_box(r.get_center(), r.size * 0.5, global_position.y)
