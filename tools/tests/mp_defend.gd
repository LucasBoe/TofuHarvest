extends Node
## Test: there is no war between players, only defence (Neighbours._struck).
## Ada's people (player 0) come to Bo's settlement (1); Cy's (2) stand by.
## One scene a run, well under a minute:
##   tools/mplab.py --players 3 --seed 11 --time 75 --script tools/tests/mp_defend.gd --grep '^DEF' -- --def=attack
##   pass    they stand side by side: nothing happens
##   attack  one of Ada's is sent at one of Bo's: he strikes back, his free comrade
##           10 m off comes; not the one 30 m off, nor the one told to hold
##   folk    one of Ada's is sent at a villager of Bo's: Bo's free man near comes
##   chase   Ada's is called off: they let him go, walk back, and leave him alone
##           when he comes by again
##           (with --seed 23: on 11 three players' homes are cut off from each other)
##   hall    two of Ada's strike Bo's hall: Bo's free men near come (ram: with a ram)
##   stray   an axe and an arrow going past people who have no part in it
##   lords   Ada's lord is sent at Bo's: how often each of them falls
##   battle  eight of Ada's are sent at eight of Bo's, of all arms; whoever of hers is
##           left goes home after a minute: then it is over for everybody
## "DEF ok ..." / "DEF WRONG ..." for each thing looked at. (Bo is whoever is player 1.)
## --def-shot=folder: the screens before and just after the first blow, one of the
## other's men selected (needs windows: --windowed --window-of 0,1).
## Each player counts the seconds since their own map was ready: on a busy computer
## these are some seconds apart, so only what holds at any time is looked at.

const TOUGH := 400.0
var level: MultiplayerLevel
var sp: Spearmen
var args := Level.user_args()
var scene: String = args.get("def", "attack")
var me := 0
var t := 0.0
var step := 0
var spot := Vector2.INF # where it happens
var hall := Vector2.INF
var men := {} # name -> Spearman (ours)
var began := {} # name -> when he first went for somebody
var said: Array[String] = []
var blow := -1.0 # when the first blow fell on Bo's (t)
var far := {} # name -> how far from the spot at most
var falls := 0
var shots := {} # which -> when he was selected for it (INF: taken)


func _process(delta: float) -> void:
	if level == null:
		var l := get_tree().current_scene as MultiplayerLevel
		if l == null or not Net.running or l.neighbours == null:
			return
		_set_up(l)
	t += delta
	for n: String in men:
		var s: Spearmen.Spearman = men[n]
		if s.prey != null and not began.has(n):
			began[n] = t
		far[n] = maxf(far.get(n, 0.0), s.pos.distance_to(spot))
	if blow < 0.0 and _hurt():
		blow = t
	if args.has("def-shot") and me < 2:
		_shoot("after" if blow >= 0.0 and t > blow + 1.0 else "before" if blow < 0.0 and t > 6.0 else "")
	call("_" + scene)


func _shoot(which: String) -> void:
	if which == "" or shots.get(which, 0.0) == INF:
		return
	if not shots.has(which):
		shots[which] = t
		level.outlaws.select(level.outlaws.index_of(_theirs(1 - me, spot)))
	elif t > shots[which] + 0.6:
		shots[which] = INF
		get_viewport().get_texture().get_image().save_png("%s/%s_%d.png" % [args["def-shot"], which, me])


func _set_up(l: MultiplayerLevel) -> void:
	level = l
	sp = l.map.spearmen()
	me = Net.my_slot
	if Net.hosting():
		l.map.monsters().guarded = false
		l.day_night.time_of_day = 0.3
		l.set_game_speed(2.0)
	for i in sp.count():
		sp.man(i).hold = true # (those from the start: out of it)
	l.neighbours.noticed.connect(func(text: String) -> void: said.append(text))
	var b: PlacedBuilding = l.map.village().starts[1].buildings[0]
	hall = Vector2(b.node.position.x, b.node.position.z)
	spot = _open_ground()
	l.player.fell.connect(func() -> void: falls += 1)
	if args.has("def-shot"):
		l.rig.pan_to(spot)


## Open ground by Bo's settlement, the same on every machine.
func _open_ground() -> Vector2:
	for off in [22.0, 26.0, 30.0, 34.0]:
		for k in 36:
			var way := Vector2.from_angle(k * TAU / 36.0)
			var p: Vector2 = hall + way * off
			if [Vector2.ZERO, Vector2(10, 0), Vector2(30, 0), Vector2(0, 10), Vector2(0, -4), Vector2(-6, 0), Vector2(-12, 0),
					Vector2(4, 4), Vector2(-4, 4), Vector2(-17, 0), Vector2(-15, 4), Vector2(-15, -4)].all(func(o: Vector2) -> bool:
						var q := p + o
						return sp.paths.walkable_position(q).distance_to(q) < 0.4 and q.distance_to(hall) > 8.0):
				return p
	return sp.paths.walkable_position(hall + Vector2(22, 0))


func _man(n: String, at: Vector2, arm := "spear", hold := false, tough := true) -> void:
	var s := sp.post(at, arm)
	if tough:
		s.max_health = TOUGH
		s.health = TOUGH
	men[n] = s
	sp.send([sp._men.find(s)], at, hold)


func _no(n: String) -> int:
	return sp._men.find(men[n])


## Player `slot`'s soldier (or lord) nearest to `p`, as we see him.
func _theirs(slot: int, p: Vector2, lord := false) -> Outlaws.Outlaw:
	var best: Outlaws.Outlaw = null
	for o in level.outlaws._all:
		if o.far and o.slot == slot and not o.civil and (o.arm == "") == lord and (best == null or o.pos.distance_to(p) < best.pos.distance_to(p)):
			best = o
	return best


func _hurt() -> bool:
	return men.values().any(func(s: Spearmen.Spearman) -> bool: return s.health < s.max_health) \
		or level.map.damage.hurt(level.map.village().starts[1].buildings[0]) > 0.0


func check(ok: bool, what: String) -> void:
	print("DEF %s %s: %s" % ["ok   " if ok else "WRONG", Net.my_name, what])


func _attack_words() -> int:
	return said.filter(func(x: String) -> bool: return x.contains("attack")).size()


func _done() -> void:
	print("DEF said %s: %s; went for somebody: %s" % [Net.my_name, said, began])
	check(not said.any(func(x: String) -> bool: return x.contains("war") or x.contains("fighting")), "no word of war")
	step = 99
	await get_tree().create_timer(4.0, true, false, true).timeout # (the others are not as far yet)
	get_tree().quit()


# --- the scenes -----------------------------------------------------------

func _pass() -> void:
	if step == 0 and t > 2.0:
		step = 1
		var at := spot + [Vector2.ZERO, Vector2(3, 0), Vector2(0, -4)][me] as Vector2
		_man("spear", at)
		_man("bow", at + Vector2(0, 3), "bow")
		_man("shield", at + Vector2(0, 6), "shield")
	elif step == 1 and t > 26.0:
		check(began.is_empty() and not _hurt(), "side by side, nobody fights")
		check(_attack_words() == 0, "nothing said")
		_done()


func _attack() -> void:
	if step == 0 and t > 2.0:
		step = 1
		match me:
			0:
				_man("sent", spot + Vector2(-6, 0))
				_man("friend", spot + Vector2(-12, 0))
			1:
				_man("struck", spot)
				_man("near", spot + Vector2(10, 0))
				_man("far", spot + Vector2(30, 0))
				_man("held", spot + Vector2(0, 10), "spear", true)
			2:
				_man("by", spot + Vector2(0, -4))
	elif step == 1 and t > 10.0:
		step = 2
		if me == 0:
			check(began.is_empty(), "nobody fights before the order")
			var x := _theirs(1, spot)
			print("DEF before: ", level.outlaws.describe(level.outlaws.index_of(x)))
			sp.attack(_no("sent"), x)
	elif step == 2 and t > 20.0:
		if me == 0:
			var x := _theirs(1, spot)
			print("DEF during: ", level.outlaws.describe(level.outlaws.index_of(x)))
			check(began.has("friend"), "his friend 6 m behind helps once he is struck")
			check(_attack_words() == 0, "the one who struck first is not told he is attacked")
			check(level.neighbours.attackers(1) > 0, "Bo's who strike back count as at us")
		elif me == 1:
			check(blow > 0.0 and began.get("struck", 99.0) < blow + 2.0, "the one struck strikes back (blow at %.1f)" % blow)
			check(began.values().all(func(at: float) -> bool: return at >= blow - 0.1), "nobody went for anyone before that")
			check(began.get("near", 99.0) < blow + 3.0, "his free comrade 10 m off comes")
			check(not began.has("far"), "the one 30 m off stays")
			check(not began.has("held"), "the one told to hold stays")
			check(_attack_words() == 1, "told once: Ada attacks you")
		else:
			check(began.is_empty() and not _hurt() and said.is_empty(), "Cy's man 4 m off has no part in it")
		_done()


func _folk() -> void:
	if step == 0 and t > 2.0:
		step = 1
		if me == 0:
			_man("sent", hall + (spot - hall).normalized() * 12.0)
		elif me == 1:
			_man("near", hall - (spot - hall).normalized() * 9.0)
	elif step == 1 and t > 8.0:
		step = 2
		if me == 0:
			var x: Outlaws.Outlaw = null
			for o in level.outlaws._all:
				if o.far and o.slot == 1 and o.civil and level.outlaws.targetable(o) \
						and (x == null or o.pos.distance_to(hall) < x.pos.distance_to(hall)):
					x = o
			print("DEF villager %s, %.0f m from the hall" % [x.name if x else "none out of doors", x.pos.distance_to(hall) if x else 0.0])
			if x:
				sp.attack(_no("sent"), x)
	elif step == 2 and t > 26.0:
		if me == 1:
			check(_attack_words() == 1, "told once: Ada attacks you")
			check(began.has("near"), "the free man near comes to help")
		_done()


func _chase() -> void:
	if step == 0 and t > 2.0:
		step = 1
		if me == 0:
			_man("sent", spot + Vector2(-6, 0))
		elif me == 1:
			for k in 4:
				_man("man%d" % k, spot + [Vector2.ZERO, Vector2(4, 4), Vector2(-4, 4), Vector2(10, 0)][k] as Vector2)
	elif step == 1 and t > 10.0:
		step = 2
		if me == 0:
			sp.attack(_no("sent"), _theirs(1, spot))
	elif step == 2 and t > 14.0:
		step = 3
		if me == 0: # (home, his own legs)
			var home: PlacedBuilding = level.map.village().starts[0].buildings[0]
			sp.send([_no("sent")], Vector2(home.node.position.x, home.node.position.z), true)
		far.clear()
	elif step == 3 and t > 40.0:
		step = 4
		if me == 1:
			check(began.size() >= 3, "%d of 4 went for him" % began.size())
			check(far.values().max() < 27.0, "they followed him %.0f m at most" % far.values().max())
			check(men.values().all(func(s: Spearmen.Spearman) -> bool: return s.prey == null and s.pos.distance_to((s.charge as Spearmen.Post).at) < 3.0),
				"all back at their places")
			check(level.neighbours.attackers(0) == 0, "nobody of Ada's counts as at us any more")
			began.clear()
			said.clear()
		elif me == 0:
			print("DEF he got %.0f m away" % men["sent"].pos.distance_to(spot))
			check(level.neighbours.attackers(1) == 0, "nobody of Bo's counts as at us any more")
			sp._place(men["sent"], sp.paths.walkable_position(spot + Vector2(-14, 0)))
			sp.send([_no("sent")], spot + Vector2(-2, -3), true)
	elif step == 4 and t > 56.0:
		if me == 1:
			var him := _theirs(0, spot)
			check(him.pos.distance_to(spot) < 6.0, "he is back, %.0f m off" % him.pos.distance_to(spot))
			check(began.is_empty() and said.is_empty(), "and is left alone")
		_done()


func _hall() -> void:
	_at_hall(false)


func _ram() -> void:
	_at_hall(true)


func _at_hall(ram: bool) -> void:
	var b: PlacedBuilding = level.map.village().starts[1].buildings[0]
	var out := (spot - hall).normalized()
	if step == 0 and t > 2.0:
		step = 1
		if me == 0:
			for k in 6 if ram else 2:
				_man("a%d" % k, hall + out.rotated(0.25 * k - 0.6) * 11.0)
			if ram:
				level.dev_ram(hall + out * 12.0)
		elif me == 1:
			_man("near", hall + out.rotated(1.7) * 13.0)
			_man("near2", hall + out.rotated(-1.7) * 13.0)
			_man("far", spot + out * 16.0)
	elif step == 1 and t > 10.0:
		step = 2
		if me == 0 and ram:
			var r: Rams.Ram = level.rams.all.back()
			print("DEF ram taken: ", level.rams.take(r, men.keys().map(_no)))
			level.rams.ram_building(r, b)
		elif me == 0:
			sp.batter(men.keys().map(_no), b)
	elif step == 2 and t > (36.0 if ram else 24.0):
		if me == 1:
			check(blow > 0.0, "the hall is struck (at %.1f), %.0f %% broken" % [blow, 100.0 * level.map.damage.hurt(b)])
			check(began.get("near", 99.0) < blow + 3.0 and began.get("near2", 99.0) < blow + 3.0, "both free men near come")
			check(not began.has("far"), "the one %.0f m off stays" % (spot + out * 16.0).distance_to(hall))
			check(_attack_words() == 1, "told once: Ada attacks you")
		elif me == 2:
			check(said.is_empty(), "nothing said to Cy")
		_done()


func _stray() -> void:
	if step == 0 and t > 2.0:
		step = 1
		match me:
			0:
				_man("axe", spot + Vector2(-6, 0), "axe")
				_man("bow", spot + Vector2(-12, 0), "bow", true)
			1:
				_man("struck", spot)
				_man("shield", spot + Vector2(4, 4), "shield", true)
			2:
				_man("by", spot + Vector2(-0.6, 1.2), "spear", true)
	elif step == 1 and t > 9.0:
		step = 2
		if me == 0:
			var shield := _theirs(1, spot + Vector2(4, 4))
			var by := _theirs(2, spot)
			print("DEF Cy's man stands %.1f m from the one to be struck; the shield-bearer is one: %s" % [by.pos.distance_to(_theirs(1, spot).pos), shield.shield])
			var at := shield.sprite.position + Vector3(0, 0.4, 0)
			var bow: Spearmen.Spearman = men["bow"]
			check(not level.outlaws.catch_arrow(at, RefCounted.new(), bow.pos, bow), "an arrow at something else goes past Bo's shield")
			sp.attack(_no("axe"), _theirs(1, spot))
	elif step == 2 and t > 11.0:
		step = 3
	elif step == 3 and t > 20.0:
		step = 4
		if me == 2:
			check(not _hurt() and said.is_empty() and began.is_empty(), "the axe swings beside Cy's man: not hurt, not told")
		elif me == 1:
			check((men["struck"] as Spearmen.Spearman).health < TOUGH, "the one meant is hurt")
		else:
			var shield := _theirs(1, spot + Vector2(4, 4))
			var bow: Spearmen.Spearman = men["bow"]
			check(level.outlaws.catch_arrow(shield.sprite.position + Vector3(0, 0.4, 0), _theirs(1, spot), bow.pos, bow),
				"an arrow at his comrade the shield-bearer still catches")
	elif step == 4 and t > 22.0:
		_done()


func _battle() -> void:
	if step == 0 and t > 2.0:
		step = 1
		if me < 2:
			for k in 8:
				_man("m%d" % k, spot + Vector2(-14.0 * (1 - me) + (k / 4) * (3 if me else -3), (k % 4) * 2.5 - 4.0),
					["spear", "spear", "shield", "axe", "spear", "bow", "bow", "spear"][k], false, false)
	elif step == 1 and t > 10.0:
		step = 2
		if me == 0:
			for n: String in men:
				sp.attack(_no(n), _theirs(1, men[n].pos))
	elif step == 2 and t > 70.0:
		step = 3
		_count("after a minute")
		if me == 0:
			var home: PlacedBuilding = level.map.village().starts[0].buildings[0]
			sp.send(_left().map(func(s: Object) -> int: return sp._men.find(s)), Vector2(home.node.position.x, home.node.position.z))
	elif step == 3 and t > 110.0:
		_count("in the end")
		if me < 2:
			check(level.neighbours.attackers(1 - me) == 0, "nobody of the other's counts as at us any more")
			check(_left().all(func(s: Spearmen.Spearman) -> bool: return s.prey == null), "nobody is after anybody")
		if me == 1:
			check(_left().all(func(s: Spearmen.Spearman) -> bool: return s.pos.distance_to((s.charge as Spearmen.Post).at) < 3.0),
				"all who are left are back at their places")
			check(_attack_words() == 1, "told once: Ada attacks you")
		_done()


func _left() -> Array:
	return men.values().filter(func(s: Spearmen.Spearman) -> bool: return sp._men.has(s) and not s.down)


func _count(when: String) -> void:
	print("DEF %s %s: %d of 8 left, %d of the other's at us" % [Net.my_name, when, _left().size(),
		level.neighbours.attackers(1 - me) if me < 2 else 0])


func _lords() -> void:
	var lord := level.player
	if step == 0 and t > 2.0:
		step = 1
		if me < 2:
			lord.teleport(spot + Vector2(-5.0 * (1 - me), 0))
	elif step == 1 and t > 6.0:
		step = 2
		if me == 0:
			var him := _theirs(1, spot, true)
			print("DEF Bo's lord is %.0f m off" % him.pos.distance_to(lord.map_position()))
			level.outlaws.lord_attack(him)
	elif step == 2 and t > 86.0:
		if me < 2:
			print("DEF falls %s: %d in 80 s of the game; now %.0f m from the spot, after somebody: %s" % [Net.my_name, falls,
				lord.map_position().distance_to(spot), level.outlaws.lord_target != null])
		_done()
