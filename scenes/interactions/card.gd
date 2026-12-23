extends Label
## Сохраняет обычные системные подсказки. У действий своя строка и пояснение.
const Signs = preload("glyphs.gd")
var content: Dictionary = {}
var rows: Array[Dictionary] = []
var last := ""

func present(fallback: String, data: Dictionary) -> void:
	if last == fallback and data == content: return
	last = fallback
	content = data
	text = fallback if data.is_empty() else ""
	rows.clear()
	custom_minimum_size = Vector2.ZERO
	queue_redraw()
	if data.is_empty(): return
	var font := get_theme_font("font")
	var width := 190.
	var y := 10.
	if data.title != "":
		width = maxf(width, font.get_string_size(data.title,HORIZONTAL_ALIGNMENT_LEFT,-1,15).x+30.)
		y += 28.
	for action: Dictionary in data.rows:
		var note := str(action.detail)
		var heading := str(action.title)
		var row := {"y":y,"icon":Signs.icon(action.role),"title":heading,"ready":action.ready,"notes":[]}
		width = maxf(width, font.get_string_size(heading,HORIZONTAL_ALIGNMENT_LEFT,-1,17).x+62.)
		var limit := minf(350.,get_viewport_rect().size.x*.44)
		for part: String in note.split("\n",false):  # каждая строка подсказки — своей строкой (#581)
			var line := ""
			for word: String in part.split(" ",false):
				var trial := (line + " " + word).strip_edges()
				if line != "" and font.get_string_size(trial,HORIZONTAL_ALIGNMENT_LEFT,-1,14).x>limit:
					row.notes.append(line)
					line = word
				else:
					line = trial
			if line!="": row.notes.append(line)
		for piece: String in row.notes:
			width = maxf(width,font.get_string_size(piece,HORIZONTAL_ALIGNMENT_LEFT,-1,14).x+62.)
		y += 38. + 19.*row.notes.size()
		rows.append(row)
	custom_minimum_size = Vector2(ceilf(width),ceilf(y+4.))

func _draw() -> void:
	if content.is_empty(): return
	var font := get_theme_font("font")
	if content.title != "":
		draw_string(font,Vector2(15,25),content.title,HORIZONTAL_ALIGNMENT_LEFT,-1,15,Color("eed09f"))
	for row: Dictionary in rows:
		var y: float = row.y
		var tint := Color("cbf4e3") if row.ready else Color("c3b9ab")
		if y>11.:draw_line(Vector2(13,y-4.),Vector2(size.x-13,y-4.),Color("a791696e"),1.)
		if row.icon:
			draw_texture_rect(row.icon,Rect2(13,y+1,25,25),false,Color.WHITE if row.ready else Color("d0c8bba6"))
		draw_string(font,Vector2(46,y+20),row.title,HORIZONTAL_ALIGNMENT_LEFT,-1,17,tint)
		for line: String in row.notes:
			y += 19.
			draw_string(font,Vector2(46,y+20),line,HORIZONTAL_ALIGNMENT_LEFT,-1,14,Color("d9cdb8"))
