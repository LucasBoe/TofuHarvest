extends Control
## Speech-bubble concept using HUD-resolution type, independent of world pixels.
## Run with -- --hamlet=talk --shot=/absolute/path.png
## Add --dialogue-ui-2x for 2x theme default typography and 2 px bubble geometry.

var _world: Node
var _native_ui := false

func _ready() -> void:
	_native_ui = OS.get_cmdline_user_args().has("--dialogue-ui-2x")
	_world = preload("res://scenes/levels/chapter_1.tscn").instantiate()
	add_child(_world)
	process_priority = 102
	var folk: HamletFolk = _world.hamlet_folk
	for bubble: SpeechBubble in [folk._bubble, folk._reply]:
		bubble.world_pixel_geometry = false
		bubble.unit = 2 if _native_ui else 3
		bubble.pixel_text = false
		bubble.font = preload("res://ui/default_theme.tres").default_font if _native_ui else preload("res://fonts/GrapeSoda.ttf")
		bubble.font_size = preload("res://ui/default_theme.tres").default_font_size * 2 if _native_ui else 32
		bubble.max_width = 612 if _native_ui else 550


func _process(_delta: float) -> void:
	var folk: HamletFolk = _world.hamlet_folk
	for bubble: SpeechBubble in [folk._bubble, folk._reply]:
		bubble.world_pixel_geometry = false
		bubble.pixel_text = false
		bubble.font = preload("res://ui/default_theme.tres").default_font if _native_ui else preload("res://fonts/GrapeSoda.ttf")
		bubble.font_size = preload("res://ui/default_theme.tres").default_font_size * 2 if _native_ui else 32
		bubble.max_width = 612 if _native_ui else 550
		bubble.unit = 2 if _native_ui else 3
