class_name GoodTip
## The small tooltip on every icon of a good (the playtest of 2026-12-27: "so
## you know the name and maybe where to get it from"): its name, and dimmer
## under it the buildings it comes from. The text is plain (text), so
## it works as any control's tooltip_text; the classes here lay it out (make).

## Names that Economy.good_name wouldn't put well.
const NAMES := {"ore": "Bog ore", "battle_axes": "Battle-axes"}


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


class Slot extends PanelContainer:
	func _make_custom_tooltip(for_text: String) -> Object:
		return GoodTip.make(for_text)


## Good `res` as a tooltip names it: "Bog ore".
static func title(res: String) -> String:
	return NAMES.get(res, Economy.good_name(res).replace("_", " ").capitalize())


## The buildings good `res` comes from: "Farm, Gatherers Hut, Fishers Hut" -
## just their names (the user, 2026-12-27); "" if nothing makes it.
static func source(res: String) -> String:
	return ", ".join(Villagers.resource_producers(res))


## The whole tooltip of good `res`; `more`: a line of the control's own
## (what a click does).
static func text(res: String, more := "") -> String:
	var lines := PackedStringArray([title(res)])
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
		var l := Label.new()
		l.theme_type_variation = "TooltipLabel"
		l.text = line
		if box.get_child_count() > 0:
			l.add_theme_color_override("font_color", UIPalette.TEXT_DIM)
		box.add_child(l)
	return box
