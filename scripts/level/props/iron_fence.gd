@tool
class_name IronFence
extends LevelProp
## A wrought-iron railing along a line of `points` (local x, z): rails top
## and bottom, bars with spear tips, posts with finials at the corners and
## every `post_every`. Solid.

@export var points: PackedVector2Array = [Vector2(0, 0), Vector2(4, 0)]:
	set(v):
		points = v
		queue_rebuild()
@export var height := 1.25:
	set(v):
		height = v
		queue_rebuild()
@export var post_every := 2.4:
	set(v):
		post_every = v
		queue_rebuild()
@export var bar_gap := 0.27:
	set(v):
		bar_gap = v
		queue_rebuild()
@export var tint := Color.WHITE:
	set(v):
		tint = v
		queue_rebuild()

const BAR := 0.08


## The local turn (yaw) of the segment a -> b, so local x runs along it.
static func _seg_yaw(a: Vector2, b: Vector2) -> float:
	return atan2(-(b.y - a.y), b.x - a.x)


func _build(k: MeshKit) -> void:
	k.tint = tint
	var I := MeshKit.MAT_IRON
	var q := PI * 0.25
	for i in points.size() - 1:
		var a := points[i]
		var b := points[i + 1]
		var len := a.distance_to(b)
		k.xf = Transform3D(Basis(Vector3.UP, _seg_yaw(a, b)), Vector3(a.x, 0, a.y))
		k.box(Vector3(len * 0.5, 0.16, 0), Vector3(len, BAR * 0.8, BAR * 0.8), I)
		k.box(Vector3(len * 0.5, height - 0.14, 0), Vector3(len, BAR * 0.8, BAR * 0.8), I)
		var n := maxi(1, roundi(len / bar_gap))
		for j in range(1, n):
			var x := len * j / n
			k.box(Vector3(x, height * 0.5 + 0.03, 0), Vector3(BAR, height + 0.06, BAR), I)
			k.prism(Vector3(x, height + 0.06, 0), 0.08, 0.0, 0.16, 4, I, -1, false, q)
		# Posts: at the start, every post_every, at the end of the last.
		var m := maxi(1, roundi(len / post_every))
		for j in m + (1 if i == points.size() - 2 else 0):
			_post(k, Vector3(len * j / m, 0, 0))
	k.xf = Transform3D.IDENTITY


func _post(k: MeshKit, at: Vector3) -> void:
	var I := MeshKit.MAT_IRON
	k.box(at + Vector3(0, (height + 0.2) * 0.5, 0), Vector3(0.15, height + 0.2, 0.15), I)
	k.prism(at + Vector3.UP * (height + 0.2), 0.12, 0.12, 0.06, 4, I, -1, true, PI * 0.25)
	k.prism(at + Vector3.UP * (height + 0.26), 0.07, 0.0, 0.26, 4, I, -1, false, PI * 0.25)


func add_to_ground(g: GridGround) -> void:
	for i in points.size() - 1:
		var a := points[i]
		var b := points[i + 1]
		var mid := (a + b) * 0.5
		g.add_solid_box(map_point(Vector3(mid.x, 0, mid.y)), Vector2(a.distance_to(b) * 0.5 + 0.08, 0.14),
			map_angle() + _seg_yaw(a, b))
