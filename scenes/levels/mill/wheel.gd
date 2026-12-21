extends "res://scenes/levels/mill/building_cutaway.gd"
## Вращение только в сцене примерки. Внешний и внутренний вал имеют общую фазу.
const Kit = preload("res://scenes/levels/mill/kit.gd")
const AXLE: float = 2.09
const SPEED: float = .105
const CAMS: int = 24
const PINS: int = 16
const CONTACT: float = 1.04
const OFFSET: float = 1.12
var rotor: Node3D
var foam_material: ShaderMaterial = ShaderMaterial.new()
var radius: float
var width: float


func _blocks_view(eyes: Vector3, ray: Vector3) -> bool:
	# Ближайшая к оси точка луча в пределах ширины колеса.
	# Углы прямоугольника вокруг обода пусты.
	var p := Vector2(eyes.x,eyes.y-AXLE)
	var v := Vector2(ray.x,ray.y)
	var t := maxf(0.,-p.dot(v)/v.length_squared())
	var half_width := extent.y+.45
	if absf(ray.z)<.0001:
		if absf(eyes.z)>half_width:
			return false
	else:
		var mid := -eyes.z/ray.z
		var span := half_width/absf(ray.z)
		if mid+span<0.:
			return false
		t = clampf(t,maxf(0.,mid-span),mid+span)
	return (p+v*t).length()<=radius+.45


func build(row: Dictionary) -> void:
	configure(row)
	# Обод открывает только силуэт Ноя. Запас для стен захватывал лопасти
	# даже тогда, когда между фигурой и колесом оставалась полоса пола.
	cut_radius = .83
	radius = extent.x
	width = extent.y*2.
	var kit: Kit = Kit.new(self)
	kit.river_wheel = true
	rotor = pivot(kit,"Waterwheel",Vector3.UP*AXLE)
	var z: Vector3 = Vector3.BACK*(extent.y-.095)
	kit.round_bar(-z, z, .34,"oak",.83,.34,20)
	for side: float in [-1.,1.]:
		var center: Vector3 = z*side
		_ring(kit,center,radius-.20,.185,1.)
		_ring(kit,center+Vector3.BACK*side*.084,radius-.20,.043,.15)
		kit.round_bar(center,center+Vector3.BACK*side*.09,.36,"oak",.28,.306,16)
		for j: int in 10:
			var dir: Vector3 = Vector3.RIGHT.rotated(Vector3.BACK,TAU*j/10.)
			kit.beam(center+dir*.22,center+dir*(radius-.18),.155,"oak",.88)
			kit.round_bar(center+dir*(radius-.2),center+dir*(radius-.2)+Vector3.BACK*side*.094,.046,"pine",.61)
	for j: int in 28:
		var dir: Vector3 = Vector3.RIGHT.rotated(Vector3.BACK,TAU*j/28.)
		# Плоские лопатки открыты течению, карманов и верхнего жёлоба нет.
		kit.box(dir*(radius-.238),Vector3(.47,.088,width-.18),"oak",.87+.13*cos(j*2.),Basis(Vector3.BACK,TAU*j/28.))
	kit.flush()
	# Запас вниз по течению для пенного следа за выходящей лопастью.
	var foam: MeshInstance3D = MeshInstance3D.new()
	var plane: PlaneMesh = PlaneMesh.new()
	plane.size = Vector2(radius*2.+5.,width+2.6)
	foam.mesh = plane
	foam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	foam.position = Vector3(2.5,.016,0.)
	foam_material.shader = preload("res://shaders/mill/foam.gdshader")
	foam_material.render_priority = 2
	foam.material_override = foam_material
	foam.name = "Foam"
	add_child(foam)
	# Угол касания кончика лопасти. У брызг и пены общий материал и та же фаза.
	var contact: float = sqrt(radius*radius-AXLE*AXLE)
	foam_material.set_shader_parameter("contact",contact)
	foam_material.set_shader_parameter("entry",-PI*.5-acos(AXLE/radius))
	foam_material.set_shader_parameter("splash",preload("res://assets/fx/fx_water_splash_a.png"))
	foam_material.set_shader_parameter("speed",SPEED)
	foam_material.set_shader_parameter("offset",foam.position.x)
	# Несколько вееров у переднего края лопасти. Фаза задаётся в секундах от касания.
	_spray("Spray",Vector3(-contact,.35,extent.y+.04),1.72,0.)
	_spray("SprayAhead",Vector3(-contact-.29,.38,extent.y+.23),1.58,.09)
	_spray("SprayNear",Vector3(-contact-.06,.24,extent.y+.47),1.22,.21)
	_spray("SprayExit",Vector3(contact,.23,extent.y+.19),1.19,
			(PI-2.*asin(AXLE/radius))/SPEED)


func _spray(title: String, at: Vector3, size: float, delay: float) -> void:
	var spray: MeshInstance3D = MeshInstance3D.new()
	spray.name = title
	var sheet: QuadMesh = QuadMesh.new()
	sheet.size = Vector2.ONE*size
	spray.mesh = sheet
	spray.material_override = foam_material
	spray.set_instance_shader_parameter("delay",delay)
	spray.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	spray.position = at
	add_child(spray)


static func pivot(kit: Kit,title: String,at: Vector3) -> Node3D:
	kit.flush()
	var node: Node3D = Node3D.new()
	node.name = title
	node.position = at
	kit.owner_node.add_child(node)
	kit.parent = node
	return node


static func _ring(kit: Kit,p: Vector3,r: float,w: float,shade: float) -> void:
	for i: int in 40:
		var a: Vector3 = Vector3.RIGHT.rotated(Vector3.BACK,TAU*i/40.)
		var b: Vector3 = Vector3.RIGHT.rotated(Vector3.BACK,TAU*(i+1)/40.)
		kit.beam(p+a*r,p+b*r,w,"oak",shade)


static func gear(kit: Kit,center: Vector3) -> Node3D:
	var node: Node3D = pivot(kit,"CamGear",center)
	var z: Vector3 = Vector3.BACK
	kit.round_bar(-z*.18,z*2.52,.168,"oak",.86,.166,16)
	kit.round_bar(-z*.22,z*.16,.238,"oak",.53)
	_ring(kit,Vector3.ZERO,1.017,.18,1.13)
	_ring(kit,z*.09,1.006,.052,.23)
	for i: int in 8:
		var d: Vector3 = Vector3.RIGHT.rotated(z,TAU*i/8.)
		kit.beam(d*.13,d*1.02,.132)
	# Кулаки выступают из плоскости обода в сторону цевочного барабана.
	for i: int in CAMS:
		var d: Vector3 = Vector3.RIGHT.rotated(z,TAU*i/CAMS)
		kit.round_bar(d*CONTACT+z*.117,d*CONTACT-z*(OFFSET-.61),.065,"oak",1.48,.054,8)
		kit.round_bar(d*CONTACT+z*.115,d*CONTACT+z*.136,.05,"pine",.95,.05,8)
	kit.flush()
	kit.parent = kit.owner_node
	return node


static func pinion(kit: Kit,center: Vector3) -> Node3D:
	var node: Node3D = pivot(kit,"LanternPinion",center)
	kit.round_bar(Vector3.DOWN*.89,Vector3.UP*.7,.096)
	for y: float in [-.28,.28]:
		kit.round_bar(Vector3.UP*(y-.045),Vector3.UP*(y+.045),.749,"oak",1.42,.749,24)
	for i: int in PINS:
		var d: Vector3 = Vector3.RIGHT.rotated(Vector3.UP,TAU*(i+.5)/PINS)*(CONTACT*PINS/CAMS)
		kit.round_bar(d-Vector3.UP*.24,d+Vector3.UP*.24,.048,"pine",.87)
	kit.flush()
	kit.parent = kit.owner_node
	return node
