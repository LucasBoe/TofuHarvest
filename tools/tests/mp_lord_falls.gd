extends Node
## Test: Ada's lord falls by Bo's hall again and again. He comes to at home and
## stays there, also when a last blow is told late (Neighbours._hit_in).
##   tools/mplab.py --players 2 --seed 11 --time 100 --lag 40 --script tools/tests/mp_lord_falls.gd --grep '^LORD' -- --falls=6 --falls-speed=8
## "LORD ok ..." / "LORD WRONG ..." for each fall.

var args := Level.user_args()
var level: MultiplayerLevel
var fell := false
var late := 0


func _ready() -> void:
	process_mode = PROCESS_MODE_ALWAYS
	while true:
		await get_tree().process_frame
		var l := get_tree().current_scene as MultiplayerLevel
		if l != null and Net.running and l.neighbours != null:
			level = l
			break
	await _wait(1.5)
	if Net.my_slot != 0:
		Net.closed.connect(func(_why: String) -> void: get_tree().quit())
		return
	level.map.monsters().guarded = false
	var lord := level.player
	var home: Vector2 = lord.map_position()
	var hall: Vector2 = level.map.village().starts[1].center
	lord.fell.connect(func() -> void: fell = true)
	Net.told.connect(func(_slot: int, kind: StringName, d: Array) -> void:
		if kind == &"hit" and int(d[0]) == Neighbours.LORD and fell:
			late += 1)
	level.set_game_speed(float(args.get("falls-speed", "1")))
	for i in int(args.get("falls", "6")):
		fell = false
		late = 0
		lord.teleport(level.map.player_paths.walkable_position(hall + Vector2(4, 5)))
		lord.health = 10.0
		await _wait(0.6)
		var foe: Variant = level.neighbours._apart[1].foes.get(Neighbours.LORD)
		if foe:
			level.outlaws.lord_attack(foe)
		var t := Time.get_ticks_msec()
		while not fell and Time.get_ticks_msec() - t < 12000:
			await get_tree().process_frame
		if not fell:
			print("LORD note: no fall in 12 s (health %.0f)" % lord.health)
			continue
		await _wait(2.0)
		var off := lord.map_position().distance_to(home)
		var ok := level.outlaws.lord_target == null and off < 15.0
		print("LORD %s fall %d: %.1f m from home, after somebody: %s, blows told late: %d" % ["ok   " if ok else "WRONG", i + 1, off, level.outlaws.lord_target != null, late])
		level.outlaws.lord_stop()
	print("LORD end")
	await _wait(0.5)
	get_tree().quit()


func _wait(s: float) -> void:
	await get_tree().create_timer(s, true, false, true).timeout
