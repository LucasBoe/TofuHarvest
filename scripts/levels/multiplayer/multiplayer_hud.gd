class_name MultiplayerHud
extends Control
## What a game with others (MultiplayerLevel) shows over the settlement's HUD:
## who is playing, each with their colour, at the top left under the bar;
## lines on what the others do, coming and going in the middle; the players'
## names over their lords and halls; and, until everyone has the map, whom the
## game waits for. All on real time: it goes on while the game is paused.

const LINE_TIME := 5.0
const LINES := 4
## The list of players from here down (under the soldiers' icons), or lower if
## more shows there: many men's health, the lord's pack, the camera's hint.
const UNDER_CARDS := 74.0
const P := preload("res://scripts/ui/ui_palette.gd")

var level: MultiplayerLevel
var _list: VBoxContainer
var _lines: VBoxContainer
var _wait: Control
var _wait_label: Label
var _tags: Array[Label] = []


func _init() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_IGNORE
	process_mode = PROCESS_MODE_ALWAYS
	var panel := PanelContainer.new()
	panel.name = "Players"
	panel.mouse_filter = MOUSE_FILTER_IGNORE
	panel.set_anchors_preset(PRESET_TOP_RIGHT)
	panel.grow_horizontal = GROW_DIRECTION_BEGIN
	panel.offset_top = UNDER_CARDS
	panel.offset_right = -6
	add_child(panel)
	_list = VBoxContainer.new()
	_list.add_theme_constant_override("separation", 1)
	panel.add_child(_list)
	_lines = VBoxContainer.new()
	_lines.set_anchors_preset(PRESET_CENTER_TOP)
	_lines.grow_horizontal = GROW_DIRECTION_BOTH
	_lines.offset_top = 40
	_lines.mouse_filter = MOUSE_FILTER_IGNORE
	_lines.add_theme_constant_override("separation", 2)
	add_child(_lines)


func setup(p_level: MultiplayerLevel) -> void:
	level = p_level
	process_priority = level.pixel_view.process_priority + 5 # (with the image, not a frame behind)
	Net.players_changed.connect(_show_players)
	Net.closed.connect(func(_why: String) -> void: _show_players())
	_show_players()


func _show_players() -> void:
	for c in _list.get_children():
		c.queue_free()
	var slots := Net.players.keys()
	slots.sort()
	for s: int in slots:
		_list.add_child(player_row(s))
	(_list.get_parent() as Control).visible = slots.size() > 0


## A player's colour and name (the lobby's list too).
static func player_row(slot: int) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 4)
	row.mouse_filter = MOUSE_FILTER_IGNORE
	var chip := Panel.new()
	chip.custom_minimum_size = Vector2(7, 7)
	chip.size_flags_vertical = SIZE_SHRINK_CENTER
	chip.mouse_filter = MOUSE_FILTER_IGNORE
	var box := StyleBoxFlat.new()
	box.bg_color = Net.colours_of(slot)[0]
	box.border_color = P.INK
	box.set_border_width_all(1)
	chip.add_theme_stylebox_override("panel", box)
	row.add_child(chip)
	var l := Label.new()
	l.text = Net.name_of(slot) + (" (you)" if slot == Net.my_slot else "")
	row.add_child(l)
	return row


## A line for a few seconds.
func say(text: String) -> void:
	var p := PanelContainer.new()
	p.mouse_filter = MOUSE_FILTER_IGNORE
	p.size_flags_horizontal = SIZE_SHRINK_CENTER
	var l := Label.new()
	l.text = text
	p.add_child(l)
	_lines.add_child(p)
	while _lines.get_child_count() > LINES:
		var old := _lines.get_child(0)
		_lines.remove_child(old)
		old.queue_free()
	var t := p.create_tween().set_ignore_time_scale(true)
	t.tween_interval(LINE_TIME)
	t.tween_property(p, "modulate:a", 0.0, 0.6)
	t.tween_callback(p.queue_free)


func wait(on: bool) -> void:
	if not on:
		if _wait:
			_wait.queue_free()
			_wait = null
		return
	_wait = CenterContainer.new()
	_wait.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	_wait.mouse_filter = MOUSE_FILTER_STOP
	add_child(_wait)
	var p := PanelContainer.new()
	_wait.add_child(p)
	var box := VBoxContainer.new()
	p.add_child(box)
	_wait_label = Label.new()
	_wait_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(_wait_label)
	# (Esc does nothing yet: everything stands still. One who waits for a
	# player who is gone must get out all the same.)
	var leave := Button.new()
	leave.text = "Leave"
	leave.focus_mode = FOCUS_NONE
	leave.pressed.connect(Campaign.open_book)
	box.add_child(leave)


func _process(_delta: float) -> void:
	if _wait:
		var who := Net.waiting_for()
		_wait_label.text = "Waiting for %s ..." % ("the other players" if who.is_empty() else ", ".join(who))
	if level == null:
		return
	var cards := level.ui.get_node_or_null("PlayerPortrait") as Control
	(_list.get_parent() as Control).position.y = maxf(UNDER_CARDS, cards.get_rect().end.y + 4.0) if cards and cards.visible else UNDER_CARDS
	var tags := level.neighbours.name_tags()
	var cam := level.rig.camera
	for i in maxi(tags.size(), _tags.size()):
		if i >= _tags.size():
			var l := Label.new()
			l.mouse_filter = MOUSE_FILTER_IGNORE
			l.show_behind_parent = true
			add_child(l)
			_tags.append(l)
		var tag := _tags[i]
		tag.visible = i < tags.size() and not cam.is_position_behind(tags[i][1])
		if not tag.visible:
			continue
		tag.text = Net.name_of(tags[i][0])
		tag.add_theme_color_override("font_color", (Net.colours_of(tags[i][0])[0] as Color).lightened(0.35))
		tag.reset_size()
		tag.position = (cam.unproject_position(tags[i][1]) - Vector2(tag.size.x * 0.5, tag.size.y)).round()
