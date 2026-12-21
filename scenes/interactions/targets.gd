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


func describe(key: String, hover: bool) -> Dictionary:
	var who := key.get_slice(":", 1)
	var talk: bool = speakers.has(key) and not Dialogues.talks_with(who, false).is_empty()
	var enabled := talk or builtins.has(key)
	var chosen := ""
	var why := ""
	var missing: Dictionary = {}
	var active: Array[String] = []
	for id: String in ids[key]:
		var blocked := reason(Actions.actions[id])
		var role := Signs.role_of(id)
		if blocked.is_empty():
			if role != "" and role not in active:
				active.append(role)
			if not enabled or (role != "" and Signs.role_of(chosen) == ""):
				chosen = id
			enabled = true
		elif chosen == "" and not enabled:
			chosen = id
			why = blocked
		if hover and blocked != "" and role != "":
			missing.get_or_add(role, blocked)
	if talk and not active.has("say"):
		active.append("say")
	var icons: Array[String] = []
	for role: String in roles[key]:
		icons.append(role)
	if talk and not icons.has("say"):
		icons.append("say")
	var tip := ""
	if hover:
		if key.begins_with("object:"):
			tip = str(Actions.object_labels.get(who, ""))
			var state := state_line(who)
			if state != "":
				tip += " · " + state
		elif key.begins_with("npc:"):
			tip = ArcData.npc_name(who)
		else:
			tip = str(ArcData.zones().get(who, {}).get("label", ""))
		if chosen != "":
			tip += "\n" + str(Actions.actions[chosen].label)
			if enabled:
				var hint := Actions.hint(chosen)
				if hint != Actions.NO_HINT:
					tip += "\n" + hint
				if not Actions._near(Actions.actions[chosen]):
					tip += "\nПодойди ближе."
			else:
				tip += "\n" + why
		elif talk:
			tip += "\nПоговорить"
		elif builtins.has(key):
			tip += "\n" + str(builtins[key])
		else:
			tip += "\nТолько в бою." if key.begins_with("object:") else "\nСейчас поговорить не получится."
		for role: String in missing:
			if not active.has(role) and missing[role] != why:
				tip += "\n%s · %s" % [ROLE_NAMES[role], missing[role]]
				break
	return {"enabled": enabled, "icons": icons, "active": active, "tip": tip}
