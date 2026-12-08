@tool
class_name Fountain
extends LevelProp
## A tiered stone fountain: an eight-sided basin of water, a column with a
## wide bowl and a small one above it, water spilling from each bowl's rim
## in thin streams (level_stone's water: rings on the pools, falling
## streaks). Solid.

@export var radius := 2.4:
	set(v):
		radius = v
		queue_rebuild()
@export var tint := Color.WHITE:
	set(v):
		tint = v
		queue_rebuild()

const RIM_H := 0.62
const RIM_T := 0.38


func _build(k: MeshKit) -> void:
	k.tint = tint
	var B := MeshKit.MAT_BLOCKS
	var T := MeshKit.MAT_TRIM
	var Wt := MeshKit.MAT_WATER
	# The basin: eight wall segments round the pool, a coping on top.
	var n := 8
	var step := TAU / n
	var edge := 2.0 * radius * tan(step * 0.5)
	var ri := radius - RIM_T * 0.5
	for i in n:
		var a := (i + 0.5) * step
		var c := Vector3(cos(a), 0, sin(a)) * ri
		k.xf = Transform3D(Basis(Vector3.UP, -a + PI * 0.5), c)
		k.box(Vector3(0, RIM_H * 0.5, 0), Vector3(edge, RIM_H, RIM_T), B, MeshKit.MAT_SLAB)
		k.box(Vector3(0, RIM_H + 0.06, 0.02), Vector3(edge + 0.06, 0.12, RIM_T + 0.14), T, MeshKit.MAT_SLAB)
	k.xf = Transform3D.IDENTITY
	k.disc(Vector3(0, RIM_H - 0.14, 0), radius - RIM_T, n, Wt)
	# The column and its bowls.
	var wl := RIM_H - 0.14
	k.prism(Vector3(0, wl, 0), 0.62, 0.5, 0.25, 8, T, -1, false, step * 0.5)
	k.prism(Vector3(0, wl + 0.25, 0), 0.36, 0.3, 0.75, 8, MeshKit.MAT_SHAFT, -1, false, step * 0.5)
	var b1 := wl + 1.0
	var r1 := radius * 0.5
	k.prism(Vector3(0, b1, 0), 0.32, r1, 0.4, 8, T, -1, false, step * 0.5)
	k.prism(Vector3(0, b1 + 0.4, 0), r1, r1, 0.1, 8, T, -1, false, step * 0.5)
	k.disc(Vector3(0, b1 + 0.44, 0), r1 - 0.06, 8, Wt)
	k.prism(Vector3(0, b1 + 0.44, 0), 0.2, 0.17, 0.75, 8, MeshKit.MAT_SHAFT, -1, false, step * 0.5)
	var b2 := b1 + 1.19
	var r2 := r1 * 0.45
	k.prism(Vector3(0, b2, 0), 0.17, r2, 0.24, 8, T, -1, false, step * 0.5)
	k.disc(Vector3(0, b2 + 0.22, 0), r2 - 0.04, 8, Wt)
	k.prism(Vector3(0, b2 + 0.22, 0), 0.1, 0.1, 0.3, 6, T)
	k.prism(Vector3(0, b2 + 0.52, 0), 0.16, 0.0, 0.32, 6, T, -1, false)
	# Water spilling over the bowls' rims (thin streams: the shader keeps
	# some lanes of the curtain only).
	k.prism(Vector3(0, b1 + 0.44, 0), r2 + 0.2, r2 + 0.02, b2 + 0.22 - (b1 + 0.44), 8, Wt, -1, false, step * 0.5)
	k.prism(Vector3(0, wl, 0), r1 + 0.32, r1 + 0.04, b1 + 0.46 - wl, 8, Wt, -1, false, step * 0.5)


func add_to_ground(g: GridGround) -> void:
	g.add_solid_circle(map_point(Vector3.ZERO), radius + 0.05)
