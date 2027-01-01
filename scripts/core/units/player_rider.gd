class_name PlayerRider
extends Node3D
## The player: the lord on horseback (pixel sprite, 1 texel = 1 world texel so
## it stays pixel-perfect). Selected (left click on him / Space; a gold arrow
## over his head), a right click on the ground rides him there: a path from
## the level's ground (LevelGround.ride_path - on generated land an A* path
## around the rivers, ponds, forests and buildings he knows of, planned anew
## as he sees more: _learn_way), or as close as he can get.
## Knows nothing about the map itself: everything about the ground (height,
## paths, slow ground, the fire's warmth) comes from the LevelGround given to
## setup(), so he rides on generated land and hand-built levels alike. Faces the way it rides and bobs while moving.
## Carries a torch: a small flame and a flickering light. Plays the horse loop
## while riding. Monster stings hurt him (a health bar over his head while
## hurt); it heals slowly, faster in the fire's warmth; at 0 health he comes
## to again by the fire, healed. What he takes out of storages (cargo) rides
## packed on the horse's back.
## On foot (go_on_foot: a level where he has left the horse, as the
## prologue): his sheet instead (FigureSheet: walking, and poses such as an
## attack - play()), no horse, no torch; footsteps (the level picks them for
## the ground: set_steps).
## Follows a figure (follow(): a level's right click on it) as a spearman
## his charge; holds a small thing in his hands (hold(): a scene's prop);
## carries someone home lying across the horse's back (carry_person(): a
## fallen villager, Villagers.carry_home).
## On horseback he strikes with his torch (strike(): Chapter I sends him
## at monsters and nests, LordStrike) - `struck` as the blow lands.
## Left standing on horseback he and the horse idle (IDLES, _idle_step): small
## stirs now and then, after a while the horse grazes; by night they sleep -
## in the saddle, or lying by a fire's warmth. Any order wakes them at once
## (wake()).

signal selection_changed(selected: bool)
## A mounted strike's blow lands (strike(), on its STRIKE_HIT frame).
signal struck
## His cargo changed (packed, or emptied for a new map).
signal cargo_changed
## His health ran out (hurt) - he is whole again, and back home unless
## `respawn` is off (then whoever listens deals with it: a story).
signal fell

const SPRITE := "res://sprites/characters/player.png"
const HORSE := "res://audio/horse_loop.wav"
## Where the torch hand is in the sprite (pixels from the bottom-left).
const TORCH_PX := Vector2(7, 17)
## Much tougher than a villager (Villagers.MAX_HEALTH 10): 20 stings.
const MAX_HEALTH := 40.0
## Health per second: out in the cold, in the fire's warmth (heated cells).
const REGEN := 0.08
const REGEN_WARM := 1.0
## The health bar's bottom above his feet, in pixels (over head and torch).
const BAR_LIFT_PX := 20.0
## The drawn figure (horse and rider): height and half width in pixels.
const FIGURE_PX := Vector2(17, 9)
## The horse's legs in the sprite: x of the near (right-hand) leg of the hind
## and of the front pair (the far leg stands one column left of it), and the
## first row (from the top) below the belly.
const LEGS_X := [9, 15]
const LEG_TOP := 20
## His pack's bottom middle: on the horse's back behind him (pixels from the
## sprite's bottom-left), drawn a little behind the figure (world units) so
## he sits in front of it.
const PACK_PX := Vector2(8, 8)
const PACK_BEHIND := 0.1
## The most items he carries (taken out of storages one at a time).
const CARRY_MAX := 5
## Following (follow): he keeps FOLLOW_DIST from the figure, on his side of
## it; stands while it stays within FOLLOW_LEAVE more of that, sets out once
## it goes, the walk re-planned as it moves on (FOLLOW_REPLAN) - as a
## spearman by his charge.
const FOLLOW_DIST := 1.4
const FOLLOW_LEAVE := 1.2
const FOLLOW_REPLAN := 1.0
## The trot (sheet frames 1.., frame 0 stands still): per frame the pose of
## the hind near, hind far, front near and front far leg, and how many pixels
## the body rides up. Strides (each pair spread, the near leg forward, the far
## one back: they never cross, which at a pixel wide only flickers) and,
## between them, the body up over the legs with a diagonal pair lifted.
enum Leg { PLANT, FWD, BACK, LIFT }
const TROT := [
	[Leg.FWD, Leg.BACK, Leg.FWD, Leg.BACK, 0],
	[Leg.PLANT, Leg.LIFT, Leg.LIFT, Leg.PLANT, 1],
	[Leg.FWD, Leg.BACK, Leg.FWD, Leg.BACK, 0],
	[Leg.LIFT, Leg.PLANT, Leg.PLANT, Leg.LIFT, 1],
]
## World units ridden per trot frame (the legs keep pace with the ground,
## slower in swamp and forest).
const TROT_STEP := 0.3
## The mounted strike (sheet frames after the trot; strike()): per frame
## whether his arm leaves its place (STRIKE_ARM, cleared), the arm's pixels
## drawn instead ([x, y from the art's top-left, sleeve or hand]), and the
## torch flame (as TORCH_PX). Wind-up: torch back and high; the blow: arm
## out over the horse's head, the flame in front of it; back again.
const STRIKE := [
	[true, [[10, 12, 0], [9, 11, 1]], Vector2(6, 21)],
	[true, [[14, 13, 0], [15, 13, 0], [16, 12, 1]], Vector2(21, 13)],
	[false, [], Vector2(9, 19)],
]
const STRIKE_ARM := [Vector2i(10, 13), Vector2i(9, 14)]
const STRIKE_COLORS := [Color8(0x84, 0x21, 0x78), Color8(0xf1, 0xb4, 0x7b)]
## The frame the blow lands on, the pace, and the last frame held (seconds).
const STRIKE_HIT := 1
const STRIKE_FPS := 9.0
const STRIKE_HOLD := 0.12
## The torch flares as the blow lands.
const STRIKE_FLARE := 1.8

## His idles, on horseback: drawn by tools/player_idle.py, a row each in
## this order, cells of IDLE_CELL (the art's frame with more room at the
## sides). Per idle the steps [frame, seconds] it begins with, those it goes
## round in (none: it plays once), and how it ends when it is over by itself
## (woken, he is up at once).
const IDLE_SHEET := "res://sprites/characters/player_idle.png"
const IDLE_CELL := Vector2i(40, 24)
## On foot, up a ladder (climb): his sheet, its steps cut to CLIMBER_CELL, the
## hand's torch in it (from its bottom left), his pace (m/s), frames a metre.
const CLIMBER := "res://sprites/characters/player_no_horae_spritesheet.png"
const CLIMBER_CELL := Vector2i(12, 13)
const CLIMBER_FRAMES := 4
const CLIMBER_TORCH := Vector2(10, 8)
const LADDER_UP := 1.5
const LADDER_DOWN := 2.2
const LADDER_STEPS := 4.0
const HugeRock := preload("res://scripts/core/land/huge_rock.gd")
## The horse without him: cells of the idles (standing, grazing), and the
## row the saddle starts at.
const STEED: Array[Vector2i] = [Vector2i(0, 0), Vector2i(1, 3), Vector2i(2, 3)]
const STEED_SADDLE := 16
const IDLES := {
	"shift": {"in": [[0, 0.5], [1, 1.6], [2, 0.25], [1, 1.4], [0, 0.4]]},
	"tail": {"in": [[0, 0.12], [1, 0.16], [0, 0.12], [2, 0.16], [0, 0.12], [1, 0.16], [0, 0.12], [2, 0.2]]},
	"look": {"in": [[0, 1.1], [1, 0.25], [0, 1.2]]},
	"graze": {"in": [[0, 0.45]], "round": [[1, 0.5], [2, 0.35], [1, 0.35], [2, 0.35], [1, 0.9], [3, 0.6],
		[2, 0.35], [3, 0.35], [2, 0.35], [1, 0.5], [4, 0.14], [5, 0.16], [4, 0.14], [1, 0.8]], "out": [[0, 0.45]]},
	"saddle": {"in": [[0, 1.4]], "round": [[1, 1.3], [2, 1.5]], "out": [[0, 0.8]]},
	"lain": {"in": [[0, 1.8]], "round": [[1, 1.3], [2, 1.5]], "out": [[0, 1.0]]},
}
const STIRS := ["shift", "tail", "look"]
## Seconds standing until the first stir, and between them (from, to).
const STIR_FIRST := 2.5
const STIR_GAP := Vector2(3.0, 7.0)
## By day the horse grazes once they stood this long, for so long at a time,
## and again after so long (from, to).
const GRAZE_AFTER := 20.0
const GRAZE_FOR := Vector2(12.0, 25.0)
const GRAZE_GAP := Vector2(15.0, 30.0)
## By night (`night` above this) they fall asleep after so long
## (Spearmen.REST_AFTER).
const SLEEP_NIGHT := 0.5
const SLEEP_AFTER := 30.0
## Asleep: the torch flame (as TORCH_PX; by the fire it is stuck in the
## ground, as drawn), his head for the "z" (pixels from his feet's middle),
## the health bar's lift and where his pack is (as PACK_PX; by the fire on
## the ground behind him).
const ASLEEP := {
	"saddle": {"torch": Vector2(7, 10), "head": Vector2(3, 12), "bar": 17.0, "pack": PACK_PX},
	"lain": {"torch": Vector2(28.5, 5), "head": Vector2(-2, 9), "bar": 13.0, "pack": Vector2(1, 0)},
}
## The torch burns low meanwhile: the share of its light, reach and flame
## left, and the seconds it takes to burn down.
const LOW_LIGHT := 0.4
const LOW_RANGE := 0.65
const LOW_FLAME := 0.65
const LOW_IN := 3.0
## Grazing or asleep the grass about them goes down: how far around (m), the
## seconds it takes, and to stand up again once they are off.
const PRESS_RADIUS := 2.0
const PRESS_IN := 1.5
const PRESS_OUT := 4.0

@export var speed: float = 2.9

## The level's ground (setup): height, paths, speed, warmth.
var ground: LevelGround
var _path := PackedVector2Array()
var _path_i := 0
## Where the ride is to (the spot asked for; INF: none to plan anew), what
## he knew of the land when it was planned (LevelGround.knowledge), and when
## he may next plan it anew (_t).
var _goal := Vector2.INF
var _known := 0
var _replan_at := 0.0
## A ride over land since learned (a river, a forest where he took it for
## open ground) is planned anew - at most this often (s).
const REPLAN_GAP := 0.3
var _target := Vector2.ZERO
var _moving := false
var _walk_t := 0.0
var _sprite: Sprite3D
## The torch hand (rides up and down with the body).
var _hand: Node3D
var _light: OmniLight3D
## 0 = day, 1 = night: the torch burns brighter and wider in the dark.
var night := 0.0
var _horse: AudioStreamPlayer3D
var _flicker := FastNoiseLite.new()
var _t := 0.0
var health := MAX_HEALTH
## Thrown into the mud by a beast (Mireworm): this long (s) his horse only
## struggles on, at STAGGER_PACE.
var stagger := 0.0
const STAGGER_PACE := 0.25
## The health bar steps aside (in cutscenes: Level.cutscene).
var health_hidden := false
var _bar: Sprite3D
## Selected (Main): the gold arrow bobs over his head, as over a selected
## villager or spearman.
var selected := false:
	set(value):
		if selected == value:
			return
		selected = value
		selection_changed.emit(selected)
var _marker: Sprite3D
## Where he comes to after falling (by the fire).
var _home := Vector2.ZERO
## What he carries ({resource: units}, taken out of storages), and its pile
## on the horse's back.
var cargo := {}
## The kind of each unit of food among it (Storage.FOOD).
var food: Array[String] = []
var _pack: Sprite3D
var _art_w := 24
var _shadow: MeshInstance3D
## On foot (go_on_foot): his sheet, its walking frames (0: on horseback),
## and the figure's size, bar height and stride for them.
var _foot: FigureSheet
var _foot_rows := PackedStringArray()
var _foot_frames := 0
## A pose playing once (play): its row (0: none) and time.
var _pose_row := 0
var _pose_t := 0.0
var _pose_fps := 8.0
## A mounted strike under way: seconds into it (-1: none), its blow landed.
var _strike_t := -1.0
var _strike_hit := false
## His idles: seconds he has stood unasked, the one playing ("": none), its
## step list ("in", "round", "out"), place in it and time on it, when the
## next stir and the next grazing are due and the grazing ends (_stood).
var _stood := 0.0
var _idle := ""
var _idle_part := "in"
var _idle_i := 0
var _idle_t := 0.0
var _stir_at := STIR_FIRST
var _graze_at := GRAZE_AFTER
var _graze_end := 0.0
var _awake_tex: Texture2D
var _idle_tex: Texture2D
var _torch_low := 0.0
var _press_at := Vector2.ZERO
var _press := 0.0
var _fire_bits: CPUParticles3D
var _zz: Sprite3D
var _figure_px := FIGURE_PX
var _bar_lift := BAR_LIFT_PX
var _step_len := TROT_STEP
## On foot: his footsteps, one per footfall (set_steps).
var _feet: AudioStreamPlayer3D
## The figure he follows (follow; null: none), and where his walk to it
## goes.
var follow_target: Node3D
var _follow_goal := Vector2.INF
## What he holds (hold), its offset (pixels: bottom-left from his feet).
var _held: Sprite3D
## Whom he carries (carry_person): their figure, lying.
var _person: Sprite3D
## How many walks he has been sent on (walk_to): a scene that sends him
## itself can tell its own orders from the player's.
var walk_orders := 0
## Aboard a boat (Boats.board_lord): the boat sets where he is each frame
## (ride_at); he goes nowhere himself till he steps off (step_off).
var riding := false
## Off his horse, up a ladder or on it (climb; Lookouts): the way, how far up
## (m), whether coming down, and where he goes then.
var aloft := false
var _ladder := PackedVector3Array()
var _ladder_len := 0.0
var _ladder_i := 0.0
var _ladder_down := false
var _after := Vector2.INF
var _foot_tex: Texture2D
## The horse waiting at the foot.
var _steed: Sprite3D
var _steed_t := 0.0
var _look_t := 0.0


func setup(p_ground: LevelGround, start: Vector2) -> void:
	ground = p_ground
	if _sprite == null:
		_build()
	_home = start
	health = MAX_HEALTH
	cargo = {}
	food = []
	_pack.visible = false
	carry_person(null)
	cargo_changed.emit()
	teleport(start)


func _build() -> void:
	var texel := CameraController.SPRITE_PIXEL
	_sprite = Sprite3D.new()
	_sprite.name = "Sprite"
	var art := Villagers.rgba(load(SPRITE))
	var w := art.get_width()
	_art_w = w
	_awake_tex = ImageTexture.create_from_image(sheet(art))
	_idle_tex = ImageTexture.create_from_image(idle_sheet(Villagers.rgba(load(IDLE_SHEET))))
	_sprite.texture = _awake_tex
	_sprite.hframes = 1 + TROT.size() + STRIKE.size()
	_sprite.pixel_size = texel
	_sprite.centered = false
	# (Frames have a pixel of room around the art, for the outline.)
	_sprite.offset = Vector2(-w * 0.5 - 1, -1)
	_sprite.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_sprite.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	_sprite.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
	_sprite.shaded = true
	_sprite.double_sided = true
	Villagers.lit(_sprite)
	_sprite.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	add_child(_sprite)
	_shadow = Villagers.blob_shadow(2.4)
	add_child(_shadow)
	_bar = Villagers.health_bar()
	add_child(_bar)
	_marker = Villagers.selection_marker()
	_marker.visible = false
	add_child(_marker)
	_pack = Sprite3D.new()
	_pack.name = "Pack"
	_pack.pixel_size = texel
	_pack.centered = false
	_pack.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_pack.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	_pack.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
	_pack.shaded = true
	_pack.double_sided = true
	_pack.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_pack.visible = false
	Villagers.lit(_pack) # lit like him (his torch too)
	add_child(_pack)

	# Torch flame + light at the hand (in sprite space, so it follows flips).
	_hand = Node3D.new()
	_hand.name = "Torch"
	_sprite.add_child(_hand)
	_hand.position = Vector3((TORCH_PX.x - w * 0.5) * texel, TORCH_PX.y * texel, 0.02)
	_fire_bits = _flame()
	_hand.add_child(_fire_bits)
	_light = OmniLight3D.new()
	_light.name = "TorchLight"
	_light.light_color = Color(1.0, 0.62, 0.28)
	_light.omni_range = 12.0
	_light.omni_attenuation = 0.35
	_light.position = Vector3(0, 1.0, 0)
	_hand.add_child(_light)
	_flicker.frequency = 3.0

	# Positional: heard where he rides (Main registers it with the AudioManager).
	_horse = AudioStreamPlayer3D.new()
	_horse.name = "Horse"
	_horse.stream = load(HORSE)
	_horse.volume_db = -8.0
	add_child(_horse)
	_zz = Villagers.sleep_mark()
	add_child(_zz)
	var con := get_node_or_null("/root/Console") as DevConsole
	if con:
		con.add_command("lordidle", _cmd_idle, "The lord idles that way now (no name: lists them).", "lordidle [name]",
			func(i: int, _args: PackedStringArray) -> PackedStringArray:
				return PackedStringArray(IDLES.keys()) if i == 0 else PackedStringArray(), self)


func teleport(p: Vector2) -> void:
	wake()
	_mount()
	follow_target = null
	_target = p
	_moving = false
	_path = PackedVector2Array()
	position = Vector3(p.x, ground.height_at(p), p.y)


## On foot from now on: his figure from `art`, a sheet of `cell`-sized
## frames (FigureSheet: row 0 walking, frame 0 also standing still; the rows
## below poses, named by `rows` for play()) - no horse, no torch; picking,
## the health bar and the arrow fit the smaller figure. `p_speed`: his
## walking pace; `step`: world units walked per frame.
func go_on_foot(art: Texture2D, cell: Vector2i, rows := PackedStringArray(), p_speed := 2.5, step := 0.36) -> void:
	if _sprite == null:
		_build()
	wake()
	_foot = FigureSheet.build(art, cell)
	_foot_rows = rows
	_sprite.texture = ImageTexture.create_from_image(_foot.image)
	_sprite.frame = 0
	_sprite.hframes = _foot.columns
	_sprite.vframes = _foot.counts.size()
	_sprite.offset = Vector2(-floorf(_foot.cell_size.x * 0.5), -1)
	var w := _foot.figure.x
	var h := _foot.figure.y
	_art_w = w
	_foot_frames = _foot.counts[0]
	_figure_px = Vector2(h, ceilf(w * 0.5) + 1)
	_bar_lift = h + 3.0
	_step_len = step
	speed = p_speed
	_hand.visible = false
	_horse.stop()
	_shadow.queue_free()
	_shadow = Villagers.blob_shadow(1.4)
	add_child(_shadow)
	if _feet == null:
		_feet = AudioStreamPlayer3D.new()
		_feet.name = "Feet"
		_feet.max_polyphony = 2
		add_child(_feet)


## On foot: plays his sheet's row named `pose` once (`p_fps` frames a
## second) - an attack - then he walks and stands again.
func play(pose: String, p_fps := 8.0) -> void:
	var row := _foot_rows.find(pose)
	if _foot == null or row <= 0 or row >= _foot.counts.size():
		push_warning("PlayerRider: no pose \"%s\" in his sheet" % pose)
		return
	_pose_row = row
	_pose_t = 0.0
	_pose_fps = p_fps


## On foot: his footsteps - `stream` played once per footfall (an
## AudioStreamRandomizer of step sounds), `db` loud. The level picks them by
## the ground he walks on (and may change them every frame).
func set_steps(stream: AudioStream, db := 0.0) -> void:
	if _feet == null:
		return
	if _feet.stream != stream:
		_feet.stream = stream
	_feet.volume_db = db


## His footsteps' player (on foot; null on horseback).
func feet_player() -> AudioStreamPlayer3D:
	return _feet


## Ride to map point p - around obstacles, or as close as he can get. Ends
## following.
## Aboard a boat: where he stands on it now (Boats, each frame).
func ride_at(at: Vector3) -> void:
	wake()
	_mount()
	riding = true
	position = at
	halt()


## Off the boat, onto the bank at `p`.
func step_off(p: Vector2) -> void:
	riding = false
	teleport(p)


## Gets off his horse and goes up `way` (world, from the ground up); the horse
## waits. His next order brings him down first (climb_down).
func climb(way: PackedVector3Array) -> void:
	if aloft or _foot_frames > 0 or way.size() < 2:
		return
	halt()
	wake()
	_strike_t = -1.0
	aloft = true
	_ladder = way
	_ladder_len = HugeRock.length(way)
	_ladder_i = 0.0
	_ladder_down = false
	_after = Vector2.INF
	if _foot_tex == null:
		_foot_tex = ImageTexture.create_from_image(climber_sheet(Villagers.rgba(load(CLIMBER))))
	if _steed == null:
		_steed = _sprite.duplicate(0) as Sprite3D
		for c in _steed.get_children():
			c.free()
		_steed.name = "Horse waiting"
		_steed.top_level = true
		_steed.material_override = null # (its own: the picture is in it)
		_steed.position = Vector3.ZERO
		_steed.texture = ImageTexture.create_from_image(steed_sheet(Villagers.rgba(load(IDLE_SHEET))))
		_steed.hframes = STEED.size()
		_steed.vframes = 1
		_steed.offset = Vector2(-IDLE_CELL.x * 0.5 - 1, -1)
		Villagers.lit(_steed)
		add_child(_steed)
		_steed.add_child(Villagers.blob_shadow(2.4))
	_steed.global_position = global_position
	_steed.flip_h = _sprite.flip_h
	_steed.frame = 0
	_steed_t = 0.0
	_steed.visible = true
	_shadow.visible = false
	_horse.stop()
	_sprite.texture = _foot_tex
	_sprite.hframes = CLIMBER_FRAMES
	_sprite.vframes = 1
	_sprite.frame = 0
	_sprite.offset = Vector2(-CLIMBER_CELL.x * 0.5 - 1, -1)
	_figure_px = Vector2(CLIMBER_CELL.y, 6)
	_bar_lift = CLIMBER_CELL.y + 3.0


func climb_down() -> void:
	_ladder_down = aloft


func coming_down() -> bool:
	return aloft and _ladder_down


## How far up the ladder he is (m).
func ladder_at() -> float:
	return _ladder_i if aloft else 0.0


## On the horse again where it stands (at once: carried off, or down).
func _mount() -> void:
	if not aloft:
		return
	aloft = false
	_ladder_down = false
	_steed.visible = false
	_shadow.visible = true
	_sprite.position = Vector3.ZERO
	_sprite.flip_h = _steed.flip_h
	_sprite.texture = _awake_tex
	_sprite.hframes = 1 + TROT.size() + STRIKE.size()
	_sprite.frame = 0
	_sprite.offset = Vector2(-_art_w * 0.5 - 1, -1)
	_figure_px = FIGURE_PX
	_bar_lift = BAR_LIFT_PX
	position = _steed.global_position


func _ladder_step(delta: float) -> void:
	var was := _ladder_i
	_ladder_i = move_toward(_ladder_i, 0.0 if _ladder_down else _ladder_len, (LADDER_DOWN if _ladder_down else LADDER_UP) * delta)
	if _ladder_down and _ladder_i <= 0.0:
		_mount()
		if _after.is_finite():
			_go(_after)
		return
	var cam := get_viewport().get_camera_3d()
	position = HugeRock.along(_ladder, _ladder_i) + Vector3.UP * 0.05
	# (Before the poles, not between them.)
	_sprite.position = cam.global_basis.z * Spearmen.TOP_CLEAR if cam else Vector3.ZERO
	if was != _ladder_i:
		_walk_t += absf(_ladder_i - was) * LADDER_STEPS
		_sprite.frame = int(_walk_t) % CLIMBER_FRAMES
		_look_t = 0.0
	else:
		_sprite.frame = 1
		_look_t -= delta
		if _look_t <= 0.0:
			_look_t = randf_range(3.0, 8.0)
			_sprite.flip_h = randf() < 0.5
	# The horse grazes now and then.
	_steed_t += delta
	var t := fmod(_steed_t, 14.0)
	_steed.frame = 0 if t < 5.0 else 1 + int(t * 1.5) % 2


func walk_to(p: Vector2) -> void:
	walk_orders += 1
	follow_target = null
	_strike_t = -1.0 # (a swing under way is broken off)
	_go(p)


## Follows `target` (a Node3D on the ground: a level figure) until he is sent
## elsewhere (walk_to) or it is gone (freed or hidden).
func follow(target: Node3D) -> void:
	wake()
	follow_target = target if target != self else null
	_follow_goal = Vector2.INF
	_follow_step(true)


## Turns to face map point `p` (standing).
func face_toward(p: Vector2) -> void:
	wake()
	_face(p - map_position())


## On horseback: he stops and strikes with his torch (STRIKE: wind-up, the
## blow over the horse's head - `struck` - and back). False if he can't (on
## foot, or a strike under way). Face the target first (face_toward).
func strike() -> bool:
	if aloft: # (down to it first)
		_ladder_down = true
		return false
	if _foot_frames > 0 or _strike_t >= 0.0 or _sprite == null:
		return false
	wake()
	_moving = false
	_path = PackedVector2Array()
	_path_i = 0
	_strike_t = 0.0
	_strike_hit = false
	return true


func is_striking() -> bool:
	return _strike_t >= 0.0


## Stops where he is (a scene's own doing: not a walk order).
func halt() -> void:
	_path = PackedVector2Array()
	_path_i = 0
	_moving = false


## Holds `tex` in his hands (null: nothing), its bottom-left `at` pixels from
## his feet's middle; it rides up and down with his steps.
func hold(tex: Texture2D, at := Vector2i.ZERO) -> void:
	if tex == null:
		if _held:
			_held.visible = false
		return
	if _held == null:
		_held = Sprite3D.new()
		_held.name = "Held"
		_held.pixel_size = CameraController.SPRITE_PIXEL
		_held.centered = false
		_held.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		_held.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
		_held.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
		_held.shaded = true
		_held.double_sided = true
		_held.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		Villagers.lit(_held)
		add_child(_held)
	_held.texture = tex
	_held.offset = Vector2(at)
	_held.visible = true


## Carries someone: frame `frame` of `sheet` (`columns` x `rows` frames: a
## figure lying on its frame's floor - a fallen villager, see
## Villagers.carry_home) across the horse's back behind him, over his pack
## if he has one; on foot over his shoulder. Null: nobody (set down -
## whoever gave it shows them again).
func carry_person(sheet: Texture2D, columns := 1, rows := 1, frame := 0) -> void:
	wake()
	if sheet == null:
		if _person:
			_person.visible = false
		return
	if _person == null:
		_person = Sprite3D.new()
		_person.name = "Person"
		_person.pixel_size = CameraController.SPRITE_PIXEL
		_person.centered = false
		_person.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		_person.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
		_person.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
		_person.shaded = true
		_person.double_sided = true
		_person.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		Villagers.lit(_person) # lit like him
		add_child(_person)
	_person.texture = sheet
	_person.hframes = maxi(columns, 1)
	_person.vframes = maxi(rows, 1)
	_person.frame = frame
	_person.offset = Vector2(-floorf(sheet.get_width() / float(_person.hframes) * 0.5), 0)
	_person.visible = true
	_person.position = _person_offset()


## Whether he carries someone (carry_person).
func carries_person() -> bool:
	return _person != null and _person.visible


## Walks to `p` (at height `y` on a stacked ground, if given).
func _go(p: Vector2, y := NAN) -> void:
	wake()
	if aloft: # (down first)
		_after = p
		_ladder_down = true
		return
	if ground == null:
		return
	if not is_nan(y) and ground is GridGround:
		_path = (ground as GridGround).walk_path_between(global_position, Vector3(p.x, y, p.y))
		_goal = Vector2.INF
	else:
		_path = ground.ride_path(map_position(), p)
		_goal = p
		_known = ground.knowledge()
	_path_i = 0
	_moving = not _path.is_empty()
	if _moving:
		_target = _path[_path.size() - 1]


## Felled, he comes to at home (set_home) - off: he only falls (`fell`).
var respawn := true
## How often he has come to there: an arrow loosed at him before does not follow
## him home (Outlaws._loose).
var came_to := 0


## Where he comes to again when he falls (hurt): his start, unless a story
## moves it on (a camp on the way).
func set_home(p: Vector2) -> void:
	_home = p


## Takes `amount` damage (a monster's sting); at 0 he comes to again by the
## fire, healed.
func hurt(amount: float) -> void:
	wake()
	health -= amount
	if health <= 0.0:
		health = MAX_HEALTH
		stagger = 0.0
		fell.emit()
		if respawn:
			came_to += 1
			teleport(_home)


## Distance along a ray (world space; `up`: the camera's up, the way the
## sprite stands) to his figure, or -1 if it misses.
func ray_distance(origin: Vector3, dir: Vector3, up: Vector3) -> float:
	var px := CameraController.SPRITE_PIXEL
	var c := position + up * (_figure_px.x * 0.5 * px)
	var t := (c - origin).dot(dir)
	var off := (c - origin) - dir * t
	if absf(off.dot(up)) < _figure_px.x * 0.5 * px and (off - up * off.dot(up)).length() < _figure_px.y * px:
		return t
	return -1.0


## His figure (picking, the hover outline).
func sprite() -> Sprite3D:
	return _sprite


## On foot: his sheet (null on horseback), and the row a pose is on (-1:
## none).
func foot_sheet() -> FigureSheet:
	return _foot


func foot_row(pose: String) -> int:
	return _foot_rows.find(pose) if _foot else -1


func is_moving() -> bool:
	return _moving


func horse_player() -> AudioStreamPlayer3D:
	return _horse


func map_position() -> Vector2:
	return Vector2(position.x, position.z)


func _process(delta: float) -> void:
	if ground == null:
		return
	_t += delta
	stagger = maxf(stagger - delta, 0.0)
	if riding:
		_moving = false # (the boat carries him: Boats places him)
	else:
		_follow_step()
	var here := map_position()
	_learn_way(here)
	if _moving and not riding and not aloft:
		var step := speed * delta * ground.speed_factor(here) * (STAGGER_PACE if stagger > 0.0 else 1.0)
		_walk_t += step / _step_len
		while _path_i < _path.size():
			var to := _path[_path_i] - here
			var d := to.length()
			if d > step:
				here += to / d * step
				_face(to)
				break
			here = _path[_path_i]
			step -= d
			_path_i += 1
		if _path_i >= _path.size():
			_moving = false
	if aloft:
		_ladder_step(delta)
	elif not riding:
		position = Vector3(here.x, ground.height_at(here) + 0.05, here.y)
	# Trot frames while riding (the torch rides up and down with him).
	var f := int(_walk_t) % TROT.size() if _moving else -1
	var torch := Vector2(TORCH_PX.x, TORCH_PX.y + (TROT[f][4] as int if f >= 0 else 0))
	var flare := 1.0
	_idle_step(delta, here)
	_press_step(delta, here)
	if aloft:
		torch = CLIMBER_TORCH
	elif _foot_frames > 0:
		# (The even frames put a foot down.)
		var ff := int(_walk_t) % _foot_frames if _moving else 0
		if _moving and ff != _sprite.frame and ff % 2 == 0 and _feet.stream:
			_feet.play()
		if _pose_row > 0:
			# A pose plays out first.
			_pose_t += delta
			var i := int(_pose_t * _pose_fps)
			if i < _foot.counts[_pose_row]:
				ff = _foot.frame(_pose_row, i)
			else:
				_pose_row = 0
		_sprite.frame = ff
	elif _strike_t >= 0.0:
		_strike_t += delta
		var i := mini(int(_strike_t * STRIKE_FPS), STRIKE.size() - 1)
		if i >= STRIKE_HIT and not _strike_hit:
			_strike_hit = true
			struck.emit()
		_sprite.frame = 1 + TROT.size() + i
		torch = STRIKE[i][2]
		flare = STRIKE_FLARE if i == STRIKE_HIT else 1.0
		if _strike_t >= STRIKE.size() / STRIKE_FPS + STRIKE_HOLD:
			_strike_t = -1.0
	elif _idle != "":
		_sprite.frame = IDLES.keys().find(_idle) * _sprite.hframes + int(IDLES[_idle][_idle_part][_idle_i][0])
		if is_asleep():
			torch = ASLEEP[_idle].torch
	else:
		_sprite.frame = f + 1
	# The torch hand, mirrored with him (the art faces right).
	var px := CameraController.SPRITE_PIXEL
	_hand.position.z = 0.02
	_hand.position.x = (torch.x - (CLIMBER_CELL.x if aloft else _art_w) * 0.5) * px * (-1.0 if _sprite.flip_h else 1.0)
	_hand.position.y = torch.y * px
	if is_asleep(): # (as drawn, on the sprite's own plane: right on its stick)
		var view := get_viewport().get_camera_3d()
		if view:
			_hand.position = view.global_basis.x * _hand.position.x + CameraController.upright(view) * _hand.position.y + view.global_basis.z * 0.05
	_light.light_energy = (lerpf(1.4, 3.4, night) + 0.35 * _flicker.get_noise_1d(_t * 12.0)) * flare \
		* lerpf(1.0, LOW_LIGHT, _torch_low)
	_light.omni_range = lerpf(12.0, 16.0, night) * lerpf(1.0, LOW_RANGE, _torch_low)
	_fire_bits.scale = Vector3.ONE * lerpf(1.0, LOW_FLAME, _torch_low)
	# Horse sound while riding.
	if _moving and not _horse.playing and _foot_frames == 0:
		_horse.play()
	elif not _moving and _horse.playing:
		_horse.stop()
	if health < MAX_HEALTH:
		health = minf(MAX_HEALTH, health + delta * (REGEN_WARM if ground.is_warm(here) else REGEN))
	_update_bar()
	_update_marker()
	if _pack.visible:
		_pack.position = _pack_offset()
	if _person and _person.visible:
		_person.position = _person_offset()
		_person.flip_h = _sprite.flip_h
	if _held and _held.visible:
		# In front of him, up a pixel with him on the odd (raised) frames.
		var cam := get_viewport().get_camera_3d()
		var up := 1.0 if _foot_frames > 0 and _sprite.frame < _foot_frames and _sprite.frame % 2 == 1 else 0.0
		_held.position = _sprite.position + (cam.global_basis.z * 0.05 if cam else Vector3.ZERO) \
			+ (CameraController.upright(cam) if cam else Vector3.UP) * up * CameraController.SPRITE_PIXEL


## Awake at once and up as ever (every order to him, and a blow, does this);
## standing on, he is some time falling asleep again.
func wake() -> void:
	_stood = 0.0
	_stir_at = STIR_FIRST
	_graze_at = GRAZE_AFTER
	_torch_low = 0.0
	_idle_end()


## Asleep, in the saddle or by a fire.
func is_asleep() -> bool:
	return ASLEEP.has(_idle)


## On horseback, left standing: starts and plays his idles. In a talk or a
## cutscene he only stirs, and does not look away.
func _idle_step(delta: float, here: Vector2) -> void:
	if _foot_frames > 0 or aloft:
		return
	if _moving or riding or stagger > 0.0 or _strike_t >= 0.0:
		wake()
		return
	var busy := health_hidden or LevelTalk.talking()
	if busy and not (_idle in ["", "shift", "tail"]):
		wake()
	_stood = 0.0 if busy else _stood + delta
	var dark := night > SLEEP_NIGHT
	if _idle == "":
		if busy:
			_stir_at -= delta # (_stood rests)
		if dark and _stood >= SLEEP_AFTER and not carries_person():
			_idle_start("lain" if ground.is_warm(here) and not ground.is_built(here) else "saddle")
		elif not dark and _stood >= _graze_at and not ground.is_built(here):
			_graze_end = _stood + randf_range(GRAZE_FOR.x, GRAZE_FOR.y)
			_idle_start("graze")
		elif _stood >= _stir_at:
			_idle_start(STIRS[randi() % (2 if busy else STIRS.size())])
	else:
		_idle_play(delta, dark)
	_torch_low = move_toward(_torch_low, 1.0, delta / LOW_IN) if is_asleep() else 0.0
	Villagers.place_sleep_mark(_zz, is_asleep() and _idle_part == "round",
		ASLEEP[_idle].head if is_asleep() else Vector2.ZERO, _sprite.flip_h, 0.3, get_viewport().get_camera_3d())


## The grass laid down about them: map x, z, radius, how far (0..1) - for the
## grass (grass.gdshader).
func rested() -> Vector4:
	return Vector4(_press_at.x, _press_at.y, PRESS_RADIUS, _press) if _press > 0.0 else Vector4.ZERO


func _press_step(delta: float, here: Vector2) -> void:
	if aloft:
		here = Vector2(_steed.global_position.x, _steed.global_position.z)
	if (_idle == "graze" or is_asleep()) and (_press <= 0.0 or here.distance_to(_press_at) < 0.5):
		_press_at = here
		_press = minf(_press + delta / PRESS_IN, 1.0)
	else:
		_press = maxf(_press - delta / PRESS_OUT, 0.0)


func _idle_start(idle: String) -> void:
	_idle = idle
	_idle_part = "in"
	_idle_i = 0
	_idle_t = 0.0
	_sprite.frame = 0
	_sprite.texture = _idle_tex
	_sprite.hframes = _idle_tex.get_width() / (IDLE_CELL.x + 2)
	_sprite.vframes = IDLES.size()
	_sprite.offset = Vector2(-IDLE_CELL.x * 0.5 - 1, -1)


## Goes on in the idle's steps: round and round till its time is over (the
## grazing's, or the night's), then out of it.
func _idle_play(delta: float, dark: bool) -> void:
	var it: Dictionary = IDLES[_idle]
	_idle_t += delta
	while _idle_t >= float(it[_idle_part][_idle_i][1]):
		_idle_t -= float(it[_idle_part][_idle_i][1])
		_idle_i += 1
		var over := not dark if is_asleep() else dark or _stood >= _graze_end
		if _idle_part == "round" and over:
			_idle_part = "out"
			_idle_i = 0
		elif _idle_i >= (it[_idle_part] as Array).size():
			_idle_i = 0
			if _idle_part == "out" or not it.has("round"):
				if is_asleep():
					_stood = 0.0 # (a new day)
					_graze_at = GRAZE_AFTER
				elif _idle == "graze":
					_graze_at = _stood + randf_range(GRAZE_GAP.x, GRAZE_GAP.y)
				_stir_at = _stood + randf_range(STIR_GAP.x, STIR_GAP.y)
				_idle_end()
				return
			_idle_part = "round"


## Back to the sheet he rides and strikes from.
func _idle_end() -> void:
	if _idle == "":
		return
	_idle = ""
	_zz.visible = false
	_sprite.frame = 0
	_sprite.texture = _awake_tex
	_sprite.hframes = 1 + TROT.size() + STRIKE.size()
	_sprite.vframes = 1
	_sprite.offset = Vector2(-_art_w * 0.5 - 1, -1)


## Dev: `lordidle <name>` - that idle at once (asleep: only by night).
func _cmd_idle(args: PackedStringArray) -> String:
	if args.is_empty() or not IDLES.has(args[0]):
		return "lordidle " + " | ".join(PackedStringArray(IDLES.keys()))
	if _foot_frames > 0:
		return "He is on foot here."
	if ASLEEP.has(args[0]) and night <= SLEEP_NIGHT:
		return "Only by night."
	halt()
	wake()
	_graze_end = _stood + GRAZE_FOR.y
	_idle_start(args[0])
	return args[0]


## Riding into land he had not seen, he learns it as he goes: where his way
## runs into what he took for open ground and is blocked (a river, a
## forest), he plans it anew to the same spot.
func _learn_way(here: Vector2) -> void:
	if not _moving or _goal == Vector2.INF or _t < _replan_at:
		return
	var now := ground.knowledge()
	if now == _known:
		return
	if ground.learned_on(here, _path, _path_i, _known):
		_replan_at = _t + REPLAN_GAP
		_go(_goal)
	else:
		_known = now


## Following: sets out for his spot beside the figure once it has gone
## (`force`: now), re-planned as it moves on.
func _follow_step(force := false) -> void:
	var t := follow_target
	if t == null:
		return
	if not is_instance_valid(t) or not t.is_visible_in_tree():
		follow_target = null
		return
	var at := Vector2(t.global_position.x, t.global_position.z)
	var here := map_position()
	var away := here - at
	var spot := at + (away.normalized() if away.length() > 0.01 else Vector2.RIGHT) * FOLLOW_DIST
	var go := force
	if _moving:
		go = go or spot.distance_to(_follow_goal) > FOLLOW_REPLAN
	else:
		go = go or here.distance_to(at) > FOLLOW_DIST + FOLLOW_LEAVE
	if go:
		_follow_goal = spot
		_go(spot, t.global_position.y)


## Items he carries.
func carried() -> int:
	var n := 0
	for r: String in cargo:
		n += int(cargo[r])
	return n


## Packs `n` units of `res` onto the horse's back (taken out of a storage).
func carry(res: String, n: int, kind := "") -> void:
	wake()
	if res == "food":
		for i in n:
			food.append(kind if kind != "" else Storage.PLAIN_FOOD)
	cargo[res] = int(cargo.get(res, 0)) + n
	_pack.texture = Storage.pack_texture(cargo, food)
	_pack.offset = Vector2(-floorf(_pack.texture.get_width() * 0.5), 0)
	_pack.position = _pack_offset()
	_pack.visible = true
	cargo_changed.emit()


## Which food comes off the horse next (unpack), or `k` after that.
func next_food(k := 0) -> String:
	return food[-1 - k] if k < food.size() else ""


## Takes one unit of `res` off the horse's back (to put it back into a
## storage); false if he carries none. The pack goes once it is empty.
func unpack(res: String) -> bool:
	if int(cargo.get(res, 0)) <= 0:
		return false
	wake()
	if res == "food":
		food.pop_back()
	cargo[res] = int(cargo[res]) - 1
	if int(cargo[res]) <= 0:
		cargo.erase(res)
	_pack.visible = not cargo.is_empty()
	if _pack.visible:
		_pack.texture = Storage.pack_texture(cargo, food)
		_pack.offset = Vector2(-floorf(_pack.texture.get_width() * 0.5), 0)
		_pack.position = _pack_offset()
	cargo_changed.emit()
	return true


## Where his pack's bottom middle is (world): on the horse's back.
func back_position() -> Vector3:
	return global_position + _pack_offset()


## The pack's place from him: PACK_PX in the sprite's pixels (mirrored when he
## faces left, riding up with the trot), set back from the figure.
func _pack_offset() -> Vector3:
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return _sprite.position
	var texel := CameraController.SPRITE_PIXEL
	var at: Vector2 = ASLEEP[_idle].pack if is_asleep() else PACK_PX
	var x := (at.x - _art_w * 0.5) * (-1.0 if _sprite.flip_h else 1.0)
	var f := int(_walk_t) % TROT.size() if _moving else -1
	var y := at.y + (TROT[f][4] as int if f >= 0 else 0)
	var b := cam.global_basis
	if aloft: # (it stays on the horse)
		x = (at.x - _art_w * 0.5) * (-1.0 if _steed.flip_h else 1.0)
		return _steed.global_position - global_position + (b.x * x + CameraController.upright(cam) * y) * texel - b.z * PACK_BEHIND
	return _sprite.position + (b.x * x + CameraController.upright(cam) * y) * texel - b.z * PACK_BEHIND


## Where whom he carries lies (carry_person; the frame's bottom middle, from
## him): on horseback on the horse's back where the pack goes - on the pack
## if he has one; on foot over his shoulder, in front of him.
func _person_offset() -> Vector3:
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return _sprite.position
	var texel := CameraController.SPRITE_PIXEL
	var b := cam.global_basis
	if _foot_frames > 0:
		return _sprite.position + CameraController.upright(cam) * roundf(_figure_px.x * 0.55) * texel + b.z * 0.05
	var lift := float(_pack.texture.get_height()) - 1.0 if _pack.visible and _pack.texture else 0.0
	return _pack_offset() + CameraController.upright(cam) * lift * texel


## The health bar over his head while hurt (bobbing with the sprite).
func _update_bar() -> void:
	var cam := get_viewport().get_camera_3d()
	_bar.visible = cam != null and health < MAX_HEALTH and not health_hidden
	if not _bar.visible:
		return
	_bar.texture = Villagers.health_bar_texture(health, MAX_HEALTH)
	_bar.position = _sprite.position + CameraController.upright(cam) * _lift() * CameraController.SPRITE_PIXEL


## How high over his feet the bar and the arrow go (pixels): lower over him
## asleep.
func _lift() -> float:
	return ASLEEP[_idle].bar if is_asleep() else _bar_lift


## The gold arrow over his head while selected (over the health bar while it
## shows), bobbing like the villagers' and spearmen's.
func _update_marker() -> void:
	var cam := get_viewport().get_camera_3d()
	_marker.visible = selected and cam != null
	if not _marker.visible:
		return
	var bob := roundf(sin(Time.get_ticks_msec() * 0.006))
	var lift := _lift() + (Villagers.BAR_H + 2.0 if _bar.visible else 2.0)
	_marker.position = _sprite.position + CameraController.upright(cam) * (lift + bob) * CameraController.SPRITE_PIXEL


## Flip the sprite so it faces the screen direction it rides in.
func _face(dir: Vector2) -> void:
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return
	var right := cam.global_basis.x
	var sx := dir.x * right.x + dir.y * right.z
	if absf(sx) > 0.05:
		_sprite.flip_h = sx < 0.0 # sprite art faces right


## The sprite sheet from the art (`art`: him standing still): frame 0 the
## art, then the trot (TROT) - the body ridden up, the legs redrawn in each
## pose; every frame with a pixel of room around it for the dark outline
## (Villagers.outlined, as the villagers have).
static func sheet(art: Image) -> Image:
	var w := art.get_width()
	var h := art.get_height()
	var fw := w + 2
	var out := Image.create_empty(fw * (1 + TROT.size() + STRIKE.size()), h + 2, false, Image.FORMAT_RGBA8)
	out.blit_rect(art, Rect2i(0, 0, w, h), Vector2i(1, 1))
	# The legs, from the belly down - hind near, hind far, front near, front
	# far: [x, colors top to bottom]. The body is the art without them.
	var body := art.duplicate() as Image
	var legs := []
	for x0: int in LEGS_X:
		for x: int in [x0, x0 - 1]:
			var cols: Array[Color] = []
			for y in range(LEG_TOP, h):
				if art.get_pixel(x, y).a > 0.5:
					cols.append(art.get_pixel(x, y))
				body.set_pixel(x, y, Color(0, 0, 0, 0))
			legs.append([x, cols])
	for i in TROT.size():
		var o := Vector2i(fw * (i + 1) + 1, 1)
		var lift: int = TROT[i][4]
		out.blit_rect(body, Rect2i(0, 0, w, h), o - Vector2i(0, lift))
		for k: int in [1, 3, 0, 2]: # far legs first, the near ones over them
			_draw_leg(out, o, legs[k][0], legs[k][1], TROT[i][k], lift)
	# The strike: him standing, his arm moved.
	for i in STRIKE.size():
		var pose := art.duplicate() as Image
		if STRIKE[i][0]:
			for a: Vector2i in STRIKE_ARM:
				pose.set_pixelv(a, Color(0, 0, 0, 0))
		for d: Array in STRIKE[i][1]:
			pose.set_pixel(d[0], d[1], STRIKE_COLORS[d[2]])
		out.blit_rect(pose, Rect2i(0, 0, w, h), Vector2i(fw * (1 + TROT.size() + i) + 1, 1))
	return Villagers.outlined(out, fw, h + 2)


## The idle sheet from its art: every cell (IDLE_CELL) with a pixel of room
## around it for the outline, as sheet().
static func idle_sheet(art: Image) -> Image:
	var c := IDLE_CELL
	var n := art.get_size() / c
	var out := Image.create_empty(n.x * (c.x + 2), n.y * (c.y + 2), false, Image.FORMAT_RGBA8)
	for y in n.y:
		for x in n.x:
			out.blit_rect(art, Rect2i(Vector2i(x, y) * c, c), Vector2i(x, y) * (c + Vector2i(2, 2)) + Vector2i.ONE)
	return Villagers.outlined(out, c.x + 2, c.y + 2)


## Him on foot, crown and all, climbing (CLIMBER: four steps, 10 px apart),
## a torch in his hand; a pixel of room round each for the outline.
static func climber_sheet(art: Image) -> Image:
	var c := CLIMBER_CELL
	var out := Image.create_empty(CLIMBER_FRAMES * (c.x + 2), c.y + 2, false, Image.FORMAT_RGBA8)
	for i in CLIMBER_FRAMES:
		var o := Vector2i(i * (c.x + 2) + 1, 1)
		out.blit_rect(art, Rect2i(2 + i * 10, 0, 10, 11), o + Vector2i(0, c.y - 11))
		for y in 3: # (the torch's stick)
			out.set_pixelv(o + Vector2i(CLIMBER_TORCH.x, c.y - 1 - CLIMBER_TORCH.y + 1 + y), Color("772e00"))
	return Villagers.outlined(out, c.x + 2, c.y + 2)


## His horse without him, from the idles (STEED's cells): of what is above the
## saddle only the horse's own whites stay, his leg over it is saddle.
static func steed_sheet(art: Image) -> Image:
	var c := IDLE_CELL
	var out := Image.create_empty(STEED.size() * (c.x + 2), c.y + 2, false, Image.FORMAT_RGBA8)
	for i in STEED.size():
		var cell := art.get_region(Rect2i(STEED[i] * c, c))
		for y in c.y:
			for x in c.x:
				var p := cell.get_pixel(x, y)
				var white := minf(p.r, minf(p.g, p.b)) > 0.6 # (his skin has less blue)
				var his := p.r > p.g * 1.5 and p.b > p.g * 1.5 # (purple)
				if p.a < 0.5:
					continue
				if y < STEED_SADDLE and not white:
					cell.set_pixel(x, y, Color("c3a9a9") if absf(p.r - p.b) < 0.1 and p.r > 0.5 and not his else Color(0, 0, 0, 0))
				elif his:
					cell.set_pixel(x, y, Color("a75502"))
		out.blit_rect(cell, Rect2i(Vector2i.ZERO, c), Vector2i(i * (c.x + 2) + 1, 1))
	return Villagers.outlined(out, c.x + 2, c.y + 2)


## One leg into the frame at `o`: hanging from the belly (ridden up `lift`
## pixels, the leg that much longer) down to the ground - reaching forward
## or pushing back with its lower half, or lifted a pixel off the ground.
static func _draw_leg(img: Image, o: Vector2i, x: int, cols: Array[Color], pose: Leg, lift: int) -> void:
	if cols.is_empty():
		return
	var px: Array[Color] = []
	for j in lift:
		px.append(cols[0])
	px.append_array(cols)
	if pose == Leg.LIFT:
		px.remove_at(0)
	var n := px.size()
	for j in n:
		var dx := 0
		if j >= (n + 1) / 2:
			dx = 1 if pose == Leg.FWD else -1 if pose == Leg.BACK else 0
		img.set_pixelv(o + Vector2i(x + dx, LEG_TOP - lift + j), px[j])


func _flame() -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.amount = 14
	p.lifetime = 0.35
	p.local_coords = true
	var q := QuadMesh.new()
	q.size = Vector2.ONE * CameraController.SPRITE_PIXEL * 2.0
	q.material = CentralFire._particle_mat(false)
	p.mesh = q
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	p.emission_sphere_radius = 0.06
	p.direction = Vector3.UP
	p.spread = 15.0
	p.gravity = Vector3(0, 1.5, 0)
	p.initial_velocity_min = 0.3
	p.initial_velocity_max = 0.7
	p.color_ramp = CentralFire._ramp([[0.0, Color(1.0, 0.88, 0.45, 1.0)], [0.4, Color(1.0, 0.55, 0.12, 1.0)],
		[1.0, Color(0.6, 0.12, 0.03, 0.0)]])
	return p
