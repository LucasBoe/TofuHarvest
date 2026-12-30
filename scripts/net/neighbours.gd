class_name Neighbours
extends Node3D
## The other players on this machine's map, and ours on theirs (Net). Each
## machine plays only its own settlement and tells the others what is to be
## seen of it:
##   - its people - the lord, soldiers, villagers out of doors: ten times a
##     second where they are and which frame of which sheet they show. A
##     sheet goes over once, the first time it is worn, and is put into the
##     sender's colours here (Net.colours_of).
##   - its boats, likewise.
##   - its building sites as they are laid, grow, finish or are given up, what
##     is upgraded or taken down; its fields, roads, palisades and stone walls,
##     the trees it fells.
## Here those are Puppets (sprites that follow along) and Mirrors (buildings
## that stand there, solid, but are nobody's to click).
##
## The host has the clock and the Stingers with their nests: the others' show
## what it sends (Monsters.mirror). Its Stingers go for everyone's people
## (Monsters.RemotePerson); a sting is told to whoever's they are.
##
## Fighting: a neighbour's people are there to be struck (Outlaws.Outlaw.far,
## one for each Puppet of a person), but nobody goes for them untold. There is
## no war between players, only defence: whoever of theirs strikes one of ours,
## a building or a palisade of ours, and the armed people there with him, are
## gone for by our soldiers near (Outlaw.struck_at, Spearmen._foe_for) until
## they are down, indoors or gone (LET_BE). A blow is told to whoever was
## struck, whose machine reckons it (wounds, death, who answers).
## Buildings and palisades are broken with a ram, as everywhere (Rams), or
## slowly by any soldier (Spearmen.batter), and
## mended by their own people; how damaged they are is told to all.
##
## Goods can be given: the lord selected, a right click on a neighbour's
## building takes him there, and what is in his pack is theirs (ride_to).

## Someone did something worth a line on screen.
signal noticed(text: String)

const FIGURES := 1
const MONSTERS := 2
const BOATS := 3
const CLOCK := 4
const NESTS := 5
const RAMS := 6
## Real seconds between two of each.
const FIGURES_EVERY := 0.1
const BOATS_EVERY := 0.2
const CLOCK_EVERY := 0.5
## A figure in a packet (bytes), how many go into one (it must not be split up
## on the way), and the biggest sheet taken (bytes, pixels a side).
const FIGURE := 20
const PER_PACKET := 60
const SHEET_BYTES := 400000
const SHEET_SIDE := 4096
const LORD := 0
## Flags of a figure.
const F_TORCH := 1
const F_PREY := 2
const F_DIM := 4
const F_SOLDIER := 8
const F_THING := 16
## What a soldier carries, as a number (0: nothing; the last: a shield-bearer
## whose shield is smashed).
const ARMS := ["", "spear", "bow", "shield", "axe", "sword"]
## Their armed people within this (m) of where a blow fell, or came from, are at
## us: whoever struck and those with him.
const WITH := 6.0
## They are let be once they, or all of ours, are this far (m) from there.
## (More than Spearmen.RAID_REACT.)
const LET_BE := 20.0
## "... attacks you!" is said again only after so long (ms) without a blow
## between the two, theirs or ours.
const QUIET := 30000
## No single blow told by another machine counts for more.
const BLOW_MOST := 40.0
const RAM_BYTES := 30
## A blow at a building or a palisade from here on is a ram's.
const HEAVY := 5.0
## A puppet follows this quickly (1/s), and jumps if it lags this far (m); not
## told of for this long (ms, while its machine still talks) it is gone.
const EASE := 12.0
const JUMP := 5.0
const GONE := 700
## A lord this far (m) from where he just was has fallen and come to at home.
const LORD_FELL := 20.0
## A tree felled by a neighbour lies this long (s) before it is carried off.
const TREE_LIES := 40.0
## No building stands farther from the middle of its cell (m), nor is bigger.
const SITE_FAR := 60.0
const SITE_BIG := 5.0
## The lord hands over within this of the building's edge (m), or once he has
## stopped within this.
const GIVE_NEAR := 1.6
const GIVE_STOPPED := 4.5
## Off by more than this share of a day the clock is set, else eased.
const CLOCK_JUMP := 0.01

var level: MultiplayerLevel
var map: Land
var _apart: Array[Apart] = [] # by slot (null: ours)
## Doing as another machine said: not to be passed on again.
var _applying := false
var _next_at := {FIGURES: 0, BOATS: 0, CLOCK: 0}
var _last_ms := 0
# What goes out.
var _ids := {} # our person (or thing) -> number
var _by_id := {} # number -> our person
var _looks := {} # texture instance id -> look number
var _look_hash := {} # what a sheet looks like -> look number
var _site_keys := {} # PlacedBuilding -> number
var _next_id := 1
var _next_key := 1
var _their_walls := {} # cell -> whose palisade it is
var _their_stone := {} # those of them that are of stone
var _walls := {} # cells of our palisades as last told -> of stone
var _fields := {} # our field cells told of
var _boat_ids := {}
## Where the lord takes a gift: {slot, wb}; empty: nowhere.
var _errand := {}
var _orders := -1
var _fire_out := false # (as last told)
var _fire_shrunk := false


## What there is of one other player.
class Apart:
	var slot := 0
	var looks := {} # number -> Look
	var puppets := {} # number -> Puppet
	var people := {} # number -> Monsters.RemotePerson
	var mirrors := {} # number -> Mirror
	var boats := {} # number -> Boats.Boat
	var heard := 0 # ms of the last figures
	var foes := {} # number -> Outlaws.Outlaw (its people, to be fought)
	var band := Outlaws.Band.new() # (whose people they are)
	var blow := -1000000 # ms of the last blow between them and us
	var rams := {} # number -> [Node3D, goal: Transform3D, heard]
	var fire: CentralFire
	var fire_out := false # (no wood left for it)


class Look:
	var texture: Texture2D
	var hframes := 1
	var vframes := 1


class Puppet:
	var sprite: Sprite3D
	var look := -1
	var goal := Vector3.ZERO
	var facing := Vector2.RIGHT
	var flags := 0
	var tip := Vector2.ZERO # the torch's flame, from his feet on screen (px)
	var flame: CPUParticles3D
	var light: OmniLight3D
	var bar: Sprite3D
	var health := 255
	var arm := 0
	var heard := 0


class Mirror:
	var wb: PlacedBuilding
	var done := false
	var shown := 0.0
	var goal := 0.0


func setup(p_level: Chapter1) -> void:
	level = p_level
	map = level.map
	process_mode = Node.PROCESS_MODE_ALWAYS # (what comes in while the start is awaited)
	for s in Net.starts:
		var a: Apart = null
		if s != Net.seat:
			a = Apart.new()
			a.slot = s
			a.fire = map.neighbour_fires[s if s < Net.seat else s - 1]
		_apart.append(a)
	Net.told.connect(_on_told)
	Net.streamed.connect(_on_streamed)
	Net.left.connect(_on_left)
	Net.closed.connect(_on_closed)
	var con := map.settlements[0].construction
	con.site_started.connect(_site_started)
	con.site_progress.connect(func(b: PlacedBuilding, p: float) -> void: _site_told(&"progress", b, [p]))
	con.site_cancelled.connect(func(b: PlacedBuilding) -> void:
		_site_told(&"cancel", b)
		_site_keys.erase(b))
	con.site_finished.connect(func(b: PlacedBuilding) -> void: _site_told(&"done", b))
	con.house_raised.connect(func(b: PlacedBuilding) -> void:
		_tell_of(&"raise", b, [con.upgrade_model(b)]))
	con.upgraded.connect(func(b: PlacedBuilding, _was: String) -> void: _tell_of(&"upgraded", b))
	con.taken_down.connect(func(b: PlacedBuilding) -> void:
		_tell_of(&"gone", b)
		_site_keys.erase(b))
	map.roads_changed.connect(func(edges: PackedInt32Array, built: bool) -> void:
		Net.tell(&"roads", [edges, built]))
	map.vegetation().felled.connect(func(pos: Vector2, from: Vector2) -> void:
		if not _applying:
			Net.tell(&"fell", [pos, from]))
	map.vegetation().mushroom_picked.connect(func(pos: Vector2) -> void:
		if not _applying:
			Net.tell(&"mushroom", [pos]))
	map.villagers().iron_dug.connect(func(id: int) -> void: Net.tell(&"iron", [id]))
	map.village().field_changed.connect(_field_changed)
	map.palisades().changed.connect(_walls_changed)
	map.palisades().closed.connect(_walls_changed)
	map.neighbour_torches = torch_points
	_fights()
	var mon := map.monsters()
	if Net.hosting():
		_people_for(mon)
	else:
		mon.mirror = true
		map.nests().mirror = true
		mon.asked.connect(func(what: StringName, data: Array) -> void:
			if what == &"provoke":
				data = [data[0], data[1], _id_of(data[2])]
			Net.tell_one(0, what, data))
		map.nests().asked.connect(func(i: int, from: Vector2, damage: float) -> void:
			Net.tell_one(0, &"poke", [i, from, damage]))


## The host's Stingers know the neighbours' people and their torches too.
func _people_for(mon: Monsters) -> void:
	var own_prey := mon.prey
	mon.prey = func() -> Dictionary:
		var p: Dictionary = own_prey.call()
		for a in _others():
			for id: int in a.people:
				var pup: Puppet = a.puppets.get(id)
				if pup and pup.flags & F_PREY:
					p[a.people[id]] = Vector2(pup.goal.x, pup.goal.z)
		return p
	var own_lights := mon.lights
	mon.lights = func() -> PackedVector4Array:
		var l: PackedVector4Array = own_lights.call()
		for a in _others():
			var lord: Puppet = a.puppets.get(LORD)
			if lord:
				l.append(Vector4(lord.goal.x, lord.goal.z, HeatShade.TORCH_RADIUS, Monsters.CROWD_PLAYER))
		return l
	mon.neighbour_places = _places_of
	mon.shrieked.connect(func(pos: Vector2) -> void: Net.tell(&"shriek", [pos]))
	mon.stung.connect(func(who: Object, damage: float) -> void:
		if who is Monsters.RemotePerson:
			Net.tell_one(who.slot, &"stung", [who.id, damage]))


## Where player `slot`'s buildings stand.
func _places_of(slot: int) -> PackedVector2Array:
	var all: Array = (map.village().starts[slot].buildings as Array).duplicate()
	if _apart[slot]:
		for m: Mirror in _apart[slot].mirrors.values():
			if m.done:
				all.append(m.wb)
	var out := PackedVector2Array()
	for b: PlacedBuilding in all:
		if is_instance_valid(b.node):
			out.append(Vector2(b.node.position.x, b.node.position.z))
	return out


## Blows, both ways.
func _fights() -> void:
	level.outlaws.far_hurt.connect(func(o: Outlaws.Outlaw, amount: float, from: Vector2, by: Object) -> void:
		_apart[o.slot].blow = Time.get_ticks_msec()
		Net.tell_one(o.slot, &"hit", [o.id, amount, from, _id_of(by) if by else -1]))
	map.damage.asked.connect(func(b: PlacedBuilding, amount: float, from: Vector2) -> void:
		var at := _whose(b)
		if not at.is_empty() and not Net.players.has(at[0]): # (gone: nobody else reckons it)
			map.damage.mirror(b, map.damage.hurt(b) + amount / map.damage.stands(b), from)
		elif not at.is_empty():
			_apart[at[0]].blow = Time.get_ticks_msec()
			Net.tell_one(at[0], &"rammed", [at[1], amount, from]))
	map.damage.changed.connect(func(b: PlacedBuilding, from: Vector2) -> void:
		var key := _own_key(b)
		if key != 0:
			Net.tell(&"harm", [key, map.damage.hurt(b), from]))
	for a in _others():
		for b: PlacedBuilding in map.village().starts[a.slot].buildings:
			map.damage.theirs[b] = true
	var walls := map.palisades()
	var owner := walls.owner_of
	walls.owner_of = func(id: int, p: Vector2) -> int:
		return -1 if _their_walls.has(id) else int(owner.call(id, p))
	walls.theirs = func(id: int) -> bool: return _their_walls.has(id) and not _own_wall(id)
	walls.butted.connect(func(p: Vector2, amount: float, from: Vector2) -> void:
		if _applying:
			return
		Net.tell(&"butt", [p, amount, from])
		var a := _wall_of(p)
		if a:
			a.blow = Time.get_ticks_msec())
	walls.set_right.connect(func(p: Vector2) -> void:
		if not _applying:
			Net.tell(&"mend", [p]))
	var men := map.spearmen()
	men.damage = map.damage # (every soldier can go at buildings: Spearmen.batter)
	men.walls = walls
	men.arrows.loosed.connect(func(from: Vector3, to: Vector3) -> void:
		if not _applying:
			Net.tell(&"arrow", [from, to]))
	men.fx.falls.connect(func(s: Sprite3D, frame: int, dir: Vector2) -> void:
		if not s.has_meta("far"):
			Net.tell(&"fall", [_look_of(s), frame, s.global_position, s.offset, s.flip_h, dir]))


## One of ours, or what is ours, was struck at `at`, by someone at `from`.
func _struck(a: Apart, at: Vector2, from: Vector2) -> void:
	var now := Time.get_ticks_msec()
	if now - a.blow > QUIET:
		noticed.emit("%s attacks you!" % Net.name_of(a.slot))
	a.blow = now
	for id: int in a.foes:
		var o: Outlaws.Outlaw = a.foes[id]
		if not o.civil and minf(o.pos.distance_to(at), o.pos.distance_to(from)) <= WITH:
			o.struck_at = at
			_set_foe(o, a.puppets[id])


## Those at us are let be once they, or all of ours, have gone from there.
func _let_be() -> void:
	var ours := PackedVector2Array() # (looked up once, if anybody is at us)
	for a in _others():
		for id: int in a.foes:
			var o: Outlaws.Outlaw = a.foes[id]
			if not o.struck_at.is_finite():
				continue
			if ours.is_empty():
				ours = _ours_out()
			if o.pos.distance_to(o.struck_at) > LET_BE or not _any_near(ours, o.struck_at, LET_BE):
				o.struck_at = Vector2.INF
				_set_foe(o, a.puppets[id])


## Where ours are: the lord, soldiers, people out of doors.
func _ours_out() -> PackedVector2Array:
	var out := PackedVector2Array([level.player.map_position()])
	for all: Dictionary in [map.spearmen().people(), map.outdoor()]:
		out.append_array(PackedVector2Array(all.values()))
	return out


static func _any_near(those: PackedVector2Array, p: Vector2, r: float) -> bool:
	for q in those:
		if q.distance_to(p) <= r:
			return true
	return false


## How many of player `slot`'s people are at us just now.
func attackers(slot: int) -> int:
	if slot >= _apart.size() or _apart[slot] == null:
		return 0
	return _apart[slot].foes.values().filter(func(o: Outlaws.Outlaw) -> bool: return o.struck_at.is_finite()).size()


## Whether he is at us, can be struck, what he carries, how he fares.
func _set_foe(o: Outlaws.Outlaw, p: Puppet) -> void:
	if not p.flags & F_PREY:
		o.state = Outlaws.St.DOWN # (indoors, or down: let be)
		o.struck_at = Vector2.INF
	else:
		o.state = Outlaws.St.FIGHT if o.struck_at.is_finite() else Outlaws.St.GUARD
	var arm: String = ARMS[clampi(p.arm, 0, ARMS.size() - 1)]
	o.bare = arm == "sword"
	o.arm = "shield" if o.bare else arm
	o.archer = arm == "bow"
	o.health = p.health / 255.0 * o.max_health


## Whose building `b` is and its number there: [slot, number]; [] if ours.
func _whose(b: PlacedBuilding) -> Array:
	for a in _others():
		var i: int = map.village().starts[a.slot].buildings.find(b)
		if i >= 0:
			return [a.slot, -1 - i]
		for key: int in a.mirrors:
			if a.mirrors[key].wb == b:
				return [a.slot, key]
	return []


## The number of a building of ours (those from the start: -1, -2...; 0: none).
func _own_key(b: PlacedBuilding) -> int:
	if _site_keys.has(b):
		return _site_keys[b]
	return -1 - int(map.village().starts[Net.my_slot].buildings.find(b)) if Net.my_slot >= 0 else 0


## The building number `key` of player `slot`; null if there is none.
func _building(slot: int, key: int) -> PlacedBuilding:
	if key < 0:
		var all: Array = map.village().starts[slot].buildings
		return all[-1 - key] if -1 - key < all.size() else null
	if _apart[slot] == null:
		var found: Variant = _site_keys.find_key(key)
		return found
	return _apart[slot].mirrors[key].wb if _apart[slot].mirrors.has(key) else null


## Whose palisade stands at `p` (null: ours, or none).
func _wall_of(p: Vector2) -> Apart:
	var slot: int = _their_walls.get(map.palisades()._cell_by(p), -1)
	return _apart[slot] if slot >= 0 else null


func _others() -> Array[Apart]:
	var out: Array[Apart] = []
	for a in _apart:
		if a:
			out.append(a)
	return out


# ---------------------------------------------------------------------------
# Every frame
# ---------------------------------------------------------------------------

func _process(delta: float) -> void:
	var now := Time.get_ticks_msec()
	var real := clampf((now - _last_ms) / 1000.0, 0.0, 0.25)
	_last_ms = now
	if Net.running:
		if now >= _next_at[FIGURES]:
			_next_at[FIGURES] = now + int(FIGURES_EVERY * 1000.0)
			_send_figures()
			_let_be()
			if Net.hosting():
				Net.stream(MONSTERS, map.monsters().snapshot())
			_send_rams()
		if now >= _next_at[BOATS]:
			_next_at[BOATS] = now + int(BOATS_EVERY * 1000.0)
			_send_boats()
		if Net.hosting() and now >= _next_at[CLOCK]:
			_next_at[CLOCK] = now + int(CLOCK_EVERY * 1000.0)
			var b := PackedByteArray()
			b.resize(8)
			b.encode_float(0, level.day_night.time_of_day)
			b.encode_float(4, Engine.time_scale)
			Net.stream(CLOCK, b)
			Net.stream(NESTS, map.nests().snapshot())
		var hearth := map.settlements[0].hearth
		if hearth and (hearth.starving != _fire_out or hearth.shrunk != _fire_shrunk):
			_fire_out = hearth.starving
			_fire_shrunk = hearth.shrunk
			Net.tell(&"fire", [_fire_out, _fire_shrunk])
	var cam := get_viewport().get_camera_3d()
	for a in _others():
		_follow(a, real, now, cam)
		_grow(a, delta)
		_sail(a, real, delta)
		_carry_rams(a, real)
		a.fire.low = move_toward(a.fire.low, 1.0 if a.fire_out else 0.0, Hearth.FADE * delta)
	_errand_step()


func _follow(a: Apart, real: float, now: int, cam: Camera3D) -> void:
	var k := 1.0 - exp(-real * EASE)
	var fog := map.fog_of_war()
	var px := CameraController.SPRITE_PIXEL
	for id: int in a.puppets.keys():
		var p: Puppet = a.puppets[id]
		if a.heard - p.heard > GONE:
			_drop_puppet(a, id)
			continue
		var s := p.sprite
		s.position = p.goal if s.position.distance_to(p.goal) > JUMP else s.position.lerp(p.goal, k)
		s.visible = fog.seen(Vector2(s.position.x, s.position.z))
		var foe: Outlaws.Outlaw = a.foes.get(id)
		if foe:
			foe.moving = s.position.distance_to(p.goal) > 0.08
			foe.pos = Vector2(s.position.x, s.position.z)
		if not s.visible or cam == null:
			continue
		var b := cam.global_basis
		s.flip_h = p.facing.dot(Vector2(b.x.x, b.x.z)) < 0.0
		var lit := p.flags & F_TORCH != 0
		if lit and p.flame == null:
			p.flame = Villagers.torch_flame()
			s.add_child(p.flame)
			if id == LORD:
				p.light = Villagers.torch_light()
				s.add_child(p.light)
		if p.flame:
			if foe:
				foe.flame = p.flame
				foe.light = p.light
			p.flame.visible = lit
			p.flame.emitting = lit
			p.flame.position = (b.x * p.tip.x + b.y * p.tip.y) * px + b.z * 0.08
			if p.light:
				p.light.visible = lit
				p.light.position = p.flame.position + Vector3(0, 0.2, 0)
		if p.health < 255 and p.bar == null:
			p.bar = Villagers.health_bar()
			s.add_child(p.bar)
		if p.bar:
			p.bar.visible = p.health < 255
			if p.bar.visible:
				p.bar.texture = Villagers.health_bar_texture(p.health, 255.0, foe != null \
					and (foe.struck_at.is_finite() or level.outlaws.lord_target == foe or map.spearmen().after(foe)), true)
				p.bar.position = b.y * 20.0 * px


func _drop_puppet(a: Apart, id: int) -> void:
	(a.puppets[id] as Puppet).sprite.queue_free()
	a.puppets.erase(id)
	a.people.erase(id)
	if a.foes.has(id):
		level.outlaws.drop_far(a.foes[id])
		a.foes.erase(id)


## Their sites rise toward how far they are.
func _grow(a: Apart, delta: float) -> void:
	for key: int in a.mirrors:
		var m: Mirror = a.mirrors[key]
		if m.shown >= 1.0 or m.shown >= m.goal or not is_instance_valid(m.wb.node):
			continue
		m.shown = move_toward(m.shown, m.goal, delta * 0.4)
		var node := m.wb.node as MeshInstance3D
		if node.material_override == null:
			continue
		node.set_instance_shader_parameter("build_progress", m.shown)
		if m.shown >= 1.0:
			node.material_override = null


func _sail(a: Apart, real: float, delta: float) -> void:
	var boats := map.boat_folk().boats
	if boats == null:
		return
	for id: int in a.boats:
		var b: Boats.Boat = a.boats[id]
		var k := 1.0 - exp(-real * 6.0)
		b.pos = b.landing if b.pos.distance_to(b.landing) > JUMP * 2.0 else b.pos.lerp(b.landing, k)
		b.dir = b.dir.slerp(b.rest_dir, k).normalized()
		boats._place(b, delta)
		b.node.visible = map.fog_of_war().seen(b.pos)


# ---------------------------------------------------------------------------
# Our people, out
# ---------------------------------------------------------------------------

func _id_of(o: Object) -> int:
	if o == level.player:
		return LORD
	if not _ids.has(o):
		_ids[o] = _next_id
		_by_id[_next_id] = o
		_next_id = _next_id % 60000 + 1
	return _ids[o]


func _send_figures() -> void:
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return
	var rows: Array[PackedByteArray] = []
	var now_ids := {}
	var lord := level.player
	var night := map.is_night()
	rows.append(_figure(LORD, lord.sprite(), cam, (F_TORCH if night else 0) | (0 if _on_neutral(lord.map_position()) else F_PREY),
		lord._hand.global_position, lord.health / PlayerRider.MAX_HEALTH))
	if lord._pack.visible:
		rows.append(_figure(_id_of(lord._pack), lord._pack, cam, F_THING, Vector3.INF, 1.0))
		now_ids[lord._pack] = true
	var out := map.outdoor()
	for f in map.folks():
		for i in f.villager_count():
			var w := f.worker(i)
			now_ids[w] = true
			if w.sprite.is_visible_in_tree():
				var lit: bool = w.flame != null and w.flame.visible
				rows.append(_figure(_id_of(w), w.sprite, cam, (F_TORCH if lit else 0) | (F_PREY if out.has(w) and not _on_neutral(w.pos) else 0),
					w.flame.global_position if lit else Vector3.INF, w.health / Villagers.MAX_HEALTH))
	var men := map.spearmen()
	var up := men.people()
	for i in men.count():
		var s := men.man(i)
		now_ids[s] = true
		if s.sprite.is_visible_in_tree():
			var lit: bool = s.flame != null and s.flame.visible
			rows.append(_figure(_id_of(s), s.sprite, cam,
				F_SOLDIER | (F_TORCH if lit else 0) | (F_PREY if up.has(s) and not _on_neutral(s.pos) else 0),
				s.flame.global_position if lit else Vector3.INF, s.health / s.max_health))
			rows.back().encode_u8(19, maxi(ARMS.find(Spearmen.arm_of(s)), 0))
	for i in range(0, rows.size(), PER_PACKET):
		var packet := PackedByteArray()
		for r in rows.slice(i, i + PER_PACKET):
			packet.append_array(r)
		Net.stream(FIGURES, packet)
	if _ids.size() > now_ids.size() + 50: # (the dead and gone)
		for o: Variant in _ids.keys():
			if not now_ids.has(o):
				_by_id.erase(_ids[o])
				_ids.erase(o)


## On a craft village's ground nobody lays hands on anybody.
func _on_neutral(p: Vector2) -> bool:
	return (level.craft_villages != null and level.craft_villages.on_ground(p)) or (level.camps != null and level.camps.on_ground(p))


func _figure(id: int, s: Sprite3D, cam: Camera3D, flags: int, flame: Vector3, health: float) -> PackedByteArray:
	var b := PackedByteArray()
	b.resize(FIGURE)
	var at := s.global_position
	var basis := cam.global_basis
	var right := Vector2(basis.x.x, basis.x.z) * (-1.0 if s.flip_h else 1.0)
	if s.modulate.r < 0.95:
		flags |= F_DIM
	b.encode_u16(0, id)
	b.encode_u16(2, _look_of(s))
	b.encode_u16(4, s.frame)
	b.encode_u8(6, flags)
	b.encode_u8(7, roundi(fposmod(right.angle(), TAU) / TAU * 255.0))
	b.encode_s16(8, clampi(roundi(at.x * 100.0), -32767, 32767))
	b.encode_s16(10, clampi(roundi(at.y * 100.0), -32767, 32767))
	b.encode_s16(12, clampi(roundi(at.z * 100.0), -32767, 32767))
	b.encode_s8(14, clampi(roundi(s.offset.x * 2.0), -127, 127))
	b.encode_s8(15, clampi(roundi(s.offset.y * 2.0), -127, 127))
	if flame.is_finite():
		var d := (flame - at) / CameraController.SPRITE_PIXEL
		b.encode_s8(16, clampi(roundi(d.dot(basis.x)), -127, 127))
		b.encode_s8(17, clampi(roundi(d.dot(basis.y)), -127, 127))
	b.encode_u8(18, clampi(ceili(health * 255.0), 0, 255))
	return b


## The number of the sheet `s` wears; one not worn before goes out first.
func _look_of(s: Sprite3D) -> int:
	if s.texture == null:
		return 0
	var tid := s.texture.get_instance_id()
	if _looks.has(tid):
		return _looks[tid]
	var img := s.texture.get_image()
	if img == null or img.is_empty():
		_looks[tid] = 0
		return 0
	if img.is_compressed():
		img.decompress()
	img.convert(Image.FORMAT_RGBA8)
	var h := hash([img.get_size(), img.get_data(), s.hframes, s.vframes])
	if not _look_hash.has(h):
		_look_hash[h] = _look_hash.size() + 1
		Net.tell(&"look", [_look_hash[h], img.save_png_to_buffer(), s.hframes, s.vframes])
	_looks[tid] = _look_hash[h]
	return _looks[tid]


func _send_rams() -> void:
	var out := PackedByteArray()
	for r in level.rams.all:
		var i := out.size()
		out.resize(i + RAM_BYTES)
		var xf := r.node.global_transform
		var q := xf.basis.get_rotation_quaternion()
		out.encode_u16(i, r.get_instance_id() & 0xffff)
		for k in 3:
			out.encode_float(i + 2 + k * 4, xf.origin[k])
		out.encode_float(i + 14, q.x)
		out.encode_float(i + 18, q.y)
		out.encode_float(i + 22, q.z)
		out.encode_float(i + 26, q.w)
	if not out.is_empty():
		Net.stream(RAMS, out)


func _rams_in(a: Apart, data: PackedByteArray) -> void:
	for i in range(0, data.size() - RAM_BYTES + 1, RAM_BYTES):
		var id := data.decode_u16(i)
		var at := Vector3(data.decode_float(i + 2), data.decode_float(i + 6), data.decode_float(i + 10))
		var q := Quaternion(data.decode_float(i + 14), data.decode_float(i + 18), data.decode_float(i + 22), data.decode_float(i + 26))
		if not at.is_finite() or not q.is_finite() or q.length() < 0.5:
			continue
		var xf := Transform3D(Basis(q.normalized()), at)
		if not a.rams.has(id):
			if a.rams.size() >= 20:
				continue
			var node := level.rams._build()
			(node.get_node("Torch") as Node3D).visible = false
			add_child(node)
			node.global_transform = xf
			a.rams[id] = [node, xf, 0]
		a.rams[id][1] = xf
		a.rams[id][2] = Time.get_ticks_msec()


func _carry_rams(a: Apart, real: float) -> void:
	for id: int in a.rams.keys():
		var node: Node3D = a.rams[id][0]
		if a.heard - int(a.rams[id][2]) > GONE:
			node.queue_free()
			a.rams.erase(id)
			continue
		node.global_transform = node.global_transform.interpolate_with(a.rams[id][1], 1.0 - exp(-real * EASE))
		node.visible = map.fog_of_war().seen(Vector2(node.position.x, node.position.z))


func _send_boats() -> void:
	var out := PackedByteArray()
	for f in map.folks():
		if f.boats == null:
			continue
		for b in f.boats.fleet:
			if not _boat_ids.has(b):
				_boat_ids[b] = _boat_ids.size() + 1
				Net.tell(&"boat", [_boat_ids[b], String(b.kind)])
			var i := out.size()
			out.resize(i + 7)
			out.encode_u16(i, _boat_ids[b])
			out.encode_s16(i + 2, clampi(roundi(b.pos.x * 100.0), -32767, 32767))
			out.encode_s16(i + 4, clampi(roundi(b.pos.y * 100.0), -32767, 32767))
			out.encode_u8(i + 6, roundi(fposmod(b.dir.angle(), TAU) / TAU * 255.0))
	if not out.is_empty():
		Net.stream(BOATS, out)


# ---------------------------------------------------------------------------
# Our settlement, out
# ---------------------------------------------------------------------------

func _site_started(b: PlacedBuilding) -> void:
	var path := String(b.node.get_meta("site_path", ""))
	if path == "":
		return
	_site_keys[b] = _next_key
	_next_key += 1
	var p := b.node.position
	_site_told(&"site", b, [b.def_id, path, b.cell_id, Vector3(p.x, p.z, b.node.rotation.y),
		b.node.basis.get_scale().x])


func _site_told(kind: StringName, b: PlacedBuilding, more: Array = []) -> void:
	if _site_keys.has(b):
		Net.tell(kind, [_site_keys[b]] + more)


## Of any building of ours, those from the start too.
func _tell_of(kind: StringName, b: PlacedBuilding, more: Array = []) -> void:
	var key := _own_key(b)
	if key != 0:
		Net.tell(kind, [key] + more)


func _field_changed(id: int) -> void:
	var v := map.village()
	var farm: PlacedBuilding = v.field_farm.get(id)
	if _applying or farm == null or not _site_keys.has(farm):
		return
	var work: float = v.field_work.get(id, 1.0)
	# (A step at a time: ploughing changes it all day long.)
	if _fields.has(id) and work < 1.0 and work < float(_fields[id]) + 0.08:
		return
	_fields[id] = work
	Net.tell(&"field", [_site_keys[farm], id, v.gen.field_parts.get(id, PackedVector2Array()),
		v.field_size(id), work, v.field_drained.has(id)])


## Whether we have a palisade of our own round cell `id`, be it only ordered.
func _own_wall(id: int) -> bool:
	return int(map.palisades()._cells.get(id, -1)) >= 0


func _walls_changed() -> void:
	if _applying:
		return
	var walls := map.palisades()
	var now := {}
	for id: int in walls.cells():
		# (One only ordered yet stands nowhere: it goes up at once over there.)
		if int(walls._cells[id]) >= 0 and (_walls.has(id) or walls.stands_round(id)):
			# (Stone in a palisade's place: told once it stands.)
			now[id] = walls.is_stone(id) and (_walls.get(id, false) or not walls.being_built(id))
	var more := PackedInt32Array()
	var stone := PackedInt32Array()
	var less := PackedInt32Array()
	for id: int in now:
		if now[id] and not _walls.get(id, false):
			stone.append(id)
		elif not _walls.has(id):
			more.append(id)
	for id: int in _walls:
		if not now.has(id):
			less.append(id)
	_walls = now
	for id: int in _their_walls:
		if not walls.has_cell(id): # (ours, or our order, was all to be seen there: theirs still stands)
			walls.add_cell.call_deferred(id, -1, _their_stone.has(id))
	if not more.is_empty() or not less.is_empty() or not stone.is_empty():
		Net.tell(&"walls", [more, less, stone])


# ---------------------------------------------------------------------------
# In
# ---------------------------------------------------------------------------

func _on_streamed(slot: int, kind: int, data: PackedByteArray) -> void:
	var a: Apart = _apart[slot] if slot < _apart.size() else null
	if a == null:
		return
	match kind:
		FIGURES:
			_figures_in(a, data)
		BOATS:
			for i in range(0, data.size() - 6, 7):
				var b: Boats.Boat = a.boats.get(data.decode_u16(i))
				if b:
					b.landing = Vector2(data.decode_s16(i + 2), data.decode_s16(i + 4)) / 100.0
					b.rest_dir = Vector2.from_angle(data.decode_u8(i + 6) / 255.0 * TAU)
		RAMS:
			_rams_in(a, data)
		MONSTERS:
			if slot == 0 and not Net.hosting():
				map.monsters().apply(data)
		NESTS:
			if slot == 0 and not Net.hosting():
				map.nests().apply(data)
		CLOCK:
			if slot == 0 and not Net.hosting() and data.size() >= 4:
				_set_clock(data.decode_float(0))
				if data.size() >= 8 and level is MultiplayerLevel:
					(level as MultiplayerLevel).follow_speed(data.decode_float(4))


func _set_clock(t: float) -> void:
	if not is_finite(t):
		return
	var dn := level.day_night
	var off := wrapf(t - dn.time_of_day, -0.5, 0.5)
	dn.time_of_day = fposmod(t if absf(off) > CLOCK_JUMP else dn.time_of_day + off * 0.3, 1.0)


func _figures_in(a: Apart, data: PackedByteArray) -> void:
	var now := Time.get_ticks_msec()
	a.heard = now
	for i in range(0, data.size() - FIGURE + 1, FIGURE):
		var look: Look = a.looks.get(data.decode_u16(i + 2))
		if look == null:
			continue # (its sheet is still on the way)
		var id := data.decode_u16(i)
		var p: Puppet = a.puppets.get(id)
		var at := Vector3(data.decode_s16(i + 8), data.decode_s16(i + 10), data.decode_s16(i + 12)) / 100.0
		if p and id == LORD and p.goal.distance_to(at) > LORD_FELL:
			_drop_puppet(a, id) # (whoever was after him lets him be)
			p = null
		p = p if p else _new_puppet(a, id, data.decode_u8(i + 6), at)
		p.heard = now
		p.goal = at
		p.flags = data.decode_u8(i + 6)
		p.facing = Vector2.from_angle(data.decode_u8(i + 7) / 255.0 * TAU)
		p.tip = Vector2(data.decode_s8(i + 16), data.decode_s8(i + 17))
		p.health = data.decode_u8(i + 18)
		p.arm = data.decode_u8(i + 19)
		if a.foes.has(id):
			_set_foe(a.foes[id], p)
		var s := p.sprite
		if s.texture != look.texture:
			s.frame = 0
			s.texture = look.texture
			s.hframes = look.hframes
			s.vframes = look.vframes
		s.frame = mini(data.decode_u16(i + 4), look.hframes * look.vframes - 1)
		s.offset = Vector2(data.decode_s8(i + 14), data.decode_s8(i + 15)) * 0.5
		s.modulate = Villagers.SPEC_LIGHT if p.flags & F_DIM else Color.WHITE


func _figure_sprite() -> Sprite3D:
	var s := Sprite3D.new()
	s.pixel_size = CameraController.SPRITE_PIXEL
	s.centered = false
	s.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	s.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	s.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
	s.shaded = true
	s.double_sided = true
	Villagers.lit(s)
	return s


func _new_puppet(a: Apart, id: int, flags: int, at: Vector3) -> Puppet:
	var s := _figure_sprite()
	if not flags & F_THING:
		s.add_child(Villagers.blob_shadow(2.4 if id == LORD else 0.7))
	s.position = at
	add_child(s)
	var p := Puppet.new()
	p.sprite = s
	a.puppets[id] = p
	if not flags & F_THING:
		var who := Monsters.RemotePerson.new()
		who.slot = a.slot
		who.id = id
		who.lord = id == LORD
		who.soldier = flags & F_SOLDIER != 0
		a.people[id] = who
		var o := Outlaws.Outlaw.new()
		o.far = true
		o.slot = a.slot
		o.id = id
		o.band = a.band
		o.soldier = who.soldier
		o.civil = not who.soldier and not who.lord
		o.name = Net.name_of(a.slot) if who.lord else "%s's people" % Net.name_of(a.slot)
		o.sprite = s
		o.pos = Vector2(at.x, at.z)
		o.motion = FightMotion.new(s)
		a.foes[id] = o
		level.outlaws.add_far(o)
	return p


## (Everything here was made by another machine: nothing is taken for granted.)
func _on_told(slot: int, kind: StringName, d: Array) -> void:
	var a: Apart = _apart[slot] if slot < _apart.size() else null
	if a == null:
		return
	_applying = true
	match kind:
		&"look":
			if _is(d, [TYPE_INT, TYPE_PACKED_BYTE_ARRAY, TYPE_INT, TYPE_INT]):
				_look_in(a, d[0], d[1], d[2], d[3])
		&"boat":
			if _is(d, [TYPE_INT, TYPE_STRING]):
				_boat_in(a, d[0], d[1])
		&"site":
			if _is(d, [TYPE_INT, TYPE_STRING, TYPE_STRING, TYPE_INT, TYPE_VECTOR3, TYPE_FLOAT]):
				_site_in(a, d)
		&"progress":
			if _is(d, [TYPE_INT, TYPE_FLOAT]) and a.mirrors.has(d[0]):
				var m: Mirror = a.mirrors[d[0]]
				m.goal = clampf(d[1], 0.0, 1.0)
				if not m.done:
					map.site_progress(m.wb, m.goal)
		&"done":
			if _is(d, [TYPE_INT]) and a.mirrors.has(d[0]):
				_done_in(a.mirrors[d[0]])
		&"cancel":
			if _is(d, [TYPE_INT]) and a.mirrors.has(d[0]) and not a.mirrors[d[0]].done:
				var m: Mirror = a.mirrors[d[0]]
				a.mirrors.erase(d[0])
				map.site_cancelled(m.wb)
				map.village().drop_mirror(m.wb, not a.mirrors.values().any(func(o: Mirror) -> bool:
					return o.wb.cell_id == m.wb.cell_id))
				_ground_changed(m.wb.cell_id)
		&"raise":
			if _is(d, [TYPE_INT, TYPE_STRING]):
				_raise_in(a, d[0], d[1])
		&"upgraded":
			if _is(d, [TYPE_INT]):
				_upgraded_in(a, d[0])
		&"gone":
			if _is(d, [TYPE_INT]):
				_gone_in(a, d[0])
		&"field":
			if _is(d, [TYPE_INT, TYPE_INT, TYPE_PACKED_VECTOR2_ARRAY, TYPE_INT, TYPE_FLOAT, TYPE_BOOL]) \
					and a.mirrors.has(d[0]) and _cell_ok(d[1]):
				var farm: PlacedBuilding = a.mirrors[d[0]].wb
				map.village().mirror_field(farm, d[1], d[2], clampi(d[3], 1, 3), clampf(d[4], 0.0, 1.0), d[5],
					not map.village().fields_of(farm).has(d[1]))
				_ground_changed(d[1])
		&"walls":
			if _is(d, [TYPE_PACKED_INT32_ARRAY, TYPE_PACKED_INT32_ARRAY, TYPE_PACKED_INT32_ARRAY]):
				var more := Array(d[0]).filter(_cell_ok)
				var stone := Array(d[2]).filter(_cell_ok)
				for id: int in more + stone:
					_their_walls[id] = slot
				for id: int in stone:
					_their_stone[id] = true
				map.palisades().add_cells(more, -1)
				# (Where ours is too, ours stays as it is.)
				map.palisades().add_cells(stone.filter(func(id: int) -> bool: return not _own_wall(id)), -1, true)
				for id: int in d[1]:
					_their_walls.erase(id)
					_their_stone.erase(id)
					if not _own_wall(id): # (both of us walled it in: ours stays, or stays ordered)
						map.palisades().remove_cell(id)
		&"roads":
			if _is(d, [TYPE_PACKED_INT32_ARRAY, TYPE_BOOL]):
				var edges := PackedInt32Array(Array(d[0]).filter(func(e: int) -> bool:
					return e >= 0 and e < map.generator.road_edge_cost.size()))
				if d[1]:
					map.build_road(edges)
				else:
					map.remove_road(edges)
		&"fell":
			if _is(d, [TYPE_VECTOR2, TYPE_VECTOR2]):
				_fell_in(d[0], d[1])
		&"mushroom":
			if _is(d, [TYPE_VECTOR2]):
				map.pick_mushroom_at(d[0])
		&"iron":
			if _is(d, [TYPE_INT]) and d[0] >= 0 and d[0] < map.generator.cells.size() and map.generator.cells[d[0]].iron > 0:
				map.generator.cells[d[0]].iron -= 1
				map.villagers().iron_taken(d[0])
		&"stung":
			if slot == 0 and _is(d, [TYPE_INT, TYPE_FLOAT]):
				_stung(d[0], clampf(d[1], 0.0, 50.0))
		&"shriek":
			if slot == 0 and not Net.hosting() and _is(d, [TYPE_VECTOR2]):
				map.monsters().shrieked.emit(d[0])
		&"spear", &"provoke", &"poke":
			if Net.hosting():
				_strike_in(a, kind, d)
		&"hit":
			if _is(d, [TYPE_INT, TYPE_FLOAT, TYPE_VECTOR2, TYPE_INT]):
				_hit_in(a, d[0], clampf(d[1], 0.0, BLOW_MOST), d[2], a.foes.get(d[3]))
		&"rammed":
			if _is(d, [TYPE_INT, TYPE_FLOAT, TYPE_VECTOR2]) and Net.my_slot >= 0:
				var b := _building(Net.my_slot, d[0])
				if b:
					var at := map.damage.wall_point(b, d[2])
					_struck(a, at, d[2])
					if map.damage.strike(b, clampf(d[1], 0.0, BLOW_MOST), d[2], true):
						_crash(at, d[1])
		&"harm":
			if _is(d, [TYPE_INT, TYPE_FLOAT, TYPE_VECTOR2]):
				var b := _building(slot, d[0])
				if b:
					map.damage.mirror(b, d[1], d[2])
		&"butt":
			if _is(d, [TYPE_VECTOR2, TYPE_FLOAT, TYPE_VECTOR2]):
				var walls := map.palisades()
				var ours := walls.stake_near(d[0], Palisades.BUTT_REACH) != null and _walls.has(walls._cell_by(d[0]))
				walls.butt(d[0], clampf(d[1], 0.0, BLOW_MOST), d[2])
				if d[1] >= HEAVY:
					walls.jar(d[0], d[0] - d[2])
				walls.rammed = d[0]
				walls.rammed_at = walls._clock
				if ours:
					_struck(a, d[0], d[2])
				_crash(d[0], d[1])
		&"mend":
			if _is(d, [TYPE_VECTOR2]):
				map.palisades().mend_at(d[0])
		&"arrow":
			if _is(d, [TYPE_VECTOR3, TYPE_VECTOR3]) and map.fog_of_war().seen(Vector2(d[0].x, d[0].z)):
				var to: Vector3 = d[1]
				map.spearmen().arrows.shoot(d[0], to, func() -> Variant: return to)
		&"fall":
			if _is(d, [TYPE_INT, TYPE_INT, TYPE_VECTOR3, TYPE_VECTOR2, TYPE_BOOL, TYPE_VECTOR2]):
				_fall_in(a, d)
		&"fire":
			if _is(d, [TYPE_BOOL, TYPE_BOOL]):
				a.fire_out = d[0]
				# (Its light draws in: the host's Stingers go by that.)
				map.heat().dim(map.generator, map.village().starts[slot].cell, d[1])
		&"craft", &"merc":
			var places: CraftVillages = level.craft_villages if kind == &"craft" else level.camps
			if _is(d, [TYPE_INT, TYPE_INT, TYPE_STRING, TYPE_STRING]) and places != null:
				places.told(slot, d[0], d[1], d[2], d[3])
		&"gift":
			if _is(d, [TYPE_STRING, TYPE_INT]):
				_gift_in(a, d[0], d[1])
	_applying = false


static func _is(d: Array, types: Array) -> bool:
	if d.size() != types.size():
		return false
	for i in types.size():
		if typeof(d[i]) != types[i] or not _number_ok(d[i]):
			return false
	return true


## (No "not a number", nor an endless amount: they would eat their way into
## health, paths and places. An endless place says "from nowhere", as here.)
static func _number_ok(x: Variant) -> bool:
	match typeof(x):
		TYPE_FLOAT:
			return is_finite(x)
		TYPE_VECTOR2:
			return not is_nan(x.x) and not is_nan(x.y)
		TYPE_VECTOR3:
			return not is_nan(x.x) and not is_nan(x.y) and not is_nan(x.z)
		TYPE_PACKED_VECTOR2_ARRAY:
			for q: Vector2 in x:
				if not q.is_finite():
					return false
	return true


func _cell_ok(id: int) -> bool:
	return id >= 0 and id < map.generator.cells.size()


func _look_in(a: Apart, n: int, png: PackedByteArray, h: int, v: int) -> void:
	if png.size() > SHEET_BYTES or h < 1 or v < 1:
		return
	var img := Image.new()
	if img.load_png_from_buffer(png) != OK or img.get_width() > SHEET_SIDE or img.get_height() > SHEET_SIDE:
		return
	var l := Look.new()
	l.texture = ImageTexture.create_from_image(recoloured(img, Net.OWN, Net.colours_of(a.slot)))
	l.hframes = h
	l.vframes = v
	a.looks[n] = l


## `img` with each of the colours `from` put into the one of `to`.
static func recoloured(img: Image, from: Array, to: Array) -> Image:
	img.convert(Image.FORMAT_RGBA8)
	var px := img.get_data().to_int32_array()
	var a0 := (from[0] as Color).to_abgr32()
	var a1 := (from[1] as Color).to_abgr32()
	var b0 := (to[0] as Color).to_abgr32()
	var b1 := (to[1] as Color).to_abgr32()
	# (32 bits with a sign, as the array has them.)
	if a0 > 0x7fffffff: a0 -= 0x100000000
	if a1 > 0x7fffffff: a1 -= 0x100000000
	if b0 > 0x7fffffff: b0 -= 0x100000000
	if b1 > 0x7fffffff: b1 -= 0x100000000
	for i in px.size():
		var c := px[i]
		if c == a0:
			px[i] = b0
		elif c == a1:
			px[i] = b1
	return Image.create_from_data(img.get_width(), img.get_height(), false, Image.FORMAT_RGBA8, px.to_byte_array())


func _boat_in(a: Apart, id: int, kind: String) -> void:
	var boats := map.boat_folk().boats
	if boats == null or a.boats.has(id) or a.boats.size() > 60:
		return
	var b := Boats.Boat.new()
	b.kind = Boats.kind_of(StringName(kind))
	boats._make_node(b)
	b.node.visible = false
	b.pos = Vector2(9999, 9999)
	b.landing = b.pos
	b.rest_dir = b.dir
	a.boats[id] = b


func _site_in(a: Apart, d: Array) -> void:
	var def: String = d[1]
	var path: String = d[2]
	if a.mirrors.has(d[0]) or not Buildings.PLACEABLE.has(def) or not _cell_ok(d[3]) \
			or not (path == Buildings.DEFS[def].mesh or path.begins_with(Buildings.DEFS[def].mesh + "/")):
		return
	# (On or beside its cell, and no giant: walls and paths are laid round it.)
	if Vector2(d[4].x, d[4].y).distance_to(map.generator.cells[d[3]].centroid) > SITE_FAR or not is_finite(d[4].z) or d[5] > SITE_BIG:
		return
	var m := Mirror.new()
	m.wb = map.village().mirror_site(d[3], def, path, d[4], clampf(d[5], 0.01, 20.0))
	a.mirrors[d[0]] = m
	var node := m.wb.node as MeshInstance3D
	if node.mesh and node.mesh.has_meta("build_pieces"):
		node.material_override = BuildingGen.site_material()
		node.set_instance_shader_parameter("build_progress", 0.0)
	map.site_started(m.wb)
	_ground_changed(d[3])


func _done_in(m: Mirror) -> void:
	if m.done:
		return
	m.done = true
	m.goal = 1.0
	map.village().finish_mirror(m.wb)
	map.building_added(m.wb)
	map.damage.theirs[m.wb] = true
	_ground_changed(m.wb.cell_id)


## Their hut comes down, a town house goes up in its place.
func _raise_in(a: Apart, key: int, path: String) -> void:
	var b := _building(a.slot, key)
	var n := path.trim_prefix("gen://town_house/")
	var house := Village.HOUSE
	if b == null or b.def_id != "hut" or not map.damage.theirs.has(b) or not is_instance_valid(b.node) \
			or not path.begins_with("gen://town_house/") or not n.is_valid_int() \
			or int(n) < 0 or int(n) >= house.SIZES.size() * house.LOOKS:
		return
	map.damage.mirror(b, 0.0, Vector2.INF)
	map.village().raise_mirror(b, path)
	b.def_id = "town_house"
	map.building_added(b)
	_ground_changed(b.cell_id)
	var m: Mirror = a.mirrors.get(key)
	if m:
		m.shown = 0.0
		m.goal = 0.0
		var node := b.node as MeshInstance3D
		node.material_override = BuildingGen.site_material()
		node.set_instance_shader_parameter("build_progress", 0.0)


## Their upgrade is done: the town house stands, the forge is a weapon smithy.
func _upgraded_in(a: Apart, key: int) -> void:
	var b := _building(a.slot, key)
	if b == null or not map.damage.theirs.has(b) or not is_instance_valid(b.node):
		return
	if a.mirrors.has(key):
		a.mirrors[key].goal = 1.0
	if b.def_id == "forge" and b.upgrade == "":
		b.upgrade = "arms"
		var mesh: String = Buildings.UPGRADES.forge.mesh
		map.damage.remodel(b, BuildingGen.mesh(mesh), BuildingGen.attached(mesh))


## They took a building down.
func _gone_in(a: Apart, key: int) -> void:
	var b := _building(a.slot, key)
	if b == null or not map.damage.theirs.has(b):
		return
	map.damage.mirror(b, 0.0, Vector2.INF)
	map.damage.theirs.erase(b)
	a.mirrors.erase(key)
	var fields := map.village().fields_of(b).duplicate()
	map.village().remove_mirror(b, not a.mirrors.values().any(func(o: Mirror) -> bool:
		return o.wb.cell_id == b.cell_id))
	map.building_removed(b)
	for id: int in fields:
		_ground_changed(id)
	_ground_changed(b.cell_id)


## Cell `id` is another's now, or free again: our spots there, our people's
## ways.
func _ground_changed(id: int) -> void:
	level.spots.invalidate_cell(id)
	for f in map.folks():
		f.refresh_paths(id)


## A tree falls to a neighbour's axe; not for ours to cut up, and carried off
## after a while.
func _fell_in(pos: Vector2, from: Vector2) -> void:
	var f := map.fell_tree_at(pos, from)
	if f == null:
		return
	f.theirs = true
	get_tree().create_timer(TREE_LIES, false).timeout.connect(func() -> void:
		if is_instance_valid(map):
			map.timber().carry_off(f))


func _stung(id: int, damage: float) -> void:
	if id == LORD:
		level.player.hurt(damage)
		return
	var who: Object = _by_id.get(id)
	if who is Spearmen.Spearman:
		map.spearmen().hurt(who, damage)
	elif who != null:
		map.hurt_villager(who, damage)


## `by` (theirs) struck one of ours.
func _hit_in(a: Apart, id: int, amount: float, from: Vector2, by: Outlaws.Outlaw) -> void:
	var whom: Object = _by_id.get(id)
	if _on_neutral(level.player.map_position() if id == LORD else whom.pos if whom != null and "pos" in whom else Vector2.INF):
		return # (a blow or an arrow on its way as they came there)
	var there := by.pos if by else from
	if id == LORD:
		if there.distance_to(level.player.map_position()) > LORD_FELL:
			return # (told late: he has fallen and come to at home since)
		_struck(a, level.player.map_position(), there)
		level.outlaws.strike_lord(by, amount)
		map.spearmen().fx.blood(level.player.sprite().global_position, level.player.map_position() - from)
		return
	var who: Object = _by_id.get(id)
	if who is Spearmen.Spearman:
		_struck(a, who.pos, there)
		map.spearmen().hurt(who, amount, from, by)
	elif who is Villagers.Worker:
		_struck(a, who.pos, there)
		map.hurt_villager(who, amount)
		map.spearmen().fx.blood(who.sprite.global_position, who.pos - from)


## A ram struck at `at`, or (a weak blow) a soldier.
func _crash(at: Vector2, much: float) -> void:
	if map.fog_of_war().seen(at):
		var men := map.spearmen()
		if much < HEAVY:
			men.struck.emit("hammer", at)
			return
		men.fx.dust(Vector3(at.x, map.generator.walk_at(at), at.y))
		men.struck.emit("ram", at)


## One of theirs dies: he falls here too, and lies there.
func _fall_in(a: Apart, d: Array) -> void:
	var look: Look = a.looks.get(d[0])
	if look == null or d[1] < 0 or d[1] >= look.hframes * look.vframes or not (d[2] as Vector3).is_finite():
		return
	var s := _figure_sprite()
	s.texture = look.texture
	s.hframes = look.hframes
	s.vframes = look.vframes
	s.offset = d[3]
	s.flip_h = d[4]
	s.set_meta("far", true)
	s.add_child(Villagers.blob_shadow(0.7))
	add_child(s)
	s.position = d[2]
	map.spearmen().fx.fall(s, d[1], d[5])


## The host: a neighbour's people strike at our Stingers.
func _strike_in(a: Apart, kind: StringName, d: Array) -> void:
	var mon := map.monsters()
	if kind == &"poke":
		if _is(d, [TYPE_INT, TYPE_VECTOR2, TYPE_FLOAT]) and d[0] >= 0 and d[0] < map.nests().list().size():
			map.nests().poke(map.nests().list()[d[0]], d[1], clampf(d[2], 0.0, 20.0))
		return
	if d.size() < 2 or typeof(d[0]) != TYPE_INT or typeof(d[1]) != TYPE_VECTOR2:
		return
	var m := mon.by_id(d[0])
	if m == null:
		return
	if kind == &"spear":
		mon.spear(m, d[1])
	elif d.size() > 2 and a.people.has(d[2]):
		mon.provoke(m, a.people[d[2]], d[1])


# ---------------------------------------------------------------------------
# Gifts
# ---------------------------------------------------------------------------

## The neighbour's building under a ray, {slot, wb}; {} if none.
func pick(origin: Vector3, dir: Vector3) -> Dictionary:
	var best := {}
	var best_d := INF
	for a in _others():
		var all: Array = map.village().starts[a.slot].buildings.duplicate()
		for m: Mirror in a.mirrors.values():
			if m.done:
				all.append(m.wb)
		for wb: PlacedBuilding in all:
			var d := wb.ray_distance(origin, dir)
			if d >= 0.0 and d < best_d and map.fog_of_war().explored(Vector2(wb.node.position.x, wb.node.position.z)):
				best_d = d
				best = {"slot": a.slot, "wb": wb}
	return best


## Whether the palisade at `p` is a neighbour's.
func wall_theirs(p: Vector2) -> bool:
	return _wall_of(p) != null


## The neighbour's building on screen at `screen_pos` (null: none).
func building_at(screen_pos: Vector2) -> PlacedBuilding:
	var cam := level.rig.camera
	return pick(cam.project_ray_origin(screen_pos), cam.project_ray_normal(screen_pos)).get("wb")


## A right click with the lord selected: on a neighbour's building he rides
## there, and hands over what he has packed. False: no building of theirs.
func ride_to(screen_pos: Vector2) -> bool:
	var cam := level.rig.camera
	var hit := pick(cam.project_ray_origin(screen_pos), cam.project_ray_normal(screen_pos))
	_errand = {}
	if hit.is_empty():
		return false
	level.storage_visit.end()
	level.player.walk_to(Storage.door(hit.wb))
	level.world_input.show_walk((hit.wb as PlacedBuilding).node.global_position)
	if level.player.carried() == 0:
		noticed.emit("Pack goods from a storage first to give them to %s." % Net.name_of(hit.slot))
		return true
	_errand = hit
	_orders = level.player.walk_orders
	return true


func _errand_step() -> void:
	if _errand.is_empty():
		return
	var lord := level.player
	if lord.walk_orders != _orders or not Net.players.has(_errand.slot):
		_errand = {}
		return
	var wb: PlacedBuilding = _errand.wb
	var here := lord.map_position()
	var d := here.distance_to(Storage.door(wb))
	if d > GIVE_NEAR and (lord.is_moving() or d > GIVE_STOPPED):
		if not lord.is_moving():
			_errand = {}
		return
	var slot: int = _errand.slot
	_errand = {}
	var said := PackedStringArray()
	for res: String in lord.cargo.duplicate():
		var n := level.storage_visit.hand_over(res, int(lord.cargo[res]), wb.node)
		if n > 0:
			Net.tell_one(slot, &"gift", [res, n])
			said.append("%d %s" % [n, Economy.good_name(res).replace("_", " ")])
	if not said.is_empty():
		noticed.emit("You gave %s to %s." % [", ".join(said), Net.name_of(slot)])


func _gift_in(a: Apart, res: String, n: int) -> void:
	var t := map.settlements[0]
	if not t.economy.stock.has(res) or n < 1 or n > PlayerRider.CARRY_MAX:
		return
	var at := t.spawn_pos
	var into := t.storage.storage_for(at, res)
	t.storage.deposit(res, n, Storage.door(into) if into else at, into)
	noticed.emit("%s brings you %d %s." % [Net.name_of(a.slot), n, Economy.good_name(res).replace("_", " ")])


# ---------------------------------------------------------------------------
# For the rest of the game
# ---------------------------------------------------------------------------

## The neighbours' torches (as Land.torch_points: x, z, radius, strength).
func torch_points() -> Array:
	var out := []
	for a in _others():
		for id: int in a.puppets:
			var p: Puppet = a.puppets[id]
			if p.flags & F_TORCH:
				out.append(Vector4(p.sprite.position.x, p.sprite.position.z,
					HeatShade.TORCH_RADIUS if id == LORD else Villagers.TORCH_RADIUS, 0.75))
	return out


## Where to write a neighbour's name now: [slot, world point] each - over their
## lord in sight, and over their hall once we have been there.
func name_tags() -> Array:
	var out := []
	for a in _others():
		var lord: Puppet = a.puppets.get(LORD)
		if lord and lord.sprite.visible:
			out.append([a.slot, lord.sprite.global_position + Vector3.UP * 2.4])
		var st := map.village().starts[a.slot]
		if map.fog_of_war().explored(st.center) and not (st.buildings as Array).is_empty():
			var hall: PlacedBuilding = st.buildings[0]
			out.append([a.slot, hall.node.global_position + Vector3.UP * (hall.local_box.end.y * hall.node.scale.y + 0.6)])
	return out


## Someone left: their people go with them, what they built stays.
func _on_left(slot: int, _who: String) -> void:
	var a: Apart = _apart[slot] if slot < _apart.size() else null
	if a:
		_empty(a)


func _empty(a: Apart) -> void:
	for id: int in a.puppets.keys():
		_drop_puppet(a, id)
	for b: Boats.Boat in a.boats.values():
		if is_instance_valid(b.node):
			b.node.queue_free()
	a.boats.clear()
	for r: Array in a.rams.values():
		r[0].queue_free()
	a.rams.clear()


## The connection is gone: we go on alone.
func _on_closed(_why: String) -> void:
	alone()


func alone() -> void:
	for a in _others():
		_empty(a)
	if map.monsters().mirror:
		map.monsters().take_over()
		map.nests().mirror = false
