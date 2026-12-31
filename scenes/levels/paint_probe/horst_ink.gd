extends RefCounted
## Роспись получает фазы тех же срезов, что и каркас.
const Prop = preload("res://scenes/levels/camp/prop.gd")
const PROJECTOR = preload("res://shaders/paint_probe/horst.gdshader")
const COVER = preload("res://assets/paint_probe/horst/outside.jpg")
const ROOM = preload("res://assets/paint_probe/horst/inside.jpg")
var frames: Dictionary[MeshInstance3D,Material] = {}
var ink: Dictionary[MeshInstance3D,ShaderMaterial] = {}
var awning_shadows: Array[MeshInstance3D] = []
var regalia: Node3D
var standard: Node3D
var screen := 0.
var floor_disk := MeshInstance3D.new()


func setup(tent: Prop) -> void:
	standard = tent.get_node("Standard")
	regalia = tent.get_node("Regalia")
	var disk := CylinderMesh.new()
	disk.height = .006
	disk.top_radius = 3.47
	disk.bottom_radius = 3.47
	disk.radial_segments = 96
	floor_disk.mesh = disk
	floor_disk.position.y = .007
	floor_disk.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	tent.add_child(floor_disk)
	for part: MeshInstance3D in tent.find_children("*","MeshInstance3D",true,false):
		if part.get_parent()==standard:
			continue
		if part.cast_shadow==GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY:
			if part.get_parent().get_parent().name=="Awning":
				awning_shadows.append(part)
			continue
		var orig := part.material_override as ShaderMaterial
		var mat := ShaderMaterial.new()
		mat.shader = PROJECTOR
		if part.mesh is QuadMesh and orig!=null and orig.shader==preload("res://scenes/levels/camp/print.gdshader"):
			mat.set_shader_parameter("stencil",true)
			mat.set_shader_parameter("sheet",orig.get_shader_parameter("sheet"))
			mat.set_shader_parameter("cell",orig.get_shader_parameter("cell"))
		mat.set_shader_parameter("awning",part.get_parent().name=="Awning")
		mat.set_shader_parameter("regalia",part.get_parent().name=="Regalia")
		mat.set_shader_parameter("cover",COVER)
		mat.set_shader_parameter("room",ROOM)
		mat.set_shader_parameter("weave",preload("res://assets/camp/items.png"))
		var rug := Prop.TABLE_RUG
		mat.set_shader_parameter("rug_bounds",Vector4(rug.position.x,rug.position.y,rug.size.x,rug.size.y))
		mat.set_shader_parameter("anchor",tent.global_position)
		mat.set_shader_parameter("floor_layer",part==floor_disk)
		mat.set_shader_parameter("near_wall",orig!=null and orig.get_shader_parameter("near_wall")==true)
		mat.set_shader_parameter("radius",.43)
		mat.set_shader_parameter("rim",Prop.RIM)
		mat.set_shader_parameter("inside",tent.inside_cut)
		mat.set_shader_parameter("outside",tent.screen_cut)
		frames[part] = part.material_override
		ink[part] = mat
	set_painted(true)


func set_painted(value: bool) -> void:
	floor_disk.visible = value
	regalia.visible = value
	standard.visible = value and ink[floor_disk].get_shader_parameter("inside")<.5
	for shadow: MeshInstance3D in awning_shadows:
		shadow.visible = !value or ink[floor_disk].get_shader_parameter("inside")>.5
	for part: MeshInstance3D in frames:
		part.material_override = ink[part] if value else frames[part]


# У шатра круглый карниз. Общий прямоугольник с запасом 2 м даёт
# ложный вырез сбоку. Проверяем след героя на плоскости камеры.
func sync(tent: Prop, point: Vector3, cam: Camera3D, delta: float) -> void:
	var p := point-tent.global_position
	var side := absf(p.dot(cam.global_basis.x))
	var away := -p.dot(cam.global_basis.z.slide(Vector3.UP).normalized())
	var pad := minf(.07, 4.*cam.size/maxf(1.,cam.get_viewport().get_visible_rect().size.y))
	# Полуширина плеч 28 см. Ближняя к центру точка силуэта.
	var x := maxf(0.,side-.28-pad)
	var hit := false
	if away>0. and x<3.53 and not tent.contains(point):
		var back := sqrt(3.53*3.53-x*x)
		var up := cam.global_basis.y
		var horizon := Vector3(up.x,0.,up.z).length()
		# При угле 50° задняя кромка карниза выше ската в проекции.
		hit = (away-back)*horizon <= 2.35*up.y+pad
	var prev := screen
	screen = move_toward(screen,float(hit),delta/Prop.TIME)
	var first: ShaderMaterial = ink[floor_disk]
	if prev==0. and screen==0. and first.get_shader_parameter("inside")==tent.inside_cut:
		return
	standard.visible = floor_disk.visible and tent.inside_cut<.5
	for shadow: MeshInstance3D in awning_shadows:
		shadow.visible = !floor_disk.visible or tent.inside_cut>.5
	for mat: ShaderMaterial in ink.values():
		mat.set_shader_parameter("inside",tent.inside_cut)
		mat.set_shader_parameter("actor",point+Vector3.UP*.85)
		mat.set_shader_parameter("outside",screen)
