extends Node
## Отдельная демонстрация на тестовой арке. Свои файлы памяти, настроек и сохранения.
const MainScene = preload("exploration.gd")


func _ready() -> void:
	ArcData.arcs_override = [ArcData.TEST_ARC.duplicate()]
	ArcData.clear_cache()
	ArcData.use_arc(ArcData.first_arc_id())
	Snapshots.cache_dir = "user://exploration_snapshots/"
	Settings.load_from("user://exploration_settings.json")
	Outcomes.reset("user://noah_ui_demo_memory.json")
	LoopManager.reset("user://noah_ui_demo.json")
	World.load_arc()
	add_child(MainScene.new())
