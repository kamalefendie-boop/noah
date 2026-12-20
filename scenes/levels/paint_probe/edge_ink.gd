extends RefCounted
## Отдельная роспись вырубки и частокола. Рисунок на каждом меше ограничен его глубиной.
const INK: Shader = preload("res://shaders/paint_probe/ink.gdshader")
const TIMBER = preload("res://assets/paint_probe/edge/timber.jpg")
const ART: Dictionary[String,Texture2D] = {
	"palisade":preload("res://assets/paint_probe/edge/wall.jpg"),
	"trail_chevals":preload("res://assets/paint_probe/edge/trail_chevals.jpg"),
	"clearing_stumps":TIMBER,"log_pile":TIMBER}
const OFFSET: Dictionary[String,float] = {"log_pile":-2.35,"clearing_stumps":2.5}
var frames: Dictionary[MeshInstance3D,Material] = {}
var ink: Dictionary[MeshInstance3D,ShaderMaterial] = {}
var decals: Array[MeshInstance3D] = []


func setup(objects: Dictionary) -> void:
	for key: String in ART:
		var obj: Node3D = objects[key]
		var mat := ShaderMaterial.new()
		mat.shader = INK
		mat.set_shader_parameter("artwork",ART[key])
		mat.set_shader_parameter("sheet_size",ART[key].get_size())
		var offset: float = OFFSET.get(key,0.)
		mat.set_shader_parameter("anchor",obj.global_position+Vector3(1.,0.,-1.).normalized()*offset)
		mat.set_shader_parameter("lift",.1 if key=="palisade" else .5)
		for mesh: MeshInstance3D in obj.find_children("*","MeshInstance3D",false,false):
			if mesh.cast_shadow==GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY:
				continue
			if mesh.mesh is QuadMesh:
				if key!="palisade":
					decals.append(mesh)
					continue
				# У ямы берём альфа-маску исходной печати для сохранения неровной границы.
				var hole := mat.duplicate() as ShaderMaterial
				var stamp := mesh.material_override as ShaderMaterial
				hole.set_shader_parameter("hole",true)
				hole.set_shader_parameter("stencil",stamp.get_shader_parameter("sheet"))
				hole.set_shader_parameter("cell",stamp.get_shader_parameter("cell"))
				ink[mesh] = hole
			else:
				ink[mesh] = mat
			frames[mesh] = mesh.material_override
	set_painted(true)


func set_painted(value: bool) -> void:
	for mesh: MeshInstance3D in frames:
		mesh.material_override = ink[mesh] if value else frames[mesh]
	for decal: MeshInstance3D in decals:
		decal.visible = !value
