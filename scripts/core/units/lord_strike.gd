class_name LordStrike
extends Node
## The lord's own attack on the land (Chapter I). Sent at a monster or a nest (a
## right click on it with him selected: MapControls), he gallops at it and
## strikes from the saddle with his torch (PlayerRider.strike):
##   a monster: once he is within PROVOKE it turns on him (Monsters
##     .provoke: a dive, braving his light - else it keeps out of it); in
##     REACH his blow bursts it (Monsters.spear, as a spear thrust).
##   a nest: he strikes it (Nests.poke) over and over until it
##     collapses - angry, its monsters come for him.
## Over once the target is gone; any other order (a ride, a new target)
## ends it too.

## His speed while he charges (times his own).
const GALLOP := 1.5
## A monster within this (map units, along the ground) is struck; this
## close it turns on him - past the bright core of his torch, where the
## monsters keep (Monsters.TORCH_CORE).
const REACH := 1.6
const PROVOKE := HeatShade.TORCH_RADIUS * Monsters.TORCH_CORE + 2.5
## A nest is struck from its edge (Nests: RADIUS + REACH).
const NEST_REACH := Nests.RADIUS + Nests.REACH * 0.8
## Seconds between strikes; the ride re-planned once the target moved this
## far.
const COOLDOWN := 0.35
const REPLAN := 0.8

var player: PlayerRider
var monsters: Monsters
var nests: Nests
## The beasts on foot (beasts.gd): he strikes them too, Outlaws.LORD_BLOW a blow.
var beasts: Node
## The monster (Monsters.Monster) or Nests.Nest he goes at (null:
## none).
var target: Object = null
## His walk orders as of our own last one: a different count is someone
## else's order (he was sent elsewhere).
var _orders := 0
var _goal := Vector2.INF
var _cooldown := 0.0
var _speed := 0.0


func setup(p_player: PlayerRider, p_monsters: Monsters, p_nests: Nests) -> void:
	player = p_player
	monsters = p_monsters
	nests = p_nests
	_speed = player.speed
	player.struck.connect(_on_struck)


## Sends him at `t` (a monster or a nest).
func attack(t: Object) -> void:
	if t == null or not _alive(t):
		return
	target = t
	_goal = Vector2.INF
	_orders = player.walk_orders
	player.speed = _speed * GALLOP
	_step()


func stop() -> void:
	target = null
	player.speed = _speed


func _process(delta: float) -> void:
	_cooldown -= delta
	if target == null:
		return
	if player.walk_orders != _orders or not _alive(target):
		stop()
		return
	_step()


func _step() -> void:
	if player.is_striking():
		return
	var at := _where(target)
	var here := player.map_position()
	var reach := NEST_REACH if target is Nests.Nest else REACH + _girth(target)
	if target is Monsters.Monster and here.distance_to(at) <= PROVOKE:
		monsters.provoke(target, player, here)
	if here.distance_to(at) <= reach:
		if _cooldown <= 0.0:
			player.face_toward(at)
			player.strike()
		elif player.is_moving():
			_ride(here) # (in reach: he waits for his next swing)
		return
	if at.distance_to(_goal) > REPLAN:
		_ride(at)


func _ride(to: Vector2) -> void:
	_goal = to
	player.walk_to(to)
	_orders = player.walk_orders


## The blow lands: whatever he went at, if it is still in reach.
func _on_struck() -> void:
	_cooldown = COOLDOWN
	if target == null or not _alive(target):
		return
	var here := player.map_position()
	if target is Nests.Nest:
		nests.poke(target, here)
	elif here.distance_to(_where(target)) <= REACH * 1.25 + _girth(target):
		if beasts != null and beasts.owns(target):
			beasts.hurt(target, Outlaws.LORD_BLOW, here, player)
		else:
			monsters.spear(target, here)


func _alive(t: Object) -> bool:
	if t is Nests.Nest:
		return (t as Nests.Nest).alive
	if beasts != null and beasts.owns(t):
		return beasts.alive(t)
	return monsters != null and monsters.alive(t)


## Where it is on the map (a monster: under its body).
func _where(t: Object) -> Vector2:
	if t is Nests.Nest:
		return (t as Nests.Nest).pos
	if beasts != null and beasts.owns(t):
		return beasts.ground(t, player.map_position())
	var b := monsters.body_position(t)
	return Vector2(b.x, b.z)


## How much farther off a big beast's body is reached.
func _girth(t: Object) -> float:
	return beasts.girth(t) if beasts != null and beasts.owns(t) else 0.0
