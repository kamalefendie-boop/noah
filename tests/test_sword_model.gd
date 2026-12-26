extends GutTest
## Меч Хорста и Латника (NO-699): модель из двух материалов встаёт на место прежней.

const PATH := "res://assets/weapons/sword.glb"
const Gear = preload("res://burin/gear.gd")
const Ink = preload("res://impact/patina.gd")
const Trail = preload("res://trace/trail.gd")


func before_all() -> void:
	DirAccess.make_dir_recursive_absolute("user://test_runs")


func before_each() -> void:
	TestKit.reset()


func _blade(root: Node) -> MeshInstance3D:
	var parts := root.find_children("*", "MeshInstance3D", true, false)
	if root is MeshInstance3D: parts.append(root)
	assert_eq(parts.size(), 1, "один меш: при выхватывании прячется одна вещь")
	return parts[0] as MeshInstance3D


func _sword() -> Node3D:
	var item := (load(PATH) as PackedScene).instantiate() as Node3D
	add_child_autofree(item)
	return item


func test_size_axis_and_grip() -> void:
	var blade := _blade(_sword())
	var box := blade.mesh.get_aabb()
	assert_almost_eq(box.end.y, .86, .0001, "остриё там, где его ждут выхватывание и ткань")
	assert_between(box.position.y, -.16, -.10, "навершие ниже кулака")
	assert_between(box.size.z, .19, .24, "гарда поперёк")
	assert_lt(box.size.x, .05, "плоский")
	var tris := 0
	var radius: float = JSON.parse_string(FileAccess.get_file_as_string("res://assets/characters/hand_pose.json")).handle_radius_m.sword
	var flat := 0.
	var broad := 0.
	for i: int in blade.mesh.get_surface_count():
		var arrays := blade.mesh.surface_get_arrays(i)
		tris += (arrays[Mesh.ARRAY_INDEX] as PackedInt32Array).size() / 3
		for p: Vector3 in arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array:
			if absf(p.y) < .040:
				flat = maxf(flat, absf(p.x))
				broad = maxf(broad, absf(p.z))
	assert_almost_eq(flat, radius, .002, "рукоять не входит в ладонь")
	assert_between(broad, .020, .030, "и заполняет кулак")
	assert_lt(tris, 15000)
	assert_lt(FileAccess.get_file_as_bytes(PATH).size(), 1_000_000)
	assert_between((Ink.BLADES.sword as Vector3).x, .1, .13, "кровь начинается за кожаным клапаном")
	assert_lt((Ink.BLADES.sword as Vector3).y, box.end.y)
	assert_lt((Trail.EDGE.sword as Vector3).y, box.end.y)


func test_steel_and_hide_use_the_gear_shader() -> void:
	for role: String in ["horst", "knight"]:
		var actor := Node3D.new()
		add_child_autofree(actor)
		var fig := PersonFigure.new()
		assert_true(fig.build_model(actor, role, 0, true), role)
		assert_eq(fig.equipment.weapon, "sword", role)
		Gear.install(fig.model)
		var blade := _blade(fig.equipment.main)
		var seen := {}
		for i: int in blade.mesh.get_surface_count():
			var mat := blade.get_active_material(i) as ShaderMaterial
			assert_not_null(mat, role)
			assert_not_null(mat.get_shader_parameter("gear_plate"), role)
			seen["steel" if mat.get_shader_parameter("gear_iron") else "hide"] = mat.get_shader_parameter("gear_hide")
		assert_eq(seen, {"steel": false, "hide": true}, role)


func test_drawing_keeps_leather_leather() -> void:
	var actor := Node3D.new()
	add_child_autofree(actor)
	var fig := PersonFigure.new()
	assert_true(fig.build_model(actor, "horst", 0, true))
	fig.show_gear(false)
	assert_true(fig.draw_weapon())
	fig.show_gear(true)
	var gear := fig.equipment
	var blade := _blade(gear.main)
	var paints: Array[Texture2D] = []
	for i: int in 2:
		paints.append((blade.mesh.surface_get_material(i) as StandardMaterial3D).albedo_texture)
	assert_ne(paints[0], paints[1])
	var grip := fig._anim.get_animation(fig._anim.current_animation).get_marker_time(&"grip")
	fig._anim.seek(grip + .05, true)
	gear._process_modification()
	assert_true(gear._drawing_blade)
	for i: int in 2:
		var mat := blade.get_active_material(i) as ShaderMaterial
		assert_not_null(mat)
		assert_same(mat.get_shader_parameter("steel_color"), paints[i], "своя краска у каждой поверхности")
		assert_eq(mat.get_shader_parameter("metal"), 0.)
	fig._anim.seek(grip + .32, true)
	gear._process_modification()
	for i: int in 2:
		assert_null(blade.get_surface_override_material(i), "после выхватывания — обычный вид")
