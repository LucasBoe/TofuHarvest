extends Node
## Dev: plays the multiplayer as a player does, by real input events at real
## window positions (tools/mplab.py --windowed --no-lobby
## --script tools/tests/mp_hands.gd -- --hands=<folder> [--steps=<file>]).
## Two ways to say what to do, a line each:
##   - live: write them into <folder>/<name>_<n>.cmd (Ada, Bo, Cy, Di; n from 1
##     on; tools/tests/hands.py does it); what came of it is printed and
##     written to <folder>/<name>_<n>.out
##   - a file of steps, each "Ada: ...", "Bo: ..." or "all: ..."
##     (mark x / await x: one waits for the other)
## Pictures go to <folder>/<name>_<what>.png, the cursor's place drawn in.
##
##   wait 2 | until <expression> | shot what | burst what n every_ms | texts | state
##   click T [shift] | rclick T | dbl T | hover T | drag T T | keys P | hold W 1.5
##   down Alt | up Alt | type words | clear | scroll T n | size 1280x720 | look T zoom
##   get <expression> | do <GDScript; ;; for a new line>   (set-up and questions only)
## T (where): x,y  btn:Text  tip:Text  text:Text  field:  ring:hut  w:x,z  hall:0
##   lord:0  man:0:0  folk:0:0  site:0:0  wall:0  myman:0  mylord  myfolk:0
##   mine:hut  peg:1  ram:0  boat:0  sea:12

var args := Level.user_args()
var dir: String = args.get("hands", "/private/tmp/claude-501/mplab/hands")
var who: String = args.get("hand", args.get("name", "Ada")) # (--hand=Ada: called otherwise in the game)
var queue: PackedStringArray = []
var busy := false
var mouse := Vector2(480, 270)
var level: MultiplayerLevel
var said := PackedStringArray()
var _n := 1
var _held := {}


func _ready() -> void:
	process_mode = PROCESS_MODE_ALWAYS
	DirAccess.make_dir_recursive_absolute(dir)
	if args.has("steps"):
		for l in FileAccess.get_file_as_string(args.steps).split("\n", false):
			for p: String in [who + ":", "all:"]:
				if l.begins_with(p):
					queue.append(l.trim_prefix(p).strip_edges())


func _process(_d: float) -> void:
	level = get_tree().current_scene as MultiplayerLevel
	if busy:
		return
	var cmd := dir.path_join("%s_%d.cmd" % [who, _n])
	if queue.is_empty() and not args.has("steps") and FileAccess.file_exists(cmd):
		queue = FileAccess.get_file_as_string(cmd).split("\n", false)
		queue.append("__done")
	if queue.is_empty():
		return
	busy = true
	var l := queue[0]
	queue.remove_at(0)
	await _do(l)
	busy = false


func _say(t: Variant) -> void:
	print("HANDS %s %s" % [who, t])
	said.append(str(t))


func _do(l: String) -> void:
	var c := l.get_slice(" ", 0)
	var rest := l.substr(c.length() + 1)
	var a := rest.split(" ", false)
	match c:
		"__done":
			var f := FileAccess.open(dir.path_join(who + ".tmp"), FileAccess.WRITE)
			f.store_string("\n".join(said) + "\n")
			f.close()
			said.clear()
			DirAccess.rename_absolute(dir.path_join(who + ".tmp"), dir.path_join("%s_%d.out" % [who, _n]))
			_n += 1
		"wait":
			await _secs(float(rest))
		"until":
			var till := Time.get_ticks_msec() + 90000
			while not await _eval(rest):
				await _secs(0.1)
				if Time.get_ticks_msec() > till:
					_say("GAVE UP waiting for " + rest)
					break
		"mark":
			FileAccess.open(dir.path_join("mark_" + rest), FileAccess.WRITE).store_string("x")
		"await":
			var till := Time.get_ticks_msec() + 90000
			while not FileAccess.file_exists(dir.path_join("mark_" + rest)) and Time.get_ticks_msec() < till:
				await _secs(0.05)
		"shot":
			await _frames(2)
			_shoot(rest)
		"burst":
			for i in int(a[1]):
				_shoot("%s_%02d" % [a[0], i])
				await _secs(float(a[2]) / 1000.0)
		"click", "rclick", "dbl":
			if await _to(a[0]):
				await _press(MOUSE_BUTTON_RIGHT if c == "rclick" else MOUSE_BUTTON_LEFT, a.has("shift"), false)
				if c == "dbl":
					await _press(MOUSE_BUTTON_LEFT, a.has("shift"), true)
		"hover":
			await _to(a[0])
		"drag", "rdrag":
			var to := _at(a[1])
			if await _to(a[0]):
				var b := MOUSE_BUTTON_LEFT if c == "drag" else MOUSE_BUTTON_RIGHT
				var from := mouse
				_button(b, true, a.has("shift"), false)
				for i in range(1, 9):
					_move(from.lerp(to, i / 8.0))
					await _frames(1)
				_button(b, false, a.has("shift"), false)
				await _frames(2)
		"keys":
			for k in a:
				_key(k, true)
				await _frames(2)
				_key(k, false)
				await _frames(1)
		"down":
			_key(rest, true)
		"up":
			_key(rest, false)
		"hold":
			_key(a[0], true)
			await _secs(float(a[1]))
			_key(a[0], false)
		"type":
			for ch in rest:
				var k := InputEventKey.new()
				k.unicode = ch.unicode_at(0)
				k.keycode = OS.find_keycode_from_string(ch.to_upper()) if ch != " " else KEY_SPACE
				k.physical_keycode = k.keycode
				k.pressed = true
				Input.parse_input_event(k)
				k = k.duplicate()
				k.pressed = false
				Input.parse_input_event(k)
				await _frames(1)
		"clear":
			for i in 40:
				_key("Backspace", true)
				_key("Backspace", false)
			await _frames(2)
		"scroll": # (two fingers, as on their trackpad)
			if await _to(a[0]):
				for i in absi(int(a[1])):
					var g := InputEventPanGesture.new()
					g.position = _win(mouse)
					g.delta = Vector2(0, -3.0 if int(a[1]) > 0 else 3.0)
					Input.parse_input_event(g)
					await _secs(0.12)
				await _secs(0.4)
		"size":
			DisplayServer.window_set_size(Vector2i(int(rest.get_slice("x", 0)), int(rest.get_slice("x", 1))))
			await _secs(0.4)
			_say("window %s, view %s" % [DisplayServer.window_get_size(), get_viewport().get_visible_rect().size])
		"look": # (not by input: to have the thing in the middle)
			var g: Vector3 = _ground(a[0])
			level.rig.follow(null)
			level.rig.set_view(Vector3(g.x, 0, g.z), deg_to_rad(30.0), float(a[1]) if a.size() > 1 else 26.0)
			await _frames(8)
		"texts":
			_texts()
		"state":
			_state()
		"get":
			_say("%s = %s" % [rest, await _eval(rest)])
		"do":
			await _run(rest.replace(";;", "\n\t"))
		_:
			_say("? " + l)


func _secs(s: float) -> void:
	await get_tree().create_timer(s, true, false, true).timeout


func _frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame


# --- code ---------------------------------------------------------------

func _run(code: String) -> Variant:
	var s := GDScript.new()
	s.source_code = "extends RefCounted\nfunc run(h, level, map, sp, nb):\n\tawait h.get_tree().process_frame\n\t%s\n" % code
	if s.reload() != OK:
		_say("does not parse: " + code)
		return null
	var m: Land = level.map if level else null
	return await s.new().run(self, level, m, m.spearmen() if m else null, level.neighbours if level else null)


func _eval(e: String) -> Variant:
	return await _run("return " + e)


# --- input --------------------------------------------------------------

func _win(p: Vector2) -> Vector2:
	return get_viewport().get_final_transform() * p


func _move(p: Vector2) -> void:
	var e := InputEventMouseMotion.new()
	e.position = _win(p)
	e.global_position = e.position
	e.relative = _win(p) - _win(mouse)
	for b: Array in [[MOUSE_BUTTON_LEFT, MOUSE_BUTTON_MASK_LEFT], [MOUSE_BUTTON_RIGHT, MOUSE_BUTTON_MASK_RIGHT]]:
		if _held.has(b[0]):
			e.button_mask |= b[1]
	mouse = p
	Input.parse_input_event(e)


func _button(b: MouseButton, on: bool, shift: bool, twice: bool) -> void:
	var e := InputEventMouseButton.new()
	e.position = _win(mouse)
	e.global_position = e.position
	e.button_index = b
	e.pressed = on
	e.shift_pressed = shift
	e.double_click = twice and on
	if on:
		_held[b] = true
		e.button_mask = MOUSE_BUTTON_MASK_LEFT if b == MOUSE_BUTTON_LEFT else MOUSE_BUTTON_MASK_RIGHT
	else:
		_held.erase(b)
	Input.parse_input_event(e)


func _press(b: MouseButton, shift: bool, twice: bool) -> void:
	_button(b, true, shift, twice)
	await _frames(2)
	_button(b, false, shift, twice)
	await _frames(2)


func _to(where: String) -> bool:
	var p := _at(where)
	if not p.is_finite():
		_say("nothing at " + where)
		return false
	if not get_viewport().get_visible_rect().has_point(p):
		_say("%s is off screen: %s" % [where, p])
		return false
	_move(p + Vector2(3, 3))
	await _frames(1)
	p = _at(where) # (it walks on)
	_move(p if p.is_finite() else mouse)
	await _frames(3)
	return true


func _key(k: String, on: bool) -> void:
	var e := InputEventKey.new()
	var code := KEY_QUOTELEFT if k == "^" else OS.find_keycode_from_string(k)
	e.physical_keycode = code
	e.keycode = code
	e.pressed = on
	if code == KEY_SHIFT:
		e.shift_pressed = on
	Input.parse_input_event(e)


# --- where things are ---------------------------------------------------

func _controls(n: Node = null, out: Array[Control] = []) -> Array[Control]:
	n = n if n else get_tree().root
	for c in n.get_children(true):
		if c is Control and (c as Control).is_visible_in_tree():
			out.append(c)
		if not (c is SubViewport):
			_controls(c, out)
	return out


func _ground(where: String) -> Vector3:
	var s := where.split(":")
	var i := int(s[1]) if s.size() > 1 else 0
	var j := int(s[2]) if s.size() > 2 else 0
	var map := level.map
	var nb := level.neighbours
	match s[0]:
		"w":
			var x := float(s[1].get_slice(",", 0))
			var z := float(s[1].get_slice(",", 1))
			return Vector3(x, map.generator.surface_at(Vector2(x, z)), z)
		"hall":
			return _box_mid(map.village().starts[i].buildings[0])
		"site":
			var all := nb._apart[i].mirrors.values()
			if j < all.size():
				return _box_mid(all[j].wb)
		"mine":
			for b: PlacedBuilding in Array(map.village().buildings) + Array(level.construction.sites()):
				if b.def_id == s[1]:
					return _box_mid(b)
		"lord":
			if nb._apart[i].puppets.has(0):
				return _mid(nb._apart[i].puppets[0].sprite)
		"mylord":
			return _mid(level.player.sprite())
		"myman":
			return _mid(map.spearmen().man(i).sprite)
		"myfolk":
			return _mid(map.villagers().worker(i).sprite)
		"man", "folk":
			var all := level.outlaws._all.filter(func(o: Outlaws.Outlaw) -> bool:
				return o.far and o.slot == i and o.sprite.visible and o.id != 0 and o.soldier == (s[0] == "man"))
			if j < all.size():
				return _mid(all[j].sprite)
		"boat":
			var b: Boats.Boat = map.boat_folk().boats.fleet[i] if map.boat_folk().boats.fleet.size() > i else null
			if b:
				var q := b.pos + b.dir * map.boat_folk().boats.hull_length(b) * 0.3 # (its bow: amidships stands the captain)
				return Vector3(q.x, b.node.position.y + 0.2, q.y)
		"sea": # (water so many metres from the first boat it can sail to)
			var boats := map.boat_folk().boats
			for k in 960 if not boats.fleet.is_empty() else 0:
				var q: Vector2 = boats.fleet[0].pos + Vector2.from_angle(k * TAU / 96.0) * (i - floori(k / 96.0))
				if map.generator.is_water(q, -0.05) and boats.clear_spot(boats.fleet[0], q).distance_to(boats.fleet[0].pos) > i * 0.4 \
						and not boats.water_path(boats.fleet[0].pos, q).is_empty():
					return Vector3(q.x, boats.water_y(q), q.y)
		"ram":
			var r: Rams.Ram = level.rams.all[i]
			return r.node.global_position + Vector3.UP * 0.4
		"wall":
			var c: Vector2 = map.village().starts[i].center
			var st := map.palisades().stake_near(c + Vector2.from_angle(j) * 8.0, 25.0)
			if st:
				return Vector3(st.p.x, map.generator.surface_at(st.p), st.p.y)
		"peg":
			var found := []
			for id: int in [map.village().hearth_cell] + Array(map.generator.cells[map.village().hearth_cell].neighbors):
				for p: Vector3 in level.spots.free_spots(id):
					if level.spots._offered(id, p):
						found.append(p)
			if i < found.size():
				var p: Vector3 = found[i]
				return Vector3(p.x, map.generator.surface_at(Vector2(p.x, p.y)) + 0.3, p.y)
	return Vector3.INF


func _box_mid(b: PlacedBuilding) -> Vector3:
	return b.node.global_position + Vector3.UP * b.local_box.get_center().y * b.node.scale.y


## (UnitPicking works on the screen; back to a point there.)
func _mid(s: Sprite3D) -> Vector3:
	var r := UnitPicking.screen_rect(s, level.rig.camera)
	if r.size == Vector2.ZERO:
		return s.global_position
	return level.rig.camera.project_position(r.get_center(), level.rig.camera.global_position.distance_to(s.global_position))


func _at(where: String) -> Vector2:
	if not where.contains(":") and where.contains(","):
		return Vector2(float(where.get_slice(",", 0)), float(where.get_slice(",", 1)))
	var kind := where.get_slice(":", 0)
	var what := where.substr(kind.length() + 1).replace("_", " ")
	if kind in ["btn", "tip", "text", "field"]:
		for c in _controls():
			var hit := false
			match kind:
				"btn":
					hit = c is Button and (c as Button).text == what
				"tip":
					hit = c.tooltip_text.contains(what)
				"text":
					hit = (c is Label and (c as Label).text.contains(what)) or (c is Button and (c as Button).text.contains(what))
				"field":
					hit = c is LineEdit and (what == "" or (c as LineEdit).placeholder_text.contains(what))
			if hit:
				return c.get_global_rect().get_center()
		return Vector2.INF
	if level == null:
		return Vector2.INF
	if kind == "ring":
		var i := _ring().find(what.replace(" ", "_"))
		return level.zone_ring._buttons[i].get_global_rect().get_center() if i >= 0 else Vector2.INF
	var g := _ground(where)
	return level.rig.camera.unproject_position(g) if g.is_finite() else Vector2.INF


## The buildings of the open ring, in its buttons' order.
func _ring() -> Array:
	var con := level.world_input
	if not level.zone_ring.is_open():
		return []
	var all := level.zones.options(con.ring_cell) if con.ring_spot == BuildSpots.NONE else level.zones.options_at(con.ring_cell, con.ring_spot)
	return all.filter(func(o: Dictionary) -> bool:
		return o.id != "" and (o.ok or o.get("needs_people", false) or o.get("far", false) or o.get("full", false))) \
		.map(func(o: Dictionary) -> String: return o.id)


# --- what is on screen --------------------------------------------------

func _shoot(what: String) -> void:
	RenderingServer.force_draw(false) # (a covered window draws nothing by itself)
	var img := get_viewport().get_texture().get_image()
	if not args.has("no-cursor"):
		for i in 9: # (where the cursor is)
			for k in i + 1:
				var p := Vector2i(mouse) + Vector2i(k, i)
				if Rect2i(Vector2i.ZERO, img.get_size()).has_point(p):
					img.set_pixelv(p, Color.BLACK if k == 0 or k == i or i == 8 else Color.WHITE)
	var path := dir.path_join("%s_%s.png" % [who, what])
	img.save_png(path)
	print("HANDS shot %s %s" % [path, img.get_size()])


## All words on screen with their places; and which of them lie over each
## other, out of the picture or do not fit.
func _texts() -> void:
	var view := get_viewport().get_visible_rect()
	var seen: Array = []
	for c in _controls():
		var t := ""
		if c is Label or c is Button or c is LineEdit:
			t = c.text
		elif c is RichTextLabel:
			t = c.get_parsed_text()
		if t.strip_edges() == "" or c.modulate.a < 0.05:
			continue
		var r := c.get_global_rect()
		seen.append([t, r, c])
		var flag := "" if view.encloses(r) else "  <-- OUT OF THE PICTURE"
		if c is Label and (c.clip_text or c.text_overrun_behavior != 0):
			flag += "  (may be cut)"
		_say("'%s' %s%s" % [t.replace("\n", "/").left(90), Rect2i(r), flag])
	for i in seen.size():
		for k in i:
			var a: Rect2 = seen[i][1]
			var b: Rect2 = seen[k][1]
			var over := a.intersection(b)
			if over.size.x > 2 and over.size.y > 3 and not seen[i][2].is_ancestor_of(seen[k][2]) and not seen[k][2].is_ancestor_of(seen[i][2]):
				_say("OVERLAP '%s' x '%s' by %s" % [seen[k][0].left(40), seen[i][0].left(40), over.size])


func _state() -> void:
	var out := {"scene": get_tree().current_scene.scene_file_path.get_file(), "cursor": PixelCursor.shown(), "mouse": mouse}
	if level:
		var con := level.world_input
		out.merge({"speed": Engine.time_scale, "paused": get_tree().paused, "running": Net.running,
			"lord_selected": level.player.selected, "men_selected": level.map.spearmen().selection(),
			"hover": con.hover_unit.get("kind", ""), "tod": snappedf(level.day_night.time_of_day, 0.01),
			"lord": level.player.map_position().snappedf(0.1), "carries": level.player.cargo, "hp": level.player.health,
			"prompts": con.prompts._prompts.keys() if con.prompts else [], "ring": _ring(),
			"at_us": range(Net.starts).map(func(k: int) -> int: return level.neighbours.attackers(k)),
			"fps": Engine.get_frames_per_second()})
	_say(JSON.stringify(out))
