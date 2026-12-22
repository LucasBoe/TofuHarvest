extends Node
## Every night a pack of Badgehorns comes to the hill village (the user,
## 2026-12-20: beasts every night, they go for people and for buildings, a
## palisade stops them). They run in from the front: on both sides past the
## stones of the Last Watch, whose circle throws back those that come straight
## on. By dawn they run home. Every night as many: they never grow.
## Made by splintered_bog.gd: in free play, and in the story from the moment
## the Watchtower is his (opening.home). What they do there: Badgehorns.raid.

## How many come: as many as he has soldiers on the first night they come,
## and every night after so many (the user, 2026-12-21: "the same amount of
## badgers that you have soldiers, when you train more the amount does not
## rise"; nor does it sink as they fall). At least FEWEST, at most MOST.
const FEWEST := 3
const MOST := 12
## The hours: they set out (there about 0.09 later, so by midnight) and turn
## home. The Stingers come before them, in the evening.
const SET_OUT := 0.90
const TURN_HOME := 0.20
## The ways in (map, m): where they start (the first out of sight), and by
## what they go up. One comes straight on, into the circle, the others left
## and right of it.
const LEFT := {"from": [Vector2(-31.0, 2.0), Vector2(-29.0, -15.0)], "by": [Vector2(-12.7, 8.8)]}
const STRAIGHT := {"from": [Vector2(-29.0, 46.0), Vector2(-22.0, 56.0)], "by": [Vector2(-18.3, 33.8), Vector2(-10.8, 22.5)]}
const RIGHT := {"from": [Vector2(1.0, 58.0), Vector2(21.0, 50.0)], "by": [Vector2(8.8, 25.5)]}

## For those who take cover (circle_refuge.gd): `set_out` as a pack starts
## out of sight (n of them); `up_the_hill` once a night, as the first of
## them comes within NEAR of the village's middle (where it is then).
signal set_out(n: int)
signal up_the_hill(at: Vector2)

## How near the village (m) counts as up the hill.
const NEAR := 35.0

var level: Chapter1
## How many come (0: as above). None while off (--nopack, or the console's
## `pack off`).
var many := 0
var on := true
## Nights they have come.
var nights := 0
## The pack's size, set the first night (0: not yet).
var size := 0
var packs: Array = []
var _out := false
var _up := false


func setup(p_level: Chapter1) -> void:
	level = p_level
	on = not level.args.has("nopack")
	var con := get_node_or_null("/root/Console") as DevConsole
	if con:
		con.add_command("pack", _cmd, "The Badgehorns that come to the hill village every night: off, on, or now (so many).",
			"pack [on | off | now [n]]", Callable(), self)
	level.map.generated.connect(func(_s: Dictionary) -> void:
		packs.clear()
		size = 0
		nights = 0)


func _cmd(a: PackedStringArray) -> String:
	match a[0] if not a.is_empty() else "":
		"on", "off":
			on = a[0] == "on"
		"now":
			var was := many
			many = clampi(int(a[1]), 1, 20) if a.size() > 1 else many
			come()
			many = was
			return "They are on their way."
	return "The nightly pack is %s." % ("on" if on else "off")


func _beasts() -> Node:
	return level.map.get_node("Badgehorns")


func _process(_delta: float) -> void:
	if level == null or level.day_night == null:
		return
	var t := level.day_night.time_of_day
	var night := t >= SET_OUT or t < TURN_HOME
	if night and not _up and not packs.is_empty():
		var mid := level.map.settlements[0].spawn_pos
		for p in where():
			if p.distance_to(mid) < NEAR:
				_up = true
				up_the_hill.emit(p)
				break
	if night == _out:
		return
	_out = night
	if not night:
		for s: RefCounted in packs:
			_beasts().raid_off(s)
		packs.clear()
	elif on and _his() and t >= SET_OUT: # (handed over by night: from the next on)
		come()


func _his() -> bool:
	return not level.tells() or (level.opening != null and level.opening.home)


## Where those out tonight are just now (map); empty by day.
func where() -> PackedVector2Array:
	var out := PackedVector2Array()
	for s: RefCounted in packs:
		for b: RefCounted in s.get("beasts"):
			out.append(b.get("pos"))
	return out


## Whether a pack is out tonight (set out, not yet turned home).
func out() -> bool:
	return not packs.is_empty()


func come() -> void:
	nights += 1
	_up = false
	if size == 0:
		size = clampi(level.map.spearmen().count(), FEWEST, MOST)
	var n := many if many > 0 else size
	var ahead := 1 if n > 2 else 0
	var left := (n - ahead) / 2
	for part: Array in [[LEFT, left], [RIGHT, n - ahead - left], [STRAIGHT, ahead]]:
		if part[1] > 0:
			packs.append(_beasts().raid(_start(part[0].from), PackedVector2Array(part[0].by), level.map.settlements[0], part[1]))
	set_out.emit(n)


## Where nobody sees them start.
func _start(spots: Array) -> Vector2:
	var fog := level.map.get_node_or_null("FogOfWar")
	for p: Vector2 in spots:
		if fog == null or not fog.seen(p):
			return p
	return spots[spots.size() - 1]
