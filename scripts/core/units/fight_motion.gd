class_name FightMotion
extends RefCounted
## How a fighter's figure moves in a fight, on top of where he stands (the
## men of both sides: Spearmen, Outlaws): drawn back as he winds up, thrown
## forward with the thrust, knocked away and lit up as he is hit. Only his
## picture moves (the sprite's offset, whole pixels): his place on the map,
## his shadow and who reaches whom stay as they are.

## Pixels he leans back winding up, and goes forward with the thrust.
const BACK := 1.5
const LUNGE := 4.0
## An archer's kick as the arrow leaves.
const KICK := -1.0
## Knocked away as he is hit (pixels), gone again at this rate (per second).
const KNOCK := 4.0
const SETTLE := 9.0
## Seconds he is lit up.
const FLASH := 0.09
## Knocked off his feet: how long he is in the air, how high (pixels).
const TOPPLE := 0.28
const TOPPLE_UP := 5.0

## A swing all round: seconds he shows his other side.
const SPIN := 0.14
## The weight of a blow (the user, 2026-12-24, from cartoons; console `juice`
## for the fights as they were): striker and struck stand still for a moment
## as it lands - seconds for any blow, an axe's, a deadly one -
## the struck one shaking by a pixel, his picture held; then he is thrown.
## Only pictures: nobody's place, timing or harm changes.
static var juice := true
## How strong all of it is (`juice 2` in the console; the user, 2026-12-24:
## stronger than the first try, which was 1; then smaller stars and more of
## the rest).
static var power := 2.2
const POWER_MOST := 3.0
const HOLD := 0.06
const HOLD_AXE := 0.1
const HOLD_KILL := 0.14
const SHAKE_STEP := 0.02
## Not held again so soon after (many at one man: he would only stand).
const HOLD_REST := 0.12
## He is lit up white for a blink then, his outline staying dark (the user,
## 2026-12-24; stars where the blow lands were tried and dropped); by night only
## to BLINK_NIGHT of it.
const BLINK := 0.05
const BLINK_NIGHT := 0.35

var sprite: Sprite3D
var _base := Vector2.ZERO
## The thrust's lean and the knock, in screen pixels (y up).
var _lean := Vector2.ZERO
var _knock := Vector2.ZERO
var _flash := 0.0
## How bright a hit's flash and a blade's streak are (1 by day; NightFight).
static var glare := 1.0
var _fall := 0.0
var _spin := 0.0
var _hold := 0.0
var _rest := 0.0
var _struck := false
## His picture as he was struck (-1: not held).
var _frame := -1
## The lean he is held in, and what of it is left to take back after.
var _held := Vector2.ZERO
var _late := Vector2.ZERO


func _init(s: Sprite3D) -> void:
	sprite = s
	_base = s.offset


## Map direction `dir` as the screen shows it (length 1; y up).
static func on_screen(dir: Vector2, cam: Camera3D) -> Vector2:
	if cam == null or dir.length() < 0.001:
		return Vector2.ZERO
	var d := Vector3(dir.x, 0.0, dir.y)
	return Vector2(d.dot(cam.global_basis.x), d.dot(cam.global_basis.y)).normalized()


## A figure is taller than wide (13 pixels to 8, with his arms and weapon
## some 14 to 11): up the screen a distance counts only this much.
const TALL := 0.8


## How far apart two men `d` (map units) from each other look: one behind
## the other on screen they need more ground between them not to overlap
## (the camera's slant, and TALL).
static func apart(d: Vector2, cam: Camera3D) -> float:
	if cam == null:
		return d.length()
	var v := Vector3(d.x, 0.0, d.y)
	return Vector2(v.dot(cam.global_basis.x), v.dot(cam.global_basis.y) * TALL).length()


## The ground (map units) two men need between them along map direction `dir`
## to look `room` apart.
static func ground_for(dir: Vector2, room: float, cam: Camera3D) -> float:
	return room / maxf(apart(dir.normalized(), cam), 0.3)


## Everyone standing about this frame, both sides, by where they are: who is
## too near to whom is asked of the few round him, not of all (120 men in a
## fight). Made once a frame (Spearmen.crowd).
class Crowd:
	extends RefCounted
	## No two farther apart than this (map units) can look too close.
	const CELL := 2.2
	var frame := -1
	var at := PackedVector2Array()
	var who: Array[Object] = []
	## Of our men; on his feet and going somewhere (he gives way to one who stands).
	var ours: Array[bool] = []
	var going: Array[bool] = []
	var _cells := {}
	## The screen's right and up on the ground (up: times TALL).
	var _right := Vector2.RIGHT
	var _up := Vector2.UP

	func start(cam: Camera3D) -> void:
		frame = Engine.get_process_frames()
		at.clear()
		who.clear()
		ours.clear()
		going.clear()
		_cells.clear()
		if cam:
			_right = Vector2(cam.global_basis.x.x, cam.global_basis.x.z)
			_up = Vector2(cam.global_basis.y.x, cam.global_basis.y.z) * TALL

	func add(o: Object, p: Vector2, is_ours: bool, is_going: bool) -> void:
		var c := Vector2i((p / CELL).floor())
		if not _cells.has(c):
			_cells[c] = []
		(_cells[c] as Array).append(at.size())
		at.append(p)
		who.append(o)
		ours.append(is_ours)
		going.append(is_going)

	## The way `me` at `p` has to go (map units) to look `room` from those of
	## his side and `foe_room` from the others' (0: never mind them). It leads
	## to the side rather than up or down the screen, where a step shows less.
	## Between two of a side the one `going` gives way. From the man he fights
	## (`foe`) he only turns, round him: he stays in reach.
	func part(me: Object, p: Vector2, is_ours: bool, is_going: bool, room: float, foe_room := 0.0, foe: Object = null) -> Vector2:
		var out := Vector2.ZERO
		var c := Vector2i((p / CELL).floor())
		for cx in range(c.x - 1, c.x + 2):
			for cy in range(c.y - 1, c.y + 2):
				var near: Variant = _cells.get(Vector2i(cx, cy))
				if near == null:
					continue
				for i: int in near:
					if who[i] == me:
						continue
					var friend := ours[i] == is_ours
					var want := room if friend else foe_room
					if want <= 0.0:
						continue
					var d := p - at[i]
					var v := Vector2(d.dot(_right), d.dot(_up))
					var l := v.length()
					if l >= want:
						continue
					if l < 0.02: # (one on top of the other: each his own way)
						out += Vector2.from_angle(float(me.get_instance_id() % 997) * 2.4) * want * 0.5
						continue
					var g := (_right * v.x + _up * v.y) / l
					var step := g / g.length_squared() * (want - l)
					if friend:
						step *= 0.5 if is_going == going[i] else (0.8 if is_going else 0.2)
					else:
						step *= 0.5
						if who[i] == foe:
							var off := d.normalized()
							step -= off * step.dot(off)
							if absf(v.x) < 0.05: # (right behind him: to one side, both the same way round)
								step += off.orthogonal() * 0.3
					out += step
		return out


## The strike under way toward map direction `dir`: `k` of its wind-up done
## (0..1), from 1 on the thrust, spent at 2. A `bow` only kicks.
func strike(dir: Vector2, k: float, cam: Camera3D, bow := false) -> void:
	var px := 0.0
	if k < 1.0:
		px = 0.0 if bow else -BACK * k
	else:
		px = (KICK if bow else LUNGE) * (1.0 - clampf(k - 1.0, 0.0, 1.0))
	_lean = on_screen(dir, cam) * px


## Hit, from map direction `dir` (the way the blow goes).
func hit(dir: Vector2, cam: Camera3D) -> void:
	_knock = on_screen(dir, cam) * KNOCK * (power if juice else 1.0)
	_flash = BLINK if juice else FLASH
	if juice and freeze(HOLD):
		_struck = true
		_frame = sprite.frame


## Stands still for `t` s (nothing if he just did, but for a longer one while
## at it). True if he does.
func freeze(t: float) -> bool:
	if not juice or (_rest > 0.0 and _hold <= 0.0):
		return false
	if _hold <= 0.0:
		_held = Vector2.ZERO
		_struck = false
		_frame = -1
	_hold = maxf(_hold, t * power)
	_rest = HOLD_REST
	return true


## The frame to show: the one he is held in, else `frame`.
func held(frame: int) -> int:
	return _frame if _hold > 0.0 and _frame >= 0 else frame


## An arrow stopped in his shield: only a nudge.
func block(dir: Vector2, cam: Camera3D) -> void:
	_knock = on_screen(dir, cam) * KNOCK * 0.4


## Swinging all the way round: turned about for a moment.
func spin() -> void:
	if _spin <= 0.0:
		sprite.flip_h = not sprite.flip_h
	_spin = SPIN


## Off his feet (a deadly hit).
func topple(dir: Vector2, cam: Camera3D) -> void:
	hit(dir, cam)
	_knock *= 2.0
	_fall = TOPPLE
	if juice:
		_knock /= sqrt(power) # (not too far: he slides back as he falls)
		_rest = 0.0
		freeze(HOLD_KILL)
		_struck = true
		_frame = sprite.frame


func falling() -> bool:
	return _fall > 0.0


## Every frame, after the thrust's part is said (strike).
func tick(delta: float) -> void:
	if _spin > 0.0:
		_spin -= delta
		if _spin <= 0.0:
			sprite.flip_h = not sprite.flip_h
	if _hold > 0.0:
		_still(delta)
		return
	_rest = maxf(_rest - delta, 0.0)
	_late *= exp(-SETTLE * 2.0 * delta)
	_lean += _late
	_knock *= exp(-SETTLE * delta)
	_fall = maxf(_fall - delta, 0.0)
	var up := sin(_fall / TOPPLE * PI) * TOPPLE_UP
	sprite.offset = _base + (_lean + _knock + Vector2(0.0, up)).round()
	_lean = Vector2.ZERO
	_light(delta)


## Held still (freeze): in the thrust he is in, or shaking where he was hit.
func _still(delta: float) -> void:
	if _held == Vector2.ZERO:
		_held = _lean
	var shake := Vector2.ZERO
	if _struck:
		shake.x = roundf(power) * (1.0 if int(_hold / SHAKE_STEP) % 2 == 0 else -1.0)
		sprite.frame = held(sprite.frame)
	sprite.offset = _base + (_held + (_knock * 0.4 if _struck else Vector2.ZERO) + shake).round()
	_hold -= delta
	if _hold <= 0.0:
		_late = _held - _lean if not _struck else Vector2.ZERO
	_lean = Vector2.ZERO
	_light(delta)


## Lit up as he was hit.
func _light(delta: float) -> void:
	if _flash > 0.0 or sprite.has_meta("lit_up"):
		_flash -= delta
		var on := _flash > 0.0
		var m := sprite.material_override as ShaderMaterial
		if m:
			var white := 0.85 * glare
			if juice:
				white = 0.85 * lerpf(BLINK_NIGHT, 1.0, glare)
			m.set_shader_parameter("flash", white if on else 0.0)
			m.set_shader_parameter("flash_lines", 1.0 if juice else 0.0)
		if on:
			sprite.set_meta("lit_up", true)
		else:
			sprite.remove_meta("lit_up")
