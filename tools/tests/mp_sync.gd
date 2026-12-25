extends Node
## Dev (tools/mplab.py --script tools/tests/mp_sync.gd): every --sync-every (2)
## real seconds - at the same moment on every machine of one computer - a line
## "SYNC {json}": what this machine holds true of its own settlement, what it
## shows of each other player's, and what of the world is everyone's.
## tools/tests/mp_sync_compare.py lines the players' lines up.
##   --bot=peace|war|idle  tools/mp_bot.gd plays along
##   --sync-nogo           the host's word to go never reaches the others (lost on the way)
##   --sync-nosettle       without Net's small messages before the start (SETTLE)
##   --sync-throttle       the line's send throttle held open (ENet)
##   --sync-pause=n        every n real seconds one player (by turns) pauses for 3
##   --sync-hop=n          the bot's lord walks about too (every n s)

var level: MultiplayerLevel
var args := Level.user_args()
var _every := 2.0
var _slice := -1
var _full := 0
var _days := 0.0 # by the settlement's own reckoning (Villagers._days_passed)
var _last := -1.0
var _clock_days := 0.0 # what the clock itself did, back and forth
var _back := 0
var _noons := 0
var _dawns := 0
var _pause := 0.0
var _heard := {} # kind of message -> [how many, bytes]
var _paused_at := -1
var _speed_was := 1.0


func _ready() -> void:
	process_mode = PROCESS_MODE_ALWAYS # (everyone waits paused for the start)
	process_priority = 100
	_every = float(args.get("sync-every", "2"))
	_pause = float(args.get("sync-pause", "0"))
	Net.told.connect(func(_slot: int, kind: StringName, d: Array) -> void:
		var h: Array = _heard.get_or_add(String(kind), [0, 0])
		h[0] += 1
		h[1] += (d[1] as PackedByteArray).size() if kind == &"look" else 20)
	Net.told.connect(func(slot: int, kind: StringName, d: Array) -> void:
		if kind == &"sync_beat":
			var was: Array = _beats.get(slot, [0, Time.get_ticks_msec(), 0.0, 0])
			var gap: float = (Time.get_ticks_msec() - int(was[1])) / 1000.0
			_beats[slot] = [d[0], Time.get_ticks_msec(), maxf(gap, float(was[2])), Time.get_ticks_msec() if gap > float(was[2]) else int(was[3])])
	Net.settling = not args.has("sync-nosettle")
	if args.has("bot"):
		add_child((load("res://tools/mp_bot.gd") as GDScript).new())


var _beats := {} # slot -> [number of its last, when, longest wait (s), when that ended]
var _beat_n := 0
var _beat_next := 0
var _go_at := 0
func _process(_d: float) -> void:
	if args.has("sync-nogo") and Net.hosting() and Net.playing and not Net.running and _go_at >= 0: # (no NOGO line in the log: it went the ordinary way, the run shows nothing)
		if Net._ready_slots.has(0):
			_go_at = Time.get_ticks_msec() + 12000
		Net._ready_slots.clear() # (never all there at once: nothing is sent)
		if _go_at > 0 and Time.get_ticks_msec() > _go_at:
			_go_at = -1
			print("NOGO the host goes alone, the others are not told")
			Net._go(true)
		return
	if level == null:
		var l := get_tree().current_scene as MultiplayerLevel
		if l == null or not Net.running or l.neighbours == null:
			return
		level = l
	if not is_instance_valid(level):
		return
	if Time.get_ticks_msec() >= _beat_next: # (rarely, so that it does not mend what it measures)
		_beat_next = Time.get_ticks_msec() + 3000
		_beat_n += 1
		Net.tell(&"sync_beat", [_beat_n])
	var t: float = level.map.settlements[0].villagers.time_of_day
	if _last >= 0.0:
		var d := fposmod(t - _last, 1.0)
		if d < 0.5:
			_days += d
			if fposmod(_last - 0.5, 1.0) + d >= 1.0:
				_noons += 1
			if fposmod(_last - 0.25, 1.0) + d >= 1.0:
				_dawns += 1
		else:
			_back += 1
		_clock_days += wrapf(t - _last, -0.5, 0.5)
	_last = t
	var now := Time.get_unix_time_from_system()
	if _pause > 0.0:
		var k := int(now / _pause)
		if k % Net.starts == Net.my_slot and k != _paused_at and fposmod(now, _pause) < 3.0 and Engine.time_scale > 0.0:
			_paused_at = k
			_speed_was = Engine.time_scale
			level.set_game_speed(0.0)
		elif k == _paused_at and fposmod(now, _pause) >= 3.0 and Engine.time_scale == 0.0:
			level.set_game_speed(_speed_was)
	var slice := int(now / _every)
	if slice != _slice:
		_slice = slice
		_full += 1
		print("SYNC ", JSON.stringify(_dump(slice)))


## How the line to each peer is: [throttle (of 32), round trip ms, loss 0..1].
func _line() -> Dictionary:
	var out := {}
	var mp := multiplayer.multiplayer_peer as ENetMultiplayerPeer
	if mp == null:
		return out
	for id in multiplayer.get_peers():
		var p := mp.get_peer(id) if multiplayer.is_server() or id == 1 else null
		if p == null:
			continue
		if args.has("sync-throttle") and not p.has_meta("held"):
			p.set_meta("held", true)
			p.throttle_configure(1000, 32, 0)
		out[id] = [p.get_statistic(ENetPacketPeer.PEER_PACKET_THROTTLE), p.get_statistic(ENetPacketPeer.PEER_ROUND_TRIP_TIME),
			snappedf(p.get_statistic(ENetPacketPeer.PEER_PACKET_LOSS) / 65536.0, 0.001),
			p.get_statistic(ENetPacketPeer.PEER_ROUND_TRIP_TIME) + 4.0 * p.get_statistic(ENetPacketPeer.PEER_ROUND_TRIP_TIME_VARIANCE)]
	return out


static func _r(p: Vector2) -> Array:
	return [snappedf(p.x, 0.01), snappedf(p.y, 0.01)]


func _harm(b: PlacedBuilding) -> Array:
	return [snappedf(level.map.damage.hurt(b), 0.01), level.map.damage.broken(b)]


func _bld(b: PlacedBuilding, done: bool, p: float) -> Array:
	var n := b.node
	return [b.def_id, b.cell_id, snappedf(n.position.x, 0.02), snappedf(n.position.z, 0.02), snappedf(fposmod(n.rotation.y, TAU), 0.02),
		done, snappedf(p, 0.01)] + _harm(b)


func _dump(slice: int) -> Dictionary:
	var map := level.map
	var nb := level.neighbours
	var v := map.village()
	var me := Net.my_slot
	var full := _full % int(args.get("sync-full", "3")) == 1
	var out := {"t": slice, "line": _line(), "heard": _heard, "beats": _beats, "now": Time.get_ticks_msec(), "slot": me, "ms": Time.get_ticks_msec(), "speed": Engine.time_scale, "tod": snappedf(level.day_night.time_of_day, 0.0001),
		"days": snappedf(_days, 0.0001), "cdays": snappedf(_clock_days, 0.0001), "back": _back, "noons": _noons, "dawns": _dawns, "night_no": map.spearmen()._night,
		"tooldays": snappedf(map.villagers().tools._day, 0.0001), "players": Net.players.keys(), "fps": Engine.get_frames_per_second()}
	# Our own.
	var own := {}
	for i in (v.starts[me].buildings as Array).size():
		own[str(-1 - i)] = _bld(v.starts[me].buildings[i], true, 1.0)
	var built := {}
	for s: Construction.Site in level.construction._sites:
		if not s.wall and not Construction._stands(s):
			built[s.building] = float(s.built) / maxi(s.total, 1)
	for b: PlacedBuilding in nb._site_keys:
		if is_instance_valid(b.node):
			own[str(nb._site_keys[b])] = _bld(b, not built.has(b), built.get(b, 1.0))
	var people := {}
	for f in map.folks():
		for i in f.villager_count():
			var w := f.worker(i)
			if w.sprite.is_visible_in_tree():
				people[str(nb._id_of(w))] = _r(w.pos) + [ceili(w.health / Villagers.MAX_HEALTH * 255.0), 0, nb._look_of(w.sprite)]
	for i in map.spearmen().count():
		var s := map.spearmen().man(i)
		if s.sprite.is_visible_in_tree():
			people[str(nb._id_of(s))] = _r(s.pos) + [ceili(s.health / s.max_health * 255.0), maxi(Neighbours.ARMS.find(Spearmen.arm_of(s)), 0), nb._look_of(s.sprite)]
	people["0"] = _r(level.player.map_position()) + [ceili(level.player.health / PlayerRider.MAX_HEALTH * 255.0), 0, nb._look_of(level.player.sprite())]
	var fields := {}
	for id: int in v.field_farm:
		if nb._site_keys.has(v.field_farm[id]):
			fields[str(id)] = [nb._site_keys[v.field_farm[id]], snappedf(v.field_work.get(id, 1.0), 0.01), v.field_size(id), v.field_drained.has(id)]
	var boats := {}
	for f in map.folks():
		if f.boats:
			for b in f.boats.fleet:
				if nb._boat_ids.has(b):
					boats[str(nb._boat_ids[b])] = [String(b.kind)] + _r(b.pos)
	var rams := {}
	for r in level.rams.all:
		rams[str(r.get_instance_id() & 0xffff)] = _r(Vector2(r.node.position.x, r.node.position.z))
	out["own"] = {"b": own, "p": people, "f": fields, "s": boats, "r": rams,
		"war": range(Net.starts).filter(func(k: int) -> bool: return nb.at_war(k))}
	# The others, as shown here.
	var seen := {}
	for a in nb._others():
		var ab := {}
		for i in (v.starts[a.slot].buildings as Array).size():
			ab[str(-1 - i)] = _bld(v.starts[a.slot].buildings[i], true, 1.0)
		var af := {}
		for key: int in a.mirrors:
			var m: Neighbours.Mirror = a.mirrors[key]
			if is_instance_valid(m.wb.node):
				ab[str(key)] = _bld(m.wb, m.done, m.goal)
			else:
				ab[str(key)] = ["GONE"]
			for id in v.fields_of(m.wb):
				af[str(id)] = [key, snappedf(v.field_work.get(id, 1.0), 0.01), v.field_size(id), v.field_drained.has(id)]
		var ap := {}
		for id: int in a.puppets:
			if not a.people.has(id):
				continue
			var p: Neighbours.Puppet = a.puppets[id]
			var look := 0
			for n: int in a.looks:
				if a.looks[n].texture == p.sprite.texture:
					look = n
			ap[str(id)] = _r(Vector2(p.sprite.position.x, p.sprite.position.z)) + [p.health, p.arm, look]
		var as_ := {}
		for id: int in a.boats:
			as_[str(id)] = [String(a.boats[id].kind)] + _r(a.boats[id].pos)
		var ar := {}
		for id: int in a.rams:
			ar[str(id)] = _r(Vector2(a.rams[id][0].position.x, a.rams[id][0].position.z))
		seen[str(a.slot)] = {"b": ab, "p": ap, "f": af, "s": as_, "r": ar, "war": nb.at_war(a.slot)}
	out["seen"] = seen
	# Everyone's.
	var roads := map.generator.roads.keys()
	roads.sort()
	out["roads"] = roads
	var cells := map.palisades().cells()
	cells.sort()
	out["wallcells"] = cells
	out["wallours"] = nb._walls.keys()
	var owner := {}
	for id: int in nb._their_walls:
		owner[str(id)] = nb._their_walls[id]
	out["walltheirs"] = owner
	var mon := {}
	for m in map.monsters()._monsters:
		if m.state != Monsters.St.HIDDEN and m.state != Monsters.St.DIE:
			mon[str(m.id)] = _r(m.pos)
	out["mon"] = mon
	out["nests"] = map.nests().list().map(func(n: Nests.Nest) -> int: return ceili(n.health) if n.alive else 0)
	out["dead"] = map.spearmen().fx.lying().size()
	out["closed"] = v.closed_ids.keys()
	if full:
		var stakes := []
		for loop: Array in map.palisades()._loops:
			for s: Palisades.Stake in loop:
				stakes.append([snappedf(s.p.x, 0.01), snappedf(s.p.y, 0.01), int(s.h >= Palisades.BLOCK and not s.down), int(s.down), int(s.gate), int(s.plan), snappedf(s.hurt, 0.01)])
		out["stakes"] = stakes
		for kind: String in ["tree", "mushroom"]:
			var spots := map.find_props(kind, Vector2.ZERO, 400.0).map(func(p: Vector2) -> String: return "%.1f,%.1f" % [p.x, p.y])
			spots.sort()
			out[kind + "s"] = spots.size()
			# (Only those of the first list that went: the lists are long.)
			if not _first.has(kind):
				_first[kind] = spots
			var there := {}
			for s: String in spots:
				there[s] = true
			out[kind + "_gone"] = _first[kind].filter(func(s: String) -> bool: return not there.has(s))
			var had := {}
			for s: String in _first[kind]:
				had[s] = true
			out[kind + "_new"] = spots.filter(func(s: String) -> bool: return not had.has(s))
			out[kind + "_first"] = hash(_first[kind])
		out["felled"] = map.timber()._felled.map(func(f: Timber.Felled) -> Array: return _r(f.base) + [f.theirs])
	return out


var _first := {}
