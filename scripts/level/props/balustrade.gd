@tool
class_name Balustrade
extends LevelProp
## A low stone balustrade along local x, centered on the node: plinth, a row
## of turned balusters, a moulded rail, square posts at the ends (and every
## `post_every`). rail() and post() build the same pieces for other props
## (GrandStair's sloped rails).

@export var length := 6.0:
	set(v):
		length = v
		queue_rebuild()
@export var height := 1.05:
	set(v):
		height = v
		queue_rebuild()
@export var end_posts := true:
	set(v):
		end_posts = v
		queue_rebuild()
## Posts in between this far apart (0: none).
@export var post_every := 0.0:
	set(v):
		post_every = v
		queue_rebuild()
@export var tint := Color.WHITE:
	set(v):
		tint = v
		queue_rebuild()

const THICK := 0.24
const POST := 0.4
const BALUSTER_GAP := 0.2


func _build(k: MeshKit) -> void:
	k.tint = tint
	var a := Vector3(-length * 0.5, 0, 0)
	var b := Vector3(length * 0.5, 0, 0)
	rail(k, a, b, height)
	var posts: Array[float] = []
	if end_posts:
		posts.append_array([-length * 0.5, length * 0.5])
	if post_every > 0.0:
		var n := floori(length / post_every)
		for i in range(1, n):
			posts.append(-length * 0.5 + i * length / n)
	for x in posts:
		post(k, Vector3(x, 0, 0), height + 0.15)


## A rail run from `a` to `b` (its foot, local; may slope): plinth, balusters
## and rail `height` above the foot. `heavy`: a deep plinth and coping, fat
## vase balusters close set (a parapet that must read from far off).
static func rail(k: MeshKit, a: Vector3, b: Vector3, height: float, heavy := false) -> void:
	var d := b - a
	var len := Vector2(d.x, d.z).length()
	if len < 0.05:
		return
	var slope := d.y / len
	var old := k.xf
	var run := old * Transform3D(Basis(Vector3.UP, atan2(-d.z, d.x)), a)
	# Plinth and rail: boxes sheared along the slope.
	k.xf = run * Transform3D(Basis(Vector3(1, slope, 0), Vector3.UP, Vector3.BACK), Vector3.ZERO)
	if heavy:
		k.box(Vector3(len * 0.5, 0.13, 0), Vector3(len, 0.26, THICK + 0.22), MeshKit.MAT_TRIM, MeshKit.MAT_SLAB)
		k.box(Vector3(len * 0.5, height - 0.11, 0), Vector3(len, 0.22, THICK + 0.24), MeshKit.MAT_TRIM, MeshKit.MAT_SLAB)
	else:
		k.box(Vector3(len * 0.5, 0.09, 0), Vector3(len, 0.18, THICK + 0.06), MeshKit.MAT_TRIM, MeshKit.MAT_SLAB)
		k.box(Vector3(len * 0.5, height - 0.08, 0), Vector3(len, 0.16, THICK + 0.06), MeshKit.MAT_TRIM, MeshKit.MAT_SLAB)
	# Balusters stand upright.
	k.xf = run
	if heavy:
		# Set as far apart as they are wide: the gaps must stay open at the
		# level camera's texel size.
		var n := maxi(1, floori(len / 0.4))
		var h := height - 0.48
		for i in n:
			var x := (i + 0.5) * len / n
			var at := Vector3(x, 0.26 + slope * x, 0)
			# A foot, a swelling belly, a neck, a collar under the coping.
			k.prism(at, 0.09, 0.09, h * 0.1, 8, MeshKit.MAT_SHAFT, -1, false)
			k.prism(at + Vector3.UP * h * 0.1, 0.06, 0.11, h * 0.32, 8, MeshKit.MAT_SHAFT, -1, false)
			k.prism(at + Vector3.UP * h * 0.42, 0.11, 0.05, h * 0.43, 8, MeshKit.MAT_SHAFT, -1, false)
			k.prism(at + Vector3.UP * h * 0.85, 0.05, 0.085, h * 0.15, 8, MeshKit.MAT_SHAFT, -1, false)
	else:
		var n := maxi(1, floori(len / BALUSTER_GAP))
		var h := height - 0.34
		for i in n:
			var x := (i + 0.5) * len / n
			var at := Vector3(x, 0.18 + slope * x, 0)
			k.prism(at, 0.045, 0.08, h * 0.45, 6, MeshKit.MAT_SHAFT, -1, false)
			k.prism(at + Vector3.UP * h * 0.45, 0.08, 0.04, h * 0.55, 6, MeshKit.MAT_SHAFT, -1, false)
	k.xf = old


## A square post standing at `at` (local), `height` tall, with a cap.
## `heavy`: stouter, a plinth and a deeper cap (with heavy rails).
static func post(k: MeshKit, at: Vector3, height: float, heavy := false) -> void:
	if heavy:
		var p := POST + 0.14
		k.box(at + Vector3(0, 0.15, 0), Vector3(p + 0.12, 0.3, p + 0.12), MeshKit.MAT_TRIM, MeshKit.MAT_SLAB)
		k.box(at + Vector3(0, 0.3 + (height - 0.5) * 0.5, 0), Vector3(p, height - 0.5, p), MeshKit.MAT_BLOCKS)
		k.box(at + Vector3(0, height - 0.1, 0), Vector3(p + 0.16, 0.2, p + 0.16), MeshKit.MAT_TRIM, MeshKit.MAT_SLAB)
		k.prism(at + Vector3(0, height, 0), p * 0.32, 0.0, p * 0.7, 4, MeshKit.MAT_TRIM, -1, false, PI * 0.25)
		return
	k.box(at + Vector3(0, (height - 0.14) * 0.5, 0), Vector3(POST, height - 0.14, POST), MeshKit.MAT_BLOCKS)
	k.box(at + Vector3(0, height - 0.07, 0), Vector3(POST + 0.1, 0.14, POST + 0.1), MeshKit.MAT_TRIM, MeshKit.MAT_SLAB)
	k.prism(at + Vector3(0, height, 0), POST * 0.32, 0.0, POST * 0.9, 4, MeshKit.MAT_TRIM, -1, false, PI * 0.25)


## Top of an end post (local) - for a brazier on it.
func post_top(right := true) -> Vector3:
	return Vector3(length * 0.5 * (1.0 if right else -1.0), height + 0.15, 0)


func add_to_ground(g: GridGround) -> void:
	var st := standing(1.4)
	g.add_solid_box(map_point(Vector3.ZERO), Vector2(length * 0.5 + (POST * 0.5 if end_posts else 0.0), POST * 0.5), map_angle(), st.x, st.y)
