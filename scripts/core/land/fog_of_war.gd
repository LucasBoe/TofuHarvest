class_name FogOfWar
extends Node
## Fog of war: the map shows only what our people see.
##
## Two layers on a grid of CELL-unit texels over the playable area:
##   explored - ever seen: the ground stays uncovered (dimmed while out of
##              sight - the map as remembered)
##   visible  - in sight right now: only here are monsters shown (seen())
## Both go to the FogOfWarShade screen pass as one RG8 texture (r explored,
## g visible), uploaded at most every UPLOAD_EVERY s; the pass blends from the
## previous upload to the new one meanwhile, so the edge moves smoothly.
##
## Vision sources (`sources`: the player, villagers out, spearmen, buildings)
## each see a circle of their radius. Only forests block it: tree density
## (trees per square unit, blurred over BLUR texels) above DENSE_LO starts to
## eat up a sight line, at DENSE_HI it is used up after FOREST_SIGHT units -
## one sees into a forest's edge, not through it. Lone trees, bushes and
## swamp snags don't block. A felled tree (tree_removed) thins it again.
## Forest nobody can walk through (`walls`: WalkPaths' blocked forest) is a
## wall to sight as well, however few trees stand in it: one sees WALL_SIGHT
## units into it, not through - what one can't walk to, one can't see. A road
## through it can be walked, so it can be seen along (WAY_SIGHT), but not the
## forest beside it.
##
## Line of sight: a source's circle is walked outward in order of distance,
## each texel from its parent (the texel one step back toward the center), so
## every texel inherits the sight left along its line; a texel is seen while
## sight is left on arriving, and takes its own opacity off what goes on.
## A source is redone only when it moves into another texel (or the forest
## around it changes), within BUDGET_USEC per frame.
##
## Cheats, as Age of Empires' (dev console: marco, polo; each toggles):
##   marco - the whole map explored: shown, dimmed out of sight; monsters
##           still only in sight
##   polo  - no fog at all: everything in sight, monsters everywhere
## Under them what our people really saw is kept on (_seen_ever), so
## switching back shows the map as it was explored.

## Sight radii (world units).
const SIGHT_PLAYER := 22.0
const SIGHT_SPEARMAN := 18.0
const SIGHT_VILLAGER := 15.0
const SIGHT_BUILDING := 12.0
## From a lookout's platform (Buildings "lookout"), over woods one walks through
## too - never into forest nobody can (walls).
const SIGHT_LOOKOUT := 38.0
## With somebody up there (Lookouts; the user, 2026-12-29).
const SIGHT_MANNED := 54.0
## World units per texel of the grid.
const CELL := 1.0
## Tree density (per square unit): below LO nothing blocks, at HI (and over)
## the sight is gone after FOREST_SIGHT units of forest.
const DENSE_LO := 0.06
const DENSE_HI := 0.13
const FOREST_SIGHT := 5.0
## Box blur radius of the tree density (texels).
const BLUR := 3
## Sight into forest nobody walks through (walls): this far, at most.
const WALL_SIGHT := 3.0
## Roads through forest: whoever stands by one (within WAY_NEAR texels) sees
## WAY_SIGHT units along it, bends and all (or as far as he sees at all, if
## that is less), and WAY_SIDE texels to each side of it.
const WAY_SIGHT := 12.0
const WAY_HALF := 0.9 # (of the lane laid in the grid)
const WAY_NEAR := 2
const WAY_SIDE := 2
## Line-of-sight work per frame (a few sources each).
const BUDGET_USEC := 2500
## Texture uploads at most this often (s, real time); the shade blends over it.
const UPLOAD_EVERY := 0.12

## Ground seen for the first time this frame (map space, the box round it):
## what the lord knows of the land grew (Land: his paths learn it).
signal explored_grew(area: Rect2)
## What counts as explored changed all over (switched on or off): what the
## lord knows is to be told anew.
signal explored_reset

## Who sees: Dictionary {key (Object): Vector3(x, z, radius) - or Vector4(x, z,
## radius, 1): from high up, over the trees}, called every frame (set by Main).
var sources: Callable
## Off: everything is shown (dev, --nofow).
var enabled := true:
	set(v):
		if v != enabled:
			enabled = v
			explored_reset.emit()
## The cheats (see above).
var marco := false:
	set(v):
		if v != marco:
			marco = v
			_paint_explored()
			explored_reset.emit()
var polo := false:
	set(v):
		if v != polo:
			polo = v
			explored_reset.emit()

var origin := Vector2.ZERO
var size := Vector2.ONE
var _w := 0
var _h := 0
## Trees standing in each texel, and their blurred density as opacity per
## texel of sight line.
var _trees := PackedFloat32Array()
var _opacity := PackedFloat32Array()
## Where nobody walks for the forest (set by Land before build:
## walls(p: Vector2) -> bool; unset: the trees alone block), and per texel
## whether it is such a wall (1).
var walls: Callable
var _wall := PackedByteArray()
## Per texel: a road runs here (1) - one sees along it (_along_way). The
## roads' lines it was laid from (set_roads).
var _way := PackedByteArray()
var _road_lines: Array[PackedVector2Array] = []
## Texels first seen this frame, and all ever seen: the box round them
## (texel coords; lo.x > hi.x: none).
var _grew_lo := Vector2i(1 << 30, 1 << 30)
var _grew_hi := Vector2i(-1, -1)
var _box_lo := Vector2i(1 << 30, 1 << 30)
var _box_hi := Vector2i(-1, -1)
## How many sources see each texel.
var _count := PackedInt32Array()
## Per texel: ever seen by our people (1) - the texture's explored byte
## too, unless marco shows it all.
var _seen_ever := PackedByteArray()
## The texture's bytes: [explored, visible] per texel.
var _bytes := PackedByteArray()
## Per source key: [texel x, texel z, radius (texels), seen texel indices,
## frame it was done in].
var _cache := {}
## Keys to redo (the forest around them changed).
var _dirty := {}
var _changed := false
var _uploaded_at := -1.0
var _image: Image
## Two textures: the shade shows `prev` blending into `now`.
var tex_prev: ImageTexture
var tex_now: ImageTexture
## The roads through forest (_paint_ways): r, one texel wider than the road.
var tex_way: ImageTexture

## Offsets in a circle, sorted by distance, with each one's parent: per
## radius (texels) [dx, dz, parent] (PackedInt32Arrays).
static var _tables := {}


## New map: everything unexplored again; the forests from the props' trees.
func build(gen: LandGenerator, trees: PackedVector2Array) -> void:
	var lo := Vector2(INF, INF)
	var hi := -lo
	for c in gen.cells:
		if c.playable:
			for p in c.outline:
				lo = lo.min(p)
				hi = hi.max(p)
	if lo.x > hi.x:
		lo = Vector2(-1, -1)
		hi = Vector2(1, 1)
	var margin := SIGHT_PLAYER + 4.0
	lo -= Vector2.ONE * margin
	hi += Vector2.ONE * margin
	_w = ceili((hi.x - lo.x) / CELL)
	_h = ceili((hi.y - lo.y) / CELL)
	origin = lo
	size = Vector2(_w, _h) * CELL
	_count = PackedInt32Array()
	_count.resize(_w * _h)
	_grew_lo = Vector2i(1 << 30, 1 << 30)
	_grew_hi = Vector2i(-1, -1)
	_box_lo = Vector2i(1 << 30, 1 << 30)
	_box_hi = Vector2i(-1, -1)
	_bytes = PackedByteArray()
	_bytes.resize(_w * _h * 2)
	_seen_ever = PackedByteArray()
	_seen_ever.resize(_w * _h)
	_cache.clear()
	_dirty.clear()
	_wall = PackedByteArray()
	_wall.resize(_w * _h)
	_sample_walls(0, 0, _w - 1, _h - 1)
	_lay_ways()
	set_trees(trees)
	if marco:
		for i in _w * _h:
			_bytes[i * 2] = 255
	_image = Image.create_from_data(_w, _h, false, Image.FORMAT_RG8, _bytes)
	tex_prev = ImageTexture.create_from_image(_image)
	tex_now = ImageTexture.create_from_image(_image)
	_uploaded_at = -1.0
	_changed = true


func _ready() -> void:
	var con := get_node_or_null("/root/Console")
	if con == null or not con.has_method("add_command"):
		return
	con.add_command("marco", _cmd_marco,
		"Shows the whole map, as explored (again: hides what nobody saw).", "marco", Callable(), self)
	con.add_command("polo", _cmd_polo,
		"No fog of war: everything in sight, monsters too (again: the fog back).", "polo", Callable(), self)


func _cmd_marco(_args: PackedStringArray) -> String:
	marco = not marco
	return ("Map revealed." if marco else "Map hidden again.") + _off_note()


func _cmd_polo(_args: PackedStringArray) -> String:
	polo = not polo
	return ("Fog of war lifted." if polo else "Fog of war back.") + _off_note()


func _off_note() -> String:
	return "" if enabled else " (The fog is off anyway: --nofow.)"


## Is the shade to be drawn (on, and no polo)?
func shading() -> bool:
	return enabled and not polo


## The texture's explored bytes anew: everything under marco, else what
## was really seen.
func _paint_explored() -> void:
	if _w == 0:
		return
	for i in _w * _h:
		_bytes[i * 2] = 255 if marco or _seen_ever[i] > 0 else 0
	_changed = true


## The standing trees (map positions) - after a new map or the props being
## rebuilt. Every source looks again.
func set_trees(trees: PackedVector2Array) -> void:
	_trees = PackedFloat32Array()
	_trees.resize(_w * _h)
	for p in trees:
		var x := floori((p.x - origin.x) / CELL)
		var z := floori((p.y - origin.y) / CELL)
		if x >= 0 and z >= 0 and x < _w and z < _h:
			_trees[z * _w + x] += 1.0
	_rebuild_opacity()
	for k: Variant in _cache:
		_dirty[k] = true


## A tree is gone (felled, cleared): the forest around it thins.
func tree_removed(pos: Vector2) -> void:
	if _w == 0:
		return
	var x := floori((pos.x - origin.x) / CELL)
	var z := floori((pos.y - origin.y) / CELL)
	if x < 0 or z < 0 or x >= _w or z >= _h or _trees[z * _w + x] <= 0.0:
		return
	_trees[z * _w + x] -= 1.0
	_update_opacity(x - BLUR, z - BLUR, x + BLUR, z + BLUR)
	for k: Variant in _cache:
		var c: Array = _cache[k]
		if Vector2(c[0] - x, c[1] - z).length() <= c[2] + BLUR + 1:
			_dirty[k] = true


## The roads (their center lines, map space) - after every change to them.
func set_roads(lines: Array[PackedVector2Array]) -> void:
	_road_lines = lines
	_lay_ways()
	for k: Variant in _cache:
		_dirty[k] = true


func _lay_ways() -> void:
	_way = PackedByteArray()
	_way.resize(_w * _h)
	for line in _road_lines:
		for k in line.size() - 1:
			var a := line[k]
			var b := line[k + 1]
			var side := (b - a).normalized().orthogonal() * WAY_HALF
			var n := maxi(1, ceili(a.distance_to(b) / (CELL * 0.5)))
			for i in n + 1:
				var q := a.lerp(b, float(i) / n)
				for p: Vector2 in [q - side, q, q + side]:
					var x := floori((p.x - origin.x) / CELL)
					var z := floori((p.y - origin.y) / CELL)
					if x >= 0 and z >= 0 and x < _w and z < _h:
						_way[z * _w + x] = 1
	_paint_ways()


## The mask of the forest roads (tex_way): where crowns open for them.
func _paint_ways() -> void:
	var b := PackedByteArray()
	b.resize(_w * _h)
	for z in range(1, _h - 1):
		for x in range(1, _w - 1):
			var i := z * _w + x
			if _way[i] == 1 and _wall[i] == 1:
				for j: int in [i, i - 1, i + 1, i - _w, i + _w]:
					b[j] = 255
	tex_way = ImageTexture.create_from_image(Image.create_from_data(_w, _h, false, Image.FORMAT_R8, b))


## The forest in `area` (map space) was cut back or opened up (a camp, an
## outpost laid in it): its walls looked at again, sight there anew.
func refresh_walls(area: Rect2) -> void:
	if _w == 0 or not walls.is_valid():
		return
	var lo := ((area.position - origin) / CELL).floor()
	var hi := ((area.end - origin) / CELL).floor()
	var x0 := maxi(int(lo.x), 0)
	var z0 := maxi(int(lo.y), 0)
	var x1 := mini(int(hi.x), _w - 1)
	var z1 := mini(int(hi.y), _h - 1)
	if x0 > x1 or z0 > z1:
		return
	_sample_walls(x0, z0, x1, z1)
	_update_opacity(x0, z0, x1, z1)
	var mid := Vector2((x0 + x1) * 0.5, (z0 + z1) * 0.5)
	var half := Vector2(x1 - x0, z1 - z0).length() * 0.5
	for k: Variant in _cache:
		var c: Array = _cache[k]
		if Vector2(c[0], c[1]).distance_to(mid) <= c[2] + half + 1:
			_dirty[k] = true


## Texels (x0, z0)-(x1, z1) (inclusive): walls or not (walls()).
func _sample_walls(x0: int, z0: int, x1: int, z1: int) -> void:
	if not walls.is_valid():
		return
	for z in range(z0, z1 + 1):
		for x in range(x0, x1 + 1):
			var p := origin + (Vector2(x, z) + Vector2(0.5, 0.5)) * CELL
			_wall[z * _w + x] = 1 if bool(walls.call(p)) else 0


## A texel's opacity: its trees' (a BLUR box `trees_in_box` round it), or a
## wall's if it is one.
func _opacity_at(i: int, trees_in_box: float) -> float:
	var o := _opacity_of(trees_in_box)
	if not _wall.is_empty() and _wall[i] == 1:
		o = maxf(o, CELL / WALL_SIGHT)
	return o


## Is `p` (map position) in sight right now? (Off: always.)
func seen(p: Vector2) -> bool:
	if not enabled or polo or _w == 0:
		return true
	var x := floori((p.x - origin.x) / CELL)
	var z := floori((p.y - origin.y) / CELL)
	return x >= 0 and z >= 0 and x < _w and z < _h and _count[z * _w + x] > 0


## The box round all ground ever seen (map space; off, marco, polo: all of
## it).
func explored_box() -> Rect2:
	if not enabled or marco or polo or _w == 0:
		return Rect2(origin, size).grow(1.0)
	if _box_lo.x > _box_hi.x:
		return Rect2()
	return Rect2(origin + Vector2(_box_lo) * CELL, Vector2(_box_hi - _box_lo + Vector2i.ONE) * CELL)


## Has `p` ever been seen? (Off, marco, polo: always.)
func explored(p: Vector2) -> bool:
	if not enabled or marco or polo or _w == 0:
		return true
	var x := floori((p.x - origin.x) / CELL)
	var z := floori((p.y - origin.y) / CELL)
	return x >= 0 and z >= 0 and x < _w and z < _h and _seen_ever[z * _w + x] > 0


## The land within `r` m of `at` (map space) becomes known without anyone
## having been there (told of: the outlaws' camp): as land seen before, dim,
## its edge ragged.
func learn(at: Vector2, r: float) -> void:
	if _w == 0:
		return
	var c := (at - origin) / CELL
	var n := ceili(r / CELL)
	var lo := Vector2i(maxi(floori(c.x) - n, 0), maxi(floori(c.y) - n, 0))
	var hi := Vector2i(mini(floori(c.x) + n, _w - 1), mini(floori(c.y) + n, _h - 1))
	for z in range(lo.y, hi.y + 1):
		for x in range(lo.x, hi.x + 1):
			var off := Vector2(x + 0.5, z + 0.5) - c
			var a := off.angle()
			var ragged := 0.88 + 0.07 * sin(a * 3.0 + at.x) + 0.05 * sin(a * 7.0 + at.y)
			var i := z * _w + x
			if off.length() * CELL > r * ragged or _seen_ever[i] > 0:
				continue
			_seen_ever[i] = 1
			_bytes[i * 2] = 255
			_grew_lo = _grew_lo.min(Vector2i(x, z))
			_grew_hi = _grew_hi.max(Vector2i(x, z))
			_changed = true


## 0..1: how far the shade is from the previous upload to the latest one.
func blend() -> float:
	if _uploaded_at < 0.0:
		return 1.0
	return clampf((_now() - _uploaded_at) / UPLOAD_EVERY, 0.0, 1.0)


func _process(_delta: float) -> void:
	if _w == 0 or not enabled or not sources.is_valid():
		return
	var src: Dictionary = sources.call()
	# Gone sources (a villager went in, a spearman died) stop seeing.
	for k: Variant in _cache.keys():
		if not src.has(k):
			_apply(_cache[k][3], false)
			_cache.erase(k)
			_dirty.erase(k)
	# Redo those that moved to another texel (or whose forest changed) -
	# everyone at once the first time, else the longest waiting first,
	# within the frame's budget.
	var stale: Array = []
	for k: Variant in src:
		var high := src[k] is Vector4
		var v := Vector3(src[k].x, src[k].y, src[k].z)
		var x := floori((v.x - origin.x) / CELL)
		var z := floori((v.y - origin.y) / CELL)
		var r := maxi(1, roundi(v.z / CELL))
		var c: Array = _cache.get(k, [])
		if c.is_empty():
			stale.append([k, x, z, r, -1, high])
		elif c[0] != x or c[1] != z or c[2] != r or _dirty.has(k):
			stale.append([k, x, z, r, c[4], high])
	var first := _uploaded_at < 0.0
	if not first and stale.size() > 1:
		stale.sort_custom(func(a: Array, b: Array) -> bool: return a[4] < b[4])
	var t0 := Time.get_ticks_usec()
	for s: Array in stale:
		if not first and Time.get_ticks_usec() - t0 > BUDGET_USEC:
			break
		var k: Variant = s[0]
		var list := _sight(s[1], s[2], s[3], s[5])
		_apply(list, true)
		if _cache.has(k):
			_apply(_cache[k][3], false)
		_cache[k] = [s[1], s[2], s[3], list, Engine.get_process_frames()]
		_dirty.erase(k)
	if _grew_lo.x <= _grew_hi.x:
		var area := Rect2(origin + Vector2(_grew_lo) * CELL, Vector2(_grew_hi - _grew_lo + Vector2i.ONE) * CELL)
		_box_lo = _box_lo.min(_grew_lo)
		_box_hi = _box_hi.max(_grew_hi)
		_grew_lo = Vector2i(1 << 30, 1 << 30)
		_grew_hi = Vector2i(-1, -1)
		explored_grew.emit(area)
	if _changed and blend() >= 1.0:
		_upload()


func _upload() -> void:
	_changed = false
	_image.set_data(_w, _h, false, Image.FORMAT_RG8, _bytes)
	var t := tex_prev
	tex_prev = tex_now
	tex_now = t
	tex_now.update(_image)
	_uploaded_at = _now()


static func _now() -> float:
	return Time.get_ticks_msec() / 1000.0


## Adds (or takes away) one source's view of the texels in `list`.
func _apply(list: PackedInt32Array, add: bool) -> void:
	_changed = true
	if add:
		for i in list:
			if _count[i] == 0:
				if _seen_ever[i] == 0:
					_seen_ever[i] = 1
					var t := Vector2i(i % _w, i / _w)
					_grew_lo = _grew_lo.min(t)
					_grew_hi = _grew_hi.max(t)
				_bytes[i * 2] = 255
				_bytes[i * 2 + 1] = 255
			_count[i] += 1
	else:
		for i in list:
			_count[i] -= 1
			if _count[i] == 0:
				_bytes[i * 2 + 1] = 0


## Texels seen from texel (cx, cz) within `r` texels (`high`: over the trees,
## only the forest nobody walks through stops it).
func _sight(cx: int, cz: int, r: int, high := false) -> PackedInt32Array:
	var t: Array = _table(r)
	var dx: PackedInt32Array = t[0]
	var dz: PackedInt32Array = t[1]
	var par: PackedInt32Array = t[2]
	var n := dx.size()
	# Sight left going on from each offset.
	var sight := PackedFloat32Array()
	sight.resize(n)
	var out := PackedInt32Array()
	out.resize(n)
	var k := 0
	if cx >= 0 and cz >= 0 and cx < _w and cz < _h:
		out[0] = cz * _w + cx
		k = 1
		sight[0] = 1.0 # (one's own spot never blocks)
	for i in range(1, n):
		var s := sight[par[i]]
		if s <= 0.0:
			continue
		var x := cx + dx[i]
		var z := cz + dz[i]
		if x < 0 or z < 0 or x >= _w or z >= _h:
			continue
		var idx := z * _w + x
		out[k] = idx
		k += 1
		if not high:
			sight[i] = s - _opacity[idx]
		else:
			sight[i] = s - (CELL / WALL_SIGHT if _wall[idx] == 1 else 0.0)
	out.resize(k)
	_along_way(out, cx, cz, r)
	return out


## Adds to `out` (texels in sight from (cx, cz)) what one sees along the road
## one stands by: its texels up to WAY_SIGHT along it, and WAY_SIDE to each
## side.
func _along_way(out: PackedInt32Array, cx: int, cz: int, r: int) -> void:
	if _way.is_empty():
		return
	var reach := minf(r, WAY_SIGHT / CELL)
	# Per texel: 1 in `out`, 2 on the road's list already.
	var mark := PackedByteArray()
	var line := PackedInt32Array()
	var far := PackedFloat32Array()
	for z in range(maxi(cz - WAY_NEAR, 0), mini(cz + WAY_NEAR, _h - 1) + 1):
		for x in range(maxi(cx - WAY_NEAR, 0), mini(cx + WAY_NEAR, _w - 1) + 1):
			if _way[z * _w + x] == 1:
				line.append(z * _w + x)
				far.append(Vector2(x - cx, z - cz).length())
	if line.is_empty():
		return
	mark.resize(_w * _h)
	for i in out:
		mark[i] = 1
	for i in line:
		mark[i] |= 2
	var k := 0
	while k < line.size():
		var x := line[k] % _w
		var z := line[k] / _w
		var d := far[k]
		k += 1
		for sz in range(maxi(z - WAY_SIDE, 0), mini(z + WAY_SIDE, _h - 1) + 1):
			for sx in range(maxi(x - WAY_SIDE, 0), mini(x + WAY_SIDE, _w - 1) + 1):
				var j := sz * _w + sx
				var m := mark[j]
				if m & 1 == 0:
					out.append(j)
					m |= 1
				if m & 2 == 0 and _way[j] == 1 and absi(sx - x) <= 1 and absi(sz - z) <= 1:
					var on := d + (1.414 if sx != x and sz != z else 1.0)
					if on <= reach:
						line.append(j)
						far.append(on)
						m |= 2
				mark[j] = m


## Opacity of one texel of sight line from the trees in a BLUR box around it.
static func _opacity_of(trees_in_box: float) -> float:
	var d := trees_in_box / (float((BLUR * 2 + 1) * (BLUR * 2 + 1)) * CELL * CELL)
	return clampf((d - DENSE_LO) / (DENSE_HI - DENSE_LO), 0.0, 1.0) * CELL / FOREST_SIGHT


## Every texel's opacity (box sums as two running-sum passes).
func _rebuild_opacity() -> void:
	var rows := PackedFloat32Array()
	rows.resize(_w * _h)
	for z in _h:
		var o := z * _w
		var sum := 0.0
		for x in mini(BLUR, _w):
			sum += _trees[o + x]
		for x in _w:
			if x + BLUR < _w:
				sum += _trees[o + x + BLUR]
			if x - BLUR - 1 >= 0:
				sum -= _trees[o + x - BLUR - 1]
			rows[o + x] = sum
	_opacity = PackedFloat32Array()
	_opacity.resize(_w * _h)
	for x in _w:
		var sum := 0.0
		for z in mini(BLUR, _h):
			sum += rows[z * _w + x]
		for z in _h:
			if z + BLUR < _h:
				sum += rows[(z + BLUR) * _w + x]
			if z - BLUR - 1 >= 0:
				sum -= rows[(z - BLUR - 1) * _w + x]
			_opacity[z * _w + x] = _opacity_at(z * _w + x, sum)


## Opacity of the texels in the box (x0, z0)-(x1, z1), anew.
func _update_opacity(x0: int, z0: int, x1: int, z1: int) -> void:
	for z in range(maxi(z0, 0), mini(z1, _h - 1) + 1):
		for x in range(maxi(x0, 0), mini(x1, _w - 1) + 1):
			var sum := 0.0
			for bz in range(maxi(z - BLUR, 0), mini(z + BLUR, _h - 1) + 1):
				for bx in range(maxi(x - BLUR, 0), mini(x + BLUR, _w - 1) + 1):
					sum += _trees[bz * _w + bx]
			_opacity[z * _w + x] = _opacity_at(z * _w + x, sum)


## The circle of radius `r` (texels): offsets sorted by distance, each with
## the index of its parent (one step back toward the center).
static func _table(r: int) -> Array:
	if _tables.has(r):
		return _tables[r]
	var offs: Array[Vector2i] = []
	var lim := (r + 0.5) * (r + 0.5)
	for z in range(-r, r + 1):
		for x in range(-r, r + 1):
			if x * x + z * z <= lim:
				offs.append(Vector2i(x, z))
	offs.sort_custom(func(a: Vector2i, b: Vector2i) -> bool:
		return a.length_squared() < b.length_squared())
	var index := {}
	for i in offs.size():
		index[offs[i]] = i
	var dx := PackedInt32Array()
	var dz := PackedInt32Array()
	var par := PackedInt32Array()
	for o in offs:
		dx.append(o.x)
		dz.append(o.y)
		var d := Vector2(o).length()
		if d <= 1.0:
			par.append(0)
		else:
			var p := Vector2(o) * ((d - 1.0) / d)
			par.append(index[Vector2i(roundi(p.x), roundi(p.y))])
	_tables[r] = [dx, dz, par]
	return _tables[r]
