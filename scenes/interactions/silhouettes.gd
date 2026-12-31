extends TextureRect
## В отдельный мир передаются только ссылки на уже загруженные меши и скелеты.
## Материалы, слои, тени и наведение основной сцены не затрагиваются.
var _mask: SubViewport
var _eye: Camera3D
var _styles: Array[StandardMaterial3D] = []
var _masks: Dictionary[int, ShaderMaterial] = {}
var _rings: Dictionary[int, ArrayMesh] = {}
var _copies: Dictionary = {}
var _used: Dictionary = {}


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	if DisplayServer.get_name() == "headless":
		return
	_mask = SubViewport.new()
	_mask.world_3d = World3D.new()
	_mask.transparent_bg = true
	_mask.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child(_mask)
	_eye = Camera3D.new()
	_mask.add_child(_eye)
	texture = _mask.get_texture()
	var edge := ShaderMaterial.new()
	edge.shader = preload("edge.gdshader")
	material = edge
	for tint: Color in [Color.RED, Color.GREEN, Color.BLUE, Color.WHITE, Color(1., .32, 0.)]:
		var mat := StandardMaterial3D.new()
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.albedo_color = tint
		mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		_styles.append(mat)


func begin(cam: Camera3D) -> void:
	_used.clear()
	if not _mask or not cam:
		return
	size = get_viewport_rect().size
	var pixels := Vector2i(size)
	if _mask.size != pixels:
		_mask.size = pixels
	_eye.keep_aspect = cam.keep_aspect
	_eye.set_orthogonal(cam.size, cam.near, cam.far)
	_eye.global_transform = cam.get_camera_transform()


## Только вертикальные детали стойки. Без маски росписи за ними
## проступают кромки перекладины и древка, а по краю виден прямоугольник.
static func painted_flag(part: MeshInstance3D) -> bool:
	var ink := part.material_override as ShaderMaterial
	return part.mesh is QuadMesh and ink != null and ink.shader == preload("res://shaders/paint_probe/plaza.gdshader") \
			and ink.get_shader_parameter("rack") == true and ink.get_shader_parameter("cutout") == true


## Общий внешний контур камней. Проекция вдоль взгляда сохраняет
## неровности кладки при любом увеличении. В основную сцену меш не попадает.
static func hearth_surface(mesh: Mesh, ray: Vector3) -> ArrayMesh:
	var points := PackedVector2Array()
	for i: int in mesh.get_surface_count():
		var verts: PackedVector3Array = mesh.surface_get_arrays(i)[Mesh.ARRAY_VERTEX]
		for v: Vector3 in verts:
			var ground := v - ray * (v.y / ray.y)
			points.append(Vector2(ground.x,ground.z))
	var hull := Geometry2D.convex_hull(points)
	if hull.size() < 4:
		return null
	# Смягчаем длинные хорды между отдельными камнями.
	var outline := PackedVector2Array()
	for i: int in hull.size() - 1:
		outline.append(hull[i].lerp(hull[i+1],.25))
		outline.append(hull[i].lerp(hull[i+1],.75))
	outline.append(outline[0])
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	var a := Vector3(outline[0].x,0.,outline[0].y)
	for i: int in range(1,outline.size()-2):
		surface.add_vertex(a)
		surface.add_vertex(Vector3(outline[i].x,0.,outline[i].y))
		surface.add_vertex(Vector3(outline[i+1].x,0.,outline[i+1].y))
	return surface.commit()


func trace(part: MeshInstance3D, style: int, hearth: bool) -> void:
	if not _mask or part.mesh == null or not part.is_visible_in_tree() or part.layers == 0:
		return
	if part.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY or part.transparency > .65:
		return
	var key := part.get_instance_id()
	var rid: RID
	if not _copies.has(key):
		var mesh := part.mesh
		if hearth and part.name.begins_with("rubble"):
			var ray := part.global_basis.inverse() * _eye.global_basis.z
			if absf(ray.y) > .01:
				var ring := hearth_surface(mesh, ray)
				if ring != null:
					_rings[key] = ring
					mesh = ring
		rid = RenderingServer.instance_create2(mesh.get_rid(), _mask.world_3d.scenario)
		RenderingServer.instance_geometry_set_cast_shadows_setting(rid, RenderingServer.SHADOW_CASTING_SETTING_OFF)
		_copies[key] = rid
		var skin := part.get_skin_reference()
		if skin:
			RenderingServer.instance_attach_skeleton(rid, skin.get_skeleton())
	else:
		rid = _copies[key]
	var mask: Material = _styles[style]
	if part.mesh is QuadMesh and painted_flag(part):
		if not _masks.has(key):
			var layer := ShaderMaterial.new()
			layer.shader = preload("hearth_mask.gdshader")
			for param: String in ["paint","anchor","center_px","extent_px"]:
				layer.set_shader_parameter(param,(part.material_override as ShaderMaterial).get_shader_parameter(param))
			_masks[key] = layer
		_masks[key].set_shader_parameter("tint",_styles[style].albedo_color)
		mask = _masks[key]
	RenderingServer.instance_geometry_set_material_override(rid, mask.get_rid())
	RenderingServer.instance_set_transform(rid, part.global_transform)
	_used[key] = true


func finish() -> void:
	for key: int in _copies.keys():
		if not _used.has(key):
			RenderingServer.free_rid(_copies[key])
			_copies.erase(key)
			_rings.erase(key)
			_masks.erase(key)
	visible = not _used.is_empty()
	if _mask:
		_mask.render_target_update_mode = SubViewport.UPDATE_ALWAYS if visible else SubViewport.UPDATE_DISABLED


func _exit_tree() -> void:
	for rid: RID in _copies.values():
		RenderingServer.free_rid(rid)
	_copies.clear()
	_rings.clear()
	_masks.clear()
