extends Node3D
## Badgehorns: horned, badger-like beasts of the rocky plateau (Chapter II),
## a kind of Land.beasts() (beasts.gd). They live in setts: a few of them
## sleeping round one den (add_sett) - or many setts over a whole stretch of
## ground, dug up by them (add_colony). One size, small, and their young (KINDS).
## A prototype: every number is a constant below.
##
## Asleep they lie deep (the z over them: one gets by much nearer, DEEP) or
## lightly (no z, the head up), turn by turn, a sett all together. And in a
## colony some are up by day (POTTER): they trot from den to den for a while,
## then lie down and others get up. So getting past is a matter of timing.
##
## A colony: waking some wakes only their own sett. But one struck cries, and
## every sett within ALARM gets up and comes; struck in turn they call the
## next. Laid `along` a road it covers it; `across` one, nobody passes far
## from a bed (way_past()).
## A sett short of grown ones gets one back each evening, so raids by a few
## men don't clear it bit by bit; one wiped out stays empty - or others move
## in after some days (`back`).
## The young don't fight: woken they squeal, and run down the hole till it is
## calm - for good, once their sett's grown ones are dead.
##
## By day they sleep. Someone coming within STIR makes the nearest ones stir
## (the head comes up, the z stops, a "?" over it): unrest grows, faster the
## closer he is, and fades once he is gone. Full, or someone within WAKE, or
## a blow: it is up ("!"), and the rest of the sett after it. Woken by day
## they go for whoever is near, but no farther than DAY_LEASH from the den;
## with nobody left to go for they trot home and sleep again.
##
## At night (from DUSK to DAWN) the sett gets up and roams together round the
## den, and hunts anyone it notices, as far as NIGHT_LEASH.
##
## The fight: from some way off one lowers its horn, scrapes the ground
## (WINDUP) and charges straight ahead - the way is set as it starts, so one
## can step aside - and is winded after it. Close by it gores.
##
## On foot: round water, cliffs, buildings, forest (Land.beast_paths). A
## palisade stops it, the gates are shut to it: after someone inside, it goes
## up to the wall and butts the stakes down one by one (Palisades.butt), then
## climbs through the gap. Torches and fire mean nothing to it. Soldiers up on
## a huge rock it can't reach: shot from there, it runs off.
##
## In the circle no beast bears (Land.ward) it is thrown off its feet, roars
## and runs; burnt, it goes round it for a while.
##
## Sprites: a sheet per kind (KINDS), facing right, a row per pose (Row). The
## eyes glow at night (_eye_layer).
## THE REFERENCE for every animation is the user's hand-drawn
## sprites/characters/badgehorn_new.png, a small one: its shape, its 11 colors, its one empty
## row under the feet. Start each pose from its pixels and add no other colors;
## the look changes there first, then in the poses. Both sheets are drawn from
## it by tools/badgehorn_anim.py (2026-12-21), the young after it.

## Each size: its sheet and cell (pixels), health, the damage of its horn
## (gore), of a charge and to a stake (butt), how fast it runs, how far round
## the den it roams by night; how well it hears (ear: on STIR, WAKE and DEEP);
## how near it gores from and how far that reaches,
## how wide it charges, how far it keeps from the others; and for the eye: the
## body's middle, the bar and the mark over the feet, its head asleep
## (pixels), its shadow, its voice. No bigger ones any more (the user, 2026-12-20).
const KINDS := {
	"small": {"sheet": "res://sprites/characters/badgehorn_small.png", "frame": Vector2i(28, 24), "health": 24.0, "gore": 3.0,
		"charge": 4.0, "butt": 0.5, "run": 3.9, "roam": 14.0, "ear": 0.8, "near": 1.25, "reach": 1.75, "wide": 0.75, "room": 1.1, "girth": 0.25,
		"body": 5.0, "bar": 17.0, "mark": 16.0, "head": Vector2(1, 11), "shadow": 1.3, "voice": 1.4},
	"young": {"sheet": "res://sprites/characters/badgehorn_young.png", "frame": Vector2i(18, 12), "health": 8.0, "gore": 0.0,
		"charge": 0.0, "butt": 0.0, "run": 3.4, "roam": 0.0, "ear": 0.8, "near": 0.0, "reach": 0.0, "wide": 0.0, "room": 0.7, "girth": 0.0,
		"body": 3.0, "bar": 10.0, "mark": 9.0, "head": Vector2(0, 6), "shadow": 0.9, "voice": 2.6},
}
const ROCK := preload("res://scripts/core/land/huge_rock.gd")
const EARTH := preload("res://shaders/badger_earth.gdshader")

## A colony unless told otherwise: how far its dens lie from its middle, how
## many setts, grown ones and young in each, their size.
const COLONY := {"reach": 12.0, "setts": 5, "each": 3, "young": 1, "size": "small", "up": 2, "back": 0}
## Dens keep this far apart; beds this far round their den.
const DENS_APART := 6.0
## ... and no more than this above or below the middle (or the road), nor
## much farther round on foot: not up on the cliff behind.
const LEVEL := 1.2
## New ones move in only while nobody is this near the den.
const ALONE := 14.0
const BED := Vector2(1.7, 3.4)
## Across a way: no spot of the line is farther than this from a bed (less
## than WAKE: whoever crosses it wakes one).
const COVER := 2.3
## One struck calls every sett of the colony this near; they are up so long
## after it. Along a road they are less of one mind (the first: ALARM), and
## woken by day go no farther than this from their own den: one can get away.
const ALARM := 12.0
const ROAD_ALARM := 4.0
const ROAD_LEASH := 9.0
## There they only drive one off: after BOUT s they turn for home and are
## TIRED of it so long (hard to wake) - unless someone goes after them.
const BOUT := Vector2(4.5, 6.5)
const TIRED := 25.0
## Dens this far off the road, the beds close round them and never nearer to
## it than this: past a sett deep asleep one gets by.
const ROAD_OFF := Vector2(3.0, 5.0)
const ROAD_BED := Vector2(1.5, 2.6)
const ROAD_CLEAR := 1.9
## Lying lightly there they are so much sooner up: past those one does not get.
const ROAD_UNREST := 4.5
## They hear only so much as far; and unless told otherwise a sett every so
## many metres: between two of them one can stand and wait.
const ROAD_EAR := 0.8
## Getting up takes so long (along a road: they are after a rider at once).
const RISE_TIME := 0.9
const ROAD_RISE := 0.4
const ROAD_EVERY := 11.0
const CALLED := Vector2(1.0, 2.6)
## The young come out again after so long a calm (s).
const OUT_AGAIN := 12.0
const COLS := 6
const ROWS := 8
enum Row { SLEEP, STIR, RISE, WALK, RUN, WINDUP, GORE, DOWN }
const CRY := "res://audio/monster_shreak.wav"

## When the setts get up and go home (time of day; each up to SPREAD s later).
const DUSK := 0.72
const DAWN := 0.27
const SPREAD := 8.0

## Asleep: nearer than STIR it stirs, nearer than WAKE it is up at once.
## Unrest per second at either (1: awake), and how fast it fades.
const STIR := 6.5
const WAKE := 3.0
const UNREST := Vector2(0.08, 0.35)
const CALM := 0.15
## Deep asleep: its WAKE and STIR, and this much of the unrest. Turns of so
## many seconds, this share of each deep.
const DEEP := 1.5
const DEEP_STIR := 3.4
const DEEP_UNREST := 0.5
const TURN := Vector2(24.0, 36.0)
const DEEP_SHARE := 0.65
## Up by day in a colony: the pace, how long at a stretch, the rest between
## the ways. It minds people this near (unrest as asleep, this much faster),
## and goes for them within WAKE.
const POTTER_PACE := 1.1
const POTTER_TIME := Vector2(25.0, 50.0)
const POTTER_WAIT := Vector2(2.0, 5.0)
const POTTER_UNREST := 2.0
## The rest of the sett is up this much after the first (s).
const FOLLOW_UP := Vector2(0.3, 1.0)

## Healing asleep (per second).
const HEAL := 0.3
const WALK := 1.5
const TROT := 2.4

## Notices people this near (night / woken by day), loses them this far off,
## and how far from the den it goes after them. Nobody for GIVE_UP s: it
## lets it be.
const NOTICE := Vector2(13.0, 9.0)
const LOSE := 18.0
const NIGHT_LEASH := 36.0
const DAY_LEASH := 16.0
const GIVE_UP := 3.0
## Roaming round the den (KINDS.roam), resting so long between the ways.
const ROAM_WAIT := Vector2(2.0, 6.0)

## Goring: begins within KINDS.near, hits at GORE_HIT s if still within
## KINDS.reach, over after GORE_TIME; then a pause.
const GORE_HIT := 0.35
const GORE_TIME := 0.7
const GORE_PAUSE := Vector2(0.7, 1.2)
## Charging: from between these distances, after WINDUP s of scraping, at
## CHARGE_SPEED for CHARGE_LONG; whoever is within KINDS.wide of it is hit
## (once). Then winded for WINDED s; the next no sooner than CHARGE_PAUSE.
const CHARGE_FROM := Vector2(3.0, 7.0)
const WINDUP := 0.75
const CHARGE_SPEED := 8.5
const CHARGE_LONG := 8.0
const WINDED := 0.9
const CHARGE_PAUSE := Vector2(4.0, 7.0)

## At a palisade: one butt every BUTT_TIME s, KINDS.butt a blow (a stake:
## Palisades.STAKE_HEALTH); it stops this far before the stakes.
const BUTT_TIME := 1.5
const BUTT_HIT := 0.35
const NOSE := 0.75
## So many butts a night and it has had enough of walls: it leaves whoever is
## behind one alone till the next night (a breach it still goes through).
## Nearer a stake than this (m) it stands on the wall's line: going round,
## it steps off it either way.
const HUG := 0.4
## Squeezed by the stakes, it slides along them so far (m) at a time.
const SLIDE := 1.2
## Homeward: this near home (m) it is there (its den may lie in rough ground).
const AT_HOME := 7.0
## Homeward and no nearer home for so long (s): it makes off elsewhere
## (_off_spot), out of sight.
const STUCK_HOME := 6.0
## Before that, after so long: over the rough ground (_over_spot).
const STUCK_OVER := 2.5
## In a raid it turns on a soldier this near (m) - in its way - unstruck.
const IN_WAY := 1.6
const ENOUGH := 8

## Thrown back by Land.ward: how long it is down, how fast it goes at first.
const THROWN_TIME := 0.75
const THROWN_SPEED := 8.0

## How hard they keep off each other (KINDS.room).
const PUSH := 1.6
const REPLAN := 0.6

enum St { SLEEP, STIR, RISE, ROAM, HUNT, GORE, WINDUP, CHARGE, WINDED, BUTT, FLEE, HOME, SETTLE, THROWN, HIDE, POTTER, WRECK }

## A raid: a blow to a building (BuildingDamage.strike; so much that a pack
## nobody minds wrecks one or two huts a night); how many go at one
## building at most; how far from the wall it stands; no longer than this on
## the way back (s); with nothing left to go at, how far round the fire it prowls.
const BLOW := 0.4
const RAID_BUTT := 0.75 # (to a stake)
const AT_ONE := 3
const STAND_OFF := 0.7
const BACK_BY := 45.0
## Every second one is out for the buildings: it minds people only this near
## (or who strike it), as long as there is one to break.
const BREAKER_SEES := 3.0
## While tents stand one in so many of a raid still hunts people (the rest
## see them only right by them).
const HUNTERS := 4
const ROUND := 25.0
const PROWL := Vector2(10.0, 20.0)

## One is up (`by`: who woke it, or null) - for a story.
signal woke(sett: Sett, by: Object)
## The last grown one of a colony is dead.
signal cleared(colony: Colony)
## One in a raid has struck a building.
signal battered(building: Object, at: Vector2)

var map: Land
var level: Chapter1
var _all: Array[Beast] = []
var _setts: Array[Sett] = []
var _colonies: Array[Colony] = []
var _sheets := {} # kind -> [sheet, eyes]
var _earth: ShaderMaterial
var _cry: AudioStreamPlayer3D
var _people := {}
var _raid_n := 0
var _no_round := false
## The one thinking now is still burnt by Land.ward: it keeps out.
var _shut := false
var _rng := RandomNumberGenerator.new()
static var _marks := {}


class Sett:
	var den := Vector2.ZERO
	## The grown ones; their young.
	var beasts: Array[Beast] = []
	var young: Array[Beast] = []
	var colony: Colony
	## In a colony: how many grown ones it has room for, of what size. Short of
	## them it gets one back each evening, as long as one of them lives.
	var room_for := 0
	## Its turns asleep: how long one is, where it is in it.
	var turn := 30.0
	var nap := 0.0
	## Evenings since it was wiped out.
	var empty := 0
	var size := ""
	## Up by night on its own (false: home, or woken by day).
	var abroad := false
	var goal := Vector2.INF
	var wait := 0.0
	## A raid's (raid()), else null.
	var raid: Raid


## A pack come for a settlement by night.
class Raid:
	var town: Settlement
	var from := Vector2.ZERO
	## The points it runs by on the way in.
	var way := PackedVector2Array()
	## On the way back; since when (s).
	var off := false
	var off_for := 0.0
	## How many blows buildings have had of it, how many stakes.
	var blows := 0
	var stakes := 0


class Colony:
	var at := Vector2.ZERO
	## How many are up by day; after how many evenings a sett wiped out is
	## lived in again (0: never). Until when the last one's way is (s).
	var up := 0
	var back := 0
	var young := 0
	var swap_in := 0.0
	## Along a road; how far the cry of one struck carries.
	var road := false
	var line := PackedVector2Array()
	var alarm := ALARM
	var night := false
	var setts: Array[Sett] = []
	## What it looks like on the ground (it stays when they are dead).
	var ground: MeshInstance3D

	## The grown ones alive.
	func beasts() -> Array[Beast]:
		var out: Array[Beast] = []
		for s in setts:
			out.append_array(s.beasts)
		return out


class Beast:
	var sett: Sett
	## One of KINDS.
	var k: Dictionary
	var small := false # (a young one)
	## A young one down the hole; who it was called after.
	var down := false
	var called: Object
	## A little behind the sett's turns (s).
	var late := 0.0
	var stay := 0.0
	var bout := INF
	var tired := 0.0
	var wait := 0.0
	## Runs for its goal, minding nobody (send()).
	var sent := false
	var bed := Vector2.ZERO
	var pos := Vector2.ZERO
	var root: Node3D
	var sprite: Sprite3D
	var eyes: Sprite3D
	var bar: Sprite3D
	var zz: Sprite3D
	var mark: Sprite3D
	var motion: FightMotion
	var state: int = St.SLEEP
	var t := 0.0
	var health := 0.0
	var unrest := 0.0
	## Seconds till it gets up (INF: not).
	var up_in := INF
	var prey: Object
	## In a raid: who struck it (the armed it keeps off else, _keeps_off).
	var foe: Object
	var alone := 0.0
	var look_in := 0.0
	var gore_in := 0.0
	var charge_in := 0.0
	var way := Vector2.RIGHT
	var gone := 0.0
	var hit := {}
	var struck := false
	var goal := Vector2.INF
	var path := PackedVector2Array()
	var path_i := 0
	var plan_in := 0.0
	## What it was at before it came to the wall; where it butts.
	var back: int = St.HUNT
	var wall := Vector2.ZERO
	## Homeward and shut in on rough ground: scrambling straight over it to
	## here (INF: not).
	var over := Vector2.INF
	var tried_over := false
	## Homeward: the nearest it got to home yet, how long (s) since.
	var home_d := INF
	var stuck := 0.0
	## Where it makes off to instead (INF: home).
	var off_to := Vector2.INF
	## Its way round palisades found none (_plan): it goes through.
	var walled := false
	var butts := 0
	## Thrown back by Land.ward: it keeps out so long; and the next point it
	## makes for on its way (round the circle, or the goal itself).
	var burnt := 0.0
	var aim := Vector2.ZERO
	var moving := false
	var pace := 0.0
	var step := 0.0
	var mark_t := 0.0
	## In a raid: which point of the way in it is at, the building it goes for
	## and where it stands at it.
	var leg := 0
	var breaker := false
	## In a raid: hunts whoever is out even while tents stand (one in
	## HUNTERS; the user, 2026-12-21: "Some still hunt").
	var hunter := false
	## A PlacedBuilding, or one of the hill's tents (HillTents.Tent).
	var work: Object
	var stand := Vector2.INF


# ---------------------------------------------------------------------------
# Setts
# ---------------------------------------------------------------------------

func setup(p_level: Chapter1) -> void:
	level = p_level
	map = p_level.map
	_rng.randomize()
	map.beasts().add(self)
	map.generated.connect(func(_s: Dictionary) -> void: clear())
	var con := get_node_or_null("/root/Console") as DevConsole
	if con:
		con.add_command("badgehorn", _cmd, "A sleeping sett of n Badgehorns (3) near the lord; colony: n setts (5) of them over an area. night / dusk / day: sets the clock. wake: all up. clear: all gone.",
			"badgehorn [n | colony [n] | night | dusk | day | wake | clear]", Callable(), self)


func clear() -> void:
	for b in _all:
		b.root.queue_free()
	for c in _colonies:
		if c.ground:
			c.ground.queue_free()
	_all.clear()
	_setts.clear()
	_colonies.clear()


## A sett of `n` round `den` (map position): asleep by day; by night soon up.
func add_sett(den: Vector2, n := 3, size := "small") -> Sett:
	var s := Sett.new()
	s.den = map.beast_paths().walkable_position(den)
	_setts.append(s)
	s.nap = _rng.randf() * s.turn
	for i in n:
		var r := 0.0 if n == 1 else 1.5 + 0.35 * maxi(0, n - 3)
		_bed(s, s.den + Vector2.from_angle(i * TAU / n + 0.5) * r, size)
	return s


## A sett of `n` up at `from`, running straight for `to` and minding nobody,
## till one is there, struck, or thrown back (Land.ward); then as any other.
func send(from: Vector2, to: Vector2, n := 2, size := "small") -> Sett:
	var s := add_sett(from, n, size)
	s.abroad = true
	s.goal = to
	for b in s.beasts:
		_go(b, St.ROAM)
		b.goal = to
		b.sent = true
	return s


## A pack of `n` up at `from`, off to `town` along `way` (map points): after
## anyone out it notices, else at the buildings no palisade keeps it from,
## else at the palisade, ENOUGH butts each. Till raid_off().
func raid(from: Vector2, way: PackedVector2Array, town: Settlement, n: int, size := "small") -> Sett:
	var s := add_sett(from, n, size)
	s.abroad = true
	s.raid = Raid.new()
	s.raid.town = town
	s.raid.from = s.den
	s.raid.way = way
	for i in s.beasts.size():
		var b := s.beasts[i]
		b.breaker = i % 2 == 1
		_raid_n += 1 # (counted over all of a night's packs)
		b.hunter = _raid_n % HUNTERS == 0
		_go(b, St.ROAM)
		b.goal = Vector2.INF
	return s


## Any pack out (a story's, sent) runs off to `to` (INF: where it came from):
## gone there, or on the way once out of sight (the caller's).
func leave(s: Sett, to := Vector2.INF) -> void:
	if s.raid == null:
		s.raid = Raid.new()
		s.raid.from = s.den
	for b in s.beasts:
		b.sent = false
	if to.is_finite():
		s.raid.from = to
	raid_off(s)


## A raid's pack turns round and runs back where it came from: gone there.
func raid_off(s: Sett) -> void:
	if s.raid == null or s.raid.off:
		return
	s.raid.off = true
	for b in s.beasts:
		b.work = null
		b.prey = null
		if b.state != St.THROWN:
			_go(b, St.ROAM)
		b.goal = Vector2.INF


## The sett is gone at once, with its young.
func drop(s: Sett) -> void:
	for b: Beast in s.beasts + s.young:
		_all.erase(b)
		b.root.queue_free()
	s.beasts.clear()
	s.young.clear()
	_setts.erase(s)
	if s.colony:
		s.colony.setts.erase(s)


func _bed(s: Sett, at: Vector2, size: String) -> Beast:
	var b := _new_beast(map.beast_paths().walkable_position(at), size)
	b.sett = s
	(s.young if b.small else s.beasts).append(b)
	return b


func setts() -> Array[Sett]:
	return _setts


func colonies() -> Array[Colony]:
	return _colonies


## The grown ones of a sett or a colony alive.
func beasts_of(o: Object) -> Array[Beast]:
	if o is Colony:
		return (o as Colony).beasts()
	return (o as Sett).beasts if o is Sett else ([] as Array[Beast])


## Many setts over a stretch of ground. `o`, all but `at` optional (COLONY):
##   at       the middle (map position)
##   reach    how far from it their dens lie (m)
##   setts, each, young   how many setts, grown ones and young in each
##   size     the grown ones' kind (KINDS; there is only "small")
##   across   [a, b]: a line over a way (a road between a cliff and water).
##            Beds are laid along it, on from both ends to where the open
##            ground ends, so that nobody crosses it without waking some: as
##            many as that takes, the other setts round about.
##   along    [p, q, ..]: a line along a road: the dens lie on both sides of it,
##            spread over its whole length (`at`, `reach` not needed)
##   alarm    how far one struck calls the others (ALARM; along a road less)
##            (their beds keep off the line itself: ROAD_CLEAR; they sleep
##            deep and lightly all in one rhythm: the moment to go is when
##            the z come up again)
##   up       how many are up by day, going from den to den
##   back     after how many evenings others move into a sett wiped out
##            (0: never; then the colony can be cleared for good)
##   no_dens  [[middle, radius], ..]: no den there
## Cleared (cleared()) is it once the grown ones are dead: the young run off.
func add_colony(o: Dictionary) -> Colony:
	var c := Colony.new()
	var g := map.beast_paths()
	var size := String(o.get("size", COLONY.size))
	var each := maxi(1, int(o.get("each", COLONY.each)))
	var young := int(o.get("young", COLONY.young))
	var many := int(o.get("setts", COLONY.setts))
	var reach := float(o.get("reach", COLONY.reach))
	var off: Array = o.get("no_dens", [])
	var along := PackedVector2Array(o.get("along", []))
	if not along.is_empty():
		along = LandGenerator._resample(along, 1.0)
	c.at = g.walkable_position(o.at if o.has("at") else along[along.size() / 2])
	c.road = not along.is_empty()
	c.line = along
	if c.road and not o.has("setts"):
		many = maxi(1, roundi(along.size() / ROAD_EVERY))
	c.up = int(o.get("up", 1 if c.road else COLONY.up))
	c.back = int(o.get("back", COLONY.back))
	c.young = young
	c.alarm = float(o.get("alarm", ROAD_ALARM if c.road else ALARM))
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(Vector2i(c.at * 4.0)) # (the same place, the same colony)
	var plan: Array = [] # [den, beds]
	if o.has("across"):
		var beds := _beds_across(o.across[0], o.across[1], rng)
		for i in range(0, beds.size(), each):
			var own := beds.slice(i, i + each)
			var mid := Vector2.ZERO
			for p in own:
				mid += p / own.size()
			plan.append([_den_by(mid, own, rng), own])
	for i in (many if not along.is_empty() else 0):
		var m := (along.size() - 1) * (i + 0.5) / many
		for tries in 80:
			var j := clampi(roundi(m + rng.randf_range(-1.0, 1.0) * (1.0 + tries * 0.05)), 1, along.size() - 2)
			var side := (along[j + 1] - along[j - 1]).normalized().orthogonal() * (1.0 if (i + tries / 40) % 2 == 0 else -1.0)
			var p := along[j] + side * rng.randf_range(ROAD_OFF.x, ROAD_OFF.y)
			if _room_at(p, 1.5 if tries < 60 else 0.8) and _level_with(along[j], p):
				plan.append([p, PackedVector2Array()])
				break
	for tries in (600 if along.is_empty() else 0):
		if plan.size() >= many:
			break
		var p := c.at + Vector2.from_angle(rng.randf() * TAU) * reach * sqrt(rng.randf()) \
			* (1.0 + maxf(0.0, tries - 300.0) / 300.0) # (no room: farther out)
		var apart := DENS_APART * (1.0 - 0.45 * tries / 600.0)
		if _room_at(p, 1.5) and _level_with(c.at, p) \
				and plan.all(func(q: Array) -> bool: return (q[0] as Vector2).distance_to(p) > apart) \
				and off.all(func(q: Array) -> bool: return (q[0] as Vector2).distance_to(p) > float(q[1])):
			plan.append([p, PackedVector2Array()])
	var dug := PackedVector3Array() # den or scrape: x, z, 0 / 1
	for it: Array in plan:
		var s := Sett.new()
		s.den = it[0]
		s.colony = c
		s.room_for = each
		s.nap = _rng.randf() * s.turn
		s.size = size
		c.setts.append(s)
		_setts.append(s)
		dug.append(Vector3(s.den.x, s.den.y, 0))
		var taken: PackedVector2Array = (it[1] as PackedVector2Array).duplicate()
		for p in taken:
			_bed(s, p, size)
		for i in each - taken.size():
			var p := _lie_at(s.den, ROAD_BED if c.road else BED, float(KINDS[size].room) * (1.0 if c.road else 1.25), taken, rng, along)
			taken.append(p)
			_bed(s, p, size)
		for i in young:
			var p := _lie_at(s.den, Vector2(1.2, 2.2), 0.9, taken, rng, along)
			taken.append(p)
			_bed(s, p, "young")
		for i in rng.randi_range(1, 3):
			var p := s.den + Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(2.2, 4.5)
			if _room_at(p, 0.6) and Array(taken).all(func(q: Vector2) -> bool: return q.distance_to(p) > 1.0):
				dug.append(Vector3(p.x, p.y, 1))
	_colonies.append(c)
	c.ground = _dig(c, dug)
	return c


## Beds along the line a - b (and on to where the open ground ends), so that
## every open spot of it is within COVER of one.
func _beds_across(a: Vector2, b: Vector2, rng: RandomNumberGenerator) -> PackedVector2Array:
	const STEP := 0.25
	const ON := 20.0
	var d := (b - a).normalized()
	for i in int(ON / STEP):
		if not _free(a - d * STEP):
			break
		a -= d * STEP
	for i in int(ON / STEP):
		if not _free(b + d * STEP):
			break
		b += d * STEP
	var out := PackedVector2Array()
	var n := ceili(a.distance_to(b) / STEP)
	for i in n + 1:
		var p := a.lerp(b, float(i) / n)
		if not _free(p) or (not out.is_empty() and out[-1].distance_to(p) <= COVER):
			continue
		# The farthest on that still covers this one, a little off the line.
		var bed := p
		for j in range(int(COVER * 0.9 / STEP), 0, -1):
			var q := p + d * minf(j * STEP, p.distance_to(b))
			if _free(q) and _clear(p, q):
				bed = q
				var o := q + d.orthogonal() * rng.randf_range(-0.8, 0.8)
				if _free(o) and o.distance_to(p) < COVER:
					bed = o
				break
		out.append(bed)
	return out


## A den beside the beds `own`, near `mid`.
func _den_by(mid: Vector2, own: PackedVector2Array, rng: RandomNumberGenerator) -> Vector2:
	for i in 80:
		var p := mid + Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(0.0, 2.0 + i * 0.06)
		if _room_at(p, 1.3 if i < 60 else 0.5) and Array(own).all(func(q: Vector2) -> bool: return q.distance_to(p) > 1.5):
			return p
	return map.beast_paths().walkable_position(mid)


func _lie_at(den: Vector2, r: Vector2, room: float, taken: PackedVector2Array, rng: RandomNumberGenerator, road := PackedVector2Array()) -> Vector2:
	for i in 60:
		var p := den + Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(r.x, r.y)
		if _room_at(p, 0.4) and _clear(den, p) and absf(map.generator.walk_at(den) - map.generator.walk_at(p)) < LEVEL and Array(taken).all(func(q: Vector2) -> bool: return q.distance_to(p) > room) \
				and Array(road).all(func(q: Vector2) -> bool: return q.distance_to(p) > ROAD_CLEAR):
			return p
	return map.beast_paths().walkable_position(den + Vector2.from_angle(rng.randf() * TAU) * r.x)


## On the same level, and not much of a way round on foot?
func _level_with(a: Vector2, b: Vector2) -> bool:
	if absf(map.generator.walk_at(a) - map.generator.walk_at(b)) > LEVEL:
		return false
	var way := map.beast_paths().path(a, b)
	if way.is_empty() or way[-1].distance_to(b) > 1.0:
		return a.distance_to(b) < 0.5
	var long := a.distance_to(way[0])
	for i in way.size() - 1:
		long += way[i].distance_to(way[i + 1])
	return long < a.distance_to(b) * 1.5 + 3.0


## Open ground all round `p`, `r` wide?
func _room_at(p: Vector2, r: float) -> bool:
	if not _free(p):
		return false
	for i in 8:
		if not _free(p + Vector2.from_angle(i * TAU / 8.0) * r):
			return false
	return true


## Whether someone gets from `a` to `b` without coming within WAKE of a
## sleeping one (a check for laying a colony across a way: slow).
func way_past(a: Vector2, b: Vector2, most := 120.0) -> bool:
	const STEP := 0.5
	var goal := Vector2i((b / STEP).round())
	var start := Vector2i((a / STEP).round())
	var mid := (a + b) * 0.5
	var seen := {start: true}
	var open: Array[Vector2i] = [start]
	while not open.is_empty():
		var at: Vector2i = open.pop_back()
		if (at - goal).length() < 4.0:
			return true
		for n: Vector2i in [Vector2i.RIGHT, Vector2i.LEFT, Vector2i.UP, Vector2i.DOWN]:
			var q := at + n
			if seen.has(q):
				continue
			seen[q] = true
			var p := Vector2(q) * STEP
			if p.distance_to(mid) < most and _free(p) and _all.all(func(o: Beast) -> bool: return o.bed.distance_to(p) > WAKE * float(o.k.ear)):
				open.append(q)
	return false


func _cmd(a: PackedStringArray) -> String:
	var what := a[0] if not a.is_empty() else "3"
	match what:
		"night":
			level.day_night.time_of_day = 0.85
			return "Night."
		"dusk":
			level.day_night.time_of_day = DUSK - 0.02
			return "Dusk: they get up soon."
		"day":
			level.day_night.time_of_day = 0.4
			return "Day: they go home."
		"wake":
			for b in _all:
				_wake(b, null)
			return "%d up." % _all.size()
		"clear":
			clear()
			return "Gone."
	if what == "colony":
		var many := 5
		for w in a:
			if w.is_valid_int():
				many = clampi(int(w), 1, 12)
		var c := add_colony({"at": level._open_spot(level.player.map_position(), 22.0), "setts": many})
		return "%d setts, %d grown ones." % [c.setts.size(), c.beasts().size()]
	if not what.is_valid_int():
		return "Not a number: %s" % what
	var n := clampi(int(what), 1, 12)
	var at := level._open_spot(level.player.map_position(), 11.0)
	add_sett(at, n)
	var ear := float(KINDS.small.ear)
	return "%d asleep. They stir within %.1f m and are up within %.1f m." % [n, STIR * ear, WAKE * ear]


# ---------------------------------------------------------------------------
# For those who fight them (beasts.gd)
# ---------------------------------------------------------------------------

func owns(o: Object) -> bool:
	return o is Beast


func alive(o: Object) -> bool:
	return o is Beast and _all.has(o) and not (o as Beast).down


func fighters() -> Array:
	return _all.filter(func(b: Beast) -> bool:
		return b.state in [St.HUNT, St.GORE, St.WINDUP, St.CHARGE, St.WINDED, St.BUTT] and b.prey != null \
			or b.sett.raid != null and b.state in [St.WRECK, St.BUTT])


## Those out hunting by night, after nobody yet (Beasts.threat_near).
func prowlers() -> Array:
	return _all.filter(func(b: Beast) -> bool: return b.state == St.ROAM and not b.down)


## Those of a night raid (raid()) at someone or at a building - not those
## still held off by a palisade.
func raiders() -> Array:
	return fighters().filter(func(b: Beast) -> bool: return b.sett.raid != null and b.state != St.BUTT)


func body_position(o: Object) -> Vector3:
	var b := o as Beast
	return b.root.position + Vector3.UP * float(b.k.body) * CameraController.SPRITE_PIXEL


func girth(o: Object) -> float:
	return (o as Beast).k.girth


func pick(p: Vector2, cam: Camera3D) -> Object:
	var list := _all.filter(func(b: Beast) -> bool: return b.root.visible)
	var i := UnitPicking.nearest(p, list.map(func(b: Beast) -> Sprite3D: return b.sprite), cam)
	return list[i] if i >= 0 else null


func hurt(o: Object, amount: float, from: Vector2, by: Object = null) -> void:
	var b := o as Beast
	if not alive(b):
		return
	b.health -= amount
	_shut = b.burnt > 0.0
	var cam := get_viewport().get_camera_3d()
	var dir := b.pos - from
	b.motion.hit(dir, cam)
	var fx := map.spearmen().fx
	fx.blood(b.root.position, dir)
	if by != null:
		map.spearmen()._impact(by, b.sprite, b.health <= 0.0)
	if b.health <= 0.0:
		_shut = false
		_die(b, dir)
		return
	_call(b, by)
	if b.sett.raid and by != null:
		b.foe = by
		b.look_in = 0.0
	if b.state in [St.SLEEP, St.STIR, St.SETTLE, St.POTTER]:
		_wake(b, by)
	elif b.small:
		pass
	elif _can_reach(by):
		b.prey = by
		b.alone = 0.0
		if b.state in [St.ROAM, St.HOME]:
			if b.state == St.HOME and b.sett.colony and b.sett.colony.road:
				b.bout = BOUT.y # (gone after: it turns on him once more)
			_go(b, St.HUNT)
	if not b.small and not _can_reach(by) and not _prey_ok(b) and b.state != St.FLEE:
		# Shot from where it can't get at them: away from there.
		b.up_in = INF
		_go(b, St.FLEE)
		b.goal = map.beast_paths().walkable_position(b.pos + dir.normalized() * 14.0)
		b.plan_in = 0.0
	_shut = false


## One struck cries: the colony's setts round about get up, after whoever did it.
func _call(b: Beast, by: Object) -> void:
	if b.sett.colony == null:
		return
	for s in b.sett.colony.setts:
		if s == b.sett or s.den.distance_to(b.pos) > b.sett.colony.alarm:
			continue
		for o in s.beasts:
			if o.state == St.POTTER:
				_wake(o, by if by != null else b.prey)
			elif o.state in [St.SLEEP, St.STIR] and o.up_in > CALLED.y:
				o.up_in = _rng.randf_range(CALLED.x, CALLED.y)
				o.called = by if by != null else b.prey


func _die(b: Beast, dir: Vector2) -> void:
	_call(b, null)
	_all.erase(b)
	b.sett.beasts.erase(b)
	b.sett.young.erase(b)
	var c := b.sett.colony
	if b.sett.beasts.is_empty() and _setts.has(b.sett):
		_setts.erase(b.sett)
		for y in b.sett.young: # (down for good)
			if y.state != St.HIDE:
				_go(y, St.HIDE)
		if c and c.beasts().is_empty():
			cleared.emit(c)
	b.sprite.frame = Row.DOWN * COLS
	map.spearmen().fx.fall(b.sprite, Row.DOWN * COLS + 1, dir)
	_sound(b, 0.45)
	b.root.queue_free()


# ---------------------------------------------------------------------------
# Behaviour
# ---------------------------------------------------------------------------

func _process(delta: float) -> void:
	if (_all.is_empty() and _colonies.is_empty()) or level == null or level.day_night == null:
		return
	_people = map.beasts().people()
	var now := level.day_night.time_of_day
	var night := now >= DUSK or now < DAWN
	for c in _colonies:
		_colony_tick(c, night, delta)
	for s in _setts:
		_sett_tick(s, night, delta)
	var cam := get_viewport().get_camera_3d()
	for b: Beast in _all.duplicate():
		b.t += delta
		b.gore_in -= delta
		b.charge_in -= delta
		b.look_in -= delta
		b.plan_in -= delta
		b.moving = false
		b.burnt = maxf(b.burnt - delta, 0.0)
		b.bout -= delta
		b.tired -= delta
		# (Homeward it keeps out of the circle for good, else it would run
		# through it, be thrown back and never get home: 2026-12-22.)
		_shut = b.burnt > 0.0 or (b.sett.raid != null and b.sett.raid.off)
		if b.over.is_finite() and b.state != St.THROWN:
			_scramble(b, delta)
		else:
			_think(b, night, delta)
			_separate(b, delta)
		if not _shut and map.ward.has(b.pos, map.ward.DEEP) and b.state != St.THROWN:
			_throw_back(b)
		_shut = false
		_draw(b, delta, cam)


func _sett_tick(s: Sett, night: bool, delta: float) -> void:
	if s.raid:
		_raid_tick(s, delta)
		return
	var c := s.colony
	if c and c.road and c.setts[0] != s: # (along a road all in one rhythm)
		s.nap = c.setts[0].nap
		s.turn = c.setts[0].turn
	else:
		s.nap += delta
	if s.nap >= s.turn:
		s.nap = 0.0
		s.turn = _rng.randf_range(TURN.x, TURN.y)
	if night and not s.abroad:
		s.abroad = true
		s.wait = SPREAD + 2.0
		s.goal = s.den
		if not s.beasts.is_empty() and s.beasts.size() < s.room_for:
			_move_in(s, s.size)
		for b in s.beasts:
			b.butts = 0
			if b.state in [St.SLEEP, St.STIR] and b.up_in == INF:
				b.up_in = _rng.randf() * SPREAD
	elif not night and s.abroad:
		s.abroad = false
		for b in s.beasts:
			if b.state == St.ROAM:
				_home(b)
	if not s.abroad:
		return
	# Roaming together: the next way once those roaming are there.
	s.wait -= delta
	var about := s.beasts.filter(func(b: Beast) -> bool: return b.state == St.ROAM)
	if s.wait > 0.0 or about.is_empty():
		return
	if about.all(func(b: Beast) -> bool: return b.goal == Vector2.INF):
		s.wait = _rng.randf_range(ROAM_WAIT.x, ROAM_WAIT.y)
		s.goal = _roam_goal(s, about[0])
		for b: Beast in about:
			b.goal = map.beast_paths().walkable_position(s.goal + Vector2.from_angle(_rng.randf() * TAU) * 1.8)
			b.plan_in = 0.0


## A raid: each one's next goal, once it has none.
func _raid_tick(s: Sett, delta: float) -> void:
	var raid := s.raid
	if raid.off:
		raid.off_for += delta
		for b: Beast in s.beasts.duplicate():
			# Gone home. Getting no nearer it: off away from the village, gone
			# out of sight; stuck past BACK_BY: gone, unseen.
			var to := b.off_to if b.off_to != Vector2.INF else raid.from
			var d := b.pos.distance_to(to)
			if d < b.home_d - 0.5 or d < AT_HOME:
				b.home_d = minf(b.home_d, d)
				b.stuck = 0.0
			elif b.state == St.ROAM: # (thrown back or fleeing the circle: not stuck)
				b.stuck += delta
			if b.stuck > STUCK_OVER and not b.tried_over:
				b.tried_over = true
				b.over = _over_spot(b, to)
			if b.stuck > STUCK_HOME:
				b.tried_over = false
				b.off_to = _off_spot(b)
				b.home_d = INF
				b.stuck = 0.0
				if b.state == St.ROAM:
					b.goal = Vector2.INF
			var there := b.state == St.ROAM and d < AT_HOME
			if (there or raid.off_for > BACK_BY) and not _in_view(b.pos):
				_all.erase(b)
				s.beasts.erase(b)
				b.root.queue_free()
		if s.beasts.is_empty():
			_setts.erase(s)
			return
	for b in s.beasts:
		if b.state != St.ROAM or b.goal != Vector2.INF:
			continue
		b.wait -= delta
		if b.wait > 0.0:
			continue
		b.plan_in = 0.0
		if raid.off:
			b.goal = b.off_to if b.off_to != Vector2.INF else raid.from
			b.wait = 1.0
		elif b.leg < raid.way.size():
			b.goal = map.beast_paths().walkable_position(raid.way[b.leg] + Vector2.from_angle(_rng.randf() * TAU) * 1.5)
			b.leg += 1
		elif _pick_work(b):
			if b.pos.distance_to(b.stand) < 0.8:
				_go(b, St.WRECK)
			else:
				b.goal = b.stand
				b.wait = 0.4 # (no way on: not at it every frame)
		else:
			b.goal = _prowl_goal(b)
			b.wait = _rng.randf_range(0.5, 1.5)


## What it goes for: standing tents first (the user, 2026-12-21: "badgehorns
## should really target the tents instead of running into the circle"), then
## buildings. Of those the one it is at, else the nearest no wall keeps it
## from, with room at it; else (its butts not all spent) the nearest behind
## the wall. False: none.
func _pick_work(b: Beast) -> bool:
	var tents := _standing_tents()
	if b.work and _can_batter(b.work) and _open_way(b.pos, b.stand) and (tents.is_empty() or tents.has(b.work)):
		return true
	b.work = null
	if _pick_from(b, tents):
		return true
	var list: Array = [] # (untyped: buildings)
	list.append_array(b.sett.raid.town.buildings().filter(_can_batter))
	return _pick_from(b, list)


## The hill's tents still standing (none: empty).
func _standing_tents() -> Array:
	var out: Array = [] # (untyped: `has` a building on it is no error)
	var tents := _tents()
	if tents:
		out.append_array((tents.call("targets") as Array).filter(_can_batter))
	return out


func _pick_from(b: Beast, list: Array) -> bool:
	var from := b.pos
	list.sort_custom(func(x: Object, y: Object) -> bool: return _mid(x).distance_to(from) < _mid(y).distance_to(from))
	for w: Object in list:
		if _all.filter(func(o: Beast) -> bool: return o != b and o.work == w).size() >= AT_ONE:
			continue
		var at := _stand_by(w, b)
		if at != Vector2.INF and _open_way(b.pos, at):
			b.work = w
			b.stand = at
			return true
	if b.butts < ENOUGH:
		for w: Object in list:
			var at := _stand_by(w, b)
			if at != Vector2.INF and not _open_way(b.pos, at):
				b.work = w
				b.stand = at
				return true
	return false


func _can_batter(w: Object) -> bool:
	if w is PlacedBuilding:
		return map.damage.can_strike(w) and not (w as PlacedBuilding).footprint.is_empty()
	var tents := _tents()
	return w != null and tents != null and tents.call("can_strike", w)


## The hill's tents (hill_tents.gd: the Quarry chat's), or null: struck down
## like buildings (the user, 2026-12-21: a broken tent stays down).
func _tents() -> Node:
	return map.get_node_or_null("ThreePlaces/HillTents")


static func _mid(w: Object) -> Vector2:
	if not w is PlacedBuilding:
		return w.get("mid")
	var fp: PackedVector2Array = w.get("footprint")
	var m := Vector2.ZERO
	for p in fp:
		m += p / fp.size()
	return m


## A free spot at its wall, the nearest to b that no other one has.
func _stand_by(w: Object, b: Beast) -> Vector2:
	var best := Vector2.INF
	var mid := _mid(w)
	var fp: PackedVector2Array = w.get("footprint")
	for i in fp.size():
		var p := fp[i]
		var q := fp[(i + 1) % fp.size()]
		for k in 3:
			var on := p.lerp(q, (k + 0.5) / 3.0)
			var at := map.beast_paths().walkable_position(on + (on - mid).normalized() * STAND_OFF)
			if at.distance_to(on) > 2.0 or map.ward.has(at) or _all.any(func(o: Beast) -> bool: return o != b and o.work == w and o.stand.distance_to(at) < 0.9):
				continue
			if best == Vector2.INF or at.distance_squared_to(b.pos) < best.distance_squared_to(b.pos):
				best = at
	return best


## A way from a to b that no palisade stands across (and not a long one round).
func _open_way(a: Vector2, b: Vector2) -> bool:
	if a.distance_to(b) < 1.5: # (too near for a path)
		return not map.village().palisades.bars(a, b)
	var way := map.beast_paths(false).path(a, b)
	if way.is_empty() or way[way.size() - 1].distance_to(b) > 1.5:
		return false
	var long := a.distance_to(way[0])
	for i in range(1, way.size()):
		long += way[i].distance_to(way[i - 1])
	return long < a.distance_to(b) + ROUND


## The nearest open ground with a clear way on to `to`, straight from where it
## stands, neither through the circle nor over a palisade (INF: none).
func _over_spot(b: Beast, to: Vector2) -> Vector2:
	var out: Vector2 = map.ward.away(b.pos) if map.ward.near(b.pos, 8.0) else (to - b.pos).normalized()
	for r: float in [2.0, 4.0, 6.0, 9.0, 12.0]:
		for turn: float in [0.0, 0.5, -0.5, 1.0, -1.0, 1.5, -1.5]:
			var p := map.beast_paths(false).walkable_position(b.pos + out.rotated(turn) * r)
			if p.distance_to(b.pos) < 1.0 or p.distance_to(b.pos) > r + 2.0 or map.ward.near(p, 1.0) \
					or map.ward.between(b.pos, p) or _crosses_wall(b.pos, p):
				continue
			var way := _plan(p, to, true)
			if not _no_round and not way.is_empty() and not _through_ward(way):
				return p
	return Vector2.INF


func _scramble(b: Beast, delta: float) -> void:
	var d := b.over - b.pos
	_face(b, d)
	b.pos += d.limit_length(float(b.k.run) * 0.7 * delta)
	b.moving = true
	b.pace = float(b.k.run)
	if d.length() < 0.3:
		b.over = Vector2.INF
		b.stuck = 0.0
		b.plan_in = 0.0
		_go(b, St.ROAM)
		b.goal = Vector2.INF


## Homeward and no nearer home: a spot off away from the village (and the
## circle) it can get to without breaking through, out where nobody sees.
func _off_spot(b: Beast) -> Vector2:
	# (No town: a pack only sent (leave), off from the circle.)
	var mid: Vector2 = b.sett.raid.town.spawn_pos if b.sett.raid.town else map.ward.middle
	var out := (b.pos - mid).normalized()
	for r: float in [34.0, 42.0, 50.0]:
		for turn: float in [0.0, 0.5, -0.5, 1.0, -1.0, 1.5, -1.5]:
			var p := map.beast_paths(false).walkable_position(mid + out.rotated(turn) * r)
			if map.ward.near(p, 2.0) or _in_view(p):
				continue
			var way := _plan(b.pos, p, true)
			if not _no_round and not way.is_empty():
				return p
	return b.sett.raid.from


## Seen just now: in the fog's open ground (FogOfWar.seen) and on screen.
func _in_view(p: Vector2) -> bool:
	var fog := map.get_node_or_null("FogOfWar")
	if fog and not fog.call("seen", p):
		return false
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return false
	var at := Vector3(p.x, map.generator.surface_at(p), p.y)
	return not cam.is_position_behind(at) and get_viewport().get_visible_rect().grow(40.0).has_point(cam.unproject_position(at))


## Nothing to go at: round about the village, this side of the wall.
func _prowl_goal(b: Beast) -> Vector2:
	var mid := b.sett.raid.town.spawn_pos
	for i in 8:
		var p := map.beast_paths().walkable_position(mid + Vector2.from_angle(_rng.randf() * TAU) * _rng.randf_range(PROWL.x, PROWL.y))
		if _open_way(b.pos, p):
			return p
	return b.pos


## At a building: butts it, again and again (between them it looks for people).
func _wreck(b: Beast) -> void:
	if not _can_batter(b.work):
		b.work = null
		_go(b, St.ROAM)
		b.goal = Vector2.INF
		return
	var mid := _mid(b.work)
	_face(b, mid - b.pos)
	b.motion.strike(mid - b.pos, b.t / BUTT_HIT, get_viewport().get_camera_3d())
	if not b.struck and b.t >= BUTT_HIT:
		b.struck = true
		b.sett.raid.blows += 1
		if b.work is PlacedBuilding:
			map.damage.strike(b.work, BLOW, b.pos)
		else:
			_tents().call("strike", b.work, BLOW, b.pos)
		var at := b.pos + (mid - b.pos).limit_length(NOSE)
		_thud(b, at)
		battered.emit(b.work, at)
	if b.t >= BUTT_TIME:
		_go(b, St.ROAM)
		b.goal = Vector2.INF
		b.wait = 0.0


## One more up out of the hole, to a bed of its own.
func _move_in(s: Sett, size: String) -> void:
	var taken := PackedVector2Array()
	for o: Beast in s.beasts + s.young:
		taken.append(o.bed)
	var b := _bed(s, s.den, size)
	var road := s.colony.line if s.colony else PackedVector2Array()
	b.bed = _lie_at(s.den, BED if road.is_empty() else ROAD_BED, float(b.k.room), taken, _rng, road)
	_home(b)


## A colony: who is up by day; and others moving into setts wiped out.
func _colony_tick(c: Colony, night: bool, delta: float) -> void:
	if night != c.night:
		c.night = night
		if night and c.back > 0:
			for s in c.setts:
				s.empty = s.empty + 1 if s.beasts.is_empty() else 0
	for s in c.setts:
		if c.back > 0 and s.beasts.is_empty() and s.empty >= c.back \
				and _people.values().all(func(p: Vector2) -> bool: return p.distance_to(s.den) > ALONE):
			s.empty = 0
			if not _setts.has(s):
				_setts.append(s)
			s.abroad = true # (one this evening)
			_move_in(s, s.size)
			for i in c.young - s.young.size():
				_move_in(s, "young")
	if night:
		return
	c.swap_in -= delta
	if c.swap_in > 0.0:
		return
	c.swap_in = 1.0
	var all := c.beasts()
	if all.filter(func(b: Beast) -> bool: return b.state == St.POTTER).size() >= mini(c.up, all.size() / 3) \
			or all.any(func(b: Beast) -> bool: return b.prey != null):
		return
	var idle := all.filter(func(b: Beast) -> bool: return b.state == St.SLEEP and b.unrest <= 0.0)
	if not idle.is_empty():
		var b: Beast = idle[_rng.randi() % idle.size()]
		_go(b, St.POTTER)
		b.stay = _rng.randf_range(POTTER_TIME.x, POTTER_TIME.y)
		b.goal = Vector2.INF


## Up by day: from den to den, till it has had enough. It minds people much
## as one lying lightly does, only sooner.
func _potter(b: Beast, delta: float) -> void:
	var d := _sense(b, delta, WAKE * float(b.k.ear), POTTER_UNREST)
	if b.unrest >= 1.0 or d <= WAKE * float(b.k.ear):
		_wake(b, _nearest(b))
		return
	if d < INF:
		_face(b, (_people[_nearest(b)] as Vector2) - b.pos) # (stands and stares)
		return
	b.wait -= delta
	if b.goal == Vector2.INF:
		if b.t > b.stay:
			_home(b)
		elif b.wait <= 0.0:
			var all := b.sett.colony.setts
			var s: Sett = all[_rng.randi() % all.size()]
			b.goal = _lie_at(s.den, Vector2(1.5, 3.5), 0.0, PackedVector2Array(), _rng)
			b.plan_in = 0.0
	elif _walk(b, b.goal, POTTER_PACE, delta):
		b.goal = Vector2.INF
		b.wait = _rng.randf_range(POTTER_WAIT.x, POTTER_WAIT.y)


## Somewhere round the den it can walk to without breaking a wall.
func _roam_goal(s: Sett, b: Beast) -> Vector2:
	for i in 6:
		var p := s.den + Vector2.from_angle(_rng.randf() * TAU) * float(b.k.roam) * sqrt(_rng.randf_range(0.1, 1.0))
		var q := map.beast_paths().walkable_position(p)
		if q.distance_to(p) < 1.5 and not map.village().palisades.bars(b.pos, q):
			return q
	return s.den


func _go(b: Beast, st: int) -> void:
	if st != St.ROAM:
		b.sent = false
	b.state = st
	b.t = 0.0
	b.struck = false


func _home(b: Beast) -> void:
	b.prey = null
	_go(b, St.HOME)
	b.goal = b.bed
	b.plan_in = 0.0


## Nobody left to go for: on roaming, or home.
func _let_be(b: Beast) -> void:
	b.prey = null
	if b.sett.abroad:
		_go(b, St.ROAM)
		b.goal = Vector2.INF
	else:
		_home(b)


## Up: it cries, and the rest of the sett after it.
func _wake(b: Beast, by: Object) -> void:
	if b.state not in [St.SLEEP, St.STIR, St.SETTLE, St.POTTER]:
		return
	_go(b, St.HIDE if b.small else (St.HUNT if b.state == St.POTTER else St.RISE))
	b.up_in = INF
	b.bout = _rng.randf_range(BOUT.x, BOUT.y) + 0.9 if b.sett.colony and b.sett.colony.road and not b.sett.abroad else INF
	b.called = null
	b.unrest = 0.0
	b.alone = 0.0
	b.gore_in = 0.2
	b.charge_in = _rng.randf_range(0.3, 2.5)
	b.prey = by if _can_reach(by) else null
	b.mark_t = 1.0
	_sound(b, 0.6)
	woke.emit(b.sett, by)
	for o: Beast in b.sett.beasts + b.sett.young:
		if o.state in [St.SLEEP, St.STIR] and o.up_in > FOLLOW_UP.y:
			o.up_in = _rng.randf_range(FOLLOW_UP.x, FOLLOW_UP.y)


func _think(b: Beast, night: bool, delta: float) -> void:
	match b.state:
		St.SLEEP, St.STIR:
			_rest(b, delta)
		St.RISE:
			if b.t >= (ROAD_RISE if b.sett.colony and b.sett.colony.road else RISE_TIME):
				if _look(b) or not night:
					_go(b, St.HUNT)
				else:
					_let_be(b)
		St.ROAM:
			if not b.sent and not (b.sett.raid and b.sett.raid.off) and _look(b):
				b.mark_t = 1.0
				_sound(b, 0.6)
				_go(b, St.HUNT)
				for o in b.sett.beasts: # (they hunt together)
					if o.state == St.ROAM and not o.breaker:
						o.prey = b.prey
						_go(o, St.HUNT)
			elif b.goal != Vector2.INF and _walk(b, b.goal, b.k.run if b.sent or b.sett.raid else WALK, delta):
				b.goal = Vector2.INF
				for o in (b.sett.beasts if b.sent else [] as Array[Beast]): # (one is there)
					o.sent = false
			elif b.goal == Vector2.INF and b.t > 1.0 and _shut and map.ward.near(b.pos, 4.0):
				_turn_tail(b)
		St.HUNT:
			_hunt(b, delta)
		St.GORE:
			_gore(b)
		St.WINDUP:
			if _people.has(b.prey) and b.t < WINDUP * 0.6:
				b.way = ((_people[b.prey] as Vector2) - b.pos).normalized() # (then the way is set)
			_face(b, b.way)
			if b.t >= WINDUP:
				_go(b, St.CHARGE)
				b.gone = 0.0
				b.hit.clear()
				_sound(b, 0.7)
		St.CHARGE:
			_charge(b, delta)
		St.WINDED:
			if b.t >= WINDED:
				_go(b, St.HUNT)
		St.BUTT:
			_butt(b)
		St.WRECK:
			if _look(b):
				_go(b, St.HUNT)
			else:
				_wreck(b)
		St.FLEE:
			if _walk(b, b.goal, b.k.run, delta) or b.t > 8.0:
				_let_be(b)
		St.HIDE:
			_hide(b, delta)
		St.POTTER:
			if night:
				_let_be(b)
			else:
				_potter(b, delta)
		St.THROWN:
			var to := b.pos + b.way * THROWN_SPEED * delta * maxf(1.0 - b.t / (THROWN_TIME * 0.6), 0.0)
			if _free(to) and not map.village().palisades.bars(b.pos, to):
				b.pos = to
			if b.t >= THROWN_TIME:
				_turn_tail(b)
		St.HOME:
			b.prey = null
			if not b.small and b.tired <= 0.0 and _look(b, WAKE + 1.0):
				_go(b, St.HUNT)
			elif b.sett.abroad and not b.small:
				_go(b, St.ROAM)
				b.goal = Vector2.INF
			elif _walk(b, b.goal, TROT, delta) or b.t > 60.0:
				_go(b, St.SETTLE)
		St.SETTLE:
			if b.t >= 1.2:
				_go(b, St.SLEEP)
				b.unrest = 0.3 # (a light sleep at first)


## A young one: down the hole, and out again once all is calm.
func _hide(b: Beast, delta: float) -> void:
	if not b.down:
		if _walk(b, b.sett.den, b.k.run, delta) or b.pos.distance_to(b.sett.den) < 0.5 or b.t > 15.0:
			b.down = true
			b.t = 0.0
		return
	if not _setts.has(b.sett):
		b.sett.young.erase(b)
		_all.erase(b)
		b.root.queue_free()
		return
	for k: Object in _people:
		if (_people[k] as Vector2).distance_to(b.sett.den) < STIR + 4.0:
			b.t = 0.0
	if b.sett.beasts.any(func(o: Beast) -> bool: return o.prey != null):
		b.t = 0.0
	if b.t > OUT_AGAIN:
		b.down = false
		b.pos = b.sett.den
		_home(b)


## How far off it hears people just now.
func _hears(b: Beast) -> float:
	return (DEEP_STIR if _deep(b) else STIR * (ROAD_EAR if b.sett.colony and b.sett.colony.road else 1.0)) * float(b.k.ear)


## The nearest it can get at that it hears, or null.
func _nearest(b: Beast) -> Object:
	var who: Object = null
	var d := _hears(b)
	for k: Object in _people:
		var e := (_people[k] as Vector2).distance_to(b.pos)
		if e < d and _can_reach(k):
			d = e
			who = k
	return who


## Someone near makes it uneasy (`much` times as fast). How near he is.
func _sense(b: Beast, delta: float, wake: float, much: float) -> float:
	var who := _nearest(b)
	if who == null:
		b.unrest = maxf(b.unrest - CALM * delta, 0.0)
		return INF
	var d := (_people[who] as Vector2).distance_to(b.pos)
	var close := clampf((_hears(b) - d) / (_hears(b) - wake), 0.0, 1.0)
	if b.sett.colony and b.sett.colony.road: # (hardly at the edge: room to wait)
		b.unrest += delta * much * UNREST.y * close * close
	else:
		b.unrest += delta * much * lerpf(UNREST.x, UNREST.y, close)
	return d


## Deep asleep just now?
func _deep(b: Beast) -> bool:
	return b.state in [St.SLEEP, St.STIR] and (b.tired > 0.0 or fposmod(b.sett.nap - b.late, b.sett.turn) < b.sett.turn * DEEP_SHARE)


## Asleep or stirring: who comes near?
func _rest(b: Beast, delta: float) -> void:
	b.health = minf(b.k.health, b.health + HEAL * delta)
	b.up_in -= delta
	if b.up_in <= 0.0:
		var who := _nearest(b)
		_wake(b, who if who != null or b.called == null or not is_instance_valid(b.called) else b.called)
		return
	var deep := _deep(b)
	var wake := (DEEP if deep else WAKE) * float(b.k.ear)
	var d := _sense(b, delta, wake, DEEP_UNREST if deep else (ROAD_UNREST if b.sett.colony and b.sett.colony.road else 1.0))
	if d <= wake or b.unrest >= 1.0:
		_wake(b, _nearest(b))
	elif b.state == St.SLEEP and not deep and d < INF or b.unrest > 0.5 and b.state == St.SLEEP:
		_go(b, St.STIR)
	elif b.state == St.STIR and (b.unrest <= 0.0 or deep and b.unrest < 0.4):
		_go(b, St.SLEEP)


## Someone it can get at: about (not indoors), not up on a rock, aboard, off
## the land or in the circle (the user, 2026-12-20: "none can enter circle";
## by the fire they are fair game).
func _can_reach(o: Object) -> bool:
	if o == null or not is_instance_valid(o) or not _people.has(o):
		return false
	if o is Spearmen.Spearman and ((o as Spearmen.Spearman).perch != null or (o as Spearmen.Spearman).ride.is_valid()):
		return false
	if ROCK.aloft.has(o): # (the lord or a villager up on a lookout)
		return false
	var p: Vector2 = _people[o]
	if map.ward.has(p):
		return false
	return map.beast_paths().walkable_position(p).distance_to(p) < 1.6


func _leash(b: Beast) -> float:
	if b.sett.raid:
		return 0.0 if b.sett.raid.off else INF
	if b.sett.abroad:
		return NIGHT_LEASH
	return ROAD_LEASH if b.sett.colony and b.sett.colony.road else DAY_LEASH


## How far `p` is from its den - from any of the colony's.
func _out(b: Beast, p: Vector2) -> float:
	var d := p.distance_to(b.sett.den)
	if b.sett.colony and not b.sett.colony.road:
		for s in b.sett.colony.setts:
			d = minf(d, p.distance_to(s.den))
	return d


func _prey_ok(b: Beast) -> bool:
	return _can_reach(b.prey) and not _keeps_off(b, b.prey) and (_people[b.prey] as Vector2).distance_to(b.pos) < LOSE \
		and _out(b, _people[b.prey]) < _leash(b)


## Whom to go for: the nearest it notices (one others of the sett already go
## for counts as farther), the one it has unless another is far nearer. The
## lord only with none of his men it could go for (the user, 2026-12-22).
func _look(b: Beast, r := -1.0) -> bool:
	if b.look_in > 0.0:
		return b.prey != null and _prey_ok(b)
	b.look_in = 0.35
	if r < 0.0:
		r = NOTICE.x if b.sett.abroad else NOTICE.y
		if b.breaker and (b.work or b.leg < b.sett.raid.way.size()):
			r = BREAKER_SEES
		elif b.sett.raid and not b.sett.raid.off and not b.hunter and not _standing_tents().is_empty():
			r = BREAKER_SEES # (tents first: all of them, people only right by it)
	var best: Object = null
	var best_d := INF
	if _prey_ok(b) and not (r == BREAKER_SEES and b.prey != b.foe and (_people[b.prey] as Vector2).distance_to(b.pos) > r + 2.0):
		best = b.prey if b.butts < ENOUGH or not map.village().palisades.bars(b.pos, _people[b.prey]) else null
		best_d = INF if best == null else (_people[b.prey] as Vector2).distance_to(b.pos) - 2.5
	var lord_d := INF
	var men := best is Spearmen.Spearman
	var lord: Object = null
	if best is PlayerRider:
		lord = best
		lord_d = best_d
		best = null
		best_d = INF
	for k: Object in _people:
		var p: Vector2 = _people[k]
		var d := p.distance_to(b.pos)
		if k == b.prey or d > r or _out(b, p) > _leash(b) or not _can_reach(k) or _keeps_off(b, k):
			continue
		for o in b.sett.beasts:
			if o != b and o.prey == k:
				d += 1.2
		if map.village().palisades.bars(b.pos, p):
			if b.butts >= ENOUGH:
				continue
			d += 6.0 # (behind a wall: someone outside first)
		if k is PlayerRider:
			lord = k
			lord_d = d
			continue
		men = men or k is Spearmen.Spearman
		if d < best_d:
			best_d = d
			best = k
	if lord != null and not men and lord_d < best_d:
		best = lord
	b.prey = best
	return best != null


## A raid goes for the buildings and the unarmed (the user, 2026-12-21: "Horns
## go for buildings"): soldiers and the lord it lets be, unless one struck it
## or stands right in its way.
func _keeps_off(b: Beast, o: Object) -> bool:
	if b.sett.raid == null or o == b.foe or not (o is Spearmen.Spearman or o is PlayerRider):
		return false
	return not _people.has(o) or (_people[o] as Vector2).distance_to(b.pos) > IN_WAY


func _hunt(b: Beast, delta: float) -> void:
	if b.bout <= 0.0 and not b.sett.abroad:
		b.bout = INF
		b.tired = TIRED
		_home(b)
		return
	if not _look(b):
		b.prey = null
		b.alone += delta
		if b.alone >= 0.5 and _shut and map.ward.near(b.pos, 4.0):
			_turn_tail(b)
		elif b.alone >= GIVE_UP:
			_let_be(b)
		return
	b.alone = 0.0
	var at: Vector2 = _people[b.prey]
	var d := at.distance_to(b.pos)
	var barred := d < CHARGE_FROM.y and map.village().palisades.bars(b.pos, at)
	if d <= float(b.k.near) and not barred:
		_face(b, at - b.pos)
		if b.gore_in <= 0.0:
			_go(b, St.GORE)
		return
	if b.charge_in <= 0.0 and not barred and d > CHARGE_FROM.x and d < CHARGE_FROM.y and _clear(b.pos, at):
		_go(b, St.WINDUP)
		b.way = (at - b.pos).normalized()
		return
	_walk(b, at, b.k.run, delta)


## In the circle no beast bears: off its feet and out, with a roar. Only hurt,
## not harmed.
func _throw_back(b: Beast) -> void:
	b.burnt = map.ward.strike(b, &"badgehorn", b.pos)
	if b.sett.raid: # (no more of the way in: round it to the buildings)
		b.leg = b.sett.raid.way.size()
	b.prey = null
	b.alone = 0.0
	b.way = map.ward.away(b.pos)
	_face(b, -b.way)
	b.motion.topple(b.way, get_viewport().get_camera_3d())
	map.spearmen().fx.dust(b.root.position)
	_sound(b, 0.85)
	_go(b, St.THROWN)


## Burnt, by the circle's edge: off, away from it.
func _turn_tail(b: Beast) -> void:
	_go(b, St.FLEE)
	b.goal = map.beast_paths().walkable_position(b.pos + map.ward.away(b.pos).rotated(_rng.randf_range(-0.9, 0.9)) * 12.0)
	b.plan_in = 0.0


func _gore(b: Beast) -> void:
	var at: Vector2 = _people.get(b.prey, b.pos)
	if not b.struck:
		_face(b, at - b.pos)
		b.motion.strike(at - b.pos, b.t / GORE_HIT, get_viewport().get_camera_3d())
		if b.t >= GORE_HIT:
			b.struck = true
			if map.ward.has(at) and at.distance_to(b.pos) <= float(b.k.reach):
				_throw_back(b) # (reaching in is as bad)
				return
			if _can_reach(b.prey) and at.distance_to(b.pos) <= float(b.k.reach) and not map.village().palisades.bars(b.pos, at):
				map.beasts().harm(b.prey, b.k.gore, b.pos)
	if b.t >= GORE_TIME:
		b.gore_in = _rng.randf_range(GORE_PAUSE.x, GORE_PAUSE.y)
		_go(b, St.HUNT)


func _charge(b: Beast, delta: float) -> void:
	var step := b.way * CHARGE_SPEED * delta
	var to := b.pos + step
	b.gone += step.length()
	var stop := b.gone >= CHARGE_LONG
	if map.village().palisades.bars(b.pos, to + b.way * NOSE):
		map.village().palisades.butt(to + b.way * NOSE, float(b.k.butt) * 3.0, b.pos)
		_thud(b, to + b.way * NOSE)
		stop = true
	elif not _free(to) or (_shut and map.ward.bars(b.pos, to)):
		stop = true
	else:
		b.pos = to
		b.moving = true
		b.pace = CHARGE_SPEED
	for k: Object in _people:
		if not b.hit.has(k) and (_people[k] as Vector2).distance_to(b.pos + b.way * 0.5) < float(b.k.wide) and _can_reach(k) and not map.ward.has(_people[k]):
			b.hit[k] = true
			map.beasts().harm(k, b.k.charge, b.pos - b.way)
			b.gone = maxf(b.gone, CHARGE_LONG - 1.5) # (it runs out soon after)
	if stop:
		map.spearmen().fx.dust(b.root.position)
		b.charge_in = _rng.randf_range(CHARGE_PAUSE.x, CHARGE_PAUSE.y)
		_go(b, St.WINDED)


## At the wall: a butt; then it looks again (the way may be open).
func _butt(b: Beast) -> void:
	_face(b, b.wall - b.pos)
	b.motion.strike(b.wall - b.pos, b.t / BUTT_HIT, get_viewport().get_camera_3d())
	if not b.struck and b.t >= BUTT_HIT:
		b.struck = true
		b.butts += 1
		if map.village().palisades.butt(b.wall, RAID_BUTT if b.sett.raid else float(b.k.butt), b.pos):
			if b.sett.raid:
				b.sett.raid.stakes += 1
			_thud(b, b.wall)
	if b.t >= BUTT_TIME:
		b.plan_in = 0.0
		_go(b, b.back)


func _thud(b: Beast, at: Vector2) -> void:
	map.spearmen().fx.splinters(Vector3(at.x, b.root.position.y, at.y), b.pos - at)
	map.spearmen().struck.emit("hammer", at)


# ---------------------------------------------------------------------------
# Walking
# ---------------------------------------------------------------------------

func _free(p: Vector2) -> bool:
	return map.beast_paths().walkable_position(p) == p


func _clear(a: Vector2, b: Vector2) -> bool:
	var n := maxi(1, ceili(a.distance_to(b) / 0.4))
	for i in range(1, n):
		if not _free(a.lerp(b, float(i) / n)):
			return false
	return true


## On toward `to`, planned anew now and then; a palisade in the way: to the
## butting (roaming, not out to break in: a way round it - through it only if
## there is none). True once there, or no way on.
func _walk(b: Beast, to: Vector2, speed: float, delta: float) -> bool:
	if _shut and map.ward.has(to):
		return true
	if _shut and map.ward.has(b.pos): # (in it, burnt: straight out first - if that way is open)
		var out := b.pos + map.ward.away(b.pos) * speed * delta
		if _free(out):
			_face(b, out - b.pos)
			b.pos = out
			b.moving = true
			b.pace = speed
			b.plan_in = 0.0
			return false
	var soft := _round_walls(b)
	if b.plan_in <= 0.0:
		b.plan_in = REPLAN * _rng.randf_range(0.8, 1.2) * (1.0 + b.pos.distance_to(to) / 15.0)
		b.aim = map.ward.round_to(b.pos, to) if _shut and map.ward.between(b.pos, to) else to
		b.path = _plan(b.pos, b.aim, soft)
		if _shut and b.aim == to and _through_ward(b.path): # (the way bends into it: round)
			b.aim = map.ward.round_to(b.pos, to)
			b.path = _plan(b.pos, b.aim, soft)
		b.walled = soft and _no_round and b.aim == to
		b.path_i = 1 if b.path.size() > 1 and b.path[0].distance_to(b.pos) < 0.7 else 0
	if b.path_i >= b.path.size():
		return _there(b, to)
	var d := b.path[b.path_i] - b.pos
	var ahead := b.pos + d.limit_length(NOSE)
	# (Going round: barred only where its step crosses the wall's line - hard by
	# it Palisades.bars would bar every step.)
	var hugs := soft and b.sett.raid != null and b.sett.raid.off \
		and map.village().palisades.stake_near(b.pos, HUG) != null # (homeward, on the stakes' line: off it, either way)
	if d.length() > 0.01 and not hugs and (_crosses_wall(b.pos, ahead) if soft else map.village().palisades.bars(b.pos, ahead)):
		if soft and _step_round(b):
			return false
		if soft and not (b.walled and b.sett.raid and b.sett.raid.off and to == b.sett.raid.from):
			return true # (no way on; homeward and walled in: it breaks out)
		b.back = b.state
		b.wall = b.pos + d.normalized() * NOSE
		_go(b, St.BUTT)
		return false
	if _shut and map.ward.bars(b.pos, b.pos + d.limit_length(NOSE)):
		if b.aim == to: # (round it next time, not at it again)
			b.aim = map.ward.round_to(b.pos, to)
			b.path = _plan(b.pos, b.aim, soft)
			b.path_i = 1 if b.path.size() > 1 and b.path[0].distance_to(b.pos) < 0.7 else 0
			return false
		return true
	var step := speed * delta * map.overlay.walk_factor(b.pos)
	while step > 0.0 and b.path_i < b.path.size():
		d = b.path[b.path_i] - b.pos
		_face(b, d)
		if d.length() > step:
			b.pos += d.normalized() * step
			break
		b.pos = b.path[b.path_i]
		step -= d.length()
		b.path_i += 1
	b.moving = true
	b.pace = speed
	return b.path_i >= b.path.size() and _there(b, to)


## Roaming or fleeing, not out to break through: it goes round palisades.
func _round_walls(b: Beast) -> bool:
	return b.state in [St.ROAM, St.FLEE] and (b.sett.raid == null or b.sett.raid.off or b.butts >= ENOUGH)


## A way from a to b; `round`: round palisades if there is one, else through
## (then _no_round).
func _plan(a: Vector2, b: Vector2, round: bool) -> PackedVector2Array:
	_no_round = round
	if round:
		var g := map.beast_paths(false)
		for from: Vector2 in ([a] if g.walkable_position(a) == a else _own_side(a)):
			var way := g.path(from, b)
			if not way.is_empty() and way[way.size() - 1].distance_to(b) < 1.5:
				while way.size() > 1 and _crosses_wall(from, way[0]) and not _crosses_wall(from, way[1]):
					way.remove_at(0) # (the grid's start cell across the stakes)
				if from != a:
					way.insert(0, from)
				_no_round = false
				return way
	return map.beast_paths().path(a, b)


## Its way (going round) starts across the wall from where it stands: on to
## a later point of it this side, else planned anew from an open point beside
## it. False: neither.
func _step_round(b: Beast) -> bool:
	for j in range(b.path_i + 1, mini(b.path_i + 4, b.path.size())):
		if not _crosses_wall(b.pos, b.path[j]):
			b.path_i = j
			return true
	for c: Vector2 in _own_side(b.pos):
		if c == b.pos or _crosses_wall(b.pos, c):
			continue
		var way := _plan(c, b.aim, true)
		if not _no_round and not way.is_empty():
			way.insert(0, c)
			b.path = way
			b.path_i = 0
			b.plan_in = REPLAN
			return true
	# Squeezed between the stakes and rough ground: along the wall a little,
	# the way that brings it nearer its goal first, then planned again.
	var w := map.village().palisades.blocking_in(Rect2(b.pos, Vector2.ZERO).grow(3.0))
	var best := -1
	var best_d := INF
	for i in range(0, w.size(), 2):
		var d := Geometry2D.get_closest_point_to_segment(b.pos, w[i], w[i + 1]).distance_to(b.pos)
		if w[i] != w[i + 1] and d < best_d:
			best_d = d
			best = i
	if best >= 0:
		var along := (w[best + 1] - w[best]).normalized()
		var ways := [along, -along]
		if along.dot(b.aim - b.pos) < 0.0:
			ways.reverse()
		for dir: Vector2 in ways:
			var to := b.pos + dir * SLIDE
			if map.beast_paths().walkable_position(to) == to and not _crosses_wall(b.pos, to):
				b.path = PackedVector2Array([to])
				b.path_i = 0
				b.plan_in = 0.6
				return true
	return false


## The straight step a-b crosses the palisade's line (or a lone stake).
func _crosses_wall(a: Vector2, b: Vector2) -> bool:
	var w := map.village().palisades.blocking_in(Rect2(a, Vector2.ZERO).expand(b).grow(2.0))
	for i in range(0, w.size(), 2):
		if w[i] == w[i + 1]:
			if Geometry2D.get_closest_point_to_segment(w[i], a, b).distance_to(w[i]) < 0.2:
				return true
		elif Geometry2D.segment_intersects_segment(a, b, w[i], w[i + 1]) != null:
			return true
	return false


## Hard by the stakes (their band closed on the grid that goes round them):
## open points near `a` it can step to, nearest first - on its own side, or
## either if it stands on their line (the grid's nearest open cell may lie
## across the wall). A few: each is a plan.
func _own_side(a: Vector2) -> Array[Vector2]:
	var g := map.beast_paths(false)
	var pal := map.village().palisades
	var on_line := pal.stake_near(a, HUG) != null
	var out: Array[Vector2] = []
	for r: float in [0.6, 1.0, 1.4, 1.8, 2.4]:
		for k in 12:
			var p := a + Vector2.from_angle(k * TAU / 12.0) * r
			if g.walkable_position(p) == p and (on_line or not _crosses_wall(a, p)) \
					and out.all(func(q: Vector2) -> bool: return q.distance_to(p) > 1.0):
				out.append(p)
				if out.size() >= 4:
					return out
	return out if not out.is_empty() else [a] as Array[Vector2]


func _through_ward(way: PackedVector2Array) -> bool:
	for i in range(1, way.size()):
		if map.ward.between(way[i - 1], way[i]):
			return true
	return false


## At its path's end: there (or stuck) - or only part of the way round the
## circle.
func _there(b: Beast, to: Vector2) -> bool:
	if b.aim != to and b.pos.distance_to(b.aim) < 2.0:
		b.plan_in = 0.0
		return false
	return true


func _separate(b: Beast, delta: float) -> void:
	if b.small or b.state in [St.SLEEP, St.STIR, St.CHARGE, St.SETTLE, St.RISE, St.THROWN]:
		return
	var push := Vector2.ZERO
	for o in _all:
		var d := b.pos - o.pos
		var room := (float(b.k.room) + float(o.k.room)) * 0.5
		if o != b and not o.small and d.length() < room:
			push += d.normalized() * (1.0 - d.length() / room) if d.length() > 0.01 else Vector2.from_angle(_all.find(b) * 2.4)
	if push == Vector2.ZERO:
		return
	var to := b.pos + push.limit_length(1.0) * PUSH * delta
	if _free(to) and not map.village().palisades.bars(to, to) and not (_shut and map.ward.bars(b.pos, to)):
		b.pos = to


# ---------------------------------------------------------------------------
# Drawn
# ---------------------------------------------------------------------------

func _new_beast(at: Vector2, size: String) -> Beast:
	var b := Beast.new()
	b.k = KINDS[size]
	b.small = size == "young"
	b.health = b.k.health
	b.late = _rng.randf_range(0.0, 1.5)
	if not _sheets.has(size):
		var sheet: Texture2D = load(b.k.sheet)
		_sheets[size] = [sheet, _eye_layer(sheet)]
	b.pos = at
	b.bed = at
	b.root = Node3D.new()
	b.sprite = _sprite(_sheets[size][0], true, b.k.frame)
	Villagers.lit(b.sprite)
	b.motion = FightMotion.new(b.sprite)
	b.eyes = _sprite(_sheets[size][1], false, b.k.frame)
	Villagers.flat(b.eyes)
	b.bar = Villagers.health_bar()
	b.zz = Villagers.sleep_mark()
	b.mark = _sprite(_mark("?"), false, Vector2i.ZERO)
	b.mark.hframes = 1
	b.mark.vframes = 1
	b.mark.offset = Vector2(-2.5, 0)
	b.root.add_child(Villagers.blob_shadow(b.k.shadow))
	for n: Node in [b.sprite, b.eyes, b.bar, b.zz, b.mark]:
		b.root.add_child(n)
	add_child(b.root)
	b.sprite.flip_h = _rng.randf() < 0.5
	b.step = _rng.randf() * 4.0
	_all.append(b)
	return b


## The eyes alone, which glow at night: the reference's eye color (paler than
## Monsters.eye_layer takes).
const EYE := Color8(249, 242, 119)


static func _eye_layer(tex: Texture2D) -> Texture2D:
	var img := tex.get_image()
	if img.is_compressed():
		img.decompress()
	img.convert(Image.FORMAT_RGBA8)
	for y in img.get_height():
		for x in img.get_width():
			var c := img.get_pixel(x, y)
			if c.a < 0.5 or absf(c.r - EYE.r) + absf(c.g - EYE.g) + absf(c.b - EYE.b) > 0.06:
				img.set_pixel(x, y, Color(0, 0, 0, 0))
	return ImageTexture.create_from_image(img)


func _sprite(tex: Texture2D, shaded: bool, cell: Vector2i) -> Sprite3D:
	var s := Sprite3D.new()
	s.texture = tex
	s.hframes = COLS
	s.vframes = ROWS
	s.centered = false
	s.offset = Vector2(-cell.x * 0.5, -1)
	s.pixel_size = CameraController.SPRITE_PIXEL
	s.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	s.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	s.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
	s.shaded = shaded
	s.double_sided = true
	s.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if shaded else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return s


func _face(b: Beast, dir: Vector2) -> void:
	var cam := get_viewport().get_camera_3d()
	if cam and dir.length() > 0.01:
		var sx := dir.normalized().dot(Vector2(cam.global_basis.x.x, cam.global_basis.x.z))
		if absf(sx) > 0.12:
			b.sprite.flip_h = sx < 0.0


func _draw(b: Beast, delta: float, cam: Camera3D) -> void:
	b.root.position = Vector3(b.pos.x, map.generator.walk_at(b.pos) + 0.03, b.pos.y)
	var seen := map.monsters().seen
	b.root.visible = not b.down and (not seen.is_valid() or bool(seen.call(b.pos)))
	b.step += delta * (b.pace * 2.2 if b.moving else 1.0)
	var row := Row.WALK
	var f := 0
	match b.state:
		St.SLEEP:
			row = Row.SLEEP
			f = int(b.step * 0.8) % 2
			if not _deep(b): # (lightly: the head up)
				row = Row.STIR
				f = 1
		St.STIR:
			row = Row.STIR # (the head comes up and the eye opens as unrest grows)
			f = clampi(int(b.unrest * 4.0), 0, 3)
			if f == 3 and int(b.step * 5.0) % 2 == 0:
				f = 2
		St.RISE:
			row = Row.RISE
			f = mini(int(b.t * (9.0 if b.sett.colony and b.sett.colony.road else 4.5)), 3)
		St.SETTLE:
			row = Row.RISE
			f = maxi(1 - int(b.t * 1.7), 0)
		St.WINDUP:
			row = Row.WINDUP
			f = int(b.t * 9.0) % 3
		St.GORE, St.BUTT, St.WRECK:
			row = Row.GORE
			f = (0 if b.t < GORE_HIT * 0.5 else 1) if b.t < GORE_HIT else (2 if b.t < GORE_HIT + 0.2 else 0)
		St.THROWN: # (down, then up again)
			row = Row.RISE
			f = clampi(int((b.t / THROWN_TIME - 0.45) * 7.0), 0, 3)
		St.WINDED:
			row = Row.WALK
			f = 1
		_:
			if b.moving:
				row = Row.RUN if b.pace > TROT else Row.WALK
				f = int(b.step) % 4
	b.sprite.frame = row * COLS + f
	b.motion.tick(delta)
	b.eyes.visible = map.heat().night > 0.25
	b.eyes.frame = b.sprite.frame
	b.eyes.flip_h = b.sprite.flip_h
	b.eyes.offset = b.sprite.offset
	if cam == null:
		return
	var px := CameraController.SPRITE_PIXEL
	b.eyes.position = cam.global_basis.z * 0.05
	Villagers.place_sleep_mark(b.zz, b.state == St.SLEEP and _deep(b), b.k.head, b.sprite.flip_h, b.bed.x * 0.37, cam)
	b.mark_t -= delta
	b.mark.visible = b.mark_t > 0.0 or b.state == St.STIR or (b.state == St.POTTER and b.unrest > 0.0)
	if b.mark.visible:
		b.mark.texture = _mark("?" if b.state in [St.STIR, St.POTTER] else "!")
		b.mark.position = CameraController.upright(cam) * float(b.k.mark) * px + cam.global_basis.z * 0.06 \
			+ cam.global_basis.x * (-1.0 if b.sprite.flip_h else 1.0) * float(b.k.frame.x) * 0.3 * px
	b.bar.visible = b.health < float(b.k.health)
	if b.bar.visible:
		b.bar.texture = Villagers.health_bar_texture(b.health, b.k.health, true)
		b.bar.position = CameraController.upright(cam) * float(b.k.bar) * px


## The colony's ground: its holes in thrown-up earth, scrapes, and the tracks
## trodden from den to den (badger_earth.gdshader). Grass off it.
func _dig(c: Colony, dug: PackedVector3Array) -> MeshInstance3D:
	var gen := map.generator
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var bare := PackedVector3Array()
	var front := Vector2(0.5, 0.866) # (toward the usual view)
	for d in dug:
		var at := Vector2(d.x, d.y)
		var hole := d.z == 0.0
		var half := 2.7 if hole else 1.1
		var n := 18 if hole else 6
		bare.append(Vector3(at.x, at.y, 1.9 if hole else 0.75))
		var quad := func(i: int, j: int) -> void:
			var p := Vector2(i, j) / n * half * 2.0 - Vector2.ONE * half
			var r := p.length()
			var up := 0.05
			if hole: # (heaped up behind the mouth, low before it)
				var back := 0.5 - 0.5 * p.normalized().dot(front)
				up += (0.12 + 0.5 * back * back) * exp(-pow((r - 1.05) / 0.36, 2.0))
			var q := at + p
			st.set_uv(Vector2(p.dot(Vector2(0.866, -0.5)), p.dot(front)))
			st.set_uv2(Vector2(d.z, 0))
			st.add_vertex(Vector3(q.x, gen.surface_at(q) + up, q.y))
		for j in n:
			for i in n:
				for k: Vector2i in [Vector2i(0, 0), Vector2i(1, 0), Vector2i(1, 1), Vector2i(0, 0), Vector2i(1, 1), Vector2i(0, 1)]:
					quad.call(i + k.x, j + k.y)
	for i in range(1, c.setts.size()):
		var a := c.setts[i].den
		var near := c.setts[0].den
		for j in i:
			if c.setts[j].den.distance_to(a) < near.distance_to(a):
				near = c.setts[j].den
		var pts := LandGenerator._resample(map.beast_paths().path(a, near), 0.5)
		for j in pts.size() - 1:
			bare.append(Vector3(pts[j].x, pts[j].y, 0.45))
			for k: Vector2i in [Vector2i(0, -1), Vector2i(1, -1), Vector2i(1, 1), Vector2i(0, -1), Vector2i(1, 1), Vector2i(0, 1)]:
				var m := j + k.x
				var side := (pts[mini(m + 1, pts.size() - 1)] - pts[maxi(m - 1, 0)]).normalized().orthogonal()
				var q := pts[m] + side * k.y * 0.6
				st.set_uv(Vector2(m * 0.5, k.y))
				st.set_uv2(Vector2(2, 0.4))
				st.add_vertex(Vector3(q.x, gen.surface_at(q) + 0.04, q.y))
	st.generate_normals()
	if _earth == null:
		_earth = ShaderMaterial.new()
		_earth.shader = EARTH
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = _earth
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	var box := Rect2(c.at, Vector2.ZERO)
	for b in bare:
		box = box.expand(Vector2(b.x, b.y))
	var grass := map.get_node_or_null("Grass")
	if grass:
		Vegetation.hide_instances(grass, box.grow(2.0), func(p: Vector2) -> bool:
			for b in bare:
				if Vector2(b.x, b.y).distance_to(p) < b.z:
					return true
			return false)
	return mi


## The "?" of one stirring, the "!" of one up.
static func _mark(c: String) -> Texture2D:
	if not _marks.has(c):
		var art: Array = [".###.", "#...#", "...#.", "..#..", ".....", "..#.."] if c == "?" \
			else ["..#..", "..#..", "..#..", "..#..", ".....", "..#.."]
		var color := Color(0.97, 0.88, 0.5) if c == "?" else Color(0.95, 0.33, 0.25)
		var img := Image.create_empty(5, 6, false, Image.FORMAT_RGBA8)
		for y in 6:
			for x in 5:
				if (art[y] as String)[x] == "#":
					img.set_pixel(x, y, color)
		_marks[c] = ImageTexture.create_from_image(img)
	return _marks[c]


## Its cry (a stand-in: the Stinger's, far deeper).
func _sound(b: Beast, pitch: float) -> void:
	if _cry == null:
		_cry = AudioStreamPlayer3D.new()
		_cry.stream = load(CRY)
		_cry.volume_db = -5.0
		add_child(_cry)
		if map.monsters().register_sound.is_valid():
			map.monsters().register_sound.call(_cry)
	if _cry.playing and _cry.get_playback_position() < 0.25:
		return
	_cry.position = b.root.position + Vector3.UP
	_cry.pitch_scale = pitch * float(b.k.voice) * _rng.randf_range(0.93, 1.07)
	_cry.play()
