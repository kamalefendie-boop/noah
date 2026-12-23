extends CanvasLayer
## Экран, графика, звук и краткий монитор производительности (#328; решение автора 18.12).
## Только показ: применяет Settings к окну, вьюпорту и шинам звука; мир и детерминизм не трогает.
## Живёт как автозагрузка, поэтому переживает переход «меню ↔ игра» (перезагрузку сцены).

## Тени по уровню: размер карты теней; off — тени у солнца выключены.
const SHADOW_ATLAS: Dictionary = {"low": 2048, "high": 4096}
## Сколько секунд копится замер монитора до новой строки.
const SAMPLE: float = 0.5

const Ink = preload("res://scenes/exploration/ink.gd")

var _label: Label
var _frames: int = 0
var _time: float = 0.0
var _worst: float = 0.0
var _focused: bool = true
## Режим и размер окна, поставленные последними.
var _screen: Array = []


func _ready() -> void:
	use_game_font()
	layer = 120
	process_mode = Node.PROCESS_MODE_ALWAYS
	_label = Label.new()
	_label.position = Vector2(6, 2)
	_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_label.add_theme_font_size_override("font_size", 12)
	_label.add_theme_color_override("font_color", Color("e9d9b4"))
	_label.add_theme_constant_override("outline_size", 4)
	_label.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
	_label.visible = false
	add_child(_label)
	get_tree().node_added.connect(_on_node_added)
	Settings.load_once()
	apply_all()


## Один шрифт на весь интерфейс (#514): мысли, строки, подсказки, подписи в мире и обычные кнопки — тем же
## шрифтом, что нижняя панель. ✦, →, ● в нём есть, прочие знаки — из прежнего шрифта Godot
## и шрифтов системы.
static func use_game_font() -> void:
	var font: Font = Ink.font()
	var engine: Font = ThemeDB.fallback_font
	if font == null or engine == font:
		return
	font.fallbacks = [engine]
	ThemeDB.fallback_font = font
	ThemeDB.get_default_theme().default_font = font


## Применить всё: окно, графику, звук, монитор. Зовётся при старте и при каждой смене настройки.
func apply_all() -> void:
	apply_screen()
	apply_graphics()
	apply_audio()
	_label.visible = Settings.perf_monitor
	if _label.visible:
		_label.text = ""


func apply_screen() -> void:
	if DisplayServer.get_name() == "headless":
		Engine.max_fps = Settings.max_fps
		return
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_ENABLED if Settings.vsync else DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = Settings.max_fps
	if not screen_changed():
		return
	var mode: DisplayServer.WindowMode = DisplayServer.WINDOW_MODE_WINDOWED
	if Settings.window_mode == "fullscreen":
		mode = DisplayServer.WINDOW_MODE_EXCLUSIVE_FULLSCREEN
	elif Settings.window_mode == "borderless":
		mode = DisplayServer.WINDOW_MODE_FULLSCREEN
	if DisplayServer.window_get_mode() != mode:
		DisplayServer.window_set_mode(mode)
	if mode == DisplayServer.WINDOW_MODE_WINDOWED:
		var want: Vector2i = Settings.window_size_vec()
		var screen: Rect2i = DisplayServer.screen_get_usable_rect()
		want = want.min(screen.size)
		if DisplayServer.window_get_size() != want:
			DisplayServer.window_set_size(want)
			DisplayServer.window_set_position(screen.position + (screen.size - want) / 2)


## Сменились ли с прошлого раза режим и размер окна. Нет — окно не трогаем (#551): растянутое руками
## не прыгает обратно от любой другой настройки.
func screen_changed() -> bool:
	var now: Array = [Settings.window_mode, Settings.window_size_vec()]
	if now == _screen:
		return false
	_screen = now
	return true


func apply_graphics() -> void:
	var vp: Viewport = get_viewport()
	vp.msaa_3d = {0: Viewport.MSAA_DISABLED, 2: Viewport.MSAA_2X, 4: Viewport.MSAA_4X}.get(Settings.msaa, Viewport.MSAA_DISABLED)
	vp.scaling_3d_scale = Settings.render_scale
	if SHADOW_ATLAS.has(Settings.shadows):
		RenderingServer.directional_shadow_atlas_set_size(int(SHADOW_ATLAS[Settings.shadows]), true)
	for light: Node in get_tree().root.find_children("*", "DirectionalLight3D", true, false):
		_shade(light as DirectionalLight3D)


func apply_audio() -> void:
	for bus: String in Settings.BUSES:
		var i: int = AudioServer.get_bus_index(bus)
		if i < 0:
			continue
		var v: float = float(Settings.volume.get(bus, 1.0))
		AudioServer.set_bus_mute(i, v <= 0.0 or (bus == "Master" and not _focused and not Settings.sound_unfocused))
		AudioServer.set_bus_volume_db(i, linear_to_db(maxf(v, 0.0001)))
	for i: int in AudioServer.get_bus_effect_count(0):  # «моно» (#576)
		if AudioServer.get_bus_effect(0, i) is AudioEffectStereoEnhance:
			AudioServer.set_bus_effect_enabled(0, i, Settings.mono)


## Солнце, появившееся позже (сцена мира пересоздаётся после возврата), получает ту же настройку теней.
func _on_node_added(node: Node) -> void:
	if node is DirectionalLight3D:
		_shade(node as DirectionalLight3D)


## Свет держит, были ли у него тени задуманы; «выкл» гасит только их.
func _shade(light: DirectionalLight3D) -> void:
	if not light.has_meta("shadow_planned"):
		light.set_meta("shadow_planned", light.shadow_enabled)
	light.shadow_enabled = bool(light.get_meta("shadow_planned")) and Settings.shadows != "off"


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT or what == NOTIFICATION_APPLICATION_FOCUS_IN:
		_focused = what == NOTIFICATION_APPLICATION_FOCUS_IN
		apply_audio()


## Краткий монитор: кадры в секунду, среднее и худшее время кадра за полсекунды, память.
func _process(delta: float) -> void:
	if not _label.visible:
		return
	_frames += 1
	_time += delta
	_worst = maxf(_worst, delta)
	if _time < SAMPLE:
		return
	_label.text = line(_frames / _time, _time / _frames * 1000.0, _worst * 1000.0,
			Performance.get_monitor(Performance.MEMORY_STATIC) / 1048576.0)
	_frames = 0
	_time = 0.0
	_worst = 0.0


## Строка монитора: «60 к/с · 16,7 мс (худший 21,0) · 310 МБ».
static func line(fps: float, avg_ms: float, worst_ms: float, mb: float) -> String:
	return ("%d к/с · %.1f мс (худший %.1f) · %d МБ" % [roundi(fps), avg_ms, worst_ms, roundi(mb)]).replace(".", ",")
