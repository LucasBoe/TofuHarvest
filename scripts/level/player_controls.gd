class_name PlayerControls
extends Node
## The player's controls, the same on every map:
##
##   Left click the player / Space   select him (Space also locks the
##                                   camera on him: it follows him)
##   Right click (no drag)           he rides there, if selected (the
##                                   gold arrow drops on the spot: WalkMarker)
##   Esc                             deselect, else the pause menu
##   The camera's own keys and drags (CameraController) as everywhere.
##
## The player gets a light outline under the cursor and a gold one while
## selected (PixelView), as do the level's other figures (`units`: NPCs).
## A selected unit following another shows a dashed gold line to it
## (FollowLines; _follow_pairs).
## Clicks on those don't move anyone; they are passed on as signals, so a
## scenario decides what they do (talk, follow, ...) - as are left clicks on
## the ground (skipping a stone on a pond, ...).
##
## A map with more to command (the world: MapControls) overrides the hooks:
## _key, select_player, _escape, _mouse_moved, _left_pressed, _left_click,
## _left_drag, _left_drag_end, _right_pressed, _right_click, _update_outlines.
## Presses, drags past CLICK_SLOP and whether the cursor is over the HUD are
## worked out here for all of them.

## The selected player was sent toward a level figure (right click on it):
## the level does with it what it does (talk, follow, attack...). The left
## button only ever selects; every action is the right button's.
signal unit_commanded(unit: Node)
## A UI sound should play ("plop_high", ...).
signal sound(name: String)

## A press released within this many window pixels is a click; dragged
## farther it is a drag (a box, or turning the view).
const CLICK_SLOP := 6.0
## A click that hits nothing else takes the player this far (window pixels)
## outside his frame - or half his height, when zoomed in closer.
const PLAYER_NEAR_PX := 36.0

var player: PlayerRider
var rig: CameraController
var view: PixelView
var ground: LevelGround
var pause_menu: PauseMenu
## Other figures that can be hovered and clicked: nodes with a
## sprite() -> Sprite3D method (LevelFigure).
var units: Array[Node] = []
## A level's own use of a right click on the ground at a point (Vector3) -
## a pond's water: a stone skipped there. Returns true if it took the click
## (he doesn't just walk there).
var ground_command: Callable
## The level's talk (LevelTalk.add_to sets it): while one runs, the cursor
## stays up for its bubbles though the controls rest.
var talk: LevelTalk
## A level's own reading of what a right click would do at a screen point:
## a PixelCursor kind (talk, follow, attack...; unknown: the plain arrow).
## Asked each frame unless the shared rules already show the arrow
## (_cursor_kind). Subclasses override _cursor_at instead.
var cursor_hook: Callable
## The arrow dropping where he was sent to walk (show_walk).
var walk_marker: WalkMarker
## The lines from selected followers to whom they follow.
var follow_lines: FollowLines
## Off during cutscenes and dialogue: no clicks, no keys, no outlines.
var enabled := true:
	set(value):
		enabled = value
		if not enabled:
			_hover = null
			_lmb_down = Vector2(-1, -1)
			_rmb_down = Vector2(-1, -1)
			_dragging = false

## Left / right press position: a release close to it is a click.
var _lmb_down := Vector2(-1, -1)
var _rmb_down := Vector2(-1, -1)
## The left button was dragged past CLICK_SLOP (_left_drag): no click.
var _dragging := false
## The cursor is over the HUD: nothing in the level is hovered.
var _mouse_over_ui := false
## Where the cursor last moved to (window pixels).
var _mouse_pos := Vector2(-1000, -1000)
## The player or one of `units` under the cursor (null: none).
var _hover: Node = null


func _ready() -> void:
	# Before the level's and the world's own _process: they read what is
	# hovered (as chapter_1.gd did, first thing each frame).
	process_priority = -1


## Who follows whom, for the lines: [[from, to], ...] (world, at the feet).
## Here the selected player toward the figure he follows; a map with more
## units adds theirs.
func _follow_pairs() -> Array:
	var out := []
	if player and player.selected and player.sprite() and is_instance_valid(player.follow_target):
		out.append([player.sprite().global_position, player.follow_target.global_position])
	return out


## The player was sent to walk to ground point `at` (world space): the arrow
## drops there.
func show_walk(at: Vector3) -> void:
	if walk_marker and walk_marker.is_inside_tree():
		walk_marker.drop(at)


## A boat was sent to point `at` (world space): the pennant drops there.
func show_sail(at: Vector3) -> void:
	if walk_marker and walk_marker.is_inside_tree():
		walk_marker.drop(at, true)


func setup(p_player: PlayerRider, p_rig: CameraController, p_view: PixelView, p_ground: LevelGround) -> void:
	player = p_player
	rig = p_rig
	view = p_view
	ground = p_ground
	if walk_marker == null:
		# Beside the player: in the 3D world the pixel view draws.
		walk_marker = WalkMarker.new()
		walk_marker.name = "WalkMarker"
		player.get_parent().add_child.call_deferred(walk_marker)
	if follow_lines == null and view:
		follow_lines = FollowLines.new()
		follow_lines.name = "FollowLines"
		follow_lines.view = view
		follow_lines.pairs = _follow_pairs
		view.add_overlay.call_deferred(follow_lines)


func _input(event: InputEvent) -> void:
	# Cleared again in _unhandled_input - unless the HUD took the motion.
	if event is InputEventMouseMotion:
		_mouse_over_ui = true
		_mouse_pos = (event as InputEventMouseMotion).position


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		_mouse_over_ui = false
		var mpos := (event as InputEventMouseMotion).position
		# Left-dragged past the slop: a drag (a selection box), no click.
		if _lmb_down.x >= 0.0 and not _dragging and mpos.distance_to(_lmb_down) > CLICK_SLOP:
			_dragging = true
		if _dragging:
			_left_drag(_lmb_down, mpos)
		# Right-dragged past the slop: turning the view, not an order.
		if _rmb_down.x >= 0.0 and mpos.distance_to(_rmb_down) > CLICK_SLOP:
			_rmb_down = Vector2(-1, -1)
		if enabled:
			_mouse_moved(mpos)
		return
	if not enabled:
		# (They rest in a talk, a title card, a cutscene - but Esc pauses
		# there too.)
		if _is_escape(event) and pause_menu and not pause_menu.is_open():
			pause_menu.open()
			get_viewport().set_input_as_handled()
		return
	if event is InputEventKey:
		var k := event as InputEventKey
		if k.pressed and not k.echo:
			_key(k)
	elif event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		match mb.button_index:
			MOUSE_BUTTON_LEFT:
				if mb.pressed:
					if not _left_pressed(mb):
						_lmb_down = mb.position # (acts on release: a click, or a drag)
				else:
					if _dragging:
						_left_drag_end(_lmb_down, mb.position, mb.shift_pressed)
					elif _lmb_down.x >= 0.0:
						_left_click(mb.position, mb.shift_pressed)
					_lmb_down = Vector2(-1, -1)
					_dragging = false
			MOUSE_BUTTON_RIGHT:
				if mb.pressed:
					if not _right_pressed(mb):
						_rmb_down = mb.position
				else:
					if _rmb_down.x >= 0.0 and mb.position.distance_to(_rmb_down) <= CLICK_SLOP:
						_right_click(mb.position, mb.shift_pressed)
					_rmb_down = Vector2(-1, -1)


static func _is_escape(event: InputEvent) -> bool:
	var k := event as InputEventKey
	return k != null and k.pressed and not k.echo and k.physical_keycode == KEY_ESCAPE


## A key went down (not an echo).
func _key(k: InputEventKey) -> void:
	match k.physical_keycode:
		KEY_SPACE:
			select_player()
			rig.follow(player)
		KEY_ESCAPE:
			_escape()
			# Taken: the pause menu (made before these controls, so it sees
			# keys after them) would close again at once if _escape opened it.
			get_viewport().set_input_as_handled()


## Selects the player (left click on him, Space): right clicks then ride him
## about.
func select_player() -> void:
	player.selected = true


## Esc: lets go of the player, else opens the pause menu.
func _escape() -> void:
	if player.selected:
		player.selected = false
	elif pause_menu:
		pause_menu.open()


## The cursor moved over the level (not the HUD) to `pos`.
func _mouse_moved(_pos: Vector2) -> void:
	pass


## Left press: true if it was used up right away (no click or drag follows).
func _left_pressed(_mb: InputEventMouseButton) -> bool:
	return false


## Right press: true if it was used up right away (no click follows).
func _right_pressed(_mb: InputEventMouseButton) -> bool:
	return false


## The left button is held and dragged (past CLICK_SLOP) from `from` to `to`.
func _left_drag(_from: Vector2, _to: Vector2) -> void:
	pass


## The left drag ended (released at `to`).
func _left_drag_end(_from: Vector2, _to: Vector2, _shift: bool) -> void:
	pass


## Left click: selection only - the player is selected (a miss beside him
## too). A click on nothing (no one under it) lets go of him, as in
## Chapter I.
func _left_click(pos: Vector2, _shift: bool) -> void:
	var u := _unit_at(pos)
	if u == null and UnitPicking.is_near(pos, player.sprite(), rig.camera, PLAYER_NEAR_PX):
		u = player
	if u == player:
		select_player()
		sound.emit("plop_high")
	elif u == null and player.selected:
		player.selected = false


## Right click: the selected player rides there (to a figure: beside it,
## and unit_commanded tells the level; on the ground, the level's
## ground_command may take it instead).
func _right_click(pos: Vector2, _shift: bool) -> void:
	if not player.selected:
		return
	var u := _unit_at(pos)
	if u != null and u != player:
		var at := Vector2(u.global_position.x, u.global_position.z)
		var from := player.map_position()
		player.walk_to(at + (from - at).normalized() * 1.4)
		sound.emit("plop_high")
		unit_commanded.emit(u)
		return
	var hit: Variant = ground_at(pos)
	if hit == null:
		return
	if ground_command.is_valid() and ground_command.call(hit):
		return
	var p: Vector3 = hit
	player.walk_to(Vector2(p.x, p.z))
	show_walk(p)
	sound.emit("plop_high")


## The ground point under screen point `pos` (Vector3), or null.
func ground_at(pos: Vector2) -> Variant:
	var cam := rig.camera
	return ground.raycast(cam.project_ray_origin(pos), cam.project_ray_normal(pos))


## The player or a level figure under screen point p, or null.
func _unit_at(p: Vector2) -> Node:
	var nodes: Array[Node] = [player]
	var sprites: Array = [player.sprite()]
	for u in units:
		if is_instance_valid(u):
			nodes.append(u)
			sprites.append(u.sprite())
	var i := UnitPicking.nearest(p, sprites, rig.camera)
	return nodes[i] if i >= 0 else null


func _process(_delta: float) -> void:
	if view == null or player == null:
		return
	_update_outlines()
	PixelCursor.show(_cursor_kind())


## The cursor shows what a right click would do under it (the left button
## only selects). For every level: the plain arrow with the console open,
## over the HUD (buttons show the hand themselves) or while a box is
## dragged; none in a cutscene - the controls resting with no talk running
## (only a talk and a scenario's cutscenes rest them); the plain arrow in a
## talk (its bubbles are clicked); else what the level says (_cursor_at).
## (The pause menu stops this; it shows the arrow itself.)
func _cursor_kind() -> StringName:
	if DevConsole.is_open():
		return &"pointer"
	if not enabled:
		return &"pointer" if talk != null and talk.active else &"none"
	if _mouse_over_ui or _dragging:
		return &"pointer"
	return _cursor_at(_mouse_pos)


## What a right click at `pos` would do, as a PixelCursor kind: the level's
## cursor_hook (MapControls overrides this). After _update_outlines, so
## hovered() is this frame's.
func _cursor_at(pos: Vector2) -> StringName:
	return cursor_hook.call(pos) if cursor_hook.is_valid() else &"pointer"


## The player or level figure under the cursor (null: none, over the HUD,
## or while the controls rest).
func hovered() -> Node:
	return _hover


## Outlines: gold around the selected player, warm white around whoever is
## under the cursor (units walk under a still cursor too).
func _update_outlines() -> void:
	if player.sprite() == null:
		return
	_hover = null
	if enabled and not _mouse_over_ui:
		_hover = _unit_at(_mouse_pos)
		if _hover == null and UnitPicking.is_near(_mouse_pos, player.sprite(), rig.camera, PLAYER_NEAR_PX):
			_hover = player # (what a click there takes)
	var targets := []
	if player.selected:
		targets.append([player.sprite(), true])
	if _hover != null and not (_hover == player and player.selected):
		targets.append([_hover.sprite(), false])
	view.set_sprite_outlines(targets)
