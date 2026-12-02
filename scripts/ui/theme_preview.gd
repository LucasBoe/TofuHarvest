extends Control
## Showcase of the default UI theme (ui/default_theme.tres): every styled
## control and type variation on one screen. Run scenes/ui/theme_preview.tscn.
##   -- --shot=<path.png>   save a screenshot and quit

const ICONS := ["wood", "stone", "food", "grain", "water", "coin", "charcoal", "mud", "turf", "trees"]


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	var bg := ColorRect.new()
	bg.color = Color("3b4a3f")
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bg)

	var root := HBoxContainer.new()
	root.position = Vector2(24, 24)
	root.add_theme_constant_override("separation", 16)
	add_child(root)
	root.add_child(_character_panel())
	root.add_child(_controls_panel())
	root.add_child(_menu_panel())

	var args := OS.get_cmdline_user_args()
	for a in args:
		if a.begins_with("--shot="):
			_shot(a.substr(7))


func _character_panel() -> Control:
	var p := PanelContainer.new()
	var v := VBoxContainer.new()
	p.add_child(v)
	var head := HBoxContainer.new()
	v.add_child(head)
	var chip := PanelContainer.new()
	chip.theme_type_variation = "ChipPanel"
	chip.add_child(_label("TOFU", "ChipLabel"))
	head.add_child(chip)
	head.add_child(_label("LEVEL 12", "HeaderLabel"))

	var stats := PanelContainer.new()
	stats.theme_type_variation = "InsetPanel"
	var sv := VBoxContainer.new()
	stats.add_child(sv)
	for b in [["HP", "HPBar", 72], ["SP", "SPBar", 100], ["XP", "XPBar", 45]]:
		var row := HBoxContainer.new()
		var l := _label(b[0], "DimLabel")
		l.custom_minimum_size.x = 32
		row.add_child(l)
		var bar := ProgressBar.new()
		bar.theme_type_variation = b[1]
		bar.value = b[2]
		bar.custom_minimum_size = Vector2(180, 22)
		row.add_child(bar)
		sv.add_child(row)
	v.add_child(stats)

	v.add_child(_label("INVENTORY", "HeaderLabel"))
	var grid := GridContainer.new()
	grid.columns = 5
	for i in 15:
		var s := Button.new()
		s.theme_type_variation = "SlotButton"
		s.custom_minimum_size = Vector2(44, 44)
		s.toggle_mode = true
		s.button_pressed = i == 2
		if i < ICONS.size():
			s.icon = load("res://sprites/icons/icon_%s.png" % ICONS[i])
			s.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
			s.expand_icon = true
			s.tooltip_text = ICONS[i].capitalize()
		grid.add_child(s)
	v.add_child(grid)
	v.add_child(HSeparator.new())
	var gold := HBoxContainer.new()
	gold.add_child(_label("XP 1124/2500", "DimLabel"))
	var sp := Control.new()
	sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	gold.add_child(sp)
	gold.add_child(_label("1062 G", "GoldLabel"))
	v.add_child(gold)
	return p


func _controls_panel() -> Control:
	var p := PanelContainer.new()
	var v := VBoxContainer.new()
	p.add_child(v)
	v.add_child(_label("Harvest", "TitleLabel"))
	v.add_child(_label("Default text on a panel."))
	v.add_child(_label("Secondary, dimmed text.", "DimLabel"))
	v.add_child(HSeparator.new())
	for b in [["BUILD", false, false], ["SELECTED", true, false], ["LOCKED", false, true]]:
		var btn := Button.new()
		btn.text = b[0]
		btn.toggle_mode = true
		btn.button_pressed = b[1]
		btn.disabled = b[2]
		v.add_child(btn)
	var cb := CheckBox.new()
	cb.text = "Show grid"
	cb.button_pressed = true
	v.add_child(cb)
	var cb2 := CheckBox.new()
	cb2.text = "Show heat"
	v.add_child(cb2)
	var sl := HSlider.new()
	sl.value = 60
	sl.custom_minimum_size.x = 200
	v.add_child(sl)
	var le := LineEdit.new()
	le.placeholder_text = "Village name"
	v.add_child(le)
	var pb := ProgressBar.new()
	pb.value = 33
	pb.custom_minimum_size.y = 26
	v.add_child(pb)
	return p


func _menu_panel() -> Control:
	var v := VBoxContainer.new()
	var small := PanelContainer.new()
	small.theme_type_variation = "SmallPanel"
	var sv := VBoxContainer.new()
	small.add_child(sv)
	sv.add_child(_label("HUT", "HeaderLabel"))
	sv.add_child(_label("Workers 2/3", "DimLabel"))
	v.add_child(small)

	var list := ItemList.new()
	for n in ["Woodcamp", "Fishers", "Farm", "Reedcamp", "Digpit", "Clan hall", "Gatherers"]:
		list.add_item(n)
	list.select(2)
	list.custom_minimum_size = Vector2(200, 150)
	v.add_child(list)

	var tabs := TabContainer.new()
	tabs.custom_minimum_size = Vector2(200, 110)
	for n in ["Stock", "Jobs"]:
		var c := MarginContainer.new()
		c.name = n
		c.add_child(_label("%s tab" % n))
		tabs.add_child(c)
	v.add_child(tabs)

	var end := Button.new()
	end.text = "END TURN"
	end.custom_minimum_size = Vector2(0, 44)
	v.add_child(end)
	return v


func _label(text: String, variation := "") -> Label:
	var l := Label.new()
	l.text = text
	l.theme_type_variation = variation
	return l


func _shot(path: String) -> void:
	for i in 10:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(path)
	print("SHOT ", path)
	get_tree().quit()
