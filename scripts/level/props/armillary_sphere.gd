@tool
class_name ArmillarySphere
extends LevelProp
## A great armillary sphere on a stepped stone pedestal: a bronze cradle
## holds a fixed meridian ring and a broad horizon band; inside them the
## sphere's own rings (equator, tropics, colures), the ecliptic with the sun
## riding on it and a parchment globe inked with lands turn slowly about the
## tilted pole, each at its own pace - the ecliptic against the rest (child
## meshes: three more draws). Solid.

@export var radius := 1.4:
	set(v):
		radius = v
		queue_rebuild()
## The stone pedestal's height.
@export var pedestal := 1.4:
	set(v):
		pedestal = v
		queue_rebuild()
## Radians per second about the pole: the sphere's rings, the ecliptic and
## its sun (the other way), the globe.
@export var turn_speed := 0.12
@export var ecliptic_speed := -0.07
@export var globe_speed := 0.25
@export var tint := Color.WHITE:
	set(v):
		tint = v
		queue_rebuild()

const GLOBE := Color(0.72, 0.6, 0.4)
const INK := Color(0.36, 0.27, 0.16)
const SUN := Color(1.0, 0.78, 0.42)
const TILT := deg_to_rad(28.0)
## The globe's lands: inked patches at (latitude, longitude) degrees, `z`
## their size (the globe's radius = 1) - three of them, so its turning
## shows.
const LANDS: Array[Vector3] = [
	Vector3(38, 0, 0.55), Vector3(16, 18, 0.5), Vector3(-8, 8, 0.42), Vector3(-30, 24, 0.36),
	Vector3(42, 135, 0.6), Vector3(22, 156, 0.5), Vector3(48, 172, 0.42),
	Vector3(-22, 248, 0.5), Vector3(-2, 262, 0.38), Vector3(-40, 236, 0.34),
]

var _rings: MeshInstance3D
var _ecliptic: MeshInstance3D
var _globe: MeshInstance3D


func _center() -> Vector3:
	return Vector3(0, pedestal + 0.55 + radius * 1.12, 0)


func _build(k: MeshKit) -> void:
	k.tint = tint
	var B := MeshKit.MAT_BLOCKS
	var S := MeshKit.MAT_SLAB
	var M := MeshKit.MAT_METAL
	var t8 := PI / 8.0
	k.prism(Vector3.ZERO, 1.55, 1.55, 0.28, 8, B, S, true, t8)
	k.prism(Vector3(0, 0.28, 0), 1.2, 1.2, 0.26, 8, B, S, true, t8)
	k.prism(Vector3(0, 0.54, 0), 0.42, 0.3, pedestal - 0.7, 8, MeshKit.MAT_SHAFT, -1, false, t8)
	k.prism(Vector3(0, pedestal - 0.16, 0), 0.56, 0.56, 0.16, 8, MeshKit.MAT_TRIM, S, true, t8)
	# The bronze cradle: a stem, four claws up to the horizon band, the
	# meridian ring standing in it.
	var c := _center()
	var r := radius * 1.12
	k.prism(Vector3(0, pedestal, 0), 0.3, 0.14, 0.55, 8, M)
	for i in 4:
		var a := TAU * (i + 0.5) / 4.0
		var top := c + Vector3(cos(a) * r, 0, sin(a) * r)
		var foot := Vector3(cos(a) * 0.25, pedestal + 0.3, sin(a) * 0.25)
		k.xf = MeshKit.along(foot, top)
		k.prism(Vector3.ZERO, 0.06, 0.05, foot.distance_to(top), 4, M, -1, false)
	k.xf = Transform3D.IDENTITY
	ring(k, c, r, Basis(), 28, 0.09, 0.14)
	ring(k, c, radius * 1.04, Basis(Vector3.RIGHT, PI * 0.5), 28, 0.06)
	_build_rings()


## The turning parts, round the tilted pole: the rings, the ecliptic (inside
## them, clear of them as they pass) with the sun, the globe.
func _build_rings() -> void:
	var M := MeshKit.MAT_METAL
	var k := MeshKit.new()
	k.tint = tint
	ring(k, Vector3.ZERO, radius * 0.96, Basis(), 24, 0.05)
	ring(k, Vector3.ZERO, radius * 0.92, Basis(Vector3.RIGHT, PI * 0.5), 24, 0.04)
	ring(k, Vector3.ZERO, radius * 0.92, Basis(Vector3.FORWARD, PI * 0.5), 24, 0.04)
	ring(k, Vector3(0, radius * 0.6, 0), radius * 0.75, Basis(), 18, 0.035)
	ring(k, Vector3(0, -radius * 0.6, 0), radius * 0.75, Basis(), 18, 0.035)
	k.prism(Vector3(0, -radius * 1.04, 0), 0.05, 0.05, radius * 2.08, 6, M, -1, false)
	_rings = _part("Rings", k)
	# The ecliptic, a broad band tilted off the equator, the sun on it.
	k = MeshKit.new()
	k.tint = tint
	var ecl := Basis(Vector3.RIGHT, deg_to_rad(23.5))
	var re := radius * 0.84
	ring(k, Vector3.ZERO, re, ecl, 24, 0.05, 0.1)
	var sun := ecl * Vector3(cos(0.6) * re, 0, sin(0.6) * re)
	k.tint = SUN
	k.prism(sun - Vector3(0, 0.12, 0), 0.12, 0.12, 0.24, 6, MeshKit.MAT_GLOW)
	_ecliptic = _part("Ecliptic", k)
	# The globe: latitude bands of parchment, the lands inked on.
	k = MeshKit.new()
	var g := radius * 0.42
	k.tint = GLOBE
	var n := 6
	for j in n:
		var y0 := -g + 2.0 * g * j / n
		var y1 := -g + 2.0 * g * (j + 1) / n
		k.prism(Vector3(0, y0, 0), sqrt(maxf(g * g - y0 * y0, 0.0)) + 0.02, sqrt(maxf(g * g - y1 * y1, 0.0)) + 0.02,
			y1 - y0, 10, MeshKit.MAT_CLOTH, -1, false)
	k.tint = INK
	for l in LANDS:
		var lat := deg_to_rad(l.x)
		var lon := deg_to_rad(l.y)
		var up := Vector3(cos(lat) * cos(lon), sin(lat), cos(lat) * sin(lon))
		var east := Vector3(-sin(lon), 0, cos(lon))
		k.xf = Transform3D(Basis(east, up, east.cross(up)), up * (g + 0.02))
		k.box(Vector3.ZERO, Vector3(l.z * g, 0.025, l.z * g * 0.8), MeshKit.MAT_CLOTH)
	k.xf = Transform3D.IDENTITY
	_globe = _part("Globe", k)


## A turning part: child `part_name` (made the first time) with `k`'s mesh,
## at the sphere's middle on the tilted pole.
func _part(part_name: String, k: MeshKit) -> MeshInstance3D:
	var m := get_node_or_null(part_name) as MeshInstance3D
	if m == null:
		m = MeshInstance3D.new()
		m.name = part_name
		add_child(m)
	m.cast_shadow = cast_shadow
	m.mesh = k.commit()
	m.material_override = LevelMaterials.stone()
	m.position = _center()
	m.basis = Basis(Vector3.FORWARD, TILT)
	return m


func _process(delta: float) -> void:
	if Engine.is_editor_hint():
		return
	if _rings:
		_rings.rotate_object_local(Vector3.UP, turn_speed * delta)
	if _ecliptic:
		_ecliptic.rotate_object_local(Vector3.UP, ecliptic_speed * delta)
	if _globe:
		_globe.rotate_object_local(Vector3.UP, globe_speed * delta)


## A ring of `segs` straight bars round `center` in the plane of `b`'s x and
## z axes; `w` > 0: a broad band (that tall), else round bars `thick` thick.
static func ring(k: MeshKit, center: Vector3, r: float, b: Basis, segs: int, thick: float, w := 0.0) -> void:
	var old := k.xf
	for i in segs:
		var a0 := TAU * i / segs
		var a1 := TAU * (i + 1) / segs
		var p0 := center + b * Vector3(cos(a0) * r, 0, sin(a0) * r)
		var p1 := center + b * Vector3(cos(a1) * r, 0, sin(a1) * r)
		if w > 0.0:
			# A band: a flat box along the chord, upright in b.
			var mid := (p0 + p1) * 0.5
			var x := (p1 - p0).normalized()
			var y := b.y.normalized()
			k.xf = old * Transform3D(Basis(x, y, x.cross(y)), mid)
			k.box(Vector3.ZERO, Vector3(p0.distance_to(p1) + 0.02, w, thick), MeshKit.MAT_METAL)
		else:
			k.xf = old * MeshKit.along(p0, p1)
			k.prism(Vector3.ZERO, thick, thick, p0.distance_to(p1), 4, MeshKit.MAT_METAL, -1, false)
	k.xf = old


func add_to_ground(g: GridGround) -> void:
	var st := standing(3.0)
	g.add_solid_circle(map_point(Vector3.ZERO), 1.55, st.x, st.y)
