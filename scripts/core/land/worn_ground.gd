extends Node
## Ways that come by themselves: where people walk a lot the ground wears
## down - trampled grass, then a bare earth path, then a village road - and
## where nobody walks any more it slowly grows over again.
##
## One raster (TEXEL) over the playable land counts the footsteps: whoever
## moved a step (STEP) presses the ground under them (_press). Often walked
## ground nears 1, never past it; everything wears off with FADE_DAYS. So a
## way's look settles at how many pass a day: about HALF_PASSES -> half worn.
##
## Who reads it:
##   the look      terrain_color.gdshaderinc (stages, ragged edges) and
##                 grass.gdshader (tufts lie down, and stand up again) - the
##                 raster is their `worn_tex`; no nodes, no draw calls
##   bushes        sunk where a way got bare, back when it grew over (_plants)
##   walkers       a little quicker on it (VegetationMasks.walk_factor), and
##                 their ways are drawn to it (WalkPaths.tread), so many
##                 near ways join into a few. PULL bounds the detour.
## Built roads stay what they are: quicker, there at once, laid by the player.
## People walking one wear a wider street round its slim track.
##
## The raster is worked in blocks (BLOCK x BLOCK texels): only trodden ones
## are listed, and one or two are looked after per frame (_tend).

const TEXEL := 0.25
const MAX_RES := 1024
const BLOCK := 16
## One press reaches this far (m), falling off from its middle.
## (Little over a texel: the thinnest way the raster can hold.)
const REACH := 0.3
## Metres walked between presses, and seconds between looks at the walkers.
## (Under a texel, or a thin way breaks into dots.)
const STEP := 0.2
const LOOK := 0.15
## One who got further than this between two looks was put there.
const JUMP := 3.0
## Days (of DAY game seconds) for wear to fall to about a third, unused.
const FADE_DAYS := 4.0
const DAY := 240.0
## So many passes a day keep the middle of a way half worn.
const HALF_PASSES := 4.0
## An ox and cart press like so many walkers.
const CART := 3.0
## The texture goes to the graphics card at most this often (real seconds).
const UPLOAD := 0.4
## Bushes go where the ground is worn this much, and come back below that.
const BUSH_GONE := 0.45
const BUSH_BACK := 0.12
## A block's walk costs are looked at again after its wear moved this much.
const TELL := 0.05

## Off: nothing is counted or drawn (dev: comparing).
var on := true:
	set(v):
		on = v
		_show()
## The lord and the neighbouring town's folk (set by the level).
var lord: PlayerRider
var hamlet: HamletFolk

## The snow, told of every walker too (SnowTracks).
var tracks: Node

var map: Land
var texture: ImageTexture
var origin := Vector2.ZERO
var res := 0
## The wear per texel (0..1), and the same as the texture's bytes.
var _wear := PackedFloat32Array()
var bytes := PackedByteArray()
var _dirty := false
var _upload_t := 0.0
## Trodden blocks (index -> [day last tended, wear moved since the walkers
## were told]), their list and who is next.
var blocks := {}
var _side := 0
var _order: Array = []
var _next := 0
var _days := 0.0
var _look_t := 0.0
## Walker -> where they last pressed the ground.
var _last := {}
## The press's texel offsets (dx, dz) and weights.
var _dx := PackedInt32Array()
var _dz := PackedInt32Array()
var _k := PackedFloat32Array()
## Block -> bushes in it: [MultiMesh, index, place, transform, gone].
var _bushes := {}
var _mats: Array[ShaderMaterial] = []


## A new map (`area`: its playable ground): nothing trodden yet.
func setup(p_map: Land, area: Rect2, mats: Array[ShaderMaterial]) -> void:
	map = p_map
	_mats = mats
	var size := maxf(area.size.x, area.size.y)
	res = mini(ceili(size / TEXEL / BLOCK) * BLOCK, MAX_RES)
	origin = area.get_center() - Vector2.ONE * res * TEXEL * 0.5
	_side = res / BLOCK
	_wear = PackedFloat32Array()
	_wear.resize(res * res)
	bytes = PackedByteArray()
	bytes.resize(res * res)
	blocks.clear()
	_order.clear()
	_last.clear()
	_next = 0
	_kernel()
	texture = ImageTexture.create_from_image(Image.create_from_data(res, res, false, Image.FORMAT_R8, bytes))
	_dirty = false
	map.overlay.worn = self
	_show()
	_index_bushes()


func _show() -> void:
	for m in _mats:
		m.set_shader_parameter("worn_tex", texture if on else null)
		m.set_shader_parameter("worn_origin", origin)
		m.set_shader_parameter("worn_size", res * TEXEL)


func _kernel() -> void:
	_dx.clear()
	_dz.clear()
	_k.clear()
	var n := ceili(REACH / TEXEL)
	for dz in range(-n, n + 1):
		for dx in range(-n, n + 1):
			var d := Vector2(dx, dz).length() * TEXEL / REACH
			if d < 1.0:
				_dx.append(dx)
				_dz.append(dz)
				_k.append(pow(1.0 - d * d, 2.0))
	# One pass over a texel is several presses: together they count as one.
	var sum := 0.0
	var x := 0.0
	while x < REACH:
		sum += pow(1.0 - pow(x / REACH, 2.0), 2.0) * (1.0 if x == 0.0 else 2.0)
		x += STEP
	var one := 1.0 / (HALF_PASSES * FADE_DAYS) / sum
	for i in _k.size():
		_k[i] *= one


## The ground block `b` covers (map space).
func block_rect(b: int) -> Rect2:
	return Rect2(origin + Vector2(b % _side, b / _side) * BLOCK * TEXEL, Vector2.ONE * BLOCK * TEXEL)


## How worn the ground at p is (0..1): the most worn of the four texels round
## it - ways are thin, and nobody walks right down their middle.
func at(p: Vector2) -> float:
	var x := int((p.x - origin.x) / TEXEL - 0.5)
	var z := int((p.y - origin.y) / TEXEL - 0.5)
	if x < 0 or z < 0 or x >= res - 1 or z >= res - 1:
		return 0.0
	var i := z * res + x
	return maxi(maxi(bytes[i], bytes[i + 1]), maxi(bytes[i + res], bytes[i + res + 1])) / 255.0


func _process(delta: float) -> void:
	if not on or res == 0:
		return
	_days += delta / DAY
	_look_t += delta
	if _look_t >= LOOK:
		_look_t = 0.0
		_look_round()
	_tend()
	_upload_t -= delta / maxf(Engine.time_scale, 0.01)
	if _dirty and _upload_t <= 0.0:
		_dirty = false
		_upload_t = UPLOAD
		texture.update(Image.create_from_data(res, res, false, Image.FORMAT_R8, bytes))


# --- footsteps ---------------------------------------------------------

func _look_round() -> void:
	var now := {}
	for f in map.folks():
		for i in f.villager_count():
			var w := f.worker(i)
			# (Indoors, aboard, carried: no feet on the ground.)
			if w.state in [Villagers.St.HOME, Villagers.St.DOWN, Villagers.St.CARRIED] or w.aboard \
					or w.cart != null or (w.trip != null and w.trip_step != Villagers.TRIP_WALK):
				continue
			_step(w, w.pos, 1.0, now)
	var sp := map.spearmen()
	for i in sp.count():
		var s := sp.man(i)
		if not s.ride.is_valid():
			_step(s, s.pos, 1.0, now)
	if is_instance_valid(lord):
		_step(lord, lord.map_position(), 1.0, now)
	if is_instance_valid(hamlet):
		for f: HamletFolk.Folk in hamlet._folk:
			if f.trip == HamletFolk.Trip.ASHORE:
				_step(f, f.pos, 1.0, now)
	if map.ox_carts:
		for c: Object in map.ox_carts.carts():
			_step(c, c.at, CART, now)
	_last = now


## Whoever `who` is, now at p: presses the ground every STEP of the way
## since the last look.
func _step(who: Object, p: Vector2, weight: float, now: Dictionary) -> void:
	if tracks:
		tracks.walked(who, p, tracks.Kind.CART if weight == CART else (tracks.Kind.HORSE if who == lord and lord._foot == null else tracks.Kind.FOOT))
	var from: Vector2 = _last.get(who, p)
	var d := from.distance_to(p)
	if d > JUMP * maxf(Engine.time_scale / 4.0, 1.0):
		now[who] = p
		return
	while d >= STEP:
		from = from.move_toward(p, STEP)
		d -= STEP
		_press(from, weight)
	now[who] = from


func _press(p: Vector2, weight: float) -> void:
	var x := int((p.x - origin.x) / TEXEL)
	var z := int((p.y - origin.y) / TEXEL)
	var edge := ceili(REACH / TEXEL) + 1
	if x < edge or z < edge or x >= res - edge or z >= res - edge:
		return
	for i in _k.size():
		var at_i := (z + _dz[i]) * res + x + _dx[i]
		var w := _wear[at_i]
		w += _k[i] * weight * (1.0 - w)
		_wear[at_i] = w
		bytes[at_i] = int(w * 255.0)
	_dirty = true
	# The blocks under the press (its corners).
	var x0 := (x - edge) / BLOCK
	var x1 := (x + edge) / BLOCK
	var moved := _k[_k.size() / 2] * weight
	for bz in range((z - edge) / BLOCK, (z + edge) / BLOCK + 1):
		for bx in range(x0, x1 + 1):
			var b := bz * _side + bx
			var e: Variant = blocks.get(b)
			if e == null:
				blocks[b] = [_days, moved]
				_order.append(b)
			else:
				e[1] += moved


# --- growing over, and telling the walkers -------------------------------

## The next trodden block or two: its wear fades by the time since the last
## visit; if it changed enough, bushes and the walk grids hear of it.
func _tend() -> void:
	for _n in (2 if _order.size() > 200 else 1):
		if _order.is_empty():
			return
		_next = (_next + 1) % _order.size()
		var b: int = _order[_next]
		var e: Array = blocks[b]
		var gone := _days - float(e[0])
		if gone < 0.02:
			return
		var keep := exp(-gone / FADE_DAYS)
		var top := 0.0
		var x0 := (b % _side) * BLOCK
		var z0 := (b / _side) * BLOCK
		for z in range(z0, z0 + BLOCK):
			var row := z * res
			for i in range(row + x0, row + x0 + BLOCK):
				var w := _wear[i]
				if w > 0.0:
					w = w * keep if w > 0.004 else 0.0
					_wear[i] = w
					var v := int(w * 255.0)
					if v != bytes[i]:
						bytes[i] = v
						_dirty = true
					if w > top:
						top = w
		e[0] = _days
		e[1] += top * (1.0 - keep)
		if e[1] < TELL and top > 0.0:
			continue
		e[1] = 0.0
		_plants(b)
		map.tread(block_rect(b))
		if top <= 0.0:
			blocks.erase(b)
			_order.remove_at(_next)


# --- bushes ---------------------------------------------------------------

## The bushes of the map by block (again whenever the props are built anew).
func _index_bushes() -> void:
	_bushes.clear()
	if res == 0:
		return
	for n in map._props.get_children():
		var mmi := n as MultiMeshInstance3D
		if mmi == null or mmi.is_queued_for_deletion() or not String(mmi.name).begins_with("bush"):
			continue
		for i in mmi.multimesh.instance_count:
			var xf := mmi.multimesh.get_instance_transform(i)
			var p := Vector2(xf.origin.x, xf.origin.z)
			var c := ((p - origin) / (TEXEL * BLOCK)).floor()
			if xf.basis != InstanceFader.FLAT and c.x >= 0 and c.y >= 0 and c.x < _side and c.y < _side:
				_bushes.get_or_add(int(c.y) * _side + int(c.x), []).append([mmi.multimesh, i, p, xf, false])


func _plants(b: int) -> void:
	for it: Array in _bushes.get(b, []):
		if not is_instance_valid(it[0]):
			continue
		var w := at(it[2])
		if not it[4] and w > BUSH_GONE:
			it[4] = true
			map._props.fader.fade(it[0], it[1], 0.0, InstanceFader.SINK)
		elif it[4] and w < BUSH_BACK:
			it[4] = false
			# (Not on ground built or ploughed meanwhile.)
			if not map.village().cells.has(map.generator.cell_at(it[2])) and map.overlay.sample_biome(it[2]).g < 0.2 \
					and map.settled.at(it[2]) < map.settled.BUSHES.x:
				map._props.fader.restore(it[0], it[1], it[3])
