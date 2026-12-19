extends "res://scenes/levels/camp_test.gd"
## Первый участок росписи лагеря. Клавиша J переключает оба слоя.
const Hearth = preload("res://scenes/levels/paint_probe/hearth.gd")
const Horst = preload("res://scenes/levels/paint_probe/horst.gd")
const PROJECTOR: Shader = preload("res://shaders/paint_probe/plaza.gdshader")
const CENTER: Vector3 = Vector3(68.5,0,88.1)
const SOIL: Texture2D = preload("res://assets/paint_probe/plaza.jpg")
const SCORCH: Texture2D = preload("res://assets/paint_probe/scorch.png")
const HEARTHS: Texture2D = preload("res://assets/paint_probe/plate0.png")
const SUPPLIES: Texture2D = preload("res://assets/paint_probe/plate1.png")
const MARKS: Dictionary[String,Vector2] = {
	"big_fire":Vector2(532,530),"small_fire":Vector2(1245,542),
	"weapon_rack":Vector2(465,655),"woodpile":Vector2(1110,505)}
var ground_plate: MeshInstance3D
var frames: Dictionary[MeshInstance3D,Material] = {}
var ink: Dictionary[MeshInstance3D,ShaderMaterial] = {}
var painted: bool = true


func _start() -> void:
	super()
	Hearth.new().rebuild(objects)
	Horst.new().furnish(pavilion,fire)
	ground_plate = MeshInstance3D.new()
	var plane: PlaneMesh = PlaneMesh.new()
	plane.size = Vector2(34.,34.)
	ground_plate.mesh = plane
	ground_plate.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	ground_plate.position = CENTER+Vector3.UP*.004
	add_child(ground_plate)
	var land: ShaderMaterial = _project(SOIL,ground_plate.position,SOIL.get_size()*.5)
	land.set_shader_parameter("floor_layer",true)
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
			mat.set_shader_parameter("cutout",part.mesh is QuadMesh)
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
	ground_plate.visible = value
	for part: MeshInstance3D in frames:
		part.material_override = ink[part] if value else frames[part]


func _unhandled_input(event: InputEvent) -> void:
	super(event)
	if event is InputEventKey and event.pressed and not event.echo and event.physical_keycode==KEY_J:
		set_painted(not painted)
