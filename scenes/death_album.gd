class_name DeathAlbum
extends ScrollContainer
## Альбом смертей (#121): страница журнала. Каждая смерть этой арки, новая сверху: стоп-кадр камеры
## глаз (user://deaths/<n>/), когда это было — днём арки и частью дня, строка смерти словами Ноя и кто
## убил, строка-цепочка причины (DeathChain). Только читает голову; кадров нет (headless, старая запись) — рамка пустая.

const INK: Color = Color(0.88, 0.82, 0.7)
const DIM: Color = Color(0.66, 0.6, 0.5)
const GOLD: Color = Color(0.92, 0.78, 0.5)
const EMPTY: String = "Здесь останутся воспоминания о том, как оборвался мой путь."
const BY_LINE: String = "Убил: %s."

var _box: VBoxContainer
var _font: Font


func _init(font: Font) -> void:
	_font = font
	size_flags_vertical = Control.SIZE_EXPAND_FILL
	horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_box = VBoxContainer.new()
	_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_box.add_theme_constant_override("separation", 18)
	add_child(_box)


func refresh() -> void:
	for c: Node in _box.get_children():
		c.queue_free()
	scroll_vertical = 0
	var shown: int = 0
	for n: int in entries():
		_box.add_child(_card(n))
		shown += 1
	if shown == 0:
		_box.add_child(Lettering.empty_page(EMPTY, INK))


## Номера смертей (с 1) этой арки, новые первыми; записи срыва не в альбоме.
static func entries() -> Array[int]:
	var out: Array[int] = []
	for i: int in range(Head.deaths.size() - 1, -1, -1):
		var d: Dictionary = Head.deaths[i]
		if str(d.get("arc", Head.arc)) == Head.arc and not Head.is_breakdown(d):
			out.append(i + 1)
	return out


## Когда: «третий день, вечер» — день арки словами и часть дня.
static func when_words(step: int) -> String:
	var t: Dictionary = Clock.step_to_time(step)
	return "%s день, %s" % [DayTasks.day_words(int(t["day"])), str(DayTasks.PARTS[Clock.day_part(step)])]


## Кто убил — именем человека, прозвищем безымянного или подписью вида; неизвестный — пусто.
static func killer_words(d: Dictionary) -> String:
	var by: String = Head.death_by_of(d)
	if ArcData.npcs().has(by):
		return BY_LINE % ArcData.npc_name(by)
	var nick: String = Relations.nameless_name(by)
	if nick != "":
		return BY_LINE % nick
	if by.begins_with("kind:"):
		var kname: String = str((ArcData.kinds().get(by.trim_prefix("kind:"), {}) as Dictionary).get("name", ""))
		if kname != "":
			return BY_LINE % kname
	return ""


## Имена узлов — для тестов: «death_<n>», кадр — «frame».
func _card(n: int) -> Control:
	var d: Dictionary = Head.deaths[n - 1]
	var row: HBoxContainer = HBoxContainer.new()
	row.name = "death_%d" % n
	row.add_theme_constant_override("separation", 16)
	var frame: Control = Control.new()
	frame.custom_minimum_size = Vector2(160, 160)
	row.add_child(frame)
	var frames: Array[String] = DeathShow.frames_of(n)
	if not frames.is_empty():
		var img: Image = Image.load_from_file(frames[frames.size() - 1])
		if img != null and not img.is_empty():
			var shot: TextureRect = TextureRect.new()
			shot.name = "frame"
			shot.set_anchors_preset(Control.PRESET_FULL_RECT)
			shot.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			shot.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
			shot.texture = ImageTexture.create_from_image(img)
			frame.add_child(shot)
	var right: VBoxContainer = VBoxContainer.new()
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(right)
	right.add_child(_label(when_words(int(d.get("step", 0))), 16, DIM))
	right.add_child(_label(LifeWords.death_line(d), 20, GOLD))
	var chain: String = DeathChain.words(d)
	if chain != "":
		var cl: Label = _label(chain, 16, INK)
		cl.name = "chain"
		right.add_child(cl)
	var by: String = killer_words(d)
	if by != "":
		right.add_child(_label(by, 16, INK))
	return row


func _label(text: String, font_size: int, color: Color) -> Label:
	var l: Label = Label.new()
	l.text = text
	l.autowrap_mode = TextServer.AUTOWRAP_WORD
	l.custom_minimum_size = Vector2(240, 0)
	l.add_theme_font_override("font", Lettering.BOLD if font_size >= 20 else _font)
	l.add_theme_font_size_override("font_size", Settings.reading_size(font_size))
	l.add_theme_color_override("font_color", color)
	return l
