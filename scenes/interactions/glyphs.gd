extends RefCounted
## Один рисунок в меню человека, в ряду действий и над целью.
const SHAPES := {
	"mix": '<path d="M7 17h18l-4 7H11z M16 5c0 0-4 5-4 7a4 4 0 0 0 8 0c0-2-4-7-4-7z" fill="#bef4df"/>',
	"move": '<path d="M6 22h7l4 4 8-8q-1-3-7 0l-4-2H7M11 10h13m-5-5 5 5-5 5"/>',
	"spoil": '<path d="M9 10 6 7l4-3 4 4-2 2 12 12-3 3L9 12z M18 14l5-6 2 2-4 6M13 18l-5 7-2-2 4-7 M15 5l2 3 M6 13l-2 2"/>',
	"distract": '<path d="M7 19l4-3 4 4-3 4H7z" fill="#bef4df"/><path d="M9 12q9-2 10 8M8 7q15-2 16 13"/>',
	"say": '<path d="M6 10q8-7 19 0v9q-4 3-10 2l-6 4 1-5-4-2z M11 13h9 M11 17h6"/>',
}
static var _cache: Dictionary = {}


static func icon(lever: String) -> Texture2D:
	if not SHAPES.has(lever):
		return null
	if not _cache.has(lever):
		var svg := '<svg xmlns="http://www.w3.org/2000/svg" width="32" height="32"><circle cx="16" cy="16" r="15" fill="#122826" stroke="#90d5bb" stroke-width="1.5"/><g stroke="#d4fbe8" fill="none" stroke-width="2.1" stroke-linecap="round" stroke-linejoin="round">%s</g></svg>' % SHAPES[lever]
		var image := Image.new()
		if image.load_svg_from_string(svg, 2.0) != OK:
			return null
		image.generate_mipmaps()
		_cache[lever] = ImageTexture.create_from_image(image)
	return _cache[lever]


## В старых наборах и на полигоне нет поля lever. Используем только
## однозначные свойства команды, без разбора подписей и сюжетных ключей.
static func role_of(id: String) -> String:
	var explicit := Actions.lever_of(id)
	if explicit != "":
		return explicit
	if id.begins_with("talk:"):
		return "say"
	if id.begins_with("b:frame:"):
		return "move"
	if id == "b:stone":
		return "distract"
	if id.begins_with("b:pick:") or id.begins_with("b:recover:"):
		return "move"
	var a: Dictionary = Actions.actions.get(id.get_slice(Actions.DOSE_SEP, 0), {})
	if a.is_empty():
		return ""
	if Actions.dose_of(id) != "":
		return "mix"
	match str(a.verb):
		"steal", "plant": return "move"
		"talk": return "say"
		"distract": return "distract"
	for effect: Dictionary in a.effects:
		if effect.k == "object" and effect.value == "drugged":
			return "mix"
		if effect.k == "object" and a.verb == "sabotage":
			return "spoil"
		if effect.k == "item_give" and a.kind in ["object", "zone"]:
			return "move"
	return ""


static func decorate(button: Button, id: String) -> void:
	var role := role_of(id)
	if not role.is_empty():
		button.add_theme_constant_override("icon_max_width", 23)
		button.icon = icon(role)
