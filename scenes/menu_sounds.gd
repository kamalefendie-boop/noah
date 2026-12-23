class_name MenuSounds
extends Node
## Звуки кнопок меню (#344): места под файлы — data/menu.json (sound_move, sound_press, sound_back,
## sound_db, sound_bus). Положил файл по пути — играет; нет файла — тишина. Главное меню и пауза.
## Наведение мышью и стрелки — move, нажатие — press, «Назад», «Отмена» и Esc — back.

const KINDS: Array[String] = ["move", "press", "back"]
## Метка кнопки со своим звуком нажатия: общий щелчок Sfx на ней молчит (#551).
const OWN: StringName = &"own_press_sound"
const NAV: Array[String] = ["ui_up", "ui_down", "ui_left", "ui_right", "ui_focus_next", "ui_focus_prev"]

var player: AudioStreamPlayer
var streams: Dictionary = {}
## Что сыграно последним — для тестов (звук без файла тоже отмечается).
var last: String = ""


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS  # пауза стоит, меню звучит
	player = AudioStreamPlayer.new()
	var data: Dictionary = MenuBackdrop.data()
	var bus: String = str(data.get("sound_bus", "Effects"))
	player.bus = bus if AudioServer.get_bus_index(bus) >= 0 else "Master"
	var db: Variant = data.get("sound_db", 0.0)
	player.volume_db = float(db) if db is float or db is int else 0.0
	add_child(player)
	for kind: String in KINDS:
		var path: String = str(data.get("sound_" + kind, ""))
		if path != "" and ResourceLoader.exists(path):
			var stream: AudioStream = load(path) as AudioStream
			if stream != null:
				streams[kind] = stream


## Кнопка звучит: наведение — move, нажатие — press или back.
func attach(b: Button, kind: String = "press") -> void:
	b.mouse_entered.connect(func() -> void:
		if not b.disabled and b.is_visible_in_tree():
			play("move"))
	b.pressed.connect(func() -> void: play(kind))
	if streams.has(kind):
		b.set_meta(OWN, true)


## Ввод меню: стрелки — move, Esc — back. Ввод не поглощает.
func nav(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		play("back")
		return
	for action: String in NAV:
		if event.is_action_pressed(action):
			play("move")
			return


func play(kind: String) -> void:
	last = kind
	var stream: AudioStream = streams.get(kind) as AudioStream
	if stream == null or player == null:
		return
	player.stream = stream
	player.play()
