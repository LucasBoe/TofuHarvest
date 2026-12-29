extends SceneTree

## The build pipeline, run through `addons/kit/pipeline/kit` (`kit.cmd` on Windows) or by CI:
##   test [--timeout=SECONDS] [filter ...]      import, start the game for a moment, run every tests/*_test.tscn
##   export <windows|macos|linux|web|all> ... [--preset=NAME] [--debug] [--official-templates]   zips in builds/
##   build [windows|macos|linux|web|all ...]   has GitHub export the pushed branch and downloads the zips into builds/
##   update [version] [--modules=...] [--dsn=URL] [--force] [--dry-run]   the newest kit release, or the named one
## test and export take --verbose, which prints everything Godot said.
## Exit code 0 when everything passed, 1 otherwise, 2 for a wrong call.

const PLATFORMS := {"windows": "Windows Desktop", "macos": "macOS", "linux": "Linux", "web": "Web"}
## Releases of the kit and the engine templates; the variable points tests elsewhere.
const DOWNLOADS := "https://github.com/LucasBoe/GodotKit/releases"
const DOWNLOADS_ENV := "KIT_DOWNLOADS"
const KIT_ARCHIVE := "godot-kit.zip"
const CRASH_MODULE := "addons/kit/crash"
const PRESETS_FILE := "export_presets.cfg"
const BUILDS_DIR := "builds"
const TESTS_DIR := "tests"
const TEST_SUFFIX := "_test.tscn"
const FIXED_FPS := "60"
const SMOKE_FRAMES := "300"
const DEFAULT_TIMEOUT_SECONDS := 300.0
const IMPORT_TIMEOUT_SECONDS := 1800.0
const EXPORT_TIMEOUT_SECONDS := 3600.0
const WORKFLOW := "kit.yml"
const WORKFLOW_SECRET := "SENTRY_DSN"
const RUN_START_TRIES := 30
const RUN_START_POLL_MS := 2000
const POLL_MS := 50
const PIPE_CHUNK_BYTES := 65536
const TIMED_OUT := -1
const LOG_LINES_SHOWN := 12
## The last step Godot names before it quits; its color codes come before it.
const IMPORT_DONE_STEP := "[ DONE ]\u001b[39m \u001b[1mloading_editor_layout"
## The engine binary in an export. Godot can report success with an empty or cut off one: two macOS exports at once
## overwrite each other's temporary files. The smallest real one, Linux's, has about 70 MB, the web's 35.
const ENGINE_MIN_BYTES := 25_000_000
const ENGINE_FILES := {"windows": "*.exe", "macos": "*/Contents/MacOS/*", "linux": "*.x86_64", "web": "*.wasm"}
## Any of these in the output fails a run even when the exit code is 0.
const FAILURE_MARKERS: Array[String] = ["SCRIPT ERROR:", "Parse Error:", "Failed to load script", "Failed to instantiate"]

var _game_dir := ProjectSettings.globalize_path("res://").path_join("../../../..").simplify_path()
var _work_dir := OS.get_temp_dir().path_join("godot-kit-%d" % OS.get_process_id())
var _build_info: GDScript = load(_game_dir.path_join("addons/kit/core/build_info.gd"))
var _engine_templates: GDScript = load(_game_dir.path_join("addons/kit/core/engine_templates.gd"))
var _options := {}
var _failures := 0

func _initialize() -> void:
	var words: Array[String] = []
	for argument in OS.get_cmdline_user_args():
		if argument.begins_with("--"):
			var parts := argument.trim_prefix("--").split("=", true, 1)
			_options[parts[0]] = parts[1] if parts.size() > 1 else ""
		else:
			words.append(argument)
	DirAccess.make_dir_recursive_absolute(_work_dir)
	var command: String = words.pop_front() if not words.is_empty() else ""
	match command:
		"test":
			_test(words)
		"export":
			if words.is_empty() or words.any(func(word: String) -> bool: return word != "all" and not PLATFORMS.has(word)):
				_usage()
				return
			_export(words)
		"build":
			if words.any(func(word: String) -> bool: return word != "all" and not PLATFORMS.has(word)):
				_usage()
				return
			_build(words)
		"update":
			_update(words.front() if not words.is_empty() else "")
		_:
			_usage()
			return
	_remove_folder(_work_dir)
	print("Done." if _failures == 0 else "%d failed." % _failures)
	quit(mini(_failures, 1))

func _remove_folder(folder: String) -> void:
	var directory := DirAccess.open(folder)
	directory.include_hidden = true
	for file in directory.get_files():
		directory.remove(file)
	for child in directory.get_directories():
		# A link's target isn't ours to empty.
		if directory.is_link(child):
			directory.remove(child)
		else:
			_remove_folder(folder.path_join(child))
	DirAccess.remove_absolute(folder)

func _usage() -> void:
	printerr("Usage: kit test [--timeout=SECONDS] [filter ...]\n       kit export <windows|macos|linux|web|all> ... [--preset=NAME] [--debug] [--official-templates]\n       kit build [windows|macos|linux|web|all ...]\n       kit update [version] [--modules=console,crash,ci|none] [--dsn=URL] [--force] [--dry-run]")
	quit(2)

func _import() -> bool:
	var arguments: PackedStringArray = ["--headless", "--import"]
	var result := _run_godot(arguments, IMPORT_TIMEOUT_SECONDS)
	if result["exit_code"] not in [0, TIMED_OUT]:
		# Godot 4.5 often crashes as it quits after an import, on a first one with a GDExtension (Sentry) in the project always.
		result = _run_godot(arguments, IMPORT_TIMEOUT_SECONDS)
		if IMPORT_DONE_STEP in result["output"]:
			result["exit_code"] = 0
	if result["exit_code"] == 0:
		# A first import complains about everything it hasn't imported yet; what stays broken shows as the game starts.
		result["output"] = ""
	return _report("import", result, result["exit_code"] == 0)

#region test

func _test(filters: Array[String]) -> void:
	var timeout := float(_options.get("timeout", DEFAULT_TIMEOUT_SECONDS))
	if not _import():
		return
	# From here the game's own code runs: it gets a user folder of its own, so it can't touch the developer's saves and logs.
	for variable in ["HOME", "XDG_DATA_HOME", "XDG_CONFIG_HOME", "XDG_CACHE_HOME", "APPDATA", "LOCALAPPDATA"]:
		OS.set_environment(variable, _work_dir.path_join("user"))
	if filters.is_empty():
		_check_run("start", ["--headless", "--fixed-fps", FIXED_FPS, "--quit-after", SMOKE_FRAMES], timeout)
	var tests_dir := _game_dir.path_join(TESTS_DIR)
	for file in DirAccess.get_files_at(tests_dir) if DirAccess.dir_exists_absolute(tests_dir) else PackedStringArray():
		if not file.ends_with(TEST_SUFFIX):
			continue
		var matches := filters.any(func(filter: String) -> bool: return filter in file)
		if filters.is_empty() or matches:
			_check_run(file.get_basename(), ["--headless", "--fixed-fps", FIXED_FPS, "res://%s/%s" % [TESTS_DIR, file]], timeout)

func _check_run(title: String, arguments: PackedStringArray, timeout: float) -> void:
	var result := _run_godot(arguments, timeout)
	var output: String = result["output"]
	var clean := not FAILURE_MARKERS.any(func(marker: String) -> bool: return marker in output)
	_report(title, result, result["exit_code"] == 0 and clean)

#endregion

#region export

func _export(platforms: Array) -> void:
	var presets := ConfigFile.new()
	if presets.load(_game_dir.path_join(PRESETS_FILE)) != OK:
		_fail("%s is missing; install the kit again to get its presets." % PRESETS_FILE)
		return
	if "all" in platforms:
		platforms = PLATFORMS.keys().filter(func(platform: String) -> bool: return not _find_preset(presets, PLATFORMS[platform]).is_empty())
	if not _has_sentry_address(platforms):
		return
	if not _import():
		return
	var builds := _game_dir.path_join(BUILDS_DIR)
	DirAccess.make_dir_recursive_absolute(builds)
	FileAccess.open(builds.path_join(".gdignore"), FileAccess.WRITE) # keeps the editor from importing exported files
	var project := ConfigFile.new()
	project.load(_game_dir.path_join("project.godot"))
	for platform: String in platforms:
		_export_platform(platform, _find_preset(presets, PLATFORMS[platform]), _file_name(project, platform))

func _export_platform(platform: String, preset: String, file_name: String) -> void:
	if preset.is_empty():
		_fail("export %s: %s has no fitting preset." % [platform, PRESETS_FILE])
		return
	if not _fetch_template(platform):
		return
	var staging := _work_dir.path_join(platform)
	DirAccess.make_dir_recursive_absolute(staging)
	# Godot itself zips desktop exports, with the permissions macOS and Linux need.
	var is_web := platform == "web"
	# The archive's name without .zip becomes the executable's.
	var executable := file_name.get_slice("_", 0) + (".x86_64" if platform == "linux" else "")
	var exported := staging.path_join("index.html" if is_web else executable + ".zip")
	var mode := "--export-debug" if _options.has("debug") else "--export-release"
	var arguments: PackedStringArray = ["--headless", mode, preset, exported]
	var result := _run_godot(arguments, EXPORT_TIMEOUT_SECONDS)
	if result["exit_code"] not in [0, TIMED_OUT]:
		result = _run_godot(arguments, EXPORT_TIMEOUT_SECONDS) # the same crash on quitting as in _import()
	# Godot can report success without having written anything.
	if not _report("export " + platform, result, result["exit_code"] == 0 and FileAccess.file_exists(exported)):
		return
	var archive := _game_dir.path_join(BUILDS_DIR).path_join(file_name)
	var error := _zip_folder(staging, archive) if is_web else DirAccess.copy_absolute(exported, archive)
	if error != OK:
		_fail("Could not write %s (error %d)." % [archive, error])
		return
	if not _has_engine(archive, ENGINE_FILES[platform]):
		DirAccess.remove_absolute(archive)
		_fail("export %s: the engine in it is damaged. Is another export running? Try again." % platform)
		return
	print("      %s (%s)" % [archive, String.humanize_size(FileAccess.open(archive, FileAccess.READ).get_length())])

func _has_engine(archive: String, pattern: String) -> bool:
	var reader := ZIPReader.new()
	if reader.open(archive) != OK:
		return false
	for file in reader.get_files():
		if file.match(pattern) and reader.read_file(file).size() >= ENGINE_MIN_BYTES:
			return true
	return false

## A game with the crash module but no address would never report anything, and nobody would notice.
func _has_sentry_address(platforms: Array) -> bool:
	if platforms == ["web"] or not DirAccess.dir_exists_absolute(_game_dir.path_join(CRASH_MODULE)):
		return true
	var project := ConfigFile.new()
	project.load(_game_dir.path_join("project.godot"))
	var sentry_address: GDScript = load(_game_dir.path_join("addons/kit/core/sentry_address.gd"))
	if sentry_address.is_off() or not sentry_address.find_for_export(str(project.get_value("sentry", "options/dsn", ""))).is_empty():
		return true
	_fail("export: no Sentry address for the crash reports. Put it in ~/%s or in %s (on GitHub the secret SENTRY_DSN); %s=%s exports without reports." \
			% [sentry_address.DEFAULTS_PATH, sentry_address.ENV, sentry_address.ENV, sentry_address.OFF])
	return false

## Sees to the engine template whose crashes Sentry can read, for games that report any. Failing beats exporting without it unnoticed.
func _fetch_template(platform: String) -> bool:
	if _options.has("debug") or _options.has("official-templates") or not _engine_templates.FILES.has(platform) \
			or _engine_templates.is_own_folder() or not DirAccess.dir_exists_absolute(_game_dir.path_join(CRASH_MODULE)):
		return true
	if not _engine_templates.fits_engine():
		_fail("export %s: the kit has templates for Godot %s only. --official-templates exports without readable engine crashes." % [platform, _engine_templates.ENGINE_VERSION])
		return false
	var template: Dictionary = _engine_templates.FILES[platform]
	var path: String = _engine_templates.get_folder().path_join(template["file"])
	if not FileAccess.file_exists(path):
		print("      fetching the engine template for %s" % platform)
		DirAccess.make_dir_recursive_absolute(path.get_base_dir())
		# Under another name until it's checked, so nothing uses half a download.
		var partial := "%s.%d.part" % [path, OS.get_process_id()]
		if not _download("%s/%s" % [_engine_templates.RELEASE_TAG, template["file"]], partial):
			_fail("export %s: no engine template. --official-templates exports without readable engine crashes." % platform)
			return false
		if FileAccess.get_sha256(partial) != template["sha256"]:
			DirAccess.remove_absolute(partial)
			_fail("export %s: the downloaded engine template isn't the one this kit expects." % platform)
			return false
		DirAccess.rename_absolute(partial, path)
	elif FileAccess.get_sha256(path) != template["sha256"]:
		_fail("export %s: %s isn't the template this kit expects. Move it away to fetch the right one, or name its folder in %s to use it." % [platform, path, _engine_templates.FOLDER_ENV])
		return false
	return true

func _find_preset(presets: ConfigFile, platform_name: String) -> String:
	for section in presets.get_sections():
		if section.ends_with(".options") or presets.get_value(section, "platform", "") != platform_name:
			continue
		var preset: String = presets.get_value(section, "name")
		if _options.get("preset", preset) == preset:
			return preset
	return ""

## my-game_0.1.0-dev.532_windows.zip
func _file_name(project: ConfigFile, platform: String) -> String:
	var game: String = _build_info.slug(project.get_value("application", "config/name", "game"))
	var build: String = _build_info.read_git(_game_dir).get_slice(" ", 0)
	var version: String = _build_info.compose(project.get_value("application", "config/version", ""), project.get_value("kit", "channel", _build_info.DEFAULT_CHANNEL), build)
	return "%s_%s_%s%s.zip" % [game, version, platform, "_debug" if _options.has("debug") else ""]

func _zip_folder(folder: String, archive: String) -> Error:
	var packer := ZIPPacker.new()
	var error := packer.open(archive)
	if error != OK:
		return error
	for file in DirAccess.get_files_at(folder):
		packer.start_file(file)
		packer.write_file(FileAccess.get_file_as_bytes(folder.path_join(file)))
		packer.close_file()
	return packer.close()

#endregion

#region build

## Needs GitHub's command-line tool, signed in. Never pushes: the caller decides what goes to GitHub.
func _build(platforms: Array[String]) -> void:
	if _call("gh", ["--version"])["exit_code"] != 0:
		_fail("build: GitHub's command-line tool is missing. Install it (https://cli.github.com), then run: gh auth login")
		return
	if _call("gh", ["auth", "status"])["exit_code"] != 0:
		_fail("build: not signed in to GitHub. Run: gh auth login")
		return
	var root := _git(["rev-parse", "--show-toplevel"])
	var workflow := FileAccess.get_file_as_string(root.path_join(".github/workflows").path_join(WORKFLOW))
	if not "workflow_dispatch" in workflow:
		_fail("build: no .github/workflows/%s. The kit's module ci or build brings it." % WORKFLOW)
		return
	var branch := _git(["branch", "--show-current"])
	var commit := _git(["rev-parse", "HEAD"])
	if branch.is_empty() or _call("git", ["-C", _game_dir, "fetch", "--quiet", "origin"])["exit_code"] != 0:
		_fail("build: no branch is checked out, or GitHub can't be reached.")
		return
	if _git(["rev-parse", "--quiet", "--verify", "origin/" + branch]) != commit:
		_fail("build: %s differs from GitHub's. Push or pull first." % branch)
		return
	if not _git(["status", "--porcelain"]).is_empty():
		print("Note: uncommitted changes in this folder aren't in the build.")
	var remote := _git(["remote", "get-url", "origin"]).trim_suffix("/").trim_suffix(".git").replace(":", "/").split("/")
	var repository := ["--repo", "/".join(remote.slice(-2))]
	if not _has_secret(repository):
		_fail("build: the repository has no secret %s for the crash reports. Run in the game's folder: gh secret set %s" % [WORKFLOW_SECRET, WORKFLOW_SECRET])
		return

	var newest := ["run", "list", "--workflow", WORKFLOW, "--event", "workflow_dispatch", "--commit", commit, "--limit", "1", "--json", "databaseId", "--jq", ".[0].databaseId // empty"] + repository
	var before: String = _call("gh", newest)["output"]
	var start := ["workflow", "run", WORKFLOW, "--ref", branch] + repository
	if not platforms.is_empty():
		start += ["-f", "platforms=" + " ".join(platforms)]
	var started := _call("gh", start)
	if started["exit_code"] != 0:
		_fail("build: GitHub refused: " + started["output"])
		return
	var run := ""
	for attempt in RUN_START_TRIES:
		var found: String = _call("gh", newest)["output"]
		if found.is_valid_int() and found != before:
			run = found
			break
		OS.delay_msec(RUN_START_POLL_MS)
	if run.is_empty():
		_fail("build: GitHub didn't start it; see the repository's Actions page.")
		return
	print("Building %s of %s: %s" % [commit.left(7), branch, _call("gh", ["run", "view", run, "--json", "url", "--jq", ".url"] + repository)["output"]])
	if _call("gh", ["run", "watch", run, "--exit-status", "--interval", "20"] + repository)["exit_code"] != 0:
		_fail("build: it failed, or the connection did. See: gh run view %s --log-failed" % run)
		return
	_download_builds(run, repository)

func _download_builds(run: String, repository: Array) -> void:
	var folder := _work_dir.path_join("download")
	var downloaded := _call("gh", ["run", "download", run, "--name", "builds", "--dir", folder] + repository)
	if downloaded["exit_code"] != 0:
		_fail("build: download failed: " + downloaded["output"])
		return
	var builds := _game_dir.path_join(BUILDS_DIR)
	DirAccess.make_dir_recursive_absolute(builds)
	FileAccess.open(builds.path_join(".gdignore"), FileAccess.WRITE)
	for file in DirAccess.get_files_at(folder):
		if DirAccess.copy_absolute(folder.path_join(file), builds.path_join(file)) == OK:
			print("      " + builds.path_join(file))
		else:
			_fail("Could not write " + builds.path_join(file))

## Better known now than after minutes of building. A game with its address in project.godot needs no secret.
func _has_secret(repository: Array) -> bool:
	var project := ConfigFile.new()
	project.load(_game_dir.path_join("project.godot"))
	if not DirAccess.dir_exists_absolute(_game_dir.path_join(CRASH_MODULE)) or not str(project.get_value("sentry", "options/dsn", "")).is_empty():
		return true
	var secrets := _call("gh", ["secret", "list", "--json", "name", "--jq", ".[].name"] + repository)
	# Who may build but not see the secrets finds out from the build.
	return secrets["exit_code"] != 0 or WORKFLOW_SECRET in secrets["output"].split("\n")

func _git(arguments: Array) -> String:
	var result := _call("git", ["-C", _game_dir] + arguments)
	return result["output"] if result["exit_code"] == 0 else ""

func _call(program: String, arguments: Array) -> Dictionary:
	var output := []
	var exit_code := OS.execute(program, PackedStringArray(arguments), output, true)
	return {"exit_code": exit_code, "output": str(output[0]).strip_edges() if not output.is_empty() else ""}

#endregion

#region update

## The release brings its own installer, which knows how to update what is here.
func _update(version: String) -> void:
	var archive := _work_dir.path_join(KIT_ARCHIVE)
	var release := "v" + version.trim_prefix("v")
	if not _download("%s/%s" % [release, KIT_ARCHIVE] if not version.is_empty() else "", archive):
		_fail("update: no kit release %s." % (release if not version.is_empty() else "to download"))
		return
	var folder := _work_dir.path_join("kit")
	if not _unzip(archive, folder):
		_fail("update: the downloaded archive can't be read.")
		return
	var arguments: PackedStringArray = ["--headless", "--no-header", "--path", folder.path_join("installer"), "--log-file", _work_dir.path_join("install.log"), "--script", "install.gd", "--", _game_dir]
	for option in ["modules", "dsn"]:
		if _options.has(option):
			arguments.append("--%s=%s" % [option, _options[option]])
	for option in ["force", "dry-run"]:
		if _options.has(option):
			arguments.append("--" + option)
	var output := []
	var exit_code := OS.execute(OS.get_executable_path(), arguments, output, true)
	print(str(output[0]).strip_edges())
	if exit_code != 0:
		_fail("update: nothing was changed.")

func _unzip(archive: String, folder: String) -> bool:
	var reader := ZIPReader.new()
	if reader.open(archive) != OK:
		return false
	for file in reader.get_files():
		if ".." in file or file.is_absolute_path():
			return false
		if file.ends_with("/"):
			continue
		DirAccess.make_dir_recursive_absolute(folder.path_join(file).get_base_dir())
		var target := FileAccess.open(folder.path_join(file), FileAccess.WRITE)
		if target == null:
			return false
		target.store_buffer(reader.read_file(file))
	return true

#endregion

## `file` is "<release tag>/<file name>", or empty for the newest kit. curl comes with Windows 10, macOS and the CI's Linux.
func _download(file: String, target: String) -> bool:
	var base := OS.get_environment(DOWNLOADS_ENV)
	if base.is_empty():
		base = DOWNLOADS
	var url := "%s/download/%s" % [base, file] if not file.is_empty() else "%s/latest/download/%s" % [base, KIT_ARCHIVE]
	var output := []
	if OS.execute("curl", ["--fail", "--silent", "--show-error", "--location", "--retry", "3", "--connect-timeout", "20", "--output", target, url], output, true) == 0:
		return true
	DirAccess.remove_absolute(target)
	print("      %s: %s" % [url, str(output[0]).strip_edges()])
	return false

## Runs this Godot on the game without waiting on it blindly, as a hanging game must not hang the pipeline.
func _run_godot(arguments: PackedStringArray, timeout: float) -> Dictionary:
	# A log of its own, or the run would push the developer's logs out of the game's log folder.
	var log_path := _work_dir.path_join("run.log")
	var started := Time.get_ticks_msec()
	var process := OS.execute_with_pipe(OS.get_executable_path(), PackedStringArray(["--path", _game_dir, "--log-file", log_path]) + arguments, false)
	var pipes: Array[FileAccess] = [process["stdio"], process["stderr"]]
	var output := PackedByteArray()
	var exit_code := TIMED_OUT
	while exit_code == TIMED_OUT:
		var running := OS.is_process_running(process["pid"])
		# Read all along: a full pipe would stop the game.
		for pipe in pipes:
			output.append_array(_drain(pipe))
		if not running:
			exit_code = OS.get_process_exit_code(process["pid"])
			break
		if Time.get_ticks_msec() - started > timeout * 1000.0:
			OS.kill(process["pid"])
			break
		OS.delay_msec(POLL_MS)
	var text := output.get_string_from_utf8()
	if _options.has("verbose"):
		print(text)
	return {"exit_code": exit_code, "output": text, "seconds": (Time.get_ticks_msec() - started) / 1000.0}

func _drain(pipe: FileAccess) -> PackedByteArray:
	var bytes := PackedByteArray()
	while true:
		var chunk := pipe.get_buffer(PIPE_CHUNK_BYTES)
		if chunk.is_empty():
			return bytes
		bytes.append_array(chunk)
	return bytes

func _report(title: String, result: Dictionary, passed: bool) -> bool:
	print("%s  %s (%.0f s)" % ["ok  " if passed else "FAIL", title, result["seconds"]])
	var lines: PackedStringArray = result["output"].split("\n", false)
	var problems: Array[String] = []
	for line in lines:
		if "ERROR" in line or "FAIL" in line or FAILURE_MARKERS.any(func(marker: String) -> bool: return marker in line):
			problems.append(line)
	if passed:
		if not problems.is_empty():
			print("      %d error lines, first: %s" % [problems.size(), problems[0].strip_edges()])
		return true
	_failures += 1
	print("      %s" % ("timed out" if result["exit_code"] == TIMED_OUT else "exit code %d" % result["exit_code"]))
	for line in (problems if not problems.is_empty() else Array(lines).slice(-LOG_LINES_SHOWN)).slice(0, LOG_LINES_SHOWN):
		print("      " + line)
	return false

func _fail(text: String) -> void:
	_failures += 1
	print("FAIL  " + text)
