class_name Travellers
extends Node3D
## Chapter I's stranded travellers (RoadHome, Phase II): four refugees from
## the war by their overturned wagon on the road in (WagonWreck), set
## upon in broad daylight by the beasts of a nest close by - outlaws shot
## it to rob them while the beasts kept them busy. The outlaws are drawn by
## this class too (flee: they run off with the loot as the lord comes). They can
## die: the monsters' stings (Monsters.stung, through hurt) take their
## HEALTH, and the dead lie where they fell. Once the fight is over the
## survivors come along with the lord (follow: walking after him his way -
## his road, his bridges - in file a little behind, the walk planned again
## as he moves on) and, once
## he is home and the story lets them (home_open), walk up to the home fire
## and join the village there (Villagers.join): Bram as a master carpenter
## - which nobody knows on the road: they all wear plain, undyed cloth
## until then.

signal died(person: String, pos: Vector2)
signal joined(person: String, index: int)
## Stung (for the hit sound).
signal damaged(pos: Vector2)
## A stroke of their work in place (Traveller.work) lands: whose, the work,
## where they stand.
signal struck(person: String, kind: String, pos: Vector2)

## Who they are: their name, craft (Buildings.CRAFTS; "": Folk), look
## [tunic, hair], voice (mumble pitch) and bubble tint.
const PEOPLE := [
	{"name": "Bram", "craft": "carpenter", "look": [Color("8a7e68"), Color("4a3426")], "voice": 0.86, "bubble": Color("5a4218")},
	{"name": "Ilse", "craft": "", "look": [Color("6f8a52"), Color("c8a060")], "voice": 1.22, "bubble": Color("2c4a22")},
	{"name": "Tobin", "craft": "", "look": [Color("a0603a"), Color("3a2a20")], "voice": 1.38, "bubble": Color("4a2a5a")},
	{"name": "Marit", "craft": "", "look": [Color("7a6a9a"), Color("e8e0d0")], "voice": 1.02, "bubble": Color("5c2440")},
]
const HEALTH := 36.0
## Each one's face in their bubbles, by name (if drawn).
const PORTRAITS := "res://sprites/characters/portraits/%s.png"
## Round the wagon: each stands HUDDLE from it on the side away from the
## nest (spread out), steps to another spot when stung (SCRAMBLE s).
const HUDDLE := Vector2(1.6, 2.8)
const SCRAMBLE := 0.6
const SPEED := 1.1
const RUN_SPEED := 2.6
const WALK_FPS := 8.0
const WALK_FPS_MAX := 14.0
## Following: each walks the way to the lord, no closer than their place in
## his file (WalkPaths.file_room: behind his spearmen, one after another);
## standing, they set out again once he rides off, or is FOLLOW_LEAVE
## further while he stands. The walk is planned again at most every
## TRAIL_REPLAN s, once he moved REPLAN_MOVE (or TRAIL_FAR of the way
## between them, far behind). Running off, they keep FOLLOW_SPREAD apart.
const FOLLOW_SPREAD := 0.8
const FOLLOW_LEAVE := 1.4
const FOLLOW_SPEED := 3.1
const TRAIL_REPLAN := 0.25
const TRAIL_FAR := 0.15
## Running off (flee): gone at the walk's end, or after FLEE_TIME s.
const FLEE_SPEED := 3.6
const FLEE_TIME := 5.0
const REPLAN := 0.8
const REPLAN_MOVE := 1.2
## Home: they walk up to HOME_STAND from the fire and join within
## HOME_JOIN of it (or at their walk's end); a refused join is tried again
## after JOIN_RETRY s.
const HOME_STAND := 2.6
const HOME_JOIN := 3.6
const JOIN_RETRY := 1.0
## At a fire (order_fire): throwing earth on it with a spade, as the
## villagers do (Villagers.work_frame_at; the clods and the thud at each
## stroke: Villagers.dig_at).
const FIRE_TOOL := "spade"
## At work in place (Traveller.work): they stop and look at the lord while
## he is this close; "pump" (bellows) bends them over and up again this
## many times a second.
const WORK_PAUSE := 4.5
const PUMP_RATE := 0.75

## Led (`led`: the wagon's party): while the fight is on they come after
## the lord once he is LEAD_OFF from the wagon (he leads them off); sent
## somewhere and standing there, they come after him again once he is
## ORDER_LEASH off and riding on.
const LEAD_OFF := 12.0
const ORDER_LEASH := 16.0

enum Mode { HUDDLE, FOLLOW, HOME, FLEE }
## A direct order (the player's, while they follow: RoadHome.story_command):
## NONE - the group's way (mode); GO - to `order_at`, and stand there; FIRE -
## to beside `fire` and beat it out; LORD - after the lord, whatever the
## group does (huddled at the wagon: he leads them off).
enum Order { NONE, GO, FIRE, LORD }

class Traveller:
	var name := ""
	var craft := ""
	var sprite: Sprite3D
	var bar: Sprite3D
	## Art pixels from the feet to the bar's foot (just over the head).
	var bar_lift := 0.0
	var dead_tex: Texture2D
	var voice: RoadHome.Voice
	var pos := Vector2.ZERO
	var path := PackedVector2Array()
	var path_i := 0
	var anim := 0.0
	var speed := SPEED
	var health := HEALTH
	var alive := true
	var gone := false
	var goal := Vector2.INF
	var replan := 0.0
	## Walking after the lord (FOLLOW), not standing.
	var trailing := false
	var join_wait := 0.0
	var flee_left := 0.0
	var order := Order.NONE
	var fire: Node3D
	var beat := 0.0
	var stroke := -1
	## At work where they stand (standing about, HUDDLE: once at their
	## walk's end) - a villager's work motion (Villagers.WORK_KINDS) or
	## "pump" (over bellows) - turned to `work_face`; "": they just stand.
	var work := ""
	var work_face := Vector2.INF
	var work_t := 0.0
	var work_beat := -1


var map: Land
var level: Level
## Stings do nothing while set (until the lord has come up: the fight is
## his to win, not lost before he gets there).
var protect := true
## Once set they walk to the home fire and join the village.
var home_open := false
## The wagon's party (RoadHome): the player can order them in the fight
## too, and they come after him on their own (LEAD_OFF, ORDER_LEASH). Off
## for a story's figures it leads itself (a guide, a captive).
var led := false
var mode := Mode.HUDDLE
## Standing about, they look at the lord (else at the nearest monster).
var face_lord := false
## Their health bars show all the while (in danger: the fight), not only
## once hurt.
var bars := false
var people_list: Array[Traveller] = []
var _wagon := Vector2.ZERO
var _away := Vector2.RIGHT
var _rng := RandomNumberGenerator.new()


## Puts them round the wagon at `at`, on its side away from `away_from`
## (the nest) - or, not `spread`, the one of `who` right there, looking at
## the lord (RoadHome's keeper of the fire). `who`: as PEOPLE.
func setup(p_level: Level, at: Vector2, away_from: Vector2, who: Array = PEOPLE, spread := true) -> void:
	level = p_level
	map = (p_level as Chapter1).map
	_wagon = at
	_away = (at - away_from).normalized() if at.distance_to(away_from) > 0.1 else Vector2.RIGHT
	_rng.seed = map.generator.settings.world_seed + 31
	face_lord = not spread
	var src := Villagers.rgba(load(Villagers.SHEET))
	for i in who.size():
		var d: Dictionary = who[i]
		var t := Traveller.new()
		t.name = d.name
		t.craft = d.craft
		var look: Array = d.look
		var tex := HamletFolk._dressed(src, look[0], look[1])
		# (The villagers' whole sheet, in their colours: they walk and work
		# as the villagers do.)
		var vg := map.villagers()
		var sheet := vg.folk_sheet(look[0], look[1])
		t.sprite = _sprite(sheet, Villagers.FRAMES, vg.sheet_rows())
		add_child(t.sprite)
		t.bar = Villagers.health_bar()
		add_child(t.bar)
		var fw := sheet.get_width() / Villagers.FRAMES
		var fh := sheet.get_height() / vg.sheet_rows()
		var stand := sheet.get_image().get_region(Rect2i(0, 0, fw, fh))
		t.bar_lift = fh - stand.get_used_rect().position.y + 1.0
		t.dead_tex = _lying(tex)
		t.pos = _huddle_spot(i) if spread else map.player_paths.walkable_position(at)
		var v := RoadHome.Voice.new()
		v.name = "Voice" + t.name
		v.figure = t.sprite
		v.process_priority = -10
		v.set_meta("voice", d.voice)
		v.set_meta("bubble", d.bubble)
		var face := PORTRAITS % String(d.name).to_lower()
		if ResourceLoader.exists(face):
			v.set_meta("portrait", load(face))
		add_child(v)
		t.voice = v
		people_list.append(t)
		_place(t)


## The one called `person` (null if none).
func by_name(person: String) -> Traveller:
	for t in people_list:
		if t.name == person:
			return t
	return null


## Those still alive (joined or not).
func living() -> Array[Traveller]:
	return people_list.filter(func(t: Traveller) -> bool: return t.alive)


func dead() -> Array[Traveller]:
	return people_list.filter(func(t: Traveller) -> bool: return not t.alive)


## Out here for the monsters (Monsters.prey): the living, not yet joined.
func people() -> Dictionary:
	var out := {}
	for t in people_list:
		if t.alive and not t.gone:
			out[t] = t.pos
	return out


## A sting (Monsters.stung): it takes their health; at none left they die.
func hurt(target: Object, amount: float) -> void:
	if protect or amount <= 0.0 or not (target is Traveller):
		return
	var t := target as Traveller
	if not people_list.has(t) or not t.alive or t.gone:
		return
	t.health -= amount
	damaged.emit(t.pos)
	if t.health <= 0.0:
		_die(t)
	elif mode == Mode.HUDDLE:
		# Scramble to another spot round the wagon.
		var to := _huddle_spot(_rng.randi() % people_list.size(), true)
		t.path = PackedVector2Array([to])
		t.path_i = 0
		t.speed = RUN_SPEED


## They come along with the lord (their walks planned in turn, not all in
## one frame).
func follow() -> void:
	mode = Mode.FOLLOW
	for i in people_list.size():
		var t := people_list[i]
		if t.order == Order.LORD or led:
			# The group's way now (led: whatever he told them in the fight -
			# "come with us" means now).
			t.order = Order.NONE
			t.fire = null
		t.path = PackedVector2Array()
		t.path_i = 0
		t.goal = Vector2.INF
		t.replan = REPLAN * i / float(people_list.size())


## Their figures, each in its place in people_list - null for one who
## can't be ordered now (only while they follow, before they join; led,
## in the fight too): the player picks them (MapControls.story_units).
func figures() -> Array:
	var out := []
	var open := mode == Mode.FOLLOW or (led and mode == Mode.HUDDLE and not protect)
	for t in people_list:
		var free := t.alive and not t.gone and open and not home_open
		out.append(t.sprite if free else null)
	return out


## The player's orders (while they follow): to `at`, and stand there.
func order_go(t: Traveller, at: Vector2) -> void:
	t.order = Order.GO
	t.fire = null
	_set_out(t, at)


## To `stand`, then beat fire `f` out (at_fire counts them, there).
func order_fire(t: Traveller, f: Node3D, stand: Vector2) -> void:
	t.order = Order.FIRE
	t.fire = f
	t.beat = randf() * 1.0 # (not all in step: a stroke takes about a second)
	t.stroke = -1
	_set_out(t, stand)


## After the lord again (huddled at the wagon: he leads them off).
func order_follow(t: Traveller) -> void:
	t.order = Order.NONE if mode == Mode.FOLLOW else Order.LORD
	t.fire = null
	t.goal = Vector2.INF


## Every order let go: all after the lord again.
func clear_orders() -> void:
	for t in people_list:
		order_follow(t)


## How many are at fire `f`, beating it.
func at_fire(f: Object) -> int:
	var n := 0
	for t in people_list:
		if t.alive and not t.gone and t.order == Order.FIRE and t.fire == f and t.path_i >= t.path.size():
			n += 1
	return n


## Fire `f` is out: those at it stand where they are.
func fire_out(f: Object) -> void:
	for t in people_list:
		if t.order == Order.FIRE and t.fire == f:
			t.order = Order.GO
			t.fire = null


## Carrying out an order: the walk, then standing - or at a fire, beating
## it, turned to it.
func _obey(t: Traveller, delta: float) -> void:
	if _walk(t, FOLLOW_SPEED, delta):
		return
	if t.order == Order.FIRE and is_instance_valid(t.fire):
		var at := Vector2(t.fire.global_position.x, t.fire.global_position.z)
		_face(t, at - t.pos)
		t.beat += delta
		var vg := map.villagers()
		var w: Array = vg.work_frame_at(FIRE_TOOL, t.beat)
		if int(w[0]) < 0:
			t.sprite.frame = 1 + (int(t.beat * 6.0) % 2) * 2
			return
		t.sprite.frame = int(w[0])
		if int(w[1]) != t.stroke:
			t.stroke = int(w[1])
			if t.stroke == Villagers.work_hit_frame(FIRE_TOOL):
				vg.dig_at(t.pos, at)
	else:
		_stand(t, level.player.map_position() - t.pos)


## They run off to around `to` as fast as they can, and are gone there
## (the outlaws, making off into the wood).
func flee(to: Vector2) -> void:
	mode = Mode.FLEE
	for i in people_list.size():
		var t := people_list[i]
		t.flee_left = FLEE_TIME
		_set_out(t, to + Vector2.from_angle(i * 2.1) * FOLLOW_SPREAD * 2.0)


func _die(t: Traveller) -> void:
	t.alive = false
	t.health = 0.0
	t.path = PackedVector2Array()
	t.path_i = 0
	t.sprite.texture = t.dead_tex
	t.sprite.hframes = 1
	t.sprite.vframes = 1
	t.sprite.frame = 0
	t.sprite.offset = Vector2(-t.dead_tex.get_width() * 0.5, -1.0)
	t.bar.visible = false
	map.spearmen().fx.decay(t.sprite)
	died.emit(t.name, t.pos)


func _process(delta: float) -> void:
	if map == null:
		return
	var lord := level.player.map_position()
	var fp := map.fire_position()
	var fire := Vector2(fp.x, fp.z)
	for t in people_list:
		if not t.alive or t.gone:
			continue
		t.replan -= delta
		t.join_wait -= delta
		if led and mode == Mode.HUDDLE and not protect and t.order == Order.NONE \
				and lord.distance_to(_wagon) > LEAD_OFF:
			t.order = Order.LORD # (he leads them off: they come along)
			t.goal = Vector2.INF
		if t.order != Order.NONE and (mode == Mode.FOLLOW or (led and mode == Mode.HUDDLE)):
			if led:
				_lead_on(t, lord)
			if t.order == Order.LORD:
				_follow(t, lord, delta)
			else:
				_obey(t, delta)
			_place(t)
			continue
		match mode:
			Mode.HUDDLE:
				if not _walk(t, t.speed, delta):
					t.speed = SPEED
					if t.work != "" and t.pos.distance_to(lord) > WORK_PAUSE:
						_work(t, delta)
					else:
						_stand(t, (lord if face_lord else _threat(t.pos)) - t.pos)
			Mode.FOLLOW:
				if home_open:
					_go_home(t, fire, delta)
				else:
					_follow(t, lord, delta)
			Mode.FLEE:
				t.flee_left -= delta
				if not _walk(t, FLEE_SPEED, delta) or t.flee_left <= 0.0:
					t.gone = true
					t.sprite.visible = false
					t.bar.visible = false
					continue
		_place(t)


## Sent somewhere and standing there, he rode on ORDER_LEASH off: after
## him again (led only).
func _lead_on(t: Traveller, lord: Vector2) -> void:
	if t.order != Order.GO or t.path_i < t.path.size() or not level.player.is_moving():
		return
	if t.pos.distance_to(lord) > ORDER_LEASH:
		t.order = Order.NONE if mode == Mode.FOLLOW else Order.LORD
		t.goal = Vector2.INF


## After the lord, his way: the walk to him (planned again as he moves
## on), no closer than their place in his file; there they stand.
func _follow(t: Traveller, lord: Vector2, delta: float) -> void:
	var far := t.pos.distance_to(lord)
	if t.replan <= 0.0 and (t.goal == Vector2.INF or lord.distance_to(t.goal) > maxf(REPLAN_MOVE, far * TRAIL_FAR)):
		_set_out(t, lord, true)
		t.replan = TRAIL_REPLAN
	var room := WalkPaths.file_room(level.player, t, t.pos,
		WalkPaths.distance_along(t.pos, t.path, t.path_i, lord))
	var go := 0.0 if t.trailing or level.player.is_moving() else FOLLOW_LEAVE
	t.trailing = room > go and _walk(t, FOLLOW_SPEED, delta, room)
	if not t.trailing:
		_stand(t, lord - t.pos)
		if t.path_i >= t.path.size() and room > go and t.replan <= 0.0:
			t.goal = Vector2.INF # at the walk's end, he further on: plan it again


## Up to the home fire (to HOME_STAND from it, on their side) and in.
func _go_home(t: Traveller, fire: Vector2, delta: float) -> void:
	var stand := fire + (t.pos - fire).normalized() * HOME_STAND
	var walking := t.path_i < t.path.size()
	if t.pos.distance_to(fire) < HOME_JOIN or (not walking and t.goal.distance_to(stand) < REPLAN_MOVE):
		if t.join_wait <= 0.0:
			_join(t)
		_stand(t, fire - t.pos)
		return
	if not walking and t.replan <= 0.0:
		_set_out(t, stand)
	if not _walk(t, FOLLOW_SPEED, delta):
		_stand(t, fire - t.pos)


## They join the village where they stand (Villagers.join): the craft's
## master, or Folk; their own figure goes (the village's takes over).
func _join(t: Traveller) -> void:
	var rank := Villagers.RANK_MASTER if t.craft != "" else ""
	var i := map.villagers().join(t.name, t.craft, rank, t.pos)
	if i < 0:
		t.join_wait = JOIN_RETRY
		return
	t.gone = true
	t.sprite.visible = false
	t.bar.visible = false
	joined.emit(t.name, i)


func _set_out(t: Traveller, to: Vector2, onward := false) -> void:
	t.goal = to
	t.replan = REPLAN
	var paths := map.player_paths
	t.path = paths.path(t.pos, paths.walkable_position(to))
	# (The path starts at the middle of their grid cell: on the way, not
	# back to it.)
	t.path_i = 1 if onward and t.path.size() > 1 and t.path[0].distance_to(t.pos) < 0.5 else 0


## Walks t on along its path at `speed` (slower on rough ground; at most
## `limit` this frame); false once at its end.
func _walk(t: Traveller, speed: float, delta: float, limit := INF) -> bool:
	if t.path_i >= t.path.size():
		return false
	var to := t.path[t.path_i] - t.pos
	var full := speed * delta * map.overlay.walk_factor(t.pos)
	var step := minf(full, limit)
	if to.length() <= step:
		t.pos = t.path[t.path_i]
		t.path_i += 1
	else:
		t.pos += to.normalized() * step
	# (The steps keep pace with the ground covered.)
	t.anim += delta * minf(WALK_FPS * speed / SPEED, WALK_FPS_MAX) * (step / full if full > 0.0 else 1.0)
	t.sprite.frame = int(t.anim) % HamletFolk.FRAMES
	_face(t, to)
	return true


func _stand(t: Traveller, look: Vector2) -> void:
	t.sprite.frame = 0
	_face(t, look)


## Their work in place (Traveller.work), turned to it: the villagers' work
## row of that kind, or bent over the bellows and up ("pump"); struck() as
## each stroke lands (a pump: as they bend).
func _work(t: Traveller, delta: float) -> void:
	if t.work_face.is_finite():
		_face(t, t.work_face - t.pos)
	t.work_t += delta
	var vg := map.villagers()
	var frame := -1
	var beat := 0
	var hit := 1
	if t.work == "pump":
		if vg.sheet_rows() > Villagers.ROW_PUT:
			beat = int(t.work_t * PUMP_RATE * 2.0) % 2
			frame = Villagers.ROW_PUT * Villagers.FRAMES + beat
	elif Villagers.WORK_KINDS.has(t.work):
		var w: Array = vg.work_frame_at(t.work, t.work_t)
		frame = int(w[0])
		beat = int(w[1])
		hit = Villagers.work_hit_frame(t.work)
	if frame < 0:
		t.sprite.frame = 0
		return
	t.sprite.frame = frame
	if beat != t.work_beat:
		t.work_beat = beat
		if beat == hit:
			struck.emit(t.name, t.work, t.pos)


## The nearest monster out (where to look in a fight), else the nest's way.
func _threat(p: Vector2) -> Vector2:
	var m: Variant = map.monsters().first_near(p, 12.0)
	if m != null:
		var b := map.monsters().body_position(m)
		return Vector2(b.x, b.z)
	return p - _away


## A spot round the wagon, on its side away from the nest (k: whose).
func _huddle_spot(k: int, any := false) -> Vector2:
	var a := _away.angle() + (k - 1.5) * 0.55 + (_rng.randf_range(-0.5, 0.5) if any else 0.0)
	var r := _rng.randf_range(HUDDLE.x, HUDDLE.y)
	return map.player_paths.walkable_position(_wagon + Vector2.from_angle(a) * r)


func _face(t: Traveller, dir: Vector2) -> void:
	var cam := level.rig.camera
	if cam == null or dir.length() < 0.05:
		return
	var b := cam.global_basis
	var sx := dir.x * b.x.x + dir.y * b.x.z
	if absf(sx) > 0.05:
		t.sprite.flip_h = sx < 0.0


func _place(t: Traveller) -> void:
	if t.gone:
		return # (just joined the village: a hurt one's bar stayed on the ground)
	t.sprite.position = Vector3(t.pos.x, map.generator.walk_at(t.pos) + 0.03, t.pos.y)
	var cam := level.rig.camera
	t.bar.visible = cam != null and (bars or t.health < HEALTH)
	if t.bar.visible:
		t.bar.texture = Villagers.health_bar_texture(t.health, HEALTH)
		t.bar.position = t.sprite.position + CameraController.upright(cam) * t.bar_lift * CameraController.SPRITE_PIXEL


func _sprite(tex: Texture2D, frames: int, rows := 1) -> Sprite3D:
	var s := Sprite3D.new()
	s.texture = tex
	s.hframes = frames
	s.vframes = rows
	s.pixel_size = CameraController.SPRITE_PIXEL
	s.centered = false
	s.offset = Vector2(-tex.get_width() / float(frames) * 0.5, 0)
	s.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	s.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	s.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
	s.shaded = true
	s.double_sided = true
	Villagers.lit(s)
	s.add_child(Villagers.blob_shadow(0.7))
	return s


## The fallen: their standing frame laid on its side.
static func _lying(tex: Texture2D) -> Texture2D:
	var img := tex.get_image().get_region(Rect2i(0, 0, HamletFolk.FRAME_W, HamletFolk.FRAME_H))
	img.rotate_90(COUNTERCLOCKWISE)
	return ImageTexture.create_from_image(img)
