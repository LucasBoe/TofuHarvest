@tool
class_name FireHeat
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
##
## A settlement's fire long out of fuel (Hearth.shrunk) heats its own cell
## alone (dim): the cells round it go dark one by one, and light up again so.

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
## Cells lit by a small fire of their own while it burns (ForwardFires: a
## campfire out in the wild lights its own cell, no more): cell id -> true.
## set_lone turns one on and off.
var lone: Dictionary = {}
## The levels the settlements' fires give alone (build, add_source).
var _base: Dictionary = {}
## What each settlement's fire heats when it burns: its cell -> {cell id ->
## level}; those shrunk to their own cell (dim).
var _given: Dictionary = {}
var _dimmed: Dictionary = {}
## Cells whose heat is to be settled anew, one every DIM_STEP s (dim).
var _todo: Array[int] = []
var _todo_in := 0.0
var _gen: LandGenerator
const DIM_STEP := 0.5
## The field before the blur, and as the texture holds it (set_lone
## patches both round one cell); the blur's radius in texels.
var _raw := PackedFloat32Array()
var _bytes := PackedByteArray()
var _rad := 1

var field_texture: ImageTexture
var field_origin := Vector2.ZERO
var field_size := 1.0


func build(gen: LandGenerator, source_cell: int) -> void:
	levels.clear()
	_base.clear()
	lone.clear()
	_given.clear()
	_dimmed.clear()
	_todo.clear()
	for c in gen.cells:
		c.heat = Level.COLD
	if source_cell >= 0:
		_spread(gen, source_cell)
	_bake_field(gen)


## A small fire's own cell lit (`on`) or dark again (ForwardFires): its
## level is the fire's while it burns, else what the settlements' fires give
## it. Only the field round that cell is worked out again.
func set_lone(gen: LandGenerator, cell_id: int, on: bool) -> void:
	if cell_id < 0 or on == lone.has(cell_id):
		return
	if on:
		lone[cell_id] = true
	else:
		lone.erase(cell_id)
	var was := levels.has(cell_id)
	var lvl: int = Level.SOURCE if on else int(_base.get(cell_id, Level.COLD))
	if lvl == Level.COLD:
		levels.erase(cell_id)
	else:
		levels[cell_id] = lvl
	gen.cells[cell_id].heat = lvl
	if was != levels.has(cell_id):
		_patch(gen, cell_id)


## The fire on cell `source` shrinks to its own cell (`on`), or lights all it
## did again: the cells farthest out go dark first, the nearest light up first.
func dim(gen: LandGenerator, source: int, on: bool) -> void:
	if on == _dimmed.has(source) or not _given.has(source):
		return
	if on:
		_dimmed[source] = true
	else:
		_dimmed.erase(source)
	_gen = gen
	var given: Dictionary = _given[source]
	var ids: Array = given.keys()
	ids.erase(source)
	ids.sort_custom(func(a: int, b: int) -> bool:
		return given[a] < given[b] if on else given[a] > given[b])
	for id: int in ids:
		_todo.erase(id)
		_todo.append(id)


## Cell `id`'s heat as the settlements' fires give it now (dim), or a small
## fire of its own.
func _settle_cell(id: int) -> void:
	var lvl: int = Level.COLD
	for source: int in _given:
		if id == source or not _dimmed.has(source):
			lvl = maxi(lvl, int(_given[source].get(id, Level.COLD)))
	if lvl == Level.COLD:
		_base.erase(id)
	else:
		_base[id] = lvl
	if lone.has(id):
		lvl = Level.SOURCE
	var was := levels.has(id)
	if lvl == Level.COLD:
		levels.erase(id)
	else:
		levels[id] = lvl
	_gen.cells[id].heat = lvl
	if was != levels.has(id):
		_patch(_gen, id)


## One more fire (a settlement that joined) heats the cells round it.
func add_source(gen: LandGenerator, source_cell: int) -> void:
	if source_cell >= 0:
		_spread(gen, source_cell)
		_bake_field(gen)


func _spread(gen: LandGenerator, source_cell: int) -> void:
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
	var given := {}
	_given[source_cell] = given
	for id: int in dist:
		var lvl: int = Level.SOURCE if dist[id] == 0 else Level.HOT - (dist[id] - 1)
		given[id] = lvl
		if lvl > int(_base.get(id, Level.COLD)):
			_base[id] = lvl
		if lvl > int(levels.get(id, Level.COLD)):
			levels[id] = lvl
			gen.cells[id].heat = lvl


## Heat value of each texel's cell, then a light blur so borders are soft but
## still follow the cells.
func _bake_field(gen: LandGenerator) -> void:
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
	_raw = v.duplicate()
	_rad = rad
	for _pass in 2:
		v = _blur(v, n, rad, true)
		v = _blur(v, n, rad, false)
	var bytes := PackedByteArray()
	bytes.resize(n * n)
	for i in n * n:
		bytes[i] = clampi(int(v[i] * 255.0), 0, 255)
	_bytes = bytes
	field_texture = ImageTexture.create_from_image(Image.create_from_data(n, n, false, Image.FORMAT_R8, bytes))


## The field round cell `id` worked out again (lit or not, as `levels` has
## it): its texels, then the blur over them and as far as it reaches (two
## passes, 2 * _rad texels each way) - read from a margin as wide again, so
## the patch comes out as the whole field's blur would.
func _patch(gen: LandGenerator, id: int) -> void:
	var n := FIELD_RES
	if _raw.size() != n * n or _bytes.size() != n * n or field_texture == null:
		_bake_field(gen)
		return
	var texel := field_size / n
	var lo := Vector2(INF, INF)
	var hi := -lo
	for p in gen.cells[id].outline:
		lo = lo.min(p)
		hi = hi.max(p)
	var x0 := clampi(floori((lo.x - field_origin.x) / texel) - 1, 0, n - 1)
	var x1 := clampi(ceili((hi.x - field_origin.x) / texel) + 1, 0, n - 1)
	var z0 := clampi(floori((lo.y - field_origin.y) / texel) - 1, 0, n - 1)
	var z1 := clampi(ceili((hi.y - field_origin.y) / texel) + 1, 0, n - 1)
	var on := 1.0 if levels.has(id) else 0.0
	for zi in range(z0, z1 + 1):
		for xi in range(x0, x1 + 1):
			if gen.cell_at(field_origin + Vector2(xi + 0.5, zi + 0.5) * texel) == id:
				_raw[zi * n + xi] = on
	var all := Rect2i(0, 0, n, n)
	var reach := 2 * _rad
	var out := Rect2i(x0, z0, x1 - x0 + 1, z1 - z0 + 1).grow(reach).intersection(all)
	var inp := out.grow(reach).intersection(all)
	var w := inp.size.x
	var h := inp.size.y
	var v := PackedFloat32Array()
	v.resize(w * h)
	for zi in h:
		for xi in w:
			v[zi * w + xi] = _raw[(inp.position.y + zi) * n + inp.position.x + xi]
	for _pass in 2:
		v = _blur_rect(v, w, h, _rad, true)
		v = _blur_rect(v, w, h, _rad, false)
	for zi in range(out.position.y, out.end.y):
		for xi in range(out.position.x, out.end.x):
			_bytes[zi * n + xi] = clampi(int(v[(zi - inp.position.y) * w + xi - inp.position.x] * 255.0), 0, 255)
	field_texture.update(Image.create_from_data(n, n, false, Image.FORMAT_R8, _bytes))


## _blur on a w x h piece (rows of w; `horizontal`: along them).
static func _blur_rect(v: PackedFloat32Array, w: int, h: int, rad: int, horizontal: bool) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	out.resize(w * h)
	var k := 1.0 / (rad * 2 + 1)
	var lines := h if horizontal else w
	var along := w if horizontal else h
	for a in lines:
		var sum := 0.0
		for j in range(-rad, rad + 1):
			var b := clampi(j, 0, along - 1)
			sum += v[a * w + b] if horizontal else v[b * w + a]
		for b in along:
			var idx := a * w + b if horizontal else b * w + a
			out[idx] = sum * k
			var add := clampi(b + rad + 1, 0, along - 1)
			var sub := clampi(b - rad, 0, along - 1)
			if horizontal:
				sum += v[a * w + add] - v[a * w + sub]
			else:
				sum += v[add * w + a] - v[sub * w + a]
	return out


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
	if not _todo.is_empty():
		_todo_in -= delta
		if _todo_in <= 0.0:
			_todo_in = DIM_STEP
			_settle_cell(_todo.pop_front())
	emphasis_strength = lerpf(emphasis_strength, 1.0 if emphasis else 0.0, 1.0 - exp(-8.0 * delta))
