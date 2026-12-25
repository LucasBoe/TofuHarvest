extends Node
## Test: the lobby, with the other players inside the same program (net_fake.gd).
##   tools/mplab.py --players 1 --no-lobby --time 150 --script tools/tests/net_lobby.gd --grep '^LOBBY' [-- --only=names]
## Prints "LOBBY ok|WRONG|info <case>: ...".

const Fake := preload("res://tools/tests/net_fake.gd")
var tree: SceneTree
var args := Level.user_args()


func _ready() -> void:
	if get_parent() != get_node("/root/Net"):
		return
	tree = get_tree()
	process_mode = PROCESS_MODE_ALWAYS
	await wait(1.0)
	for c: String in ["join", "names", "versions", "addresses", "port", "finding", "broken", "leaving", "race", "hello"]:
		if not args.has("only") or c in String(args.only).split(","):
			say("info", c, "-----")
			await call("case_" + c)
			Net.leave()
			await wait(0.3)
	say("info", "end", "nodes %d orphans %d" % [Performance.get_monitor(Performance.OBJECT_NODE_COUNT), Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT)])
	tree.quit()


func say(how: String, c: String, text: String) -> void:
	print("LOBBY %s %s: %s" % [how, c, text])


func check(ok: bool, c: String, text: String) -> void:
	say("ok" if ok else "WRONG", c, text)


func wait(s: float) -> void:
	await tree.create_timer(s, true, false, true).timeout


func until(f: Callable, s := 10.0) -> bool:
	var t := Time.get_ticks_msec()
	while not f.call():
		if Time.get_ticks_msec() - t > s * 1000.0:
			return false
		await tree.process_frame
	return true


func lobby() -> Lobby:
	return tree.current_scene as Lobby


## What is written on the lobby's page.
func page() -> String:
	var out := PackedStringArray()
	var todo: Array = [lobby()]
	while not todo.is_empty():
		var n: Node = todo.pop_front()
		if n is Label and n.is_visible_in_tree() and n.text != "":
			out.append(n.text)
		elif n is Button and n.is_visible_in_tree():
			out.append("[%s%s]" % [n.text, " off" if n.disabled else ""])
		todo = n.get_children() + todo
	return " | ".join(out)


func names(n: Node) -> Array:
	var s: Array = n.players.keys()
	s.sort()
	return s.map(func(k: int) -> String: return "%d %s" % [k, n.players[k].name])


func fake(who: String, address := "127.0.0.1", quiet := false) -> Node:
	var f: Node = Fake.make(tree, who, Net.port, quiet)
	f.join(address)
	return f


func case_join() -> void:
	lobby()._host()
	say("info", "join", page())
	check(Net.hosting(), "join", "hosting, addresses %s" % Net.my_addresses())
	var lan: Array = Array(Net.my_addresses())
	var a := fake("Bo")
	check(await until(func() -> bool: return a.active()), "join", "by 127.0.0.1: %s" % [names(a)])
	var b := fake("Cy", lan[0] if not lan.is_empty() else "localhost")
	check(await until(func() -> bool: return b.active()), "join", "by the LAN address %s: %s" % [lan, names(b)])
	var c := fake("Di", "localhost")
	check(await until(func() -> bool: return c.active()), "join", "by name localhost: %s" % [names(c)])
	await wait(0.3)
	check(names(Net) == names(a) and names(a) == names(b) and names(b) == names(c), "join", "all know the same: %s" % [names(a)])
	say("info", "join", page())
	var t := Time.get_ticks_msec()
	var e := fake("Fifth")
	await until(func() -> bool: return e.active() or e.heard("closed"), 12.0)
	say("info", "join", "a fifth: slot %d, after %.1f s: %s" % [e.my_slot, (Time.get_ticks_msec() - t) / 1000.0, e.log_])
	check(Net.players.size() == 4, "join", "still four")
	Net.start(5)
	check(not lobby()._start_at and Net.playing, "join", "started")
	for f in [a, b, c, e]:
		f.gone()
	await until(func() -> bool: return tree.current_scene is MultiplayerLevel, 60.0)
	await wait(2.0)
	say("info", "join", "in the map alone, players %s" % [names(Net)])
	var late := fake("Late")
	t = Time.get_ticks_msec()
	await until(func() -> bool: return late.active() or late.heard("closed"), 12.0)
	say("info", "join", "into a running game, after %.1f s: %s" % [(Time.get_ticks_msec() - t) / 1000.0, late.log_])
	late.gone()
	Campaign.open("res://scenes/lobby.tscn")
	check(await until(func() -> bool: return tree.current_scene is Lobby, 30.0), "join", "back in the lobby")


func case_names() -> void:
	var long := "x".repeat(200)
	for t: Array in [["Player", "Player"], ["", ""], ["   ", "   "], [long, long], ["[b]Bo[/b]", "Bo"], ["🦊🔥👨‍👩‍👧‍👦🏴", "🇩🇪🇩🇪"],
			["a\nb\tc\u0001", "a\u007fb"], ["\u200b\u200b", "\u202eevil"], ["\u0300".repeat(40), "Z\u0334\u0335\u0336\u0337\u0338\u0321\u0322\u0327\u0328\u0301\u0302\u0303\u0304\u0305"], ["Ada", "Ada 2"], ["Ada", "ada"]]:
		Net.my_name = Net.clean_name(t[0]) if Net.clean_name(t[0]) != "" else "Player"
		lobby()._host()
		var a := fake(t[0])
		await until(func() -> bool: return a.active(), 3.0)
		var b := fake(t[1])
		await until(func() -> bool: return b.active(), 3.0)
		await wait(0.1)
		var n := Net.players.values().map(func(p: Dictionary) -> String: return p.name)
		var seen := n.map(func(x: String) -> String: return x.to_ascii_buffer().get_string_from_ascii() if false else x.c_escape() + " (%d)" % x.length())
		var blank := n.filter(func(x: String) -> bool:
			return ThemeDB.fallback_font.get_string_size(x).x < 3.0)
		var one: Array = [n[0], n[1], n[2] if n.size() > 2 else null]
		check(n.size() == 3 and one[0] != one[1] and one[1] != one[2] and one[0] != one[2] and blank.is_empty(), "names",
			"%s -> %s, widths %s" % [[t[0].left(20).c_escape(), t[1].left(20).c_escape()], seen,
			n.map(func(x: String) -> int: return lobby().get_theme_default_font().get_string_size(x).x)])
		a.gone()
		b.gone()
		Net.leave()
		lobby()._show_entry()
		await wait(0.1)


func case_versions() -> void:
	lobby()._host()
	var a := fake("Old", "127.0.0.1", true)
	await until(func() -> bool: return a.heard("connected") != null)
	a._hello.rpc_id(1, 0, "Old")
	check(await until(func() -> bool: return a.heard("closed") != null, 5.0), "versions", "%s" % [a.log_])
	check(Net.players.size() == 1, "versions", "host has %s" % [names(Net)])
	a.gone()
	# One who never says who he is: does he hold a place, and for how long?
	var q := []
	for i in 3:
		q.append(fake("Mute", "127.0.0.1", true))
	await wait(1.0)
	var c := fake("Real")
	await until(func() -> bool: return c.active() or c.heard("closed") != null, 12.0)
	say("info", "versions", "three connected that never said hello; a real one then: slot %d %s" % [c.my_slot, c.log_])
	for f in q + [c]:
		f.gone()
	# A game of another version in the list.
	Net.leave()
	lobby()._show_entry()
	Net._heard((Net.ANSWER + JSON.stringify({"name": "New", "players": 1, "playing": false, "version": Net.VERSION + 1})).to_utf8_buffer(), "192.168.77.1")
	say("info", "versions", "a game of another version answers: " + page())


func case_addresses() -> void:
	lobby()._show_entry()
	for a: String in ["", "  ", "abc", "no such host", "999.1.1.1", "1.2.3", "127.0.0.1:24570", " 127.0.0.1 ", "10.255.255.1", "255.255.255.255", "::1", "nohost.invalid", "http://192.168.0.1/", "127.0.0.1"]:
		var why := []
		var note := func(w: String) -> void: why.append(w)
		Net.closed.connect(note)
		var t := Time.get_ticks_msec()
		lobby()._join(a)
		var block := Time.get_ticks_msec() - t
		var said := lobby()._status.text
		await until(func() -> bool: return not why.is_empty() or said != "Joining ...", 12.0)
		say("info", "addresses", "'%s': blocked %d ms, at once '%s', after %.1f s '%s'" % [a, block, said, (Time.get_ticks_msec() - t) / 1000.0, lobby()._status.text])
		Net.closed.disconnect(note)
		await wait(0.1)


func case_port() -> void:
	var s := PacketPeerUDP.new()
	check(s.bind(Net.port) == OK, "port", "the port is taken by another program")
	lobby()._host()
	check(not Net.active() and lobby()._status.text != "", "port", "'%s', active %s" % [lobby()._status.text, Net.active()])
	s.close()
	lobby()._host()
	check(Net.active(), "port", "free again: hosts")
	Net.leave()
	s.bind(Net._find_port())
	lobby()._host()
	say("info", "port", "only the finding port taken: active %s, says '%s', page %s" % [Net.active(), lobby()._status.text, page()])
	s.close()
	Net.leave()
	# Two hosts of ours on one computer.
	var f: Node = Fake.make(tree, "First", Net.port)
	f.host()
	lobby()._host()
	check(not Net.active(), "port", "a second on the same computer: '%s'" % lobby()._status.text)
	f.gone()


func case_finding() -> void:
	var f: Node = Fake.make(tree, "First", Net.port)
	f.host()
	lobby()._show_entry()
	await wait(2.5)
	say("info", "finding", page())
	check(lobby()._found.size() == 1, "finding", "one game seen, at %s" % [lobby()._found.keys()])
	for i in 6:
		Net._heard((Net.ANSWER + JSON.stringify({"name": "Player", "players": 1 + i % 4, "playing": i == 2, "version": Net.VERSION})).to_utf8_buffer(), "192.168.77.%d" % i)
	say("info", "finding", "more hosts, all called alike: " + page())
	var t := Time.get_ticks_msec()
	f.gone()
	await until(func() -> bool: return lobby()._found.is_empty(), 10.0)
	check(lobby()._found.is_empty(), "finding", "gone from the list after %.1f s: %s" % [(Time.get_ticks_msec() - t) / 1000.0, page()])
	f = Fake.make(tree, "First", Net.port)
	f.host()
	await until(func() -> bool: return not lobby()._found.is_empty(), 5.0)
	lobby()._join(lobby()._found.keys()[0])
	check(await until(func() -> bool: return Net.active(), 5.0), "finding", "joined from the list: " + page())
	f.gone()
	check(await until(func() -> bool: return not Net.active(), 5.0), "finding", "the host left: " + page())
	# The real host's room full, seen from outside.
	f = Fake.make(tree, "Full", Net.port)
	f.host()
	for i in 3:
		f.players[i + 1] = {"peer": 100 + i, "name": "x", "slot": i + 1}
	await wait(2.0)
	say("info", "finding", "a full one: " + page())
	f.gone()


func case_broken() -> void:
	# At the host's finding port.
	lobby()._host()
	var s := PacketPeerUDP.new()
	s.set_broadcast_enabled(true)
	s.set_dest_address("127.0.0.1", Net._find_port())
	for i in 300:
		s.put_packet(junk(i))
	s.put_packet(Net.CALL.to_utf8_buffer())
	await wait(0.5)
	var n := s.get_available_packet_count()
	check(n == 1, "broken", "300 broken calls and a good one: %d answers" % n)
	# At the game's port.
	s.set_dest_address("127.0.0.1", Net.port)
	for i in 300:
		s.put_packet(junk(i))
	var a := fake("Bo")
	check(await until(func() -> bool: return a.active()), "broken", "300 broken packets at the game's port, then one joins")
	a.gone()
	# Answers to one who looks.
	Net.leave()
	lobby()._show_entry()
	var t := Time.get_ticks_msec()
	var texts := ["", "{", "[]", "null", "5", "{\"version\":1}", "{\"version\":\"1\"}", "{\"version\":{},\"name\":[]}", "{\"version\":[1]}", "{\"version\":null}",
		"{\"version\":1,\"name\":{\"a\":1},\"players\":\"x\",\"playing\":\"yes\"}", "{\"version\":1,\"players\":{},\"playing\":1}", "{\"version\":1,\"players\":[1]}",
		"{\"version\":1,\"playing\":[1]}", "{\"version\":1,\"players\":1e300}", "{\"version\":1,\"players\":-5,\"name\":\"\"}", "[".repeat(400), "{\"version\":1,\"name\":\"\u202e[b]\"}"]
	for i in texts.size():
		Net._heard((Net.ANSWER + texts[i]).to_utf8_buffer(), "10.0.0.%d" % i)
	for i in 300:
		Net._heard(Net.ANSWER.to_utf8_buffer() + junk(i), "10.0.1.%d" % (i % 250))
	say("info", "broken", "answers: %d ms; %s" % [Time.get_ticks_msec() - t, page()])
	for i in 200:
		Net._heard((Net.ANSWER + JSON.stringify({"version": 1, "name": "g%d" % i})).to_utf8_buffer(), "10.1.%d.%d" % [i / 250, i % 250])
	say("info", "broken", "200 games answer: %d ms, listed %d, page wants height %d" % [Time.get_ticks_msec() - t, lobby()._found.size(), lobby()._pages.get_combined_minimum_size().y])
	await wait(4.0)
	check(lobby()._found.is_empty(), "broken", "all gone again")
	s.close()


func junk(i: int) -> PackedByteArray:
	var b := PackedByteArray()
	seed(i)
	b.resize([0, 1, 13, 64, 65, 200, 1400][i % 7])
	for k in b.size():
		b[k] = randi() & 255
	return b


func case_leaving() -> void:
	lobby()._host()
	var a := fake("Bo")
	await until(func() -> bool: return a.active())
	var b := fake("Cy")
	await until(func() -> bool: return b.active())
	var t := Time.get_ticks_msec()
	a.leave()
	check(await until(func() -> bool: return Net.players.size() == 2, 5.0), "leaving", "Bo left, noticed after %d ms: %s, Cy sees %s" % [Time.get_ticks_msec() - t, names(Net), names(b)])
	await wait(0.2)
	say("info", "leaving", "gap: %s | %s" % [names(b), page()])
	for i in 5:
		a.join("127.0.0.1")
		if not await until(func() -> bool: return a.active(), 5.0):
			check(false, "leaving", "Bo could not come back (%d)" % i)
		a.leave()
		await wait(0.05)
	a.join("127.0.0.1")
	check(await until(func() -> bool: return a.active(), 5.0), "leaving", "Bo came back six times: %s" % [names(a)])
	a.leave()
	await until(func() -> bool: return Net.players.size() == 2, 5.0)
	# The host goes, and is back.
	t = Time.get_ticks_msec()
	Net.leave()
	check(await until(func() -> bool: return b.heard("closed") != null, 5.0), "leaving", "the host left the lobby: Cy hears %s after %d ms" % [b.log_.back(), Time.get_ticks_msec() - t])
	lobby()._host()
	check(Net.active(), "leaving", "hosts again at once: %s" % page())
	b.join("127.0.0.1")
	check(await until(func() -> bool: return b.active(), 5.0), "leaving", "Cy joins again")
	# Start with a gap (Bo's place free, Cy and Di behind it).
	b.leave()
	await until(func() -> bool: return Net.players.size() == 1, 5.0)
	a.join("127.0.0.1")
	await until(func() -> bool: return a.active(), 5.0)
	b.join("127.0.0.1")
	await until(func() -> bool: return b.active(), 5.0)
	var c := fake("Di")
	await until(func() -> bool: return c.active(), 5.0)
	a.leave()
	await until(func() -> bool: return Net.players.size() == 3, 5.0)
	say("info", "leaving", "before the start: %s" % [names(Net)])
	started_ok(await go_and_see([b, c]), "leaving", [b, c])
	a.gone()
	b.gone()
	c.gone()
	await back()


## The host starts; the others' slots once they have heard.
func go_and_see(them: Array) -> bool:
	Net.start(7)
	return await until(func() -> bool: return them.all(func(f: Node) -> bool: return f.heard("starting") != null), 3.0)


func started_ok(heard: bool, c: String, them: Array) -> void:
	var slots := [Net.my_slot] + them.map(func(f: Node) -> int: return f.my_slot)
	var want := range(slots.size())
	var s := slots.duplicate()
	s.sort()
	check(heard and s == want and Net.players.size() == slots.size(), c, "start: slots %s, players %s, starts %d" % [slots, names(Net), Net.starts])


func back() -> void:
	# (The map comes; then out of it again.)
	if Net.playing or not tree.current_scene is Lobby:
		await until(func() -> bool: return tree.current_scene is MultiplayerLevel, 60.0)
		await wait(0.5)
		Campaign.open("res://scenes/lobby.tscn")
		await until(func() -> bool: return tree.current_scene is Lobby, 30.0)
		await wait(0.5)


func case_race() -> void:
	# Someone arrives in the very moment of the start: after k frames of his joining.
	for k in [1, 2, 3, 4, 5, 6]:
		lobby()._host()
		var a := fake("Bo")
		await until(func() -> bool: return a.active())
		var b := fake("Cy")
		var how := ""
		match k:
			1: # connected, his hello not yet read
				await until(func() -> bool: return Net.multiplayer.get_peers().size() == 2, 5.0)
				how = "start as Cy is connected, before his hello"
			2:
				await until(func() -> bool: return Net.players.size() == 3, 5.0)
				how = "start the frame Cy is in"
			3:
				how = "start as Cy only begins to connect"
			4:
				await until(func() -> bool: return b.active(), 5.0)
				b.leave()
				how = "start the frame Cy leaves"
			5:
				await until(func() -> bool: return b.active(), 5.0)
				b.leave()
				await tree.process_frame
				how = "start a frame after Cy leaves"
			6:
				await until(func() -> bool: return b.active(), 5.0)
				a.leave()
				how = "start the frame Bo (slot 1) leaves"
		Net.start(9)
		await wait(1.0)
		say("info", "race", "%s: host's players %s starts %d; Bo slot %d %s; Cy slot %d %s" % [how, names(Net), Net.starts,
			a.my_slot, a.log_.map(func(l: Array) -> Array: return l.slice(1)), b.my_slot, b.log_.map(func(l: Array) -> Array: return l.slice(1))])
		if not a.playing or Net.players.values().all(func(p: Dictionary) -> bool: return p.name != "Bo"):
			pass
		if a.playing:
			a.loaded(1)
		if b.playing:
			b.loaded(1)
		await until(func() -> bool: return tree.current_scene is MultiplayerLevel, 60.0)
		var ran := await until(func() -> bool: return Net.running or not Net.active(), 5.0)
		check(ran, "race", "%s: the game begins (running %s); waits for %s" % [how, Net.running, Net.waiting_for()])
		if Net.running:
			# Do words of one who is no player reach anyone?
			var was: int = b.tells.size()
			Net.tell(&"speed", [2.0])
			await wait(0.3)
			say("info", "race", "%s: Cy (slot %d) hears the game: %s" % [how, b.my_slot, b.tells.size() > was])
		a.gone()
		b.gone()
		await back()


func case_hello() -> void:
	lobby()._host()
	var a := fake("Bo")
	await until(func() -> bool: return a.active())
	for i in 5:
		a._hello.rpc_id(1, 1, "Bo again")
	await wait(0.5)
	check(Net.players.size() == 2 and a.active(), "hello", "one says hello six times: %s" % [names(Net)])
	a.leave()
	await wait(0.5)
	check(Net.players.size() == 1, "hello", "he left: %s" % [names(Net)])
	a.join("127.0.0.1")
	await until(func() -> bool: return a.active())
	# Things only the host may say, or out of their time.
	a._refused.rpc_id(1, "x")
	a._roster.rpc_id(1, {})
	a._start.rpc_id(1, 1, {})
	a._go.rpc_id(1, true)
	a._loaded.rpc_id(1, 5)
	a._tell.rpc_id(1, 0, PackedByteArray([1, 2, 3]), 0)
	a._stream.rpc_id(1, 1, PackedByteArray([1, 2]))
	a.rpc_id(1, &"_hello", "x", 5)
	a.rpc_id(1, &"_hello")
	a.rpc_id(1, &"_hello", 1, "Twice")
	await wait(0.5)
	check(Net.active() and not Net.playing and Net.players.size() == 2, "hello", "a guest gives the host's orders: %s, playing %s" % [names(Net), Net.playing])
	a.gone()
