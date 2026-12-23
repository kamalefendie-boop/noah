extends GutTest
## Шрифты по ролям (#527): файлы названы в одном месте, буквы и знаки на месте, размеры карт и окон держатся.

const SIGNS: String = "АБВГДЕЁЖЗИЙКЛМНОПРСТУФХЦЧШЩЪЫЬЭЮЯабвгдеёжзийклмнопрстуфхцчшщъыьэюя0123456789«»—–…№•·✦●→"


func test_every_role_has_the_letters() -> void:
	for font: Font in [Lettering.TEXT, Lettering.BOLD, Lettering.ITALIC, Lettering.TITLE]:
		var lost: String = ""
		for i: int in range(SIGNS.length()):
			if not (font as FontFile).get_supported_chars().contains(SIGNS[i]):
				lost += SIGNS[i]
		assert_eq(lost, "", font.resource_path)


func test_font_files_are_named_only_here() -> void:
	var found: Array[String] = []
	_scan("res://scenes", found)
	_scan("res://core", found)
	assert_eq(found, ["res://scenes/lettering.gd"] as Array[String])


func _scan(folder: String, found: Array[String]) -> void:
	for file: String in DirAccess.get_files_at(folder):
		if file.ends_with(".gd"):
			var text: String = FileAccess.get_file_as_string(folder.path_join(file))
			if text.contains(".ttf") or text.contains("SystemFont.new"):
				found.append(folder.path_join(file))
	for inner: String in DirAccess.get_directories_at(folder):
		_scan(folder.path_join(inner), found)


func test_journal_tabs_show_whole_words() -> void:
	TestKit.reset()
	var hud: Hud = Hud.new()
	add_child_autofree(hud)
	hud.show_journal_page("Память")
	await wait_process_frames(3)
	for tab: BaseButton in hud._journal_tabs.get_buttons():
		var b: Button = tab as Button
		var words: float = b.get_theme_font("font").get_string_size(b.text, HORIZONTAL_ALIGNMENT_LEFT, -1, b.get_theme_font_size("font_size")).x
		var icon: float = float(b.get_theme_constant("icon_max_width") + b.get_theme_constant("h_separation")) if b.icon != null else 0.0
		var edge: float = b.get_theme_stylebox("normal").get_minimum_size().x
		assert_lte(words + icon + edge, b.size.x, "вкладка «%s» целиком" % b.text)
	TestKit.reset()
