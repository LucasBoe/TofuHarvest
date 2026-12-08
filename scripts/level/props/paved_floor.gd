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
## wall its edges in). Ponds (Pond nodes, group &"pond") are painted as
## water; `meadow` turns the ground outside the courts to grass.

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
	if area.has_area() and not holes.is_empty():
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
	for p in get_tree().get_nodes_in_group(&"pond"):
		if ps.size() < 4 and p is Pond and _in_my_level(p):
			ps.append(Vector4(p.global_position.x, p.global_position.z, p.radius.x, p.radius.y))
	_mat.set_shader_parameter("ponds", ps)
	_mat.set_shader_parameter("pond_count", ps.size())
	var trees := PackedVector3Array()
	for t in get_tree().get_nodes_in_group(&"autumn_tree"):
		# Trees drop leaves around them (not shrubs); as many as the shader takes.
		if trees.size() < 16 and t is AutumnTree and t.trunk and not t.bare and _in_my_level(t):
			var c: Vector3 = t.global_transform * t.crown_center()
			trees.append(Vector3(c.x, c.z, t.crown_radius * 1.5))
	_mat.set_shader_parameter("trees", trees)
	_mat.set_shader_parameter("tree_count", trees.size())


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
	for r in _pieces():
		var a := Vector3(r.position.x - o.x, 0, r.position.y - o.z)
		var b := Vector3(r.end.x - o.x, 0, r.position.y - o.z)
		var c := Vector3(r.end.x - o.x, 0, r.end.y - o.z)
		var d := Vector3(r.position.x - o.x, 0, r.end.y - o.z)
		# Facing up: clockwise seen from above.
		for p in [a, b, c, a, c, d]:
			st.set_normal(Vector3.UP)
			st.set_uv(Vector2(p.x, p.z))
			st.add_vertex(p)
	return st.commit()


## Only the trees of this floor's own level (an editor may hold several).
func _in_my_level(n: Node) -> bool:
	var root := owner if owner else get_parent()
	return root == null or root.is_ancestor_of(n)


## A floor with an `area` above the ground is a terrace: the player rides on
## it at its height.
func add_to_ground(g: GridGround) -> void:
	if area.has_area() and global_position.y > 0.01:
		for r in _pieces():
			g.add_raised_box(r.get_center(), r.size * 0.5, global_position.y)
