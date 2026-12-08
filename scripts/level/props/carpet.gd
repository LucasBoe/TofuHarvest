@tool
class_name Carpet
extends LevelProp
## Carpet runners on a floor, all in one mesh: each a rectangle (local x0,
## z0, x1, z1) of red cloth with a gilt border and a gilt motif - a tree
## of branching lines - repeated down its length. Not solid.

@export var runners: PackedVector4Array = []:
	set(v):
		runners = v
		queue_rebuild()
@export var color := Color(0.42, 0.06, 0.05):
	set(v):
		color = v
		queue_rebuild()
@export var border := Color(0.78, 0.52, 0.18):
	set(v):
		border = v
		queue_rebuild()
@export var motif_every := 2.6:
	set(v):
		motif_every = v
		queue_rebuild()

const PX := 0.09
const T := 0.02


func _build(k: MeshKit) -> void:
	var C := MeshKit.MAT_CLOTH
	for r in runners:
		var x0 := minf(r.x, r.z)
		var x1 := maxf(r.x, r.z)
		var z0 := minf(r.y, r.w)
		var z1 := maxf(r.y, r.w)
		var c := Vector3((x0 + x1) * 0.5, 0, (z0 + z1) * 0.5)
		var w := x1 - x0
		var l := z1 - z0
		# Long along z, else along x: work in a frame where it runs along z.
		var turned := w > l
		k.xf = Transform3D(Basis(Vector3.UP, PI * 0.5 if turned else 0.0), c)
		if turned:
			var t := w
			w = l
			l = t
		k.tint = color
		k.box(Vector3(0, T * 0.5, 0), Vector3(w, T, l), C)
		k.tint = border
		for sx: float in [-1.0, 1.0]:
			k.box(Vector3(sx * (w * 0.5 - PX * 1.5), T + 0.004, 0), Vector3(PX, 0.008, l - PX * 2.0), C)
		for sz: float in [-1.0, 1.0]:
			k.box(Vector3(0, T + 0.004, sz * (l * 0.5 - PX * 1.5)), Vector3(w - PX * 2.0, 0.008, PX), C)
		if motif_every <= 0.0 or w < 1.0:
			continue
		var n := maxi(1, floori(l / motif_every))
		for i in n:
			var z := -l * 0.5 + (i + 0.5) * l / n
			_tree(k, Vector3(0, T + 0.004, z), minf(w * 0.32, 0.9))
	k.xf = Transform3D.IDENTITY


## A gilt tree a texel wide: a trunk along z, branches forking off it.
func _tree(k: MeshKit, at: Vector3, s: float) -> void:
	var C := MeshKit.MAT_CLOTH
	k.box(at, Vector3(PX, 0.008, s * 2.0), C)
	for j in 3:
		var z := at.z - s * 0.8 + j * s * 0.55
		var bl := s * (0.9 - j * 0.2)
		for sx: float in [-1.0, 1.0]:
			# Branches: stepped diagonals, a texel at a time.
			var steps := maxi(1, floori(bl / PX))
			for q in steps:
				k.box(Vector3(at.x + sx * (q + 1) * PX, at.y, z - q * PX * 0.7), Vector3(PX, 0.008, PX), C)
	k.box(at + Vector3(0, 0, s * 1.05), Vector3(s * 0.7, 0.008, PX), C)
