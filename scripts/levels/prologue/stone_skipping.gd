@tool
class_name StoneSkipping
extends Node3D
## Skipping stones on a pond: a right click on its water (the story takes
## it: PlayerControls.ground_command, accepts()) and the
## player throws at that spot - from where he stands if he is at the water's
## edge, else he heads for the spot and stops at the edge on his way. He
## faces it and throws (his sheet's "throw" row): the pebble flies out to the
## spot, its shadow on the water under it, and hops on the same way in ever
## shorter arcs - a foam ring and a burst at every touch (painted by the
## pond's floor, PavedFloor: level_floor's skip_rings), the count over each -
## and sinks; sooner, if the next hop would take it out of the water. How
## often it skips is luck (SKIP_WEIGHTS). The node stands on the shore of its
## pond (the nearest Pond) at the water's height; `direction` (degrees on
## the map: 0 = +x, 90 = +z) and `first_hop` place the first prompt's point
## out on the water (prompt_spot).

## Every throw: how many times it skipped.
signal skipped(count: int)

@export var direction := 0.0
## The first prompt's point: this far out on the water (metres); also the
## longest the first hop after the touch gets.
@export var first_hop := 2.4

const HOP_SHRINK := 0.72
const STONE_SPEED := 7.0
## Where the pebble leaves his hand: this high, a little toward the pond.
const HAND_HEIGHT := 0.55
const HAND_REACH := 0.3
## His throw row's frame rate; the pebble leaves on its second frame.
const THROW_FPS := 10.0
## Within this of the water's edge (m) he throws from where
## he stands; farther, he walks to it first.
const STAND_OUT := 0.6
## Clicks count this far outside the shore (its edge is ragged); touches
## stay this far inside it.
const CLICK_OUT := 0.1
const WET_IN := 0.45
## The stone touches down at least this far from him (m).
const MIN_REACH := 1.2
## The chances of 0..7 skips (a flat sink to a lucky seven).
const SKIP_WEIGHTS := [0.06, 0.12, 0.2, 0.22, 0.18, 0.12, 0.07, 0.03]
const PLOP := preload("res://audio/plop_high.wav")
## Ring sizes (level_floor's skip_rings w): the first touch, how much less
## each later one, the sink.
const RING_SIZE := 1.0
const RING_LESS := 0.08
const SINK_SIZE := 1.6
## The count over a touch: how long it shows, how far it rises (px), how
## high over the water it starts (m).
const POP_TIME := 0.9
const POP_RISE := 6.0
const POP_LIFT := 0.5

## Walking to the edge or a stone in the air (the story waits for it).
var throwing := false

var _plop: AudioStreamPlayer
var _rng := RandomNumberGenerator.new()
var _stone: Sprite3D
## Touches on the water: [map point, age, size].
var _rings: Array = []
## Counts showing: [Label, world point, age].
var _pops: Array = []
var _pop_layer: CanvasLayer
var _floors_dirty := false
## The floors that paint water (PavedFloor), found at the first throw.
var _floors: Array = []


func _ready() -> void:
	_rng.randomize()
	if Engine.is_editor_hint():
		return
	_plop = AudioStreamPlayer.new()
	_plop.stream = PLOP
	_plop.volume_db = -10.0
	add_child(_plop)
	_pop_layer = CanvasLayer.new()
	_pop_layer.layer = 7 # over the level's UI, under the story's HUD
	add_child(_pop_layer)
	# Counts placed after the pixel view has snapped its camera.
	process_priority = 1000


func map_position() -> Vector2:
	return Vector2(global_position.x, global_position.z)


## A click at map point `p` is on the pond's water.
func accepts(p: Vector2) -> bool:
	return _pond() != null and _within_shore(p, CLICK_OUT)


## The water under the cursor (Vector3), or null - also while a stone is
## out or the controls are off (a WorldPrompts target: the prompt shows
## over it).
func cursor_water() -> Variant:
	var lvl := _level()
	if throwing or lvl == null or lvl.controls == null or not lvl.controls.enabled:
		return null
	var hit: Variant = lvl.controls.ground_at(get_tree().root.get_mouse_position())
	if hit == null or not accepts(Vector2(hit.x, hit.z)):
		return null
	return hit


## A point out on the water by the node, for the first prompt.
func prompt_spot() -> Vector3:
	var d := _dir()
	return global_position + Vector3(d.x, 0.0, d.y) * first_hop


## `by` skips a stone at map point `target` (on the water): walks to the
## water's edge on his way first if he isn't at it (sent elsewhere on the
## way, he doesn't throw). Returns how often it skipped (-1: no throw).
func throw_at(by: PlayerRider, target: Vector2) -> int:
	var pond := _pond()
	if throwing or pond == null:
		return -1
	throwing = true
	target = _inside(target, WET_IN)
	if not _within_shore(by.map_position(), STAND_OUT) and _edge_is_nearer(by, target):
		by.walk_to(_edge_on_way(by.map_position(), target))
		var orders := by.walk_orders
		while by.is_moving() and by.walk_orders == orders and by.follow_target == null:
			await get_tree().process_frame
		if by.walk_orders != orders or by.follow_target != null:
			throwing = false
			return -1
	var from := by.map_position()
	var v := target - from
	if v.length() < MIN_REACH:
		var away := v.normalized() if v.length() > 0.01 else (target - _pond_center()).normalized()
		target = _inside(from + away * MIN_REACH, WET_IN)
	var dir := (target - from).normalized()
	var dist := from.distance_to(target)
	var water := global_position.y
	by.face_toward(target)
	if by.foot_row("throw") > 0:
		by.play("throw", THROW_FPS)
		await get_tree().create_timer(1.0 / THROW_FPS, false).timeout
	var at := by.global_position + Vector3.UP * HAND_HEIGHT + Vector3(dir.x, 0.0, dir.y) * HAND_REACH
	_stone = _pixel_sprite(_pebble())
	_stone.name = "SkippingStone"
	_stone.shaded = false
	_stone.offset = Vector2(-2.5, 0.0) # its foot on the point: never dips under the water
	get_parent().add_child(_stone)
	_stone.global_position = at
	var count := _skips()
	var speed := STONE_SPEED * (1.0 + dist / 12.0)
	var arc := 0.5 + 0.06 * dist
	var hop := clampf(dist * 0.6, 1.0, first_hop)
	var to := Vector3(target.x, water, target.y)
	var skips := 0
	for k in count + 1:
		await _arc(at, to, arc, Vector2(to.x - at.x, to.z - at.z).length() / speed)
		var here := Vector2(to.x, to.z)
		var sink := k == count or not _within_shore(here + dir * hop, -WET_IN)
		_rings.append([here, 0.0, SINK_SIZE if sink else maxf(RING_SIZE - RING_LESS * k, 0.4)])
		_plop.pitch_scale = (0.75 if sink else 1.3 - k * 0.06) * _rng.randf_range(0.95, 1.05)
		_plop.play()
		if sink:
			break
		skips += 1
		_pop(str(skips), to)
		at = to
		to = Vector3(here.x + dir.x * hop, water, here.y + dir.y * hop)
		arc = 0.16 * hop
		speed = STONE_SPEED
		hop *= HOP_SHRINK
	_stone.queue_free()
	_stone = null
	throwing = false
	skipped.emit(skips)
	return skips


func _dir() -> Vector2:
	return Vector2(cos(deg_to_rad(direction)), sin(deg_to_rad(direction)))


func _skips() -> int:
	var r := _rng.randf()
	for i in SKIP_WEIGHTS.size():
		r -= SKIP_WEIGHTS[i]
		if r <= 0.0:
			return i
	return SKIP_WEIGHTS.size() - 1


## The pond the node stands by (nearest), or null.
func _pond() -> Pond:
	var best: Pond = null
	for n in get_tree().get_nodes_in_group(&"pond"):
		var p := n as Pond
		if p and (best == null or p.global_position.distance_to(global_position) < best.global_position.distance_to(global_position)):
			best = p
	return best


func _pond_center() -> Vector2:
	var p := _pond()
	return Vector2(p.global_position.x, p.global_position.z)


## Whether p is inside the shoreline grown by `out` (m).
func _within_shore(p: Vector2, out: float) -> bool:
	var pond := _pond()
	if pond.shore.size() >= 3:
		return pond.shore_distance(p) <= out
	var r := (pond.radius + Vector2.ONE * out).max(Vector2.ONE * 0.1)
	return ((p - _pond_center()) / r).length() <= 1.0


## `p` pulled in to `margin` inside the shore.
func _inside(p: Vector2, margin: float) -> Vector2:
	var pond := _pond()
	if pond.shore.size() >= 3:
		if pond.shore_distance(p) <= -margin:
			return p
		var nearest := pond.closest_shore(p)
		return nearest[0] + nearest[1] * margin
	var c := _pond_center()
	var r := (pond.radius - Vector2.ONE * margin).max(Vector2.ONE * 0.1)
	var q := (p - c) / r
	return c + q.normalized() * r if q.length() > 1.0 else p


## Where the way from `from` (outside) to `to` (on the water) reaches the
## water's edge, STAND_OUT out.
func _edge_on_way(from: Vector2, to: Vector2) -> Vector2:
	var pond := _pond()
	if pond.shore.size() >= 3:
		# Find the first bank along the approach, including a concave inlet.
		var steps := maxi(1, ceili(from.distance_to(to) / 0.25))
		for i in range(1, steps + 1):
			var hi := float(i) / steps
			if pond.shore_distance(from.lerp(to, hi)) > STAND_OUT:
				continue
			var lo := float(i - 1) / steps
			for j in 8:
				var mid := (lo + hi) * 0.5
				if pond.shore_distance(from.lerp(to, mid)) > STAND_OUT:
					lo = mid
				else:
					hi = mid
			return from.lerp(to, hi)
		return from
	var r := pond.radius + Vector2.ONE * STAND_OUT
	var a := (from - _pond_center()) / r
	var d := (to - from) / r
	var qa := d.dot(d)
	var qb := 2.0 * a.dot(d)
	var qc := a.dot(a) - 1.0
	var disc := qb * qb - 4.0 * qa * qc
	if qa < 0.0001 or disc < 0.0:
		return from
	var t := clampf((-qb - sqrt(disc)) / (2.0 * qa), 0.0, 1.0)
	return from + (to - from) * t


## Walking for the edge would end nearer `target` than he stands (where the
## shore can't be stood on - rim stones, reeds - the walk ends on the
## nearest ground he can, which may be no nearer, or behind him).
func _edge_is_nearer(by: PlayerRider, target: Vector2) -> bool:
	if by.ground == null:
		return false
	var from := by.map_position()
	var path := by.ground.walk_path(from, _edge_on_way(from, target))
	return not path.is_empty() and path[path.size() - 1].distance_to(target) < from.distance_to(target) - 0.3


func _process(delta: float) -> void:
	if Engine.is_editor_hint():
		return
	for r in _rings:
		r[1] += delta
	_rings = _rings.filter(func(r: Array) -> bool: return r[1] < 0.9 + 0.5 * r[2])
	if not _rings.is_empty() or _stone != null or _floors_dirty:
		_paint_water()
	_place_pops(delta)


## Flies the stone from a to b over `secs`, `height` over the line between.
func _arc(a: Vector3, b: Vector3, height: float, secs: float) -> void:
	var t := 0.0
	while t < secs:
		t += get_process_delta_time()
		var u := minf(t / secs, 1.0)
		_stone.global_position = a.lerp(b, u) + Vector3.UP * height * 4.0 * u * (1.0 - u)
		await get_tree().process_frame


## The touches and the stone's shadow to the floors that paint the water.
func _paint_water() -> void:
	var rings := PackedVector4Array()
	for r in _rings.slice(-12):
		rings.append(Vector4(r[0].x, r[0].y, r[1], r[2]))
	var stone := Vector4.ZERO
	if _stone != null:
		stone = Vector4(_stone.global_position.x, _stone.global_position.z, 0.0, 1.0)
	if _floors.is_empty():
		_floors = get_tree().root.find_children("*", "PavedFloor", true, false)
	for f in _floors:
		if not is_instance_valid(f):
			continue
		var m := (f as GeometryInstance3D).material_override as ShaderMaterial
		if m == null:
			continue
		if not rings.is_empty():
			m.set_shader_parameter("skip_rings", rings)
		m.set_shader_parameter("skip_ring_count", rings.size())
		m.set_shader_parameter("skip_stone", stone)
	# Once more after the last ring and the stone are gone: clears them.
	_floors_dirty = not rings.is_empty() or _stone != null


## The count over a touch, rising a little and fading.
func _pop(text: String, at: Vector3) -> void:
	var l := Label.new()
	l.theme_type_variation = "TitleLabel"
	l.text = text
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_pop_layer.add_child(l)
	_pops.append([l, at + Vector3.UP * POP_LIFT, 0.0])
	_place_pops(0.0)


func _place_pops(delta: float) -> void:
	if _pops.is_empty():
		return
	var cam := _camera()
	for p in _pops:
		p[2] += delta
		var l: Label = p[0]
		var u: float = p[2] / POP_TIME
		if cam == null or cam.is_position_behind(p[1]):
			l.visible = false
			continue
		l.reset_size()
		var vs := cam.get_viewport().get_visible_rect().size
		var s := cam.unproject_position(p[1]) / vs * _pop_layer.get_viewport().get_visible_rect().size
		l.position = (s - l.size * 0.5 - Vector2(0.0, POP_RISE * minf(u * 2.0, 1.0))).round()
		l.modulate.a = 1.0 if u < 0.6 else maxf(1.0 - (u - 0.6) / 0.4, 0.0)
		l.visible = true
	for p in _pops.filter(func(p: Array) -> bool: return p[2] >= POP_TIME):
		(p[0] as Label).queue_free()
	_pops = _pops.filter(func(p: Array) -> bool: return p[2] < POP_TIME)


func _level() -> Level:
	return get_tree().current_scene as Level


## The unsnapped gameplay camera: it projects where the (shifted) image
## shows things (the texel-snapped render camera is up to a texel off).
func _camera() -> Camera3D:
	var lvl := _level()
	if lvl and lvl.rig and lvl.rig.camera:
		return lvl.rig.camera
	return get_viewport().get_camera_3d()


func _pixel_sprite(img: Image) -> Sprite3D:
	var s := Sprite3D.new()
	s.texture = ImageTexture.create_from_image(img)
	s.pixel_size = CameraController.SPRITE_PIXEL
	s.centered = false
	s.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	s.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	s.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
	s.shaded = true
	s.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	Villagers.lit(s)
	return s


## The stone in flight: flat, pale on top, with the dark outline - it reads
## over the dark water.
static func _pebble() -> Image:
	return _image([
		".###.",
		"#ooo#",
		"#xxo#",
		".###.",
	], Color(0.72, 0.7, 0.66), Color(0.5, 0.48, 0.45))


static func _image(rows: Array, light: Color, mid: Color) -> Image:
	var w: int = (rows[0] as String).length()
	var img := Image.create_empty(w, rows.size(), false, Image.FORMAT_RGBA8)
	var cols := {"#": Color(0.13, 0.11, 0.12), "o": light, "x": mid}
	for y in rows.size():
		for x in w:
			var c: String = rows[y][x]
			if cols.has(c):
				img.set_pixel(x, y, cols[c])
	return img
