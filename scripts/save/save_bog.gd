extends RefCounted
## What only some maps have, for SaveLife: the Badgehorns and Mireworms, and on
## Splintered Bog what its own scripts keep - the nightly pack, the hill's tents
## and who shelters where, the beasts by the Quarry, what still lies in Neskon's
## village. (Miregrubs are not kept: they come for the dead again.)
##   SaveBog.name_all(codec, level)        before anything is written or read
##   take() -> d;  make(d) before the codec fills, put(d) after

const HORNS := preload("res://scripts/core/units/badgehorn.gd")

const HORN := ["_all", "_setts", "_colonies", "_raid_n", "_rng"]
const WORM := ["_worms", "met", "met_lord", "slain", "_rng"]
const PACK := ["many", "on", "nights", "size", "packs", "_out", "_up"]
const PLACES := ["_yard_sett", "_near_sett", "_road", "_won_back"]
const TENTS := ["_shut_out", "_held", "_camp", "counts", "_in", "_stones", "_running", "_heard", "_due", "_clock"]
const CIRCLE := ["_calling", "on", "_folk", "_men", "_spots", "_since"]
const SHELTER := ["alarm", "_hid", "night_counts", "_calm", "_homes", "_in", "_fled", "_ends", "_rung", "_bell_at", "_belled",
	"_clock", "_quiet"]
const FINDS := ["_fetchers", "_fetched", "_lord_food", "_lord_seen", "_handing"]

var codec: SaveCodec
var level: Chapter1


func _init(p_codec: SaveCodec, p_level: Chapter1) -> void:
	codec = p_codec
	level = p_level


## Each system, where the map has it: [key in the save, it, its variables].
func _all() -> Array:
	var map := level.map
	var circle: Object = level.get("circle")
	return [["horns", map.get_node_or_null("Badgehorns"), HORN], ["worms", map.get_node_or_null("Mireworms"), WORM],
		["pack", level.get("night_pack"), PACK], ["places", map.get_node_or_null("ThreePlaces"), PLACES],
		["tents", map.get_node_or_null("ThreePlaces/HillTents"), TENTS], ["circle", circle, CIRCLE],
		["shelter", circle.shelter if circle else null, SHELTER], ["finds", map.get_node_or_null("NeskonsVillage"), FINDS],
	].filter(func(e: Array) -> bool: return e[1] != null and is_instance_valid(e[1]))


func _one(key: String) -> Object:
	for e: Array in _all():
		if e[0] == key:
			return e[1]
	return null


func name_all() -> void:
	var tents := _one("tents")
	if tents:
		for t: Object in tents.tents:
			codec.name_it(t, "tent:%s" % (t.mid as Vector2).snappedf(0.1))
	var finds := _one("finds")
	if finds:
		for i in finds.finds.size():
			codec.name_it(finds.finds[i], "find:%d" % i)


func take() -> Dictionary:
	var out := {}
	for e: Array in _all():
		out[e[0]] = codec.take(e[1], e[2])
	var tents := _one("tents")
	if tents:
		out.tent_state = tents.tents.map(func(t: Object) -> Array: return ["tent:%s" % (t.mid as Vector2).snappedf(0.1), t.health, t.down])
	var places := _one("places")
	if places:
		out.pitched = places._tents.map(func(t: Array) -> Array:
			var n: Node3D = t[0]
			return [t[3], Vector2(n.position.x, n.position.z), n.rotation.y])
	var finds := _one("finds")
	if finds:
		out.find_left = finds.finds.map(func(f: Object) -> int: return f.n)
	return out


func make(d: Dictionary) -> void:
	var horns := _one("horns")
	if horns and d.has("horns"):
		# (The map's own colonies: their dens on the ground stay.)
		var places := _one("places")
		if places:
			places._road_beasts()
		for b: Object in horns._all:
			b.root.queue_free()
		horns._all.clear()
		var ref_colonies: Array = d.horns._colonies.v
		for i in mini(ref_colonies.size(), horns._colonies.size()):
			codec.bind(ref_colonies[i], horns._colonies[i])
		for ref: Dictionary in codec.loose("Beast"):
			var k: Dictionary = codec.decode(codec.data_of(ref).k)
			var size: Variant = HORNS.KINDS.find_key(k)
			codec.bind(ref, horns._new_beast(Vector2.ZERO, size if size != null else "small"))
	var worms := _one("worms")
	if worms and d.has("worms"):
		var refs: Array = d.worms._worms.v
		while worms._worms.size() > refs.size():
			worms._worms.pop_back().root.queue_free()
		while worms._worms.size() < refs.size():
			worms.spawn(Vector2.ZERO)
		for i in refs.size():
			codec.bind(refs[i], worms._worms[i])


func put(d: Dictionary) -> void:
	for e: Array in _all():
		if d.has(e[0]):
			codec.put(e[1], d[e[0]])
	var horns := _one("horns")
	if horns:
		for b: Object in horns._all:
			var x: Variant = codec.extras.get(b)
			if x is Dictionary and x.has("flip"):
				b.sprite.flip_h = x.flip
	for r: Array in d.get("tent_state", []):
		for t: Object in _one("tents").tents:
			if "tent:%s" % (t.mid as Vector2).snappedf(0.1) == r[0]:
				t.health = r[1]
				t.down = r[2]
				if t.down and _one("places"):
					_one("places").break_tent(t.node)
	var finds := _one("finds")
	if finds and d.has("find_left"):
		for i in mini(finds.finds.size(), d.find_left.size()):
			finds.finds[i].n = d.find_left[i]
			finds._left(finds.finds[i])
