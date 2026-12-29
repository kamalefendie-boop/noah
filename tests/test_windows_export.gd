extends GutTest

const PRESET: String = "res://tools/windows/export_presets.cfg"


func test_standalone_windows_package() -> void:
	var cfg: ConfigFile = ConfigFile.new()
	assert_eq(cfg.load(PRESET), OK)
	assert_eq(cfg.get_value("preset.0", "platform"), "Windows Desktop")
	assert_eq(cfg.get_value("preset.0", "export_filter"), "all_resources")
	assert_eq(cfg.get_value("preset.0.options", "binary_format/architecture"), "x86_64")
	assert_eq(cfg.get_value("preset.0.options", "binary_format/embed_pck"), false)


func test_include_game_data_but_not_development_tools() -> void:
	var cfg: ConfigFile = ConfigFile.new()
	assert_eq(cfg.load(PRESET), OK)
	var keep: String = cfg.get_value("preset.0", "include_filter", "")
	var skip: String = cfg.get_value("preset.0", "exclude_filter", "")
	for path: String in ["data/arcs.json", "data/arc1/paths/sample.json", "data/arc1/dialogues/sample.dialogue",
			"docs/art/ground/ground_layout.json", "wash/wash.json", "assets/characters/models.json",
			"scenes/levels/camp/camp_layout.json", "scenes/levels/forest/forest_layout.json"]:
		assert_true(_matches(path, keep), path)
		assert_false(_matches(path, skip), path)
	for path: String in ["tools/windows/check.gd", "tests/test_paths.gd", "tests_perf/bench.gd",
			"addons/gut/gut_cmdln.gd", "scenes/exploration/preview.tscn", "scenes/levels/live_camp.gd",
			"pigment81/live_camp.tscn"]:
		assert_true(_matches(path, skip), path)
	for path: String in ["scenes/main.tscn", "scenes/exploration/exploration.gd", "core/world.gd",
			"scenes/draft.tscn", "scenes/draft.gd", "fonts/text.ttf", "weather/front.gd",
			"default_bus_layout.tres", "audio/menu/menu_theme.ogg"]:
		assert_false(_matches(path, skip), path)


func test_local_draft_launch_uses_the_release_entry_point() -> void:
	var command := FileAccess.get_file_as_string("res://play_srok.bat")
	assert_true(command.contains("--path . -- --draft"))
	assert_false(command.contains("res://scenes/draft.tscn"))


func _matches(path: String, filters: String) -> bool:
	for pattern: String in filters.split(",", false):
		if path.matchn(pattern.strip_edges()):
			return true
	return false
