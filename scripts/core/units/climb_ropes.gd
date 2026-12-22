class_name ClimbRopes
extends Node3D
## The ropes soldiers climb a huge rock on (Spearmen._climb): each man's own,
## along his way up (HugeRock.ways). Thrown up from the foot as he sets out,
## there while he climbs or stands on top, let fall once he is down.

## Seconds it takes up there, and to fall.
const THROW := 0.55
const DROP := 0.4
## One point this often along it (m), smoothed over this many to each side
## (the way goes in small steps; a rope doesn't).
const EVERY := 0.2
const SMOOTH := 2
## Drawn this much nearer the camera than the rock's face (m).
const CLEAR := 0.35
## Thick (texels): the rope, the dark line round it.
const THICK := 1.05
const LINE := 3.05
const HEMP := Color(0.70, 0.57, 0.36)
const HEMP_DARK := Color(0.50, 0.39, 0.23)
const EDGE := Color(0.10, 0.07, 0.05)
## Not held for this long (s): let go.
const LET_GO := 0.1
## Two whose feet are this close look like one: only the first is drawn.
const SAME := 0.4

static var _mat: StandardMaterial3D

var _ropes := {} # man -> Rope


class Rope:
	var node: MeshInstance3D
	var points: PackedVector3Array
	var up := 0.0 # (how much of it hangs, 0..1, from the foot)
	var idle := 0.0
	var drawn := Vector2(-1, 0) # (what the mesh shows: up, the camera's turn)


## `who` is on the way `way` (its first point: where he set out from): his
## rope hangs there. True once it is up.
func hold(who: Object, way: PackedVector3Array) -> bool:
	var r: Rope = _ropes.get(who)
	if r == null:
		r = Rope.new()
		r.points = _along(way)
		r.node = MeshInstance3D.new()
		r.node.mesh = ArrayMesh.new()
		r.node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(r.node)
		_ropes[who] = r
	r.idle = 0.0
	return r.up >= 1.0


func count() -> int:
	return _ropes.size()


func _process(delta: float) -> void:
	var cam := get_viewport().get_camera_3d()
	for who: Object in _ropes.keys():
		var r: Rope = _ropes[who]
		r.idle += delta
		if r.idle > LET_GO + delta:
			r.up -= delta / DROP
			if r.up <= 0.0:
				r.node.queue_free()
				_ropes.erase(who)
				continue
		else:
			r.up = minf(r.up + delta / THROW, 1.0)
		r.node.visible = not _doubled(r)
		if cam:
			_draw(r, cam)


## Whether a rope hung before r hangs in the same place.
func _doubled(r: Rope) -> bool:
	for o: Rope in _ropes.values():
		if o == r:
			return false
		if o.up >= r.up and o.points[0].distance_to(r.points[0]) < SAME:
			return true
	return false


## The rope's points: from the ground by the rock up to the last edge.
static func _along(way: PackedVector3Array) -> PackedVector3Array:
	var raw := PackedVector3Array()
	var last := 1
	for k in range(2, way.size()):
		if way[k].y - way[k - 1].y > 0.1:
			last = k
	for k in range(1, mini(last + 2, way.size() - 1)):
		var n := maxi(int(ceil(way[k].distance_to(way[k + 1]) / EVERY)), 1)
		for i in n:
			raw.append(way[k].lerp(way[k + 1], float(i) / n))
	raw.append(way[mini(last + 2, way.size() - 1)])
	var out := PackedVector3Array()
	for k in raw.size():
		var w := mini(SMOOTH, mini(k, raw.size() - 1 - k)) # (both ends stay)
		var sum := Vector3.ZERO
		for i in range(k - w, k + w + 1):
			sum += raw[i]
		out.append(sum / (2 * w + 1))
	return out


## Its mesh for what hangs of it, flat to the camera: a dark line, the rope
## on it in two shades by turns (its strands).
func _draw(r: Rope, cam: Camera3D) -> void:
	var now := Vector2(r.up, cam.global_rotation.y)
	if r.drawn.is_equal_approx(now):
		return
	r.drawn = now
	var mesh := r.node.mesh as ArrayMesh
	mesh.clear_surfaces()
	var most := r.up * (r.points.size() - 1)
	if most <= 0.05:
		return
	var eye := cam.global_basis.z
	var px := CameraController.SPRITE_PIXEL
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for coat in 2:
		var half := (LINE if coat == 0 else THICK) * px * 0.5
		var off := eye * (CLEAR + 0.15 * coat)
		for k in int(ceil(most)):
			var a := r.points[k] + off
			var b := a.lerp(r.points[k + 1] + off, minf(most - k, 1.0))
			var dir := b - a
			var side := dir.cross(eye)
			if side.length() < 0.0001:
				continue
			side = side.normalized() * half
			st.set_color(EDGE if coat == 0 else (HEMP if k % 2 == 0 else HEMP_DARK))
			for p: Vector3 in [a - side, b + side, a + side, a - side, b - side, b + side]:
				st.set_normal(Vector3.UP)
				st.add_vertex(p)
	st.commit(mesh)
	mesh.surface_set_material(0, _material())


static func _material() -> StandardMaterial3D:
	if _mat == null:
		_mat = StandardMaterial3D.new()
		_mat.vertex_color_use_as_albedo = true
		_mat.vertex_color_is_srgb = true
		_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		_mat.roughness = 1.0
	return _mat
