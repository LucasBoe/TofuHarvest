extends RefCounted
## The charburner's yard (BuildingGen "charcoal"): their pointed hut of wood and
## clay, RINGS low rings of clay round scorched ground (it is paid in wood and
## clay, no stone: the user, 2027-01-01), billets stacked in the middle of them, sods and a rake to
## hand - and, in each ring, the stack as it stands (BuildingGen
## "charcoal_stack/<stage>", put there by CharcoalYard): set up billet by
## billet, clad in turf from the foot up, lit, sinking as it burns, broken
## open, raked out.

const G := preload("res://scripts/core/village/building_gen.gd")
const M := G.Mat

## The rings' middles (model units, x/z), how wide they are.
const RINGS := [Vector2(-0.6, 0.26), Vector2(0.6, 0.26), Vector2(0.18, -0.52)]
const RING_R := 0.3
## The hut: its middle, how wide and high it is (model units). CharcoalYard
## keeps the charburner off it.
const HUT := Vector2(-0.6, -0.5)
const HUT_R := 0.36
const HUT_H := 1.0
const CLAY := Color(1.0, 0.97, 0.92)
## The billets for the next stack: the middle of their pile.
const PILE := Vector3(0.0, 0.0, 0.14)
const PILE_LOGS := 9 ## (as many as it is drawn with, whole)
const BARREL := Vector3(0.05, 0.0, 0.66)
## Billets in a stack: this many short ones laid crosswise (its heart, two a
## course), then long ones leaned on it all round.
const HEART := 6
const POLES := 10
const LOGS := HEART + POLES
## Its stages: 0 .. LOGS billets set, then COVER rings of turf, BURN steps of
## sinking, OPEN steps of raking out.
const COVER := 4
const BURN := 4
const OPEN := 4
## A yard's own stacks (yard `still`), a stage each: built, burning, raked.
const STILL := [LOGS, LOGS + COVER + 2, LOGS + COVER + BURN + 3]
const TALL := 1.12 ## The billets' tips.
const CLAD := 0.84 ## How far up the turf goes.


static func stage_logs(n: int) -> int:
	return clampi(n, 0, LOGS)


static func stage_cover(n: int) -> int:
	return LOGS + clampi(n, 0, COVER)


## `share` 0..1 of the burn.
static func stage_burn(share: float) -> int:
	return LOGS + COVER + 1 + clampi(int(share * BURN), 0, BURN - 1)


static func stage_open(n: int) -> int:
	return LOGS + COVER + BURN + 1 + clampi(n, 0, OPEN - 1)


## The yard itself. (Laid onto the ground: the attached part, Village._drape.)
## `still`: with stacks of its own, one smoking (mesh meta "smoke") - where
## nobody of ours works it (Village.add_outpost).
static func yard(b: G._B, still := false) -> void:
	b.tint = Color(0.92, 0.87, 0.78)
	b.attached = true
	b.stage = 0
	G._patch(b, Vector3(0, 0.024, -0.06), 1.0, 0.9, 20, 2.4, M.SOIL)
	for i in RINGS.size():
		_ring(b, RINGS[i])
	# Sods cut for the cladding, the last of the coal.
	b.stage = -1
	b.tint = Color(0.9, 0.88, 0.7)
	for q: Vector3 in [Vector3(0.28, 0, 0.64), Vector3(0.41, 0, 0.7), Vector3(0.34, 0.06, 0.67)]:
		b.box(q, Vector3(0.15, 0.06, 0.12) * b.rng.randf_range(0.9, 1.1), M.TURF)
	b.tint = Color.WHITE
	G._lumps(b, Vector3(0.7, 0, -0.32), 0.12, 0.09, 20, Vector3(0.04, 0.03, 0.035), M.DARK)
	if still:
		for i in STILL.size():
			stack(b, STILL[i], Vector3(RINGS[i].x, 0, RINGS[i].y))
		b.meta["smoke"] = [Vector3(RINGS[1].x, CLAD, RINGS[1].y)]
	b.attached = false
	_hut(b)
	b.stage = -1
	# A barrel to quench with, and two stakes the billets lie between.
	b.box(BARREL + Vector3(0, -0.12, 0), Vector3(0.12, 0.13, 0.12), M.TIMBER)
	G._barrel(b, BARREL, 0.085, 0.19)
	for s: float in [-1.0, 1.0]:
		b.beam(PILE + Vector3(0.2 * s, -0.12, 0.02), PILE + Vector3(0.22 * s, 0.26, 0), 0.02, 4, M.LOGS_V)
	b.footprint = Vector2(1.95, 1.75)


## The billets still on the pile: `n` of PILE_LOGS, a pyramid.
static func pile(b: G._B, n: int) -> void:
	b.rng.seed = 91
	var r := 0.041
	for i in PILE_LOGS:
		var row := 0 if i < 4 else 1 if i < 7 else 2
		var k: int = i - [0, 4, 7][row]
		var x: float = (k - ([4, 3, 2][row] - 1) * 0.5) * r * 2.05
		var j := b.rng.randf_range(-0.03, 0.03)
		var tone := b.rng.randf_range(0.86, 1.12)
		if i >= n:
			continue
		b.tint = Color(tone, tone, tone * 0.96)
		var y := r + row * r * 1.75
		b.beam(Vector3(x, y, -0.17 + j), Vector3(x + j * 0.3, y, 0.17 + j), r, 5, M.LOGS_H, M.LOG_END)
	b.tint = Color.WHITE
	b.footprint = Vector2(0.3, 0.34)


static func _ring(b: G._B, c: Vector2) -> void:
	b.tint = Color(0.42, 0.38, 0.35)
	b.prism(Vector3(c.x, 0.018, c.y), RING_R * 0.9, 0.014, 10, M.SOIL)
	var n := 14
	for i in n:
		var a := TAU * i / n
		var save := b.xf
		b.xf = save * Transform3D(Basis(Vector3.UP, -a), Vector3(c.x + cos(a) * (RING_R + 0.02), -0.02, c.y + sin(a) * (RING_R + 0.02)))
		b.tint = CLAY * b.rng.randf_range(0.9, 1.0)
		b.tint.a = 1.0
		var h := 0.13 * b.rng.randf_range(0.9, 1.08)
		b.box(Vector3.ZERO, Vector3(0.11, h * 0.7, 0.175), M.DAUB)
		b.box(Vector3(0, h * 0.7, 0), Vector3(0.08, h * 0.3, 0.175), M.DAUB)
		b.xf = save
	b.tint = Color.WHITE


## The charburner's hut: poles leaned together, boarded, clay up to the waist,
## its door toward the rings.
static func _hut(b: G._B) -> void:
	var c := Vector3(HUT.x, 0, HUT.y)
	var r := HUT_R
	var tip := c + Vector3(0.04, HUT_H, 0)
	b.stage = 1
	for i in 6:
		var a := TAU * i / 6.0 + 0.35
		var foot := c + Vector3(cos(a), 0, sin(a)) * r * 1.08
		b.beam(foot + Vector3(0, -0.1, 0), tip + (tip - foot).normalized() * b.rng.randf_range(0.08, 0.22), 0.03, 5, M.LOGS_V, M.LOG_END)
	var was := b.xf
	b.xf = was * Transform3D(Basis(Vector3.UP, 0.75), c)
	for s: float in [-1.0, 1.0]:
		b.beam(Vector3(0.13 * s, -0.1, r * 1.1), Vector3(0.1 * s, 0.4, r * 0.84), 0.03, 4, M.LOGS_V)
	b.beam(Vector3(-0.15, 0.39, r * 0.86), Vector3(0.15, 0.39, r * 0.86), 0.03, 4, M.LOGS_V)
	b.stage = 2
	b.box(Vector3(0, -0.05, r * 0.82), Vector3(0.2, 0.4, 0.14), M.DARK)
	b.xf = was
	b.tint = CLAY
	b.frustum(c + Vector3(0, -0.1, 0), r * 1.1, r * 0.7, 0.5, 10, M.DAUB)
	b.tint = Color.WHITE
	b.stage = 3
	b.frustum(c + Vector3(0, 0.2, 0), r * 0.8, 0.05, HUT_H - 0.24, 10, M.PLANKS)


## The stack at `stage`, its middle at the origin. The same billets at each.
static func stack(b: G._B, stage: int, at := Vector3.ZERO) -> void:
	b.rng.seed = 4177
	var logs := mini(stage, LOGS)
	var clad := clampi(stage - LOGS, 0, COVER)
	var burnt := clampi(stage - LOGS - COVER, 0, BURN)
	var opened := clampi(stage - LOGS - COVER - BURN, 0, OPEN)
	if opened > 0:
		b.xf = Transform3D(Basis.IDENTITY, at)
		_opened(b, opened)
	else:
		# (It sinks as it burns, a little to one side.)
		var k := burnt / float(BURN)
		b.xf = Transform3D(Basis(Vector3(0.05 * k, 0, 0) + Vector3.RIGHT, Vector3(0.05 * k, 1.0 - 0.2 * k, 0.03 * k), Vector3.BACK), at)
		_billets(b, logs, k)
		_turf(b, clad, k)
	b.xf = Transform3D.IDENTITY
	b.footprint = Vector2(RING_R * 2.0, RING_R * 2.0)


static func _billets(b: G._B, n: int, burnt: float) -> void:
	var r := RING_R * 0.62
	for i in LOGS:
		var j := b.rng.randf_range(-0.03, 0.03)
		var thick := b.rng.randf_range(0.027, 0.034)
		var tone := b.rng.randf_range(0.86, 1.12)
		var turn := b.rng.randf_range(-0.1, 0.1)
		if i >= n:
			continue
		b.tint = Color(tone, tone, tone * 0.96).lerp(Color(0.32, 0.29, 0.28), burnt)
		if i < HEART:
			var y := 0.045 + (i / 2) * 0.065
			var s := -1.0 if i % 2 == 0 else 1.0
			var along := Vector3(cos(turn), 0, sin(turn)) if (i / 2) % 2 == 0 else Vector3(sin(turn), 0, cos(turn))
			var off := Vector3(along.z, 0, along.x) * (0.085 * s + j * 0.4)
			b.beam(off - along * r + Vector3(0, y, 0), off + along * r + Vector3(0, y, 0), 0.034, 5, M.LOGS_H, M.LOG_END)
		else:
			# Leaned on it, every other one across from the last.
			var k := i - HEART
			var a := TAU * (float(k / 2) / (POLES / 2.0) * 0.5 + (0.5 if k % 2 else 0.0)) + turn
			var foot := Vector3(cos(a), 0, sin(a)) * (RING_R * 0.78)
			var top := Vector3(cos(a + PI - 0.5), 0, sin(a + PI - 0.5)) * 0.055 + Vector3(0, TALL + j * 2.5, 0)
			b.beam(foot, top, thick, 5, M.LOGS_H, M.LOG_END)
	b.tint = Color.WHITE


## Turf laid up it, ring on ring, each a little rough; as it burns it dries
## and blackens. (The glow in its cracks: CharcoalYard.)
static func _turf(b: G._B, n: int, burnt: float) -> void:
	var wide := [RING_R * 0.98, RING_R * 0.84, RING_R * 0.66, RING_R * 0.48, RING_R * 0.32]
	var hh := CLAD / COVER
	for i in COVER:
		var tone := b.rng.randf_range(0.9, 1.08)
		if i >= n:
			continue
		b.tint = Color(0.72 * tone, 0.68 * tone, 0.5 * tone).lerp(Color(0.44, 0.37, 0.34), burnt)
		b.frustum(Vector3(0, hh * i, 0), wide[i] + 0.012, float(wide[i + 1]) - 0.004, hh + 0.012, 9, M.TURF)
	if n >= COVER:
		b.tint = Color(0.5, 0.42, 0.36)
		b.prism(Vector3(0, CLAD - 0.004, 0), float(wide[COVER]) - 0.01, 0.01, 9, M.SOIL)
	b.tint = Color.WHITE


## Broken open: charred billets out of a ring of fallen turf (1), lower (2),
## coal heaped in the ring (3), its last (4).
static func _opened(b: G._B, step: int) -> void:
	var left := [1.0, 0.62, 0.0, 0.0][step - 1] as float
	b.tint = Color(0.44, 0.37, 0.34)
	for i in 9:
		var a := TAU * i / 9.0 + b.rng.randf_range(-0.2, 0.2)
		var size := Vector3(b.rng.randf_range(0.07, 0.11), b.rng.randf_range(0.04, 0.07), b.rng.randf_range(0.07, 0.1))
		if step == 4 and i % 3 != 0:
			continue
		b.box(Vector3(cos(a), 0, sin(a)) * RING_R * 0.92, size, M.TURF)
	if step <= 2:
		b.frustum(Vector3.ZERO, RING_R * 0.95, RING_R * (0.62 if step == 1 else 0.8), 0.3 * left, 9, M.TURF)
	b.tint = Color(1.5, 1.45, 1.45)
	for i in POLES:
		var a := TAU * i / POLES + b.rng.randf_range(-0.15, 0.15)
		var up := b.rng.randf_range(0.42, 0.8) * left
		if left <= 0.0 or (step == 2 and i % 2 == 0):
			continue
		var foot := Vector3(cos(a), 0, sin(a)) * RING_R * 0.7
		b.beam(foot, Vector3(cos(a + 2.7) * 0.07, up, sin(a + 2.7) * 0.07), 0.03, 5, M.DARK)
	b.tint = Color(1.4, 1.35, 1.35)
	G._lumps(b, Vector3.ZERO, RING_R * [0.6, 0.75, 0.85, 0.5][step - 1], [0.1, 0.16, 0.22, 0.07][step - 1], [10, 22, 34, 9][step - 1],
		Vector3(0.05, 0.04, 0.045), M.DARK)
	b.tint = Color.WHITE
