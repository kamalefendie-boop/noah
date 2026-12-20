extends RefCounted

const FordTree = preload("res://scenes/levels/paint_probe/ford_tree.gd")
const INK := preload("res://shaders/paint_probe/ford.gdshader")
const WORK := preload("res://assets/paint_probe/ford/work.jpg")
const OAK := preload("res://assets/paint_probe/ford/tree.jpg")
const AT := {"hitching_rail":Vector2(377,423),"laundry":Vector2(1158,419),"latrine":Vector2(795,810)}
var tree: FordTree
var frames: Dictionary[MeshInstance3D,Material] = {}
var ink: Dictionary[MeshInstance3D,ShaderMaterial] = {}
var decals: Array[MeshInstance3D] = []
var clothes: Dictionary[MeshInstance3D,Array] = {}
var canopy: Array[ShaderMaterial] = []


func setup(objects: Dictionary) -> void:
	for key: String in AT:
		var obj: Node3D = objects[key]
		for part: MeshInstance3D in obj.find_children("*","MeshInstance3D",false,false):
			if part.mesh is QuadMesh and part.rotation.x< -1.:
				decals.append(part)
				continue
			_register(part,WORK,AT[key],part.transform)
	tree = objects.hanging_tree as FordTree
	for part: MeshInstance3D in tree.find_children("*","MeshInstance3D",true,false):
		if part.cast_shadow==GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY:
			continue
		if tree.figure.is_ancestor_of(part):
			# В новой модели кисти вынесены на вторую поверхность со своей развёрткой.
			clothes[part] = []
			for i: int in part.mesh.get_surface_count():
				var source := part.get_active_material(i) as StandardMaterial3D
				var cloth := ShaderMaterial.new()
				cloth.shader = INK
				cloth.set_shader_parameter("ink",source.albedo_texture)
				cloth.set_shader_parameter("tree",true)
				cloth.set_shader_parameter("figure",true)
				clothes[part].append(cloth)
				canopy.append(cloth)
			continue
		var rest := tree.global_transform.affine_inverse()*part.global_transform
		if tree.pivot.is_ancestor_of(part):
			rest.origin.x += FordTree.FIGURE-FordTree.HOOK.x
		var centre := OAK.get_size()*.5+Vector2(FordTree.SHIFT,FordTree.LIFT)*160.
		_register(part,OAK,centre,Transform3D(FordTree.AXES,Vector3.ZERO)*rest)
		ink[part].set_shader_parameter("suspended",tree.pivot.is_ancestor_of(part))
		if tree.tips.is_ancestor_of(part):
			ink[part].set_shader_parameter("twig",true)
			ink[part].set_shader_parameter("leaf",part.name.begins_with("olive"))
		canopy.append(ink[part])


func _register(part: MeshInstance3D, art: Texture2D, centre: Vector2, rest: Transform3D) -> void:
	var mat := ShaderMaterial.new()
	mat.shader = INK
	mat.set_shader_parameter("ink",art)
	mat.set_shader_parameter("rest",rest)
	mat.set_shader_parameter("center_px",centre)
	mat.set_shader_parameter("tree",art==OAK)
	if part.mesh is QuadMesh:
		var stamp := part.material_override as ShaderMaterial
		mat.set_shader_parameter("stencil",true)
		mat.set_shader_parameter("sheet",stamp.get_shader_parameter("sheet"))
		mat.set_shader_parameter("cell",stamp.get_shader_parameter("cell"))
	frames[part] = part.material_override
	ink[part] = mat


func set_painted(value: bool) -> void:
	for part: MeshInstance3D in frames:
		part.material_override = ink[part] if value else frames[part]
	for part: MeshInstance3D in clothes:
		for i: int in clothes[part].size():
			part.set_surface_override_material(i,clothes[part][i] if value else null)
	for decal: MeshInstance3D in decals:
		decal.visible = !value


func sync(point: Vector3) -> void:
	if tree==null:
		return
	for mat: ShaderMaterial in canopy:
		mat.set_shader_parameter("actor",point+Vector3.UP*.85)
		mat.set_shader_parameter("cut",tree.screen_cut)
