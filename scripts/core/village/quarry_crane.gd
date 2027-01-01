class_name QuarryCrane
extends Node3D
## The swing crane of a quarry that stands (QuarryGen): the mason hauls on its
## rope, and pull by pull the block comes up out of the pit, round and down on
## the bench (Villagers, round "stone"); let go, its boom swings back by itself
## and rests, till the next block is broken loose and its hook goes down for it.
## Child of the building's node, in its model units. Nothing of it is saved.

const GEN := preload("res://scripts/core/village/quarry_gen.gd")
## Of the whole way (0..1): up till here, round till here, then down.
const UP := 0.5
const ROUND := 0.9
## The block hangs this far over the ground (model units) on the way round.
const CLEAR := 0.42
## As high as a block is drawn (stone_banker.png), on its foot.
const BLOCK_PX := 7.0
## How fast it follows a pull, and goes back empty (of the whole way a second).
const FOLLOW := 1.1
const BACK := 0.3
## Where on the way it rests.
const RESTS := UP + (ROUND - UP) * GEN.REST

var _gen: LandGenerator
var _crane: Dictionary
var _size := 1.0
var _at := RESTS
var _to := RESTS
var _held := 0.0 ## (s till it is taken as let go)
var _loose := 0.0 ## (s till there is no block any more)
var _drawn := -1.0
var _tip := Vector3.ZERO
var _hook_y := 0.0
var _boom: MeshInstance3D
var _rope: MeshInstance3D
var _hook: MeshInstance3D


## Put up on `node`, a quarry that stands (Village._add_attached).
static func raise(node: MeshInstance3D, gen: LandGenerator) -> void:
	if not node.mesh.has_meta("crane"):
		return
	var c := QuarryCrane.new()
	c.name = "Crane"
	c._crane = (node.mesh.get_meta("crane") as Dictionary).duplicate()
	c._gen = gen
	c._size = node.basis.get_scale().x
	node.add_child(c)
	node.set_meta("crane", c)


static func of(b: PlacedBuilding) -> QuarryCrane:
	if b == null or not is_instance_valid(b.node) or not b.node.has_meta("crane"):
		return null
	var c: Variant = b.node.get_meta("crane")
	return c if is_instance_valid(c) else null


func _ready() -> void:
	_boom = _part("quarry_boom")
	_rope = _part("quarry_rope")
	_hook = _part("quarry_hook")
	# The bench on the ground as it is there (rising, at the foot of a cliff).
	var xf := (get_parent() as Node3D).global_transform
	var at := xf * Vector3(GEN.BENCH.x, 0, GEN.BENCH.z)
	var up := (_gen.surface_at(Vector2(at.x, at.z)) - at.y) / _size
	_crane.bench = GEN.BENCH + Vector3(0, up + GEN.TOP, 0)
	_part("quarry_bench").position = GEN.BENCH + Vector3(0, up, 0)
	_draw()


func _part(key: String) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = BuildingGen.mesh(key)
	add_child(mi)
	return mi


## The mason at the rope: `share` of the way hauled by now.
func haul(share: float) -> void:
	_to = maxf(share, _to if _held > 0.0 else 0.0)
	_held = 0.25


## A block lies broken loose in the pit: down with the hook.
func fetch() -> void:
	_loose = 0.25


func _process(delta: float) -> void:
	# (A site again, coming down: what is left of it stands without.)
	visible = (get_parent() as MeshInstance3D).material_override == null
	_held -= delta
	_loose -= delta
	if _held <= 0.0:
		_to = 0.0 if _loose > 0.0 else RESTS
	_at = move_toward(_at, _to, delta * (FOLLOW if _to > _at and _held > 0.0 else BACK))
	if absf(_at - _drawn) > 0.0005:
		_draw()


func _draw() -> void:
	_drawn = _at
	var head: Vector3 = _crane.head
	var pick: Vector3 = _crane.pick
	var bench: Vector3 = _crane.bench
	var tall := block_tall()
	var k := smoothstep(0.0, 1.0, clampf((_at - UP) / (ROUND - UP), 0.0, 1.0))
	var turn := GEN.over(head, k)
	_boom.transform = turn
	_tip = turn * Vector3(GEN.BOOM, 0, 0)
	var high := maxf(CLEAR, bench.y + 0.2) + tall
	_hook_y = lerpf(pick.y + tall, high, clampf(_at / UP, 0.0, 1.0)) if _at < ROUND \
		else lerpf(high, bench.y + tall, clampf((_at - ROUND) / (1.0 - ROUND), 0.0, 1.0))
	_rope.transform = Transform3D(Basis.from_scale(Vector3(1, _tip.y - _hook_y, 1)), _tip)
	_hook.position = Vector3(_tip.x, _hook_y, _tip.z)


## How high the block is drawn stands (model units): so far its foot hangs
## under the hook.
func block_tall() -> float:
	return BLOCK_PX * CameraController.SPRITE_PIXEL / cos(deg_to_rad(40.0)) / _size


## Where a block lies on the bench (world).
func bench_at() -> Vector3:
	return (get_parent() as Node3D).global_transform * (_crane.bench as Vector3)


## Where the foot of the block is (world): on the hook, or still in the pit.
func block_at() -> Vector3:
	if _held <= 0.0:
		return (get_parent() as Node3D).global_transform * (_crane.pick as Vector3)
	return (get_parent() as Node3D).global_transform * Vector3(_tip.x, _hook_y - block_tall(), _tip.z)


## The way from `a` to `b` (map space) along the pit's edge, not over it: the
## points between them (none: straight on).
func way_round(a: Vector2, b: Vector2) -> PackedVector2Array:
	var out := PackedVector2Array()
	var clear := true
	for i in range(1, 8):
		clear = clear and over_pit(a.lerp(b, i / 8.0)) <= 0.0
	if clear:
		return out
	var xf := (get_parent() as Node3D).global_transform
	var p := _local(a)
	var q := _local(b)
	var from := atan2(p.z, p.x)
	var turn := angle_difference(from, atan2(q.z, q.x))
	var n := ceili(absf(turn) / 0.4)
	for i in range(1, n):
		var at := from + turn * i / n
		var w := xf * (Vector3(cos(at), 0, sin(at)) * (_edge(at) + 0.14))
		out.append(Vector2(w.x, w.z))
	return out


func _local(p: Vector2) -> Vector3:
	var node := get_parent() as Node3D
	return node.global_transform.affine_inverse() * Vector3(p.x, node.global_position.y, p.y)


## How far from the middle the pit's edge is at angle `a` (model units).
func _edge(a: float) -> float:
	var rim: PackedFloat32Array = (get_parent() as MeshInstance3D).mesh.get_meta("rim", PackedFloat32Array())
	var n := rim.size() / 2
	if n == 0:
		return 0.0
	var i := int(fposmod(a / TAU, 1.0) * n) % n
	return float(BuildingGen.style("quarry").radius) * maxf(rim[n + i], rim[n + (i + 1) % n])


## How far (m) inside the pit, or too near its edge, `p` (map space) is.
func over_pit(p: Vector2) -> float:
	var q := _local(p)
	return maxf(_edge(atan2(q.z, q.x)) + 0.06 - Vector2(q.x, q.z).length(), 0.0) * _size
