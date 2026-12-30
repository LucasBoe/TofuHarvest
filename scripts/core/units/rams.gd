class_name Rams
extends Node3D
## Battering rams: a big tree trunk six men carry between them, three on a
## side (the user, 2026-12-23: "a ram that needs to be carried by 6 men. Just
## a big tree trunk that can be pushed to destroy buildings and walls!").
##
## It lies where it was laid down. Six soldiers sent to it (take) walk to
## their places and lift it; from then on they go as one, slowly, wherever it
## is sent (go), or at a building (ram_building) or the palisade (ram_wall):
## there they swing it, blow after blow, till the building falls
## (BuildingDamage) or the wall has a gap to walk
## through. A wall in the way of a building is broken first. Meanwhile their
## hands are full: they strike at nobody, so they want others about them. One
## of them down, or ordered to anything else, and it falls; the rest are free
## to fight - unless another man is at hand to step in for him and no enemy
## near (_stand_in): then they pick it up again and go on with it. The rivals
## carry theirs the same way (assail), at whatever of the village is nearest.
##
## The trunk leads with its front men (LEAD), its tail trailing after, so it
## goes through gaps lengthwise; it runs up to what it hits straight on
## (_spot). The men's pictures: RamPoses, put on over their own each frame
## (_picture; Rams runs after Spearmen and Outlaws).
##
## Made by Chapter1 beside the outlaws; the clicks are MapControls'.

## (SETTING: being set down, their hands still on it.)
enum St { LYING, CALLED, CARRIED, RAMMING, SETTING }

const MEN := 6
## Fewer of ours than these don't get it up. The places so many take (place),
## that it hangs level.
const LEAST := 2
const SPREAD := {1: [1], 2: [1, 4], 3: [0, 4, 2], 4: [0, 2, 3, 5], 5: [0, 2, 3, 5, 1], 6: [0, 1, 2, 3, 4, 5]}
const LENGTH := 4.6
const RADIUS := 0.27
## The bearers' places: along the trunk from its middle, and off to its side.
const ALONG: Array[float] = [1.35, 0.0, -1.35]
const BESIDE := 0.68
## ...pressed in where the way is narrow (a gate).
const TUCKED := 0.42
## How high it is carried, and lies.
const HELD := 0.45
const REST_Y := RADIUS * 0.8
## The boughs still on its trunk while it is made: how far along, which way out.
const BOUGHS := [[1.5, 0.5], [0.4, -0.7], [-0.7, 0.6], [-1.7, -0.4]]
## Lifting it takes so long (a man bends, takes hold, heaves), setting it down.
const LIFT := 1.1
const SET := 0.65
## The point that is led along the way: at the front men.
const LEAD := 1.35
## Something to its side farther round than this and it turns where it stands.
const ROUND := 1.2
## Steps (walk frames) per map unit gone: a heavy tread.
const TREAD := 2.6
## In the picture it stands so far behind its place, away from the eye: the
## men on this side of it are seen whole, those behind it from the waist up.
const BEHIND := 0.2
## A man this near steps in for a fallen bearer; the wall is given so long to
## fall before they go on through it; done, they step back so far.
const AT_HAND := 8.0
const CLEARS := 1.3
const STEP_BACK := 1.0
## Its way so far off level on the screen: seen end on.
const STEEP := 0.42
const TORCH_H := 0.42
const RIVAL_BODY := {
	"bow": "res://sprites/characters/archer_spritesheet.png",
	"shield": "res://sprites/characters/shieldbearer_spritesheet.png",
	"sword": "res://sprites/characters/shieldbearer_spritesheet.png",
	"axe": "res://sprites/characters/axeman_spritesheet.png",
}
## Its pace (a soldier's: Spearmen.SPEED), and how fast it turns (radians/s).
const SPEED := 1.7
const TURN := 1.3
## One blow: drawn back for so long and so far, then forward, then a rest.
const DRAW := 1.15
const BACK := 0.95
const THRUST := 0.2
const REST := 0.75
## What a blow takes off a building (BuildingDamage.STANDS 30, 45 a big one)
## and off each of three stakes side by side (Palisades.STAKE_HEALTH 18).
const BLOW := 9.0
## ... and on a nest (Nests.HEALTH 140: five of them); how far off its middle
## the trunk meets it (m).
const NEST_BLOW := 28.0
const NEST_SKIN := 0.6
## So often it looks for a way to what it is sent against, two for each side.
const TRIES := 7
const STAKE_BLOW := 18.0
## A gap in the wall: no stake left so near the place.
const GAP := 0.75
## Men come from so far; so close they are at their place.
const CALL := 40.0
const AT_PLACE := 0.35
## One who can't get to his place at it after so long (s), but is this near (m),
## goes there as the crow flies.
const SQUEEZE := 7.0
const NEAR_IT := 6.0
## The rivals: no enemy of theirs so near the trunk when they take it up
## again; the next building they go on to, how far off.
const CLEAR := 5.0
const NEXT := 45.0

## A blow landed at map point `at`; the trunk was laid down.
signal struck(ram: Ram, at: Vector2)
signal laid(ram: Ram)

var map: Land
var outlaws: Outlaws
var all: Array[Ram] = []
var chips: RamChips
static var _mesh: Mesh
static var _bars: Mesh


class Ram:
	var node: Node3D
	## Where words about it hang (MapControls' prompts).
	var mark: Node3D
	var pos := Vector2.ZERO
	var dir := Vector2.RIGHT
	var state: int = St.LYING
	## Spearmen.Spearman or (a rivals' one, `band`) Outlaws.Outlaw, by place.
	var men: Array = []
	## The place of each of them; those of ours still on their way to one that
	## got free.
	var slots: Array[int] = []
	var late: Array = []
	var band: Outlaws.Band
	var path := PackedVector2Array()
	var path_i := 0
	var moving := false
	## What it is sent against: a building, or a place in the wall (INF: none);
	## the wall in the way of it, broken first.
	var work: PlacedBuilding
	var wall := Vector2.INF
	## ... or a monsters' nest (the user, 2026-12-29: "I wanna ram nests").
	var nest: Nests.Nest
	var through := Vector2.INF
	var tries := 0
	## Sides of it that could not be reached (ways out from it).
	var shut: Array[Vector2] = []
	## The blow under way: seconds in, landed; how far the trunk is swung.
	var t := 0.0
	var hit := false
	var swing := 0.0
	var room := 0.0
	## Up to its height (0..1); what is still left of a wait; the way back to
	## go; how far the men are pressed in (0..1).
	var lift := 0.0
	var look := 0.0
	var wait := 0.0
	var back := 0.0
	var tuck := 0.0
	var tuck_in := 0.0
	## The place it hits and the way out from there (_spot); where it is sent.
	var spot := Vector2.INF
	var out := Vector2.ZERO
	var goal := Vector2.INF
	var turned := false
	## Those sent along beside it: man -> the charge that order gave him.
	var mates := {}
	## Falling: both ends' height over the ground and speed, how long each is
	## still held; landed.
	var high := Vector2.ZERO
	var fall := Vector2.ZERO
	var held := Vector2.ZERO
	var down := true
	## The men's tread (walk frames), and where place 0 was last.
	var tread := 0.0
	var pressed := 0.0
	var last := Vector2.INF
	## (A rivals':) their work with it is done.
	var done := false
	## Seconds since it struck.
	var since := INF
	var torch: Node3D

	func ours() -> bool:
		return band == null

	## Its pace and the weight of its blows (1: all are at it).
	func share() -> float:
		return maxf(men.size() - late.size(), 1.0) / MEN

	func up() -> bool:
		return state in [St.CARRIED, St.RAMMING]

	func front() -> Vector2:
		return pos + dir * LEAD


func setup(p_map: Land, p_outlaws: Outlaws) -> void:
	map = p_map
	outlaws = p_outlaws
	chips = RamChips.new()
	chips.name = "Chips"
	chips.ground = map.generator.walk_at
	add_child(chips)


func clear() -> void:
	chips.clear()
	for r in all:
		_free(r)
		r.node.queue_free()
	all.clear()


## A trunk on the ground at `at`, pointing along `dir`. `band`: the rivals'.
func add(at: Vector2, dir := Vector2.RIGHT, band: Outlaws.Band = null) -> Ram:
	var r := Ram.new()
	r.pos = at
	r.dir = dir.normalized()
	r.band = band
	r.node = _build()
	r.torch = r.node.get_node("Torch")
	add_child(r.node)
	r.mark = Node3D.new()
	add_child(r.mark)
	all.append(r)
	_place(r, 0.0)
	return r


# ---------------------------------------------------------------------------
# Orders
# ---------------------------------------------------------------------------

## Our men who could lend a hand among `indices`: up, on the ground, their
## hands free.
func free_men(indices: Array) -> Array:
	var sp := map.spearmen()
	return indices.map(sp.man).filter(func(s: Spearmen.Spearman) -> bool:
		return s != null and not s.down and s.haul == null and not s.ride.is_valid() and s.perch == null \
			and not sp.not_ours.has(s))


## The nearest of the men `indices` go and take `r` up, or the free places at
## it. False: too few, or it has all it needs. (Carried, it is one thing to
## select and command, as a ship is - the user, 2026-12-30: see Trebuchets.)
func take(r: Ram, indices: Array) -> bool:
	if not r.ours() or r.state == St.SETTING or r.men.size() >= MEN:
		return false
	var men := free_men(indices).filter(func(s: Spearmen.Spearman) -> bool: return s.pos.distance_to(r.pos) <= CALL * 3.0)
	if men.is_empty() or r.men.size() + men.size() < LEAST:
		return false
	men.sort_custom(func(a: Spearmen.Spearman, b: Spearmen.Spearman) -> bool:
		return a.pos.distance_to(r.pos) < b.pos.distance_to(r.pos))
	men = men.slice(0, MEN - r.men.size())
	if r.state == St.LYING:
		_call_men(r, men)
		return true
	for m: Object in men:
		r.men.append(m)
		_hitch(r, m)
		r.mates.erase(m)
		if r.state != St.CALLED:
			r.late.append(m)
	_spread(r)
	return true


func _call_men(r: Ram, men: Array) -> void:
	r.men = men.duplicate()
	r.late = []
	_spread(r)
	for m: Object in r.men:
		_hitch(r, m)
	r.state = St.CALLED
	r.t = 0.0


## Each to the place nearest him: they don't cross each other.
func _spread(r: Ram) -> void:
	var left := r.men.duplicate()
	r.men = []
	r.slots.assign(SPREAD[left.size()])
	for i in r.slots:
		var at := place(r, i)
		var best: Object = left[0]
		for m: Object in left:
			if (m.pos as Vector2).distance_to(at) < (best.pos as Vector2).distance_to(at):
				best = m
		left.erase(best)
		r.men.append(best)


## `m` can't go on, or is called away: the rest carry it on without him.
func lose(r: Ram, m: Object) -> void:
	if not r.ours() or r.men.size() - 1 < LEAST:
		lay_down(r, r.slots[r.men.find(m)])
		return
	r.men.erase(m)
	r.late.erase(m)
	release(m)
	_spread(r)


## Not at a ram or a trebuchet any more.
func release(m: Spearmen.Spearman) -> void:
	var sp := map.spearmen()
	_undress(m)
	sp.unhitch(m)


## `m` goes to his place `to` at one that is on its way itself; true once he
## is all but there.
func come_up(m: Spearmen.Spearman, to: Vector2, delta: float) -> bool:
	var sp := map.spearmen()
	if m.pos.distance_to(to) < 1.2:
		return true
	# (A new way only when his place has moved on a step.)
	var goal := m.goal if m.goal.is_finite() and m.goal.distance_to(to) < 0.8 else map.player_paths.walkable_position(to)
	m.moving = false
	if sp.haul_walk(m, goal, delta) and m.pos.distance_to(to) < NEAR_IT:
		sp.haul_put(m, m.pos.move_toward(to, 2.0 * delta))
	return false


func _hitch(r: Ram, m: Object) -> void:
	if m is Spearmen.Spearman:
		map.spearmen().hitch(m, r)
	else:
		m.haul = r
		m.state = Outlaws.St.FIGHT
		m.target = null
	m.goal = Vector2.INF


## These men (ours) go beside `r` on the order just given them: one of them
## steps in for a fallen bearer, as long as that is still what he is at.
func escort(r: Ram, men: Array) -> void:
	r.mates = {}
	for s: Spearmen.Spearman in men:
		r.mates[s] = s.charge


## The rams the men `indices` carry (or are about to).
func of(indices: Array) -> Array[Ram]:
	var out: Array[Ram] = []
	for i: int in indices:
		var s := map.spearmen().man(i)
		if s != null and s.haul is Ram and not out.has(s.haul):
			out.append(s.haul)
	return out


## Sent to `to` (map point), nothing to strike there.
func go(r: Ram, to: Vector2) -> void:
	_aim(r, null, Vector2.INF)
	r.goal = to
	if r.up():
		_set_out(r, to)


func ram_building(r: Ram, b: PlacedBuilding) -> void:
	_aim(r, b, Vector2.INF)


func ram_wall(r: Ram, at: Vector2) -> void:
	_aim(r, null, at)


func ram_nest(r: Ram, n: Nests.Nest) -> void:
	_aim(r, null, Vector2.INF, n)


## Whether it could be sent against `b`.
func can_ram(b: PlacedBuilding) -> bool:
	return map.damage.can_strike(b, true)


## The place in a palisade at `p` it could be sent against (INF: none).
func wall_at(p: Vector2) -> Vector2:
	var s := map.village().palisades.stake_near(p, 1.0)
	return s.p if s != null else Vector2.INF


## The rivals carrying `r` go at the nearest building within `far` (false:
## there is none).
func assail(r: Ram, far := INF) -> bool:
	var best: PlacedBuilding = null
	var best_d := far
	for b in map.village().buildings:
		if not can_ram(b):
			continue
		var d := map.damage.wall_point(b, r.pos).distance_to(r.pos)
		if d < best_d:
			best = b
			best_d = d
	if best == null:
		return false
	ram_building(r, best)
	return true


func _aim(r: Ram, b: PlacedBuilding, wall: Vector2, nest: Nests.Nest = null) -> void:
	r.work = b
	r.nest = nest
	r.wall = wall
	r.through = Vector2.INF
	r.tries = 0
	r.shut.clear()
	r.wait = 0.0
	r.back = 0.0
	r.goal = Vector2.INF
	r.spot = Vector2.INF
	r.path = PackedVector2Array()
	r.path_i = 0
	r.pos += r.dir * r.swing # (called off in the middle of a swing: from where it is)
	r.swing = 0.0
	if r.state == St.RAMMING:
		r.state = St.CARRIED
	if r.up():
		_plan(r)


## Set down where they are, with care; then every man is free, standing there.
func set_down(r: Ram) -> void:
	if not r.up():
		lay_down(r)
		return
	_aim(r, null, Vector2.INF)
	r.state = St.SETTING
	r.moving = false


## Let go of, and it falls; every man free again, standing there. `first`:
## the place of the man who let go first (-1: all at once).
func lay_down(r: Ram, first := -1) -> void:
	if r.state == St.LYING:
		return
	_free(r)
	_drop(r, first)
	r.state = St.LYING
	r.look = 1.0
	_aim(r, null, Vector2.INF)
	laid.emit(r)


## Out of their hands: the end by place `first` goes at once, the other a
## moment later.
func _drop(r: Ram, first: int) -> void:
	r.pos += r.dir * r.swing
	r.swing = 0.0
	r.moving = false
	var up := _raised(r)
	r.lift = 0.0
	r.high = up
	r.fall = Vector2.ZERO
	r.held = Vector2.ZERO
	r.down = maxf(up.x, up.y) < 0.03
	if first >= 0 and first % 3 != 1:
		r.held = Vector2(0.0, 0.16) if first % 3 == 0 else Vector2(0.16, 0.0)


## A bearer (or more) can't go on. Is a free man of theirs at hand for each
## and no enemy near, they step in, and it is taken up again for what it was
## at; else ours go on with it, slower, the rivals' lies there and the rest are
## free to fight.
func _bearer_lost(r: Ram) -> void:
	var gone := range(r.men.size()).filter(func(i: int) -> bool: return not _fit(r.men[i]))
	var subs := _stand_in(r, gone.size())
	if subs.size() < gone.size():
		if not r.ours():
			lay_down(r, r.slots[gone[0]])
			return
		for m: Object in gone.map(func(i: int) -> Object: return r.men[i]):
			if r.men.has(m):
				lose(r, m)
		return
	_drop(r, r.slots[gone[0]])
	if r.state == St.SETTING: # (it was to lie there anyway)
		lay_down(r)
		return
	for k in gone.size():
		var was: Object = r.men[gone[k]]
		if was is Spearmen.Spearman:
			(was as Spearmen.Spearman).haul = null
		else:
			was.haul = null
		r.late.erase(was)
		r.men[gone[k]] = subs[k]
		_hitch(r, subs[k])
		r.mates.erase(subs[k])
	r.state = St.CALLED
	r.late = []
	r.t = 0.0
	r.back = 0.0
	r.through = Vector2.INF
	r.spot = Vector2.INF
	for m: Object in r.men:
		m.goal = Vector2.INF


## `n` free men to step in at `r` (fewer: there are not enough, or an enemy
## is near). Ours: those sent along beside it, still at that, and any with
## no order of the player's to keep; nobody in a fight.
func _stand_in(r: Ram, n: int) -> Array:
	var out: Array = []
	if r.ours():
		if outlaws.fighter_near(r.pos, CLEAR) != null or map.beasts().fighter_near(r.pos, CLEAR) != null:
			return []
		var sp := map.spearmen()
		for i: int in range(sp.count()):
			var s := sp.man(i)
			if r.men.has(s) or s.prey != null or s.pos.distance_to(r.pos) > AT_HAND or free_men([i]).is_empty():
				continue
			if (r.mates.has(s) and r.mates[s] == s.charge) \
					or (s.charge is Spearmen.Post and not s.hold and not s.firm and s.state == Spearmen.St.GUARD):
				out.append(s)
	else:
		if _enemy_of_rivals(r):
			return []
		out = r.band.men.filter(func(o: Outlaws.Outlaw) -> bool:
			return not r.men.has(o) and _can_lend(r, o) and o.pos.distance_to(r.pos) < AT_HAND)
	out = out.filter(func(m: Object) -> bool: return _gets_to(m.pos, r.pos))
	out.sort_custom(func(a: Object, b: Object) -> bool:
		return (a.pos as Vector2).distance_to(r.pos) < (b.pos as Vector2).distance_to(r.pos))
	return out.slice(0, n)


## There is a way from `a` to `b` (not across water or behind a closed wall).
func _gets_to(a: Vector2, b: Vector2) -> bool:
	var way := map.player_paths.path(a, map.player_paths.walkable_position(b))
	return a.distance_to(b) < 2.0 or (not way.is_empty() and way[-1].distance_to(b) < 2.0)


func _enemy_of_rivals(r: Ram) -> bool:
	return map.spearmen().people().values().any(func(p: Vector2) -> bool: return p.distance_to(r.pos) < CLEAR)


## One of the rivals with his hands free, no archer.
func _can_lend(r: Ram, o: Outlaws.Outlaw) -> bool:
	return not r.band.broken and _fit(o) and o.haul == null and not o.archer \
		and o.state in [Outlaws.St.GUARD, Outlaws.St.FIGHT]


func _free(r: Ram) -> void:
	var men := r.men
	r.men = []
	r.slots = []
	r.late = []
	for m: Object in men:
		_undress(m)
		if m is Spearmen.Spearman:
			map.spearmen().unhitch(m)
		else:
			m.haul = null
			m.moving = false
			m.goal = Vector2.INF


# ---------------------------------------------------------------------------
# On the way
# ---------------------------------------------------------------------------

## Where bearer `i` stands now.
func place(r: Ram, i: int) -> Vector2:
	return r.pos + r.dir * (ALONG[i % 3] + r.swing) + r.dir.orthogonal() * lerpf(BESIDE, TUCKED, r.tuck) * (1.0 if i < 3 else -1.0)


func _process(delta: float) -> void:
	if map == null:
		return
	for r in all:
		r.moving = false
		if r.state != St.LYING and r.men.any(func(m: Object) -> bool: return not _fit(m)):
			_bearer_lost(r)
		match r.state:
			St.LYING:
				_lie(r, delta)
			St.CALLED:
				_gather(r, delta)
			St.CARRIED:
				_carry(r, delta)
			St.RAMMING:
				_ram(r, delta)
			St.SETTING:
				_hold(r, delta)
				if r.lift <= 0.0:
					lay_down(r)
		_place(r, delta)
		_picture(r)


func _fit(m: Object) -> bool:
	if m is Spearmen.Spearman:
		return map.spearmen().index_of(m) >= 0 and not (m as Spearmen.Spearman).down
	return outlaws.targetable(m) and not (m as Outlaws.Outlaw).band.broken


## A rivals' ram on the ground: six of the band free of any enemy take it up.
func _lie(r: Ram, delta: float) -> void:
	r.look -= delta
	if r.ours() or r.done or r.look > 0.0:
		return
	r.look = 1.0
	if r.band.broken or _enemy_of_rivals(r):
		return
	var men: Array = r.band.men.filter(func(o: Outlaws.Outlaw) -> bool:
		return _can_lend(r, o) and o.pos.distance_to(r.pos) < CALL)
	if men.size() < MEN:
		return
	men.sort_custom(func(a: Outlaws.Outlaw, b: Outlaws.Outlaw) -> bool:
		return a.pos.distance_to(r.pos) < b.pos.distance_to(r.pos))
	_call_men(r, men.slice(0, MEN))


## Each to his place at it; all there, up it goes.
func _gather(r: Ram, delta: float) -> void:
	var there := true
	r.t += delta
	for i in r.men.size():
		var m: Object = r.men[i]
		var at := map.player_paths.walkable_position(place(r, r.slots[i]))
		m.moving = false
		if (m.pos as Vector2).distance_to(at) <= AT_PLACE:
			_turn(m, r.dir)
			continue
		var there_was := there
		there = false
		var done := false
		if m is Spearmen.Spearman:
			done = map.spearmen().haul_walk(m, at, delta)
		else:
			done = outlaws.haul_walk(m, at, delta)
		if done and (m.pos as Vector2).distance_to(at) < 1.6: # (a tree by it: near enough)
			_put(m, (m.pos as Vector2).move_toward(at, 2.0 * delta))
		elif r.t > SQUEEZE and (m.pos as Vector2).distance_to(place(r, r.slots[i])) < NEAR_IT:
			# (It lies against something, his place cut off from him: he squeezes in.)
			_put(m, (m.pos as Vector2).move_toward(place(r, r.slots[i]), 2.0 * delta))
			there = there_was and (m.pos as Vector2).distance_to(place(r, r.slots[i])) <= AT_PLACE
	if there:
		r.state = St.CARRIED
		if r.work != null or r.nest != null or r.wall.is_finite():
			_plan(r)
		elif r.goal.is_finite():
			_set_out(r, r.goal)
		elif not r.ours():
			assail(r)
	elif r.t > 60.0:
		lay_down(r) # (one can't get to it)


## On the way to `to`, by `via` first (INF: none): the way of its front men.
func _set_out(r: Ram, to: Vector2, via := Vector2.INF) -> void:
	var paths := map.player_paths
	var from := r.front()
	r.path = PackedVector2Array()
	if via.is_finite():
		r.path = paths.path(from, via)
		from = via
	var rest := paths.path(from, paths.walkable_position(to))
	if rest.size() > 1 and rest[0].distance_to(from) < 0.5:
		rest.remove_at(0)
	r.path.append_array(rest)
	r.path = _square_on(r.front(), r.path)
	r.path_i = 1 if r.path.size() > 1 and r.path[0].distance_to(r.front()) < 0.5 else 0
	r.turned = false


## `path` from `from`, led straight through every gate on it: a long trunk
## going through one aslant would sweep its posts.
func _square_on(from: Vector2, path: PackedVector2Array) -> PackedVector2Array:
	if path.is_empty():
		return path
	var box := Rect2(from, Vector2.ZERO)
	for p in path:
		box = box.expand(p)
	var gates := map.village().palisades.gates_in(box.grow(1.0))
	if gates.is_empty():
		return path
	var out := PackedVector2Array()
	var a := from
	for b in path:
		for i in range(0, gates.size(), 2):
			if Geometry2D.segment_intersects_segment(a, b, gates[i], gates[i + 1]) == null:
				continue
			var mid := (gates[i] + gates[i + 1]) * 0.5
			var across := (gates[i + 1] - gates[i]).normalized().orthogonal()
			if across.dot(b - a) < 0.0:
				across = -across
			for far: float in [-LENGTH * 1.4, -LENGTH * 0.7, 0.0, LENGTH * 0.95]:
				if (a if far < 0.0 else b).distance_to(mid) < absf(far) + 0.4 and far != 0.0:
					continue # (it is nearer than that: no going back for it)
				var q := mid + across * far
				if far == 0.0 or (map.player_paths.walkable_position(q).distance_to(q) < 0.3 and not _stake_between(q, mid + across * signf(far) * 0.5).is_finite()):
					out.append(q)
			break
		out.append(b)
		a = b
	return out


## The way to what it is sent against: up before it, the trunk's length off,
## the last of it straight on.
func _plan(r: Ram) -> void:
	r.spot = Vector2.INF
	if not _spot(r):
		return
	var stand := r.spot + r.out * (LENGTH * 0.5 + 0.35)
	var from := r.front()
	# (Off to one side of it: round to before it first, room to come straight.)
	var via := r.spot + r.out * (LENGTH * 0.5 + 0.35 + LEAD + 0.6)
	var off := from - r.spot
	if absf(r.out.angle_to(off)) < 0.35 or off.length() < LENGTH \
			or map.player_paths.walkable_position(via).distance_to(via) > 0.3:
		via = Vector2.INF
	_set_out(r, stand - r.out * LEAD, via)
	if r.through.is_finite() or (r.work == null and r.nest == null):
		return
	# The wall in between - still there where the way ends, or a long way round
	# it: through it.
	var end := r.path[r.path.size() - 1] if not r.path.is_empty() else from
	var long := WalkPaths.distance_along(from, r.path, r.path_i, end)
	var to := stand - r.out * LEAD
	var shut := _stake_between(end, r.spot)
	if not shut.is_finite() and (end.distance_to(to) > 2.5 or long > from.distance_to(to) * 1.6 + 4.0):
		shut = _stake_between(from, r.spot)
	if shut.is_finite():
		r.through = _roomy(r, shut)
		_plan(r)


## Along the wall from its stake at `p`, the place near by with the most room
## to swing before it.
func _roomy(r: Ram, p: Vector2) -> Vector2:
	var was := r.through
	r.through = p
	_spot(r)
	r.through = was
	var best := p
	var low := _room_cost(p, r.out)
	for t: float in [-0.8, 0.8, -1.6, 1.6, -2.4, 2.4]:
		var s := map.village().palisades.stake_near(p + r.out.orthogonal() * t, 0.3)
		if s != null:
			var cost := _room_cost(s.p, r.out) + absf(t)
			if cost < low:
				low = cost
				best = s.p
	return best


## The first stake standing in the straight way from `a` to `b` (INF: none).
func _stake_between(a: Vector2, b: Vector2) -> Vector2:
	var walls := map.village().palisades
	var n := maxi(1, ceili(a.distance_to(b) / 0.2))
	for k in n + 1:
		var s := walls.stake_near(a.lerp(b, float(k) / n), 0.3)
		if s != null:
			return s.p
	return Vector2.INF


## Chooses the place it hits next, and from which side (r.spot, r.out: the
## way out from it). False: nothing left to hit.
func _spot(r: Ram) -> bool:
	if not _mark(r).is_finite():
		return false
	if r.through.is_finite() or r.wall.is_finite():
		# Square on to the line of the stakes, from this side of it.
		r.spot = _mark(r)
		var walls := map.village().palisades
		var line := r.dir.orthogonal()
		var most := 0
		for k in 12:
			var d := Vector2.from_angle(k * PI / 12.0)
			var n := 0
			for t: float in [-1.4, -0.9, -0.45, 0.45, 0.9, 1.4]:
				n += int(walls.stake_near(r.spot + d * t, 0.25) != null)
			if n > most:
				most = n
				line = d
		r.out = line.orthogonal()
		if r.out.dot(r.pos - r.spot) < 0.0:
			r.out = -r.out
		return true
	if r.nest != null:
		# Round all the way: from wherever there is room, the nearest.
		var low := INF
		for k in 16:
			var out := Vector2.from_angle(k * TAU / 16.0)
			var at := r.nest.pos + out * NEST_SKIN
			var cost := _room_cost(at, out, r.shut) + r.front().distance_to(at + out * (LENGTH + 1.0)) + absf(r.dir.angle_to(-out))
			if cost < low:
				low = cost
				r.spot = at
				r.out = out
		return true
	# A building: well inside one of its walls, not a corner; the nearest with
	# room to stand before it and to swing.
	var foot := r.work.footprint
	var best := INF
	for i in foot.size():
		var a := foot[i]
		var b := foot[(i + 1) % foot.size()]
		var len := a.distance_to(b)
		if len < 0.5:
			continue
		var out := (b - a).normalized().orthogonal()
		if Geometry2D.is_point_in_polygon((a + b) * 0.5 + out * 0.1, foot):
			out = -out
		var in_from := minf(0.7, len * 0.4) / len
		var near := clampf((r.front() - a).dot(b - a) / (len * len), in_from, 1.0 - in_from)
		for t: float in [near, 0.5]:
			var at := a.lerp(b, t)
			var cost := _room_cost(at, out, r.shut) + r.front().distance_to(at + out * (LENGTH + 1.0)) + absf(r.dir.angle_to(-out))
			if cost < best:
				best = cost
				r.spot = at
				r.out = out
	return best < INF


## How much stands in the way of six men swinging a trunk at `at`, along `out`.
func _room_cost(at: Vector2, out: Vector2, shut: Array[Vector2] = []) -> float:
	var cost := 0.0
	for way in shut:
		if absf(way.angle_to(out)) < 0.35:
			cost += 100.0
	var y := map.generator.walk_at(at + out * 0.5)
	for k in 6:
		var p := at + out * (0.8 + k * 0.95)
		for side: float in [0.0, BESIDE, -BESIDE]:
			var q := p + out.orthogonal() * side
			if map.player_paths.walkable_position(q).distance_to(q) > 0.35:
				cost += 3.0 if side == 0.0 else 1.0
		if absf(map.generator.walk_at(p) - y) > 0.7:
			cost += 6.0 # (up or down a step of the ground)
	var store := map.town_near(at).storage
	for pile: Storage.Pile in (store._piles if store else []):
		if Geometry2D.get_closest_point_to_segment(pile.pos, at, at + out * 5.5).distance_to(pile.pos) < BESIDE + 0.5:
			cost += 4.0 # (goods lying there)
	return cost


## The point it is to hit next (INF: nothing left to do).
func _mark(r: Ram) -> Vector2:
	if r.through.is_finite():
		return r.through
	if r.wall.is_finite():
		return r.wall
	if r.nest != null and r.nest.alive:
		return r.spot if r.spot.is_finite() else r.nest.pos
	if r.work != null and can_ram(r.work):
		return r.spot if r.spot.is_finite() else map.damage.wall_point(r.work, r.pos)
	return Vector2.INF


func _carry(r: Ram, delta: float) -> void:
	if r.lift < 1.0:
		_hold(r, delta)
		return # (up with it first)
	if r.back > 0.0:
		var by := minf(SPEED * 0.6 * r.share() * delta, r.back)
		var to := r.pos - r.dir * by
		var tail := to - r.dir * LENGTH * 0.5
		r.back -= by
		if map.player_paths.walkable_position(tail).distance_to(tail) < 0.3:
			r.pos = to
			r.moving = true
		else:
			r.back = 0.0
		_hold(r, delta)
		return
	if r.wait > 0.0: # (the wall is still coming down)
		r.wait -= delta
		if r.wait <= 0.0:
			_plan(r)
		_hold(r, delta)
		return
	var target := _mark(r)
	if r.path_i < r.path.size():
		_lead(r, delta)
		_hold(r, delta)
		return
	if target.is_finite():
		var d := target - r.pos
		if d.length() > LENGTH * 0.5 + 2.6:
			# Not close enough (the way there is shut): once more, then no.
			r.tries += 1
			if r.tries % 2 == 0:
				r.shut.append(r.out) # (from another side, then)
			if r.tries > TRIES:
				_aim(r, null, Vector2.INF)
			else:
				_plan(r)
		elif d.length() < LENGTH * 0.5 + 0.08:
			r.back = LENGTH * 0.5 + 0.3 - d.length() # (too close to swing)
			if absf(r.dir.angle_to(d)) > 0.5:
				_turn_to(r, d, delta)
				r.moving = true
		elif absf(r.dir.angle_to(d)) > 0.03:
			_turn_to(r, d, delta)
			r.moving = true
		elif (r.work != null or r.nest != null) and not r.through.is_finite() and _stake_between(r.pos + r.dir * LENGTH * 0.5, target).is_finite():
			r.through = _stake_between(r.pos + r.dir * LENGTH * 0.5, target)
			_plan(r) # (a stake still in the way)
		else:
			r.dir = d.normalized()
			r.room = d.length() - LENGTH * 0.5
			r.state = St.RAMMING
			r.t = 0.0
			r.hit = false
	elif not r.ours() and (r.work != null or r.path.is_empty() or r.path_i >= r.path.size()):
		r.look -= delta
		if r.look <= 0.0:
			r.look = 1.0
			if not assail(r, NEXT):
				set_down(r)
				r.done = true
	_hold(r, delta)


## One step along the way: the front men lead, the tail comes after. What is
## far round to a side it turns to first, where it stands.
func _lead(r: Ram, delta: float) -> void:
	var front := r.front()
	var step := SPEED * r.share() * delta * map.overlay.walk_factor(r.pos)
	while front.distance_to(r.path[r.path_i]) < 0.15 and r.path_i < r.path.size() - 1:
		r.path_i += 1
	var d := r.path[r.path_i] - front
	if d.length() <= maxf(step, 0.05):
		r.path_i += 1
		return
	# (The way as its middle sees it: turning, its front goes round with it.)
	var off := absf(r.dir.angle_to(r.path[r.path_i] - r.pos))
	r.moving = true
	if off > ROUND or (r.turned and off > 0.3):
		r.turned = true
		_turn_to(r, r.path[r.path_i] - r.pos, delta)
		return
	if r.turned: # (its front is elsewhere now: the way from there)
		var to := r.path[r.path.size() - 1]
		r.turned = false
		if r.path_i < r.path.size() - 1:
			var rest := map.player_paths.path(front, r.path[r.path_i])
			rest.append_array(r.path.slice(r.path_i + 1))
			r.path = rest
			r.path_i = 1 if rest.size() > 1 else 0
			if rest.is_empty():
				_set_out(r, to)
			return
	front += d.normalized() * step
	var tail := r.pos - r.dir * LEAD
	_turn_to(r, front - tail, delta)
	r.pos = front - r.dir * LEAD


## Swung back, forward, a blow; again till it is done.
func _ram(r: Ram, delta: float) -> void:
	r.t += delta
	if r.t < DRAW:
		r.swing = -BACK * smoothstep(0.0, 1.0, r.t / (DRAW * 0.85))
	elif r.t < DRAW + THRUST:
		var k := (r.t - DRAW) / THRUST
		r.swing = lerpf(-BACK, r.room, k * k)
	else:
		if not r.hit:
			r.hit = true
			_blow(r)
		# (Thrown back off it at once, then walked back to where they stood.)
		var k := (r.t - DRAW - THRUST) / REST
		r.swing = r.room - minf(k / 0.18, 1.0) * 0.16 - (r.room - 0.16) * smoothstep(0.25, 1.0, k)
	r.moving = r.t < DRAW + THRUST or r.t > DRAW + THRUST + 0.15
	_hold(r, delta)
	if r.t < DRAW + THRUST + REST:
		return
	r.t = 0.0
	r.hit = false
	r.swing = 0.0
	if r.through.is_finite() and _open(r.through):
		r.through = Vector2.INF
		r.spot = Vector2.INF
		r.state = St.CARRIED
		r.wait = CLEARS
	elif r.wall.is_finite() and _open(r.wall):
		r.wall = Vector2.INF
		r.state = St.CARRIED
		r.back = STEP_BACK
	elif not _mark(r).is_finite():
		r.work = null
		r.nest = null
		r.state = St.CARRIED
		r.back = STEP_BACK


func _open(p: Vector2) -> bool:
	return map.village().palisades.stake_near(p, GAP) == null


func _blow(r: Ram) -> void:
	var at := _mark(r)
	if not at.is_finite():
		return
	var sp := map.spearmen()
	var hit := Vector3(at.x, map.generator.walk_at(at) + HELD, at.y)
	r.since = 0.0
	if r.nest != null and not r.through.is_finite():
		map.nests().poke(r.nest, at, NEST_BLOW * r.share())
		chips.burst(hit, -r.dir, 7, RamChips.SLIME, 2.2)
	elif r.work != null and not r.through.is_finite():
		var of: String = map.damage.material_of(r.work.def_id)
		map.damage.strike(r.work, BLOW * r.share(), r.pos, true)
		chips.burst(hit, -r.dir, 5, RamChips.WOOD, 2.2)
		# (Shaken loose above, it comes down along the wall.)
		chips.burst(hit + Vector3.UP * 0.9, -r.dir, 6, RamChips.REED if of == "reed" else RamChips.WOOD, 0.8, 1.1)
	else:
		var walls := map.village().palisades
		walls.jar(at, r.dir)
		for k: float in [0.0, -0.45, 0.45]:
			var p := at + r.dir.orthogonal() * k
			if walls.stake_near(p, GAP) != null:
				walls.butt(p, STAKE_BLOW * r.share(), r.pos)
		walls.rammed = at
		walls.rammed_at = walls._clock
		chips.burst(hit, r.dir, 6, RamChips.WOOD, 2.6, 0.6)
		chips.burst(hit, -r.dir, 4, RamChips.WOOD, 1.6, 0.4)
	for a: float in [-0.7, 0.7]:
		sp.fx.splinters(hit, (-r.dir).rotated(a))
	sp.fx.dust(hit - Vector3.UP * HELD * 0.5)
	sp.struck.emit("ram", at)
	struck.emit(r, at)


func _turn_to(r: Ram, d: Vector2, delta: float) -> void:
	var turn := TURN * r.share() * delta
	r.dir = r.dir.rotated(clampf(r.dir.angle_to(d), -turn, turn))


## The bearers at their places.
func _hold(r: Ram, delta: float) -> void:
	r.tuck_in -= delta
	if r.tuck_in <= 0.0:
		# (Something at their elbows: closer to the trunk.)
		r.tuck_in = 0.15
		var shut := false
		for i in MEN:
			var p := r.pos + r.dir * ALONG[i % 3] + r.dir.orthogonal() * BESIDE * (1.0 if i < 3 else -1.0)
			shut = shut or map.player_paths.walkable_position(p).distance_to(p) > 0.25
		r.pressed = 1.0 if shut else 0.0
	r.tuck = move_toward(r.tuck, r.pressed, delta * 3.0)
	for i in r.men.size():
		var m: Object = r.men[i]
		if r.late.has(m):
			if come_up(m, place(r, r.slots[i]), delta):
				r.late.erase(m)
			continue
		_put(m, (m.pos as Vector2).move_toward(place(r, r.slots[i]), 14.0 * delta))
		m.moving = r.moving


func _put(m: Object, p: Vector2) -> void:
	if m is Spearmen.Spearman:
		map.spearmen().haul_put(m, p)
	else:
		m.pos = p


func _turn(m: Object, dir: Vector2) -> void:
	if m is Spearmen.Spearman:
		map.spearmen()._face(m, dir)
	else:
		outlaws._face(m, dir)


# ---------------------------------------------------------------------------
# Picking, drawing
# ---------------------------------------------------------------------------

## Its card, while it is selected (Spearmen.describe).
func card(r: Ram) -> Dictionary:
	var text := "Right-click a building, a palisade or a nest to ram it, the trunk to lay it down."
	if r.state == St.CALLED:
		text = "Its bearers are on the way."
	elif r.state == St.RAMMING:
		text = "Swinging the ram!"
	elif r.men.size() < MEN:
		text = "Slower and weaker with %d men. Select soldiers and right-click it to send them." % r.men.size()
	return {"name": "Battering Ram", "job": "%d of %d men" % [r.men.size(), MEN], "text": text}


## The ram under screen point `p` (null: none).
func pick(p: Vector2, cam: Camera3D) -> Ram:
	for r in all:
		if not r.node.visible or not r.ours():
			continue
		var a := cam.unproject_position(r.node.global_position + _v(r.dir) * LENGTH * 0.5)
		var b := cam.unproject_position(r.node.global_position - _v(r.dir) * LENGTH * 0.5)
		var wide := cam.unproject_position(r.node.global_position + cam.global_basis.y * RADIUS * 1.5) \
			.distance_to(cam.unproject_position(r.node.global_position))
		if Geometry2D.get_closest_point_to_segment(p, a, b).distance_to(p) <= maxf(wide, 5.0):
			return r
	return null


static func _v(d: Vector2) -> Vector3:
	return Vector3(d.x, 0.0, d.y)


## How high its two ends (x: the front) are held over where they lie.
func _raised(r: Ram) -> Vector2:
	var ends := Vector2.ZERO
	for i in 2:
		# (The men bend and take hold; one heave to the knees, one to the hips,
		# the front a little before the tail.)
		var k := clampf((r.lift - 0.3 - 0.06 * i) / 0.64, 0.0, 1.0)
		ends[i] = 0.45 * smoothstep(0.0, 0.4, k) + 0.55 * smoothstep(0.55, 1.0, k)
	return ends * (HELD - REST_Y)


## How high the middle line of a trunk lying at `mid`, its head to `dir`, is
## at 0.35 of its length ahead (x) and behind (y): on the highest bump under
## it, never sunk into one.
static func rest(gen: LandGenerator, mid: Vector2, dir: Vector2) -> Vector2:
	var half := dir * LENGTH * 0.35
	var ys := Vector2(gen.walk_at(mid + half), gen.walk_at(mid - half))
	var over := 0.0
	for i in 13:
		var t := -1.35 + 0.225 * i # (from past the tail to past the head)
		over = maxf(over, gen.walk_at(mid + half * t) - lerpf(ys.y, ys.x, t * 0.5 + 0.5))
	return ys + Vector2.ONE * (REST_Y + over)


func _place(r: Ram, delta: float) -> void:
	if r.up():
		r.lift = move_toward(r.lift, 1.0, delta / LIFT)
	elif r.state == St.SETTING:
		r.lift = move_toward(r.lift, 0.0, delta / SET)
	var ends := _raised(r)
	if r.lift <= 0.0:
		_fall(r, delta)
		ends = r.high
	else:
		r.down = false
	r.since += delta
	var gen := map.generator
	var side := r.dir.orthogonal()
	# The men's tread: by the way their places go, backwards when they do.
	var mine := r.pos + r.dir * r.swing + side * BESIDE
	if r.last.is_finite():
		var by := mine - r.last
		r.tread = fposmod(r.tread + by.length() * TREAD * (-1.0 if by.dot(r.dir) < -0.3 * by.length() else 1.0), 4.0)
	r.last = mine
	var sway := 0.0
	if r.lift >= 1.0:
		# It dips with every step, the ends in turn, and swings from side to side.
		ends.x += sin(r.tread * PI) * 0.03
		ends.y += sin(r.tread * PI + 1.3) * 0.03
		sway = sin(r.tread * PI * 0.5) * 0.035
		if r.state == St.RAMMING:
			# Hung back it rises behind; thrown forward, the head comes up.
			ends += Vector2(0.04, 0.13) * clampf(-r.swing / BACK, 0.0, 1.0)
		if r.since < 0.8: # (it shudders)
			var j := exp(-6.0 * r.since) * cos(r.since * 38.0) * 0.11
			ends += Vector2(j, -j * 0.7)
	var mid := r.pos + r.dir * r.swing + side * sway
	var head := mid + r.dir * LENGTH * 0.35
	var tail := mid - r.dir * LENGTH * 0.35
	var ys := rest(gen, mid, r.dir)
	var a := Vector3(head.x, lerpf(ys.x, gen.walk_at(head) + REST_Y, clampf(ends.x / (HELD - REST_Y), 0.0, 1.0)) + ends.x, head.y)
	var b := Vector3(tail.x, lerpf(ys.y, gen.walk_at(tail) + REST_Y, clampf(ends.y / (HELD - REST_Y), 0.0, 1.0)) + ends.y, tail.y)
	var c := (a + b) * 0.5
	r.mark.position = c
	var cam := get_viewport().get_camera_3d()
	if cam:
		c -= cam.global_basis.z * BEHIND * clampf((ends.x + ends.y) / (HELD - REST_Y), 0.0, 1.0)
	r.node.look_at_from_position(c, c + (a - b), Vector3.UP, true)
	r.node.rotate_object_local(Vector3.BACK, sway * 1.6)
	r.node.visible = r.ours() or not outlaws.seen.is_valid() or bool(outlaws.seen.call(r.pos))


## Let go of: each end falls as it is let go, and bounces once.
func _fall(r: Ram, delta: float) -> void:
	if r.down:
		r.high = Vector2.ZERO
		return
	var lie := true
	for i in 2:
		if r.held[i] > 0.0:
			r.held[i] -= delta
			lie = false
			continue
		r.fall[i] -= 9.8 * delta
		r.high[i] += r.fall[i] * delta
		if r.high[i] > 0.0:
			lie = false
			continue
		r.high[i] = 0.0
		if r.fall[i] < -0.9:
			r.fall[i] *= -0.3
			lie = false
			var p := r.pos + r.dir * LENGTH * (0.35 if i == 0 else -0.35)
			map.spearmen().fx.dust(Vector3(p.x, map.generator.walk_at(p), p.y))
			map.spearmen().struck.emit("thud", p)
		else:
			r.fall[i] = 0.0
	r.down = lie


# ---------------------------------------------------------------------------
# The bearers' pictures (RamPoses)
# ---------------------------------------------------------------------------

## Their hands on the trunk: over the picture and the torch they have on
## their own (drawn this frame before: Spearmen, Outlaws).
func _picture(r: Ram) -> void:
	r.torch.visible = false
	var cam := get_viewport().get_camera_3d()
	if cam == null or r.state == St.LYING:
		return
	var right := Vector2(cam.global_basis.x.x, cam.global_basis.x.z)
	var near := Vector2(cam.global_basis.z.x, cam.global_basis.z.z).normalized()
	var way := r.dir.dot(right)
	var steep := absf(way) < STEEP
	var act := -1
	var push := 0.0 # (pixels along the trunk)
	if r.state == St.CALLED:
		act = RamPoses.Act.RISE
	elif r.lift < 1.0:
		act = RamPoses.Act.STOOP if r.lift < 0.36 else RamPoses.Act.RISE if r.lift < 0.72 else -1
	elif r.state == St.RAMMING:
		if r.t < DRAW:
			if r.t > DRAW * 0.62:
				act = RamPoses.Act.BACK
				push = -1.0
		elif r.t < DRAW + THRUST + 0.14:
			act = RamPoses.Act.THRUST
			push = 1.0 if r.hit else 2.0
		elif r.t < DRAW + THRUST + 0.34:
			act = RamPoses.Act.BACK
			push = -1.0
	var lean := FightMotion.on_screen(r.dir, cam) * push
	for i in r.men.size():
		var m: Object = r.men[i]
		var at := r.slots[i]
		if r.late.has(m) or r.state == St.CALLED and (m.moving or (m.pos as Vector2).distance_to(place(r, at)) > 1.0):
			continue # (on his way to it)
		var sprite: Sprite3D = m.sprite
		var side := r.dir.orthogonal() * (1.0 if at < 3 else -1.0)
		var row := RamPoses.UP if side.dot(near) > 0.25 and not steep else RamPoses.DOWN
		# (Seen end on, they turn to the trunk between them.)
		sprite.flip_h = side.dot(right) > 0.0 if steep else way < 0.0
		sprite.texture = _sheet_of(m)
		if act >= 0 and not (steep and act >= RamPoses.Act.BACK):
			sprite.frame = (row + 1) * Spearmen.FRAMES + act
		elif steep and act >= 0:
			sprite.frame = row * Spearmen.FRAMES + (1 if act == RamPoses.Act.BACK else 3)
		else:
			# (The two sides step in turn; standing, feet together.)
			sprite.frame = row * Spearmen.FRAMES + ((int(r.tread) + (0 if at < 3 else 2)) % 4 if r.moving else 0)
		sprite.offset += lean.round()
		_torch(r, m, cam)


## Their hands are full: one torch for all, on the trunk.
func _torch(r: Ram, m: Object, cam: Camera3D) -> void:
	var flame: CPUParticles3D = m.flame
	if flame == null or not flame.visible:
		return
	if r.torch.visible:
		flame.visible = false
		flame.emitting = false
		m.light.visible = false
		return
	r.torch.visible = true
	flame.position = r.node.to_global(r.torch.position + Vector3.UP * TORCH_H * 0.5) + cam.global_basis.z * 0.08
	# (Well over the trunk, and dim: it is not to glow.)
	m.light.position = flame.position + Vector3(0.0, 1.1, 0.0)
	m.light.light_energy *= 0.5


func _sheet_of(m: Object) -> Texture2D:
	var sp := map.spearmen()
	if m is Spearmen.Spearman:
		var s := m as Spearmen.Spearman
		var body := Spearmen.SHEET if s.look == "" else Spearmen.LOOK % (Spearmen.SHIELD_LOOK if s.look == Spearmen.BARE_LOOK else s.look)
		return RamPoses.sheet((sp._looks.get(s.look, [sp._sheet]) as Array)[0], body, sp._fw, sp._fh, sp._feet, s.shield, false)
	var arm := Spearmen.arm_of(m)
	var sh := sp.rival_sheet(arm)
	return RamPoses.sheet(sh[0], RIVAL_BODY.get(arm, Spearmen.SHEET), sp._fw, sp._fh, sp._feet, (m as Outlaws.Outlaw).shield, true)


## His own sheet again.
func _undress(m: Object) -> void:
	if not is_instance_valid(m.sprite):
		return
	var sp := map.spearmen()
	if m is Spearmen.Spearman:
		m.sprite.texture = (sp._looks.get(m.look, [sp._sheet]) as Array)[0]
	else:
		m.sprite.texture = (m.sprite.get_meta("sheet") as Array)[0]


## A ram being made (CraftSteps), `share` of the work done: the felled trunk
## with its boughs, those cut off one after the other, then the bars set. At
## the end it is the very ram.
static func in_making() -> Node3D:
	var n := _build()
	var k := 0
	for s: Array in BOUGHS:
		var bough := MeshInstance3D.new()
		var c := CylinderMesh.new()
		c.top_radius = 0.035
		c.bottom_radius = 0.075
		c.height = 0.95
		c.radial_segments = 5
		bough.name = "Bough%d" % k
		bough.mesh = c
		bough.material_override = _plain(Color("5e4128"))
		var out := Vector3(sin(float(s[1])), cos(float(s[1])), 0.0)
		var along := (out + Vector3(0, 0, -0.55)).normalized()
		bough.basis = Basis(Quaternion(Vector3.UP, along))
		bough.position = out * RADIUS * 0.8 + Vector3(0, 0, s[0]) + along * 0.45
		n.add_child(bough)
		k += 1
	return n


static func show_making(n: Node3D, share: float) -> void:
	for k in BOUGHS.size():
		(n.get_node("Bough%d" % k) as Node3D).visible = share < 0.45 * (k + 1) / BOUGHS.size()
	for k in ALONG.size():
		(n.get_node("Bar%d" % k) as Node3D).visible = share >= 0.8 + 0.2 * (k + 0.5) / ALONG.size()


## The trunk along +Z, blunt at the front; three crossbars to carry it by.
static func _build() -> Node3D:
	if _mesh == null:
		var c := CylinderMesh.new()
		c.top_radius = RADIUS * 1.12
		c.bottom_radius = RADIUS * 0.9
		c.height = LENGTH
		c.radial_segments = 9
		c.rings = 1
		c.cap_top = false
		c.cap_bottom = false
		_mesh = c
		var box := BoxMesh.new()
		box.size = Vector3(BESIDE * 2.0 + 0.1, 0.08, 0.08)
		_bars = box
	var n := Node3D.new()
	var trunk := MeshInstance3D.new()
	trunk.mesh = _mesh
	trunk.material_override = _bark()
	trunk.rotation.x = PI * 0.5
	n.add_child(trunk)
	for end: float in [1.0, -1.0]:
		var cap := CylinderMesh.new()
		cap.top_radius = RADIUS * (1.12 if end > 0.0 else 0.9)
		cap.bottom_radius = cap.top_radius
		cap.height = 0.03
		cap.radial_segments = 9
		var mi := MeshInstance3D.new()
		mi.mesh = cap
		mi.material_override = _plain(Color("c09a62"))
		mi.rotation.x = PI * 0.5
		mi.position.z = end * LENGTH * 0.5
		n.add_child(mi)
		var core := mi.duplicate() as MeshInstance3D # (the heartwood)
		var small := cap.duplicate() as CylinderMesh
		small.top_radius *= 0.5
		small.bottom_radius *= 0.5
		small.height = 0.045
		core.mesh = small
		core.material_override = _plain(Color("94683c"))
		n.add_child(core)
	for z in ALONG:
		var bar := MeshInstance3D.new()
		bar.name = "Bar%d" % ALONG.find(z)
		bar.mesh = _bars
		bar.material_override = _plain(Color("8a5e36"))
		bar.position = Vector3(0.0, -RADIUS * 0.75, z)
		n.add_child(bar)
	for s: Array in [[0.7, 0.5, 0.9], [-0.75, -0.6, 0.75], [-1.9, 0.35, 0.6]]: # (stubs of its branches)
		var stub := MeshInstance3D.new()
		var c := CylinderMesh.new()
		c.top_radius = 0.045
		c.bottom_radius = 0.075
		c.height = 0.26
		c.radial_segments = 5
		stub.mesh = c
		stub.material_override = _plain(Color("5e4128"))
		stub.position = Vector3(sin(float(s[1])) * RADIUS, cos(float(s[1])) * RADIUS, s[0])
		stub.rotation = Vector3(0.35, 0.0, -float(s[1]))
		n.add_child(stub)
	# (By night one torch, stuck on it: their hands are full.)
	var torch := MeshInstance3D.new()
	torch.name = "Torch"
	var stick := BoxMesh.new()
	stick.size = Vector3(0.05, TORCH_H, 0.05)
	torch.mesh = stick
	torch.material_override = _plain(Spearmen.STICK)
	torch.position = Vector3(0.0, RADIUS + TORCH_H * 0.5 - 0.03, 0.7)
	torch.visible = false
	n.add_child(torch)
	return n


static func _plain(c: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = 1.0
	m.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
	return m


## Bark: long broken furrows down the trunk, in hard texels.
static func _bark() -> StandardMaterial3D:
	var img := Image.create_empty(18, 40, false, Image.FORMAT_RGB8)
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	img.fill(Color("6e4c30"))
	for x in 18:
		var y := 0
		while y < 40:
			var n := rng.randi_range(2, 7)
			var c := Color(["4a3222", "5e4128", "6e4c30", "85603c"][rng.randi() % 4])
			for k in n:
				if y + k < 40:
					img.set_pixel(x, y + k, c)
			y += n
	var m := _plain(Color.WHITE)
	m.albedo_texture = ImageTexture.create_from_image(img)
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	return m
