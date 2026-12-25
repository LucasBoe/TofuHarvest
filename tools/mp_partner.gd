extends Node
## Dev (a game with others, `-- --mp-partner=<file>`): a second player to try
## a game with. Everyone who has it gets four soldiers at the start and prints
## a line on how things stand every 10 s; the host (Claude) also settles by
## itself: buildings, a gift for player 1, a palisade. It strikes nobody unless
## told to. Orders, a line each, are read from <file><slot>:
##   build <kind> | walls | gift | arm [n] | ram | attack | siege | home | speed <n> | food <n> | quit

const ARMS := ["spear", "shield", "axe", "bow"]
## When the host does what (s after the start).
const PLAN := [[4, "build hut"], [8, "build storage"], [12, "build woodcamp"], [45, "gift"], [90, "walls"], [150, "build farm"]]

var level: MultiplayerLevel
var _t := 0.0
var _said := 0.0
var _looked := 0.0
var _plan := 0
var _armed := false
var _file: String = Level.user_args()["mp-partner"]


func _ready() -> void:
	process_mode = PROCESS_MODE_ALWAYS
	level = get_parent()


func _process(_d: float) -> void:
	if not Net.running:
		return
	_t += _d / maxf(Engine.time_scale, 0.01) if Engine.time_scale > 0.0 else 0.0
	if not _armed and _t > 2.0:
		_armed = true
		_do("arm 4")
	if Net.my_slot == 0 and _plan < PLAN.size() and _t > PLAN[_plan][0]:
		_plan += 1
		_do(PLAN[_plan - 1][1])
	if _t > _looked + 0.5:
		_looked = _t
		_read()
	if _t > _said + 10.0:
		_said = _t
		_status()


func _read() -> void:
	var path := _file + str(Net.my_slot)
	if not FileAccess.file_exists(path):
		return
	var lines := FileAccess.get_file_as_string(path).split("\n", false)
	DirAccess.remove_absolute(path)
	for l in lines:
		_do(l.strip_edges())


func _them() -> int:
	return 1 if Net.my_slot == 0 else 0


func _men() -> Array:
	var sp := level.map.spearmen()
	return range(sp.count()).filter(func(i: int) -> bool: return not sp.man(i).companion and not sp.man(i).down)


func _do(order: String) -> void:
	var w := order.split(" ", false)
	if w.is_empty():
		return
	var map := level.map
	var sp := map.spearmen()
	var home: Vector2 = map.village().center
	var hall: PlacedBuilding = map.village().starts[_them()].buildings[0]
	var said := "done"
	match w[0]:
		"build":
			said = "no room"
			var cell := map.village().hearth_cell
			for id: int in [cell] + Array(map.generator.cells[cell].neighbors):
				if level.construction.start(id, w[1]):
					said = "in %d" % id
					break
		"walls":
			map.palisades().add_cell(map.village().hearth_cell, 0)
		"gift":
			level.player.carry("wood", 3)
			level.player.walk_to(Storage.door(hall))
			level.neighbours._errand = {"slot": _them(), "wb": hall}
			level.neighbours._orders = level.player.walk_orders
		"arm":
			for i in int(w[1]) if w.size() > 1 else 4:
				sp.post(map.player_paths.walkable_position(home + Vector2(5.0, i * 1.5 - 2.0)), ARMS[i % ARMS.size()])
		"ram":
			level.dev_ram(home + Vector2(-7, 4))
			var r: Rams.Ram = level.rams.all.back()
			var n := sp.count()
			said = "taken %s" % level.rams.take(r, range(n - Rams.MEN, n))
			level.rams.ram_building(r, hall)
		"attack":
			var foes := level.outlaws._all.filter(func(o: Outlaws.Outlaw) -> bool:
				return o.far and o.slot == _them() and o.soldier and level.outlaws.targetable(o))
			said = "%d foes" % foes.size()
			if not foes.is_empty():
				var men := _men()
				for k in men.size():
					sp.attack(men[k], foes[k % foes.size()])
		"siege":
			sp.batter(_men(), hall)
		"home":
			sp.send(_men(), home + Vector2(5, 0))
			level.player.walk_to(home)
		"speed":
			level.set_game_speed(float(w[1]))
		"food": # (so much in the stock)
			while map.economy.amount("food") > int(w[1]) and map.villagers()._take_one("food", home, ""):
				pass
			said = "%d left" % map.economy.amount("food")
		"quit":
			get_tree().quit()
		_:
			said = "?"
	print("PARTNER %s t%d %s: %s" % [Net.my_name, _t, order, said])


func _status() -> void:
	var map := level.map
	var sp := map.spearmen()
	var v := map.village()
	print("PARTNER %s t%d fps %d x%.0f wood %d food %d people %d/%d men %d hp %s lord %.0f sites %d walls %d | attackers %d hall0 %.2f hall1 %.2f | sees %s differ %s" % [
		Net.my_name, _t, Engine.get_frames_per_second(), Engine.time_scale, map.economy.amount("wood"), map.economy.amount("food"),
		map.villagers().villager_count(), map.villagers().housing(),
		sp.count(), range(sp.count()).map(func(i: int) -> int: return roundi(sp.man(i).health)), level.player.health,
		level.construction.sites().size(), map.palisades().cells().size(), level.neighbours.attackers(_them()),
		map.damage.hurt(v.starts[0].buildings[0]), map.damage.hurt(v.starts[1].buildings[0]),
		level.neighbours._others().map(func(a: Neighbours.Apart) -> String:
			return "%d people %d sites" % [a.puppets.size(), a.mirrors.size()]), Net.maps_differ])
