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
