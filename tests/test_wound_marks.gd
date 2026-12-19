extends GutTest
## Засечки ран (#403): на портретах очереди хода — мельче, чем над фигурками в мире.

const PORTRAITS: GDScript = preload("res://scenes/turn_portraits.gd")


func test_portrait_marks_are_smaller_than_over_figures() -> void:
	var fighter: PanelContainer = PORTRAITS.Fighter.new()
	var marks: Node2D = fighter.get("marks")
	var scale_by: float = float(marks.get("mark_scale"))
	assert_lt(scale_by, 1.0, "на портрете мельче")
	assert_eq(scale_by, PORTRAITS.PORTRAIT_MARKS)
	var over_figure: Node2D = marks.get_script().new()
	assert_eq(float(over_figure.get("mark_scale")), 1.0, "над фигуркой — прежний размер")
	assert_lt(float(marks.call("spacing", false, scale_by)), float(marks.call("spacing", false)))
	over_figure.free()
	fighter.free()
