extends Control
## Знаки на листе. Слова уходят только во внешнюю подсказку игрока.
const Sketch := preload("res://scenes/afterlife/sketch.gdshader")
# На листе углём три ряда. Нижний начинается чуть выше геометрической трети.
const SHEET := "res://scenes/afterlife/recollection.png"
const CELLS := ["loaf","bowl","skull","bed","heart","blade","turned","hearth","shadow"]
const CUTS := [0.,342.,673.,1024.]
const INK := Color("321f16")
const RUST := Color("832e1b")
const PATHS := {
	"fence": ["-19,13 -20,-9 -17,-14 -14,-9 -14,13 -19,13","-8,15 -9,-11 -5,-15 -3,-11 -3,15 -8,15","4,13 4,-9 7,-14 10,-9 10,13 4,13","14,14 15,-12 18,-17 20,-11 20,14 14,14","-22,6 23,3","-22,9 22,7"],
	"wood": ["-22,12 -16,5 -6,10 12,3 21,7 4,17 -14,15 -22,12","-16,4 -19,-4 -12,-7 -3,-3 -3,5 -10,9 -16,4","-12,-7 6,-15 14,-12 19,-8 18,5","-3,-3 14,-12","-3,5 17,-4","-13,-1 -8,0 -11,4 -13,-1","-4,12 7,8"],
	"bowl": ["-22,1 -15,-3 2,-4 17,-2 22,1 18,10 9,17 -7,17 -17,12 -22,1","-22,1 -12,5 5,6 17,4 22,1","-16,3 -6,1 9,1 17,3","3,3 18,-16 22,-17 21,-13 7,4","-15,8 -12,12","-10,8 -6,14","-4,9 0,15","-13,-6 -10,-11 -14,-16 -10,-21","-3,-8 0,-12 -3,-16"],
	"blade": ["-21,14 -15,8 -9,6 -6,2 -2,1 2,7 -7,10 -14,17 -19,18","-7,-3 5,10 7,8 -5,-5 -7,-3","-2,-2 9,-12 22,-18 17,-7 4,4","1,1 18,-14","-15,10 -12,14","-10,7 -7,10","9,2 8,11 11,14 13,11 9,2","14,-2 16,4","-19,20 -7,16"],
	"turned": ["-23,15 -20,5 -13,0 -17,-5 -16,-13 -11,-16 -6,-14 -4,-7 -7,-2 -2,2 0,15","1,16 4,1 10,-3 6,-10 9,-18 15,-18 19,-12 16,-4 22,3 24,15","-15,2 -11,10 -9,16","-7,2 -4,12","7,4 10,14","12,1 16,16","-17,-10 -12,-9","14,-12 19,-11","-14,12 -2,6 5,8 -3,11 -14,12"],
	"hearth": ["-21,12 -15,5 -9,8 -3,18 3,18 10,9 17,6 22,12","-17,5 -19,-7 -15,-10 -11,2 -7,3","17,6 20,-7 16,-9 12,1 7,5","-4,7 -9,0 -7,-8 -4,-4 1,-20 2,-13 8,-6 8,0 4,6 -4,7","0,5 -3,0 0,-6 3,2 0,5","-12,11 -5,18","10,11 4,20"],
	"shadow": ["-21,18 -18,6 -11,1 -13,-7 -9,-18 -2,-21 5,-19 12,-10 12,0 18,6 22,19","-12,-5 -5,-13 1,-14 11,-7","-11,-4 -6,3 1,7 7,2 11,-5","-9,-5 -1,-3 -3,-1 -9,-5","2,-3 9,-5 4,-1 2,-3","-14,6 -9,15","-10,3 -3,17","-4,7 1,17","1,9 6,18","5,7 12,17","8,4 17,15","10,1 19,9"],
	"loaf": ["-22,5 -20,-3 -12,-10 -4,-12 9,-10 18,-6 22,4 16,10 1,13 -15,10 -22,5","-19,4 -9,7 8,8 20,3","-11,-10 -6,-6 -4,1","-2,-12 3,-6 4,0","7,-10 12,-7 14,-1","-11,8 -7,11","-1,9 3,12"],
	"bed": ["-21,9 -11,-10 18,-5 9,16 -21,9","-20,9 -21,15","9,15 9,20","18,-13 18,5","-10,-16 -11,-4","-9,-8 13,-4 10,1 -11,-2 -9,-8","-6,0 -1,8","0,2 8,12","8,3 10,6"],
	"hand": ["-21,14 -12,4 -16,-9 -13,-11 -7,-5 -4,-19 -1,-20 -1,-6 5,-22 8,-20 5,-4 12,-17 15,-15 10,0 18,-10 21,-8 14,5 7,11 -1,13 -6,20","-9,0 -3,1 0,7","0,0 9,1","-11,8 -5,12","-14,12 -9,15"],
	"oak": ["-7,20 -2,11 -2,-2 -12,-5 -21,-4 -18,-12 -8,-14 -4,-21 5,-17 8,-12 18,-12 22,-4 8,-3 3,0 3,12 8,19 -1,17 -7,20","-17,-8 -9,-9 0,-4 6,-9 15,-7","-2,-12 1,9","13,-4 13,3","12,3 10,6 13,8 15,6 12,3","12,8 9,13 14,14 13,8","10,14 11,20","14,14 15,19"],
	"tent": ["-23,13 -9,-13 3,-16 22,9 10,14 -23,13 -7,10 -9,-13 8,14", "-16,11 -9,-4 -4,11", "-11,-18 -6,-10","3,-12 17,9","6,-2 14,11","-23,16 13,17"],
	"mill": ["-11,16 -9,-4 -2,-13 11,-4 14,16 -13,16","-6,16 -5,6 1,5 1,16","-22,-17 17,11 12,13 -18,-9 -22,-17","12,-22 -15,14 -18,9 5,-20 12,-22","7,3 8,15","10,7 11,14"],
	"trees": ["-22,10 -15,0 -19,1 -9,-15 -6,-6","-9,13 -1,1 -7,4 0,-7 -4,-5 4,-21 11,-5 7,-6 16,5 10,3 20,12 -10,13","3,16 4,-14","-13,8 -15,16","8,8 13,10","-10,18 12,16"],
	"river": ["-22,-9 -15,-12 -7,-5 1,-9 9,-5 20,-9","-21,0 -14,-4 -6,3 1,-1 10,4 22,0","-19,11 -12,8 -6,12 2,9 8,13 19,9","-9,-18 -7,-12 -1,-12 -1,-18","13,10 16,15 12,20"],
	"fire": ["-18,16 19,8","-15,8 17,17","-12,6 -16,-6 -7,-2 -8,-14 -3,-23 3,-9 8,-14 8,-2 15,-6 11,5 2,9 -12,6","-6,5 -7,0 -3,0 -1,-8 5,4 2,7","-13,-12 -15,-16","13,-13 16,-19"],
	"wagon": ["-21,-13 -15,4 13,5 20,-11 -19,-12","-16,-6 16,-5","-10,17 -17,14 -17,7 -13,3 -6,5 -4,12 -10,17 -14,13","7,16 4,8 9,3 15,5 17,12 12,17 7,16","-14,6 -7,15","6,12 15,8"],
	"house": ["-21,-1 -4,-17 21,-2 12,-4 12,14 -16,15 -15,-5","-9,15 -9,1 0,1 0,14","-7,3 -6,13","6,5 9,4","-13,-7 10,-7","-18,19 19,16"],
	"knife": ["-16,17 -6,-1 19,-19 12,-3 -4,6 -16,17","-11,-5 1,10","-4,1 16,-16","-11,9 -7,12","-8,5 -4,9"],
	"shield": ["-17,-13 0,-18 16,-12 11,6 0,20 -12,9 -17,-13","-13,-10 0,-13 11,-10 7,6 0,14 -9,6 -13,-10","0,-12 -1,13","4,-10 2,10","7,-10 5,6"],
	"eye": ["-22,0 -13,-7 -3,-11 9,-8 22,1 8,8 -3,9 -13,6 -22,0","-5,-8 -9,-2 -6,6 1,9 7,5 8,-4 2,-9","-2,-5 -4,1 0,5 3,1 1,-6 -1,4","-12,-12 -15,-17","0,-14 -1,-20","12,-11 15,-17"],
	"heart": ["-1,17 -17,0 -18,-10 -13,-15 -5,-14 0,-6 5,-13 14,-15 17,-10 15,-3 -1,17","-13,-5 -3,9","-12,1 -5,10","-9,-8 -2,1"],
	"cup": ["-15,-13 -12,13 7,15 11,-13 -15,-13","10,-8 18,-6 17,3 9,7","-13,-7 10,-7","-9,-6 -7,11","-6,-6 -3,11","-14,10 8,11"],
	"moon": ["8,-18 -4,-17 -13,-11 -17,-1 -14,10 -4,16 8,17 17,9 7,10 -2,6 -5,-3 -2,-11 8,-18","-11,-9 -14,1 -9,11","-8,-10 -10,3 -4,12","9,-5 17,-8","12,-11 14,-2"],
	"sun": ["-10,-4 -4,-10 4,-9 10,-3 9,5 2,10 -5,8 -11,2 -10,-4","-4,-6 -7,2","0,-7 -5,5","3,-7 -1,6","6,-4 3,6"],
	"skull": ["-9,6 -16,2 -17,-9 -10,-17 1,-20 12,-16 16,-8 14,3 8,6 6,16 -8,16 -9,6","-12,-6 -10,0 -5,1 -3,-5 -11,-7 -8,-1 -6,-5","4,-6 11,-8 10,-1 5,0 5,-5 9,-6","-2,7 0,2 2,6","-6,11 6,10","-4,10 -4,15","0,11 0,16","4,10 4,16"],
	"person": ["-21,16 -17,6 -6,2 -8,-9 -5,-17 4,-18 10,-10 9,-5 6,1 17,7 20,16","-15,8 -5,4 2,12 9,5 17,12","-6,-11 4,-14 10,-9","-3,-5 1,-6"],
	"ear": ["-15,-5 -13,-14 -5,-19 6,-19 13,-12 14,-4 8,3 3,7 -1,16 -8,18 -14,13","-9,-7 -6,-12 3,-14 8,-8 6,-2 0,0 -3,7 -8,9","-9,-6 -4,-3 -7,3"],
	"fork": ["-21,-2 -6,1 3,-9 18,-14","-8,1 0,11 18,14","10,-18 19,-14 14,-6","11,7 19,14 10,18"],
	"cross": ["-13,15 15,-16","-17,-12 12,15","-6,7 13,-16"],
}
var vignette := false
var kind: String
var thought: String
var count := 0
var crossed := false
var tint := INK
var active := false
var circled := false
var strain := clampf(float(Head.stress)/maxi(1,Growth.limit),0.,1.)
var practice := clampf(float(Head.life-1)/float(InkRecord.cfg.sketch.steady_after),0.,1.)
var erased := not Head.deaths.is_empty() and Head.is_breakdown(Head.deaths.back())


func _init(symbol: String, words: String, extent: Vector2 = Vector2(55,55)) -> void:
	kind = symbol
	thought = words
	custom_minimum_size = extent
	focus_mode = Control.FOCUS_ALL
	mouse_filter = Control.MOUSE_FILTER_PASS
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	focus_entered.connect(queue_redraw)
	focus_exited.connect(queue_redraw)
	mouse_entered.connect(_hover.bind(true))
	mouse_exited.connect(_hover.bind(false))


func _hover(over: bool) -> void:
	active = over
	queue_redraw()


# Событие окрашивает только свой портрет. На общем листе остаются оба впечатления.
static func feeling(who: String, episode: String = "") -> Dictionary:
	var page := InkRecord.sketches()
	var memories: Dictionary = page.get("people",{}).get(who,{})
	var danger := 0
	var lives: Dictionary = page.get("lives",{}).get(who,{})
	for events: Array in lives.values():
		if "killer" in events:
			danger += 1
	var dark := minf(1.,danger*.36)
	if memories.has("killer"):
		dark = maxf(dark,.36)
	if episode!="":
		return {"warm":episode=="hearth","threat":1. if episode=="shadow" else 0.}
	return {"warm":memories.has("warm"),"threat":dark}


static func origin(key: String, life: int) -> String:
	if life<=0:
		return "Не помню, в какой жизни."
	var seen: Dictionary = InkRecord.sketches().get("sources",{}).get(key,{}).get(str(life),{})
	return when_seen(life,int(seen.get("step",-1)),str(seen.get("at","")))


static func when_seen(life: int, step: int, at: String) -> String:
	var hint := "Жизнь %d" % life if life>0 else "Жизнь не помню"
	if step>=0:
		var parts := {"morning":"утро","noon":"день","evening":"вечер","night":"ночь","deep_night":"глубокая ночь"}
		hint += " · день %d, %s" % [int(Clock.step_to_time(step).day),parts[Clock.day_part(step)]]
	if at!="" and InkRecord.known_site(at):
		var pos := InkRecord.cell(at)
		var place := LifeWords.place_of(pos.x,pos.y)
		if place!="":
			hint += " · "+place
	return hint+"."


# Возвращение к старому рисунку не превращает его в позднюю работу.
func drawn_in(life: int) -> void:
	if life>0:
		practice = clampf(float(life-1)/maxf(1.,float(InkRecord.cfg.sketch.steady_after)),0.,1.)


func scene() -> void:
	var i := CELLS.find(kind)
	if i<0:
		return
	var sheet: Texture2D = load(SHEET)
	if sheet==null:
		return
	vignette = true
	var row := floori(i/3.)
	var bounds := Vector4((i%3)/3.,CUTS[row]/1024.,1./3.,(CUTS[row+1]-CUTS[row])/1024.)
	var drawing := TextureRect.new()
	drawing.texture = sheet
	drawing.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	drawing.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	drawing.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	drawing.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	drawing.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var mat := ShaderMaterial.new()
	mat.shader = Sketch
	mat.set_shader_parameter("cell",bounds)
	mat.set_shader_parameter("strain",strain)
	mat.set_shader_parameter("practice",practice)
	mat.set_shader_parameter("warm",kind=="hearth")
	drawing.material = mat
	add_child(drawing)


func face(who: String, detail: float, episode: String = "") -> void:
	var texture := Portraits.texture(who, "normal" if who == "noah" else "calm")
	if texture == null:
		kind = "person"
		return
	var portrait := TextureRect.new()
	portrait.texture = texture
	portrait.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	portrait.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	portrait.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var mat := ShaderMaterial.new()
	mat.shader = Sketch
	mat.set_shader_parameter("detail", clampf(detail,0.,1.))
	var mood := feeling(who,episode)
	mat.set_shader_parameter("threat",mood.threat)
	mat.set_shader_parameter("warm",mood.warm)
	mat.set_shader_parameter("strain",strain)
	mat.set_shader_parameter("practice",practice)
	mat.set_shader_parameter("erased",erased)
	mat.set_shader_parameter("smear_seed",float(who.hash()%983)/983.)
	portrait.material = mat
	add_child(portrait)


func _stroke(points: PackedVector2Array, ink: Color, width: float = 1.65) -> void:
	var shake := 1.26 - .7*practice + strain*1.27
	var marks := PackedVector2Array()
	for i: int in range(1,points.size()):
		var a := points[i-1]
		var b := points[i]
		var n := maxi(1,ceili(a.distance_to(b)/5.))
		for j: int in n:
			var pt := a.lerp(b,float(j)/n)
			var tremor := Vector2(sin(pt.y*1.37+pt.x),cos(pt.x*1.62+pt.y))
			marks.append(pt+tremor*shake*.49)
	marks.append(points[-1])
	draw_polyline(marks,Color(ink,ink.a*(.84+.16*strain)), width*(.87+.38*strain), true)
	for i: int in marks.size():
		marks[i] += Vector2(sin(i*5.9+marks[i].y),cos(i*2.6+marks[i].x))*shake
	draw_polyline(marks,Color(ink,ink.a*.48),.82,true)


func _draw() -> void:
	var center := size*.5
	if circled:
		for j: int in 2:
			var ring := PackedVector2Array()
			for i: int in 37:
				var a := TAU*i/34.+j
				ring.append(center+Vector2(cos(a),sin(a))*(size*.46+Vector2.ONE*(j+sin(a*5)*1.6)))
			draw_polyline(ring,Color(RUST,.78),1.6,true)
	if vignette:
		if active or has_focus():
			_stroke(PackedVector2Array([Vector2(size.x*.14,size.y-3),Vector2(size.x*.68,size.y-5),Vector2(size.x*.92,size.y-4)]),RUST,1.7)
		return
	if active or has_focus():
		draw_arc(center, minf(size.x,size.y)*.47, .1, TAU-.23, 36, Color(RUST,.59), 1.25, true)
	if kind == "tally":
		_notches()
		return
	var scale_by := minf(size.x,size.y)/50.
	draw_set_transform(center,-.048,Vector2.ONE*scale_by)
	for path: String in PATHS.get(kind, []):
		var pts := PackedVector2Array()
		for pair: String in path.split(" "):
			pts.append(Vector2(float(pair.get_slice(",",0)),float(pair.get_slice(",",1))))
		_stroke(pts,tint)
	if kind == "sun":
		for i: int in 13:
			var ray := Vector2.UP.rotated(TAU*i/13.)
			draw_line(ray*13,ray*(18+3*sin(4*i)),tint,1.4,true)
	if kind == "clock":
		var phase := fposmod(count - 6.,24.) / 12.
		var night := phase >= 1.
		var angle := fposmod(phase,1.) * PI
		var p := Vector2(-cos(angle)*16,7-sin(angle)*20)
		_stroke(PackedVector2Array([Vector2(-23,9),Vector2(-7,8),Vector2(7,10),Vector2(22,8)]),tint)
		draw_arc(Vector2(0,7),17,PI,TAU,19,Color(tint,.42),.85,true)
		draw_arc(p,4.5,.48 if night else 0.,5.1 if night else TAU,16,tint,1.7,true)
		if night:
			draw_arc(p+Vector2(2,-2),4,1.6,3.9,10,tint,1.3,true)
		else:
			for i: int in 9:
				var ray := Vector2.UP.rotated(TAU*i/9.)
				draw_line(p+ray*6,p+ray*8,tint,1,true)
	if crossed:
		_stroke(PackedVector2Array([Vector2(-21,15),Vector2(-8,7),Vector2(22,-16)]),RUST,3.)
		_stroke(PackedVector2Array([Vector2(-21,-16),Vector2(15,15),Vector2(22,17)]),RUST,2.4)


func _notches() -> void:
	if count == 0:
		draw_arc(size*.5,3.5,.2,TAU,12,Color(tint,.65),1.2,true)
		return
	var shown := mini(count,25)
	var stride := minf(7.,(size.x-6.)/(shown+floorf(shown/5.)))
	for i: int in shown:
		var x := size.x*.5+stride*(i+floorf(i/5.)-(shown+floorf(shown/5.)-1)*.5)
		var h := minf(11.,size.y*.36)
		var a := Vector2(x+1.5,size.y*.5-h+sin(i)*2)
		var b := Vector2(x-2,size.y*.5+h+cos(i*3.))
		if i%5 == 4:
			a.x -= 4.6*stride
			b.x -= .5*stride
		_stroke(PackedVector2Array([a,b]),tint,1.9)
	if count > shown:
		for i: int in 3:
			draw_circle(Vector2(size.x-11+i*4,size.y-2),1.1,tint)
