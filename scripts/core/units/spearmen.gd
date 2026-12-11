class_name Spearmen
extends Node3D
## Spearmen: guards with a spear. Each has a charge - a building or a unit
## (the player, a villager, another spearman) - and keeps close to it, each
## at his own spot around it, walking the player's path grid. Whenever a
## monster dives near one, he runs at it and stabs: speared before its sting
## lands, the monster flashes, is knocked back, recoils and bursts
## (Monsters.spear). They are people the monsters go for too: they have
## health (a bar while hurt; healing faster in the fire's warmth; at 0 a
## spearman dies) and carry a torch at night in the other hand, lighting a
## small circle like a villager's. Each holds a bed in the village
## (Villagers.house_guard) and counts toward its population limit. STARTING of them guard the player at
## first; select one (left click) and right-click a building or someone to
## give him a new charge (assign; Shift: all of them).
##
## Sent at a monster nest (Nests) instead, he takes a spot around it and
## pokes it with his spear, over and over (still going for monsters diving
## close by first). Once it is destroyed he goes back to whom he guarded.
## Sent at a monster (hunt: a right click on it), he runs after it until it
## is speared or gone; within PROVOKE it turns on him (Monsters.provoke)
## and dives - he stabs it as it comes. Then back to his charge.
##
## Sprites: the NPC sheet's walk row and its spear-attack row, each frame with
## a spear from sprites/weapons/spear_spritesheet.png laid in at the front
## hand - upright while walking, lowered step by step through the attack, and
## the thrust aimed at the monster: one of the art's angles, or one of them
## mirrored downward. The art faces right.

## A hit that took health, including a lethal hit.
signal damaged(pos: Vector2)

signal selected_changed(index: int)

const SHEET := "res://sprites/characters/npc_spritesheet.png"
const SPEAR := "res://sprites/weapons/spear_spritesheet.png"
## NPC frame size, frames per row, and the rows used.
const SRC := 10
const FRAMES := 4
const ROW_WALK := 0
const ROW_STAB := 2
## Spear frame size; the spear frames held through the stab's first three
## frames (the fourth, the thrust, is aimed).
const SPEAR_PX := 11
const WINDUP := [1, 2, 3]
## The front hand in each frame (pixels from the frame's top-left), where the
## spear is held: walk row, spear-attack row.
const WALK_HAND := [Vector2i(8, 6), Vector2i(8, 5), Vector2i(8, 6), Vector2i(8, 5)]
const STAB_HAND := [Vector2i(8, 4), Vector2i(8, 2), Vector2i(8, 0), Vector2i(9, 3)]
## Where along the shaft (from its butt) the hand grips it.
const GRIP := 0.3

const STARTING := 2
const SPEED := 3.2
## How far from his charge he keeps: around a unit, beyond the farthest
## corner of a building's footprint. He stands still at his spot until it is
## more than LEAVE away (the charge moved on); a walk goes to its end, re-
## planned only when its goal moved more than REPLAN (following someone).
## After STUCK seconds without getting anywhere he gives up and stands.
const GUARD_DIST := 1.6
const GUARD_MARGIN := 1.0
const LEAVE := 1.4
const REPLAN := 1.0
const STUCK := 1.0
## A monster diving within REACT of him: he runs at it (RUN) and starts his
## stab within START of it; the thrust (last frame) spears it if it is still
## within REACH (map distance).
const REACT := 5.0
const RUN := 4.5
const START := 2.2
const REACH := 1.6
const STAB_FPS := 10.0
const STAB_HOLD := 0.2
const COOLDOWN := 0.4
## The body's middle above the feet (pixels): aiming, picking, the marker.
const BODY_PX := 5.0
## Health: between a villager's (10) and the player's (40); per second out in
## the cold / in the fire's warmth (heated cells).
const MAX_HEALTH := 20.0
const REGEN := 0.04
const REGEN_WARM := 0.5
## The health bar's bottom above his feet (pixels; clear of the spear tip).
const BAR_LIFT_PX := 13.0
## The torch stick in the back hand: its color and length (pixels).
const STICK := Color(0.28, 0.19, 0.12)
const STICK_PX := 4
## At a nest: seconds between his pokes (plus up to POKE_JITTER, so a ring
## of them doesn't poke in step).
const POKE_COOLDOWN := 0.35
const POKE_JITTER := 0.3
## Hunting a monster (hunt): this close (map units) it turns on him.
const PROVOKE := 6.0

## POKE: a stab at the nest he was sent at.
enum St { GUARD, WALK, CHASE, STAB, POKE }

var gen: LandGenerator
var paths: WalkPaths
var monsters: Monsters
var villagers: Villagers
## The monster nests (set by Land): what he pokes when sent at one.
var nests: Nests
## Ground speed factor at a map point (like the player's).
var slow: Callable
## Firelight / night amount (0..1, from the day / night cycle): torches burn
## above Villagers.TORCH_ON.
var night := 0.0
var _men: Array[Spearman] = []
## The sheet, and the same with the torch stick in the back hand; the stick's
## tip per sheet frame (pixels from the frame's top-left, unflipped).
var _sheet: Texture2D
var _sheet_torch: Texture2D
var _tips: Array[Vector2i] = []
## Sheet layout: frame size, pixel rows below the feet, and the thrust angle
## (degrees above level) of each stab row (sheet rows 1..).
var _fw := 0
var _fh := 0
var _feet := 0
var _aims := PackedFloat32Array()
## The selected spearmen (box / Shift+click select several); the first is
## the one the details panel shows (selected()).
var _sel: Array[Spearman] = []
## Gold arrows over the selected, one each (pooled).
var _markers: Array[Sprite3D] = []
var _rng := RandomNumberGenerator.new()


class Spearman:
	var sprite: Sprite3D
	var name := ""
	## What he guards: a PlacedBuilding, the PlayerRider, a
	## Villagers.Worker or another Spearman - or the Nests.Nest he
	## attacks (then `before`: whom he guarded before, to go back to).
	var charge: Object
	var before: Object
	## His spot's direction around the charge.
	var angle := 0.0
	var state: int = St.GUARD
	var path := PackedVector2Array()
	var path_i := 0
	## Where he last set out for (his walk's goal), seconds without getting
	## anywhere on it, and whether he moved this frame (walk animation).
	var goal := Vector2.INF
	var stuck_t := 0.0
	var moving := false
	var walk_t := 0.0
	var stab_t := 0.0
	## The stab's sheet row (its aim), the monster he goes for, thrust done.
	var aim_row := 1
	var prey: Object
	## `prey` was given him (hunt): chased while it lives, diving or not.
	var hunted := false
	var struck := false
	var cooldown := 0.0
	var health := MAX_HEALTH
	var bar: Sprite3D
	var flame: CPUParticles3D
	var light: OmniLight3D
	var pos: Vector2:
		get: return Vector2(sprite.position.x, sprite.position.z)


func build(p_gen: LandGenerator, p_paths: WalkPaths, p_monsters: Monsters, p_villagers: Villagers) -> void:
	gen = p_gen
	paths = p_paths
	monsters = p_monsters
	villagers = p_villagers
	for c in get_children():
		c.queue_free()
	_men.clear()
	_markers.clear() # freed with the other children
	if not _sel.is_empty():
		_sel.clear()
		selected_changed.emit(-1)
	_rng.seed = gen.settings.world_seed + 77
	if _sheet == null:
		_make_sheet()


## The starting spearmen, next to `at`, guarding `charge`.
func spawn_defaults(charge: Object, at: Vector2) -> void:
	for i in STARTING:
		var a := i * TAU / STARTING + 0.6
		_spawn(charge, at + Vector2.from_angle(a) * GUARD_DIST, a)


## Dev: one more spearman next to `at`, guarding `charge` beside the others
## there.
func recruit(charge: Object, at: Vector2) -> void:
	var s := _spawn(charge, at + Vector2.from_angle(_rng.randf() * TAU) * GUARD_DIST, 0.0)
	assign(_men.find(s), charge)


## A villager trained at a training camp joins (Villagers.trained): a
## new spearman with their name (and their bed) at `at`, guarding the camp
## beside any others there.
func enlist(person: String, at: Vector2, camp: Object, bed: PlacedBuilding = null) -> void:
	var s := _spawn(camp, at, 0.0, person, bed)
	assign(_men.find(s), camp)


## A new spearman at `at` (named `person`, else a new name), moving into
## `bed` - else the free one nearest `at`.
func _spawn(charge: Object, at: Vector2, angle: float, person := "", bed: PlacedBuilding = null) -> Spearman:
	var s := Spearman.new()
	s.name = person if person != "" else _new_name()
	s.charge = charge
	s.angle = angle
	s.sprite = _make_sprite()
	add_child(s.sprite)
	s.bar = Villagers.health_bar()
	add_child(s.bar)
	s.flame = Villagers.torch_flame()
	add_child(s.flame)
	s.light = Villagers.torch_light()
	add_child(s.light)
	_place(s, paths.walkable_position(at) if paths else at)
	_men.append(s)
	if villagers:
		villagers.house_guard(s, at, bed)
	return s


func count() -> int:
	return _men.size()


## Spearman s's index (-1: not one of them, e.g. dead).
func index_of(s: Spearman) -> int:
	return _men.find(s)


func man(index: int) -> Spearman:
	return _men[index] if index >= 0 and index < _men.size() else null


## Give spearman `index` a new charge (a building or a unit, not himself);
## he takes a spot around it beside those already guarding it.
func assign(index: int, charge: Object) -> void:
	var s := man(index)
	if s == null or charge == null or charge == s:
		return
	var others := 0
	for o in _men:
		if o != s and o.charge == charge:
			others += 1
	if charge is Nests.Nest:
		if not (s.charge is Nests.Nest):
			s.before = s.charge
	else:
		s.before = null
	s.charge = charge
	s.angle = 0.6 + others * 2.4 # the golden angle spreads them round
	s.goal = Vector2.INF
	if s.hunted:
		s.hunted = false
		if s.state == St.CHASE:
			s.prey = null
			_stand(s)


## Sends spearman `index` after monster `m` (a right click on it): he runs
## at it until it is speared or gone, then goes back to his charge.
func hunt(index: int, m: Object) -> void:
	var s := man(index)
	if s == null or m == null or monsters == null or not monsters.alive(m):
		return
	s.prey = m
	s.hunted = true
	s.cooldown = 0.0
	if s.state != St.STAB: # (a stab under way ends first, then the chase)
		s.state = St.CHASE
		s.goal = Vector2.INF
		s.path = PackedVector2Array()


# ---------------------------------------------------------------------------
# Behaviour
# ---------------------------------------------------------------------------

func _process(delta: float) -> void:
	if gen == null:
		return
	var cam := get_viewport().get_camera_3d()
	for s in _men:
		_think(s, delta, cam)
		_animate(s, delta, cam)
		_update_torch(s, cam)
		_heal(s, delta)
		_update_bar(s, cam)
	_update_marker(cam)


func _think(s: Spearman, delta: float, cam: Camera3D) -> void:
	s.cooldown -= delta
	s.moving = false
	if s.charge is Nests.Nest and not (s.charge as Nests.Nest).alive:
		# The nest is done for: back to whom he guarded.
		s.charge = s.before
		s.before = null
		s.goal = Vector2.INF
	if s.state == St.STAB:
		_stab(s, delta, cam)
		return
	if s.state == St.POKE:
		_poke(s, delta, cam)
		return
	# A monster diving close by: go for it.
	if s.cooldown <= 0.0 and monsters and s.state != St.CHASE:
		var m := _diver_near(s)
		if m != null:
			s.prey = m
			s.state = St.CHASE
			s.goal = Vector2.INF
	if s.state == St.CHASE:
		if not _diving(s.prey) and not (s.hunted and monsters.alive(s.prey)):
			s.prey = null
			s.hunted = false
			_stand(s)
			s.goal = Vector2.INF # back to his spot
		else:
			var at := _ground(monsters.body_position(s.prey))
			if s.hunted and s.pos.distance_to(at) <= PROVOKE:
				monsters.provoke(s.prey, s, s.pos)
			if s.pos.distance_to(at) <= START:
				_start_stab(s, cam)
			else:
				var to := paths.walkable_position(at) if paths else at
				if to.distance_to(s.goal) > REPLAN:
					_set_out(s, to)
				_follow(s, RUN, delta)
			return
	# Guarding: stand at his spot; set out only when it moved away.
	var spot: Variant = _spot(s)
	if spot == null:
		_stand(s)
		return
	if s.state == St.GUARD:
		if s.pos.distance_to(spot) > LEAVE and (spot as Vector2).distance_to(s.goal) > REPLAN:
			_set_out(s, spot)
			s.state = St.WALK
		elif _can_poke(s):
			_start_poke(s, cam)
		return
	if (spot as Vector2).distance_to(s.goal) > REPLAN:
		_set_out(s, spot) # the charge moved on
	if _follow(s, SPEED, delta):
		_stand(s)


## Plans a walk to `to`. A path starts at the center of his grid cell: if
## that is right here he skips it (no stepping back on every re-plan).
func _set_out(s: Spearman, to: Vector2) -> void:
	s.goal = to
	s.path = paths.path(s.pos, to) if paths else PackedVector2Array([to])
	s.path_i = 1 if s.path.size() > 1 and s.path[0].distance_to(s.pos) < 0.5 else 0
	s.stuck_t = 0.0


func _stand(s: Spearman) -> void:
	s.state = St.GUARD
	s.path = PackedVector2Array()
	s.path_i = 0


## Walks his path; true once at its end - or when there is none (his goal is
## where he stands, or out of reach) or he got nowhere for STUCK seconds.
func _follow(s: Spearman, speed: float, delta: float) -> bool:
	if s.path_i >= s.path.size():
		return true
	var here := s.pos
	var start := here
	var step := speed * delta * (slow.call(here) as float if slow.is_valid() else 1.0)
	while s.path_i < s.path.size():
		var d := s.path[s.path_i] - here
		if d.length() > step:
			here += d.normalized() * step
			_face(s, d)
			break
		here = s.path[s.path_i]
		step -= d.length()
		s.path_i += 1
	_place(s, here)
	var moved := here.distance_to(start)
	s.moving = moved > 0.0001
	s.stuck_t = s.stuck_t + delta if moved < speed * delta * 0.1 else 0.0
	return s.path_i >= s.path.size() or s.stuck_t > STUCK


## The nearest monster diving within REACT of him (null if none).
func _diver_near(s: Spearman) -> Object:
	var best: Object = null
	var best_d := REACT
	for m in monsters.diving():
		var d := s.pos.distance_to(_ground(monsters.body_position(m)))
		if d < best_d:
			best = m
			best_d = d
	return best


func _diving(m: Object) -> bool:
	return m != null and monsters.alive(m) and monsters.diving().has(m)


## Turns to the monster and starts the stab.
func _start_stab(s: Spearman, cam: Camera3D) -> void:
	s.state = St.STAB
	s.stab_t = 0.0
	s.struck = false
	s.path = PackedVector2Array()
	_aim(s, cam)


## Faces the monster and picks the stab row whose thrust points nearest to
## it on screen (from his hand).
func _aim(s: Spearman, cam: Camera3D) -> void:
	if cam == null or s.prey == null or not monsters.alive(s.prey):
		return
	_aim_at(s, cam, monsters.body_position(s.prey))


## The same for any point (world space).
func _aim_at(s: Spearman, cam: Camera3D, target: Vector3) -> void:
	if cam == null:
		return
	var px := CameraController.SPRITE_PIXEL
	var hand := s.sprite.position + cam.global_basis.y * BODY_PX * px
	var d := target - hand
	var sx := d.dot(cam.global_basis.x)
	var sy := d.dot(cam.global_basis.y)
	s.sprite.flip_h = sx < 0.0
	var angle := rad_to_deg(atan2(sy, absf(sx)))
	s.aim_row = 1
	for i in _aims.size():
		if absf(_aims[i] - angle) < absf(_aims[s.aim_row - 1] - angle):
			s.aim_row = i + 1


## The stab: closing the last bit and keeping it in his aim while winding
## up; the thrust spears the monster if it is still within REACH.
func _stab(s: Spearman, delta: float, cam: Camera3D) -> void:
	s.stab_t += delta
	var alive := s.prey != null and monsters.alive(s.prey)
	if alive and not s.struck:
		_aim(s, cam)
		var at := _ground(monsters.body_position(s.prey))
		if s.pos.distance_to(at) > REACH * 0.7:
			# The last step in - never off walkable ground (water, a building).
			var next := s.pos + (at - s.pos).limit_length(RUN * delta)
			if paths == null or paths.walkable_position(next) == next:
				_place(s, next)
	if not s.struck and int(s.stab_t * STAB_FPS) >= FRAMES - 1:
		s.struck = true
		if alive and s.pos.distance_to(_ground(monsters.body_position(s.prey))) <= REACH:
			monsters.spear(s.prey, s.pos)
	if s.stab_t >= FRAMES / STAB_FPS + STAB_HOLD:
		_stand(s)
		s.goal = Vector2.INF # back to his spot
		s.cooldown = COOLDOWN
		if s.hunted and monsters.alive(s.prey):
			s.state = St.CHASE # missed: after it again
		else:
			s.prey = null
			s.hunted = false


## Sent at a nest, standing close enough to it, and ready?
func _can_poke(s: Spearman) -> bool:
	if not (s.charge is Nests.Nest) or nests == null or s.cooldown > 0.0:
		return false
	var n := s.charge as Nests.Nest
	return n.alive and s.pos.distance_to(n.pos) <= Nests.RADIUS + Nests.REACH


func _start_poke(s: Spearman, cam: Camera3D) -> void:
	s.state = St.POKE
	s.stab_t = 0.0
	s.struck = false
	s.path = PackedVector2Array()
	_aim_at(s, cam, nests.body_point(s.charge))


## A poke: the stab animation at the nest; the thrust hits it (Nests
## .poke). Then a moment before the next.
func _poke(s: Spearman, delta: float, cam: Camera3D) -> void:
	s.stab_t += delta
	var n := s.charge as Nests.Nest
	if not s.struck and int(s.stab_t * STAB_FPS) >= FRAMES - 1:
		s.struck = true
		if n and n.alive:
			_aim_at(s, cam, nests.body_point(n))
			nests.poke(n, s.pos)
	if s.stab_t >= FRAMES / STAB_FPS + STAB_HOLD:
		_stand(s)
		s.cooldown = POKE_COOLDOWN + _rng.randf() * POKE_JITTER


## His spot around the charge (null if the charge is gone).
func _spot(s: Spearman) -> Variant:
	var c: Variant = _charge_pos(s.charge)
	if c == null:
		return null
	var p: Vector2 = c + Vector2.from_angle(s.angle) * _charge_radius(s.charge)
	return paths.walkable_position(p) if paths else p


## Where a charge is on the map (null if it is gone).
func _charge_pos(t: Object) -> Variant:
	if t == null or not is_instance_valid(t):
		return null
	if t is PlacedBuilding:
		var b := t as PlacedBuilding
		return Vector2(b.node.position.x, b.node.position.z) if is_instance_valid(b.node) else null
	if t is Spearman:
		return (t as Spearman).pos if _men.has(t) else null
	if t is Villagers.Worker:
		return (t as Villagers.Worker).pos if villagers and villagers.has_worker(t) else null
	if t is Nests.Nest:
		return (t as Nests.Nest).pos if (t as Nests.Nest).alive else null
	if t is Node3D:
		return Vector2((t as Node3D).position.x, (t as Node3D).position.z)
	return null


## How far around a charge he keeps: a unit's GUARD_DIST, or just beyond the
## farthest corner of a building's footprint.
func _charge_radius(t: Object) -> float:
	if t is PlacedBuilding:
		var b := t as PlacedBuilding
		var c := Vector2(b.node.position.x, b.node.position.z)
		var r := 0.0
		for p in b.footprint:
			r = maxf(r, p.distance_to(c))
		return r + GUARD_MARGIN
	if t is Nests.Nest:
		return Nests.RADIUS + Nests.STAND
	return GUARD_DIST


func _ground(p: Vector3) -> Vector2:
	return Vector2(p.x, p.z)


func _place(s: Spearman, p: Vector2) -> void:
	s.sprite.position = Vector3(p.x, gen.surface_at(p) + 0.03, p.y)


## Faces the way he goes (on screen; the art faces right).
func _face(s: Spearman, dir: Vector2) -> void:
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return
	var sx := dir.x * cam.global_basis.x.x + dir.y * cam.global_basis.x.z
	if absf(sx) > 0.05:
		s.sprite.flip_h = sx < 0.0


func _animate(s: Spearman, delta: float, _cam: Camera3D) -> void:
	if s.state in [St.STAB, St.POKE]:
		s.sprite.frame = s.aim_row * FRAMES + mini(int(s.stab_t * STAB_FPS), FRAMES - 1)
	elif s.moving:
		s.walk_t += delta * (12.0 if s.state == St.CHASE else 8.0)
		s.sprite.frame = int(s.walk_t) % FRAMES
	else:
		s.sprite.frame = 0


# ---------------------------------------------------------------------------
# Health, torches, as people
# ---------------------------------------------------------------------------

## The spearmen as people about (for the monsters): spearman -> map position.
func people() -> Dictionary:
	var out := {}
	for s in _men:
		out[s] = s.pos
	return out


## Lit circles of their torches: [Vector4(x, z, radius, strength)] (like
## Villagers.torch_points).
func torch_points() -> Array:
	var out := []
	if night <= Villagers.TORCH_ON:
		return out
	var k := clampf((night - Villagers.TORCH_ON) / 0.5, 0.0, 1.0) * 0.75
	for s in _men:
		out.append(Vector4(s.pos.x, s.pos.y, Villagers.TORCH_RADIUS, k))
	return out


## A spearman takes `amount` damage (anyone else is ignored); at 0 he dies.
func hurt(target: Object, amount: float) -> void:
	if amount <= 0.0 or not (target is Spearman) or not _men.has(target):
		return
	var s := target as Spearman
	s.health -= amount
	damaged.emit(s.pos)
	if s.health <= 0.0:
		_die(s)


## A spearman dies: gone (whoever he guarded goes unguarded by him; those
## guarding him stand watch), his bed free for a newcomer.
func _die(s: Spearman) -> void:
	var i := _men.find(s)
	if i < 0:
		return
	for n: Node in [s.sprite, s.bar, s.flame, s.light]:
		n.queue_free()
	_men.remove_at(i)
	_sel.erase(s)
	selected_changed.emit(selected()) # (indices after him moved down)
	if villagers:
		villagers.unhouse_guard(s)


func _heal(s: Spearman, delta: float) -> void:
	if s.health < MAX_HEALTH:
		var warm := gen.cells[gen.cell_at(s.pos)].heat != FireHeat.Level.COLD
		s.health = minf(MAX_HEALTH, s.health + delta * (REGEN_WARM if warm else REGEN))


func _update_bar(s: Spearman, cam: Camera3D) -> void:
	s.bar.visible = cam != null and s.health < MAX_HEALTH
	if not s.bar.visible:
		return
	s.bar.texture = Villagers.health_bar_texture(s.health, MAX_HEALTH)
	s.bar.position = s.sprite.position + cam.global_basis.y * BAR_LIFT_PX * CameraController.SPRITE_PIXEL


## At night: the torch sheet, and flame + light at the stick's tip (in
## billboard space, following the sprite's pixels and its flip).
func _update_torch(s: Spearman, cam: Camera3D) -> void:
	var lit := night > Villagers.TORCH_ON
	s.sprite.texture = _sheet_torch if lit else _sheet
	s.flame.emitting = lit
	s.flame.visible = lit
	s.light.visible = lit
	if not lit or cam == null:
		return
	var tip: Vector2i = _tips[s.sprite.frame]
	var px := CameraController.SPRITE_PIXEL
	var x := tip.x + 0.5 - _fw * 0.5
	if s.sprite.flip_h:
		x = -x
	var y := float(_fh - _feet - tip.y) - 0.5
	var b := cam.global_basis
	var p := s.sprite.position + b.x * x * px + b.y * y * px + b.z * 0.08
	s.flame.position = p
	s.light.position = p + Vector3(0, 0.2, 0)
	s.light.light_energy = lerpf(0.6, 1.6, clampf((night - Villagers.TORCH_ON) / 0.5, 0.0, 1.0))


# ---------------------------------------------------------------------------
# Selection and details
# ---------------------------------------------------------------------------

## The spearman under a ray (world space; `up`: the camera's up), nearest to
## the camera, or -1.
func pick(origin: Vector3, dir: Vector3, up: Vector3) -> int:
	var px := CameraController.SPRITE_PIXEL
	var best := -1
	var best_t := INF
	for i in _men.size():
		var c := _men[i].sprite.position + up * (BODY_PX * px)
		var t := (c - origin).dot(dir)
		var off := (c - origin) - dir * t
		if absf(off.dot(up)) < SRC * 0.6 * px and (off - up * off.dot(up)).length() < SRC * 0.5 * px \
				and t < best_t:
			best = i
			best_t = t
	return best


## Selects only spearman `index` (-1: none).
func select(index: int) -> void:
	select_many([index] if man(index) else [])


## Selects these spearmen (indices); with `add` on top of those selected.
func select_many(indices: Array, add := false) -> void:
	var before := _sel.duplicate()
	if not add:
		_sel.clear()
	for i: int in indices:
		var s := man(i)
		if s and not _sel.has(s):
			_sel.append(s)
	if _sel != before:
		selected_changed.emit(selected())


## Shift+click: spearman `index` joins the selection, or leaves it.
func toggle(index: int) -> void:
	var s := man(index)
	if s == null:
		return
	if _sel.has(s):
		_sel.erase(s)
	else:
		_sel.append(s)
	selected_changed.emit(selected())


## The first selected spearman (the one the details panel shows), or -1.
func selected() -> int:
	return _men.find(_sel[0]) if not _sel.is_empty() else -1


## Every selected spearman's index.
func selection() -> Array[int]:
	var out: Array[int] = []
	for s in _sel:
		out.append(_men.find(s))
	return out


func is_selected(index: int) -> bool:
	var s := man(index)
	return s != null and _sel.has(s)


func _update_marker(cam: Camera3D) -> void:
	for k in _markers.size():
		_markers[k].visible = k < _sel.size() and cam != null
	if cam == null:
		return
	var bob := roundf(sin(Time.get_ticks_msec() * 0.006))
	for k in _sel.size():
		if k >= _markers.size():
			var m := Villagers.selection_marker()
			add_child(m)
			_markers.append(m)
		var s := _sel[k]
		var lift := BAR_LIFT_PX + Villagers.BAR_H + 2.0 if s.bar.visible else SRC + 4.0
		_markers[k].visible = true
		_markers[k].position = s.sprite.position + cam.global_basis.y * (lift + bob) * CameraController.SPRITE_PIXEL


## Name, title and what he is doing, for the HUD (NpcDetails).
func describe(index: int) -> Dictionary:
	var s := man(index)
	if s == null:
		return {}
	var text := ""
	if s.state in [St.CHASE, St.STAB]:
		text = "Going for a diving monster with his spear!"
	elif _charge_pos(s.charge) == null:
		text = "Standing watch. Right-click a building or someone for him to guard, or a monster nest to attack."
	elif s.charge is Nests.Nest:
		text = "Poking the monster nest with his spear!"
	else:
		text = "Keeping close to %s." % _charge_name(s.charge)
	var job := "Spearman · right-click to assign (Shift: all)"
	if _sel.size() > 1 and _sel.has(s):
		job = "Spearman · %d selected · right-click to assign" % _sel.size()
	return {"name": s.name, "job": job, "text": text}


func _charge_name(t: Object) -> String:
	if t is PlacedBuilding:
		return "the " + (t as PlacedBuilding).display_name()
	if t is Spearman:
		return (t as Spearman).name
	if t is Villagers.Worker:
		return (t as Villagers.Worker).name
	if t is Nests.Nest:
		return "the monster nest"
	return "you"


func _new_name() -> String:
	var pool: Array = Villagers.NAMES.filter(func(n: String) -> bool:
		return not _men.any(func(o: Spearman) -> bool: return o.name == n))
	if pool.is_empty():
		pool = Villagers.NAMES
	return pool[_rng.randi() % pool.size()]


# ---------------------------------------------------------------------------
# Sprites
# ---------------------------------------------------------------------------

## Builds the sheet: row 0 walking (spear upright), then one stab row per
## aim (wind-up with the lowering spear, the thrust at that aim). Each frame
## is a body frame with the spear held at the hand (behind the figure), on a
## canvas that fits every frame (figure centered), outlined like the villagers.
func _make_sheet() -> void:
	var npc := Villagers.rgba(load(SHEET))
	var art := Villagers.rgba(load(SPEAR))
	var stab_row := ROW_STAB if npc.get_height() >= (ROW_STAB + 1) * SRC else ROW_WALK
	var poses: Array[Dictionary] = []
	for i in art.get_width() / SPEAR_PX:
		poses.append(_spear_pose(art.get_region(Rect2i(i * SPEAR_PX, 0, SPEAR_PX, SPEAR_PX))))
	# Thrust aims: the lowered poses, then those mirrored downward.
	var aims: Array[Dictionary] = []
	for i in range(1, poses.size()):
		aims.append(poses[i])
	for i in range(1, poses.size()):
		if absf(poses[i].angle) > 1.0:
			aims.append(_mirrored(poses[i]))
	_aims = PackedFloat32Array()
	# Sheet cells: [source row, source frame, hand, spear pose].
	var rows: Array = []
	var walk: Array = []
	for f in FRAMES:
		walk.append([ROW_WALK, f, WALK_HAND[f], poses[0]])
	rows.append(walk)
	for aim in aims:
		_aims.append(aim.angle)
		var row: Array = []
		for f in FRAMES:
			var pose: Dictionary = aim if f == FRAMES - 1 else poses[mini(WINDUP[f], poses.size() - 1)]
			row.append([stab_row, f, STAB_HAND[f], pose])
		rows.append(row)
	# Canvas: everything in every frame, the body centered, 1 px for the outline.
	var lo := Vector2i.ZERO
	var hi := Vector2i(SRC, SRC)
	for row: Array in rows:
		for c: Array in row:
			var at: Vector2i = c[2] - (c[3] as Dictionary).grip
			lo = lo.min(at)
			hi = hi.max(at + Vector2i(SPEAR_PX, SPEAR_PX))
	var half := maxi(SRC / 2 - lo.x, hi.x - SRC / 2) + 1
	_fw = half * 2
	_fh = hi.y - lo.y + 2
	var body := Vector2i(half - SRC / 2, 1 - lo.y)
	_feet = _fh - (body.y + SRC)
	var img := Image.create_empty(FRAMES * _fw, rows.size() * _fh, false, Image.FORMAT_RGBA8)
	var torch := img.duplicate() as Image
	_tips.clear()
	for r in rows.size():
		for f in FRAMES:
			var c: Array = rows[r][f]
			var o := Vector2i(f * _fw, r * _fh) + body
			# The spear behind the figure: past the hand it shows, its butt
			# end disappears behind the body.
			var pose: Dictionary = c[3]
			for im: Image in [img, torch]:
				im.blend_rect(pose.img, Rect2i(0, 0, SPEAR_PX, SPEAR_PX), o + c[2] - pose.grip)
				im.blend_rect(npc, Rect2i(c[1] * SRC, c[0] * SRC, SRC, SRC), o)
			# Torch: a stick held up in the back hand (as the villagers do:
			# beside the middle of the widest row, the arms).
			var arms := _arms(npc, c[0], c[1])
			var at := o + Vector2i(arms.x - 2, arms.y)
			for dy in STICK_PX:
				torch.set_pixel(at.x, at.y - dy, STICK)
			_tips.append(at - Vector2i(f * _fw, r * _fh) - Vector2i(0, STICK_PX))
	_sheet = ImageTexture.create_from_image(Villagers.outlined(img, _fw, _fh))
	_sheet_torch = ImageTexture.create_from_image(Villagers.outlined(torch, _fw, _fh))


## The arms in an NPC frame: (middle x, y) of its widest row of pixels.
static func _arms(npc: Image, row: int, frame: int) -> Vector2i:
	var best := Vector2i(SRC / 2, 5)
	var widest := 0
	for y in SRC:
		var lo := SRC
		var hi := -1
		for x in SRC:
			if npc.get_pixel(frame * SRC + x, row * SRC + y).a > 0.5:
				lo = mini(lo, x)
				hi = maxi(hi, x)
		if hi - lo + 1 > widest:
			widest = hi - lo + 1
			best = Vector2i((lo + hi) / 2, y)
	return best


## A spear frame: its butt (the lowest-left pixel; the art points up and
## right), its grip GRIP along the shaft from there, its angle above level.
static func _spear_pose(img: Image) -> Dictionary:
	var px: Array[Vector2i] = []
	for y in img.get_height():
		for x in img.get_width():
			if img.get_pixel(x, y).a > 0.5:
				px.append(Vector2i(x, y))
	if px.is_empty():
		return {"img": img, "grip": Vector2i(SPEAR_PX / 2, SPEAR_PX / 2), "angle": 0.0}
	var butt := px[0]
	var tip := px[0]
	for p in px:
		if p.y - p.x > butt.y - butt.x:
			butt = p
		if p.x - p.y > tip.x - tip.y:
			tip = p
	px.sort_custom(func(a: Vector2i, b: Vector2i) -> bool:
		return Vector2(a - butt).length() < Vector2(b - butt).length())
	var d := tip - butt
	return {"img": img, "grip": px[roundi(GRIP * (px.size() - 1))], "angle": rad_to_deg(atan2(-d.y, d.x))}


## A spear pose mirrored top to bottom (pointing down and right).
static func _mirrored(pose: Dictionary) -> Dictionary:
	var img := (pose.img as Image).duplicate() as Image
	img.flip_y()
	var g: Vector2i = pose.grip
	return {"img": img, "grip": Vector2i(g.x, SPEAR_PX - 1 - g.y), "angle": -float(pose.angle)}


func _make_sprite() -> Sprite3D:
	var s := Sprite3D.new()
	s.texture = _sheet
	s.hframes = FRAMES
	s.vframes = 1 + _aims.size()
	s.pixel_size = CameraController.SPRITE_PIXEL
	s.centered = false
	s.offset = Vector2(-_fw * 0.5, -_feet)
	s.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	s.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	s.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
	s.shaded = true
	s.double_sided = true
	Villagers.lit(s)
	s.add_child(Villagers.blob_shadow(0.7))
	return s
