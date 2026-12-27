class_name TelemetryConsent

## Whether the player accepted telemetry and crash reports. Nothing may be sent automatically before `is_accepted()`.
## Doesn't touch any autoload, so a crash reporter starting ahead of them can ask.

## Raise it when what is sent or who gets it changes: the notice then comes again.
const NOTICE_VERSION := 1
const SECTION := "privacy"
const KEY := "telemetry_accepted_version"

## A game's own settings may share the file: only this section is written. Tests point it elsewhere.
static var settings_path := "user://settings.cfg"

static func is_accepted() -> bool:
	var config := ConfigFile.new()
	return config.load(settings_path) == OK and int(config.get_value(SECTION, KEY, 0)) >= NOTICE_VERSION

static func accept() -> void:
	var config := ConfigFile.new()
	config.load(settings_path) # keeps the other settings; a missing file is fine
	config.set_value(SECTION, KEY, NOTICE_VERSION)
	var error := config.save(settings_path)
	if error != OK:
		push_warning("Telemetry consent not saved (error %d); the notice comes again on the next launch." % error)
