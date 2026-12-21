extends RefCounted
## Местные оси из GLB. Центр у хвата, +Y вдоль рукояти, +Z кромка секиры.
## Собираем один непрозрачный меш на каждый предмет один раз за сеанс.
const X:=Vector3.RIGHT
const Y:=Vector3.UP
const Z:=Vector3.BACK
const O:=Vector3.ZERO
const INK:="281d18"
const OAK:="805032"
const HIDE:="563323"
const ROPE:="c49c64"
const FOLD:="393533"
const IRON:="766c61"
const LIGHT:="b8b2a1"
const KEEN:="e5dbc6"
const STUD:="b08a55"
static var cache:Dictionary={}
var st:=SurfaceTool.new()

static func fit(sk:Skeleton3D,gear:Node,key:String)->void:
	if gear==null or gear.has_meta(&"armoury76"):return
	match key:
		"noah":
			_replace(gear.get("main"),"knife")
			if not sk.has_node("Baldric"):
				var attach:=BoneAttachment3D.new()
				attach.name="Baldric"
				sk.add_child(attach)
				attach.bone_name="UpperChest"
				var set_piece:=MeshInstance3D.new()
				set_piece.name="ChestKnives"
				set_piece.mesh=make("baldric")
				set_piece.transform=sk.get_bone_global_rest(sk.find_bone("UpperChest")).affine_inverse()
				attach.add_child(set_piece)
		"sivy":_replace(gear.get("main"),"beard")
		"knight":
			_replace(gear.get("main"),"cross")
			_replace(gear.get("offhand"),"board")
		"goblin_archer":
			_replace(gear.get("main"),"yew")
			_replace(gear.get("quiver"),"reeds")
		_:return
	gear.set_meta(&"armoury76",true)

static func _replace(root:Node3D,id:String)->void:
	if not root:return
	var child:=root.find_children("*","MeshInstance3D",true,false)
	if child.size()!=1:return
	var p:=child[0] as MeshInstance3D
	var old:=p.get_active_material(0)
	for slot:int in p.mesh.get_surface_count():
		p.set_surface_override_material(slot,null)
	p.mesh=make(id)
	if old!=null and old.next_pass!=null:
		var mat:=p.mesh.surface_get_material(0).duplicate() as ShaderMaterial
		mat.next_pass=old.next_pass
		p.set_surface_override_material(0,mat)

static func make(id:String)->ArrayMesh:
	if not cache.has(id):
		var forge:=new()
		forge.st.begin(Mesh.PRIMITIVE_TRIANGLES)
		forge.call(id)
		forge.st.index()
		var mesh:=forge.st.commit()
		var mat:=ShaderMaterial.new()
		mat.shader=preload("res://burin/gear.gdshader")
		mat.set_shader_parameter("hand_cut",true)
		mat.set_shader_parameter("gear_board",id=="board")
		mat.set_shader_parameter("gear_shaft",id in ["beard","yew","reeds"])
		mesh.surface_set_material(0,mat)
		mesh.resource_name="armoury/"+id
		cache[id]=mesh
	return cache[id]

func tri(a:Vector3,b:Vector3,c:Vector3,n:Vector3,hue:String,metal:=false)->void:
	var face:Vector3=(c-a).cross(b-a)
	if face.length_squared()<1e-17:return
	if face.dot(n)<0.:
		var tmp:=b
		b=c
		c=tmp
		face=-face
	var dye:=Color(hue)
	dye.a=1. if metal else (.25 if hue in [HIDE,INK] else 0.)
	st.set_color(dye)
	st.set_normal(face.normalized())
	st.add_vertex(a)
	st.add_vertex(b)
	st.add_vertex(c)

func quad(a:Vector3,b:Vector3,c:Vector3,d:Vector3,n:Vector3,hue:String,m:=false)->void:
	tri(a,b,c,n,hue,m)
	tri(a,c,d,n,hue,m)

func rod(a:Vector3,b:Vector3,r:float,hue:String,m:=false,end:float=0.,sides:=8)->void:
	var axis:Vector3=a.direction_to(b)
	var x:Vector3=(Z if absf(axis.z)<.88 else X).slide(axis).normalized()
	var y:=axis.cross(x)
	var t:=end if end>0. else r
	for i:int in sides:
		var angle:=TAU*i/sides
		var u:=x*cos(angle)+y*sin(angle)
		angle+=TAU/sides
		var v:=x*cos(angle)+y*sin(angle)
		quad(a+u*r,a+v*r,b+v*t,b+u*t,u+v,hue,m)
		tri(a,a+u*r,a+v*r,-axis,hue,m)
		tri(b,b+u*t,b+v*t,axis,hue,m)

func ring(center:Vector3,x:Vector3,y:Vector3,r:float,hue:String,m:=true)->void:
	var last:=center+x
	for k:int in range(1,13):
		var ang:=TAU*k/12.
		var loc:=center+x*cos(ang)+y*sin(ang)
		rod(last,loc,r,hue,m,0.,5)
		last=loc

func bind(a:Vector3,b:Vector3,r:float,count:int,hue:String)->void:
	for i:int in count:
		var u:=float(i)/count
		var v:=float(i+1)/count
		rod(a.lerp(b,u),a.lerp(b,v),r,hue,false,r*.87)

func blade(base:Vector3,point:Vector3,span:Vector3,ridge:Vector3,knee:float)->void:
	var shoulder:=base.lerp(point,knee)
	for sign_a:int in [-1,1]:
		var n:=ridge*sign_a
		for side:int in [-1,1]:
			var w:=span*side
			var edge:=shoulder+w*.76
			var shade:=LIGHT if side==sign_a else IRON
			var mid:=shoulder+n*.67
			quad(base+n,base+w*.68,shoulder+w*.52,mid,n,shade,true)
			tri(mid,shoulder+w*.52,point,n,shade,true)
			quad(base+w*.68,base+w,edge,shoulder+w*.52,n,KEEN,true)
			tri(shoulder+w*.52,edge,point,n,KEEN,true)
			tri(base,base+n,base+w,point.direction_to(base),IRON,true)

func knife()->void:
	# Овальное сечение совпадает с профилем пальцев Ноя.
	for j:int in 8:
		var y:float=-.055+j*.014
		for i:int in 12:
			var u:=i*TAU/12.
			var v:=(i+1)*TAU/12.
			var a:=X*cos(u)*.0093+Z*sin(u)*.021
			var b:=X*cos(v)*.0093+Z*sin(v)*.021
			quad(a+Y*y,b+Y*y,b+Y*(y+.014),a+Y*(y+.014),a+b,HIDE if j%2 else INK)
	ring(-Y*.062,Z*.019,Y*.019,.006,LIGHT)
	rod(Y*.055,Y*.073,.026,IRON,true)
	blade(Y*.068,Y*.238,Z*.035,X*.009,.36)

func baldric()->void:
	# Высоты перевязи сняты на исходной модели Ноя в позе покоя.
	var a:=Vector3(-.092,1.083,.095)
	var b:=Vector3(-.069,1.013,.126)
	rod(a,b,.022,HIDE)
	rod(a-X*.020,a+X*.020,.005,STUD,true)
	rod(a-X*.020,b-X*.020,.004,STUD,true)
	rod(a+X*.020,b+X*.020,.004,STUD,true)
	rod(b-X*.020,b+X*.020,.005,STUD,true)
	for j:int in 4:
		var foot:=Vector3(-.058+.039*j,1.022-.013*j,.131)
		var up:=Vector3(.19,1.,-.24).normalized()
		var tip:=foot-up*.109-Z*.024
		rod(foot-Z*.018,tip-Z*.008,.018,INK,false,.004)
		blade(foot,tip,X*.018,Z*.006,.27)
		var cap:=foot+up*.081
		rod(foot,cap,.010,INK)
		bind(foot,cap,.012,5,OAK)
		rod(foot-up*.008,foot+up*.019,.020,HIDE)
		rod(foot+up*.017,foot+up*.023,.020,STUD,true)
		rod(foot+Z*.018,foot+Z*.023,.004,ROPE,true)
		ring(cap+up*.009,X*.012,up*.013,.0048,LIGHT)

func cross()->void:
	rod(-Y*.139,Y*.105,.018,INK)
	bind(-Y*.116,Y*.077,.020,10,HIDE)
	rod(-Y*.144,-Y*.101,.037,IRON,true,.021)
	rod(-Y*.181,-Y*.144,.018,LIGHT,true,.037)
	rod(Y*.071,Y*.089,.023,STUD,true)
	for side:int in [-1,1]:
		var p:=Y*.105
		var q:=p+Z*.128*side+Y*.006
		rod(p,q,.021,IRON,true,.012)
		rod(q,q+Z*.022*side+Y*.004,.012,LIGHT,true,.022)
	blade(Y*.108,Y*.859,Z*.035,X*.011,.76)
	for i:int in [-1,1]:
		rod(Y*.124+X*.010*i,Y*.603+X*.008*i,.005,FOLD,true,.002)

func beard()->void:
	rod(-Y*.304,Y*.646,.023,OAK,false,.027,10)
	bind(-Y*.257,Y*.197,.026,19,HIDE)
	for y:float in [-.301,-.278,.192,.46,.484,.661]:
		rod(Y*y,Y*(y+.017),.029,IRON,true)
	ring(-Y*.359,Y*.079,Z*.034,.005,HIDE,false)
	bind(Y*.357,Y*.464,.029,6,"744429")
	rod(Y*.503,Y*.662,.049,FOLD,true)
	rod(Y*.51,Y*.651,.052,IRON,true)
	# Сечение от обуха к бородке. Нижний край открыт под пальцы, у носка сходит в остриё.
	var top:Array[Vector3]=[Y*.655-Z*.069,Y*.645,Y*.655+Z*.069,Y*.682+Z*.108,Y*.702+Z*.192]
	var low:Array[Vector3]=[Y*.548-Z*.069,Y*.534,Y*.513+Z*.069,Y*.442+Z*.099,Y*.367+Z*.133]
	var radii:=[.031,.041,.025,.014,.002]
	for side:int in [-1,1]:
		var n:=X*side
		for i:int in 4:
			var a:Vector3=top[i]+n*radii[i]
			var b:Vector3=top[i+1]+n*radii[i+1]
			var c:Vector3=low[i+1]+n*radii[i+1]
			var d:Vector3=low[i]+n*radii[i]
			var coat:String=[IRON,"554238","634839",LIGHT][i]
			if i==3:
				# Дуговой клинок. Обе щеки сводятся на кромке у метки попадания.
				var last_inner:=a
				var last_edge:=b-Z*.039
				for k:int in range(1,11):
					var u:=float(k)/10.
					var p:=a.lerp(d,u)
					var q:=b.lerp(c,u)+Z*(.055*sin(PI*u)-.039*(1.-u))
					var inner_a:=last_inner.lerp(last_edge,.78)
					var inner_b:=p.lerp(q,.78)
					quad(last_inner,p,inner_b,inner_a,n,IRON,true)
					quad(inner_a,inner_b,q,last_edge,n,LIGHT,true)
					quad(last_edge,q,q-n*.002,last_edge-n*.002,Z,KEEN,true)
					last_inner=p
					last_edge=q
				b-=Z*.039
			else:quad(a,b,c,d,n,coat,true)
			quad(a,b,top[i+1]-Z*(.039 if i==3 else 0.),top[i],Y,IRON,true)
			quad(c,d,low[i],low[i+1],-Y,FOLD,true)
			if i==0:quad(d,a,top[0],low[0],-Z,IRON,true)

		rod(Y*.591+n*.038,Y*.591+n*.057,.013,STUD,true,.009)
		tri(Y*.572+Z*.071+n*.026,Y*.567+Z*.07+n*.026,Y*.586+Z*.124+n*.019,n,FOLD,true)

func panel(x:float,y:float,h:float)->Vector3:
	return Vector3(x,y,.148-.051*x*x/(.339*.339)+h)

func board()->void:
	# Форма и выпуклость по посадке щита и координатам сколов.
	var widths:=[.003,.146,.245,.313,.346,.349,.34]
	var levels:=[-.495,-.35,-.223,-.083,.062,.197,.355]
	for j:int in 6:
		for i:int in range(-6,6):
			var x:=float(i)/6.
			var u:=float(i+1)/6.
			var a:=panel(widths[j]*x,levels[j],0.)
			var b:=panel(widths[j]*u,levels[j],0.)
			var c:=panel(widths[j+1]*u,levels[j+1],0.)
			var d:=panel(widths[j+1]*x,levels[j+1],0.)
			quad(a,b,c,d,Z,"593b2b" if j<4 else "5f4231")
			quad(a-Z*.031,b-Z*.031,c-Z*.031,d-Z*.031,-Z,"66412c")
			if j==5:rod(d-Z*.006,c-Z*.006,.022,IRON,true)
			if i==-6 or i==5:
				var p:=a if i==-6 else b
				var q:=d if i==-6 else c
				rod(p-Z*.008,q-Z*.008,.021,FOLD,true)
				rod(p+Z*.004,q+Z*.004,.015,IRON,true)
				rod(q+Z*.013,q+Z*.023,.011,STUD,true,.007)
	# Потёртая перевязь шевроном. Без герба, которого нет на рисунке.
	for side:int in [-1,1]:
		for i:int in 6:
			var u:=i*.053
			var v:=u+.053
			var y:=.21-u*.78
			var h:=.21-v*.78
			quad(panel(side*u,y,.003),panel(side*v,h,.003),panel(side*v,h-.095,.003),panel(side*u,y-.095,.003),Z,"9a876a")
			quad(panel(side*u,y-.108,.003),panel(side*v,h-.108,.003),panel(side*v,h-.128,.003),panel(side*u,y-.128,.003),Z,"947753")
			if i%2==1:
				var nail:=panel(side*u,.308,.002)
				rod(nail,nail+Z*.014,.012,LIGHT,true,.006)
		for y:float in [-.125,.125]:
			rod(panel(.25*side,y,-.041),panel(0.,y,-.041),.021,OAK)
	rod(-Y*.134,Y*.134,.019,HIDE)
	for side:int in [-1,1]:
		rod(Y*side*.125,Y*side*.125+Z*.116,.016,FOLD,true)

func yew()->void:
	# Концы строго совпадают с динамическими креплениями тетивы.
	rod(-Y*.108,Y*.108,.017,INK)
	bind(-Y*.098,Y*.098,.019,9,"70442d")
	for side:int in [-1,1]:
		var limb:Array[Vector3]=[Y*.089*side,Y*.181*side+Z*.012,Y*.29*side-Z*.008,Y*.38*side-Z*.052,Y*.482*side-Z*.119,Y*.536*side-Z*.132,Y*.574*side-Z*.121]
		for i:int in 6:
			var a:=limb[i]
			var b:=limb[i+1]
			var w:=.018-i*.0018
			rod(a,b,w,"8e5632",false,w-.0015)
			rod(a+Z*w,b+Z*(w-.0015),.004,ROPE)
			if i in [0,3,5]:bind(a,a.lerp(b,.55),w+.003,4,"cfb282")
		rod(limb[6],limb[6]+Y*.02*side+Z*.009,.011,INK,false,.003)

func reeds()->void:
	rod(-Y*.239,Y*.209,.057,"65412a",false,.082,12)
	rod(Y*.207,Y*.214,.074,INK)
	for i:int in 12:
		var v:=X*cos(i*TAU/12.)+Z*sin(i*TAU/12.)
		rod(-Y*.226+v*.056,Y*.197+v*.081,.005,"886041")
	bind(-Y*.236,-Y*.186,.065,4,HIDE)
	bind(Y*.135,Y*.199,.089,4,HIDE)
	rod(Y*.194,Y*.213,.088,ROPE,false,.082)
	bind(Y*.084,Y*.124,.084,3,"a57b45")
	for i:int in 6:
		var a:=i*TAU/6.
		var v:=X*cos(a)+Z*sin(a)
		var origin:=v*.033+Y*.172
		var end:=v*.084+Y*(.423+.037*sin(i*2.7))
		var direction:=origin.direction_to(end)
		rod(origin,end,.005,ROPE)
		for j:int in 3:
			var vein:=v.rotated(direction,j*TAU/3.)
			var p:=end-direction*.119
			var q:=end-direction*.017
			var n:=vein.cross(direction)
			for side:int in [-1,1]:
				quad(p,p+vein*.018+direction*.037,q+vein*.02,q,n*side,"b99766" if i%2 else "dcc7a5")
				quad(q,q+vein*.02,q+vein*.019-direction*.019,q-direction*.019,n*side,"784435")
