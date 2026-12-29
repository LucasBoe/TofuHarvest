class_name BuildInfo

## Which build of which game this is: "0.1.0-dev.532". Doesn't touch any autoload, so the crash reporter can ask at startup.

## Written into exports by the kit's export plugin; absent when running from the editor.
const BUILD_FILE := "res://kit_build.txt"
const VERSION_SETTING := "application/config/version"
const NAME_SETTING := "application/config/name"
## "dev", "playtest", "demo" ...; the release channel's versions carry no suffix and its builds have no console.
const CHANNEL_SETTING := "kit/channel"
const DEFAULT_CHANNEL := "dev"
const RELEASE_CHANNEL := "release"
const DEFAULT_VERSION := "0.0.0"

static func get_version() -> String:
	return compose(str(ProjectSettings.get_setting(VERSION_SETTING, "")), get_channel(), _build_fields()[0])

## Short git hash; empty when running from the editor.
static func get_commit() -> String:
	return _build_fields()[1]

static func get_channel() -> String:
	return str(ProjectSettings.get_setting(CHANNEL_SETTING, DEFAULT_CHANNEL))

static func is_release() -> bool:
	return get_channel() == RELEASE_CHANNEL

## "My Game" -> "my-game", for file and release names.
static func get_game_id() -> String:
	return slug(str(ProjectSettings.get_setting(NAME_SETTING, "")))

static func compose(version: String, channel: String, build: String) -> String:
	var base := version if not version.is_empty() else DEFAULT_VERSION
	if channel == RELEASE_CHANNEL:
		return base
	return "%s-%s.%s" % [base, channel, build] if not build.is_empty() else "%s-%s" % [base, channel]

static func slug(text: String) -> String:
	return RegEx.create_from_string("[^a-z0-9]+").sub(text.to_lower(), "-", true).trim_prefix("-").trim_suffix("-")

## "<commit count> <short hash>" of the repository holding `directory`, empty without one.
static func read_git(directory: String) -> String:
	var fields: PackedStringArray = []
	for arguments: Array in [["rev-list", "--count", "HEAD"], ["rev-parse", "--short", "HEAD"]]:
		var output := []
		if OS.execute("git", ["-C", directory] + arguments, output) != 0:
			return ""
		fields.append(str(output[0]).strip_edges())
	return " ".join(fields)

static func _build_fields() -> PackedStringArray:
	var text := FileAccess.get_file_as_string(BUILD_FILE) if FileAccess.file_exists(BUILD_FILE) else ""
	var fields := text.split(" ", false)
	return fields if fields.size() == 2 else PackedStringArray(["", ""])
