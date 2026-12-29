extends Node
## Out of the game (the user, 2026-12-29): once nobody of the player's is left,
## villager or soldier (BuildingDamage.player_out), nobody moves in any more,
## guests go and none comes, and the defeat screen says so (DefeatScreen).
## Free play only: a story has its own ways on (Chapter1.can_lose).

const SCREEN := preload("res://scripts/ui/defeat_screen.gd")
## From the last one's end to the screen (real s, the pause menu's not counted).
const AFTER := 3.5

var level: Chapter1
var screen: CanvasLayer
## Out: no newcomers, no guests.
var lost := false

## There was somebody to lose.
var _lived := false
var _show_at := INF


func setup(p_level: Chapter1) -> void:
	level = p_level
	screen = SCREEN.new()
	screen.name = "DefeatScreen"
	add_child(screen)
	screen.new_map.connect(func() -> void: level.map.randomize_seed())
	screen.chronicle.connect(Campaign.open_book)
	level.map.generated.connect(func(_s: Dictionary) -> void: _reset())


func _process(_delta: float) -> void:
	if not level.can_lose():
		return
	var out := level.map.damage.player_out()
	if not out:
		_lived = true
		if lost: # (somebody called in by the console)
			_reset()
		return
	if _lived and not lost:
		lost = true
		_let_in(false)
		_show_at = PauseMenu.play_time() + AFTER
	if lost and PauseMenu.play_time() >= _show_at:
		_show_at = INF
		if Engine.time_scale > 1.0:
			level.set_game_speed(1.0)
		screen.open(level.sky_clock.day if level.sky_clock else 1)


func _reset() -> void:
	if lost:
		_let_in(true)
	lost = false
	_lived = false
	_show_at = INF
	screen.close()


func _let_in(on: bool) -> void:
	for f in level.map.folks():
		f.arrivals = on
