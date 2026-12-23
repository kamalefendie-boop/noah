extends GutTest
## Всплывающая строка (#221): срочные — сразу, вперёд очереди. Новое в журнале — пером (#581).


func test_urgent_goes_first_and_interrupted_line_waits() -> void:
	var m: MessageLine = autofree(MessageLine.new())
	m.push("Сделано: вода")
	m.push("Второе")
	m.push("Попался: Йон", "", Vector2i.ZERO, MessageLine.URGENT)
	assert_eq(m.text, "Попался: Йон", "срочная — сразу на экран")
	assert_eq(m.waiting(), ["Сделано: вода", "Второе"] as Array[String], "прерванная ждёт первой")


func test_feather_counts_and_tells_in_tooltip() -> void:
	var f: JournalFeather = JournalFeather.new()
	add_child_autofree(f)
	assert_false(f.visible)
	f.add("раз")
	assert_true(f.visible)
	assert_false(f._count.visible, "одна запись — без числа")
	for i: int in range(6):
		f.add("запись %d" % i)
	assert_eq(f._count.text, "7")
	assert_true(f._count.visible)
	assert_string_contains(f.tooltip_text, "запись 5")
	assert_false(f.tooltip_text.contains("раз"), "в подсказке — последние")
	f._process(JournalFeather.SECONDS + 1.0)
	assert_false(f.visible, "гаснет само")
	f.add("новая")
	assert_eq(f.tooltip_text, "новая", "прочитанное не копится")
