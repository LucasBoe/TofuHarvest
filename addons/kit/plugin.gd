@tool
extends EditorPlugin

const KitExportPlugin := preload("export_plugin.gd")

var _export_plugin := KitExportPlugin.new()

func _enter_tree() -> void:
	add_export_plugin(_export_plugin)

func _exit_tree() -> void:
	remove_export_plugin(_export_plugin)
