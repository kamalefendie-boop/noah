extends SceneTree
## Бот-тестер: игра без графики для внешнего агента (`tools/bot/noah_bot.py`). Запускает его сам
## бот, руками не нужен:
##   godot_console --headless --path <проект> -s res://tools/bot_server.gd -- --port 50123 --dir <папка прогона>
## Подключается к боту по TCP на 127.0.0.1:<port> и отвечает на запросы строками JSON
## (протокол — `tools/bot_server_body.gd`). `--test-arc` — играть заглушки тестов вместо арки игры.


func _initialize() -> void:
	var body: Node = (load("res://tools/bot_server_body.gd") as GDScript).new()
	root.add_child.call_deferred(body)
