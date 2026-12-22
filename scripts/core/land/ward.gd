extends RefCounted
## The circle no beast bears (Land.ward), by day or by night: the Last Watch's
## great sign lays it (last_watch.gd); most maps have none.
##
## Beasts don't know. They come as they would anywhere, after whoever is in
## there, and step over its edge - and are thrown back as if it hurt them: a
## flinch, a cry, and off. They take no harm from it, but stay burnt for a
## while (pain()): until that is over nobody in there is there for them, and
## they go round. Then they try again. Reaching in counts as stepping in, so
## nobody inside is ever struck.
##
## Each kind does its own flinching; it asks has() every step and calls
## strike() as it is thrown (Monsters, Badgehorns, Miregrubs. A Mireworm never
## leaves its mire, and that doesn't reach here).

## One was thrown back at `at`: "stinger", "badgehorn" or "miregrub".
signal repelled(beast: Object, kind: StringName, at: Vector2)

## How long one thrown back stays away (s).
const PAIN := Vector2(50.0, 110.0)
## It is this far in when it strikes.
const DEEP := 0.5

## Off: as if there were none (for a story).
var on := true
var middle := Vector2.ZERO
## 0: none laid.
var radius := 0.0


func lay(p_middle: Vector2, p_radius: float) -> void:
	middle = p_middle
	radius = p_radius


func lift() -> void:
	radius = 0.0


func laid() -> bool:
	return on and radius > 0.0


## In it (at least `deep` metres).
func has(p: Vector2, deep := 0.0) -> bool:
	return laid() and p.distance_to(middle) < radius - deep


## In it, or within r of its edge.
func near(p: Vector2, r: float) -> bool:
	return has(p, -r)


## Which way is out of it at p.
func away(p: Vector2) -> Vector2:
	var d := p - middle
	return d.normalized() if d.length() > 0.01 else Vector2.RIGHT


## The straight way from a to b touches it.
func between(a: Vector2, b: Vector2) -> bool:
	return has(Geometry2D.get_closest_point_to_segment(middle, a, b))


## A step from a to b one burnt doesn't take: into it, or farther in.
func bars(a: Vector2, b: Vector2) -> bool:
	return between(a, b) and (not has(a) or b.distance_to(middle) < a.distance_to(middle))


## Where one burnt gets to going from `a` to `b`: no farther than its edge.
func stop(a: Vector2, b: Vector2) -> Vector2:
	return middle + away(b) * radius if has(b) and not has(a) else b


## From a round it toward b: the next point to make for, clear of its edge.
func round_to(a: Vector2, b: Vector2) -> Vector2:
	var from := away(a)
	var turn := from.angle_to(away(b))
	return middle + from.rotated(clampf(turn, -0.7, 0.7)) * maxf(radius + 3.0, minf(a.distance_to(middle), radius + 8.0))


## It strikes one at `at`. Back: how long that one is burnt.
func strike(beast: Object, kind: StringName, at: Vector2) -> float:
	repelled.emit(beast, kind, at)
	return randf_range(PAIN.x, PAIN.y)
