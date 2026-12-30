class_name RoadBoards
extends Node3D
## Plain wood laid on the built roads where the ground gives out - the work
## of simple people, long boards along the way:
##   swamp   boards laid lengthwise along the track through swamp cells and
##           over wet patches, mostly two side by side, staggered and a
##           little askew, now and then a gap (lying on the ground, or
##           floating on standing water)
##   river   a footbridge where a road crosses a river or a pond: a few long boards
##           side by side from bank to bank, resting on a log at each end
##           (on stakes where the bank is too low); a long span on a trestle
##           of two stakes and a crosspiece in the middle
## One mesh in the buildings' material (BuildingGen) without its outline,
## in world units; the boards its loose-board paint (Mat.BOARD: plain, ends
## darker) in a warm brown (WOOD) set off from the pale road, each board its
## own shade. A world texel is 9 cm (CameraController.TEXEL): a board is three
## to four texels wide and a texel's gap (GAP) lies between boards side by
## side, the ground or water showing through - narrower boards, or boards
## told apart by painted seams, blur into the road. Land rebuilds it with the
## roads (Land._rebuild_roads).

## How often the road is looked at (m along it).
const STEP := 0.25
## Swamp boards: long and wide (m, ranges), how thick; row after row end to
## end, ROW_GAP (m) between them (overlapping rows ran together into one pale
## strip), ROW_SKIP of the rows left out; side by side BOARD_SPREAD apart, the row up to BOARD_OFF
## off the track's middle, each board up to BOARD_ASKEW (radians) off the
## road's way and BOARD_ROLL rolled; BOARD_LIFT over the ground or water.
const BOARD_LEN := Vector2(1.3, 2.2)
const BOARD_W := Vector2(0.27, 0.34)
const BOARD_T := 0.04
const ROW_GAP := Vector2(0.1, 0.3)
const ROW_SKIP := 0.08
const BOARD_SPREAD := 0.31 + 0.1
## The gap between boards side by side (m): about a texel.
const GAP := 0.1
const BOARD_OFF := 0.08
const BOARD_ASKEW := 0.16
const BOARD_ROLL := 0.06
const BOARD_LIFT := 0.012
## The boards' color (the material's timber): a dark warm brown (picked from
## trial renders; the lake town's grey-brown was tried and dropped,
## 2026-12-19) - darker and redder than the road's sandy paint (0.44,
## 0.36, 0.25), still lighter than the river's water.
const WOOD := Color(0.36, 0.27, 0.19)
## The logs and stakes under bridges: the boards' wood, this much darker.
const SUPPORT_SHADE := 0.72
## A burned bridge's charred wood (_burned): the timber's tint.
const BURNT := Color(0.26, 0.22, 0.2, 1.0)
## Light wrap of the wood's material (the buildings': 0.65): a face turned
## right away from the sun still gets (WRAP - 1) / (WRAP + 1) of full light.
const WRAP := 2.0
## Bridges: BRIDGE_BOARDS long boards side by side, BRIDGE_W wide (m,
## range), BRIDGE_T thick, reaching BANK_REST onto the ground past the water
## at both ends, at least CLEAR over the water; a log (LOG_R) under each
## end; a span over SPLIT m is two lengths meeting on a trestle (stakes of
## STAKE_R and a crosspiece) in the middle.
const BRIDGE_BOARDS := 3
const BRIDGE_W := Vector2(0.28, 0.34)
const BRIDGE_T := 0.045
const BANK_REST := 0.6
const CLEAR := 0.14
const LOG_R := 0.07
const SPLIT := 3.2
const STAKE_R := 0.045
## Two wet stretches this close (m) share one bridge.
const JOIN := 2.4

enum Under { GROUND, SWAMP, RIVER }

## The burned bridges' spans as last laid (_burned), one each: the boards'
## two ends on the banks (their undersides) - where BridgeSite puts a new one.
var burned_spans: Array[PackedVector3Array] = []
## The burned remains are left out: a new bridge is going up there.
var burned_gone := false

var _mesh: MeshInstance3D
static var _wood: ShaderMaterial


## Lays the wood on gen's built roads.
func rebuild(gen: LandGenerator) -> void:
	if _mesh == null:
		_mesh = MeshInstance3D.new()
		_mesh.name = "Wood"
		# No shadows: dark water in a board's shadow goes black, and the gaps
		# between boards turned into black slits.
		_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(_mesh)
	var b := BuildingGen._B.new()
	b.rng.seed = gen.settings.world_seed + 991
	gen.bridge_decks.clear()
	burned_spans.clear()
	for line in TerrainBuilder.new(gen).road_lines(gen.roads.keys()):
		_lay(gen, b, LandGenerator._resample(line, STEP))
	_mesh.mesh = b.commit(_material())


## The buildings' material without its outline pass, its timber WOOD, no
## darkening at the foot (that is for model heights near 0; the wood is laid
## in world heights), and light wrapped all the way round (WRAP): the scene's
## ambient is near nothing, so with the buildings' wrap a face turned from
## the sun - a log's or a stake's - came out black.
static func _material() -> ShaderMaterial:
	if _wood == null:
		_wood = BuildingGen.plain_material().duplicate() as ShaderMaterial
		_wood.next_pass = null
		_wood.set_shader_parameter("timber", WOOD)
		_wood.set_shader_parameter("foot_shade", 1.0)
		_wood.set_shader_parameter("wrap", WRAP)
	return _wood


## One road: a bridge over each river crossing, boards on its swampy rest.
func _lay(gen: LandGenerator, b: BuildingGen._B, pts: PackedVector2Array) -> void:
	var n := pts.size()
	if n < 2:
		return
	var under: Array[int] = []
	for p in pts:
		under.append(_under(gen, p))
	var open := _open_water(gen, pts, under)
	var bridged := PackedByteArray()
	bridged.resize(n)
	var rest := ceili(BANK_REST / STEP)
	var join := ceili(JOIN / STEP)
	var i := 0
	while i < n:
		if under[i] != Under.RIVER:
			i += 1
			continue
		var j := i
		var k := i + 1
		while k < n and k - j <= join:
			if under[k] == Under.RIVER:
				j = k
			k += 1
		var from := maxi(i - rest, 0)
		var to := mini(j + rest, n - 1)
		if gen.burned_at(pts[(i + j) / 2]):
			_burned(gen, b, pts, from, to, i, j)
		elif gen.settings.map_type == LandSettings.MapType.ROCKY_HIGHLANDS:
			_boardwalk(gen, b, pts.slice(from, to + 1))
		else:
			_bridge(gen, b, pts, from, to, i, j, range(i, j + 1).any(func(q: int) -> bool: return open[q] == 1))
		for q in range(maxi(from - 2, 0), mini(to + 2, n - 1) + 1):
			bridged[q] = 1
		i = j + 1
	var along := 0.0
	var next := 0.0
	for q in n:
		if q > 0:
			along += pts[q].distance_to(pts[q - 1])
		if bridged[q] or under[q] != Under.SWAMP or along < next:
			continue
		var l := b.rng.randf_range(BOARD_LEN.x, BOARD_LEN.y)
		next = along + l + b.rng.randf_range(ROW_GAP.x, ROW_GAP.y)
		if b.rng.randf() < ROW_SKIP:
			continue
		if gen.road_broken(pts[q]):
			_splinters(gen, b, pts[q], _dir(pts, q))
			next = along + b.rng.randf_range(0.4, 1.1)
			continue
		_row(gen, b, pts[q], _dir(pts, q), l)


## Stretches over open standing water, a pond's or a lake's: to be bridged like
## a river (`under` says so then), not laid with loose swamp boards (the user,
## 2026-12-30: "this is swamp planks where it should be a bridge!"). A bog's
## puddles - shallower than POND_DEEP all through or shorter than POND_LONG
## (m) - keep their boards. Per point: 1 there.
const POND_DEEP := 0.15
const POND_LONG := 2.0


static func _open_water(gen: LandGenerator, pts: PackedVector2Array, under: Array[int]) -> PackedByteArray:
	var out := PackedByteArray()
	out.resize(pts.size())
	var level := gen.settings.water_level
	var i := 0
	while i < pts.size():
		var j := i
		var deep := 0.0
		while j < pts.size() and under[j] != Under.RIVER and gen.surface_at(pts[j]) < level:
			deep = maxf(deep, level - gen.surface_at(pts[j]))
			j += 1
		if deep >= POND_DEEP and (j - i) * STEP >= POND_LONG:
			for q in range(i, j):
				out[q] = 1
				under[q] = Under.RIVER
		i = maxi(j, i + 1)
	return out


## What the road runs over at p.
static func _under(gen: LandGenerator, p: Vector2) -> Under:
	if gen.water_at(p) > gen.surface_at(p) - 0.02:
		return Under.RIVER
	if gen.settings.map_type == LandSettings.MapType.ROCKY_HIGHLANDS and gen.is_water(p, 0.12):
		return Under.RIVER
	var id := gen.cell_at(p)
	if id >= 0 and gen.cells[id].terrain == Cell.Terrain.SWAMP:
		return Under.SWAMP
	return Under.SWAMP if gen.is_water(p, 0.15) else Under.GROUND


## A raised deck of transverse planks follows the bends of a marsh crossing.
func _boardwalk(gen: LandGenerator, b: BuildingGen._B, pts: PackedVector2Array) -> void:
	if pts.size() < 2:
		return
	var half := maxf(gen.settings.road_width * 0.5 + 0.21, 0.8)
	var ys := PackedFloat32Array()
	var previous_post := Vector3.ZERO
	for i in pts.size():
		var p := pts[i]
		var dir := _dir(pts, i)
		var side := dir.orthogonal()
		var water := maxf(gen.settings.water_level, gen.water_at(p))
		var y := maxf(gen.surface_at(p) + BRIDGE_T, water + CLEAR)
		ys.append(y + BRIDGE_T)
		b.tint = Color.WHITE * b.rng.randf_range(0.73, 1.0)
		b.tint.a = 1.0
		var off := b.rng.randf_range(-0.045, 0.045)
		var center := p + side * off
		_plank(b, Vector3(center.x, y, center.y), side.rotated(b.rng.randf_range(-0.04, 0.04)),
			0.0, Vector3(STEP * 0.94, BRIDGE_T, half * 2.0), 0.0)
		if i % 8 != 0 and i != pts.size() - 1:
			continue
		_support(gen, b, p, side, y, half * 2.0)
		var post := p + side * (half - 0.07)
		b.tint = Color(0.75, 0.72, 0.67)
		_block(b, Vector3(post.x, y - 0.12, post.y), dir, Vector3(0.13, 0.79, 0.13))
		var top := Vector3(post.x, y + 0.48, post.y)
		if i > 0:
			b.beam(previous_post, top, 0.055, 4, BuildingGen.Mat.TIMBER)
		previous_post = top
	gen.bridge_decks.append({"pts": pts, "ys": ys, "half": half})
	b.tint = Color.WHITE


## The road's way at point q (unit, map plane).
static func _dir(pts: PackedVector2Array, q: int) -> Vector2:
	var a := pts[maxi(q - 1, 0)]
	var c := pts[mini(q + 1, pts.size() - 1)]
	var d := c - a
	return d.normalized() if d.length_squared() > 1e-8 else Vector2.RIGHT


## Where a board lies at p: on the ground, or floating on standing water.
static func _rest_y(gen: LandGenerator, p: Vector2) -> float:
	return maxf(gen.surface_at(p), gen.settings.water_level + 0.02)


## Where a beast broke the road: short bits of board thrown about, one now
## and then standing up out of the mud.
func _splinters(gen: LandGenerator, b: BuildingGen._B, p: Vector2, d: Vector2) -> void:
	var side := d.orthogonal()
	for k in b.rng.randi_range(1, 4):
		var l := b.rng.randf_range(0.6, 1.7)
		var c := p + side * b.rng.randf_range(-1.5, 1.5) + d * b.rng.randf_range(-0.4, 0.4)
		if gen.is_water(c, 0.1):
			continue
		var up := b.rng.randf() < 0.35
		b.tint = Color.WHITE * b.rng.randf_range(0.8, 1.15)
		b.tint.a = 1.0
		_plank(b, Vector3(c.x, _rest_y(gen, c) + (l * 0.28 if up else BOARD_LIFT), c.y), d.rotated(b.rng.randf_range(-1.4, 1.4)),
			b.rng.randf_range(1.0, 2.4) if up else b.rng.randf_range(-0.12, 0.12),
			Vector3(b.rng.randf_range(BOARD_W.x * 0.7, BOARD_W.y), BOARD_T, l), b.rng.randf_range(-0.35, 0.35))
	b.tint = Color.WHITE


## A row of swamp boards starting at p, about l long, laid along the road
## (going `d`): mostly two side by side, now and then one, rarely three.
func _row(gen: LandGenerator, b: BuildingGen._B, p: Vector2, d: Vector2, l: float) -> void:
	var roll := b.rng.randf()
	var count := 1 if roll < 0.25 else (3 if roll > 0.92 else 2)
	var side := d.orthogonal()
	var mid := b.rng.randf_range(-BOARD_OFF, BOARD_OFF)
	for k in count:
		var off := mid + (k - (count - 1) * 0.5) * BOARD_SPREAD * b.rng.randf_range(0.97, 1.1)
		var bl := l * b.rng.randf_range(0.82, 1.0)
		var way := d.rotated(b.rng.randf_range(-BOARD_ASKEW, BOARD_ASKEW))
		var c := p + d * (bl * 0.5 + b.rng.randf_range(0.0, l - bl)) + side * off
		var y0 := _rest_y(gen, c - way * bl * 0.5)
		var y1 := _rest_y(gen, c + way * bl * 0.5)
		b.tint = Color.WHITE * b.rng.randf_range(0.74, 1.0)
		b.tint.a = 1.0
		_plank(b, Vector3(c.x, (y0 + y1) * 0.5 + BOARD_LIFT, c.y), way, (y1 - y0) / bl,
			Vector3(b.rng.randf_range(BOARD_W.x, BOARD_W.y), BOARD_T, bl), b.rng.randf_range(-BOARD_ROLL, BOARD_ROLL))
	b.tint = Color.WHITE


## A footbridge from pts[from] to pts[to] (the water under wet_from..wet_to):
## long boards from bank to bank on a log or stakes at each end, on a
## trestle in the middle if the span is long. `pond`: over standing water too,
## which can be wide: it follows the road's bends from trestle to trestle.
func _bridge(gen: LandGenerator, b: BuildingGen._B, pts: PackedVector2Array,
		from: int, to: int, wet_from: int, wet_to: int, pond := false) -> void:
	var water := gen.settings.water_level if pond else -INF
	for q in range(wet_from, wet_to + 1):
		water = maxf(water, gen.water_at(pts[q]))
	var a := pts[from]
	var e := pts[to]
	var span := a.distance_to(e)
	if span < 0.3:
		return
	var d := (e - a) / span
	var side := d.orthogonal()
	var ya := maxf(gen.surface_at(a) + LOG_R * 2.0, water + CLEAR)
	var ye := maxf(gen.surface_at(e) + LOG_R * 2.0, water + CLEAR)
	var width := BRIDGE_BOARDS * (BRIDGE_W.y + GAP)
	# Where the boards rest: the two ends, and a trestle midway if long.
	var rests := [[a, ya], [e, ye]]
	if pond:
		var bays := maxi(1, ceili((to - from) * STEP / SPLIT))
		for k in range(1, bays):
			rests.insert(k, [pts[from + (to - from) * k / bays], lerpf(ya, ye, float(k) / bays)])
	elif span > SPLIT:
		var m := (a + e) * 0.5
		rests.insert(1, [m, maxf((ya + ye) * 0.5, water + CLEAR)])
	b.tint = Color.WHITE * b.rng.randf_range(0.85, 0.95)
	b.tint.a = 1.0
	for k in rests.size():
		var over: Vector2 = side if not pond else \
			((rests[mini(k + 1, rests.size() - 1)][0] as Vector2) - (rests[maxi(k - 1, 0)][0] as Vector2)).normalized().orthogonal()
		_support(gen, b, rests[k][0], over, rests[k][1], width)
	# Where walkers stand on it (LandGenerator.walk_at): the boards' tops,
	# as wide as the road they walk (a little wider than the boards).
	var deck := {"pts": PackedVector2Array(), "ys": PackedFloat32Array(),
		"half": maxf(width * 0.5, gen.settings.road_width * 0.5) + 0.15}
	for r: Array in rests:
		deck.pts.append(r[0])
		deck.ys.append(float(r[1]) + BRIDGE_T)
	gen.bridge_decks.append(deck)
	# The boards, length by length between the rests, side by side.
	for s in rests.size() - 1:
		var p0: Vector2 = rests[s][0]
		var p1: Vector2 = rests[s + 1][0]
		var y0: float = rests[s][1]
		var y1: float = rests[s + 1][1]
		var l := p0.distance_to(p1)
		if pond:
			d = (p1 - p0) / maxf(l, 0.01)
			side = d.orthogonal()
		for k in BRIDGE_BOARDS:
			var off := (k - (BRIDGE_BOARDS - 1) * 0.5) * (BRIDGE_W.y + GAP) * b.rng.randf_range(0.97, 1.05)
			var bl := l + b.rng.randf_range(0.15, 0.35)
			var way := d.rotated(b.rng.randf_range(-0.03, 0.03))
			var c := (p0 + p1) * 0.5 + side * off + d * b.rng.randf_range(-0.08, 0.08)
			b.tint = Color.WHITE * b.rng.randf_range(0.74, 1.0)
			b.tint.a = 1.0
			_plank(b, Vector3(c.x, (y0 + y1) * 0.5 + b.rng.randf_range(0.0, 0.012), c.y), way, (y1 - y0) / l,
				Vector3(b.rng.randf_range(BRIDGE_W.x, BRIDGE_W.y), BRIDGE_T, bl), b.rng.randf_range(-0.03, 0.03))
	b.tint = Color.WHITE


## A bridge burned down (LandGenerator.burned_bridges) where _bridge would
## stand: its rests' logs and stakes charred (BURNT), stumps of the boards
## jutting out from each bank, one fallen in the water - and no deck (no
## way over).
func _burned(gen: LandGenerator, b: BuildingGen._B, pts: PackedVector2Array,
		from: int, to: int, wet_from: int, wet_to: int) -> void:
	var water := gen.settings.water_level if gen.settings.map_type == LandSettings.MapType.ROCKY_HIGHLANDS else -INF
	for q in range(wet_from, wet_to + 1):
		water = maxf(water, gen.water_at(pts[q]))
	var a := pts[from]
	var e := pts[to]
	var span := a.distance_to(e)
	if span < 0.3:
		return
	var d := (e - a) / span
	var side := d.orthogonal()
	var width := BRIDGE_BOARDS * (BRIDGE_W.y + GAP)
	burned_spans.append(PackedVector3Array([
		Vector3(a.x, maxf(gen.surface_at(a) + LOG_R * 2.0, water + CLEAR), a.y),
		Vector3(e.x, maxf(gen.surface_at(e) + LOG_R * 2.0, water + CLEAR), e.y)]))
	if burned_gone:
		var rng := b.rng # (drawn from as ever: the roads' other boards stay as they lie)
		b = BuildingGen._B.new()
		b.rng = rng
	var save := b.tint
	for end: Array in [[a, d], [e, -d]]:
		var p: Vector2 = end[0]
		var way: Vector2 = end[1]
		var y := maxf(gen.surface_at(p) + LOG_R * 2.0, water + CLEAR)
		_support(gen, b, p, side, y, width, BURNT)
		# The boards' stumps, burned off short and uneven.
		for k in BRIDGE_BOARDS:
			if b.rng.randf() < 0.25:
				continue
			var off := (k - (BRIDGE_BOARDS - 1) * 0.5) * (BRIDGE_W.y + GAP)
			var l := b.rng.randf_range(0.25, 0.8)
			var c := p + side * off + way * l * 0.5
			b.tint = BURNT * b.rng.randf_range(0.8, 1.1)
			b.tint.a = 1.0
			_plank(b, Vector3(c.x, y + b.rng.randf_range(-0.01, 0.01), c.y), way.rotated(b.rng.randf_range(-0.1, 0.1)),
				b.rng.randf_range(-0.12, 0.02), Vector3(b.rng.randf_range(BRIDGE_W.x, BRIDGE_W.y), BRIDGE_T, l),
				b.rng.randf_range(-0.08, 0.08))
	# The middle trestle's stakes, burned to the water.
	if span > SPLIT:
		var m := (a + e) * 0.5
		b.tint = BURNT
		for s2: float in [-1.0, 1.0]:
			var q := m + side * (width * 0.5 + 0.04) * s2
			var foot := gen.surface_at(q) - 0.25
			_block(b, Vector3(q.x, foot, q.y), side, Vector3(STAKE_R * 2.0, water + 0.12 - foot, STAKE_R * 2.0))
		# A board fallen in, floating askew against a stake.
		var c := m + side * width * 0.3
		b.tint = BURNT * 1.2
		b.tint.a = 1.0
		_plank(b, Vector3(c.x, water + 0.005, c.y), d.rotated(0.7), 0.0,
			Vector3(BRIDGE_W.y, BRIDGE_T, 1.1), 0.05)
	b.tint = save


## What a bridge's boards rest on at p (their underside at y): a squared log
## across the way lying on the ground, or - where the ground (or the river
## bed) is further down - on two stakes under its ends. Squared, of flat faces
## like the boards: round beams came out black in this material (dots along
## the bridge's edges), and a texel or two across, round looks no different.
func _support(gen: LandGenerator, b: BuildingGen._B, p: Vector2, side: Vector2, y: float, width: float,
		shade := Color(SUPPORT_SHADE, SUPPORT_SHADE, SUPPORT_SHADE, 1.0)) -> void:
	var save := b.tint
	b.tint = shade
	var half := width * 0.5 + 0.12
	_block(b, Vector3(p.x, y - LOG_R * 2.0, p.y), side, Vector3(LOG_R * 2.0, LOG_R * 2.0, half * 2.0))
	var ground := gen.surface_at(p)
	if y - LOG_R * 2.0 > ground + 0.06:
		for s: float in [-1.0, 1.0]:
			var q := p + side * (width * 0.5 + 0.04) * s
			var foot := gen.surface_at(q) - 0.25
			_block(b, Vector3(q.x, foot, q.y), side, Vector3(STAKE_R * 2.0, y - LOG_R - foot, STAKE_R * 2.0))
	b.tint = save


## A squared timber standing on `c` (its bottom middle), long along `way`
## (map plane): size x = wide, y = tall, z = long.
static func _block(b: BuildingGen._B, c: Vector3, way: Vector2, size: Vector3) -> void:
	var save := b.xf
	b.xf = Transform3D(Basis(Vector3(way.y, 0.0, -way.x), Vector3.UP, Vector3(way.x, 0.0, way.y)), c)
	b.box(Vector3.ZERO, size, BuildingGen.Mat.TIMBER)
	b.xf = save


## A plank standing on `c` (its bottom middle), long along `way` (map plane;
## rising `slope` per meter along it), size x = wide, y = thick, z = long;
## rolled about its length by `roll`. Only its top: its edges, thinner than
## a texel and turned from the sun, came out black and filled the gaps
## between boards with dark slits.
static func _plank(b: BuildingGen._B, c: Vector3, way: Vector2, slope: float, size: Vector3, roll: float) -> void:
	var z := Vector3(way.x, slope, way.y).normalized()
	var y := z.cross(Vector3(way.y, 0.0, -way.x)).normalized()
	var x := y.cross(z)
	var save := b.xf
	b.xf = Transform3D(Basis(x, y, z) * Basis(Vector3.BACK, roll), c)
	b.begin_piece()
	b.rect(Vector3(-size.x * 0.5, size.y, size.z * 0.5), Vector3.RIGHT, Vector3.FORWARD, size.x, size.z,
		Vector3.UP, BuildingGen.Mat.BOARD)
	b.end_piece()
	b.xf = save
