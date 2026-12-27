class_name SystemInfo

## Hardware and software only: no user name, host name, paths, environment or network details.
static func collect() -> Dictionary:
	return {
		"os": OS.get_name(),
		"os_version": OS.get_version(),
		"cpu": OS.get_processor_name(),
		"gpu": RenderingServer.get_video_adapter_name(),
		"renderer": RenderingServer.get_current_rendering_method(),
		"window": "%dx%d" % [DisplayServer.window_get_size().x, DisplayServer.window_get_size().y],
		"language": OS.get_locale_language(),
		"engine": Engine.get_version_info()["string"],
	}
