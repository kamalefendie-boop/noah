extends RefCounted
## Мерки пояса в метрах от привязки таза: полуоси, подъём, вынос и масштаб фурнитуры.
static var measures: Dictionary=JSON.parse_string(FileAccess.get_file_as_string("res://field/belts.json"))
static var cache: Dictionary={}
const BLACK=Color("2a1b16")
const HIDE=Color("663c25")
const TAN=Color("a46836")
const BRASS=Color("b08045")
const IRON=Color("6d6860")
var st:=SurfaceTool.new()

static func fit(model: Node3D,key: String,kit: int) -> void:
	if not measures.has(key): return
	var rig: Skeleton3D=model.find_child("GeneralSkeleton",true,false)
	if rig==null: return
	var old: Node=rig.get_node_or_null("FieldBelt")
	if old!=null:
		if old.get_meta("kit")==kit: return
		old.free()
	var part: MeshInstance3D
	for mesh: MeshInstance3D in model.find_children("*","MeshInstance3D",true,false):
		if mesh.skin!=null and mesh.has_meta("etched"):
			part=mesh
			break
	if part==null: return
	var bone: int=rig.find_bone("Hips")
	for i: int in part.skin.get_bind_count():
		if part.skin.get_bind_name(i)!=&"Hips": continue
		var mount:=BoneAttachment3D.new()
		mount.name="FieldBelt"
		mount.set_meta("kit",kit)
		rig.add_child(mount)
		mount.bone_idx=bone
		var m:=MeshInstance3D.new()
		m.name="Leather"
		mount.add_child(m)
		var inverse: Transform3D=part.skin.get_bind_pose(i)
		m.transform=inverse*Transform3D(Basis.IDENTITY,inverse.affine_inverse().origin)
		m.mesh=belt_mesh(key,kit,true)
		return

## Пояс и сумка остаются в лагере, ножны и подвесы видны только в бою.
static func belt_mesh(key: String, kit: int, armed: bool) -> ArrayMesh:
	var id := key + str(kit) + ("" if armed else "_peace")
	if not cache.has(id):
		cache[id] = load("res://field/belt.gd").new().build(key, kit, armed)
	return cache[id]


static func show_gear(rig: Skeleton3D, key: String, armed: bool) -> void:
	var belt := rig.get_node_or_null("FieldBelt/Leather") as MeshInstance3D
	if belt != null:
		belt.mesh = belt_mesh(key, belt.get_parent().get_meta("kit"), armed)


func vertex(p: Vector3,n: Vector3,c: Color) -> void:
	st.set_normal(n)
	st.set_color(c)
	st.add_vertex(p)

func panel(a: Vector3,b: Vector3,c: Vector3,d: Vector3,pigment: Color) -> void:
	var n: Vector3=(c-a).cross(b-a).normalized()
	for pt: Vector3 in [a,b,c,a,c,d]:
		vertex(pt,n,pigment)

## Гранёные кольца. Ось Y идёт вдоль предмета.
func ring(t: Transform3D,w: float,d: float,y0: float,y1: float,c: Color,segments: int=12,ratio: float=1.) -> void:
	for i: int in segments:
		var a: float=TAU*(i+.5)/segments
		var b: float=a+TAU/segments
		var p:=Vector3(w*sin(a),0,d*cos(a))
		var q:=Vector3(w*sin(b),0,d*cos(b))
		var lo:=Vector3.UP*y0
		var hi:=Vector3.UP*y1
		panel(t*(p+lo),t*(p*ratio+hi),t*(q*ratio+hi),t*(q+lo),c)
		panel(t*hi,t*(q*ratio+hi),t*(p*ratio+hi),t*hi,c)
		panel(t*lo,t*(p+lo),t*(q+lo),t*lo,c)

func bar(t: Transform3D,p: Vector3,size: Vector3,c: Color) -> void:
	ring(t.translated_local(p),size.x*.7071,size.z*.7071,-size.y*.5,size.y*.5,c,4)

func build(key: String,kit: int,armed: bool = true) -> ArrayMesh:
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var a: Array=measures[key]
	var w: float=a[0]
	var d: float=a[1]
	var scale_m: float=a[4]
	var belt:=Transform3D(Basis(Vector3.BACK,-.046),Vector3(0,a[2],a[3]))
	var leather: Color=[HIDE,Color("683026"),Color("493329"),Color("794523")][kit]
	var metal: Color=IRON if kit==2 else BRASS
	# Полый пояс без дисков через тело.
	for i: int in 32:
		var f: float=TAU*i/32.
		var g: float=TAU*(i+1)/32.
		var l:=Vector3(w*sin(f),0,d*cos(f))
		var r:=Vector3(w*sin(g),0,d*cos(g))
		if key=="goblin_chief":
			l*=1.-.31*smoothstep(-.16,.11,-l.z)
			r*=1.-.31*smoothstep(-.16,.11,-r.z)
		var up:=Vector3.UP*.032*scale_m
		panel(belt*(l-up),belt*(l+up),belt*(r+up),belt*(r-up),BLACK)
		panel(belt*(l*1.011-up*.78),belt*(l*1.011+up*.78),belt*(r*1.011+up*.78),belt*(r*1.011-up*.78),leather)
		if i%2==1:
			var tab:=belt*Transform3D(Basis(Vector3.UP,f),l*1.02)
			bar(tab,Vector3.ZERO,Vector3(.009,.009,.006)*scale_m,metal)
	var plate:=belt.translated_local(Vector3(0,0,d+.008)).scaled_local(Vector3.ONE*scale_m)
	if kit==3 or key in ["sivy","goblin_chief"]:
		plate.basis=plate.basis*Basis(Vector3.BACK,PI*.25)
	bar(plate,Vector3.ZERO,Vector3(.077,.061,.015),BLACK)
	bar(plate,Vector3(0,0,.008),Vector3(.071,.058,.008),metal)
	bar(plate,Vector3(0,0,.015),Vector3(.048,.038,.009),leather)
	bar(plate,Vector3(-.015,.0,.021),Vector3(.048,.007,.006),metal)
	var theta: float=.61 if kit!=2 else -.63
	if key=="noah": theta=.64
	if kit==2 and key!="spearman": theta=.92
	if key=="spearman": theta=1.98 if kit!=2 else .79
	var base:=Vector3((w+.017)*sin(theta),-.02,(d+.014)*cos(theta))
	if kit==1 or kit==3:
		var tag:=belt.translated_local(Vector3(-.085,0.,d*.936))
		tag.basis=Basis(Vector3.BACK,-.186)*Basis(Vector3.UP,-.3)
		bar(tag,Vector3(0,-.098,.013),Vector3(.043,.229,.013),BLACK)
		bar(tag,Vector3(0,-.098,.021),Vector3(.032,.221,.008),TAN)
		for y: float in [-.025,-.185]:
			bar(tag,Vector3(0,y,.027),Vector3(.018,.012,.006),metal)
	var bag:=belt*Transform3D(Basis(Vector3.UP,theta),base)
	bag=bag.scaled_local(Vector3.ONE*scale_m)
	for sign_x: float in [-1.,1.]:
		bar(bag,Vector3(.044*sign_x,-.012,.013),Vector3(.024,.094,.024),leather)
		bar(bag,Vector3(.044*sign_x,.018,.026),Vector3(.012,.012,.007),metal)
	ring(bag,.071,.036,-.16,-.05,BLACK,10,1.14)
	ring(bag,.068,.039,-.153,-.055,leather,10,1.12)
	ring(bag,.073,.047,-.103,-.042,BLACK,10,1.1)
	ring(bag,.071,.049,-.096,-.043,TAN if kit!=2 else HIDE,10,1.1)
	bar(bag,Vector3(0,-.099,.052),Vector3(.026,.062,.013),BLACK)
	bar(bag,Vector3(0,-.106,.061),Vector3(.018,.021,.009),metal)
	if armed and key in ["horst","yon","shchuka","goblin_chief"]:
		# Устье открыто, ножны на двух кожаных петлях с окованным концом.
		var long: bool=key in ["horst","goblin_chief"]
		var length: float=.68 if long else .315
		var sheath:=belt.translated_local(Vector3(w*.98,.022,-d*.35))
		sheath.basis=Basis(Vector3.RIGHT,.59 if long else .69)*Basis(Vector3.BACK,.13)
		var width: float=.044 if long else .025
		ring(sheath,.018,width,-length,.0,BLACK,8,1.24)
		ring(sheath,.020,width,-length+.038,-.014,HIDE,8,1.17)
		ring(sheath,.022,width*1.3,-.022,.0,metal)
		ring(sheath,.016,width*.65,-length-.014,-length+.043,metal,8,1.68)
		for y: float in [-.042,-.104]:
			ring(sheath,.024,width*1.24,y-.018,y,TAN)
	# Пряжка на крышке, край и следы вощёной нити на клапане.
	for side: int in [-1,1]:
		bar(bag,Vector3(.049*side,-.068,.042),Vector3(.008,.012,.008),metal)
		for j: int in 3:
			bar(bag,Vector3((.022+j*.012)*side,-.087,.052-j*j*.0026),Vector3(.008,.003,.004),Color("c89860"))
	# Подвес под молот, короткие ножны или связка обиходных мелочей.
	var mount:=belt.translated_local(Vector3(-.905*w,-.003,-d*.48))
	mount.basis=Basis(Vector3.UP,-2.03)*Basis(Vector3.BACK,-.18)
	mount=mount.scaled_local(Vector3.ONE*scale_m)
	if armed and key in ["sivy","knight","beggar"]:
		for x: float in [-.034,.034]:
			bar(mount,Vector3(x,-.039,.012),Vector3(.031,.135,.023),leather)
			bar(mount,Vector3(x,.007,.027),Vector3(.012,.012,.007),metal)
		var loop:=mount.translated_local(Vector3(0,-.086,.034))
		for j: int in 16:
			var theta_j: float=TAU*j/16.
			bar(loop.rotated_local(Vector3.UP,theta_j),Vector3(0,0,.048),Vector3(.021,.017,.012),IRON if j%4 else metal)
	elif armed and key in ["spearman","archer","goblin","goblin_archer","goblin_scavenger"]:
		var size_m:=.263 if key in ["spearman","archer"] else .215
		mount.basis*=Basis(Vector3.RIGHT,-.21)
		ring(mount,.022,.016,-size_m,.009,BLACK,10,1.56)
		ring(mount,.023,.017,-size_m+.031,-.018,leather,10,1.49)
		ring(mount,.037,.03,-.028,.009,metal,12)
		ring(mount,.023,.016,-size_m-.018,-size_m+.026,metal,10,1.1)
		for y: float in [-.056,-.118]:
			ring(mount,.037,.027,y-.016,y,TAN,12)
			bar(mount,Vector3(0,y-.007,.028),Vector3(.011,.013,.007),metal)
	else:
		# У мирных персонажей шнур, узел и стянутый кисет.
		for x: float in [-.021,.021]:
			bar(mount,Vector3(x,-.024,0),Vector3(.012,.103,.015),TAN)
		ring(mount,.043,.033,-.156,-.091,leather,9,1.38)
		ring(mount,.059,.046,-.091,-.049,leather,9,.48)
		ring(mount,.027,.023,-.056,-.043,TAN,9)
		ring(mount,.026,.023,-.043,-.021,HIDE,9,1.43)
		bar(mount,Vector3(.004,-.074,.042),Vector3(.011,.072,.012),TAN)
		bar(mount,Vector3(.005,-.11,.042),Vector3(.017,.014,.014),metal)
	var material:=ShaderMaterial.new()
	material.shader=preload("res://field/leather.gdshader")
	st.set_material(material)
	st.index()
	return st.commit()

# Пряди и лента у близняшек движутся с костью головы.
static func locks(model: Node3D,key: String,kit: int) -> void:
	if key!="pia": return
	var rig: Skeleton3D=model.find_child("GeneralSkeleton",true,false)
	if rig==null: return
	var old: Node=rig.get_node_or_null("TiedHair")
	if old!=null:
		if old.get_meta("kit")==kit: return
		old.free()
	if kit<2: return
	var m: MeshInstance3D=model.find_children("*","MeshInstance3D",true,false)[0]
	for i: int in m.skin.get_bind_count():
		if m.skin.get_bind_name(i)!=&"Head": continue
		var mount:=BoneAttachment3D.new()
		mount.name="TiedHair"
		mount.set_meta("kit",kit)
		rig.add_child(mount)
		mount.bone_idx=rig.find_bone("Head")
		var tie:=MeshInstance3D.new()
		mount.add_child(tie)
		var inverse: Transform3D=m.skin.get_bind_pose(i)
		tie.transform=inverse*Transform3D(Basis.IDENTITY,inverse.affine_inverse().origin)
		var id: String="braid"+str(kit)
		if not cache.has(id):
			cache[id]=load("res://field/belt.gd").new().coil(kit)
		tie.mesh=cache[id]
		return

func coil(kit: int) -> ArrayMesh:
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var dark:=Color("241711")
	var lock:=Color("301f17") if kit==2 else Color("5b3922")
	var ribbon:=Color("206166") if kit==2 else Color("7d321e")
	if kit==2:
		var bun:=Transform3D(Basis(Vector3.RIGHT,-.31),Vector3(.005,.181,-.078))
		# Витки волос плотно прилегают к затылку. Сечения закруглены сверху и снизу.
		for j: int in 10:
			var band:=bun.rotated_local(Vector3.UP,j*TAU/10.)
			band=band.translated_local(Vector3(0,.026,.043)).rotated_local(Vector3.BACK,.36)
			var hue:=lock.lightened(.025 if j%2==0 else .0)
			for k: int in range(-5,5):
				var t: float=PI*.1*k
				var a: float=maxf(.02,cos(t))
				var b: float=maxf(.02,cos(t+PI*.1))
				var l: float=.061*sin(t)
				var h: float=.061*sin(t+PI*.1)
				ring(band,.026*a,.037*a,l,h,hue if k!=1 else dark,10,b/a)
		ring(bun,.045,.045,-.02,.079,dark,14,.62)
		ring(bun,.069,.069,-.021,-.007,ribbon,14,1.05)
	else:
		for i: int in 28:
			var u: float=i*TAU/28.
			var loc:=Vector3(.119*sin(u),.19+.022*cos(u)+.009*sin(u),.112*cos(u)-.013)
			var part:=Transform3D(Basis(Vector3.UP,u)*Basis(Vector3.BACK,1.06 if i%2==0 else 2.08),loc)
			ring(part,.019,.021,-.021,.021,lock if i%2 else Color("452b1a"),9,.86)
			if i%4==0: ring(part,.022,.023,-.004,.003,ribbon,9)
	var mat:=ShaderMaterial.new()
	mat.shader=preload("res://field/leather.gdshader")
	st.set_material(mat)
	st.index()
	return st.commit()
