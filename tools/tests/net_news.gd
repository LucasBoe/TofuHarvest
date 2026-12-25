extends SceneTree
## Test: two players' NewsLines over a simulated line that loses, delays and
## reorders packets. No network and no game, in simulated time (a few seconds):
##   Godot --headless --path . --script res://tools/tests/net_news.gd [-- <seed>]
## Each line of the table: how much was told, the worst delay, and how much went
## over the line for each byte told. Every message must come once, in order and
## unchanged. Then broken pieces. Ends with "NEWS all well" or "NEWS n WRONG".

const Line := preload("res://scripts/net/news_line.gd")
## name, lost %, there and back ms, give or take ms, a frame of each side ms,
## one side hangs so long (ms), a big message every so many
const CASES := [
	["good line", 0.0, 2, 0, [16, 16], 0, 200],
	["poor Wi-Fi", 2.0, 60, 40, [16, 16], 0, 200],
	["bad Wi-Fi", 10.0, 150, 80, [16, 16], 0, 200],
	["hardly a line", 40.0, 150, 80, [16, 33], 0, 400],
	["one hangs for 8 s", 2.0, 60, 40, [16, 16], 8000, 200],
	["slow computers", 2.0, 60, 40, [250, 120], 0, 200],
	["only big ones", 5.0, 60, 40, [16, 16], 0, 1],
]
const SECS := 60
var wrong := 0


func _init() -> void:
	var args := OS.get_cmdline_user_args()
	seed(int(args[0]) if args.size() > 0 else 1)
	for c: Array in CASES:
		run(c)
	broken_pieces()
	print("NEWS all well" if wrong == 0 else "NEWS %d WRONG" % wrong)
	quit(1 if wrong else 0)


func check(ok: bool, what: String) -> void:
	if not ok:
		wrong += 1
		print("NEWS WRONG ", what)


func run(c: Array) -> void:
	var line := [Line.new(), Line.new()]
	var told := [[], []] # [hash of the message, when]
	var come := [0, 0] # (of the other's)
	var under := [] # [when it is there, to whom, piece, the how manieth]
	var pieces := 0
	var next_word := [0, 0]
	var next_frame := [0, 7]
	var worst := 0
	var bytes_told := 0
	var bytes_sent := 0
	var ends := SECS * 1000
	var now := 0
	while now < ends + 30000:
		now += 1
		if now > ends and line[0].all_come() and line[1].all_come():
			break
		for i in 2:
			if now < next_frame[i] or (i == 1 and c[5] > 0 and now > 20000 and now < 20000 + c[5]):
				continue
			next_frame[i] = now + c[4][i]
			# What has come in the meantime.
			var still := []
			var here := []
			for u: Array in under:
				(here if u[1] == i and u[0] <= now else still).append(u)
			under = still
			here.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0] or (a[0] == b[0] and a[3] < b[3]))
			for u: Array in here:
				var p: Array = u[2]
				for message: PackedByteArray in line[i].hear(p[0], p[1], p[2], now):
					var n: int = come[i]
					come[i] += 1
					if n >= told[1 - i].size() or told[1 - i][n][0] != hash(message):
						check(false, "%s: message %d is not what was told" % [c[0], n])
						return
					worst = maxi(worst, now - int(told[1 - i][n][1]))
			# What there is to tell.
			while now >= next_word[i] and now < ends:
				next_word[i] += randi_range(5, 120) * (20 if c[6] == 1 else 1)
				var message := PackedByteArray()
				message.resize(randi_range(5000, 60000) if randi() % int(c[6]) == 0 else randi_range(0, 200))
				for k in range(0, message.size(), 97):
					message[k] = randi() & 255
				line[i].tell(message)
				told[i].append([hash(message), now])
				bytes_told += message.size()
			for p: Array in line[i].due(now):
				bytes_sent += (p[1] as PackedByteArray).size() + 60 # (what goes round it: about)
				check((p[1] as PackedByteArray).size() <= Line.PIECE, "%s: too big a piece" % c[0])
				pieces += 1
				if randf() * 100.0 >= c[1]:
					under.append([now + maxi((c[2] + randi_range(-c[3], c[3])) / 2, 0), 1 - i, p, pieces])
	check(come[0] == told[1].size() and come[1] == told[0].size(), "%s: %d of %d and %d of %d messages have come" % [c[0], come[0], told[1].size(), come[1], told[0].size()])
	print("NEWS %-18s %5d messages, %7d bytes; the latest came after %5.2f s; %.1f times the bytes went out" % [
		c[0], told[0].size() + told[1].size(), bytes_told, worst / 1000.0, bytes_sent / float(bytes_told)])


## Pieces no proper program sends: nothing may break, and a good line goes on.
func broken_pieces() -> void:
	var a := Line.new()
	var b := Line.new()
	var pass_on := func() -> int:
		var n := 0
		for i in 40:
			for p: Array in a.due(i * 16):
				n += b.hear(p[0], p[1], p[2], i * 16).size()
			for p: Array in b.due(i * 16):
				a.hear(p[0], p[1], p[2], i * 16)
		return n
	a.tell("one".to_utf8_buffer())
	check(pass_on.call() == 1, "a first message comes")
	for p: Array in [[-1, "x", 0], [1 << 62, "x", 0], [-(1 << 62), "x", -(1 << 62)], [0, "", 1 << 62], [0, "", -5], [2, "again", 7], [100, "a gap", 7]]:
		check(b.hear(p[0], (p[1] as String).to_utf8_buffer(), p[2], 0).is_empty(), "nothing comes of %s" % [p])
	a.tell(PackedByteArray())
	a.tell("two".to_utf8_buffer())
	check(pass_on.call() == 2, "an empty message and another come after broken pieces")
	check(not b.broken and a.all_come(), "the line is still good")
	var lie := PackedByteArray([255, 255, 255, 255, 1, 2, 3])
	check(b.hear(b._in_at, lie, 0, 0).is_empty() and b.broken, "a message of 4 GB: nobody listens any more")
	for i in 1000:
		var junk := PackedByteArray()
		junk.resize(randi_range(0, 1100))
		for k in junk.size():
			junk[k] = randi() & 255
		b.hear(randi_range(-10, 3000), junk, randi_range(-10, 3000), i)
	check(b._in.is_empty(), "and nothing piles up")
	var c := Line.new()
	for i in 20000:
		c.hear(i * 1000, PackedByteArray(range(256)), 0, i)
	check(c._in.size() <= 256 and c._early.size() <= Line.EARLY, "of pieces beyond a gap only so many are kept (%d)" % c._early.size())
