extends MeshInstance3D
## Один штриховой рисунок на попадание. Узкие перья, занозы и кляксы
## прорисованы треугольниками. Точки полёта в мировых координатах.
static var cfg: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://impact/strokes.json"))
const Mark = preload("res://wash/mark.gd")
const SOIL := .016
const G := 9.8
var age := 0.
var frame_id := -1
var kind: String
var pieces: Array[Dictionary] = []
var sheet := ImmediateMesh.new()
var paint := StandardMaterial3D.new()
var stains := 0
var seed_key: String
var direction: Vector3
var is_dark: bool
var ink_scale: float = 1.0

static func profile(weapon: String) -> String:
	match weapon:
		"heavy_axe","axe": return "chop"
		"sword","falchion": return "cut"
		"bow","shortbow","arrow","spear": return "pierce"
		_: return "thrust"

static func specs(hit: Dictionary, weapon: String, key: String) -> Array[Dictionary]:
	var lines: Array[Dictionary] = []
	var blood: bool = hit.surface == "blood"
	var wood: bool = hit.surface == "wood"
	var style := profile(weapon)
	var row: Array = cfg.blood[style] if blood else cfg[hit.surface]
	var count := int(row[3] if blood else row[0])
	var speed := float(row[4] if blood else row[1])
	var spread := float(row[2])
	var axis: Vector3 = hit.dir
	axis.y = 0.
	axis = axis.normalized() if axis.length_squared() > .001 else Vector3.RIGHT
	var side := Vector3.UP.cross(axis)
	var stroke: Vector3 = hit.stroke
	var phase := float(key.hash() % 101) * .062
	for i: int in count:
		var a := phase + 2.4 * i
		var b := sin(i * 19.34 + phase * 4.2)
		var q := .5 + .5 * cos(i * 4.11 + phase)
		var forward := axis * (-1. if not blood or style in ["pierce","thrust"] or i % 4 == 0 else 1.)
		var cone := forward * (.59 + .23 * b) + side * (spread * sin(a))
		if blood and style in ["cut","chop"]: cone += stroke * .43
		cone.y = .07 + .48 * cos(a) + .27 * q
		if not blood: cone.y += .14
		var velocity := cone.normalized() * speed * (.55 + .60 * q)
		var delay := .006 * (i % 4)
		if blood and style == "thrust" and i >= count - 2:
			delay += .115
			velocity = -axis * (.65 + q) + Vector3.UP * .30 + side * b * .33
		var radius := (.008 + .013 * q) if blood else ((.006 + .011 * q) if wood else (.004 + .008 * q))
		lines.append({"v":velocity, "r":radius,"spin":b * 17., "a":a, "delay":delay, "landed":false})
	return lines

static func cooling(t: float, phase: float) -> float:
	return 1.-smoothstep(.04,.28+.11*sin(phase),t)


static func flight(start: Vector3, v: Vector3, t: float) -> Vector3:
	return start + v*t - Vector3.UP*(.5*G*t*t)

static func touchdown(y: float, vy: float) -> float:
	return (vy + sqrt(vy*vy + 2.*G*maxf(0., y-SOIL))) / G

func launch(parent: Node3D, hit: Dictionary, weapon: String, key: String, dark: bool) -> void:
	var live := parent.get_tree().get_nodes_in_group(&"ink_flights")
	if live.size() >= int(cfg.max_bursts):
		live[0].remove_from_group(&"ink_flights")
		live[0].queue_free()
	parent.add_child(self)
	add_to_group(&"ink_flights")
	global_position = hit.point
	is_dark = dark
	kind = hit.surface
	ink_scale = float(cfg.impact_scale[kind])
	if kind != "wood":
		ink_scale *= 1. - .20 * float(hit.get("crowd", 0.))
	seed_key = key
	direction = hit.dir
	pieces = specs(hit,weapon,key)
	paint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	paint.vertex_color_use_as_albedo = true
	paint.vertex_color_is_srgb = true
	paint.cull_mode = BaseMaterial3D.CULL_DISABLED
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mesh = sheet
	_draw_frame()

func _process(delta: float) -> void:
	age += delta
	if age >= 1.15:
		queue_free()
		return
	if floori(age*40.) != frame_id: _draw_frame()

func _drop(at: Vector3, size: float) -> void:
	if stains >= 3 or size < .014: return
	var old := get_tree().get_nodes_in_group(&"ink_flecks")
	if old.size() >= int(cfg.stain_limit):
		old[0].remove_from_group(&"ink_flecks")
		old[0].queue_free()
	var mark := Mark.new()
	var stage:=get_parent()
	stage.add_child(mark)
	mark.add_to_group(&"ink_flecks")
	var spot := global_position + at
	spot.y = 0.
	var wash:Variant=stage.get("wash")
	var water:float=wash.landing(spot) if wash!=null and wash.has_method("landing") else 0.
	# В мелкой воде капля растекается и расплывается за секунду.
	var pigment:=Color("631111ef")
	pigment.a*=1.-.51*water
	mark.draw("blood_drip",spot,seed_key+str(stains),pigment,size*lerpf(16.,21.,water),.48,
			stage.has_meta(&"painted_soil"),-1,lerpf(float(cfg.stain_seconds),.86,water))
	mark.rotation.y = float(stains)*2.1
	stains += 1

func _tri(a: Vector3, b: Vector3, c: Vector3, color: Color) -> void:
	sheet.surface_set_color(color)
	sheet.surface_add_vertex(a)
	sheet.surface_add_vertex(b)
	sheet.surface_add_vertex(c)

func _nib(p: Vector3, x: Vector3, y: Vector3, shade: Color, light: Color) -> void:
	_tri(p-x,p+y,p+x*.31,shade)
	_tri(p-x,p-y*.62,p+x*.31,light)
	_tri(p+y,p+x*.48,p-y*.62,light)

# Перо укорачивается при движении вдоль взгляда. Сама капля остаётся объёмной.
static func brush_length(velocity: Vector3, eye: Vector3) -> float:
	var projected := velocity.normalized().slide(eye)
	return sqrt(clampf(projected.length_squared(), 0., 1.))


func _draw_frame() -> void:
	var cam := get_viewport().get_camera_3d()
	if cam == null: return
	frame_id = floori(age*40.)
	var eye := cam.global_basis.z
	var right := cam.global_basis.x
	var up := cam.global_basis.y
	var blood := kind == "blood"
	var wood := kind == "wood"
	var steel := not (wood or blood)
	var light := (.87 if wood else .79) if is_dark and not steel else 1.
	sheet.clear_surfaces()
	sheet.surface_begin(Mesh.PRIMITIVE_TRIANGLES,paint)
	var any := false
	if age < .056:
		var ratio := 1. - age / .056
		var point := eye * (.29 if blood else .31)
		var axis := direction.slide(eye).normalized()
		if axis.length_squared() < .001: axis = right
		var side := eye.cross(axis)
		var core := Color("bd3d24") if blood else (Color("ffc175") if wood else Color("fff3bc"))
		var radius := (.078 if blood else (.081 if wood else .123)) * ratio * ink_scale
		_nib(point,(axis-side*.31)*radius,side*radius*.16,core.darkened(.24),core)
		_nib(point,(-axis+side*.52)*radius*.87,side*radius*.10,core,core.lightened(.23))
		any = true
	for item: Dictionary in pieces:
		var t := age - float(item.delay)
		if t < 0.: continue
		var v: Vector3 = item.v
		var r: float = item.r
		if t < .008: continue
		var floor_t := touchdown(global_position.y,v.y)
		var pos := flight(Vector3.ZERO,v,t)
		var travel := v - Vector3.UP*G*t
		if t >= floor_t:
			var land := flight(Vector3.ZERO,v,floor_t)
			if blood:
				if not item.landed:
					item.landed = true
					_drop(land,r)
				continue
			var bounce := t-floor_t
			var kick := Vector3(v.x*.27,(G*floor_t-v.y)*(.24 if wood else .15),v.z*.27)
			if bounce >= 2.*kick.y/G: continue
			pos = flight(land,kick,bounce)
			travel = kick - Vector3.UP*G*bounce
			r *= 1.-smoothstep(.0,2.*kick.y/G,bounce)
		# Масштабируем только видимый штрих. Полёт и пятна на земле остаются прежними.
		r *= ink_scale
		var reach := brush_length(travel, eye)
		var forward := travel.slide(eye).normalized()
		if forward.length_squared() < .001: forward = up
		var across := eye.cross(forward)
		var p := pos+eye*(.17*(1.-smoothstep(.01,.14,t)))
		if blood:
			var a := Color("410c10").darkened(1.-light)
			var b := Color("9b1219").lerp(Color("631015"),smoothstep(.07,.39,t)).darkened(1.-light)
			_nib(p,forward*r*(1.34+2.7*reach*(1.-smoothstep(.02,.23,t))),across*r,a,b)
			_tri(p+forward*r*.48,p+across*r*.75,p+forward*r*.9,b)
		elif wood:
			var angle := float(item.a)+t*float(item.spin)
			# Вращение щепки при падении поочерёдно открывает срез и кору.
			var tilt := absf(cos(angle*.73 + float(item.a)))
			var x := (right*cos(angle)+up*sin(angle))*r*(2.45+1.33*tilt)
			var y := eye.cross(x)*(.09+.19*tilt)
			_nib(p,x,y,Color("55270e").darkened(1.-light),Color("e29449").darkened(1.-light))
			_tri(p-x*.72,p+y*.69,p+x*.13,Color("ffcf83").darkened(1.-light))
		else:
			var hot:=cooling(t,float(item.a))
			r*=1.-smoothstep(.25,.52,t)
			if r<.0001: continue
			var color := Color("ab3912").lerp(Color("ffcd65"),hot)
			var len_m := r*(1.7+hot*8.7*reach)*smoothstep(.0,.038,t)
			_nib(p,forward*len_m,across*r,color.darkened(.24),color)
			if hot>.34:
				var old_v:=travel+Vector3.UP*minf(t,.038)*G
				var prior:=old_v.slide(eye).normalized()
				_tri(p-forward*len_m*.39-across*r*.57,p-forward*len_m*.36+across*r*.57,p-prior*len_m*1.55,color.darkened(.28))
			if hot > .2: _nib(p+forward*len_m*.24,forward*len_m*.53,across*r*.53,color,Color("ffedac"))
		any = true
	if not any: _tri(Vector3.ZERO,Vector3.ZERO,Vector3.ZERO,Color.BLACK)
	sheet.surface_end()
	if not any: queue_free()
