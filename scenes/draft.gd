extends Node
## Запуск пробы — арки в работе (data/arcs.json → drafts; #566): godot --path . scenes/draft.tscn.
## Обычная игра её не видит: свои файлы сохранения, памяти дара и снимков.
static var requested := false
const SAVE_PATH := "user://draft.json"
const GIFT_PATH := "user://draft_memory.json"


func _ready() -> void:
	if get_tree().current_scene == self:
		# Меню паузы перезагружает текущую сцену. Ею должна быть сама игра.
		requested = true
		get_tree().change_scene_to_file.call_deferred("res://scenes/main.tscn")
		return
	if prepare():
		add_child((load("res://scenes/main.tscn") as PackedScene).instantiate())


## Та же проба в экспортированной игре, где нет служебных скриптов редактора.
static func prepare() -> bool:
	var config: Dictionary = ArcData.load_json(ArcData.ARCS_FILE)
	var list: Array = config.get("drafts", [])
	if list.is_empty():
		push_error("Проб нет: data/arcs.json → drafts пуст")
		return false
	var arc: Dictionary = list[0]
	ArcData.arcs_override = [arc.duplicate()]
	ArcData.clear_cache()
	ArcData.use_arc(str(arc["id"]))
	Snapshots.cache_dir = "user://draft_snapshots/"
	Snapshots.clear()
	Outcomes.reset(GIFT_PATH)
	LoopManager.reset(SAVE_PATH)
	World.load_arc()
	return true
