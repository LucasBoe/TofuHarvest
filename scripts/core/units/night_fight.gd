class_name NightFight
extends Node3D
## How a fight looks by night (the user, 2026-12-23, out of three mock-ups:
## "can you try a cobination of A, B and C?"): while men fight in the dark the
## moon comes out (DayNightCycle.moonlit: bright, blue, casting shadows),
## firelight falls round the torches they
## carry. It must still be night (the user, of a first, stronger try:
## "stupidly bright, not like nighttime at all"). It eases in as a fight begins near the view and out
## again after it; the rest of the night stays as dark as it was.
##
## The firelight comes off the torches they carry, and falls off from each
## (the user, of an even glow over the whole fight: "the soldiers in front are
## just too bright now, It looks like a stage play with artifical lights
## setting the stage for them"): a man is warm on the side of his flame and
## where others stand by with theirs, dark away from it, as is the ground.
## It is painted by the shaders, not by lights: the whole ground is one mesh
## and takes only 8 lights in all, whichever came first, and so does each
## man - which of forty torches showed was a lottery (terrain.gdshader:
## fight_torches; sprite_lit.gdshader: firelit, flame, fire_near).

const TORCHES := 48 # (terrain.gdshader's fight_torches)
## A torch on the ground: how far it falls, how strong.
const RADIUS := 4.2
const ENERGY := 0.22
const COLOR := Color(1.0, 0.6, 0.3)
## On the men: from his own torch (at the flame), from others' round him (a
## share each, no more than so much in all), from the village's fire.
const MEN := Color(1.0, 0.72, 0.5)
const OWN := 1.5
const OTHERS := 0.06
const OTHERS_MOST := 0.24
const FIRE := 0.6
const FIRE_REACH := 16.0
const MEN_EASE := 0.6
## A fight so far off the view's middle counts; seconds to ease in and out.
const NEAR := 34.0
const EASE := 1.4
## How much of all light the soldiers take amid it (else Villagers.SPEC_LIGHT):
## less, or they stand out of the night like cut-outs.
const LIT := Color(0.73, 0.73, 0.73)
## How far the moon comes out for a fight (1: DayNightCycle's full moon): not
## any more, the night itself is light enough (DayNightCycle.NIGHT_MOON).
const MOON := 0.0
## Hit flashes and blade streaks by full night, against by day.
const GLARE := 0.01

var on := true
var spearmen: Spearmen
var outlaws: Outlaws
var day_night: DayNightCycle
var view: Node3D
var land: Land
## 0 (as ever) .. 1.
var amount := 0.0
var _hold := 0.0
## The soldiers in firelight now: their sprite -> how much (0..1).
var _lit := {}
## How many torches are about each spot: cell (NEAR_CELL wide) -> how many,
## each shared out over the four nearest.
var _about := {}
const NEAR_CELL := 3.0
var _fires := PackedVector2Array()
var _rivals: Array[Vector4] = []


func setup(p_spearmen: Spearmen, p_outlaws: Outlaws, p_view: Node3D) -> void:
	spearmen = p_spearmen
	outlaws = p_outlaws
	view = p_view
	land = get_parent() as Land


## Those fighting near the view.
func _fighters() -> PackedVector2Array:
	var mid := Vector2(view.global_position.x, view.global_position.z)
	var out := PackedVector2Array()
	for i in spearmen.count():
		var s := spearmen.man(i)
		if s.state in [Spearmen.St.CHASE, Spearmen.St.STAB] and not s.down and s.pos.distance_to(mid) < NEAR:
			out.append(s.pos)
	for o in outlaws.fighters():
		if o.sprite.visible and o.pos.distance_to(mid) < NEAR:
			out.append(o.pos)
	return out


func _process(delta: float) -> void:
	if day_night == null or spearmen == null:
		return
	var night := day_night.night
	FightMotion.glare = lerpf(1.0, GLARE, night) if on else 1.0
	var who := _fighters() if on and night > 0.05 else PackedVector2Array()
	_hold = 2.5 if who.size() >= 2 else _hold - delta
	var was := amount
	amount = move_toward(amount, night if on and _hold > 0.0 else 0.0, delta / EASE)
	if amount <= 0.0 and was <= 0.0:
		return
	day_night.moonlit = amount * MOON
	var light := Villagers.SPEC_LIGHT.lerp(LIT, amount)
	var here := {} # sprite -> his torch's light (null: he has none)
	for i in spearmen.count():
		var s := spearmen.man(i)
		s.sprite.modulate = light
		here[s.sprite] = s.light
	for o in outlaws.fighters():
		if o.soldier:
			o.sprite.modulate = light
			here[o.sprite] = o.light
	if spearmen.fx: # (the dead lie in the same light)
		for f: FightFx.Fallen in spearmen.fx.lying():
			f.sprite.modulate = light
			here[f.sprite] = null
	_torches(here)
	for o in outlaws.fighters():
		if o.soldier and o.light != null and o.light.visible:
			_rivals.append(Vector4(o.pos.x, o.pos.y, Villagers.TORCH_RADIUS, 0.75 * amount))
	for x: Variant in _lit.keys():
		if not is_instance_valid(x):
			_lit.erase(x)
		elif not here.has(x): # (no longer fighting)
			_warm(x, null, 0.0, delta)
	for x: Sprite3D in here:
		_warm(x, here[x], amount, delta)


## The torches carried: on the ground (those nearest the view, if there are
## too many), and how many are about each spot. The ground takes them from
## here, not as lights.
func _torches(here: Dictionary) -> void:
	_about.clear()
	_fires = land.village().fires + land.village().small_fires
	_rivals.clear()
	var at: Array[Vector3] = []
	for x: Sprite3D in here:
		var l := here[x] as OmniLight3D
		if l == null:
			continue
		l.light_cull_mask = 0xFFFFF if amount <= 0.0 else 0xFFFFF & ~Land.LAYER_TERRAIN
		if not l.visible or not x.visible:
			continue
		var p := l.global_position
		at.append(p)
		_share(Vector2(p.x, p.z))
	if at.size() > TORCHES:
		var mid := view.global_position
		at.sort_custom(func(a: Vector3, b: Vector3) -> bool:
			return a.distance_squared_to(mid) < b.distance_squared_to(mid))
	var out := PackedVector4Array()
	for i in mini(at.size(), TORCHES):
		out.append(Vector4(at[i].x, at[i].z, RADIUS, _flicker(i)))
	var n := out.size()
	out.resize(TORCHES)
	var ground := land.terrain().material_override as ShaderMaterial
	ground.set_shader_parameter("fight_torches", out)
	ground.set_shader_parameter("fight_count", n)
	ground.set_shader_parameter("fight_light", Vector3(COLOR.r, COLOR.g, COLOR.b) * ENERGY * amount)


func _share(p: Vector2) -> void:
	var q := p / NEAR_CELL
	var c := q.floor()
	var f := q - c
	for i in 4:
		var o := Vector2(i & 1, i >> 1)
		var w := (f.x if o.x > 0.0 else 1.0 - f.x) * (f.y if o.y > 0.0 else 1.0 - f.y)
		_about[c + o] = float(_about.get(c + o, 0.0)) + w


func _torches_about(p: Vector2) -> float:
	var q := p / NEAR_CELL
	var c := q.floor()
	var f := q - c
	var n := 0.0
	for i in 4:
		var o := Vector2(i & 1, i >> 1)
		n += float(_about.get(c + o, 0.0)) * (f.x if o.x > 0.0 else 1.0 - f.x) * (f.y if o.y > 0.0 else 1.0 - f.y)
	return n


## The firelight on a soldier (`sprite`, his torch's light `torch`) eases
## toward `goal`.
func _warm(sprite: Sprite3D, torch: OmniLight3D, goal: float, delta: float) -> void:
	var k := move_toward(_lit.get(sprite, 0.0), goal, delta / MEN_EASE)
	var m := sprite.material_override as ShaderMaterial
	if m == null:
		return
	m.set_shader_parameter("firelit", k)
	if k <= 0.0:
		_lit.erase(sprite)
		return
	_lit[sprite] = k
	var at := sprite.global_position
	var flat := Vector2(at.x, at.z)
	var near := minf(_torches_about(flat) * OTHERS, OTHERS_MOST)
	for f: Vector2 in _fires:
		var far := 1.0 - minf(flat.distance_to(f) / FIRE_REACH, 1.0)
		near += FIRE * far * far
	m.set_shader_parameter("firelight", Vector3(MEN.r, MEN.g, MEN.b))
	m.set_shader_parameter("fire_near", near)
	var cam := get_viewport().get_camera_3d()
	if torch == null or not torch.visible or cam == null:
		m.set_shader_parameter("flame", Vector3.ZERO)
		return
	# Where the flame is on his sheet (pixels; the shader works in them).
	var cell := (sprite.texture.get_size() / Vector2(sprite.hframes, sprite.vframes)).floor()
	var d := (torch.global_position - at) / CameraController.SPRITE_PIXEL
	var side := d.dot(cam.global_basis.x) * (-1.0 if sprite.flip_h else 1.0)
	var tip := Vector2(cell.x * 0.5 + side, cell.y + sprite.offset.y - d.dot(cam.global_basis.y))
	tip += Vector2(sprite.frame_coords) * cell
	m.set_shader_parameter("flame", Vector3(tip.x, tip.y, OWN))


func _flicker(i: int) -> float:
	var t := Time.get_ticks_msec() * 0.001 + i * 3.7
	return 0.94 + 0.04 * sin(t * 7.3) + 0.02 * sin(t * 17.1)


## The rivals' torches lift the dark round them as our men's do (HeatShade, as
## Spearmen.torch_points).
func torch_points() -> Array:
	return _rivals if amount > 0.0 else []
