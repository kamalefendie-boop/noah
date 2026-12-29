class_name Portraits
extends RefCounted
## Портреты (вынесено из hud.gd, #198): какое лицо у собеседника и какой файл его показывает,
## знак «на грани» на портрете Ноя. Только читает WorldState/ArcData, без состояния.

## Нет лица для выражения — какое взять вместо (по порядку), потом calm.
const FALLBACK: Dictionary = {"drunk_angry": ["angry", "drunk"], "drunk2": ["drunk"]}


## Выражение лица: тег реплики [#mood=…] (рычаг «страх» — afraid), иначе: зол или ловил Ноя в этой
## жизни дважды и больше — angry (пьяный — drunk_angry); ловил раз или насторожен — wary; пьян —
## drunk (в стельку — drunk2), иначе calm (ревью избыточности B2: лицо — по поимкам, отдельного
## подозрения нет). Только читает WorldState.
static func expression(who: String, mood: String) -> String:
	var expr: String = mood
	if expr == "":
		expr = "calm"
		var drunk: int = int(WorldState.npc_state(who, "drunk"))
		var caught: int = int(WorldState.npcs[who]["catches"]) if WorldState.npcs.has(who) else 0
		# Ной ударил его жестоким словом (hurt) — зол до конца жизни, даже если данные успокоили mood.
		if str(WorldState.npc_state(who, "mood")) == "angry" or int(WorldState.npc_state(who, "hurt")) == 1 \
				or caught >= 2:
			expr = "drunk_angry" if drunk >= 1 else "angry"
		elif caught == 1 or int(WorldState.npc_state(who, "alert")) == 1:
			expr = "wary"
		elif drunk >= 2:
			expr = "drunk2"
		elif drunk >= 1:
			expr = "drunk"
	return expr


## Тот же отбор для фоновой сборки, разговора и очереди хода.
static func generated_model(who: String) -> String:
	if Head.playthrough_seed == 0 or who == "noah" or not PortraitIdentity.eligible(ArcData.npcs().get(who, {})):
		return ""
	if ResourceLoader.exists("res://art/portraits/%s/calm.png" % who):
		return ""
	var model: String = PersonFigure.table().get(who, "")
	return model if PortraitIdentity.catalog().rigs.has(model) else ""


## res://art/portraits/<код>/<выражение>.png (код — npcs.json → portrait, иначе код человека:
## Лия и Пия — одно лицо). Нет такого файла — ближайшее (FALLBACK), потом calm; нет и его — null
## (тогда буква-заглушка). Нет своей папки — лицо модели тела (figures.json → people): так у
## безымянных дозорных лицо копейщика и латника.
static func texture(who: String, expr: String) -> Texture2D:
	var face: String = who
	if who != "noah" and ArcData.npcs().has(who):
		face = str((ArcData.npcs()[who] as Dictionary).get("portrait", who))
		if face == who and not ResourceLoader.exists("res://art/portraits/%s/calm.png" % face):
			face = str(PersonFigure.table().get(who, face))
			if generated_model(who) != "":
				var made: Texture2D = PortraitParts.texture(face, PortraitIdentity.key_for(who))
				if made != null:
					return made
	var tries: Array = [expr]
	tries.append_array(FALLBACK.get(expr, []))
	tries.append("calm")
	for e: Variant in tries:
		for ext: String in ["png", "jpg", "webp"]:
			var path: String = "res://art/portraits/%s/%s.%s" % [face, e, ext]
			if ResourceLoader.exists(path):
				return load(path)
	return null


## Знак на портрете Ноя: следующая смерть может довести до предела (раздел 16, «Последнее
## предупреждение»). Рамка цвета запёкшейся крови — не клякса: клякса только у порченой записи
## (ревью избыточности B8).
static func edge_mark(_n: int = 0) -> Panel:
	var p: Panel = Panel.new()
	p.set_anchors_preset(Control.PRESET_FULL_RECT)
	var sb: StyleBoxFlat = StyleBoxFlat.new()
	sb.draw_center = false
	sb.border_color = Color(0.5, 0.06, 0.05, 0.95)
	sb.set_border_width_all(4)
	p.add_theme_stylebox_override("panel", sb)
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return p
