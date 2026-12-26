extends MeshInstance3D
## Короткая зарубка из пяти рисунков в плоскости камеры.
const LENGTHS=[.024,.059,.095,.135,.18]
const INK=Color("281910")
const PAPER=Color("fff3c9")
const HONEY=Color("ffb446")
const BLOOD=Color("941d12")
const RED=Color("cd3d21")
const SHADER="""
shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, skip_vertex_transform, shadows_disabled;
instance uniform vec3 heading=vec3(1.,0.,0.);
void vertex(){
	vec3 p=MODELVIEW_MATRIX[3].xyz;
	vec2 d=(VIEW_MATRIX*vec4(heading,0.)).xy;
	d=length(d)>.01 ? normalize(d) : vec2(1.,0.);
	// На отражённой атаке искры по-прежнему летят вверх.
	vec2 n=vec2(-d.y,d.x)*(d.x<0.?-1.:1.);
	vec2 local=mat2(d,n)*VERTEX.xy;
	p.z+=min(.43,max(0.,-p.z-.28));
	VERTEX=p+vec3(local*clamp(-p.z/1.35,.2,1.),VERTEX.z);
	NORMAL=vec3(0.,0.,1.);
}
void fragment(){
	ALBEDO=COLOR.rgb;
	ALPHA=COLOR.a;
}
"""
static var library: Dictionary={}
static var stock: ShaderMaterial
var marks: Array[ArrayMesh]=[]
var age: float
var shown: int=-1
var st: SurfaceTool
var depth: float

static func play(parent: Node3D, result: String, aim: Vector3, d: Vector3) -> void:
	var effect := new()
	effect.visible=false
	effect.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	effect.extra_cull_margin=1.
	parent.add_child(effect)
	effect.global_position=aim-d.normalized()*(.405 if result=="armor" else .16)+Vector3.UP*(-.11 if result=="blood" else .0)
	effect.prepare(result)
	effect._process(0.)
	effect.set_instance_shader_parameter("heading",d.normalized())

func prepare(result: String) -> void:
	if stock==null:
		stock=ShaderMaterial.new()
		stock.shader=Shader.new()
		stock.shader.code=SHADER
	material_override=stock
	if library.has(result):
		marks=library[result]
		return
	for i: int in LENGTHS.size():
		st=SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		depth=0.
		cut(i,result)
		marks.append(st.commit())
	st=null
	library[result]=marks

func _process(delta: float) -> void:
	age+=delta
	for i: int in LENGTHS.size():
		if age<LENGTHS[i]:
			if shown!=i:
				shown=i
				mesh=marks[i]
				visible=true
			return
	visible=false
	queue_free()

# Резец оставляет один широкий край и острую кромку.
func stroke(a: Vector2,b: Vector2,w: float,ink: Color,bias: float=.35) -> void:
	var c:=a.lerp(b,bias)
	var n: Vector2=(b-a).orthogonal().normalized()*w
	var v:=c+n
	var u:=c-n*.72
	depth+=.00018
	st.set_color(ink.srgb_to_linear())
	for p: Vector2 in [a,v,b,a,b,u]:
		st.add_vertex(Vector3(p.x,p.y,depth))

func cut(i: int,result: String) -> void:
	var heavy: bool=result=="blunt"
	var steel: bool=result=="armor"
	var lead:=Vector2(.15 if heavy else -.67,-1.).normalized()
	var side:=lead.orthogonal()
	var t: float=[-.13,-.31,-.23,-.025,.18][i]
	var end: float=[.105,.195,.345,.39,.45][i]
	var w: float=[.025,.037,.023,.014,.006][i]
	var pigment:=HONEY if steel else Color("da8a3c") if heavy else BLOOD
	var start:=lead*t
	var finish:=lead*end
	stroke(start-lead*.04,finish+lead*.032,w*1.35,INK,.57)
	stroke(start,finish,w,pigment,.56)
	stroke(start-side*w*.22,finish-side*w*.15,w*.44,PAPER if steel or i<2 else RED,.48)
	stroke(start+side*.056-lead*.057,finish+side*.057-lead*.15,w*.31,INK,.73)
	if i in [1,2]:
		if steel: stroke(-side*.087-lead*.021,side*.102+lead*.027,.014,PAPER)
		stroke(start-side*.052,finish-side*.045-lead*.12,.008,pigment)
