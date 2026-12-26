extends MeshInstance3D
## Лента живёт отдельно от кости. Сохраняет мировые точки режущей кромки.
const EDGE={
	"spear":Vector3(0,1.382,0), "sword":Vector3(0,.826,0), "heavy_axe":Vector3(0,.594,.156),
	"axe":Vector3(0,.426,.216), "falchion":Vector3(0,.631,-.025),
	"hunter":Vector3(0,.264,0), "thrower":Vector3(0,.238,0)
}
var weapon: Node3D
var edge: Vector3
var brush: bool
var ribbon:=ImmediateMesh.new()
var paint:=ShaderMaterial.new()
var points: Array[Vector3]=[]
var shafts: Array[Vector3]=[]
var ages: Array[float]=[]
var elapsed: float=0.
var last_grip: Vector3
var fade: float=1.
var strength: float=0.
const Burst = preload("res://impact/burst.gd")
var life := .08
const Gear = preload("res://scenes/cast_equipment.gd")
const Motion = preload("res://scenes/combat_motion.gd")
const BROAD = ["sword","falchion","axe","heavy_axe"]
var action: Motion
var current: Dictionary = {}
var sampled: float = 0.0
var lead: float
var tail: float
var broad_head: bool=false
var last_turn: float=0.
var width: float
var crowd := 0.

func bind(item: Node3D,key: String,broad: bool) -> void:
	weapon=item
	edge=EDGE[key]
	brush=broad
	broad_head=key in ["heavy_axe","axe"]
	top_level=true
	global_transform=Transform3D.IDENTITY
	mesh=ribbon
	cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	paint.shader=preload("res://trace/ribbon.gdshader")
	paint.set_shader_parameter("wash",brush)
	paint.render_priority=-2
	width=float(Burst.cfg.trail_width.get(key,.22)) if brush else .106
	life=float(Burst.cfg.trail_life.get(key,.1)) if brush else .064
	paint.set_shader_parameter("axe",broad_head)
	visible=false

# Снимаем положение после модификаторов скелета. Время берём из текущего показа.
func begin(motion: Motion) -> bool:
	finish()
	if motion.event.get("k","")!="hit" or motion.contact<=0. or not is_instance_valid(motion.attacker):
		return false
	if not motion.attacker.is_visible_in_tree() or not is_instance_valid(motion.victim) or not motion.victim.is_visible_in_tree():
		return false
	var gear:=motion.attacker.find_child("Equipment",true,false) as Gear
	if gear==null or not EDGE.has(gear.weapon) or not is_instance_valid(gear.main):
		return false
	action=motion
	crowd = preload("res://watch/formation.gd").density(motion.attacker)
	current=motion.event
	sampled=0.
	bind(gear.main,gear.weapon,gear.weapon in BROAD)
	lead=minf(action.contact*.76,.15 if brush else .115)
	tail=.115 if brush else .075
	RenderingServer.frame_pre_draw.connect(follow)
	return true

func finish() -> void:
	if RenderingServer.frame_pre_draw.is_connected(follow):
		RenderingServer.frame_pre_draw.disconnect(follow)
	action=null
	current={}
	weapon=null
	clear_path()

func _exit_tree() -> void:
	finish()

func follow() -> void:
	if action==null or not is_same(current,action.event) or not is_instance_valid(weapon) or not is_instance_valid(action.victim) or not action.victim.is_visible_in_tree():
		finish()
		return
	var offset:=action.elapsed-action.contact
	if offset>tail+.05:
		finish()
		return
	var dt:=action.elapsed-sampled
	sampled=action.elapsed
	if dt <= 0. and action.landed:
		advance(get_process_delta_time(),false)
	elif offset>=-lead and dt>0.:
		fade=1.-smoothstep(tail,tail+.05,offset)
		advance(dt)

func clear_path() -> void:
	points.clear()
	ages.clear()
	shafts.clear()
	strength=0.
	fade=1.
	last_turn=0.
	ribbon.clear_surfaces()
	visible=false

func advance(dt: float,active: bool=true) -> void:
	if dt<=0.: return
	if not is_instance_valid(weapon) or not weapon.is_visible_in_tree() or dt>.085:
		clear_path()
		return
	elapsed+=dt
	var tip: Vector3=weapon.global_transform*edge
	var axis: Vector3=-weapon.global_basis.y.normalized()
	var limit: float=life * (1. - .21 * crowd)
	var reach: float=(1.34 if broad_head else 1.17) if brush else .47
	reach *= 1. - .39 * crowd
	while not points.is_empty() and elapsed-ages[-1]>limit+.036:
		points.pop_back()
		ages.pop_back()
		shafts.pop_back()
	# При быстром повороте остриё за один кадр проходит больше метра.
	# Убираем разрыв только при скачке самой рукояти.
	if not points.is_empty() and last_grip.distance_to(weapon.global_position)>minf(1.95,.96+dt*28.):
		clear_path()
	if active:
		last_grip=weapon.global_position
		if not points.is_empty():
			var speed: float=points[0].distance_to(tip)/maxf(.001,elapsed-ages[0])
			strength=maxf(strength-dt*9.,smoothstep(3.,10.,speed) if brush else smoothstep(1.9,6.8,speed))
		points.push_front(tip)
		shafts.push_front(axis)
		ages.push_front(elapsed)
	ribbon.clear_surfaces()
	visible=false
	if points.size()<2 or strength<.005 or fade<.01: return
	var start: float=(elapsed-ages[0])/limit
	if start>=.51: return
	var dim := .67 if not Clock.is_daylight(WorldState.step) else 1.
	paint.set_shader_parameter("opacity",dim*fade*strength*(1.-.13*crowd)*(1.-smoothstep(.0,.51,start)))
	var camera:=get_viewport().get_camera_3d()
	var eye:=camera.global_basis.z if camera!=null else Vector3.BACK
	if (broad_head or not brush) and last_turn==0. and points[0].distance_to(points[1])>.072:
		var dot:=eye.cross((points[0]-points[1]).normalized()).dot(shafts[0])
		if absf(dot)>.1: last_turn=signf(dot)
		elif not brush: last_turn=1.
	ribbon.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP,paint)
	var arc: float=0.
	var last:=points[0]
	var stop: bool=false
	for i: int in points.size()-1:
		var a:=points[maxi(i-1,0)]
		var b:=points[i]
		var c:=points[i+1]
		var d:=points[mini(i+2,points.size()-1)]
		var steps: int=clampi(ceili(b.distance_to(c)*12.),2,12)
		for j: int in range(0 if i==0 else 1,steps+1):
			var k: float=float(j)/steps
			var pos:=b.cubic_interpolate(c,a,d,k)
			arc+=pos.distance_to(last)
			last=pos
			var age: float=(elapsed-lerpf(ages[i],ages[i+1],k))/limit
			var u: float=maxf(arc/reach,age)
			var inward:=shafts[i].lerp(shafts[i+1],k).normalized()
			if (broad_head or not brush) and last_turn!=0.:
				# При движении секиры ребром к камере сохраняем толщину штриха.
				var tangent: Vector3=(c-a).lerp(d-b,k)
				var side:=eye.cross(tangent).normalized()*last_turn
				inward=inward*.25+side*.82
			for v: float in [-.27,1.04]:
				ribbon.surface_set_uv(Vector2(u,v))
				ribbon.surface_add_vertex(pos+inward*(width*(1.-.21*crowd)*(v-.11)))
			if u>=1.:
				stop=true
				break
		if stop: break
	ribbon.surface_end()
	visible=arc>.014
