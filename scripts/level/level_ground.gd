class_name LevelGround
extends RefCounted
## What a level tells the shared player stack (PlayerRider, CameraController,
## PlayerControls, LevelAudio) about its ground. Every map or scenario hands
## one over: the procedural world wraps its Land (LandGround), hand-built
## levels describe theirs with shapes (GridGround).
##
## Override what differs; the defaults are an open, flat, cold plane.


## Ground height at map point p (world x, z).
func height_at(_p: Vector2) -> float:
	return 0.0


## The lowest and highest the ground gets (raycast() marches between them).
func height_range() -> Vector2:
	return Vector2.ZERO


## A ride from `from` to `to`: map points around obstacles (not including
## `from`), ending as close to `to` as can be reached. Empty: no way at all.
func walk_path(_from: Vector2, to: Vector2) -> PackedVector2Array:
	return PackedVector2Array([to])


## The player's own ride: like walk_path, but planned on what he knows of
## the land (default: all of it).
func ride_path(from: Vector2, to: Vector2) -> PackedVector2Array:
	return walk_path(from, to)


## Goes up whenever the player learns land other than he took it for
## (ride_path; learned_on tells whether a ride runs over it).
func knowledge() -> int:
	return 0


## Whether a ride from `here` along `path` (from point i on) runs over land
## learned since `since` (knowledge()): it is to be planned anew.
func learned_on(_here: Vector2, _path: PackedVector2Array, _i: int, _since: int) -> bool:
	return false


## Ground speed factor at p (1 = full speed; swamp, forest are slower).
func speed_factor(_p: Vector2) -> float:
	return 1.0


## Whether p lies in a fire's warmth (the player heals faster there).
func is_warm(_p: Vector2) -> bool:
	return false


## Whether p is on boards (a deck, a gangway): no grass for the horse, no bed.
func is_built(_p: Vector2) -> bool:
	return false


## The camera may pan this far from the origin.
func extent() -> float:
	return 50.0


## Where a ray (world space) meets the ground, or null. The default marches
## the height field (height_at) between height_range(); fine for any ground
## without overhangs.
func raycast(origin: Vector3, dir: Vector3) -> Variant:
	if dir.y > -1e-4:
		return null
	var hr := height_range()
	var t := maxf((hr.y + 0.5 - origin.y) / dir.y, 0.0)
	var t_end := (hr.x - 0.5 - origin.y) / dir.y
	if t_end < t:
		return null
	# Steps no longer than 0.06 units along the ground or up.
	var dt := 0.06 / maxf(Vector2(dir.x, dir.z).length(), absf(dir.y))
	var prev := t
	while t <= t_end:
		var p := origin + dir * t
		if p.y <= height_at(Vector2(p.x, p.z)):
			# Narrow it down between the last step above and this one below.
			var a := prev
			var b := t
			for i in 8:
				var m := (a + b) * 0.5
				var q := origin + dir * m
				if q.y <= height_at(Vector2(q.x, q.z)):
					b = m
				else:
					a = m
			var hit := origin + dir * b
			return Vector3(hit.x, height_at(Vector2(hit.x, hit.z)), hit.z)
		prev = t
		t += dt
	return null
