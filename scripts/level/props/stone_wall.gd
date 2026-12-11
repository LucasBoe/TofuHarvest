@tool
class_name StoneWall
extends LevelProp
## A straight stretch of ashlar wall along local x, centered on the node,
## standing on the ground: a plinth course at the foot, pilasters at
## intervals, a moulded cornice and coping on top.

## Length (x), height, thickness (z).
@export var size := Vector3(10, 7, 1):
	set(v):
		size = v
		queue_rebuild()
## Pilasters this far apart (0: none).
@export var pilaster_every := 3.5:
	set(v):
		pilaster_every = v
		queue_rebuild()
@export var cornice := true:
	set(v):
		cornice = v
		queue_rebuild()
## The pilasters as buttresses: deep, in two stages with sloped tops,
## standing out from the front (local +z) - a retaining wall's.
@export var buttresses := false:
	set(v):
		buttresses = v
		queue_rebuild()
## Ragged, broken top (0..1: how deep the breaks go).
@export_range(0.0, 1.0) var ruin := 0.0:
	set(v):
		ruin = v
		queue_rebuild()
## A crenellated parapet on top, carried out over a row of corbels (a
## castle wall's, a tower's): merlons this wide (0: none - the cornice). A
## broken top (ruin) keeps merlons on its whole stretches.
@export var battlements := 0.0:
	set(v):
		battlements = v
		queue_rebuild()
## Off: no footprint - a stretch over a doorway, or a retaining wall's
## face the player never reaches.
@export var solid := true
@export var tint := Color.WHITE:
	set(v):
		tint = v
		queue_rebuild()


func _build(k: MeshKit) -> void:
	k.tint = tint
	var t := size.z
	var h := size.y
	if ruin > 0.0:
		# Broken top: the wall in segments of falling height.
		var rng := RandomNumberGenerator.new()
		rng.seed = int(size.x * 100.0) + int(h * 7.0)
		var n := maxi(1, ceili(size.x / 0.9))
		var w := size.x / n
		for i in n:
			var sh := h * (1.0 - ruin * rng.randf() * rng.randf() * 1.6)
			sh = maxf(sh, 0.6)
			var x := -size.x * 0.5 + (i + 0.5) * w
			k.box(Vector3(x, sh * 0.5, 0), Vector3(w, sh, t), MeshKit.MAT_BLOCKS, MeshKit.MAT_ROUGH)
			if battlements > 0.0 and i % 2 == 0 and sh > h - 0.4:
				k.box(Vector3(x, sh + 0.35, 0), Vector3(minf(battlements, w * 0.8), 0.7, t), MeshKit.MAT_BLOCKS, MeshKit.MAT_SLAB)
	else:
		k.box(Vector3(0, h * 0.5, 0), Vector3(size.x, h, t), MeshKit.MAT_BLOCKS)
	k.box(Vector3(0, 0.3, 0), Vector3(size.x + 0.1, 0.6, t + 0.24), MeshKit.MAT_TRIM, MeshKit.MAT_SLAB)
	if pilaster_every > 0.0:
		var n := floori(size.x / pilaster_every)
		for i in n + 1:
			var x := -size.x * 0.5 + (size.x - n * pilaster_every) * 0.5 + i * pilaster_every
			if absf(x) > size.x * 0.5 - 0.3:
				continue
			var ph := h - 0.5 if ruin == 0.0 else h * (1.0 - ruin * 0.5)
			if buttresses:
				buttress(k, x, t * 0.5, 0.0, ph - 0.3, clampf(ph * 0.16, 0.6, 1.3))
			else:
				k.box(Vector3(x, ph * 0.5, 0), Vector3(0.48, ph, t + 0.3), MeshKit.MAT_BLOCKS, MeshKit.MAT_SLAB)
	if battlements > 0.0 and ruin == 0.0:
		_battlements(k, t, h)
	elif cornice and ruin == 0.0:
		k.box(Vector3(0, h - 0.2, 0), Vector3(size.x + 0.12, 0.4, t + 0.24), MeshKit.MAT_TRIM)
		k.box(Vector3(0, h + 0.1, 0), Vector3(size.x + 0.1, 0.2, t + 0.1), MeshKit.MAT_SLAB)


## Corbels stepping out under both faces, the parapet they carry (standing
## out OVERHANG either side) and the merlons on it, from h - 0.8 up to h + 1.
const OVERHANG := 0.25

func _battlements(k: MeshKit, t: float, h: float) -> void:
	var nc := maxi(2, roundi(size.x / 0.62))
	var pitch := size.x / nc
	for i in nc:
		var x := -size.x * 0.5 + (i + 0.5) * pitch
		for side in [-1.0, 1.0]:
			k.box(Vector3(x, h - 0.5, side * (t * 0.5 + 0.06)), Vector3(0.24, 0.3, 0.12), MeshKit.MAT_TRIM)
			k.box(Vector3(x, h - 0.27, side * (t * 0.5 + OVERHANG * 0.5)), Vector3(0.24, 0.16, OVERHANG), MeshKit.MAT_TRIM)
	var pt := t + OVERHANG * 2.0
	k.box(Vector3(0, h + 0.0, 0), Vector3(size.x + OVERHANG, 0.5, pt), MeshKit.MAT_BLOCKS, MeshKit.MAT_SLAB)
	var nm := maxi(1, roundi(size.x / (battlements * 1.75)))
	var gap := size.x / nm
	for i in nm:
		var x := -size.x * 0.5 + (i + 0.5) * gap
		k.box(Vector3(x, h + 0.6, 0), Vector3(battlements, 0.7, pt), MeshKit.MAT_BLOCKS, MeshKit.MAT_SLAB)


## A two-stage buttress against a wall face at local z = `face` (facing +z),
## centered on x, from y0 up to y0 + h, standing `depth` out at its foot;
## the stages' tops slope back into the wall (in k's current frame).
static func buttress(k: MeshKit, x: float, face: float, y0: float, h: float, depth: float) -> void:
	var d2 := depth * 0.55
	var h1 := h * 0.5
	var f := -face # (profile u runs along -z)
	var outline := PackedVector2Array([
		Vector2(f - depth, y0), Vector2(f + 0.05, y0), Vector2(f + 0.05, y0 + h),
		Vector2(f - d2, y0 + h - d2 * 0.9), Vector2(f - d2, y0 + h1 + (depth - d2)),
		Vector2(f - depth, y0 + h1)])
	var old := k.xf
	k.xf = old * Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3.ZERO)
	k.extrude(outline, x - 0.45, x + 0.45, MeshKit.MAT_BLOCKS, MeshKit.MAT_BLOCKS)
	k.xf = old


func add_to_ground(g: GridGround) -> void:
	if not solid:
		return
	var st := standing(size.y)
	g.add_solid_box(map_point(Vector3.ZERO), Vector2(size.x * 0.5, size.z * 0.5 + 0.25), map_angle(), st.x, st.y)
	if buttresses and pilaster_every > 0.0:
		# The strip the buttresses stand in.
		var d := clampf(size.y * 0.16, 0.6, 1.3)
		g.add_solid_box(map_point(Vector3(0, 0, size.z * 0.5 + d * 0.5)), Vector2(size.x * 0.5, d * 0.5), map_angle(), st.x, st.y)
