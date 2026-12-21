extends GutTest
const Ink = preload("res://impact/patina.gd")
const Stride = preload("res://wash/stride.gd")

var items: Array[Node3D] = []

func before_all() -> void:
	DirAccess.make_dir_recursive_absolute("user://test_runs")

func before_each() -> void:
	TestKit.reset()

func _item(key: String) -> Node3D:
	var scene: PackedScene = load("res://assets/weapons/"+key+".glb")
	var item := scene.instantiate() as Node3D
	add_child_autofree(item)
	items.append(item)
	return item

func after_each() -> void:
	# Снимаем материалы до освобождения мешей в headless-рендерере.
	for item: Node3D in items:
		for part: MeshInstance3D in Ink._pieces(item):
			part.material_overlay = null
			for i: int in part.mesh.get_surface_count():
				part.set_surface_override_material(i,null)
	items.clear()

func test_per_item_no_leak_and_new_knife_is_clean() -> void:
	var a := _item("thrower")
	var b := _item("thrower")
	var left := Ink._pieces(a)[0]
	var right := Ink._pieces(b)[0]
	var src := left.mesh
	var base := right.get_active_material(0)
	var sheen := ShaderMaterial.new()
	sheen.shader = preload("res://shaders/knife_steel.gdshader")
	left.material_overlay = sheen
	Ink.stain(a,"knife")
	assert_same(left.mesh,src)
	assert_same(left.material_overlay,sheen)
	assert_same(right.get_active_material(0),base)
	assert_false(right.has_meta(Ink.META))
	var ink: ShaderMaterial = left.get_meta(Ink.META)
	assert_eq(ink.get_shader_parameter("hits"),1.)
	for i: int in 6: Ink.stain(a,"knife")
	assert_same(left.get_meta(Ink.META),ink)
	assert_eq(ink.get_shader_parameter("hits"),3.)
	Ink.clean(a)
	assert_eq(ink.get_shader_parameter("hits"),0.)
	assert_false(a.has_meta("red_hits"))

func test_marks_follow_board_and_stay_off_the_other_shield() -> void:
	var board := _item("shield")
	var spare := _item("shield")
	board.position = Vector3(3.,1.,2.)
	board.rotation.y = 1.75
	board.scale = Vector3(.82,.82,1.)
	var p := Vector3(.075,-.12,.14)
	Ink.scar(board,board.to_global(p),Vector3.RIGHT,false,"first")
	var ink: ShaderMaterial = Ink._pieces(board)[0].get_meta(Ink.META)
	var cut: Vector4 = ink.get_shader_parameter("cut0")
	assert_almost_eq(cut.x,p.x,.0001)
	assert_almost_eq(cut.y,p.y,.0001)
	assert_gt(cut.w,0.)
	board.rotation.x = -.3
	Ink.scar(board,board.to_global(p),Vector3.UP,true,"second")
	assert_eq(ink.get_shader_parameter("cut0"),cut)
	var other: Vector4 = ink.get_shader_parameter("cut1")
	assert_lt(other.w,0.)
	assert_false(Ink._pieces(spare)[0].has_meta(Ink.META))
	assert_eq(board.get_meta("chip_count"),2)

func test_all_blades_and_no_bow() -> void:
	var before := WorldState.fingerprint()
	for key: String in ["heavy_axe","axe","hunter","falchion","spear","sword"]:
		var item := _item(key)
		Ink.stain(item,key)
		for part: MeshInstance3D in Ink._pieces(item):
			var ink: ShaderMaterial = part.get_meta(Ink.META)
			assert_eq(ink.get_shader_parameter("blade"),Ink.BLADES[key],key)
	var bow := _item("bow")
	Ink.stain(bow,"bow")
	assert_false(bow.has_meta("red_hits"))
	assert_eq(WorldState.fingerprint(),before)

func test_landing_teleport_and_recovery() -> void:
	var actor := Node3D.new()
	add_child_autofree(actor)
	var rig := Skeleton3D.new()
	actor.add_child(rig)
	var stride := Stride.new()
	assert_true(stride.sample(actor,rig,.02,.53,false).is_empty())
	var contacts: Array[int] = []
	for i: int in 30:
		actor.position.z += .06
		var point := stride.sample(actor,rig,.02,.53,false)
		if not point.is_empty(): contacts.append(point.side)
	assert_gte(contacts.size(),3)
	for i: int in range(1,contacts.size()): assert_ne(contacts[i],contacts[i-1])
	actor.position.x += 6.
	assert_true(stride.sample(actor,rig,.02,.53,false).is_empty())
	assert_gt(Stride.distance_for(.53,5.,false),Stride.distance_for(.53,2.,false))
	assert_lt(Stride.breath_period(2.45,1.),Stride.breath_period(2.45,0.))
