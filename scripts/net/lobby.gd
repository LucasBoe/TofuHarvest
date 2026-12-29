class_name Lobby
extends Control
## Before a game with others (Net): host one, or join one that is found on the
## network or whose address one knows; then who is here, until the host starts.
## Opened from the Chronicle.
##
## Command line (after `--`), to try it out on one computer:
##   --name=Ada      this player's name (not kept)
##   --host[=n]      host at once, and start once n players are here
##   --join[=addr]   join at once (this computer)

const WIDTH := 300
const P := preload("res://scripts/ui/ui_palette.gd")

var _pages: VBoxContainer
var _status: Label
var _games: VBoxContainer
var _found := {} # address -> {game, at}
var _start_at := 0
## A found game that has not answered for so long (ms) is gone.
const STALE := 3500


func _ready() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	PixelCursor.setup()
	var bg := ColorRect.new()
	bg.color = Color("0d090a")
	bg.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	add_child(bg)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	add_child(center)
	var panel := PanelContainer.new()
	panel.custom_minimum_size.x = WIDTH
	center.add_child(panel)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 6)
	panel.add_child(box)
	var title := Label.new()
	title.theme_type_variation = "TitleLabel"
	title.text = "Multiplayer"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(title)
	box.add_child(HSeparator.new())
	_pages = VBoxContainer.new()
	_pages.add_theme_constant_override("separation", 5)
	box.add_child(_pages)
	_status = _text("")
	_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_status.add_theme_color_override("font_color", P.GOLD)
	box.add_child(_status)

	Net.joined.connect(_show_room)
	Net.players_changed.connect(func() -> void:
		if Net.active():
			_show_room())
	Net.closed.connect(func(why: String) -> void:
		_show_entry()
		_say(why))
	Net.found.connect(_on_found)
	Net.starting.connect(func() -> void: _say("Off we go ..."))
	_show_entry()
	_dev_args()


func _dev_args() -> void:
	var a := Level.user_args()
	if a.has("name"):
		Net.my_name = Net.clean_name(a.name)
	if a.has("host"):
		_start_at = int(a.host)
		_host()
	elif a.has("join"):
		_join(a.join if a.join != "" else "127.0.0.1")


func _clear() -> void:
	for c in _pages.get_children():
		_pages.remove_child(c)
		c.queue_free()


# --- before: host or join ----------------------------------------------

func _show_entry() -> void:
	_clear()
	_say("")
	var name_row := _row(_pages)
	name_row.add_child(_text("Your name"))
	var name_edit := LineEdit.new()
	name_edit.text = Net.my_name
	name_edit.max_length = Net.NAME_MAX
	name_edit.size_flags_horizontal = SIZE_EXPAND_FILL
	name_edit.text_changed.connect(Net.set_my_name)
	name_row.add_child(name_edit)
	_pages.add_child(_button("Host a game", _host))
	_pages.add_child(HSeparator.new())
	_pages.add_child(_dim("Games on this network"))
	_games = VBoxContainer.new()
	_games.add_theme_constant_override("separation", 3)
	_pages.add_child(_games)
	var by := _row(_pages)
	var address := LineEdit.new()
	address.placeholder_text = "Or the host's address"
	address.text = Net.last_address
	address.size_flags_horizontal = SIZE_EXPAND_FILL
	address.text_submitted.connect(_join)
	by.add_child(address)
	by.add_child(_button("Join", func() -> void: _join(address.text)))
	_pages.add_child(HSeparator.new())
	_pages.add_child(_button("Back", _back))
	_found.clear()
	_show_games()
	Net.look()


func _on_found(game: Dictionary) -> void:
	# (One's own computer answers at each of its addresses: once is enough.)
	for a: String in _found:
		if a != game.address and _found[a].game.name == game.name \
				and (a == "127.0.0.1" or game.address == "127.0.0.1" or IP.get_local_addresses().has(game.address)):
			_found[a].at = Time.get_ticks_msec()
			return
	var was: Dictionary = _found.get(game.address, {}).get("game", {})
	_found[game.address] = {"game": game, "at": Time.get_ticks_msec()}
	if was != game:
		_show_games()


func _process(_delta: float) -> void:
	if Net.active() or not is_instance_valid(_games):
		return
	for a: String in _found.keys():
		if Time.get_ticks_msec() - int(_found[a].at) > STALE:
			_found.erase(a)
			_show_games()


func _show_games() -> void:
	if not is_instance_valid(_games):
		return
	for c in _games.get_children():
		_games.remove_child(c)
		c.queue_free()
	if _found.is_empty():
		_games.add_child(_text("Looking ..."))
	for a: String in _found:
		var g: Dictionary = _found[a].game
		var row := _row(_games)
		var l := _text("%s's game  %d/%d" % [g.name, g.players, Net.MAX_PLAYERS])
		l.size_flags_horizontal = SIZE_EXPAND_FILL
		row.add_child(l)
		var b := _button("Join", _join.bind(a))
		b.disabled = g.playing or g.players >= Net.MAX_PLAYERS
		if g.playing:
			b.text = "Playing"
		row.add_child(b)


func _host() -> void:
	var wrong := Net.host()
	if wrong != "":
		_show_entry()
		_say(wrong)


func _join(address: String) -> void:
	var wrong := Net.join(address)
	_say(wrong if wrong != "" else "Joining ...")
	if wrong != "":
		Net.look()


func _back() -> void:
	Net.leave()
	Campaign.open_book()


# --- in: who is here ---------------------------------------------------

func _show_room() -> void:
	if Net.playing:
		return
	_clear()
	_say("")
	_pages.add_child(_dim("Players"))
	for s in Net.MAX_PLAYERS:
		_pages.add_child(MultiplayerHud.player_row(s) if Net.players.has(s) else _dim("   -"))
	_pages.add_child(HSeparator.new())
	if Net.hosting():
		var at := Net.my_addresses()
		if not at.is_empty():
			_pages.add_child(_dim("Others find your game by themselves, or join at " + at[0]))
		var far := Net.tailscale_address()
		if far != "":
			var row := _row(_pages)
			var l := _text("Over Tailscale: " + far)
			l.size_flags_horizontal = SIZE_EXPAND_FILL
			row.add_child(l)
			row.add_child(_button("Copy", func() -> void:
				DisplayServer.clipboard_set(far)
				_say("Address copied.")))
		var go := _button("Start", Net.start)
		go.disabled = Net.players.size() < 2
		_pages.add_child(go)
		if _start_at > 1 and Net.players.size() >= _start_at:
			Net.start.call_deferred(int(Level.user_args().get("seed", "-1")))
	else:
		_pages.add_child(_text("Waiting for %s to start." % Net.name_of(0)))
	_pages.add_child(_button("Leave", func() -> void:
		Net.leave()
		_show_entry()))


# --- bits --------------------------------------------------------------

func _say(text: String) -> void:
	_status.text = text
	_status.visible = text != ""


func _row(into: Control) -> HBoxContainer:
	var r := HBoxContainer.new()
	r.add_theme_constant_override("separation", 6)
	into.add_child(r)
	return r


func _text(t: String) -> Label:
	var l := Label.new()
	l.text = t
	return l


func _dim(t: String) -> Label:
	var l := _text(t)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.add_theme_color_override("font_color", P.TEXT_DIM)
	return l


func _button(t: String, pressed: Callable) -> Button:
	var b := Button.new()
	b.text = t
	b.focus_mode = FOCUS_NONE
	b.mouse_default_cursor_shape = CURSOR_POINTING_HAND
	b.pressed.connect(pressed)
	return b
