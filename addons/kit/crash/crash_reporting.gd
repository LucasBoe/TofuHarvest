extends Node

## Sends errors, crashes and play sessions to Sentry: only from exported games with a DSN (SentryAddress), and only once the player
## accepted the launch notice. The notice's text must match what is sent (see TelemetryConsent.NOTICE_VERSION).
## `sentry/options/auto_init` must stay off, or the SDK would start sending before that.

## Off: the game shows the notice itself (consent_notice.tscn, or its own scene ending in TelemetryConsent.accept() and start_if_allowed()).
const AUTO_NOTICE_SETTING := "kit/crash/show_notice_on_launch"
## Uses Sentry's classes, which are missing on the web and wherever else the SDK has no library.
const BACKEND_PATH := "res://addons/kit/crash/sentry_backend.gd"
const NOTICE_PATH := "res://addons/kit/crash/consent_notice.tscn"

var _backend: RefCounted

func _init() -> void:
	start_if_allowed()

func _ready() -> void:
	if can_send() and not TelemetryConsent.is_accepted() and ProjectSettings.get_setting(AUTO_NOTICE_SETTING, true):
		add_child((load(NOTICE_PATH) as PackedScene).instantiate())

## Whether this build reports at all. The editor binary also runs tests and tools.
func can_send() -> bool:
	return not OS.has_feature("editor") and DisplayServer.get_name() != "headless" \
			and not SentryAddress.read().is_empty() and ClassDB.class_exists(&"SentryOptions")

## Also called when the player accepts the notice.
func start_if_allowed() -> void:
	if _backend != null or not can_send() or not TelemetryConsent.is_accepted():
		return
	_backend = (load(BACKEND_PATH) as GDScript).new()
	_backend.call(&"start", SentryAddress.read())
