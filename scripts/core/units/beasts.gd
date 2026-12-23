extends Node
## The beasts on foot (Chapter II: Miregrub, Badgehorn, Mireworm), as those
## who fight them see them: the spearmen and archers (Spearmen), the lord
## (LordStrike) and the clicks (MapControls). The Stingers (Monsters) are not
## among them: they fly, and one thrust bursts them.
##
## Every kind is a node of its own that joins with add() and answers, for a
## beast `o` of its own (any object):
##   owns(o) -> bool
##   alive(o) -> bool                  it can be struck
##   fighters() -> Array               those attacking people right now: armed
##                                     men near go at them unasked
##   body_position(o) -> Vector3       what they aim at (world)
##   part_near(o, from: Vector2) -> Vector3   (optional) a long body: the part
##                                     of it nearest to who strikes it
##   girth(o) -> float                 a big body is reached from this much
##                                     farther off (0: a small one)
##   hurt(o, amount, from: Vector2, by: Object)
##   long_reach(o) -> bool             (optional) a spear strikes it from
##                                     farther off, as it does soldiers
##   arrow_mark(o) -> Vector3          (optional) where arrows at it go
##   pick(screen_pos: Vector2, cam: Camera3D) -> Object  (or null)
## A kind finds people with people() and hurts them with harm().

var _kinds: Array[Node] = []
var _map: Land
var _player: PlayerRider
var _outlaws: Outlaws


func setup(map: Land, player: PlayerRider, outlaws: Outlaws) -> void:
	_map = map
	_player = player
	_outlaws = outlaws


func add(kind: Node) -> void:
	if _kinds.has(kind):
		return
	_kinds.append(kind)
	kind.tree_exiting.connect(func() -> void: _kinds.erase(kind), CONNECT_ONE_SHOT)


# ---------------------------------------------------------------------------
# For those who fight them
# ---------------------------------------------------------------------------

func owns(o: Object) -> bool:
	return _kind(o) != null


func alive(o: Object) -> bool:
	var k := _kind(o)
	return k != null and bool(k.call("alive", o))


## Whether `o` attacks someone right now.
func fighting(o: Object) -> bool:
	var k := _kind(o)
	return k != null and bool(k.call("alive", o)) and (k.call("fighters") as Array).has(o)


## The nearest beast attacking someone within `r` of `p`, else null.
func fighter_near(p: Vector2, r: float) -> Object:
	var best: Object = null
	var best_d := r
	for k in _kinds:
		for o: Object in k.call("fighters"):
			# (By its middle: a long body's head reaching out draws nobody in.)
			var d := ground(o).distance_to(p) - girth(o)
			if d < best_d:
				best = o
				best_d = d
	return best


## Whether a beast within `r` of `p` attacks someone or is out hunting (a
## kind's prowlers(), if it has any): shields up (Spearmen._ready_shield).
func threat_near(p: Vector2, r: float) -> bool:
	if fighter_near(p, r) != null:
		return true
	for k in _kinds:
		if k.has_method("prowlers"):
			for o: Object in k.call("prowlers"):
				if ground(o).distance_to(p) - girth(o) <= r:
					return true
	return false


## The nearest beast of a night raid on a village within `r` of `p` that is at
## its people or buildings (a kind's raiders(), if it has any), else null.
func raider_near(p: Vector2, r: float) -> Object:
	var best: Object = null
	var best_d := r
	for k in _kinds:
		if not k.has_method("raiders"):
			continue
		for o: Object in k.call("raiders"):
			var d := ground(o).distance_to(p) - girth(o)
			if d < best_d:
				best = o
				best_d = d
	return best


## The nearest beast of a night raid within `r` of `p`, wherever it is going
## (archers up high shoot them as they come), else null.
func raid_beast_near(p: Vector2, r: float) -> Object:
	var best: Object = null
	var best_d := r
	for k in _kinds:
		if not k.has_method("setts"):
			continue
		for s: Object in k.call("setts"):
			if s.get("raid") == null:
				continue
			for o: Object in k.call("beasts_of", s):
				var d := ground(o).distance_to(p) - girth(o)
				if d < best_d and bool(k.call("alive", o)):
					best = o
					best_d = d
	return best


## (`from`: who strikes it - the part of a long body nearest to him.)
func body_position(o: Object, from := Vector2.INF) -> Vector3:
	var k := _kind(o)
	if k and from.is_finite() and k.has_method("part_near"):
		return k.call("part_near", o, from)
	return k.call("body_position", o) if k else Vector3.ZERO


## Under its body, on the map.
func ground(o: Object, from := Vector2.INF) -> Vector2:
	var b := body_position(o, from)
	return Vector2(b.x, b.z)


func girth(o: Object) -> float:
	var k := _kind(o)
	return float(k.call("girth", o)) if k else 0.0


func long_reach(o: Object) -> bool:
	var k := _kind(o)
	return k != null and k.has_method("long_reach") and bool(k.call("long_reach", o))


func arrow_mark(o: Object) -> Vector3:
	var k := _kind(o)
	return k.call("arrow_mark", o) if k and k.has_method("arrow_mark") else body_position(o)


func hurt(o: Object, amount: float, from: Vector2, by: Object = null) -> void:
	var k := _kind(o)
	if k and bool(k.call("alive", o)):
		k.call("hurt", o, amount, from, by)


func pick(screen_pos: Vector2, cam: Camera3D) -> Object:
	for k in _kinds:
		var o: Object = k.call("pick", screen_pos, cam)
		if o != null:
			return o
	return null


func _kind(o: Object) -> Node:
	if o != null and is_instance_valid(o):
		for k in _kinds:
			if bool(k.call("owns", o)):
				return k
	return null


# ---------------------------------------------------------------------------
# For the beasts
# ---------------------------------------------------------------------------

## Everyone about and on their feet: the lord, the villagers out, the
## spearmen, the outlaws up (object -> map position).
## (Those in the circle no beast bears too, Land.ward: a kind asks it itself.)
func people() -> Dictionary:
	var out := {}
	if _map == null:
		return out
	out = _map.outdoor()
	out.merge(_map.spearmen().people())
	if _map.ox_carts:
		out.merge(_map.ox_carts.people())
	if _outlaws:
		out.merge(_outlaws.people())
	out[_player] = _player.map_position()
	return out


## Hurts any of people() (struck from map point `from`).
func harm(target: Object, damage: float, from := Vector2.INF) -> void:
	if target == null or not is_instance_valid(target) or _map == null:
		return
	if target == _player:
		_player.hurt(damage)
	elif target is Spearmen.Spearman:
		_map.spearmen().hurt(target, damage, from)
	elif target is Outlaws.Outlaw:
		if _outlaws:
			_outlaws.hurt(target, damage, from)
	elif target.has_meta("charge_name"): # (an ox before its cart: OxCarts)
		_map.ox_carts.harm(target, damage, from)
	else:
		_map.hurt_villager(target, damage)
