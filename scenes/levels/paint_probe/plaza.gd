extends "res://scenes/levels/camp_test.gd"
## Роспись лагеря. Клавиша J переключает оба слоя.
const FordInk = preload("res://scenes/levels/paint_probe/ford_ink.gd")
const WagonInk = preload("res://scenes/levels/paint_probe/wagon_ink.gd")
const EdgeInk = preload("res://scenes/levels/paint_probe/edge_ink.gd")
const WOODLAND = preload("res://assets/paint_probe/edge/woodland.jpg")
const GROVE = preload("res://assets/paint_probe/edge/grove.jpg")
const LINK = preload("res://assets/paint_probe/edge/link.jpg")
const RIDGE = preload("res://assets/paint_probe/edge/ridge.jpg")
const HorstInk = preload("res://scenes/levels/paint_probe/horst_ink.gd")
const HILL: Texture2D = preload("res://assets/paint_probe/horst/land_horst.jpg")
const SquadInk = preload("res://scenes/levels/paint_probe/squad_ink.gd")
const BRUSH := preload("res://assets/paint_probe/ford/brush.jpg")
const MEADOW := preload("res://assets/paint_probe/ford/meadow.jpg")
const VERGE := preload("res://assets/paint_probe/ford/verge.jpg")
const VERGE_CENTER := Vector2(84.95,113.95)
const FORD := preload("res://assets/paint_probe/convoy/ford.jpg")
const ROAD := preload("res://assets/paint_probe/convoy/road.jpg")
const NORTH: Texture2D = preload("res://assets/paint_probe/squad/land_north.jpg")
const SOUTH: Texture2D = preload("res://assets/paint_probe/squad/land_south.jpg")
const EAST: Texture2D = preload("res://assets/paint_probe/squad/land_east.jpg")
const MillInk = preload("res://scenes/levels/paint_probe/mill_ink.gd")
const BANK: Texture2D = preload("res://assets/paint_probe/bank.jpg")
const OVERLAP: float = 768.
const Hearth = preload("res://scenes/levels/paint_probe/hearth.gd")
const Horst = preload("res://scenes/levels/paint_probe/horst.gd")
const PROJECTOR: Shader = preload("res://shaders/paint_probe/plaza.gdshader")
const CENTER: Vector3 = Vector3(68.5,0,88.1)
const SOIL: Texture2D = preload("res://assets/paint_probe/plaza.jpg")
const SCORCH: Texture2D = preload("res://assets/paint_probe/scorch.png")
const HEARTHS: Texture2D = preload("res://assets/paint_probe/plate0.png")
const SUPPLIES: Texture2D = preload("res://assets/paint_probe/plate1.png")
const PAINTED_BLOCK := Vector3(.94, 0, .68)
const MARKS: Dictionary[String,Vector2] = {
	"big_fire":Vector2(532,530),"small_fire":Vector2(1245,542),
	"weapon_rack":Vector2(465,655),"woodpile":Vector2(1110,505)}
var ford_ink := FordInk.new()
var wagon_ink := WagonInk.new()
var edge_ink := EdgeInk.new()
var horst_ink := HorstInk.new()
var squad_ink: SquadInk = SquadInk.new()
var mill_ink: MillInk = MillInk.new()
var ground_plate: MeshInstance3D
var frames: Dictionary[MeshInstance3D,Material] = {}
var ink: Dictionary[MeshInstance3D,ShaderMaterial] = {}
var painted: bool = true
const SOIL_RECT := Rect2(40.,68.,64.,36.)
const SOIL_PPM := 24


## Проекция росписи совпадает с ракурсом атласа леса.
func _camp_view() -> Vector3:
	return preload("res://scenes/levels/forest/atlas.gd").VIEW


func _start() -> void:
	super()
	Hearth.new().rebuild(objects)
	mill_ink.setup(objects)
	squad_ink.setup(objects)
	Horst.new().furnish(pavilion,fire)
	horst_ink.setup(pavilion)
	edge_ink.setup(objects)
	wagon_ink.setup(objects)
	ford_ink.setup(objects)
	ground_plate = MeshInstance3D.new()
	var plane: PlaneMesh = PlaneMesh.new()
	plane.size = Vector2(100.,100.)
	ground_plate.mesh = plane
	ground_plate.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	ground_plate.position = CENTER+Vector3.UP*.004
	add_child(ground_plate)
	_underlay()
	var land: ShaderMaterial = _project(SOIL,ground_plate.position,SOIL.get_size()*.5)
	land.set_shader_parameter("floor_layer",true)
	# Под фигурой у брода усиливаем только тень, реально отбрасываемую на землю.
	var suspension := ford_ink.tree.pivot.global_position
	land.set_shader_parameter("verge_map",VERGE)
	land.set_shader_parameter("verge_center",VERGE_CENTER)
	land.set_shader_parameter("oak_shade",Vector2(suspension.x,suspension.z))
	land.set_shader_parameter("biomes",preload("res://assets/ground/weights0_pad.png"))
	land.set_shader_parameter("land_pad",Ground.PAD)
	land.set_shader_parameter("land_extent",Ground.EXTENT)
	land.set_shader_parameter("bank",BANK)
	land.set_shader_parameter("hill",HILL)
	land.set_shader_parameter("woodland",WOODLAND)
	land.set_shader_parameter("grove",GROVE)
	land.set_shader_parameter("link",LINK)
	land.set_shader_parameter("ridge",RIDGE)
	land.set_shader_parameter("north",NORTH)
	land.set_shader_parameter("south",SOUTH)
	land.set_shader_parameter("east",EAST)
	land.set_shader_parameter("ford",FORD)
	land.set_shader_parameter("road",ROAD)
	land.set_shader_parameter("brush",BRUSH)
	land.set_shader_parameter("meadow",MEADOW)
	land.set_shader_parameter("overlap",OVERLAP)
	land.set_shader_parameter("scorch",SCORCH)
	for key: String in ["big_fire","small_fire"]:
		var pos: Vector3 = objects[key].global_position
		land.set_shader_parameter(key,Vector2(pos.x,pos.z))
	land.set_shader_parameter("wear_map",ImageTexture.create_from_image(_wear_map()))
	land.set_shader_parameter("wear_rect",Vector4(SOIL_RECT.position.x,SOIL_RECT.position.y,SOIL_RECT.size.x,SOIL_RECT.size.y))
	ground_plate.material_override = land
	for key: String in MARKS:
		var source: Texture2D = HEARTHS if key.ends_with("_fire") else SUPPLIES
		var obj: Node3D = objects[key]
		for part: MeshInstance3D in obj.find_children("*","MeshInstance3D",true,false):
			if part.cast_shadow==GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY:
				continue
			var mat: ShaderMaterial = _project(source,obj.global_position,MARKS[key])
			if key == "woodpile":
				# Топор и колода с щепой должны совпадать во всех слоях проекции.
				var block := part.has_meta(&"wood_part")
				var offset := Prop.CHOPPING_BLOCK if block else Prop.LOG_OFFSET
				mat.set_shader_parameter("anchor", obj.global_position + offset)
				mat.set_shader_parameter("wood_layer", 2 if block else 1)
				if block:
					mat.set_shader_parameter("painted_block", PAINTED_BLOCK)
			mat.set_shader_parameter("cutout",part.mesh is QuadMesh or key == "woodpile")
			if part.name.begins_with("rubble"):
				mat.set_shader_parameter("ring",.94 if key=="big_fire" else .51)
			if key=="small_fire" and part.name.begins_with("iron"):
				mat.set_shader_parameter("spit",true)
			if key=="weapon_rack":
				mat.set_shader_parameter("rack",true)
				mat.set_shader_parameter("metal",part.name.begins_with("iron"))
			frames[part] = part.material_override
			ink[part] = mat
	set_painted(true)
	inspect(Vector2(68.1,87.55),11.)


## Один лист на лагерь. Каналы — утоптанный грунт, пепел, вмятины и потёртые волокна.
## Маленькие пятна наносим при загрузке, без перебора построек в каждом пикселе.
static func _dab(image: Image, center: Vector2, axis: Vector2, radii: Vector2, channel: int, depth: float) -> void:
	var p := (center-SOIL_RECT.position)*SOIL_PPM-Vector2(.5,.5)
	var across := axis.orthogonal()
	var r := radii*SOIL_PPM
	var half := axis.abs()*r.x+across.abs()*r.y
	var u := axis/r.x
	var v := across/r.y
	for y: int in range(maxi(0,floori(p.y-half.y)),mini(image.get_height(),ceili(p.y+half.y)+1)):
		for x: int in range(maxi(0,floori(p.x-half.x)),mini(image.get_width(),ceili(p.x+half.x)+1)):
			var d := Vector2(x,y)-p
			var a := d.dot(u)
			var b := d.dot(v)
			var weight := 1.-a*a-b*b
			if weight>0.:
				var old := image.get_pixel(x,y)
				old[channel] = maxf(old[channel],weight*depth)
				image.set_pixel(x,y,old)


static func _scuff(image: Image, center: Vector2, axis: Vector2, strength: float) -> void:
	_dab(image,center,axis,Vector2(.22,.092),3,strength*.68)
	_dab(image,center-axis*.085,axis,Vector2(.063,.057),2,strength)
	_dab(image,center+axis*.072,axis,Vector2(.104,.068),2,strength*.63)


func _wear_map() -> Image:
	var img := Image.create_empty(int(SOIL_RECT.size.x)*SOIL_PPM,int(SOIL_RECT.size.y)*SOIL_PPM,false,Image.FORMAT_RGBA8)
	img.fill(Color(0,0,0,0))
	for tent: Shell in tents:
		if not tent.visible:
			continue
		var forward := Vector2(tent.basis.x.x,tent.basis.x.z)*tent.door
		var at := Vector2(tent.position.x,tent.position.z)+forward*tent.half_length
		_dab(img,at+forward*.63,forward,Vector2(1.66,.76),0,.93)
		for j: int in 5:
			var angle := at.x*.8+at.y*2.1+j*1.74
			var step := at+forward*(.11+.32*j)+forward.orthogonal()*(.28*sin(angle))
			_scuff(img,step,forward.rotated(.39*cos(angle)),.62+.35*sin(angle))
	for key: String in ["big_fire","small_fire"]:
		var pos := objects[key].position
		var at := Vector2(pos.x,pos.z)
		var size := 1. if key=="big_fire" else .57
		for i: int in 9:
			var axis := Vector2.from_angle(i*2.4)
			_dab(img,at+axis*size*(.98+.17*sin(i*7.)),axis,Vector2(.58,.27)*size,1,.52+.26*cos(i*5.))
		if key=="big_fire":
			for angle: float in Hearth.BENCH_ANGLES:
				var radial := Vector2.from_angle(angle)
				var axis := radial.orthogonal()
				var bench := at+radial*Hearth.BENCH_DISTANCE
				_dab(img,bench,axis,Vector2(1.12,.33),2,.88)
				_dab(img,bench-radial*.46,axis,Vector2(1.33,.54),0,.89)
				for side: float in [-1.,1.]:
					_dab(img,bench+axis*side*.72,axis,Vector2(.30,.24),2,1.)
					_scuff(img,bench+axis*side*.31-radial*.53,-radial.rotated(.28*side+angle*.04),.94)
	for i: int in range(1,6):
		var cart := objects["cart_%d"%i]
		var axis := Vector2(cart.basis.x.x,cart.basis.x.z)
		var rear := Vector2(cart.position.x,cart.position.z)-axis*1.22
		for side: float in [-1.,1.]:
			# У ремонтируемой телеги одно заднее колесо снято.
			if i==5 and side>0.:
				continue
			var rut := rear-axis.orthogonal()*side*.79
			for j: int in 6:
				var d := float(j)*.46
				var point := rut-axis*d+axis.orthogonal()*(.023*d*d*sin(i*1.8))
				_dab(img,point,axis,Vector2(.52,.20),0,.7-.08*j)
				_dab(img,point,axis,Vector2(.41,.077),2,.98-.13*j)
	return img


# Старая солома и прочие плоские накладки остаются над базовым полом,
# но под росписью. При переключении J они снова видны.
func _underlay() -> void:
	var details: MultiMeshInstance3D = $Floor/Details
	var patches: MultiMesh = details.multimesh
	for i: int in patches.instance_count:
		var t: Transform3D = patches.get_instance_transform(i)
		var height: float = _patch_height(t.origin)
		if height!=t.origin.y:
			t.origin.y = height
			patches.set_instance_transform(i,t)


func _patch_height(pos: Vector3) -> float:
	var half: Vector2 = SOIL.get_size()*.5/160.
	var p: Vector3 = pos-CENTER
	var x: float = (p.x-p.z)*.707106781
	var west: float = half.x+(BANK.get_width()-OVERLAP)/160.
	var y: float = absf(p.x+p.z)*.54167522
	var bank: bool = x> -west and x<half.x and y<half.y
	var squad: bool = x>= -half.x and x<half.x+(EAST.get_width()-384.)/160. and y<EAST.get_height()*.5/160.
	var hill: bool = x> -west and x< -west+HILL.get_width()/160. and (p.x+p.z)*.54167522< -6.4 and y<17.6
	var ridge: bool = x> -4.8 and x<26.4 and (p.x+p.z)*.54167522< -11.2 and y<17.6
	var trees: bool = x> -19.2 and x<12. and (p.x+p.z)*.54167522< -16. and y<22.4
	var convoy: bool = x>= -12. and x<26.4 and (p.x+p.z)*.54167522>=11.2 and y<11.2+ROAD.get_height()/160.
	var outer: bool = x>=24. and x<33.6 and (p.x+p.z)*.54167522>= -12.8 and y<27.2
	var below_oak := pos.z>111.7 and pos.z<117.7 and pos.x>80. and pos.x<88.
	if below_oak or bank or squad or hill or ridge or trees or convoy or outer:
		return ground_plate.position.y*.5
	return pos.y


func _project(tex: Texture2D, anchor: Vector3, center: Vector2) -> ShaderMaterial:
	var mat: ShaderMaterial = ShaderMaterial.new()
	mat.shader = PROJECTOR
	mat.set_shader_parameter("paint",tex)
	mat.set_shader_parameter("anchor",anchor)
	mat.set_shader_parameter("center_px",center)
	mat.set_shader_parameter("extent_px",tex.get_size())
	return mat


func set_painted(value: bool) -> void:
	painted = value
	ford_ink.set_painted(value)
	edge_ink.set_painted(value)
	wagon_ink.set_painted(value)
	wagon_ink.sync(actor.global_position)
	horst_ink.set_painted(value)
	mill_ink.set_painted(value)
	squad_ink.set_painted(value)
	ground_plate.visible = value
	for part: MeshInstance3D in frames:
		part.material_override = ink[part] if value else frames[part]


func _update_view(delta: float) -> void:
	super(delta)
	squad_ink.sync()
	if horst_ink.floor_disk.is_inside_tree():
		horst_ink.sync(pavilion,actor.global_position,floor_view.camera,delta)
	ford_ink.sync(actor.global_position)
	wagon_ink.sync(actor.global_position)


func _unhandled_input(event: InputEvent) -> void:
	super(event)
	if event is InputEventKey and event.pressed and not event.echo and event.physical_keycode==KEY_J:
		set_painted(not painted)
