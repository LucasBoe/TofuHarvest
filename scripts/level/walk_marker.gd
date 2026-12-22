class_name WalkMarker
extends Node3D
## Where the player was sent (a right click on the ground): the 3D arrow
## (meshes/arrow.glb) hangs over the spot, tip down and its face square to
## the camera, drops onto it, bounces once, then sinks into the ground. A new
## order starts it again at the new spot. Runs in real time (also at 8x).
## Shaded by its own light (unshaded, no fog), so it reads by day and night,
## with a dark ink rim like the figures' (a slightly bigger back-face hull).
## Drawn over the fog of war (as SmokePlume: the same render priority, sorted
## after it), so a ride into land nobody has seen yet still shows its spot.
##   var m := WalkMarker.new()
##   level.add_child(m)
##   m.drop(ground_point)
##   m.drop(water_point, true)   # a boat sent there: a pennant on a pole

const MESH := preload("res://meshes/arrow.glb")
## The arrow's size (the model is 1.7 units long), the height it falls from
## (above where its tip lands), and the times of each step (seconds).
const SCALE := 1.0
const DROP := 2.2
const FALL := 0.2
const BOUNCE := 0.16
const HOLD := 0.35
const SINK := 0.25
## How high it hops back up after landing, and where its tip comes to
## rest: just over the grass, which would hide the head.
const HOP := 0.18
const REST := 0.5
## The model's tip lies this far ahead of its origin (-Z, model units).
const TIP := 0.71
## Its color (through the scene's tonemap it comes out near the UI's gold;
## the shading darkens the bevels).
var color := Color(0.95, 0.55, 0.06)
const SHADER := """
shader_type spatial;
render_mode unshaded, fog_disabled, cull_back, depth_draw_always;
uniform vec3 color : source_color;
void fragment() {
	// Its own light from up front left (view space): a lit face, a darker
	// bevel - the arrow's form, the same by day and night.
	float l = clamp(dot(NORMAL, normalize(vec3(-0.45, 0.75, 0.5))), 0.0, 1.0);
	ALBEDO = color * mix(0.45, 1.1, l);
	ALPHA = 1.0; // (the transparent pass: after the fog of war)
}
"""
const RIM_SHADER := """
shader_type spatial;
render_mode unshaded, fog_disabled, cull_front;
uniform vec3 ink : source_color;
uniform float grow = 1.12;
void vertex() {
	// Blown up about the arrow's middle: only its back faces show, as a rim.
	vec3 mid = vec3(0.0, 0.13, 0.15);
	VERTEX = mid + (VERTEX - mid) * grow;
}
void fragment() {
	ALBEDO = ink;
	ALPHA = 1.0;
}
"""
const INK := Color(0.11, 0.07, 0.05)

var _arrow: MeshInstance3D
## The two shapes it drops as: the arrow, the pennant (made on first use).
var _arrow_shape: Mesh
var _flag_shape: Mesh
var _tween: Tween
var _at := Vector3.ZERO
## The tip's height over the spot.
var _h := 0.0


func _ready() -> void:
	_arrow = MeshInstance3D.new()
	_arrow.name = "Arrow"
	_arrow_shape = _arrow_mesh()
	_arrow.mesh = _arrow_shape
	var sh := Shader.new()
	sh.code = SHADER
	var mat := ShaderMaterial.new()
	mat.shader = sh
	mat.set_shader_parameter("color", color)
	var rim_sh := Shader.new()
	rim_sh.code = RIM_SHADER
	var rim := ShaderMaterial.new()
	rim.shader = rim_sh
	rim.set_shader_parameter("ink", INK)
	mat.next_pass = rim
	mat.render_priority = Material.RENDER_PRIORITY_MAX
	rim.render_priority = Material.RENDER_PRIORITY_MAX
	_arrow.material_override = mat
	_arrow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# After the fog of war's screen pass (and the smoke over it).
	_arrow.sorting_offset = SmokePlume.OVER_FOG + 10.0
	_arrow.sorting_use_aabb_center = false
	add_child(_arrow)
	visible = false


## The arrow drops onto `at` (a ground point, world space); `flag`: the
## pennant instead (a boat's order), its pole's foot where the tip goes.
func drop(at: Vector3, flag := false) -> void:
	_at = at
	if flag and _flag_shape == null:
		_flag_shape = _flag_mesh()
	_arrow.mesh = _flag_shape if flag else _arrow_shape
	if _tween:
		_tween.kill()
	visible = true
	_face_camera()
	_lift(DROP)
	_tween = create_tween().set_ignore_time_scale(true)
	_tween.tween_method(_lift, DROP, REST, FALL).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	_tween.tween_method(_lift, REST, REST + HOP, BOUNCE * 0.5).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_tween.tween_method(_lift, REST + HOP, REST, BOUNCE * 0.5).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	_tween.tween_interval(HOLD)
	# Into the ground (it hides it), tail last.
	_tween.tween_method(_lift, REST, -(1.0 + TIP) * SCALE, SINK).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	_tween.tween_callback(func() -> void: visible = false)


func _process(_delta: float) -> void:
	if visible:
		_face_camera()


## Its tip `h` above the spot.
func _lift(h: float) -> void:
	_h = h
	position = _at + Vector3(0, h, 0) - basis * Vector3(0, 0, -TIP)


## Tip down on the screen, its ridged face square to the camera (the whole
## arrow shape shows, whatever the view's pitch and turn).
func _face_camera() -> void:
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return
	var c := cam.global_basis.orthonormalized()
	# Model: tip toward -Z, ridge up (+Y), symmetric in X. Its tail goes to
	# the screen's up, its ridge to the camera; X flipped keeps it right-handed.
	basis = Basis(-c.x, c.z, c.y) * SCALE
	_lift(_h) # (the tip stays put as it turns)


## The model's mesh (the glb holds one mesh instance, offset in the file).
static func _arrow_mesh() -> Mesh:
	var root := MESH.instantiate()
	var mi := root as MeshInstance3D
	if mi == null:
		mi = root.find_children("*", "MeshInstance3D", true, false)[0] as MeshInstance3D
	var mesh := mi.mesh
	root.free()
	return mesh


## The pennant, in the arrow model's frame (foot of the pole at its tip,
## -Z = down the screen, -X = right, +Y = toward the camera): a pole and a
## swallow-tailed cloth to its right, flat slabs with square sides.
static func _flag_mesh() -> Mesh:
	var foot := -TIP
	var top := foot + 1.75
	var pole := PackedVector2Array([
		Vector2(0.07, foot), Vector2(-0.07, foot), Vector2(-0.07, top), Vector2(0.07, top)])
	var cloth := PackedVector2Array([
		Vector2(-0.07, top), Vector2(-0.07, top - 0.62), Vector2(-0.82, top - 0.62),
		Vector2(-0.58, top - 0.31), Vector2(-0.82, top)])
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	_slab(st, pole, 0.07)
	_slab(st, cloth, 0.05)
	st.generate_normals()
	return st.commit()


## Polygon `poly` (X, Z; counter-clockwise seen from +Y) as a slab
## `h` thick about Y = 0: both faces and its sides.
static func _slab(st: SurfaceTool, poly: PackedVector2Array, h: float) -> void:
	var tris := Geometry2D.triangulate_polygon(poly)
	var p3 := func(q: Vector2, y: float) -> Vector3: return Vector3(q.x, y, q.y)
	for i in range(0, tris.size(), 3):
		var a := poly[tris[i]]
		var b := poly[tris[i + 1]]
		var c := poly[tris[i + 2]]
		# Front (+Y) and back (-Y): opposite windings.
		for v: Vector2 in [a, b, c]:
			st.add_vertex(p3.call(v, h))
		for v: Vector2 in [a, c, b]:
			st.add_vertex(p3.call(v, -h))
	for i in poly.size():
		var a := poly[i]
		var b := poly[(i + 1) % poly.size()]
		var quad := [p3.call(a, h), p3.call(b, h), p3.call(b, -h), p3.call(a, -h)]
		for j: int in [0, 1, 2, 0, 2, 3]:
			st.add_vertex(quad[j])
