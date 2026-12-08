@tool
class_name Pond
extends LevelProp
## A pond: the water itself is painted by the floor under it (PavedFloor
## finds ponds in group &"pond": depth, ripples, lily pads), this prop adds
## mossy rim stones round its ragged shore - boulders and fallen cut blocks,
## half sunk - and keeps the player out of the water. An oval, `radius`
## across x and z (world axes: the pond doesn't turn).

@export var radius := Vector2(5.0, 3.6):
	set(v):
		radius = v
		queue_rebuild()
@export var pond_seed := 1:
	set(v):
		pond_seed = v
		queue_rebuild()
@export_range(0, 60) var rim_stones := 26:
	set(v):
		rim_stones = v
		queue_rebuild()
## Gaps in the rim (angles in degrees, 0 = +x, 90 = +z) where paths reach
## the water.
@export var gaps: PackedFloat32Array = []:
	set(v):
		gaps = v
		queue_rebuild()
@export var tint := Color.WHITE:
	set(v):
		tint = v
		queue_rebuild()


func _ready() -> void:
	add_to_group(&"pond")
	super._ready()


func _in_gap(a: float) -> bool:
	for g in gaps:
		if absf(angle_difference(a, deg_to_rad(g))) < 0.28:
			return true
	return false


func _build(k: MeshKit) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = pond_seed
	var n := rim_stones
	for i in n:
		var a := TAU * (i + rng.randf_range(-0.3, 0.3)) / maxf(n, 1)
		if _in_gap(a):
			continue
		var out := 1.0 + rng.randf_range(0.0, 0.12)
		var at := Vector3(cos(a) * radius.x * out, 0, sin(a) * radius.y * out)
		var s := rng.randf_range(0.45, 0.9)
		k.tint = tint * rng.randf_range(0.85, 1.05)
		var tilt := Basis(Vector3.RIGHT, rng.randf_range(-0.15, 0.15)) * Basis(Vector3.BACK, rng.randf_range(-0.15, 0.15))
		k.xf = Transform3D(Basis(Vector3.UP, rng.randf() * TAU) * tilt, at + Vector3.DOWN * s * 0.2)
		if rng.randf() < 0.55:
			k.prism(Vector3.ZERO, s * 0.55, s * 0.45, s * 0.4, 7, MeshKit.MAT_ROUGH, -1, false)
			k.prism(Vector3.UP * s * 0.4, s * 0.45, s * 0.22, s * 0.3, 7, MeshKit.MAT_ROUGH, -1, true, 0.3)
		else:
			k.box(Vector3(0, s * 0.3, 0), Vector3(s * rng.randf_range(1.1, 1.7), s * 0.6, s * 0.8), MeshKit.MAT_BLOCKS, MeshKit.MAT_ROUGH)
	k.xf = Transform3D.IDENTITY


func add_to_ground(g: GridGround) -> void:
	# The water: circles along its long axis, each as wide as the oval there.
	var c := map_point(Vector3.ZERO)
	var along_x := radius.x >= radius.y
	var big := maxf(radius.x, radius.y)
	var small := minf(radius.x, radius.y)
	var steps := ceili(big / 0.4)
	for i in range(-steps, steps + 1):
		var t := float(i) / steps
		var r := small * sqrt(maxf(0.0, 1.0 - t * t)) * 0.92
		if r < 0.2:
			continue
		g.add_solid_circle(c + (Vector2(t * big, 0) if along_x else Vector2(0, t * big)), r)
