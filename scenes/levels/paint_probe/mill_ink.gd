extends RefCounted
## Неподвижные части снимаются в мире, четыре оси привода — на отдельном листе.
const Cut = preload("res://scenes/levels/mill/building_cutaway.gd")
const Mill = preload("res://scenes/levels/mill/mill.gd")
const Wheel = preload("res://scenes/levels/mill/wheel.gd")
const Larder = preload("res://scenes/levels/larder.gd")
const PROJECTOR: Shader = preload("res://shaders/paint_probe/mill_ink.gdshader")
const ART_DIR: String = "res://assets/paint_probe/"
const CENTER: Vector3 = Vector3(68.5,0,88.1)
var frames: Dictionary[MeshInstance3D,Material] = {}
var ink: Dictionary[MeshInstance3D,ShaderMaterial] = {}


func setup(objects: Dictionary) -> void:
	var mill: Mill = objects.mill as Mill
	var kitchen: Cut = objects.kitchen as Cut
	var wheel: Wheel = objects.mill_wheel as Wheel
	_building(mill,"mill",Vector2(4144,1848))
	_building(kitchen,"kitchen",Vector2(2608,288))
	# После росписи: у припасов своя краска, проекция их не трогает.
	var larder: Larder = Larder.new()
	larder.name = "Larder"
	kitchen.add_child(larder)
	larder.furnish()
	var drive: Texture2D = load(ART_DIR+"mill_drive.jpg") as Texture2D
	_project(wheel,wheel.rotor,drive,Vector2(400,512))
	_project(mill,mill.gear,drive,Vector2(1130,230))
	_project(mill,mill.pinion,drive,Vector2(995,805))
	_project(mill,mill.runner,drive,Vector2(1330,805))
	set_painted(true)


func _building(building: Cut, key: String, center: Vector2) -> void:
	var shell: Texture2D = load(ART_DIR+key+"_shell.jpg") as Texture2D
	var room: Texture2D = load(ART_DIR+key+"_inside.jpg") as Texture2D
	_project(building,building,shell,center,room)


func _project(building: Cut, parent: Node3D, sheet: Texture2D, center: Vector2, room: Texture2D = null) -> void:
	# Kit кладёт меши прямо под ось или постройку. Вложенные FullShadow остаются как есть.
	for child: Node in parent.get_children():
		if not child is MeshInstance3D:
			continue
		var part: MeshInstance3D = child as MeshInstance3D
		var mat: ShaderMaterial = ShaderMaterial.new()
		mat.shader = PROJECTOR
		mat.set_shader_parameter("paint",sheet)
		if room==null:
			mat.set_shader_parameter("depth_map",load(ART_DIR+"mill_depth.png"))
			mat.set_shader_parameter("room",load(ART_DIR+"mill_shell.jpg"))
		else:
			mat.set_shader_parameter("room",room)
		mat.set_shader_parameter("moving",room==null)
		mat.set_shader_parameter("mill",building is Mill or building is Wheel)
		if building is Wheel:
			mat.set_shader_parameter("wheel_radius",(building as Wheel).radius)
		elif not building is Mill:
			mat.set_shader_parameter("canopy",part.name.begins_with("pine") or part.name.begins_with("boards"))
		mat.set_shader_parameter("anchor",CENTER if room!=null else Vector3.ZERO)
		mat.set_shader_parameter("center_px",center)
		mat.set_shader_parameter("extent_px",sheet.get_size())
		mat.set_shader_parameter("radius",Cut.RADIUS)
		mat.set_shader_parameter("rim",Cut.RIM)
		mat.set_shader_parameter("inside",building.inside_cut)
		mat.set_shader_parameter("outside",building.screen_cut)
		if building.screen_cut>0.:
			mat.set_shader_parameter("actor",building.surfaces[0].get_shader_parameter("actor"))
		mat.set_shader_parameter("sunlit",(part.layers & 1)!=0)
		if part.material_override is StandardMaterial3D:
			_picture(mat,part.material_override as StandardMaterial3D)
		else:
			var base: ShaderMaterial = part.material_override as ShaderMaterial
			mat.set_shader_parameter("near_wall",base.get_shader_parameter("near_wall"))
			mat.set_shader_parameter("river_wheel",base.get_shader_parameter("river_wheel"))
		# follow обновляет оба набора даже при выключенной росписи.
		building.surfaces.append(mat)
		frames[part] = part.material_override
		ink[part] = mat


func _picture(mat: ShaderMaterial, base: StandardMaterial3D) -> void:
	# В JPG нет альфы. Утварь и мешки сохраняют контур своего фрагмента props.png.
	var offset: Vector3 = base.uv1_offset
	var scale: Vector3 = base.uv1_scale
	mat.set_shader_parameter("mask",base.albedo_texture)
	mat.set_shader_parameter("mask_rect",Vector4(offset.x,offset.y,scale.x,scale.y))
	mat.set_shader_parameter("threshold",base.alpha_scissor_threshold)
	mat.set_shader_parameter("face_camera",base.billboard_mode==BaseMaterial3D.BILLBOARD_ENABLED)


func set_painted(enabled: bool) -> void:
	for part: MeshInstance3D in frames:
		part.material_override = ink[part] if enabled else frames[part]
