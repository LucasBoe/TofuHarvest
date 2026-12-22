@tool
class_name CastleTower
extends LevelProp
## A massive square tower of ashlar, centered on the node and standing on
## the ground. It has a stepped plinth, clasping buttresses at its corners
## that step back in two stages, and string courses between its storeys.
## Tall lancet windows, lit warm or dark at random, sit on the faces in
## `faces`, and a crenellated parapet on corbels runs round the top. A big
## tower also gets a band of blind arcading under the corbels, pinnacles on
## its buttresses and at the parapet's corners. Small, without buttresses or
## windows, it makes a turret or a stout pier.

## Footprint (x, z) and the body's height (y); the parapet stands on top.
@export var size := Vector3(5, 20, 5):
	set(v):
		size = v
		queue_rebuild()
## How far the body goes on down below the node: its foundations, down to
## lower ground (a tower on a terrace's edge rising from the ground below).
@export var foot := 0.0:
	set(v):
		foot = v
		queue_rebuild()
@export var buttresses := true:
	set(v):
		buttresses = v
		queue_rebuild()
## How far the buttresses stand out at their foot.
@export var buttress_depth := 1.1:
	set(v):
		buttress_depth = v
		queue_rebuild()
## How high the buttresses reach, as a share of the height.
@export_range(0.1, 1.0) var buttress_height := 0.55:
	set(v):
		buttress_height = v
		queue_rebuild()
## Window rows and string courses this far apart.
@export var storey := 5.0:
	set(v):
		storey = v
		queue_rebuild()
## The lowest row of windows' sill; the string courses start a metre below it.
## Keep it above anything set against the faces, such as a big window.
@export var windows_from := 6.0:
	set(v):
		windows_from = v
		queue_rebuild()
## The lowest string course (< 0: a metre under the lowest windows). Keep
## courses clear of windows set on the faces from outside (GothicWindow).
@export var courses_from := -1.0:
	set(v):
		courses_from = v
		queue_rebuild()
@export var window_width := 0.7:
	set(v):
		window_width = v
		queue_rebuild()
## How many windows are lit (0..1).
@export_range(0.0, 1.0) var lit := 0.5:
	set(v):
		lit = v
		queue_rebuild()
@export var window_seed := 1:
	set(v):
		window_seed = v
		queue_rebuild()
## The faces with windows.
@export_flags("Front (+z)", "Right (+x)", "Back (-z)", "Left (-x)") var faces := 1:
	set(v):
		faces = v
		queue_rebuild()
## The merlons' width (0: a plain coping, no parapet).
@export var battlements := 0.7:
	set(v):
		battlements = v
		queue_rebuild()
## A pitched slate cap above the crown, tapering to a bronze finial.
@export_range(0.0, 20.0) var spire_height := 0.0:
	set(v):
		spire_height = v
		queue_rebuild()
@export var solid := true
@export var tint := Color.WHITE:
	set(v):
		tint = v
		queue_rebuild()

## How far the parapet stands out over the corbels.
const OVERHANG := 0.3
const MERLON_DEPTH := 0.45
const BUTTRESS_WIDTH := 0.9
## The blind arcade's height under the corbels.
const ARCADE := 2.0


## A big tower (tall and broad enough) wears the finer crown: arcading,
## pinnacles.
func _grand() -> bool:
	return battlements > 0.0 and size.y >= 12.0 and minf(size.x, size.z) >= 3.5


func _build(k: MeshKit) -> void:
	k.tint = tint
	var h := size.y
	var f := -foot
	k.box(Vector3(0, (h + f) * 0.5, 0), Vector3(size.x, h - f, size.z), MeshKit.MAT_BLOCKS)
	if foot > 0.0:
		# A battered foot: two broad steps, the foundations' spread.
		k.box(Vector3(0, f + 0.6, 0), Vector3(size.x + 1.2, 1.2, size.z + 1.2), MeshKit.MAT_BLOCKS, MeshKit.MAT_SLAB)
		k.box(Vector3(0, f + 2.0, 0), Vector3(size.x + 0.6, 1.6, size.z + 0.6), MeshKit.MAT_BLOCKS, MeshKit.MAT_SLAB)
	else:
		k.box(Vector3(0, 0.3, 0), Vector3(size.x + 0.5, 0.6, size.z + 0.5), MeshKit.MAT_TRIM, MeshKit.MAT_SLAB)
		k.box(Vector3(0, 0.85, 0), Vector3(size.x + 0.24, 0.5, size.z + 0.24), MeshKit.MAT_BLOCKS, MeshKit.MAT_SLAB)
	var y := courses_from if courses_from >= 0.0 else windows_from - 1.0
	while y < h - 1.6:
		if y > 1.4:
			k.box(Vector3(0, y, 0), Vector3(size.x + 0.14, 0.2, size.z + 0.14), MeshKit.MAT_TRIM, MeshKit.MAT_SLAB)
		y += storey
	var rng := RandomNumberGenerator.new()
	rng.seed = window_seed
	var old := k.xf
	for i in 4:
		var hw := (size.x if i % 2 == 0 else size.z) * 0.5
		var hd := (size.z if i % 2 == 0 else size.x) * 0.5
		k.xf = old * Transform3D(Basis(Vector3.UP, i * PI * 0.5), Vector3.ZERO)
		if buttresses:
			for sx in [-1.0, 1.0]:
				var bx: float = sx * (hw - BUTTRESS_WIDTH * 0.5)
				var bh := (h - f) * buttress_height
				StoneWall.buttress(k, bx, hd, f, bh, buttress_depth)
				if _grand():
					_pinnacle(k, Vector3(bx, f + bh - buttress_depth * 0.5, hd + buttress_depth * 0.28), 0.5)
		if faces & (1 << i):
			_windows(k, hw, hd, h, rng)
		_crown_face(k, hw, hd, h, i % 2 == 1)
		if _grand():
			_arcade(k, hw, hd, h)
			_pinnacle(k, Vector3(hw + OVERHANG - 0.3, h + 0.25, hd + OVERHANG - 0.3), 0.66)
	k.xf = old
	if battlements > 0.0:
		k.box(Vector3(0, h, 0), Vector3(size.x + OVERHANG * 2.0, 0.5, size.z + OVERHANG * 2.0), MeshKit.MAT_BLOCKS, MeshKit.MAT_SLAB)
	else:
		k.box(Vector3(0, h + 0.1, 0), Vector3(size.x + 0.2, 0.2, size.z + 0.2), MeshKit.MAT_TRIM, MeshKit.MAT_SLAB)
	if spire_height > 0.0:
		_spire(k, h)


func _spire(k: MeshKit, h: float) -> void:
	var half := Vector2(size.x, size.z) * 0.5 + Vector2.ONE * 0.35
	var base := h + 0.17
	var tip := Vector3(0, base + spire_height, 0)
	var eaves := [
		Vector3(-half.x, base, half.y), Vector3(half.x, base, half.y),
		Vector3(half.x, base, -half.y), Vector3(-half.x, base, -half.y),
	]
	k.box(Vector3(0, base, 0), Vector3(half.x * 2.0, 0.18, half.y * 2.0), MeshKit.MAT_SLATE, MeshKit.MAT_SLAB)
	for i in eaves.size():
		var a: Vector3 = eaves[i]
		var b: Vector3 = eaves[(i + 1) % eaves.size()]
		var width := a.distance_to(b)
		var slope := ((a + b) * 0.5).distance_to(tip)
		var normal := (b - a).cross(tip - a).normalized()
		k.tri(a, b, tip, Vector2(0, slope), Vector2(width, slope), Vector2(width * 0.5, 0), normal, MeshKit.MAT_SLATE)
	k.prism(tip - Vector3.UP * 0.22, 0.16, 0.1, 0.7, 8, MeshKit.MAT_METAL)
	k.prism(tip + Vector3.UP * 0.48, 0.11, 0.0, 0.38, 8, MeshKit.MAT_METAL)


## Rows of lancets on the face at local z = hd (in k's frame), between the
## buttresses, from `windows_from` up as far as they fit under the corbels.
func _windows(k: MeshKit, hw: float, hd: float, h: float, rng: RandomNumberGenerator) -> void:
	var w := window_width
	var spring := storey * 0.42
	var apex := spring + w * sin(PI / 3.0)
	var ow := w + 0.36
	var span := hw * 2.0 - (BUTTRESS_WIDTH * 2.0 + 0.6 if buttresses else 0.8)
	var n := maxi(1, floori(span / 2.2))
	var frame := k.xf
	var sill := windows_from
	var under := h - (ARCADE + 1.0 if _grand() else 1.4)
	while sill + apex + 0.6 < under:
		for j in n:
			var x := -span * 0.5 + (j + 0.5) * span / n
			k.xf = frame * Transform3D(Basis(), Vector3(x, sill, hd))
			k.extrude(GothicPortal.framed(ow, apex + 0.22, w, spring), -0.03, 0.14, MeshKit.MAT_TRIM, MeshKit.MAT_TRIM, false)
			var glass := PackedVector2Array([Vector2(-w * 0.5, 0)])
			glass.append_array(GothicPortal.arch(w, spring))
			glass.append(Vector2(w * 0.5, 0))
			k.tint = Color(1, 1, 1) if rng.randf() < lit else Color(0, 0, 1)
			k.extrude(glass, 0.03, 0.03, MeshKit.MAT_GLASS, -1, false)
			k.tint = tint
			k.box(Vector3(0, -0.08, 0.1), Vector3(ow + 0.16, 0.16, 0.24), MeshKit.MAT_TRIM, MeshKit.MAT_SLAB)
		sill += storey
	k.xf = frame


## The corbels under the parapet on one face and its merlons. The sides
## leave the corners to the front and back (so no two merlons share faces).
func _crown_face(k: MeshKit, hw: float, hd: float, h: float, side: bool) -> void:
	if battlements <= 0.0:
		return
	var inner := hw - 0.3
	var nc := maxi(2, roundi(inner * 2.0 / 0.62))
	var pitch := inner * 2.0 / nc
	for i in nc:
		var x := -inner + (i + 0.5) * pitch
		k.box(Vector3(x, h - 0.5, hd + 0.06), Vector3(0.24, 0.3, 0.12), MeshKit.MAT_TRIM)
		k.box(Vector3(x, h - 0.33, hd + OVERHANG * 0.5), Vector3(0.24, 0.16, OVERHANG), MeshKit.MAT_TRIM)
	var outer := hw + OVERHANG
	var nm := maxi(2, roundi(outer * 2.0 / (battlements * 1.75)) + 1)
	var step := (outer * 2.0 - battlements) / (nm - 1)
	for i in nm:
		if side and (i == 0 or i == nm - 1):
			continue
		var x := -outer + battlements * 0.5 + i * step
		k.box(Vector3(x, h + 0.6, hd + OVERHANG - MERLON_DEPTH * 0.5), Vector3(battlements, 0.7, MERLON_DEPTH), MeshKit.MAT_BLOCKS, MeshKit.MAT_SLAB)


## A row of blind pointed arches in relief under the corbels, on the face at
## local z = hd, their backs in shade.
func _arcade(k: MeshKit, hw: float, hd: float, h: float) -> void:
	var inner := hw - 0.35
	var n := maxi(2, roundi(inner * 2.0 / 0.8))
	var pitch := inner * 2.0 / n
	var w := pitch - 0.22
	var top := h - 0.72
	var spring := ARCADE - w * sin(PI / 3.0) - 0.16
	var frame := k.xf
	for j in n:
		var x := -inner + (j + 0.5) * pitch
		k.xf = frame * Transform3D(Basis(), Vector3(x, top - ARCADE, hd))
		k.extrude(GothicPortal.framed(pitch, ARCADE, w, spring), 0.0, 0.09, MeshKit.MAT_TRIM, MeshKit.MAT_TRIM, false)
		var back := PackedVector2Array([Vector2(-w * 0.5, 0)])
		back.append_array(GothicPortal.arch(w, spring))
		back.append(Vector2(w * 0.5, 0))
		k.tint = tint * Color(0.5, 0.52, 0.56)
		k.extrude(back, 0.015, 0.015, MeshKit.MAT_BLOCKS, -1, false)
		k.tint = tint
	k.xf = frame
	k.box(Vector3(0, top - ARCADE - 0.08, hd + 0.06), Vector3(inner * 2.0 + 0.2, 0.16, 0.14), MeshKit.MAT_TRIM, MeshKit.MAT_SLAB)


## A pinnacle `s` broad standing at `at`: a little square shaft, a spire.
func _pinnacle(k: MeshKit, at: Vector3, s: float) -> void:
	k.box(at + Vector3.UP * s * 1.1, Vector3(s, s * 2.2, s), MeshKit.MAT_BLOCKS, MeshKit.MAT_TRIM)
	k.box(at + Vector3.UP * s * 2.2, Vector3(s + 0.12, 0.12, s + 0.12), MeshKit.MAT_TRIM, MeshKit.MAT_SLAB)
	k.prism(at + Vector3.UP * (s * 2.2 + 0.06), s * 0.62, 0.0, s * 3.2, 4, MeshKit.MAT_TRIM, -1, false, PI * 0.25)


func add_to_ground(g: GridGround) -> void:
	if not solid:
		return
	var st := standing(size.y)
	st.x -= foot
	var e := 0.25 + (buttress_depth * 0.5 if buttresses else 0.0)
	g.add_solid_box(map_point(Vector3.ZERO), Vector2(size.x * 0.5 + e, size.z * 0.5 + e), map_angle(), st.x, st.y)
