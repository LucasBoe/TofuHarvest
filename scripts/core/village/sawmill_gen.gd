extends RefCounted
## The sawmill by the river (BuildingGen "sawmill", its recipe): an open timber
## frame without roof or walls on a plank deck (the user, 2026-12-30: the whole
## process is to be seen), its back over the bank. A log goes through it along
## local x: log deck at the left end, carriage, saw in the middle, boards at the
## right end. The wheel ("mill_wheel") hangs over the water at its back (local
## -z), its shaft goes in under the saw. The moving parts are meshes of their
## own, moved by LogDrive: the wheel, the saw's gate ("mill_gate") and what is
## sawn of a trunk ("mill_sawn").

const G := preload("res://scripts/core/village/building_gen.gd")
const M := G.Mat

const LONG := 1.85
const DEEP := 0.94
const WHEEL_R := 0.46
const WHEEL_W := 0.24
## The wheel's middle: this far behind the mill's (its height: LogDrive, by the
## river's level).
const WHEEL_Z := -0.69
const SILL := 0.5 # (the sill reaches down the bank)


## The deck's top, and the middle of a log on the carriage over it.
const FLOOR := 0.078
const LOG_Y := 0.4
## A log on the carriage: length, radius. It ends up as far right of the saw.
const LOG_LONG := 0.8
const LOG_R := 0.12


## Freshly sawn wood: the two browns of the planks carried and stacked
## (icon_planks), so that the boards off the saw are the same ones.
const PALE := Color(1.05, 0.87, 0.76)
const BROWN := Color(0.66, 0.47, 0.37)


## `flip`: the other way round (its log end to the right) - it always stands up
## the river, where the trunks come from (Village._place).
static func build(b: G._B, flip := false) -> void:
	var d := -1.0 if flip else 1.0
	var zf := DEEP * 0.5 - 0.05
	var xe := LONG * 0.5 - 0.05
	b.box(Vector3(0, -SILL, 0), Vector3(LONG + 0.12, SILL + 0.06, DEEP + 0.08), M.STONE)
	# (Dark and calm, so that the pale log and boards stand out on it.)
	b.tint = Color(0.5, 0.48, 0.48)
	b.box(Vector3(0, 0.06, 0), Vector3(LONG, FLOOR - 0.06, DEEP), M.TIMBER)
	b.tint = Color.WHITE
	# The bare frame: four posts, a plate across each end and one along the back.
	var h := 0.66
	for x: float in [-xe, xe]:
		for z: float in [-zf, zf]:
			G._post(b, Vector3(x, FLOOR, z), h, 0.034, 0.008)
		b.beam(Vector3(x, FLOOR + h, -zf - 0.08), Vector3(x, FLOOR + h, zf + 0.08), 0.03, 4, M.TIMBER, M.LOG_END)
	b.attached = true
	# The two tall posts the saw runs between, over the frame.
	for z: float in [-0.23, 0.23]:
		b.beam(Vector3(0, FLOOR, z), Vector3(0, 1.08, z), 0.04, 4, M.TIMBER, M.LOG_END)
	b.beam(Vector3(0, 1.06, -0.3), Vector3(0, 1.06, 0.3), 0.036, 4, M.TIMBER, M.LOG_END)
	# The carriage's bed on stout legs.
	b.tint = Color(0.72, 0.68, 0.66)
	b.box(Vector3(0, LOG_Y - LOG_R - 0.05, 0), Vector3(xe * 2.0 - 0.1, 0.05, 0.2), M.TIMBER)
	for x: float in [-0.68, 0.68]:
		b.box(Vector3(x, FLOOR, 0), Vector3(0.08, LOG_Y - LOG_R - 0.05 - FLOOR, 0.18), M.TIMBER)
	b.tint = Color.WHITE
	# Sawdust under the saw.
	b.tint = Color(0.9, 0.8, 0.6)
	for z: float in [-0.2, 0.2]:
		b.frustum(Vector3(0.12 * d, FLOOR, z), 0.12, 0.03, 0.05, 7, M.SAWN)
	b.tint = Color.WHITE
	# Boards stacked at the right end.
	for i in 7:
		b.xf = Transform3D(Basis(Vector3.UP, b.rng.randf_range(-0.06, 0.06)), Vector3((LONG * 0.5 + 0.28) * d, 0.02 + i * 0.045, 0.02))
		for k in 3:
			b.tint = PALE if (i + k) % 2 == 0 else BROWN
			b.box(Vector3((k - 1) * 0.115, 0, 0), Vector3(0.1, 0.04, 0.78), M.SAWN)
	b.xf = Transform3D.IDENTITY
	b.tint = Color.WHITE
	# The log deck's two bearers.
	for z: float in [-0.2, 0.2]:
		b.beam(Vector3((-LONG * 0.5 - 0.62) * d, 0.03, z), Vector3((-LONG * 0.5 - 0.06) * d, 0.03, z), 0.035, 5, M.TIMBER, M.LOG_END)
	b.attached = false
	b.meta["wheel"] = Vector3(0, 0, WHEEL_Z)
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


## The wheel, its axle along z through the origin, with its shaft into the
## mill's foot. Few, broad parts: it is a dozen texels high.
static func wheel(b: G._B) -> void:
	var n := 8
	b.tint = Color(0.8, 0.78, 0.78) # (wet)
	b.beam(Vector3(0, 0, -WHEEL_W * 0.5 - 0.06), Vector3(0, 0, 0.3), 0.055, 6, M.TIMBER, M.LOG_END)
	for z: float in [-WHEEL_W * 0.5, WHEEL_W * 0.5]:
		for i in n:
			var a := Vector3(cos(TAU * i / n), sin(TAU * i / n), 0) * WHEEL_R * 0.78
			var e := Vector3(cos(TAU * (i + 1) / n), sin(TAU * (i + 1) / n), 0) * WHEEL_R * 0.78
			b.beam(a + Vector3(0, 0, z), e + Vector3(0, 0, z), 0.04, 4, M.TIMBER)
		for i in 2:
			var d := Vector3(cos(PI * i / 2.0), sin(PI * i / 2.0), 0) * WHEEL_R * 0.78
			b.beam(-d + Vector3(0, 0, z), d + Vector3(0, 0, z), 0.032, 4, M.TIMBER)
	b.tint = Color(1.15, 1.08, 1.0)
	for i in n:
		b.xf = Transform3D(Basis(Vector3.BACK, TAU * i / n), Vector3.ZERO)
		b.box(Vector3(WHEEL_R * 0.86, -0.02, 0), Vector3(WHEEL_R * 0.28, 0.04, WHEEL_W + 0.03), M.TIMBER)
	b.xf = Transform3D.IDENTITY
	b.tint = Color.WHITE
	b.footprint = Vector2(WHEEL_R * 2.0, WHEEL_W)
