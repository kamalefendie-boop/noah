extends GutTest
## День словами (#261): после пятого не застревает.


func test_day_words() -> void:
	assert_eq(DayTasks.day_words(1), "первый")
	assert_eq(DayTasks.day_words(5), "пятый")
	assert_eq(DayTasks.day_words(7), "седьмой")
	assert_eq(DayTasks.day_words(10), "десятый")
	assert_eq(DayTasks.day_words(12), "12-й")
	assert_eq(DayTasks.day_words(30), "30-й")
