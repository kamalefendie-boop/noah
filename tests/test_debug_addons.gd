extends GutTest

const Sight := preload("res://tools/debug/sight.gd")


func test_native_extension_and_menu_in_editor_build() -> void:
	assert_true(Engine.has_singleton("DebugDraw3D"))
	var menu: PackedScene = load("res://addons/debug_menu/debug_menu.tscn")
	assert_not_null(menu)
	assert_true(ProjectSettings.has_setting("autoload/DebugMenu"))
	var cfg := ConfigFile.new()
	assert_eq(cfg.load("res://tools/windows/export_presets.cfg"), OK)
	var skip: PackedStringArray = cfg.get_value("preset.0", "exclude_filter").split(",")
	assert_has(skip, "addons/*")
	assert_has(skip, "tools/*")


func test_toggle_and_draw_without_world_writes() -> void:
	TestKit.reset()
	var view := Sight.new()
	add_child_autofree(view)
	assert_false(view.is_processing())
	var key := InputEventKey.new()
	key.pressed = true
	key.keycode = KEY_F2
	view._input(key)
	assert_true(view.is_processing())
	var before := WorldState.fingerprint()
	var area := Rect2i(WorldState.noah_cell(), Vector2i.ONE).grow(8)
	var people: Array[String] = []
	people.assign(WorldState.npcs.keys())
	view.draw_field(Engine.get_singleton("DebugDraw3D"), people, area)
	view._input(key)
	assert_false(view.is_processing())
	assert_eq(WorldState.fingerprint(), before)
