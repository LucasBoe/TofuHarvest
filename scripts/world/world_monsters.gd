class_name WorldMonsters
extends Node3D
## Swamp monsters. From dusk on they rise out of the swamps (staggered, one
## after another), then fly wherever they like - drawn to people, but scared
## of light. They circle anyone who is out (the player, villagers walking home
## or out early) and dive at them with the stinger (`stung`) - unless that
## person stands in light: then they lurk at its edge, until enough have
## gathered in that light's range (3 in a villager's small torch range, 7 in
## the player's big torch range) and one of them braves the light for a dive
## (and recoils from it afterwards). The fire's light (the heated cells) is
## never braved; it
## and carried torches keep them out; caught in light they recoil and flee. With
## nobody about they lurk around the settlement or roam. In the morning sun
## they recoil and burst. Speared by a spearman (`spear`) one flashes white
## for a frame and bursts at once, knocked back.
##
## Animations: horizontal strips of FRAME x FRAME frames, played at FPS
## (sprites/characters/monster_<name>.png).
##   fly     loop while hovering and flying
##   attack  the dive (back to fly when it ends)
##   hurt    recoil: caught in light, and struck by the morning sun
##   death   bursts into green slime; the monster is gone after the last frame
## The eyes glow in the dark: their pixels (bright yellow) are copied into an
## unshaded layer drawn over the moonlit body.
##
## Sound: each monster carries a looping wing flap (positional, on its body),
## each at its own pitch and starting point so a swarm doesn't beat in unison;
## silent once it bursts.

## A dive hit `target` (a key of `prey`) for `damage`.
signal stung(target: Object, damage: float)

const SHEET := "res://sprites/characters/monster_%s.png"
const FRAME := 24
const FPS := 10.0
## The strike's speed.
const ATTACK_FPS := 12.0
## Wing flap loop: its volume and the spread of pitches between monsters;
## diving it beats faster (pitch times FLAP_DIVE, eased in / out at
## FLAP_EASE per second).
const FLAP := "res://audio/flying_monster_flap.wav"
const FLAP_DB := -10.0
const FLAP_PITCH := Vector2(0.9, 1.1)
const FLAP_DIVE := 1.3
const FLAP_EASE := 8.0

## Time of day they come out (dusk, before the villagers' work ends at 0.74)
## and burst (morning, after work starts at 0.27); each monster bursts a
## little earlier or later (BURST_SPREAD), so they don't all go at once.
const RISE_AT := 0.70
const BURST_AT := 0.29
const BURST_SPREAD := 0.025
## One monster per this many swamp cells, at most MAX_MONSTERS.
const CELLS_PER_MONSTER := 1.25
const MAX_MONSTERS := 40
## Seconds over which the night's monsters appear, and how long one takes to
## rise from the ground to its hover height.
const RISE_SPREAD := 20.0
const RISE_TIME := 1.6

## Heights in art pixels above the ground or water (sprite center): hovering
## (the legs ~7 px clear of the reeds), and the bob.
const HOVER_PX := 18.0
const BOB_PX := 1.5
const SPEED := 2.2
## Seconds hovering in place between flights; a flight is re-aimed after
## RETARGET seconds (people move).
const IDLE := Vector2(0.3, 1.4)
const RETARGET := 2.5
## People closer than NOTICE get circled at ORBIT distance (or at the edge of
## their light) by up to PER_PERSON monsters each; the rest lurk / roam.
## People in the dark closer than ATTACK_RANGE get dived at. A monster dives
## every COOLDOWN seconds at most, a person is dived at every PERSON_COOLDOWN.
const NOTICE := 18.0
const PER_PERSON := 10
const ORBIT := Vector2(1.5, 3.5)
const ATTACK_RANGE := 3.5
const COOLDOWN := Vector2(2.5, 5.0)
const PERSON_COOLDOWN := Vector2(4.0, 7.0)
## Enough monsters in the range of the light guarding someone make the
## nearest ready one dive at them, braving that light: CROWD_TORCH in a small
## torch's range (a villager's own), CROWD_PLAYER in the big one's (the
## player's; each light brings its number, see `lights`). The strongest light
## someone stands in guards them; never braved: the fire's light. Someone in
## the dark counts as guarded by a small torch's range (DARK_RANGE).
const CROWD_TORCH := 3
const CROWD_PLAYER := 7
const DARK_RANGE := 4.5
## The dive: swoops in at ATTACK_SPEED until right alongside the victim, then
## strikes there - the attack animation, the sting landing with frame
## STING_FRAME, its stinger tip on the victim's body (VICTIM_PX above their
## feet) - for STING damage. Gives up the approach after ATTACK_TIMEOUT s.
const ATTACK_SPEED := 6.5
const STING_FRAME := 2
const VICTIM_PX := 5.0
const STING := 2.0
const ATTACK_TIMEOUT := 4.0
## With nobody about: share of flights to the settlement's buildings (else a
## roam of ROAM distance), and how far around a building they lurk.
const LURK := 0.45
const LURK_RADIUS := Vector2(2.0, 5.5)
const ROAM := Vector2(4.0, 10.0)
## Light: torches scare them within this share of their lit radius (the bright
## core, see heat_common.gdshaderinc); how far ahead they look for light while
## flying, and how fast / how long they flee once caught in it.
const TORCH_CORE := 0.75
const LOOKAHEAD := 1.2
const FLEE_SPEED := 4.5
const FLEE_TIME := 2.0
## Times the hurt recoil plays before the burst at dawn.
const HURT_LOOPS := 2
## Speared: drawn as a white silhouette (unshaded) for the frame it is hit,
## then the burst - knocked back away from the spear at KNOCKBACK, slowing
## as it bursts.
const KNOCKBACK := 7.0

## SCARED: caught in light, fleeing out of it. HURT: the morning sun (then DIE).
enum St { RISE, IDLE, FLY, ATTACK, SCARED, HURT, DIE }

## Set every frame from the day / night cycle: time of day (0 midnight,
## 0.5 noon) decides when they are out, night (0 day .. 1 night) the eye glow.
var time_of_day := 0.4
var night := 0.0
## Optional: () -> Dictionary, the people about: key (any object, passed
## back with `stung`) -> map position.
var prey: Callable
## Optional: () -> PackedVector4Array, carried torches as Vector4(x, z, lit
## radius, monsters it takes to brave it - CROWD_TORCH, CROWD_PLAYER). The
## fire's light is read from the heated cells.
var lights: Callable
## Optional: (AudioStreamPlayer3D) -> void, called with each monster's flap
## player (the AudioManager's register_3d: range follows the zoom).
var register_sound: Callable

var gen: WorldGenerator
var village: WorldVillage
var _monsters: Array[Monster] = []
## Seconds until each of tonight's remaining monsters rises.
var _pending: Array[float] = []
## Tonight's monsters were scheduled (reset once day has come).
var _tonight := false
## This frame's torches (from `lights`).
var _torches := PackedVector4Array()
## Game seconds, and when each person (prey key) may be dived at again.
var _clock := 0.0
var _person_ready := {}
## This frame's camera (billboard space for lining up the sting).
var _cam: Camera3D
## Stinger tip in the strike frame: art pixels from the sprite center
## (x right, y up; the art faces left).
var _tip := Vector2(-6.5, -7.5)
var _tex := {} # anim name -> Texture2D
var _frames := {} # anim name -> frame count
var _eyes := {} # anim name -> Texture2D with only the eye pixels
var _white := {} # anim name -> Texture2D, every pixel white (the hit flash)
var _flap: AudioStreamWAV # looping
var _rng := RandomNumberGenerator.new()


class Monster:
	var root: Node3D # on the ground (carries the shadow)
	var sprite: Sprite3D
	var eyes: Sprite3D # glowing eye pixels (unshaded), over the sprite
	var shadow: Node3D
	var flap: AudioStreamPlayer3D # wing flap loop, on the sprite (null: no sound)
	var flap_pitch := 1.0 # its own pitch, when not diving
	var state: int = St.RISE
	var anim := "fly"
	var anim_t := 0.0
	var timer := 0.0
	## Seconds to hover in place (IDLE).
	var wait := 0.0
	var target := Vector2.ZERO
	var vel := Vector2.ZERO
	var height := 0.0
	var phase := 0.0
	var cooldown := 0.0
	var dawn := BURST_AT
	## Angle around the person it circles, and which way it goes round.
	var orbit := 0.0
	var spin := 1.0
	## The person it circles (a prey key).
	var circling: Object
	## Diving at: the prey key; braving light for it; on which side of them
	## it strikes (1: right on screen, facing left); striking; stung.
	var victim: Object
	var brave := false
	var side := 1.0
	var striking := false
	var struck := false
	## The frame it was speared in (drawn white; the burst starts after), -1.
	var flash := -1
	var pos: Vector2:
		get: return Vector2(root.position.x, root.position.z)


func build(p_gen: WorldGenerator, p_village: WorldVillage) -> void:
	gen = p_gen
	village = p_village
	for c in get_children():
		c.queue_free()
	_monsters.clear()
	_pending.clear()
	_person_ready.clear()
	_tonight = false
	_rng.seed = gen.settings.world_seed + 666
	if _tex.is_empty():
		for a: String in ["fly", "attack", "hurt", "death"]:
			var t: Texture2D = load(SHEET % a)
			_tex[a] = t
			_frames[a] = maxi(1, t.get_width() / FRAME)
			_eyes[a] = _eye_layer(t)
			_white[a] = _silhouette(t)
		_tip = _stinger_tip(_tex["attack"])
	if _flap == null and ResourceLoader.exists(FLAP):
		_flap = load(FLAP)
		_flap.loop_mode = AudioStreamWAV.LOOP_FORWARD
		_flap.loop_begin = 0
		_flap.loop_end = int(_flap.get_length() * _flap.mix_rate)


func _process(delta: float) -> void:
	if gen == null:
		return
	_clock += delta
	_schedule(delta)
	if _monsters.is_empty():
		return
	_cam = get_viewport().get_camera_3d()
	var people: Dictionary = prey.call() if prey.is_valid() else {}
	_torches = lights.call() if lights.is_valid() else PackedVector4Array()
	_crowd_attacks(people)
	for m in _monsters.duplicate():
		_think(m, delta, people)
		_animate(m, delta, _cam)


## Out at this time of day (from RISE_AT through midnight until `dawn`)?
func _out(dawn := BURST_AT) -> bool:
	return time_of_day >= RISE_AT or time_of_day < dawn


## Dusk: schedule tonight's monsters; day: forget the night.
func _schedule(delta: float) -> void:
	if _out() and not _tonight:
		_tonight = true
		_person_ready.clear()
		for i in _night_count():
			_pending.append(_rng.randf_range(0.0, RISE_SPREAD))
	elif not _out() and _tonight:
		_pending.clear()
		if _monsters.is_empty():
			_tonight = false
	for i in range(_pending.size() - 1, -1, -1):
		_pending[i] -= delta
		if _pending[i] <= 0.0:
			_pending.remove_at(i)
			_rise()


## How many monsters come out tonight.
func _night_count() -> int:
	return mini(MAX_MONSTERS, ceili(_swamps().size() / CELLS_PER_MONSTER))


## Swamp cells monsters come out of: dark (outside the fire's heat and light)
## and not part of the settlement.
func _swamps() -> PackedInt32Array:
	var out := PackedInt32Array()
	for c in gen.cells:
		if c.terrain == WorldCell.Terrain.SWAMP and c.heat == WorldHeat.Level.COLD \
				and not (village and village.cells.has(c.id)):
			out.append(c.id)
	return out


## A new monster rises in a swamp cell.
func _rise() -> Monster:
	var cells := _swamps()
	if cells.is_empty():
		return null
	var m := Monster.new()
	m.phase = _rng.randf() * TAU
	m.dawn = BURST_AT + _rng.randf_range(-0.5, 0.5) * BURST_SPREAD
	m.cooldown = _rng.randf_range(COOLDOWN.x, COOLDOWN.y)
	m.orbit = _rng.randf() * TAU
	m.spin = 1.0 if _rng.randf() < 0.5 else -1.0
	m.root = Node3D.new()
	m.sprite = _sprite(_tex["fly"], true)
	m.root.add_child(m.sprite)
	m.eyes = _sprite(_eyes["fly"], false)
	m.root.add_child(m.eyes)
	m.shadow = WorldVillagers.blob_shadow(1.0)
	m.root.add_child(m.shadow)
	add_child(m.root)
	_add_flap(m)
	m.state = St.RISE
	m.timer = 0.0
	_place(m, _spot_in(cells[_rng.randi() % cells.size()]))
	_monsters.append(m)
	return m


## Dev: everyone rises at once (skips the stagger and the rise).
func spawn_now() -> void:
	_tonight = true
	_pending.clear()
	for i in _night_count():
		var m := _rise()
		if m:
			_idle(m)
			m.height = _px(HOVER_PX)


## Dev: map position of the first monster (null if none).
func first_position() -> Variant:
	return _monsters[0].pos if not _monsters.is_empty() else null


func count() -> int:
	return _monsters.size()


## The monsters diving at someone right now (spearmen stab these).
func diving() -> Array[Monster]:
	var out: Array[Monster] = []
	for m in _monsters:
		if m.state == St.ATTACK:
			out.append(m)
	return out


## A monster's body (its sprite center) in world space.
func body_position(m: Monster) -> Vector3:
	return m.root.position + m.sprite.position


## Is the monster still about (not bursting / gone)?
func alive(m: Monster) -> bool:
	return _monsters.has(m) and m.state not in [St.HURT, St.DIE]


## Stabbed with a spear thrust from `from` (map position): the dive (and its
## sting, if not landed yet) is off; drawn white this very frame, it bursts
## from the next on, knocked back.
func spear(m: Monster, from: Vector2) -> void:
	if not alive(m):
		return
	m.victim = null
	m.striking = false
	m.state = St.DIE
	m.timer = 0.0
	m.shadow.visible = false
	_silence(m)
	m.flash = Engine.get_process_frames()
	_flash(m, true)
	var away := m.pos - from
	m.vel = (away.normalized() if away.length() > 0.01 else Vector2.from_angle(_rng.randf() * TAU)) * KNOCKBACK


# ---------------------------------------------------------------------------
# Behaviour
# ---------------------------------------------------------------------------

func _think(m: Monster, delta: float, people: Dictionary) -> void:
	m.timer += delta
	m.cooldown -= delta
	if not _out(m.dawn) and m.state not in [St.HURT, St.DIE]:
		m.state = St.HURT
		m.timer = 0.0
		_play(m, "hurt")
	elif (m.state in [St.IDLE, St.FLY] or (m.state == St.ATTACK and not m.brave)) \
			and _repel(m.pos) != Vector2.ZERO:
		_scare(m)
	match m.state:
		St.RISE:
			m.height = _px(HOVER_PX) * smoothstep(0.0, 1.0, m.timer / RISE_TIME)
			if m.timer >= RISE_TIME:
				_idle(m)
		St.IDLE:
			_steer(m, m.pos, delta, SPEED)
			_hover(m, delta)
			if _try_attack(m, people):
				return
			if m.timer >= m.wait:
				_fly(m, people)
		St.FLY:
			_steer(m, m.target, delta, SPEED)
			_hover(m, delta)
			if _try_attack(m, people):
				return
			if m.pos.distance_to(m.target) < 0.4:
				_idle(m)
			elif m.timer >= RETARGET:
				_fly(m, people)
		St.ATTACK:
			_dive(m, delta, people)
		St.SCARED:
			_steer(m, m.target, delta, FLEE_SPEED, 8.0, false)
			_hover(m, delta)
			if m.anim == "hurt" and m.anim_t * FPS >= _frames["hurt"]:
				_play(m, "fly")
			if m.timer >= FLEE_TIME or (m.pos.distance_to(m.target) < 0.5 and _repel(m.pos) == Vector2.ZERO):
				_play(m, "fly")
				_idle(m)
		St.HURT:
			_steer(m, m.pos, delta, SPEED)
			if m.anim_t * FPS >= _frames["hurt"] * HURT_LOOPS:
				m.state = St.DIE
				m.shadow.visible = false
				_silence(m)
				_play(m, "death")
		St.DIE:
			_steer(m, m.pos, delta, SPEED) # a knockback runs out
			if m.flash >= 0 and Engine.get_process_frames() > m.flash:
				# Its white frame was drawn: now the burst.
				m.flash = -1
				_flash(m, false)
				_play(m, "death")
			elif m.anim == "death" and m.anim_t * FPS >= _frames["death"]:
				m.root.queue_free()
				_monsters.erase(m)
				return
	_place(m, m.pos + m.vel * delta)


func _idle(m: Monster) -> void:
	m.state = St.IDLE
	m.timer = 0.0
	m.wait = _rng.randf_range(IDLE.x, IDLE.y)


func _fly(m: Monster, people: Dictionary) -> void:
	m.state = St.FLY
	m.timer = 0.0
	m.target = _next_target(m, people)


## Caught in light: recoil and flee out of it (no dive for a moment).
func _scare(m: Monster) -> void:
	m.state = St.SCARED
	m.timer = 0.0
	m.victim = null
	m.brave = false
	m.striking = false
	m.circling = null
	m.cooldown = maxf(m.cooldown, COOLDOWN.x)
	m.target = _unlit(m.pos + _repel(m.pos).normalized() * 2.0)
	_play(m, "hurt")


## Where to fly next: round the nearest person about who isn't crowded yet;
## else lurk by a building, or roam - never into light, nor off the map.
func _next_target(m: Monster, people: Dictionary) -> Vector2:
	m.circling = _person_for(m, people)
	if m.circling != null:
		var person: Vector2 = people[m.circling]
		m.orbit += _rng.randf_range(0.6, 1.5) * m.spin
		return _unlit(person + Vector2.from_angle(m.orbit) * _rng.randf_range(ORBIT.x, ORBIT.y))
	var places := _places()
	if not places.is_empty() and _rng.randf() < LURK:
		var at := places[_rng.randi() % places.size()]
		return _unlit(at + Vector2.from_angle(_rng.randf() * TAU) * _rng.randf_range(LURK_RADIUS.x, LURK_RADIUS.y))
	var p := m.pos + Vector2.from_angle(_rng.randf() * TAU) * _rng.randf_range(ROAM.x, ROAM.y)
	if not gen.cells[gen.cell_at(p)].playable and village:
		p = m.pos.move_toward(village.center, ROAM.y)
	return _unlit(p)


## The nearest person within NOTICE not yet circled by PER_PERSON others
## (null if none).
func _person_for(m: Monster, people: Dictionary) -> Object:
	var near := people.keys().filter(func(k: Object) -> bool:
		return (people[k] as Vector2).distance_to(m.pos) < NOTICE)
	near.sort_custom(func(a: Object, b: Object) -> bool:
		return (people[a] as Vector2).distance_to(m.pos) < (people[b] as Vector2).distance_to(m.pos))
	for key: Object in near:
		var crowd := 0
		for o in _monsters:
			if o != m and o.circling == key and o.state in [St.IDLE, St.FLY]:
				crowd += 1
		if crowd < PER_PERSON:
			return key
	return null


## The settlement's buildings (houses, workplaces, the fire).
func _places() -> PackedVector2Array:
	var out := PackedVector2Array()
	if village:
		for b in village.buildings:
			if is_instance_valid(b.node):
				out.append(Vector2(b.node.position.x, b.node.position.z))
	return out


## Dive at the nearest person in range who stands in the dark.
func _try_attack(m: Monster, people: Dictionary) -> bool:
	if m.cooldown > 0.0:
		return false
	var best: Object = null
	var best_d := ATTACK_RANGE
	for key: Object in people:
		var p: Vector2 = people[key]
		if p.distance_to(m.pos) < best_d and _clock >= _person_ready.get(key, 0.0) \
				and _repel(p) == Vector2.ZERO:
			best = key
			best_d = p.distance_to(m.pos)
	if best == null:
		return false
	_attack(m, best, false, people[best])
	return true


## Enough monsters in the range of the light guarding someone (as many as
## that light is worth; never the fire's): the one nearest them that is ready
## to dive does.
func _crowd_attacks(people: Dictionary) -> void:
	for key: Object in people:
		if _clock < _person_ready.get(key, 0.0):
			continue
		var at: Vector2 = people[key]
		var guard := _guard(at)
		if guard.x <= 0.0:
			continue
		var light := Vector2(guard.y, guard.z)
		var close := 0
		var pick: Monster = null
		for m in _monsters:
			if m.state in [St.IDLE, St.FLY] and m.pos.distance_to(light) < guard.w:
				close += 1
				if m.cooldown <= 0.0 and (pick == null or m.pos.distance_to(at) < pick.pos.distance_to(at)):
					pick = m
		if close >= int(guard.x) and pick:
			_attack(pick, key, true, at)


## Dive at `key` (standing at `at`), from the side of them it is on.
func _attack(m: Monster, key: Object, brave: bool, at: Vector2) -> void:
	m.state = St.ATTACK
	m.timer = 0.0
	m.victim = key
	m.circling = null
	m.brave = brave
	m.striking = false
	m.struck = false
	var right := _screen_right()
	m.side = 1.0 if (m.pos - at).dot(right) >= 0.0 else -1.0
	_person_ready[key] = _clock + _rng.randf_range(PERSON_COOLDOWN.x, PERSON_COOLDOWN.y)


## The dive: swoop in until alongside the victim, then strike there (the
## stinger tip touching them as the sting lands), following them while it
## strikes; then off again (fleeing if it ends up in light).
func _dive(m: Monster, delta: float, people: Dictionary) -> void:
	if not people.has(m.victim) or (not m.striking and m.timer > ATTACK_TIMEOUT):
		_end_dive(m, people) # gone home, or out of reach
		return
	var at := _strike_point(m, people[m.victim])
	var spot := Vector2(at.x, at.z)
	if not m.striking:
		_steer(m, spot, delta, ATTACK_SPEED, 8.0, not m.brave)
		m.height = move_toward(m.height, at.y, delta * 3.0)
		if m.pos.distance_to(spot) < 0.3:
			m.striking = true
			_play(m, "attack")
		return
	# Striking: hold right there, keeping up with the victim.
	m.vel = (spot - m.pos).limit_length(ATTACK_SPEED * delta) / maxf(delta, 0.0001)
	m.height = move_toward(m.height, at.y, delta * 4.0)
	m.sprite.flip_h = m.side < 0.0
	if not m.struck and int(m.anim_t * ATTACK_FPS) >= STING_FRAME:
		m.struck = true
		stung.emit(m.victim, STING)
	if m.anim_t * ATTACK_FPS >= _frames["attack"]:
		_end_dive(m, people)


## Where the sprite center has to be for the stinger tip (strike frame) to
## touch the victim standing at `victim`, on the monster's side of them:
## Vector3(map x, height above the ground there, map z). Lined up in
## billboard space, as the sprites are drawn.
func _strike_point(m: Monster, victim: Vector2) -> Vector3:
	var px := CameraController.SPRITE_PIXEL
	var right := _cam.global_basis.x if _cam else Vector3.RIGHT
	var up := _cam.global_basis.y if _cam else Vector3.UP
	var body := Vector3(victim.x, gen.surface_at(victim), victim.y) + up * VICTIM_PX * px
	# The tip is left of the center in the art (facing left); mirrored when
	# striking from the left.
	var c := body - right * (_tip.x * m.side * px) - up * (_tip.y * px)
	var spot := Vector2(c.x, c.z)
	return Vector3(spot.x, c.y - _ground(spot), spot.y)


## The camera's right on the map (for which side of someone a monster is).
func _screen_right() -> Vector2:
	if _cam == null:
		return Vector2.RIGHT
	return Vector2(_cam.global_basis.x.x, _cam.global_basis.x.z).normalized()


func _end_dive(m: Monster, people: Dictionary) -> void:
	m.cooldown = _rng.randf_range(COOLDOWN.x, COOLDOWN.y)
	m.victim = null
	m.brave = false
	m.striking = false
	_play(m, "fly")
	if _repel(m.pos) != Vector2.ZERO:
		_scare(m)
	else:
		_fly(m, people)


# ---------------------------------------------------------------------------
# Light
# ---------------------------------------------------------------------------

## Which way light pushes a monster at p (ZERO in the dark): away from the
## fire inside the heated cells, away from each torch within its bright core
## (harder toward the flame).
func _repel(p: Vector2) -> Vector2:
	var out := Vector2.ZERO
	if _fire_lit(p):
		out += (p - village.fire_pos).normalized()
	for t in _torches:
		var r := t.z * TORCH_CORE
		var d := p.distance_to(Vector2(t.x, t.y))
		if d < r:
			out += (p - Vector2(t.x, t.y)).normalized() * (1.0 + 2.0 * (1.0 - d / r))
	return out


## In the fire's light (a heated cell)?
func _fire_lit(p: Vector2) -> bool:
	return village != null and village.hearth_cell >= 0 \
			and gen.cells[gen.cell_at(p)].heat != WorldHeat.Level.COLD


## The light guarding a person at p - the strongest whose range they stand
## in (the nearer one of equals): Vector4(monsters needed in its range for a
## dive, its center x, z, its range). x = 0: the fire's light, never braved.
## In the dark: a small torch's worth around them.
func _guard(p: Vector2) -> Vector4:
	if _fire_lit(p):
		return Vector4.ZERO
	var best := Vector4(CROWD_TORCH, p.x, p.y, DARK_RANGE)
	var lit := false
	for t in _torches:
		var d := p.distance_to(Vector2(t.x, t.y))
		if d >= t.z:
			continue
		if not lit or t.w > best.x or (t.w == best.x and d < p.distance_to(Vector2(best.y, best.z))):
			best = Vector4(t.w, t.x, t.y, t.z)
			lit = true
	return best


## p, or the nearest dark spot pushed out of the light from there.
func _unlit(p: Vector2) -> Vector2:
	for i in 40:
		var away := _repel(p)
		if away == Vector2.ZERO:
			return p
		p += away.normalized() * 0.75
	return p


## Velocity toward `to`, slowing on arrival; with `avoid` steering around
## light seen ahead (sliding along its edge rather than stopping at it);
## `grip`: how fast it turns.
func _steer(m: Monster, to: Vector2, delta: float, speed: float, grip := 3.0, avoid := true) -> void:
	var d := to - m.pos
	var want := d.normalized() * speed * clampf(d.length() / 0.8, 0.0, 1.0)
	if avoid and want != Vector2.ZERO:
		var away := _repel(m.pos + want.normalized() * LOOKAHEAD)
		if away != Vector2.ZERO:
			var out := away.normalized()
			var side := out.orthogonal() * signf(out.orthogonal().dot(want) + 0.001)
			want = (want + (out + side) * speed).limit_length(speed)
	m.vel = m.vel.lerp(want, clampf(delta * grip, 0.0, 1.0))


# ---------------------------------------------------------------------------
# Placement and sprites
# ---------------------------------------------------------------------------

## A random point inside a cell (pulled a bit toward the middle).
func _spot_in(id: int) -> Vector2:
	var c := gen.cells[id]
	var r := Rect2(c.outline[0], Vector2.ZERO)
	for p in c.outline:
		r = r.expand(p)
	for i in 16:
		var p := Vector2(_rng.randf_range(r.position.x, r.end.x), _rng.randf_range(r.position.y, r.end.y))
		p = p.lerp(c.centroid, 0.25)
		if Geometry2D.is_point_in_polygon(p, c.outline):
			return p
	return c.centroid


## Gently ease toward the hover height (after a dive or the rise).
func _hover(m: Monster, delta: float) -> void:
	m.height = move_toward(m.height, _px(HOVER_PX), delta * 1.2)


## Art pixels -> world units.
static func _px(n: float) -> float:
	return n * CameraController.SPRITE_PIXEL


## Ground or water surface under p (they fly over ponds).
func _ground(p: Vector2) -> float:
	return maxf(gen.surface_at(p), gen.settings.water_level)


func _place(m: Monster, p: Vector2) -> void:
	m.root.position = Vector3(p.x, _ground(p), p.y)
	var bob := sin(Time.get_ticks_msec() * 0.0028 + m.phase) * _px(BOB_PX) if m.state not in [St.ATTACK, St.DIE] else 0.0
	m.sprite.position.y = m.height + bob
	m.shadow.scale = Vector3.ONE * lerpf(1.0, 0.7, clampf(m.height / _px(HOVER_PX), 0.0, 1.0))


## Drawn as a white silhouette of its current frame (a spear hit), or back
## to normal.
func _flash(m: Monster, on: bool) -> void:
	m.sprite.shaded = not on
	m.sprite.texture = (_white if on else _tex)[m.anim]
	m.eyes.visible = not on


func _play(m: Monster, anim: String) -> void:
	m.anim = anim
	m.anim_t = 0.0
	for s: Sprite3D in [m.sprite, m.eyes]:
		s.texture = (_tex if s == m.sprite else _eyes)[anim]
		s.hframes = _frames[anim]
		s.frame = 0


func _animate(m: Monster, delta: float, cam: Camera3D) -> void:
	if not is_instance_valid(m.sprite):
		return
	m.anim_t += delta
	var n: int = _frames[m.anim]
	var f := int(m.anim_t * (ATTACK_FPS if m.anim == "attack" else FPS))
	m.sprite.frame = f % n if m.anim in ["fly", "hurt"] else mini(f, n - 1)
	# The art faces left: mirror while moving right on screen.
	if cam and m.vel.length() > 0.15 and m.state != St.DIE and not m.striking:
		var sx := m.vel.x * cam.global_basis.x.x + m.vel.y * cam.global_basis.x.z
		if absf(sx) > 0.1:
			m.sprite.flip_h = sx > 0.0
	# Glowing eyes only once it is dark (in daylight the art's own eyes show).
	m.eyes.visible = night > 0.25 and m.flash < 0
	m.eyes.frame = m.sprite.frame
	m.eyes.flip_h = m.sprite.flip_h
	# Just in front of the body (toward the camera), so the depth test keeps them on top.
	m.eyes.position = m.sprite.position + (cam.global_basis.z * 0.05 if cam else Vector3.ZERO)
	# Wings beat faster in a dive.
	if m.flap:
		var want := m.flap_pitch * (FLAP_DIVE if m.state == St.ATTACK else 1.0)
		m.flap.pitch_scale = lerpf(m.flap.pitch_scale, want, clampf(delta * FLAP_EASE, 0.0, 1.0))


## The wing flap loop, on the body: its own pitch, from a random point in the
## loop.
func _add_flap(m: Monster) -> void:
	if _flap == null:
		return
	m.flap = AudioStreamPlayer3D.new()
	m.flap.stream = _flap
	m.flap.volume_db = FLAP_DB
	m.flap_pitch = _rng.randf_range(FLAP_PITCH.x, FLAP_PITCH.y)
	m.flap.pitch_scale = m.flap_pitch
	m.sprite.add_child(m.flap)
	if register_sound.is_valid():
		register_sound.call(m.flap)
	m.flap.play(_rng.randf() * _flap.get_length())


func _silence(m: Monster) -> void:
	if m.flap:
		m.flap.stop()


func _sprite(tex: Texture2D, shaded: bool) -> Sprite3D:
	var s := Sprite3D.new()
	s.texture = tex
	s.hframes = _frames["fly"]
	s.pixel_size = CameraController.SPRITE_PIXEL
	s.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	s.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	s.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
	s.shaded = shaded
	s.double_sided = true
	s.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if shaded else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return s


## The stinger tip in the strike frame (STING_FRAME) of the attack strip:
## its lowest, leftmost pixel, from the frame center (x right, y up).
static func _stinger_tip(tex: Texture2D) -> Vector2:
	var img := tex.get_image()
	if img.is_compressed():
		img.decompress()
	var best := Vector2i(-1, -1)
	for y in FRAME:
		for x in FRAME:
			if img.get_pixel(STING_FRAME * FRAME + x, y).a > 0.5 and (best.x < 0 or y - x > best.y - best.x):
				best = Vector2i(x, y)
	if best.x < 0:
		return Vector2(-6.5, -7.5)
	return Vector2(best.x + 0.5 - FRAME * 0.5, FRAME * 0.5 - best.y - 0.5)


## The strip with every pixel white (keeping its shape): the hit flash.
static func _silhouette(tex: Texture2D) -> Texture2D:
	var img := tex.get_image()
	if img.is_compressed():
		img.decompress()
	img.convert(Image.FORMAT_RGBA8)
	for y in img.get_height():
		for x in img.get_width():
			if img.get_pixel(x, y).a > 0.5:
				img.set_pixel(x, y, Color.WHITE)
	return ImageTexture.create_from_image(img)


## The strip with everything but the eyes (bright yellow) cleared.
static func _eye_layer(tex: Texture2D) -> Texture2D:
	var img := tex.get_image()
	if img.is_compressed():
		img.decompress()
	img.convert(Image.FORMAT_RGBA8)
	for y in img.get_height():
		for x in img.get_width():
			var c := img.get_pixel(x, y)
			if not (c.a > 0.5 and c.r > 0.8 and c.g > 0.75 and c.b < 0.45):
				img.set_pixel(x, y, Color(0, 0, 0, 0))
	return ImageTexture.create_from_image(img)
