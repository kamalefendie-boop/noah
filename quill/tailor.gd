extends "res://field/belt.gd"
## Один и тот же скелет. Головные уборы и наплечники следуют костям, а не камере.
const STYLE := {
	"spearman":[["brim","plate"],["scarf","beard"],["coif","roll"]],
	"knight":[["brow","scarf"],["coif","plate"],["gorget"]],
	"archer":[["scarf"],["fletch"],["leather","beard"]],
	"beggar":[["beard","roll"],["scarf","locks"],["cap","leather"]],
	"goblin":[["leather"],["earring","scarf"],["mail","roll"]],
	"goblin_archer":[["earring","scarf"],["vane","leather"],["binding"]],
	"goblin_scavenger":[["bundle"],["scarf"],["earring","leather"]],
	"pia":[["wrap"],[],["scarf"]]
}
const METAL=Color("65625a")
const DARK=Color("342c28")
const LIGHT=Color("ada58d")
const CLOTH=[Color("843624"),Color("365557"),Color("8b6134")]
const HEADS=["fletch","brow","brim","coif","locks","beard","cap","earring","mail","vane","binding"]
static var shapes: Dictionary={}
var dye_color: Color

static func apply(model: Node3D,key: String,kit: int) -> void:
	var rig: Skeleton3D=model.find_child("GeneralSkeleton",true,false)
	if rig==null: return
	var id: String=key+str(kit)
	if rig.get_meta(&"dress_key","")==id: return
	for part: Node in rig.get_children():
		if part.has_meta(&"quill"): part.free()
	rig.set_meta(&"dress_key",id)
	if kit<1 or kit>3 or not STYLE.has(key): return
	var skin: Skin
	for part: MeshInstance3D in model.find_children("*","MeshInstance3D",true,false):
		if part.skin!=null and part.has_meta(&"etched"):
			skin=part.skin
			break
	if skin==null: return
	for item: String in STYLE[key][kit-1]:
		var anchor: String="Head" if item in HEADS else "UpperChest"
		var j: int=rig.find_bone(anchor)
		if j<0: continue
		for i: int in skin.get_bind_count():
			if skin.get_bind_name(i)!=StringName(anchor): continue
			var mount:=BoneAttachment3D.new()
			mount.name="Tailor_"+item
			mount.set_meta(&"quill",true)
			rig.add_child(mount)
			mount.bone_idx=j
			var part:=MeshInstance3D.new()
			part.name=item
			part.set_meta(&"costume",true)
			mount.add_child(part)
			var inv: Transform3D=skin.get_bind_pose(i)
			part.transform=inv*Transform3D(Basis.IDENTITY,inv.affine_inverse().origin)
			var label:=id+item
			if not shapes.has(label):
				shapes[label]=load("res://quill/tailor.gd").new().make(key,kit,item)
			part.mesh=shapes[label]
			break

func make(key: String,kit: int,item: String) -> ArrayMesh:
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	dye_color=CLOTH[kit-1]
	var high: bool=key=="knight"
	match item:
		"brim","brow","coif","mail":
			helmet(item,high)
		"beard","locks","cap":
			hair(key,item,kit)
		"scarf","gorget","wrap":
			mantle(key,item)
		"plate","leather":
			shoulder(key,item)
		"fletch","earring","vane","binding":
			trophy(key,item)
		"roll","bundle":
			pack(key,item)
	var mat:=ShaderMaterial.new()
	mat.shader=preload("res://quill/texture.gdshader")
	mat.set_shader_parameter("alloy",item in ["brim","brow","coif","mail","plate","gorget"])
	mat.set_shader_parameter("fleece",item in ["beard","locks"])
	mat.set_shader_parameter("leather",item in ["leather","bundle","binding"])
	var ink:=ShaderMaterial.new()
	ink.shader=preload("res://engraving/line.gdshader")
	ink.set_shader_parameter("width_px",.65)
	mat.next_pass=ink
	st.set_material(mat)
	st.index()
	return st.commit()


func rod(a: Vector3,b: Vector3,r: float,c: Color,end: float=1.,sides: int=7) -> void:
	var pose:=Transform3D(Basis(Quaternion(Vector3.UP,a.direction_to(b))),a)
	ring(pose,r,r,0.,a.distance_to(b),c,sides,end)

# Кольца оболочки без внутренних заглушек. Вылет и подъём кромки задаются отдельно.
func shell(t: Transform3D,rows: Array,paints: Array,lift: float=0.,fold: float=0.,n: int=24) -> void:
	for i: int in n:
		var prev:=Vector3.ZERO
		var prev2:=Vector3.ZERO
		for j: int in rows.size():
			var layer: Array=rows[j]
			var edge:=PackedVector3Array()
			for k: int in 2:
				var a: float=(i+k)*TAU/n
				var wave:=sin(5.*a+.43*j)*.6+cos(8.*a)*.4
				var factor:=1.+fold*wave
				var dy:=lift*(cos(a)+.21*sin(2.*a))*(1.-float(j)/rows.size())
				edge.append(t*Vector3(layer[1]*sin(a)*factor,layer[0]+dy+fold*.074*wave,layer[2]*cos(a)*factor))
			if j:
				var dye: Color=paints[j-1]
				panel(prev,edge[0],edge[1],prev2,dye)
			prev=edge[0]
			prev2=edge[1]

func helmet(kind: String,high: bool) -> void:
	var t:=Transform3D(Basis.IDENTITY,Vector3(0,0,-.013))
	if high and kind=="coif": t=t.scaled_local(Vector3(.973,1.017,.992))
	if kind=="brow":
		# У латника остаётся собственная тулья, меняется только надбровная полоса.
		shell(t,[[.139,.119,.162],[.15,.124,.166],[.176,.121,.163],[.181,.119,.159]],[DARK,METAL,BRASS],.018)
		for j: int in range(-4,5):
			var a:=.34*j
			rod(Vector3(.125*sin(a),.16+.014*cos(a),.162*cos(a)-.013),Vector3(.129*sin(a),.16+.014*cos(a),.167*cos(a)-.013),.006,BRASS)
		return
	if kind=="mail":
		t.origin.y=.03
		shell(t,[[.137,.153,.176],[.154,.164,.18],[.178,.167,.178],[.252,.141,.15],[.311,.088,.1],[.335,.008,.01]],[DARK,HIDE,METAL,METAL,DARK],.016)
		return
	if kind=="brim":
		t.origin.y=.002 if high else .008
		shell(t,[[.117,.12,.143],[.101,.188,.19],[.108,.19,.192],[.115,.187,.189],[.166,.128,.151],[.181,.125,.15],[.189,.124,.149],[.233,.101,.118],[.266,.071,.085],[.28,.031,.039],[.283,.002,.002]],[DARK,DARK,LIGHT,METAL,DARK,BRASS,METAL,METAL,METAL,METAL],.037)
	else:
		shell(t,[[.129,.119,.143],[.143,.125,.154],[.17,.126,.152],[.18,.124,.151],[.23,.106,.129],[.268,.079,.087],[.291,.029,.035],[.296,.0,.0]],[DARK,HIDE,BRASS,METAL,METAL,METAL,DARK],.018)
		for i: int in range(-6,6):
			var a:=i*.21
			var b:=a+.21
			rod(t*Vector3(0,.141+.158*cos(a),.155*sin(a)),t*Vector3(0,.141+.158*cos(b),.155*sin(b)),.007,LIGHT)
	ring(t,.021,.022,.273,.289,DARK,14,.67)
	ring(t,.013,.013,.287,.295,BRASS,12,.57)
	for j: int in 12:
		var a:=j*TAU/12.
		var pin:=Vector3(.125*sin(a),.175+.022*cos(a),.151*cos(a))
		rod(t*pin,t*(pin+Vector3(sin(a),0,cos(a))*.008),.006,BRASS)

func hair(key: String,item: String,kit: int) -> void:
	var archer:=key=="archer"
	var beggar:=key=="beggar"
	var dark:=Color("2d1f1b")
	var mid: Color=[Color("643923"),Color("493329"),Color("7e7059")][kit-1]
	if item=="cap":
		var t:=Transform3D(Basis(Vector3.BACK,-.085),Vector3(0,.01,-.018 if archer else .003))
		shell(t,[[.114,.122,.147],[.14,.135,.157],[.162,.133,.154],[.184,.129,.15],[.23,.12,.136],[.27,.086,.092],[.283,.047,.061],[.284,.001,.001]],[DARK,dye_color.darkened(.24),dye_color,DARK,dye_color,dye_color,dye_color],.025,.036)
		ring(t,.024,.024,.277,.292,DARK,14,.52)
		rod(t*Vector3(.115,.132,-.04),t*Vector3(.13,.01,-.124),.028,dye_color,.39)
		rod(t*Vector3(.13,.01,-.124),t*Vector3(.137,-.043,-.114),.011,dye_color,.08)
		return
	if item=="beard":
		var z:=.105 if beggar else .076
		for i: int in range(-5,6):
			var h:=i/5.
			var tip:=Vector3(.056*h,-.061+.036*absf(h)+.014*sin(i*1.53),z+.024-.038*h*h)
			var root:=Vector3(.061*h,.016+.039*h*h,z+.011-.048*h*h)
			rod(root,tip,.024,dark,.15)
			rod(root+Vector3.BACK*.008,tip+Vector3.BACK*.008,.019,mid.lightened(.061 if i%3==0 else .0),.04)
		return
	for side: int in [-1,1]:
		for i: int in 6:
			var start:=Vector3(side*(.078-.008*i),.069,-.018*i)
			var p:=start+Vector3(side*.016,-.065,-.015)
			var end:=p+Vector3(side*.025,-.082-.006*i,.033)
			rod(start,p,.024,dark)
			rod(p,end,.024,mid,.26)
			rod(p+Vector3(side*.015,0,0),end,.013,mid.lightened(.09),.12)

func mantle(key: String,item: String) -> void:
	var gob:=key.begins_with("goblin")
	var wide: float=1.11 if key=="knight" else .85 if key=="pia" else .94 if gob else 1.
	var t:=Transform3D(Basis(Vector3.BACK,-.13),Vector3(0,.109 if gob else .182,.017 if gob else .015))
	t=t.scaled_local(Vector3(wide,.76 if gob else 1.,wide))
	var c:=dye_color.darkened(.12) if item!="gorget" else METAL
	var rim:=TAN if item!="gorget" else LIGHT
	if item=="wrap":
		t.origin.y-=.027
		t=t.scaled_local(Vector3(1.17,1.12,1.15))
	shell(t,[[-.054,.206,.187],[-.047,.209,.19],[-.038,.207,.19],[-.016,.199,.19],[-.008,.19,.177],[.024,.175,.171],[.033,.161,.156],[.064,.151,.149],[.079,.135,.139],[.06,.104,.103]],[DARK,rim,c,c.darkened(.42),c,c.darkened(.46),c,c.lightened(.064),DARK],-.038,.02 if item=="gorget" else .095,36)
	var pin:=t*Vector3(-.12,-.027,.166)
	rod(pin,pin+Vector3.BACK*.019,.029,BLACK)
	rod(pin+Vector3.BACK*.017,pin+Vector3.BACK*.025,.024,BRASS)
	rod(pin+Vector3.BACK*.024,pin+Vector3.BACK*.028,.014,HIDE)

func shoulder(key: String,item: String) -> void:
	var gob:=key.begins_with("goblin")
	var metal:=item=="plate"
	var side: float=-1. if key in ["archer","goblin_archer","knight"] else 1.
	var x: float=.182 if gob else .242 if key=="knight" else .214
	var t:=Transform3D(Basis(Vector3.BACK,-.37*side),Vector3(x*side,.093 if gob else .135,-.006))
	t=t.scaled_local(Vector3.ONE*(.76 if gob else 1.05 if key=="knight" else .92))
	var c:=METAL.darkened(.15) if metal else HIDE.darkened(.15)
	var rim:=LIGHT if metal else TAN
	for j: int in 3:
		var s:=t.translated_local(Vector3(-side*.012*j,j*.039,0.)).scaled_local(Vector3.ONE*(1.-j*.073))
		shell(s,[[-.009,.143,.165],[.0,.144,.168],[.008,.144,.168],[.054,.129,.15],[.085,.103,.119],[.11,.039,.045],[.111,0.,0.]],[DARK,rim,c,c,c,c],.0,.018,18)
		for a: float in [-.65,.0,.65,1.42]:
			var p:=s*Vector3(.142*side*sin(a),.024,.166*cos(a))
			rod(p,p+s.basis*Vector3(.009*side*sin(a),.003,.009*cos(a)),.007,BRASS)

func trophy(key: String,item: String) -> void:
	var scav:=key=="goblin_scavenger"
	if item=="earring":
		var root:=Vector3(.201,.134,.023) if not scav else Vector3(.196,.077,.066)
		if key=="goblin_archer": root=Vector3(.21,.173,.066)
		rod(root-Vector3(.076,0,0),root,.012,HIDE)
		for j: int in 12:
			var a:=TAU*j/12.
			var b:=TAU*(j+1)/12.
			rod(root+Vector3(.029*sin(a),.031*(cos(a)-1.),0),root+Vector3(.029*sin(b),.031*(cos(b)-1.),0),.005,BRASS)
		rod(root-Vector3.UP*.058,root-Vector3(.015,.119,-.011),.012,Color("d4b481"),.08)
		return
	if item=="binding":
		# Обтянутый ремешком край клобука. Верх остаётся исходным.
		var wrap_t:=Transform3D(Basis(Vector3.BACK,-.08),Vector3(.003,.22,.059))
		shell(wrap_t,[[-.027,.144,.158],[-.022,.146,.16],[-.002,.145,.16],[.004,.145,.157]],[BLACK,HIDE,TAN],.023,.019,30)
		for j: int in range(-4,5):
			var a:=.285*j
			var pin:=wrap_t*Vector3(.146*sin(a),-.012+.023*cos(a),.16*cos(a))
			rod(pin,pin+Vector3.BACK*.006,.006,BRASS)
		return
	# Пара перьев под тесёмкой сбоку от поля шляпы либо шва капюшона.
	var gob:=item=="vane"
	var tie:=Vector3(.113,.147,-.008) if not gob else Vector3(.123,.193,.085)
	var bind_color:=Color("8b3622") if not gob else Color("89683c")
	for j: int in 2:
		var tip:=tie+Vector3(.067+.019*j,.163-.048*j,-.116-.055*j)
		rod(tie,tip,.004,Color("d9b685"),.34)
		for sign_x: int in [-1,1]:
			var edge:=Vector3(.021*sign_x,-.004,.009*sign_x)
			for k: int in 8:
				var u:=.16+.1*k
				var next:=u+.093
				var a:=tie.lerp(tip,u)
				var b:=tie.lerp(tip,next)
				var pigment:=bind_color if sign_x==1 else Color("d2b37c")
				if k in [3,6]: pigment=pigment.darkened(.45)
				panel(a,b,b+edge*sin(PI*next),a+edge*sin(PI*u),pigment)
	rod(tie-Vector3(.028,.03,0.),tie+Vector3(0,.023,0),.014,HIDE)
	rod(tie,tie+Vector3(.009,.013,0),.016,BRASS)

func pack(key: String,item: String) -> void:
	var gob:=key.begins_with("goblin")
	var color:=dye_color if item=="roll" else Color("a18156")
	var t:=Transform3D(Basis(Vector3.BACK,1.65),Vector3(0,.037,-.181 if not gob else -.172))
	if item=="bundle":
		t.origin=Vector3(.044,.412,-.362)
		t.basis=Basis(Vector3.BACK,1.45)
	t=t.scaled_local(Vector3.ONE*(.81 if gob else 1.))
	ring(t,.091,.088,-.235,.235,color,16)
	for side: int in [-1,1]:
		var y:=.234*side
		for i: int in 4:
			var r:=.089-i*.019
			ring(t,r,r,y,y+.003*side,color.darkened(.34 if i%2==0 else 0.),18)
			y+=.003*side
		var b:=side*.149
		ring(t,.096,.095,b-.021,b+.021,BLACK,18)
		ring(t,.097,.097,b-.015,b+.015,HIDE,18)
		bar(t,Vector3(0,b,-.095),Vector3(.04,.023,.009),BRASS)
		rod(t*Vector3(.027,b,.062),t*Vector3(.124,b,.142),.016,HIDE)
