@tool
class_name WorldHeat
extends Node3D
## Heat around the central fire - the core gameplay radius.
##
## Heat spreads over the cell graph: the fire cell is the source and each ring
## of neighbors is one step cooler (hot -> warm -> mild -> cold), so zones line
## up exactly with the grid you build on.
##
## It shows only as light and dark: a heat field texture (1 in heated cells,
## 0 outside, lightly blurred so the dithered edge rounds off) is read by the
## HeatShade screen pass, which darkens everything outside the heat. `emphasis`
## (H, or hovering the fire) deepens the contrast.

enum Level { COLD, MILD, WARM, HOT, SOURCE }
const LEVEL_NAMES := {
	Level.COLD: "Cold", Level.MILD: "Mild", Level.WARM: "Warm", Level.HOT: "Hot", Level.SOURCE: "Fire",
}
const FIELD_RES := 384

var emphasis := false
## 0 = day, 1 = night (set by the day/night cycle).
var night := 0.0
## 0..1, eases toward `emphasis`.
var emphasis_strength := 0.0

## Heat level per cell id (only heated cells are listed).
var levels: Dictionary = {}

var field_texture: ImageTexture
var field_origin := Vector2.ZERO
var field_size := 1.0


func build(gen: WorldGenerator, source_cell: int) -> void:
	levels.clear()
	for c in gen.cells:
		c.heat = Level.COLD
	if source_cell >= 0:
		_spread(gen, source_cell)
	_bake_field(gen)


func _spread(gen: WorldGenerator, source_cell: int) -> void:
	var rings := gen.settings.heat_rings
	var dist := {source_cell: 0}
	var frontier: Array[int] = [source_cell]
	while not frontier.is_empty():
		var cur: int = frontier.pop_front()
		if dist[cur] >= rings:
			continue
		for nb in gen.cells[cur].neighbors:
			if not dist.has(nb) and gen.cells[nb].playable:
				dist[nb] = dist[cur] + 1
				frontier.append(nb)
	for id: int in dist:
		var lvl: int = Level.SOURCE if dist[id] == 0 else Level.HOT - (dist[id] - 1)
		if lvl > Level.COLD:
			levels[id] = lvl
			gen.cells[id].heat = lvl


## Heat value of each texel's cell, then a light blur so borders are soft but
## still follow the cells.
func _bake_field(gen: WorldGenerator) -> void:
	var r := gen.terrain_radius()
	field_origin = Vector2(-r, -r)
	field_size = r * 2.0
	var n := FIELD_RES
	var texel := field_size / n
	var v := PackedFloat32Array()
	v.resize(n * n)
	if not levels.is_empty():
		# Only texels near heated cells can be warm.
		var lo := Vector2(INF, INF)
		var hi := -lo
		for id: int in levels:
			for p in gen.cells[id].outline:
				lo = lo.min(p)
				hi = hi.max(p)
		var x0 := clampi(floori((lo.x - field_origin.x) / texel) - 1, 0, n - 1)
		var x1 := clampi(ceili((hi.x - field_origin.x) / texel) + 1, 0, n - 1)
		var z0 := clampi(floori((lo.y - field_origin.y) / texel) - 1, 0, n - 1)
		var z1 := clampi(ceili((hi.y - field_origin.y) / texel) + 1, 0, n - 1)
		for zi in range(z0, z1 + 1):
			for xi in range(x0, x1 + 1):
				var id := gen.cell_at(field_origin + Vector2(xi + 0.5, zi + 0.5) * texel)
				if levels.has(id):
					v[zi * n + xi] = 1.0
	# Light blur: the shader thresholds it, which rounds the cell corners.
	var rad := maxi(1, int(round(3.2 / texel)))
	for _pass in 2:
		v = _blur(v, n, rad, true)
		v = _blur(v, n, rad, false)
	var bytes := PackedByteArray()
	bytes.resize(n * n)
	for i in n * n:
		bytes[i] = clampi(int(v[i] * 255.0), 0, 255)
	field_texture = ImageTexture.create_from_image(Image.create_from_data(n, n, false, Image.FORMAT_R8, bytes))


static func _blur(v: PackedFloat32Array, n: int, rad: int, horizontal: bool) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	out.resize(n * n)
	var w := 1.0 / (rad * 2 + 1)
	for a in n:
		var sum := 0.0
		for k in range(-rad, rad + 1):
			var b := clampi(k, 0, n - 1)
			sum += v[a * n + b] if horizontal else v[b * n + a]
		for b in n:
			var idx := a * n + b if horizontal else b * n + a
			out[idx] = sum * w
			var add := clampi(b + rad + 1, 0, n - 1)
			var sub := clampi(b - rad, 0, n - 1)
			if horizontal:
				sum += v[a * n + add] - v[a * n + sub]
			else:
				sum += v[add * n + a] - v[sub * n + a]
	return out


static func level_name(level: int) -> String:
	return LEVEL_NAMES.get(level, "Cold")


func _process(delta: float) -> void:
	emphasis_strength = lerpf(emphasis_strength, 1.0 if emphasis else 0.0, 1.0 - exp(-8.0 * delta))
