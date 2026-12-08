@tool
class_name ReadingDesks
extends LevelProp
## A library's reading desks, all in one mesh: heavy tables (x, z, yaw in
## degrees; local) with an open book, a stack of tomes and candles burning
## (level_stone's lantern glass: they flicker), a stool before each; and
## tall iron candle stands (x, z, height). Solid.

@export var desks: PackedVector3Array = []:
	set(v):
		desks = v
		queue_rebuild()
@export var size := Vector2(1.8, 0.9):
	set(v):
		size = v
		queue_rebuild()
@export var stands: PackedVector3Array = []:
	set(v):
		stands = v
		queue_rebuild()
@export var desk_seed := 1:
	set(v):
		desk_seed = v
		queue_rebuild()
@export var tint := Color.WHITE:
	set(v):
		tint = v
		queue_rebuild()

const TOP := 0.82
const PAPER := Color(0.88, 0.82, 0.66)
const WAX := Color(0.86, 0.8, 0.62)
const FLAME := Color(1, 1, 0) # lantern glass: lit, no lead
## The candle flames (local), as last built: a level's mood lights them.
var candles := PackedVector3Array()

const BINDINGS: Array[Color] = [Color(0.45, 0.08, 0.07), Color(0.36, 0.2, 0.1), Color(0.14, 0.24, 0.15),
	Color(0.14, 0.15, 0.3), Color(0.52, 0.36, 0.14)]


func _desk_xf(d: Vector3) -> Transform3D:
	return Transform3D(Basis(Vector3.UP, deg_to_rad(d.z)), Vector3(d.x, 0, d.y))


func _build(k: MeshKit) -> void:
	candles.clear()
	var rng := RandomNumberGenerator.new()
	rng.seed = desk_seed
	var W := MeshKit.MAT_WOOD
	var hx := size.x * 0.5
	var hz := size.y * 0.5
	for d in desks:
		k.xf = _desk_xf(d)
		k.tint = tint
		k.box(Vector3(0, TOP - 0.04, 0), Vector3(size.x, 0.08, size.y), W)
		for sx: float in [-1.0, 1.0]:
			for sz: float in [-1.0, 1.0]:
				k.box(Vector3(sx * (hx - 0.1), (TOP - 0.08) * 0.5, sz * (hz - 0.08)), Vector3(0.07, TOP - 0.08, 0.07), W)
		k.box(Vector3(0, 0.2, 0), Vector3(size.x - 0.26, 0.05, 0.05), W)
		# The stool before it.
		k.box(Vector3(rng.randf_range(-0.3, 0.3), 0.45, hz + 0.45), Vector3(0.5, 0.08, 0.4), W)
		for lx: float in [-0.17, 0.17]:
			k.box(Vector3(lx, 0.2, hz + 0.45), Vector3(0.05, 0.4, 0.3), W)
		# An open book (pages, the spine's shadow), tomes stacked, candles.
		var bx := rng.randf_range(-hx * 0.4, hx * 0.2)
		k.tint = PAPER
		k.box(Vector3(bx, TOP + 0.02, 0.06), Vector3(0.62, 0.04, 0.42), MeshKit.MAT_CLOTH)
		k.tint = Color(0.3, 0.2, 0.12)
		k.box(Vector3(bx, TOP + 0.045, 0.06), Vector3(0.05, 0.01, 0.42), MeshKit.MAT_CLOTH)
		var sx2 := hx - 0.3 if bx < 0.0 else -hx + 0.3
		var y := TOP
		for i in rng.randi_range(2, 4):
			var th := rng.randf_range(0.07, 0.12)
			k.tint = BINDINGS[rng.randi() % BINDINGS.size()]
			k.box(Vector3(sx2 + rng.randf_range(-0.04, 0.04), y + th * 0.5, -0.1 + rng.randf_range(-0.04, 0.04)),
				Vector3(0.36, th, 0.27), MeshKit.MAT_CLOTH)
			y += th
		for c in rng.randi_range(1, 2):
			var cx := rng.randf_range(-hx + 0.2, hx - 0.2)
			_candle(k, Vector3(cx, TOP, -hz + 0.18), rng.randf_range(0.14, 0.26))
	for s in stands:
		k.xf = Transform3D(Basis(), Vector3(s.x, 0, s.y))
		k.tint = tint
		k.prism(Vector3.ZERO, 0.22, 0.12, 0.1, 6, MeshKit.MAT_IRON)
		k.prism(Vector3(0, 0.1, 0), 0.035, 0.035, s.z - 0.1, 6, MeshKit.MAT_IRON, -1, false)
		k.box(Vector3(0, s.z, 0), Vector3(0.7, 0.05, 0.06), MeshKit.MAT_IRON)
		for x: float in [-0.32, 0.0, 0.32]:
			_candle(k, Vector3(x, s.z + 0.025 + (0.08 if x == 0.0 else 0.0), 0), 0.22)
	k.xf = Transform3D.IDENTITY


## A candle on its holder: wax a texel wide, a flame a texel and a half.
func _candle(k: MeshKit, at: Vector3, h: float) -> void:
	k.tint = Color.WHITE
	k.prism(at, 0.08, 0.06, 0.03, 6, MeshKit.MAT_METAL)
	k.tint = WAX
	k.box(at + Vector3(0, 0.03 + h * 0.5, 0), Vector3(0.09, h, 0.09), MeshKit.MAT_CLOTH)
	k.tint = FLAME
	k.box(at + Vector3(0, 0.03 + h + 0.07, 0), Vector3(0.09, 0.14, 0.09), MeshKit.MAT_GLASS)
	candles.append(k.xf * (at + Vector3(0, 0.03 + h + 0.07, 0)))


func add_to_ground(g: GridGround) -> void:
	var st := standing(2.0)
	for d in desks:
		g.add_solid_box(map_point(Vector3(d.x, 0, d.y)), Vector2(size.x * 0.5, size.y * 0.5 + 0.2), map_angle() + deg_to_rad(d.z), st.x, st.y)
	for s in stands:
		g.add_solid_circle(map_point(Vector3(s.x, 0, s.y)), 0.3, st.x, st.y)
