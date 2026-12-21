extends "res://scenes/levels/mill/building_cutaway.gd"
const Kit = preload("res://scenes/levels/mill/kit.gd")
const Drive = preload("res://scenes/levels/mill/wheel.gd")
const WALL: float = 3.2
const ENTRY: float = 1.7
const FLOOR_HEIGHT := .065
const FLOOR_THICKNESS := .042
const FLOOR_INSET := .39
var gear: Node3D
var pinion: Node3D
var runner: Node3D
var lamps: Array[OmniLight3D] = []


func floor_height(point: Vector3) -> float:
	var local := to_local(point)
	var depth := minf(extent.x-absf(local.x),extent.y-absf(local.z))
	# Подъём начинается на пороге и заканчивается до первого ряда камней.
	return FLOOR_HEIGHT*smoothstep(0.,FLOOR_INSET,depth)


func build(row: Dictionary, axle_x: float) -> void:
	configure(row)
	var kit: Kit = Kit.new(self)
	var x: float = extent.x
	var z: float = extent.y
	kit.near = false
	# Северный порог и открытая створка, два окна в западной стене.
	for side: float in [-1.,1.]:
		_wall(kit,Vector3(side*(x+.93)*.5,0,-z+.2),Vector3(x-.93,WALL,.4))
		kit.box(Vector3(side*.93,1.14,-z+.2),Vector3(.16,2.28,.45))
	kit.box(Vector3(0,2.73,-z+.2),Vector3(1.86,.94,.4),"rubble")
	kit.beam(Vector3(-1.25,2.23,-z+.21),Vector3(1.25,2.23,-z+.21),.18,"oak",.79,.49)
	# Деревянная обвязка над входом и каменные откосы окон.
	for side: float in [-1.,1.]:
		kit.box(Vector3(.90*side,1.14,-z-.035),Vector3(.145,2.28,.16),"oak",.68)
		kit.box(Vector3(-x+.18,2.36,side*2.35),Vector3(.5,.112,1.21),"oak",.66)
	kit.box(Vector3(0,2.29,-z-.051),Vector3(2.24,.177,.187),"oak",.84)
	kit.box(Vector3(0,.067,-z+.22),Vector3(ENTRY,.134,.57))
	kit.box(Vector3(-1.67,1.12,-z+.58),Vector3(1.62,2.16,.093),"oak",.89,Basis(Vector3.UP,.16))
	for y: float in [.42,1.84]:
		kit.beam(Vector3(-2.44,y,-z+.78),Vector3(-.91,y,-z+.54),.115,"oak",.53)
	_wall(kit,Vector3(-x+.2,0,0),Vector3(.4,1.4,z*2.-.8))
	kit.box(Vector3(-x+.2,2.77,0),Vector3(.4,.86,z*2.-.8),"rubble")
	for side: float in [-1.,1.]:
		kit.box(Vector3(-x+.2,1.87,side*(z+2.44)*.5),Vector3(.4,.94,z-3.24),"rubble")
		kit.box(Vector3(-x+.2,1.39,side*2.35),Vector3(.53,.103,.98))
		_light(Vector3(-x+1.12,1.72,side*2.35))
	kit.box(Vector3(-x+.2,1.87,0),Vector3(.4,.94,3.72),"rubble")
	_light(Vector3(0,2.1,-z+1.04))
	# Отражение от светлого настила у колеса. В центре зала окна остаются
	# за спиной фигуры и слишком далеко, чтобы осветить штриховку одежды.
	_light(Vector3(1.,2.55,z-.95))
	# Отражённый свет из проёма вокруг вала остаётся на слое помещения.
	_light(Vector3(axle_x+1.48,2.85,z-.86))
	kit.flush()
	kit.near = true
	_wall(kit,Vector3(x-.2,0,0),Vector3(.4,WALL,z*2.-.8))
	for side: float in [-1.,1.]:
		var edge: float = axle_x+side*.26
		_wall(kit,Vector3((edge+side*x)*.5,0,z-.2),Vector3(x-side*edge,WALL,.4))
	_wall(kit,Vector3(axle_x,0,z-.2),Vector3(.52,Drive.AXLE-.22,.4))
	kit.box(Vector3(axle_x,2.76,z-.2),Vector3(.52,.88,.4),"rubble")
	kit.box(Vector3(axle_x,1.82,z-.2),Vector3(.82,.15,.65))
	_ruin(kit)
	kit.flush()
	kit.near = false
	kit.layer = Kit.ROOM
	kit.paving = true
	kit.box(Vector3(0,FLOOR_HEIGHT-FLOOR_THICKNESS*.5,0),
			Vector3(2.*(x-FLOOR_INSET),FLOOR_THICKNESS,2.*(z-FLOOR_INSET)),"rubble",.32)
	kit.flush()
	kit.paving = false
	_store(kit)
	_scatter(kit,axle_x)
	_mechanism(kit,Vector3(axle_x,Drive.AXLE,z-2.37))
	kit.flush()


func _light(p: Vector3) -> void:
	var lamp: OmniLight3D = OmniLight3D.new()
	lamp.light_cull_mask = Kit.ROOM
	lamp.light_color = Color("ffdaaa")
	lamp.light_specular = 0.
	lamp.light_energy = 1.28
	lamp.omni_range = 7.8
	lamp.omni_attenuation = .64
	lamp.position = p
	lamps.append(lamp)
	add_child(lamp)


func _wall(kit: Kit,base: Vector3,size: Vector3) -> void:
	# У бортика собственный верх, поэтому срез не открывает пустую оболочку.
	var low: float = RIM-.001
	kit.box(base+Vector3.UP*low*.5,Vector3(size.x,low,size.z),"rubble",.84)
	kit.box(base+Vector3.UP*(low+size.y)*.5,Vector3(size.x,size.y-low,size.z),"rubble")


func _ruin(kit: Kit) -> void:
	var x: float = extent.x
	var z: float = extent.y
	kit.box(Vector3(0,WALL+.074,0),Vector3(2.*x,.15,2.*z),"oak",.32)
	for side: float in [-1.,1.]:
		kit.beam(Vector3(-x,WALL+.21,side*z),Vector3(x,WALL+.21,side*z),.239)
		kit.beam(Vector3(-x,peak,0),Vector3(-x,WALL+.23,side*(z+.31)),.264)
		for j: int in 6:
			var pos: float = side*(.24+j*.46)
			kit.box(Vector3(-x,WALL+1.68-absf(pos)*.34,pos),Vector3(.113,2.96-absf(pos)*.68,.445),"oak",.92)
	kit.beam(Vector3(-x,WALL,0),Vector3(-x,peak,0),.28)
	kit.beam(Vector3(-x-.3,peak,0),Vector3(2.49,peak-.27,0),.237)
	# Вариант В. Целый западный фронтон и обломки северного ската.
	for i: int in 12:
		var px: float = -x+i*1.24
		var ridge: Vector3 = Vector3(px,peak-.034*(px+x),0)
		var rear: Vector3 = Vector3(px,WALL+.29,-z-.29)
		var front: Vector3 = Vector3(px,WALL+.24,z+.24)
		kit.beam(rear,ridge if i<9 else rear.lerp(ridge,.32),.198)
		if i<8:
			kit.beam(ridge,ridge.lerp(front,.18+.18*absf(sin(i*3.86))),.186)
		if i != 4 and i != 9:
			var broken: Vector3 = front.lerp(ridge,.1+.6*absf(sin(i*4.02)))
			broken.x += .37*sin(i*2.19)
			kit.beam(front,broken,.196,"oak",.84)
			kit.beam(broken,broken+(broken-front).normalized()*.22,.071,"oak",1.24)
		kit.beam(Vector3(px,WALL+.18,-z),Vector3(px,WALL+.18,z),.168)
	# Отдельные рваные полосы дранки, размер плашки 15 на 30 см.
	for i: int in 64:
		var px: float = -x-.16+i*.166
		var ridge: Vector3 = Vector3(px,peak+.126-.034*(px+x),0)
		var end: Vector3 = Vector3(px,WALL+.38,-z-.4)
		var a: float = .04+.07*sin(i*.88) if i<40 else .27+.16*sin(i*.54)
		var b: float = clampf(1.03-maxf(0.,i-28)*.016+.08*sin(i*1.5),a+.056,1.)
		var p: Vector3 = ridge.lerp(end,a)
		var q: Vector3 = ridge.lerp(end,b)
		var right: Vector3 = Vector3.RIGHT*.167
		kit.panel(p,p+right,q+right,q,"shingle",1.,Vector2(i*.166,a*ridge.distance_to(end))/1.5)
		if i<18:
			var toe: Vector3 = ridge.lerp(Vector3(px,WALL+.34,z+.39),.52-i*.022+.054*sin(i*2.))
			kit.panel(ridge+right,ridge,toe,toe+right,"shingle",1.,Vector2(-i*.166/1.5,0))
	for i: int in 36:
		var p: Vector3 = Vector3(sin(1.9*i)*5.6,WALL+.29,cos(i*.78)*3.14)
		kit.beam(p,p+Vector3(1.55*sin(float(i)),.18+.59*absf(cos(i*2.)),1.54*cos(i*.46)),.105+.052*absf(sin(i*.5)),"oak",.72)
	for i: int in 145:
		var p: Vector3 = Vector3(sin(i*.63)*6.52,WALL+.16,cos(i*.93)*4.08)
		kit.round_bar(p,p+Vector3(.081,.1+.22*absf(sin(i*3.)),.035),.12+.17*absf(cos(i*1.41)),"rubble",.76,.10,5)


func _store(kit: Kit) -> void:
	# Завал у лестницы. Северный проход оставляем свободным.
	for side: float in [-.41,.41]:
		kit.beam(Vector3(-4.+side,.06,-2.61),Vector3(-4.+side,3.18,-4.24),.108)
	for j: int in 9:
		var p: Vector3 = Vector3(-4.,.23+j*.336,-2.7-j*.176)
		kit.beam(p-Vector3.RIGHT*.45,p+Vector3.RIGHT*.45,.072,"pine",.77)
	for j: int in 21:
		var p: Vector3 = Vector3(-4.+sin(j*2.41),.067,-2.62+cos(j*.9)*.58)
		kit.round_bar(p,p+Vector3(.1,.29+.57*absf(cos(j*1.14)),0),.35,"rubble",.86,.16,6)
	kit.beam(Vector3(-5.65,.38,-2.12),Vector3(-2.79,2.41,-4.18),.3)
	kit.beam(Vector3(-2.69,.2,-1.96),Vector3(-5.14,1.69,-3.78),.2)
	for j: int in 6:
		kit.picture([2,0,1,0,2,1][j],Vector3(-5.97+j*.81,.086,2.97+.39*cos(j*2.1)),1.02)
		kit.picture([0,2,2,1,0,0][j],Vector3(1.87+j*.844,.08,-3.78+.23*sin(j*4.1)),1.04)
	kit.picture(1,Vector3(3.21,.08,-3.),.79)
	kit.picture(2,Vector3(5.52,.08,-2.91),.86)
	kit.picture(0,Vector3(-4.11,.08,2.16),1.07)
	kit.picture(3,Vector3(-5.92,.1,-.28),1.65)
	kit.picture(15,Vector3(-2.39,.075,1.98),1.21,true)
	kit.picture(15,Vector3(3.49,.077,-.67),.98,true,.83)
	for i: int in 5:
		var p: Vector3 = Vector3(-5.72+(i%2)*1.12,.454+floorf(i*.5)*.8,1.36)
		kit.box(p,Vector3(1.04,.78,.85))
		for signum: float in [-1.,1.]:
			kit.box(p+Vector3(.45*signum,0,0),Vector3(.09,.85,.907),"pine",.82)
		kit.beam(p+Vector3(-.43,-.33,.437),p+Vector3(.43,.33,.437),.08,"pine")


# Щепа и каменная крошка у разобранной лестницы. Мука с отпечатками
# лежит на самом полу, поэтому пятно не отбрасывает тень и не мерцает.
func _scatter(kit: Kit,axle_x: float) -> void:
	for i: int in 34:
		var p: Vector3 = Vector3(-4.+sin(i*1.72)*1.21,.081,-2.14+cos(i*2.35)*1.1)
		if i % 3 == 0:
			kit.round_bar(p,p+Vector3.UP*.11,.135,"rubble",1.33,.07,5)
		else:
			var tip: Vector3 = Vector3(.29*sin(i*1.35),.014,.36*cos(i*.83))
			kit.beam(p,p+tip,.037,"oak",1.25)
	for mat: ShaderMaterial in surfaces:
		mat.set_shader_parameter("meal",Vector2(axle_x+1.97,extent.y-3.57))


func _mechanism(kit: Kit,center: Vector3) -> void:
	gear = Drive.gear(kit,center)
	var p: Vector3 = center-Vector3(0,Drive.CONTACT,Drive.OFFSET)
	pinion = Drive.pinion(kit,p)
	kit.box(p-Vector3.UP*.814,Vector3(.68,.35,.66),"rubble")
	for dx: float in [-1.22,1.22]:
		for dz: float in [-.94,.39]:
			var foot: Vector3 = p+Vector3(dx,-.98,dz)
			kit.beam(foot,foot+Vector3.UP*1.4,.155)
			kit.beam(foot+Vector3.UP*.86,foot+Vector3(-signf(dx)*.44,1.40,0),.127)
	kit.box(p+Vector3(0,.427,-.25),Vector3(2.63,.136,1.64),"oak",.82)
	# Постав. Вращается верхний жернов, нижний и обручи неподвижны.
	kit.round_bar(p+Vector3.UP*.49,p+Vector3.UP*.704,.59,"oak",1.26,.59,32)
	for y: float in [.51,.68]:
		kit.round_bar(p+Vector3.UP*y,p+Vector3.UP*(y+.032),.604,"oak",.27,.604,32)
	runner = Drive.pivot(kit,"Runner",p+Vector3.UP*.712)
	kit.round_bar(Vector3.ZERO,Vector3.UP*.185,.55,"rubble",2.4,.55,32)
	for j: int in 12:
		var dir: Vector3 = Vector3.RIGHT.rotated(Vector3.UP,TAU*j/12.)
		kit.beam(Vector3.UP*.181+dir*.22,Vector3.UP*.181+dir*.54,.018,"oak",.23)
	kit.flush()
	kit.parent = self
	# Смещение засыпного ковша к краю помоста. Лоток подаёт зерно к центру.
	var throat: Vector3 = p+Vector3(.29,1.20,-.44)
	kit.beam(p+Vector3.UP*.91,throat,.156,"oak",1.18)
	for dx: float in [-.43,.43]:
		kit.beam(throat+Vector3(dx,-.71,-.25),throat+Vector3(dx,.63,-.25),.074)
	for j: int in 4:
		var a: Vector3 = Vector3.RIGHT.rotated(Vector3.UP,j*PI*.5)
		var b: Vector3 = a.rotated(Vector3.UP,PI*.5)
		var top: Vector3 = throat+Vector3.UP*.83+a*.51
		kit.panel(top-b*.51,top+b*.51,throat+(a+b)*.115,throat+(a-b)*.115,"oak",1.21)
		kit.beam(top-b*.54,top+b*.54,.059,"oak",.54)
		kit.beam(top+b*.51,throat+(a+b)*.115,.046,"oak",.68)
	kit.box(throat+Vector3.UP*.711,Vector3(.86,.06,.86),"pine",.75)
	for j: int in 83:
		var grain: Vector3 = throat+Vector3(.39*sin(j*2.8),.75,.39*sin(j*6.8))
		kit.round_bar(grain,grain+Vector3.UP*.037,.047,"pine",1.92,.025,5)
	var end: Vector3 = p+Vector3(2.03,-.57,-.29)
	for w: float in [-.126,0.,.126]:
		kit.beam(p+Vector3(.56,.59+absf(w),w),end+Vector3(0,absf(w),w),.126,"oak",1.3)
	var bin_pos: Vector3 = Vector3(end.x,.22,end.z)
	kit.box(bin_pos,Vector3(.94,.32,1.46),"oak")
	kit.box(bin_pos+Vector3.UP*.16,Vector3(.83,.023,1.35),"rubble",3.9)
	for side: float in [-1.,1.]:
		kit.box(bin_pos+Vector3(side*.45,.195,0),Vector3(.06,.145,1.46))
		kit.box(bin_pos+Vector3(0,.195,side*.7),Vector3(.84,.145,.06))
	kit.picture(1,Vector3(end.x+.72,.08,end.z),.83)
