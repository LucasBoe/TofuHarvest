extends RefCounted
## The lookout (BuildingGen "lookout", its recipe; the user, 2026-12-27): a
## high open platform on four splayed stilts, a railing round it and a ladder up
## its front, no roof (the user, the same day: "make lookout higher and top
## section is just an open platform") - all poles, nothing quite square.
## Its village sees far from it (FogOfWar.SIGHT_LOOKOUT), farther with someone up
## there (Lookouts).

const G := preload("res://scripts/core/village/building_gen.gd")
const M := G.Mat

## Up to the platform, and half its width; the stilts' feet stand out to FOOT.
const DECK := 3.9 # (a quarter more than before: the user, 2026-12-30)
const HALF := 0.4
const FOOT := 0.58
## Rings of poles round the stilts (shares of the way up), crossed braces between.
const RINGS := [0.0, 0.25, 0.5, 0.75, 0.97]
const RAIL := 0.34


static func build(b: G._B) -> void:
	var feet: Array[Vector3] = []
	var tops: Array[Vector3] = []
	for c: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
		var off := Vector2(b.rng.randf_range(-0.03, 0.03), b.rng.randf_range(-0.03, 0.03))
		feet.append(Vector3(c.x * FOOT + off.x, -0.08, c.y * FOOT + off.y))
		tops.append(Vector3(c.x * (HALF - 0.04), DECK, c.y * (HALF - 0.04)))
	for i in 4:
		# The stilts, and the railing's posts on them, each cut a bit differently.
		b.beam(feet[i], tops[i], 0.042, 5, M.TIMBER)
		b.beam(tops[i] - Vector3(0, 0.04, 0), tops[i] + Vector3(0, RAIL + b.rng.randf_range(0.02, 0.09), 0), 0.026, 5, M.TIMBER)
		b.box(Vector3(feet[i].x, -0.03, feet[i].z), Vector3(0.17, 0.09, 0.15), M.STONE)
	for i in 4:
		var j := (i + 1) % 4
		# Rings of poles, one brace between two of them, to and fro on the
		# way up (in front only the lowest: the ladder).
		for k in RINGS.size() - 1:
			var lo: float = RINGS[k]
			var hi: float = RINGS[k + 1]
			if k > 0:
				b.beam(feet[i].lerp(tops[i], lo), feet[j].lerp(tops[j], lo + 0.012), 0.024, 4, M.TIMBER)
			if i == 2 and k > 0:
				continue
			var p := i if k % 2 == 0 else j
			var q := j if k % 2 == 0 else i
			b.beam(feet[p].lerp(tops[p], lo + 0.04), feet[q].lerp(tops[q], hi - 0.02), 0.017, 4, M.TIMBER)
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
		for y: float in ([RAIL * 0.5, RAIL] if i != 2 else [RAIL]):
			b.beam(p + Vector3(0, y, 0), q + Vector3(0, y + b.rng.randf_range(-0.015, 0.015), 0), 0.015, 4, M.TIMBER)
	var foot := FOOT + 0.24
	for x: float in [-0.09, 0.09]:
		b.beam(Vector3(x * 1.2, -0.03, foot), Vector3(x, DECK + 0.16, HALF + 0.05), 0.017, 4, M.TIMBER)
	for k in 18:
		var t := (k + 0.7) / 18.6
		var y := lerpf(-0.03, DECK + 0.16, t)
		var z := lerpf(foot, HALF + 0.05, t)
		b.beam(Vector3(-0.13, y, z), Vector3(0.13, y + b.rng.randf_range(-0.012, 0.012), z), 0.012, 4, M.TIMBER)
	# The way up: the ladder's foot, its top, where one stands (StoneTowers).
	b.meta["ladder"] = PackedVector3Array([Vector3(0, 0, foot + 0.1), Vector3(0, DECK + 0.03, HALF + 0.08), Vector3(0, DECK + 0.03, 0.05)])
	b.footprint = Vector2(1.25, 1.25)
