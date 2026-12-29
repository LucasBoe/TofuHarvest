class_name ControlGroups
extends Node
## The player's control groups, 1-9: soldiers and the lord kept together under
## a number key (MapControls._group_key; ControlGroupTabs shows them). A man can
## be in several. The dead leave their groups for good; one who is down
## (Spearmen: Harl, Odo, Neskon) stays in, but is not selected while he lies.

## The number keys that hold a group.
const COUNT := 9
## A second press of the same number within this many real ms: the camera goes
## there.
const TWICE_MS := 400

var map: Land
var player: PlayerRider
var rig: CameraController

## number -> Group; only those with someone in them.
var _groups := {}
var _last := 0
var _last_ms := -TWICE_MS


class Group:
	var men: Array[Spearmen.Spearman] = []
	var lord := false


func setup(p_map: Land, p_player: PlayerRider, p_rig: CameraController) -> void:
	map = p_map
	player = p_player
	rig = p_rig


## Those who died or left for good drop out.
func _process(_delta: float) -> void:
	var sp := map.spearmen()
	for n: int in _groups.keys():
		var g: Group = _groups[n]
		for k in range(g.men.size() - 1, -1, -1):
			if sp.index_of(g.men[k]) < 0:
				g.men.remove_at(k)
		if g.men.is_empty() and not g.lord:
			_groups.erase(n)


## The numbers in use, in order.
func numbers() -> Array:
	var out := _groups.keys()
	out.sort()
	return out


func has_lord(n: int) -> bool:
	return _groups.has(n) and (_groups[n] as Group).lord


## Group `n`'s soldiers' indices (Spearmen), those he can order now.
func men(n: int) -> Array[int]:
	var out: Array[int] = []
	if _groups.has(n):
		var sp := map.spearmen()
		for s: Spearmen.Spearman in (_groups[n] as Group).men:
			var i := sp.index_of(s)
			if i >= 0 and not s.down and not sp.not_ours.has(s):
				out.append(i)
	return out


## The man whose face stands for group `n` (without the lord): the first who
## can take orders, else the first.
func first(n: int) -> Spearmen.Spearman:
	var able := men(n)
	return map.spearmen().man(able[0]) if not able.is_empty() else (_groups[n] as Group).men[0]


## Group `n` becomes those selected now; with nobody selected it is given up.
## True if anything came of it.
func save(n: int) -> bool:
	var had := _groups.has(n)
	_groups.erase(n)
	return add(n) or had


## Those selected now join group `n`.
func add(n: int) -> bool:
	var sp := map.spearmen()
	var picked := sp.selection()
	if picked.is_empty() and not player.selected:
		return false
	var g: Group = _groups.get(n, null)
	if g == null:
		g = Group.new()
		_groups[n] = g
	g.lord = g.lord or player.selected
	for i in picked:
		if not g.men.has(sp.man(i)):
			g.men.append(sp.man(i))
	return true


## Group `n` is exactly who is selected.
func is_selected(n: int) -> bool:
	var own := men(n)
	if own.is_empty() and not has_lord(n):
		return false
	var picked := map.spearmen().selection()
	return player.selected == has_lord(n) and picked.size() == own.size() \
		and own.all(func(i: int) -> bool: return picked.has(i))


## Group `n` was asked for just now, and before that within TWICE_MS.
func twice(n: int) -> bool:
	var now := Time.get_ticks_msec()
	var again := n == _last and now - _last_ms <= TWICE_MS
	_last = 0 if again else n
	_last_ms = now
	return again


## The camera goes to group `n`: onto the lord alone, following him, as Space;
## else to where most of it stands (thickest).
func look(n: int) -> void:
	var at: Array[Vector2] = []
	for i in men(n):
		at.append(map.spearmen().man(i).pos)
	if at.is_empty():
		if has_lord(n):
			rig.unframe()
			rig.follow(player)
		return
	if has_lord(n):
		at.append(player.map_position())
	rig.pan_to(thickest(at))


## Men this near one another are one bunch (m).
const BUNCH := 9.0


## The middle of the thickest bunch among `at`: a straggler, or two halves far
## apart, never put the camera on empty ground between them.
static func thickest(at: Array[Vector2]) -> Vector2:
	var best := Vector2.ZERO
	var most := 0
	for p in at:
		var sum := Vector2.ZERO
		var near := 0
		for q in at:
			if p.distance_to(q) <= BUNCH:
				sum += q
				near += 1
		if near > most:
			most = near
			best = sum / near
	return best
