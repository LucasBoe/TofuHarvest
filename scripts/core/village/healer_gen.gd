extends RefCounted
## The healer's hut (BuildingGen "healer", its recipe; the user, 2026-12-29: "I
## would add a special hut for that!"): a low clay house under reed on a stone
## sill, its clay gable to the front with bundles of herbs hung across it to
## dry, a lean-to on its right, a cauldron on three legs and a bed of herbs
## before it.

const G := preload("res://scripts/core/village/building_gen.gd")
const M := G.Mat

const LONG := 1.2
const WIDE := 1.05
const WALL := 0.56
const PITCH := 42.0
## The gable's roof reaches this far out over the front.
const HOOD := 0.3
## The herbs in flower and in leaf: the bundles' colors by turns.
const GREEN := Color(0.7, 1.0, 0.55)
const PURPLE := Color(0.72, 0.56, 0.95)
const YELLOW := Color(1.0, 0.8, 0.35)


static func build(b: G._B) -> void:
	var zf := LONG * 0.5 - 0.15 # (the front wall)
	var zc := zf - LONG * 0.5
	var pitch := deg_to_rad(PITCH)
	b.box(Vector3(0, -0.04, zc), Vector3(WIDE + 0.1, 0.13, LONG + 0.1), M.STONE)
	b.box(Vector3(-0.06, 0, zf + 0.17), Vector3(0.5, 0.05, 0.28), M.STONE)
	# Walls and roof, the ridge along X, then turned: gable to +Z.
	b.xf = Transform3D(Basis(Vector3.UP, -PI * 0.5), Vector3(0, 0, zc))
	G._walls(b, Vector3.ZERO, LONG, WIDE, 0.08, WALL, M.DAUB)
	G._gable_fill(b, Vector3.ZERO, LONG, WIDE, 0.08, WALL, pitch, M.DAUB)
	var x0 := -LONG * 0.5 - 0.1
	var x1 := LONG * 0.5 + HOOD
	var top := G._gable(b, Vector3(0, WALL, 0), x0, x1, WIDE, pitch, 0.1, M.THATCH, M.THATCH, 0.08)
	G._horns(b, Vector3(0, WALL, 0), x1 + 0.01, WIDE, pitch, 0.2, 0.2, 0.026)
	b.xf = Transform3D.IDENTITY
	for x: float in [-WIDE * 0.5, WIDE * 0.5]:
		for z: float in [zf, zf - LONG]:
			b.beam(Vector3(x, 0.05, z), Vector3(x + b.rng.randf_range(-0.015, 0.015), WALL, z), 0.036, 4, M.TIMBER)
	b.beam(Vector3(0, WALL, zf + 0.012), Vector3(0, top - 0.12, zf + 0.012), 0.022, 4, M.TIMBER)
	G._rect_on(b, Vector3(-0.1, 0.09, zf + 0.012), Vector3.RIGHT, Vector3.BACK, 0.27, 0.36, M.DOOR)
	G._rect_on(b, Vector3(0.3, 0.27, zf + 0.012), Vector3.RIGHT, Vector3.BACK, 0.15, 0.14, M.WINDOW)
	# Two posts and the beam under the hood; the herbs hang from it, heads down.
	var zp := zf + HOOD - 0.05
	var beam_y := WALL + 0.02
	for x: float in [-WIDE * 0.5 - 0.02, WIDE * 0.5 + 0.02]:
		b.beam(Vector3(x, 0, zp), Vector3(x, beam_y, zp), 0.03, 5, M.TIMBER)
	b.beam(Vector3(-WIDE * 0.5 - 0.12, beam_y, zp), Vector3(WIDE * 0.5 + 0.12, beam_y + 0.012, zp), 0.026, 5, M.TIMBER, M.LOG_END)
	# The lean-to on the right, wood and baskets under it.
	var zl := zc - 0.12
	b.xf = Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3(0, 0, zl))
	G._lean(b, -0.42, 0.42, WIDE * 0.5 - 0.02, WALL - 0.02, WIDE * 0.5 + 0.44, 0.34, M.THATCH, M.THATCH, 0.055)
	b.xf = Transform3D.IDENTITY
	for z: float in [zl - 0.37, zl + 0.37]:
		b.beam(Vector3(WIDE * 0.5 + 0.38, 0, z), Vector3(WIDE * 0.5 + 0.38, 0.33, z), 0.026, 5, M.TIMBER)
	b.attached = true
	for k in 7:
		if k == 4 or k == 5:
			continue # (room for those hung up while one watches: CraftSteps.LYING)
		var x := lerpf(-WIDE * 0.5 + 0.09, WIDE * 0.5 - 0.09, k / 6.0) + b.rng.randf_range(-0.015, 0.015)
		var long := b.rng.randf_range(0.15, 0.21)
		b.begin_piece()
		b.tint = [PURPLE, GREEN, YELLOW][k % 3]
		b.frustum(Vector3(x, beam_y - 0.02 - long, zp + 0.03), 0.058, 0.018, long, 6, [M.CLOTH, M.TURF, M.THATCH][k % 3])
		b.end_piece()
	b.tint = Color.WHITE
	G._basket(b, Vector3(WIDE * 0.5 + 0.22, 0, zl + 0.3), 0.075, 0.08, PURPLE)
	G._basket(b, Vector3(WIDE * 0.5 + 0.2, 0, zl + 0.08), 0.07, 0.08, GREEN)
	# The cauldron over cold ashes, hung from three poles.
	var c := Vector3(-0.5, 0, zp + 0.27)
	for k in 3:
		var a := TAU * k / 3.0 + 0.4
		b.beam(c + Vector3(cos(a) * 0.17, 0, sin(a) * 0.15), c + Vector3(-cos(a) * 0.02, 0.42, -sin(a) * 0.02), 0.013, 4, M.TIMBER)
	for k in 6:
		var a := TAU * k / 6.0
		b.box(c + Vector3(cos(a) * 0.11, 0, sin(a) * 0.1), Vector3(0.055, 0.04, 0.05), M.STONE)
	b.begin_piece()
	b.frustum(c + Vector3(0, 0.08, 0), 0.06, 0.095, 0.1, 8, M.METAL)
	b.tint = Color(0.45, 0.8, 0.35)
	b.prism(c + Vector3(0, 0.18, 0), 0.08, 0.006, 8, M.TURF)
	b.tint = Color.WHITE
	b.end_piece()
	# The herb bed: two rows, green and in flower, in a low plank frame.
	var h := Vector3(0.38, 0, zp + 0.27)
	b.box(h, Vector3(0.68, 0.05, 0.3), M.SOIL)
	for z: float in [-0.15, 0.15]:
		b.box(h + Vector3(0, 0, z), Vector3(0.7, 0.075, 0.025), M.PLANKS)
	for x: float in [-0.35, 0.35]:
		b.box(h + Vector3(x, 0, 0), Vector3(0.025, 0.075, 0.3), M.PLANKS)
	for row in 2:
		for i in 6:
			var p := h + Vector3(-0.27 + i * 0.108 + b.rng.randf_range(-0.012, 0.012), 0.05, -0.065 + row * 0.13)
			var high := b.rng.randf_range(0.06, 0.1)
			b.begin_piece()
			b.tint = Color(0.75, 1.0, 0.6)
			b.prism(p, 0.034, high, 5, M.TURF)
			if (i + row) % 2 == 0:
				b.tint = PURPLE
				b.prism(p + Vector3(0, high, 0), 0.032, 0.05, 5, M.CLOTH)
			b.end_piece()
	b.tint = Color.WHITE
	b.attached = false
	# Where the healer stirs (Villagers._treat_task).
	b.meta["cauldron"] = c
	b.footprint = Vector2(WIDE + 0.55, LONG + 0.7)
	# (Where the work meets it: CraftSteps.ROUNDS.)
	b.meta["yard"] = {"beam": Vector3(0.3, beam_y - 0.06, zp + 0.05), "cauldron": c + Vector3(0, 0.2, 0), "door": Vector3(-0.1, 0.26, zf + 0.03)}
