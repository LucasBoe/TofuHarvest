@tool
class_name Vista
extends MeshInstance3D
## A painted view far below and beyond - a city, a valley - seen past a
## balcony or a cliff's edge: a pixel-art picture on a quad standing square
## to the level camera's default view (leaning back `pitch_deg`), one
## picture pixel per world texel, so it shows crisp and whole. Its fires
## are marked in a mask beside the picture (vista.gdshader). Unlit and
## unfogged. The node is the picture's bottom middle; set it low and far
## enough that a parapet in front hides its foot.
##
## The picture may come as depth layers (tools/build_vista_city.gd): stacked
## top to bottom in one texture, farthest first, each with `margin` spare
## pixels round what shows. While the view pans off `parallax_origin` the
## far layers lag behind the near ones, so the depth shows through the
## orthographic camera. One quad, one draw, however many layers.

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
## Depth layers stacked in `art` (and `mask`), farthest first.
@export_range(1, 16) var depth_layers := 1:
	set(v):
		depth_layers = v
		_refresh()
## Spare pixels round each layer's view, for the parallax.
@export var margin := Vector2i.ZERO:
	set(v):
		margin = v
		_refresh()
## How far the farthest layer lags behind while the view pans (0 none, 1
## holds still on screen); nearer ones less.
@export_range(0.0, 1.0) var parallax := 0.0:
	set(v):
		parallax = v
		_refresh()
## Where in the world the camera looks when the layers line up as painted.
@export var parallax_origin := Vector3.ZERO:
	set(v):
		parallax_origin = v
		_refresh()
## Sparks rising over the picture (0 none, about 0.1 a city ablaze).
@export_range(0.0, 1.0) var embers := 0.0:
	set(v):
		embers = v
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
	var px := Vector2(art.get_width(), art.get_height() / float(depth_layers))
	var view := px - 2.0 * Vector2(margin)
	var w := view.x * CameraController.SPRITE_PIXEL
	var h := view.y * CameraController.SPRITE_PIXEL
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
	mat.set_shader_parameter("layers", depth_layers)
	mat.set_shader_parameter("margin_px", Vector2(margin))
	mat.set_shader_parameter("parallax", parallax)
	mat.set_shader_parameter("parallax_origin", parallax_origin)
	mat.set_shader_parameter("pitch", p)
	mat.set_shader_parameter("pixel_m", CameraController.SPRITE_PIXEL)
	mat.set_shader_parameter("embers", embers)
