extends RefCounted
## One huge rock (HugeRocks) as something to climb: soldiers sent to guard it
## go up the side that faces the viewer and stand on its top (Spearmen).

const CLIFFS := preload("res://scripts/core/land/highland_cliffs.gd")
## As many men as stand on one rock, and how far apart.
const MOST := 8
const ROOM := 1.0
## No place lower than this share of its height.
const LOWEST := 0.4
## Toward the viewer, steeply: nothing of the rock may hide a man up there.
const TO_EYE := Vector3(0.383, 0.643, 0.663)

var cell := -1
## Its middle on the map.
var pos: Vector2
var footprint: PackedVector2Array
var node: MeshInstance3D
## A way up for each man: from the ground (first point) to where he stands
## on top (last), world space.
var ways: Array[PackedVector3Array] = []
## How far round its middle those stand who find no room on top.
var radius := 0.0
## What people call it. `inside`: no rock but a tower with stairs - its ways
## go from before its door (1st point) through it (2nd), up unseen (to the
## 3rd) and out on top; no ropes.
var title := "huge rock"
var inside := false
## A ladder up a lookout (StoneTowers, Lookouts): no ropes either, and no
## soldier goes up while somebody else is on it (`taken`).
var ladder := false
var taken := false
## Its way up while it stood (its ways go when it breaks).
var last_way := PackedVector3Array()
## Who else is up on one or on its ladder: the lord or a villager -> its foot on
## the map (Lookouts). Beasts on the ground don't get at them.
static var aloft := {}

var _tris: TriangleMesh


func setup(gen: LandGenerator, p_cell: int, shape: PackedVector2Array, p_node: MeshInstance3D) -> void:
	cell = p_cell
	footprint = shape
	node = p_node
	for p in shape:
		pos += p / shape.size()
	for p in shape:
		radius = maxf(radius, p.distance_to(pos))
	radius += 0.9
	_tris = node.mesh.generate_triangle_mesh()
	for top in _tops(gen):
		ways.append(_way(gen, top))


static func length(way: PackedVector3Array) -> float:
	var out := 0.0
	for k in way.size() - 1:
		out += way[k].distance_to(way[k + 1])
	return out


## The point `d` metres along `way`.
static func along(way: PackedVector3Array, d: float) -> Vector3:
	var left := maxf(d, 0.0)
	for k in way.size() - 1:
		var part := way[k].distance_to(way[k + 1])
		if left < part:
			return way[k].lerp(way[k + 1], left / part)
		left -= part
	return way[way.size() - 1]


## Where a ray from `origin` along `dir` (world) meets it: how far off (INF: not).
func ray_distance(origin: Vector3, dir: Vector3) -> float:
	var hit := _tris.intersect_ray(origin - node.position, dir)
	return INF if hit.is_empty() else (hit.position as Vector3).distance_to(origin - node.position)


## Its top at map point p, -INF beside it.
func height(p: Vector2) -> float:
	var hit := _down(p)
	return -INF if hit.is_empty() else (hit.position as Vector3).y + node.position.y


func _down(p: Vector2) -> Dictionary:
	return _tris.intersect_ray(Vector3(p.x - node.position.x, 40.0, p.y - node.position.z), Vector3.DOWN)


## Level places on its top, in full view, the highest first.
func _tops(gen: LandGenerator) -> PackedVector2Array:
	var ground := gen.surface_at(pos)
	var found := [] # [height, place]
	var most := 0.0
	var reach := int(ceil(radius / 0.3))
	for z in range(-reach, reach + 1):
		for x in range(-reach, reach + 1):
			var p := pos + Vector2(x, z) * 0.3
			var h := height(p) - ground
			if h > 0.0:
				most = maxf(most, h)
				found.append([h, p])
	var good := []
	for f: Array in found:
		if f[0] < most * LOWEST:
			continue
		var p: Vector2 = f[1]
		var level := true
		for k in 4:
			level = level and absf(height(p + Vector2.from_angle(k * PI * 0.5) * 0.3) - ground - f[0]) < 0.32
		if level and ray_distance(Vector3(p.x, ground + f[0] + 0.3, p.y), TO_EYE) == INF:
			good.append([f[0] + p.dot(CLIFFS.TO_CAMERA) * 0.1, p])
	good.sort_custom(func(a: Array, b: Array) -> bool: return a[0] > b[0])
	var out := PackedVector2Array()
	for g: Array in good:
		var free := true
		for q in out:
			free = free and q.distance_to(g[1]) >= ROOM
		if free:
			out.append(g[1])
		if out.size() == MOST:
			break
	return out


## Up to `top`: straight up where it is steep, along where it is level.
func _way(gen: LandGenerator, top: Vector2) -> PackedVector3Array:
	const STEP := 0.12
	var out_at := 0
	for k in 60: # (the last bit of rock toward the viewer)
		if height(top + CLIFFS.TO_CAMERA * STEP * k) > -INF:
			out_at = k
	out_at += 3
	var at := top + CLIFFS.TO_CAMERA * STEP * out_at
	var y := gen.surface_at(at)
	var way := PackedVector3Array([Vector3(at.x, y, at.y)])
	for k in range(out_at - 1, -1, -1):
		var p := top + CLIFFS.TO_CAMERA * STEP * k
		var h := maxf(height(p), y) # (over a crack he strides)
		if h - y > 0.1:
			way.append(Vector3(at.x, h, at.y))
		at = p
		y = h
		way.append(Vector3(at.x, y, at.y))
	way.append(Vector3(top.x, height(top), top.y))
	return way
