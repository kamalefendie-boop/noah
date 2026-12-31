extends RefCounted
## Отделяем условия действия от расстояния. К далёкой цели можно подойти,
## а если нужна вещь или другое время, сама прогулка не поможет.
const RANGE_CELLS := 4
const ROLE_NAMES := {"mix":"Подмешать", "move":"Переместить", "spoil":"Испортить", "distract":"Отвлечь", "say":"Сказать"}
const Signs = preload("glyphs.gd")
var ids: Dictionary = {}
var roles: Dictionary = {}
var speakers: Dictionary = {}
var builtins: Dictionary = {}
const PersonMenu = preload("res://scenes/exploration/person_menu.gd")


func _init() -> void:
	for id: String in Actions.actions:
		var action: Dictionary = Actions.actions[id]
		var kind: String = "npc" if action.kind == "serve" else action.kind
		if kind not in ["object", "npc", "zone"]:
			continue
		var key := kind + ":" + str(action.target)
		ids.get_or_add(key, []).append(id)
	for line: Dictionary in Dialogues.dialogues.values():
		var key := "npc:" + str(line.who)
		speakers[key] = true
		ids.get_or_add(key, [])
	for who: String in WorldState.npcs:
		ids.get_or_add("npc:" + who, [])
	for item: Dictionary in ArcData.objects():
		if not item.get("combat_actions", []).is_empty():
			ids.get_or_add("object:" + str(item.id), [])
	for key: String in ids:
		roles[key] = Actions.levers_on(key)
		for id: String in ids[key]:
			var role := Signs.role_of(id)
			if role != "" and not roles[key].has(role):
				roles[key].append(role)


func refresh_commands() -> void:
	builtins.clear()
	for entry: Dictionary in Actions.available_all():
		var id: String = entry.id
		if not id.begins_with("b:"):
			continue
		var who := PersonMenu.owner_of(id)
		if who != "":
			builtins.get_or_add("npc:" + who, entry.label)


func has_target(key: String) -> bool:
	return builtins.has(key) or speakers.has(key) or (ids.has(key) and (not ids[key].is_empty() or key.begins_with("object:")))


static func reason(action: Dictionary) -> String:
	if WorldState.busy_action != "":
		return "Сначала закончи текущее действие."
	for c: Dictionary in action.requires:
		if _visible_condition(c):
			continue
		match str(c.k):
			"item":
				var item := ArcData.item_name(str(c.name))
				return ("Уже есть — " if c.neg else "Нужно взять — ") + item
			"time", "day", "day_part": return "Сейчас неподходящее время."
			"awake": return "Сейчас спит."
			"object": return "Сейчас предмет для этого не годится."
			"near": return "Нужно подойти ближе."
			_: return "Сейчас это невозможно."
	if action.kind == "serve" and not Actions._near(action):
		return "Нужна раздача у котла."
	if Growth.has_scar("cold_hands") and Actions._is_closeness(action):
		return "Мешают холодные руки."
	return ""


static func _visible_condition(c: Dictionary) -> bool:
	if c.k == "object":
		var state := visible_state(c.name)
		if state != WorldState.objects.get(c.name, ""):
			return Rules._compare(state, c.op, c.value) != bool(c.get("neg", false))
	return Rules.check_one(c)


static func visible_state(id: String) -> String:
	var state := str(WorldState.objects.get(id, ""))
	if state == "drugged":
		state = "full"
	if state == "sawn" and Actions.object_cells.has(id) and Rules.dist(WorldState.noah_cell(), Actions.object_cells[id]) > Actions.NEAR:
		state = "ok"
	return state


static func state_line(id: String) -> String:
	return str(WorldView.STATE_WORDS.get(visible_state(id), ""))


func _can_talk(key: String) -> bool:
	return speakers.has(key) and Dialogues.has_talk_with(key.get_slice(":", 1), false)


## Обычному контуру нужен только цвет. Условия проверяем заново даже на той же клетке.
func is_enabled(key: String) -> bool:
	if builtins.has(key) or _can_talk(key):
		return true
	for id: String in ids[key]:
		if reason(Actions.actions[id]).is_empty():
			return true
	return false


func describe(key: String, hover: bool) -> Dictionary:
	var who := key.get_slice(":", 1)
	var talk := _can_talk(key)
	var enabled := talk or builtins.has(key)
	var rows: Array[Dictionary] = []
	var active: Array[String] = []
	var blocked_rows: Dictionary = {}
	if talk:
		active.append("say")
		if hover: rows.append({"role":"say", "title":"Поговорить", "detail":"", "ready":true})
	if hover and builtins.has(key):
		rows.append({"role":"", "title":str(builtins[key]).trim_suffix(": " + ArcData.npc_name(who)), "detail":"", "ready":true})
	for id: String in ids[key]:
		var blocked := reason(Actions.actions[id])
		var role := Signs.role_of(id)
		if not blocked.is_empty():
			if hover and role != "":
				blocked_rows.get_or_add(role, blocked)
			continue
		enabled = true
		if role != "" and role not in active: active.append(role)
		if not hover or (talk and role=="say"): continue
		var title := str(Actions.actions[id].label)
		if key.begins_with("npc:"):
			title = title.trim_suffix(": " + ArcData.npc_name(who))
		var detail := Actions.hint(id).replace(Actions.NO_HINT, "").strip_edges()
		if not Actions._near(Actions.actions[id]):
			detail = (detail + "\nПодойди ближе.").strip_edges()
		var row := {"role":role, "title":title, "detail":detail, "ready":true}
		if not rows.has(row): rows.append(row)
	var icons: Array[String] = []
	for role: String in roles[key]: icons.append(role)
	if talk and not icons.has("say"): icons.append("say")
	var heading := ""
	var lines := PackedStringArray()
	if hover:
		if key.begins_with("object:"):
			heading = str(Actions.object_labels.get(who, ""))
			var state := state_line(who)
			if state != "": heading += " · " + state
		if not heading.is_empty(): lines.append(heading)
		for role: String in blocked_rows:
			if not active.has(role):
				rows.append({"role":role,"title":ROLE_NAMES[role],"detail":blocked_rows[role],"ready":false})
		if rows.is_empty():
			var fallback := "Только в бою." if key.begins_with("object:") else "Сейчас поговорить не получится."
			rows.append({"role":"","title":fallback,"detail":"","ready":false})
		for row: Dictionary in rows:
			lines.append(row.title)
			if row.detail != "": lines.append(row.detail)
	return {"enabled":enabled, "icons":icons, "active":active, "title":heading, "rows":rows, "tip":"\n".join(lines)}
