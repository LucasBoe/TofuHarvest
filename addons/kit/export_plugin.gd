@tool
extends EditorExportPlugin

## Stamps every export, from the editor or the pipeline, with the git build number and the address
## its crash reports go to, and uses the engine
## templates whose crashes Sentry can read once `kit export` has fetched them (EngineTemplates).

const SENTRY_DIR := "res://addons/sentry/"

func _get_name() -> String:
	return "Kit"

func _supports_platform(_platform: EditorExportPlatform) -> bool:
	return true

func _export_begin(_features: PackedStringArray, _is_debug: bool, _path: String, _flags: int) -> void:
	add_file(BuildInfo.BUILD_FILE, BuildInfo.read_git(ProjectSettings.globalize_path("res://")).to_utf8_buffer(), false)
	if ProjectSettings.has_setting("autoload/CrashReporting"):
		var address := SentryAddress.find_for_export(str(ProjectSettings.get_setting(SentryAddress.SETTING, "")))
		if address.is_empty() and not SentryAddress.is_off():
			push_warning("Kit: this build sends no crash reports, as no Sentry address was found (see the kit's README).")
		add_file(SentryAddress.EXPORT_FILE, address.to_utf8_buffer(), false)

func _export_file(path: String, _type: String, features: PackedStringArray) -> void:
	if features.has("web") and path.begins_with(SENTRY_DIR):
		skip() # it has no web library

func _get_export_options_overrides(platform: EditorExportPlatform) -> Dictionary:
	var path := EngineTemplates.get_path_for_os(platform.get_os_name())
	var usable := EngineTemplates.fits_engine() and not path.is_empty() and FileAccess.file_exists(path)
	return {"custom_template/release": path} if usable else {}
