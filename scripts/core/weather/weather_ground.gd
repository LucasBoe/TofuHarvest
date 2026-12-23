extends Node
## Where people live and where leafy trees stand, a small picture of the
## whole land for the weather (Weather): r houses (the haze keeps to the plain
## strength there), g leafy trees near (only there do leaves drift). Marsh
## and forest, where fog lies thicker, the shaders read from the land's own
## pictures (VegetationMasks).
## Drawn when a weather first needs it, and again once trees fell or
## something was built. Coarse on purpose: it takes a few milliseconds.

const TEXEL := 5.0
## Settled ground: full this far from a building (m), gone by the second.
const HOME := Vector2(9.0, 24.0)
## Leafy trees to a texel that make a full fall of leaves.
const LEAF_FULL := 1.5
const RECHECK := 3.0

var texture: ImageTexture
var origin := Vector2.ZERO
var size := 1.0

var _map: Land
var _stale := true
var _built := -1
var _wait := 0.0


func _init(map: Land) -> void:
	_map = map
	name = "Ground"


func _ready() -> void:
	_map.generated.connect(func(_stats: Dictionary) -> void: _stale = true)


func forest() -> Texture2D:
	return _map.overlay.biome_texture


func marsh() -> Texture2D:
	return _map.overlay.biome2_texture


## Called while there is weather.
func keep(delta: float) -> void:
	_wait -= delta
	if _wait > 0.0:
		return
	_wait = RECHECK
	var n := _map.village().buildings.size() + _map.village().hamlet_buildings.size() \
		+ _map.vegetation().leaf_spots().size()
	if _stale or n != _built:
		_stale = false
		_built = n
		_draw()


func _draw() -> void:
	origin = _map.overlay.biome_origin
	size = _map.overlay.biome_size
	var res := ceili(size / TEXEL)
	var step := size / res
	var home := PackedFloat32Array()
	home.resize(res * res)
	var n := HOME.y / step
	for list: Array[PlacedBuilding] in [_map.village().buildings, _map.village().hamlet_buildings]:
		for pb in list:
			if not is_instance_valid(pb.node):
				continue
			var at := pb.node.global_position
			var c := (Vector2(at.x, at.z) - origin) / step
			for z in range(maxi(0, floori(c.y - n)), mini(res, ceili(c.y + n))):
				for x in range(maxi(0, floori(c.x - n)), mini(res, ceili(c.x + n))):
					var v := 1.0 - smoothstep(HOME.x, HOME.y, Vector2(x + 0.5, z + 0.5).distance_to(c) * step)
					home[z * res + x] = maxf(home[z * res + x], v)
	# Each tree shared out among the four texels round it.
	var leaf := PackedFloat32Array()
	leaf.resize(res * res)
	for p: Vector2 in _map.vegetation().leaf_spots():
		var q := (p - origin) / step - Vector2(0.5, 0.5)
		var x := floori(q.x)
		var z := floori(q.y)
		if x < 0 or z < 0 or x >= res - 1 or z >= res - 1:
			continue
		var f := Vector2(q.x - x, q.y - z)
		var i := z * res + x
		leaf[i] += (1.0 - f.x) * (1.0 - f.y)
		leaf[i + 1] += f.x * (1.0 - f.y)
		leaf[i + res] += (1.0 - f.x) * f.y
		leaf[i + res + 1] += f.x * f.y
	var out := PackedByteArray()
	out.resize(res * res * 2)
	for i in home.size():
		out[i * 2] = int(home[i] * 255.0)
		out[i * 2 + 1] = mini(255, int(leaf[i] / LEAF_FULL * 255.0))
	texture = ImageTexture.create_from_image(Image.create_from_data(res, res, false, Image.FORMAT_RG8, out))
