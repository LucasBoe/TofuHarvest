extends CanvasLayer

## Notice on launch about telemetry and crash reports: the player accepts or quits the game. Pauses the game meanwhile.
## Its texts must match what sentry_backend.gd sends (see TelemetryConsent.NOTICE_VERSION). It takes the project's own theme.

signal accepted

@onready var _accept_button: Button = %AcceptButton
@onready var _quit_button: Button = %QuitButton

var _was_paused := false

func _ready() -> void:
	_accept_button.pressed.connect(_on_accept_pressed)
	_quit_button.pressed.connect(get_tree().quit)
	# Keyboard focus stays on the two buttons instead of wandering into the menu behind.
	_trap_focus(_accept_button, _quit_button)
	_trap_focus(_quit_button, _accept_button)
	_was_paused = get_tree().paused
	get_tree().paused = true
	# The main scene comes after the autoloads and may take the focus as it starts.
	_accept_button.grab_focus.call_deferred()

func _on_accept_pressed() -> void:
	TelemetryConsent.accept()
	CrashReporting.start_if_allowed()
	get_tree().paused = _was_paused
	accepted.emit()
	queue_free()

func _trap_focus(button: Button, other: Button) -> void:
	var path := button.get_path_to(other)
	for side in [SIDE_LEFT, SIDE_TOP, SIDE_RIGHT, SIDE_BOTTOM]:
		button.set_focus_neighbor(side, path)
	button.focus_next = path
	button.focus_previous = path
