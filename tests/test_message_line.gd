extends GutTest
## Всплывающая строка (#221): срочные — сразу, вперёд очереди; «Запомнил» подряд — одной строкой.


func test_urgent_goes_first_and_interrupted_line_waits() -> void:
	var m: MessageLine = autofree(MessageLine.new())
	m.push("Сделано: вода")
	m.push("Запомнил: раз", "", Vector2i.ZERO, MessageLine.REMEMBER)
	m.push("Попался: Йон", "", Vector2i.ZERO, MessageLine.URGENT)
	assert_eq(m.text, "Попался: Йон", "срочная — сразу на экран")
	assert_eq(m.waiting(), ["Сделано: вода", "Запомнил: раз"] as Array[String], "прерванная ждёт первой")


func test_remembered_lines_merge() -> void:
	var m: MessageLine = autofree(MessageLine.new())
	m.push("Шум.")
	for i: int in range(3):
		m.push("Запомнил: %d" % i, "", Vector2i.ZERO, MessageLine.REMEMBER)
	assert_eq(m.waiting(), ["Запомнил: 3 записи"] as Array[String])
	m.tick(100.0)
	assert_eq(m.text, "Запомнил: 3 записи")
	m.push("Запомнил: ещё", "", Vector2i.ZERO, MessageLine.REMEMBER)
	assert_eq(m.text, "Запомнил: 4 записи", "на экране — тоже склеивается")


func test_remember_words() -> void:
	assert_eq(MessageLine.remember_words(1), "Запомнил: 1 запись")
	assert_eq(MessageLine.remember_words(2), "Запомнил: 2 записи")
	assert_eq(MessageLine.remember_words(5), "Запомнил: 5 записей")
	assert_eq(MessageLine.remember_words(11), "Запомнил: 11 записей")
	assert_eq(MessageLine.remember_words(21), "Запомнил: 21 запись")
