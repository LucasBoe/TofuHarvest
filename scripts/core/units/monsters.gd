class_name Monsters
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
## nobody about they lurk around the settlement or roam. At daybreak they fly
## to a dark swamp nearby, land and sink into it, hidden through the day; at
## dusk they rise from there again (new ones rise too, to make up the night's
## number). Speared by a spearman (`spear`) one flashes white for a frame and
## bursts at once, knocked back. Set upon (a spearman or the player sent at
## it with a right click: `provoke`) it turns on its attacker: a dive that
## braves their light, so the blow can meet it.
##
## Nests (Nests): each swamp area's monsters are its nest's. Poked by
## spearmen, a nest turns angry and its monsters come out of it, shrieking
## (by day too: those hiding in its swamp first, then new ones) - FIRST_WAVE
## at once, then one every ROUSE_EVERY s while fewer than DEFENDERS of them
## are out. Few, but fierce: they dive from farther, far more often, and
## torches don't scare them (the fire's light still does). They stay out, sun
## or not, until the nest calms down. A nest poked to pieces takes its
## monsters with it (they burst), and its swamp stays empty.
##
## Raiders: where the map has it so (LandSettings.stinger_raid) as many more
## come out of the swamps each night, straight to the home village (RAID_AT).
## The fire's light keeps them off like any Stinger: they hunt whoever is out in
## the dark round the village; indoors they get nobody. They keep to the
## village, set on one after the other, sting MEALS times each, then fly off; by RAID_END the rest do.
##
## Nest guards: besides those, every nest keeps GUARDS of its own that never
## stray from it - so the swamp right round a nest is the dangerous part of
## any road through it. They hover round it all night; by day they keep
## inside the hive until someone comes within GUARD_WAKE of it (or it is
## poked), then climb out one by one, shrieking. They go for anyone within
## GUARD_LEASH of the nest as fiercely as its defenders (DEFEND_*; torches
## don't scare them, the fire's light still does) and leave be whoever gets
## past it. By day, with nobody within GUARD_LEASH for GUARD_CALM s, they
## crawl back in. One lost is made up every GUARD_REGROW s. A nest fighting
## a story's set brood keeps them in (brood), as does any in `unguarded`.
##
## Animations: horizontal strips of FRAME x FRAME frames, played at FPS
## (sprites/characters/monster_<name>.png).
##   fly     loop while hovering and flying
##   attack  the dive (back to fly when it ends)
##   hurt    recoil: caught in light (and struck by the morning sun, if no
##           swamp is left to hide in)
##   death   bursts into green slime; the monster is gone after the last frame
## The eyes glow in the dark: their pixels (bright yellow) are copied into an
## unshaded layer drawn over the moonlit body.
##
## Sound: each monster carries a looping wing flap (positional, on its body),
## each at its own pitch and starting point so a swarm doesn't beat in unison;
## silent once it bursts.

## A dive hit `target` (a key of `prey`) for `damage`.
signal stung(target: Object, damage: float)
## Came out of its nest, angry.
signal shrieked(pos: Vector2)
## Spear impact or the start of sunlight damage (once, not per animation loop;
## the sun only gets those with no swamp left to hide in).
signal damaged(pos: Vector2)

const SHEET := "res://sprites/characters/monster_%s.png"
const FRAME := 24
const FPS := 10.0
## The strike's speed.
const ATTACK_FPS := 12.0
## Wing flap loop: its volume and the spread of pitches between monsters;
## diving it beats faster (pitch times FLAP_DIVE, eased in / out at
## FLAP_EASE per second).
const FLAP := "res://audio/flying_monster_flap.wav"
const FLAP_DB := -16.0
const FLAP_PITCH := Vector2(0.9, 1.1)
const FLAP_DIVE := 1.3
const FLAP_EASE := 8.0

## Time of day they come out (dusk, before the villagers' work ends at 0.74)
## and go to hide (morning, after work starts at 0.27); each monster goes a
## little earlier or later (HIDE_SPREAD), so they don't all go at once.
const RISE_AT := 0.70
const HIDE_AT := 0.29
const HIDE_SPREAD := 0.025
## One monster per this many swamp cells, at most MAX_MONSTERS (cut by 60%
## from one per 1.25 cells, at most 40).
const CELLS_PER_MONSTER := 3.125
const MAX_MONSTERS := 16
## Seconds over which the night's monsters appear, and how long one takes to
## rise out of the swamp to its hover height.
const RISE_SPREAD := 20.0
const RISE_TIME := 1.6
## Daybreak: the speed home to the swamp (hurrying out of the sun), re-aimed
## after HOME_RETRY s if it can't get there (someone's light in the way); how
## long landing and sinking in takes; under, the sprite center is SINK_PX art
## pixels below the ground (the whole body gone). They hide in one of the
## HIDE_CHOICES dark swamp cells nearest them.
const HOME_SPEED := 3.5
const HOME_RETRY := 8.0
const LAND_TIME := 2.2
const SINK_PX := -12.0
const HIDE_CHOICES := 3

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
## Times the hurt recoil plays before the burst (no swamp left at dawn,
## their nest destroyed).
const HURT_LOOPS := 2
## An angry nest's monsters: FIRST_WAVE come out WAVE_GAP s apart as it
## turns angry, then one every ROUSE_EVERY s while fewer than DEFENDERS of
## them are out. They rise out of its top to RISE_ABOVE art pixels above it.
const FIRST_WAVE := 3
const WAVE_GAP := 0.4
const ROUSE_EVERY := 2.0
const DEFENDERS := 5
const RISE_ABOVE := 10.0
## The defenders' fierceness: people within DEFEND_RANGE get dived at, a
## defender dives every DEFEND_COOLDOWN s, a person is dived at by them
## every DEFEND_PERSON_COOLDOWN s, and their sting does DEFEND_STING damage.
const DEFEND_RANGE := 7.0
const DEFEND_STING := 3.0
const DEFEND_COOLDOWN := Vector2(0.7, 1.4)
const DEFEND_PERSON_COOLDOWN := Vector2(1.2, 2.2)
## Nest guards (see the top): how many a nest keeps; how near someone has
## to come to bring them out by day; how far from the nest they go for
## anyone (and give up a dive beyond it, plus GUARD_GIVE_UP); how far from it
## they hover with nobody near; how long nobody may be near by day before
## they go back in; and how long the nest takes to make up one lost.
const GUARDS := 3
const GUARD_WAKE := 6.5
const GUARD_LEASH := 9.0
const GUARD_GIVE_UP := 2.0
const GUARD_ORBIT := Vector2(1.5, 4.0)
const GUARD_CALM := 5.0
const GUARD_REGROW := 90.0
## Seconds between looks for people near the nests (their hidden guards).
const GUARD_LOOK := 0.25
## Speared: drawn as a white silhouette (unshaded) for the frame it is hit,
## then the burst - knocked back away from the spear at KNOCKBACK, slowing
## as it bursts.
const KNOCKBACK := 7.0

## The raid on the home village: when its stingers set out (one after another
## within RAID_SPREAD s, at RAID_SPEED) and when they give up - other beasts
## come after them (night_pack.gd); after how many stings one has
## had enough; out of which of the dark swamp cells nearest to the village
## they come; how far round its fire they look for people.
const RAID_AT := 0.70
const RAID_END := 0.04
const RAID_SPREAD := 8.0
const RAID_SPEED := 4.0
const MEALS := 3
const RAID_FROM := 6
const RAID_ROUND := Vector2(3.0, 15.0)

## Thrown back by Land.ward: white for so long, carried off for so long.
const WARD_FLASH := 0.09
const WARD_THROW := 0.3
const WARD := preload("res://scripts/core/land/ward.gd")

## SCARED: caught in light, fleeing out of it. HOME: daybreak, off to the
## swamp to hide in; LAND: landing there and sinking in; HIDDEN: in the swamp
## until dusk (not drawn). HURT: the morning sun, with no swamp left to hide
## in (then DIE).
enum St { RISE, IDLE, FLY, ATTACK, SCARED, HOME, LAND, HIDDEN, HURT, DIE }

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
## Optional: (slot) -> PackedVector2Array, another player's buildings: the
## monsters lurk by theirs as by ours (Neighbours).
var neighbour_places: Callable
## Optional: (AudioStreamPlayer3D) -> void, called with each monster's flap
## player (the AudioManager's register_3d: fades as the view widens).
var register_sound: Callable
## Fog of war: func(Vector2) -> bool, is that spot in sight? (Unset: all are.)
var seen: Callable
## The swamps' nests (set by Land): whose monsters are whose, and the
## angry ones send theirs out.
var nests: Nests

## The circle no beast bears (Land.ward).
var ward := WARD.new()
## The one thinking now is still burnt from it: it keeps out.
var _shut := false
## Off: no raid comes (a story's, till the village is the player's).
var raids := true
## Seconds until each of the raid's stingers yet to come sets out; the raid of
## tonight has begun.
var _raiders: Array[float] = []
var _raided := false
## Whom they all go for: the villager one of them stung, till that one is down
## or indoors.
var _raid_prey: Object
## Another machine has the monsters (a game with others, not its host): ours
## only show what it sends (apply), and what our people do to them is passed
## on (`asked`: "spear" / "provoke" with [id, map point, who], "poke" with
## [nest index, from, damage]) .
var mirror := false
signal asked(what: StringName, data: Array)
## Number of the next monster (Monster.id).
var _next_id := 1
## Ids of those we struck down before the other machine knew.
var _slain := {}
var gen: LandGenerator
var village: Village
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
## Angry nests sending out monsters: nest -> [seconds to the next one, how
## many of the first wave are still to come].
var _rousing := {}
## A nest's brood, where set: how many more monsters it may still send out
## (nest -> count) - a fight of a set size (a story's). Not set: it sends
## them out without end while angry (DEFENDERS at a time).
var brood := {}
## Nests whose guards stay in the hive (nest -> true): a story's own fight.
var unguarded := {}
## Nests swarmed by day too (nest -> how many): so many guards, always out
## round it - a nest to keep away from. They leave whoever stays
## GUARD_LEASH off alone, as any guards.
var swarms := {}
## Where a nest's brood goes first (nest -> map position): the people it is
## after may be too far off to be noticed from the nest.
var brood_to := {}
## Nests keep guards at all (off: none come out anywhere).
var guarded := true
## Nest -> seconds until it makes up a lost guard (set once its first guards
## are made).
var _regrow := {}
## Seconds until the next look for people near the nests.
var _guard_look := 0.0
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
	var id := 0
	## Mirrored: where the other machine has it, and since when we asked it to
	## turn on someone (ms).
	var goal := Vector2.ZERO
	var goal_height := 0.0
	var provoked := 0
	var root: Node3D # on the ground (carries the shadow)
	var sprite: Sprite3D
	var lit: ShaderMaterial # the sprite's lighting (Villagers.lit; off while it flashes)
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
	var dawn := HIDE_AT
	## Its height as it began to land.
	var land_from := 0.0
	## Rising: from and to this height.
	var rise_from := 0.0
	var rise_to := 0.0
	## Its nest (whose swamp it rose from / hid in; null: none), and the nest
	## it came out of to defend (while that is angry).
	var nest: Nests.Nest
	var defends: Nests.Nest
	## The nest it guards (null: not a guard), and for how long nobody has
	## been near that nest.
	var guards: Nests.Nest
	var calm := 0.0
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
	## Thrown back by Land.ward: seconds it is still being carried off, and for
	## how long it is burnt (keeps out).
	var thrown := 0.0
	## Sent off for good (leave).
	var leaving := false
	var burnt := 0.0
	## Where it flies straight to, whatever light is on the way (send; INF:
	## nowhere).
	var bound := Vector2.INF
	## One of the raid on the home village; its stings so far.
	var raider := false
	var meals := 0
	var pos: Vector2:
		get: return Vector2(root.position.x, root.position.z)


func build(p_gen: LandGenerator, p_village: Village) -> void:
	gen = p_gen
	village = p_village
	for c in get_children():
		c.queue_free()
	_monsters.clear()
	_pending.clear()
	_person_ready.clear()
	_rousing.clear()
	_regrow.clear()
	_guard_look = 0.0
	_tonight = false
	_raiders.clear()
	_raided = false
	_rng.seed = gen.settings.world_seed + 666
	if _tex.is_empty():
		for a: String in ["fly", "attack", "hurt", "death"]:
			var t: Texture2D = load(SHEET % a)
			_tex[a] = t
			_frames[a] = maxi(1, t.get_width() / FRAME)
			_eyes[a] = eye_layer(t)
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
	if mirror:
		_follow(delta)
		return
	_schedule(delta)
	_schedule_raid(delta)
	_defend_nests(delta)
	_guard_nests(delta)
	if count() == 0:
		return # (all hidden: nothing to do by day)
	_cam = get_viewport().get_camera_3d()
	var people: Dictionary = prey.call() if prey.is_valid() else {}
	_torches = lights.call() if lights.is_valid() else PackedVector4Array()
	_crowd_attacks(people)
	for m in _monsters.duplicate():
		if m.state != St.HIDDEN:
			m.burnt = maxf(m.burnt - delta, 0.0)
			_shut = m.burnt > 0.0
			_think(m, delta, people)
			_shut = false
			_animate(m, delta, _cam)
	# Fog of war: only those in our people's sight are shown (still heard).
	for m in _monsters:
		if m.state != St.HIDDEN and is_instance_valid(m.root):
			m.root.visible = not seen.is_valid() or seen.call(m.pos)


## Out at this time of day (from RISE_AT through midnight until `dawn`)?
func _out(dawn := HIDE_AT) -> bool:
	return time_of_day >= RISE_AT or time_of_day < dawn


## Dusk: tonight's monsters rise - the hidden ones where they hid, new ones
## to make up the night's number (staggered); day: forget the night.
func _schedule(delta: float) -> void:
	if _out() and not _tonight:
		_tonight = true
		_person_ready.clear()
		var hidden := 0
		var night := _night_count()
		for m in _monsters.duplicate():
			if m.state != St.HIDDEN or m.guards:
				continue
			if hidden >= night:
				_remove(m) # (more hid than the swamps feed: nests' defenders)
				continue
			hidden += 1
			m.timer = 0.0
			m.wait = _rng.randf_range(0.0, RISE_SPREAD)
		for i in maxi(0, night - hidden):
			_pending.append(_rng.randf_range(0.0, RISE_SPREAD))
	elif not _out() and _tonight:
		_pending.clear()
		if not _monsters.any(func(m: Monster) -> bool: return m.state != St.HIDDEN and m.guards == null):
			_tonight = false # (guards out by day don't count)
	for i in range(_pending.size() - 1, -1, -1):
		_pending[i] -= delta
		if _pending[i] <= 0.0:
			_pending.remove_at(i)
			_rise()
	if _tonight:
		for m in _monsters.duplicate():
			if m.state == St.HIDDEN and m.guards == null and not m.leaving and _out(m.dawn):
				m.timer += delta
				if m.timer >= m.wait:
					_wake(m)


## The night's raid on the home village: always as many.
func _schedule_raid(delta: float) -> void:
	var many := gen.settings.stinger_raid
	if many <= 0:
		return
	if not _raid_time():
		_raided = false
		_raiders.clear()
		return
	if not raids:
		return
	if not _raided:
		_raided = true
		for i in many:
			_raiders.append(_rng.randf_range(0.0, RAID_SPREAD))
	for i in range(_raiders.size() - 1, -1, -1):
		_raiders[i] -= delta
		if _raiders[i] <= 0.0:
			_raiders.remove_at(i)
			_raid_one()


func _raid_time() -> bool:
	return time_of_day >= RAID_AT or time_of_day < RAID_END


## One more rises in a swamp near the village, bound for it.
func _raid_one() -> void:
	var cells := Array(_swamps())
	if cells.is_empty():
		return
	var home := village.center # (the town: on Splintered Bog its fire is the circle's, away from it)
	cells.sort_custom(func(a: int, b: int) -> bool:
		return gen.cells[a].centroid.distance_squared_to(home) < gen.cells[b].centroid.distance_squared_to(home))
	var m := _new_monster(_spot_in(cells[_rng.randi() % mini(RAID_FROM, cells.size())]))
	m.raider = true
	m.bound = _unlit(home + Vector2.from_angle(_rng.randf() * TAU) * _rng.randf_range(RAID_ROUND.x, RAID_ROUND.y))
	_start_rise(m, _px(SINK_PX), _px(HOVER_PX))


## How many monsters come out tonight: one per CELLS_PER_MONSTER dark swamp
## cells (at most MAX_MONSTERS) - times the share of them whose nest still
## stands, so every nest destroyed makes the nights quieter.
func _night_count() -> int:
	var dark := 0
	var fed := 0
	for c in gen.cells:
		if _dark_swamp(c, false):
			dark += 1
			if nests == null or nests.alive_at(c.id):
				fed += 1
	if dark == 0:
		return 0
	return ceili(mini(MAX_MONSTERS, ceili(dark / CELLS_PER_MONSTER)) * float(fed) / dark)


## Swamp cells monsters come out of and hide in: dark (outside the fire's
## heat and light) and not part of the settlement.
func _swamps() -> PackedInt32Array:
	var out := PackedInt32Array()
	for c in gen.cells:
		if _dark_swamp(c):
			out.append(c.id)
	return out


## (`fed`: and its nest standing - a cleared swamp feeds none.)
func _dark_swamp(c: Cell, fed := true) -> bool:
	return c.terrain == Cell.Terrain.SWAMP and c.heat == FireHeat.Level.COLD \
			and not (village and village.cells.has(c.id)) \
			and (not fed or nests == null or nests.alive_at(c.id))


## A new monster rises in a swamp cell.
func _rise() -> Monster:
	var cells := _swamps()
	if cells.is_empty():
		return null
	var cell := cells[_rng.randi() % cells.size()]
	var m := _new_monster(_spot_in(cell))
	m.nest = nests.at_cell(cell) if nests else null
	_start_rise(m, _px(SINK_PX), _px(HOVER_PX))
	return m


## A new monster at `at` (map position).
func _new_monster(at: Vector2) -> Monster:
	var m := Monster.new()
	m.id = _next_id
	_next_id = _next_id % 65000 + 1
	m.phase = _rng.randf() * TAU
	m.dawn = HIDE_AT + _rng.randf_range(-0.5, 0.5) * HIDE_SPREAD
	m.cooldown = _rng.randf_range(COOLDOWN.x, COOLDOWN.y)
	m.orbit = _rng.randf() * TAU
	m.spin = 1.0 if _rng.randf() < 0.5 else -1.0
	m.root = Node3D.new()
	m.sprite = _sprite(_tex["fly"], true)
	m.lit = Villagers.lit(m.sprite)
	m.root.add_child(m.sprite)
	m.eyes = _sprite(_eyes["fly"], false)
	m.root.add_child(m.eyes)
	m.shadow = Villagers.blob_shadow(1.0)
	m.root.add_child(m.shadow)
	add_child(m.root)
	_add_flap(m)
	_place(m, at)
	_monsters.append(m)
	return m


## Rises (RISE) from height `from` to `to`.
func _start_rise(m: Monster, from: float, to: float) -> void:
	m.state = St.RISE
	m.timer = 0.0
	m.vel = Vector2.ZERO
	m.rise_from = from
	m.rise_to = to
	m.height = from
	_place(m, m.pos)


func _remove(m: Monster) -> void:
	m.root.queue_free()
	_monsters.erase(m)


## A hidden monster rises again where it hid (somewhere else in the swamps if
## that spot isn't dark swamp any more - the settlement grew; gone if no
## swamp is left). False if gone.
func _wake(m: Monster) -> bool:
	if not _dark_swamp(gen.cells[gen.cell_at(m.pos)]):
		var cells := _swamps()
		if cells.is_empty():
			_remove(m)
			return false
		var cell := cells[_rng.randi() % cells.size()]
		_place(m, _spot_in(cell))
		m.nest = nests.at_cell(cell) if nests else null
	m.cooldown = _rng.randf_range(COOLDOWN.x, COOLDOWN.y)
	_unhide(m)
	_start_rise(m, _px(SINK_PX), _px(HOVER_PX))
	return true


## Seen and heard again (out of hiding), with a new time to hide.
func _unhide(m: Monster) -> void:
	m.dawn = HIDE_AT + _rng.randf_range(-0.5, 0.5) * HIDE_SPREAD
	m.root.visible = true
	_play(m, "fly")
	if m.flap:
		m.flap.volume_db = FLAP_DB
		m.flap.play(_rng.randf() * _flap.get_length())


## Dev: everyone rises at once (skips the stagger and the rise).
func spawn_now() -> void:
	_tonight = true
	_pending.clear()
	var hidden := 0
	for m in _monsters.duplicate():
		if m.state == St.HIDDEN and m.guards == null:
			hidden += 1
			if _wake(m):
				_idle(m)
				m.height = _px(HOVER_PX)
	for i in maxi(0, _night_count() - hidden):
		var m := _rise()
		if m:
			_idle(m)
			m.height = _px(HOVER_PX)


## A monster out at `at` (map position), hovering - or (`rise`) rising out
## of the ground there to hover, as from a swamp: one come out of the dark
## (RoadHome: the pack round the camp). By day it soon flies off to hide.
func arrive(at: Vector2, rise := false) -> void:
	var m := _new_monster(at)
	if rise:
		_start_rise(m, _px(SINK_PX), _px(HOVER_PX))
		return
	_idle(m)
	m.height = _px(HOVER_PX)


## A monster out at `from` that flies straight for `to`, whatever light is on
## the way, till it is there or thrown back (Land.ward.repelled) - for a story.
## Only by night: else it goes to hide.
func send(from: Vector2, to: Vector2) -> Monster:
	arrive(from)
	var m: Monster = _monsters.back()
	m.bound = to
	return m


## Off to hide now, whatever the hour, and not up again (a story's: its night
## is over).
func leave(m: Monster) -> void:
	if not _monsters.has(m) or m.leaving:
		return
	m.leaving = true
	m.bound = Vector2.INF
	m.raider = false
	if m.state not in [St.HIDDEN, St.HURT, St.DIE, St.LAND]:
		_go_hide(m)


## It is gone at once (a story's, once nobody sees it).
func drop(m: Monster) -> void:
	if _monsters.has(m):
		_remove(m)


## Dev (the console's `npc monster`): one arrives at `at`.
func dev_spawn(at: Vector2) -> void:
	arrive(at)


## Dev: map position of the first monster out (null if none).
func first_position() -> Variant:
	for m in _monsters:
		if m.state != St.HIDDEN:
			return m.pos
	return null


## Monsters out (not hidden in the swamps).
func count() -> int:
	var n := 0
	for m in _monsters:
		if m.state != St.HIDDEN:
			n += 1
	return n


## The nearest monster out (not hidden, rising or bursting) within `r` of
## `p` (map positions), or null.
func first_near(p: Vector2, r: float) -> Monster:
	var best: Monster = null
	var best_d := r
	for m in _monsters:
		if m.state in [St.HIDDEN, St.RISE, St.DIE]:
			continue
		var d := m.pos.distance_to(p)
		if d < best_d:
			best_d = d
			best = m
	return best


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


## Is the monster still about (not bursting / gone / hidden)?
func alive(m: Monster) -> bool:
	return _monsters.has(m) and m.state not in [St.HIDDEN, St.HURT, St.DIE]


## The monster under screen point `p` (window pixels, through `cam`) that
## can be attacked - out, flying, not bursting, in sight - nearest first
## (UnitPicking); null if none.
func pick(p: Vector2, cam: Camera3D) -> Monster:
	var list: Array[Monster] = []
	for m in _monsters:
		if alive(m) and m.state not in [St.RISE, St.LAND] and m.root.visible:
			list.append(m)
	var i := UnitPicking.nearest(p, list.map(func(m: Monster) -> Sprite3D: return m.sprite), cam)
	return list[i] if i >= 0 else null


## Set upon by `key` (one of prey(): the player or a spearman sent at it,
## standing at `at`): it turns on them at once - a dive, braving their
## light (never the fire's), unless it is diving already. (Its cooldown
## doesn't hold it back: light keeps setting that.) So it can be struck: a
## duel, the attacker's blow against its sting.
func provoke(m: Monster, key: Object, at: Vector2) -> void:
	if not alive(m) or m.state not in [St.IDLE, St.FLY, St.SCARED] or _fire_lit(at):
		return
	if mirror:
		if Time.get_ticks_msec() > m.provoked + 400:
			m.provoked = Time.get_ticks_msec()
			asked.emit(&"provoke", [m.id, at, key])
		return
	if m.flash >= 0:
		m.flash = -1
		_flash(m, false)
	_play(m, "fly")
	_attack(m, key, true, at)


## Stabbed with a spear thrust from `from` (map position): the dive (and its
## sting, if not landed yet) is off; drawn white this very frame, it bursts
## from the next on, knocked back.
func spear(m: Monster, from: Vector2) -> void:
	if not alive(m):
		return
	if mirror:
		_slain[m.id] = true
		asked.emit(&"spear", [m.id, from])
	_burst(m, from)


func _burst(m: Monster, from: Vector2) -> void:
	damaged.emit(m.pos)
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
# On several machines
# ---------------------------------------------------------------------------

const ANIMS := ["fly", "attack", "hurt", "death"]
## One in a snapshot: id, state, anim, x, z, height.
const SNAP := 10


## Another player's lord, soldier or villager, as a person about (prey).
class RemotePerson:
	var slot := 0
	var id := 0
	var lord := false
	var soldier := false


static func _is_lord(key: Object) -> bool:
	return key is PlayerRider or (key is RemotePerson and (key as RemotePerson).lord)


static func _is_soldier(key: Object) -> bool:
	return key is Spearmen.Spearman or (key is RemotePerson and (key as RemotePerson).soldier)


## All that are out, for the other machines.
func snapshot() -> PackedByteArray:
	var out := PackedByteArray()
	for m in _monsters:
		if m.state == St.HIDDEN:
			continue
		var i := out.size()
		out.resize(i + SNAP)
		out.encode_u16(i, m.id)
		out.encode_u8(i + 2, m.state)
		out.encode_u8(i + 3, ANIMS.find(m.anim))
		out.encode_s16(i + 4, clampi(roundi(m.pos.x * 100.0), -32767, 32767))
		out.encode_s16(i + 6, clampi(roundi(m.pos.y * 100.0), -32767, 32767))
		out.encode_s16(i + 8, clampi(roundi(m.height * 100.0), -32767, 32767))
	return out


## The other machine's monsters (snapshot): ours follow them.
func apply(data: PackedByteArray) -> void:
	if gen == null:
		return
	var mine := {}
	for m in _monsters:
		mine[m.id] = m
	var there := {}
	for i in range(0, data.size() - SNAP + 1, SNAP):
		var id := data.decode_u16(i)
		var state := data.decode_u8(i + 2)
		there[id] = true
		if _slain.has(id) or state > St.DIE:
			continue
		var at := Vector2(data.decode_s16(i + 4), data.decode_s16(i + 6)) / 100.0
		var m: Monster = mine.get(id)
		if m == null:
			if state == St.DIE:
				continue
			m = _new_monster(at)
			m.id = id
			m.height = data.decode_s16(i + 8) / 100.0
		if m.state == St.DIE:
			continue
		m.goal = at
		m.goal_height = data.decode_s16(i + 8) / 100.0
		if state == St.DIE:
			_slain[id] = true
			_burst(m, m.pos - (at - m.pos))
			continue
		if state == St.HURT and m.state != St.HURT:
			damaged.emit(m.pos)
		m.state = state
		var anim: String = ANIMS[clampi(data.decode_u8(i + 3), 0, 2)]
		if anim != m.anim:
			_play(m, anim)
	for m: Monster in mine.values():
		if not there.has(m.id) and m.state != St.DIE:
			_remove(m)
	for id: int in _slain.keys():
		if not there.has(id):
			_slain.erase(id)


## One frame of the mirrored ones: along to where they are by now.
func _follow(delta: float) -> void:
	_cam = get_viewport().get_camera_3d()
	for m in _monsters.duplicate():
		if m.state == St.DIE:
			_think(m, delta, {})
		else:
			var to: Vector2 = m.pos.lerp(m.goal, 1.0 - exp(-delta * 10.0))
			if m.pos.distance_to(m.goal) > 6.0:
				to = m.goal
			if delta > 0.0:
				m.vel = (to - m.pos) / delta
			m.height = lerpf(m.height, m.goal_height, 1.0 - exp(-delta * 10.0))
			m.striking = m.anim == "attack"
			_place(m, to)
		if _monsters.has(m):
			_animate(m, delta, _cam)
			m.root.visible = not seen.is_valid() or seen.call(m.pos)


## The monster numbered `id` (null: gone).
func by_id(id: int) -> Monster:
	for m in _monsters:
		if m.id == id:
			return m
	return null


## The other machine is gone: they are ours now, and think for themselves.
func take_over() -> void:
	mirror = false
	_slain.clear()
	for m in _monsters:
		m.striking = false
		if m.state not in [St.DIE, St.HURT]:
			_play(m, "fly")
			_idle(m)
	# Those out are tonight's: no second lot rises. Whose nest one guards was
	# not told: the nearest to each are its guards.
	_tonight = _out()
	if nests == null or not guarded:
		return
	for n in nests.list():
		if not n.alive:
			continue
		var near := _monsters.filter(func(m: Monster) -> bool:
			return m.guards == null and alive(m) and m.pos.distance_to(n.pos) < GUARD_LEASH)
		near.sort_custom(func(a: Monster, b: Monster) -> bool:
			return a.pos.distance_squared_to(n.pos) < b.pos.distance_squared_to(n.pos))
		for m: Monster in near.slice(0, GUARDS):
			m.guards = n
			m.nest = n


# ---------------------------------------------------------------------------
# Behaviour
# ---------------------------------------------------------------------------

func _think(m: Monster, delta: float, people: Dictionary) -> void:
	m.timer += delta
	m.cooldown -= delta
	if m.guards:
		_guard_watch(m, delta, people)
	elif m.thrown <= 0.0 and (m.leaving or not _out(m.dawn) or (m.raider and (not _raid_time() or m.meals >= MEALS))) and not _defending(m) and m.state not in [St.HOME, St.LAND, St.HURT, St.DIE] \
			and not (m.raider and m.striking):
		_go_hide(m)
	if m.bound != Vector2.INF and m.state in [St.IDLE, St.FLY]:
		m.state = St.FLY
		m.timer = 0.0
		m.target = m.bound
		m.cooldown = 1.0
		if m.pos.distance_to(m.bound) < 1.0:
			m.bound = Vector2.INF
	elif (m.state in [St.IDLE, St.FLY] or (m.state == St.ATTACK and not m.brave)) \
			and _light(m, m.pos) != Vector2.ZERO:
		_scare(m)
	match m.state:
		St.RISE:
			m.height = lerpf(m.rise_from, m.rise_to, smoothstep(0.0, 1.0, m.timer / RISE_TIME))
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
			_steer(m, m.target, delta, RAID_SPEED if m.raider and m.bound != Vector2.INF else SPEED, 3.0, m.bound == Vector2.INF or m.raider)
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
			if m.flash >= 0 and m.timer > WARD_FLASH:
				m.flash = -1
				_flash(m, false)
			if m.thrown > 0.0:
				m.thrown -= delta
				m.vel *= exp(-delta * 3.0)
			else:
				_steer(m, m.target, delta, FLEE_SPEED, 8.0, false)
			_hover(m, delta)
			if m.anim == "hurt" and m.anim_t * FPS >= _frames["hurt"]:
				_play(m, "fly")
			if m.timer >= FLEE_TIME or (m.pos.distance_to(m.target) < 0.5 and _light(m, m.pos) == Vector2.ZERO):
				_play(m, "fly")
				_idle(m)
		St.HOME:
			_steer(m, m.target, delta, HOME_SPEED)
			_hover(m, delta)
			if m.pos.distance_to(m.target) < 0.3:
				m.state = St.LAND
				m.timer = 0.0
				m.land_from = m.height
			elif m.timer >= HOME_RETRY:
				if m.guards:
					_guard_home(m)
				else:
					_go_hide(m) # (another spot)
		St.LAND:
			_steer(m, m.target, delta, SPEED)
			var k := clampf(m.timer / LAND_TIME, 0.0, 1.0)
			m.height = lerpf(m.land_from, _px(SINK_PX), smoothstep(0.0, 1.0, k))
			if m.flap:
				m.flap.volume_db = FLAP_DB + linear_to_db(maxf(1.0 - k, 0.001))
			if k >= 1.0:
				_hide(m)
				return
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
	var to := m.pos + m.vel * delta
	_place(m, ward.stop(m.pos, to) if _shut else to)
	if not _shut and ward.has(m.pos, WARD.DEEP) and m.state not in [St.RISE, St.HURT, St.DIE]:
		_throw_back(m)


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
	m.target = _unlit(m.pos + _light(m, m.pos).normalized() * 2.0, not _fierce(m))
	_play(m, "hurt")


## In the circle no beast bears: thrown out of it, white for a moment, with a
## cry, and off. Only hurt, not harmed.
func _throw_back(m: Monster) -> void:
	m.burnt = ward.strike(m, &"stinger", m.pos)
	m.bound = Vector2.INF
	m.victim = null
	m.brave = false
	m.striking = false
	m.circling = null
	m.cooldown = maxf(m.cooldown, COOLDOWN.y)
	var out := ward.away(m.pos)
	m.state = St.SCARED
	m.timer = 0.0
	m.thrown = WARD_THROW
	m.vel = out * KNOCKBACK
	m.target = ward.middle + out.rotated(_rng.randf_range(-0.35, 0.35)) * (ward.radius + _rng.randf_range(8.0, 12.0))
	damaged.emit(m.pos)
	_play(m, "hurt")
	m.flash = Engine.get_process_frames()
	_flash(m, true)


## Daybreak: off to a dark swamp nearby to hide in (any dive is off); with no
## swamp left, the sun gets it.
func _go_hide(m: Monster) -> void:
	m.timer = 0.0
	m.victim = null
	m.brave = false
	m.striking = false
	m.circling = null
	var spot := _hide_spot(m.pos)
	if spot == Vector2.INF:
		m.state = St.HURT
		damaged.emit(m.pos)
		_play(m, "hurt")
		return
	m.state = St.HOME
	m.target = spot
	if m.anim != "fly":
		_play(m, "fly")


## A spot in one of the HIDE_CHOICES dark swamp cells nearest `from` (INF:
## none left).
func _hide_spot(from: Vector2) -> Vector2:
	var cells := Array(_swamps())
	if cells.is_empty():
		return Vector2.INF
	cells.sort_custom(func(a: int, b: int) -> bool:
		return gen.cells[a].centroid.distance_squared_to(from) < gen.cells[b].centroid.distance_squared_to(from))
	return _spot_in(cells[_rng.randi() % mini(HIDE_CHOICES, cells.size())])


## Sunk into the swamp: gone from sight (and silent) until dusk (_schedule);
## that swamp's nest is its nest now. (A guard: back inside its hive.)
func _hide(m: Monster) -> void:
	if m.raider:
		_remove(m) # (a raid is made anew each night)
		return
	if m.guards == null:
		m.nest = nests.at_cell(gen.cell_at(m.pos)) if nests else null
	m.state = St.HIDDEN
	m.timer = 0.0
	m.wait = INF
	m.vel = Vector2.ZERO
	m.root.visible = false
	_silence(m)


## Where to fly next: round the nearest person about who isn't crowded yet;
## else lurk by a building, or roam - never into light, nor off the map.
func _next_target(m: Monster, people: Dictionary) -> Vector2:
	if m.guards:
		return _guard_target(m, people)
	m.circling = _person_for(m, people)
	if m.circling != null:
		var person: Vector2 = people[m.circling]
		m.orbit += _rng.randf_range(0.6, 1.5) * m.spin
		return _unlit(person + Vector2.from_angle(m.orbit) * _rng.randf_range(ORBIT.x, ORBIT.y), not _fierce(m))
	if m.raider:
		return _unlit(village.center + Vector2.from_angle(_rng.randf() * TAU) * _rng.randf_range(RAID_ROUND.x, RAID_ROUND.y))
	var places := _places(m.pos)
	if not places.is_empty() and _rng.randf() < LURK:
		var at := places[_rng.randi() % places.size()]
		return _unlit(at + Vector2.from_angle(_rng.randf() * TAU) * _rng.randf_range(LURK_RADIUS.x, LURK_RADIUS.y))
	var p := m.pos + Vector2.from_angle(_rng.randf() * TAU) * _rng.randf_range(ROAM.x, ROAM.y)
	if not gen.cells[gen.cell_at(p)].playable and village:
		p = m.pos.move_toward(_home_near(m.pos), ROAM.y)
	return _unlit(p)


## Whether the lord (`key`) is let be for one of his men within `r` of `from`
## whom `ok` (map position -> bool) lets a monster go for (the user,
## 2026-12-22: "target the other units in range and not the lord").
func _men_first(key: Object, people: Dictionary, from: Vector2, r: float, ok: Callable) -> bool:
	if not _is_lord(key):
		return false
	for o: Object in people:
		if _is_soldier(o) and (people[o] as Vector2).distance_to(from) < r and ok.call(people[o]):
			return true
	return false


## The nearest person within NOTICE not yet circled by PER_PERSON others
## (null if none).
func _person_for(m: Monster, people: Dictionary) -> Object:
	var near := people.keys().filter(func(k: Object) -> bool:
		return (people[k] as Vector2).distance_to(m.pos) < NOTICE and not _warded(people[k]))
	near.sort_custom(func(a: Object, b: Object) -> bool:
		return (people[a] as Vector2).distance_to(m.pos) < (people[b] as Vector2).distance_to(m.pos))
	if near.any(func(k: Object) -> bool: return _is_soldier(k)):
		near = near.filter(func(k: Object) -> bool: return not _is_lord(k))
	for key: Object in near:
		var crowd := 0
		for o in _monsters:
			if o != m and o.circling == key and o.state in [St.IDLE, St.FLY]:
				crowd += 1
		if crowd < PER_PERSON:
			return key
	return null


## The player's slot whose home is nearest to `p` (a game with others), -1:
## ours, or the only one.
func _slot_near(p: Vector2) -> int:
	if village == null or village.starts.is_empty() or not neighbour_places.is_valid():
		return -1
	var best := 0
	for k in village.starts.size():
		if (village.starts[k].center as Vector2).distance_squared_to(p) < (village.starts[best].center as Vector2).distance_squared_to(p):
			best = k
	return -1 if best == gen.settings.player_slot else best


func _home_near(p: Vector2) -> Vector2:
	var k := _slot_near(p)
	return village.center if k < 0 else village.starts[k].center


## The buildings (houses, workplaces, the fire) of the settlement nearest to
## `p`.
func _places(p: Vector2) -> PackedVector2Array:
	var out := PackedVector2Array()
	var k := _slot_near(p)
	if k >= 0:
		return neighbour_places.call(k)
	if village:
		for b in village.buildings:
			if is_instance_valid(b.node):
				out.append(Vector2(b.node.position.x, b.node.position.z))
	return out


## Dive at the nearest person in range who stands in the dark (defenders
## and guards: out of the fire's light; from DEFEND_RANGE; guards: only
## those within GUARD_LEASH of their nest).
func _try_attack(m: Monster, people: Dictionary) -> bool:
	if m.cooldown > 0.0:
		return false
	if m.raider and people.has(_raid_prey):
		var at: Vector2 = people[_raid_prey]
		if at.distance_to(m.pos) < NOTICE and _light(m, at) == Vector2.ZERO:
			if _clock < _person_ready.get(_raid_prey, 0.0):
				return false
			_attack(m, _raid_prey, false, at)
			return true
	var best: Object = null
	var best_d := DEFEND_RANGE if _fierce(m) else ATTACK_RANGE
	for key: Object in people:
		var p: Vector2 = people[key]
		if m.guards and p.distance_to(m.guards.pos) > GUARD_LEASH:
			continue
		if p.distance_to(m.pos) < best_d and _clock >= _person_ready.get(key, 0.0) \
				and _light(m, p) == Vector2.ZERO \
				and not _men_first(key, people, m.pos, DEFEND_RANGE if _fierce(m) else ATTACK_RANGE, func(q: Vector2) -> bool:
					return _light(m, q) == Vector2.ZERO and (m.guards == null or q.distance_to(m.guards.pos) <= GUARD_LEASH)):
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
		if guard.x <= 0.0 or _men_first(key, people, at, DEFEND_RANGE, func(q: Vector2) -> bool: return _guard(q).x > 0.0):
			continue
		var light := Vector2(guard.y, guard.z)
		var close := 0
		var pick: Monster = null
		for m in _monsters:
			if m.guards == null and m.state in [St.IDLE, St.FLY] and m.pos.distance_to(light) < guard.w \
					and not (m.burnt > 0.0 and ward.has(at)):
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
	var wait := DEFEND_PERSON_COOLDOWN if _fierce(m) else PERSON_COOLDOWN
	_person_ready[key] = _clock + _rng.randf_range(wait.x, wait.y)


## The dive: swoop in until alongside the victim, then strike there (the
## stinger tip touching them as the sting lands), following them while it
## strikes; then off again (fleeing if it ends up in light).
func _dive(m: Monster, delta: float, people: Dictionary) -> void:
	if not people.has(m.victim) or _warded(people[m.victim]) or (not m.striking and m.timer > ATTACK_TIMEOUT) \
			or (m.guards and (people[m.victim] as Vector2).distance_to(m.guards.pos) > GUARD_LEASH + GUARD_GIVE_UP):
		_end_dive(m, people) # gone home, out of reach, or (a guard's) got past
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
		if ward.has(people[m.victim]):
			_throw_back(m) # (reaching in is as bad)
			return
		m.meals += 1
		if m.raider and m.victim is Villagers.Worker and not people.has(_raid_prey):
			_raid_prey = m.victim
		stung.emit(m.victim, DEFEND_STING if _fierce(m) else STING)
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
	var feet := gen.surface_at(victim)
	if m.victim is Spearmen.Spearman and (m.victim as Spearmen.Spearman).perch != null:
		feet = (m.victim as Spearmen.Spearman).way_pos.y # (up on a huge rock)
	var body := Vector3(victim.x, feet, victim.y) + up * VICTIM_PX * px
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
	var wait := DEFEND_COOLDOWN if _fierce(m) else COOLDOWN
	m.cooldown = _rng.randf_range(wait.x, wait.y)
	m.victim = null
	m.brave = false
	m.striking = false
	_play(m, "fly")
	if _light(m, m.pos) != Vector2.ZERO:
		_scare(m)
	else:
		_fly(m, people)


# ---------------------------------------------------------------------------
# Nests
# ---------------------------------------------------------------------------

## Angry nests send out their monsters (see the top); calm again, those are
## ordinary monsters again (by day they go and hide).
func _defend_nests(delta: float) -> void:
	if nests == null:
		return
	for n in nests.list():
		if not nests.angry(n):
			if _rousing.has(n):
				_rousing.erase(n)
				for m in _monsters:
					if m.defends == n:
						m.defends = null
			continue
		if not _rousing.has(n):
			_rousing[n] = [0.0, FIRST_WAVE]
		var r: Array = _rousing[n]
		r[0] -= delta
		if r[0] > 0.0:
			continue
		var out := 0
		for m in _monsters:
			if m.defends == n and alive(m):
				out += 1
		if out >= DEFENDERS:
			continue
		if brood.has(n):
			if int(brood[n]) <= 0:
				continue
			brood[n] = int(brood[n]) - 1
		_emerge(n)
		r[1] -= 1
		r[0] = WAVE_GAP if r[1] > 0 else ROUSE_EVERY


## One of the nest's monsters climbs out of it, shrieking - one hiding in
## its swamp if there is one, else a new one - ready to dive soon.
func _emerge(n: Nests.Nest) -> void:
	var m: Monster = null
	for o in _monsters:
		if o.state == St.HIDDEN and o.nest == n and o.guards == null:
			m = o
			break
	if m:
		_place(m, n.pos)
		_unhide(m)
	else:
		m = _new_monster(n.pos)
	m.nest = n
	m.defends = n
	m.cooldown = _rng.randf_range(0.6, 1.5)
	if brood.has(n) and brood_to.has(n):
		m.bound = brood_to[n]
	_climb_out(m, n)


## Climbs out of nest n's hive: from just behind it (seen from the camera),
## hidden by it at first, over its top - shrieking, unless not `shriek`.
func _climb_out(m: Monster, n: Nests.Nest, shriek := true) -> void:
	_place(m, _behind_hive(n))
	var top := nests.top(n).y - _ground(n.pos)
	_start_rise(m, top - _px(FRAME * 0.5 + 2.0), top + _px(RISE_ABOVE))
	if shriek:
		shrieked.emit(n.pos)


## Just behind nest n's hive, seen from the camera (where its monsters
## climb out and guards crawl back in).
func _behind_hive(n: Nests.Nest) -> Vector2:
	if _cam == null:
		return n.pos
	return n.pos - Vector2(_cam.global_basis.z.x, _cam.global_basis.z.z).normalized() * 0.4


## How many of nest n's monsters are out defending it, alive.
func defenders(n: Nests.Nest) -> int:
	var out := 0
	for m in _monsters:
		if m.defends == n and alive(m):
			out += 1
	return out


## Out to defend its nest, and the nest still angry?
func _defending(m: Monster) -> bool:
	return m.defends != null and nests != null and nests.angry(m.defends)


## Fights as fiercely as a defender (one, or a nest's guard): dives from
## farther and more often, stings harder, braves torches.
func _fierce(m: Monster) -> bool:
	return m.guards != null or _defending(m)


# ---------------------------------------------------------------------------
# Nest guards
# ---------------------------------------------------------------------------

## Every standing nest keeps its guards (the first at once, then one lost
## made up every GUARD_REGROW s), and sends out those inside, one per look:
## quietly at dusk, shrieking when someone comes near or it is poked.
func _guard_nests(delta: float) -> void:
	if nests == null or not guarded:
		return
	_guard_look -= delta
	var look := _guard_look <= 0.0
	var people := {}
	if look:
		_guard_look = GUARD_LOOK
		people = prey.call() if prey.is_valid() else {}
	for n in nests.list():
		if not n.alive:
			continue
		var mine := guards_of(n)
		var many: int = swarms.get(n, GUARDS)
		if mine.size() >= many:
			if _regrow.has(n):
				_regrow[n] = GUARD_REGROW
		elif not _regrow.has(n):
			for i in many - mine.size():
				mine.append(_new_guard(n))
			_regrow[n] = GUARD_REGROW
		else:
			_regrow[n] -= delta
			if _regrow[n] <= 0.0:
				_regrow[n] = GUARD_REGROW
				mine.append(_new_guard(n))
		if not look or _held(n):
			continue
		var called := nests.angry(n) or _near_nest(n, people, GUARD_WAKE)
		if not (called or swarms.has(n) or _out()):
			continue
		for m in mine:
			if m.state == St.HIDDEN:
				_unhide(m)
				m.calm = 0.0
				m.cooldown = _rng.randf_range(0.6, 1.5)
				_climb_out(m, n, called)
				break


## Nest n's guards (out or inside, not bursting).
func guards_of(n: Nests.Nest) -> Array[Monster]:
	var out: Array[Monster] = []
	for m in _monsters:
		if m.guards == n and m.state not in [St.HURT, St.DIE]:
			out.append(m)
	return out


## A new guard of nest n, inside its hive.
func _new_guard(n: Nests.Nest) -> Monster:
	var m := _new_monster(n.pos)
	m.nest = n
	m.guards = n
	m.height = _px(SINK_PX)
	_hide(m)
	return m


## Nest n keeps its guards in: guards off, or a story's fight there.
func _held(n: Nests.Nest) -> bool:
	return not guarded or unguarded.has(n) or (brood.has(n) and not swarms.has(n))


## Anyone about within r of nest n?
func _near_nest(n: Nests.Nest, people: Dictionary, r: float) -> bool:
	for key: Object in people:
		if (people[key] as Vector2).distance_to(n.pos) < r:
			return true
	return false


## A guard out: back into the hive once its nest keeps them in, or by day
## with nobody near it for GUARD_CALM s (and the nest calm).
func _guard_watch(m: Monster, delta: float, people: Dictionary) -> void:
	if m.state not in [St.IDLE, St.FLY, St.SCARED]:
		return
	var n := m.guards
	if nests.angry(n) or _near_nest(n, people, GUARD_LEASH):
		m.calm = 0.0
	else:
		m.calm += delta
	if _held(n) or (not _out(m.dawn) and m.calm >= GUARD_CALM and not swarms.has(n)):
		_guard_home(m)


## Off back into its hive (landing behind it, sinking in).
func _guard_home(m: Monster) -> void:
	m.timer = 0.0
	m.victim = null
	m.brave = false
	m.striking = false
	m.circling = null
	m.state = St.HOME
	m.target = _behind_hive(m.guards)
	if m.anim != "fly":
		_play(m, "fly")


## Where a guard flies next: round the nearest person within GUARD_LEASH of
## its nest (not past that), else round the nest.
func _guard_target(m: Monster, people: Dictionary) -> Vector2:
	var n := m.guards
	m.circling = null
	var best := GUARD_LEASH
	for key: Object in people:
		var d := (people[key] as Vector2).distance_to(n.pos)
		if d < best and not _men_first(key, people, n.pos, GUARD_LEASH, func(_q: Vector2) -> bool: return true):
			best = d
			m.circling = key
	var p: Vector2
	if m.circling != null:
		m.orbit += _rng.randf_range(0.6, 1.5) * m.spin
		p = (people[m.circling] as Vector2) + Vector2.from_angle(m.orbit) * _rng.randf_range(ORBIT.x, ORBIT.y)
	else:
		p = n.pos + Vector2.from_angle(_rng.randf() * TAU) * _rng.randf_range(GUARD_ORBIT.x, GUARD_ORBIT.y)
	p = n.pos + (p - n.pos).limit_length(GUARD_LEASH)
	return _unlit(p, false)


## A nest was set down elsewhere (Nests.move): the guards inside go with it.
func nest_moved(n: Nests.Nest) -> void:
	for m in guards_of(n):
		_place(m, n.pos)


## A nest was poked to pieces: its monsters burst - those hiding in its
## swamp at once, those out recoiling first.
func nest_destroyed(n: Nests.Nest) -> void:
	_rousing.erase(n)
	_regrow.erase(n)
	for m in _monsters.duplicate():
		if m.nest != n and m.defends != n:
			continue
		if m.state == St.HIDDEN:
			_remove(m)
		elif alive(m):
			m.victim = null
			m.striking = false
			m.circling = null
			m.state = St.HURT
			m.timer = 0.0
			damaged.emit(m.pos)
			_play(m, "hurt")


# ---------------------------------------------------------------------------
# Light
# ---------------------------------------------------------------------------

## Which way light pushes a monster at p (ZERO in the dark): away from the
## fire inside the heated cells, away from each torch within its bright core
## (harder toward the flame) - unless not `torches`.
func _repel(p: Vector2, torches := true) -> Vector2:
	var out := Vector2.ZERO
	if _warded(p):
		out += ward.away(p)
	elif _fire_lit(p):
		out += (p - village.fire_near(p)).normalized()
	if not torches:
		return out
	for t in _torches:
		var r := t.z * TORCH_CORE
		var d := p.distance_to(Vector2(t.x, t.y))
		if d < r:
			out += (p - Vector2(t.x, t.y)).normalized() * (1.0 + 2.0 * (1.0 - d / r))
	return out


## In the circle, to one burnt from it.
func _warded(p: Vector2) -> bool:
	return _shut and ward.has(p)


## In the fire's light (a heated cell)? In the circle no beast bears that
## does not count: there it is the circle that throws them back. Outside it
## the light counts, right up to its edge (the user, 2026-12-21: a forward
## fire just outside it keeps them off as anywhere).
func _fire_lit(p: Vector2) -> bool:
	if ward.has(p):
		return _warded(p)
	return village != null and village.hearth_cell >= 0 \
			and gen.cells[gen.cell_at(p)].heat != FireHeat.Level.COLD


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


## The light that pushes monster `m` at p: _repel - a nest's defender or
## guard only minds the fire's.
func _light(m: Monster, p: Vector2) -> Vector2:
	return _repel(p, not _fierce(m))


## p, or the nearest dark spot pushed out of the light from there (with
## `torches`, theirs too).
func _unlit(p: Vector2, torches := true) -> Vector2:
	for i in 40:
		var away := _repel(p, torches)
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
		var away := _light(m, m.pos + want.normalized() * LOOKAHEAD)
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
	var up := m.height / _px(HOVER_PX) # (below 0: sunk in)
	# The bob dies down near the ground (rising, landing).
	var bob := sin(Time.get_ticks_msec() * 0.0028 + m.phase) * _px(BOB_PX) * clampf(up, 0.0, 1.0) \
			if m.state not in [St.ATTACK, St.DIE] else 0.0
	m.sprite.position.y = m.height + bob
	# The shadow shrinks as it flies higher, and as it sinks in.
	var shadow := lerpf(1.0, 0.7, clampf(up, 0.0, 1.0)) if up >= 0.0 \
			else clampf(1.0 - m.height / _px(SINK_PX), 0.01, 1.0)
	m.shadow.scale = Vector3.ONE * shadow


## Drawn as a white silhouette of its current frame (a spear hit), or back
## to normal.
func _flash(m: Monster, on: bool) -> void:
	m.sprite.shaded = not on
	m.sprite.material_override = null if on else m.lit # (unshaded: the sprite's own material)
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


## The strip with everything but the eyes (bright yellow) cleared (also the
## nests', Nests).
static func eye_layer(tex: Texture2D) -> Texture2D:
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
