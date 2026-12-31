extends RefCounted
## Каркас шатра в примерке. Кровать, сундук, ковёр, карта и доспех — из NO-397.
const Prop = preload("res://scenes/levels/camp/prop.gd")
const Kit = preload("res://scenes/levels/mill/kit.gd")
const CHEST := Vector2(4.12,-1.835)
const BARRELS := [Vector2(3.28,-2.26),Vector2(4.32,-1.03)]
const BRAZIER := Vector3(-1.67,0,2.24)
const U: Vector3 = Vector3.UP


func furnish(tent: Prop, fire: Vector3) -> void:
	for mesh: MeshInstance3D in tent.find_children("*","MeshInstance3D",false,false):
		var mat: ShaderMaterial = mesh.material_override as ShaderMaterial
		if mat==null or mat.shader!=preload("res://shaders/mill/cut.gdshader"):
			continue
		if mat.get_shader_parameter("dye")==Kit.DYES.madder:
			mat.set_shader_parameter("dye",Vector3(.91,.78,.61))
		# Отдельная партия центрального столба должна оставаться и без крыши.
		var box: AABB = mesh.mesh.get_aabb()
		if box.size.x<.4 and box.end.y>4.4:
			mat.set_shader_parameter("near_wall",false)
	var kit: Kit = Kit.new(tent)
	kit.near = false
	var axis := tent.to_local(fire).normalized()
	kit.parent = _group(tent,"Awning")
	_awning(kit,axis)
	kit.flush()
	kit.parent = _group(tent,"Regalia")
	kit.near = true
	_regalia(kit,axis)
	kit.flush()
	_standard(_group(tent,"Standard"))
	kit.parent = tent
	kit.near = false
	kit.layer = 1|Prop.CABIN
	_curtains(kit)
	_brazier(kit,BRAZIER)
	kit.beam(Vector3(1.35,0,-1.92),Vector3(1.35,1.68,-1.92),.085)
	kit.beam(Vector3(.92,1.38,-1.66),Vector3(1.78,1.38,-2.18),.08)
	var previous: Kit = tent.k
	tent.k = kit
	tent._print(1,Vector3(1.93,1.04,-1.37),.85,1.04,false,PI/4.)
	tent.k = previous
	kit.flush()


func _awning(kit: Kit, axis: Vector3) -> void:
	var side: Vector3 = U.cross(axis)
	var inner: Vector3 = axis*3.36+U*2.09
	var outer: Vector3 = axis*4.86+U*1.9
	for s: float in [-1.,1.]:
		var end: Vector3 = outer+side*s*.94
		kit.round_bar(end-U*1.9,end+U*.09,.046)
		kit.round_bar(inner+side*s*.94,end,.032)
		var peg: Vector3 = axis*5.3+side*1.47*s
		kit.round_bar(peg,peg+U*.22,.031)
		kit.round_bar(end,peg+U*.17,.012,"flax",.55)
	kit.round_bar(outer-side*.94,outer+side*.94,.04)
	for i: int in 12:
		var x: float = (i/6.-1.)*.94
		var y: float = ((i+1)/6.-1.)*.94
		var a: Vector3 = side*x+U*(.12*x*x-.1)
		var b: Vector3 = side*y+U*(.12*y*y-.1)
		kit.panel(inner+a,inner+b,outer+b,outer+a,"flax",.88+.05*cos(i*PI))


func _curtains(kit: Kit) -> void:
	var mid: Vector3 = Vector3(-1.19,0,-.85)
	var rod: Vector3 = mid+U*2.02
	kit.round_bar(rod-Vector3.BACK*1.52,rod+Vector3.BACK*1.52,.032)
	for s: float in [-1.,1.]:
		var foot: Vector3 = mid+Vector3.BACK*1.5*s
		kit.round_bar(foot,foot+U*2.12,.041)
		for i: int in 16:
			var a: float = i/16.
			var b: float = (i+1)/16.
			for j: int in 2:
				kit.panel(_fold(mid,s,a,j),_fold(mid,s,b,j),_fold(mid,s,b,j+1),
					_fold(mid,s,a,j+1),"flax",.39+.13*cos(i*PI))
		var tie: Vector3 = mid+U*.91+Vector3.BACK*1.31*s
		kit.round_bar(tie-Vector3.BACK*.21,tie+Vector3.BACK*.21,.038,"pine",.62)


func _fold(p: Vector3, s: float, t: float, row: int) -> Vector3:
	var z: float = lerpf([.71,1.13,.21][row],1.49,t)
	return p+Vector3(.055*cos(t*PI*16.),[.05,.91,2.02][row],s*z)


func _brazier(kit: Kit, p: Vector3) -> void:
	for i: int in 3:
		var r: Vector3 = Vector3.RIGHT.rotated(U,TAU*i/3.)
		kit.round_bar(p+r*.25,p+r*.15+U*.38,.024,"iron")
	kit.round_bar(p+U*.28,p+U*.58,.18,"iron",.43,.31,16)
	kit.round_bar(p+U*.58,p+U*.61,.32,"iron",.63,.32,16)
	kit.round_bar(p+U*.61,p+U*.62,.285,"rubble",.26)
	for i: int in 9:
		var coal: Vector3 = p+U*.62+Vector3.RIGHT.rotated(U,2.4*i)*(.063*sqrt(i))
		kit.round_bar(coal,coal+U*.042,.052,"bark",.18,.033,6)



func _group(tent: Prop, title: String) -> Node3D:
	var group := Node3D.new()
	group.name = title
	tent.add_child(group)
	return group


func _regalia(kit: Kit, axis: Vector3) -> void:
	var across := U.cross(axis)
	# За раздвинутыми занавесями остаётся тёмный вход.
	var p := axis*3.39
	kit.panel(p-across*.94,p+across*.94,p+across*.94+U*2.35,p-across*.94+U*2.35,"iron")
	for side: float in [-1.,1.]:
		var post := axis*3.47+across*side*.78
		kit.panel(post-across*.22,post+across*.22,post+across*.37+U*2.32,post-across*.37+U*2.32,"olive")
	var axes := Basis(across,U,axis)
	kit.box(axis*3.49+across*1.79+U*.35,Vector3(1.19,.7,.74),"boards",.81,axes)
	kit.box(axis*CHEST.x+across*CHEST.y+U*.459,Vector3(.86,.918,.72),"boards",.88,axes)
	for i: int in 2:
		var base: Vector3 = axis*BARRELS[i].x+across*BARRELS[i].y
		var height := 1.04-.059*i
		kit.round_bar(base,base+U*height,.37-.065*i)
		for y: float in [.15,.78]:
			kit.round_bar(base+U*y*height,base+U*(y*height+.053),.388-.065*i,"iron")



func _standard(parent: Node3D) -> void:
	var staff := CylinderMesh.new()
	staff.top_radius = .038
	staff.bottom_radius = .066
	staff.height = 4.62
	_mount(parent,staff,6.68,Color("503320"))
	var ball := SphereMesh.new()
	ball.radius = .12
	ball.height = .24
	_mount(parent,ball,9.,Color("72461f"))
	var collar := CylinderMesh.new()
	collar.top_radius = .094
	collar.bottom_radius = .082
	collar.height = .067
	_mount(parent,collar,8.85,Color("2a1a0c"))
	var cloth := SurfaceTool.new()
	cloth.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i: int in 32:
		for corner: Vector2 in [Vector2.ZERO,Vector2.RIGHT,Vector2.ONE,Vector2.ZERO,Vector2.ONE,Vector2.DOWN]:
			var t := (i+corner.x)/32.
			var wave := sin(13.*t)*t
			var foot := Vector3(-2.87*t,8.73-.88*t,1.39*t)
			cloth.set_uv(Vector2(1.-t,corner.y))
			cloth.add_vertex(foot-U*1.93*corner.y+Vector3(.09,.06,.17)*wave)
	cloth.generate_normals()
	var fabric := _mount(parent,cloth.commit(),0.,Color("ede6de"))
	fabric.albedo_texture = preload("res://assets/paint_probe/horst/banner.png")
	fabric.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	fabric.alpha_scissor_threshold = .48
	fabric.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED


func _mount(parent: Node3D,mesh: Mesh,height: float,color: Color) -> StandardMaterial3D:
	var part := MeshInstance3D.new()
	part.mesh = mesh
	part.position.y = height
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	part.material_override = mat
	part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_DOUBLE_SIDED
	parent.add_child(part)
	return mat
