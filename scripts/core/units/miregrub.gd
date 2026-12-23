extends Node3D
## Miregrubs (Chapter II): small worms of the mire that eat the dead and grow
## longer with it. All of them live in this one node (a kind of Beasts).
##
## What they want: the dead. One smells a body from SMELL off, day or night,
## crawls there and eats (a body takes EAT_TIME s for one of them, less for
## several, at most SHARE) - the body fades away bit by bit. Half a body makes
## it a segment longer, up to MAX_LEN. With nothing to eat it creeps about the
## mire by its hole, or digs in there for a while.
##
## The downed are not dead (Villagers: they lie till dawn, and can be carried
## home): no grub ever touches them. It smells them all right, and waits for
## them in a ring (WATCH_DIST) - a sign that somebody lies there. Waiting, it
## gives way to anyone who comes: it never bites one who fetches them.
##
## It never starts a fight (the user, 2026-12-21: "make little worms don't
## fight but crawl away", then "only fight back when attacked"): someone
## within FEAR and it turns and crawls off to its hole and digs in - cornered
## too. Struck, it fights back against whoever struck it (`foe`): rears up and
## bites them (no warning) while they stay within reach; once they step back
## (ANGER s without a blow) it lets them be. Badly hurt (PANIC of its health),
## it flees after all.
##
## Palisades stop it, gates too (Palisades.crosses): what lies behind one is
## safe. It keeps out of the big fire's light (Monsters._fire_lit) as the
## Stingers do, and doesn't mind torches (a placeholder: fire is undecided).
##
## In the circle no beast bears (Land.ward) it rears up, jaws open, shrinks
## back the way it came and flees; burnt, it keeps out for a while.
##
## Look: a head and a row of segments following its trail, the sheet's cells
## (tools/miregrub_sheet.py) drawn as one MultiMesh for all of them. At night
## the spots on its back glow faintly.
##
## Mornings (Splintered Bog only; the user, 2026-12-21: "worms should also
## come at daylight for the bodies to swallow them, bodies of both humans and
## badgehorns"): the dead lie where they fell (everywhere; they decay over
## days, FightFx.decay) - sooner only grubs take them. By day (MORNING to
## EVENING) one comes up out of the nearest mire for every body lying there
## (two for a Badgehorn's), one after another, crawls to it however far
## (VISIT_NOSE), swallows it and crawls back to dig in where it came up:
## gone. Their fear, biting, the palisades, the circle and the fire's light
## as above. Nobody comes by night.
##
## Folk call out at them (the user, 2026-12-21: "we need some feedback from
## the villagers to the small worms"): see _barks.
##
## Elsewhere nothing puts them on a map: spawn() does (a level's, or the
## console's `grubs` and `grubfood`).

const Palisade := preload("res://scripts/core/village/palisades.gd")
const SHEET := preload("res://sprites/characters/miregrub_spritesheet.png")
const SHADER := preload("res://shaders/miregrub.gdshader")
const CELL := 13
const COLS := 8
const ROWS := 9

## Its length in segments, the head one of them: newly come, when it is long
## (it stands its ground), full grown. (From GROWN on it is drawn biggest.)
const START_LEN := 5
const LONG := 8
const GROWN := 12
const MAX_LEN := 15
## Segments it grows for a whole body.
const GROWTH := 2.0
## Health for each segment (a spearman's thrust takes 4, the lord's blow 5).
const HEALTH_PER := 2.0
## Below this share of its health a long one flees too.
const PANIC := 0.35
const PANIC_TIME := 8.0

## Crawling, fleeing (map units per second; people walk about 2-3).
const SPEED := 1.4
const FLEE_SPEED := 2.4
## Going into its hole (it can be struck till it is two thirds in).
const DIG_SPEED := 1.0
const SMELL := 22.0
## A body: seconds one grub takes for it, how many share one.
const EAT_TIME := 16.0
const SHARE := 3
## The ring it waits in round someone downed.
const WATCH_DIST := 3.0

## Someone this near frightens it: a young one; a long one.
const FEAR := 3.2
const FEAR_LONG := 2.5
## Calm again with nobody this near (times its fear), for this long.
const CALM_DIST := 1.6
const CALM_TIME := 2.0
## A long one's warning (s); whom it bites after that; how far a bite
## reaches; seconds between bites.
const WARN := 1.2
const BITE_ZONE := 1.9
const BITE_REACH := 2.1
const BITE_COOLDOWN := 1.4
## A young one snaps at someone this near while it flees.
const CORNERED := 0.9
## Struck: how long (s) it stays after whoever struck it, a blow renewing it.
const ANGER := 5.0
const SNAP_REACH := 1.1
## A bite's damage: the shortest's, the longest's (villagers have 10, a
## spearman 20, the lord 40). Its time, and when in it the jaws close.
const DAMAGE := Vector2(2.0, 4.0)
const BITE_TIME := 0.4
const BITE_AT := 0.16

## Its hole: the mire nearest to where it came from, at most this far (else
## right there). How far it creeps about round it; seconds it lies still.
const HOME_REACH := 70.0
const HOME_ROAM := 3.5
const REST := Vector2(2.0, 6.0)
## Idle it digs in this often instead of creeping on; seconds down there.
const DIG_SHARE := 0.35
const DUG_IN := Vector2(6.0, 14.0)

## Drawing, in art pixels: from segment to segment (by size), how deep it
## goes digging in, how high the raised front is (head first), the lunge.
const GAP_PX: Array[float] = [2.9, 3.4, 4.0]
const RADIUS_PX: Array[float] = [2.1, 2.6, 3.1]
const DEEP_PX := 12.0
const REAR_PX: Array[float] = [11.0, 8.0, 5.0, 2.0]
const LUNGE_PX := 9.0
## Its trail: a point every so far (map units).
const TRAIL_STEP := 0.06
## Thrown back by Land.ward: shrinking back so long, so fast.
const RECOIL_TIME := 0.8
const RECOIL_SPEED := 3.2
## Seconds between its looks around (for people; for the dead).
const LOOK := 0.12
const SNIFF := 0.5
## A body it can't get to: it tries again after this long.
const RETRY := 8.0

## Mornings (see the top): the hours they come, how far they go for a body,
## how many may be out for it at once, the seconds between one and the next
## coming up, how long they are (segments), how far from the mire's middle
## they may come up.
const MORNING := 0.30
const EVENING := 0.66
const VISIT_NOSE := 150.0
const VISITORS := 10
const VISIT_GAP := Vector2(2.0, 5.0)
const VISIT_LEN := Vector2i(5, 9)
const VISIT_LOOK := 6.0

enum St { IDLE, WALK, GO, EAT, WATCH, REAR, BITE, FLEE, DIG, DUG, EMERGE, DIE, RECOIL }


class Grub:
	var state: int = St.IDLE
	var t := 0.0
	var wait := 0.0
	var pos := Vector2.ZERO
	var home := Vector2.ZERO
	var length := START_LEN
	## Grown so far toward the next segment (0..1).
	var fed := 0.0
	var health := 0.0
	var tint := Color.WHITE
	## Way it looks (map).
	var dir := Vector2.RIGHT
	var path := PackedVector2Array()
	var path_i := 0
	## Where its body went: x, height, z - the newest last; and how far the
	## head is past the newest.
	var trail: Array[Vector3] = []
	var over := 0.0
	## 0 on the ground, 1 all the way under.
	var sink := 0.0
	## Its front raised (0..1); the bite's lunge (0..1), at whom.
	var rear := 0.0
	var lunge := 0.0
	var victim: Object
	## Who struck it: the one it fights back against (null: none), and for
	## how long still (s, ANGER from each blow).
	var foe: Object
	var angry := 0.0
	var bit := false
	var cooldown := 0.0
	var panic := 0.0
	## Thrown back by Land.ward: it keeps out so long.
	var burnt := 0.0
	var calm := 0.0
	var flash := 0.0
	var crawl := 0.0
	## What it goes for or eats; its place there.
	var meal: Meal
	var slot := 0
	var look := 0.0
	var sniff := 0.0
	## Meals it can't get to -> when it tries again.
	var barred := {}
	## The nearest person (null: none), where, how far.
	var near: Object
	var near_at := Vector2.ZERO
	var near_d := INF
	var bar: Sprite3D
	## This frame's segments on the map (hits, clicks), head first.
	var body: Array[Vector3] = []
	## Come by day for the dead (mornings): goes back down its hole after.
	var visitor := false


## Someone lying there: dead, or only downed (then nobody's meal).
class Meal:
	var ref: Object
	var pos := Vector2.ZERO
	var dead := true
	var sprite: Sprite3D
	var left := 1.0
	var eaters: Array[Grub] = []
	## How many men's worth it is (a Badgehorn about two): longer to eat,
	## more to grow by.
	var size := 1.0


## A body laid out by the console (grubfood).
class Stranger:
	var sprite: Sprite3D
	var pos := Vector2.ZERO


var level: Chapter1
var map: Land
var _grubs: Array[Grub] = []
## Who lies about: ref (an outlaw, FightFx.Fallen, Stranger, villager) -> Meal.
var _meals := {}
var _strangers: Array[Stranger] = []
var _people := {}
var _scan := 0.0
var _look_in := 0.0
## The one thinking now is still burnt by Land.ward: it keeps out.
var _shut := false
var _clock := 0.0
var _mm: MultiMesh
var _mat: ShaderMaterial
var _rng := RandomNumberGenerator.new()
## Mornings on this map (Splintered Bog): the dead stay, grubs come by day.
var mornings := false
## Mornings: seconds to the next look for the dead; grubs still to come up
## ([seconds, where, meal ref]); the dead one was sent for (ref -> when to
## try again if none could get there).
var _visit_look := 0.0
var _coming: Array = []
var _sent := {}
## Villagers lying downed, as they look (worker -> [their folk, a copy of
## their figure's look, where]): one that dies there stays as a body (mornings).


func setup(p_level: Chapter1) -> void:
	level = p_level
	map = level.map
	_rng.randomize()
	_build_mesh()
	map.beasts().add(self)
	map.generated.connect(func(_s: Dictionary) -> void: clear())
	_add_commands()
	mornings = map.settings.map_type == LandSettings.MapType.ROCKY_HIGHLANDS


func clear() -> void:
	for g in _grubs:
		if g.bar:
			g.bar.queue_free()
	for s in _strangers:
		s.sprite.queue_free()
	_grubs.clear()
	_strangers.clear()
	_meals.clear()
	_coming.clear()
	_sent.clear()


## A grub at `at` (map position), `length` segments long, come up out of the
## ground there (`up`: already lying there).
func spawn(at: Vector2, length := START_LEN, up := false) -> Grub:
	var g := Grub.new()
	g.pos = map.player_paths.walkable_position(at)
	g.home = _mire_near(g.pos)
	g.length = clampi(length, 3, MAX_LEN)
	g.health = _max_health(g)
	g.dir = Vector2.from_angle(_rng.randf() * TAU)
	g.look = _rng.randf() * LOOK
	g.sniff = _rng.randf() * SNIFF
	var v := _rng.randf_range(0.86, 1.0)
	g.tint = Color(v, v * _rng.randf_range(0.93, 1.0), v * _rng.randf_range(0.88, 1.0))
	_lay_trail(g, not up)
	_grubs.append(g)
	if up:
		_rest(g)
	else:
		_set_state(g, St.EMERGE)
		_churn(g.pos)
	return g


## One come up at `from` that crawls for `to` - for a story (as Monsters.send).
func send(from: Vector2, to: Vector2, length := START_LEN) -> Grub:
	var g := spawn(from, length, true)
	if _set_out(g, to):
		_set_state(g, St.WALK)
	return g


## Off to its hole and down, without a rest on the way (a story's).
func leave(g: Grub) -> void:
	if not _grubs.has(g) or g.state in [St.DIG, St.DUG, St.DIE]:
		return
	g.panic = 60.0
	if g.state != St.FLEE:
		_flee(g, map.ward.middle)


## It is gone (a story's, once nobody sees it).
func drop(g: Grub) -> void:
	_leave_meal(g)
	if g.bar:
		g.bar.queue_free()
	_grubs.erase(g)


# ---------------------------------------------------------------------------
# As one of the Beasts
# ---------------------------------------------------------------------------

func owns(o: Object) -> bool:
	return o is Grub


func alive(o: Object) -> bool:
	return o is Grub and _grubs.has(o) and (o as Grub).state not in [St.DIE, St.DUG] and _above(o) > 0.35


## Only those biting back: nobody goes at one that merely eats.
func fighters() -> Array:
	return _grubs.filter(func(g: Grub) -> bool: return g.state == St.BITE)


## How much of it is above the ground (0..1; digging in or coming out, part
## of it is).
static func _above(g: Grub) -> float:
	match g.state:
		St.DIG:
			return clampf(1.0 - (g.t - 0.3) * DIG_SPEED / _body_length(g), 0.0, 1.0)
		St.EMERGE:
			return clampf((g.t - 0.3) * SPEED / _body_length(g), 0.0, 1.0)
		St.DUG:
			return 0.0
	return 1.0


## Its neck, or rather the bit behind its head (digging in: what still
## sticks out).
func body_position(o: Object) -> Vector3:
	var g := o as Grub
	if g.state == St.DIG and not g.body.is_empty():
		return g.body[mini(roundi((1.0 - _above(g) * 0.5) * g.length), g.body.size() - 1)]
	if g.body.size() > 1:
		return g.body[1]
	return Vector3(g.pos.x, map.generator.walk_at(g.pos) + _px(3.0), g.pos.y)


func girth(_o: Object) -> float:
	return 0.15


func hurt(o: Object, amount: float, from: Vector2, _by: Object = null) -> void:
	var g := o as Grub
	if not alive(g):
		return
	g.health -= amount
	g.flash = FightMotion.FLASH
	(level.audio as AudioManager).hit_at(g.pos)
	if g.health <= 0.0:
		_leave_meal(g)
		_set_state(g, St.DIE)
		return
	g.look = 0.0
	var by: Object = _by if _by != null and _people.has(_by) else null
	if by == null and g.near_d < BITE_REACH * 1.5:
		by = g.near # (an arrow's, or not named: the one at hand)
	if by == null or g.health < _max_health(g) * PANIC or g.state in [St.DIG, St.DUG, St.RECOIL]:
		g.panic = PANIC_TIME
		g.foe = null
		_flee(g, from)
		return
	g.foe = by
	g.angry = ANGER
	g.panic = 0.0
	if g.state not in [St.REAR, St.BITE]:
		_leave_meal(g)
		# It doesn't warn anyone who struck it first.
		_set_state(g, St.REAR)
		g.t = WARN


func pick(p: Vector2, cam: Camera3D) -> Object:
	var best: Grub = null
	var best_d := UnitPicking.SLACK
	for g in _grubs:
		if not alive(g) or not _in_sight(g):
			continue
		for b in g.body:
			var r := cam.unproject_position(b + cam.global_basis.x * _px(3.0)).distance_to(cam.unproject_position(b))
			var d := cam.unproject_position(b).distance_to(p) - r
			if d < best_d:
				best = g
				best_d = d
	return best


# ---------------------------------------------------------------------------
# What it does
# ---------------------------------------------------------------------------

func _process(delta: float) -> void:
	if map == null:
		return
	if mornings:
		_mornings(delta)
	_bark_now(delta)
	if _grubs.is_empty():
		_mm.visible_instance_count = 0
		return
	_clock += delta
	_look_in -= delta
	if _look_in <= 0.0:
		_look_in = LOOK
		_people = map.beasts().people()
	_scan -= delta
	if _scan <= 0.0:
		_scan = SNIFF
		_find_meals()
	for g: Grub in _grubs.duplicate():
		g.burnt = maxf(g.burnt - delta, 0.0)
		_shut = g.burnt > 0.0
		_think(g, delta)
		if not _shut and map.ward.has(g.pos, map.ward.DEEP) and g.state not in [St.DIG, St.DUG, St.DIE]:
			_throw_back(g)
		_shut = false
	for m: Meal in _meals.values():
		_fade_meal(m)
	_draw()


func _think(g: Grub, delta: float) -> void:
	g.t += delta
	g.cooldown -= delta
	g.panic = maxf(g.panic - delta, 0.0)
	g.angry = maxf(g.angry - delta, 0.0)
	g.flash = maxf(g.flash - delta, 0.0)
	g.look -= delta
	if g.look <= 0.0:
		g.look = LOOK
		_look_round(g)
	g.rear = move_toward(g.rear, 1.0 if g.state in [St.REAR, St.BITE] and _bold(g) or g.state == St.RECOIL else 0.0,
			delta * (9.0 if g.state == St.RECOIL else 4.0))
	if g.state != St.BITE:
		g.lunge = move_toward(g.lunge, 0.0, delta * 6.0)
	if g.state in [St.IDLE, St.WALK, St.GO, St.EAT, St.WATCH] and g.near_d < _fear(g):
		if _bold(g):
			_leave_meal(g)
			_set_state(g, St.REAR) # (struck: it faces them)
		else:
			_flee(g, g.near_at)
	match g.state:
		St.IDLE:
			if not _seek(g, delta) and g.t >= g.wait:
				_potter(g)
		St.WALK:
			if not _seek(g, delta) and _crawl(g, SPEED * (0.9 if g.visitor else 0.6), delta):
				_rest(g)
		St.GO:
			if not _meal_good(g):
				_rest(g)
			elif _crawl(g, SPEED, delta):
				_set_state(g, St.EAT if g.meal.dead else St.WATCH)
		St.EAT:
			_eat(g, delta)
		St.WATCH:
			_turn(g, g.meal.pos - g.pos if g.meal else g.dir, delta)
			if not _meal_good(g):
				_rest(g)
			else:
				_seek(g, delta, true) # (someone dead near by: rather them)
		St.REAR:
			_stand_up_to(g, delta)
		St.BITE:
			_bite(g, delta)
		St.FLEE:
			_run(g, delta)
		St.DIG:
			_feed(g, DIG_SPEED * delta)
			g.sink = minf(g.sink + delta * 3.0, 1.0)
			if g.t > 0.4 + _body_length(g) / DIG_SPEED:
				_set_state(g, St.DUG)
				g.wait = _rng.randf_range(DUG_IN.x, DUG_IN.y)
				if g.visitor and g.pos.distance_to(g.home) < 1.5 and not _smells(g):
					drop(g) # (gone back into the mire)
					return
		St.DUG:
			if (g.t >= g.wait or (g.t > 2.0 and g.panic <= 0.0 and _smells(g))) and g.near_d > _fear(g) * CALM_DIST:
				g.health = minf(g.health + _max_health(g) * 0.5, _max_health(g))
				g.panic = 0.0
				g.dir = Vector2.from_angle(_rng.randf() * TAU)
				_lay_trail(g, true)
				_set_state(g, St.EMERGE)
				_churn(g.pos)
		St.EMERGE:
			g.sink = maxf(1.0 - g.t * 2.0, 0.0)
			var ahead := g.pos + g.dir * SPEED * delta
			if _open(g.pos, ahead):
				g.pos = ahead
			_feed(g, SPEED * delta)
			if g.t > 0.5 + _body_length(g) / SPEED:
				_rest(g, 0.5)
		St.RECOIL:
			_shrink_back(g, RECOIL_SPEED * delta * maxf(1.0 - g.t / RECOIL_TIME, 0.0))
			if g.t >= RECOIL_TIME:
				_flee(g, map.ward.middle)
		St.DIE:
			if g.t > 1.6:
				if g.bar:
					g.bar.queue_free()
				_grubs.erase(g)


## In the circle no beast bears: it rears up with a squeal and shrinks back,
## then flees. Only hurt, not harmed.
func _throw_back(g: Grub) -> void:
	g.burnt = map.ward.strike(g, &"miregrub", g.pos)
	g.panic = maxf(g.panic, PANIC_TIME)
	g.flash = FightMotion.FLASH
	g.victim = null
	g.path = PackedVector2Array()
	_leave_meal(g)
	_set_state(g, St.RECOIL)
	(level.audio as AudioManager).hit_at(g.pos, "monster_hit")


## Back along its trail, bunching up.
func _shrink_back(g: Grub, d: float) -> void:
	g.over -= d
	while g.over < 0.0 and g.trail.size() > 2:
		g.over += TRAIL_STEP
		var last: Vector3 = g.trail.pop_back()
		g.pos = Vector2(last.x, last.z)
	g.over = maxf(g.over, 0.0)


func _set_state(g: Grub, s: int) -> void:
	g.state = s
	g.t = 0.0
	if s == St.BITE:
		g.bit = false


## Fighting back against whoever struck it (`foe`), not in a panic.
func _bold(g: Grub) -> bool:
	return g.foe != null and g.angry > 0.0 and g.panic <= 0.0 and is_instance_valid(g.foe) and _people.has(g.foe)


## Where its foe stands now (INF: gone).
func _foe_at(g: Grub) -> Vector2:
	return _people.get(g.foe, Vector2.INF) if _bold(g) else Vector2.INF


func _fear(_g: Grub) -> float:
	return FEAR


static func _max_health(g: Grub) -> float:
	return g.length * HEALTH_PER


## The nearest person to its head or its middle.
func _look_round(g: Grub) -> void:
	g.near = null
	g.near_d = INF
	var mid := g.pos
	if g.body.size() > 2:
		var b := g.body[g.body.size() / 2]
		mid = Vector2(b.x, b.z)
	for k: Object in _people:
		if not is_instance_valid(k):
			continue
		var p: Vector2 = _people[k]
		var d := minf(p.distance_to(g.pos), p.distance_to(mid))
		if d < g.near_d:
			g.near = k
			g.near_at = p
			g.near_d = d


func _rest(g: Grub, most := INF) -> void:
	_leave_meal(g)
	_set_state(g, St.IDLE)
	g.wait = minf(_rng.randf_range(REST.x, REST.y), most)


## Nothing to eat: creeping about by its hole, or into it for a while.
func _potter(g: Grub) -> void:
	if g.visitor:
		# Fed, or nothing left: back down where it came up.
		if g.pos.distance_to(g.home) < 1.5 or not _set_out(g, g.home):
			_dig(g)
		else:
			_set_state(g, St.WALK)
		return
	if g.pos.distance_to(g.home) < HOME_ROAM * 1.5 and _rng.randf() < DIG_SHARE:
		_dig(g)
		return
	for i in 4:
		var to := g.home + Vector2.from_angle(_rng.randf() * TAU) * _rng.randf_range(0.5, HOME_ROAM)
		if _set_out(g, to):
			_set_state(g, St.WALK)
			return
	_rest(g)


## Looks (every SNIFF s) for a body to go to: the nearest dead with room,
## else (not `only_dead`) the nearest downed to wait by. True if it set out.
func _seek(g: Grub, delta: float, only_dead := false) -> bool:
	g.sniff -= delta
	if g.sniff > 0.0:
		return false
	g.sniff = SNIFF
	var list: Array = _meals.values().filter(func(m: Meal) -> bool:
		return m.left > 0.0 and (m.dead or not only_dead) and m.eaters.size() < SHARE \
			and g.pos.distance_to(m.pos) < _nose(g) and float(g.barred.get(m.ref, 0.0)) < _clock \
			and not map.ward.has(m.pos) and not _people_by(m, _fear(g) if not _bold(g) else 0.0))
	list.sort_custom(func(a: Meal, b: Meal) -> bool:
		return a.dead if a.dead != b.dead else g.pos.distance_squared_to(a.pos) < g.pos.distance_squared_to(b.pos))
	for m: Meal in list.slice(0, 2):
		var taken := m.eaters.map(func(o: Grub) -> int: return o.slot)
		var slot := 0
		while taken.has(slot):
			slot += 1
		if _set_out_any(g, _places_at(g, m, slot), _nose(g) * 1.5):
			_leave_meal(g)
			g.meal = m
			g.slot = slot
			m.eaters.append(g)
			_set_state(g, St.GO)
			return true
		g.barred[m.ref] = _clock + RETRY
	return false


## How far it goes for a body: one come by day for the dead, however far.
static func _nose(g: Grub) -> float:
	return VISIT_NOSE if g.visitor else SMELL


## Someone dead within reach of its nose, with room for it.
func _smells(g: Grub) -> bool:
	return _meals.values().any(func(m: Meal) -> bool:
		return m.dead and m.left > 0.0 and m.eaters.size() < SHARE and g.pos.distance_to(m.pos) < _nose(g) \
			and float(g.barred.get(m.ref, 0.0)) < _clock)


## Someone stands within `r` of it: a young one doesn't go there.
func _people_by(m: Meal, r: float) -> bool:
	for k: Object in _people:
		if (_people[k] as Vector2).distance_to(m.pos) < r:
			return true
	return false


## Where it eats (side by side, on the camera's side of the body), or waits.
func _place_at(g: Grub, m: Meal, slot: int) -> Vector2:
	if not m.dead:
		var a := (g.pos - m.pos).angle()
		return m.pos + Vector2.from_angle(a + slot * 0.7) * WATCH_DIST
	var cam := get_viewport().get_camera_3d()
	var right := Vector2(cam.global_basis.x.x, cam.global_basis.x.z).normalized() if cam else Vector2.RIGHT
	return m.pos + right * [0.0, 0.5, -0.5][slot % 3] + right.orthogonal() * 0.35


## Where it may go for it: its place there, else another round the body
## (blocked ground by it: water, a tree).
func _places_at(g: Grub, m: Meal, slot: int) -> Array[Vector2]:
	var first := _place_at(g, m, slot)
	var out: Array[Vector2] = [first]
	var off := first - m.pos
	if m.dead:
		off = off.normalized() * 0.5
	for a: float in [0.9, -0.9, 1.8, -1.8, PI]:
		out.append(m.pos + off.rotated(a))
	if m.dead:
		out.append(map.player_paths.walkable_position(m.pos))
	return out


## Its meal is still there for it.
func _meal_good(g: Grub) -> bool:
	return g.meal != null and g.meal.left > 0.0 and _meals.get(g.meal.ref) == g.meal


func _leave_meal(g: Grub) -> void:
	if g.meal:
		g.meal.eaters.erase(g)
	g.meal = null


func _eat(g: Grub, delta: float) -> void:
	if not _meal_good(g):
		_rest(g, 1.0)
		return
	_turn(g, g.meal.pos - g.pos, delta)
	var bite := minf(delta / (EAT_TIME * g.meal.size), g.meal.left)
	g.meal.left -= bite
	g.health = minf(g.health + bite * _max_health(g), _max_health(g))
	if g.length >= MAX_LEN:
		return
	g.fed += bite * GROWTH * g.meal.size
	if g.fed >= 1.0:
		g.fed -= 1.0
		g.length += 1
		g.health += HEALTH_PER


## Struck: reared up at whoever struck it, biting them while they stay
## within BITE_ZONE. They step back (or its anger runs out): it crawls off.
func _stand_up_to(g: Grub, delta: float) -> void:
	var at := _foe_at(g)
	if not at.is_finite():
		g.foe = null
		_flee(g, g.near_at if g.near_d < _fear(g) * 2.0 else g.pos + g.dir)
		return
	if at.distance_to(g.pos) > BITE_ZONE * 1.6:
		g.calm += delta
		if g.calm > 0.8:
			g.calm = 0.0
			g.foe = null
			_flee(g, at)
		return
	g.calm = 0.0
	_turn(g, at - g.pos, delta, 9.0)
	if g.t >= WARN and at.distance_to(g.pos) < BITE_ZONE and g.cooldown <= 0.0:
		g.victim = g.foe
		_set_state(g, St.BITE)


## The bite: a lunge, the jaws closing at BITE_AT.
func _bite(g: Grub, delta: float) -> void:
	g.lunge = sin(clampf(g.t / BITE_TIME, 0.0, 1.0) * PI)
	var at: Vector2 = _people.get(g.victim, g.pos + g.dir * 9.0) if is_instance_valid(g.victim) else g.pos + g.dir * 9.0
	_turn(g, at - g.pos, delta, 12.0)
	if not g.bit and g.t >= BITE_AT:
		g.bit = true
		if at.distance_to(g.pos) <= (BITE_REACH if _bold(g) else SNAP_REACH):
			if map.ward.has(at):
				_throw_back(g) # (reaching in is as bad)
				return
			map.beasts().harm(g.victim, lerpf(DAMAGE.x, DAMAGE.y, inverse_lerp(START_LEN, MAX_LEN, maxi(g.length, START_LEN))), g.pos)
	if g.t >= BITE_TIME:
		g.cooldown = BITE_COOLDOWN
		g.victim = null
		if _bold(g):
			_set_state(g, St.REAR)
			g.t = WARN # (warned already)
		else:
			_flee(g, at)


## Off to its hole - or, if whoever scares it stands in that way, away from
## them first.
func _flee(g: Grub, from: Vector2) -> void:
	if g.state in [St.DIG, St.DUG, St.DIE]:
		return
	_leave_meal(g)
	_set_state(g, St.FLEE)
	g.calm = 0.0
	var away := g.pos - from
	away = away.normalized() if away.length() > 0.01 else Vector2.from_angle(_rng.randf() * TAU)
	var tries: Array[Vector2] = []
	if (g.home - g.pos).normalized().dot(away) > -0.3 and g.home.distance_to(g.pos) > 1.0:
		tries.append(g.home)
	for a: float in [0.0, 0.7, -0.7, 1.4, -1.4]:
		tries.append(g.pos + away.rotated(a) * 7.0)
	for to in tries:
		if _set_out(g, to) and _path_clear_of(g, from):
			return
	g.path = PackedVector2Array() # (nowhere to go: it digs in on the spot)


## The first steps of its path lead no nearer to `from`.
func _path_clear_of(g: Grub, from: Vector2) -> bool:
	var first := g.path[0] if g.path[0].distance_to(g.pos) > 0.8 or g.path.size() < 2 else g.path[1]
	return (g.pos + (first - g.pos).limit_length(2.0)).distance_to(from) > g.pos.distance_to(from) - 0.3


func _run(g: Grub, delta: float) -> void:
	var there := _crawl(g, FLEE_SPEED, delta) # (cornered too: it bites no one)
	if g.near_d > _fear(g) * CALM_DIST:
		g.calm += delta
	else:
		g.calm = 0.0
	if there:
		if g.calm > 0.0 and not _at_home(g) and g.panic <= 0.0:
			_rest(g, 1.0)
		else:
			_dig(g)
	elif g.calm >= CALM_TIME and g.panic <= 0.0:
		_rest(g, 1.0)


func _at_home(g: Grub) -> bool:
	return g.pos.distance_to(g.home) < 1.0


func _dig(g: Grub) -> void:
	_leave_meal(g)
	_set_state(g, St.DIG)
	_churn(g.pos)


# ---------------------------------------------------------------------------
# Who lies about
# ---------------------------------------------------------------------------

## The dead: outlaws and rivals fallen (not a leader taken alive), spearmen
## (FightFx's), the console's strangers. And the villagers downed: not dead.
func _find_meals() -> void:
	var now := {}
	var out := level.outlaws
	for i in out.count():
		var o := out.outlaw(i)
		if o and o.state == Outlaws.St.DOWN and not o.taken and not o.rotted:
			_note(now, o, o.pos, o.sprite, true)
	for f in map.spearmen().fx.lying():
		_note(now, f, Vector2(f.sprite.position.x, f.sprite.position.z), f.sprite, true)
	for s in _strangers:
		_note(now, s, s.pos, s.sprite, true)
	for folk in map.folks():
		var i := 0
		while folk.worker(i) != null:
			if folk.is_down(i):
				_note(now, folk.worker(i), folk.worker(i).pos, null, false)
			i += 1
	_meals = now


func _note(now: Dictionary, ref: Object, at: Vector2, sprite: Sprite3D, dead: bool) -> void:
	var m: Meal = _meals.get(ref)
	if m == null or m.dead != dead:
		if map.monsters()._fire_lit(at):
			return # (by the big fire: it doesn't go there)
		m = Meal.new()
		m.ref = ref
		m.dead = dead
		m.sprite = sprite
		if sprite and sprite.texture:
			m.size = clampf(sprite.texture.get_width() / float(maxi(sprite.hframes, 1)) / 16.0, 1.0, 3.0)
	m.pos = at
	now[ref] = m


## A body being eaten fades, pixel by pixel; eaten up it is gone.
func _fade_meal(m: Meal) -> void:
	if m.left >= 1.0 or not m.dead or not is_instance_valid(m.sprite):
		return
	var f := m.ref as FightFx.Fallen
	if f:
		# (It doesn't fade on its own while it is being eaten.)
		if m.left <= 0.0:
			f.gone = true
			f.t = FightFx.LIE_TIME + FightFx.FADE_TIME
	var mat := m.sprite.material_override as ShaderMaterial
	if mat:
		mat.set_shader_parameter("fade", 1.0 - m.left)
	if m.left > 0.0:
		return
	for c in m.sprite.get_children():
		if c is Node3D:
			(c as Node3D).visible = false # (its shadow)
	if m.ref is Stranger:
		m.sprite.queue_free()
		_strangers.erase(m.ref)
		_meals.erase(m.ref)


# ---------------------------------------------------------------------------
# Getting about
# ---------------------------------------------------------------------------

## A way to `to` that it can crawl all along: over ground people walk, never
## through a palisade or its gates, nor to the big fire. False: none.
func _set_out(g: Grub, to: Vector2) -> bool:
	if map.monsters()._fire_lit(to):
		return false
	var path := map.player_paths.path(g.pos, to)
	if path.is_empty() or path[path.size() - 1].distance_to(to) > 0.7:
		return false
	var a := g.pos
	for b in path:
		if _walled(a, b):
			return false
		a = b
	g.path = path
	g.path_i = 0
	return true


## Sets out for the first of `places` that is no detour, else the one with the
## shortest way (no farther than it would go for a body at all). False: none.
func _set_out_any(g: Grub, places: Array[Vector2], most := SMELL * 1.5) -> bool:
	var best := PackedVector2Array()
	var best_d := most
	for p in places:
		if not _set_out(g, p):
			continue
		var d := WalkPaths.distance_along(g.pos, g.path, 0, p)
		if d < best_d:
			best = g.path
			best_d = d
		if d < g.pos.distance_to(p) * 1.4 + 1.0:
			break
	g.path = best
	g.path_i = 0
	return not best.is_empty()


func _walled(a: Vector2, b: Vector2) -> bool:
	var wall: Palisade = map.palisades()
	return _shut and map.ward.bars(a, b) or (wall != null and wall.crosses(a, b))


## One step from `a` to `b` is open ground to it.
func _open(a: Vector2, b: Vector2) -> bool:
	return map.player_paths.walkable_position(b) == b and not _walled(a, b)


## Along its path; true once it is there.
func _crawl(g: Grub, speed: float, delta: float) -> bool:
	var step := speed * delta
	while g.path_i < g.path.size():
		var d := g.path[g.path_i] - g.pos
		if d.length() > step:
			# (A wall put up across its way since: it stops there.)
			if _walled(g.pos, g.pos + d.normalized() * maxf(step, 0.3)):
				g.path = PackedVector2Array()
				return true
			g.pos += d.normalized() * step
			_turn(g, d, delta, 8.0)
			_feed(g, step)
			g.crawl += step
			return false
		g.pos = g.path[g.path_i]
		_feed(g, d.length())
		step -= d.length()
		g.path_i += 1
	return true


static func _turn(g: Grub, to: Vector2, delta: float, rate := 5.0) -> void:
	if to.length() > 0.02:
		g.dir = Vector2.from_angle(rotate_toward(g.dir.angle(), to.angle(), rate * delta))


## The head went `d` on: its trail grows by that.
func _feed(g: Grub, d: float) -> void:
	g.over += d
	while g.over >= TRAIL_STEP:
		g.over -= TRAIL_STEP
		g.trail.append(_spot(g))
	var keep := ceili(_body_length(g) / TRAIL_STEP) + 8
	if g.trail.size() > keep * 2:
		g.trail = g.trail.slice(g.trail.size() - keep)


## Where its head is now: x, height (under the ground when dug in), z.
func _spot(g: Grub) -> Vector3:
	return Vector3(g.pos.x, map.generator.walk_at(g.pos) - _px(DEEP_PX) * g.sink, g.pos.y)


## A trail for a body just come: all of it under its head (`under` the
## ground), or stretched out behind it.
func _lay_trail(g: Grub, under: bool) -> void:
	g.sink = 1.0 if under else 0.0
	g.trail.clear()
	var here := _spot(g)
	var n := ceili(_body_length(g) / TRAIL_STEP) + 8
	for i in n:
		g.trail.append(here)
	if not under:
		var tail := g.pos
		for i in n:
			var back := g.pos - g.dir * i * TRAIL_STEP
			if _open(tail, back):
				tail = back
			g.trail[n - 1 - i] = Vector3(tail.x, map.generator.walk_at(tail), tail.y)


static func _body_length(g: Grub) -> float:
	return g.length * _px(GAP_PX[_size(g)])


static func _size(g: Grub) -> int:
	return 2 if g.length >= GROWN else 1 if g.length >= LONG else 0


## The mire nearest to `at`: the middle of that swamp cell (else `at`).
func _mire_near(at: Vector2) -> Vector2:
	var best := at
	var best_d := HOME_REACH
	for c: Cell in map.generator.cells:
		if c.terrain != Cell.Terrain.SWAMP or not c.playable:
			continue
		var d := c.centroid.distance_to(at)
		if d < best_d:
			var p := map.player_paths.walkable_position(c.centroid)
			if not map.monsters()._fire_lit(p):
				best = p
				best_d = d
	return best


## Earth thrown up where it digs.
func _churn(at: Vector2) -> void:
	if level.map.fog_of_war().seen(at):
		map.spearmen().fx.dust(Vector3(at.x, map.generator.walk_at(at), at.y))


# ---------------------------------------------------------------------------
# Drawing
# ---------------------------------------------------------------------------

static func _px(n: float) -> float:
	return n * CameraController.SPRITE_PIXEL


func _in_sight(g: Grub) -> bool:
	return map.fog_of_war().seen(g.pos)


func _build_mesh() -> void:
	_mat = ShaderMaterial.new()
	_mat.shader = SHADER
	_mat.set_shader_parameter("sheet", SHEET)
	_mat.set_shader_parameter("cells", Vector2(COLS, ROWS))
	var q := QuadMesh.new()
	q.size = Vector2.ONE * _px(CELL)
	q.material = _mat
	_mm = MultiMesh.new()
	_mm.transform_format = MultiMesh.TRANSFORM_3D
	_mm.use_colors = true
	_mm.use_custom_data = true
	_mm.mesh = q
	var mi := MultiMeshInstance3D.new()
	mi.name = "Segments"
	mi.multimesh = _mm
	add_child(mi)


func _draw() -> void:
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return
	_mat.set_shader_parameter("glow", clampf((map.heat().night - 0.25) * 1.6, 0.0, 1.0))
	var need := 0
	for g in _grubs:
		need += g.length
	if _mm.instance_count < need:
		_mm.instance_count = need + 32
	var right := Vector2(cam.global_basis.x.x, cam.global_basis.x.z).normalized()
	var far := Vector2(-cam.global_basis.z.x, -cam.global_basis.z.z).normalized()
	var k := 0
	for g in _grubs:
		_shape(g)
		var shown := g.state != St.DUG and _in_sight(g)
		_update_bar(g, shown, cam)
		if not shown:
			continue
		var size := _size(g)
		var fade := clampf((g.t - 0.4) / 1.2, 0.0, 1.0) if g.state == St.DIE else 0.0
		var flash := 0.85 if g.flash > 0.0 else 0.0
		for i in g.length:
			var col := (i * 3 + g.length) % 4
			var row := size * 3 + 2
			if i == 0:
				col = posmod(roundi(atan2(g.dir.dot(far), g.dir.dot(right)) / (TAU / 8.0)), 8)
				row = size * 3 + (1 if _jaws_open(g) else 0)
			elif i == g.length - 1:
				col = 4
			elif i == g.length - 2 and size > 0:
				row -= 3 # (its end gets thinner)
			_mm.set_instance_transform(k, Transform3D(Basis.IDENTITY, g.body[i]))
			_mm.set_instance_color(k, g.tint)
			_mm.set_instance_custom_data(k, Color(col, row, flash, fade))
			k += 1
	_mm.visible_instance_count = k


func _jaws_open(g: Grub) -> bool:
	match g.state:
		St.EAT:
			return fposmod(g.t * 2.2, 1.0) < 0.5
		St.REAR, St.RECOIL:
			return true
		St.BITE:
			return g.t < BITE_AT
	return false


## Its segments along its trail: the front raised and lunging, a ripple
## running through it as it crawls, curled up dying.
func _shape(g: Grub) -> void:
	var size := _size(g)
	var gap := _px(GAP_PX[size])
	var up := Vector3.UP * _px(RADIUS_PX[size])
	var head := _spot(g)
	var front := Vector3(g.dir.x, 0.0, g.dir.y)
	g.body.resize(g.length)
	for i in g.length:
		# (It bunches up and stretches as it goes.)
		var s := (i - 0.3 * sin(g.crawl * 9.0 - i * 0.9) * minf(i, 1.0)) * gap - g.over
		var p := head
		if i > 0:
			var n := g.trail.size() - 1
			var at := clampf(n - s / TRAIL_STEP, 0.0, n)
			p = g.trail[int(at)].lerp(g.trail[mini(int(at) + 1, n)], fposmod(at, 1.0))
		p += up
		if i > 0 and i < g.length - 1 and g.state in [St.WALK, St.GO, St.FLEE]:
			p.y += _px(1.6) * maxf(sin(g.crawl * 9.0 - i * 0.9), 0.0)
		if i < REAR_PX.size():
			p.y += _px(REAR_PX[i]) * g.rear * (1.0 - 0.6 * g.lunge)
			p -= front * _px(1.5) * g.rear * (REAR_PX.size() - i) * (1.0 - g.lunge)
			p += front * _px(LUNGE_PX) * g.lunge * (1.0 - i / float(REAR_PX.size())) * (1.0 if g.rear > 0.5 else 0.5)
			if g.rear > 0.5 and g.lunge < 0.05:
				p += Vector3(-front.z, 0.0, front.x) * _px(1.4) * sin(_clock * 5.0 + i * 0.5) * (1.0 - i * 0.25)
		if i == 0 and g.state == St.EAT:
			p += front * _px(1.2) * sin(g.t * TAU * 1.1)
		g.body[i] = p
	if g.state == St.DIE:
		# Rolled up round its middle.
		var c := g.body[g.length / 2]
		var r := _px(RADIUS_PX[size]) * g.length * 0.3
		for i in g.length:
			var a := i * TAU / g.length
			var to := Vector3(c.x + cos(a) * r, c.y, c.z + sin(a) * r)
			g.body[i] = g.body[i].lerp(to, smoothstep(0.0, 0.5, g.t))


func _update_bar(g: Grub, shown: bool, cam: Camera3D) -> void:
	var on := shown and g.state != St.DIE and g.sink < 0.5 and g.health < _max_health(g) - 0.01
	if g.bar == null:
		if not on:
			return
		g.bar = Villagers.health_bar()
		add_child(g.bar)
	g.bar.visible = on
	if on:
		g.bar.texture = Villagers.health_bar_texture(g.health, _max_health(g), true)
		g.bar.position = g.body[0] + cam.global_basis.y * _px(RADIUS_PX[_size(g)] + 4.0)


# ---------------------------------------------------------------------------
# The console
# ---------------------------------------------------------------------------

func _add_commands() -> void:
	var con := get_node_or_null("/root/Console") as DevConsole
	if con == null:
		return
	con.add_command("grubs", func(a: PackedStringArray) -> String:
		var n := clampi(int(a[0]), 1, 20) if a.size() > 0 else 3
		var length := clampi(int(a[1]), 3, MAX_LEN) if a.size() > 1 else START_LEN
		var made := 0
		for i in n:
			var p := _spot_near_lord(Vector2(8.0, 12.0))
			if p.is_finite():
				spawn(p, length)
				made += 1
		return "%d Miregrubs, %d segments long, come up round the lord (clear of the big fire). `grubfood` gives them something to eat." % [made, length],
		"Miregrubs come up near the lord: n (3), each so many segments long (3-15; 5: young, from 8 on it stands its ground).",
		"grubs [n] [length]", Callable(), self)
	con.add_command("grubfood", func(a: PackedStringArray) -> String:
		var down := a.has("down")
		var n := clampi(int(a[0]), 1, 10) if a.size() > 0 and a[0].is_valid_int() else 1
		var made := 0
		for i in n:
			var p := _spot_near_lord(Vector2(5.0, 8.0))
			if not p.is_finite():
				continue
			made += 1
			if down:
				map.villagers().dev_spawn(p)
				var w := 0
				while map.villagers().worker(w + 1) != null:
					w += 1
				map.villagers()._place(map.villagers().worker(w), p)
				map.villagers().hurt(map.villagers().worker(w), 1000.0)
			else:
				lay_stranger(p)
		return "%d villager(s) downed near the lord: grubs wait, but don't touch them." % made if down \
			else "%d dead stranger(s) near the lord." % made,
		"Something for the Miregrubs: n (1) dead strangers near the lord. `grubfood n down`: villagers only downed, whom they leave alone.",
		"grubfood [n] [down]", Callable(), self)


## Open ground near the lord that he could ride to, no palisade between, off
## the big fire's light (if need be farther off: he often stands by it); INF:
## none found.
func _spot_near_lord(r: Vector2) -> Vector2:
	var at := level.player.map_position()
	for i in 120:
		var p := at + Vector2.from_angle(_rng.randf() * TAU) * _rng.randf_range(r.x, r.y) * (1.0 + i / 40)
		if not _open(at, p) or map.monsters()._fire_lit(p):
			continue
		var way := map.player_paths.path(at, p)
		if not way.is_empty() and way[way.size() - 1].distance_to(p) < 0.7:
			return p
	return Vector2.INF


# ---------------------------------------------------------------------------
# Mornings (Splintered Bog)
# ---------------------------------------------------------------------------

func _mornings(delta: float) -> void:
	var t: float = level.day_night.time_of_day if level.day_night else 0.5
	var day := t >= MORNING and t < EVENING
	if not day:
		_coming.clear()
		if t >= EVENING:
			# Still out at dusk: down into the ground where it is, for good.
			for g in _grubs:
				if g.visitor and g.state in [St.IDLE, St.WALK]:
					g.home = g.pos
					_dig(g)
		return
	for i in range(_coming.size() - 1, -1, -1):
		_coming[i][0] -= delta
		if _coming[i][0] <= 0.0:
			var c: Array = _coming.pop_at(i)
			var g := spawn(c[1], _rng.randi_range(VISIT_LEN.x, VISIT_LEN.y))
			g.visitor = true
			g.dir = ((c[2] as Vector2) - g.pos).normalized()
			g.sniff = 0.0
	_visit_look -= delta
	if _visit_look > 0.0:
		return
	_visit_look = VISIT_LOOK
	_find_meals()
	var out := _grubs.filter(func(g: Grub) -> bool: return g.visitor).size() + _coming.size()
	var gap := 0.0
	for m: Meal in _meals.values():
		if not m.dead or m.left <= 0.0 or float(_sent.get(m.ref, -1.0)) > _clock or map.ward.has(m.pos):
			continue
		var many := mini(roundi(m.size), SHARE)
		var from := _mire_for(m.pos)
		if not from.is_finite():
			_sent[m.ref] = _clock + 60.0 # (none can get there now: a wall)
			continue
		_sent[m.ref] = INF
		for k in many:
			if out >= VISITORS:
				_sent[m.ref] = _clock # (later)
				return
			gap += _rng.randf_range(VISIT_GAP.x, VISIT_GAP.y)
			_coming.append([gap, from + Vector2.from_angle(_rng.randf() * TAU) * _rng.randf_range(0.0, 1.2), m.pos])
			out += 1


## Where in the mire one comes up for a body at `at`: the nearest swamp
## cell from whose middle it can crawl there (no wall, no circle, no big
## fire on the way); INF: none.
func _mire_for(at: Vector2) -> Vector2:
	var cells: Array[Cell] = []
	for c: Cell in map.generator.cells:
		if c.terrain == Cell.Terrain.SWAMP and c.playable:
			cells.append(c)
	cells.sort_custom(func(a: Cell, b: Cell) -> bool: return a.centroid.distance_squared_to(at) < b.centroid.distance_squared_to(at))
	for c in cells.slice(0, 4):
		var p := map.player_paths.walkable_position(c.centroid)
		if p.distance_to(at) > VISIT_NOSE or map.ward.has(p) or map.monsters()._fire_lit(p):
			continue
		var way := map.player_paths.path(p, at)
		if way.is_empty() or way[way.size() - 1].distance_to(at) > 1.2:
			continue
		var a := p
		var ok := true
		for b in way:
			if _walled(a, b) or map.ward.bars(a, b):
				ok = false
				break
			a = b
		if ok:
			return p
	return Vector2.INF


## A dead stranger laid down at `p`.
func lay_stranger(p: Vector2) -> Stranger:
	var s := Stranger.new()
	var look: Array = Outlaws.LOOKS[_rng.randi() % Outlaws.LOOKS.size()]
	var sh := level.outlaws._sheet(look[0], look[1])
	s.sprite = level.outlaws._make_sprite(sh)
	s.sprite.frame = int(sh[2]) * Villagers.FRAMES
	s.sprite.flip_h = _rng.randf() < 0.5
	s.sprite.position = Vector3(p.x, map.generator.walk_at(p) + 0.03, p.y)
	s.pos = p
	add_child(s.sprite)
	_strangers.append(s)
	map.spearmen().fx.decay(s.sprite, null, func() -> void:
		_strangers.erase(s)
		s.sprite.queue_free())
	return s



# ---------------------------------------------------------------------------
# What the folk say (barks)
# ---------------------------------------------------------------------------

## One villager in view says something about a grub - at most once for each
## grub up out of the ground, the gravest first: one eating someone of
## theirs (EAT_*), one crawling off from them (OFF), one seen near (SEE, within
## BARK_SEE). Said in a bark like the others (ShortageBarks.say: never over a
## talk or another shout); a while between two (BARK_GAP: short for the first
## BARK_EARLY, then long); never the same line or the same mouth twice running.
const BARK_SEE := 8.0
const BARK_HEAR := 16.0
const BARK_GAP := Vector2(14.0, 45.0)
const BARK_EARLY := 4
const SEE_LINES := ["Grubs!", "Ugh, worms!", "Get away from here!", "Filthy things."]
const OFF_LINES := ["Go on, crawl off.", "Off with you!", "Shoo! Go on.", "That's it. Back in the mud."]
const EAT_NAMED := ["They're eating %s!", "Leave %s be!", "Get off %s!"]
const EAT_ANON := ["Leave them be!", "They're eating our dead!", "Get off them!"]

var _bark_wait := 0.0
var _bark_tick := 0.0
var _barks := 0
var _barked := {} # Grub -> true
var _bark_line := ""
var _bark_mouth: Object


func _bark_now(delta: float) -> void:
	_bark_wait = maxf(_bark_wait - delta, 0.0)
	_bark_tick += delta
	if _bark_tick < 0.5:
		return
	_bark_tick = 0.0
	for g: Grub in _barked.keys():
		if not _grubs.has(g) or g.state == St.DUG:
			_barked.erase(g) # (up again later: a new visit)
	if _bark_wait > 0.0 or level == null:
		return
	var barks := level.get_node_or_null("ShortageBarks") as ShortageBarks
	var talk := barks._talk() if barks else null
	if talk == null or talk.busy() or talk.shouting():
		return
	var folk := _folk_out()
	if folk.is_empty():
		return
	# The gravest first: someone's body eaten, then one crawling off, then seen.
	for g in _grubs:
		if _barked.has(g) or g.state != St.EAT or g.meal == null or not g.meal.dead:
			continue
		var f := g.meal.ref as FightFx.Fallen
		if f == null or g.meal.size > 1.5:
			continue # (a Badgehorn's: nobody grieves)
		var who := String(f.sprite.get_meta("who", "")) if is_instance_valid(f.sprite) else ""
		var form := _pick(EAT_ANON if who == "" else EAT_NAMED)
		if _say(barks, talk, g, _mouth(folk, g.meal.pos, BARK_HEAR, who), form, who):
			return
	for g in _grubs:
		if _barked.has(g) or g.state != St.FLEE or not (g.near is Villagers.Worker) or g.near_d > _fear(g) * 1.5:
			continue
		if folk.has(g.near) and _say(barks, talk, g, g.near, _pick(OFF_LINES)):
			return
	for g in _grubs:
		if _barked.has(g) or g.state in [St.DIG, St.DUG, St.DIE] or _above(g) < 0.5:
			continue
		if _say(barks, talk, g, _mouth(folk, g.pos, BARK_SEE, ""), _pick(SEE_LINES)):
			return


## Villagers out and in view (ShortageBarks' test) -> their map position.
func _folk_out() -> Dictionary:
	var out := {}
	var barks := level.get_node_or_null("ShortageBarks") as ShortageBarks
	if barks == null:
		return out
	for vg in map.folks():
		var i := 0
		while vg.worker(i) != null:
			var w := vg.worker(i)
			i += 1
			if w.sprite and is_instance_valid(w.sprite) and w.sprite.visible \
					and w.state not in [Villagers.St.DOWN, Villagers.St.CARRIED, Villagers.St.HOME] \
					and barks._helper()._in_view(w.sprite):
				out[w] = w.pos
	return out


## The nearest one within `r` of `at` (not the dead `who`, not the last to
## speak if another will do); null: none.
func _mouth(folk: Dictionary, at: Vector2, r: float, who: String) -> Object:
	var best: Object = null
	var best_d := INF
	for w: Object in folk:
		var d := (folk[w] as Vector2).distance_to(at) + (r if w == _bark_mouth else 0.0)
		if d < best_d and (folk[w] as Vector2).distance_to(at) <= r and (w as Villagers.Worker).name != who:
			best = w
			best_d = d
	return best


## One of `lines`, not the one said last.
func _pick(lines: Array) -> String:
	var pick := lines.filter(func(l: String) -> bool: return l != _bark_line)
	return pick[_rng.randi() % pick.size()]


## `w` says `form` (with `who` in it, if it has a %s); true if it is said.
func _say(barks: ShortageBarks, talk: LevelTalk, g: Grub, w: Object, form: String, who := "") -> bool:
	if w == null:
		return false
	barks.say(w as Villagers.Worker, form % who if form.contains("%s") else form)
	if not talk.shouting():
		return false
	_barked[g] = true
	_bark_line = form
	_bark_mouth = w
	_barks += 1
	_bark_wait = BARK_GAP.x if _barks < BARK_EARLY else BARK_GAP.y
	return true
