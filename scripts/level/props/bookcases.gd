@tool
class_name Bookcases
extends LevelProp
## Bookcases full of books (level_stone's MAT_BOOKS on their fronts), all in
## one mesh. Each run is a straight case from (x0, z0) to (x1, z1) (local);
## its books face to the run's right as seen from above with +z down: a run
## from west to east faces south (+z). Uprights every bay, a plinth and a
## moulded top; ladders lean on the fronts here and there. Solid.

@export var runs: PackedVector4Array = []:
	set(v):
		runs = v
		queue_rebuild()
@export var height := 3.6:
	set(v):
		height = v
		queue_rebuild()
@export var depth := 0.5:
	set(v):
		depth = v
		queue_rebuild()
## Ladders leaning on the fronts: (run index, distance along the run).
@export var ladders: PackedVector2Array = []:
	set(v):
		ladders = v
		queue_rebuild()
## Books on both faces (a free-standing stack), else a plain back.
@export var double := false:
	set(v):
		double = v
		queue_rebuild()
@export var tint := Color.WHITE:
	set(v):
		tint = v
		queue_rebuild()

const BAY := 0.95
const POST_W := 0.08


func _run_length(r: Vector4) -> float:
	return Vector2(r.z - r.x, r.w - r.y).length()


func _run_yaw(r: Vector4) -> float:
	return atan2(-(r.w - r.y), r.z - r.x)


func _run_xf(r: Vector4) -> Transform3D:
	return Transform3D(Basis(Vector3.UP, _run_yaw(r)), Vector3((r.x + r.z) * 0.5, 0, (r.y + r.w) * 0.5))


func _build(k: MeshKit) -> void:
	k.tint = tint
	var W := MeshKit.MAT_WOOD
	var h := height
	var dp := depth
	for r in runs:
		var l := _run_length(r)
		if l < 0.3:
			continue
		k.xf = _run_xf(r)
		if double:
			k.box(Vector3(0, h * 0.5, 0), Vector3(l - 0.06, h - 0.3, dp - 0.1), MeshKit.MAT_BOOKS)
		else:
			k.box(Vector3(0, h * 0.5, -dp * 0.5 + 0.05), Vector3(l, h, 0.1), W)
			k.box(Vector3(0, h * 0.5, 0.03), Vector3(l - 0.06, h - 0.3, dp - 0.16), MeshKit.MAT_BOOKS)
		var n := maxi(1, roundi(l / BAY))
		for i in n + 1:
			var ux := -l * 0.5 + i * l / n
			k.box(Vector3(ux, h * 0.5, 0), Vector3(POST_W, h, dp), W)
			# A pointed finial on every upright: the cases end in a crest.
			k.prism(Vector3(ux, h + 0.1, 0), 0.06, 0.0, 0.42, 4, W, -1, false, PI * 0.25)
		k.box(Vector3(0, 0.08, 0), Vector3(l + 0.02, 0.16, dp + 0.02), W)
		k.box(Vector3(0, h - 0.06, 0), Vector3(l + 0.08, 0.12, dp + 0.08), W)
		k.box(Vector3(0, h + 0.05, 0), Vector3(l + 0.02, 0.1, dp + 0.02), W)
	for ld in ladders:
		var ri := int(ld.x)
		if ri < 0 or ri >= runs.size():
			continue
		var r := runs[ri]
		var run_xf := _run_xf(r)
		var x := -_run_length(r) * 0.5 + ld.y
		var top := h - 0.25
		var foot_z := dp * 0.5 + top * 0.15
		for sx: float in [-1.0, 1.0]:
			var a := Vector3(x + sx * 0.24, 0, foot_z)
			var b := Vector3(x + sx * 0.24, top, dp * 0.5 + 0.05)
			k.xf = run_xf * MeshKit.along(a, b)
			k.prism(Vector3.ZERO, 0.035, 0.035, a.distance_to(b), 4, W, -1, false)
		k.xf = run_xf
		var rungs := floori(top / 0.32)
		for i in range(1, rungs):
			var t := float(i) / rungs
			k.box(Vector3(x, top * t, lerpf(foot_z, dp * 0.5 + 0.05, t)), Vector3(0.48, 0.05, 0.05), W)
	k.xf = Transform3D.IDENTITY


func add_to_ground(g: GridGround) -> void:
	var st := standing(height + 0.4)
	for r in runs:
		var l := _run_length(r)
		if l < 0.3:
			continue
		g.add_solid_box(map_point(Vector3((r.x + r.z) * 0.5, 0, (r.y + r.w) * 0.5)), Vector2(l * 0.5, depth * 0.5 + 0.05),
			map_angle() + _run_yaw(r), st.x, st.y)
