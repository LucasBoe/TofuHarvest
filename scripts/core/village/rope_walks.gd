extends Node3D
## Rope being made at the ropewalks (a child of Villagers; the user,
## 2026-12-30: "reed -> rope -> ships"): one batch goes through STEPS, the
## ropemaker walking the lane - backwards from the hooks as each strand is
## spun out of their hands, forwards again as the three are laid into one
## rope, out once more coiling it up. How far a batch is, is one number: the
## seconds worked at it (Villagers.ropewalks' "work"); everything shown here
## follows from it, so a rope left in the evening hangs there till morning.

const G := preload("res://scripts/core/village/building_gen.gd")

## [what, seconds, from, to]: from and to on the lane, 0 by the hooks, 1 at
## the far post.
const STEPS := [
	["spin", 5.5, 0.0, 1.0], ["back", 1.8, 1.0, 0.0],
	["spin", 5.5, 0.0, 1.0], ["back", 1.8, 1.0, 0.0],
	["spin", 5.5, 0.0, 1.0], ["lay", 5.0, 1.0, 0.0],
	["coil", 3.5, 0.0, 1.0],
]
const STRANDS := 3
## Drawn like the climbers' ropes (ClimbRopes), in texels: a strand, the laid
## rope, the dark line round it; the pieces of light and dark along it (m).
const STRAND := 1.05
const ROPE := 2.05
const EDGE := 2.0
const TWIST := 0.16
## The strands' colour (still reed), and the finished rope's (ClimbRopes').
const REED := Color(0.76, 0.68, 0.4)
const REED_DARK := Color(0.56, 0.48, 0.25)
## How far it sags (share of its length); the twist running along it and the
## wheel's turning (a second).
const SAG := 0.035
const RUN := 0.5
const TURN := 5.0
## The hands: over the ground, and before the body (m).
const HAND := Vector2(0.48, 0.2)

## PlacedBuilding -> {line, wheel, phase, drawn}.
var _shown := {}


static func total() -> float:
	var t := 0.0
	for s: Array in STEPS:
		t += float(s[1])
	return t


## Where a batch is after `work` seconds: {step, kind, share (of the step),
## at (on the lane, 0..1), pace (of the lane a second), strands (done)}.
static func at(work: float) -> Dictionary:
	var t := clampf(work, 0.0, total() - 0.001)
	var strands := 0
	for i in STEPS.size():
		var s: Array = STEPS[i]
		if t < float(s[1]):
			var share := t / float(s[1])
			return {"step": i, "kind": s[0], "share": share, "at": lerpf(s[2], s[3], share), "pace": 1.0 / float(s[1]), "strands": strands}
		t -= float(s[1])
		if s[0] == "spin":
			strands += 1
	return {}


## The lane at ropewalk `b` in the world: [by the hooks, at the far post]; []
## if its model has none (broken down, not built).
static func lane(b: PlacedBuilding) -> Array:
	var mesh := _mesh(b)
	if mesh == null:
		return []
	var xf := (b.node as Node3D).global_transform
	return (mesh.get_meta("lane") as Array).map(func(p: Vector3) -> Vector3: return xf * p)


## A spot of its model in the world, on the map.
static func spot(b: PlacedBuilding, key: String) -> Vector2:
	var mesh := _mesh(b)
	if mesh == null:
		return Vector2.INF
	var p: Vector3 = (b.node as Node3D).global_transform * (mesh.get_meta(key) as Vector3)
	return Vector2(p.x, p.z)


static func _mesh(b: PlacedBuilding) -> Mesh:
	if b == null or not is_instance_valid(b.node):
		return null
	var mi := b.node as MeshInstance3D
	return mi.mesh if mi != null and mi.mesh != null and mi.mesh.has_meta("lane") else null


## Shows ropewalk `b` with its batch `work` seconds in (0: an empty lane);
## `turning`: someone is at it now, `hands`: where they stand (world).
func show_walk(b: PlacedBuilding, work: float, turning: bool, hands: Vector3, delta: float, cam: Camera3D) -> void:
	var mesh := _mesh(b)
	if mesh == null or cam == null:
		clear(b)
		return
	var e: Dictionary = _shown.get(b, {})
	if e.is_empty():
		e = {"line": MeshInstance3D.new(), "wheel": MeshInstance3D.new(), "phase": 0.0, "drawn": Vector3(-1, 0, 0)}
		e.line.mesh = ArrayMesh.new()
		e.line.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(e.line)
		e.wheel.mesh = _wheel()
		b.node.add_child(e.wheel)
		e.wheel.position = mesh.get_meta("wheel")
		_shown[b] = e
	var now := at(work)
	if turning:
		e.phase = float(e.phase) + delta
		if now.kind in ["spin", "lay"]:
			(e.wheel as Node3D).rotation.x += TURN * delta
	var key := Vector3(work, cam.global_rotation.y, e.phase)
	if key.is_equal_approx(e.drawn):
		return
	e.drawn = key
	var out := e.line.mesh as ArrayMesh
	out.clear_surfaces()
	if work <= 0.0:
		return
	var xf := (b.node as Node3D).global_transform
	var gap := float(mesh.get_meta("gap"))
	var hook: Vector3 = mesh.get_meta("hook")
	var peg: Vector3 = mesh.get_meta("peg")
	var run := float(e.phase) * RUN
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	# (Left hanging, nobody at it: the end on the peg nearest to where it was.)
	var to_hook := xf * hook - xf * peg
	to_hook.y = 0.0
	to_hook = to_hook.normalized()
	var hold := lerpf(0.0, 1.0, float(now.at))
	var on_line := (xf * hook).lerp(xf * peg, clampf(hold, 0.06, 1.0))
	var held := hands + Vector3.UP * HAND.x + to_hook * (HAND.y if now.kind in ["spin", "lay"] else -HAND.y) if turning else on_line
	if turning and now.kind == "lay": # (it runs through their hands: behind them, not over them)
		held -= to_hook * HAND.y + cam.global_basis.z * 0.3
	for k in STRANDS:
		var side := Vector3(0, 0, (k - 1) * gap)
		var a := xf * (hook + side)
		var z := xf * (peg + side)
		match String(now.kind):
			"spin", "back":
				if k < int(now.strands):
					_line(st, a, z, STRAND, REED, REED_DARK, 0.0, cam)
				elif k == int(now.strands) and now.kind == "spin":
					_line(st, a, held, STRAND, REED, REED_DARK, run, cam)
			"lay":
				_line(st, a, held, STRAND, REED, REED_DARK, run, cam)
	if now.kind == "lay":
		_line(st, held, xf * peg, ROPE, ClimbRopes.HEMP, ClimbRopes.HEMP_DARK, run, cam)
	elif now.kind == "coil":
		_line(st, held, xf * peg, ROPE, ClimbRopes.HEMP, ClimbRopes.HEMP_DARK, 0.0, cam)
	st.commit(out)
	if out.get_surface_count() > 0:
		out.surface_set_material(0, ClimbRopes._material())


## From `a` to `z`, sagging a little, flat to the camera: a dark line, and on
## it light and dark by turns, moved on by `run` (m).
func _line(st: SurfaceTool, a: Vector3, z: Vector3, thick: float, light: Color, dark: Color, run: float, cam: Camera3D) -> void:
	var long := a.distance_to(z)
	if long < 0.05:
		return
	var eye := cam.global_basis.z
	var px := CameraController.SPRITE_PIXEL
	var cuts := [0.0]
	var first := fposmod(run, TWIST)
	var n := int(floorf(run / TWIST))
	var d := first
	while d < long:
		if d > 0.001:
			cuts.append(d)
		d += TWIST
	cuts.append(long)
	var on := func(s: float) -> Vector3:
		var f := s / long
		return a.lerp(z, f) + Vector3.DOWN * (4.0 * f * (1.0 - f) * SAG * long)
	for coat in 2:
		var half := (thick + (EDGE if coat == 0 else 0.0)) * px * 0.5
		var off := eye * (0.05 + 0.03 * coat)
		for i in cuts.size() - 1:
			var p: Vector3 = on.call(cuts[i]) + off
			var q: Vector3 = on.call(cuts[i + 1]) + off
			var side := (q - p).cross(eye)
			if side.length() < 0.0001:
				continue
			side = side.normalized() * half
			st.set_color(ClimbRopes.EDGE if coat == 0 else (light if posmod(i - n + (1 if first > 0.001 else 0), 2) == 0 else dark))
			for v: Vector3 in [p - side, q + side, p + side, p - side, q - side, q + side]:
				st.set_normal(Vector3.UP)
				st.add_vertex(v)


## The wheel that turns the hooks: a rim, spokes and a handle (its axle along
## X; model units, a child of the building).
static func _wheel() -> Mesh:
	return G.mesh("rope_wheel")


func clear(b: PlacedBuilding) -> void:
	if not _shown.has(b):
		return
	for k: String in ["line", "wheel"]:
		if is_instance_valid(_shown[b][k]):
			_shown[b][k].queue_free()
	_shown.erase(b)


func shown() -> Array:
	return _shown.keys()
