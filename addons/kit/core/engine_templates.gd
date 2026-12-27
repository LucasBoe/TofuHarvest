class_name EngineTemplates

## Our own builds of Godot's release templates, whose debug symbols are in Sentry; with the official ones its crash reports
## can't name the engine's functions. `kit export` downloads them once per machine, the export plugin then uses them.

## Names another folder; its files are used as they are, without checking them.
const FOLDER_ENV := "KIT_ENGINE_TEMPLATES"
const DEFAULT_FOLDER := ".godot-kit/engine_templates"
## Templates only fit the engine version they were built from.
const ENGINE_VERSION := "4.5.stable"
## The release holding them.
const RELEASE_TAG := "engine-4.5.stable"
## By the pipeline's platform names. After building new ones, raise these with their upload.
const FILES := {
	"macos": {"os": "macOS", "file": "macos.zip", "sha256": "0b259b65a5caa4d2b11da5c6129036f4cb36fef474a22807a515f395a49ada11"},
	"windows": {"os": "Windows", "file": "windows_release_x86_64.exe", "sha256": "be246e2167ac401e62124e292cf39e9c5a6b2e2d29d90dc1e88d801fb1b16b80"},
	"linux": {"os": "Linux", "file": "linux_release.x86_64", "sha256": "2da2367350b13dd35ea7f8ff6cfa7775865d0545b7fac8b55d97f895b1e916f4"},
}

static func fits_engine() -> bool:
	var version := Engine.get_version_info()
	var patch := ".%d" % version["patch"] if version["patch"] > 0 else ""
	return "%d.%d%s.%s" % [version["major"], version["minor"], patch, version["status"]] == ENGINE_VERSION

static func is_own_folder() -> bool:
	return not OS.get_environment(FOLDER_ENV).is_empty()

static func get_folder() -> String:
	var root := OS.get_environment(FOLDER_ENV)
	if root.is_empty():
		root = OS.get_environment("USERPROFILE" if OS.get_name() == "Windows" else "HOME").path_join(DEFAULT_FOLDER)
	return root.path_join(ENGINE_VERSION)

static func get_path_for_os(os_name: String) -> String:
	for platform: String in FILES:
		if FILES[platform]["os"] == os_name:
			return get_folder().path_join(FILES[platform]["file"])
	return ""
