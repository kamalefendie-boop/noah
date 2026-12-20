extends RefCounted
const Atlas = preload("res://scenes/levels/forest/atlas.gd")
const BARK := Color("593c29")
const MOSS := Color("54502c")
const NEEDLE := Color("303522")
const LEAF := Color("696732")
const BIRCH := Color("ad9b7a")
var pen: SurfaceTool
var seed_value: int


func build(id: int) -> ArrayMesh:
	seed_value = 409+id*173
	pen = SurfaceTool.new()
	pen.begin(Mesh.PRIMITIVE_TRIANGLES)
	_build(id)
	return pen.commit()


func _r() -> float:
	seed_value = seed_value*48271%2147483647
	return float(seed_value)/2147483647.


func _tri(a: Vector3,b: Vector3,c: Vector3,color: Color) -> void:
	pen.set_color(color)
	pen.set_normal((b-a).cross(c-a).normalized())
	pen.add_vertex(a)
	pen.add_vertex(c)
	pen.add_vertex(b)


func _wood(a: Vector3,b: Vector3,r: float,end: float,tint: Color,n: int=7) -> void:
	var axis := (b-a).normalized()
	var u := axis.cross(Vector3.RIGHT if absf(axis.x)<.8 else Vector3.UP).normalized()
	var w := axis.cross(u)
	for i: int in n:
		var d := u*cos(TAU*i/n)+w*sin(TAU*i/n)
		var e := u*cos(TAU*(i+1)/n)+w*sin(TAU*(i+1)/n)
		_tri(a+d*r,a+e*r,b+e*end,tint)
		_tri(a+d*r,b+e*end,b+d*end,tint)
		_tri(b,b+d*end,b+e*end,tint)


func _clump(p: Vector3,scale: Vector3,tint: Color) -> void:
	var q := p+Vector3.UP*scale.y
	var prev := p+Vector3.RIGHT*scale.x
	for i: int in range(1,9):
		var next := p+Vector3(cos(i*PI/4.),_r()*.62-.31,sin(i*PI/4.))*scale*(.82+.31*_r())
		_tri(prev,q,next,tint)
		_tri(prev,next,p-Vector3.UP*scale.y*.72,tint.darkened(.23))
		prev = next


func _build(id: int) -> void:
	var h: float = Atlas.HEIGHTS[id]
	var r: float = Atlas.RADII[id]
	var odd: int = id%2
	if id<6 or id in [10,11]:
		var color: Color = BIRCH if id in [2,3] else BARK
		_wood(Vector3.ZERO,Vector3.UP*h,r,r*(.83 if id>=10 else .04),color,12)
		for i: int in 9:
			var dir := Vector3.RIGHT.rotated(Vector3.UP,i*.7+_r()*.18)
			var length := r*(2.+_r()*(1.2 if id>=10 else 4.7))
			var knee := dir*length*.44+Vector3.UP*r*.42
			_wood(Vector3.UP*r*1.3,knee,r*.79,r*.55,color)
			_wood(knee,dir*length,r*.57,.014,BARK)
			_clump(knee+Vector3.UP*r*.43,Vector3(r*.65,r*.38,r*.85),MOSS)
		if id>=10:
			_wood(Vector3.UP*h,Vector3.UP*(h+.018),r*.78,r*.78,Color("a07845"))
			return
	if id<2 or id in [4,5]:
		var old: bool = id<2
		var levels: int = 17 if old else 10
		for j: int in levels:
			var f: float = float(j)/levels
			var height: float = h*lerpf(.41 if old else .29,.99,f)
			for k: int in 8:
				var d := Vector3.RIGHT.rotated(Vector3.UP,j*2.39+k*PI/4.+_r()*.33)
				var side := d.cross(Vector3.UP)
				var start := Vector3.UP*height
				var length: float = (3.52 if old else 1.15)*pow(1.-f,.71)*(.64+.46*_r())
				var tip := start+d*length+Vector3.UP*length*(f*.58-.31-.14*_r())
				_wood(start,tip,r*.23,.013,BARK,4)
				for m: int in 8:
					var v := float(m+1)/9.
					var b := start.lerp(tip,v)
					var spread := length*(.33-.21*v)
					var end := b+side*spread*(1. if m%2 else -1.)+d*spread-Vector3.UP*spread*.46
					var shade := NEEDLE.lightened(_r()*.12)
					_tri(b-side*.08*length,end,b+d*spread,shade)
					_clump(end,Vector3(.68,.53,.74)*spread,shade)
		_clump(Vector3.UP*h*.965,Vector3(.02,.047,.02)*h,NEEDLE)
	elif id in [2,3,6,7]:
		var tall: bool = id<4
		for i: int in 21:
			var d := Vector3.RIGHT.rotated(Vector3.UP,i*2.4)
			var height := h*(.42+.5*_r())
			var start := Vector3.UP*height*(.73 if tall else .04)
			var end := Vector3.UP*height+d*(1.83 if tall else .91)*(.35+.64*_r())
			_wood(start,end,r*.42,.009,BIRCH if tall else BARK)
			for j: int in 6:
				var q := end+Vector3(_r()-.5,_r()-.32,_r()-.5)*(.95 if tall else .51)
				_wood(end,q,.022,.005,BARK,4)
				_clump(q,Vector3(.52,.46,.54)*(1. if tall else .61),LEAF.darkened(.49*_r()))
	elif id<10:
		for i: int in 15:
			var d := Vector3.RIGHT.rotated(Vector3.UP,2.4*i)
			var side := d.cross(Vector3.UP)
			var length := .35+.46*_r()
			for j: int in 12:
				var f := float(j)/12.
				var a := d*length*f+Vector3.UP*h*(1.4*f-f*f)
				_wood(a,a+d*.075+Vector3.UP*h*(1.4-2.*f)/12.,.011,.007,MOSS,3)
				for sign_value: float in [-1.,1.]:
					_tri(a,a+d*.074,a+d*.101+side*.126*sign_value*(1.-f),LEAF)
	elif id<14:
		var axis := Vector3(1,0,-1).normalized().rotated(Vector3.UP,.18 if odd else -.18)
		var middle := Vector3.UP*r
		_wood(middle-axis*2.,middle+axis*2.,r,r*.71,BARK,12)
		for i: int in 19:
			_clump(middle+axis*(_r()*3.65-1.8)+Vector3.UP*r*.86,Vector3(.31,.09,.19),MOSS)
	else:
		_clump(Vector3.UP*h*.38,Vector3(r*1.47,h*.62,r),Color("685b49"))
		for i: int in 12:
			_clump(Vector3.UP*h*.78+Vector3(_r()-.5,0,_r()-.5)*r,Vector3(.29,.14,.27),MOSS)
