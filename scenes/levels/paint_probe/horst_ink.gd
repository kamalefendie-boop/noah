extends RefCounted
## Роспись получает фазы тех же срезов, что и каркас.
const Prop = preload("res://scenes/levels/camp/prop.gd")
const PROJECTOR = preload("res://shaders/paint_probe/horst.gdshader")
const COVER = preload("res://assets/paint_probe/horst/outside.jpg")
const ROOM = preload("res://assets/paint_probe/horst/inside.jpg")
var frames: Dictionary[MeshInstance3D,Material] = {}
var ink: Dictionary[MeshInstance3D,ShaderMaterial] = {}
var floor_disk := MeshInstance3D.new()


func setup(tent: Prop) -> void:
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
		if part.cast_shadow==GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY:
			continue
		var orig := part.material_override as ShaderMaterial
		var mat := ShaderMaterial.new()
		mat.shader = PROJECTOR
		mat.set_shader_parameter("cover",COVER)
		mat.set_shader_parameter("room",ROOM)
		mat.set_shader_parameter("anchor",tent.global_position)
		mat.set_shader_parameter("floor_layer",part==floor_disk)
		mat.set_shader_parameter("near_wall",orig!=null and orig.get_shader_parameter("near_wall")==true)
		mat.set_shader_parameter("radius",Prop.RADIUS)
		mat.set_shader_parameter("rim",Prop.RIM)
		mat.set_shader_parameter("inside",tent.inside_cut)
		mat.set_shader_parameter("outside",tent.screen_cut)
		tent.surfaces.append(mat)
		frames[part] = part.material_override
		ink[part] = mat
	set_painted(true)


func set_painted(value: bool) -> void:
	floor_disk.visible = value
	for part: MeshInstance3D in frames:
		part.material_override = ink[part] if value else frames[part]
