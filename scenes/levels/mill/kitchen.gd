extends "res://scenes/levels/mill/building_cutaway.gd"
const Kit = preload("res://scenes/levels/mill/kit.gd")


func build(row: Dictionary) -> void:
	configure(row)
	var kit: Kit = Kit.new(self)
	if row.id=="cauldron":
		kit.near = false
		_tripod(kit,Vector3.ZERO,peak)
		kit.flush()
		return
	var x: float = extent.x
	var z: float = extent.y
	kit.near = false
	# Тёс от стены на восток. Стойки и подкосы остаются под срезом.
	for end: float in [-z+.12,z-.12]:
		for side: float in [-1.,1.]:
			var foot: Vector3 = Vector3(side*(x-.13),0,end)
			var tip: Vector3 = foot+Vector3.UP*(peak-.21*side)
			kit.round_bar(foot,tip,.095,"pine",.92,.08)
			kit.beam(tip-Vector3.UP*.56,tip-Vector3(side*.48,.04,0),.083,"pine")
			kit.beam(tip-Vector3.UP*.49,tip-Vector3(0,.09,signf(end)*.48),.078,"pine")
	kit.flush()
	kit.near = true
	kit.horizontal_grain = true
	kit.box(Vector3(0,peak+.04,0),Vector3(x*2.+.24,.104,z*2.+.32),"boards",.78,Basis(Vector3.BACK,-.13))
	kit.horizontal_grain = false
	for side: float in [-1.,1.]:
		kit.beam(Vector3(side*x,peak-.21*side-.07,-z-.1),Vector3(side*x,peak-.21*side-.07,z+.1),.124,"pine")
	for i: int in 10:
		var pos: float = lerpf(-z-.09,z+.09,i/9.)
		kit.beam(Vector3(-x-.09,peak+.18,pos),Vector3(x+.09,peak-.25,pos),.048,"pine",.82)
	kit.flush()
	kit.near = false
	_tripod(kit,Vector3(.58,0,-1.23),1.46)
	# Рабочая поверхность, полка и подвесы у стены.
	kit.box(Vector3(-.96,.81,.26),Vector3(.82,.09,2.4),"pine",.84)
	for end: float in [-.67,1.19]:
		for side: float in [-1.,1.]:
			kit.beam(Vector3(-.96+side*.37,0,end),Vector3(-.96+side*.25,.8,end),.092,"pine")
	kit.beam(Vector3(-1.3,1.94,-1.27),Vector3(-1.3,1.94,1.46),.08,"pine")
	for end: float in [-1.22,1.4]:
		kit.beam(Vector3(-1.3,1.94,end),Vector3(-1.3,2.55,end),.055,"pine")
	for i: int in 4:
		kit.picture(8+i,Vector3(-1.18,1.17,-.87+i*.65),.74)
	for i: int in 3:
		kit.picture(12+i,Vector3(-.92,.866,-.51+i*.74),.63,true,.1-i*.4)
	kit.picture(4,Vector3(.72,.03,.54),.67)
	kit.picture(5,Vector3(-.94,.04,1.91),.73)
	kit.picture(6,Vector3(-.93,.03,-1.63),.86)
	kit.picture(7,Vector3(.12,.04,2.),1.13)
	kit.picture(0,Vector3(-.48,.02,.71),.61)
	kit.flush()


func _tripod(kit: Kit,base: Vector3,h: float) -> void:
	var p: Vector3 = base+Vector3.UP*.59
	var up: Vector3 = Vector3.UP
	var soot: float = .27
	kit.round_bar(base+up*.032,base+up*.06,.49,"rubble",.29)
	for i: int in 13:
		var a: float = TAU*i/13.
		var dir: Vector3 = Vector3(cos(a),0,sin(a))
		var foot: Vector3 = base+dir*.52
		kit.round_bar(foot,foot+up*(.123+.052*sin(5.*a)),.142,"rubble",.84+.23*cos(i*3.),.115,6)
	for i: int in 3:
		var dir: Vector3 = Vector3.RIGHT.rotated(up,TAU*i/3.+.24)
		kit.round_bar(base+dir*.64,base+up*h-dir*.053,.024,"iron",soot)
	kit.round_bar(base+up*(h-.139),base+up*(h-.061),.065,"iron",.26)
	kit.round_bar(p+up*.44,base+up*(h-.07),.016,"iron",.12)
	for i: int in 7:
		var link: Vector3 = p+up*(.44+i*.048)
		kit.round_bar(link,link+up*.019,.026,"iron",.29)
	kit.round_bar(p-up*.235,p-up*.127,.19,"iron",soot,.296,20)
	kit.round_bar(p-up*.127,p+up*.104,.296,"iron",soot,.26,20)
	kit.round_bar(p+up*.104,p+up*.143,.288,"iron",.79,.288,20)
	kit.round_bar(p+up*.144,p+up*.148,.24,"iron",.035,.243,20)
	var across: Vector3 = Vector3(1,0,-1).normalized()
	for i: int in 13:
		var theta: float = TAU*i/13.
		var stud: Vector3 = p+Vector3(cos(theta)*.288,.097,sin(theta)*.288)
		kit.round_bar(stud,stud+up*.026,.017,"pine",.56)
	for i: int in 14:
		var a: float = PI*i/14.
		var b: float = PI*(i+1)/14.
		kit.round_bar(p+up*(.09+.35*sin(a))+across*.29*cos(a),p+up*(.09+.35*sin(b))+across*.29*cos(b),.012,"iron",.49)
