extends Node
## Test: one game after the other in one program run (the other player: a
## net_fake.gd), left in different ways and moments; then a map for one.
##   tools/mplab.py --players 1 --no-lobby --time 300 --script tools/tests/net_again.gd --grep '^A '

const Fake := preload("res://tools/tests/net_fake.gd")
var tree: SceneTree
var f: Node


func _ready() -> void:
	if get_parent() != get_node("/root/Net"):
		return
	tree = get_tree()
	process_mode = PROCESS_MODE_ALWAYS
	f = Fake.make(tree, "Eve", Net.port)
	f.starting.connect(func() -> void: f.loaded(1))
	await wait(1.0)
	left("at the beginning")
	# 1: hosting, left by the menu at 8x. 2: a guest, left paused. 3: hosting, the
	# other goes first. 4: a guest, the host goes, then the menu. 5: left while waiting.
	for i: int in ([4] if Level.user_args().has("waiting") else range(5)):
		var hosting: bool = i % 2 == 0
		var lob := tree.current_scene as Lobby
		if hosting:
			lob._host()
			f.join("127.0.0.1")
			await until(func() -> bool: return Net.players.size() == 2)
			if i == 4:
				for c in f.starting.get_connections():
					f.starting.disconnect(c.callable) # (he never has his map)
			Net.start(20 + i)
		else:
			f.host()
			lob._join("127.0.0.1")
			await until(func() -> bool: return f.players.size() == 2 and Net.active())
			await wait(0.2)
			f.start(20 + i)
		await until(func() -> bool: return tree.current_scene is MultiplayerLevel and (Net.running or i == 4), 60.0)
		await wait(2.0)
		var level := tree.current_scene as MultiplayerLevel
		print("A game %d: slot %d running %s seed %s (map %d) paused %s people %d" % [i + 1, Net.my_slot, Net.running, Net.seed_,
			level.map.settings.world_seed, tree.paused, level.map.villagers().population()])
		match i:
			0:
				level.set_game_speed(8.0)
				await wait(4.0)
			1:
				level.set_game_speed(4.0)
				f.tell(&"speed", [0.0])
				await wait(1.0)
				print("A   the host's pause: speed %s paused %s" % [Engine.time_scale, tree.paused])
			2:
				f.leave()
				await until(func() -> bool: return Net.players.size() == 1)
				await wait(1.0)
				print("A   the other left: active %s players %s mirror %s says %s" % [Net.active(), Net.players.keys(), level.map.monsters().mirror, says(level)])
			3:
				f.tell(&"speed", [0.0])
				await wait(0.5)
				f.leave()
				await until(func() -> bool: return not Net.active())
				await wait(1.0)
				print("A   the host left (his pause on): active %s speed %s paused %s mirror %s says %s" % [Net.active(), Engine.time_scale, tree.paused, level.map.monsters().mirror, says(level)])
			4:
				print("A   waits for %s: clock %.4f" % [Net.waiting_for(), level.day_night.time_of_day])
				await wait(2.0)
				var t0: float = level.day_night.time_of_day
				print("A   2 s later clock %.4f paused %s" % [t0, tree.paused])
				for down in [true, false]:
					var k := InputEventKey.new()
					k.keycode = KEY_ESCAPE
					k.physical_keycode = KEY_ESCAPE
					k.pressed = down
					Input.parse_input_event(k)
				await wait(0.5)
				print("A   the Esc key while waiting: menu open %s, paused %s" % [level.pause_menu.is_open(), tree.paused])
				var out := level.game_hud._wait.find_children("*", "Button", true, false)
				print("A   a way out while waiting: %s" % [out.map(func(b: Button) -> String: return b.text)])
				if not out.is_empty():
					level = null
					var b: Button = out[0]
					var at := b.get_viewport().get_screen_transform() * b.get_global_rect().get_center()
					for down in [true, false]:
						var m := InputEventMouseButton.new()
						m.button_index = MOUSE_BUTTON_LEFT
						m.pressed = down
						m.position = at
						m.global_position = at
						Input.parse_input_event(m)
					var gone := await until(func() -> bool: return not tree.current_scene is Level, 20.0)
					print("A   clicked it: out of the game %s, active %s" % [gone, Net.active()])
					continue
				if not level.pause_menu.is_open():
					level.pause_menu.open()
				await wait(3.0)
				print("A   Esc menu opened while waiting: paused %s, clock %.4f" % [tree.paused, level.day_night.time_of_day])
				level.pause_menu.close()
				await wait(3.0)
				print("A   and closed: paused %s, clock %.4f; still waiting: %s" % [tree.paused, level.day_night.time_of_day, not Net.running])
		level = null
		Campaign.open_book()
		await until(func() -> bool: return tree.current_scene != null and tree.current_scene.name != "Lobby" and not tree.current_scene is Level, 30.0)
		await wait(1.0)
		f.leave()
		left("in the Chronicle after game %d (%s)" % [i + 1, tree.current_scene.name])
		Campaign.open("res://scenes/lobby.tscn")
		await until(func() -> bool: return tree.current_scene is Lobby, 30.0)
		await wait(1.0)
		left("in the lobby")
	Campaign.open("res://scenes/levels/sandbox.tscn")
	await until(func() -> bool: return tree.current_scene is Sandbox, 60.0)
	await wait(3.0)
	var s := tree.current_scene as Sandbox
	print("A sandbox: seed %d args %s starts %d can_rush %s paused %s mirror %s people %d speed %s, script %s" % [s.map.settings.world_seed, s.args,
		s.map.settings.player_starts, s.day_night.can_rush, tree.paused, s.map.monsters().mirror, s.map.villagers().population(), Engine.time_scale, s.get_script().resource_path])
	left("in the sandbox")
	Campaign.open_book()
	await until(func() -> bool: return tree.current_scene != null and not tree.current_scene is Level, 30.0)
	await wait(1.0)
	left("at the end")
	print("A DONE")
	tree.quit()


func says(level: MultiplayerLevel) -> Array:
	return level.game_hud._lines.get_children().map(func(p: Node) -> String: return (p.get_child(0) as Label).text)


func left(when: String) -> void:
	print("A %s: active %s playing %s running %s players %d starts %d | speed %s paused %s next_args %s | nodes %d orphans %d objects %d resources %d mem %d MB | Net listeners %d" % [when,
		Net.active(), Net.playing, Net.running, Net.players.size(), Net.starts, Engine.time_scale, tree.paused, Level.next_args,
		Performance.get_monitor(Performance.OBJECT_NODE_COUNT), Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT),
		Performance.get_monitor(Performance.OBJECT_COUNT), Performance.get_monitor(Performance.OBJECT_RESOURCE_COUNT),
		Performance.get_monitor(Performance.MEMORY_STATIC) / 1048576.0,
		Net.told.get_connections().size() + Net.closed.get_connections().size() + Net.left.get_connections().size() + Net.players_changed.get_connections().size() + Net.go.get_connections().size()])


func wait(s: float) -> void:
	await tree.create_timer(s, true, false, true).timeout


func until(c: Callable, s := 10.0) -> bool:
	var t := Time.get_ticks_msec()
	while not c.call():
		if Time.get_ticks_msec() - t > s * 1000.0:
			print("A (waited %d s in vain)" % s)
			return false
		await tree.process_frame
	return true
