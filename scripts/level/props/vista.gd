@tool
class_name Vista
extends MeshInstance3D
## A painted view far below and beyond - a city, a valley - seen past a
## balcony or a cliff's edge: a pixel-art picture on a quad standing square
## to the level camera's default view (leaning back `pitch_deg`), one
## picture pixel per world texel, so it shows crisp and whole. Its fires
## flicker and smoke rolls up out of them (vista.gdshader, with a mask
## beside the picture). Unlit and unfogged. The node is the picture's
## bottom middle; set it low and far enough that a parapet in front hides
## its foot.

@export var art: Texture2D:
	set(v):
		art = v
		_refresh()
@export var mask: Texture2D:
	set(v):
		mask = v
		_refresh()
@export var pitch_deg := 40.0:
	set(v):
		pitch_deg = v
		_refresh()
## Brightness of the picture through the level's tonemapping.
@export var gain := 1.0:
	set(v):
		gain = v
		_refresh()

const SHADER := preload("res://shaders/vista.gdshader")


func _validate_property(property: Dictionary) -> void:
	if property.name in [&"mesh", &"material_override"]:
		property.usage &= ~PROPERTY_USAGE_STORAGE


func _ready() -> void:
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_refresh()


func _refresh() -> void:
	if not is_inside_tree() or art == null:
		return
	var px := Vector2(art.get_width(), art.get_height())
	var w := px.x * CameraController.SPRITE_PIXEL
	var h := px.y * CameraController.SPRITE_PIXEL
	var p := deg_to_rad(pitch_deg)
	var up := Vector3(0, cos(p), -sin(p)) * h
	var a := PackedVector3Array([Vector3(-w * 0.5, 0, 0), Vector3(w * 0.5, 0, 0),
		Vector3(w * 0.5, 0, 0) + up, Vector3(-w * 0.5, 0, 0) + up])
	var uv := PackedVector2Array([Vector2(0, 1), Vector2(1, 1), Vector2(1, 0), Vector2(0, 0)])
	var n := Vector3(0, sin(p), cos(p))
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = a
	arrays[Mesh.ARRAY_TEX_UV] = uv
	arrays[Mesh.ARRAY_NORMAL] = PackedVector3Array([n, n, n, n])
	arrays[Mesh.ARRAY_INDEX] = PackedInt32Array([0, 2, 1, 0, 3, 2])
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	mesh = m
	var mat := material_override as ShaderMaterial
	if mat == null:
		mat = ShaderMaterial.new()
		mat.shader = SHADER
		material_override = mat
	mat.set_shader_parameter("art", art)
	mat.set_shader_parameter("mask", mask)
	mat.set_shader_parameter("size_px", px)
	mat.set_shader_parameter("gain", gain)
