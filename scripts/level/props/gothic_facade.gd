@tool
class_name GothicFacade
extends LevelProp
## A gothic building along local x, centered on the node, its front facing
## +z (the face at z = 0) and its body `depth` back: storeys of pointed
## windows - lit warm or dark at random - with string courses between them,
## buttresses between the bays crowned with pinnacles above the eaves,
## gables rising over some bays, chimneys, a steep slate roof and gable walls
## at the ends. Keep windows and buttresses clear of doors and the like set
## in front of it with `gaps`.

@export var length := 24.0:
	set(v):
		length = v
		queue_rebuild()
@export var depth := 8.0:
	set(v):
		depth = v
		queue_rebuild()
@export_range(1, 6) var storeys := 3:
	set(v):
		storeys = v
		queue_rebuild()
@export var storey_height := 4.2:
	set(v):
		storey_height = v
		queue_rebuild()
## Window bays this far apart; one is centered on local x = `bay_origin`.
@export var bay := 3.5:
	set(v):
		bay = v
		queue_rebuild()
@export var bay_origin := 0.0:
	set(v):
		bay_origin = v
		queue_rebuild()
@export var window_width := 1.1:
	set(v):
		window_width = v
		queue_rebuild()
## How many windows are lit (0..1).
@export_range(0.0, 1.0) var lit := 0.55:
	set(v):
		lit = v
		queue_rebuild()
@export var window_seed := 1:
	set(v):
		window_seed = v
		queue_rebuild()
## The ridge's height above the eaves.
@export var roof_height := 5.5:
	set(v):
		roof_height = v
		queue_rebuild()
@export var roof_tint := Color.WHITE:
	set(v):
		roof_tint = v
		queue_rebuild()
## Bays (counted from the one at `bay_origin`, negative to the left) with a
## gable rising through the eaves.
@export var gables: PackedInt32Array = []:
	set(v):
		gables = v
		queue_rebuild()
## Kept clear of windows and buttresses: (from x, to x, up to height).
@export var gaps: PackedVector3Array = []:
	set(v):
		gaps = v
		queue_rebuild()
## Columns of windows on each end wall (0: blank gable ends).
@export_range(0, 6) var end_windows := 0:
	set(v):
		end_windows = v
		queue_rebuild()
## The gaps also break the string courses (a tall window set in front).
@export var gaps_break_courses := false:
	set(v):
		gaps_break_courses = v
		queue_rebuild()
@export var buttresses := true:
	set(v):
		buttresses = v
		queue_rebuild()
## Plaster and timber framing on the front wall above the ground floor.
@export var timber_upper := false:
	set(v):
		timber_upper = v
		queue_rebuild()
@export_range(0, 6) var chimneys := 2:
	set(v):
		chimneys = v
		queue_rebuild()
@export var tint := Color.WHITE:
	set(v):
		tint = v
		queue_rebuild()
## Off: a shell over a hall built inside it (its own walls block the
## player; the shell is cut away while he is in there - CutawayZones).
@export var solid := true

const PROTRUDE := 0.8   # buttresses, at their foot
const BUTTRESS_W := 0.5


func _eave() -> float:
	return storeys * storey_height


## The bay centers (local x) that fit whole along the front.
func _bays() -> Array[float]:
	var out: Array[float] = []
	var k0 := ceili((-length * 0.5 + bay * 0.5 - bay_origin) / bay - 0.001)
	var k1 := floori((length * 0.5 - bay * 0.5 - bay_origin) / bay + 0.001)
	for k in range(k0, k1 + 1):
		out.append(bay_origin + k * bay)
	return out


## Where a string course at height `y` runs (from x, to x): the whole front,
## less the gaps reaching above it when they break the courses.
func _course_runs(y: float) -> Array[Vector2]:
	var runs: Array[Vector2] = [Vector2(-length * 0.5, length * 0.5)]
	if not gaps_break_courses:
		return runs
	for g in gaps:
		if g.z <= y:
			continue
		var next: Array[Vector2] = []
		for r in runs:
			if g.y <= r.x or g.x >= r.y:
				next.append(r)
				continue
			if g.x > r.x:
				next.append(Vector2(r.x, g.x))
			if g.y < r.y:
				next.append(Vector2(g.y, r.y))
		runs = next
	return runs


func _in_gap(x0: float, x1: float, y: float) -> bool:
	for g in gaps:
		if x1 > g.x and x0 < g.y and y < g.z:
			return true
	return false


func _build(k: MeshKit) -> void:
	k.tint = tint
	var e := _eave()
	var rng := RandomNumberGenerator.new()
	rng.seed = window_seed
	# The body, its plinth, the string courses, the cornice.
	k.box(Vector3(0, e * 0.5, -depth * 0.5), Vector3(length, e, depth), MeshKit.MAT_BLOCKS)
	k.box(Vector3(0, 0.35, -depth * 0.5 + 0.12), Vector3(length + 0.1, 0.7, depth + 0.24), MeshKit.MAT_TRIM, MeshKit.MAT_SLAB)
	for s in range(1, storeys):
		for run in _course_runs(s * storey_height):
			k.box(Vector3((run.x + run.y) * 0.5, s * storey_height, 0.06), Vector3(run.y - run.x, 0.22, 0.24), MeshKit.MAT_TRIM)
	k.box(Vector3(0, e - 0.2, -depth * 0.5 + 0.1), Vector3(length + 0.2, 0.4, depth + 0.4), MeshKit.MAT_TRIM)
	_roof(k, e)
	var bays := _bays()
	if timber_upper and storeys > 1:
		_timber_front(k, bays)
	# Windows: taller below, shorter up top.
	for s in storeys:
		var y0 := s * storey_height
		var apex := storey_height * (0.6 if s == 0 else (0.52 if s < storeys - 1 else 0.44))
		var sill := y0 + (0.95 if s == 0 else 0.75)
		for x in bays:
			var w := window_width * (1.0 if s < storeys - 1 else 0.8)
			if _in_gap(x - w * 0.5 - 0.3, x + w * 0.5 + 0.3, sill):
				continue
			var on := rng.randf() < lit
			_window(k, Vector3(x, sill, 0), w, apex, on)
	# Windows on the end walls, in the same storeys.
	if end_windows > 0:
		var old := k.xf
		for sx: float in [-1.0, 1.0]:
			k.xf = old * Transform3D(Basis(Vector3.UP, sx * PI * 0.5), Vector3(sx * length * 0.5, 0, -depth * 0.5))
			for s in storeys:
				var y0 := s * storey_height
				var apex := storey_height * (0.6 if s == 0 else (0.52 if s < storeys - 1 else 0.44))
				var w := window_width * (1.0 if s < storeys - 1 else 0.8)
				for j in end_windows:
					var x := -depth * 0.5 + (j + 0.5) * depth / end_windows
					_window(k, Vector3(x, y0 + (0.95 if s == 0 else 0.75), 0), w, apex, rng.randf() < lit)
		k.xf = old
	# Buttresses between the bays, at the ends too.
	if buttresses:
		var edges: Array[float] = []
		for x in bays:
			edges.append(x - bay * 0.5)
		if bays.size() > 0:
			edges.append(bays[-1] + bay * 0.5)
		for x in edges:
			if absf(x) > length * 0.5 - BUTTRESS_W * 0.4:
				x = signf(x) * (length * 0.5 - BUTTRESS_W * 0.5)
			if _in_gap(x - BUTTRESS_W * 0.5, x + BUTTRESS_W * 0.5, 0.5):
				continue
			_buttress(k, x, e)
	# Gables over chosen bays.
	for i in gables:
		var gx := bay_origin + i * bay
		if absf(gx) + bay * 0.5 <= length * 0.5 + 0.01:
			_gable(k, gx, e, rng)
	# Chimneys on the ridge.
	for i in chimneys:
		var cx := -length * 0.5 + length * (i + 0.5) / chimneys + rng.randf_range(-1.0, 1.0)
		var ch := rng.randf_range(1.6, 2.6)
		k.box(Vector3(cx, e + roof_height - 0.8 + ch * 0.5, -depth * 0.5), Vector3(0.9, ch + 0.8, 0.9), MeshKit.MAT_BLOCKS, MeshKit.MAT_VOID)
		k.box(Vector3(cx, e + roof_height + ch - 0.05, -depth * 0.5), Vector3(1.1, 0.2, 1.1), MeshKit.MAT_TRIM, MeshKit.MAT_VOID)


## The slate roof: two slopes from the eaves (a little out over the front
## and back) up to the ridge along x, gable walls closing the ends.
func _roof(k: MeshKit, e: float) -> void:
	var r := roof_height
	var ov := 0.35
	var half := length * 0.5 + 0.2
	var zr := -depth * 0.5
	var run := depth * 0.5 + ov
	var slope_len := sqrt(run * run + r * r)
	var nf := Vector3(0, run, r).normalized()
	var nb := Vector3(0, run, -r).normalized()
	var front := ov
	var back := -depth - ov
	k.tint = tint * roof_tint
	k.quad(Vector3(-half, e, front), Vector3(half, e, front), Vector3(half, e + r, zr), Vector3(-half, e + r, zr),
		Vector2(-half, slope_len), Vector2(half, slope_len), Vector2(half, 0), Vector2(-half, 0), nf, MeshKit.MAT_SLATE)
	k.quad(Vector3(half, e, back), Vector3(-half, e, back), Vector3(-half, e + r, zr), Vector3(half, e + r, zr),
		Vector2(half, slope_len), Vector2(-half, slope_len), Vector2(-half, 0), Vector2(half, 0), nb, MeshKit.MAT_SLATE)
	# Ridge capping, gable walls with coping.
	k.box(Vector3(0, e + r + 0.06, zr), Vector3(length + 0.4, 0.16, 0.3), MeshKit.MAT_SLATE)
	k.tint = tint
	for sx: float in [-1.0, 1.0]:
		var x := sx * length * 0.5
		k.tri(Vector3(x, e, 0.0), Vector3(x, e, -depth), Vector3(x, e + r, zr),
			Vector2(0.0, e), Vector2(depth, e), Vector2(depth * 0.5, e + r), Vector3(sx, 0, 0), MeshKit.MAT_BLOCKS)
		k.prism(Vector3(x, e + r, zr), 0.28, 0.0, 1.4, 4, MeshKit.MAT_TRIM, -1, false, PI * 0.25)


func _timber_front(k: MeshKit, bays: Array[float]) -> void:
	var old := k.xf
	for floor_index in range(1, storeys):
		var bottom := floor_index * storey_height
		var mid := bottom + storey_height * 0.5
		k.tint = tint * Color(0.82, 0.75, 0.63)
		k.box(Vector3(0, mid, 0.002), Vector3(length - 0.16, storey_height - 0.14, 0.03), MeshKit.MAT_CLOTH)
		k.tint = Color(0.66, 0.60, 0.54)
		k.box(Vector3(0, bottom + 0.16, 0.17), Vector3(length, 0.22, 0.12), MeshKit.MAT_WOOD)
		k.box(Vector3(0, bottom + storey_height - 0.27, 0.12), Vector3(length, 0.18, 0.16), MeshKit.MAT_WOOD)
		for x in bays:
			var edge := x - bay * 0.5
			k.box(Vector3(edge, mid, 0.11), Vector3(0.21, storey_height - 0.6, 0.18), MeshKit.MAT_WOOD)
			var start := Vector3(edge, bottom + 0.35, 0.11)
			var end := start + Vector3(bay * 0.27, storey_height * 0.54, 0)
			k.xf = old * MeshKit.along(start, end)
			k.box(Vector3.UP * start.distance_to(end) * 0.5, Vector3(0.16, start.distance_to(end), 0.16), MeshKit.MAT_WOOD)
			k.xf = old
		if not bays.is_empty():
			k.box(Vector3(bays[-1] + bay * 0.5, mid, 0.11), Vector3(0.21, storey_height - 0.6, 0.18), MeshKit.MAT_WOOD)
	k.tint = tint


func _window(k: MeshKit, at: Vector3, w: float, apex: float, on: bool) -> void:
	var spring := apex - w * sin(PI / 3.0)
	var ow := w + 0.5
	var old := k.xf
	k.xf = old * Transform3D(Basis(), at)
	k.extrude(GothicPortal.framed(ow, apex + 0.25, w, spring), -0.02, 0.14, MeshKit.MAT_TRIM, MeshKit.MAT_TRIM, false)
	var glass := PackedVector2Array([Vector2(-w * 0.5, 0)])
	glass.append_array(GothicPortal.arch(w, spring))
	glass.append(Vector2(w * 0.5, 0))
	var t := k.tint
	k.tint = Color(1, 1, 1) if on else Color(0, 0, 1)
	k.extrude(glass, 0.03, 0.03, MeshKit.MAT_GLASS, -1, false)
	k.tint = t
	k.box(Vector3(0, -0.08, 0.12), Vector3(ow + 0.2, 0.16, 0.3), MeshKit.MAT_TRIM, MeshKit.MAT_SLAB)
	k.xf = old


## A buttress in two stages stepping back up the front, a pinnacle with a
## spire on top, above the eaves.
func _buttress(k: MeshKit, x: float, e: float) -> void:
	var w := BUTTRESS_W
	var low := e * 0.42
	k.box(Vector3(x, low * 0.5, PROTRUDE * 0.5), Vector3(w, low, PROTRUDE), MeshKit.MAT_BLOCKS, MeshKit.MAT_SLAB)
	k.box(Vector3(x, low + 0.1, PROTRUDE * 0.5 + 0.04), Vector3(w + 0.1, 0.2, PROTRUDE + 0.08), MeshKit.MAT_TRIM, MeshKit.MAT_SLAB)
	var p2 := PROTRUDE * 0.6
	var top := e + 0.6
	k.box(Vector3(x, (low + top) * 0.5, p2 * 0.5), Vector3(w * 0.9, top - low, p2), MeshKit.MAT_BLOCKS, MeshKit.MAT_SLAB)
	# The pinnacle: a little shaft and a four-sided spire.
	var pz := p2 * 0.5
	k.box(Vector3(x, top + 0.45, pz), Vector3(w * 0.8, 0.9, w * 0.8), MeshKit.MAT_BLOCKS, MeshKit.MAT_TRIM)
	k.prism(Vector3(x, top + 0.9, pz), w * 0.62, 0.0, 2.2, 4, MeshKit.MAT_TRIM, -1, false, PI * 0.25)


## A gable rising through the eaves over the bay at `gx`: a pointed wall
## with a window, its own little roof running back into the main one.
func _gable(k: MeshKit, gx: float, e: float, rng: RandomNumberGenerator) -> void:
	var gw := bay * 0.9
	var gh := minf(gw * 0.85, roof_height * 0.8)
	var tri := PackedVector2Array([Vector2(-gw * 0.5, 0), Vector2(gw * 0.5, 0), Vector2(0, gh)])
	var old := k.xf
	k.xf = old * Transform3D(Basis(), Vector3(gx, e - 0.4, 0))
	k.extrude(tri, -1.2, 0.04, MeshKit.MAT_BLOCKS, MeshKit.MAT_TRIM, false)
	k.xf = old
	# Its roof: back from the gable's edges to where they meet the main slope.
	var run := depth * 0.5 + 0.35
	var zm := 0.35 - (gh - 0.4) * run / roof_height
	var y0 := e - 0.4
	var apex_f := Vector3(gx, y0 + gh + 0.1, 0.12)
	var apex_b := Vector3(gx, y0 + gh + 0.1, zm)
	k.tint = tint * roof_tint
	for sx: float in [-1.0, 1.0]:
		var eave := Vector3(gx + sx * (gw * 0.5 + 0.15), y0 - 0.05, 0.12)
		var n := Vector3(sx * gh, gw * 0.5, 0).normalized()
		k.tri(eave, apex_f, apex_b, Vector2(0, 0), Vector2(gw * 0.6, 0), Vector2(gw * 0.6, -zm), n, MeshKit.MAT_SLATE)
	k.tint = tint
	_window(k, Vector3(gx, y0 + 0.35, 0.04), window_width * 0.7, gh * 0.55, rng.randf() < lit)
	k.prism(Vector3(gx, y0 + gh, 0.0), 0.2, 0.0, 1.0, 4, MeshKit.MAT_TRIM, -1, false, PI * 0.25)


func add_to_ground(g: GridGround) -> void:
	if not solid:
		return
	g.add_solid_box(map_point(Vector3(0, 0, -depth * 0.5)), Vector2(length * 0.5, depth * 0.5 + 0.2), map_angle())
	if buttresses:
		for x in _bays():
			for bx: float in [x - bay * 0.5, x + bay * 0.5]:
				if absf(bx) <= length * 0.5 and not _in_gap(bx - 0.3, bx + 0.3, 0.5):
					g.add_solid_box(map_point(Vector3(bx, 0, PROTRUDE * 0.5)), Vector2(BUTTRESS_W * 0.5, PROTRUDE * 0.5), map_angle())
