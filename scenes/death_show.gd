class_name DeathShow
extends CanvasLayer
## Подача смерти и возврата («Летопись», раздел 5): только интерфейс, в мир не пишет и на шаги мира
## не влияет. Мир к началу показа уже восстановлен и записан на диск (LoopManager.resolve_death).
## Числа подачи — data/death_show.json (conf()).
##
## 1. Показ смерти (3–5 с): вид держит последний миг старого мира (WorldView.hold), Ной падает
##    назад или вперёд на малой скорости, цвет уходит в чернила, звук глохнет, конус зрения
##    сужается в точку. Вторая камера у глаз Ноя (SubViewport) снимает стоп-кадры в
##    user://deaths/<номер смерти>/<i>.png; в голову — только пути у записи смерти.
## 2. Флешбек при возврате: после пересборки вида — нарезка стоп-кадров этой и прошлых смертей
##    через чернильный шейдер (shaders/flashback.gdshader); не пропускается. Кадров нет — нет.
##    Не больше flashback.max_flips_per_second смен кадра в секунду (ux U29); настройка игрока
##    «Спокойный флешбек» (Settings.calm_flashback) — кадры дольше, без врезок, переходы плавные.
## 3. Фантомная боль — портретом Ноя (лицо phantom.face и оттенок), пока не пройдут phantom.seconds
##    игры после возврата: камп читает noah_face() и phantom_tint(). Край экрана занят тоном места.
## Без графики (headless) ничего не снимается и не пишется; показ выключен (force_show — для тестов).

signal death_shown
signal flashback_done

enum Phase { IDLE, DYING, FLASHBACK }

const DATA_PATH: String = "res://data/death_show.json"
## Камера глаз (техника, не подгонка).
const EYE_SIZE: int = 512
const EYE_NEAR: float = 0.05
const EYE_FOV: float = 75.0
const FRAMES_DIR: String = "user://deaths/"
## Звук открыт: срез фильтра выше слышимого.
const OPEN_HZ: float = 20500.0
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
var _calm: bool = false
var _phantom_left: float = 0.0
var _lowpass: AudioEffectLowPassFilter
var _bus_db: float = 0.0
var _muffle: float = 0.0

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


## Ошибки данных подачи (тест): всё, что читает сцена, на месте и в своих пределах.
static func check() -> Array[String]:
	var errors: Array[String] = []
	var need: Dictionary = {
		"dying": ["new_seconds", "repeat_seconds", "slow_new", "slow_repeat", "muffle_hz", "muffle_db"],
		"flashback": ["base_seconds", "per_stage_seconds", "max_seconds", "fade_seconds", "max_flips_per_second",
				"last_cut_factor", "last_min_frames"],
		"calm": ["cut_seconds", "blend_seconds"],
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
	for key: String in ["shots_new", "shots_repeat"]:
		var shots: Variant = (conf().get("dying", {}) as Dictionary).get(key)
		if not (shots is Array) or (shots as Array).is_empty() or (shots as Array).size() > 5:
			errors.append("death_show.json: dying.%s — от 1 до 5 долей показа" % key)
	if errors.is_empty():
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


## Длина показа смерти (с): новая — целиком, повторная — короче.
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
	_len = dying_seconds(is_new)
	_t = 0.0
	_shots = []
	for s: Variant in (conf()["dying"] as Dictionary)["shots_new" if is_new else "shots_repeat"]:
		_shots.append(float(s))
	_shot_i = 0
	_paths = []
	phase = Phase.DYING
	view.hold()
	var cell: Array = info.get("cell", [0, 0])
	var back: bool = WorldView.death_falls_back(Vector2i(int(cell[0]), int(cell[1])), int(info.get("dir", 0)),
			info.get("hit_from", []))
	var speed: float = num("dying", "slow_new" if is_new else "slow_repeat")
	var from: float = 0.0
	if not is_new:
		# Повторная — короче: падение начинается позже, чтобы удар о землю попал в показ.
		from = maxf(0.0, view.noah_death_length(back) - _len * 0.9 * speed)
	view.play_noah_death(back, speed, from)
	# Чернила смерти на земле под Ноем (#179): видны и игровой камере, и камере глаз; мир потом пересоздаётся.
	InkFx.ground(view, "ink_death", WorldView.cell_center(Vector2i(int(cell[0]), int(cell[1]))),
			"death:%d" % int(info.get("n", 0)))
	# Пыль от падения тела (#179, шаг 3).
	InkFx.fly(view, "dust_fall", WorldView.cell_center(Vector2i(int(cell[0]), int(cell[1]))) + Vector3(0.0, 0.3, 0.0),
			Vector3.ZERO, "death:%d:fall" % int(info.get("n", 0)))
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
	if _phantom_left > 0.0 and not Clock.paused and phase == Phase.IDLE:
		_phantom_left = maxf(0.0, _phantom_left - delta)
	if phase == Phase.IDLE and _muffle > 0.0:
		_set_muffle(maxf(0.0, _muffle - delta * 1.5))  # звук возвращается
		if _muffle <= 0.0:
			_unmuffle()


## Продвинуть показ на delta секунд (тесты зовут напрямую, без кадров).
func advance(delta: float) -> void:
	_process(delta)


func _advance_dying(delta: float) -> void:
	_t += delta
	var p: float = clampf(_t / _len, 0.0, 1.0) if _len > 0.0 else 1.0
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
			if f.ends_with(".png"):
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
	var k: int = clampi(floori(total / cut + 0.0001), 1, last.size())
	for p: String in _spread(last, k):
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


## Флешбек смерти номер n (по умолчанию последней): её кадры и по кадру прошлых. Нет кадров —
## false, флешбека нет. Спокойный — по настройке игрока (Settings.calm_flashback).
func play_flashback(n: int = -1) -> bool:
	if n < 0:
		n = Head.deaths.size()
	if not enabled() or phase != Phase.IDLE:
		return false  # без графики не показываем (и чужие кадры с диска не трогаем)
	var last: Array[String] = frames_of(n)
	if last.is_empty():
		return false
	var older: Array[String] = []
	for i: int in range(n - 1, maxi(0, n - keep_deaths()), -1):
		var f: Array[String] = frames_of(i)
		if not f.is_empty():
			older.append(f[(i * 3) % f.size()])
	_calm = Settings.calm_flashback_on()
	var stages: int = maxi(1, Development.stages.size())
	_cuts = flashback_cuts(last, older, Growth.stage_index(), stages, _calm)
	_flash_bleed = clampf(float(Growth.stage_index()) / float(maxi(1, stages - 1)), 0.0, 1.0)
	_flash_mat.set_shader_parameter("bleed", 0.25 + 0.75 * _flash_bleed)
	_flash_mat.set_shader_parameter("tones", 3.0 if _flash_bleed < 0.5 else 2.0)
	_flash_mat.set_shader_parameter("fade", 1.0)
	_cut_i = -1
	_cut_t = 0.0
	_flash_left = cuts_length(_cuts) + fade_seconds()
	phase = Phase.FLASHBACK
	_flash_bg.visible = true
	_flash_bg.modulate.a = 0.0 if _calm else 1.0  # спокойный — проступает плавно
	_flash.visible = true
	_flash.modulate.a = 0.0 if _calm else 1.0
	_blocker.visible = true
	_blocker.grab_focus()
	_muffle_on()
	_set_muffle(maxf(_muffle, 0.7))
	_next_cut()
	return true


## Спокойный ли идёт флешбек (тесты, отладка).
func calm_now() -> bool:
	return phase == Phase.FLASHBACK and _calm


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
	# Последняя смерть — чуть наплывает, прошлые — дёргаются; в спокойном — только наплыв.
	_flash.pivot_offset = _flash.size / 2.0
	var still: bool = bool(c["last"]) or _calm
	_flash.scale = Vector2.ONE * (1.04 if still else 1.0 + 0.06 * _flash_bleed)
	_flash.rotation = 0.0 if still else (float(_cut_i % 3) - 1.0) * 0.02 * (1.0 + _flash_bleed)


func _advance_flashback(delta: float) -> void:
	_flash_left -= delta
	_cut_t += delta
	if _cut_i < _cuts.size():
		var c: Dictionary = _cuts[_cut_i]
		if bool(c["last"]):
			_flash.scale = _flash.scale.lerp(Vector2.ONE * 1.1, minf(1.0, delta * 0.4))
		if _calm:
			_calm_blend(float(c["seconds"]))
		if _cut_t >= float(c["seconds"]):
			_next_cut()
	if _cut_i >= _cuts.size():
		# Затухание: кадр гаснет в чернила, под ним — уже новый мир.
		var fade: float = fade_seconds()
		var a: float = clampf(_flash_left / fade, 0.0, 1.0) if fade > 0.0 else 0.0
		_flash_bg.modulate.a = a
		_flash.modulate.a = a
	if _flash_left <= 0.0:
		_end_flashback()


## Спокойный флешбек: кадр проступает из чернил и уходит в них (не резкой сменой); первый
## проступает вместе с фоном, последний не гаснет до общего затухания.
func _calm_blend(seconds: float) -> void:
	var blend: float = maxf(0.01, num("calm", "blend_seconds"))
	var rise: float = clampf(_cut_t / blend, 0.0, 1.0)
	var fall: float = 1.0 if _cut_i == _cuts.size() - 1 else clampf((seconds - _cut_t) / blend, 0.0, 1.0)
	_flash.modulate.a = minf(rise, fall)
	if _cut_i == 0:
		_flash_bg.modulate.a = rise


func _end_flashback() -> void:
	phase = Phase.IDLE
	_flash.visible = false
	_flash.texture = null
	_flash.modulate.a = 1.0
	_flash_bg.visible = false
	_flash_bg.modulate.a = 1.0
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
	_lowpass.cutoff_hz = OPEN_HZ * pow(num("dying", "muffle_hz") / OPEN_HZ, k)
	AudioServer.set_bus_volume_db(bus, _bus_db + num("dying", "muffle_db") * k)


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
