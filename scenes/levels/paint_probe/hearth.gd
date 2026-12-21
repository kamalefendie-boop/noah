extends RefCounted
## Одна геометрия для съёмки масок и для игровой проекции.
const Prop = preload("res://scenes/levels/camp/prop.gd")
const Kit = preload("res://scenes/levels/mill/kit.gd")
const X: Vector3 = Vector3.RIGHT
const Z: Vector3 = Vector3.BACK
const UP: Vector3 = Vector3.UP
const BENCH_ANGLES := [-.34, 1.4, 4.]
const BENCH_DISTANCE := 2.13


func rebuild(objects: Dictionary) -> void:
	_fire(objects["big_fire"],true)
	_fire(objects["small_fire"],false)


func _rad(angle: float) -> Vector3:
	return Vector3(cos(angle),0.,sin(angle))


func _fire(obj: Prop, large: bool) -> void:
	for node: Node in obj.get_children():
		if node is MeshInstance3D:
			obj.remove_child(node)
			node.free()
	obj.surfaces.clear()
	var k: Kit = Kit.new(obj)
	obj.k = k
	var diameter: float = 1.98 if large else 1.12
	obj._print(8,UP*.012,diameter,diameter,true,0.,.53)
	var radii: Array[float] = [.2,.12,.17,.165,.14,.2,.11,.145,.18,.16,.105,.19,.18,.11,.17,.15,.19]
	if not large:
		radii = [.145,.17,.102,.16,.19,.11,.14,.18,.115,.138]
	var ring: float = .94 if large else .51
	var a: float = .16 if large else 1.24
	var total: float = 0.
	for value: float in radii:
		total += value
	var gap: float = (TAU*ring-2.*total)/radii.size()
	for i: int in radii.size():
		var r: float = radii[i]
		var offset: float = .12 if i==5 else .041*sin(i*2.28)
		var p: Vector3 = _rad(a)*(ring+offset)+UP*r*(.4+.36*sin(3.9*i))
		var scale: Vector3 = r*Vector3(.8+.19*cos(2.3*i),.73+.26*sin(4.7*i),1.)
		_stone(k.batch("rubble"),p,scale,a,i)
		a += (r+radii[(i+1)%radii.size()]+gap)/ring
	if large:
		k.round_bar(Vector3(-.61,.1,-.22),Vector3(.35,.11,-.41),.08,"bark",.2,.06)
		k.round_bar(Vector3(-.57,.1,.22),Vector3(.66,.09,.12),.068,"bark",.16,.09)
		k.round_bar(Vector3(-.32,.2,-.47),Vector3(.09,.24,.6),.09,"bark",.23,.055)
		k.round_bar(Vector3(.18,.18,-.52),Vector3(.52,.16,.36),.061,"bark",.12,.043)
		k.round_bar(Vector3(-.64,.1,.36),Vector3(-.32,.09,.47),.053,"bark",.14)
	else:
		k.round_bar(Vector3(-.22,.085,-.17),Vector3(.23,.086,.18),.064,"bark",.19,.04)
		k.round_bar(Vector3(-.28,.065,.05),Vector3(-.08,.09,.25),.047,"bark",.13)
		k.round_bar(Vector3(.04,.08,-.27),Vector3(.27,.08,-.14),.05,"bark",.22)
	# Колоды и вертел сохраняют положение из NO-397.
	if large:
		for angle: float in BENCH_ANGLES:
			var axis: Vector3 = _rad(angle+PI*.5)
			var base: Vector3 = _rad(angle)*BENCH_DISTANCE
			for side: float in [-.72,.72]:
				k.round_bar(base+axis*side,base+axis*side+UP*.26,.17,"bark",.67)
			k.round_bar(base-axis+UP*.36,base+axis+UP*.36,.173,"bark",1.,.147,10)
	else:
		for side: float in [-.76,.76]:
			var base: Vector3 = X*side
			k.round_bar(base,base+UP*.8,.044)
			for d: float in [-.1,.1]:
				k.round_bar(base+UP*.72,base+UP*.95+Z*d,.029)
		k.round_bar(Vector3(-.98,.815,0),Vector3(.98,.815,0),.029,"iron")
	k.flush()
	obj.k = null


func _stone(st: SurfaceTool, center: Vector3, radii: Vector3, angle: float, seed_index: int) -> void:
	var axes: Basis = Basis(UP,-angle+.27*cos(seed_index*1.8))
	var shade: float = .74+.19*cos(seed_index*4.4)
	for j: int in 7:
		for i: int in 12:
			for corner: Vector2i in [Vector2i.ZERO,Vector2i.RIGHT,Vector2i.ONE,Vector2i.ZERO,Vector2i.ONE,Vector2i.DOWN]:
				var u: float = TAU*(i+corner.x)/12.
				var v: float = PI*((j+corner.y)/7.-.5)
				var n: Vector3 = _rad(u)*cos(v)+UP*sin(v)
				var lump: float = 1.+.105*sin(u*3.+seed_index)*cos(v)+.08*n.x*n.y
				var pos: Vector3 = center+axes*(radii*n*lump)
				st.set_normal(axes*(n/radii).normalized())
				st.set_uv(Vector2(pos.x+pos.y*.34,pos.z-pos.y*.21))
				st.set_uv2(Vector2(shade,0))
				st.add_vertex(pos)
