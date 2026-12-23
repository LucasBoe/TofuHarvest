extends Node
## Trails in the snow: whoever walks presses prints into it. One walker
## leaves a fine line of footprints; walked again and again the snow is
## trodden down, gets dirty, and at last the earth shows. Fresh snow fills it
## all in again, a thaw takes it.
##
## A raster at the world's own texel size (PIXEL), in tiles, each a layer of
## one texture array: only the tiles somebody walked on are sent to the
## graphics card. Two bytes per texel: r = prints (deep, crisp), g = how
## trodden (soft, adds up). Drawn by terrain_color.gdshaderinc, and
## grass.gdshader lays the tufts down; no nodes, no draw calls.
##
## WornGround tells who of ours walked where (walked()); outlaws and beasts
## are looked up here. Fliers and the Mireworm (never out of its mud) leave
## none.
##
## Whoever drives the season sets `snow` (as season.y) and `falling`.

const PIXEL := 0.09
const TILE := 128
const BLOCK := 32
## Days (of 240 game seconds) heavy snowfall takes to fill a deep print, and
## the wind without any.
const FILL_DAYS := 0.35
const DRIFT_DAYS := 8.0
const DAY := 240.0
const LOOK := 0.15
const JUMP := 3.0
const UPLOAD := 0.12
enum Kind { FOOT, HORSE, CART, PAW, DRAG }
## Per kind: metres between prints, how far they stand off the middle, half
## length and half width of one, depth (0..255), how much one step treads the
## snow down (0..1) and how far round (m).
const GAIT := {
	Kind.FOOT: [0.42, 0.085, 0.135, 0.065, 225, 0.085, 0.30],
	Kind.HORSE: [0.36, 0.13, 0.10, 0.09, 235, 0.050, 0.36],
	Kind.CART: [0.09, 0.40, 0.06, 0.05, 185, 0.020, 0.50],
	Kind.PAW: [0.46, 0.20, 0.15, 0.13, 245, 0.050, 0.42],
	Kind.DRAG: [0.09, 0.0, 0.10, 0.19, 175, 0.012, 0.36],
}

## How much snow lies (0..1, season.y): none, no tracks.
var snow := 0.0:
	set(v):
		if v > 0.02 and snow <= 0.02:
			_old = 1.0
		elif v <= 0.02 and snow > 0.02:
			_clear()
		snow = v
		_show()
## How hard it snows (0..1): fills the tracks in.
var falling := 0.0
## Off: nothing is pressed or drawn (dev: comparing).
var on := true:
	set(v):
		on = v
		_show()

## One tile's texels (written in here only: in place, never copied).
class Tile:
	var bytes := PackedByteArray()

	func _init() -> void:
		bytes.resize(TILE * TILE * 2)

	## At least v deep.
	func press(i: int, v: int) -> bool:
		if bytes[i] >= v:
			return false
		bytes[i] = v
		return true

	## Trodden a share k of the way to bare.
	func tread(i: int, k: float) -> bool:
		var had := bytes[i]
		if had == 255:
			return false
		bytes[i] = had + ceili((255 - had) * k)
		return true

	## `off` comes off the block at x0, z0; whether anything is left.
	func fill(x0: int, z0: int, off: int) -> bool:
		var left := false
		for z in range(z0, z0 + BLOCK):
			var row := (z * TILE + x0) * 2
			for i in range(row, row + BLOCK * 2):
				var v := bytes[i]
				if v > off:
					bytes[i] = v - off
					left = true
				elif v > 0:
					bytes[i] = 0
		return left


var map: Land
var texture: Texture2DArray
var _mats: Array[ShaderMaterial] = []
## The raster's first texel (in world texels) and its tiles a side.
var _first := Vector2i.ZERO
var _side := 0
var _tiles := {} # index -> Tile
var _dirty := {}
## Trodden blocks (Vector2i -> fill not yet taken off), and who is next.
var _blocks := {}
var _order: Array[Vector2i] = []
var _next := 0
var _filled := 0.0
## How far the ways worn before the snow still show through it (1 .. 0).
var _old := 1.0
var _look_t := 0.0
var _up_t := 0.0
## Walker -> [last place, metres to the next print, side, way it goes].
var _gait := {}


func setup(p_map: Land, area: Rect2, mats: Array[ShaderMaterial]) -> void:
	map = p_map
	_mats = mats
	_first = Vector2i((area.position / PIXEL).floor())
	_side = ceili(maxf(area.size.x, area.size.y) / PIXEL / TILE)
	texture = null # (made when the first snow is walked on)
	_clear()


func _clear() -> void:
	for t: int in _tiles:
		(_tiles[t] as Tile).bytes.fill(0)
		_dirty[t] = true
	_blocks.clear()
	_order.clear()
	_gait.clear()
	_filled = 0.0


func _show() -> void:
	var shown := on and snow > 0.02 and texture != null
	for m in _mats:
		m.set_shader_parameter("tracks_side", _side if shown else 0)
		if shown:
			m.set_shader_parameter("tracks", texture)
			m.set_shader_parameter("tracks_first", _first)
			m.set_shader_parameter("tracks_old", _old)


func _process(delta: float) -> void:
	if map == null or _side == 0:
		return
	_up_t -= delta / maxf(Engine.time_scale, 0.01)
	if _up_t <= 0.0 and texture != null and not _dirty.is_empty():
		_up_t = UPLOAD
		for t: int in _dirty:
			texture.update_layer(Image.create_from_data(TILE, TILE, false, Image.FORMAT_RG8, (_tiles[t] as Tile).bytes), t)
		_dirty.clear()
	if not on or snow <= 0.02:
		return
	if texture == null:
		var blank := Image.create_empty(TILE, TILE, false, Image.FORMAT_RG8)
		var all: Array[Image] = []
		all.resize(_side * _side)
		all.fill(blank)
		texture = Texture2DArray.new()
		texture.create_from_images(all)
		_show()
	_look_t += delta
	if _look_t >= LOOK:
		_look_t = 0.0
		_others()
	var fill := delta / DAY * (falling / FILL_DAYS + 1.0 / DRIFT_DAYS)
	_filled += fill * 255.0
	if _old > 0.0 and falling > 0.0:
		_old = maxf(_old - delta / DAY * falling / FILL_DAYS, 0.0)
		for m in _mats:
			m.set_shader_parameter("tracks_old", _old)
	_fill_in()


# --- who walks -------------------------------------------------------------

func _others() -> void:
	if map.beasts()._outlaws:
		for o: Object in map.beasts()._outlaws._all:
			walked(o, o.pos, Kind.FOOT)
	for n: Node in map.beasts()._kinds:
		if n.name == &"Badgehorns":
			for b: Object in n._all:
				walked(b, b.pos, Kind.PAW)
		elif n.name == &"Miregrubs":
			for g: Object in n._grubs:
				if n._above(g) > 0.5: # (not while it digs)
					walked(g, g.pos, Kind.DRAG)
	# (Forget who is gone, now and then: the others just start a new line.)
	if _gait.size() > 400:
		_gait.clear()


## `who` is at p now: prints on the way since the last call.
func walked(who: Object, p: Vector2, kind: int) -> void:
	if snow <= 0.02 or not on:
		return
	var g: Array = _gait.get_or_add(who, [p, 0.0, 1.0, Vector2.ZERO])
	var from: Vector2 = g[0]
	var d := from.distance_to(p)
	if d < 0.02:
		return
	g[0] = p
	if d > JUMP * maxf(Engine.time_scale / 4.0, 1.0):
		return
	var way := (p - from) / d
	# (The way it goes, evened out: no zigzag from step to step.)
	var dir := ((g[3] as Vector2) * 0.5 + way).normalized() if g[3] != Vector2.ZERO else way
	if dir == Vector2.ZERO:
		dir = way
	g[3] = dir
	var gait: Array = GAIT[kind]
	var s: float = g[1]
	while s <= d:
		_print(from + way * s, dir, g, kind, gait)
		s += gait[0] * (1.0 if kind == Kind.CART or kind == Kind.DRAG else randf_range(0.88, 1.12))
	g[1] = s - d


func _print(p: Vector2, dir: Vector2, g: Array, kind: int, gait: Array) -> void:
	var out := Vector2(-dir.y, dir.x) * float(gait[1])
	g[2] = -float(g[2])
	if kind == Kind.CART:
		_stamp(p + out, dir, gait)
		_stamp(p - out, dir, gait)
		# The ox between the wheels.
		g.resize(5)
		g[4] = (g[4] if g[4] != null else 0) + 1
		if g[4] % 4 == 0:
			_stamp(p + out * 0.3 * (1.0 if g[4] % 8 == 0 else -1.0), dir, GAIT[Kind.HORSE])
	else:
		_stamp(p + out * float(g[2]) * randf_range(0.8, 1.2), dir, gait)
	_tread(p, gait[5], gait[6])


func _stamp(p: Vector2, dir: Vector2, gait: Array) -> void:
	var half: float = gait[2]
	var wide: float = gait[3]
	var c := Vector2i((p / PIXEL).floor())
	var n := ceili(maxf(half, wide) / PIXEL)
	for z in range(c.y - n, c.y + n + 1):
		for x in range(c.x - n, c.x + n + 1):
			var q := (Vector2(x, z) + Vector2(0.5, 0.5)) * PIXEL - p
			var a := q.dot(dir) / half
			var b := (q.x * dir.y - q.y * dir.x) / wide
			if a * a + b * b <= 1.0 or (x == c.x and z == c.y):
				_raise(x, z, 0, gait[4])


func _tread(p: Vector2, k: float, reach: float) -> void:
	var c := Vector2i((p / PIXEL).floor())
	var n := ceili(reach / PIXEL)
	for z in range(c.y - n, c.y + n + 1):
		for x in range(c.x - n, c.x + n + 1):
			var d := ((Vector2(x, z) + Vector2(0.5, 0.5)) * PIXEL - p).length() / reach
			if d < 1.0:
				_raise(x, z, 1, k * (1.0 - d * d))


## Texel (world texels) x, z: channel 0 at least v deep; channel 1 trodden
## a share v of the way to bare.
func _raise(x: int, z: int, channel: int, v: float) -> void:
	x -= _first.x
	z -= _first.y
	if x < 0 or z < 0 or x >= _side * TILE or z >= _side * TILE:
		return
	var t := (z / TILE) * _side + x / TILE
	var tile: Tile = _tiles.get(t)
	if tile == null:
		tile = Tile.new()
		_tiles[t] = tile
	var i := ((z % TILE) * TILE + x % TILE) * 2 + channel
	if tile.press(i, int(v)) if channel == 0 else tile.tread(i, v):
		_dirty[t] = true
	var b := Vector2i(x / BLOCK, z / BLOCK)
	if not _blocks.has(b):
		_blocks[b] = _filled
		_order.append(b)


# --- filling in ------------------------------------------------------------

## The next block: what fell since its last visit comes off its tracks.
func _fill_in() -> void:
	if _order.is_empty():
		return
	_next = (_next + 1) % _order.size()
	var b := _order[_next]
	var off := int(_filled - float(_blocks[b]))
	if off < 3:
		return
	_blocks[b] = float(_blocks[b]) + off
	var t := (b.y * BLOCK / TILE) * _side + b.x * BLOCK / TILE
	var left := (_tiles[t] as Tile).fill((b.x * BLOCK) % TILE, (b.y * BLOCK) % TILE, off)
	_dirty[t] = true
	if not left:
		_blocks.erase(b)
		_order.remove_at(_next)
