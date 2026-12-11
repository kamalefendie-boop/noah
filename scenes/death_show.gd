class_name DeathShow
extends CanvasLayer
## Подача смерти и возврата («Летопись», раздел 5): только интерфейс, в мир не пишет и на шаги мира
## не влияет. Мир к началу показа уже восстановлен и записан на диск (LoopManager.resolve_death).
##
## 1. Показ смерти (3–5 с): вид держит последний миг старого мира (WorldView.hold), Ной падает
##    назад или вперёд на малой скорости, цвет уходит в чернила, звук глохнет, конус зрения
##    сужается в точку. Вторая камера у глаз Ноя (SubViewport) снимает стоп-кадры в
##    user://deaths/<номер смерти>/<i>.png; в голову — только пути у записи смерти.
## 2. Флешбек при возврате: после пересборки вида — нарезка стоп-кадров этой и прошлых смертей
##    через чернильный шейдер (shaders/flashback.gdshader); не пропускается. Кадров нет — нет.
## 3. Фантомная боль: пульс края экрана, пока не пройдут полминуты игры после возврата.
## Без графики (headless) ничего не снимается и не пишется; показ выключен (force_show — для тестов).

signal death_shown
signal flashback_done

enum Phase { IDLE, DYING, FLASHBACK }

# --- числа подачи (интерфейс, не мир) -------------------------------------------------------
## Длина показа: новая смерть — целиком, повторная — короче.
const NEW_SECONDS: float = 4.5
const REPEAT_SECONDS: float = 2.0
## Замедление анимации смерти (скорость AnimationPlayer): новая — медленнее.
const SLOW_NEW: float = 0.6
const SLOW_REPEAT: float = 0.85
## Когда снимать стоп-кадры (доли показа): у новой смерти пять, у повторной три.
const SHOTS_NEW: Array[float] = [0.12, 0.3, 0.5, 0.7, 0.9]
const SHOTS_REPEAT: Array[float] = [0.2, 0.55, 0.9]
## Камера глаз.
const EYE_SIZE: int = 512
const EYE_NEAR: float = 0.05
const EYE_FOV: float = 75.0
## Кадры хранятся у последних KEEP_DEATHS смертей, старые папки удаляются при записи новой.
const KEEP_DEATHS: int = 12
const FRAMES_DIR: String = "user://deaths/"
## Звук глохнет: срез низкочастотного фильтра и тише на шине Master.
const MUFFLE_HZ: float = 380.0
const MUFFLE_DB: float = -22.0
const OPEN_HZ: float = 20500.0
## Флешбек: длина растёт со стадией стресса, но не больше FLASH_MAX.
const FLASH_BASE: float = 1.3
const FLASH_PER_STAGE: float = 0.35
const FLASH_MAX: float = 2.8
const FLASH_OLD_CUT: float = 0.09
const FLASH_GAP: float = 0.05
const FLASH_FADE: float = 0.3
## Фантомная боль — секунды игры (часы идут) после возврата.
const PHANTOM_SECONDS: float = 30.0
const INK_SHADER: String = "res://shaders/death_ink.gdshader"
const FLASHBACK_SHADER: String = "res://shaders/flashback.gdshader"
const INK: Color = Color(0.05, 0.04, 0.035)

## Тесты: показ и без графики (кадров всё равно нет — снимать нечем).
var force_show: bool = false
var phase: Phase = Phase.IDLE

var _t: float = 0.0
var _len: float = 0.0
var _info: Dictionary = {}
var _view: WorldView
var _shots: Array[float] = []
var _shot_i: int = 0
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
var _flash_left: float = 0.0
var _flash_bleed: float = 0.0
var _phantom: PhantomEdge
var _lowpass: AudioEffectLowPassFilter
var _bus_db: float = 0.0
var _muffle: float = 0.0


## Есть чем снимать: не headless (рендер-заглушка картинку не отдаёт).
static func can_capture() -> bool:
	return DisplayServer.get_name() != "headless"


func _ready() -> void:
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
	_phantom = PhantomEdge.new()
	_phantom.set_anchors_preset(Control.PRESET_FULL_RECT)
	_phantom.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_phantom)
	# Пока идёт показ, клики до интерфейса не доходят (клавиши камп не принимает сам).
	_blocker = Control.new()
	_blocker.set_anchors_preset(Control.PRESET_FULL_RECT)
	_blocker.mouse_filter = Control.MOUSE_FILTER_STOP
	_blocker.focus_mode = Control.FOCUS_ALL
	_blocker.visible = false
	add_child(_blocker)


func _exit_tree() -> void:
	_set_muffle(0.0)
	_unmuffle()


## Показ включён: есть графика (или тест просит).
func enabled() -> bool:
	return force_show or can_capture()


## Идёт показ или флешбек: часы стоят, ввод не принимается.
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
	_view = view
	var is_new: bool = bool(info.get("new", false))
	_len = NEW_SECONDS if is_new else REPEAT_SECONDS
	_t = 0.0
	_shots = SHOTS_NEW.duplicate() if is_new else SHOTS_REPEAT.duplicate()
	_shot_i = 0
	_paths = []
	phase = Phase.DYING
	view.hold()
	var cell: Array = info.get("cell", [0, 0])
	var back: bool = WorldView.death_falls_back(Vector2i(int(cell[0]), int(cell[1])), int(info.get("dir", 0)),
			info.get("hit_from", []))
	var speed: float = SLOW_NEW if is_new else SLOW_REPEAT
	var from: float = 0.0
	if not is_new:
		# Повторная — короче: падение начинается позже, чтобы удар о землю попал в показ.
		from = maxf(0.0, view.noah_death_length(back) - REPEAT_SECONDS * 0.9 * speed)
	view.play_noah_death(back, speed, from)
	_ink.visible = true
	_ink.modulate.a = 1.0
	_ink_mat.set_shader_parameter("amount", 0.0)
	_blocker.visible = true
	_blocker.grab_focus()
	_muffle_on()
	if can_capture():
		_clear_dir(int(info.get("n", 0)))
		_eye_on()
	return true


func _process(delta: float) -> void:
	match phase:
		Phase.DYING:
			_advance_dying(delta)
		Phase.FLASHBACK:
			_advance_flashback(delta)
	# Фантомная боль тает, только пока идёт игра (часы не стоят).
	if _phantom.left > 0.0 and not Clock.paused and phase == Phase.IDLE:
		_phantom.left = maxf(0.0, _phantom.left - delta)
	if phase == Phase.IDLE and _muffle > 0.0:
		_set_muffle(maxf(0.0, _muffle - delta * 1.5))  # звук возвращается
		if _muffle <= 0.0:
			_unmuffle()


## Продвинуть показ на delta секунд (тесты зовут напрямую, без кадров).
func advance(delta: float) -> void:
	_process(delta)


func _advance_dying(delta: float) -> void:
	_t += delta
	var p: float = clampf(_t / _len, 0.0, 1.0)
	_ink_mat.set_shader_parameter("amount", smoothstep(0.0, 0.75, p))
	_set_muffle(smoothstep(0.0, 0.6, p))
	if is_instance_valid(_view):
		_view.cone = 1.0 - smoothstep(0.05, 0.85, p)
	if _eye != null and is_instance_valid(_view) and _view.noah_eye_anchor() != null:
		_eye.global_transform = _view.noah_eye_anchor().global_transform
	while _shot_i < _shots.size() and p >= _shots[_shot_i]:
		_shoot(_shot_i)
		_shot_i += 1
	if _t >= _len:
		_end_dying()


func _end_dying() -> void:
	_eye_off()
	var n: int = int(_info.get("n", 0))
	if not _paths.is_empty() and n >= 1 and n <= Head.deaths.size():
		(Head.deaths[n - 1] as Dictionary)["frames"] = _paths.duplicate()
		prune(n)
		Head.dirty = true
	phase = Phase.IDLE
	_view = null
	_blocker.visible = false
	var tw: Tween = create_tween()
	tw.tween_property(_ink, "modulate:a", 0.0, 0.5)
	tw.tween_callback(func() -> void: _ink.visible = false)
	death_shown.emit()


# --- 2. камера глаз и кадры -------------------------------------------------------------------

func _eye_on() -> void:
	if _vp == null:
		_vp = SubViewport.new()
		_vp.name = "EyeViewport"
		_vp.size = Vector2i(EYE_SIZE, EYE_SIZE)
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
	_eye.current = true
	if is_instance_valid(_view) and _view.noah_eye_anchor() != null:
		_eye.global_transform = _view.noah_eye_anchor().global_transform
	_vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS


func _eye_off() -> void:
	if _vp != null:
		_vp.render_target_update_mode = SubViewport.UPDATE_DISABLED


func _shoot(i: int) -> void:
	if _vp == null or not can_capture():
		return
	var img: Image = _vp.get_texture().get_image()
	if img == null or img.is_empty():
		return
	var dir: String = frames_dir(int(_info.get("n", 0)))
	DirAccess.make_dir_recursive_absolute(dir)
	var path: String = "%s%d.png" % [dir, i]
	if img.save_png(path) == OK:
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


## Хранить кадры только последних KEEP_DEATHS смертей (n — номер новой): старые папки и папки
## с номерами больше n (прошлое прохождение) удаляются, у их записей в голове пути снимаются.
static func prune(n: int, root: String = FRAMES_DIR) -> void:
	if DirAccess.dir_exists_absolute(root):
		for d: String in DirAccess.get_directories_at(root):
			if not d.is_valid_int():
				continue
			var k: int = d.to_int()
			if k > n or k <= n - KEEP_DEATHS:
				_remove_dir(root + d)
	for i: int in range(mini(Head.deaths.size(), maxi(0, n - KEEP_DEATHS))):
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
			if f.ends_with(".png"):
				files.append(f)
		files.sort()
		for f: String in files:
			out.append(frames_dir(n) + f)
	return out


# --- 3. флешбек ------------------------------------------------------------------------------

## Нарезка флешбека — чистая функция. last — кадры последней смерти (держатся дольше), older —
## по кадру прошлых смертей, свежие сначала (мелькают). stage — стадия стресса (0 — норма),
## stages — сколько их всего. Длина и рваность растут со стадией, всего не больше FLASH_MAX.
## [{path, seconds, last}], path "" — чёрная вспышка между кадрами.
static func flashback_cuts(last: Array[String], older: Array[String], stage: int, stages: int) -> Array[Dictionary]:
	var cuts: Array[Dictionary] = []
	if last.is_empty():
		return cuts
	var rag: float = clampf(float(stage) / float(maxi(1, stages - 1)), 0.0, 1.0)
	var total: float = minf(FLASH_MAX, FLASH_BASE + FLASH_PER_STAGE * float(stage)) - FLASH_FADE
	var n_old: int = mini(older.size(), 1 + stage * 2)
	# Прошлые смерти: одна-две в начале, дальше — врезками между кадрами последней (чем выше
	# стадия, тем чаще), на высоких — с чёрными вспышками.
	var head: int = mini(n_old, 1 + int(rag >= 0.5))
	var olds: Array[String] = older.slice(0, n_old)
	var old_i: int = 0
	var seq: Array[Dictionary] = []
	for i: int in range(head):
		seq.append({"path": olds[old_i], "last": false})
		old_i += 1
		if rag >= 0.5:
			seq.append({"path": "", "last": false})
	for j: int in range(last.size()):
		if j > 0 and old_i < olds.size() and (j % maxi(1, 3 - stage) == 0):
			seq.append({"path": olds[old_i], "last": false})
			old_i += 1
			if rag >= 0.75:
				seq.append({"path": "", "last": false})
		seq.append({"path": last[j], "last": true})
	# Время: врезки — короткие (с дрожью по стадии), остальное — кадрам последней смерти,
	# последний кадр держится вдвое дольше.
	var short: float = 0.0
	var weights: float = 0.0
	for k: int in range(seq.size()):
		if bool(seq[k]["last"]):
			weights += 2.0 if k == seq.size() - 1 else 1.0
		else:
			var jitter: float = 1.0 + rag * (float((k * 37 + stage * 11) % 5) - 2.0) * 0.2
			seq[k]["seconds"] = (FLASH_OLD_CUT if seq[k]["path"] != "" else FLASH_GAP) * jitter
			short += float(seq[k]["seconds"])
	var rest: float = maxf(0.2 * float(last.size()), total - short)
	for k: int in range(seq.size()):
		if bool(seq[k]["last"]):
			var w: float = 2.0 if k == seq.size() - 1 else 1.0
			var jitter: float = 1.0 + rag * (float((k * 53 + stage * 7) % 5) - 2.0) * 0.12
			seq[k]["seconds"] = rest * w / weights * jitter
	# Не длиннее предела: лишнее срезаем с конца пропорционально.
	var sum: float = 0.0
	for c: Dictionary in seq:
		sum += float(c["seconds"])
	var cap: float = FLASH_MAX - FLASH_FADE
	if sum > cap:
		for c: Dictionary in seq:
			c["seconds"] = float(c["seconds"]) * cap / sum
	for c: Dictionary in seq:
		cuts.append(c)
	return cuts


## Сколько длится нарезка (без затухания).
static func cuts_length(cuts: Array[Dictionary]) -> float:
	var s: float = 0.0
	for c: Dictionary in cuts:
		s += float(c["seconds"])
	return s


## Флешбек смерти номер n (по умолчанию последней): её кадры и по кадру прошлых. Нет кадров —
## false, флешбека нет.
func play_flashback(n: int = -1) -> bool:
	if n < 0:
		n = Head.deaths.size()
	if not enabled() or phase != Phase.IDLE:
		return false  # без графики не показываем (и чужие кадры с диска не трогаем)
	var last: Array[String] = frames_of(n)
	if last.is_empty():
		return false
	var older: Array[String] = []
	for i: int in range(n - 1, maxi(0, n - KEEP_DEATHS), -1):
		var f: Array[String] = frames_of(i)
		if not f.is_empty():
			older.append(f[(i * 3) % f.size()])
	_cuts = flashback_cuts(last, older, Development.stage_index(), maxi(1, Development.stages.size()))
	_flash_bleed = clampf(float(Development.stage_index()) / float(maxi(1, Development.stages.size() - 1)), 0.0, 1.0)
	_flash_mat.set_shader_parameter("bleed", 0.25 + 0.75 * _flash_bleed)
	_flash_mat.set_shader_parameter("tones", 3.0 if _flash_bleed < 0.5 else 2.0)
	_flash_mat.set_shader_parameter("fade", 1.0)
	_cut_i = -1
	_cut_t = 0.0
	_flash_left = cuts_length(_cuts) + FLASH_FADE
	phase = Phase.FLASHBACK
	_flash_bg.visible = true
	_flash_bg.modulate.a = 1.0
	_flash.visible = true
	_blocker.visible = true
	_blocker.grab_focus()
	_muffle_on()
	_set_muffle(maxf(_muffle, 0.7))
	_next_cut()
	return true


func _next_cut() -> void:
	_cut_i += 1
	_cut_t = 0.0
	if _cut_i >= _cuts.size():
		return
	var c: Dictionary = _cuts[_cut_i]
	var path: String = str(c["path"])
	var tex: Texture2D = null
	if path != "":
		var img: Image = Image.load_from_file(path)
		if img != null and not img.is_empty():
			tex = ImageTexture.create_from_image(img)
	_flash.texture = tex
	_flash_mat.set_shader_parameter("seed", float(_cut_i) * 1.618)
	# Последняя смерть — чуть наплывает, прошлые — дёргаются.
	_flash.pivot_offset = _flash.size / 2.0
	_flash.scale = Vector2.ONE * (1.04 if bool(c["last"]) else 1.0 + 0.06 * _flash_bleed)
	_flash.rotation = 0.0 if bool(c["last"]) else (float(_cut_i % 3) - 1.0) * 0.02 * (1.0 + _flash_bleed)


func _advance_flashback(delta: float) -> void:
	_flash_left -= delta
	_cut_t += delta
	if _cut_i < _cuts.size():
		var c: Dictionary = _cuts[_cut_i]
		if bool(c["last"]):
			_flash.scale = _flash.scale.lerp(Vector2.ONE * 1.1, minf(1.0, delta * 0.4))
		if _cut_t >= float(c["seconds"]):
			_next_cut()
	if _cut_i >= _cuts.size():
		# Затухание: кадр гаснет в чернила, под ним — уже новый мир.
		var a: float = clampf(_flash_left / FLASH_FADE, 0.0, 1.0)
		_flash_bg.modulate.a = a
		_flash.modulate.a = a
	if _flash_left <= 0.0:
		_end_flashback()


func _end_flashback() -> void:
	phase = Phase.IDLE
	_flash.visible = false
	_flash.texture = null
	_flash.modulate.a = 1.0
	_flash_bg.visible = false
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


# --- 4. фантомная боль -----------------------------------------------------------------------

func start_phantom() -> void:
	_phantom.left = PHANTOM_SECONDS


func phantom_left() -> float:
	return _phantom.left


## Пульс по краю экрана: тёмно-красные полосы, сердцебиение, слабеет к концу.
class PhantomEdge extends Control:
	const BANDS: int = 10
	var left: float = 0.0
	var _t: float = 0.0

	func _process(delta: float) -> void:
		_t += delta
		if left > 0.0 or visible:
			queue_redraw()

	func _draw() -> void:
		if left <= 0.0:
			return
		var k: float = clampf(left / DeathShow.PHANTOM_SECONDS, 0.0, 1.0)
		var beat: float = pow(maxf(0.0, sin(_t * TAU * 0.9)), 6.0)
		var s: float = k * (0.35 + 0.65 * beat)
		var w: float = minf(size.x, size.y) * 0.08
		for i: int in range(BANDS):
			var t: float = float(i) / BANDS
			var inset: float = w * t
			var c: Color = Color(0.35, 0.02, 0.02, s * (1.0 - t) * 0.3)
			var band: float = w / BANDS + 0.5
			draw_rect(Rect2(inset, inset, size.x - inset * 2.0, band), c)
			draw_rect(Rect2(inset, size.y - inset - band, size.x - inset * 2.0, band), c)
			draw_rect(Rect2(inset, inset + band, band, size.y - (inset + band) * 2.0), c)
			draw_rect(Rect2(size.x - inset - band, inset + band, band, size.y - (inset + band) * 2.0), c)


# --- звук ------------------------------------------------------------------------------------

## Низкочастотный фильтр на шине Master (звука пока нет — заработает сам, когда появится).
func _muffle_on() -> void:
	if _lowpass != null:
		return
	var bus: int = AudioServer.get_bus_index("Master")
	if bus < 0:
		return
	_lowpass = AudioEffectLowPassFilter.new()
	_lowpass.cutoff_hz = OPEN_HZ
	_bus_db = AudioServer.get_bus_volume_db(bus)
	AudioServer.add_bus_effect(bus, _lowpass)


func _set_muffle(k: float) -> void:
	_muffle = k
	var bus: int = AudioServer.get_bus_index("Master")
	if _lowpass == null or bus < 0:
		return
	_lowpass.cutoff_hz = OPEN_HZ * pow(MUFFLE_HZ / OPEN_HZ, k)
	AudioServer.set_bus_volume_db(bus, _bus_db + MUFFLE_DB * k)


func _unmuffle() -> void:
	if _lowpass == null:
		return
	var bus: int = AudioServer.get_bus_index("Master")
	if bus >= 0:
		for i: int in range(AudioServer.get_bus_effect_count(bus) - 1, -1, -1):
			if AudioServer.get_bus_effect(bus, i) == _lowpass:
				AudioServer.remove_bus_effect(bus, i)
		AudioServer.set_bus_volume_db(bus, _bus_db)
	_lowpass = null
