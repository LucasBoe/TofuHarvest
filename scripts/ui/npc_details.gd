class_name NpcDetails
extends PanelContainer
## The selected villager or spearman (bottom left): name, job, and a line of
## what they are up to right now in a warm narrative tint (`source.describe`:
## WorldVillagers, WorldSpearmen). Refreshes a few times a second while shown.

const REFRESH := 0.25
## The narrative line's tint: warm parchment, apart from the UI's plain text.
const STORY_TINT := Color("e8cf9a")

## Anything with describe(index) -> {name, job, text}.
var source: Object
var _index := -1
var _title: Label
var _subtitle: Label
var _story: Label
var _timer := 0.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	custom_minimum_size = Vector2(240, 0)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 4)
	add_child(box)
	_title = Label.new()
	_title.theme_type_variation = "TitleLabel"
	box.add_child(_title)
	_subtitle = Label.new()
	_subtitle.theme_type_variation = "DimLabel"
	box.add_child(_subtitle)
	box.add_child(HSeparator.new())
	_story = Label.new()
	_story.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_story.custom_minimum_size = Vector2(240, 0)
	_story.add_theme_color_override("font_color", STORY_TINT)
	box.add_child(_story)
	visible = false


func show_worker(index: int) -> void:
	_index = index
	visible = index >= 0
	_refresh()


func _process(delta: float) -> void:
	if not visible:
		return
	_timer -= delta
	if _timer <= 0.0:
		_refresh()


func _refresh() -> void:
	_timer = REFRESH
	if _index < 0 or source == null:
		return
	var d: Dictionary = source.describe(_index)
	if d.is_empty():
		show_worker(-1)
		return
	_title.text = d.name
	_subtitle.text = d.job
	_story.text = d.text
