class_name MenuBackdrop
extends Control
## Фон и музыка главного меню (#333). Места под файлы — data/menu.json: положил сцену фона и музыку
## по путям — подключились сами. Нет фона — тёмная заливка, нет музыки — тишина, нет логотипа — надпись.

const FILE: String = "res://data/menu.json"
const DARK: Color = Color("100f0d")

static var _d: Dictionary = {}

var music: AudioStreamPlayer
var background: Node = null


static func data() -> Dictionary:
	if _d.is_empty():
		var raw: Variant = ArcData.load_json(FILE)
		_d = raw if raw is Dictionary else {}
	return _d


static func title() -> String:
	return str(data().get("title", "Servant"))


## Логотип, если картинка уже лежит по пути из menu.json; иначе null — меню пишет название надписью.
static func logo() -> Texture2D:
	var path: String = str(data().get("logo", ""))
	return load(path) as Texture2D if path != "" and ResourceLoader.exists(path) else null


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var dark: ColorRect = ColorRect.new()
	dark.color = DARK
	dark.mouse_filter = Control.MOUSE_FILTER_IGNORE
	dark.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(dark)
	var scene_path: String = str(data().get("background", ""))
	if scene_path != "" and ResourceLoader.exists(scene_path) and not ScreenFade.instant():
		var packed: PackedScene = load(scene_path) as PackedScene
		if packed != null:
			# Своя сцена со своей камерой — в отдельном окне, чтобы не смешаться с миром игры.
			var holder: SubViewportContainer = SubViewportContainer.new()
			holder.stretch = true
			holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
			holder.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
			add_child(holder)
			var view: SubViewport = SubViewport.new()
			view.own_world_3d = true
			holder.add_child(view)
			background = packed.instantiate()
			view.add_child(background)
	music = AudioStreamPlayer.new()
	var music_path: String = str(data().get("music", ""))
	if music_path != "" and ResourceLoader.exists(music_path):
		music.stream = load(music_path) as AudioStream
	music.volume_db = float(data().get("music_db", -10.0))
	var bus: String = str(data().get("music_bus", "Master"))
	music.bus = bus if AudioServer.get_bus_index(bus) >= 0 else "Master"
	add_child(music)
	if music.stream != null and not ScreenFade.instant():
		music.play()


## Музыка гаснет вместе с экраном (seconds — сколько), с ней и звук фона.
func fade_music(seconds: float) -> void:
	if background != null and background.has_method("fade_sound"):
		background.call("fade_sound", seconds)
	if music == null or not music.playing:
		return
	if seconds <= 0.0:
		music.stop()
		return
	var t: Tween = create_tween()
	t.tween_property(music, "volume_db", -60.0, seconds)
	t.tween_callback(music.stop)
