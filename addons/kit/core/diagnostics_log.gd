extends Node

## Keeps the last minutes of engine errors and output in memory, for bug reports and the console's `errors`.
## First autoload, so errors from the other autoloads' startup are caught as well; it must not touch any of them, or it would load them ahead of their turn.

const MAX_AGE_SECONDS := 600.0
const MAX_ERRORS := 100
const MAX_OUTPUT_LINES := 300
const MAX_LINE_LENGTH := 400
## An error repeating every frame would fill the buffers and cost frames; past this many full entries per fingerprint only the count grows.
const MAX_FULL_ENTRIES_PER_FINGERPRINT := 20
const MAX_TRACKED_FINGERPRINTS := 100

## Errors that would make a bug report worth fixing; warnings and shader notes don't give it a fingerprint.
const FINGERPRINT_ERROR_TYPES := [Logger.ERROR_TYPE_ERROR, Logger.ERROR_TYPE_SCRIPT]
## Errors the engine logs in every session (the window icon on some platforms): they stay in the log, but a report must not take
## them for what it is about, or they'd hide a real error and make every report look like a repeat.
const BENIGN_ERRORS: Array[String] = ["set_native_icon"]
## Project setting with more of them for one game (PackedStringArray).
const BENIGN_ERRORS_SETTING := "kit/diagnostics/benign_errors"

## Engine loggers are called from any thread, so the buffers are guarded.
class Capture extends Logger:
	var mutex := Mutex.new()
	var errors: Array[Dictionary] = []
	var output: Array[Dictionary] = []
	## Real errors since startup, kept after the buffers drop old entries.
	var error_total := 0
	## Fingerprint -> {"count": every occurrence, "reported": count at the last take_changed_counts()}.
	var fingerprint_counts: Dictionary = {}

	func _log_error(function: String, file: String, line: int, code: String, rationale: String, _editor_notify: bool, error_type: int, script_backtraces: Array[ScriptBacktrace]) -> void:
		var message := rationale if not rationale.is_empty() else code
		# push_error and engine errors report the engine's own file and function; the script that raised them is the useful part.
		var id_file := file
		var id_function := function
		if not script_backtraces.is_empty() and script_backtraces[0].get_frame_count() > 0:
			id_file = script_backtraces[0].get_frame_file(0)
			id_function = script_backtraces[0].get_frame_function(0)
		var fingerprint := ReportSanitizer.fingerprint(id_file, id_function, message)
		mutex.lock()
		if error_type in FINGERPRINT_ERROR_TYPES:
			error_total += 1
		var tracked: Dictionary = fingerprint_counts.get(fingerprint, {})
		if tracked.is_empty() and fingerprint_counts.size() < MAX_TRACKED_FINGERPRINTS:
			tracked = {"count": 0, "reported": 0, "real": error_type in FINGERPRINT_ERROR_TYPES}
			fingerprint_counts[fingerprint] = tracked
		if not tracked.is_empty():
			tracked["count"] += 1
		var flooding: bool = not tracked.is_empty() and tracked["count"] > MAX_FULL_ENTRIES_PER_FINGERPRINT
		mutex.unlock()
		if flooding:
			return
		var text := "%s: %s (%s:%d in %s)" % [_type_name(error_type), message, file, line, function]
		for backtrace in script_backtraces:
			text += "\n" + backtrace.format()
		_add(errors, MAX_ERRORS, {
			"text": text,
			"type": error_type,
			"fingerprint": fingerprint,
		})

	## Fingerprints seen since the last call with their running totals, for the session history.
	func take_changed_counts() -> Array[Dictionary]:
		var changed: Array[Dictionary] = []
		mutex.lock()
		for fingerprint: String in fingerprint_counts:
			var tracked: Dictionary = fingerprint_counts[fingerprint]
			if tracked["real"] and tracked["count"] != tracked["reported"]:
				changed.append({"fingerprint": fingerprint, "count": tracked["count"], "new": tracked["reported"] == 0})
				tracked["reported"] = tracked["count"]
		mutex.unlock()
		return changed

	func _log_message(message: String, error: bool) -> void:
		_add(output, MAX_OUTPUT_LINES, {"text": ("ERR " if error else "") + message.strip_edges().left(MAX_LINE_LENGTH)})

	func _add(list: Array[Dictionary], limit: int, entry: Dictionary) -> void:
		entry["at"] = Time.get_ticks_msec() / 1000.0
		mutex.lock()
		list.append(entry)
		if list.size() > limit:
			list.pop_front()
		mutex.unlock()

	func recent(list: Array[Dictionary]) -> Array[Dictionary]:
		var oldest := Time.get_ticks_msec() / 1000.0 - MAX_AGE_SECONDS
		mutex.lock()
		var result := list.filter(func(entry: Dictionary) -> bool: return entry["at"] >= oldest)
		mutex.unlock()
		return result

	func _type_name(error_type: int) -> String:
		match error_type:
			Logger.ERROR_TYPE_WARNING: return "WARNING"
			Logger.ERROR_TYPE_SCRIPT: return "SCRIPT ERROR"
			Logger.ERROR_TYPE_SHADER: return "SHADER ERROR"
		return "ERROR"

var _capture := Capture.new()

func _init() -> void:
	OS.add_logger(_capture)

func _exit_tree() -> void:
	OS.remove_logger(_capture)

## Counts engine and script errors since startup (warnings excluded), for the session history.
func get_error_total() -> int:
	_capture.mutex.lock()
	var total := _capture.error_total
	_capture.mutex.unlock()
	return total

## Fingerprints whose count changed since the last call (see `MAX_FULL_ENTRIES_PER_FINGERPRINT` for what is kept in full).
func take_changed_fingerprints() -> Array[Dictionary]:
	return _capture.take_changed_counts()

## Scrubbed of paths, names and secrets (ReportSanitizer), oldest first.
func get_errors() -> Array[String]:
	return _lines(_capture.recent(_capture.errors))

func get_output() -> Array[String]:
	return _lines(_capture.recent(_capture.output))

func is_benign(text: String) -> bool:
	var markers := PackedStringArray(BENIGN_ERRORS) + PackedStringArray(ProjectSettings.get_setting(BENIGN_ERRORS_SETTING, PackedStringArray()))
	for marker in markers:
		if marker in text:
			return true
	return false

## Id of the newest real error in the window, empty without one.
func get_fingerprint() -> String:
	var errors := _capture.recent(_capture.errors)
	errors.reverse()
	for entry in errors:
		if entry["type"] in FINGERPRINT_ERROR_TYPES and not is_benign(entry["text"]):
			return entry["fingerprint"]
	return ""

## Real errors in the window grouped by fingerprint, in order of first appearance: fingerprint, count and a scrubbed sample.
func get_error_groups() -> Array[Dictionary]:
	var groups: Dictionary = {}
	for entry in _capture.recent(_capture.errors):
		if entry["type"] not in FINGERPRINT_ERROR_TYPES or is_benign(entry["text"]):
			continue
		var id: String = entry["fingerprint"]
		if not groups.has(id):
			groups[id] = {"fingerprint": id, "count": 0, "sample": ReportSanitizer.clean(entry["text"])}
		groups[id]["count"] += 1
	_capture.mutex.lock()
	for id: String in groups:
		# Entries past the flood limit are counted but not kept.
		groups[id]["count"] = maxi(groups[id]["count"], _capture.fingerprint_counts.get(id, {}).get("count", 0))
	_capture.mutex.unlock()
	var result: Array[Dictionary] = []
	result.assign(groups.values())
	return result

func _lines(entries: Array[Dictionary]) -> Array[String]:
	var lines: Array[String] = []
	for entry in entries:
		lines.append(ReportSanitizer.clean(entry["text"]))
	return lines
