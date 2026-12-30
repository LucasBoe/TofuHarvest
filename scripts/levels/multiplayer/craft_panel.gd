class_name CraftPanel
extends PanelContainer
## A craft village's or mercenary camp's split panel (CraftVillages): its crafts side by side, what
## each is good for at home; a click sends the one named above them to learn that
## one. Below: which lords have had someone taught here, and in what.

const CARD := Vector2(92, 104)
const RULE := "One for each lord. We take no side."
const RULE_ALONE := "We teach one of yours, no more."

var villages: CraftVillages
var _place: CraftVillages.Place
var _index := -1
var _who: Object
var _head: Label
var _note: Label
var _cards: HBoxContainer
var _lords: HBoxContainer
var _home: Button
var _timer := 0.0
var _dirty := false


func _ready() -> void:
	mouse_filter = MOUSE_FILTER_STOP
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 5)
	add_child(box)
	var top := HBoxContainer.new()
	box.add_child(top)
	_head = Label.new()
	_head.theme_type_variation = "TitleLabel"
	_head.size_flags_horizontal = SIZE_EXPAND_FILL
	top.add_child(_head)
	var close := Button.new()
	close.text = "x"
	close.focus_mode = FOCUS_NONE
	close.pressed.connect(shut)
	top.add_child(close)
	_note = Label.new()
	_note.theme_type_variation = "DimLabel"
	box.add_child(_note)
	_cards = HBoxContainer.new()
	_cards.add_theme_constant_override("separation", 5)
	box.add_child(_cards)
	var foot := HBoxContainer.new()
	foot.add_theme_constant_override("separation", 10)
	box.add_child(foot)
	_lords = HBoxContainer.new()
	_lords.add_theme_constant_override("separation", 12)
	_lords.size_flags_horizontal = SIZE_EXPAND_FILL
	foot.add_child(_lords)
	_home = Button.new()
	_home.text = "Call back"
	_home.focus_mode = FOCUS_NONE
	_home.pressed.connect(func() -> void: villages.call_home(_place))
	foot.add_child(_home)
	visible = false


func open(p: CraftVillages.Place, index: int) -> void:
	_place = p
	_who = villages.map.villagers().worker(index)
	visible = true
	_fill()


func shut() -> void:
	visible = false
	_place = null
	_who = null


## Something is different at one of the villages.
func changed() -> void:
	_dirty = true


func _process(delta: float) -> void:
	if not visible:
		return
	_timer -= delta
	if _dirty or _timer <= 0.0:
		_dirty = false
		_timer = 0.5
		_fill()


func _unhandled_key_input(event: InputEvent) -> void:
	if visible and event.is_pressed() and (event as InputEventKey).physical_keycode == KEY_ESCAPE:
		shut()
		get_viewport().set_input_as_handled()


func _fill() -> void:
	var folk := villages.map.villagers()
	var ours := villages.ours(_place)
	_index = folk.index_of_worker(_who) if _who != null and folk.has_worker(_who) else -1
	if ours == null:
		_index = villages.learner(_place, _index)
	_who = folk.worker(_index)
	var why := villages.reason(_place, _index)
	_head.text = villages.title
	if ours != null:
		var craft := villages.called(ours.craft).to_lower()
		match ours.stage:
			CraftVillages.COMING:
				_note.text = "%s is on the way, to learn from the %s." % [ours.name, craft]
			CraftVillages.LEARNING:
				_note.text = "%s learns from the %s, %s." % [ours.name, craft, villages.days_left(ours)]
			_:
				_note.text = "%s learned here to be a %s. %s" % [ours.name, craft, villages.rule()]
	elif why != "":
		_note.text = why + "."
	else:
		_note.text = villages.question(folk.worker(_index).name)
	_home.visible = ours != null and ours.stage != CraftVillages.TAUGHT
	# (Built once for each thing shown, so that a click is never lost.)
	var key := [_place.index, _index, why, ours.craft if ours else "",
		villages.crafts.map(func(c: String) -> bool: return villages.has_one(c)), _place.lords.hash()]
	if get_meta("key", []) == key:
		_put()
		return
	set_meta("key", key)
	for c in _cards.get_children() + _lords.get_children():
		c.get_parent().remove_child(c)
		c.queue_free()
	for craft in villages.crafts:
		_cards.add_child(_card(craft, why, ours))
	for slot in villages.slots if villages.player_row.is_valid() else PackedInt32Array():
		var row: Control = villages.player_row.call(slot)
		var l: Array = _place.lords.get(slot, [0, "", ""])
		var said := Label.new()
		said.theme_type_variation = "DimLabel"
		said.text = "nobody yet" if l[0] == CraftVillages.FREE else villages.called(l[1]).to_lower() + ("" if l[0] == CraftVillages.TAUGHT else ", learning")
		row.add_child(said)
		_lords.add_child(row)
	_put()


func _put() -> void:
	reset_size()
	var view := get_viewport_rect().size
	position = Vector2((view.x - size.x) * 0.5, view.y - size.y - 6.0).round()


func _card(craft: String, why: String, ours: CraftVillages.Pupil) -> Button:
	var art := villages.picture(craft)
	var art_h := art.region.size.y # (a soldier's picture is taller, for his weapon)
	var b := Button.new()
	b.custom_minimum_size = CARD + Vector2(0, maxf(art_h * 2.0 - 34.0, 0.0))
	b.focus_mode = FOCUS_NONE
	b.disabled = why != ""
	b.pressed.connect(func() -> void:
		if villages.send(_place, _index, craft):
			villages.level.world_input.sound.emit("plop_high")
			_fill())
	var box := VBoxContainer.new()
	box.set_anchors_and_offsets_preset(PRESET_FULL_RECT, PRESET_MODE_MINSIZE, 4)
	box.mouse_filter = MOUSE_FILTER_IGNORE
	box.add_theme_constant_override("separation", 2)
	b.add_child(box)
	var pic := TextureRect.new()
	pic.texture = art
	pic.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	pic.custom_minimum_size = Vector2(0, art.region.size.y * 2.0)
	pic.mouse_filter = MOUSE_FILTER_IGNORE
	box.add_child(pic)
	for line: Array in [[villages.called(craft), ""], ["You have one" if villages.has_one(craft) else villages.opens[craft], "DimLabel"]]:
		var l := Label.new()
		l.text = line[0]
		l.theme_type_variation = line[1]
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.mouse_filter = MOUSE_FILTER_IGNORE
		box.add_child(l)
	if ours != null and ours.craft != craft:
		b.modulate = Color(1, 1, 1, 0.55)
	return b
