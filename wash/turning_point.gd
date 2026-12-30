extends Node2D
## Работает только с тем, что сейчас видно в бою. Срок жизни равен сроку жизни вида.
const Paint := preload("res://wash/spot.gdshader")
const Motion := preload("res://scenes/combat_motion.gd")
enum Cue { NONE, MEET, DANGER, FREED, WIN, ESCAPE }
const HUES := ["ffffff","ecc782","f08b49","92d9bd","f4dca0","bccbd3"]
var field: ColorRect
var ink: ShaderMaterial
var key_light: OmniLight3D
var mode := Cue.NONE
var seen: Dictionary = {}
var appeared := false
var danger := false
var linked := false
var was_bound := false
var battle: Dictionary = {}
var ended := Cue.NONE
var subject := ""
var age := 0.
var power := 0.
var centre := Vector2.ZERO
var scan := 0.
var crest := Vector2.ZERO
var pixels := 1.
var badge_radius := 0.


static func entrance(first: bool, marked: bool, special: bool) -> Cue:
	if special and not marked: return Cue.DANGER
	return Cue.NONE if first else Cue.MEET


static func freed(tied: bool, visible_body: bool, goal: String) -> bool:
	return tied and visible_body and goal == "done"


func finish(outcome: String) -> void:
	if battle.is_empty() or not appeared: return
	if outcome=="win": ended=Cue.WIN
	if outcome=="flee": ended=Cue.ESCAPE
	battle={}
	linked=false
	stop()


func stop() -> void:
	subject = ""
	mode = Cue.NONE
	if field != null: field.hide()
	if key_light!=null:key_light.hide()
	hide()


func reset() -> void:
	stop()
	battle={}
	ended=Cue.NONE
	seen.clear()
	linked=false
	was_bound=false
	danger=false
	appeared=false
	scan=0.


func resume(c: Dictionary) -> void:
	battle=c
	for uid: String in Combat.unit_ids(c):
		if uid==Combat.NOAH or not Combat.active(c,uid) or not Combat.noah_sees(uid):continue
		if Combat.opponents(c,Combat.NOAH,uid) and not Combat.civilian(c,uid):
			seen[uid]=true
			appeared=true
			if not c.units[uid].get("blows",[]).is_empty():danger=true


func _body(view: WorldView, uid: String) -> Node3D:
	var entry := Motion.entry(view,uid)
	var node := entry.get("node") as Node3D
	if not is_instance_valid(node) or not node.is_visible_in_tree() or node.is_queued_for_deletion() or entry.has("sight_fade"):
		return null
	if uid!=Combat.NOAH:
		var c := WorldState.combat
		if c.is_empty() or not c.units.has(uid) or not Combat.active(c,uid) or not Combat.noah_sees(uid) or CombatSmoke.inside(c,uid):
			return null
	var camera := get_viewport().get_camera_3d()
	if camera == null or not camera.is_position_in_frustum(node.global_position+Vector3.UP*.8):
		return null
	return node


func _begin(cue: Cue, uid: String) -> void:
	if field == null:
		field=ColorRect.new()
		field.mouse_filter=Control.MOUSE_FILTER_IGNORE
		field.position=Vector2.ZERO
		ink=ShaderMaterial.new()
		ink.shader=Paint
		field.material=ink
		z_index=1
		field.z_index=-14
		add_child(field)
		key_light=OmniLight3D.new()
		key_light.shadow_enabled=false
		key_light.omni_range=2.46
		key_light.light_specular=.17
		get_parent().add_child(key_light)
	mode=cue
	age=0.
	subject=uid
	ink.set_shader_parameter("color",Color(HUES[cue]))
	ink.set_shader_parameter("urgency",1. if cue==Cue.DANGER else .4)
	show()
	field.show()
	key_light.light_color=Color(HUES[cue]).lerp(Color("ffebc7"),.28)


func _observe(view: WorldView, c: Dictionary, available: bool) -> void:
	var captive := CombatCaptive.who(c)
	if captive!="":
		var visible_body := _body(view,captive)!=null
		var released := linked and freed(was_bound,visible_body,CombatCaptive.goal(c))
		if released and not available:
			# Во время показа хода храним только уже виденный узел. После
			# хода видимость и результат проверяются повторно.
			return
		if released:
			_begin(Cue.FREED,captive)
		was_bound=visible_body and CombatCaptive.bound(c,captive)
		linked=true
	if not available or mode!=Cue.NONE or (appeared and danger):return
	var choice:=Cue.NONE
	var chosen:=""
	var nearest:=INF
	for uid: String in Combat.unit_ids(c):
		if uid==Combat.NOAH or seen.has(uid) or not Combat.opponents(c,Combat.NOAH,uid) or Combat.civilian(c,uid): continue
		var body := _body(view,uid)
		if body==null:continue
		seen[uid]=true
		var cue:=entrance(appeared,danger,not c.units[uid].get("blows",[]).is_empty())
		var d:=body.global_position.distance_squared_to(view.noah.global_position)
		if cue>choice or (cue==choice and d<nearest):
			choice=cue
			chosen=uid
			nearest=d
	if choice!=Cue.NONE:
		appeared=true
		danger=choice==Cue.DANGER
		_begin(choice,chosen)


func advance(view: WorldView,dt: float) -> void:
	var c:=WorldState.combat
	if c.is_empty() and ended==Cue.NONE and mode==Cue.NONE and battle.is_empty():return
	if RunState.building or RunState.simulating or Replay.active or view.history_open or Clock.menu_open or Settings.calm_flashback_on():
		stop()
		ended=Cue.NONE
		return
	if not c.is_empty() and not is_same(c,battle):
		reset()
		battle=c
	if c.is_empty() and not battle.is_empty():
		reset()
		return
	var available:=not view.is_playing() and not CombatDodge.is_asking()
	if not available and mode!=Cue.NONE:stop()
	if available and ended!=Cue.NONE:
		_begin(ended,Combat.NOAH)
		ended=Cue.NONE
	if not c.is_empty() and bool(c.get("noah",false)):
		scan-=dt
		if scan<=0.:
			scan=.071
			_observe(view,c,available)
	if mode==Cue.NONE:return
	var body:=_body(view,subject)
	if body==null:
		stop()
		return
	var camera:=get_viewport().get_camera_3d()
	var duration:=1.42 if mode in [Cue.DANGER,Cue.FREED] else .92
	age+=dt/duration
	if age>=1.:
		stop()
		return
	var size:=get_viewport_rect().size
	field.size=size
	centre=camera.unproject_position(body.global_position+Vector3.UP*.82)
	power=smoothstep(0.,.14,age)*(1.-smoothstep(.51,1.,age))
	pixels=clampf(size.y/900.*sqrt(7./camera.size),.68,1.55)
	crest=camera.unproject_position(body.global_position+Vector3.UP*2.06)-Vector2(0.,41.*pixels)
	if crest.y<36.*pixels:
		crest=centre+Vector2(1. if centre.x<size.x*.5 else -1.,-.5)*(.62*size.y/camera.size+30.*pixels)
	badge_radius=0.
	if mode==Cue.DANGER:
		var intent: Dictionary = Motion.entry(view,subject).get("intent_glyph",{})
		if not intent.is_empty():
			# Маркер намерения уже есть. Обводим именно его после раскладки
			# подписей, в том числе если ряд сдвинулся из-за соседних фигур.
			for row: Dictionary in view.figure_labels()._glyph_rows:
				var length: float = row["size"]
				var idx:=0
				for glyph: Dictionary in row.glyphs:
					if is_same(glyph,intent):
						crest=row.pos+Vector2(idx*(length+6.),0.)+Vector2.ONE*length*.5
						badge_radius=length*.5+2.
						break
					idx+=1
				if badge_radius>0.:break
	queue_redraw()
	ink.set_shader_parameter("pivot",centre/size)
	ink.set_shader_parameter("width_m",camera.size)
	ink.set_shader_parameter("phase",age)
	ink.set_shader_parameter("power",power*(.46 if mode==Cue.DANGER else .29))
	key_light.visible=power>.01
	key_light.global_position=body.global_position+Vector3.UP*1.43+camera.global_basis.z*.89
	key_light.light_energy=power*(1.2 if Clock.is_daylight(WorldState.step) else 1.75)


## Никаких имён поверх боя. Угроза сходится к одному острию,
## при освобождении звенья расходятся в стороны.
func _draw() -> void:
	if mode not in [Cue.DANGER,Cue.FREED]: return
	var fade := smoothstep(0.,.077,age)*(1.-smoothstep(.64,.96,age))
	if fade<.005:return
	var dark := Color(Color("1a100e"),fade)
	var light := Color(Color("ffecb9"),fade)
	var pop := 1.+.18*sin(minf(1.,age*5.)*PI)
	var k := pixels*pop
	if mode==Cue.DANGER:
		var vermilion := Color(Color("d84424"),fade)
		var fall := 1.-smoothstep(0.,.14,age)
		if badge_radius>0.:
			draw_set_transform(crest)
			var rim:=badge_radius+4.+fall*15.
			draw_arc(Vector2.ZERO,rim,0.,TAU,32,dark,6.,true)
			draw_arc(Vector2.ZERO,rim,0.,TAU,32,vermilion,3.6,true)
			for j: int in 9:
				var dir:=Vector2.UP.rotated((j-4.)*.548)
				var a:=dir*(rim+3.)
				var v:=dir.orthogonal()*(2.4+1.5*k)
				var b:=a+dir*k*(10.+7.*(j%2)+fall*14.)
				draw_colored_polygon(PackedVector2Array([a-v*1.35,a+v*1.35,b+dir*3.]),dark)
				draw_colored_polygon(PackedVector2Array([a-v,a+v,b]),vermilion)
				draw_line(a,a.lerp(b,.51),light,1.7*k,true)
			draw_set_transform(Vector2.ZERO)
			return
		draw_set_transform(crest-Vector2(0.,fall*24.*k),-.06,k*Vector2.ONE)
		var plate := PackedVector2Array([Vector2(-17,-11),Vector2(-10,-22),Vector2(12,-24),Vector2(18,-12),Vector2(11,4),Vector2(1,23),Vector2(-12,7)])
		draw_colored_polygon(plate,dark)
		draw_polyline(plate+PackedVector2Array([plate[0]]),vermilion,3.,true)
		draw_colored_polygon(PackedVector2Array([Vector2(-5,-16),Vector2(5,-18),Vector2(2,1),Vector2(-2,1)]),light)
		draw_circle(Vector2(.2,7.),3.4,light,true,-1.,true)
		for side: float in [-1.,1.]:
			for j: int in 3:
				var aim := Vector2(side, -.70+j*.59).normalized()
				var edge := aim*(23.+fall*15.)
				var outer := edge+aim*((20.-j*4.)*(1.-smoothstep(.19,.55,age)))
				if (edge-outer).length()<1.:continue
				draw_line(edge,outer,dark,5.,true)
				draw_line(edge,outer,vermilion,3.,true)
	else:
		var split := smoothstep(.15,.34,age)
		var verdigris := Color(Color("75e6bc"),fade)
		for side: float in [-1.,1.]:
			var centre_link := Vector2(side*(11.+15.*split),.0-8.*sin(split*PI)+8.*smoothstep(.34,.85,age))
			draw_set_transform(crest+centre_link*k,side*(.14+.57*split),k*Vector2.ONE)
			var arc := PackedVector2Array()
			var gap := .86*split
			arc.append(Vector2(-side*(14.-gap*7.),-7.))
			for j: int in 13:
				var a := -PI*.5+PI*j/12.
				arc.append(Vector2(side*(6.+7.*cos(a)),7.*sin(a)))
			arc.append(Vector2(-side*(14.-gap*7.),7.))
			if split<.3:arc.append(arc[0])
			draw_polyline(arc,dark,9.,true)
			draw_polyline(arc,verdigris,5.,true)
			draw_polyline(arc,light,2.,true)
		draw_set_transform(crest,0.,k*Vector2.ONE)
		var flash := smoothstep(.13,.29,age)*(1.-smoothstep(.35,.62,age))
		if flash>.05:
			for j: int in 6:
				var a := Vector2.UP.rotated((j%3-1)*.47+(PI if j>2 else 0.))
				draw_line(a*(8.+8.*split),a*(9.+8.*split+flash*(14.+5.*(j%2))),light,2.4*flash,true)
	draw_set_transform(Vector2.ZERO)
