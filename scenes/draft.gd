extends Node
## Запуск пробы — арки в работе (data/arcs.json → drafts; #566): godot --path . scenes/draft.tscn.
## Обычная игра её не видит: свои файлы сохранения, памяти дара и снимков.
const EachArc = preload("res://tools/each_arc.gd")


func _ready() -> void:
	var list: Array = EachArc.drafts()
	if list.is_empty():
		push_error("Проб нет: data/arcs.json → drafts пуст")
		return
	var arc: Dictionary = list[0]
	ArcData.arcs_override = [arc.duplicate()]
	ArcData.clear_cache()
	ArcData.use_arc(str(arc["id"]))
	Snapshots.cache_dir = "user://draft_snapshots/"
	Snapshots.clear()
	Outcomes.reset("user://draft_memory.json")
	LoopManager.reset("user://draft.json")
	World.load_arc()
	add_child((load("res://scenes/main.tscn") as PackedScene).instantiate())
