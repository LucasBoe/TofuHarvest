class_name WorldGridLines
extends Node3D
## Draws the cell grid as pixel-perfect 1 px lines that sit *in* the 3D scene.
##
## The draped outlines from WorldGridOverlay become GL line primitives. The
## low-res view (PixelView) has no MSAA and a texel-snapped camera, so a line
## is exactly one low-res pixel wide and never shimmers. Because they are
## depth-tested, the rider, villagers, buildings and trees cover the lines
## instead of being crossed by them (grid_lines.gdshader).
## Opacity (not thickness) fades around the cursor, in the shader.

const LINE_COLOR := Color(1.0, 0.94, 0.80)
const SELECT_COLOR := Color(1.0, 0.62, 0.12) # saturated: the lines now pass through the env grading
const REST_OPACITY := 0.45
const SHADER := preload("res://shaders/grid_lines.gdshader")

var grid: WorldGridOverlay

var _rest: MeshInstance3D
var _hover: MeshInstance3D
var _select: MeshInstance3D
var _rest_mat: ShaderMaterial
var _built_version := -1
var _hover_id := -2
var _select_id := -2


func _ready() -> void:
	# Drawn after the other transparent passes (cell fills, mist, heat shade),
	# so the lines keep their color like a UI layer, but still depth-tested.
	_rest_mat = _mat(LINE_COLOR, true, 1)
	_rest = _instance("RestLines", _rest_mat)
	_hover = _instance("HoverLine", _mat(LINE_COLOR, false, 2))
	_select = _instance("SelectLine", _mat(SELECT_COLOR, false, 3))


func _mat(col: Color, rest: bool, priority: int) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = SHADER
	m.render_priority = priority
	m.set_shader_parameter("line_color", col)
	m.set_shader_parameter("rest_mode", rest)
	m.set_shader_parameter("rest_opacity", REST_OPACITY)
	return m


func _instance(n: String, m: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = n
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	return mi


func _process(_delta: float) -> void:
	if grid == null:
		return
	if grid.version != _built_version:
		_rebuild_rest()
	if grid.hovered_id != _hover_id:
		_hover_id = grid.hovered_id
		_hover.mesh = _lines_mesh([_hover_id], grid.full_lines)
	if grid.selected_id != _select_id:
		_select_id = grid.selected_id
		_select.mesh = _lines_mesh([_select_id], grid.full_lines)
	var shown := grid.grid_shown()
	_rest.visible = shown
	_hover.visible = shown
	_rest_mat.set_shader_parameter("cursor", grid.cursor)
	_rest_mat.set_shader_parameter("reveal_radius", grid.reveal_radius)
	_rest_mat.set_shader_parameter("show_all", 1.0 if grid.show_all_lines else 0.0)
	_rest_mat.set_shader_parameter("hovered_id", grid.hovered_id)
	_rest_mat.set_shader_parameter("selected_id", grid.selected_id)


func _rebuild_rest() -> void:
	_built_version = grid.version
	_rest.mesh = _lines_mesh(grid.rest_lines.keys(), grid.rest_lines)
	_hover_id = -2 # full lines changed too
	_select_id = -2


## Line-pair mesh of the given cells' polylines; cell id stored in UV.x.
static func _lines_mesh(ids: Array, lines: Dictionary) -> ArrayMesh:
	var v := PackedVector3Array()
	var uv := PackedVector2Array()
	for id: int in ids:
		if not lines.has(id):
			continue
		var pts: PackedVector3Array = lines[id]
		for k in pts.size() - 1:
			v.append(pts[k])
			v.append(pts[k + 1])
			uv.append(Vector2(id, 0))
			uv.append(Vector2(id, 0))
	if v.is_empty():
		return null
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = v
	arr[Mesh.ARRAY_TEX_UV] = uv
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_LINES, arr)
	return mesh
