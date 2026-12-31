extends "res://scenes/levels/mill/building_cutaway.gd"
## Предметы художественной пробы. Все размеры в метрах в системе записи раскладки.
const Kit = preload("res://scenes/levels/mill/kit.gd")
const CABIN: int = 1 << 17
const UP: Vector3 = Vector3.UP
const X: Vector3 = Vector3.RIGHT
const Z: Vector3 = Vector3.BACK
# Обе части помещаются внутри непроходимых клеток даже с рукоятью справа.
# Границы ткани вместе с бахромой. За дальним краем стоят стойки занавеси.
const TABLE_RUG := Rect2(-1.84, .74, 2.28, 1.23)
const TABLE := Vector3(-.81,0,1.46)
const WICK := TABLE + Vector3(.73,1.16,-.2)
const BARRIER_HALF := .94
const LOG_OFFSET := Vector3(-.24, 0, -.24)
const CHOPPING_BLOCK := Vector3(.17, 0, .60)
var k: Kit
var lamp: OmniLight3D
var clothes: Array[MeshInstance3D] = []
var cargo: String
var cabin: bool
var cart: bool
var front_axis := Vector2.DOWN
var _cargo_bounds: Array[AABB] = []
var _to_bed := Transform3D.IDENTITY


func build(row: Dictionary, fire: Vector3, view: Vector3) -> void:
	configure(row)
	k = Kit.new(self)
	var id: String = row.id
	cabin = id=="captain_pavilion"
	cart = id.begins_with("cart_")
	if cart:
		_wagon(int(id.get_slice("_",1)))
	elif cabin:
		_pavilion(to_local(fire).normalized(),view)
	else:
		match id:
			"big_fire": _hearth(1.1,true)
			"small_fire": _hearth(.65,false)
			"weapon_rack": _rack()
			"woodpile": _wood()
			"palisade": _fence()
			"latrine": _ditch()
			"hitching_rail": _rail()
			"laundry": _line()
			"log_pile": _logs()
			"clearing_stumps": _stumps()
			"cheval_1","cheval_2","trail_chevals": _spikes(id=="trail_chevals")
	k.flush()
	k = null


func contains(point: Vector3) -> bool:
	var p: Vector3 = to_local(point)
	return p.x*p.x+p.z*p.z <= 3.5*3.5 if cabin else super(point)


func track(point: Vector3, view: Vector3, delta: float) -> void:
	if cabin:
		follow(point,view,delta,contains(point))
	elif cart:
		# Верхние углы общего габарита пусты. Смотрим на борт и груз
		# отдельно, иначе телега исчезает даже при проходе мимо оглобель.
		var p := _to_bed * (to_local(point) + UP * .54)
		var end := p + _to_bed.basis * (global_basis.inverse() * view) * 3.
		var hit := false
		if absf(p.x) < 5. and absf(p.z) < 4.:
			for box: AABB in _cargo_bounds:
				if box.intersects_segment(p, end) != null:
					hit = true
					break
		follow(point,view if hit else UP,delta,false)


func sway(angle: float) -> void:
	for i: int in clothes.size():
		clothes[i].rotation.x = .095*sin(18.*angle+i*1.7)


func _print(cell: int, p: Vector3, w: float, h: float, flat: bool=true, yaw: float=0., shade: float=1.) -> MeshInstance3D:
	var mesh: QuadMesh = QuadMesh.new()
	mesh.size = Vector2(w,h)
	var paint: ShaderMaterial = ShaderMaterial.new()
	paint.shader = preload("res://scenes/levels/camp/print.gdshader")
	paint.set_shader_parameter("sheet",preload("res://assets/camp/items.png"))
	paint.set_shader_parameter("cell",Vector2(cell%4,floori(cell/4.)))
	paint.set_shader_parameter("shade",shade*(.34 if cell in [9,10,11,14] else 1.))
	var obj: MeshInstance3D = MeshInstance3D.new()
	obj.mesh = mesh
	obj.layers = k.layer
	obj.material_override = paint
	obj.position = p
	obj.rotation = Vector3(-PI*.5 if flat else 0.,yaw,0.)
	if flat:
		obj.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	else:
		mesh.center_offset = UP*(-.5*h)
		obj.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_DOUBLE_SIDED
	add_child(obj)
	return obj


func _rad(a: float) -> Vector3:
	return Vector3(cos(a),0,sin(a))


func _pavilion(door: Vector3, view: Vector3) -> void:
	extent = Vector2.ONE*3.5
	var start: float = atan2(door.z,door.x)
	var step: float = TAU/48.
	# Сначала дальний полукруг, затем весь убираемый верх.
	for front: bool in [false,true]:
		k.near = front
		for i: int in 48:
			var a: Vector3 = _rad(start+i*step)
			var b: Vector3 = _rad(start+(i+1)*step)
			var e: Vector3 = a*3.53+UP*2.35
			var f: Vector3 = b*3.53+UP*2.35
			if ((a+b).dot(view)>0.)==front and i>=2 and i<46:
				var hem: Vector3 = UP*(.03 if i%2 else .015)
				k.panel(e,f,b*3.47+hem,a*3.47+hem,"madder",.91+.08*cos(i*PI),Vector2(i*.29,0))
				k.panel(a*3.5+UP*.21,b*3.5+UP*.21,b*3.5+UP*.15,a*3.5+UP*.15,"flax",.73)
				if i%4==2 or i==45:
					var post: Vector3 = (b if i==45 else a)*3.39
					k.round_bar(post,post+UP*2.38,.062)
			if not front:
				continue
			var tip: Vector3 = UP*4.42
			k.panel(e,f,tip+b*.08,tip+a*.08,"madder",.95+.08*sin(i*2.),Vector2(i*.29,0))
			if i%2==0:
				k.round_bar(e,tip+a*.08,.018,"flax",.59)
			for j: int in 5:
				var t: float = j*.2
				var u: Vector3 = e.lerp(f,t)*Vector3(1.035,1,1.035)
				var v: Vector3 = e.lerp(f,t+.2)*Vector3(1.035,1,1.035)
				var l: Vector3 = u-UP*(.13+.105*sin(t*PI))
				var r: Vector3 = v-UP*(.13+.105*sin((t+.2)*PI))
				k.panel(u,v,r,l,"madder")
				k.panel(u,v,e.lerp(f,t+.2),e.lerp(f,t),"madder")
				k.panel(l,r,r-UP*.04,l-UP*.04,"flax")
				k.panel(l+UP*.038,r+UP*.038,r+UP*.022,l+UP*.022,"flax",.84)
			if i%6==3:
				k.round_bar(e,a*4.18+UP*.14,.018,"flax",.6)
				k.round_bar(a*4.18,a*4.18+UP*.3,.04)
		k.flush()
	k.round_bar(Vector3.ZERO,UP*4.53,.105,"oak",1.,.065)
	k.round_bar(UP*4.4,UP*4.58,.14,"pine",1.,.018)
	k.flush()
	k.near = false
	k.layer = 1|CABIN
	lamp = OmniLight3D.new()
	lamp.position = WICK + UP*.13
	lamp.light_color = Color("ffe4c1")
	lamp.light_energy = .52
	lamp.light_cull_mask = CABIN
	lamp.omni_range = 2.15
	add_child(lamp)
	var center := TABLE_RUG.get_center()
	# Белые поля у рисунка предмета — за пределами видимой ткани.
	var rug_size := TABLE_RUG.size / Vector2(.94,.82)
	_print(4,Vector3(center.x,.04,center.y),rug_size.x,rug_size.y,true,0.,.75).name = "TableRug"
	var bed: Vector3 = Vector3(-2.,0,-.84)
	k.box(bed+UP*.42,Vector3(1.18,.18,2.03))
	for x: float in [-.54,.54]:
		for z: float in [-.96,.96]:
			var foot: Vector3 = bed+X*x+Z*z
			k.round_bar(foot,foot+UP*(.85 if z<0 else .59),.06)
	_print(6,bed+UP*.53,1.61,2.17)
	var table: Vector3 = TABLE
	k.box(table+UP*.8,Vector3(1.8,.12,.93),"boards")
	for x: float in [-.71,.71]:
		for z: float in [-.34,.34]:
			var foot: Vector3 = table+X*x+Z*z
			k.beam(foot,foot+UP*.8,.11)
	_print(5,table+UP*.87,1.36,1.,true,.08)
	var candle: Vector3 = WICK-UP*.3
	k.round_bar(candle,candle+UP*.04,.113,"iron")
	k.round_bar(candle+UP*.04,candle+UP*.27,.041,"flax",1.7)
	k.round_bar(candle+UP*.27,candle+UP*.3,.008,"oak",.2)
	_print(7,Vector3(1.35,1.86,-1.82),1.46,1.86,false,PI/4)
	var chest: Vector3 = Vector3(-.4,.38,-1.85)
	k.box(chest,Vector3(1.42,.67,.76),"oak",.74)
	for y: float in [-.29,.14,.31]:
		for side: float in [-1.,1.]:
			k.box(chest+UP*y+Z*.39*side,Vector3(1.45,.055,.03),"iron",.48)
			k.box(chest+UP*y+X*.71*side,Vector3(.03,.055,.79),"iron",.48)
	for x: float in [-.61,-.33,.33,.61]:
		k.box(chest+X*x,Vector3(.075,.72,.81),"iron",.84)
		for y: float in [-.23,.23]:
			k.round_bar(chest+X*x+UP*y+Z*.4,chest+X*x+UP*y+Z*.43,.022,"pine")
	k.box(chest+Vector3(0,.077,.42),Vector3(.21,.25,.065),"pine")
	k.box(chest+Vector3(0,.07,.46),Vector3(.04,.09,.02),"iron",.19)


func _hearth(r: float, large: bool) -> void:
	_print(8,UP*.043,r*2.17,r*2.17,true,0.,.67)
	var count: int = 17 if large else 12
	for i: int in count:
		var p: Vector3 = _rad(i*TAU/count)*(r-.135+.026*sin(i*4.))
		k.round_bar(p,p+UP*(.16+.07*cos(i*2.2)),r*2.96/count,"rubble",.84+.19*sin(i),.126,7)
	for i: int in 7:
		var a: Vector3 = _rad(i*2.42)*r
		k.round_bar(a*.64+UP*.12,-a*.21+UP*(.16+i*.019),.067,"bark",.11+i*.018,.052,7)
	if large:
		for angle: float in [-.34,1.4,4.]:
			var axis: Vector3 = _rad(angle+PI*.5)
			var p: Vector3 = _rad(angle)*2.13
			for side: float in [-.72,.72]:
				k.round_bar(p+axis*side,p+axis*side+UP*.26,.17,"bark",.67)
			k.round_bar(p-axis+UP*.36,p+axis+UP*.36,.173,"bark",1.,.147,10)
	else:
		for side: float in [-.76,.76]:
			var p: Vector3 = X*side
			k.round_bar(p,p+UP*.8,.044)
			for d: float in [-.1,.1]:
				k.round_bar(p+UP*.72,p+UP*.95+Z*d,.029)
		k.round_bar(Vector3(-.98,.815,0),Vector3(.98,.815,0),.029,"iron")


func _rack() -> void:
	for x: float in [-.98,.98]:
		k.beam(X*x,X*x+UP*1.29,.095)
		k.beam(X*x-Z*.34+UP*.075,X*x+Z*.34+UP*.075,.12)
	for h: float in [.2,1.12]:
		k.beam(-X+UP*h,X+UP*h,.11)
	for i: int in 6:
		var p: Vector3 = X*(-.88+i*.31)-Z*.14
		var t: Vector3 = p+UP*(1.85+.19*sin(i*2.))+X*(.13*cos(i))
		k.round_bar(p,t,.028,"pine")
		k.round_bar(t,t+UP*.28,.068,"iron",1.35,.002,5)
	_print(1,Vector3(-.08,1.09,.28),1.,1.04,false,.22)
	for i: int in 2:
		var p: Vector3 = Vector3(-.79+1.48*i,.61,.22)
		k.round_bar(p,p+Z*.065,.35,"iron",.8)
		k.round_bar(p+Z*.065,p+Z*.09,.32,"slate" if i else "olive")
		k.round_bar(p+Z*.09,p+Z*.16,.087,"iron",1.4,.055)
	var pole: Vector3 = Vector3(1.66,0,-.13)
	k.round_bar(pole,pole+UP*3.44,.053)
	k.round_bar(pole+UP*3.4,pole+UP*3.66,.089,"iron",1.,0.)
	var crossbar: Vector3 = pole+UP*3.24
	k.round_bar(crossbar-X*.64,crossbar+X*.64,.034)
	_print(0,crossbar+Z*.072,1.93,1.8,false,0.,.91)


func _wood() -> void:
	for i: int in 5:
		for j: int in 8-i:
			var p: Vector3 = LOG_OFFSET + Vector3((j+i*.5-3.5)*.177,.116+i*.15,-.17)
			k.round_bar(p-Z*.37,p+Z*(.36+.07*sin(7*i+j)),.096,"bark",.86,.085,7)
	# Роспись колоды и топора имеет свой якорь. Не смешиваем их с дровами.
	k.flush()
	var block_start := get_child_count()
	var stump := CHOPPING_BLOCK
	_print(9,stump+UP*.044,1.5,1.32)
	k.round_bar(stump,stump+UP*.53,.274,"bark",.95,.225)
	k.round_bar(stump+UP*.53,stump+UP*.54,.22,"pine",1.4)
	k.flush()
	var axe_start := get_child_count()
	k.box(stump+UP*.64,Vector3(.23,.24,.064),"iron",1.,Basis(Z,.18))
	k.round_bar(stump+UP*.7,stump+Vector3(.68,.76,-.015),.041,"pine")
	k.flush()
	for i: int in range(block_start, get_child_count()):
		get_child(i).set_meta(&"wood_part", "axe" if i >= axe_start else "block")


func _wheel(center: Vector3, radius: float, axes: Basis) -> void:
	var z: Vector3 = axes.z
	k.round_bar(center-z*.138,center+z*.138,.115,"oak")
	k.round_bar(center-z*.15,center+z*.15,.064,"iron")
	for i: int in 24:
		var a: Vector3 = axes*Vector3(cos(i*TAU/24),sin(i*TAU/24),0)
		var b: Vector3 = axes*Vector3(cos((i+1)*TAU/24),sin((i+1)*TAU/24),0)
		if i%2==0:
			k.round_bar(center,center+a*(radius-.038),.028,"pine",.91,.023,6)
		for ring: int in 2:
			var r: float = radius-(.06 if ring==0 else .013)
			k.box(center+(a+b)*.5*r,Vector3(.079 if ring==0 else .029,.27*r,.095 if ring==0 else .109),
				"oak" if ring==0 else "iron",1.,Basis((a+b).normalized(),(b-a).normalized(),z))


func _gather(x: float) -> float:
	return .032*absf(sin((absf(x)-.55)*PI/.96))+.008*sin(x*23.)


func _wagon(index: int) -> void:
	cargo = ["dark","empty","barrels","light","repair"][index-1]
	peak = 1.78 if cargo in ["dark","light","barrels"] else 1.17
	var bed: Node3D = Node3D.new()
	bed.name = "Wagon"
	add_child(bed)
	k.parent = bed
	# Передняя ось поворачивается вместе с опущенными оглоблями.
	for end: float in [-1.,1.]:
		var front: bool = end>0.
		var r: float = .405 if front else .55
		var axle: Vector3 = X*end*1.22+UP*r
		var pivot: Basis = Basis(UP,(-.63 if index<=2 else .13*sin(index)) if front else 0.)
		if front:
			front_axis = Vector2(pivot.z.x, pivot.z.z)
		if cargo=="repair" and front:
			k.flush()
			k.parent = self
		k.round_bar(axle,axle+UP*.22,.205 if front else .115)
		k.round_bar(axle-pivot.z*.88,axle+pivot.z*.88,.065)
		for side: float in [-1.,1.]:
			if front:
				var root_pos: Vector3 = axle+pivot.z*side*.38
				k.round_bar(root_pos,root_pos+pivot.x*1.84-UP*.354,.051,"pine",.94,.035)
			if cargo=="repair" and not front and side>0.:
				continue
			_wheel(axle+pivot.z*side*.79,r,pivot)
	if cargo=="repair":
		k.flush()
		k.parent = bed
	_cargo_bounds.append(AABB(Vector3(-1.9,.58,-.71),Vector3(3.8,.58,1.42)))
	k.box(UP*.65,Vector3(3.8,.14,1.39),"boards",.61)
	for side: float in [-1.,1.]:
		for j: int in 3:
			var p: Vector3 = UP*(.79+j*.148)
			k.box(p+Z*side*.667,Vector3(3.8,.139,.06),"oak",1.+.11*j)
			k.box(p+X*side*1.858,Vector3(.07,.139,1.31),"oak")
		for x: float in [-1.78,-.67,.67,1.78]:
			var stake: Vector3 = Vector3(x,.922,side*.702)
			k.box(stake,Vector3(.078,.647,.066),"pine")
			for y: float in [-.218,.19]:
				k.box(stake+UP*y,Vector3(.094,.06,.077),"iron")
	if cargo in ["dark","light"]:
		var shade: float = .48 if cargo=="dark" else .94
		for j: int in 12:
			var a: float = j*PI/12.
			var b: float = (j+1)*PI/12.
			var p: Vector3 = Vector3(0,1.092+.61*sin(a),.64*cos(a))
			var q: Vector3 = Vector3(0,1.092+.61*sin(b),.64*cos(b))
			# Хорды тента совпадают с делениями видимой дуги.
			_cargo_bounds.append(AABB(Vector3(-1.79,1.09,q.z),
					Vector3(3.58,maxf(p.y,q.y)-1.09,p.z-q.z)))
			for segment: int in 32:
				var x1: float = (segment-16)*1.79/16.
				var x2: float = (segment-15)*1.79/16.
				var left: Vector3 = X*x1+UP*_gather(x1)
				var right: Vector3 = X*x2+UP*_gather(x2)
				k.panel(p+left,p+right,q+right,q+left,"mat",shade,Vector2(x1,j*.24))
			for side: float in [-1.,1.]:
				var tip: Vector3 = X*side*1.79
				k.panel(tip+p,tip+q,tip+UP*1.08,tip+UP*1.08,"mat",shade*.84)
			for x: float in [-1.51,-.55,.57,1.51]:
				k.round_bar(p+X*x,q+X*x,.029,"bark",.55,.029,6)
	elif cargo=="barrels":
		for i: int in 5:
			var p: Vector3 = Vector3((i%3-1)*1.07,.72,-.305 if i<3 else .31)
			var h: float = .79+.145*cos(i)
			_cargo_bounds.append(AABB(p-Vector3(.30,0,.30),Vector3(.60,h,.60)))
			k.round_bar(p,p+UP*h*.5,.245,"oak",1.15,.302)
			k.round_bar(p+UP*h*.5,p+UP*h,.302,"oak",1.15,.245)
			for t: float in [.1,.52,.93]:
				k.round_bar(p+UP*t*h,p+UP*(t*h+.043),.312-.108*absf(t-.5),"iron",.61)
	k.flush()
	if cargo=="repair":
		# Передок остаётся на земле. Задняя ось наклонена к снятому колесу.
		bed.rotation = Vector3(.137,0,.044)
		bed.position.y = -.047
		# Проверяем луч в наклонённом кузове. Охватывающий прямоугольник
		# захватывал пустой угол над колесом со стороны берега.
		_to_bed = bed.transform.affine_inverse()
		k.parent = self
		_wheel(Vector3(-2.56,.153,-.82),.55,Basis(X,PI*.5))
		k.beam(Vector3(-1.31,0,.78),Vector3(-1.21,.46,.62),.135)
	for mat: ShaderMaterial in surfaces:
		mat.set_shader_parameter("rim",.18)
		mat.set_shader_parameter("radius",1.16)


func _pointed(a: Vector3, b: Vector3, r: float) -> void:
	var shoulder: Vector3 = b-(b-a).normalized()*r*2.4
	k.round_bar(a,shoulder,r,"bark",.82+.13*sin(a.x*14.),r*.94,9)
	k.round_bar(shoulder,b,r*.94,"pine",1.13,.008,6)


func _fence() -> void:
	for i: int in 49:
		if i in [6,7,17,27,28,39,44,46,47]:
			continue
		var foot: Vector3 = Vector3(-7.95+i*.285,0,.052*sin(i*5.))
		_pointed(foot,foot+Vector3(.065*cos(i),2.07+.2*sin(i*4.),.04*sin(i)),.144)
	for i: int in 3:
		var p: Vector3 = Vector3(5.48,.163,.66+i*.31)
		k.round_bar(p,p+X*(2.3+.2*sin(i)),.141,"bark")
	_print(11,Vector3(6.61,.044,0),.89,.83)
	k.round_bar(Vector3(6.97,.24,0),Vector3(7.31,1.41,0),.035,"pine")
	k.box(Vector3(6.97,.21,0),Vector3(.24,.37,.052),"iron",1.2,Basis(Z,-.26))


func _spikes(trail: bool) -> void:
	var along: Vector3 = X if trail else Z
	var across: Vector3 = Z if trail else X
	var n: int = 12 if trail else 4
	var length: float = 6.88 if trail else 2.09
	# На линии телег перекладина заканчивается сразу за крайним
	# колом. Шаг кольев и ширина прохода остаются прежними.
	var half_span := length*.5 if trail else BARRIER_HALF
	k.round_bar(UP*.564-along*half_span,UP*.564+along*half_span,.078)
	for i: int in n:
		for s: float in [-1.,1.]:
			var p: Vector3 = along*((i+.5-n*.5)*length/n+s*.068)
			_pointed(p-across*.39*s,p+across*.49*s+UP*1.34,.063)


func _rail() -> void:
	for x: float in [-2.1,2.1]:
		k.round_bar(X*x,X*x+UP*1.23,.093,"bark")
	k.round_bar(-X*2.22+UP*1.11,X*2.22+UP*1.11,.088)
	for i: int in 4:
		var p: Vector3 = X*(i-1.5)+UP*.97
		for j: int in 10:
			k.round_bar(p+X*.09*cos(j*TAU/10.)+UP*.09*sin(j*TAU/10.),
				p+X*.09*cos((j+1)*TAU/10.)+UP*.09*sin((j+1)*TAU/10.),.015,"iron",.72,.015,5)
	_print(10,Vector3(-1.17,.04,.41),1.31,1.1,true,0.,.64)
	_print(12,Vector3(1.63,.51,.54),.54,.48,false,PI/4)
	_print(13,Vector3(.48,.042,1.14),.5,.42,true,.1,.55)


func _logs() -> void:
	for i: int in 3:
		for j: int in 5-i:
			var p: Vector3 = Vector3(-1.55,.175+.277*i,(j+.5*i-2)*.316)
			k.round_bar(p,p+X*(3.14+.17*sin(j*8+i)),.16,"bark",.9)
	k.box(Vector3(.11,.55,.758),Vector3(1.33,.19,.026),"iron",1.32,Basis(X,.45))
	for x: float in [-.55,.77]:
		k.round_bar(Vector3(x,.29,.655),Vector3(x,.82,.87),.036,"pine")
	k.round_bar(Vector3(1.26,.04,1.01),Vector3(1.51,.094,.97),.081,"iron",.8,.01,4)
	_print(9,Vector3(1.17,.035,.94),1.37,.78)


func _stumps() -> void:
	for i: int in 5:
		var p: Vector3 = Vector3((i-2)*.91,0,.51*cos(i*4.))
		var h: float = .32+.122*sin(i*5.)
		_print(9,p+UP*.04,1.09,1.,true,i,.72)
		k.round_bar(p,p+UP*h,.265,"bark",.75,.188)
		k.round_bar(p+UP*h,p+UP*(h+.01),.174,"pine",1.59)
		for j: int in 4:
			k.round_bar(p+UP*.19,p+_rad(j*1.6+i)*.42,.11,"bark",.7,.038)
		var start: Vector3 = p+Vector3(.21,.088,.45)
		k.round_bar(start,start+_rad(i)*.71,.039,"bark",.81,.018)
		k.round_bar(start+_rad(i)*.36,start+_rad(i+.46)*.59,.02,"bark")


func _line() -> void:
	for s: float in [-1.,1.]:
		k.round_bar(X*s*1.7,X*s*1.7+UP*1.82,.054)
	var last: Vector3 = -X*1.7+UP*1.74
	for j: int in 12:
		var p: Vector3 = X*((j+1)*3.4/12.-1.7)+UP*(1.74-.17*sin((j+1)*PI/12.))
		k.round_bar(last,p,.015,"flax",.8,.015,6)
		last = p
	for i: int in 4:
		var p: Vector3 = X*((i-1.5)*.79)+UP*(1.59+.096*absf(i-1.5))
		clothes.append(_print(2+i%2,p,.87,.97 if i%2==0 else .71,false,PI/4,.92 if i<2 else .52))


func _ditch() -> void:
	_print(14,UP*.04,2.75,1.97,true,0.,.69)
	k.box(Vector3(.12,.105,.06),Vector3(.35,.11,1.46),"boards",1.1,Basis(UP,-.13))
	for s: float in [-1.,1.]:
		_print(15,Vector3(.69*s,1.44,-.62),1.56,1.56,false)
