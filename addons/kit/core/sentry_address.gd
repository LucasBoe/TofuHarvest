class_name SentryAddress

## Where a game's crash reports go (Sentry's DSN). The export plugin writes it into each build, so it needn't be in the
## repository; the finished game does hold it, readable to whoever looks for it.

const SETTING := "sentry/options/dsn"
## Written into exports by the kit's export plugin; absent when running from the editor.
const EXPORT_FILE := "res://kit_sentry.txt"
## For machines without the file below, such as CI; OFF exports a game that reports nothing.
const ENV := "KIT_SENTRY_DSN"
const OFF := "off"
## In the home folder: "[sentry]" with "dsn", for all games exported on this machine.
const DEFAULTS_PATH := ".godot-kit/defaults.cfg"

## For the running game.
static func read() -> String:
	if FileAccess.file_exists(EXPORT_FILE):
		return FileAccess.get_file_as_string(EXPORT_FILE)
	return str(ProjectSettings.get_setting(SETTING, ""))

## For an export: the environment's, else the game's own setting, else this machine's.
static func find_for_export(game_setting: String) -> String:
	var address := OS.get_environment(ENV)
	if address == OFF:
		return ""
	if address.is_empty():
		address = game_setting
	if address.is_empty():
		var defaults := ConfigFile.new()
		defaults.load(OS.get_environment("USERPROFILE" if OS.get_name() == "Windows" else "HOME").path_join(DEFAULTS_PATH))
		address = defaults.get_value("sentry", "dsn", "")
	return address

static func is_off() -> bool:
	return OS.get_environment(ENV) == OFF
