extends RefCounted
## The lookout (BuildingGen "lookout", its recipe; the user, 2026-12-27): a
## platform on four splayed stilts, a railing round it, a ladder up its front
## and a small shaggy reed cap - all poles and lashings, nothing quite square.
## Nobody has to stand on it: its village sees far from it (FogOfWar.
## SIGHT_LOOKOUT).

const G := preload("res://scripts/core/village/building_gen.gd")
const M := G.Mat

## Up to the platform, and half its width; the stilts' feet stand out to FOOT.
const DECK := 1.95
const HALF := 0.36
const FOOT := 0.52


static func build(b: G._B) -> void:
	var feet: Array[Vector3] = []
	var tops: Array[Vector3] = []
	for c: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
		var off := Vector2(b.rng.randf_range(-0.03, 0.03), b.rng.randf_range(-0.03, 0.03))
		feet.append(Vector3(c.x * FOOT + off.x, -0.08, c.y * FOOT + off.y))
		tops.append(Vector3(c.x * (HALF - 0.04), DECK, c.y * (HALF - 0.04)))
	for i in 4:
		# The stilts run on up as the roof's posts.
		b.beam(feet[i], tops[i], 0.04, 5, M.TIMBER)
		b.beam(tops[i] - Vector3(0, 0.04, 0), tops[i] + Vector3(0, 0.62, 0), 0.026, 5, M.TIMBER)
		b.box(Vector3(feet[i].x, -0.03, feet[i].z), Vector3(0.17, 0.09, 0.15), M.STONE)
	for i in 4:
		var j := (i + 1) % 4
		# A ring of poles halfway, crossed braces below and above it (none
		# above in front: the ladder).
		var a := feet[i].lerp(tops[i], 0.48)
		var e := feet[j].lerp(tops[j], 0.5)
		b.beam(a, e, 0.024, 4, M.TIMBER)
		b.beam(feet[i].lerp(tops[i], 0.08), feet[j].lerp(tops[j], 0.46), 0.017, 4, M.TIMBER)
		if i != 2:
			b.beam(feet[j].lerp(tops[j], 0.54), feet[i].lerp(tops[i], 0.95), 0.017, 4, M.TIMBER)
	# The platform: two bearers, boards of uneven length over them.
	for z: float in [-HALF + 0.08, HALF - 0.08]:
		b.beam(Vector3(-HALF - 0.12, DECK - 0.02, z), Vector3(HALF + 0.12, DECK - 0.02, z), 0.028, 4, M.TIMBER)
	for k in 6:
		var x := lerpf(-HALF, HALF, (k + 0.5) / 6.0)
		var long := HALF * 2.0 + b.rng.randf_range(0.06, 0.16)
		b.box(Vector3(x, DECK + 0.01, b.rng.randf_range(-0.02, 0.02)), Vector3(0.112, 0.03 + 0.004 * (k % 2), long), M.PLANKS)
	# The railing, open where the ladder comes up.
	for i in 4:
		var p := tops[i]
		var q := tops[(i + 1) % 4]
		for y: float in ([0.14, 0.27] if i != 2 else [0.27]):
			b.beam(p + Vector3(0, y, 0), q + Vector3(0, y + b.rng.randf_range(-0.015, 0.015), 0), 0.015, 4, M.TIMBER)
	var foot := FOOT + 0.24
	for x: float in [-0.09, 0.09]:
		b.beam(Vector3(x * 1.2, -0.03, foot), Vector3(x, DECK + 0.16, HALF + 0.05), 0.017, 4, M.TIMBER)
	for k in 9:
		var t := (k + 0.7) / 9.6
		var y := lerpf(-0.03, DECK + 0.16, t)
		var z := lerpf(foot, HALF + 0.05, t)
		b.beam(Vector3(-0.13, y, z), Vector3(0.13, y + b.rng.randf_range(-0.012, 0.012), z), 0.012, 4, M.TIMBER)
	G._hip(b, Vector3(0, DECK + 0.6, 0), HALF * 2.0 - 0.06, HALF * 2.0 - 0.06, 0.8, 0.1, M.THATCH, M.TIMBER)
	b.footprint = Vector2(1.15, 1.15)
