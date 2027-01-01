extends RefCounted
## The sawmill by the river (BuildingGen "sawmill", its recipe; picked by the
## user, 2027-01-01): a water wheel taller than a man behind a low open deck,
## without roof or walls (the user, 2026-12-30: the whole process is to be
## seen). Only what it costs: wood, and clay for the rim round the deck and the
## lump the wheel's shaft lies on. A log goes through along local x: log deck at
## the left end, carriage, saw in the middle, boards at the right end. The wheel
## ("mill_wheel") hangs over the water at its back (local -z), toward the
## boards' end: the trunks come down the river to the other. The moving parts
## are meshes of their own, moved by LogDrive: the wheel, the saw's gate
## ("mill_gate") and what is sawn of a trunk ("mill_sawn").

const G := preload("res://scripts/core/village/building_gen.gd")
const M := G.Mat

const LONG := 1.85
const DEEP := 0.94
const WHEEL_R := 0.74
const WHEEL_W := 0.26
## The wheel's middle: this far behind the mill's (its height: LogDrive, by the
## river's level).
const WHEEL_Z := -0.7
## ... toward the boards' end, and how high its middle may hang at most.
const WHEEL_X := 0.3
const WHEEL_UP := 0.4
const SILL := 0.5 # (the sill reaches down the bank)


## The deck's top, and the middle of a log on the carriage over it.
const FLOOR := 0.078
const LOG_Y := 0.4
## A log on the carriage: length, radius. It ends up as far right of the saw.
const LOG_LONG := 0.8
const LOG_R := 0.12


## Freshly sawn wood: the two calm browns of planks everywhere - under the saw,
## stacked, leaning at a woodcamp (WoodcampGen), and carried (icon_planks_out).
const PALE := Color(0.6, 0.55, 0.55)
const BROWN := Color(0.47, 0.42, 0.42)


## `flip`: the other way round (its log end to the right) - it always stands up
## the river, where the trunks come from (Village._place).
static func build(b: G._B, flip := false) -> void:
	var d := -1.0 if flip else 1.0
	var xe := LONG * 0.5 - 0.05
	var clay := Color(1.0, 0.97, 0.92)
	# The bank faced with clay, a thick uneven rim of it round the deck.
	b.stage = 0
	b.tint = clay
	b.box(Vector3(0, -SILL, 0), Vector3(LONG + 0.05, SILL + 0.06, DEEP + 0.06), M.DAUB)
	for k in 9:
		b.box(Vector3(-0.88 + k * 0.22, 0, DEEP * 0.5 + 0.03 + b.rng.randf_range(-0.01, 0.01)),
			Vector3(b.rng.randf_range(0.23, 0.26), FLOOR + b.rng.randf_range(0.02, 0.05), 0.14), M.DAUB)
	for s: float in [-1.0, 1.0]:
		for k in 4:
			b.box(Vector3((LONG * 0.5 + 0.03) * s, 0, -0.33 + k * 0.23), Vector3(0.13, FLOOR + b.rng.randf_range(0.02, 0.05), 0.25), M.DAUB)
	# (Dark and calm, so that the pale log and boards stand out on it.)
	b.stage = 1
	b.tint = Color(0.62, 0.6, 0.6)
	b.box(Vector3(0, 0.03, 0), Vector3(LONG, FLOOR - 0.03, DEEP), M.PLANKS)
	b.stage = -1
	# The lump of clay the wheel's shaft lies on.
	b.tint = clay
	var at := Vector3(WHEEL_X * d, 0, -DEEP * 0.5 + 0.06)
	var high := WHEEL_UP + 0.05
	for ring: Array in [[0.0, 0.45, 0.19, 0.165], [0.45, 0.85, 0.165, 0.11], [0.85, 1.0, 0.11, 0.065]]:
		b.frustum(at + Vector3(0, high * float(ring[0]), 0), ring[2], ring[3], high * (float(ring[1]) - float(ring[0])), 9, M.DAUB)
	b.tint = Color.WHITE
	# The two tall posts the saw runs between.
	for z: float in [-0.25, 0.25]:
		b.beam(Vector3(0, FLOOR, z * 1.1), Vector3(0, 1.0, z), 0.042, 5, M.LOGS_V, M.LOG_END)
	b.beam(Vector3(0, 0.96, -0.36), Vector3(0, 0.98, 0.36), 0.04, 5, M.LOGS_V, M.LOG_END)
	b.attached = true
	# The carriage's bed on stout legs.
	b.tint = Color(0.72, 0.68, 0.66)
	b.box(Vector3(0, LOG_Y - LOG_R - 0.05, 0), Vector3(xe * 2.0 - 0.1, 0.05, 0.2), M.TIMBER)
	for x: float in [-0.68, 0.68]:
		b.box(Vector3(x, FLOOR, 0), Vector3(0.08, LOG_Y - LOG_R - 0.05 - FLOOR, 0.18), M.TIMBER)
	# Sawdust under the saw.
	b.tint = Color(0.9, 0.8, 0.6)
	for z: float in [-0.2, 0.2]:
		b.frustum(Vector3(0.12 * d, FLOOR, z), 0.12, 0.03, 0.05, 7, M.SAWN)
	# Boards stacked at the right end, in two layers (one by one they flicker).
	var pile := (LONG * 0.5 + 0.28) * d
	b.tint = Color.WHITE
	for z: float in [-0.25, 0.25]:
		b.box(Vector3(pile, 0, z), Vector3(0.4, 0.03, 0.05), M.TIMBER)
	b.tint = BROWN
	b.box(Vector3(pile, 0.03, 0.02), Vector3(0.34, 0.16, 0.78), M.SAWN)
	b.tint = PALE
	b.box(Vector3(pile - 0.02, 0.19, 0.0), Vector3(0.28, 0.08, 0.74), M.SAWN)
	b.tint = Color.WHITE
	# The log deck's two bearers.
	for z: float in [-0.2, 0.2]:
		b.beam(Vector3((-LONG * 0.5 - 0.62) * d, 0.03, z), Vector3((-LONG * 0.5 - 0.06) * d, 0.03, z), 0.035, 5, M.TIMBER, M.LOG_END)
	b.attached = false
	b.meta["wheel"] = Vector3(WHEEL_X * d, 0, WHEEL_Z)
	b.meta["saw"] = Vector3(0, 0.1, 0.0)
	b.meta["logs"] = Vector3((-LONG * 0.5 - 0.34) * d, 0.07, 0.0)
	b.meta["way"] = d
	b.footprint = Vector2(LONG + 0.3, DEEP + 0.24)


## The saw in its gate, where it stands: goes up and down. (These parts keep
## their height over the floor: the shader darkens what is near a model's foot.)
static func gate(b: G._B) -> void:
	var at := LOG_Y + 0.17
	for y: float in [-0.27, 0.27]:
		b.beam(Vector3(0, at + y, -0.2), Vector3(0, at + y, 0.2), 0.03, 4, M.TIMBER)
	b.box(Vector3(0, at - 0.26, 0), Vector3(0.12, 0.52, 0.045), M.ASHLAR)
	b.footprint = Vector2(0.1, 0.4)


## What has gone through: pale boards 1 long along x, from the saw to the right
## (LogDrive stretches them; the trunk itself is the tree's, LogDrive.Trunk).
static func sawn(b: G._B) -> void:
	for i in 3:
		b.tint = PALE if i != 1 else BROWN
		var tall := LOG_R * (1.9 if i == 1 else 1.5)
		b.box(Vector3(0.5, LOG_Y - tall * 0.5, (i - 1) * 0.085), Vector3(1, tall, 0.062), M.SAWN)
	b.tint = Color.WHITE
	b.footprint = Vector2(1, 0.2)


## One link of the boom in the river, along x: a thin old log, a rope to the next.
static func float_mesh() -> Mesh:
	return G.mesh("mill_float")


static func float_link(b: G._B) -> void:
	b.beam(Vector3(-0.27, 0, 0), Vector3(0.27, 0, 0), 0.065, 6, M.TIMBER, M.LOG_END)
	b.tint = Color(1.5, 1.4, 1.2)
	b.beam(Vector3(0.25, 0.02, 0), Vector3(0.38, 0.02, 0), 0.02, 4, M.TIMBER)
	b.tint = Color.WHITE
	b.footprint = Vector2(0.6, 0.12)


## What it is tied to at both ends.
static func stake_mesh() -> Mesh:
	return G.mesh("mill_stake")


static func stake(b: G._B) -> void:
	b.beam(Vector3(0, -0.9, 0), Vector3(0.03, 0.3, 0), 0.06, 6, M.TIMBER, M.LOG_END)
	b.footprint = Vector2(0.12, 0.12)


## The wheel, its axle along z through the origin, the shaft out to the mill.
## Few, broad parts: one band of boards, paddles standing out of it, a cross.
static func wheel(b: G._B) -> void:
	var n := 12
	var r := WHEEL_R
	var w := WHEEL_W
	b.tint = Color(0.95, 0.9, 0.88) # (wet)
	b.beam(Vector3(0, 0, -w * 0.5 - 0.08), Vector3(0, 0, w * 0.5 + 0.22), 0.065, 6, M.TIMBER, M.LOG_END)
	var half := r * 0.8 * tan(PI / n)
	for i in n:
		b.xf = Transform3D(Basis(Vector3.BACK, TAU * i / n), Vector3.ZERO)
		b.box(Vector3(r * 0.8, -half, 0), Vector3(r * 0.13, half * 2.08, w), M.PLANKS)
		b.xf = Transform3D(Basis(Vector3.BACK, TAU * (i + 0.5) / n), Vector3.ZERO)
		b.box(Vector3(r * 0.92, -0.03, 0), Vector3(r * 0.17, 0.06, w + 0.08), M.PLANKS)
	b.xf = Transform3D.IDENTITY
	for i in 2:
		var d := Vector3(cos(PI * i / 2.0), sin(PI * i / 2.0), 0) * r * 0.78
		b.beam(Vector3(0, 0, w * 0.3) - d, Vector3(0, 0, w * 0.3) + d, 0.045, 4, M.LOGS_V)
	b.tint = Color.WHITE
	b.footprint = Vector2(r * 2.0, w)
