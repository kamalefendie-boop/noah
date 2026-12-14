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
	for path: String in ["data/arcs.json", "data/arc1/paths/sample.json", "data/arc1/dialogues/sample.dialogue"]:
		assert_true(_matches(path, keep), path)
		assert_false(_matches(path, skip), path)
	for path: String in ["tools/windows/check.gd", "tests/test_paths.gd", "tests_perf/bench.gd",
			"addons/gut/gut_cmdln.gd", "scenes/proto/hybrid_test.tscn", "scenes/exploration/preview.tscn"]:
		assert_true(_matches(path, skip), path)
	for path: String in ["scenes/camp.tscn", "scenes/exploration/exploration.gd", "core/world.gd"]:
		assert_false(_matches(path, skip), path)


func _matches(path: String, filters: String) -> bool:
	for pattern: String in filters.split(",", false):
		if path.matchn(pattern.strip_edges()):
			return true
	return false
