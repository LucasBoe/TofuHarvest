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
## He sleeps when he can: standing at his spot REST_AFTER seconds (and a
## bit of his own), with nothing to go for, he lies down there (_asleep) -
## his spear laid before him, his torch planted at his head (still burning,
## still keeping the monsters off). Up the moment his charge moves on, he is
## sent somewhere, a monster dives near or one hits him.
##
## Given work (work(): a story's companions making camp), he sets his spear
## aside and goes through its steps - walk somewhere, bend to a task there
## for a while (gathering, putting a load down, building), take up a load
## (carried on his head) or set it down - then back to his charge
## (task_done). A monster diving close by still comes first; the work goes
## on after.
##
## Outlaws (Outlaws: men, not monsters) he fights too: one fighting within
## FOE_REACT of him he goes for on his own; sent at one (attack: a right
## click on him) he runs at him, asleep or not. Each thrust that lands takes
## FOE_DAMAGE (Outlaws.hurt), FOE_COOLDOWN between them. Once the man he
## was sent at is down or runs off, he goes on to the next of the band near
## him (FOLLOW_ON) - else back to his charge.
##
## Trainers: any spearman given a training camp as his charge (the player's
## right-click; a man trained there comes out with it as his) takes his
## place in front of one of its dummies (_drill_spot - one man a dummy; any
## more keep close by and step in when one falls free) and, while recruits
## drill there, shows them the thrust at it, again and again (DRILL) -
## trains_at(camp) then holds (Villagers.drill_rate, set by the level). All
## led away, training there waits; one sent back, it goes on. A story calls
## a man over for a word (call_over / come_over: he keeps by the lord) and
## sends him back to where he was (send_back).
##
## Sprites: SHEET's walk row and its spear-attack row, each frame with
## a spear from sprites/weapons/spear_spritesheet.png laid in at the front
## hand - upright while walking, lowered step by step through the attack, and
## the thrust aimed at the monster: one of the art's angles, or one of them
## mirrored downward. The art faces right. At rest: his sleeping pose
## (spearman_sleep.png, Villagers.sleep_art), head to the right.

## A hit that took health, including a lethal hit.
signal damaged(pos: Vector2)
## A spared man (Spearman.spared: a story's own) took a hit that would have
## killed him: he stands at 0 health, the story takes it from there.
signal felled(index: int)

signal selected_changed(index: int)
## Spearman `index` finished the work he was given (work(); `tag`: its).
signal task_done(index: int, tag: String)
## A down-beat of his work at map position `at`: `kind` the work step's
## sound ("hammer", "snap", "put" - see work()).
signal struck(kind: String, at: Vector2)

## His body: the lord on foot (sprites/characters/player_on_foot.png, as
## the specialists', Villagers.SPECIALIST_SHEET) in a steel cap, a tabard
## in the clan's colour (Villagers.CLAN_TUNIC, drawn so) and mail - the
## villagers' rows (Villagers.SHEET: walk, bend, stab).
const SHEET := "res://sprites/characters/spearman_spritesheet.png"
## A man of his own (dress(): the lord's own men, Harl and Odo - in the
## lord's navy, no mail, each his head and build): his body, drawn in
## SHEET's cells with the hands where SHEET has them (and <look>_sleep.png
## beside it); his face.
const LOOK := "res://sprites/characters/%s_spritesheet.png"
const LOOK_PORTRAIT := "res://sprites/characters/portraits/%s.png"
const SPEAR := "res://sprites/weapons/spear_spritesheet.png"
## Body frame size (SHEET's), frames per row, and the rows used.
const CELL := Vector2i(Villagers.SPEC_W, Villagers.SPEC_H)
const FRAMES := 4
const ROW_WALK := 0
const ROW_STAB := 2
## Spear frame size; the spear frames held through the stab's first three
## frames (the fourth, the thrust, is aimed).
const SPEAR_PX := 11
const WINDUP := [1, 2, 3]
## The front hand in each frame (pixels from the frame's top-left), where the
## spear is held: walk row, spear-attack row.
const WALK_HAND := [Vector2i(9, 8), Vector2i(10, 9), Vector2i(9, 8), Vector2i(9, 9)]
const STAB_HAND := [Vector2i(9, 7), Vector2i(9, 5), Vector2i(9, 3), Vector2i(10, 6)]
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
## A unit he guards on the move (the lord riding on): he walks its way after
## it - its road, its bridges - in file behind it (WalkPaths.file_room), and
## takes his spot round it once it has stood STILL seconds. Far behind he
## plans the walk again less often (once it moved TRAIL_REPLAN of the way
## between them, at least REPLAN).
const STILL := 0.5
const TRAIL_REPLAN := 0.15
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
const BODY_PX := 6.5
## Health: between a villager's (10) and the player's (40); per second out in
## the cold / in the fire's warmth (heated cells).
const MAX_HEALTH := 20.0
## A story's spared man's (Harl and Odo: their fall is the lord's - the
## user, 2026-12-15, after they kept going down first at the camp).
const SPARED_HEALTH := 30.0
const REGEN := 0.04
const REGEN_WARM := 0.5
## Hungry (Villagers.hungry) his health sinks to this share at the lowest.
const HUNGER_FLOOR := 0.25
## The health bar's bottom above his feet (pixels; clear of the spear tip).
const BAR_LIFT_PX := 14.0
## The torch stick in the back hand: its color and length (pixels).
const STICK := Color(0.28, 0.19, 0.12)
const STICK_PX := 4
## At a nest: seconds between his pokes (plus up to POKE_JITTER, so a ring
## of them doesn't poke in step).
const POKE_COOLDOWN := 0.35
const POKE_JITTER := 0.3
## Hunting a monster (hunt): this close (map units) it turns on him.
const PROVOKE := 6.0
## Work (work()): the bend row's frames for gathering (reach down, gather,
## gather, up), for setting a load down and for building (the villagers'
## hammering), frames per second of each; a load on his head (a resource
## icon) sits this many pixels above his feet.
const GATHER_FRAMES := [1, 2, 2, 1]
const GATHER_FPS := 3.5
const PUT_FRAMES := [1, 2, 2, 1]
const PUT_FPS := 6.0
const BUILD_FRAMES := [2, 1, 2, 3]
const BUILD_FPS := 11.0
const LOAD_PX := 14.0
## At rest: seconds standing at his spot before he lies down to sleep, plus
## up to REST_SPREAD of his own (not all at once).
const REST_AFTER := 30.0
const REST_SPREAD := 10.0
## Badly hurt - below this share of his health - he no longer runs at
## monsters or outlaws on his own: he keeps by his charge and only fights
## back one right at him (within START). Sent at one, he still goes.
const WOUNDED := 0.35
## A story's spared man (Harl, Odo: their fall is the lord's) is badly hurt
## sooner - at this share - and then pulls back out of the fight, even sent
## at one: away from any outlaw fighting within FALL_BACK of him, at a run
## (faster than theirs), until none is (the user, 2026-12-15) - and holds
## there, not back to his charge in the thick of it, while one still fights
## within HOLD_BACK.
const SPARED_WOUNDED := 0.5
const FALL_BACK := 7.0
const HOLD_BACK := 14.0
## Outlaws: one fighting within FOE_REACT he goes for; a thrust that lands
## takes FOE_DAMAGE, then FOE_COOLDOWN s before the next. His man down or
## run off (sent at him: attack), the next of the band within FOLLOW_ON.
const FOE_REACT := 6.0
const FOE_DAMAGE := 4.0
const FOE_COOLDOWN := 0.5
const FOLLOW_ON := 7.0
## A trainer at a training camp: his place TRAIN_FRONT (model units) in
## front of a dummy; there within TRAIN_NEAR (map units) he trains. Showing
## the thrust: one every DEMO_EVERY s (plus up to DEMO_JITTER).
const TRAIN_FRONT := 0.42
const TRAIN_NEAR := 1.2
const DEMO_EVERY := 1.1
const DEMO_JITTER := 0.6
## Called over (come_over): there within CALL_NEAR of whom he was called to;
## waited for at most CALL_WAIT s.
const CALL_NEAR := 3.0
const CALL_WAIT := 25.0

## POKE: a stab at the nest he was sent at. TASK: at his work (work()).
## DRILL: a trainer showing the thrust at a training camp's dummy.
enum St { GUARD, WALK, CHASE, STAB, POKE, TASK, DRILL }

var gen: LandGenerator
var paths: WalkPaths
var monsters: Monsters
var villagers: Villagers
## The monster nests (set by Land): what he pokes when sent at one.
var nests: Nests
## The outlaws (set by a level that has them: Chapter1): men he fights.
var outlaws: Outlaws
## Ground speed factor at a map point (like the player's).
var slow: Callable
## Firelight / night amount (0..1, from the day / night cycle): torches burn
## above Villagers.TORCH_ON.
var night := 0.0
## While this says so (a Callable returning bool - a level's talk on), none
## lies down to sleep, and the sleeping get up.
var awake_while := Callable()
var _men: Array[Spearman] = []
## The sheet, and the same with the torch stick in the back hand; the stick's
## tip per sheet frame (pixels from the frame's top-left, unflipped).
var _sheet: Texture2D
var _sheet_torch: Texture2D
var _tips: Array[Vector2i] = []
## The looks of men dressed in their own (dress()): look -> [sheet, torch
## sheet, tips], each built once like the one above.
var _looks := {}
## Sheet layout: frame size, pixel rows below the feet, and the thrust angle
## (degrees above level) of each stab row (sheet rows 1..).
var _fw := 0
var _fh := 0
var _feet := 0
var _aims := PackedFloat32Array()
## The sheet row of the work poses (the body's bend row, no spear), and of
## the one at rest (lying; _lie_h: its height in pixels).
var _bend_row := 0
var _lie_row := 0
var _lie_h := 0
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
	## Walking after his charge on the move (_trail); where the charge stood
	## last frame, and how long it has stood still.
	var trailing := false
	var charge_last := Vector2.INF
	var charge_still := 0.0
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
	## His full health (MAX_HEALTH; a spared man's SPARED_HEALTH: set by the
	## story, RoadHome._meet_companions).
	var max_health := MAX_HEALTH
	var bar: Sprite3D
	var flame: CPUParticles3D
	var light: OmniLight3D
	## His work (work()): its steps, the one under way and how long it has
	## run; its tag; what he carries (a resource icon on his head).
	var task: Array = []
	var task_i := 0
	var task_t := 0.0
	var task_tag := ""
	var load: Sprite3D
	## Seconds he has stood at his spot with nothing to do (asleep from
	## REST_AFTER + drowse: _asleep); the "z" over him then (sleep_mark).
	var rest_t := 0.0
	var drowse := 0.0
	var zz: Sprite3D
	## His place round his charge (assign: angle's; at a training camp the
	## dummy he holds, see the top); the charge he was called away from
	## (call_over: send_back's).
	var slot := 0
	var called_from: Object
	## A story's own man (Chapter I: Harl and Odo): never dies - at 0 health
	## he is felled instead (the signal), and the story decides what then.
	var spared := false
	## His own look (dress(): LOOK's body, LOOK_PORTRAIT's face) - "": the
	## spearmen's.
	var look := ""
	## Showing the thrust: seconds to the next one; the dummy he shows it at
	## (map position).
	var demo_wait := 0.0
	var dummy := Vector2.INF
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
	s.drowse = _rng.randf() * REST_SPREAD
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
	# The first spot round it no other guard of it holds (again ordered to
	# a charge he guards: he keeps his).
	var taken := []
	for o in _men:
		if o != s and o.charge == charge:
			taken.append(o.angle)
	var slot := 0
	while taken.any(func(a: float) -> bool: return is_equal_approx(a, 0.6 + slot * 2.4)):
		slot += 1
	if charge is Nests.Nest:
		if not (s.charge is Nests.Nest):
			s.before = s.charge
	else:
		s.before = null
	s.charge = charge
	s.called_from = null # (a new order: nothing to send him back to)
	s.slot = slot
	s.angle = 0.6 + slot * 2.4 # the golden angle spreads them round
	s.goal = Vector2.INF
	s.charge_last = Vector2.INF # (a new charge: not on the move yet)
	if s.state == St.DRILL:
		_stand(s)
	if s.hunted:
		s.hunted = false
		if s.state == St.CHASE:
			s.prey = null
			_stand(s)


## Gives spearman `index` work: steps done one after another -
##   ["walk", to: Vector2]                  walks there (the path grid)
##   ["act", secs, frames, fps, face: Vector2, sound]
##                                          bends to a task there for
##                                          `secs` (frames of the bend row:
##                                          GATHER_FRAMES, PUT_FRAMES,
##                                          BUILD_FRAMES), facing `face`;
##                                          with a sound ("hammer", "snap",
##                                          "put"; optional) struck() on
##                                          each down-beat (the bend's
##                                          deepest frame)
##   ["carry", resource]                    takes up a load ("" sets it down)
## then task_done(index, tag) and back to his charge. Replaces any work he
## had; an empty list just stops it.
func work(index: int, steps: Array, tag := "") -> void:
	var s := man(index)
	if s == null:
		return
	s.task = steps
	s.task_i = 0
	s.task_t = 0.0
	s.task_tag = tag
	s.goal = Vector2.INF
	if steps.is_empty():
		_carry(s, "")
		if s.state == St.TASK:
			_stand(s)
	elif s.state in [St.GUARD, St.WALK]:
		s.state = St.TASK


## Work steps (work()): gather a load at `from` (facing `face`, e.g. the
## tree) and bring it to `to`, putting it down there.
static func gather_steps(from: Vector2, face: Vector2, to: Vector2, secs: float, resource := "wood",
		put_face := Vector2.INF) -> Array:
	return [["walk", from], ["act", secs, GATHER_FRAMES, GATHER_FPS, face, "snap"], ["carry", resource],
		["walk", to], ["act", 0.6, PUT_FRAMES, PUT_FPS, to if put_face == Vector2.INF else put_face, "put"], ["carry", ""]]


## Work steps: build at `at` for `secs`, facing `face`.
static func build_steps(at: Vector2, face: Vector2, secs: float) -> Array:
	return [["walk", at], ["act", secs, BUILD_FRAMES, BUILD_FPS, face, "hammer"]]


## Whether spearman `index` has work on hand.
func working(index: int) -> bool:
	var s := man(index)
	return s != null and not s.task.is_empty()


## Sends spearman `index` after monster `m` (a right click on it): he runs
## at it until it is speared or gone, then goes back to his charge.
func hunt(index: int, m: Object) -> void:
	var s := man(index)
	if s == null or m == null or monsters == null or not monsters.alive(m):
		return
	_go_for(s, m)


## Sends spearman `index` at enemy `foe` (a right click on it): a monster
## (hunt) or an outlaw (Outlaws.Outlaw) - him he runs at, asleep or not,
## until he is down or runs off; then at the next of the band near him
## (FOLLOW_ON), else back to his charge.
func attack(index: int, foe: Object) -> void:
	if foe is Outlaws.Outlaw:
		var s := man(index)
		if s != null and outlaws != null and outlaws.targetable(foe):
			_go_for(s, foe)
	else:
		hunt(index, foe)


func _go_for(s: Spearman, foe: Object) -> void:
	s.prey = foe
	s.hunted = true
	s.cooldown = 0.0
	if s.state != St.STAB: # (a stab under way ends first, then the chase)
		s.state = St.CHASE
		s.goal = Vector2.INF
		s.path = PackedVector2Array()


# ---------------------------------------------------------------------------
# Trainers (any spearman at a training camp: see the top)
# ---------------------------------------------------------------------------

## Whether `b` is a training camp (built or not).
static func is_camp(b: Object) -> bool:
	return b is PlacedBuilding and (b as PlacedBuilding).def_id == "training_camp"


## Whether a spearman trains at `camp` now: sent there (his charge) and at
## his place by one of its dummies (the level's Villagers.drill_rate).
func trains_at(camp: Object) -> bool:
	for s in _men:
		if _training(s) and s.charge == camp:
			return true
	return false


## Spearman s at his training camp, at his dummy (not off after a monster
## or an outlaw, nor walking up, nor one too many for its dummies).
func _training(s: Spearman) -> bool:
	if s.state not in [St.GUARD, St.DRILL] or not _camp_trainer(s):
		return false
	var spot: Variant = _spot(s)
	return spot != null and s.pos.distance_to(spot) <= TRAIN_NEAR


## Recruits drill at the camp spearman s trains at.
func _recruits_at(s: Spearman) -> bool:
	return villagers != null and not (villagers.training_info(s.charge).recruits as Array).is_empty()


## Calls spearman `index` over to `who` (the lord - a unit he then keeps
## by, as his charge) for a word; send_back sends him back to where he was
## (his training camp). The last man there leaving: its training waits.
func call_over(index: int, who: Object) -> void:
	var s := man(index)
	if s == null or who == null:
		return
	var was := s.charge
	if was != who:
		assign(index, who)
		s.called_from = was
	s.rest_t = 0.0


## Calls them over (call_over) and waits until each is within CALL_NEAR of
## `who` (or gone, or CALL_WAIT s passed): `await` it.
func come_over(indices: Array, who: Object) -> void:
	var called: Array[Spearman] = []
	for i: int in indices:
		call_over(i, who)
		if man(i):
			called.append(man(i))
	var waited := 0.0
	while waited < CALL_WAIT:
		var at: Variant = _charge_pos(who)
		if at == null:
			return
		var there := true
		for s in called:
			if _men.has(s) and s.charge == who and s.pos.distance_to(at) > CALL_NEAR:
				there = false
		if there:
			return
		await get_tree().process_frame
		waited += get_process_delta_time()


## Whether spearman `index` stands within CALL_NEAR of `who`.
func is_near(index: int, who: Object) -> bool:
	var s := man(index)
	var at: Variant = _charge_pos(who)
	return s != null and at != null and s.pos.distance_to(at) <= CALL_NEAR


## Sends spearman `index` back to where he was called away from
## (call_over) - his training camp: there training goes on. False if he
## wasn't called (or was given another charge since, or it is gone).
func send_back(index: int) -> bool:
	var s := man(index)
	if s == null or s.called_from == null or _charge_pos(s.called_from) == null:
		return false
	var to := s.called_from
	assign(index, to)
	return true


## Puts spearman `index` at `at` at once (a story's cut: carried home after
## a fall), standing, whatever he was after let go; his charge stays.
func put(index: int, at: Vector2) -> void:
	var s := man(index)
	if s == null:
		return
	s.prey = null
	s.hunted = false
	s.trailing = false
	s.path = PackedVector2Array()
	s.path_i = 0
	s.goal = Vector2.INF
	s.charge_last = Vector2.INF
	_carry(s, "")
	s.task = []
	_stand(s)
	_place(s, paths.walkable_position(at) if paths else at)


## The training camp spearman `index` trains at - sent there, or called
## away from it (null: none).
func camp_of(index: int) -> PlacedBuilding:
	var s := man(index)
	if s == null:
		return null
	for c: Object in [s.charge, s.called_from]:
		if is_camp(c):
			return c as PlacedBuilding
	return null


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
	var rested := s.rest_t if not (awake_while.is_valid() and awake_while.call()) else 0.0
	s.rest_t = 0.0 # (awake - unless he stands at rest, below)
	if s.charge is Nests.Nest and not (s.charge as Nests.Nest).alive:
		# The nest is done for: back to whom he guarded.
		s.charge = s.before
		s.before = null
		s.goal = Vector2.INF
	if s.state == St.STAB and not (s.spared and _wounded(s) and s.prey is Outlaws.Outlaw):
		_stab(s, delta, cam)
		return
	if s.state == St.POKE:
		_poke(s, delta, cam)
		return
	if s.state == St.DRILL:
		_drill(s, delta, cam)
		return
	if s.state == St.STAB:
		_stand(s) # (his thrust broken off: badly hurt, out of the fight)
	if _pulls_back(s):
		_fall_back(s, delta) # (Harl, Odo badly hurt: out of the fight)
		return
	if s.spared and outlaws and _wounded(s) and outlaws.fighter_near(s.pos, HOLD_BACK) != null \
			and not (s.prey is Monsters.Monster or (monsters and _diver_near(s, START) != null)):
		# Clear of it: he waits there till the fighting is over (a beast
		# diving right at him he still spears).
		s.prey = null
		s.hunted = false
		if s.state != St.GUARD:
			_stand(s)
		return
	# A monster diving close by - else an outlaw fighting: go for it
	# (badly hurt: only one right at him).
	if s.cooldown <= 0.0 and s.state != St.CHASE:
		var hurt_bad := _wounded(s)
		var m: Object = _diver_near(s, START if hurt_bad else REACT) if monsters else null
		if m == null and outlaws:
			m = outlaws.fighter_near(s.pos, START if hurt_bad else FOE_REACT)
		if m != null:
			s.prey = m
			s.state = St.CHASE
			s.goal = Vector2.INF
	if s.state != St.CHASE and not s.task.is_empty():
		_do_task(s, delta)
		return
	if s.state == St.CHASE:
		if not _still_after(s) or _falls_back(s):
			# His man down or run off (sent at him): the next of the band.
			var next: Object = outlaws.next_near(s.prey, s.pos, FOLLOW_ON) \
				if s.hunted and outlaws and s.prey is Outlaws.Outlaw else null
			if next != null:
				s.prey = next
				s.goal = Vector2.INF
			else:
				s.prey = null
				s.hunted = false
				_stand(s)
				s.goal = Vector2.INF # back to his spot (or his work)
		if s.state == St.CHASE:
			var at := _ground(_prey_body(s.prey))
			if s.hunted and s.prey is Monsters.Monster and s.pos.distance_to(at) <= PROVOKE:
				monsters.provoke(s.prey, s, s.pos)
			if s.pos.distance_to(at) <= START:
				if s.cooldown <= 0.0 or not (s.prey is Outlaws.Outlaw):
					_start_stab(s, cam)
				else:
					_face(s, at - s.pos) # (squared up, his next thrust coming)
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
		s.rest_t = rested + delta
		return
	if _on_the_move(s, delta):
		_trail(s, delta)
		return
	if s.trailing:
		# His charge stopped: to his spot round it.
		s.trailing = false
		_stand(s)
		s.goal = Vector2.INF
	if s.state == St.GUARD:
		var trainer := _camp_trainer(s)
		var leave := TRAIN_NEAR * 0.5 if trainer else LEAVE
		if s.pos.distance_to(spot) > leave and (spot as Vector2).distance_to(s.goal) > REPLAN:
			_set_out(s, spot)
			s.state = St.WALK
		elif _can_poke(s):
			_start_poke(s, cam)
		elif trainer and _recruits_at(s):
			# Recruits at the dummies: he shows them the thrust, again and
			# again (and stays up).
			_face(s, s.dummy - s.pos)
			s.demo_wait -= delta
			if s.demo_wait <= 0.0:
				_start_drill(s, cam)
		else:
			s.rest_t = rested + delta # (at his spot, nothing to do: soon asleep)
		return
	if (spot as Vector2).distance_to(s.goal) > REPLAN:
		_set_out(s, spot) # the charge moved on
	if _follow(s, SPEED, delta):
		_stand(s)


## The step of his work under way (work()); the next once it is done.
func _do_task(s: Spearman, delta: float) -> void:
	s.state = St.TASK
	var step: Array = s.task[s.task_i]
	var done := false
	match String(step[0]):
		"walk":
			var to: Vector2 = paths.walkable_position(step[1]) if paths else step[1]
			if to.distance_to(s.goal) > 0.01:
				_set_out(s, to)
			done = _follow(s, SPEED, delta)
		"act":
			var was := _act_beat(step, s.task_t)
			s.task_t += delta
			var beat := _act_beat(step, s.task_t)
			if beat != was and step.size() > 5 and String(step[5]) != "" and beat == _down_beat(step[2]):
				var at: Vector2 = step[4]
				struck.emit(String(step[5]), s.pos + (at - s.pos).limit_length(0.3))
			_face(s, (step[4] as Vector2) - s.pos)
			done = s.task_t >= float(step[1])
		"carry":
			_carry(s, String(step[1]))
			done = true
	if not done:
		return
	s.task_i += 1
	s.task_t = 0.0
	s.goal = Vector2.INF
	if s.task_i < s.task.size():
		return
	s.task = []
	_stand(s)
	task_done.emit(_men.find(s), s.task_tag)


## Where in its frames an "act" step is after t seconds.
static func _act_beat(step: Array, t: float) -> int:
	return int(t * float(step[3])) % (step[2] as Array).size()


## The down-beat of a bend's frames: its deepest (highest) frame, the first
## time it comes.
static func _down_beat(frames: Array) -> int:
	var best := 0
	for i in frames.size():
		if int(frames[i]) > int(frames[best]):
			best = i
	return best


## Takes up a load (a resource icon on his head; "" sets it down).
func _carry(s: Spearman, resource: String) -> void:
	if resource == "":
		if s.load:
			s.load.visible = false
		return
	if s.load == null:
		s.load = Sprite3D.new()
		s.load.pixel_size = CameraController.SPRITE_PIXEL
		s.load.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		s.load.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
		s.load.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
		s.load.shaded = true
		s.load.double_sided = true
		Villagers.lit(s.load)
		s.load.position = Vector3(0, LOAD_PX * CameraController.SPRITE_PIXEL, 0)
		s.sprite.add_child(s.load)
	s.load.texture = _load_icon(resource)
	s.load.visible = true


## A resource's icon as a carried load (cropped, outlined; cached).
var _load_icons := {}
func _load_icon(resource: String) -> Texture2D:
	if not _load_icons.has(resource):
		var icon_name: String = Villagers.CARRY_ICON.get(resource, resource)
		var icon := Villagers.rgba(load(icon_name if icon_name.begins_with("res://") else Villagers.ICON % icon_name))
		icon = icon.get_region(icon.get_used_rect())
		var img := Image.create_empty(icon.get_width() + 2, icon.get_height() + 2, false, Image.FORMAT_RGBA8)
		img.blit_rect(icon, Rect2i(Vector2i.ZERO, icon.get_size()), Vector2i.ONE)
		_load_icons[resource] = ImageTexture.create_from_image(Villagers.outlined(img, img.get_width(), img.get_height()))
	return _load_icons[resource]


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


## Asleep at his spot (rest_t past REST_AFTER and his drowse).
func _asleep(s: Spearman) -> bool:
	return s.rest_t >= REST_AFTER + s.drowse


## Whether his charge is a unit on the move (moved within STILL seconds).
## (A unit standing: he keeps his place in its file.)
func _on_the_move(s: Spearman, delta: float) -> bool:
	if s.charge is PlacedBuilding or s.charge is Nests.Nest:
		return false
	var c: Variant = _charge_pos(s.charge)
	if c == null:
		return false
	if s.charge_last == Vector2.INF:
		s.charge_still = STILL
	elif (c as Vector2).distance_to(s.charge_last) > 0.001:
		s.charge_still = 0.0
	else:
		s.charge_still += delta
	s.charge_last = c
	if s.charge_still < STILL:
		return true
	WalkPaths.file_room(s.charge, s, s.pos, s.pos.distance_to(c))
	return false


## After his charge on the move, its way: the walk to it (planned again as
## it goes on), no closer than his place in its file - he holds there while
## it is nearer.
func _trail(s: Spearman, delta: float) -> void:
	var c: Vector2 = s.charge_last
	s.state = St.WALK
	if not s.trailing or c.distance_to(s.goal) > maxf(REPLAN, s.pos.distance_to(c) * TRAIL_REPLAN):
		s.trailing = true
		_set_out(s, c)
	var room := WalkPaths.file_room(s.charge, s, s.pos,
		WalkPaths.distance_along(s.pos, s.path, s.path_i, c))
	if room > 0.0 and _follow(s, SPEED, delta, room) and not s.path.is_empty():
		s.goal = Vector2.INF # at the walk's end, or stuck: plan it again


## Walks his path (at most `limit` this frame); true once at its end - or
## when there is none (his goal is where he stands, or out of reach) or he
## got nowhere for STUCK seconds.
func _follow(s: Spearman, speed: float, delta: float, limit := INF) -> bool:
	if s.path_i >= s.path.size():
		return true
	var here := s.pos
	var start := here
	var step := minf(speed * delta * (slow.call(here) as float if slow.is_valid() else 1.0), limit)
	var allowed := step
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
	s.stuck_t = s.stuck_t + delta if moved < allowed * 0.1 else 0.0
	return s.path_i >= s.path.size() or s.stuck_t > STUCK


## The nearest monster diving within `reach` of him (null if none).
func _diver_near(s: Spearman, reach := REACT) -> Object:
	var best: Object = null
	var best_d := reach
	for m in monsters.diving():
		var d := s.pos.distance_to(_ground(monsters.body_position(m)))
		if d < best_d:
			best = m
			best_d = d
	return best


func _diving(m: Object) -> bool:
	return m is Monsters.Monster and monsters.alive(m) and monsters.diving().has(m)


## Badly hurt (WOUNDED share of his health or less).
func _wounded(s: Spearman) -> bool:
	return s.health <= s.max_health * (SPARED_WOUNDED if s.spared else WOUNDED)


## Out of the fight (Outlaws leave him be: not among their foes): a spared
## man badly hurt (SPARED_WOUNDED) - pulling back or holding back.
func out_of_fight(s: Spearman) -> bool:
	return s.spared and _wounded(s)


## A spared man badly hurt with an outlaw fighting near (SPARED_WOUNDED):
## he pulls back (_fall_back).
func _pulls_back(s: Spearman) -> bool:
	return s.spared and outlaws != null and _wounded(s) and not (s.prey is Monsters.Monster) \
		and outlaws.fighter_near(s.pos, FALL_BACK) != null


## Out of the fight: his prey let go (sent or not), away from the nearest
## outlaw fighting, at a run.
func _fall_back(s: Spearman, delta: float) -> void:
	s.prey = null
	s.hunted = false
	var o := outlaws.fighter_near(s.pos, FALL_BACK)
	var away := s.pos - o.pos
	if away.length() < 0.01:
		away = Vector2.RIGHT
	var to := s.pos + away.normalized() * FALL_BACK
	to = paths.walkable_position(to) if paths else to
	if to.distance_to(s.goal) > REPLAN or s.path_i >= s.path.size():
		_set_out(s, to)
	s.state = St.WALK
	_follow(s, RUN, delta)


## Gone after his prey on his own and badly hurt now: he lets it go unless
## it is right at him (WOUNDED).
func _falls_back(s: Spearman) -> bool:
	if s.hunted or not _wounded(s) or not _prey_alive(s.prey):
		return false
	return s.pos.distance_to(_ground(_prey_body(s.prey))) > START


## Whether he keeps after his prey: a monster still diving (or hunted, alive);
## an outlaw still to be gone for and fighting (or sent at him).
func _still_after(s: Spearman) -> bool:
	if s.prey is Outlaws.Outlaw:
		return outlaws != null and outlaws.targetable(s.prey) and (s.hunted or outlaws.fighting(s.prey))
	return _diving(s.prey) or (s.hunted and s.prey is Monsters.Monster and monsters.alive(s.prey))


## Whether `o` (a monster or an outlaw) is still there to strike.
func _prey_alive(o: Object) -> bool:
	if o is Outlaws.Outlaw:
		return outlaws != null and outlaws.targetable(o)
	return o is Monsters.Monster and monsters != null and monsters.alive(o)


## `o`'s body (world: aiming at it) - a monster's, an outlaw's.
func _prey_body(o: Object) -> Vector3:
	if o is Outlaws.Outlaw:
		return outlaws.body_position(o)
	return monsters.body_position(o)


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
	if cam == null or s.prey == null or not _prey_alive(s.prey):
		return
	_aim_at(s, cam, _prey_body(s.prey))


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
	var alive := s.prey != null and _prey_alive(s.prey)
	if alive and not s.struck:
		_aim(s, cam)
		var at := _ground(_prey_body(s.prey))
		if s.pos.distance_to(at) > REACH * 0.7:
			# The last step in - never off walkable ground (water, a building).
			var next := s.pos + (at - s.pos).limit_length(RUN * delta)
			if paths == null or paths.walkable_position(next) == next:
				_place(s, next)
	if not s.struck and int(s.stab_t * STAB_FPS) >= FRAMES - 1:
		s.struck = true
		if alive and s.pos.distance_to(_ground(_prey_body(s.prey))) <= REACH:
			if s.prey is Outlaws.Outlaw:
				outlaws.hurt(s.prey, FOE_DAMAGE, s.pos, s)
			else:
				monsters.spear(s.prey, s.pos)
	if s.stab_t >= FRAMES / STAB_FPS + STAB_HOLD:
		_stand(s)
		s.goal = Vector2.INF # back to his spot
		if s.prey is Outlaws.Outlaw:
			# A man fights back: at him again after a moment (or on to the
			# next of the band, sent at them: the chase picks him).
			s.cooldown = FOE_COOLDOWN
			if s.hunted or _still_after(s):
				s.state = St.CHASE
			else:
				s.prey = null
		elif s.hunted and _prey_alive(s.prey):
			s.cooldown = COOLDOWN
			s.state = St.CHASE # missed: after it again
		else:
			s.cooldown = COOLDOWN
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


## A spearman sent to a training camp who holds one of its dummies (trains
## there once at his place; the rest keep close by).
func _camp_trainer(s: Spearman) -> bool:
	return is_camp(s.charge) and _charge_pos(s.charge) != null and not _drill_spot(s).is_empty()


func _start_drill(s: Spearman, cam: Camera3D) -> void:
	s.state = St.DRILL
	s.stab_t = 0.0
	s.path = PackedVector2Array()
	_aim_at(s, cam, _dummy_point(s))


## Showing the thrust (the stab, at the dummy - it takes no harm); then a
## moment before the next (DEMO_EVERY).
func _drill(s: Spearman, delta: float, _cam: Camera3D) -> void:
	s.stab_t += delta
	if s.stab_t >= FRAMES / STAB_FPS + STAB_HOLD:
		_stand(s)
		s.demo_wait = DEMO_EVERY + _rng.randf() * DEMO_JITTER


## The middle of the dummy he shows the thrust at (world).
func _dummy_point(s: Spearman) -> Vector3:
	var d := s.dummy if s.dummy.is_finite() else s.pos + Vector2.RIGHT
	return Vector3(d.x, gen.walk_at(d) + 0.25, d.y)


## A trainer's place at his training camp: TRAIN_FRONT in front of the
## dummy he holds (_dummy_of; mesh meta "dummies"), and that dummy -
## [where he stands, the dummy] (map positions); [] if each has its man.
func _drill_spot(s: Spearman) -> Array:
	var b := s.charge as PlacedBuilding
	var c := Vector2(b.node.position.x, b.node.position.z)
	var mi := b.node as MeshInstance3D
	var dummies: PackedVector3Array = mi.mesh.get_meta("dummies", PackedVector3Array()) \
			if mi and mi.mesh else PackedVector3Array()
	if dummies.is_empty():
		var p := c + Vector2.from_angle(s.angle) * _charge_radius(b)
		return [paths.walkable_position(p) if paths else p, c]
	var k := _dummy_of(s, b, dummies.size())
	if k < 0:
		return []
	var d := dummies[k]
	var stand := b.node.transform * (d + Vector3(0, 0, TRAIN_FRONT))
	var at := b.node.transform * d
	var p2 := Vector2(stand.x, stand.z)
	return [paths.walkable_position(p2) if paths else p2, Vector2(at.x, at.z)]


## Which of camp b's n dummies spearman s holds (-1: none - each has its
## man). The men sent there hold the one of their slot (assign: the first
## free, so a man sent back takes his again); any more step in, in slot
## order, where a dummy falls free.
func _dummy_of(s: Spearman, b: PlacedBuilding, n: int) -> int:
	var men: Array[Spearman] = []
	for o in _men:
		if o.charge == b:
			men.append(o)
	men.sort_custom(func(x: Spearman, y: Spearman) -> bool:
		return x.slot < y.slot or (x.slot == y.slot and _men.find(x) < _men.find(y)))
	var held := {}
	var rest: Array[Spearman] = []
	for o in men:
		if o.slot < n and not held.has(o.slot):
			held[o.slot] = o
			if o == s:
				return o.slot
		else:
			rest.append(o)
	var r := rest.find(s)
	for k in n:
		if not held.has(k):
			if r == 0:
				return k
			r -= 1
	return -1


## His spot around the charge (null if the charge is gone) - at a training
## camp, if he holds one of its dummies: his place by it (_drill_spot).
func _spot(s: Spearman) -> Variant:
	var c: Variant = _charge_pos(s.charge)
	if c == null:
		return null
	if is_camp(s.charge):
		var ds := _drill_spot(s)
		if not ds.is_empty():
			s.dummy = ds[1]
			return ds[0]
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
	s.sprite.position = Vector3(p.x, gen.walk_at(p) + 0.03, p.y)


## Faces the way he goes (on screen; the art faces right).
func _face(s: Spearman, dir: Vector2) -> void:
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return
	var sx := dir.x * cam.global_basis.x.x + dir.y * cam.global_basis.x.z
	if absf(sx) > 0.05:
		s.sprite.flip_h = sx < 0.0


func _animate(s: Spearman, delta: float, cam: Camera3D) -> void:
	var asleep := _asleep(s)
	if s.zz == null and asleep:
		s.zz = Villagers.sleep_mark()
		s.sprite.add_child(s.zz)
	if s.zz != null:
		Villagers.place_sleep_mark(s.zz, asleep, Vector2(CELL.y * 0.5 - 1.0, _lie_h), s.sprite.flip_h,
			float(_men.find(s)) * 0.43, cam)
	if asleep:
		s.sprite.frame = _lie_row * FRAMES
	elif s.state in [St.STAB, St.POKE, St.DRILL]:
		s.sprite.frame = s.aim_row * FRAMES + mini(int(s.stab_t * STAB_FPS), FRAMES - 1)
	elif s.state == St.TASK and not s.moving and s.task_i < s.task.size() \
			and String(s.task[s.task_i][0]) == "act":
		var step: Array = s.task[s.task_i]
		var frames: Array = step[2]
		s.sprite.frame = _bend_row * FRAMES + int(frames[int(s.task_t * float(step[3])) % frames.size()])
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
	if not _torch_on():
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
	s.rest_t = 0.0 # (woken: up on his feet)
	damaged.emit(s.pos)
	if s.health <= 0.0:
		if s.spared:
			s.health = 0.0
			felled.emit(_men.find(s))
			return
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
	if villagers and villagers.hungry:
		# Hungry (Villagers.HUNGER_PER_DAY): no healing, weaker by the hour -
		# but never starved to death (HUNGER_FLOOR).
		if s.health > s.max_health * HUNGER_FLOOR:
			s.health = maxf(s.health - villagers.hunger_step, s.max_health * HUNGER_FLOOR)
		return
	if s.health < s.max_health:
		var warm := gen.cells[gen.cell_at(s.pos)].heat != FireHeat.Level.COLD
		s.health = minf(s.max_health, s.health + delta * (REGEN_WARM if warm else REGEN))


func _update_bar(s: Spearman, cam: Camera3D) -> void:
	s.bar.visible = cam != null and s.health < s.max_health
	if not s.bar.visible:
		return
	s.bar.texture = Villagers.health_bar_texture(s.health, s.max_health)
	var lift := _lie_h + 2.0 if _asleep(s) else BAR_LIFT_PX
	s.bar.position = s.sprite.position + cam.global_basis.y * lift * CameraController.SPRITE_PIXEL


## Torches burn: dark enough, and the village has wood to spare for them
## (Villagers.torches_lit: builds first).
func _torch_on() -> bool:
	return night > Villagers.TORCH_ON and (villagers == null or villagers.torches_lit)


## At night: the torch sheet, and flame + light at the stick's tip (in
## billboard space, following the sprite's pixels and its flip).
func _update_torch(s: Spearman, cam: Camera3D) -> void:
	var lit := _torch_on()
	var own: Array = _looks.get(s.look, [_sheet, _sheet_torch, _tips])
	s.sprite.texture = own[1] if lit else own[0]
	s.flame.emitting = lit
	s.flame.visible = lit
	s.light.visible = lit
	if not lit or cam == null:
		return
	var tip: Vector2i = own[2][s.sprite.frame]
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
		if absf(off.dot(up)) < CELL.y * 0.6 * px and (off - up * off.dot(up)).length() < CELL.x * 0.5 * px \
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
		var lift := BAR_LIFT_PX + Villagers.BAR_H + 2.0 if s.bar.visible else CELL.y + 4.0
		_markers[k].visible = true
		_markers[k].position = s.sprite.position + cam.global_basis.y * (lift + bob) * CameraController.SPRITE_PIXEL


## Name, title and what he is doing, for the HUD (NpcDetails).
func describe(index: int) -> Dictionary:
	var s := man(index)
	if s == null:
		return {}
	var text := ""
	if s.state in [St.CHASE, St.STAB] and s.prey is Outlaws.Outlaw:
		text = "Fighting an outlaw!"
	elif s.state in [St.CHASE, St.STAB]:
		text = "Going for a diving monster with his spear!"
	elif _camp_trainer(s):
		if not _training(s):
			text = "On his way to the training camp, to train men."
		elif _recruits_at(s):
			text = "Training the recruits: showing them the thrust."
		else:
			text = "At the training camp, waiting for recruits."
	elif _charge_pos(s.charge) == null:
		text = "Standing watch. Right-click a building or someone for him to guard, or a monster nest to attack."
	elif s.charge is Nests.Nest:
		text = "Poking the monster nest with his spear!"
	elif _asleep(s):
		text = "Asleep at his post - up the moment he is needed."
	elif is_camp(s.charge):
		text = "At the training camp. Every dummy has its trainer."
	elif _wounded(s):
		text = "Badly hurt: keeping close to %s, out of the fight." % _charge_name(s.charge)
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

## Man `index` in a look of his own (LOOK % look: a story's named man), from
## now on - his sheets built once for all who wear it.
func dress(index: int, look: String) -> void:
	if index < 0 or index >= _men.size() or not ResourceLoader.exists(LOOK % look):
		return
	if not _looks.has(look):
		var keep := [_sheet, _sheet_torch, _tips]
		_tips = []
		_make_sheet(LOOK % look)
		_looks[look] = [_sheet, _sheet_torch, _tips]
		_sheet = keep[0]
		_sheet_torch = keep[1]
		_tips = keep[2]
	var s := _men[index]
	s.look = look
	s.sprite.texture = _looks[look][0]


## Man `index`'s face (24 x 24): his look's (LOOK_PORTRAIT), else null - the
## spearmen's own then.
func portrait(index: int) -> Texture2D:
	if index < 0 or index >= _men.size() or _men[index].look == "":
		return null
	var path := LOOK_PORTRAIT % _men[index].look
	return load(path) as Texture2D if ResourceLoader.exists(path) else null


## A spearman's walk (`body`: SHEET or a LOOK, row ROW_WALK) with his spear
## upright in his front hand, as he carries it, on SHEET's cells - not
## outlined: a figure's art on a hand-built level (LevelFigure, cell CELL).
static func carrying(body: Texture2D) -> Texture2D:
	var npc := Villagers.rgba(body)
	var art := Villagers.rgba(load(SPEAR))
	var pose := _spear_pose(art.get_region(Rect2i(0, 0, SPEAR_PX, SPEAR_PX)))
	var img := Image.create_empty(FRAMES * CELL.x, CELL.y, false, Image.FORMAT_RGBA8)
	for f in FRAMES:
		var o := Vector2i(f * CELL.x, 0)
		img.blend_rect(pose.img, Rect2i(0, 0, SPEAR_PX, SPEAR_PX), o + WALK_HAND[f] - pose.grip)
		img.blend_rect(npc, Rect2i(f * CELL.x, ROW_WALK * CELL.y, CELL.x, CELL.y), o)
	return ImageTexture.create_from_image(img)


## Builds the sheet: row 0 walking (spear upright), then one stab row per
## aim (wind-up with the lowering spear, the thrust at that aim). Each frame
## is a body frame with the spear held at the hand (behind the figure), on a
## canvas that fits every frame (figure centered), outlined like the villagers.
## (`sheet`: another body drawn in SHEET's cells, hands where its are - a
## look's, dress().)
func _make_sheet(sheet := SHEET) -> void:
	var npc := Villagers.rgba(load(sheet))
	var art := Villagers.rgba(load(SPEAR))
	var stab_row := ROW_STAB if npc.get_height() >= (ROW_STAB + 1) * CELL.y else ROW_WALK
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
	# (A look's own body - a taller head - has its arms looked for where
	# the spearmen's are: _arms' `ref`.)
	var ref: Image = Villagers.rgba(load(SHEET)) if sheet != SHEET else null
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
	# Last, the work poses: the body's bend row, the spear set aside.
	var bend_row := Villagers.ROW_PUT if npc.get_height() >= (Villagers.ROW_PUT + 1) * CELL.y else ROW_WALK
	var no_spear := {"img": null, "grip": Vector2i.ZERO, "angle": 0.0}
	var bend: Array = []
	for f in FRAMES:
		bend.append([bend_row, f, Vector2i.ZERO, no_spear])
	_bend_row = rows.size()
	rows.append(bend)
	# Canvas: everything in every frame, the body centered, 1 px for the outline.
	var lo := Vector2i.ZERO
	var hi := CELL
	for row: Array in rows:
		for c: Array in row:
			if (c[3] as Dictionary).img == null:
				continue
			var at: Vector2i = c[2] - (c[3] as Dictionary).grip
			lo = lo.min(at)
			hi = hi.max(at + Vector2i(SPEAR_PX, SPEAR_PX))
	# (Room too for him lying, his torch planted at his head, and his spear
	# laid before him: 2 rows below the feet.)
	var half := maxi(maxi(CELL.x / 2 - lo.x, hi.x - CELL.x / 2) + 1, CELL.y / 2 + 3)
	_fw = half * 2
	_fh = maxi(hi.y, CELL.y + 2) - lo.y + 2
	var body := Vector2i(half - CELL.x / 2, 1 - lo.y)
	_feet = _fh - (body.y + CELL.y)
	_lie_row = rows.size()
	var img := Image.create_empty(FRAMES * _fw, (rows.size() + 1) * _fh, false, Image.FORMAT_RGBA8)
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
				if pose.img != null:
					im.blend_rect(pose.img, Rect2i(0, 0, SPEAR_PX, SPEAR_PX), o + c[2] - pose.grip)
				im.blend_rect(npc, Rect2i(c[1] * CELL.x, c[0] * CELL.y, CELL.x, CELL.y), o)
			# Torch: a stick held up in the back hand (as the villagers do:
			# behind the middle of the widest row, the arms).
			var arms := _arms(npc, c[0], c[1], ref)
			var at := o + Vector2i(arms.x - 3, arms.y)
			for dy in STICK_PX:
				torch.set_pixel(at.x, at.y - dy, STICK)
			_tips.append(at - Vector2i(f * _fw, r * _fh) - Vector2i(0, STICK_PX))
	_lay_row(npc, poses, img, torch, sheet)
	_sheet = ImageTexture.create_from_image(Villagers.outlined(img, _fw, _fh))
	_sheet_torch = ImageTexture.create_from_image(Villagers.outlined(torch, _fw, _fh))


## The row at rest (_lie_row, every frame alike): his sleeping pose
## (Villagers.sleep_art: on his back, head to the right, a knee up) on the
## feet's line, centered across - else walk frame Villagers.SLEEP_FRAME
## turned on its side; his spear (its flattest pose) laid on the ground
## before him; in `torch` the stick planted upright at his head.
func _lay_row(npc: Image, poses: Array[Dictionary], img: Image, torch: Image, sheet := SHEET) -> void:
	var lie: Image = Villagers.sleep_art(sheet)
	var low := 0
	if lie == null:
		lie = Image.create_empty(CELL.y, CELL.x, false, Image.FORMAT_RGBA8)
		low = -1
		var high := CELL.x
		for y in CELL.y:
			for x in CELL.x:
				var c := npc.get_pixel(Villagers.SLEEP_FRAME * CELL.x + x, ROW_WALK * CELL.y + y)
				if c.a > 0.5:
					lie.set_pixel(CELL.y - 1 - y, x, c)
					high = mini(high, x)
					low = maxi(low, x)
		lie = lie.get_region(Rect2i(0, high, CELL.y, maxi(1, low - high + 1)))
	_lie_h = lie.get_height()
	var flat: Dictionary = poses[0]
	for p: Dictionary in poses:
		if absf(float(p.angle)) < absf(float(flat.angle)):
			flat = p
	var floor_y := _fh - _feet - 1
	var x0 := (_fw - lie.get_width()) / 2
	for f in FRAMES:
		var o := Vector2i(f * _fw, _lie_row * _fh)
		for im: Image in [img, torch]:
			im.blend_rect(lie, Rect2i(Vector2i.ZERO, lie.get_size()), o + Vector2i(x0, floor_y + 1 - _lie_h))
			# The spear: its shaft's row on the ground, 2 rows before him.
			var spear: Image = flat.img
			var used := spear.get_used_rect()
			im.blend_rect(spear, used, o + Vector2i((_fw - used.size.x) / 2, floor_y + 2 - used.size.y / 2))
		var at := o + Vector2i(x0 + lie.get_width() + 1, floor_y)
		for dy in STICK_PX + 2:
			torch.set_pixel(at.x, at.y - dy, STICK)
		_tips.append(at - o - Vector2i(0, STICK_PX + 2))


## The arms in a body frame: (middle x, y) of its widest row of pixels
## among the top Villagers.SPEC_ARMS rows of the figure (the shoulders, not
## a hand swung low). With `ref` (SHEET's art: `npc` a look's, a taller
## head or not) those rows start where ref's figure does.
static func _arms(npc: Image, row: int, frame: int, ref: Image = null) -> Vector2i:
	var best := Vector2i(CELL.x / 2, 7)
	var widest := 0
	var top := -1
	if ref:
		for y in CELL.y:
			if top < 0 and not FigureSheet._empty(ref, Rect2i(frame * CELL.x, row * CELL.y + y, CELL.x, 1)):
				top = y
	for y in CELL.y:
		if top >= 0 and y >= top + Villagers.SPEC_ARMS:
			break
		var lo := CELL.x
		var hi := -1
		for x in CELL.x:
			if npc.get_pixel(frame * CELL.x + x, row * CELL.y + y).a > 0.5:
				lo = mini(lo, x)
				hi = maxi(hi, x)
		if hi >= 0 and top < 0:
			top = y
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
	s.vframes = _lie_row + 1
	s.pixel_size = CameraController.SPRITE_PIXEL
	s.centered = false
	s.offset = Vector2(-_fw * 0.5, -_feet)
	s.modulate = Villagers.SPEC_LIGHT # (the lord's colours in the units' light)
	s.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	s.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	s.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
	s.shaded = true
	s.double_sided = true
	Villagers.lit(s)
	s.add_child(Villagers.blob_shadow(0.7))
	return s
