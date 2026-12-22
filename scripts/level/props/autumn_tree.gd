@tool
class_name AutumnTree
extends LevelProp
## An autumn tree: a leaning, tapering trunk with branches up into a crown
## of leaf cards (the world's leaf atlas recolored orange to red,
## autumn_leaves.gdshader), dropping a few leaves that drift down. One mesh,
## one draw call (plus the falling leaves). The trunk blocks the player.

@export var tree_seed := 1:
	set(v):
		tree_seed = v
		queue_rebuild()
## The crown's middle above the ground.
@export var height := 6.0:
	set(v):
		height = v
		queue_rebuild()
@export var crown_radius := 2.4:
	set(v):
		crown_radius = v
		queue_rebuild()
@export_range(1, 9) var clusters := 5:
	set(v):
		clusters = v
		queue_rebuild()
@export_range(3, 20) var cards_per_cluster := 8:
	set(v):
		cards_per_cluster = v
		queue_rebuild()
## 0 orange .. 1 red.
@export_range(0.0, 1.0) var hue := 0.35:
	set(v):
		hue = v
		queue_rebuild()
## The crown leans this far (world units) along local x.
@export var lean := 0.6:
	set(v):
		lean = v
		queue_rebuild()
@export var trunk_radius := 0.3:
	set(v):
		trunk_radius = v
		queue_rebuild()
## Off: a shrub - the crown sits on the ground, no trunk or branches.
@export var trunk := true:
	set(v):
		trunk = v
		queue_rebuild()
## 0 = all autumn colors .. 1 = still green (cards vary around it).
@export_range(0.0, 1.0) var greenness := 0.0:
	set(v):
		greenness = v
		queue_rebuild()
## Blood-red leaves all over (an elder tree), instead of autumn's mix.
@export var crimson := false:
	set(v):
		crimson = v
		queue_rebuild()
## Bone-white bark (an elder tree).
@export var pale_bark := false:
	set(v):
		pale_bark = v
		queue_rebuild()
## A face carved into the trunk, on its front (local +z), weeping red sap.
@export var face := false:
	set(v):
		face = v
		queue_rebuild()
## Bare: no leaves, a crown of fine twigs instead (dead or wintering trees).
@export var bare := false:
	set(v):
		bare = v
		queue_rebuild()
## Birch bark: pale with dark marks (with pale_bark).
@export var birch := false:
	set(v):
		birch = v
		queue_rebuild()
## Leaves falling from the crown (particles; 0: none).
@export_range(0, 40) var falling_leaves := 8:
	set(v):
		falling_leaves = v
		queue_rebuild()

## One atlas pixel per world texel: a 32 px tile is this wide.
const CARD := TreeCards.TILE * CameraController.SPRITE_PIXEL
## The finest twig's radius: about a texel wide.
const TWIG_R := 0.045

var _falling: CPUParticles3D


func _ready() -> void:
	add_to_group(&"autumn_tree")
	super._ready()


func _material() -> Material:
	return LevelMaterials.leaves(LevelMaterials.uses_cutaway(self))


## Where the crown's middle is (local).
func crown_center() -> Vector3:
	return Vector3(lean, height, 0)


func _build(k: MeshKit) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = tree_seed
	var cc := crown_center()
	# Trunk: three tapering segments bending toward the crown.
	var trunk_top := Vector3(lean * 0.8, height - crown_radius * 0.35, 0)
	var pts: Array[Vector3] = [Vector3.ZERO]
	for i in range(1, 4):
		var t := float(i) / 3.0
		pts.append(Vector3(lean * 0.8 * t * t, (height - crown_radius * 0.35) * t, rng.randf_range(-0.1, 0.1)))
	pts[3] = trunk_top
	# Bark: shade, pale, no sap (autumn_leaves.gdshader).
	k.tint = Color(1, 1 if pale_bark else 0, 0.5 if birch else 0.0)
	for i in (3 if trunk else 0):
		var r0 := trunk_radius * lerpf(1.0, 0.45, float(i) / 3.0)
		var r1 := trunk_radius * lerpf(1.0, 0.45, float(i + 1) / 3.0)
		k.xf = MeshKit.along(pts[i], pts[i + 1])
		k.prism(Vector3.ZERO, r0 * (1.25 if i == 0 else 1.0), r1, pts[i].distance_to(pts[i + 1]) + 0.05, 6,
			MeshKit.MAT_BARK, -1, false)
	if bare:
		_bare_crown(k, rng, pts)
		k.xf = Transform3D.IDENTITY
		if face and trunk:
			_carve_face(k, pts)
		_build_falling(cc)
		return
	# Clusters around the crown's middle (flattened), branches up to them.
	var centers: Array[Vector3] = [cc + Vector3(0, crown_radius * 0.25, 0)]
	for i in clusters - 1:
		var a := TAU * (float(i) / maxf(clusters - 1, 1)) + rng.randf_range(-0.4, 0.4)
		var d := Vector3(cos(a), rng.randf_range(-0.35, 0.25), sin(a)) * crown_radius * rng.randf_range(0.45, 0.7)
		centers.append(cc + d)
	for c in (centers.slice(1) if trunk else []):
		var from := trunk_top.lerp(pts[2], rng.randf() * 0.5)
		k.xf = MeshKit.along(from, c)
		k.prism(Vector3.ZERO, trunk_radius * 0.35, trunk_radius * 0.12, from.distance_to(c) * 0.8, 5,
			MeshKit.MAT_BARK, -1, false)
	k.xf = Transform3D.IDENTITY
	if face and trunk:
		_carve_face(k, pts)
	# Leaf cards: facing out from the crown, tilted up toward the view.
	var half := CARD * 0.5
	for c in centers:
		for j in cards_per_cluster:
			var dir := Vector3(rng.randf_range(-1, 1), rng.randf_range(-0.6, 1), rng.randf_range(-1, 1)).normalized()
			var p := c + dir * crown_radius * rng.randf_range(0.1, 0.4)
			var out := (p - cc).normalized()
			var n := (Vector3(out.x, 0.0, out.z).normalized() + Vector3.UP * rng.randf_range(0.3, 1.3)).normalized()
			var u := Vector3.UP.cross(n).normalized()
			if u.length_squared() < 0.5:
				u = Vector3.RIGHT
			var v := n.cross(u).normalized()
			if v.y < 0.0:
				v = -v
			var r := TreeCards._tile_uv(rng.randi() % TreeCards.PER_ROW)
			var corners: Array[Vector3] = [p - u * half - v * half, p + u * half - v * half,
				p + u * half + v * half, p - u * half + v * half]
			var uvs: Array[Vector2] = [Vector2(r.position.x, r.end.y), Vector2(r.end.x, r.end.y),
				Vector2(r.end.x, r.position.y), r.position]
			var nrm: Array[Vector3] = []
			for q in corners:
				nrm.append(((q - cc) * Vector3(1.0, 1.3, 1.0)).normalized())
			var g := greenness
			if greenness > 0.0 and greenness < 1.0:
				g = 1.0 if rng.randf() < greenness else 0.0
			k.tint = Color(clampf(hue + rng.randf_range(-0.25, 0.25), 0.0, 1.0), g, 1 if crimson else 0)
			k.card(corners, uvs, nrm, 0)
	_build_falling(cc)


## Bare boughs: branches off the upper trunk reaching up and out, each
## forking into finer twigs (two bends per twig, tapering to TWIG_R).
func _bare_crown(k: MeshKit, rng: RandomNumberGenerator, pts: Array[Vector3]) -> void:
	var n := clusters + 2
	for i in n:
		var a := TAU * float(i) / n + rng.randf_range(-0.5, 0.5)
		var from := pts[1].lerp(pts[3], rng.randf_range(0.45, 1.0))
		var dir := Vector3(cos(a) + lean * 0.12, rng.randf_range(0.7, 1.5), sin(a) * 0.8).normalized()
		_twig(k, rng, from, dir, crown_radius * rng.randf_range(0.75, 1.1), trunk_radius * 0.42, 2)
	# The leader, carrying the trunk on up.
	var up := (pts[3] - pts[2]).normalized()
	_twig(k, rng, pts[3], (up + Vector3.UP).normalized(), crown_radius * 0.95, trunk_radius * 0.45, 2)


func _twig(k: MeshKit, rng: RandomNumberGenerator, from: Vector3, dir: Vector3, length: float,
		r: float, depth: int) -> void:
	var mid := from + dir * length * 0.5
	var bend := Vector3(rng.randf_range(-0.35, 0.35), rng.randf_range(-0.1, 0.3), rng.randf_range(-0.35, 0.35))
	var dir2 := (dir + bend).normalized()
	var to := mid + dir2 * length * 0.5
	var r_mid := maxf(r * 0.7, TWIG_R)
	var r_end := maxf(r * 0.4, TWIG_R)
	var sides := 5 if r > 0.1 else 4
	k.xf = MeshKit.along(from, mid)
	k.prism(Vector3.ZERO, r, r_mid, from.distance_to(mid) + 0.03, sides, MeshKit.MAT_BARK, -1, false)
	k.xf = MeshKit.along(mid, to)
	k.prism(Vector3.ZERO, r_mid, r_end, mid.distance_to(to), sides, MeshKit.MAT_BARK, -1, false)
	if depth <= 0:
		return
	for j in 2 + rng.randi() % 2:
		var t := rng.randf_range(0.3, 0.95)
		var at := from.lerp(mid, t * 2.0) if t < 0.5 else mid.lerp(to, t * 2.0 - 1.0)
		var side := Vector3(rng.randf_range(-1, 1), rng.randf_range(0.1, 0.9), rng.randf_range(-1, 1))
		_twig(k, rng, at, (dir2 + side).normalized(), length * rng.randf_range(0.38, 0.6),
			maxf(lerpf(r, r_end, t) * 0.6, TWIG_R), depth - 1)


## Eyes and a mouth cut into the trunk's front, red sap running from them:
## small dark and red blocks just proud of the bark.
func _carve_face(k: MeshKit, pts: Array[Vector3]) -> void:
	var px := CameraController.SPRITE_PIXEL
	var y := minf(1.7, pts[1].y * 0.9)
	var t := y / maxf(pts[1].y, 0.01)
	# The bottom segment's flat front at that height (6 sides: a facet faces +z).
	var r := lerpf(trunk_radius * 1.25, trunk_radius * lerpf(1.0, 0.45, 1.0 / 3.0), t) * cos(PI / 6.0)
	var at := pts[0].lerp(pts[1], t) + Vector3(0, 0, r + 0.01)
	var dark := Color(0.12, 1 if pale_bark else 0, 0)
	var red := Color(1, 1, 1)
	# (In whole texels: eyes 2x2, a 4-wide mouth, 1-wide tears.)
	for sx: float in [-1.0, 1.0]:
		var eye := at + Vector3(sx * px * 2.0, 0, 0)
		k.tint = dark
		k.box(eye, Vector3(px * 2.0, px * 2.0, 0.05), MeshKit.MAT_BARK)
		k.tint = red
		k.box(eye + Vector3(sx * px * 0.5, -px * 3.0, 0.005), Vector3(px, px * 4.0, 0.05), MeshKit.MAT_BARK)
	var mouth := at + Vector3(0, -px * 6.0, 0)
	k.tint = dark
	k.box(mouth, Vector3(px * 4.0, px * 1.5, 0.05), MeshKit.MAT_BARK)
	k.tint = red
	k.box(mouth + Vector3(-px * 1.0, -px * 2.2, 0.005), Vector3(px, px * 3.0, 0.05), MeshKit.MAT_BARK)
	k.box(mouth + Vector3(px * 1.0, -px * 2.8, 0.005), Vector3(px, px * 4.0, 0.05), MeshKit.MAT_BARK)


func _build_falling(cc: Vector3) -> void:
	if _falling == null:
		_falling = get_node_or_null("FallingLeaves") as CPUParticles3D
	if falling_leaves <= 0 or bare:
		if _falling:
			_falling.queue_free()
			_falling = null
		return
	if _falling == null:
		_falling = CPUParticles3D.new()
		_falling.name = "FallingLeaves"
		add_child(_falling)
	var p := _falling
	p.position = cc
	p.amount = falling_leaves
	p.lifetime = 7.0
	p.preprocess = 7.0
	p.local_coords = false
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	p.emission_box_extents = Vector3(crown_radius, crown_radius * 0.4, crown_radius)
	p.direction = Vector3(1, 0, 0.4)
	p.spread = 180.0
	p.gravity = Vector3(0, -0.3, 0)
	p.initial_velocity_min = 0.05
	p.initial_velocity_max = 0.3
	p.damping_min = 0.02
	p.damping_max = 0.08
	var q := QuadMesh.new()
	q.size = Vector2.ONE * CameraController.SPRITE_PIXEL * 2.0
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	m.roughness = 1.0
	q.material = m
	p.mesh = q
	var g := Gradient.new()
	g.offsets = PackedFloat32Array([0.0, 0.3, 0.6, 1.0])
	g.colors = PackedColorArray([Color(0.62, 0.17, 0.08), Color(0.84, 0.38, 0.11),
		Color(0.96, 0.62, 0.22), Color(0.45, 0.12, 0.07)])
	p.color_initial_ramp = g
	var fade := Curve.new()
	fade.add_point(Vector2(0.0, 1.0))
	fade.add_point(Vector2(0.85, 1.0))
	fade.add_point(Vector2(1.0, 0.0))
	p.scale_amount_curve = fade


func add_to_ground(g: GridGround) -> void:
	if trunk:
		g.add_solid_circle(map_point(Vector3.ZERO), trunk_radius * 1.4)
	else:
		g.add_solid_circle(map_point(crown_center()), crown_radius * 0.55)
