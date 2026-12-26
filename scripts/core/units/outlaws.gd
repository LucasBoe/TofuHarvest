class_name Outlaws
extends Node3D
## Outlaws: men, not monsters - soldiers of the lost war's other side and the
## deserters they took in (Chapter I's last fight). A story spawns a band of
## them (spawn_band: a leader and his men, each with a spot to guard and one
## to sleep at) and they keep to it:
##
##   By day they stand at their guard spots, awake. Armed men (the spearmen,
##   the lord) within SIGHT_DAY - or a villager within SIGHT_UNARMED - and the
##   one who sees them shouts: the band is roused (alarm) and every man of it
##   who is up goes for the nearest enemy.
##   By night (sleep_at .. wake_at) most of them sleep at their sleep spots
##   (by the fires the camp keeps); SENTRY_SHARE of them stay up at their
##   guard spots and see less far in the dark - a torch from SIGHT_TORCH,
##   anyone else from SIGHT_DARK. Sleepers are slow to wake: roused by the
##   alarm, each gets up only after WAKE_SLOW seconds (his own), and lies
##   defenceless until then. Struck in his sleep he is up sooner (WAKE_HIT)
##   and the band is roused. An armed man right beside a sleeper (NOTICE_ASLEEP)
##   wakes him slowly too.
##
## Fighting, each runs at an enemy (the nearest within ENGAGE, never farther
## than LEASH from his own guard spot - spread out: a man others already go
## for counts as farther) and strikes in melee with his axe or spear (the
## villagers' work rows of that tool: Villagers.work_frame_at) - DAMAGE a
## blow that lands within REACH. They strike the spearmen, the lord (he takes
## LORD_TAKES of it: mounted, mailed) and villagers.
##
## Hurt (hurt(): a spearman's thrust, the lord's blow) they lose health (an
## enemy-coloured bar while hurt); none runs off, however hurt: at none left
## he falls (fell) and lies there. The leader is never killed: beaten down
## he lies on the ground, taken alive (leader_down) - and the band breaks
## (broken): every man left yields (yielded: down on his knees where he
## stands, his weapon down; sleepers get up first) and is out of the fight.
## Once no armed enemy is within YIELD_LEAVE of him, he slips away (gone).
## (Running off - _flee, FLEE - is left for a story's own use.)
##
## The lord's own attack on them (lord_attack: a right click on one with him
## selected - MapControls) rides him at the man and strikes from the saddle
## (PlayerRider.strike), LORD_BLOW a blow; struck while he stands idle, he
## turns on whoever struck him. Spearmen go for them on their own
## (Spearmen: an outlaw fighting within FOE_REACT) or sent (Spearmen.attack).
##
## Soldiers of a rival faction (spawn_troop) fight here too: spearmen and
## archers armed, drawn and as strong as our own (Spearmen.rival_sheet), no
## leader among them - they fight to the last man and never sleep.
##
## Look: Folk's sheet (Villagers.folk_sheet) in their dark cloth (LOOKS, as
## RoadHome.OUTLAWS - the leader's LEADER_LOOK), plus a row lying down (the
## standing frame on its back, head to the right): asleep (with the
## sleepers' "z") and down.

## One of them fell (not the leader: he is taken - leader_down).
signal fell(outlaw: Outlaw, pos: Vector2)
## One of them ran off (badly hurt, or the band broke).
signal fled(outlaw: Outlaw, pos: Vector2)
## The band's leader is beaten down: he lies there, taken alive.
signal leader_down(band: Band, pos: Vector2)
## The band broke (its leader down): every man left yields.
signal broken(band: Band)
## One of them yielded (his band broke): on his knees, out of the fight.
signal yielded(outlaw: Outlaw, pos: Vector2)
## The band was roused (someone saw the enemy, or a sleeper was struck).
signal alarmed(band: Band)
## A hit that took health (the hit sound).
signal damaged(pos: Vector2)
## The selected one changed (NpcDetails): its index, -1 none.
signal selected_changed(index: int)
## One of another player's people (Outlaw.far) was struck here: what comes of
## it is that player's machine's to say (Neighbours).
signal far_hurt(o: Outlaw, amount: float, from: Vector2, by: Object)

## Their cloth [tunic, hair]: RoadHome.OUTLAWS' dark colours; the leader in
## darker cloth, his hair grey.
const LOOKS := [[Color("3b3a30"), Color("221e1a")], [Color("4a3a2c"), Color("1e1a16")],
	[Color("34362e"), Color("3a2a1e")]]
const LEADER_LOOK := [Color("2a241e"), Color("8a847a")]
const LEADER_NAME := "Their captain"
const NAMES := ["Outlaw", "Cutthroat", "Deserter", "Raider", "Brigand", "Footman"]
## Their weapons, by turns (a Villagers.WORK_KINDS row: its strike); the
## leader's.
const WEAPONS := ["axe", "spear"]
const LEADER_WEAPON := "axe"
const SOLDIER_NAME := "Rival spearman"
const ARCHER_NAME := "Rival archer"
const SHIELD_NAME := "Rival shield-bearer"
const AXE_NAME := "Rival axeman"

## Health: a man's, the leader's (a spearman has 20, the lord 40).
const HEALTH := 30.0
const LEADER_HEALTH := 120.0
## A blow that lands (a spearman's thrust takes Spearmen.FOE_DAMAGE); the
## leader's; the share of it the lord takes (mounted, in mail).
const DAMAGE := 5.0
const LEADER_DAMAGE := 7.0
const LORD_TAKES := 0.6
## Seconds after a blow before the next (plus up to COOLDOWN_JITTER of his
## own, so a crowd doesn't strike in step).
const COOLDOWN := 0.25
const COOLDOWN_JITTER := 0.3
## A blow starts this close (map units) and lands within REACH.
const START := 1.3
const REACH := 1.6
## Walking (to his spot, his bed), running at an enemy, running off.
const SPEED := 2.2
const RUN := 3.7
const FLEE_SPEED := 4.3
## Seeing the enemy: armed men by day; a villager (unarmed) any time; by
## night a torch, anyone else in the dark.
const SIGHT_DAY := 10.0
const SIGHT_UNARMED := 5.0
const SIGHT_TORCH := 7.0
const SIGHT_DARK := 3.5
## Fighting: an enemy within ENGAGE of him (and within LEASH of his own
## guard spot) is his to go for; looked for again every RETARGET s. A man
## other outlaws already go for counts SPREAD farther per one of them.
const ENGAGE := 14.0
const LEASH := 18.0
## Hit by an arrow he goes for the archer, this far off at most - past the
## LEASH too.
const SHOOTER := 22.0
const RETARGET := 0.4
const SPREAD := 1.4
## The roused band calms down after CALM s with no enemy within ENGAGE of
## any man up (night: back to sleep).
const CALM := 8.0
## Asleep: an armed man this near wakes him (slowly); roused he gets up after
## WAKE_SLOW s (his own, between the two), struck after WAKE_HIT s; getting
## up takes RISE_TIME (defenceless). At dawn they get up within DAWN_WAKE s.
const NOTICE_ASLEEP := 2.2
const WAKE_SLOW := Vector2(2.5, 7.0)
const WAKE_HIT := Vector2(0.8, 1.6)
const RISE_TIME := 0.7
const DAWN_WAKE := 4.0
## By night this share of a band stays up (sentries; at least one).
const SENTRY_SHARE := 0.25
## Badly hurt: a man runs off below his own share of his health, between
## these; running FLEE_DIST away, gone after FLEE_TIME s or at the walk's end.
const FLEE_AT := Vector2(0.15, 0.35)
const FLEE_DIST := 22.0
const FLEE_TIME := 6.0
## Yielded: gone once no armed enemy (the lord, a spearman) is this near
## (map units) - the lord's men moved on.
const YIELD_LEAVE := 40.0
## Too close to another of them: pushed apart (map units; per second).
const ROOM := 0.5
## The same in a fight, as the screen shows it (FightMotion.apart).
const FIGHT_ROOM := 1.3
const PUSH := 1.2
const FIGHT_PUSH := 3.2
## After the man he went at fell or ran: the next of the band within FOLLOW_ON
## of the lord (lord_attack) - see also Spearmen.attack.
const FOLLOW_ON := 7.0
## Walking: plan again once the goal moved this far; give up after STUCK s
## without getting anywhere.
const REPLAN := 0.9
const STUCK := 1.0
## Walk frames per second (times speed / SPEED).
const WALK_FPS := 8.0
## The lord's attack (lord_attack): his speed while he charges (times his
## own), his reach, a blow's damage and the seconds between blows.
const LORD_GALLOP := 1.5
const LORD_REACH := 1.6
const LORD_BLOW := 5.0
const LORD_COOLDOWN := 0.35
## The time of day they go to sleep and get up (0..1, 0.5 noon).
const SLEEP_AT := 0.80
const WAKE_AT := 0.26

## A rival soldier (spawn_troop) of a roused troop with no enemy in reach goes
## at the nearest building within RAZE of him with his own weapon (_raze), a
## palisade in his way first - weakly; their ram is the fast way (the user,
## 2026-12-23: "Any soldier can strike buildings, weakly; rams stay the fast
## way"). No nearer to it for RAZE_LOST s and he lets it be.
const RAZE := 45.0
const RAZE_LOST := 4.0

## GUARD: at (or on the way to) his guard spot. SLEEP: lying at his sleep
## spot. RISE: getting up. FIGHT: going for an enemy. STRIKE: a blow under
## way. FLEE: running off. DOWN: on the ground (fallen; the leader taken).
## GONE: ran off, out of sight. YIELD: on his knees, his band broken.
enum St { GUARD, SLEEP, RISE, FIGHT, STRIKE, FLEE, DOWN, GONE, YIELD }


class Band:
	var men: Array[Outlaw] = []
	var leader: Outlaw
	## Roused: every man up goes for the enemy (calm_t: seconds with none in
	## reach).
	var alarm := false
	var calm_t := 0.0
	var broken := false
	## The middle of its guard spots (where it runs off from).
	var center := Vector2.ZERO


class Outlaw:
	var name := ""
	var band: Band
	var leader := false
	var sentry := false
	## His weapon (a Villagers.WORK_KINDS row).
	var kind := "axe"
	## A rival faction's soldier (spawn_troop), one with a bow; his thrust's
	## sheet row.
	var soldier := false
	var archer := false
	## A soldier's arm (Villagers.KITS, as Spearman.arm); "": an outlaw.
	var arm := ""
	var shield: bool:
		get: return arm == "shield" and not bare
	## His shield is up for so many seconds more (Spearmen.Spearman.raise_t).
	var raise_t := 0.0
	var raised: bool:
		get: return raise_t > 0.0
	## His shield smashed (Spearman.bare, dents).
	var bare := false
	var dents := 0
	var aim := 1
	var motion: FightMotion
	var sprite: Sprite3D
	var bar: Sprite3D
	var zz: Sprite3D
	## A soldier's torch by night (null: he has none).
	var flame: CPUParticles3D
	var light: OmniLight3D
	var bar_lift := 12.0
	var pos := Vector2.ZERO
	## The battering ram he helps carry (Rams: it moves him).
	var haul: Rams.Ram
	## His guard spot, where he sleeps, which way he looks on guard.
	var home := Vector2.ZERO
	var bed := Vector2.ZERO
	var look := Vector2.ZERO
	var health := HEALTH
	var max_health := HEALTH
	var damage := DAMAGE
	var flee_at := 0.0
	var state: int = St.GUARD
	## Whom he goes for (a Spearmen.Spearman, the PlayerRider, a
	## Villagers.Worker; a rival soldier: a Spearmen.Work, a building), and who
	## struck him last. Buildings he found no way to.
	var target: Object
	var hit_by: Object
	var let_be: Array[PlacedBuilding] = []
	var retarget := 0.0
	var path := PackedVector2Array()
	var path_i := 0
	var goal := Vector2.INF
	var stuck_t := 0.0
	## Held up running in, as our men (Spearmen.HELD_UP).
	var held_t := 0.0
	var held_wait := 0.0
	var step_from := Vector2.ZERO
	var pressed := false
	var moving := false
	var cooldown := 0.0
	## The blow under way: seconds in, landed yet.
	var act_t := 0.0
	var hit := false
	## Asleep: seconds until he gets up (-1: sound asleep); getting up.
	var wake_t := -1.0
	var rise_t := 0.0
	var anim := 0.0
	var flee_left := 0.0
	## The leader, beaten down and taken alive.
	var taken := false
	## Dead on the ground, decaying (FightFx.decay); nothing left of him.
	var laid := false
	var rotted := false
	## Another player's man, woman or lord (a game with others): their machine
	## moves them, here they only stand to be struck. `civil`: a villager,
	## struck only when told to.
	var far := false
	var civil := false
	## (Theirs.) Where he, or one of theirs beside him, last struck one of ours
	## or what is ours: our men near go for him unasked till he is let be
	## (Neighbours). INF: he does nothing to us.
	var struck_at := Vector2.INF
	var slot := -1
	var id := 0


var map: Land
var player: PlayerRider
var spearmen: Spearmen
var villagers: Villagers
var paths: WalkPaths
## The time of day (0..1; -1: unknown - then `night` decides bedtime) and the
## night's amount (0..1, the firelight's: Land.heat().night).
var time_of_day := -1.0
var night := 0.0
## Out of sight under the fog of war (FogOfWar.seen: a map point -> bool);
## unset: always shown.
var seen: Callable
## The lord is busy with an order of his own (LordStrike under way): he
## doesn't turn on whoever strikes him.
var lord_busy: Callable
## Bedtime: (sleep_at, wake_at) of the day (story: another night).
var sleep_at := SLEEP_AT
var wake_at := WAKE_AT

var _bands: Array[Band] = []
var _all: Array[Outlaw] = []
## The sheets per look (folk_sheet plus the row lying): [texture, rows, the
## lying row, frame width, frame height, the bar's lift].
var _sheets := {}
var _rng := RandomNumberGenerator.new()
var _sel: Outlaw
var _marker: Sprite3D
## The lord's attack: whom, his walk orders as of our last own one, where he
## rides, the blow's cooldown, his speed before.
var lord_target: Outlaw
## Sent at him; else he strikes back - at another player's man only as long as
## that one is at us.
var _lord_asked := false
var _lord_orders := 0
var _lord_goal := Vector2.INF
var _lord_cd := 0.0
var _lord_speed := 0.0


func setup(p_map: Land, p_player: PlayerRider) -> void:
	map = p_map
	player = p_player
	spearmen = map.spearmen()
	villagers = map.villagers()
	paths = map.player_paths
	spearmen.damage = map.damage
	spearmen.walls = map.village().palisades
	_rng.seed = map.generator.settings.world_seed + 4021
	if not player.struck.is_connected(_on_lord_struck):
		player.struck.connect(_on_lord_struck)


## Every band gone (a new map).
func clear() -> void:
	lord_stop()
	select(-1)
	for o in _all:
		for n: Node in [o.sprite, o.bar, o.flame, o.light]:
			if is_instance_valid(n):
				n.queue_free()
	_all.clear()
	_bands.clear()


# ---------------------------------------------------------------------------
# The story's side
# ---------------------------------------------------------------------------

## A band of `n` men (the leader among them) - the leader on guard at
## `leader_at`, his men at `guard` (map points; fewer than the men: the rest
## spread round them, none: round him). Sleep spots: `sleep` (the same; the
## leader takes the one nearest his guard spot; none: each where he guards).
## Awake or asleep as the hour is; SENTRY_SHARE of the men stay up at night.
func spawn_band(n: int, leader_at: Vector2, guard: Array = [], sleep: Array = []) -> Band:
	var b := Band.new()
	n = maxi(n, 1)
	var homes: Array = [leader_at] + _spots(guard, leader_at, n - 1, 2.2)
	var beds: Array = homes.duplicate()
	if not sleep.is_empty():
		var pool := _spots(sleep, leader_at, n, 1.4)
		var k := 0
		for j in pool.size():
			if (pool[j] as Vector2).distance_to(leader_at) < (pool[k] as Vector2).distance_to(leader_at):
				k = j
		beds = [pool[k]]
		pool.remove_at(k)
		beds.append_array(pool)
	var c := Vector2.ZERO
	for h: Vector2 in homes:
		c += h
	b.center = c / homes.size()
	var sentries := maxi(1, roundi((n - 1) * SENTRY_SHARE)) if n > 1 else 0
	for i in n:
		var o := Outlaw.new()
		o.band = b
		o.leader = i == 0
		o.sentry = not o.leader and i <= sentries
		o.name = LEADER_NAME if o.leader else NAMES[(i - 1) % NAMES.size()]
		o.kind = LEADER_WEAPON if o.leader else WEAPONS[(i - 1) % WEAPONS.size()]
		o.max_health = LEADER_HEALTH if o.leader else HEALTH
		o.health = o.max_health
		o.damage = LEADER_DAMAGE if o.leader else DAMAGE
		o.flee_at = 0.0 if o.leader else o.max_health * _rng.randf_range(FLEE_AT.x, FLEE_AT.y)
		o.home = paths.walkable_position(homes[i])
		o.bed = paths.walkable_position(beds[i])
		o.look = (o.home - b.center).normalized() if o.home.distance_to(b.center) > 0.3 else Vector2.from_angle(i * 2.4)
		var look: Array = LEADER_LOOK if o.leader else LOOKS[(i - 1) % LOOKS.size()]
		var sh: Array = _sheet(look[0], look[1])
		o.sprite = _make_sprite(sh)
		o.bar_lift = sh[5]
		o.motion = FightMotion.new(o.sprite)
		add_child(o.sprite)
		o.bar = Villagers.health_bar()
		add_child(o.bar)
		o.zz = Villagers.sleep_mark()
		o.sprite.add_child(o.zz)
		var asleep := _bedtime() and not o.sentry
		o.pos = o.bed if asleep else o.home
		o.state = St.SLEEP if asleep else St.GUARD
		_place(o)
		b.men.append(o)
		_all.append(o)
	b.leader = b.men[0]
	_bands.append(b)
	return b


## A rival faction's troop round `at`, facing map direction `ahead`: `spears`
## men in a line, `bows` archers in a line behind them.
func spawn_troop(spears: int, bows: int, at: Vector2, ahead: Vector2) -> Band:
	var b := Band.new()
	b.center = at
	var front := ahead.normalized()
	for i in spears + bows:
		reinforce(b, "bow" if i >= spears else "spear", line_spot(at, front, i, spears, bows), front)
	_bands.append(b)
	return b


## One more soldier with `arm` (Villagers.KITS) for troop `b` at `at`, facing `front`.
func reinforce(b: Band, arm: String, at: Vector2, front: Vector2) -> Outlaw:
	var o := Outlaw.new()
	o.band = b
	o.soldier = true
	o.sentry = true
	o.archer = arm == "bow"
	o.arm = arm
	o.name = {"bow": ARCHER_NAME, "shield": SHIELD_NAME, "axe": AXE_NAME}.get(arm, SOLDIER_NAME)
	o.kind = "spear" if o.shield else arm
	o.max_health = float(Spearmen.HEALTH.get(arm, Spearmen.MAX_HEALTH))
	o.health = o.max_health
	o.damage = Spearmen.ARROW_DAMAGE if o.archer else Spearmen.FOE_DAMAGE
	o.home = paths.walkable_position(at)
	o.bed = o.home
	o.look = front
	var sh := spearmen.rival_sheet(arm)
	o.sprite = _make_sprite(sh)
	o.sprite.offset.y = -float(sh[6])
	o.sprite.modulate = Villagers.SPEC_LIGHT
	o.motion = FightMotion.new(o.sprite)
	o.bar_lift = sh[5]
	add_child(o.sprite)
	o.bar = Villagers.health_bar()
	add_child(o.bar)
	o.flame = Villagers.torch_flame()
	add_child(o.flame)
	o.light = Villagers.torch_light()
	add_child(o.light)
	o.zz = Villagers.sleep_mark()
	o.sprite.add_child(o.zz)
	o.pos = o.home
	_place(o)
	b.men.append(o)
	_all.append(o)
	return o


## Man i's place in a troop drawn up round `at`, facing `front`: the spears
## in a line, the bows in one behind.
static func line_spot(at: Vector2, front: Vector2, i: int, spears: int, bows: int) -> Vector2:
	var bow := i >= spears
	var n := bows if bow else spears
	var k := i - spears if bow else i
	return at + front.orthogonal() * (k - (n - 1) * 0.5) * 1.6 - front * (2.6 if bow else 0.0)


## `n` spots: those given, then more spread round them (none given: round
## `at`).
func _spots(given: Array, at: Vector2, n: int, spread: float) -> Array:
	var out: Array = given.slice(0, n)
	var k := 0
	while out.size() < n:
		var base: Vector2 = given[k % given.size()] if not given.is_empty() else at
		out.append(base + Vector2.from_angle(k * 2.39996 + 0.7) * spread * (1.0 + floorf(k / 6.0)))
		k += 1
	return out


func bands() -> Array[Band]:
	return _bands


## Whether the band (null: every band) sleeps: most of its men left asleep.
func asleep(band: Band = null) -> bool:
	var up := 0
	var down := 0
	for o in _all:
		if band != null and o.band != band or o.state in [St.DOWN, St.GONE, St.FLEE, St.YIELD]:
			continue
		if o.state == St.SLEEP:
			down += 1
		else:
			up += 1
	return down > 0 and down >= up


## Men of the band (null: all) asleep now.
func sleeping(band: Band = null) -> int:
	return _all.filter(func(o: Outlaw) -> bool:
		return (band == null or o.band == band) and o.state == St.SLEEP).size()


## Men of the band (null: all) still in it: not fallen, not run off, not
## yielded (the leader taken counts as out).
func standing(band: Band = null) -> int:
	return _all.filter(func(o: Outlaw) -> bool:
		return (band == null or o.band == band) and o.state not in [St.DOWN, St.GONE, St.FLEE, St.YIELD]).size()


## Men of the band (null: all) fallen (dead), run off.
func fallen(band: Band = null) -> int:
	return _all.filter(func(o: Outlaw) -> bool:
		return (band == null or o.band == band) and o.state == St.DOWN and not o.taken).size()


func run_off(band: Band = null) -> int:
	return _all.filter(func(o: Outlaw) -> bool:
		return (band == null or o.band == band) and o.state in [St.FLEE, St.GONE]).size()


## Whether the band is roused (fighting, or up and looking).
func roused(band: Band) -> bool:
	return band != null and band.alarm


## Sends the band to sleep now (the story's night): every man not a sentry
## lies down at his sleep spot.
func sleep_now(band: Band) -> void:
	band.alarm = false
	for o in band.men:
		if o.state in [St.GUARD, St.RISE] and not o.sentry:
			o.pos = o.bed
			o.state = St.SLEEP
			o.wake_t = -1.0
			o.path = PackedVector2Array()
			_place(o)


## Gets the band up now (the story's morning), unroused.
func wake_now(band: Band) -> void:
	for o in band.men:
		if o.state in [St.SLEEP, St.RISE]:
			o.state = St.GUARD
			o.goal = Vector2.INF


## The leader of `band` taken alive, lying where he was beaten (null: not
## yet).
func taken(band: Band) -> Outlaw:
	return band.leader if band and band.leader and band.leader.taken else null


## Takes `o` off the map (the story leads the leader away: its own figure
## takes over).
func remove(o: Outlaw) -> void:
	if o == null or not _all.has(o):
		return
	if lord_target == o:
		lord_stop()
	if _sel == o:
		select(-1)
	o.state = St.GONE
	o.sprite.visible = false
	o.bar.visible = false
	if o.flame:
		o.flame.visible = false
		o.light.visible = false


## Out here for the monsters (Monsters.prey) - the men up and about. (Not
## wired by default: the beasts are theirs to set on others.)
func people() -> Dictionary:
	var out := {}
	for o in _all:
		if o.state in [St.GUARD, St.FIGHT, St.STRIKE] and not o.far:
			out[o] = o.pos
	return out


# ---------------------------------------------------------------------------
# For the spearmen, the lord and the clicks
# ---------------------------------------------------------------------------

## Whether `o` can be gone for: one of them, not down, not running off, not
## yielded.
func targetable(o: Object) -> bool:
	return o is Outlaw and _all.has(o) and (o as Outlaw).state not in [St.DOWN, St.GONE, St.FLEE, St.YIELD]


## Whether `o` is fighting (going for someone, striking).
func fighting(o: Object) -> bool:
	return targetable(o) and (o as Outlaw).state in [St.FIGHT, St.STRIKE]


## Those on their feet (Spearmen.crowd).
func about() -> Array[Outlaw]:
	return _all.filter(func(o: Outlaw) -> bool: return o.state not in [St.DOWN, St.GONE, St.SLEEP] and not o.rotted)


## Those fighting (going for someone, striking).
func fighters() -> Array[Outlaw]:
	return _all.filter(func(o: Outlaw) -> bool: return o.state in [St.FIGHT, St.STRIKE])


## The nearest outlaw fighting within `r` of `p`, else null (Spearmen: go
## for him).
func fighter_near(p: Vector2, r: float) -> Outlaw:
	var best: Outlaw = null
	var best_d := r
	for o in _all:
		if o.state in [St.FIGHT, St.STRIKE]:
			var d := o.pos.distance_to(p)
			if d < best_d:
				best = o
				best_d = d
	return best


## The nearest of `o`'s band (else of any band) to go for within `r` of
## `p` - asleep or not (the fight goes on: Spearmen.attack, lord_attack).
## (`extra`: -> how much farther one counts.)
func next_near(o: Object, p: Vector2, r: float, extra := Callable()) -> Outlaw:
	var band: Band = (o as Outlaw).band if o is Outlaw else null
	var best: Outlaw = null
	var best_d := INF
	for x in _all:
		if not targetable(x) or (band != null and x.band != band) or x.civil:
			continue
		var d := x.pos.distance_to(p)
		if d > r:
			continue
		if extra.is_valid():
			d += float(extra.call(x))
		if d < best_d:
			best = x
			best_d = d
	return best


## Where he stands, and his body's middle (world: aiming at him).
func ground_position(o: Outlaw) -> Vector2:
	return o.pos


func body_position(o: Outlaw) -> Vector3:
	var lying := o.state in [St.SLEEP, St.DOWN]
	return o.sprite.position + Vector3(0, (2.0 if lying else 6.0) * CameraController.SPRITE_PIXEL, 0)


## `amount` damage to outlaw `o` (anyone else is ignored), struck from map
## point `from` by `by` (a spearman, the lord): woken and roused if asleep;
## badly hurt he runs off, at none left he falls - the leader is taken.
func hurt(o: Object, amount: float, from := Vector2.INF, by: Object = null) -> void:
	if amount <= 0.0 or not targetable(o):
		return
	var x := o as Outlaw
	if x.far:
		if from.is_finite():
			if x.shield and Spearmen.arm_of(by) == "bow":
				spearmen.fx.splinters(x.sprite.position, x.pos - from)
			else:
				spearmen.fx.blood(x.sprite.position, x.pos - from)
		far_hurt.emit(x, amount, from, by)
		return
	x.hit_by = by
	x.raise_t = Spearmen.CALM_AFTER
	var caught := false
	if x.shield and by is Spearmen.Spearman and (by as Spearmen.Spearman).archer:
		caught = from.is_finite() and x.state != St.SLEEP
	var smashed := x.shield and Spearmen.arm_of(by) == "axe"
	x.health -= amount * Spearmen.factor(by, x)
	damaged.emit(x.pos)
	if from.is_finite() and x.state != St.SLEEP and not caught:
		# Knocked back a little (never off walkable ground).
		var to := x.pos + (x.pos - from).normalized() * 0.12
		if paths.walkable_position(to) == to:
			x.pos = to
	if from.is_finite():
		var dir := x.pos - from
		if caught:
			spearmen._stops(x.motion, x.sprite.position, dir)
		else:
			x.motion.hit(dir, get_viewport().get_camera_3d())
			spearmen.fx.blood(x.sprite.position, dir)
		spearmen._impact(by, x.sprite, x.health <= 0.0)
		if x.health <= 0.0 and x.state != St.SLEEP:
			x.motion.topple(dir, get_viewport().get_camera_3d())
	if smashed and x.health > 0.0:
		x.dents += 1
		if x.dents >= Spearmen.SMASH:
			x.bare = true
			x.sprite.texture = spearmen.rival_sheet("sword")[0]
			spearmen.shatter(x.sprite.position, x.pos - from if from.is_finite() else Vector2.ZERO)
	_rouse(x.band)
	if x.state == St.SLEEP:
		var t := _rng.randf_range(WAKE_HIT.x, WAKE_HIT.y)
		x.wake_t = t if x.wake_t < 0.0 else minf(x.wake_t, t)
	if x.health <= 0.0:
		x.health = 0.0
		if x.leader:
			_take(x)
		else:
			_fall(x)


## The outlaw under screen point `p` (one that can be gone for), or null.
func pick(p: Vector2, cam: Camera3D) -> Outlaw:
	var list: Array[Outlaw] = []
	for o in _all:
		if targetable(o) and o.sprite.visible:
			list.append(o)
	var i := UnitPicking.nearest(p, list.map(func(o: Outlaw) -> Sprite3D: return o.sprite), cam)
	return list[i] if i >= 0 else null


## How many there are (every band; the fallen and gone too: an index stays
## its man's).
func count() -> int:
	return _all.size()


func index_of(o: Outlaw) -> int:
	return _all.find(o)


func outlaw(index: int) -> Outlaw:
	return _all[index] if index >= 0 and index < _all.size() else null


# ---------------------------------------------------------------------------
# The lord's attack
# ---------------------------------------------------------------------------

## Sends the lord at outlaw `o`: he gallops at him and strikes (PlayerRider
## .strike); once `o` is down or gone, at the next of the band near him.
## Any other order (a ride, LordStrike) ends it. (Not `asked`: he strikes back.)
func lord_attack(o: Outlaw, asked := true) -> void:
	if player == null or not targetable(o):
		return
	if lord_target == null:
		_lord_speed = player.speed
	lord_target = o
	_lord_asked = asked
	_lord_goal = Vector2.INF
	_lord_orders = player.walk_orders
	player.speed = _lord_speed * LORD_GALLOP
	_lord_step()


func lord_stop() -> void:
	if lord_target != null and player:
		player.speed = _lord_speed
	lord_target = null


func _lord_tick(delta: float) -> void:
	_lord_cd -= delta
	if lord_target == null:
		return
	if player.walk_orders != _lord_orders:
		lord_stop() # (sent elsewhere)
		return
	var asked := _lord_asked or not lord_target.far
	if not (targetable(lord_target) if asked else fighting(lord_target)):
		var next := next_near(lord_target, player.map_position(), FOLLOW_ON) if asked \
			else fighter_near(player.map_position(), FOLLOW_ON)
		if next == null:
			lord_stop()
			return
		lord_target = next
		_lord_goal = Vector2.INF
	_lord_step()


func _lord_step() -> void:
	if player.is_striking():
		return
	var at := lord_target.pos
	var here := player.map_position()
	if here.distance_to(at) <= LORD_REACH:
		if _lord_cd <= 0.0:
			player.face_toward(at)
			player.strike()
			_lord_orders = player.walk_orders
		return
	if at.distance_to(_lord_goal) > REPLAN or (not player.is_moving() and here.distance_to(at) > LORD_REACH):
		_lord_goal = at
		player.walk_to(at)
		_lord_orders = player.walk_orders


## His blow lands: the man he went at, if still in reach.
func _on_lord_struck() -> void:
	if lord_target == null:
		return
	_lord_cd = LORD_COOLDOWN
	if targetable(lord_target) and player.map_position().distance_to(lord_target.pos) <= LORD_REACH * 1.25:
		hurt(lord_target, LORD_BLOW, player.map_position(), player)


# ---------------------------------------------------------------------------
# Behaviour
# ---------------------------------------------------------------------------

func _process(delta: float) -> void:
	if map == null or _all.is_empty():
		return
	var cam := get_viewport().get_camera_3d()
	var foes := _foes()
	for b in _bands:
		_band_tick(b, delta, foes)
	for o in _all:
		if o.state == St.GONE or o.rotted or o.far:
			continue
		if o.haul == null:
			o.step_from = o.pos
			_think(o, delta, foes)
			_separate(o, delta)
		_place(o)
		_animate(o, delta, cam)
		if o.flame:
			_update_torch(o, cam)
		_update_bar(o, cam)
	_lord_tick(delta)
	_update_marker(cam)


## Their enemies about: [who, map position, armed, a torch].
func _foes() -> Array:
	var out := []
	var lit := night > Villagers.TORCH_ON
	if spearmen:
		var men := spearmen.people()
		for s: Object in men:
			if spearmen.out_of_fight(s):
				continue # (Harl, Odo badly hurt, pulling back: let be)
			out.append([s, men[s], true, lit])
	if player and player.sprite() and player.health > 0.0:
		out.append([player, player.map_position(), true, true])
	if villagers:
		var vs := map.outdoor()
		for w: Object in vs:
			out.append([w, vs[w], false, false])
	return out


## Bedtime (the hour; unknown: the night's amount).
func _bedtime() -> bool:
	if time_of_day < 0.0:
		return night > 0.5
	return time_of_day >= sleep_at or time_of_day < wake_at


## The roused band calms down once no enemy is within ENGAGE of any man up.
func _band_tick(b: Band, delta: float, foes: Array) -> void:
	if not b.alarm or b.broken:
		return
	var near := false
	for o in b.men:
		if o.state in [St.GUARD, St.FIGHT, St.STRIKE, St.RISE] \
				and (o.target is Spearmen.Work or _nearest(o, foes, ENGAGE, false) != null):
			near = true
			break
	b.calm_t = 0.0 if near else b.calm_t + delta
	if b.calm_t > CALM:
		b.alarm = false
		b.calm_t = 0.0


## Rouses `band` now (it goes for any enemy in reach).
func alarm(band: Band) -> void:
	_rouse(band)


func _rouse(b: Band) -> void:
	if b == null or b.alarm or b.broken:
		return
	b.alarm = true
	b.calm_t = 0.0
	alarmed.emit(b)


func _think(o: Outlaw, delta: float, foes: Array) -> void:
	o.cooldown -= delta
	if o.shield:
		o.raise_t = maxf(0.0, o.raise_t - delta)
		if o.state == St.STRIKE or (o.state == St.FIGHT and _target_pos(o.target).distance_to(o.pos) <= Spearmen.RAISE_NEAR):
			o.raise_t = Spearmen.CALM_AFTER
	o.moving = false
	match o.state:
		St.DOWN:
			return
		St.FLEE:
			o.flee_left -= delta
			if _walk(o, FLEE_SPEED, delta) or o.flee_left <= 0.0:
				o.state = St.GONE
				o.sprite.visible = false
				o.bar.visible = false
				if _sel == o:
					select(-1)
		St.YIELD:
			_kneel(o, foes)
		St.SLEEP:
			_sleep(o, delta, foes)
		St.RISE:
			o.rise_t -= delta
			if o.rise_t <= 0.0:
				o.state = St.GUARD
				o.goal = Vector2.INF
				if o.band.broken:
					_yield(o)
		St.GUARD:
			_guard(o, delta, foes)
		St.FIGHT:
			_fight(o, delta, foes)
		St.STRIKE:
			_strike(o, delta)


## Asleep: up after his wake time once it runs (roused, struck, an armed
## man beside him, the morning, the band broken).
func _sleep(o: Outlaw, delta: float, foes: Array) -> void:
	if o.wake_t < 0.0:
		if o.band.broken:
			o.wake_t = _rng.randf_range(WAKE_HIT.x, WAKE_HIT.y)
		elif o.band.alarm:
			o.wake_t = _rng.randf_range(WAKE_SLOW.x, WAKE_SLOW.y)
		elif not _bedtime():
			o.wake_t = _rng.randf() * DAWN_WAKE
		else:
			var f: Variant = _nearest(o, foes, NOTICE_ASLEEP, true)
			if f != null:
				o.wake_t = _rng.randf_range(WAKE_SLOW.x, WAKE_SLOW.y)
		return
	o.wake_t -= delta
	if o.wake_t <= 0.0:
		o.wake_t = -1.0
		o.state = St.RISE
		o.rise_t = RISE_TIME


## On guard: an enemy seen rouses the band; roused, after the nearest; at
## bedtime (not a sentry) to his sleep spot and down - else to his guard spot.
func _guard(o: Outlaw, delta: float, foes: Array) -> void:
	if o.band.broken:
		_yield(o)
		return
	if not o.band.alarm and _sees(o, foes):
		_rouse(o.band)
	if o.band.alarm:
		var t: Variant = _pick(o, foes)
		if t != null:
			o.target = t
			o.retarget = RETARGET
			o.state = St.FIGHT
			o.goal = Vector2.INF
			return
		if _find_work(o):
			return
	var bed := _bedtime() and not o.sentry and not o.band.alarm
	var to := o.bed if bed else o.home
	if o.pos.distance_to(to) > 0.3:
		if to.distance_to(o.goal) > 0.1:
			_set_out(o, to)
		if _walk(o, SPEED, delta):
			o.goal = Vector2.INF
		return
	if bed:
		o.state = St.SLEEP
		o.wake_t = -1.0
		return
	_face(o, o.look)


## Whether he sees an enemy: armed men within his sight (by day SIGHT_DAY;
## by night a torch SIGHT_TORCH, else SIGHT_DARK), villagers SIGHT_UNARMED.
func _sees(o: Outlaw, foes: Array) -> bool:
	var dark := night > 0.5
	for f: Array in foes:
		var r := SIGHT_UNARMED
		if f[2]:
			r = (SIGHT_TORCH if f[3] else SIGHT_DARK) if dark else SIGHT_DAY
		if o.pos.distance_to(f[1]) < r:
			return true
	return false


## The nearest enemy within `r` of him (`armed` only: no villagers), within
## LEASH of his guard spot; spread: one others go for counts SPREAD farther
## per one of them. Null if none. The lord only with none of his men in
## reach (the user, 2026-12-22: "enemy units should target the other units in
## range and not the lord").
func _nearest(o: Outlaw, foes: Array, r: float, armed: bool) -> Variant:
	var best: Variant = null
	var best_d := INF
	var lord_d := INF
	var men := false
	for f: Array in foes:
		if armed and not f[2]:
			continue
		var p: Vector2 = f[1]
		var d := o.pos.distance_to(p)
		if d > r or p.distance_to(o.home) > LEASH:
			continue
		var score := d
		for x in o.band.men:
			if x != o and x.target == f[0] and x.state in [St.FIGHT, St.STRIKE]:
				score += SPREAD
		if o.archer and f[0] is Spearmen.Spearman and (f[0] as Spearmen.Spearman).shield:
			score += Spearmen.SHIELD_SHY # (the arrow would do little)
		if f[0] == o.hit_by:
			score -= SPREAD * 1.5 # (whoever struck him first)
		if f[0] == player:
			lord_d = score
		elif score < best_d:
			best = f[0]
			best_d = score
		if f[0] is Spearmen.Spearman:
			men = true
	return player if lord_d < best_d and not men else best


## Whom he goes for: the archer whose arrow hit him (within SHOOTER), if he
## fights hand to hand and has no one at hand (Spearmen.AT_HAND) - else the
## nearest (_nearest).
func _pick(o: Outlaw, foes: Array) -> Variant:
	var by := o.hit_by as Spearmen.Spearman
	if by != null and by.archer and not o.archer:
		var at := _foe_pos(by, foes)
		if at.is_finite() and o.pos.distance_to(at) <= SHOOTER \
				and not foes.any(func(f: Array) -> bool: return o.pos.distance_to(f[1]) <= Spearmen.AT_HAND):
			return by
	return _nearest(o, foes, ENGAGE, false)


## Where enemy `t` stands (INF: gone - dead, carried, home).
func _foe_pos(t: Object, foes: Array) -> Vector2:
	for f: Array in foes:
		if f[0] == t:
			return f[1]
	return Vector2.INF


## Fighting: at his man (picked again every RETARGET s), and his blow once
## close; no one left in reach: back on guard.
func _fight(o: Outlaw, delta: float, foes: Array) -> void:
	if o.band.broken:
		_yield(o)
		return
	if o.target is Spearmen.Work:
		_raze(o, delta, foes)
		return
	o.retarget -= delta
	var at := _foe_pos(o.target, foes) if o.target != null else Vector2.INF
	if o.retarget <= 0.0 or not at.is_finite():
		o.retarget = RETARGET
		var t: Variant = _pick(o, foes)
		if t == null:
			o.target = null
			o.state = St.GUARD
			o.goal = Vector2.INF
			return
		o.target = t
		at = _foe_pos(t, foes)
	at = _in_reach(o, at)
	var d := o.pos.distance_to(at)
	if d <= (Spearmen.BOW_RANGE if o.archer else (Spearmen.start_of(o.arm, Spearmen.arm_of(o.target)) if o.soldier else START)):
		_face(o, at - o.pos)
		if o.cooldown <= 0.0:
			o.state = St.STRIKE
			o.act_t = 0.0
			o.hit = false
		return
	if at.distance_to(o.goal) > REPLAN or o.path_i >= o.path.size():
		_set_out(o, paths.walkable_position(at))
	o.held_wait -= delta
	if o.held_wait > 0.0:
		_face(o, at - o.pos) # (no room up there yet)
		return
	_walk(o, Spearmen.RUN if o.soldier else RUN, delta) # (soldiers: as our men)


## Nobody to fight: the nearest building of the village to break down, his own
## place along its walls. (Not while his troop has a ram and the men for it.)
func _find_work(o: Outlaw) -> bool:
	if not o.soldier or o.haul != null or (spearmen.rams != null and standing(o.band) >= Rams.MEN \
			and spearmen.rams.all.any(func(r: Rams.Ram) -> bool: return r.band == o.band)):
		return false
	var best: PlacedBuilding = null
	var best_d := RAZE
	for b in map.village().buildings:
		if not map.damage.can_strike(b, true) or o.let_be.has(b):
			continue
		var d: float = map.damage.wall_point(b, o.pos).distance_to(o.pos)
		if d < best_d:
			best = b
			best_d = d
	if best == null:
		return false
	var spots := spearmen._work_spots(best, Vector2.INF)
	var spot: Array = []
	var least := INF
	for x: Array in spots:
		var d := o.pos.distance_to(x[0])
		for m in o.band.men:
			if m != o and m.target is Spearmen.Work and (m.target as Spearmen.Work).at == x[0]:
				d += 100.0 # (another's place)
		if d < least:
			least = d
			spot = x
	if spot.is_empty():
		o.let_be.append(best)
		return false
	var w := Spearmen.Work.new()
	w.building = best
	w.at = spot[0]
	w.out = spot[1]
	o.target = w
	o.state = St.FIGHT
	o.goal = Vector2.INF
	return true


## At his building: there and at it, a palisade in the way first, till it is
## badly damaged - or an enemy is at hand. (As Spearmen._batter_on.)
func _raze(o: Outlaw, delta: float, foes: Array) -> void:
	var w := o.target as Spearmen.Work
	o.home = o.pos # (here he fights from now on, LEASH, and stays)
	o.retarget -= delta
	if o.retarget <= 0.0:
		o.retarget = RETARGET
		var t: Variant = _nearest(o, foes, Spearmen.BOW_RANGE if o.archer else Spearmen.WORK_REACT, false)
		if t == null and o.hit_by != null:
			t = _pick(o, foes) # (struck: whoever did it, if in reach)
		o.hit_by = null
		if t != null:
			o.target = t
			o.goal = Vector2.INF
			return
	if not spearmen._stands(w):
		_leave_work(o)
		return
	if w.through.is_finite() and spearmen.walls.stake_near(w.through, Rams.GAP) == null:
		w.through = Vector2.INF
		o.goal = Vector2.INF
	var at := spearmen._work_point(w)
	if o.pos.distance_to(at) <= (Spearmen.BOW_RANGE * 0.8 if o.archer else Spearmen.REACH * 0.95):
		w.lost = 0.0
		_face(o, at - o.pos)
		if o.cooldown <= 0.0:
			o.state = St.STRIKE
			o.act_t = 0.0
			o.hit = false
		return
	var to := paths.walkable_position(at if w.through.is_finite() else at + w.out * 0.9)
	if to.distance_to(o.goal) > 0.3:
		_set_out(o, to)
	if not _walk(o, Spearmen.RUN, delta):
		return
	w.lost += delta
	if w.lost > 0.5 and not w.through.is_finite():
		var n := maxi(1, ceili(o.pos.distance_to(at) / 0.2))
		for k in n + 1:
			var st := spearmen.walls.stake_near(o.pos.lerp(at, float(k) / n), 0.4)
			if st != null:
				w.through = st.p
				w.lost = 0.0
				o.goal = Vector2.INF
				return
	if w.lost > RAZE_LOST:
		o.let_be.append(w.building)
		_leave_work(o)
	elif o.stuck_t > STUCK:
		o.goal = Vector2.INF


func _leave_work(o: Outlaw) -> void:
	o.target = null
	o.state = St.GUARD
	o.goal = Vector2.INF


## A blow under way (the work row of his weapon); it lands on its hit frame
## if his man is still within REACH.
func _strike(o: Outlaw, delta: float) -> void:
	o.act_t += delta
	if o.soldier:
		_soldier_strike(o)
		return
	var w: Array = villagers.work_frame_at(o.kind, o.act_t)
	var at := _in_reach(o, _target_pos(o.target))
	if at.is_finite():
		_face(o, at - o.pos)
	if not o.hit and int(w[1]) >= Villagers.work_hit_frame(o.kind):
		o.hit = true
		if at.is_finite() and o.pos.distance_to(at) <= REACH:
			_deal(o, o.target)
	if o.act_t >= _cycle(o.kind):
		o.state = St.FIGHT
		o.cooldown = COOLDOWN + _rng.randf() * COOLDOWN_JITTER


## A soldier's thrust or shot, timed and aimed as our own men's (Spearmen).
func _soldier_strike(o: Outlaw) -> void:
	var at := _in_reach(o, _target_pos(o.target))
	var cam := get_viewport().get_camera_3d()
	var fps := Spearmen.BOW_FPS if o.archer else Spearmen.STAB_FPS
	if at.is_finite() and not o.hit:
		_face(o, at - o.pos)
		if cam:
			o.aim = spearmen.aim_row(o.sprite.position, _body_of(o.target, at), cam)
	var room := Spearmen.room_of(o.arm, Spearmen.arm_of(o.target))
	if o.pressed:
		room = maxf(room, Spearmen.reach_of(o.arm, Spearmen.arm_of(o.target)) - Spearmen.REACH_SLACK)
	if at.is_finite() and not o.hit and not o.archer and o.pos.distance_to(at) > room:
		# The last step in, as our men take it (Spearmen._stab).
		var next := o.pos + (at - o.pos).limit_length(Spearmen.RUN * Spearmen.pace_of(o) * get_process_delta_time())
		if paths.walkable_position(next) == next:
			o.pos = next
			_place(o)
	if not o.hit and int(o.act_t * fps) >= Spearmen.FRAMES - 1:
		o.hit = true
		if o.arm == "spear" and at.is_finite():
			spearmen.fx.jab(o.sprite, spearmen.aim_angle(o.aim))
		if at.is_finite() and o.archer:
			_loose(o, at, cam)
		elif at.is_finite() and o.pos.distance_to(at) <= Spearmen.reach_of(o.arm, Spearmen.arm_of(o.target)):
			if o.arm == "axe":
				_swing(o)
			else:
				_deal(o, o.target)
	if o.act_t >= Spearmen.FRAMES / fps + Spearmen.STAB_HOLD:
		o.state = St.FIGHT
		o.cooldown = Spearmen.BOW_COOLDOWN + (_rng.randf() - 0.5) * Spearmen.BOW_JITTER if o.archer \
			else Spearmen.FOE_COOLDOWN + _rng.randf() * Spearmen.SOLDIER_JITTER


## A rival axeman's swing, all round him: our men within reach, the lord too,
## and whoever he went for.
func _swing(o: Outlaw) -> void:
	o.motion.spin()
	spearmen.fx.swing(o.sprite.position, Spearmen.SWING, o.sprite.flip_h)
	if not (o.target is Spearmen.Spearman):
		_deal(o, o.target)
	if o.target != player and player.map_position().distance_to(o.pos) <= Spearmen.SWING:
		_deal(o, player)
	spearmen.swept(o, Spearmen.SWING)


## Our archer s's arrow (loosed at `foe` from `from`), now at `at` (world):
## whether a rival shield-bearer catches it (as Spearmen.catch_arrow).
func catch_arrow(at: Vector3, foe: Object, from: Vector2, s: Spearmen.Spearman) -> bool:
	for x in _all:
		if x != foe and x.shield and _in_it(x, foe) and targetable(x) and x.state != St.SLEEP \
				and Spearmen.catches(x.sprite.position, at):
			hurt(x, Spearmen.ARROW_DAMAGE, from, s)
			return true
	return false


## Our axeman s swings: everyone within `r` of him that can be gone for.
func swept(s: Spearmen.Spearman, r: float) -> void:
	for x: Outlaw in _all.duplicate():
		if _in_it(x, s.prey) and targetable(x) and x.pos.distance_to(s.pos) <= r:
			hurt(x, Spearmen.FOE_DAMAGE, s.pos, s)


## Whether a blow of ours meant for `foe` may fall on `x` too. Another player's
## people it passes by, unless they are foe's own comrades or fight us (a
## villager standing there: always) - nobody is drawn into a fight by accident.
func _in_it(x: Outlaw, foe: Object) -> bool:
	return not x.far or x == foe or (not x.civil and (fighting(x) or (foe is Outlaw and (foe as Outlaw).band == x.band)))


## The middle of a man standing at map point `p` (world).
func _body_at(p: Vector2) -> Vector3:
	return Vector3(p.x, map.generator.walk_at(p) + 6.0 * CameraController.SPRITE_PIXEL, p.y)


## Where o has to stand at to strike his man: one up on a huge rock he strikes
## at from its foot (an archer shoots him where he is).
func _in_reach(o: Outlaw, at: Vector2) -> Vector2:
	if o.archer or not at.is_finite() or not (o.target is Spearmen.Spearman) or (o.target as Spearmen.Spearman).perch == null:
		return at
	return spearmen.foot_of(o.target)


## The middle of enemy `t`, standing at map point `p` - or up on a huge rock.
func _body_of(t: Object, p: Vector2) -> Vector3:
	if t is Spearmen.Spearman and (t as Spearmen.Spearman).perch != null:
		return (t as Spearmen.Spearman).way_pos + Vector3.UP * 6.0 * CameraController.SPRITE_PIXEL
	return _body_at(p)


## A rival archer's arrow at his man standing at `at`: it follows him, and
## strikes if he is still there.
func _loose(o: Outlaw, at: Vector2, cam: Camera3D) -> void:
	var foe := o.target
	var from := o.pos
	var came_to := player.came_to if player else 0
	var up := cam.global_basis.y if cam else Vector3.UP
	spearmen.arrows.shoot(o.sprite.position + up * Spearmen.BODY_PX * CameraController.SPRITE_PIXEL, _body_of(foe, at),
		func() -> Variant:
			if foe == player and player and player.came_to != came_to:
				return null # (felled since, he is at home)
			var p := _target_pos(foe)
			return _body_of(foe, p) if p.is_finite() else null,
		func() -> void: _deal(o, foe),
		func(p: Vector3) -> bool: return spearmen.catch_arrow(p, foe, from, o))
	spearmen.struck.emit("snap", o.pos)


## Where enemy `t` is now (INF: gone).
func _target_pos(t: Object) -> Vector2:
	if t == null or not is_instance_valid(t):
		return Vector2.INF
	if t == player:
		return player.map_position()
	if t is Spearmen.Spearman:
		return (t as Spearmen.Spearman).pos if spearmen.index_of(t) >= 0 and not (t as Spearmen.Spearman).down else Vector2.INF
	if t is Villagers.Worker:
		var w := t as Villagers.Worker
		return w.pos if map.outdoor().has(w) else Vector2.INF
	if t is Spearmen.Work:
		return spearmen._work_point(t) if spearmen._stands(t) else Vector2.INF
	return Vector2.INF


## His blow on `t`: a spearman, the lord (LORD_TAKES of it - standing idle he
## turns on him), a villager, a building.
func _deal(o: Outlaw, t: Object) -> void:
	if t == player:
		strike_lord(o, o.damage)
	elif t is Spearmen.Spearman:
		spearmen.hurt(t, o.damage, o.pos, o)
	elif t is Villagers.Worker:
		map.hurt_villager(t, o.damage)
	elif t is Spearmen.Work:
		spearmen._batter_blow(o, t)


## `o`'s blow of `amount` on the lord.
func strike_lord(o: Outlaw, amount: float) -> void:
	var falls := amount * LORD_TAKES >= player.health
	player.hurt(amount * LORD_TAKES)
	if falls and player.respawn:
		lord_stop() # (he comes to at home: not straight back into the fight)
		return
	var busy := lord_busy.is_valid() and bool(lord_busy.call())
	if o != null and lord_target == null and not busy and not player.is_moving() and not player.is_striking():
		lord_attack(o, false)


## Another player's `o` is among those to be fought / no longer.
func add_far(o: Outlaw) -> void:
	_all.append(o)


func drop_far(o: Outlaw) -> void:
	if _sel == o:
		select(-1)
	o.state = St.GONE
	var at := _all.find(o)
	if at < 0:
		return
	_all.remove_at(at)
	if _sel != null:
		selected_changed.emit(selected()) # (indices after him moved down)


## Seconds of one blow (its tool's work cycle: Villagers.WORK_TIMES).
static func _cycle(kind: String) -> float:
	var s := 0.0
	for d: float in Villagers.WORK_TIMES[kind][0]:
		s += d
	return s


## He runs off: away from the enemy near him (else from his band's middle),
## FLEE_DIST - fled.
func _flee(o: Outlaw) -> void:
	if o.state in [St.FLEE, St.GONE, St.DOWN]:
		return
	if o.state in [St.SLEEP, St.RISE]:
		# (Up first: one asleep is woken quickly by the break.)
		if o.state == St.SLEEP and o.wake_t < 0.0:
			o.wake_t = _rng.randf_range(WAKE_HIT.x, WAKE_HIT.y)
		return
	var from := o.band.center
	var foes := _foes()
	var sum := Vector2.ZERO
	var k := 0
	for f: Array in foes:
		if o.pos.distance_to(f[1]) < ENGAGE:
			sum += f[1]
			k += 1
	if k > 0:
		from = sum / k
	var dir := (o.pos - from)
	if dir.length() < 0.1:
		dir = Vector2.from_angle(_rng.randf() * TAU)
	var to := paths.walkable_position(o.pos + dir.normalized() * FLEE_DIST)
	o.state = St.FLEE
	o.target = null
	o.flee_left = FLEE_TIME
	_set_out(o, to)
	fled.emit(o, o.pos)


func _fall(o: Outlaw) -> void:
	o.state = St.DOWN
	o.target = null
	o.path = PackedVector2Array()
	o.bar.visible = false
	fell.emit(o, o.pos)


## The leader beaten down: taken alive, lying there; the band breaks.
func _take(o: Outlaw) -> void:
	o.state = St.DOWN
	o.taken = true
	o.target = null
	o.path = PackedVector2Array()
	o.bar.visible = false
	leader_down.emit(o.band, o.pos)
	_break(o.band)


func _break(b: Band) -> void:
	if b.broken:
		return
	b.broken = true
	b.alarm = true
	broken.emit(b)
	for o in b.men:
		_yield(o)


## His band broken: he yields - down on his knees where he stands, facing
## the nearest armed enemy, out of the fight (asleep: up first, quickly).
func _yield(o: Outlaw) -> void:
	if o.state in [St.FLEE, St.GONE, St.DOWN, St.YIELD]:
		return
	if o.state in [St.SLEEP, St.RISE]:
		if o.state == St.SLEEP and o.wake_t < 0.0:
			o.wake_t = _rng.randf_range(WAKE_HIT.x, WAKE_HIT.y)
		return
	if lord_target == o:
		lord_stop()
	o.state = St.YIELD
	o.target = null
	o.moving = false
	o.path = PackedVector2Array()
	o.path_i = 0
	o.goal = Vector2.INF
	var near: Variant = null
	var best := INF
	for f: Array in _foes():
		if f[2] and o.pos.distance_to(f[1]) < best:
			best = o.pos.distance_to(f[1])
			near = f[1]
	if near != null:
		_face(o, (near as Vector2) - o.pos)
	yielded.emit(o, o.pos)


## On his knees: once no armed enemy is within YIELD_LEAVE, he slips away.
func _kneel(o: Outlaw, foes: Array) -> void:
	for f: Array in foes:
		if f[2] and o.pos.distance_to(f[1]) < YIELD_LEAVE:
			return
	o.state = St.GONE
	o.sprite.visible = false
	o.bar.visible = false
	if _sel == o:
		select(-1)


func _set_out(o: Outlaw, to: Vector2) -> void:
	o.goal = to
	o.path = paths.path(o.pos, to)
	o.path_i = 1 if o.path.size() > 1 and o.path[0].distance_to(o.pos) < 0.5 else 0
	o.stuck_t = 0.0


## Walks his path at `speed` (slower on rough ground); true once at its end
## (or stuck STUCK s).
func _walk(o: Outlaw, speed: float, delta: float) -> bool:
	if o.path_i >= o.path.size():
		return true
	var here := o.pos
	speed *= Spearmen.pace_of(o)
	var step := speed * delta * map.overlay.walk_factor(here)
	var allowed := step
	while o.path_i < o.path.size():
		var d := o.path[o.path_i] - here
		if d.length() > step:
			here += d.normalized() * step
			_face(o, d)
			break
		here = o.path[o.path_i]
		step -= d.length()
		o.path_i += 1
	var moved := here.distance_to(o.pos)
	o.pos = here
	o.moving = moved > 0.0001
	o.anim += delta * WALK_FPS * speed / SPEED
	o.stuck_t = o.stuck_t + delta if moved < allowed * 0.1 else 0.0
	return o.path_i >= o.path.size() or o.stuck_t > STUCK


## On his way to his place at the ram; true once he gets no nearer.
func haul_walk(o: Outlaw, to: Vector2, delta: float) -> bool:
	if to.distance_to(o.goal) > 0.01:
		_set_out(o, to)
	return _walk(o, Spearmen.SPEED, delta)


## They step apart from others too close: soldiers as our men do
## (Spearmen._keep_room), outlaws only standing, from one another.
func _separate(o: Outlaw, delta: float) -> void:
	if o.state not in [St.FIGHT, St.STRIKE, St.GUARD] or (o.moving and not o.soldier):
		return
	var going := o.moving
	var fights := o.state != St.GUARD
	var push := spearmen.crowd().part(o, o.pos, false, going, FIGHT_ROOM if fights else ROOM,
		Spearmen.FOE_APART if fights and o.soldier and not going else 0.0, o.target)
	o.pressed = push.length() > Spearmen.PRESSED
	if o.state == St.STRIKE and not o.hit:
		var at := _target_pos(o.target)
		if at.is_finite():
			push = Spearmen.not_back(push, o.pos - at)
	if push.length() >= 0.04:
		var pace := Spearmen.RUN * Spearmen.pace_of(o)
		var most := PUSH if not fights else (pace if going else FIGHT_PUSH)
		var to := o.pos + (push * minf(Spearmen.PART * delta, 1.0)).limit_length(most * delta)
		if paths.walkable_position(to) == to:
			o.pos = to
	if going and fights:
		o.held_t = Spearmen.held(o.held_t, o.pos.distance_to(o.step_from), Spearmen.RUN * Spearmen.pace_of(o) * delta, delta)
		if o.held_t > Spearmen.HELD_FOR:
			o.held_t = 0.0
			o.held_wait = _rng.randf_range(Spearmen.HELD_WAIT.x, Spearmen.HELD_WAIT.y)


# ---------------------------------------------------------------------------
# Drawing
# ---------------------------------------------------------------------------

func _place(o: Outlaw) -> void:
	o.sprite.position = Vector3(o.pos.x, map.generator.walk_at(o.pos) + 0.03, o.pos.y)
	if o.state != St.GONE:
		o.sprite.visible = not seen.is_valid() or bool(seen.call(o.pos))


func _face(o: Outlaw, dir: Vector2) -> void:
	var cam := get_viewport().get_camera_3d()
	if cam == null or dir.length() < 0.05:
		return
	var b := cam.global_basis
	var sx := dir.x * b.x.x + dir.y * b.x.z
	if absf(sx) > 0.05:
		o.sprite.flip_h = sx < 0.0


func _animate(o: Outlaw, delta: float, cam: Camera3D) -> void:
	if o.state == St.STRIKE:
		var at := _target_pos(o.target)
		if at.is_finite():
			var k := 0.0
			if o.soldier:
				k = Spearmen.strike_part(o.act_t, Spearmen.BOW_FPS if o.archer else Spearmen.STAB_FPS)
			elif o.hit:
				k = 1.5
			o.motion.strike(at - o.pos, k, cam, o.archer)
	var was_falling := o.motion.falling()
	o.motion.tick(delta)
	if o.motion.falling():
		return # (off his feet: not down yet)
	var blood: MeshInstance3D = null
	if was_falling and o.sprite.visible:
		spearmen.fx.dust(o.sprite.position)
		Arrows.settle(o.sprite)
		if not o.taken:
			blood = spearmen.fx.stain(o.sprite.position)
	if o.state == St.DOWN and not o.taken and not o.laid:
		o.laid = true
		spearmen.fx.decay(o.sprite, blood, func() -> void:
			o.rotted = true
			if _sel == o:
				select(-1))
	var sh: Array = o.sprite.get_meta("sheet")
	var lie_row: int = sh[2]
	var lying := o.state in [St.SLEEP, St.DOWN]
	Villagers.place_sleep_mark(o.zz, o.state == St.SLEEP and o.sprite.visible, Vector2(5.0, 3.0), o.sprite.flip_h,
		float(_all.find(o)) * 0.37, cam)
	if lying:
		o.sprite.frame = lie_row * Villagers.FRAMES + (1 if o.state == St.DOWN else 0)
	elif o.state == St.YIELD:
		# On his knees, head bowed (the put-down row bent deepest).
		o.sprite.frame = Villagers.ROW_PUT * Villagers.FRAMES + Villagers.FRAMES - 1
	elif o.state == St.RISE:
		# Getting up: bent, then up (the put-down row, played back).
		var k := clampi(int((1.0 - o.rise_t / RISE_TIME) * Villagers.FRAMES), 0, Villagers.FRAMES - 1)
		o.sprite.frame = Villagers.ROW_PUT * Villagers.FRAMES + (Villagers.FRAMES - 1 - k)
	elif o.state == St.STRIKE and o.soldier:
		o.sprite.frame = o.aim * Spearmen.FRAMES \
			+ mini(int(o.act_t * (Spearmen.BOW_FPS if o.archer else Spearmen.STAB_FPS)), Spearmen.FRAMES - 1)
	elif o.state == St.STRIKE:
		o.sprite.frame = int(villagers.work_frame_at(o.kind, o.act_t)[0])
	else:
		o.sprite.frame = (int(o.anim) % Villagers.FRAMES if o.moving else 0) \
			+ (int(sh[8]) * Spearmen.FRAMES if o.haul != null or (o.shield and not o.raised) else 0)
	o.sprite.frame = o.motion.held(o.sprite.frame)


## A soldier's torch, as our men's (Spearmen._update_torch).
func _update_torch(o: Outlaw, cam: Camera3D) -> void:
	var lit := cam != null and night > Villagers.TORCH_ON and o.sprite.visible \
		and o.state in [St.GUARD, St.FIGHT, St.STRIKE] and not o.motion.falling()
	var sh: Array = o.sprite.get_meta("sheet")
	o.sprite.texture = sh[9] if lit else sh[0]
	o.flame.emitting = lit
	o.flame.visible = lit
	o.light.visible = lit
	if not lit:
		return
	var tip: Vector2i = sh[10][o.sprite.frame]
	var px := CameraController.SPRITE_PIXEL
	var x := tip.x + 0.5 - float(sh[3]) * 0.5
	if o.sprite.flip_h:
		x = -x
	var y := float(int(sh[4]) - int(sh[6]) - tip.y) - 0.5
	var b := cam.global_basis
	var p := o.sprite.position + b.x * x * px + b.y * y * px + b.z * 0.08
	o.flame.position = p
	o.light.position = p + Vector3(0, 0.2, 0)
	o.light.light_energy = lerpf(0.6, 1.6, clampf((night - Villagers.TORCH_ON) / 0.5, 0.0, 1.0))


func _update_bar(o: Outlaw, cam: Camera3D) -> void:
	o.bar.visible = cam != null and o.sprite.visible and o.health < o.max_health \
		and o.state not in [St.DOWN, St.GONE, St.YIELD]
	if not o.bar.visible:
		return
	o.bar.texture = Villagers.health_bar_texture(o.health, o.max_health, true)
	var lift := 6.0 if o.state == St.SLEEP else o.bar_lift
	o.bar.position = o.sprite.position + cam.global_basis.y * lift * CameraController.SPRITE_PIXEL


## The sheet in `tunic` and `hair` (cached): Folk's (Villagers.folk_sheet)
## and a row under it lying on his back, head to the right (frame 0 asleep,
## 1 down). [texture, rows, lying row, frame width, frame height, bar lift].
func _sheet(tunic: Color, hair: Color) -> Array:
	var key := tunic.to_html() + hair.to_html()
	if _sheets.has(key):
		return _sheets[key]
	var tex := villagers.folk_sheet(tunic, hair)
	var rows := villagers.sheet_rows()
	var img := tex.get_image()
	var fw := img.get_width() / Villagers.FRAMES
	var fh := img.get_height() / rows
	var out := Image.create_empty(img.get_width(), img.get_height() + fh, false, Image.FORMAT_RGBA8)
	out.blit_rect(img, Rect2i(Vector2i.ZERO, img.get_size()), Vector2i.ZERO)
	var stand := img.get_region(Rect2i(0, 0, fw, fh))
	var used := stand.get_used_rect()
	var fig := stand.get_region(used)
	fig.rotate_90(COUNTERCLOCKWISE)
	fig.flip_x()
	for f in Villagers.FRAMES:
		var at := Vector2i(f * fw + (fw - fig.get_width()) / 2, rows * fh + fh - fig.get_height())
		out.blit_rect(fig, Rect2i(Vector2i.ZERO, fig.get_size()), at)
	var lift := float(fh - used.position.y + 1)
	var sh := [ImageTexture.create_from_image(out), rows + 1, rows, fw, fh, lift]
	_sheets[key] = sh
	return sh


func _make_sprite(sh: Array) -> Sprite3D:
	var tex: Texture2D = sh[0]
	var s := Sprite3D.new()
	s.texture = tex
	s.hframes = Villagers.FRAMES
	s.vframes = sh[1]
	s.pixel_size = CameraController.SPRITE_PIXEL
	s.centered = false
	s.offset = Vector2(-float(sh[3]) * 0.5, 0)
	s.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	s.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	s.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
	s.shaded = true
	s.double_sided = true
	Villagers.lit(s)
	s.add_child(Villagers.blob_shadow(0.7))
	s.set_meta("sheet", sh)
	return s


# ---------------------------------------------------------------------------
# Selection and details (a left click on one: who he is, what he does)
# ---------------------------------------------------------------------------

## Selects outlaw `index` (-1: none): the details panel shows him, a marker
## over him.
func select(index: int) -> void:
	var o := outlaw(index)
	if o == _sel:
		return
	_sel = o
	selected_changed.emit(index if o else -1)


func selected() -> int:
	return _all.find(_sel) if _sel else -1


func _update_marker(cam: Camera3D) -> void:
	var on := _sel != null and cam != null and _sel.sprite.visible and _sel.state != St.GONE
	if on and _marker == null:
		_marker = Villagers.selection_marker()
		add_child(_marker)
	if _marker == null:
		return
	_marker.visible = on
	if on:
		var bob := roundf(sin(Time.get_ticks_msec() * 0.006))
		var lift := (8.0 if _sel.state in [St.SLEEP, St.DOWN] else _sel.bar_lift + Villagers.BAR_H + 1.0) + bob
		_marker.position = _sel.sprite.position + cam.global_basis.y * lift * CameraController.SPRITE_PIXEL


## Name, title and what he is doing, for the HUD (NpcDetails).
func describe(index: int) -> Dictionary:
	var o := outlaw(index)
	if o == null or o.state == St.GONE:
		return {}
	if o.far:
		var job := {"spear": "Spearman", "bow": "Archer", "shield": "Shield-bearer", "axe": "Axeman"}.get(o.arm, "Villager" if o.civil else "Lord") as String
		return {"name": o.name, "job": job + (" · [RMB] with your men: attack" if targetable(o) else ""),
			"text": "Fighting you." if fighting(o) else ""}
	var text := ""
	match o.state:
		St.SLEEP:
			text = "Asleep by the fire." if o.wake_t < 0.0 else "Stirring in his sleep."
		St.RISE:
			text = "Getting up, reaching for his %s." % o.kind
		St.FIGHT, St.STRIKE:
			text = "Fighting with his %s!" % o.kind
		St.FLEE:
			text = "Running off!"
		St.YIELD:
			text = "Yielded. His %s on the ground." % o.kind
		St.DOWN:
			text = "Beaten down. Taken alive." if o.taken else "Fallen."
		_:
			text = "On watch." if not o.band.alarm else "Looking for the enemy."
	var job := "Outlaw leader" if o.leader else ("Soldier of a rival lord" if o.soldier else "Outlaw")
	if targetable(o):
		job += " · [RMB] with your men: attack"
	return {"name": o.name, "job": job, "text": text}
