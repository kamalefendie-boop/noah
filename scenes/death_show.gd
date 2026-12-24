class_name DeathShow
extends CanvasLayer
## Подача смерти и возврата («Летопись», раздел 5): только интерфейс, в мир не пишет и на шаги мира
## не влияет. Мир к началу показа уже восстановлен и записан на диск (LoopManager.resolve_death).
## Числа подачи — data/death_show.json (conf()).
##
## 1. До удара камера держит скользящее окно. При смерти вид замирает (WorldView.hold), Ной падает
##    назад или вперёд на малой скорости, цвет уходит в чернила, звук глохнет, конус зрения
##    сужается. Вторая камера у глаз Ноя (SubViewport) пишет кадры с временем
##    в миллисекундах в user://deaths/<номер смерти>/ (p — до, t — после удара, before.wav — звук игры).
## 2. При возврате — непрерывный повтор глазами Ноя. Старые снимки без меток — нарезка
##    с ограничением резких смен по ux U29. Чернильный шейдер общий для обоих вариантов.
##    «Спокойный флешбек» (Settings.calm_flashback) — кадры дольше, без врезок, переходы плавные.
## 3. Ролик «глаза Ноя» под стук сердца, затем пробуждение — вдох, движение к месту раны, взгляд на руки и отъезд камеры.
## 4. Фантомная боль — портретом Ноя (лицо phantom.face и оттенок), пока не пройдут phantom.seconds
##    игры после возврата: камп читает noah_face() и phantom_tint(). Край экрана занят тоном места.
## Без графики (headless) ничего не снимается и не пишется; показ выключен (force_show — для тестов).

signal death_shown
signal flashback_done
## Глаза распахнулись — и сразу лагерь (#522): мир снова идёт, а Ной ещё не вдохнул.
signal back_in_camp

enum Phase { IDLE, DYING, FLASHBACK, EYES, WAKING }

## Возврат (решение автора 24.12.2026, #522): воспоминание идёт под закрытыми веками Ноя и обрывается
## на полуслове, когда веки дрогнули. Глаза приоткрылись, открылись, распахнулись в ужасе (#617); ещё миг —
## и без затемнения обычный день. Глаза — рисунки автора, удар сердца в звуке возврата приходится
## на распахнутые. Числа — раздел eyes.
const EYES_PATH: String = "res://assets/video/eyes/%s"
var _eyes: TextureRect
var _eyes_closed: Texture2D
var _eyes_half: Texture2D
var _eyes_look: Texture2D
var _eyes_open: Texture2D
var _beat: AudioStreamPlayer
var _cinema: ColorRect
var _day: ColorRect
var _eye_time: float = 0.0  # от мига, когда глаза распахнулись; меньше нуля — ещё открываются
var _open_at: float = 0.0  # секунда воспоминания, на которой оно обрывается
var _under_lids: bool = false
var _shut: float = 0.0
var _hard: bool = false
var _gasped: bool = false

const Memory = preload("res://scenes/death_memory.gd")
const Sound = preload("res://scenes/death_sound.gd")
var _memory: Memory
var _sound: Sound
var _live: WorldView
var _cfg: Dictionary
var _silent: float = 0.0
var _landed: bool = false
## Лужа под раной (#626): появилась ли, где она. Тело ещё проскальзывает после удара о землю — ждём, пока ляжет.
const POOL_AFTER: float = 0.2
var _bled: bool = false
var _pool: WorldView.Wash.Mark = null
var _edited: bool = false
var _repeat: bool = false
var _awake: float = 0.0
var _wake_length: float = 0.0
var _echoes: Array[Texture2D] = []
var _impact_sound: bool = false
## Фирменный звук возврата уже запущен в этом флешбеке (обрыв клипа ложится на конец флешбека).
var _motif_played: bool = false
var _stress: int = 0
var _was_recording: bool = false
var _recall_way: String = ""


const DATA_PATH: String = "res://data/death_show.json"
const MOTIF_PATH: String = "res://assets/audio/return/motif_%s.wav"
## Камера глаз (техника, не подгонка).
const EYE_NEAR: float = 0.05
const EYE_FOV: float = 75.0
const FRAMES_DIR: String = "user://deaths/"
## Сжатие кадров смерти: PNG в четыре раза меньшей картинки пишется втрое дольше.
const JPG: float = 0.94
const INK_SHADER: String = "res://shaders/death_ink.gdshader"
const FLASHBACK_SHADER: String = "res://shaders/flashback.gdshader"
const INK: Color = Color(0.05, 0.04, 0.035)

## Тесты: показ и без графики (кадров всё равно нет — снимать нечем).
var force_show: bool = false
var phase: Phase = Phase.IDLE

var _t: float = 0.0
var _len: float = 0.0
var _contact: float = 0.0
var _fade_from: float = 0.0
var _fade_end: float = 0.0
var _info: Dictionary = {}
var _view: WorldView
var _next_sample: int = 0
var _paths: Array[String] = []
var _vp: SubViewport
var _eye: Camera3D
var _ink: ColorRect
var _ink_mat: ShaderMaterial
var _blocker: Control
var _flash_bg: ColorRect
var _flash: TextureRect
var _flash_mat: ShaderMaterial
var _cuts: Array[Dictionary] = []
var _cut_i: int = -1
var _cut_t: float = 0.0
var _cut_all: float = 0.0  # от начала воспоминания (_cut_t у нарезки сбрасывается)
var _film: Array[String] = []
var _times: Array[float] = []
var _frame_i: int = -1
var _next_frame: Texture2D
var _flash_left: float = 0.0
var _flash_bleed: float = 0.0
var _calm: bool = false
var _phantom_left: float = 0.0

static var _conf: Dictionary = {}


## Есть чем снимать: не headless (рендер-заглушка картинку не отдаёт).
static func can_capture() -> bool:
	return DisplayServer.get_name() != "headless"


# --- числа подачи (data/death_show.json) ----------------------------------------------------

## Разобранный data/death_show.json (читается раз за запуск).
static func conf() -> Dictionary:
	if _conf.is_empty():
		var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(DATA_PATH))
		if data is Dictionary:
			_conf = data
		else:
			push_error("death_show.json: не прочитать")
			_conf = {"_broken": true}
	return _conf


## Число из раздела (section "" — с верхнего уровня). Нет — ошибка и 0.
static func num(section: String, key: String) -> float:
	var d: Variant = conf() if section == "" else conf().get(section, {})
	if not (d is Dictionary) or not ((d as Dictionary).get(key) is float or (d as Dictionary).get(key) is int):
		push_error("death_show.json: нет числа %s.%s" % [section, key])
		return 0.0
	return float((d as Dictionary)[key])


## Путь к клипу фирменного звука возврата (раздел motif). Пусто — раздел неверный.
static func motif_path() -> String:
	var m: Variant = conf().get("motif", null)
	if not (m is Dictionary):
		return ""
	return MOTIF_PATH % str((m as Dictionary).get("clip", ""))


## Ошибки раздела motif: выбранный клип из списка, у каждого есть файл, громкость и обрыв в пределах.
static func check_motif() -> Array[String]:
	var errors: Array[String] = []
	var m: Variant = conf().get("motif", null)
	if not (m is Dictionary):
		return ["death_show.json: нет раздела motif"]
	var d: Dictionary = m
	var clips: Variant = d.get("clips", null)
	if not (clips is Array) or (clips as Array).is_empty():
		return ["death_show.json: motif.clips — непустой список"]
	if not (clips as Array).has(d.get("clip", "")):
		errors.append("death_show.json: motif.clip должен быть одним из motif.clips")
	for clip: Variant in clips:
		if not ResourceLoader.exists(MOTIF_PATH % str(clip)):
			errors.append("death_show.json: нет файла звука %s" % (MOTIF_PATH % str(clip)))
	var gain: Variant = d.get("gain", null)
	if not (gain is float or gain is int) or float(gain) <= 0.0 or float(gain) > 1.0:
		errors.append("death_show.json: motif.gain — доля громкости больше 0 и не больше 1")
	for key: String in ["under", "under_seconds", "gasp"]:
		var part: Variant = d.get(key, null)
		if not (part is float) or float(part) <= 0.0 or float(part) > 1.0:
			errors.append("death_show.json: motif.%s — больше 0 и не больше 1" % key)
	var cut: Variant = d.get("cut", null)
	if not (cut is float or cut is int) or float(cut) <= 0.0:
		errors.append("death_show.json: motif.cut — секунда обрыва больше 0")
	elif errors.is_empty():
		for clip: Variant in clips:
			var stream: AudioStream = load(MOTIF_PATH % str(clip)) as AudioStream
			if stream == null or float(cut) >= stream.get_length():
				errors.append("death_show.json: motif.cut за концом клипа %s" % str(clip))
	return errors


## Ошибки раздела eyes: рисунки и удар на месте, веки закрываются раньше обрыва, открыться успевают под звук возврата.
static func check_eyes() -> Array[String]:
	var errors: Array[String] = []
	for file: String in ["closed.png", "half.png", "look.png", "open.png", "beat.wav"]:
		if not ResourceLoader.exists(EYES_PATH % file):
			errors.append("death_show.json: нет файла %s" % (EYES_PATH % file))
	var d: Dictionary = conf().get("eyes", {})
	for key: String in ["closed", "closed_repeat", "rise", "half", "look", "horror", "repeat_pace", "alone", "breathless", "wake", "day_seconds", "closed_width", "open_width", "memory_dim"]:
		if not (d.get(key) is float) or float(d[key]) <= 0.0:
			return errors + (["death_show.json: eyes.%s — число больше 0" % key] as Array[String])
	for key: String in ["closed", "closed_repeat"]:
		if float(d.rise) >= float(d[key]) or float(d[key]) >= num("memory", "repeat_length") - num("memory", "hold"):
			errors.append("death_show.json: eyes.%s — внутри воспоминания и дольше eyes.rise" % key)
	if float(d.half) + float(d.look) >= num("motif", "cut") + num("motif", "heart"):
		errors.append("death_show.json: eyes.half и eyes.look длиннее звука возврата до удара сердца")
	if float(d.repeat_pace) > 1.0:
		errors.append("death_show.json: eyes.repeat_pace — не больше 1")
	if float(d.breathless) >= float(d.wake):
		errors.append("death_show.json: eyes.breathless — меньше eyes.wake")
	if float(d.get("alone_from", 0)) < 2.0:
		errors.append("death_show.json: eyes.alone_from — от 2")
	return errors


## Ошибки данных подачи (тест): всё, что читает сцена, на месте и в своих пределах.
static func check() -> Array[String]:
	var errors: Array[String] = []
	var need: Dictionary = {
		"dying": ["new_seconds", "repeat_seconds", "slow_new", "slow_repeat", "muffle_hz", "muffle_db",
				"capture_fps", "eye_size", "live_size", "ink_strength", "fade_delay", "fade_end", "fade_delay_new", "fade_end_new"],
		"flashback": ["base_seconds", "per_stage_seconds", "max_seconds", "fade_seconds", "max_flips_per_second",
				"replay_speed", "last_cut_factor", "last_min_frames", "ink_strength", "blur_px", "shadow_lift"],
		"calm": ["cut_seconds", "blend_seconds"],
		"memory": ["history", "fps", "max_source", "rush", "slow", "lead", "lead_repeat", "hit_span",
				"hand_span", "pace", "hold", "length", "repeat_length", "silence", "short_silence", "wake", "short_wake",
				"close_size", "death_size", "face_height", "fall_follow", "inertia", "calm_volume",
				"fast_breath", "recall_gain", "recall_pitch", "shake", "shoulder_lift", "light_in", "max_edit"],
		"phantom": ["seconds"],
	}
	for section: String in need:
		var d: Variant = conf().get(section, null)
		if not (d is Dictionary):
			errors.append("death_show.json: нет раздела %s" % section)
			continue
		for key: String in need[section]:
			var v: Variant = (d as Dictionary).get(key)
			if not (v is float or v is int):
				errors.append("death_show.json: %s.%s — не число" % [section, key])
	if not (conf().get("keep_deaths") is float) or int(conf().get("keep_deaths", 0)) < 1:
		errors.append("death_show.json: keep_deaths — целое от 1")
	errors.append_array(check_motif())
	errors.append_array(check_eyes())
	if errors.is_empty():
		var memory: Dictionary = conf().memory
		for field: String in need.memory:
			if float(memory[field]) <= 0.0:
				errors.append("death_show.json: memory.%s должно быть положительным" % field)
		if float(memory.history) * float(memory.fps) > 90.0 or float(memory.length) + fade_seconds() > float(memory.max_edit) + 0.00001:
			errors.append("death_show.json: слишком длинная запись или флешбек")
		if float(memory.slow) > 0.0:
			var reserved: float = (float(memory.hit_span) + float(memory.hand_span)) / float(memory.slow) + float(memory.hold)
			if (float(memory.repeat_length) > float(memory.length)
					or float(memory.repeat_length) <= reserved + float(memory.lead_repeat)
					or float(memory.length) <= reserved + float(memory.lead)):
				errors.append("death_show.json: для падения между замедлениями не осталось времени")
		for kind: String in ["", "_new"]:
			if num("dying", "fade_delay" + kind) < 0.0 or num("dying", "fade_delay" + kind) >= num("dying", "fade_end" + kind):
				errors.append("death_show.json: неверное время затухания после приземления (fade_delay%s)" % kind)
		if num("dying", "capture_fps") < 1.0 or num("dying", "capture_fps") > 30.0:
			errors.append("death_show.json: частота записи от 1 до 30 кадров/с")
		var speed: float = num("flashback", "replay_speed")
		if speed <= 0.0 or maxf(dying_seconds(true), dying_seconds(false)) / speed + fade_seconds() > 3.0:
			errors.append("death_show.json: повтор с затуханием должен уложиться в три секунды")
		for section: String in ["dying", "flashback"]:
			if num(section, "ink_strength") < 0.0 or num(section, "ink_strength") > 1.0:
				errors.append("death_show.json: %s.ink_strength — от 0 до 1" % section)
		if num("dying", "live_size") < 1 or num("dying", "live_size") > num("dying", "eye_size") or num("dying", "eye_size") > 2048:
			errors.append("death_show.json: неверное разрешение камеры глаз")
		if num("flashback", "max_seconds") > 3.0:
			errors.append("death_show.json: flashback.max_seconds — не больше трёх секунд")
		if num("flashback", "max_flips_per_second") < 1.0 or num("flashback", "max_flips_per_second") > 3.0:
			errors.append("death_show.json: flashback.max_flips_per_second — от 1 до 3 (ux U29)")
		if num("flashback", "last_cut_factor") <= 1.0:
			errors.append("death_show.json: flashback.last_cut_factor — больше 1 (последняя смерть дольше)")
		var face: Variant = (conf()["phantom"] as Dictionary).get("face")
		if not (face is String) or Portraits.texture("noah", str(face)) == null:
			errors.append("death_show.json: phantom.face — лицо из art/portraits/noah")
		var tint: Variant = (conf()["phantom"] as Dictionary).get("tint")
		if not (tint is Array) or (tint as Array).size() != 3:
			errors.append("death_show.json: phantom.tint — три числа")
	return errors


## Исходная шкала анимации в секундах. Съёмка заканчивается при полном затемнении.
static func dying_seconds(is_new: bool) -> float:
	return num("dying", "new_seconds" if is_new else "repeat_seconds")


## Кадры последних скольких смертей хранятся на диске.
static func keep_deaths() -> int:
	return maxi(1, int(num("", "keep_deaths")))


## Длина флешбека на стадии stage (вместе с затуханием): растёт со стадией, не больше max_seconds.
static func flashback_seconds(stage: int) -> float:
	return minf(num("flashback", "max_seconds"),
			num("flashback", "base_seconds") + num("flashback", "per_stage_seconds") * float(stage))


static func fade_seconds() -> float:
	return num("flashback", "fade_seconds")


## Самый короткий кадр нарезки: так, чтобы смен кадра было не больше max_flips_per_second за
## любую секунду (с запасом на округление).
static func min_cut() -> float:
	return 1.01 / maxf(1.0, num("flashback", "max_flips_per_second"))


func _ready() -> void:
	_cfg = conf().memory
	_memory = Memory.new(_cfg)
	if can_capture():
		_sound = Sound.new()
		add_child(_sound)
		_sound.setup(_cfg, conf().dying)
	layer = 10  # поверх интерфейса
	_ink = ColorRect.new()
	_ink.set_anchors_preset(Control.PRESET_FULL_RECT)
	_ink.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ink_mat = ShaderMaterial.new()
	_ink_mat.shader = load(INK_SHADER) as Shader
	_ink.material = _ink_mat
	_ink.visible = false
	add_child(_ink)
	_flash_bg = ColorRect.new()
	_flash_bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	_flash_bg.color = INK
	_flash_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_flash_bg.visible = false
	add_child(_flash_bg)
	_flash = TextureRect.new()
	_flash.set_anchors_preset(Control.PRESET_FULL_RECT)
	_flash.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_flash.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	_flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_flash_mat = ShaderMaterial.new()
	_flash_mat.shader = load(FLASHBACK_SHADER) as Shader
	_flash.material = _flash_mat
	_flash.visible = false
	add_child(_flash)
	_cinema = ColorRect.new()
	_cinema.color = Color.BLACK
	_cinema.set_anchors_preset(Control.PRESET_FULL_RECT)
	_cinema.hide()
	add_child(_cinema)
	_eyes = TextureRect.new()
	_eyes.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_eyes.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_eyes.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_eyes.hide()
	add_child(_eyes)
	_day = ColorRect.new()
	_day.color = Color(1.0, 0.94, 0.80)
	_day.set_anchors_preset(Control.PRESET_FULL_RECT)
	_day.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_day.hide()
	add_child(_day)
	if can_capture():
		_eyes_closed = load(EYES_PATH % "closed.png")
		_eyes_half = load(EYES_PATH % "half.png")
		_eyes_look = load(EYES_PATH % "look.png")
		_eyes_open = load(EYES_PATH % "open.png")
		_beat = AudioStreamPlayer.new()
		_beat.bus = &"Effects"
		_beat.stream = load(EYES_PATH % "beat.wav")
		add_child(_beat)
	# Пока идёт показ, клики до интерфейса не доходят (клавиши камп не принимает сам).
	_blocker = Control.new()
	_blocker.set_anchors_preset(Control.PRESET_FULL_RECT)
	_blocker.mouse_filter = Control.MOUSE_FILTER_STOP
	_blocker.focus_mode = Control.FOCUS_ALL
	_blocker.visible = false
	add_child(_blocker)


## Новый вид после отката не должен наследовать буфер прошлой жизни.
func watch(view: WorldView) -> void:
	_live = view
	if phase == Phase.IDLE:
		_memory.reset()
		if _sound != null:
			_sound.clear_history()


func frame_camera(camera: Camera3D, size: float) -> void:
	if not is_instance_valid(_live) or _calm:
		return
	if phase == Phase.WAKING:
		var t: float = _awake / _wake_length
		var focus: float = 1.0 - smoothstep(0.40, 1.0, t)
		camera.size = lerpf(size, minf(size, float(_cfg.close_size)), focus)
		camera.position += Vector3.UP * float(_cfg.face_height) * focus
	elif phase == Phase.DYING:
		var zoom: float = smoothstep(0.0, 0.76, _t / _len)
		camera.size = lerpf(size, minf(size, float(_cfg.death_size)), zoom)
		var anchor: Node3D = _live.noah_eye_anchor()
		if anchor != null:
			camera.position += (anchor.global_position - _live.noah.global_position) * zoom * float(_cfg.fall_follow)


func _record(delta: float) -> void:
	if _sound == null or not is_instance_valid(_live):
		return
	if Clock.paused or Clock.menu_open or World.skipping or Replay.active or Body.asleep() or not _live.visible:
		if _was_recording:
			_sound.clear_history()
			_was_recording = false
		if World.skipping or Replay.active or Body.asleep():
			_memory.reset()
		return
	if not _was_recording:
		_sound.clear_history()
		_was_recording = true
	if not _memory.tick(delta):
		return
	_sound.listen()
	if _vp == null or _vp.size.x != int(num("dying", "live_size")):
		_eye_on(true)
	var anchor: Node3D = _live.noah_eye_anchor()
	if anchor == null:
		return
	_eye.global_transform = anchor.global_transform
	_vp.render_target_update_mode = SubViewport.UPDATE_ONCE
	if not RenderingServer.frame_post_draw.is_connected(_read_live):
		RenderingServer.frame_post_draw.connect(_read_live, CONNECT_ONE_SHOT)


func _read_live() -> void:
	if phase == Phase.IDLE and _was_recording and is_instance_valid(_live) and _live.is_inside_tree():
		_memory.push(_vp.get_texture().get_image())


func _exit_tree() -> void:
	if RenderingServer.frame_post_draw.is_connected(_read_live):
		RenderingServer.frame_post_draw.disconnect(_read_live)
	if RenderingServer.frame_post_draw.is_connected(_capture_drawn_frame):
		RenderingServer.frame_post_draw.disconnect(_capture_drawn_frame)


## Показ включён: есть графика (или тест просит).
func enabled() -> bool:
	return force_show or can_capture()


## Идёт показ или флешбек: часы стоят, ввод не принимается.
## Показ закрывает собой игру. Уже в лагере (Ной переводит дух) — нет: мир идёт, слышны слова.
func covering() -> bool:
	return blocking() and phase != Phase.WAKING


func blocking() -> bool:
	return phase != Phase.IDLE


## Вид держит последний миг старого мира (его нельзя пересобирать до конца показа).
func holding() -> bool:
	return phase == Phase.DYING


## Камера глаз и её SubViewport (только с графикой; в остальное время выключены).
func eye_viewport() -> SubViewport:
	return _vp


# --- 1. показ смерти --------------------------------------------------------------------------

## Начать показ: info из LoopManager.death_presenting (мир ещё прежний), view — вид старого мира.
## Срыв и конец игры — своя подача (crisis): показа нет. Вернёт, начался ли показ.
func begin(info: Dictionary, view: WorldView) -> bool:
	if not enabled() or bool(info.get("crisis", false)) or view == null or phase != Phase.IDLE:
		return false
	_info = info.duplicate(true)
	_landed = false
	_bled = false
	_pool = null
	_silent = 0.0
	_calm = Settings.calm_flashback_on()
	_repeat = not bool(info.get("new", false))
	_stress = Growth.stage_index()
	_was_recording = false
	if view.figure.recovery != null and not _calm:
		view.figure.recovery.cfg = _cfg
		view.figure.recovery.stress = float(_stress) / 3.0
	_view = view
	var is_new: bool = bool(info.get("new", false))
	_len = dying_seconds(is_new)
	_t = 0.0
	_next_sample = 0
	_paths = []
	phase = Phase.DYING
	view.hold()
	var cell: Array = info.get("cell", [0, 0])
	var back: bool = WorldView.death_falls_back(Vector2i(int(cell[0]), int(cell[1])), int(info.get("dir", 0)),
			info.get("hit_from", []))
	var speed: float = num("dying", "slow_new" if is_new else "slow_repeat")
	# Скорость зависит от исходной длины показа, а не от момента затемнения.
	speed = maxf(speed, view.noah_death_length(back) / _len)
	view.play_noah_death(back, speed)
	# Убираем неподвижный хвост, сохраняя скорость клипа и момент удара о землю.
	_contact = view.figure.landing / speed
	# Первая смерть идёт медленнее: гаснет позже, чтобы вскинутые падением ноги успели лечь и не закрывали убийцу.
	_fade_from = _contact + num("dying", "fade_delay_new" if is_new else "fade_delay")
	_fade_end = _contact + num("dying", "fade_end_new" if is_new else "fade_end")
	# Пыль от падения тела (#179, шаг 3).
	InkFx.fly(view, "dust_fall", WorldView.cell_center(Vector2i(int(cell[0]), int(cell[1]))) + Vector3(0.0, 0.3, 0.0),
			Vector3.ZERO, "death:%d:fall" % int(info.get("n", 0)))
	_ink.visible = true
	_ink.modulate.a = 1.0
	_ink_mat.set_shader_parameter("amount", 0.0)
	_ink_mat.set_shader_parameter("black", 0.0)
	_ink_mat.set_shader_parameter("shock", 0.0)
	_blocker.visible = true
	_blocker.grab_focus()
	if can_capture():
		var n: int = int(info.get("n", 0))
		_clear_dir(n)
		DirAccess.make_dir_recursive_absolute(frames_dir(n))
		_sound.hit(_calm, _repeat, frames_dir(n))
		_eye_on()
		RenderingServer.frame_post_draw.connect(_capture_drawn_frame)
	return true


func _process(delta: float) -> void:
	match phase:
		Phase.IDLE:
			_record(delta)
		Phase.WAKING:
			_advance_wake(delta)
		Phase.EYES:
			_advance_eyes(delta)
		Phase.DYING:
			_advance_dying(delta)
		Phase.FLASHBACK:
			_advance_flashback(delta)
	# Фантомная боль тает, только пока идёт игра (часы не стоят).
	if _phantom_left > 0.0 and not Clock.paused and phase == Phase.IDLE:
		_phantom_left = maxf(0.0, _phantom_left - delta)


## Продвинуть показ на delta секунд (тесты зовут напрямую, без кадров).
func advance(delta: float) -> void:
	_process(delta)


func _advance_dying(delta: float) -> void:
	if _silent > 0.0:
		_silent -= delta
		_save_history()
		if _silent <= 0.0:
			_end_dying()
		return
	_t += delta
	var p: float = clampf(_t / _len, 0.0, 1.0) if _len > 0.0 else 1.0
	_ink_mat.set_shader_parameter("amount", num("dying", "ink_strength") * smoothstep(0.0, 0.75, p))
	var darkness: float = smoothstep(_fade_from, _fade_end, _t)
	_ink_mat.set_shader_parameter("black", darkness)
	_ink_mat.set_shader_parameter("shock", 0.0 if _calm else exp(-_t * 6.5))
	if _sound != null:
		_sound.muffle(p, darkness)
	if not _landed and _t >= _contact:
		_landed = true
		if _sound != null:
			_sound.cue("ground")
	if not _bled and _t >= _contact + POOL_AFTER and is_instance_valid(_view):
		_bled = true
		_pool = _view.pool_under_noah()
	_keep_blood_red()
	if is_instance_valid(_view) and _view.figure.recovery != null and not _calm:
		_view.figure.recovery.fall = p
	if _eye != null and is_instance_valid(_view):
		var anchor: Node3D = _view.noah_eye_anchor()
		if anchor != null:
			var xf: Transform3D = anchor.global_transform
			# Позиция точно у глаз, запаздывает только взгляд: камера не проваливается в тело.
			if not _calm:
				xf.basis = _eye.global_basis.orthonormalized().slerp(xf.basis.orthonormalized(),
						1.0 - exp(-delta * float(_cfg.inertia)))
			_eye.global_transform = xf
	if _vp == null and _t >= _fade_end:
		_end_dying()


## Цвет уходит из всего, кроме лужи: чернильному шейдеру нужны её рисунок и место на экране. Камера без
## перспективы, поэтому хватает трёх точек.
func _keep_blood_red() -> void:
	var cam: Camera3D = get_viewport().get_camera_3d()
	if cam == null or not is_instance_valid(_pool) or not is_instance_valid(_pool.impression):
		_ink_mat.set_shader_parameter("blood", 0.0)
		return
	var decal: Decal = _pool.impression._decal
	var screen: Vector2 = get_viewport().get_visible_rect().size
	var mid: Vector3 = decal.global_position
	var at: Vector2 = cam.unproject_position(mid) / screen
	var ground: Transform2D = Transform2D(cam.unproject_position(mid + Vector3.RIGHT * decal.size.x) / screen - at,
			cam.unproject_position(mid + Vector3.BACK * decal.size.z) / screen - at, Vector2.ZERO).affine_inverse()
	_ink_mat.set_shader_parameter("blood_at", at)
	_ink_mat.set_shader_parameter("blood_u", Vector2(ground.x.x, ground.y.x))
	_ink_mat.set_shader_parameter("blood_v", Vector2(ground.x.y, ground.y.y))
	_ink_mat.set_shader_parameter("blood_stamp", decal.texture_albedo)
	_ink_mat.set_shader_parameter("blood", 1.0)


## Считываем уже отрисованный вид. При просадке FPS не пишем один кадр несколько раз.
func _capture_drawn_frame() -> void:
	var ms: int = mini(roundi(_t * 1000.0), roundi(_fade_end * 1000.0))
	var last: bool = _t >= _fade_end
	var slot: int = floori(_t * num("dying", "capture_fps") + 0.00001)
	_save_history()
	if slot >= _next_sample or last:
		_shoot(0 if _next_sample == 0 else ms)
		_next_sample = slot + 1
	if last:
		RenderingServer.frame_post_draw.disconnect(_capture_drawn_frame)
		_eye_off()
		_sound.silence()
		_silent = float(_cfg.short_silence if _repeat else _cfg.silence)


func _save_history() -> void:
	var path: String = _memory.flush_one(frames_dir(int(_info.n)))
	if not path.is_empty():
		_paths.append(path)


func _end_dying() -> void:
	_eye_off()
	while not _memory.frames.is_empty():
		_save_history()
	_memory.reset()
	_paths.sort()
	var n: int = int(_info.get("n", 0))
	if not _paths.is_empty() and n >= 1 and n <= Head.deaths.size():
		(Head.deaths[n - 1] as Dictionary)["frames"] = _paths.duplicate()
		prune(n)
		Head.dirty = true
	phase = Phase.IDLE
	_view = null
	_blocker.visible = false
	_ink.visible = false
	death_shown.emit()
	if phase == Phase.IDLE and _sound != null:
		_sound.air(1.0)


# --- 2. камера глаз и кадры -------------------------------------------------------------------

## live — запись обычной игры до удара: мельче, чтобы бой не тяжелел. Сама смерть — подробно.
func _eye_on(live: bool = false) -> void:
	if _vp == null:
		_vp = SubViewport.new()
		_vp.name = "EyeViewport"
		_vp.own_world_3d = false  # тот же мир, что у главной камеры
		_vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
		_eye = Camera3D.new()
		_eye.name = "EyeCamera"
		_eye.near = EYE_NEAR
		_eye.far = 120.0
		_eye.fov = EYE_FOV
		_eye.cull_mask = 0xFFFFF & ~(1 << (WorldView.DARK_LAYER - 1))  # тьма вне конуса — не то, что видел Ной
		_vp.add_child(_eye)
		add_child(_vp)
	_vp.size = Vector2i.ONE * int(num("dying", "live_size" if live else "eye_size"))
	_eye.current = true
	if is_instance_valid(_view) and _view.noah_eye_anchor() != null:
		_eye.global_transform = _view.noah_eye_anchor().global_transform
	_vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS


func _eye_off() -> void:
	if _vp != null:
		_vp.render_target_update_mode = SubViewport.UPDATE_DISABLED


func _shoot(ms: int) -> void:
	if _vp == null or not can_capture():
		return
	var img: Image = _vp.get_texture().get_image()
	if img == null or img.is_empty():
		return
	var dir: String = frames_dir(int(_info.get("n", 0)))
	DirAccess.make_dir_recursive_absolute(dir)
	var path: String = "%st%07d.jpg" % [dir, ms]
	if img.save_jpg(path, JPG) == OK:
		_paths.append(path)


static func frames_dir(n: int) -> String:
	return "%s%d/" % [FRAMES_DIR, n]


func _clear_dir(n: int) -> void:
	_remove_dir(frames_dir(n))


static func _remove_dir(dir: String) -> void:
	if not DirAccess.dir_exists_absolute(dir):
		return
	for f: String in DirAccess.get_files_at(dir):
		DirAccess.remove_absolute(dir.path_join(f))
	DirAccess.remove_absolute(dir)


## Хранить кадры только последних keep_deaths() смертей (n — номер новой): старые папки и папки
## с номерами больше n (прошлое прохождение) удаляются, у их записей в голове пути снимаются.
static func prune(n: int, root: String = FRAMES_DIR) -> void:
	var keep: int = keep_deaths()
	if DirAccess.dir_exists_absolute(root):
		for d: String in DirAccess.get_directories_at(root):
			if not d.is_valid_int():
				continue
			var k: int = d.to_int()
			if k > n or k <= n - keep:
				_remove_dir(root + d)
	for i: int in range(mini(Head.deaths.size(), maxi(0, n - keep))):
		(Head.deaths[i] as Dictionary).erase("frames")


## Кадры смерти номер n, которые есть на диске: пути из записи в голове, а если их там нет (игру
## закрыли посреди показа) — что успело лечь в папку.
static func frames_of(n: int) -> Array[String]:
	var out: Array[String] = []
	if n < 1 or n > Head.deaths.size():
		return out
	var d: Dictionary = Head.deaths[n - 1]
	if d.has("frames"):
		for p: Variant in d["frames"]:
			if FileAccess.file_exists(str(p)):
				out.append(str(p))
	elif DirAccess.dir_exists_absolute(frames_dir(n)):
		var files: Array[String] = []
		for f: String in DirAccess.get_files_at(frames_dir(n)):
			if f.get_extension() in ["jpg", "png"]:
				files.append(f)
		files.sort()
		for f: String in files:
			out.append(frames_dir(n) + f)
	return out


# --- 3. флешбек ------------------------------------------------------------------------------

## Нарезка флешбека — чистая функция. last — кадры последней смерти (держатся дольше), older —
## по кадру прошлых смертей, свежие сначала (мелькают). stage — стадия стресса (0 — норма),
## stages — сколько их всего; calm — «Спокойный флешбек». [{path, seconds, last}], path "" —
## чёрная врезка. Длина — flashback_seconds(stage) без затухания; каждый кадр не короче min_cut(),
## поэтому смен кадра не больше max_flips_per_second за любую секунду (ux U29). Рваность (сколько
## врезок прошлых смертей и чёрных) растёт со стадией, сколько влезает в этот предел; кадры
## последней смерти — по порядку, всегда с последним, сколько влезает.
static func flashback_cuts(last: Array[String], older: Array[String], stage: int, stages: int,
		calm: bool = false) -> Array[Dictionary]:
	var cuts: Array[Dictionary] = []
	if last.is_empty():
		return cuts
	var total: float = flashback_seconds(stage) - fade_seconds()
	if calm:
		return _calm_cuts(last, total)
	var rag: float = clampf(float(stage) / float(maxi(1, stages - 1)), 0.0, 1.0)
	var short: float = min_cut()
	var long: float = short * num("flashback", "last_cut_factor")
	var k_min: int = clampi(int(num("flashback", "last_min_frames")), 1, last.size())
	k_min = mini(k_min, maxi(1, floori(total / long + 0.0001)))
	# Врезки: сколько прошлых смертей хочет стадия, на верхних — и чёрная после первой; не больше,
	# чем влезает рядом с k_min кадрами последней.
	var want: Array[String] = []
	for i: int in range(mini(older.size(), 1 + stage * 2)):
		want.append(older[i])
		if i == 0 and rag >= 0.75:
			want.append("")
	var fit: int = maxi(0, floori((total - float(k_min) * long) / short + 0.0001))
	var shorts: Array[String] = want.slice(0, mini(want.size(), fit))
	var room: float = total - float(shorts.size()) * short
	var k: int = clampi(k_min + maxi(0, floori((room - float(k_min) * long) / long + 0.0001)), 1, last.size())
	var frames: Array[String] = _spread(last, k)
	# Время: врезка — самый короткий кадр; кадры последней — хотя бы long, остаток — им же,
	# последнему кадру больше всех.
	var slack: float = maxf(0.0, room - float(k) * long)
	var each_extra: float = 0.0 if k == 1 else slack * 0.4 / float(k - 1)
	var final_extra: float = slack if k == 1 else slack * 0.6
	# Порядок: одна-две врезки в начале, остальные — между кадрами последней смерти; кончается ею.
	var head: int = shorts.size() if k == 1 else mini(shorts.size(), 1 + int(rag >= 0.5))
	for i: int in range(head):
		cuts.append({"path": shorts[i], "seconds": short, "last": false})
	var rest: Array[String] = shorts.slice(head)
	var slots: int = maxi(1, k - 1)
	for j: int in range(k):
		if j > 0:
			# Врезки поровну между кадрами (по порядку, сколько осталось).
			var from: int = floori(float((j - 1) * rest.size()) / float(slots))
			var to: int = floori(float(j * rest.size()) / float(slots))
			for r: int in range(from, to):
				cuts.append({"path": rest[r], "seconds": short, "last": false})
		var sec: float = long + (final_extra if j == k - 1 else each_extra)
		cuts.append({"path": frames[j], "seconds": sec, "last": true})
	return cuts


## Спокойный флешбек: только кадры последней смерти, каждый не короче calm.cut_seconds, поровну.
static func _calm_cuts(last: Array[String], total: float) -> Array[Dictionary]:
	var cuts: Array[Dictionary] = []
	var cut: float = maxf(num("calm", "cut_seconds"), min_cut())
	# Запись до удара — обычная игра без тумана и теней: здесь она выбивается так же, как в монтаже.
	var seen: Array[String] = last.filter(func(p: String) -> bool: return not p.get_file().begins_with("p"))
	if seen.is_empty():
		seen = last
	var k: int = clampi(floori(total / cut + 0.0001), 1, seen.size())
	for p: String in _spread(seen, k):
		cuts.append({"path": p, "seconds": total / float(k), "last": true})
	return cuts


## k кадров из списка по порядку, ровно по всей длине: первый и последний — всегда (k = 1 — последний).
static func _spread(frames: Array[String], k: int) -> Array[String]:
	var n: int = frames.size()
	if k >= n:
		return frames.duplicate()
	var out: Array[String] = []
	if k <= 1:
		out.append(frames[n - 1])
		return out
	for i: int in range(k):
		out.append(frames[roundi(float(i) * float(n - 1) / float(k - 1))])
	return out


## Сколько длится нарезка (без затухания).
static func cuts_length(cuts: Array[Dictionary]) -> float:
	var s: float = 0.0
	for c: Dictionary in cuts:
		s += float(c["seconds"])
	return s


## Самое большее смен кадра за любую секунду нарезки (появление флешбека и начало затухания —
## тоже смены). Для проверки предела ux U29.
static func flips_per_second(cuts: Array[Dictionary]) -> int:
	var times: Array[float] = [0.0]
	var t: float = 0.0
	for c: Dictionary in cuts:
		t += float(c["seconds"])
		times.append(t)
	var worst: int = 0
	for i: int in range(times.size()):
		var n: int = 0
		for j: int in range(i, times.size()):
			if times[j] < times[i] + 1.0 - 0.000001:
				n += 1
		worst = maxi(worst, n)
	return worst


## Флешбек смерти номер n (по умолчанию последней). Врезки прошлых — только для старых снимков. Нет кадров —
## false, флешбека нет. Спокойный — по настройке игрока (Settings.calm_flashback).
func play_flashback(n: int = -1) -> bool:
	if n < 0:
		n = Head.deaths.size()
	if not enabled() or phase != Phase.IDLE:
		return false  # без графики не показываем (и чужие кадры с диска не трогаем)
	var last: Array[String] = frames_of(n)
	if last.is_empty():
		return false
	# Одна и та же смерть снова и снова: вспоминать нечего, только глаза.
	if can_capture() and times_died(n) >= int(num("eyes", "alone_from")):
		return _eyes_alone()
	_calm = Settings.calm_flashback_on()
	var stages: int = maxi(1, Development.stages.size())
	_times = []
	var record: Dictionary = Head.deaths[n - 1]
	_repeat = not bool(record.get("new", true))
	_recall_way = str(record.get("way", ""))
	_stress = Growth.stage_index()
	_edited = false
	_impact_sound = false
	_motif_played = false
	_echoes.clear()
	if not _calm:
		_times = _memory.edit(last, _repeat)
		_edited = not _times.is_empty()
		if not _edited:
			_times = replay_times(last)
		elif _stress >= 2:
			# Повтор удара своей жизни, затем связанные с ним смерти.
			_echoes.append(_texture(last[_times.bsearch(_memory.lead)]))
			for prior: int in Memory.associations(Head.deaths, n, keep_deaths(), keep_deaths()):
				var previous: Array[String] = frames_of(prior)
				if previous.is_empty():
					continue
				_echoes.append(_texture(previous[roundi((previous.size() - 1) * 0.55)]))
				if _echoes.size() >= _stress:
					break
	_cuts = []
	if _times.is_empty():
		var older: Array[String] = []
		for i: int in range(n - 1, maxi(0, n - keep_deaths()), -1):
			var f: Array[String] = frames_of(i)
			if not f.is_empty():
				older.append(f[(i * 3) % f.size()])
		_cuts = flashback_cuts(last, older, Growth.stage_index(), stages, _calm)
	else:
		_film = last
	_flash_bleed = clampf(float(Growth.stage_index()) / float(maxi(1, stages - 1)), 0.0, 1.0)
	_flash_mat.set_shader_parameter("bleed", 0.25 + 0.75 * _flash_bleed)
	_flash_mat.set_shader_parameter("tones", 3.0 if _flash_bleed < 0.5 else 2.0)
	_flash_mat.set_shader_parameter("ink_strength", num("flashback", "ink_strength"))
	_flash_mat.set_shader_parameter("blur_px", num("flashback", "blur_px"))
	_flash_mat.set_shader_parameter("shadow_lift", num("flashback", "shadow_lift"))
	_flash_mat.set_shader_parameter("fade", 1.0)
	_cut_i = -1
	_cut_t = 0.0
	_cut_all = 0.0
	var duration: float = cuts_length(_cuts) if _times.is_empty() else _times[-1]
	_flash_left = (_memory.duration if _edited else duration) + fade_seconds()
	_under_lids = can_capture()
	_shut = 0.0
	_open_at = _memory.finish if _edited else duration
	_flash_mat.set_shader_parameter("cinema", _edited)
	_flash_mat.set_shader_parameter("echo_mix", 0.0)
	phase = Phase.FLASHBACK
	_flash_bg.visible = true
	_flash_bg.modulate.a = 0.0 if _calm else 1.0  # спокойный — проступает плавно
	_flash.visible = true
	_flash.modulate.a = 0.0 if _calm else 1.0
	_blocker.visible = true
	_blocker.grab_focus()
	if _sound != null:
		_sound.recall(last[0].get_base_dir(), _stress, _calm, _memory.duration if _edited else 0.0, _memory.lead if _edited else 0.0)
	_motif_check()
	if _times.is_empty():
		_next_cut()
	else:
		_flash.scale = Vector2.ONE
		_flash.rotation = 0.0
		_flash_mat.set_shader_parameter("seed", 0.0)
		_seek_frame(0.0)
		if _edited:
			_effects(0.0)
	return true


## Спокойный ли идёт флешбек (тесты, отладка).
func calm_now() -> bool:
	return phase == Phase.FLASHBACK and _calm


## Файлы старых сохранений (0.png и т. п.) не содержат времени съёмки.
static func replay_times(paths: Array[String]) -> Array[float]:
	var result: Array[float] = []
	if paths.size() < 2:
		return result
	var speed: float = num("flashback", "replay_speed")
	for path: String in paths:
		var stamp: String = path.get_file().get_basename()
		if not stamp.begins_with("t") or not stamp.substr(1).is_valid_int():
			return []
		var seconds: float = float(stamp.substr(1).to_int()) / (1000.0 * speed)
		if seconds < 0.0 or seconds + fade_seconds() > 3.0 or (not result.is_empty() and seconds <= result[-1]):
			return []
		result.append(seconds)
	return result


static func _texture(path: String) -> Texture2D:
	if path.is_empty():
		return null
	var img: Image = Image.load_from_file(path)
	if img == null or img.is_empty():
		return null
	if img.get_format() == Image.FORMAT_RGB8:
		img.convert(Image.FORMAT_RGBA8)
	return ImageTexture.create_from_image(img)


## Храним в видеопамяти только соседние кадры. Скорость не зависит от числа отрисовок.
func _seek_frame(elapsed: float) -> void:
	var i: int = maxi(_frame_i, 0)
	while i + 1 < _times.size() and _times[i + 1] <= elapsed + 0.000001:
		i += 1
	if i != _frame_i:
		_flash.texture = _next_frame if _frame_i >= 0 and i == _frame_i + 1 else _texture(_film[i])
		_next_frame = _texture(_film[i + 1]) if i + 1 < _film.size() else null
		_flash_mat.set_shader_parameter("next_frame", _next_frame)
		_frame_i = i
	var weight: float = 0.0
	if _next_frame != null:
		weight = clampf(inverse_lerp(_times[i], _times[i + 1], elapsed), 0.0, 1.0)
	_flash_mat.set_shader_parameter("frame_mix", weight)


func _next_cut() -> void:
	_cut_i += 1
	if _cut_i >= _cuts.size():
		return
	var c: Dictionary = _cuts[_cut_i]
	_flash.texture = _texture(str(c["path"]))
	_flash_mat.set_shader_parameter("seed", float(_cut_i) * 1.618)
	# Последняя смерть — чуть наплывает, прошлые — дёргаются; в спокойном — только наплыв.
	_flash.pivot_offset = _flash.size / 2.0
	var still: bool = bool(c["last"]) or _calm
	_flash.scale = Vector2.ONE * (1.04 if still else 1.0 + 0.06 * _flash_bleed)
	_flash.rotation = 0.0 if still else (float(_cut_i % 3) - 1.0) * 0.02 * (1.0 + _flash_bleed)


func _effects(t: float) -> void:
	var distance: float = absf(t - _memory.impact)
	var shock: float = 1.0 - smoothstep(0.0, 0.31, distance)
	var blink: float = 1.0 - smoothstep(0.0, 0.095, absf(t - _memory.impact - 0.075))
	var end: float = 0.0 if _under_lids else smoothstep(_memory.finish - 0.14, _memory.duration, t)
	_flash_mat.set_shader_parameter("shock", shock)
	_flash_mat.set_shader_parameter("blink", maxf(blink * 0.89, end))
	_flash_mat.set_shader_parameter("vignette", smoothstep(_memory.lead, _memory.finish, t))
	_flash_mat.set_shader_parameter("fade", smoothstep(_memory.lead, _memory.lead + 0.16, t) * (1.0 - num("eyes", "memory_dim") * _shut))
	if t >= _memory.impact and not _impact_sound:
		_impact_sound = true
		if _sound != null:
			_sound.cue("strike", 0.46, 0.74)
	var intensity: float = 0.0
	for i: int in _echoes.size():
		var at: float = lerpf(_memory.impact, _memory.finish, float(i + 1) / float(_echoes.size() + 1))
		var envelope: float = 1.0 - smoothstep(0.0, 0.19, absf(t - at))
		if envelope > intensity:
			intensity = envelope
			_flash_mat.set_shader_parameter("echo_frame", _echoes[i])
	_flash_mat.set_shader_parameter("echo_mix", intensity * 0.52)


## За сколько до обрыва проступают веки: повторное воспоминание короче, последний взгляд Ноя должен успеть пройти.
func _closed_seconds() -> float:
	return num("eyes", "closed_repeat" if _edited and _repeat else "closed")


func _advance_flashback(delta: float) -> void:
	_flash_left -= delta
	_motif_check()
	_cut_t += delta
	_cut_all += delta
	if _under_lids:
		var left: float = _open_at - _cut_all
		if left <= 0.0:
			_open_eyes()
			return
		_shut = smoothstep(0.0, num("eyes", "rise"), _closed_seconds() - left)
		_eyes.visible = _shut > 0.0
		_eyes.texture = _eyes_closed
		_eyes.modulate.a = _shut
		_eyes_place(num("eyes", "closed_width") * (1.0 if _calm else 1.0 - 0.02 * left))
		if not _edited:
			_flash_mat.set_shader_parameter("fade", 1.0 - num("eyes", "memory_dim") * _shut)
	if not _times.is_empty():
		_seek_frame(_cut_t)
		if _edited:
			_effects(_cut_t)
	elif _cut_i < _cuts.size():
		var c: Dictionary = _cuts[_cut_i]
		if bool(c["last"]):
			_flash.scale = _flash.scale.lerp(Vector2.ONE * 1.1, minf(1.0, delta * 0.4))
		if _calm:
			_calm_blend(float(c["seconds"]))
		if _cut_t >= float(c["seconds"]):
			# Не теряем остаток шага на каждом стыке: иначе последний кадр съедает затухание.
			_cut_t -= float(c["seconds"])
			_next_cut()
	if _flash_left <= fade_seconds():
		# До ролика держим фон закрытым, иначе на миг виден общий план.
		var fade: float = fade_seconds()
		var a: float = clampf(_flash_left / fade, 0.0, 1.0) if fade > 0.0 else 0.0
		_flash_bg.modulate.a = 1.0 if _edited or can_capture() else a
		_flash.modulate.a = a
	if _flash_left <= 0.0:
		_end_flashback()


## Сколько секунд глаза открываются: от дрогнувших век до распахнутых. Повторная смерть — быстрее.
func opening() -> float:
	return (num("eyes", "half") + num("eyes", "look")) * _eye_pace()


func _eye_pace() -> float:
	return num("eyes", "repeat_pace") if _repeat else 1.0


## За сколько секунд до конца флешбека пускать звук возврата: удар сердца в нём (motif.heart после
## обрыва) приходится на миг, когда глаза распахнулись.
func motif_lead() -> float:
	if not _under_lids:
		return num("motif", "cut")
	return num("motif", "cut") + num("motif", "heart") - opening() + _flash_left + _cut_all - _open_at


## Фирменный звук возврата: если флешбек короче motif_lead — сразу. Один раз за флешбек.
func _motif_check() -> void:
	if _motif_played or _flash_left > motif_lead():
		return
	_motif_played = true
	if _sound != null:
		_sound.motif()


## Спокойный флешбек: кадр проступает из чернил и уходит в них (не резкой сменой); первый
## проступает вместе с фоном, последний не гаснет до общего затухания.
func _calm_blend(seconds: float) -> void:
	var blend: float = maxf(0.01, num("calm", "blend_seconds"))
	var rise: float = clampf(_cut_t / blend, 0.0, 1.0)
	var fall: float = 1.0 if _cut_i == _cuts.size() - 1 else clampf((seconds - _cut_t) / blend, 0.0, 1.0)
	_flash.modulate.a = minf(rise, fall)
	if _cut_i == 0:
		_flash_bg.modulate.a = rise


func _eyes_place(width: float) -> void:
	var screen: Vector2 = get_viewport().get_visible_rect().size
	var wide: float = screen.x * width
	_eyes.size = Vector2(wide, wide * _eyes_closed.get_height() / float(_eyes_closed.get_width()))
	_eyes.position = ((screen - _eyes.size) / 2.0).round()


## Без воспоминания глаза распахиваются на удар сердца в звуке возврата, он играет целиком (#607). Сколько ждать;
## закрыты они при этом не меньше eyes.alone.
func lids_seconds() -> float:
	return maxf(num("eyes", "alone") + opening(), num("motif", "cut") + num("motif", "heart"))


## Закрытые глаза в темноте, без воспоминания: частая смерть или кадров нет.
func _eyes_alone() -> bool:
	if not can_capture():
		return false
	var last: Dictionary = Head.last_death()
	_calm = Settings.calm_flashback_on()
	_repeat = not bool(last.get("new", true))
	_recall_way = str(last.get("way", ""))
	_stress = Growth.stage_index()
	_eye_time = -lids_seconds()
	_cinema.show()
	_eyes.texture = _eyes_closed
	_eyes.modulate.a = 0.0
	_eyes.show()
	_eyes_place(num("eyes", "closed_width"))
	_blocker.show()
	_blocker.grab_focus()
	_sound.silence()
	_sound.motif()
	phase = Phase.EYES
	return true


## Веки дрогнули: воспоминание оборвано на полуслове, глаза открываются.
func _open_eyes() -> void:
	_drop_flash()
	_cinema.show()
	_eyes.modulate.a = 1.0
	_eyes.show()
	_sound.silence()
	_eye_time = -opening()
	phase = Phase.EYES
	_show_eyes()


## Какой рисунок глаз на экране сейчас: закрыты, приоткрыты, смотрят, распахнуты. Кадр медленно надвигается,
## к распахнутым — рывком; в спокойном режиме стоит.
func _show_eyes() -> void:
	var look: float = num("eyes", "look") * _eye_pace()
	var width: float = num("eyes", "closed_width")
	if _eye_time < -opening():
		_eyes.texture = _eyes_closed
	elif _eye_time < 0.0:
		_eyes.texture = _eyes_half if _eye_time < -look else _eyes_look
		width *= 1.0 + (0.0 if _calm else 0.06 * (1.0 + _eye_time / opening()))
	else:
		_eyes.texture = _eyes_open
		if not _calm:
			width = num("eyes", "open_width") * (1.0 + 0.05 * _eye_time)
	_eyes_place(width)


func _advance_eyes(delta: float) -> void:
	var before: float = _eye_time
	_eye_time += delta
	if before < -opening():
		_eyes.modulate.a = smoothstep(0.0, 0.3, _eye_time + lids_seconds())
		if _eye_time >= -opening():
			_sound.silence()
			_eyes.modulate.a = 1.0
	if before < 0.0 and _eye_time >= 0.0:
		_beat.volume_db = linear_to_db(float(_cfg.calm_volume)) if _calm else 0.0
		_beat.play()
	_show_eyes()
	if _eye_time >= num("eyes", "horror") * _eye_pace():
		_beat.stop()
		_eyes.hide()
		_cinema.hide()
		_hard = not _calm  # спокойный возврат остаётся мягким
		_start_wake()


func _end_flashback() -> void:
	_drop_flash()
	_start_wake()


func _drop_flash() -> void:
	phase = Phase.IDLE
	_under_lids = false
	_flash.visible = false
	_flash.texture = null
	_film = []
	_times = []
	_frame_i = -1
	_next_frame = null
	_flash_mat.set_shader_parameter("next_frame", null)
	_flash_mat.set_shader_parameter("frame_mix", 0.0)
	_flash.modulate.a = 1.0
	_flash_bg.visible = false
	_flash_bg.modulate.a = 1.0
	_flash_mat.set_shader_parameter("echo_frame", null)
	_echoes.clear()


## После аварийного выхода запись глаз может отсутствовать даже при сохранённой смерти.
func play_return() -> bool:
	if Head.flashback_pending and play_flashback():
		return true
	if blocking() or Head.deaths.is_empty():
		return false
	return _eyes_alone()


## Который раз Ной умирает так же (та же причина и тот же убийца), считая смерть n.
static func times_died(n: int) -> int:
	if n < 1 or n > Head.deaths.size():
		return 1
	var last: Dictionary = Head.deaths[n - 1]
	var count: int = 0
	for i: int in n:
		var d: Dictionary = Head.deaths[i]
		if str(d.get("way", "")) == str(last.get("way", "")) and str(d.get("by", "")) == str(last.get("by", "")):
			count += 1
	return count


func _start_wake() -> void:
	_gasped = not _hard
	if _sound != null:
		if _hard:
			_sound.silence()
		else:
			_sound.wake(_repeat)
	if is_instance_valid(_live) and can_capture():
		phase = Phase.WAKING
		_awake = 0.0
		_wake_length = float(_cfg.short_wake if _repeat else _cfg.wake)
		if _hard:
			_wake_length = num("eyes", "wake")
			_ink_mat.set_shader_parameter("black", 0.0)
			_ink_mat.set_shader_parameter("amount", 0.0)
			_ink_mat.set_shader_parameter("shock", 0.0)
		_live.figure.recovered = true
		var pose: NoahFigure.ReturnPose = _live.figure.recovery
		if pose != null:
			pose.cfg = _cfg
			pose.way = _recall_way
			pose.stress = float(_stress) / 3.0
		_ink.visible = not _hard
		_advance_wake(0.0)
		if _hard:
			back_in_camp.emit()
		return
	if _sound != null:
		_sound.air(1.0)
	_finish_return()


func _advance_wake(delta: float) -> void:
	_awake += delta
	# Обрыв в обычный день: лагерь уже шумит, а Ной ещё не может вдохнуть.
	var held: float = num("eyes", "breathless") if _hard else 0.0
	if not _gasped and _awake >= held:
		_gasped = true
		_sound.wake(true)  # короткий вдох: длинный тянулся бы уже поверх игры
	var t: float = clampf(_awake / _wake_length, 0.0, 1.0)
	if is_instance_valid(_live) and _live.figure.recovery != null:
		_live.figure.recovery.progress = t
		_live.figure.recovery.elapsed = maxf(0.0, _awake - held)
	if _hard:
		# После черноты глаза слепит обычный день; ночью — едва.
		var glare: float = 1.0 - smoothstep(0.0, num("eyes", "day_seconds"), _awake)
		_day.color.a = glare * num("eyes", "day" if Clock.is_daylight(WorldState.step) else "night")
		_day.visible = glare > 0.0
		_sound.air(1.0)
		if t >= 1.0:
			_hard = false
			_day.hide()
			_ink.visible = false
			_sound.clear_history()
			_finish_return()
		return
	_ink_mat.set_shader_parameter("black", 0.0 if _calm else 1.0 - smoothstep(0.0, float(_cfg.light_in), _awake))
	_ink_mat.set_shader_parameter("amount", (1.0 - smoothstep(0.0, 0.72, t)) * 0.32)
	_ink_mat.set_shader_parameter("shock", 0.0 if _calm else exp(-t * 10.0) * 0.60)
	_sound.air(smoothstep(0.26, 0.87, t))
	if t >= 1.0:
		_ink.visible = false
		_sound.clear_history()
		_finish_return()


func _finish_return() -> void:
	phase = Phase.IDLE
	_blocker.visible = false
	clear_pending()
	start_phantom()
	flashback_done.emit()


## Флешбек показан (или показывать нечего): отметка в голове снимается и пишется.
func clear_pending() -> void:
	if not Head.flashback_pending:
		return
	Head.flashback_pending = false
	if LoopManager.booted:
		LoopManager.save()  # вместе с путями к кадрам у записи смерти


# --- 4. фантомная боль (портретом Ноя) ---------------------------------------------------------

func start_phantom() -> void:
	_phantom_left = num("phantom", "seconds")


## Сколько секунд игры ещё болит (0 — прошло).
func phantom_left() -> float:
	return _phantom_left


## Лицо портрета Ноя: пока болит — phantom.face, иначе лицо стадии стресса. Чистая функция.
static func noah_face(stage_face: String, left: float) -> String:
	if left <= 0.0:
		return stage_face
	return str((conf().get("phantom", {}) as Dictionary).get("face", stage_face))


## Оттенок портрета Ноя: в начале боли — phantom.tint, к концу тает до белого (без пульса).
static func phantom_tint(left: float) -> Color:
	var secs: float = num("phantom", "seconds")
	if left <= 0.0 or secs <= 0.0:
		return Color.WHITE
	var t: Array = (conf()["phantom"] as Dictionary).get("tint", [1.0, 1.0, 1.0])
	var tint: Color = Color(float(t[0]), float(t[1]), float(t[2]))
	return Color.WHITE.lerp(tint, clampf(left / secs, 0.0, 1.0))
