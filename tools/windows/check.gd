extends SceneTree
## Внешняя проверка готового пакета. Этот скрипт не входит в игру.


func _initialize() -> void:
	call_deferred("_check")


func _check() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	if args.size() != 3 or not args[0].begins_with("NoahSmoke-") \
			or OS.get_user_data_dir().replace("\\", "/").get_file() != args[0]:
		_fail("Не подтверждён отдельный профиль")
		return
	if not OS.has_feature("windows") or FileAccess.file_exists("res://project.godot"):
		_fail("Требуется экспортированный пакет на Windows")
		return
	var files: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(args[1]))
	if not files.has("res://data/arcs.json") or not files.has("res://docs/art/ground/ground_layout.json"):
		_fail("Нет списка игровых данных")
		return
	for path: String in files:
		if FileAccess.get_sha256(path) != files[path]:
			_fail("Данные в пакете отличаются от исходных")
			return
	for folder: String in ["tests", "tests_perf", "tools", "addons"]:
		if DirAccess.dir_exists_absolute("res://" + folder):
			_fail("Обнаружен служебный каталог")
			return
	# Из исходников росписи нужен лишь один JSON. Его читают сетка лагеря, трава и атлас.
	for path: String in ["res://docs", "res://docs/art", "res://docs/art/ground"]:
		var entries: PackedStringArray = DirAccess.get_directories_at(path) + DirAccess.get_files_at(path)
		if entries.size() != 1 or not "res://docs/art/ground/ground_layout.json".begins_with(path + "/" + entries[0]):
			_fail("Лишние материалы в папке росписи")
			return
	for resource: String in ["res://scenes/main.tscn", "res://scenes/draft.tscn", "res://fonts/text.ttf"]:
		if load(resource) == null:
			_fail("Не загружается ресурс из пакета: " + resource)
			return
	var routes_to: Dictionary = {"Music": "Master", "Effects": "Master", "Ambience": "Master",
			"Voices": "Master", "Outside": "Ambience", "MusicMood": "Music",
			"WallEffects": "Effects", "WallVoices": "Voices", "WallAmbience": "Outside"}
	for bus: String in routes_to:
		var index: int = AudioServer.get_bus_index(bus)
		if index < 1 or str(AudioServer.get_bus_send(index)) != routes_to[bus]:
			_fail("Неверная маршрутизация звука: " + bus)
			return
	for sound: String in ["res://audio/menu/menu_theme.ogg", "res://assets/sound/ambience/amb_camp.ogg"]:
		var stream: AudioStream = load(sound) as AudioStream
		if stream == null or stream.get_length() <= 0.0:
			_fail("Не загружается звук: " + sound)
			return
	var world: Node = root.get_node("World")
	var state: Node = root.get_node("WorldState")
	var head: Node = root.get_node("Head")
	var loop: Node = root.get_node("LoopManager")
	var arc: Script = load("res://core/arc_data.gd")
	var paths: Script = load("res://core/paths.gd")
	if not world.data_errors.is_empty():
		_fail("Не удалось загрузить игровые данные")
		return
	arc.arcs_override = [arc.TEST_ARC.duplicate()]
	arc.use_arc(arc.first_arc_id())
	world.reset()
	if not world.data_errors.is_empty() or root.get_node("Dialogues").dialogues.is_empty():
		_fail("Не загрузились тестовые данные или диалоги")
		return
	loop.reset("user://probe.json")
	loop.new_game(12345)
	if head.life != 1 or not FileAccess.file_exists(loop.save_path):
		_fail("Новая игра не запустилась")
		return
	# Пролог ещё не имеет точки возврата. Смерть проверяем отдельно из первого снимка.
	var point: String = arc.first_point_id()
	head.current_point = point
	loop.restart_life("load")
	var life: int = head.life
	world.submit("debug_die:debug")
	world.step()
	if point.is_empty() or head.life != life + 1 or head.current_point != point or not state.noah_frozen():
		_fail("Не подтверждён возврат после смерти")
		return
	if not loop.save():
		_fail("Не удалось сохранить игру")
		return
	var fingerprint: String = state.fingerprint()
	head.life = 0
	state.step += 1
	loop.boot()
	if head.life != life + 1 or state.fingerprint() != fingerprint:
		_fail("Сохранение не восстановилось")
		return
	loop.booted = false
	var routes: Array[Dictionary] = paths.load_all()
	if routes.is_empty():
		_fail("Нет контрольных путей")
		return
	for route: Dictionary in routes:
		var result: Dictionary = paths.run(route)
		if result["died"] or result["outcome"] != route["outcome"] or not result["missing_keys"].is_empty():
			_fail("Путь не пришёл к заданному исходу")
			return
	var report: FileAccess = FileAccess.open(args[2], FileAccess.WRITE)
	if report == null:
		_fail("Не удалось записать результат")
		return
	report.store_line("OK files=%d paths=%d" % [files.size(), routes.size()])
	report.close()
	quit()


func _fail(reason: String) -> void:
	printerr(reason)
	quit(1)
