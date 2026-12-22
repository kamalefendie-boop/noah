extends Node
## У экспортированной игры нет addons/ и tools/. Не загружать их даже в отладочном экспорте.


func _ready() -> void:
	if not OS.has_feature("editor") or DisplayServer.get_name() == "headless":
		return
	var menu := "res://addons/debug_menu/debug_menu.tscn"
	if ResourceLoader.exists(menu):
		add_child((load(menu) as PackedScene).instantiate())
	var field := "res://tools/debug/sight.gd"
	if Engine.has_singleton("DebugDraw3D") and ResourceLoader.exists(field):
		add_child((load(field) as GDScript).new())
