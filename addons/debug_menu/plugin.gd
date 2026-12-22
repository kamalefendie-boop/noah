@tool
extends EditorPlugin

# Autoload the export-safe project adapter only when toggling the plugin.
func _enable_plugin() -> void:
	add_autoload_singleton("DebugMenu", "res://scenes/dev_tools.gd")


func _disable_plugin() -> void:
	remove_autoload_singleton("DebugMenu")
