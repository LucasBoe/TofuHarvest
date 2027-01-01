extends Node3D
## The ox carriers: each Ox Carriers station (Buildings "ox_station") has an ox
## and a cart, and a driver from its own settlement (Villagers.Job.DRIVER) who
## brings goods from there to the player's other places (Settlement). The
## goods leave one stock as they go on the cart and join the other as they
## come off it; on the way they are on the cart only.
##
## The lord says what goes where (Cart.trips: the station's panel, TripPlanner).
## The driver takes the places in turn, by day only: he leaves when he can be
## there before dark (HOME_BY), and after unloading sets out for home only if he
## can be back before dark - else he stays the night there, the ox with him.
##
## On the road the beasts go for the ox as for anyone (people(), harm()). Hit,
## the cart stops: with soldiers near by the driver stands by it, else he runs
## for the nearest place and comes back once it is calm. Soldiers guard a cart
## like a person (Spearmen.assign: the Cart is the charge), trip after trip.
## The ox dead, its load lies loose on the road (`loose`: the lord picks it up,
## a cart passing by takes it along) and the station needs a new ox (OX_PRICE)
## before anything drives again.
##
## Only where a map has several places (LandSettings.places): the level makes
## the node (Chapter1._build_ox_carts) and sets Land.ox_carts; null elsewhere.
## Drivers with the cart are moved here (drive, from Villagers._think), by the
## map-wide ways (Land.player_paths); without it they are villagers like any.

## A driver has something to say (the level shows it as a bark).
signal said(w: Villagers.Worker, line: String)
## A cart's trips, goods or ox changed (the station's panel).
signal changed(cart: Cart)

const STATION := "ox_station"
const SHAPES := preload("res://scripts/core/village/ox_cart_gen.gd")
const SHEET := preload("res://sprites/characters/ox.png")
const CELL := Vector2i(26, 20)
## The flows' name in the resource bar.
const ACTIVITY := "Ox Carriers"

## Units a cart takes, and the driver carries at once between it and a store.
const CAP := 12
const HANDFUL := 3
## It leaves half full - or with whatever there is once it waited this long
## (days).
const WAIT_DAYS := 0.3
## Food never sent: so many days of meals for those at home.
const KEEP_MEALS := 2.0
## A place whose stores are full takes so much more of a good, lying loose.
const LOOSE_MAX := 24
## The share of a villager's pace the ox walks at; a driver running away.
const PACE := 1.25
const RUN := 1.8
## Off the road by this time of day.
const HOME_BY := 0.745
## Loading and unloading, roughly (s): for the day's reckoning only.
const HANDLING := 14.0

const OX_HEALTH := 26.0
## A new ox.
const OX_PRICE := {"food": 10}
## Health the ox gets back at home per day (share), elsewhere a fifth of it.
const MEND := 1.5
## No blow for this long and no beast fighting within CALM_REACH: it is calm (s, m).
const CALM := 7.0
const CALM_REACH := 10.0
## A beast after someone this near to the ox: it was seen coming.
const SEES := 7.0
## Soldiers this near and the driver stays by his cart; else he runs so far off.
const GUARD_REACH := 9.0
const FLEE := 22.0
## The broken cart lies on the road this long (days; the ox decays there,
## FightFx.decay).
const WRECK_DAYS := 1.0
## Goods spilled this near a settlement's fire are its own.
const OWN_REACH := 12.0

## From the ox (the shafts' front) back to the axle.
const SHAFT := 1.76
## The cart stops so near a store that he carries from there by hand, and this
## far from a fire.
const NEAR := 4.6
const FIRE_CLEAR := 3.4

enum Step { HOME, CALL, HITCH, LOAD, ROAD, COLLECT, UNLOAD, NIGHT, HALT, FLEE, RETURN, UNHITCH, FOOT, LEFT }


## A station's ox and cart. As a node it stands at the cart's axle: whom the
## soldiers guard.
class Cart extends Node3D:
	var station: PlacedBuilding
	## Its settlement (Settlement.id), and where it is bound for (-1: nowhere).
	var town := 0
	var aim := -1
	## What goes where: settlement id -> {good: true}.
	var trips := {}
	var driver: Villagers.Worker
	var step: int = Step.HOME
	## On the cart / still to be loaded: good -> units.
	var goods := {}
	var want := {}
	## The kind of each unit of food on it (Storage.FOOD).
	var food: Array[String] = []
	var ox := true
	var health := OX_HEALTH
	## On the map: the ox, the front of the shafts (hitched: the same), the axle.
	var at := Vector2.ZERO
	var front := Vector2.ZERO
	var tail := Vector2.ZERO
	var hitched := false
	var face := Vector2.RIGHT
	## The cart's way; the driver's on foot.
	var way := PackedVector2Array()
	var way_i := 0
	var foot := PackedVector2Array()
	var foot_i := 0
	## The handful he is at: {res, place / into, at, do, t}; units in hand.
	var job := {}
	var hand := 0
	## The step an attack broke off; seconds since the last blow.
	var back: int = Step.ROAD
	var calm := INF
	var turn := 0
	## When the first goods stood ready (days; < 0: none).
	var ready_at := -1.0
	var t := 0.0
	var side := 1.0
	var stride := 0.0
	var moving := false
	## Why it stands at home ("" while it drives).
	var why := ""
	var sprite: Sprite3D
	var bar: Sprite3D
	var body: Node3D
	var wheels: Array[MeshInstance3D] = []
	## The load's icon stacks, on the bed (_show_load).
	var pack: Node3D
	var packed := ""

	func total() -> int:
		var n := 0
		for r: String in goods:
			n += int(goods[r])
		return n


var map: Land
## The level's clock (DayNightCycle): how long a way is in days.
var clock: Node
## Goods lying on the road, nobody's (a Storage without a settlement).
var loose: Storage

var _carts: Array[Cart] = []
## Broken carts: [node, day it goes].
var _wrecks: Array = []
var _days := 0.0
var _look_in := 0.0
var _said := {}


## Why `town` can't have a station ("": it can): it takes other places to bring
## goods to, and a quarry of its own.
static func reason(p_map: Land, town: Settlement) -> String:
	if p_map == null or p_map.ox_carts == null or p_map.settlements.size() < 2:
		return "No other place to bring goods to"
	if town == null or not town.buildings().any(func(b: PlacedBuilding) -> bool: return b.def_id == "quarry"):
		return "Needs a quarry"
	return ""


func setup(p_map: Land, p_clock: Node) -> void:
	map = p_map
	clock = p_clock
	for c in _carts:
		c.queue_free()
	_carts.clear()
	for e: Array in _wrecks:
		(e[0] as Node).queue_free()
	_wrecks.clear()
	if loose == null:
		loose = Storage.new()
		loose.name = "LooseOnTheRoad"
		add_child(loose)
	var nobody := Settlement.new()
	nobody.id = -1
	nobody.title = "the road"
	nobody.village = map.village()
	nobody.economy = Economy.new()
	for r: String in nobody.economy.stock:
		nobody.economy.stock[r] = 0
	nobody.storage = loose
	loose.setup(map.village(), nobody.economy, map.generator, nobody)


# ---------------------------------------------------------------------------
# For the level, the panel, the controls
# ---------------------------------------------------------------------------

func carts() -> Array[Cart]:
	return _carts


func cart_at(station: PlacedBuilding) -> Cart:
	for c in _carts:
		if c.station == station:
			return c
	return null


## Where the carts of `station` can go: the other settlements.
func places(c: Cart) -> Array[Settlement]:
	return map.settlements.filter(func(t: Settlement) -> bool: return t.id != c.town)


## The goods that can be sent from there (those in play).
func goods_for(c: Cart) -> Array:
	var e := _town(c.town).economy
	return Buildings.STORED.filter(func(r: String) -> bool: return e.in_play(r) and (e.shown(r) or r == "stone"))


func serves(c: Cart, town: int, res := "") -> bool:
	var picked: Dictionary = c.trips.get(town, {})
	return picked.has(res) if res != "" else not picked.is_empty()


## Good `res` goes to `town`, or no more.
func toggle(c: Cart, town: int, res: String) -> void:
	var picked: Dictionary = c.trips.get_or_add(town, {})
	if not picked.erase(res):
		picked[res] = true
	if picked.is_empty():
		c.trips.erase(town)
	_told(c)


## `town` is served (with stone, until told otherwise), or no more.
func toggle_place(c: Cart, town: int) -> void:
	if serves(c, town):
		c.trips.erase(town)
	else:
		c.trips[town] = {"stone": true}
	_told(c)


func _told(c: Cart) -> void:
	c.ready_at = -1.0
	c.why = ""
	var w := c.driver if c.driver != null else _driver_of(c)
	if w != null and w.cart == null and w.state == Villagers.St.WAIT:
		w.timer = 0.0 # (waiting by the station: off at once)
	changed.emit(c)


func can_buy(c: Cart) -> bool:
	return OX_PRICE.keys().all(func(r: String) -> bool: return _town(c.town).storage.available(r) >= int(OX_PRICE[r]))


## A new ox (and cart) for the station, paid from its settlement's stock.
func buy_ox(c: Cart) -> bool:
	if c.ox or not can_buy(c):
		return false
	var st := _town(c.town).storage
	for r: String in OX_PRICE:
		for k in int(OX_PRICE[r]):
			var src := st.source(r, c.front, c.front)
			if not src.is_empty():
				st.withdraw(src[1], r, 1, false, ACTIVITY)
	c.ox = true
	c.health = OX_HEALTH
	_park(c)
	_told(c)
	return true


## Its rows in the station's panel (BuildingDetails._spec).
func spec(out: Array, station: PlacedBuilding) -> void:
	var c := cart_at(station)
	if c == null:
		return
	if not c.ox and c.step in [Step.HOME, Step.LEFT]:
		out.append(["warn", "The ox is dead"])
		var price := PackedStringArray()
		for r: String in OX_PRICE:
			price.append("%d %s" % [OX_PRICE[r], r])
		out.append(["action", ", ".join(price), "New ox", "An ox and a cart, paid from the stores here."
			if can_buy(c) else "Not enough in the stores here.", can_buy(c), "ox:new"])
	else:
		out.append(["status", status(c) + "."])
		if not c.goods.is_empty():
			out.append(["cost", "On the cart", c.goods.duplicate()])
		if c.health < OX_HEALTH * 0.95 and c.ox:
			out.append(["row", "The ox is hurt", "", ""])
			out.append(["bar", ceili(c.health), int(OX_HEALTH)])
	# The trips: each place served and the goods taken there; Edit pops the
	# planner out beside the panel.
	out.append(["row", "Trips", "", "", "", "", ["Edit", "Which goods go where.", true, "ox:trips", false]])
	for t in places(c):
		if serves(c, t.id):
			out.append(["trip", t.title, (c.trips[t.id] as Dictionary).keys()])


## What the cart is doing, for the station's panel.
func status(c: Cart) -> String:
	if not c.ox and c.step in [Step.HOME, Step.LEFT]:
		return "The ox is dead"
	match c.step:
		Step.HOME, Step.CALL:
			return c.why if c.why != "" else "At the station"
		Step.LEFT:
			return "Left on the road"
		Step.LOAD, Step.HITCH:
			return "Loading for %s" % _name(c.aim)
		Step.UNLOAD:
			return "Unloading at %s" % _name(c.aim)
		Step.NIGHT:
			return "At %s for the night" % _name(c.aim)
		Step.HALT, Step.FLEE, Step.RETURN:
			return "Attacked on the road"
		Step.FOOT:
			return "The ox is dead"
		Step.UNHITCH:
			return "Back at the station"
	return "On the way home" if c.aim == c.town else "On the way to %s" % _name(c.aim)


## The load in words ("8 stone, 4 wood"; "" for none).
func load_text(c: Cart) -> String:
	var out := PackedStringArray()
	for r: String in c.goods:
		out.append("%d %s" % [c.goods[r], r])
	return ", ".join(out)


## A driver's line for his panel (Villagers._story).
func line(w: Villagers.Worker) -> String:
	var c: Cart = w.cart
	if c == null:
		c = cart_at(w.workplace)
		var why := c.why if c != null else ""
		return "Waiting by the station." + (" %s." % why if why != "" else "")
	var what := load_text(c)
	match c.step:
		Step.CALL:
			return "Off to the cart left on the road." if c.back == Step.LEFT else "Off to fetch the ox."
		Step.HITCH:
			return "Yoking the ox to the cart."
		Step.LOAD:
			return "Loading the cart for %s." % _name(c.aim)
		Step.COLLECT:
			return "Picking up goods off the road."
		Step.UNLOAD:
			return "Unloading at %s." % _name(c.aim)
		Step.NIGHT:
			return "Staying the night at %s." % _name(c.aim)
		Step.HALT:
			return "Standing by the cart while the soldiers fight."
		Step.FLEE:
			return "Running from the beasts."
		Step.RETURN:
			return "Going back to the cart."
		Step.FOOT:
			return "Walking home. The ox is dead."
		Step.UNHITCH:
			return "Leading the ox into the byre."
	if c.aim == c.town:
		return "Driving home" + (" with %s." % what if what != "" else ", the cart empty.")
	return "Driving to %s with %s." % [_name(c.aim), what if what != "" else "an empty cart"]


## The cart under screen point `screen` (its ox or its bed), or null.
func pick(screen: Vector2, cam: Camera3D) -> Cart:
	var from := cam.project_ray_origin(screen)
	var dir := cam.project_ray_normal(screen)
	var best: Cart = null
	var best_d := INF
	for c in _carts:
		var marks := [[_ground(c.tail) + Vector3.UP * 0.65, 0.8]]
		if c.ox:
			marks.append([_ground(c.at) + Vector3.UP * 0.6, 0.75])
		for m: Array in marks:
			var along := ((m[0] as Vector3) - from).dot(dir)
			var off := ((m[0] as Vector3) - from - dir * along).length()
			if off < float(m[1]) and along < best_d:
				best = c
				best_d = along
	return best


# ---------------------------------------------------------------------------
# For the beasts (Beasts, Monsters)
# ---------------------------------------------------------------------------

## The oxen out on the road or at the stores (cart -> map position): prey like
## anyone about. Not those in their byre or put up for the night.
func people() -> Dictionary:
	var out := {}
	for c in _carts:
		if c.ox and c.step not in [Step.HOME, Step.CALL, Step.HITCH, Step.UNHITCH, Step.NIGHT] \
				or c.ox and c.step == Step.CALL and c.back == Step.LEFT:
			out[c] = c.at
	return out


func harm(c: Cart, damage: float, from := Vector2.INF) -> void:
	if not c.ox or damage <= 0.0:
		return
	c.health -= damage
	var dir := (c.at - from) if from.is_finite() else Vector2.ZERO
	map.spearmen().fx.blood(_ground(c.at) + Vector3.UP * 0.5, dir)
	_alarm(c)
	if c.health <= 0.0:
		_ox_dies(c)
	changed.emit(c)


# ---------------------------------------------------------------------------
# Villagers' side
# ---------------------------------------------------------------------------

## A driver looks for work (Villagers._next_cycle): true if he takes the cart
## out - from now on drive() moves him.
func cycle(w: Villagers.Worker) -> bool:
	var c := cart_at(w.workplace)
	if c == null or (c.driver != null and c.driver != w and c.driver.folk.has_worker(c.driver)):
		return false
	c.driver = w
	c.why = ""
	if c.step == Step.LEFT and c.ox:
		# (Left on the road when its driver fell: fetched by day.)
		if not _in_time(c, w, _secs(w, map.player_paths.path(w.pos, c.at)) * 2.0):
			c.why = "Left on the road"
			return false
		c.back = Step.LEFT
		c.step = Step.CALL
		_take(c, w)
		_foot(c, w, _beside(c))
		return true
	if not c.ox:
		c.why = "The ox is dead"
		_say(w, "ox", ["No ox, no trips.", "I need a new ox."])
		return false
	if c.trips.is_empty():
		c.why = "No trips set"
		_say(w, "trips", ["Where to?", "The ox is ready. Where to?"])
		return false
	if not _choose(c, w):
		return false
	c.back = Step.ROAD
	c.step = Step.CALL
	_take(c, w)
	_foot(c, w, _walkable(c.at + c.face * 0.9))
	changed.emit(c)
	return true


func _take(c: Cart, w: Villagers.Worker) -> void:
	w.cart = c
	w.idle = false
	w.crouch = false
	w.carry = ""


## He leaves the cart (fell, called away, dead): what he has in hand falls; a
## cart on its way stays where it is, its ox and load with it.
func let_go(w: Villagers.Worker) -> void:
	var c: Cart = w.cart
	w.cart = null
	if c == null:
		return
	_drop_hand(c, w)
	if w.state == Villagers.St.TO_SOURCE:
		_stand(w) # (Underway with the cart: that way is no errand of his own.)
	c.driver = null
	c.job = {}
	if c.step == Step.CALL and c.back == Step.LEFT:
		c.step = Step.LEFT
	elif c.step in [Step.CALL, Step.HITCH, Step.UNHITCH] or not c.ox:
		_park(c)
	else:
		c.step = Step.LEFT
	changed.emit(c)


## The next place in turn there is enough for, and its load (c.aim, c.want).
func _choose(c: Cart, w: Villagers.Worker) -> bool:
	var served := c.trips.keys().filter(func(id: int) -> bool: return id < map.settlements.size())
	served.sort()
	var full := false
	var late := false
	var any := false
	for k in served.size():
		var to: int = served[(c.turn + k) % served.size()]
		var plan := _plan(c, to)
		var n := 0
		for r: String in plan:
			n += int(plan[r])
		if n == 0:
			full = full or _blocked(c, to)
			continue
		any = true
		if c.ready_at < 0.0:
			c.ready_at = _days
		if n < CAP / 2 and _days - c.ready_at < WAIT_DAYS:
			continue
		var way := map.cart_paths().path(c.front, _goal(to, plan.keys()[0], c.front))
		if not _in_time(c, w, _secs(w, way) + HANDLING):
			late = true
			continue
		c.aim = to
		c.want = plan
		c.turn = (served.find(to) + 1) % served.size()
		c.ready_at = -1.0
		return true
	if not any:
		c.ready_at = -1.0
	c.why = "Too late to set out today" if late else ("Waiting for goods" if any or not full else "No room there for more")
	return false


## A load for `to`: the picked goods there are to spare and room for, in equal
## shares.
func _plan(c: Cart, to: int) -> Dictionary:
	var left := {}
	for r: String in Buildings.STORED:
		if serves(c, to, r):
			var n := mini(_spare(c.town, r), _space(to, r))
			if n > 0:
				left[r] = n
	var out := {}
	var total := 0
	while total < CAP and not left.is_empty():
		for r: String in left.keys():
			if total >= CAP:
				break
			out[r] = int(out.get(r, 0)) + 1
			total += 1
			left[r] -= 1
			if left[r] <= 0:
				left.erase(r)
	return out


## There is something to send, only no room for it there.
func _blocked(c: Cart, to: int) -> bool:
	return Buildings.STORED.any(func(r: String) -> bool:
		return serves(c, to, r) and _spare(c.town, r) > 0 and _space(to, r) <= 0)


## Units of `res` that `town` has left to send.
func _spare(town: int, res: String) -> int:
	var t := _town(town)
	var keep := ceili(t.villagers.villager_count() * Villagers.FOOD_PER_DAY * KEEP_MEALS) if res == "food" else 0
	return t.storage.available(res) - keep


## Units of `res` that `town` still takes.
func _space(town: int, res: String) -> int:
	var st := _town(town).storage
	var room := 0
	var lying := st.available(res)
	for b in st.storages():
		if Buildings.storage_accepts(b.def_id, res):
			room += maxi(st.free_room(b), 0)
			lying -= int(st.contents(b).get(res, 0))
	return room + maxi(LOOSE_MAX - lying, 0)


# ---------------------------------------------------------------------------
# The driver with his cart
# ---------------------------------------------------------------------------

func drive(w: Villagers.Worker, delta: float) -> void:
	var c: Cart = w.cart
	if c == null or not is_instance_valid(c) or c.driver != w:
		w.cart = null
		return
	match c.step:
		Step.CALL:
			if _stride(c, w, delta):
				if c.back == Step.LEFT:
					_resume(c, w)
				else:
					c.step = Step.HITCH
					c.way = PackedVector2Array([c.front])
					c.way_i = 0
		Step.HITCH:
			# The ox out of the byre into the shafts, he beside it.
			_stand(w)
			if _lead(c, w, delta):
				c.hitched = true
				c.face = (c.front - c.tail).normalized()
				c.step = Step.LOAD
				c.job = {}
				changed.emit(c)
		Step.LOAD:
			_load(c, w, delta)
		Step.ROAD:
			if _roll(c, w, delta):
				_arrived(c, w)
			else:
				_look_for_goods(c, w, delta)
		Step.COLLECT:
			_collect(c, w, delta)
		Step.UNLOAD:
			_unload(c, w, delta)
		Step.NIGHT:
			if _in_time(c, w, c.t): # (c.t: the way home, _head_home)
				w.sprite.visible = true
				_set_out(c, w, c.town)
		Step.HALT:
			_cover(c, w, delta)
			if not _guarded(c) or w.health < Villagers.MAX_HEALTH * 0.6:
				_run(c, w)
			elif _is_calm(c):
				_resume(c, w)
		Step.FLEE:
			_flee(c, w, delta)
		Step.RETURN:
			if _stride(c, w, delta):
				_resume(c, w)
		Step.UNHITCH:
			_unhitch(c, w, delta)
		Step.FOOT:
			if _stride(c, w, delta):
				_done(c, w)


## On the road to settlement `to`.
func _set_out(c: Cart, w: Villagers.Worker, to: int) -> void:
	c.aim = to
	c.job = {}
	c.t = 0.0
	c.step = Step.ROAD
	var res := String(c.goods.keys()[0]) if not c.goods.is_empty() else ""
	if to == c.town and res == "":
		_way(c, _before_stand(c))
	else:
		_way(c, _stop_by(_goal(to, res, c.front), c.front))
	_stand(w)
	changed.emit(c)


func _arrived(c: Cart, w: Villagers.Worker) -> void:
	c.job = {}
	if not c.goods.is_empty():
		c.step = Step.UNLOAD
	elif c.aim == c.town:
		c.step = Step.UNHITCH
		c.t = 0.0
	else:
		_head_home(c, w)
	changed.emit(c)


## Unloaded: home while it is light, else the night there.
func _head_home(c: Cart, w: Villagers.Worker) -> void:
	if c.aim == c.town:
		_set_out(c, w, c.town)
		return
	c.t = _secs(w, map.cart_paths().path(c.front, _before_stand(c)))
	if _in_time(c, w, c.t):
		_set_out(c, w, c.town)
	else:
		c.step = Step.NIGHT
		_stand(w)
		w.sprite.visible = false
		changed.emit(c)


# --- loading and unloading ---

func _load(c: Cart, w: Villagers.Worker, delta: float) -> void:
	var st := _town(c.town).storage
	if c.job.is_empty():
		for r: String in c.want.keys():
			var src := st.source(r, c.tail, c.tail) if int(c.want[r]) > 0 and c.total() < CAP else []
			if src.is_empty():
				c.want.erase(r)
				continue
			_job(c, w, {"res": r, "place": src[1], "at": src[0], "out": false})
			return
		c.want = {}
		if c.goods.is_empty():
			c.aim = c.town # (all gone meanwhile)
		_set_out(c, w, c.aim)
		return
	var j := c.job
	if not _handle(c, w, delta):
		return
	match String(j.do):
		"reach":
			var n := mini(HANDFUL, mini(int(c.want.get(j.res, 0)), CAP - c.total()))
			n = mini(n, _in_place(st, j.place, j.res))
			if n > 0 and st.withdraw(j.place, j.res, n, false, ACTIVITY):
				_hold(c, w, j.res, n, st.taken)
				_next(c, w, "cart", _by_cart(c, w))
			else:
				c.job = {}
		"cart":
			c.want[j.res] = int(c.want.get(j.res, 0)) - c.hand
			_put_on(c, w)


func _unload(c: Cart, w: Villagers.Worker, delta: float) -> void:
	var st := _town(c.aim).storage
	if c.job.is_empty():
		if c.goods.is_empty():
			_head_home(c, w)
			return
		var r: String = c.goods.keys()[0]
		_job(c, w, {"res": r, "at": _goal(c.aim, r, c.tail), "out": true})
		return
	var j := c.job
	if not _handle(c, w, delta):
		return
	match String(j.do):
		"cart":
			_take_off(c, w, j.res)
			_next(c, w, "reach", j.at)
		"reach":
			var into := st.storage_for(w.pos, j.res)
			if into != null and Storage.door(into).distance_to(j.at) > 1.0:
				into = null
			st.deposit(j.res, c.hand, j.at, into, false, ACTIVITY, w.kinds)
			w.carry = ""
			c.hand = 0
			c.job = {}


## Goods on the road beside the way: onto the cart, as far as there is room.
func _collect(c: Cart, w: Villagers.Worker, delta: float) -> void:
	if c.job.is_empty():
		var pile := _pile_near(c)
		if pile == null or c.total() >= CAP:
			c.step = Step.ROAD
			return
		for r: String in pile.items:
			_job(c, w, {"res": r, "place": pile, "at": Storage.approach(pile, w.pos), "out": false})
			return
	var j := c.job
	if not _handle(c, w, delta):
		return
	match String(j.do):
		"reach":
			var n := mini(mini(HANDFUL, CAP - c.total()), _in_place(loose, j.place, j.res))
			if n > 0 and loose.withdraw(j.place, j.res, n):
				_hold(c, w, j.res, n, loose.taken)
				_next(c, w, "cart", _by_cart(c, w))
			else:
				c.job = {}
		"cart":
			_put_on(c, w)


func _look_for_goods(c: Cart, w: Villagers.Worker, delta: float) -> void:
	c.t -= delta
	if c.t > 0.0:
		return
	c.t = 0.4
	if c.total() < CAP and _pile_near(c) != null:
		c.step = Step.COLLECT
		c.job = {}
		_stand(w)


func _pile_near(c: Cart) -> Storage.Pile:
	for p: Storage.Pile in loose._piles:
		if p.pos.distance_to(c.tail) < NEAR or p.pos.distance_to(c.front) < NEAR:
			return p
	return null


## A handful to carry: `out` of the cart to `at`, or from there onto it. Too
## far to carry by hand, the cart pulls up first.
func _job(c: Cart, w: Villagers.Worker, j: Dictionary) -> void:
	c.job = j
	j.t = 0.3
	if c.step != Step.COLLECT and c.tail.distance_to(j.at) > NEAR and c.front.distance_to(j.at) > NEAR and not j.has("rolled"):
		j.do = "roll"
		_way(c, _stop_by(j.at, c.front))
		return
	_first(c, w)


func _first(c: Cart, w: Villagers.Worker) -> void:
	if c.job.out:
		_next(c, w, "cart", _by_cart(c, w))
	else:
		_next(c, w, "reach", c.job.at)


func _next(c: Cart, w: Villagers.Worker, do: String, to: Vector2) -> void:
	c.job.do = do
	c.job.t = 0.3
	_foot(c, w, to)


## Gets on with the handful; true once he is where its step happens and bent
## down to it.
func _handle(c: Cart, w: Villagers.Worker, delta: float) -> bool:
	var j := c.job
	if j.do == "roll":
		if _roll(c, w, delta):
			_first(c, w)
		return false
	if not _stride(c, w, delta):
		return false
	_stand(w)
	w.face = c.tail if j.do == "cart" else j.at
	j.t = float(j.t) - delta
	return j.t <= 0.0


func _hold(c: Cart, w: Villagers.Worker, res: String, n: int, kinds: Array[String] = []) -> void:
	w.carry = res
	w.kinds = kinds
	c.hand = n


func _put_on(c: Cart, w: Villagers.Worker) -> void:
	c.goods[w.carry] = int(c.goods.get(w.carry, 0)) + c.hand
	if w.carry == "food":
		c.food.append_array(w.kinds)
	w.carry = ""
	c.hand = 0
	c.job = {}
	_show_load(c)
	changed.emit(c)


func _take_off(c: Cart, w: Villagers.Worker, res: String) -> void:
	var n := mini(HANDFUL, int(c.goods.get(res, 0)))
	c.goods[res] = int(c.goods.get(res, 0)) - n
	if c.goods[res] <= 0:
		c.goods.erase(res)
	var kinds: Array[String] = []
	if res == "food":
		kinds = c.food.slice(0, n)
		c.food = c.food.slice(n)
	_hold(c, w, res, n, kinds)
	_show_load(c)
	changed.emit(c)


## What he has in hand falls where he stands.
func _drop_hand(c: Cart, w: Villagers.Worker) -> void:
	if c.hand > 0 and w.carry != "":
		_spill(w.carry, c.hand, w.pos, w.kinds)
	c.hand = 0
	w.carry = ""


static func _in_place(st: Storage, place: Variant, res: String) -> int:
	if place is Storage.Pile:
		return (place as Storage.Pile).available(res) if st.has_pile(place) else 0
	return int(st.contents(place).get(res, 0))


# --- home again ---

## Back onto its stand, then the ox into the byre.
func _unhitch(c: Cart, w: Villagers.Worker, delta: float) -> void:
	_stand(w)
	if c.hitched:
		var stand := _stand_pose(c)
		c.t = minf(c.t + delta / 1.4, 1.0)
		c.front = c.front.lerp(stand[0], c.t)
		c.tail = c.tail.lerp(stand[1], c.t)
		c.at = c.front
		if c.t >= 1.0:
			c.hitched = false
			c.way = PackedVector2Array([_byre(c)])
			c.way_i = 0
		return
	if _lead(c, w, delta):
		_done(c, w)


## The round is over: he is a villager like any again.
func _done(c: Cart, w: Villagers.Worker) -> void:
	w.cart = null
	_park(c)
	w.state = Villagers.St.WAIT
	w.timer = 0.5
	changed.emit(c)


## The ox in its byre, the cart on its stand.
func _park(c: Cart) -> void:
	var stand := _stand_pose(c)
	c.front = stand[0]
	c.tail = stand[1]
	c.at = _byre(c)
	c.face = -(c.front - c.tail).normalized().orthogonal() # (side on, to its hay)
	if c.face.dot(_meta_at(c, "cart") - c.at) > 0.0:
		c.face = -c.face
	c.hitched = false
	c.step = Step.HOME
	c.aim = -1
	c.goods = {}
	c.food = []
	c.want = {}
	c.job = {}
	_show_load(c)


# ---------------------------------------------------------------------------
# Attacked
# ---------------------------------------------------------------------------

## A blow fell on the ox or its driver.
func _alarm(c: Cart) -> void:
	c.calm = 0.0
	var w := c.driver
	if w == null or w.cart != c or c.step not in [Step.LOAD, Step.ROAD, Step.COLLECT, Step.UNLOAD]:
		return
	_drop_hand(c, w)
	c.job = {}
	c.back = c.step
	_say(w, "attack", ["Beasts! On the road!", "They're after the ox!"], 20.0)
	if _guarded(c):
		c.step = Step.HALT
		_stand(w)
	else:
		_run(c, w)


## The soldiers fight: he keeps the cart between himself and the beast.
func _cover(c: Cart, w: Villagers.Worker, delta: float) -> void:
	_stand(w)
	var beast: Object = map.beasts().fighter_near(c.at, CALM_REACH)
	if beast == null:
		return
	var mid := (c.at + c.tail) * 0.5
	var off: Vector2 = mid - map.beasts().ground(beast)
	var to := _walkable(mid + (off.normalized() if off.length() > 0.1 else Vector2.RIGHT) * 2.0)
	if w.pos.distance_to(to) > 0.4:
		# (Round the cart, not through it.)
		var here := w.pos - mid
		var turn := here.angle_to(to - mid)
		if absf(turn) > 0.5:
			to = mid + here.rotated(signf(turn) * 0.5).normalized() * 2.0
		_toward(w, to, w.folk.speed * RUN * delta)


func _run(c: Cart, w: Villagers.Worker) -> void:
	c.step = Step.FLEE
	_foot(c, w, _walkable(map.town_near(w.pos).spawn_pos))


func _flee(c: Cart, w: Villagers.Worker, delta: float) -> void:
	var day := w.folk._working_hours(w)
	var there := c.foot_i >= c.foot.size()
	if there or (day and w.pos.distance_to(c.at) > FLEE):
		_stand(w)
		w.sprite.visible = day or not there # (at dark: taken in there)
	else:
		_stride(c, w, delta, RUN)
	if not _is_calm(c) or not day:
		return
	w.sprite.visible = true
	if c.ox:
		c.step = Step.RETURN
		_foot(c, w, _beside(c))
	else:
		c.step = Step.FOOT
		_foot(c, w, _walkable(w.work))


## Back at the cart: on with what they were at.
func _resume(c: Cart, w: Villagers.Worker) -> void:
	c.job = {}
	if not c.ox:
		c.step = Step.FOOT
		_foot(c, w, _walkable(w.work))
		return
	c.hitched = true
	var back := c.back
	c.back = Step.ROAD
	if back == Step.LOAD or back == Step.UNLOAD:
		c.step = back
		return
	if c.aim < 0:
		c.aim = c.town
	# Too late to get there: to the nearer of the two.
	if c.aim != c.town and not _in_time(c, w, _secs(w, map.cart_paths().path(c.front, _town(c.aim).spawn_pos))) \
			and c.front.distance_to(_town(c.town).fire_pos) < c.front.distance_to(_town(c.aim).fire_pos):
		c.aim = c.town
	_set_out(c, w, c.aim)


func _is_calm(c: Cart) -> bool:
	return c.calm > CALM and map.beasts().fighter_near(c.at, CALM_REACH) == null


## Soldiers by the cart.
func _guarded(c: Cart) -> bool:
	var men := map.spearmen().people()
	return men.values().any(func(p: Vector2) -> bool: return p.distance_to(c.at) < GUARD_REACH)


## The ox falls: the load lies on the road, the cart broken beside it.
func _ox_dies(c: Cart) -> void:
	c.ox = false
	for r: String in c.goods:
		_spill(r, c.goods[r], c.tail, c.food)
	c.goods = {}
	c.food = []
	_show_load(c)
	var wreck := Node3D.new()
	var body := MeshInstance3D.new()
	body.mesh = SHAPES.wreck()
	wreck.add_child(body)
	body.transform = _pose(c)
	var fallen := _ox_sprite()
	fallen.frame_coords = Vector2i(0, 3)
	fallen.flip_h = c.sprite.flip_h
	fallen.position = _ground(c.at) + Vector3.UP * 0.03
	# (The cart's wreck is cleared away after WRECK_DAYS; the ox decays where
	# it fell, as all the dead do.)
	var fx := map.spearmen().fx
	fx.add_child(fallen)
	fx.decay(fallen, null, fallen.queue_free)
	add_child(wreck)
	_wrecks.append([wreck, _days + WRECK_DAYS])
	if c.driver != null and c.driver.cart == c:
		_say(c.driver, "dead", ["They killed the ox!"], 5.0)
		if c.step == Step.HALT:
			c.calm = 0.0
		elif c.step not in [Step.FLEE, Step.FOOT]:
			_run(c, c.driver)
	else:
		_park(c)


## Goods on the ground at `p`: a settlement's own near its fire, else nobody's.
func _spill(res: String, n: int, p: Vector2, kinds: Array[String] = []) -> void:
	var at := _walkable(p)
	var t := map.town_near(at)
	if at.distance_to(t.fire_pos) < OWN_REACH:
		t.storage.deposit(res, n, at, null, false, "", kinds)
	else:
		loose.deposit(res, n, at, null, false, "", kinds)


# ---------------------------------------------------------------------------
# Moving
# ---------------------------------------------------------------------------

func _stand(w: Villagers.Worker) -> void:
	w.state = Villagers.St.WAIT
	w.timer = 1.0
	w.path = PackedVector2Array()


## On foot to `to` (a few steps the ways would lead round about: straight).
func _foot(c: Cart, w: Villagers.Worker, to: Vector2) -> void:
	c.foot = map.player_paths.path(w.pos, to)
	c.foot_i = 0
	var d := w.pos.distance_to(to)
	if d < NEAR * 1.5 and _length(w.pos, c.foot) > d * 2.0 + 2.0:
		c.foot = PackedVector2Array([to])


## On foot along c.foot; true at its end.
func _stride(c: Cart, w: Villagers.Worker, delta: float, pace := 1.0) -> bool:
	var here := w.pos
	var step := w.folk.speed * pace * delta * map.overlay.walk_factor(here)
	w.state = Villagers.St.TO_SOURCE
	w.path = c.foot
	w.path_i = c.foot_i
	while c.foot_i < c.foot.size():
		var to := c.foot[c.foot_i] - here
		if to.length() > step:
			w.folk._place(w, here + to.normalized() * step)
			w.target = c.foot[c.foot_i]
			w.path_i = c.foot_i
			return false
		here = c.foot[c.foot_i]
		step -= to.length()
		c.foot_i += 1
	w.folk._place(w, here)
	return true


func _way(c: Cart, to: Vector2) -> void:
	c.way = map.cart_paths().path(c.front, to)
	c.way_i = 0


## The cart along c.way, the driver beside his ox (it waits for him); true at
## the way's end.
func _roll(c: Cart, w: Villagers.Worker, delta: float) -> bool:
	var by := _beside(c)
	if w.pos.distance_to(by) > 1.3 and not c.moving:
		# (Coming up to it, straight: never far.)
		_toward(w, by, w.folk.speed * 1.5 * delta)
		return false
	if c.way_i >= c.way.size():
		c.moving = false
		_stand(w)
		return true
	var step := w.folk.speed * PACE * delta * map.overlay.walk_factor(c.front)
	var here := c.front
	while c.way_i < c.way.size():
		var to := c.way[c.way_i] - here
		if to.length() > step:
			here += to.normalized() * step
			break
		here = c.way[c.way_i]
		step -= to.length()
		c.way_i += 1
	_move(c, here)
	_toward(w, _beside(c), w.folk.speed * 2.4 * delta)
	return false


## The ox to `front`, the axle drawn after it.
func _move(c: Cart, front: Vector2) -> void:
	var d := front - c.front
	if d.length() > 0.0001:
		c.face = c.face.lerp(d.normalized(), 0.25).normalized()
		c.stride += d.length()
	c.moving = true
	c.front = front
	c.at = front
	var pull := front - c.tail
	var before := c.tail
	if pull.length() > 0.01:
		c.tail = front - pull.normalized() * SHAFT
	var turn := (c.tail - before).dot(pull.normalized()) / SHAPES.WHEEL_R
	for wheel in c.wheels:
		wheel.rotation.z -= turn


## The ox by itself along c.way (byre, shafts), he beside it; true there.
func _lead(c: Cart, w: Villagers.Worker, delta: float) -> bool:
	if c.way_i >= c.way.size():
		c.moving = false
		return true
	var to := c.way[c.way_i] - c.at
	var step := w.folk.speed * 0.9 * delta
	c.moving = true
	if to.length() <= step:
		c.at = c.way[c.way_i]
		c.way_i += 1
	else:
		c.at += to.normalized() * step
		c.face = c.face.lerp(to.normalized(), 0.25).normalized()
		c.stride += step
	_toward(w, c.at + c.face * 0.85 + c.face.orthogonal() * 0.3, w.folk.speed * 1.3 * delta)
	return false


func _toward(w: Villagers.Worker, to: Vector2, step: float) -> void:
	var d := to - w.pos
	w.path = PackedVector2Array()
	if d.length() < 0.02:
		return
	w.state = Villagers.St.TO_SOURCE
	w.target = w.pos + d.normalized()
	w.folk._place(w, w.pos + d.limit_length(step))


## Beside the ox, on the side one sees him.
func _beside(c: Cart) -> Vector2:
	var cam := get_viewport().get_camera_3d()
	var out := c.face.orthogonal()
	if cam:
		var b := cam.global_basis.z
		var s := out.dot(Vector2(b.x, b.z).normalized())
		if absf(s) > 0.25:
			c.side = signf(s)
	var p := c.at + out * c.side * 0.72 + c.face * 0.15
	return p if map.generator.water_at(p) == -INF else c.at + out * c.side * 0.35


## By the cart's bed: the side of it, or its end, he is at soonest.
func _by_cart(c: Cart, w: Villagers.Worker) -> Vector2:
	var dir := (c.front - c.tail).normalized()
	var out := dir.orthogonal()
	var best := c.tail - dir * 1.2
	var best_d := INF
	for p: Vector2 in [c.tail - dir * 0.35 + out * 0.8, c.tail - dir * 0.35 - out * 0.8, c.tail - dir * 1.2]:
		var d := _length(w.pos, map.player_paths.path(w.pos, p))
		if d < best_d:
			best = p
			best_d = d
	return best


static func _length(from: Vector2, way: PackedVector2Array) -> float:
	var d := 0.0
	for p in way:
		d += from.distance_to(p)
		from = p
	return d


## Where in `town` good `res` goes, coming from `from`: the door of the store
## taking it, else beside the fire.
func _goal(town: int, res: String, from: Vector2) -> Vector2:
	var t := _town(town)
	var b := t.storage.storage_for(from, res) if res != "" else null
	if b != null:
		return Storage.door(b)
	var off := from - t.fire_pos
	return _walkable(t.fire_pos + (off.normalized() if off.length() > 0.1 else Vector2.RIGHT) * 3.6)


## Where the ox stops, coming from `from`, for the cart to stand by `p`.
func _stop_by(p: Vector2, from: Vector2) -> Vector2:
	var best := _walkable(p)
	var best_s := INF
	for ring: float in [2.0, 3.0, 4.0]:
		for k in 12:
			var q := p + Vector2.from_angle(TAU * k / 12.0) * ring
			if _walkable(q).distance_to(q) > 0.35:
				continue
			var dir := (q - from).normalized()
			var behind := q - dir * SHAFT
			var s := q.distance_to(from) + absf(behind.distance_to(p) - 1.7) * 3.0 \
				+ _walkable(behind).distance_to(behind) * 4.0
			for at: Vector2 in [q + dir * 0.6, behind]: # (not into the fire, nor its benches)
				s += maxf(FIRE_CLEAR - at.distance_to(map.town_near(p).fire_pos), 0.0) * 12.0
			if s < best_s:
				best = q
				best_s = s
	return best


func _walkable(p: Vector2) -> Vector2:
	return map.player_paths.walkable_position(p)


## Seconds along `way` at the ox's pace.
func _secs(w: Villagers.Worker, way: PackedVector2Array) -> float:
	var s := 0.0
	for i in range(1, way.size()):
		var n := ceili(way[i].distance_to(way[i - 1]) / 3.0)
		for k in n:
			s += way[i].distance_to(way[i - 1]) / n / (w.folk.speed * PACE * map.overlay.walk_factor(way[i - 1].lerp(way[i], (k + 0.5) / n)))
	return s


## Whether something taking `secs` is over before dark.
func _in_time(_c: Cart, w: Villagers.Worker, secs: float) -> bool:
	var per_day: float = clock.day_length / clock.clock_rate() if clock else 240.0
	return w.folk._working_hours(w) and w.folk.time_of_day + secs / per_day < HOME_BY


# ---------------------------------------------------------------------------
# The station and its looks
# ---------------------------------------------------------------------------

func _process(delta: float) -> void:
	if map == null or map.generator == null:
		return
	_days += delta * (clock.clock_rate() / clock.day_length if clock else 1.0 / 240.0)
	_look_in -= delta
	if _look_in <= 0.0:
		_look_in = 0.5
		_look_round()
	var cam := get_viewport().get_camera_3d()
	for c in _carts:
		c.calm += delta
		var w := c.driver
		if w != null and w.cart == c:
			# (He is hit: the cart stops too.)
			if w.has_meta("cart_health") and w.health < float(w.get_meta("cart_health")) - 0.01:
				_alarm(c)
			w.set_meta("cart_health", w.health)
		elif c.step != Step.LEFT:
			c.moving = false
		if c.ox and c.health < OX_HEALTH:
			var share := 1.0 if c.step == Step.HOME else 0.2
			c.health = minf(c.health + OX_HEALTH * MEND * share * delta / 240.0, OX_HEALTH)
		_draw(c, cam)
	loose.set_night(map.settlements[0].villagers.night)


## New stations get their ox and cart; those gone take it with them.
func _look_round() -> void:
	for c: Cart in _carts.duplicate():
		if not is_instance_valid(c.station.node) or not map.village().buildings.has(c.station):
			var w := _driver_of(c)
			for r: String in c.goods:
				_spill(r, c.goods[r], c.tail, c.food)
			c.goods = {}
			c.food = []
			if w != null:
				w.folk._to_helping(w)
			_carts.erase(c)
			c.queue_free()
	for b in map.village().buildings:
		if b.def_id == STATION and cart_at(b) == null:
			_add(b)
	for c in _carts:
		_find_driver(c)
		# (Seen coming, not only once they strike.)
		if c.step in [Step.LOAD, Step.ROAD, Step.COLLECT, Step.UNLOAD] and map.beasts().fighter_near(c.at, SEES) != null:
			_alarm(c)
	for e: Array in _wrecks.duplicate():
		if _days >= float(e[1]):
			(e[0] as Node).queue_free()
			_wrecks.erase(e)


## The driver's place open (he died): a helper takes it, so that the ox is not
## left standing until a newcomer comes.
func _find_driver(c: Cart) -> void:
	var folk := _town(c.town).villagers
	if _driver_of(c) != null or folk.stopped.has(c.station) or folk.broken.has(c.station):
		return
	for i in folk._open_jobs.size():
		if folk._open_jobs[i][3] == c.station:
			folk._open_jobs.remove_at(i)
			folk._fit_crew(c.station)
			return


func _add(b: PlacedBuilding) -> void:
	var c := Cart.new()
	c.name = "OxCart"
	c.set_meta("charge_name", "the ox cart")
	c.set_meta("guard_radius", 2.6)
	c.station = b
	c.town = b.town
	add_child(c)
	c.body = Node3D.new()
	c.body.top_level = true
	c.add_child(c.body)
	var bed := MeshInstance3D.new()
	bed.mesh = SHAPES.cart()
	c.body.add_child(bed)
	for s: float in [-1.0, 1.0]:
		var wheel := MeshInstance3D.new()
		wheel.mesh = SHAPES.wheel()
		wheel.position = SHAPES.AXLE + Vector3(0, 0, 0.5 * s)
		c.body.add_child(wheel)
		c.wheels.append(wheel)
	c.pack = Node3D.new()
	c.pack.position = SHAPES.BED
	c.body.add_child(c.pack)
	c.sprite = _ox_sprite()
	c.sprite.top_level = true
	c.add_child(c.sprite)
	c.bar = Villagers.health_bar()
	c.bar.top_level = true
	c.add_child(c.bar)
	_carts.append(c)
	_park(c)
	_draw(c, get_viewport().get_camera_3d())


func _ox_sprite() -> Sprite3D:
	var s := Sprite3D.new()
	s.texture = SHEET
	s.hframes = SHEET.get_width() / CELL.x
	s.vframes = SHEET.get_height() / CELL.y
	s.pixel_size = CameraController.SPRITE_PIXEL
	s.centered = false
	s.offset = Vector2(-CELL.x * 0.5, -1)
	s.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	s.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	s.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
	s.shaded = true
	Villagers.lit(s)
	s.add_child(Villagers.blob_shadow(1.7))
	return s


func _draw(c: Cart, cam: Camera3D) -> void:
	c.position = _ground(c.tail)
	c.body.visible = c.ox
	c.sprite.visible = c.ox
	c.bar.visible = c.ox and c.health < OX_HEALTH - 0.01 and c.step != Step.HOME
	if not c.ox or cam == null:
		return
	c.body.global_transform = _pose(c)
	c.sprite.global_position = _ground(c.at) + Vector3.UP * 0.02
	var right := Vector2(cam.global_basis.x.x, cam.global_basis.x.z).normalized()
	var across := c.face.dot(right)
	var row := 0
	if absf(across) < 0.6:
		row = 1 if c.face.dot(Vector2(-right.y, right.x)) > 0.0 else 2
	c.sprite.flip_h = across < 0.0 if row == 0 else false
	c.sprite.frame_coords = Vector2i(int(c.stride * 2.6) % 4 if c.moving else 0, row)
	if c.bar.visible:
		c.bar.texture = Villagers.health_bar_texture(c.health, OX_HEALTH)
		c.bar.global_position = c.sprite.global_position + CameraController.upright(cam) * (19.0 * CameraController.SPRITE_PIXEL)


## The cart's place: from the shafts' front back to the axle, as the ground lies.
func _pose(c: Cart) -> Transform3D:
	var f := _ground(c.front)
	var x := f - _ground(c.tail)
	x = x.normalized() if x.length() > 0.01 else Vector3.RIGHT
	var z := x.cross(Vector3.UP).normalized()
	return Transform3D(Basis(x, z.cross(x), z), f)


func _ground(p: Vector2) -> Vector3:
	return Vector3(p.x, map.generator.walk_at(p) + 0.02, p.y)


## The load on the bed as the goods' icons (Storage's stacks, as on a boat's
## deck): a stack per good, along the bed, lit like the ox.
func _show_load(c: Cart) -> void:
	for sp in c.pack.get_children():
		sp.queue_free()
	var kinds: Array = Buildings.STORED.filter(func(r: String) -> bool: return int(c.goods.get(r, 0)) > 0)
	for i in kinds.size():
		var r: String = kinds[i]
		var sp := Sprite3D.new()
		sp.texture = Storage._stack_texture(r, clampi(ceili(int(c.goods[r]) / float(Storage.PER_ICON)), 1, Storage.MAX_STACK), c.food if r == "food" else [])
		sp.pixel_size = CameraController.SPRITE_PIXEL
		sp.centered = false
		sp.offset = Vector2(-floorf(sp.texture.get_width() * 0.5), 0)
		sp.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		sp.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
		sp.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
		sp.shaded = true
		sp.double_sided = true
		sp.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		sp.position = Vector3(((i + 0.5) / kinds.size() - 0.5) * SHAPES.BED_SIZE.x * 0.6, 0, 0)
		Villagers.lit(sp)
		c.pack.add_child(sp)


## The station's model at rest (it bounces as it goes up): [front, axle] of
## the cart on its stand.
func _rest(c: Cart) -> Transform3D:
	var node := c.station.node
	var sc: float = map.generator.settings.cell_size / 6.0 * Village.SCALE * Village._style_scale(STATION)
	return Transform3D(Basis(Vector3.UP, node.rotation.y).scaled(Vector3.ONE * sc), node.position)


func _meta_at(c: Cart, key: String) -> Vector2:
	var p: Vector3 = _rest(c) * ((c.station.node as MeshInstance3D).mesh.get_meta(key, Vector3.ZERO) as Vector3)
	return Vector2(p.x, p.z)


func _out(c: Cart) -> Vector2:
	var z := _rest(c).basis.z.normalized()
	return Vector2(z.x, z.z)


func _stand_pose(c: Cart) -> Array:
	var f := _meta_at(c, "cart")
	return [f, f - _out(c) * SHAFT]


func _byre(c: Cart) -> Vector2:
	return _meta_at(c, "ox")


## In front of the stand, where a cart coming home stops.
func _before_stand(c: Cart) -> Vector2:
	return _walkable(_meta_at(c, "cart") + _out(c) * 0.8)


func _town(id: int) -> Settlement:
	return map.settlements[clampi(id, 0, map.settlements.size() - 1)]


func _name(id: int) -> String:
	var n := _town(id).title
	return n if n == "" or n.begins_with("The ") else "the " + n


func _driver_of(c: Cart) -> Villagers.Worker:
	for w in _town(c.town).villagers._workers:
		if w.workplace == c.station:
			return w
	return null


## `w` says one of `lines`, at most every `again` seconds each kind.
func _say(w: Villagers.Worker, kind: String, lines: Array, again := 80.0) -> void:
	var now := Time.get_ticks_msec() / 1000.0
	if now - float(_said.get(kind, -INF)) < again:
		return
	_said[kind] = now
	said.emit(w, lines[randi() % lines.size()])
