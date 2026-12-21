extends SkeletonModifier3D
## Добавка только к стойке. Взгляд остаётся в пределах ограничителя общей позы.
var config: Dictionary
var player: AnimationPlayer
static var rows: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://four/profiles.json"))

static func install(fig: PersonFigure, key: String) -> bool:
	const Company = preload("res://company/style.gd")
	var custom: bool = key=="agnes_2" or Company.rows.has(key)
	if (not custom and not rows.has(key)) or fig.skeleton.has_node("IndividualPose"):
		return false
	if Company.rows.has(key) and not Company.apply(fig,key):
		return false
	if key=="agnes_2" and not preload("res://agnes/look.gd").apply(fig):
		return false
	var pose: SkeletonModifier3D = load("res://four/style.gd").new()
	pose.name = "IndividualPose"
	pose.config = preload("res://agnes/look.gd").pose if key=="agnes_2" else Company.rows.get(key,rows.get(key,{}))
	pose.player = fig.model.get_node("PersonAnim")
	fig.skeleton.add_child(pose)
	if custom:
		return true
	for part: MeshInstance3D in fig.model.find_children("*","MeshInstance3D",true,false):
		if part.skin == null or part.mesh == null:
			continue
		for i: int in part.mesh.get_surface_count():
			var mat: ShaderMaterial = part.get_active_material(i) as ShaderMaterial
			if mat == null or mat.shader != preload("res://ensemble/cast.gdshader"):
				continue
			var pigment: Texture2D = mat.get_shader_parameter("pigment")
			var zones: Texture2D = load("res://four/%s_%d.res"%[key,i])
			mat.shader = preload("res://four/figure.gdshader")
			mat.set_shader_parameter("pigment",pigment)
			mat.set_shader_parameter("regions",zones)
			mat.set_shader_parameter("profile",int(pose.config.profile))
			mat.set_shader_parameter("hands",i==1)
			for param: String in ["skin","cloth","ink"]:
				mat.set_shader_parameter(param,pose.config[param])
	return true

func _process_modification_with_delta(_delta: float) -> void:
	if player.assigned_animation != "idle":
		return
	var sk: Skeleton3D = get_skeleton()
	var index: int = sk.find_bone("Head")
	var xf: Transform3D = sk.get_bone_global_pose(index)
	xf.basis = Basis(Vector3.UP,deg_to_rad(config.turn))*xf.basis
	sk.set_bone_global_pose(index,xf)
