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

var sprite: Sprite3D
var _base := Vector2.ZERO
## The thrust's lean and the knock, in screen pixels (y up).
var _lean := Vector2.ZERO
var _knock := Vector2.ZERO
var _flash := 0.0
var _fall := 0.0
var _spin := 0.0


func _init(s: Sprite3D) -> void:
	sprite = s
	_base = s.offset


## Map direction `dir` as the screen shows it (length 1; y up).
static func on_screen(dir: Vector2, cam: Camera3D) -> Vector2:
	if cam == null or dir.length() < 0.001:
		return Vector2.ZERO
	var d := Vector3(dir.x, 0.0, dir.y)
	return Vector2(d.dot(cam.global_basis.x), d.dot(cam.global_basis.y)).normalized()


## How far apart two men `d` (map units) from each other look: one behind
## the other on screen they need more ground between them not to overlap.
static func apart(d: Vector2, cam: Camera3D) -> float:
	if cam == null:
		return d.length()
	var v := Vector3(d.x, 0.0, d.y)
	return Vector2(v.dot(cam.global_basis.x), v.dot(cam.global_basis.y)).length()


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
	_knock = on_screen(dir, cam) * KNOCK
	_flash = FLASH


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


func falling() -> bool:
	return _fall > 0.0


## Every frame, after the thrust's part is said (strike).
func tick(delta: float) -> void:
	if _spin > 0.0:
		_spin -= delta
		if _spin <= 0.0:
			sprite.flip_h = not sprite.flip_h
	_knock *= exp(-SETTLE * delta)
	_fall = maxf(_fall - delta, 0.0)
	var up := sin(_fall / TOPPLE * PI) * TOPPLE_UP
	sprite.offset = _base + (_lean + _knock + Vector2(0.0, up)).round()
	_lean = Vector2.ZERO
	if _flash > 0.0 or sprite.has_meta("lit_up"):
		_flash -= delta
		var on := _flash > 0.0
		var m := sprite.material_override as ShaderMaterial
		if m:
			m.set_shader_parameter("flash", 0.85 if on else 0.0)
		if on:
			sprite.set_meta("lit_up", true)
		else:
			sprite.remove_meta("lit_up")
