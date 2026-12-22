class_name RoofFrame
extends Node3D
## A burning building's roof frame (CentralFire._blaze): two pairs of
## rafters and the ridge pole still stand over the flames, glowing, small
## flames on them (picked 2026-12-21 from rendered trials). One after
## another the rafters come down across the fire, the ridge with the first:
## sparks and flame thrown up along it, `flash` (the fire's light and glow
## jump with it: CentralFire). Only while it is on screen - a fall nobody
## sees is wasted; with none left something in the ash gives way now and
## then. As the fire is put out (`burn`, its scale) those still standing
## come down one by one; once it is gone the beams char over and sink into
## the ash - what is left is the ruin (Ruins).
## It stands beside the fire, not under it: a fire put out shrinks.

const THICK := 0.2
## The rafters' tops (m, at size 1): over the flames.
const HEIGHT := 3.3
const FALL := 0.55
## The first fall after FIRST s on screen, then one every GAP s.
const FIRST := Vector2(6.0, 11.0)
const GAP := Vector2(16.0, 28.0)
## Being put out: with n rafters standing the next comes down under
## DOUSE_LAST + DOUSE_STEP x n of the fire's size, DOUSE_GAP s after the
## last at the soonest.
const DOUSE_LAST := 0.35
const DOUSE_STEP := 0.13
const DOUSE_GAP := 0.7
const FLASH_FADE := 0.9
## Fallen, a beam chars over in CHAR s (CHAR_DOUSED of a fire being put
## out); the fire gone, all sink in SINK s.
const CHAR := 6.0
const CHAR_DOUSED := 2.0
const SINK := 2.5

const BEAM_SHADER := preload("res://shaders/fire_beam.gdshader")

## How much the fire still burns (1 .. 0: CentralFire's scale).
var burn := 1.0
## Just come down: 1, fading over FLASH_FADE s.
var flash := 0.0

var _fire: Node3D
var _rafters: Array[Node3D] = [] # (standing; pivots at their feet)
var _ridge: Node3D
var _mats: Array[ShaderMaterial] = []
var _licks: Array[Sprite3D] = []
var _lick_step := 1.0
var _beat := FireLook.Beat.new()
var _half := Vector2.ZERO
var _length := 0.0
var _next := 0.0
var _charring: Array[Tween] = []
var _since := 0.0
var _sinking := false
var _eye: VisibleOnScreenNotifier3D
var _sparks: CPUParticles3D
var _flames: CPUParticles3D


## Over `fire`'s building, `area` big (m, x / z, turned `yaw`), `k` its
## size: the ridge along its longer side.
func build(fire: Node3D, area: Vector2, yaw: float, k: float) -> void:
	_fire = fire
	position = fire.position
	rotation.y = yaw
	if area.x > area.y:
		rotation.y += PI * 0.5
		area = Vector2(area.y, area.x)
	_half = Vector2(area.x * 0.46, area.y * 0.4)
	var top := HEIGHT * k
	var lean := atan2(_half.x, top)
	_length = Vector2(_half.x, top).length() + 0.35 # (crossing over the ridge)
	for z: float in [_half.y, -_half.y]:
		for side: float in [-1.0, 1.0]:
			var foot := Node3D.new()
			foot.position = Vector3(_half.x * side, 0.0, z)
			foot.rotation.z = lean * side
			add_child(foot)
			_beam(foot, Vector3(THICK, _length, THICK), Vector3(0, _length * 0.5, 0))
			_lick(foot, Vector3(0, _length * 0.72, 0))
			_rafters.append(foot)
	_ridge = Node3D.new()
	_ridge.position.y = top
	add_child(_ridge)
	_beam(_ridge, Vector3(THICK, THICK, _half.y * 2.0 + 0.5), Vector3.ZERO)
	_lick(_ridge, Vector3.ZERO)
	_beat.sprites = _licks
	_next = randf_range(FIRST.x, FIRST.y)
	_eye = VisibleOnScreenNotifier3D.new()
	_eye.aabb = AABB(Vector3(-_half.x, 0.5, -_half.y), Vector3(_half.x * 2.0, top - 1.0, _half.y * 2.0))
	add_child(_eye)


func _beam(on: Node3D, size: Vector3, at: Vector3) -> void:
	var m := ShaderMaterial.new()
	m.shader = BEAM_SHADER
	m.set_shader_parameter("heat", 1.0) # (set, so it can be tweened)
	_mats.append(m)
	var b := BoxMesh.new()
	b.size = size
	b.material = m
	var mi := MeshInstance3D.new()
	mi.mesh = b
	mi.position = at
	on.add_child(mi)


func _lick(on: Node3D, at: Vector3) -> void:
	var v := FireLook.BLAZE_SMALL
	var s := FireLook.book_sprite(v.x, v.y, v.z, 93, true, 1.0, FireLook.TEXEL, 0.0, randf() < 0.5)
	s.set_meta("at", at)
	s.position += at
	on.add_child(s)
	_licks.append(s)


func _process(delta: float) -> void:
	if _sinking:
		return
	if not is_instance_valid(_fire) or _fire.is_queued_for_deletion():
		_sink()
		return
	_beat.update(delta, false)
	flash = maxf(flash - delta / FLASH_FADE, 0.0)
	_since += delta
	_fit_licks()
	if burn < 0.98:
		if not _rafters.is_empty() and burn < DOUSE_LAST + DOUSE_STEP * _rafters.size() and _since > DOUSE_GAP:
			_fall()
		return
	if _eye.is_on_screen():
		_next -= delta
		if _next <= 0.0:
			_next = randf_range(GAP.x, GAP.y)
			_fall()


## The small flames on the beams get smaller as the fire is put out, and
## go out before it.
func _fit_licks() -> void:
	var st := FireLook.step(burn) if burn >= DOUSE_LAST else 0.0
	if st == _lick_step:
		return
	_lick_step = st
	for s in _licks:
		s.visible = st > 0.0
		if st > 0.0:
			FireLook.fit(s, st)
			s.position.y += (s.get_meta("at") as Vector3).y


## The next rafter comes down across the fire, its foot sliding out so it
## comes to lie over the ruin; none left: the ash gives way.
func _fall() -> void:
	_since = 0.0
	if _rafters.is_empty():
		_landed()
		return
	var r: Node3D = _rafters.pop_front()
	var side := signf(r.position.x)
	var tw := r.create_tween()
	tw.tween_property(r, "rotation:z", side * PI * 0.485, FALL).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.parallel().tween_property(r, "position:x", side * maxf(_length * 0.5, _half.x), FALL) \
		.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	# (Askew, each a little higher than the last: two never in one plane.)
	tw.parallel().tween_property(r, "rotation:y", randf_range(0.08, 0.3) * (1.0 if randf() < 0.5 else -1.0), FALL)
	tw.parallel().tween_property(r, "position:y", 0.03 * (4 - _rafters.size()), FALL)
	tw.tween_callback(_landed)
	tw.tween_property(r, "rotation:z", side * PI * 0.46, 0.08)
	tw.tween_property(r, "rotation:z", side * PI * 0.485, 0.1)
	_char(r)
	if _ridge:
		var d := _ridge.create_tween()
		d.tween_property(_ridge, "position:y", THICK, FALL).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		_char(_ridge)
		_ridge = null


## The fallen beam on `on` chars over (once it lies; the fire out, all go
## cold together: _sink).
func _char(on: Node3D) -> void:
	if _sinking:
		return
	var tw := on.create_tween()
	tw.tween_interval(FALL)
	tw.tween_property(((on.get_child(0) as MeshInstance3D).mesh as BoxMesh).material, "shader_parameter/heat", 0.15,
		CHAR if burn >= 0.98 else CHAR_DOUSED)
	_charring.append(tw)


## It hit the fire: sparks and flame thrown up along it, a flash - less of
## a fire nearly out.
func _landed() -> void:
	if _sparks == null:
		_make_burst()
	flash = burn
	_sparks.restart()
	_sparks.emitting = true
	if burn > 0.6:
		_flames.restart()
		_flames.emitting = true


## The fire is out: the beams go cold and sink into the ash.
func _sink() -> void:
	_sinking = true
	for s in _licks:
		s.hide()
	for t in _charring:
		t.kill()
	while not _rafters.is_empty():
		_fall()
	var tw := create_tween()
	tw.tween_interval(FALL + 0.2)
	tw.tween_property(self, "position:y", position.y - THICK * 1.6, SINK)
	for m in _mats:
		tw.parallel().tween_property(m, "shader_parameter/heat", 0.0, SINK * 0.5)
	tw.tween_callback(queue_free)


func _make_burst() -> void:
	_sparks = CPUParticles3D.new()
	_sparks.name = "BurstSparks"
	_sparks.mesh = FireLook.ember_mesh(0.2)
	_sparks.amount = 90
	_sparks.lifetime = 2.0
	_sparks.lifetime_randomness = 0.5
	_sparks.spread = 50.0
	_sparks.gravity = Vector3(0.3, -2.6, 0.1)
	_sparks.initial_velocity_min = 2.0
	_sparks.initial_velocity_max = 6.0
	_sparks.scale_amount_min = 1.0
	_sparks.scale_amount_max = 2.0
	_sparks.color_ramp = FireLook.twinkle()
	_flames = CPUParticles3D.new()
	_flames.name = "BurstFlames"
	var q := QuadMesh.new()
	q.size = Vector2.ONE * FireLook.TEXEL * 2.5
	q.material = CentralFire._particle_mat(false)
	_flames.mesh = q
	_flames.amount = 130
	_flames.lifetime = 0.9
	_flames.spread = 25.0
	_flames.gravity = Vector3(0.0, 1.5, 0.0)
	_flames.initial_velocity_min = 1.5
	_flames.initial_velocity_max = 4.5
	var c := Curve.new()
	c.add_point(Vector2(0.0, 1.0))
	c.add_point(Vector2(1.0, 0.2))
	_flames.scale_amount_curve = c
	_flames.color_ramp = CentralFire._ramp([[0.0, Color(0.98, 0.45, 0.08)], [0.3, Color(0.86, 0.24, 0.05)],
		[0.65, Color(0.45, 0.09, 0.03, 0.9)], [1.0, Color(0.08, 0.06, 0.06, 0.0)]])
	for p: CPUParticles3D in [_sparks, _flames]:
		p.one_shot = true
		p.explosiveness = 0.92
		p.emitting = false
		p.direction = Vector3.UP
		p.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
		p.emission_box_extents = Vector3(_half.x * 1.3, 0.15, _half.y)
		p.position.y = 0.4
		add_child(p)
