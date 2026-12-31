extends GutTest
## Геометрия раскладки и результаты автономного сборщика пола.

const ART: String = "res://assets/ground/"
const MAP: String = "res://docs/art/ground/ground_layout.json"
const KINDS: Array[String] = [
	"earth_dry", "mud", "grass", "forest_floor", "bank", "rock", "path", "ruts"]


func _json(path: String) -> Variant:
	return JSON.parse_string(FileAccess.get_file_as_string(path))


func _image(key: String) -> Image:
	var image: Image = Image.new()
	assert_eq(image.load_png_from_buffer(FileAccess.get_file_as_bytes(ART + key + ".png")), OK)
	return image


func test_layout_in_bounds() -> void:
	var layout: Dictionary = _json(MAP)
	assert_eq(Vector2(layout.world_size[0], layout.world_size[1]), Vector2(150, 140))
	assert_eq(layout.materials.size(), 8)
	for kind: String in KINDS:
		assert_true(layout.materials.has(kind))
	assert_true(KINDS.has(layout.default_material))
	var shapes: Array = layout.regions + layout.paths + layout.water + [layout.ford]
	var camp: Rect2
	for shape: Dictionary in shapes:
		if shape.has("material"):
			assert_true(KINDS.has(shape.material))
		var coords: Array = shape.get("points", shape.get("polygon", []))
		assert_false(coords.is_empty())
		var box: Rect2 = Rect2(Vector2(coords[0][0], coords[0][1]), Vector2.ZERO)
		for pair: Array in coords:
			box = box.expand(Vector2(pair[0], pair[1]))
		assert_true(Rect2(0, 0, 150, 140).encloses(box), shape.id)
		if shape.id == "goblin_camp":
			camp = box
	assert_eq(camp.get_center(), Vector2(133, 9))
	assert_eq(camp.size, Vector2(32, 16))


func test_weights_and_margins() -> void:
	for key: String in ["weights0", "weights1", "water"]:
		var core: Image = _image(key)
		var padded: Image = _image(key + "_pad")
		assert_eq(core.get_size(), Vector2i(300, 280))
		assert_eq(padded.get_size(), Vector2i(380, 360))
		assert_true(core.get_data() == padded.get_region(Rect2i(40, 40, 300, 280)).get_data())
	var a: Image = _image("weights0_pad")
	var b: Image = _image("weights1_pad")
	var water: Image = _image("water_pad")
	assert_gt(a.get_pixel(30, 30).a, .9, "Лес продолжается в углу")
	assert_gt(b.get_pixel(360, 303).b, .42, "Продолжение дороги")
	for x: int in [4, 373]:
		assert_gt(water.get_pixel(x, 253).r, .95)
		assert_gt(b.get_pixel(x, 243).r, .45)
	assert_gt(water.get_pixel(207, 253).g, .9, "Брод")
	var invalid: int = 0
	for y: int in a.get_height():
		for x: int in a.get_width():
			var s: Color = a.get_pixel(x, y) + b.get_pixel(x, y)
			if not is_equal_approx(s.r + s.g + s.b + s.a, 1.0):
				invalid += 1
	assert_eq(invalid, 0)


func test_atlas_and_patch_materials() -> void:
	var atlas: Array = _json(ART + "patches_atlas.json")
	var patches: Array = _json(ART + "patches.json")
	var rect: Rect2 = Rect2(Vector2.ZERO, _image("patches_atlas").get_size())
	assert_eq(atlas.size(), 77)
	for entry: Dictionary in atlas:
		var r: Array = entry.rect
		assert_true(rect.encloses(Rect2(r[0], r[1], r[2], r[3])))
		assert_ne(entry.kind, "ruts")
		assert_almost_eq(float(entry.metres[0]), float(r[2])/170.0, .00001)
		assert_almost_eq(float(entry.metres[1]), float(r[3])/170.0, .00001)
	var a: Image = _image("weights0_pad")
	var b: Image = _image("weights1_pad")
	var used: Dictionary = {}
	var invalid: int = 0
	for row: Array in patches:
		var x: int = floori((float(row[0]) + 20.0)*2)
		var y: int = floori((float(row[1]) + 20.0)*2)
		var idx: int = int(row[3])
		var kind: int = KINDS.find(row[4])
		if not Rect2i(0, 0, 380, 360).has_point(Vector2i(x, y)) or kind < 0 or idx < 0 or idx >= atlas.size():
			invalid += 1
			continue
		var colour: Color = a.get_pixel(x, y) if kind < 4 else b.get_pixel(x, y)
		if colour[kind % 4] <= 0.0:
			invalid += 1
		if atlas[idx].kind in ["leaf", "cone"] and row[4] != "forest_floor":
			invalid += 1
		if atlas[idx].kind == "puddle" and row[4] != "mud":
			invalid += 1
		used[idx] = true
	assert_eq(invalid, 0)
	assert_eq(used.size(), 77)


func test_wear_follows_tent_mouth_bench_feet_and_wheel_tracks() -> void:
	var plaza: Variant = add_child_autofree(preload("res://scenes/levels/paint_probe/plaza.tscn").instantiate())
	plaza.set_process(false)
	var paint: ShaderMaterial = plaza.ground_plate.material_override
	assert_not_null(paint.get_shader_parameter("wear_map"))
	var bounds: Vector4 = paint.get_shader_parameter("wear_rect")
	var offset := Vector2(bounds.x,bounds.y)
	var marks: Image = plaza._wear_map()
	var ppm := float(marks.get_width())/bounds.z
	var tent: Node3D = plaza.objects["squad_tent_2"]
	var mouth := tent.to_global(Vector3((float(tent.get("half_length"))+.63)*float(tent.get("door")),0.,0.))
	assert_gt(marks.get_pixelv(Vector2i((Vector2(mouth.x,mouth.z)-offset)*ppm)).r,.85)
	var bench := Vector2(69.8,88.1)+Vector2.from_angle(-.34)*2.13
	assert_gt(marks.get_pixelv(Vector2i((bench-offset)*ppm)).b,.75)
	for side: float in [-1.,1.]:
		var wheel: Vector3 = plaza.objects["cart_4"].to_global(Vector3(-1.22,0.,side*.79))
		assert_gt(marks.get_pixelv(Vector2i((Vector2(wheel.x,wheel.z)-offset)*ppm)).b,.65)
	assert_eq(marks.get_pixelv(Vector2i(4,4)),Color(0,0,0,0))


func test_ground_scene() -> void:
	var scene: Node3D = (load("res://scenes/levels/ground_test.tscn") as PackedScene).instantiate()
	add_child_autofree(scene)
	var cam: Camera3D = scene.get_node("Camera3D")
	var details: MultiMeshInstance3D = scene.get_node("Details")
	assert_eq(details.multimesh.instance_count, (_json(ART + "patches.json") as Array).size())
	for key: String in ["Land", "Water"]:
		var node: MeshInstance3D = scene.get_node(key)
		assert_eq((node.mesh as PlaneMesh).size, Vector2(190, 180))
		assert_eq(Vector2(node.position.x, node.position.z), Vector2(75, 70))
	scene.call("inspect_at", Vector2(-5, 173), 18.0)
	assert_eq(scene.get("focus"), Vector2(0, 140))
	assert_eq(cam.size, 13.0)
	scene.call("inspect_at", Vector2(170, -3), 6.0)
	assert_eq(scene.get("focus"), Vector2(150, 0))
	assert_eq(cam.size, 7.0)


func test_ford_stones_and_patch_tone() -> void:
	var atlas: Array = _json(ART + "patches_atlas.json")
	var patches: Array = _json(ART + "patches.json")
	var water: Image = _image("water_pad")
	var scene: Node3D = (load("res://scenes/levels/ground_test.tscn") as PackedScene).instantiate()
	add_child_autofree(scene)
	var batch: MultiMesh = (scene.get_node("Details") as MultiMeshInstance3D).multimesh
	var caps: int = 0
	var muted: int = 0
	var invalid: int = 0
	for i: int in patches.size():
		var row: Array = patches[i]
		var entry: Dictionary = atlas[int(row[3])]
		var colour: Color = batch.get_instance_color(i)
		if row.size() > 5:
			var mask: Color = water.get_pixel(floori((row[0]+20.)*2), floori((row[1]+20.)*2))
			if row[5] != "ford" or entry.kind != "stone" or mask.r < .69 or mask.g < .64:
				invalid += 1
			caps += 1
		elif entry.kind in ["ash", "burn", "puddle"]:
			muted += 1
			if colour.b > .16:
				invalid += 1
	assert_gt(caps, 20)
	assert_gt(muted, 0)
	assert_eq(invalid, 0)
	var details: ShaderMaterial = scene.get_node("Details").material_override
	var river: ShaderMaterial = scene.get_node("Water").material_override
	assert_gt(details.render_priority, river.render_priority)


func test_print_is_optional() -> void:
	var scene: Node3D = (load("res://scenes/levels/ground_test.tscn") as PackedScene).instantiate()
	add_child_autofree(scene)
	var layer: CanvasLayer = scene.get_node("Print")
	var camera: Camera3D = scene.get_node("Camera3D")
	var before: Transform3D = camera.transform
	var button: InputEventKey = InputEventKey.new()
	button.physical_keycode = KEY_O
	button.pressed = true
	assert_false(layer.visible)
	scene.call("_unhandled_input", button)
	assert_true(layer.visible)
	assert_eq(camera.transform, before)
	assert_false(scene.get("grid"))
	scene.call("_unhandled_input", button)
	assert_false(layer.visible)


func test_ford_crosses_river() -> void:
	var atlas: Array = _json(ART + "patches_atlas.json")
	var patches: Array = _json(ART + "patches.json")
	var edges: Image = _image("ford_edges")
	assert_eq(edges.get_size(), _image("patches_atlas").get_size())
	var steps: Array[Vector2] = []
	var side_count: int = 0
	var previous: int = -1
	for row: Array in patches:
		if row.size() < 6:
			continue
		assert_eq(row.size(), 7)
		if row[6] == "side":
			side_count += 1
			continue
		assert_eq(row[6], "step")
		var index: int = int(row[3])
		var entry: Dictionary = atlas[index]
		assert_ne(index, previous)
		previous = index
		assert_gte(minf(entry.metres[0], entry.metres[1]), .34)
		var r: Array = entry.rect
		assert_gt(edges.get_pixel(int(r[0]+r[2]/2), int(r[1]+r[3]/2)).r, .5)
		var point: Vector2 = Vector2(row[0],row[1])
		if not steps.is_empty():
			assert_gt(point.y, steps.back().y)
			assert_lt(point.distance_to(steps.back()), .6)
		steps.append(point)
	assert_gt(side_count, 0)
	assert_gt(steps.size(), 12)
	var water: Image = _image("water_pad")
	for end: int in [-1, 1]:
		var stone: Vector2 = steps.front() if end < 0 else steps.back()
		var x: int = floori((stone.x + 20.)*2)
		var y: int = floori((stone.y + 20.)*2)
		assert_lt(water.get_pixel(x, y + end).r, .5, "Шаг до берега")


func test_trail_bends_and_tapers() -> void:
	var weights: Image = _image("weights1_pad")
	# Изгиб у северного выхода и сход покрытия на нет внутри лагеря.
	var faded: float = weights.get_pixel(183,183).b
	var middle: float = weights.get_pixel(183,178).b
	assert_lt(faded, .44)
	assert_gt(middle, .65)
	var centre: Array[float] = []
	for y: int in [156, 162, 168]:
		var mass: float = 0.
		var moment: float = 0.
		for x: int in range(154, 190):
			var w: float = weights.get_pixel(x,y).b
			mass += w
			moment += w*x
		assert_gt(mass, 0.)
		centre.append(moment/maxf(mass,.0001))
	assert_gt(absf(centre[1] - (centre[0]+centre[2])*.5), .25)
