extends Node
## Меняется только обычная стрелка внутри игры. Системные курсоры полей ввода и ссылок остаются.
enum Tip { ARROW, SPEAR, QUILL }
const HOTSPOT := Vector2(2, 2)
const TIPS: Array[Texture2D] = [
	preload("res://art/ui/cursors/arrow.png"),
	preload("res://art/ui/cursors/spear.png"),
	preload("res://art/ui/cursors/quill.png"),
]
var journal: Control
var active := -1


static func tip(book: bool, battle: bool) -> Tip:
	if book:
		return Tip.QUILL
	return Tip.SPEAR if battle else Tip.ARROW


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	journal.visibility_changed.connect(refresh)
	refresh()


func _process(_delta: float) -> void:
	refresh()


func refresh() -> void:
	if not is_instance_valid(journal):
		return
	var next := tip(journal.is_visible_in_tree(), not WorldState.combat.is_empty())
	if active == next:
		return
	active = next
	if DisplayServer.get_name() != "headless":
		Input.set_custom_mouse_cursor(TIPS[active], Input.CURSOR_ARROW, HOTSPOT)


func _exit_tree() -> void:
	if active >= 0 and DisplayServer.get_name() != "headless":
		Input.set_custom_mouse_cursor(null, Input.CURSOR_ARROW)
	active = -1
