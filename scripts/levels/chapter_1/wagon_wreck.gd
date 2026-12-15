class_name WagonWreck
extends MeshInstance3D
## The travellers' wagon (Chapter I, RoadHome's Phase II): a farm cart
## thrown on its side in the road - its bed's floor stood up on edge, one
## wheel up in the air on its axle, the other broken off and lying beside
## it, the shaft askew - its load spilled out of the open side: sacks,
## crates, a barrel. Built from the buildings' kit (BuildingGen), outlined
## as they are. Local space: x along the road, the open side toward -z.

## The bed: long, wide (now its height, on its side), deep (now across).
const BED := Vector3(2.4, 1.1, 0.5)
const PLANK := 0.06
const WHEEL_R := 0.45
const WHEEL_T := 0.07
const AXLE_AT := 0.75
## How far off the road's middle it lies, toward the ditch (map units).
const OFF_ROAD := 0.7
## The outlaws' arrows in the nest (arrows()): each [across, height, lean
## up] - stuck ARROW_IN before the hive's middle (toward the camera, in
## front of its sprite), ARROW_LEN long, all shot from one side.
const ARROWS := [Vector3(-0.2, 1.15, 0.6), Vector3(0.15, 0.85, 0.35), Vector3(0.0, 1.35, 0.95)]
const ARROW_IN := 0.35
const ARROW_LEN := 1.05
const ARROW_R := 0.04


## The wreck at map position `p` on a road running along `dir`, its open
## side (the spilled load) turned toward the camera's side (`to_cam`).
static func make(gen: LandGenerator, p: Vector2, dir: Vector2, to_cam: Vector2, seed_value: int) -> WagonWreck:
	var w := WagonWreck.new()
	w.name = "WagonWreck"
	var b := BuildingGen._B.new()
	b.rng.seed = seed_value
	_build(b)
	w.mesh = b.commit(BuildingGen.material())
	var yaw := atan2(-dir.y, dir.x)
	# Local -z (the open side) in the map: -(sin yaw, cos yaw).
	if Vector2(-sin(yaw), -cos(yaw)).dot(to_cam) < 0.0:
		yaw += PI
	var side := Vector2(sin(yaw), cos(yaw)) # (the floor's side, away from the camera)
	var at := p + side * OFF_ROAD
	w.position = Vector3(at.x, gen.surface_at(at), at.y)
	w.rotation.y = yaw
	return w


## The outlaws' arrows stuck in the nest at map position `p` (the shots
## that set its beasts on the travellers), standing out of it on the
## camera's side (`to_cam`).
static func arrows(gen: LandGenerator, p: Vector2, to_cam: Vector2, seed_value: int) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	m.name = "NestArrows"
	var b := BuildingGen._B.new()
	b.rng.seed = seed_value
	var cam := Vector3(to_cam.x, 0.0, to_cam.y).normalized()
	var across := Vector3.UP.cross(cam).normalized()
	for a: Vector3 in ARROWS:
		var tip := cam * ARROW_IN + across * a.x + Vector3.UP * a.y
		var d := (across * 0.85 + Vector3.UP * a.z + cam * 0.35).normalized()
		var tail := tip + d * ARROW_LEN
		b.beam(tip - d * 0.05, tail, ARROW_R, 4, BuildingGen.Mat.TIMBER)
		b.beam(tail - d * 0.16, tail, ARROW_R * 1.8, 4, BuildingGen.Mat.CLOTH) # (the fletching)
	m.mesh = b.commit(BuildingGen.material())
	m.position = Vector3(p.x, gen.surface_at(p), p.y)
	return m


static func _build(b: BuildingGen._B) -> void:
	var r := b.rng
	var P := BuildingGen.Mat.PLANKS
	var T := BuildingGen.Mat.TIMBER
	var hx := BED.x * 0.5
	var hz := BED.z * 0.5
	# The bed on its side: the floor stood up at the back (+z), the side
	# boards one on the ground and one on top, the end boards.
	b.box(Vector3(0, 0, hz - PLANK * 0.5), Vector3(BED.x, BED.y, PLANK), P)
	b.box(Vector3(0, 0, 0), Vector3(BED.x, PLANK, BED.z), P)
	b.box(Vector3(0, BED.y - PLANK, 0), Vector3(BED.x, PLANK, BED.z), P)
	for sx: float in [-1.0, 1.0]:
		b.box(Vector3(sx * (hx - PLANK * 0.5), 0, 0), Vector3(PLANK, BED.y, BED.z), P)
	# Under the floor: two beams along it and the axles across (now upright).
	for y: float in [0.22, BED.y - 0.22]:
		b.beam(Vector3(-hx - 0.15, y, hz + 0.05), Vector3(hx + 0.15, y, hz + 0.05), 0.055, 4, T)
	for sx: float in [-1.0, 1.0]:
		b.beam(Vector3(sx * AXLE_AT, 0.02, hz + 0.12), Vector3(sx * AXLE_AT, BED.y + 0.2, hz + 0.12), 0.05, 6, T)
	# The upper wheel still on its axle (flat in the air), the other broken
	# off, lying in the road.
	b.prism(Vector3(AXLE_AT, BED.y + 0.2, hz + 0.12), WHEEL_R, WHEEL_T, 12, T)
	b.prism(Vector3(-hx - 0.7, 0.0, hz + 0.6), WHEEL_R, WHEEL_T, 12, T)
	b.prism(Vector3(-hx - 0.7, WHEEL_T, hz + 0.6), 0.1, 0.05, 8, BuildingGen.Mat.DARK)
	# The shaft, thrown askew.
	b.beam(Vector3(hx - 0.1, 0.35, hz - 0.1), Vector3(hx + 1.5, 0.04, hz + 0.55), 0.05, 6, T)
	# The load, spilled out of the open side: sacks, crates, a barrel.
	for i in 4:
		var c := Vector3(r.randf_range(-hx, hx) * 0.8, 0, -hz - r.randf_range(0.2, 1.1))
		b.xf = Transform3D(Basis(Vector3.UP, r.randf() * TAU) * Basis(Vector3.RIGHT, r.randf_range(-0.2, 0.2)), c)
		b.box(Vector3.ZERO, Vector3(0.42, 0.26, 0.3), BuildingGen.Mat.CLOTH)
	for i in 2:
		var c := Vector3(r.randf_range(-hx, hx) * 0.7, 0, -hz - r.randf_range(0.4, 1.4))
		b.xf = Transform3D(Basis(Vector3.UP, r.randf() * TAU) * Basis(Vector3.FORWARD, r.randf_range(-0.25, 0.25)), c)
		b.box(Vector3.ZERO, Vector3(0.44, 0.4, 0.44), P)
	b.xf = Transform3D(Basis(Vector3.FORWARD, PI * 0.5) * Basis(Vector3.UP, r.randf() * TAU), Vector3(hx * 0.4, 0.2, -hz - 1.5))
	b.prism(Vector3(0, -0.28, 0), 0.2, 0.56, 8, P)
	b.xf = Transform3D.IDENTITY
