extends Node3D
## Самостоятельный слой. Автоматически следит за Noah у родителя и группой forest_figures.
const Atlas = preload("res://scenes/levels/forest/atlas.gd")
const INK: Shader = preload("res://shaders/forest.gdshader")
const LAYOUT := "res://scenes/levels/forest/forest_layout.json"
const BLOCK := 24.
@export var populate: bool = true
var meshes: Array[Mesh] = []
var inks: Array[ShaderMaterial] = []
var cells: Dictionary[Vector2i,Array] = {}
var fading: Array[Branch] = []
var hero: Node3D
var light_centers := PackedVector2Array()
var lift := 0.


class Branch:
	var batch: MultiMesh
	var slot: int
	var data: Color
	var foot: Vector3
	var height: float
	var radius: float
	var bare: float
	var lean := 0.
	var target: float = 0.


func _ready() -> void:
	hero = get_parent().get_node_or_null("Noah") as Node3D
	for id: int in Atlas.HEIGHTS.size():
		meshes.append(load("res://assets/trees/%02d.res"%id) as Mesh)
	for sheet: int in Atlas.SHEETS.size():
		var mat := ShaderMaterial.new()
		mat.shader = INK
		mat.set_shader_parameter("birch",sheet==1)
		mat.set_shader_parameter("sheet",load("res://assets/trees/%s.png"%Atlas.SHEETS[sheet]))
		mat.set_shader_parameter("tint",[Vector3(.53,.85,.67),Vector3(.57,.74,.72),
				Vector3(.52,.81,.67),Vector3(.71,.74,.61),Vector3(.58,.68,.59)][sheet])
		inks.append(mat)
	if populate:
		plant(JSON.parse_string(FileAccess.get_file_as_string(LAYOUT)) as Array)


func plant(layout: Array) -> void:
	var bins: Dictionary[Vector3i,Array] = {}
	for row: Dictionary in layout:
		var id: int = Atlas.mesh_id(row.type,int(row.variant))
		var pos := Vector3(row.cell[0]+.5,0.,row.cell[1]+.5)
		var key := Vector3i(floori(pos.x/BLOCK),floori(pos.z/BLOCK),id)
		if not bins.has(key):
			bins[key] = []
		bins[key].append(row)
	for key: Vector3i in bins:
		_batch(key.z,bins[key])


func _batch(id: int, rows: Array) -> void:
	var node := MultiMeshInstance3D.new()
	var batch := MultiMesh.new()
	batch.transform_format = MultiMesh.TRANSFORM_3D
	batch.use_custom_data = true
	batch.mesh = meshes[id]
	batch.instance_count = rows.size()
	node.material_override = inks[Atlas.sheet(id)]
	for i: int in rows.size():
		var row: Dictionary = rows[i]
		var pos := Vector3(row.cell[0]+.5,0.,row.cell[1]+.5)
		var size: float = row.scale
		var basis3 := Basis(Vector3.UP,deg_to_rad(row.rotation)).scaled(Vector3.ONE*size)
		if row.get("mirror",false):
			basis3 = basis3*Basis(Vector3(.0,.0,1.),Vector3.UP,Vector3(1.,.0,.0))
		var phase := fposmod(pos.x*3.13+pos.z*1.35+id*2.7,TAU)
		var data := Color(phase,.95+.16*sin(phase*3.5),0.,1.)
		batch.set_instance_transform(i,Transform3D(basis3,pos))
		batch.set_instance_custom_data(i,data)
		if Atlas.tree(id):
			var tree := Branch.new()
			tree.foot = pos
			tree.data = data
			tree.height = Atlas.HEIGHTS[id]*size
			tree.radius = (3.4 if id>=16 else [3.4,2.77,1.42][id/2])*size
			if id==17:
				# Смещение вершины на листе snag с учётом зеркального отражения.
				tree.lean = 3.*size*(-1. if row.get("mirror",false) else 1.)
			tree.bare = Atlas.bare(id)*size
			tree.batch = batch
			tree.slot = i
			var key := Vector2i(floori(pos.x/8.),floori(pos.z/8.))
			if not cells.has(key):
				cells[key] = []
			cells[key].append(tree)
	node.multimesh = batch
	node.extra_cull_margin = .1
	add_child(node)


func _process(delta: float) -> void:
	var camera: Camera3D = get_viewport().get_camera_3d()
	if camera==null:
		return
	var targets: Array[Vector3] = []
	if is_instance_valid(hero) and hero.is_visible_in_tree():
		targets.append(to_local(hero.global_position))
	for figure: Node in get_tree().get_nodes_in_group("forest_figures"):
		if figure is Node3D and figure.is_visible_in_tree():
			targets.append(to_local(figure.global_position))
	follow(targets,global_basis.inverse()*camera.global_basis,delta)


func follow(targets: Array[Vector3], view: Basis, delta: float) -> void:
	if not targets.is_empty():
		var centers := PackedVector2Array()
		for point: Vector3 in targets:
			var world := to_global(point)
			centers.append(Vector2(world.x,world.z))
			if centers.size()==8:
				break
		if centers!=light_centers:
			light_centers = centers.duplicate()
			var count := centers.size()
			centers.resize(8)
			for ink: ShaderMaterial in inks:
				ink.set_shader_parameter("figures",centers)
				ink.set_shader_parameter("figure_count",count)
	for tree: Branch in fading:
		tree.target = 0.
	for point: Vector3 in targets:
		var tile := Vector2i(floori(point.x/8.),floori(point.z/8.))
		for z: int in range(tile.y-1,tile.y+4):
			for x: int in range(tile.x-1,tile.x+4):
				var key := Vector2i(x,z)
				if not cells.has(key):
					continue
				for tree: Branch in cells[key]:
					if tree.target>0. or not obscures(point,view,tree.foot,tree.height,tree.radius,tree.bare,tree.lean):
						continue
					tree.target = 1.
					if tree.data.b==0.:
						fading.append(tree)
	for i: int in range(fading.size()-1,-1,-1):
		var tree: Branch = fading[i]
		if tree.data.b!=tree.target:
			tree.data.b = move_toward(tree.data.b,tree.target,delta/.30)
			tree.batch.set_instance_custom_data(tree.slot,tree.data)
		if tree.data.b==0.:
			fading.remove_at(i)
	var amount := move_toward(lift,0. if fading.is_empty() or targets.is_empty() else .5,delta/.6)
	if amount!=lift:
		lift = amount
		for ink: ShaderMaterial in inks:
			ink.set_shader_parameter("shadow_lift",lift)


static func obscures(point: Vector3, view: Basis, foot: Vector3, height: float, radius: float, bare: float, lean: float=0.) -> bool:
	var relative: Vector3 = view.transposed()*(point+Vector3.UP*.88-foot)
	var top: float = height*view.y.y
	if top<=0. or relative.z>radius or relative.y<bare-.73 or relative.y>top+.81:
		return false
	var spread := 1.-.77*smoothstep(.35,1.,relative.y/top)
	return absf(relative.x-lean*clampf(relative.y/top,0.,1.))<radius*spread+.56
