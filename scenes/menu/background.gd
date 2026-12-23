extends TextureRect
## Живой фон главного меню (#347): лагерь у костра в ту часть суток, где остановилось сохранение; без
## сохранения — вечер. Кадры сняты с настоящей игры: сам лагерь в меню не грузится, и вход остаётся
## быстрым. Огонь, искры, дым и медленную камеру даёт шейдер; его время начинается с нуля, поэтому
## меню каждый раз открывается одним и тем же мигом. «Спокойный флешбек» останавливает камеру.

const SHOTS: Dictionary = {
	"morning": "res://scenes/menu/camp_morning.jpg",
	"noon": "res://scenes/menu/camp_noon.jpg",
	"evening": "res://scenes/menu/camp_evening.jpg",
	"night": "res://scenes/menu/camp_night.jpg",
	"deep_night": "res://scenes/menu/camp_deep_night.jpg",
}
## Насколько заметен огонь: днём бледнее.
const GLOW: Dictionary = {"morning": 0.45, "noon": 0.3, "evening": 1.0, "night": 1.0, "deep_night": 1.0}
const NO_SAVE: String = "evening"
## Полный ход камеры туда и обратно, секунд.
const PAN_SECONDS: float = 70.0
const CRACKLE: String = "res://assets/sound/world/fire_near.ogg"

var part: String = NO_SAVE
var time: float = 0.0
var crackle: AudioStreamPlayer
var _ink: ShaderMaterial


## Часть суток из сохранения; нет файла или он негодный — вечер у костра.
static func saved_part() -> String:
	var world: Variant = SaveFile.read(LoopManager.save_path).get("world")
	var step: Variant = (world as Dictionary).get("step") if world is Dictionary else null
	if not (step is float or step is int) or int(step) < 0:
		return NO_SAVE
	return Clock.day_part(int(step))


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	part = saved_part()
	texture = load(str(SHOTS.get(part, SHOTS[NO_SAVE]))) as Texture2D
	_ink = ShaderMaterial.new()
	_ink.shader = preload("res://scenes/menu/camp.gdshader")
	_ink.set_shader_parameter("paint", texture)
	_ink.set_shader_parameter("art_ratio", texture.get_size().aspect())
	_ink.set_shader_parameter("glow", float(GLOW.get(part, 1.0)))
	material = _ink
	crackle = AudioStreamPlayer.new()
	crackle.bus = "Ambience"
	crackle.volume_db = float(MenuBackdrop.data().get("fire_db", -8.0))
	if ResourceLoader.exists(CRACKLE):
		crackle.stream = Sfx.loop_stream(load(CRACKLE) as AudioStream)
	add_child(crackle)
	if crackle.stream != null and not ScreenFade.instant():
		crackle.play()
	advance(0.0)


func _process(delta: float) -> void:
	advance(delta)


func advance(delta: float) -> void:
	time += delta
	var pan: Vector2 = Vector2.ZERO
	if not Settings.calm_flashback_on():
		var turn: float = TAU * time / PAN_SECONDS
		pan = Vector2(sin(turn), 0.6 * sin(turn * 0.5))
	_ink.set_shader_parameter("t", time)
	_ink.set_shader_parameter("drift", pan)
	_ink.set_shader_parameter("view_size", size)


## Огонь стихает вместе с музыкой меню.
func fade_sound(seconds: float) -> void:
	if not crackle.playing:
		return
	if seconds <= 0.0:
		crackle.stop()
		return
	create_tween().tween_property(crackle, "volume_db", -60.0, seconds)
