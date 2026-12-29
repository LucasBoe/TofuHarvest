class_name NpcDetails
extends PanelContainer
## The selected villager or spearman (bottom left): name, job, and a line of
## what they are up to right now in a warm narrative tint (`source.describe`:
## Villagers, Spearmen). Refreshes a few times a second while shown.
## A specialist's job line is longer ("Mason · Apprentice, 1 of 3 days, no
## master"): too wide for the panel, it breaks between its parts instead of
## widening it.

const REFRESH := 0.25
## The narrative line's tint: warm parchment, apart from the UI's plain text.
const STORY_TINT := Color("e8cf9a")
## The panel's fixed width (BuildingDetails.WIDTH: the same for every
## selection panel); its text wraps inside the panel's margins.
const WIDTH := BuildingDetails.WIDTH

## Anything with describe(index) -> {name, job, text} (and a soldier's
## badge: nights fought, Spearmen.badge_texture, beside his name).
## The badge's scale on the card (its pixels are tiny).
const BADGE_SCALE := 2
var source: Object
var _index := -1
var _title: Label
var _badge: TextureRect
var _subtitle: Label
var _line: HSeparator # (above the story)
var _story: Label
var _timer := 0.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	custom_minimum_size = Vector2(WIDTH, 0)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 2)
	add_child(box)
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 6)
	box.add_child(head)
	_title = Label.new()
	_title.theme_type_variation = "TitleLabel"
	_title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(_title)
	_badge = TextureRect.new()
	_badge.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_badge.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_badge.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_badge.custom_minimum_size = Vector2(Spearmen.BADGE_W, Spearmen.BADGE_H) * BADGE_SCALE
	_badge.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_badge.mouse_filter = Control.MOUSE_FILTER_STOP
	head.add_child(_badge)
	_subtitle = Label.new()
	_subtitle.theme_type_variation = "DimLabel"
	_subtitle.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(_subtitle)
	_line = HSeparator.new()
	box.add_child(_line)
	_story = Label.new()
	_story.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_story.add_theme_color_override("font_color", STORY_TINT)
	box.add_child(_story)
	visible = false


## A row more at the panel's foot (BuildBar.attach's Build button).
func add_row(row: Control) -> void:
	get_child(0).add_child(row)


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
	_badge.visible = d.has("badge")
	if _badge.visible:
		_badge.texture = Spearmen.badge_texture(int(d.badge))
		_badge.tooltip_text = Spearmen.badge_words(int(d.badge))
	_subtitle.text = _job_line(d.job)
	_story.text = d.text
	_story.visible = d.text != "" # (nothing to say of a neighbour's people at rest)
	_line.visible = _story.visible


## The job line as shown: on one line where it fits the panel's text
## width, else broken between its parts (after " · " and ", "), as many to a
## line as fit: "Mason · Apprentice," / "1 of 3 days, no master".
func _job_line(job: String) -> String:
	var font := _subtitle.get_theme_font("font")
	var fs := _subtitle.get_theme_font_size("font_size")
	var text_width := WIDTH - get_theme_stylebox("panel").get_minimum_size().x
	if font.get_string_size(job, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x <= text_width:
		return job
	var parts := job.replace(" · ", " ·\n").replace(", ", ",\n").split("\n")
	var lines := PackedStringArray()
	var line := parts[0]
	for i in range(1, parts.size()):
		var longer := line + " " + parts[i]
		if font.get_string_size(longer, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x <= text_width:
			line = longer
		else:
			lines.append(line.trim_suffix(" ·"))
			line = parts[i]
	lines.append(line)
	return "\n".join(lines)
