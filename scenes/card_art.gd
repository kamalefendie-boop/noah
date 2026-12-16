class_name CardArt
extends Control
## Карта навыка (вынесено из hud.gd, #198): арт и насечки ступеней в нижней полосе (трещина —
## отдельным слоем сверху, CrackOverlay). Плюс арт интерфейса: карты навыков (400×610, внизу пустая
## полоса под насечки) и кляксы (512×512, чёрное с альфой, цвет задаёт движок). Нет файла — серая
## заглушка.

const CARD_PATH: String = "res://art/ui/cards/skill_card_%s.png"
const BLOT_PATH: String = "res://art/ui/blots/ink_blot_%s_%s.png"

var tex: Texture2D
var rank: int = -1
var max_rank: int = 3


static func card_texture(sid: String) -> Texture2D:
	var path: String = CARD_PATH % sid
	return load(path) if ResourceLoader.exists(path) else null


## Клякса по виду и номеру: варианты a/b чередуются. Один знак — один смысл (ревью
## избыточности B8): в игре только smear — порченая запись в памяти — и small — пятна смерти
## на земле. Остальные файлы в art/ui/blots лежат, но не используются.
static func blot_texture(kind: String, n: int = 0) -> Texture2D:
	var ids: Dictionary = {"round": 1, "splash": 2, "drips": 3, "small": 4, "smear": 5, "thumbprint": 6,
			"ring": 7, "spatter": 8, "scribble": 9}
	var path: String = BLOT_PATH % ["%d_%s" % [ids.get(kind, 1), kind], "a" if n % 2 == 0 else "b"]
	return load(path) if ResourceLoader.exists(path) else null


## Один рисунок и одна пропорция для раздачи и страницы «Ной».
static func make(sid: String, face_down: bool, blot: bool, w: float) -> CardArt:
	var card: CardArt = CardArt.new()
	card.custom_minimum_size = Vector2(w, w * 610.0 / 400.0)
	card.tex = card_texture("back" if face_down else sid)
	card.rank = -1 if face_down else Head.skill_rank(sid)
	card.max_rank = Development.MAX_RANK
	if blot:
		var crack: CrackOverlay = CrackOverlay.new()
		crack.set_anchors_preset(Control.PRESET_FULL_RECT)
		crack.mouse_filter = Control.MOUSE_FILTER_IGNORE
		card.add_child(crack)
	return card


func _draw() -> void:
	var r: Rect2 = Rect2(Vector2.ZERO, size)
	if tex != null:
		draw_texture_rect(tex, r, false)
	else:
		draw_rect(r, Color(0.3, 0.27, 0.22))
	if rank >= 0:
		# Полоса внизу карты — примерно 84–96 % высоты.
		var band_y: float = size.y * 0.865
		var band_h: float = size.y * 0.075
		var notch_w: float = size.x * 0.06
		var gap: float = size.x * 0.06
		var total: float = max_rank * notch_w + (max_rank - 1) * gap
		var x0: float = (size.x - total) / 2.0
		for i: int in range(max_rank):
			var nr: Rect2 = Rect2(x0 + i * (notch_w + gap), band_y, notch_w, band_h)
			if i < rank:
				draw_rect(nr, Color(0.1, 0.07, 0.05))
			else:
				draw_rect(nr, Color(0.1, 0.07, 0.05, 0.85), false, 1.5)
