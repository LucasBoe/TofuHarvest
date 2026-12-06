extends SceneTree
## Builds the default UI theme: pixel 9-slice textures (sprites/ui/theme/*.png)
## from the ASCII maps below, then ui/default_theme.tres from them.
##
## Run twice (the PNGs have to be imported before the theme can reference them):
##   godot --headless --path . -s tools/build_ui_theme.gd      # writes PNGs
##   godot --headless --path . --import                         # imports them
##   godot --headless --path . -s tools/build_ui_theme.gd      # writes theme
##
## Every art pixel is drawn as SCALE x SCALE pixels: 1, the UI's native size
## (the project's stretch scales the whole view to the window). Colours come from
## UIPalette. In the maps the middle row / column of each 9-slice is the one
## that stretches, so it must be uniform along its axis.

const SCALE := 1
const TEX_DIR := "res://sprites/ui/theme/"
const THEME_PATH := "res://ui/default_theme.tres"
const FONT_PATH := "res://fonts/Cuboid.ttf"
## Cuboid's native size (its pixel grid).
const FONT_SIZE := 13
## Headlines (HeaderLabel, TitleLabel): Grape Soda at its native 16 px.
const HEADLINE_FONT_PATH := "res://fonts/GrapeSoda.ttf"
const HEADLINE_SIZE := 16

const P := preload("res://scripts/ui/ui_palette.gd")

var LEGEND := {
	".": Color(0, 0, 0, 0),
	"k": P.INK,
	"D": P.FRAME_DARK,
	"T": P.FRAME,
	"L": P.FRAME_LIGHT,
	"b": P.BG,
	"m": P.BG_LIGHT,
	"s": P.SLOT,
	"S": P.SLOT_RIM,
	"B": P.BUTTON,
	"H": P.BUTTON_HI,
	"h": P.BUTTON_HOVER,
	"J": P.BUTTON_HOVER_HI,
	"x": P.DISABLED,
	"X": P.DISABLED_FRAME,
	"Y": P.GOLD,
	"y": P.GOLD.darkened(0.3),
	# Grey ramp for textures tinted with modulate_color (bar fills).
	"W": Color(1, 1, 1),
	"G": Color(0.8, 0.8, 0.8),
	"g": Color(0.55, 0.55, 0.55),
}

# --- Frames ----------------------------------------------------------------

const PANEL := [
	"..kkkkk..",
	".kLLLLLk.",
	"kLkkkkkTk",
	"kLkmmmkTk",
	"kLkbbbkTk",
	"kLkbbbkTk",
	"kTkkkkkDk",
	".kDDDDDk.",
	"..kkkkk..",
]

const PANEL_SMALL := [
	".kkkkk.",
	"kTTTTTk",
	"kTbbbTk",
	"kTbbbTk",
	"kTbbbTk",
	"kDDDDDk",
	".kkkkk.",
]

const CHIP := [
	".kkkkk.",
	"kLLLLLk",
	"kTTTTTk",
	"kTTTTTk",
	"kTTTTTk",
	"kDDDDDk",
	".kkkkk.",
]

const SLOT := [
	".DDDDD.",
	"DkkkkkD",
	"DksssSD",
	"DksssSD",
	"DksssSD",
	"DkSSSSD",
	".DDDDD.",
]

const BUTTON := [
	"..kkkkk..",
	".kTTTTTk.",
	"kTHHHHHTk",
	"kTBBBBBTk",
	"kTBBBBBTk",
	"kTBBBBBTk",
	"kTBBBBBTk",
	"kDDDDDDDk",
	".kDDDDDk.",
	"..kkkkk..",
]

const BUTTON_PRESSED := [
	".........",
	"..kkkkk..",
	".kTTTTTk.",
	"kTkkkkkTk",
	"kTBBBBBTk",
	"kTBBBBBTk",
	"kTBBBBBTk",
	"kTBBBBBTk",
	".kTTTTTk.",
	"..kkkkk..",
]

const BUTTON_FOCUS := [
	"..YYYYY..",
	".Y.....Y.",
	"Y.......Y",
	"Y.......Y",
	"Y.......Y",
	"Y.......Y",
	"Y.......Y",
	"Y.......Y",
	".Y.....Y.",
	"..YYYYY..",
]

# Bar fill, inset by the slot's 2 px rim (ProgressBar draws it full height).
const BAR_FILL := [
	".......",
	".......",
	"..WWW..",
	"..GGG..",
	"..ggg..",
	".......",
	".......",
]

const GRABBER := [
	".kkk.",
	"kLTTk",
	"kTTTk",
	"kTTDk",
	".kkk.",
]

const GRABBER_HOVER := [
	".kkk.",
	"kLLLk",
	"kLLLk",
	"kLLTk",
	".kkk.",
]

const SLIDER_KNOB := [
	".kkkk.",
	"kLLLTk",
	"kLTTTk",
	"kTTTTk",
	"kTTTDk",
	"kTTTDk",
	"kDDDDk",
	".kDDk.",
	"..kk..",
]

# Compact button for HUD strips (thin lip, 1 px press).
const BUTTON_SMALL := [
	".kkkkk.",
	"kTHHHTk",
	"kTBBBTk",
	"kTBBBTk",
	"kDDDDDk",
	".kkkkk.",
]

const BUTTON_SMALL_PRESSED := [
	".......",
	".kkkkk.",
	"kTkkkTk",
	"kTBBBTk",
	"kTBBBTk",
	".kkkkk.",
]

const CHECK_OFF := [
	".DDDDDDD.",
	"DkkkkkkkD",
	"DksssssSD",
	"DksssssSD",
	"DksssssSD",
	"DksssssSD",
	"DksssssSD",
	"DkSSSSSSD",
	".DDDDDDD.",
]

const CHECK_ON := [
	".DDDDDDD.",
	"DkkkkkkkD",
	"DksssssSD",
	"DksYYYsSD",
	"DksYYYsSD",
	"DksyyysSD",
	"DksssssSD",
	"DkSSSSSSD",
	".DDDDDDD.",
]


func _init() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(TEX_DIR))
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(THEME_PATH.get_base_dir()))
	var maps := {
		"panel": PANEL,
		"panel_small": PANEL_SMALL,
		"chip": CHIP,
		"slot": SLOT,
		"slot_hover": _swap(SLOT, {"D": "L"}),
		"slot_pressed": _swap(SLOT, {"D": "Y"}),
		"button": BUTTON,
		"button_hover": _swap(BUTTON, {"T": "L", "H": "J", "B": "h"}),
		"button_pressed": BUTTON_PRESSED,
		"button_disabled": _swap(BUTTON, {"T": "X", "H": "x", "B": "x", "D": "X"}),
		"button_focus": BUTTON_FOCUS,
		"bar_fill": BAR_FILL,
		"grabber": GRABBER,
		"grabber_hover": GRABBER_HOVER,
		"grabber_pressed": _swap(GRABBER_HOVER, {"L": "Y", "T": "y"}),
		"slider_knob": SLIDER_KNOB,
		"slider_knob_hover": _swap(SLIDER_KNOB, {"T": "L", "D": "T"}),
		"check_off": CHECK_OFF,
		"check_on": CHECK_ON,
		"button_small": BUTTON_SMALL,
		"button_small_hover": _swap(BUTTON_SMALL, {"T": "L", "H": "J", "B": "h"}),
		"button_small_pressed": BUTTON_SMALL_PRESSED,
	}
	var missing := false
	for n in maps:
		var path: String = TEX_DIR + n + ".png"
		var img := _paint(maps[n])
		var abs_path := ProjectSettings.globalize_path(path)
		var changed := true
		if FileAccess.file_exists(abs_path):
			var old := Image.load_from_file(abs_path)
			changed = old == null or old.get_data() != img.get_data() or old.get_size() != img.get_size()
		if changed:
			img.save_png(abs_path)
			print("wrote ", path)
		if not ResourceLoader.exists(path):
			missing = true
	if missing:
		print("New textures: run `godot --headless --path . --import`, then this script again.")
		quit()
		return
	var theme := _build_theme()
	var err := ResourceSaver.save(theme, THEME_PATH)
	print("saved ", THEME_PATH, " (", error_string(err), ")")
	quit()


# --- Painting --------------------------------------------------------------

func _swap(rows: Array, map: Dictionary) -> Array:
	var out := []
	for r in rows:
		var s := ""
		for c in String(r):
			s += map.get(c, c)
		out.append(s)
	return out


func _paint(rows: Array) -> Image:
	var h := rows.size()
	var w := String(rows[0]).length()
	var img := Image.create_empty(w * SCALE, h * SCALE, false, Image.FORMAT_RGBA8)
	for y in h:
		var row := String(rows[y])
		assert(row.length() == w, "uneven row %d" % y)
		for x in w:
			img.fill_rect(Rect2i(x * SCALE, y * SCALE, SCALE, SCALE), LEGEND[row[x]])
	return img


# --- Theme -----------------------------------------------------------------

## 9-slice stylebox. Margins in art pixels: [left, top, right, bottom] for the
## texture, content padding in pixels on top of nothing (absolute).
func _tex(name: String, margins: Array, content: Array, modulate := Color.WHITE) -> StyleBoxTexture:
	var sb := StyleBoxTexture.new()
	sb.texture = load(TEX_DIR + name + ".png")
	sb.texture_margin_left = margins[0] * SCALE
	sb.texture_margin_top = margins[1] * SCALE
	sb.texture_margin_right = margins[2] * SCALE
	sb.texture_margin_bottom = margins[3] * SCALE
	sb.content_margin_left = content[0]
	sb.content_margin_top = content[1]
	sb.content_margin_right = content[2]
	sb.content_margin_bottom = content[3]
	sb.modulate_color = modulate
	return sb


func _icon(name: String) -> Texture2D:
	return load(TEX_DIR + name + ".png")


func _line(color: Color, vertical := false) -> StyleBoxLine:
	var sb := StyleBoxLine.new()
	sb.color = color
	sb.thickness = SCALE
	sb.vertical = vertical
	sb.grow_begin = -SCALE
	sb.grow_end = -SCALE
	return sb


func _flat(color: Color, pad := 2) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = color
	sb.anti_aliasing = false
	sb.set_content_margin_all(pad)
	return sb


func _text_colors(t: Theme, type: String) -> void:
	t.set_color("font_color", type, P.TEXT)
	t.set_color("font_hover_color", type, P.FRAME_LIGHT)
	t.set_color("font_pressed_color", type, P.GOLD)
	t.set_color("font_hover_pressed_color", type, P.GOLD)
	t.set_color("font_focus_color", type, P.TEXT)
	t.set_color("font_disabled_color", type, P.TEXT_DISABLED)
	t.set_color("font_outline_color", type, P.INK)
	t.set_color("icon_normal_color", type, Color.WHITE)
	t.set_color("icon_disabled_color", type, Color(1, 1, 1, 0.4))


func _build_theme() -> Theme:
	var t := Theme.new()
	var font: FontFile = load(FONT_PATH)
	t.default_font = font
	t.default_font_size = FONT_SIZE

	var panel := _tex("panel", [4, 4, 4, 4], [6, 6, 6, 6])
	var panel_small := _tex("panel_small", [3, 3, 3, 3], [5, 4, 5, 4])
	var slot := _tex("slot", [3, 3, 3, 3], [4, 3, 4, 3])
	var slot_hover := _tex("slot_hover", [3, 3, 3, 3], [4, 3, 4, 3])
	var slot_pressed := _tex("slot_pressed", [3, 3, 3, 3], [4, 3, 4, 3])
	var btn := [5, 3, 5, 5]
	var btn_down := [5, 4, 5, 4]

	# Containers
	t.set_stylebox("panel", "Panel", panel)
	t.set_stylebox("panel", "PanelContainer", panel)
	t.set_stylebox("panel", "PopupPanel", panel)
	t.set_stylebox("panel", "TooltipPanel", panel_small)
	t.set_constant("separation", "HBoxContainer", 2 * SCALE)
	t.set_constant("separation", "VBoxContainer", 2 * SCALE)
	t.set_constant("h_separation", "GridContainer", SCALE)
	t.set_constant("v_separation", "GridContainer", SCALE)
	t.set_constant("separation", "HSeparator", 4 * SCALE)
	t.set_constant("separation", "VSeparator", 4 * SCALE)
	t.set_stylebox("separator", "HSeparator", _line(P.FRAME_DARK))
	t.set_stylebox("separator", "VSeparator", _line(P.FRAME_DARK, true))

	# Text
	t.set_color("font_color", "Label", P.TEXT)
	t.set_color("font_shadow_color", "Label", P.INK)
	t.set_constant("shadow_offset_x", "Label", 0)
	t.set_constant("shadow_offset_y", "Label", SCALE)
	t.set_color("font_color", "TooltipLabel", P.TEXT)
	t.set_color("font_shadow_color", "TooltipLabel", P.INK)
	t.set_constant("shadow_offset_x", "TooltipLabel", 0)
	t.set_constant("shadow_offset_y", "TooltipLabel", SCALE)
	t.set_color("default_color", "RichTextLabel", P.TEXT)
	t.set_color("font_shadow_color", "RichTextLabel", P.INK)
	t.set_constant("shadow_offset_x", "RichTextLabel", 0)
	t.set_constant("shadow_offset_y", "RichTextLabel", SCALE)

	# Buttons
	for type in ["Button", "MenuButton", "OptionButton"]:
		t.set_stylebox("normal", type, _tex("button", [4, 4, 4, 5], btn))
		t.set_stylebox("hover", type, _tex("button_hover", [4, 4, 4, 5], btn))
		t.set_stylebox("pressed", type, _tex("button_pressed", [4, 4, 4, 5], btn_down))
		t.set_stylebox("hover_pressed", type, _tex("button_pressed", [4, 4, 4, 5], btn_down))
		t.set_stylebox("disabled", type, _tex("button_disabled", [4, 4, 4, 5], btn))
		t.set_stylebox("focus", type, _tex("button_focus", [4, 4, 4, 5], btn))
		_text_colors(t, type)
		t.set_constant("h_separation", type, 3 * SCALE)
	t.set_icon("arrow", "OptionButton", _icon("slider_knob"))

	# Flat text buttons (CheckBox, CheckButton, LinkButton)
	var empty := StyleBoxEmpty.new()
	empty.set_content_margin_all(SCALE)
	for type in ["CheckBox", "CheckButton"]:
		for s in ["normal", "hover", "pressed", "hover_pressed", "disabled", "focus"]:
			t.set_stylebox(s, type, empty)
		_text_colors(t, type)
		t.set_color("font_pressed_color", type, P.TEXT)
		t.set_color("font_hover_pressed_color", type, P.FRAME_LIGHT)
		t.set_constant("h_separation", type, 3 * SCALE)
		for i in ["checked", "radio_checked", "checked_disabled", "radio_checked_disabled"]:
			t.set_icon(i, type, _icon("check_on"))
		for i in ["unchecked", "radio_unchecked", "unchecked_disabled", "radio_unchecked_disabled"]:
			t.set_icon(i, type, _icon("check_off"))
	t.set_icon("checked", "CheckButton", _icon("check_on"))
	t.set_icon("unchecked", "CheckButton", _icon("check_off"))
	_text_colors(t, "LinkButton")
	t.set_color("font_color", "LinkButton", P.GOLD)

	# Text input
	for type in ["LineEdit", "TextEdit"]:
		t.set_stylebox("normal", type, slot)
		t.set_stylebox("focus", type, slot_hover)
		t.set_stylebox("read_only", type, slot)
		t.set_color("font_color", type, P.TEXT)
		t.set_color("font_placeholder_color", type, P.TEXT_DIM)
		t.set_color("font_uneditable_color", type, P.TEXT_DIM)
		t.set_color("caret_color", type, P.GOLD)
		t.set_color("selection_color", type, Color(P.FRAME_DARK, 0.9))
		t.set_color("font_selected_color", type, P.FRAME_LIGHT)
		t.set_constant("caret_width", type, SCALE)

	# Bars
	t.set_stylebox("background", "ProgressBar", slot)
	t.set_stylebox("fill", "ProgressBar", _tex("bar_fill", [3, 3, 3, 3], [0, 0, 0, 0], P.GOLD))
	t.set_color("font_color", "ProgressBar", P.TEXT)
	t.set_color("font_outline_color", "ProgressBar", P.INK)
	t.set_constant("outline_size", "ProgressBar", 2 * SCALE)
	for v in [["HPBar", P.HP], ["SPBar", P.SP], ["XPBar", P.XP]]:
		t.set_type_variation(v[0], "ProgressBar")
		t.set_stylebox("fill", v[0], _tex("bar_fill", [3, 3, 3, 3], [0, 0, 0, 0], v[1]))

	# Sliders
	for type in ["HSlider", "VSlider"]:
		t.set_stylebox("slider", type, _tex("slot", [3, 3, 3, 3], [0, 2, 0, 2]))
		t.set_stylebox("grabber_area", type, _tex("bar_fill", [3, 3, 3, 3], [0, 2, 0, 2], P.GOLD))
		t.set_stylebox("grabber_area_highlight", type, _tex("bar_fill", [3, 3, 3, 3], [0, 2, 0, 2], P.FRAME_LIGHT))
		t.set_icon("grabber", type, _icon("slider_knob"))
		t.set_icon("grabber_highlight", type, _icon("slider_knob_hover"))
		t.set_icon("grabber_disabled", type, _icon("slider_knob"))

	# Scrollbars
	for type in ["HScrollBar", "VScrollBar"]:
		t.set_stylebox("scroll", type, _tex("slot", [3, 3, 3, 3], [1, 1, 1, 1]))
		t.set_stylebox("scroll_focus", type, _tex("slot", [3, 3, 3, 3], [1, 1, 1, 1]))
		t.set_stylebox("grabber", type, _tex("grabber", [2, 2, 2, 2], [2, 2, 2, 2]))
		t.set_stylebox("grabber_highlight", type, _tex("grabber_hover", [2, 2, 2, 2], [2, 2, 2, 2]))
		t.set_stylebox("grabber_pressed", type, _tex("grabber_pressed", [2, 2, 2, 2], [2, 2, 2, 2]))

	# Menus / lists
	t.set_stylebox("panel", "PopupMenu", panel_small)
	t.set_stylebox("hover", "PopupMenu", _flat(P.FRAME_DARK))
	t.set_color("font_color", "PopupMenu", P.TEXT)
	t.set_color("font_hover_color", "PopupMenu", P.FRAME_LIGHT)
	t.set_color("font_disabled_color", "PopupMenu", P.TEXT_DISABLED)
	t.set_color("font_separator_color", "PopupMenu", P.TEXT_DIM)
	t.set_stylebox("separator", "PopupMenu", _line(P.FRAME_DARK))
	t.set_icon("checked", "PopupMenu", _icon("check_on"))
	t.set_icon("unchecked", "PopupMenu", _icon("check_off"))
	t.set_icon("radio_checked", "PopupMenu", _icon("check_on"))
	t.set_icon("radio_unchecked", "PopupMenu", _icon("check_off"))
	t.set_stylebox("panel", "ItemList", slot)
	t.set_stylebox("focus", "ItemList", StyleBoxEmpty.new())
	t.set_stylebox("hovered", "ItemList", _flat(P.SLOT_RIM))
	t.set_stylebox("selected", "ItemList", _flat(P.FRAME_DARK))
	t.set_stylebox("selected_focus", "ItemList", _flat(P.FRAME_DARK))
	t.set_color("font_color", "ItemList", P.TEXT)
	t.set_color("font_selected_color", "ItemList", P.FRAME_LIGHT)
	t.set_color("guide_color", "ItemList", Color(P.SLOT_RIM, 0.5))

	# Tabs
	t.set_stylebox("panel", "TabContainer", panel)
	t.set_stylebox("tab_selected", "TabContainer", _tex("chip", [3, 3, 3, 3], [5, 2, 5, 3]))
	t.set_stylebox("tab_unselected", "TabContainer", _tex("panel_small", [3, 3, 3, 3], [5, 2, 5, 3]))
	t.set_stylebox("tab_hovered", "TabContainer", _tex("panel_small", [3, 3, 3, 3], [5, 2, 5, 3]))
	t.set_color("font_selected_color", "TabContainer", P.TEXT_DARK)
	t.set_color("font_unselected_color", "TabContainer", P.TEXT_DIM)
	t.set_color("font_hovered_color", "TabContainer", P.TEXT)

	# --- Variations ------------------------------------------------------
	# Recessed area inside a panel (stat blocks, lists).
	t.set_type_variation("InsetPanel", "PanelContainer")
	t.set_stylebox("panel", "InsetPanel", slot)
	# Light name plate / tag ("LV 12", character name).
	t.set_type_variation("ChipPanel", "PanelContainer")
	t.set_stylebox("panel", "ChipPanel", _tex("chip", [3, 3, 3, 3], [4, 2, 4, 3]))
	t.set_type_variation("ChipLabel", "Label")
	t.set_color("font_color", "ChipLabel", P.TEXT_DARK)
	t.set_color("font_shadow_color", "ChipLabel", Color(P.FRAME_LIGHT, 0.6))
	# Small framed box (tooltips, sub-sections).
	t.set_type_variation("SmallPanel", "PanelContainer")
	t.set_stylebox("panel", "SmallPanel", panel_small)
	# Inventory / equipment slot: a recessed square button.
	t.set_type_variation("SlotButton", "Button")
	t.set_stylebox("normal", "SlotButton", slot)
	t.set_stylebox("hover", "SlotButton", slot_hover)
	t.set_stylebox("pressed", "SlotButton", slot_pressed)
	t.set_stylebox("hover_pressed", "SlotButton", slot_pressed)
	t.set_stylebox("disabled", "SlotButton", slot)
	t.set_stylebox("focus", "SlotButton", StyleBoxEmpty.new())
	# Section headings ("EQUIPMENT", "STATS") and secondary text.
	var headline: FontFile = load(HEADLINE_FONT_PATH)
	t.set_type_variation("HeaderLabel", "Label")
	t.set_font("font", "HeaderLabel", headline)
	t.set_color("font_color", "HeaderLabel", P.FRAME_LIGHT)
	t.set_font_size("font_size", "HeaderLabel", HEADLINE_SIZE)
	t.set_type_variation("TitleLabel", "Label")
	t.set_font("font", "TitleLabel", headline)
	t.set_color("font_color", "TitleLabel", P.GOLD)
	t.set_font_size("font_size", "TitleLabel", HEADLINE_SIZE)
	t.set_constant("shadow_offset_y", "TitleLabel", 2 * SCALE)
	t.set_type_variation("DimLabel", "Label")
	t.set_color("font_color", "DimLabel", P.TEXT_DIM)
	t.set_type_variation("GoldLabel", "Label")
	t.set_color("font_color", "GoldLabel", P.GOLD)
	# Compact HUD strip along a screen edge, and the tight icon slots in it.
	t.set_type_variation("HudBar", "PanelContainer")
	t.set_stylebox("panel", "HudBar", _tex("panel_small", [3, 3, 3, 3], [4, 2, 4, 2]))
	t.set_type_variation("IconSlot", "PanelContainer")
	t.set_stylebox("panel", "IconSlot", _tex("slot", [3, 3, 3, 3], [1, 1, 1, 1]))
	t.set_type_variation("HudButton", "Button")
	var small := [3, 3, 3, 2]
	t.set_stylebox("normal", "HudButton", _tex("button_small", small, [4, 2, 4, 3]))
	t.set_stylebox("hover", "HudButton", _tex("button_small_hover", small, [4, 2, 4, 3]))
	t.set_stylebox("pressed", "HudButton", _tex("button_small_pressed", small, [4, 3, 4, 2]))
	t.set_stylebox("hover_pressed", "HudButton", _tex("button_small_pressed", small, [4, 3, 4, 2]))
	t.set_stylebox("disabled", "HudButton", _tex("button_small", small, [4, 2, 4, 3]))
	t.set_stylebox("focus", "HudButton", StyleBoxEmpty.new())
	return t
