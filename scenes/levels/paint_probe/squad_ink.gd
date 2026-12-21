extends RefCounted
## Отдельная пара рисунков для каждой палатки. Оси и срез принадлежат исходному каркасу.
const Sivy = preload("res://scenes/levels/paint_probe/sivy.gd")
const Shell = preload("res://scenes/levels/tent/shell.gd")
const INK: Shader = preload("res://shaders/paint_probe/ink.gdshader")
const ART: String = "res://assets/paint_probe/"
var frames: Dictionary[MeshInstance3D,Material] = {}
var ink: Dictionary[MeshInstance3D,ShaderMaterial] = {}
var floors: Array[MeshInstance3D] = []
var owners: Array[Shell] = []
var layers: Array[Array] = []
var sivy := Sivy.new()
var enabled: bool = false

func setup(objects: Dictionary) -> void:
	for i: int in range(1,9):
		var key: String = "squad_tent_%d"%i
		var cover: String = "squad_tent_6.png" if i==6 else "squad/shell%d.jpg"%i
		var room: String = "inside.png" if i==6 else "squad/room%d.jpg"%i
		_add(objects,key,load(ART+cover),load(ART+room),i in [3,5,6])
	_add(objects,"healer_tent",load(ART+"edge/healer.jpg"),load(ART+"edge/ward.jpg"),false)
	sivy.build(objects.sivy_tent)
	for key: String in ["sivy_tent","convoy_tent_1","convoy_tent_2","drivers_tent"]:
		var cover: String = "convoy/"+key+".jpg" if key in ["sivy_tent","convoy_tent_1"] else key+".png"
		_add(objects,key,load(ART+cover),load(ART+"convoy/"+key+"_in.jpg"),false)
	set_painted(true)


func _add(objects: Dictionary,key: String,cover: Texture2D,room: Texture2D,smooth_edge: bool) -> void:
	var tent: Shell = objects[key] as Shell
	var ground: MeshInstance3D = MeshInstance3D.new()
	var plane: PlaneMesh = PlaneMesh.new()
	plane.size = Vector2(tent.half_length,tent.half_width)*2.
	ground.mesh = plane
	ground.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	ground.position.y = .009
	tent.add_child(ground)
	floors.append(ground)
	owners.append(tent)
	var group: Array[ShaderMaterial] = []
	for part: MeshInstance3D in tent.find_children("*","MeshInstance3D",true,false):
		if part.cast_shadow==GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY:
			continue
		var special := key=="sivy_tent"
		if special and part!=ground and !sivy.shell.is_ancestor_of(part):
			continue
		var mat: ShaderMaterial = ShaderMaterial.new()
		mat.shader = INK
		mat.set_shader_parameter("artwork",cover)
		mat.set_shader_parameter("room",room)
		mat.set_shader_parameter("sheet_size",cover.get_size())
		mat.set_shader_parameter("anchor",tent.global_position)
		mat.set_shader_parameter("lift",.61 if special else .24)
		mat.set_shader_parameter("tent",true)
		mat.set_shader_parameter("ward",key=="healer_tent")
		mat.set_shader_parameter("sivy",special)
		mat.set_shader_parameter("portal",special and part.name.begins_with("Flap"))
		mat.set_shader_parameter("door_mat",special and part.name.begins_with("Mat"))
		mat.set_shader_parameter("olive",key=="convoy_tent_2")
		mat.set_shader_parameter("squad",key.begins_with("squad_tent_"))
		mat.set_shader_parameter("peak",tent.peak)
		var original := part.material_override as ShaderMaterial
		if original!=null and original.get_shader_parameter("repairs")==true and original not in tent.fades:
			mat.set_shader_parameter("straighten",smooth_edge)
		var folding := original!=null and original in tent.fades
		if special:
			folding = part.name.begins_with("Fold") or part.name.begins_with("Roof")
		mat.set_shader_parameter("near_side",folding)
		mat.set_shader_parameter("door_post",part.material_override==tent.post)
		mat.set_shader_parameter("furnishings",part==ground or (part.name.begins_with("Room") if special else tent.interior.is_ancestor_of(part)))
		ink[part] = mat
		frames[part] = part.material_override
		group.append(mat)
	layers.append(group)

func set_painted(value: bool) -> void:
	enabled = value
	sivy.show_paint(value)
	for node: MeshInstance3D in floors:
		node.visible = enabled
	for node: MeshInstance3D in frames:
		node.material_override = ink[node] if enabled else frames[node]
	sync()

func sync() -> void:
	if not enabled:
		return
	for i: int in owners.size():
		var tent: Shell = owners[i]
		var first: ShaderMaterial = layers[i][0]
		if first.get_shader_parameter("opening")==tent.cut and first.get_shader_parameter("post_cut")==tent.post_cut:
			continue
		for mat: ShaderMaterial in layers[i]:
			mat.set_shader_parameter("opening",tent.cut)
			mat.set_shader_parameter("post_cut",tent.post_cut)
