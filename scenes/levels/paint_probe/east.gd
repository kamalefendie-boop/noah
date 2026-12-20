extends "res://scenes/levels/camp_test.gd"
## F6. J возвращает исходные материалы NO-397 в той же точке.
const INK: Shader = preload("res://shaders/paint_probe/ink.gdshader")
const ART_DIR: String = "res://assets/paint_probe/"
const PARTS: Array[String] = ["squad_tent_6","drivers_tent","convoy_tent_1","convoy_tent_2",
	"cart_1","cart_2","cart_3","cheval_1","cheval_2"]
const ROOM: String = "squad_tent_6"
const PLATE: Vector3 = Vector3(97.45,0,95.35)
var painted: bool = true
var ground_plate: MeshInstance3D
var room_floor: MeshInstance3D
var originals: Dictionary[MeshInstance3D,Material] = {}
var inks: Dictionary[MeshInstance3D,ShaderMaterial] = {}
var owners: Dictionary[MeshInstance3D,Node3D] = {}


func _camp_view() -> Vector3:
	return preload("res://scenes/levels/forest/atlas.gd").VIEW


func _start() -> void:
	super()
	ground_plate = _plane_for(self,Vector2(22.,30.))
	ground_plate.position = Vector3(94.,.004,91.)
	var earth: ShaderMaterial = _project("east.jpg",Vector3(94.,0.,91.),0.)
	earth.set_shader_parameter("terrain",true)
	ground_plate.material_override = earth
	for key: String in PARTS:
		_prepare_object(key)
	inspect(Vector2(96.45,95.65),9.)


func _plane_for(parent: Node3D, size: Vector2) -> MeshInstance3D:
	var surface: MeshInstance3D = MeshInstance3D.new()
	var plane: PlaneMesh = PlaneMesh.new()
	plane.size = size
	surface.mesh = plane
	surface.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(surface)
	return surface


func _project(file: String, center: Vector3, lift: float) -> ShaderMaterial:
	var mat: ShaderMaterial = ShaderMaterial.new()
	var tex: Texture2D = load(ART_DIR+file) as Texture2D
	mat.shader = INK
	mat.set_shader_parameter("artwork",tex)
	mat.set_shader_parameter("anchor",center)
	mat.set_shader_parameter("lift",lift)
	mat.set_shader_parameter("sheet_size",tex.get_size())
	return mat


func _prepare_object(key: String) -> void:
	var obj: Node3D = objects[key]
	var center: Vector3 = obj.position
	var lift: float = .24
	var file: String = key
	if key=="cart_3" or key.begins_with("cheval"):
		center = PLATE
		lift = 0.
		if key=="cheval_1":
			file = "cheval_2"
			center += obj.position-objects[file].position
	var base: ShaderMaterial = _project(file+".png",center,lift)
	if key==ROOM:
		var tent: Shell = obj as Shell
		base.set_shader_parameter("tent",true)
		base.set_shader_parameter("peak",tent.peak)
		base.set_shader_parameter("room",preload("res://assets/paint_probe/inside.png"))
		room_floor = _plane_for(tent,2.*Vector2(tent.half_length,tent.half_width))
		room_floor.position.y = .009
	elif obj is Prop:
		base.set_shader_parameter("wagon",obj.cart)
	for part: MeshInstance3D in obj.find_children("*","MeshInstance3D",true,false):
		if part.cast_shadow==GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY:
			continue
		var mat: ShaderMaterial = base
		if obj is Shell:
			if key!=ROOM and obj.interior.is_ancestor_of(part):
				continue
			mat = base.duplicate() as ShaderMaterial
			mat.set_shader_parameter("near_side",part.material_override is ShaderMaterial and part.material_override in obj.fades)
			mat.set_shader_parameter("door_post",part.material_override==obj.post)
			mat.set_shader_parameter("furnishings",part==room_floor or obj.interior.is_ancestor_of(part))
		originals[part] = part.material_override
		inks[part] = mat
		owners[part] = obj


func set_painted(enabled: bool) -> void:
	painted = enabled
	ground_plate.visible = painted
	room_floor.visible = painted
	if not painted:
		for part: MeshInstance3D in originals:
			part.material_override = originals[part]
	else:
		_sync_paint()


func _update_view(delta: float) -> void:
	super(delta)
	if painted and is_instance_valid(ground_plate):
		_sync_paint()


func _sync_paint() -> void:
	for part: MeshInstance3D in inks:
		var obj: Node3D = owners[part]
		var mat: ShaderMaterial = inks[part]
		if obj==objects[ROOM]:
			var tent: Shell = obj as Shell
			mat.set_shader_parameter("opening",tent.cut)
			mat.set_shader_parameter("post_cut",tent.post_cut)
		elif obj is Shell and (obj.cut>0. or obj.post_cut>0.):
			# Остальные интерьеры остаются в прежнем виде.
			part.material_override = originals[part]
			continue
		elif obj is Prop and obj.cart:
			mat.set_shader_parameter("actor",actor.global_position+Vector3.UP*.85)
			mat.set_shader_parameter("outside",obj.screen_cut)
		if part.material_override!=mat:
			part.material_override = mat


func _unhandled_input(event: InputEvent) -> void:
	super(event)
	if event is InputEventKey and event.pressed and not event.echo and event.physical_keycode==KEY_J:
		set_painted(not painted)
