class_name GoodTip
## The small tooltip on every icon of a good (the playtest of 2026-12-27: "so
## you know the name and maybe where to get it from"): its name, and dimmer
## under it the buildings it comes from. The text is plain (text), so
## it works as any control's tooltip_text; the classes here lay it out (make).
## A line starting with {name} has that icon before it (line; the user,
## 2026-12-28: "make sure to show item icons in tooltips").

const ICON := "res://sprites/icons/icon_%s.png"
const ICON_FILE := {"reed": "grain"}

## Names that Economy.good_name wouldn't put well.
const NAMES := {"ore": "Bog ore", "battle_axes": "Battle-axes", "rams": "Battering ram", "trebuchets": "Trebuchet"}


## An icon alone.
class Icon extends TextureRect:
	func _make_custom_tooltip(for_text: String) -> Object:
		return GoodTip.make(for_text)


## An icon with its amount: the tooltip shows over both (a 12 px icon alone
## is hard to hit).
class Pair extends HBoxContainer:
	func _make_custom_tooltip(for_text: String) -> Object:
		return GoodTip.make(for_text)


## A button or a slot showing a good.
class Btn extends Button:
	func _make_custom_tooltip(for_text: String) -> Object:
		return GoodTip.make(for_text)


## Words with a tip of their own.
class Words extends Label:
	func _make_custom_tooltip(for_text: String) -> Object:
		return GoodTip.make(for_text)


class Slot extends PanelContainer:
	func _make_custom_tooltip(for_text: String) -> Object:
		return GoodTip.make(for_text)


## Good `res` as a tooltip names it: "Bog ore".
static func title(res: String) -> String:
	return NAMES.get(res, Economy.good_name(res).replace("_", " ").capitalize())


## The buildings good `res` comes from: "Farm, Gatherers Hut, Fishers Hut" -
## just their names (the user, 2026-12-27); "" if nothing makes it.
static func source(res: String) -> String:
	if res == "battle_axes": # (only the upgraded forge)
		return Buildings.UPGRADES.forge.name
	return ", ".join(Villagers.resource_producers(res))


## The whole tooltip of good `res`; `more`: a line of the control's own
## (what a click does).
static func text(res: String, more := "") -> String:
	var lines := PackedStringArray(["{%s}%s" % [res, title(res)]])
	for l: String in [source(res), more]:
		if l != "":
			lines.append(l)
	return "\n".join(lines)


## An icon-and-amount pair of good `res`, still empty.
static func pair(res: String, gap := 1) -> Pair:
	var p := Pair.new()
	p.add_theme_constant_override("separation", gap)
	p.mouse_filter = Control.MOUSE_FILTER_PASS
	p.tooltip_text = text(res)
	return p


## The first line bright, the others dim.
static func make(for_text: String) -> Control:
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 0)
	for line in for_text.split("\n"):
		var row := row_of(line)
		if box.get_child_count() > 0:
			(row.get_child(-1) as Label).add_theme_color_override("font_color", UIPalette.TEXT_DIM)
		box.add_child(row)
	return box


## A tooltip's line: its icon ({name} at the front, if any), then its words
## (the last child). `width` > 0: wrapped at it, the icon's room included.
static func row_of(line: String, width := 0.0) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 3)
	var words := line
	var at := line.find("}")
	if line.begins_with("{") and at > 0:
		var id := line.substr(1, at - 1)
		words = line.substr(at + 1)
		var tex := UIPalette.icon(ICON % ICON_FILE.get(id, id))
		if tex:
			var t := TextureRect.new()
			t.texture = tex
			t.stretch_mode = TextureRect.STRETCH_KEEP
			t.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
			t.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			row.add_child(t)
			width -= tex.get_width() + 3.0
	var l := Label.new()
	l.theme_type_variation = "TooltipLabel"
	l.text = words
	if width > 0.0:
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.custom_minimum_size.x = width
	row.add_child(l)
	return row
