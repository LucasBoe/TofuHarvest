class_name SideTip
extends VBoxContainer
## A tooltip that stands beside its panel instead of over it (the user,
## 2026-12-22, on the training camp's cards hidden by theirs), its lines wrapped
## at WIDTH. Costs are icons under the text, in red what is short (the user,
## 2026-12-23). A control returns SideTip.make(text, panel) from its
## _make_custom_tooltip (a line may start with an icon: GoodTip.row_of); a Label of SideTip.Name has such a tip.

const WIDTH := 150.0
const GAP := 4.0

var _watching := false


## A row's name with a tip beside `panel`.
class Name extends Label:
	var panel: Control

	func _make_custom_tooltip(for_text: String) -> Object:
		return SideTip.make(for_text, panel) if panel else null


## A button with a tip beside `panel`.
class Push extends Button:
	var panel: Control

	func _make_custom_tooltip(for_text: String) -> Object:
		return SideTip.make(for_text, panel) if panel else null


## `costs`: [[icon, amount, short of it?], ...].
static func make(for_text: String, panel: Control, costs: Array = []) -> SideTip:
	var tip := SideTip.new()
	tip.add_theme_constant_override("separation", 2)
	for line in for_text.split("\n"):
		tip.add_child(GoodTip.row_of(line, WIDTH))
	if not costs.is_empty():
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 2)
		tip.add_child(row)
		for c: Array in costs:
			var n := Label.new()
			n.theme_type_variation = "TooltipLabel"
			n.text = str(c[1])
			if c[2]:
				n.add_theme_color_override("font_color", UIPalette.XP)
			row.add_child(n)
			var t := TextureRect.new()
			t.texture = c[0]
			t.stretch_mode = TextureRect.STRETCH_KEEP
			t.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
			t.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			row.add_child(t)
	tip.ready.connect(tip._stand_beside.bind(panel), CONNECT_DEFERRED) # (after the engine puts it at the mouse)
	return tip


## Right of the panel, else left of it; as high as the engine put it, kept
## on screen.
func _stand_beside(panel: Control) -> void:
	var w := get_window() if is_inside_tree() else null
	if w == null or not is_instance_valid(panel) or not panel.is_inside_tree() or w == panel.get_window():
		return
	if not _watching: # (its height is known once the lines are wrapped)
		_watching = true
		w.size_changed.connect(_stand_beside.bind(panel))
	w.size = Vector2i(w.get_contents_minimum_size())
	var r := panel.get_global_transform_with_canvas() * Rect2(Vector2.ZERO, panel.size)
	var screen := panel.get_viewport_rect().size
	var x := r.end.x + GAP
	if x + w.size.x > screen.x:
		x = maxf(r.position.x - GAP - w.size.x, 0.0)
	w.position = Vector2i(int(x), clampi(w.position.y, 0, maxi(int(screen.y) - w.size.y, 0)))
