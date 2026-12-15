class_name Trace
extends RefCounted
## Лог сессии для систем мира — нижний слой (раздел 3 «Слои», шаг 2b, #148). Системы пишут событие
## сюда по имени функции лога; SessionLog при создании ставит себя приёмником и вызывает свою
## функцию с этими аргументами. Без приёмника (инструменты) — ничего.

static var sink: Callable = Callable()


static func write(event: String, args: Array = []) -> void:
	if sink.is_valid():
		sink.call(event, args)
