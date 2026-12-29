extends RefCounted

## The only script using Sentry's classes; loaded by CrashReporting where the SDK is available.

func start(dsn: String) -> void:
	ReportSanitizer.clean("") # compiles its rules here, as `_before_send` can run on any thread
	SentrySDK.init(func(options: SentryOptions) -> void:
		options.dsn = dsn
		options.release = "%s@%s" % [BuildInfo.get_game_id(), BuildInfo.get_version()]
		options.environment = BuildInfo.get_channel()
		options.send_default_pii = false
		# Printed text and the log file can hold names the player entered, and neither passes _before_send.
		options.attach_log = false
		options.godot_logger.breadcrumb_mask = SentryOptions.MASK_NONE
		options.godot_logger.include_source_context = false
		options.before_send = _before_send
	)
	SentrySDK.set_tag("game", BuildInfo.get_game_id())

func _before_send(event: SentryEvent) -> SentryEvent:
	# The marker can be in the stack instead of the message.
	if DiagnosticsLog.is_benign(event.to_json()):
		return null
	event.message = ReportSanitizer.clean(event.message)
	for index in event.get_exception_count():
		event.set_exception_value(index, ReportSanitizer.clean(event.get_exception_value(index)))
	return event
