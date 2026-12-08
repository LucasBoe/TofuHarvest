@tool
class_name StonePillar
extends LevelProp
## A tall gothic pillar: square plinth, moulded base, a faceted shaft of
## fluted drums with rings, and a flared capital under an abacus slab.
## `broken` leaves a ragged stump instead.

@export var radius := 0.8:
	set(v):
		radius = v
		queue_rebuild()
@export var height := 9.0:
	set(v):
		height = v
		queue_rebuild()
@export_range(6, 24) var sides := 12:
	set(v):
		sides = v
		queue_rebuild()
## Rings around the shaft (evenly spaced).
@export_range(0, 4) var rings := 2:
	set(v):
		rings = v
		queue_rebuild()
@export var capital := true:
	set(v):
		capital = v
		queue_rebuild()
## 0 = whole; above it the shaft ends that fraction lower, broken off.
@export_range(0.0, 0.9) var broken := 0.0:
	set(v):
		broken = v
		queue_rebuild()
## A spire on the capital: a free-standing pier ends in a point.
@export var pinnacle := false:
	set(v):
		pinnacle = v
		queue_rebuild()
## Slender shafts clustered round the core (a gothic pier), this many.
@export_range(0, 8) var colonettes := 0:
	set(v):
		colonettes = v
		queue_rebuild()
@export var tint := Color.WHITE:
	set(v):
		tint = v
		queue_rebuild()


func _build(k: MeshKit) -> void:
	k.tint = tint
	var plinth := radius * 1.45
	k.box(Vector3(0, 0.35, 0), Vector3(plinth * 2.0, 0.7, plinth * 2.0), MeshKit.MAT_BLOCKS, MeshKit.MAT_SLAB)
	k.prism(Vector3(0, 0.7, 0), radius * 1.32, radius * 1.2, 0.32, sides, MeshKit.MAT_TRIM)
	k.prism(Vector3(0, 1.02, 0), radius * 1.12, radius * 1.04, 0.22, sides, MeshKit.MAT_TRIM)
	var shaft0 := 1.24
	var cap_h := 1.05 if capital else 0.0
	var top := height - cap_h
	if broken > 0.0:
		top = lerpf(shaft0 + 0.5, height, 1.0 - broken)
	k.prism(Vector3(0, shaft0, 0), radius, radius * 0.97, top - shaft0, sides, MeshKit.MAT_SHAFT,
		MeshKit.MAT_ROUGH, true, PI / sides)
	for i in colonettes:
		var a := TAU * (i + 0.5) / colonettes
		var at := Vector3(cos(a), 0, sin(a)) * radius * 0.92
		k.prism(at + Vector3.UP * shaft0, radius * 0.3, radius * 0.3, top - shaft0, 6, MeshKit.MAT_SHAFT, MeshKit.MAT_ROUGH)
	for i in rings:
		var y := lerpf(shaft0, height - cap_h, float(i + 1) / (rings + 1))
		if y < top - 0.3:
			var rr := radius * (1.26 if colonettes > 0 else 1.08)
			k.prism(Vector3(0, y - 0.12, 0), rr, rr, 0.24, sides, MeshKit.MAT_TRIM)
	if broken > 0.0:
		# Ragged top: a few chunks left standing on the stump.
		var rng := RandomNumberGenerator.new()
		rng.seed = hash(global_position) if is_inside_tree() else 1
		for i in 3:
			var a := rng.randf() * TAU
			var r := radius * 0.5
			k.box(Vector3(cos(a) * r, top + 0.15, sin(a) * r), Vector3(0.45, 0.3 + rng.randf() * 0.4, 0.4),
				MeshKit.MAT_ROUGH)
		return
	if capital:
		var r0 := radius * (1.22 if colonettes > 0 else 0.97)
		k.prism(Vector3(0, top, 0), r0, radius * 1.45, 0.7, sides, MeshKit.MAT_TRIM, -1, false, PI / sides)
		k.box(Vector3(0, top + 0.84, 0), Vector3(radius * 2.7, 0.28, radius * 2.7), MeshKit.MAT_TRIM, MeshKit.MAT_SLAB)
		if pinnacle:
			var y := top + 0.98
			k.box(Vector3(0, y + radius * 0.6, 0), Vector3(radius * 1.5, radius * 1.2, radius * 1.5), MeshKit.MAT_BLOCKS, MeshKit.MAT_SLAB)
			k.prism(Vector3(0, y + radius * 1.2, 0), radius * 0.9, 0.0, radius * 5.0, 8, MeshKit.MAT_TRIM, -1, false, PI / 8.0)
			for i in 4:
				var a := TAU * (i + 0.5) / 4.0
				var at := Vector3(cos(a), 0, sin(a)) * radius * 1.06 + Vector3.UP * (y + radius * 1.2)
				k.prism(at, radius * 0.18, 0.0, radius * 1.6, 4, MeshKit.MAT_TRIM, -1, false, PI * 0.25)


func add_to_ground(g: GridGround) -> void:
	var plinth := radius * 1.45
	var st := standing(height)
	g.add_solid_box(map_point(Vector3.ZERO), Vector2(plinth, plinth), map_angle(), st.x, st.y)
