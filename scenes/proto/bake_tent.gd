extends SceneTree
## Снимает серые кадры пробной палатки для перерисовки (запускать с разрешением 1536x1024):
##   godot_console --resolution 1536x1024 -s res://scenes/proto/bake_tent.gd
## Пишет в art/proto/: tent_a_gray.png (снаружи), tent_b_gray.png (крыша и верх стен сняты),
## tent_ids_a.png (какая часть видна на кадре A — для выбора между рисунками A и B).

const OUT: String = "res://art/proto/"
var _nodes: Array[MeshInstance3D] = []
var _parts: Array[Dictionary] = []


func _initialize() -> void:
	var env: WorldEnvironment = WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color(0.85, 0.82, 0.75)
	env.environment.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	root.add_child(env)
	var cam: Camera3D = Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.size = TentLayout.BAKE_SIZE
	cam.near = 0.1
	cam.far = 200.0
	cam.transform = Transform3D(TentLayout.camera_basis(), TentLayout.BAKE_TARGET + TentLayout.camera_basis().z * TentLayout.CAMERA_DISTANCE)
	root.add_child(cam)
	cam.make_current()
	var shader: Shader = load("res://shaders/bake_flat.gdshader")
	_parts = TentLayout.parts()
	for p: Dictionary in _parts:
		var mi: MeshInstance3D = MeshInstance3D.new()
		mi.mesh = p["mesh"]
		mi.transform = p["xform"]
		var mat: ShaderMaterial = ShaderMaterial.new()
		mat.shader = shader
		mat.set_shader_parameter("color", p["color"])
		mat.set_shader_parameter("part_id", float(p["id"]))
		mi.material_override = mat
		root.add_child(mi)
		_nodes.append(mi)
	await _shot("tent_a_gray.png", false, false)
	await _shot("tent_b_gray.png", true, false)
	await _shot("tent_ids_a.png", false, true)
	print("bake ok: ", ProjectSettings.globalize_path(OUT))
	quit()


func _shot(file: String, cut: bool, ids: bool) -> void:
	for i: int in _nodes.size():
		var p: Dictionary = _parts[i]
		_nodes[i].visible = not (cut and p["group"] == "erase")
		(_nodes[i].material_override as ShaderMaterial).set_shader_parameter("id_mode", ids)
	for i: int in 6:
		await process_frame
	await RenderingServer.frame_post_draw
	var img: Image = root.get_viewport().get_texture().get_image()
	img.save_png(OUT + file)
