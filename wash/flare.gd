extends RefCounted
## Огонь на разлитом масле. У каждого языка своя фаза, свет общий для одного очага.
const Bank := preload("res://wash/cinders.gd")
const Hearth := preload("res://wash/hearth.gd")
var jets: ArrayMesh
var groups: Dictionary={}
var spills: Array[Dictionary]=[]


static func envelope(t: float, distance: float) -> float:
	var lag:=.12*distance
	return smoothstep(lag,lag+.21,t)


static func cluster(sources: Array[Vector3], point: Vector3) -> int:
	var best:=INF
	var index:=-1
	for i: int in sources.size():
		var d:=(point-sources[i]).slide(Vector3.UP).length_squared()
		if d<best:
			index=i
			best=d
	return index


## При повторном поджоге той же клетки продолжаем с её остаточного жара.
func revive(oil: Node3D, key: String, idx: int) -> bool:
	for film: Dictionary in spills:
		if film.key!=key or film.group!=idx or not is_instance_valid(film.node): continue
		if is_instance_valid(film.source) and film.source==oil: return true
		film.source=oil
		film.heat=film.intensity
		film.t=0.
		film.dying=0.
		return true
	return false


func ignite(parent: Node3D, oil: Node3D, point: Vector3, key: String, sources: Array[Vector3], side: float) -> void:
	if not InkFx.can_show(): return
	var idx:=cluster(sources,point)
	if idx<0 or revive(oil,key,idx): return
	if jets==null: jets=Bank._jets()
	if not groups.has(idx):
		var lamp:=OmniLight3D.new()
		lamp.light_color=Color("ff963f")
		lamp.light_specular=.24
		lamp.light_energy=0.
		lamp.omni_range=2.5
		lamp.shadow_enabled=false
		parent.add_child(lamp)
		groups[idx]={"lamp":lamp,"mass":0.,"sum":Vector3.ZERO}
	var seed_bytes:=key.sha256_buffer()
	var phase:=float(seed_bytes[1])*.097
	var spread:=(point-sources[idx]).slide(Vector3.UP)
	var distance:=spread.length()
	var hot:=point+spread.normalized()*.09*side
	var shape:=MeshInstance3D.new()
	shape.mesh=jets
	shape.custom_aabb=AABB(Vector3(-.8,-.06,-.8),Vector3(1.6,1.3,1.6))
	shape.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var shade:=ShaderMaterial.new()
	shade.shader=Hearth.FLAME
	shade.render_priority=Hearth.TONGUES
	shade.set_shader_parameter("fire_ink",preload("res://assets/fx/fx_fire_loop_a.png"))
	shape.material_override=shade
	parent.add_child(shape)
	shape.global_position=hot+Vector3.UP*.025
	shape.rotation.y=phase
	shape.hide()
	var height:=(.87+.52*float(seed_bytes[2])/255.)*smoothstep(.07,.72,distance)
	spills.append({"node":shape,"ink":shade,"source":oil,"phase":phase,"reach":distance,
		"t":.45 if Replay.active or Settings.calm_flashback_on() else 0.,"group":idx,
		"key":key,"heat":0.,"intensity":0.,"height":height,"wide":1.68*side,"dying":0.})


func tick(dt: float, sky: Vector4, dusk: float, rain: float) -> void:
	if groups.is_empty(): return
	for group: Dictionary in groups.values():
		group.mass=0.
		group.sum=Vector3.ZERO
	for i: int in range(spills.size()-1,-1,-1):
		var film:=spills[i]
		var piece: MeshInstance3D=film.node
		if not is_instance_valid(piece):
			spills.remove_at(i)
			continue
		var alive:bool=is_instance_valid(film.source) and not film.source.is_queued_for_deletion()
		if alive:
			film.t+=dt
		else:
			film.dying+=dt
			if film.dying>=.27:
				piece.queue_free()
				spills.remove_at(i)
				continue
		var u:float=(film.t+film.dying)*5.12+film.phase
		var lift:=.5+.28*sin(u)+.22*sin(1.72*u)
		var intensity:=lerpf(film.heat,1.,envelope(film.t,film.reach))*(1.-smoothstep(0.,.27,film.dying))
		film.intensity=intensity
		var heat:=intensity*(1.-.42*rain)
		var width:float=film.wide*lerpf(.36,1.,sqrt(intensity))
		var scale_y:float=film.height*(.79+.32*lift)*sqrt(heat)
		piece.visible=scale_y>.025
		piece.scale=Vector3(width,maxf(.015,scale_y),width)
		film.ink.set_shader_parameter("squall",sky)
		film.ink.set_shader_parameter("flow",Vector4(u,film.t,lift,lerpf(1.04,1.37,dusk)))
		film.ink.set_shader_parameter("burn",sqrt(intensity))
		var amount:float=(.73+.31*lift)*heat*film.height
		if alive:
			var surface:ShaderMaterial=film.source.material_override if film.source is MeshInstance3D else film.source.coat
			if surface!=null:
				surface.set_shader_parameter("flame_heat",amount)
		var group:Dictionary=groups[film.group]
		group.mass+=amount
		group.sum+=piece.global_position*amount
	for index: int in groups.keys():
		var group: Dictionary=groups[index]
		var lamp: OmniLight3D=group.lamp
		if group.mass>.001:
			lamp.global_position=group.sum/group.mass+Vector3.UP*.40
			lamp.light_energy=(.65+.87*dusk)*(1.-exp(-group.mass*.56))
		else:
			lamp.light_energy=0.
			if not spills.any(func(s:Dictionary)->bool: return s.group==index):
				lamp.queue_free()
				groups.erase(index)


func reset() -> void:
	for group: Dictionary in groups.values():
		if is_instance_valid(group.lamp):group.lamp.queue_free()
	for film: Dictionary in spills:
		if is_instance_valid(film.node):film.node.queue_free()
	groups.clear()
	spills.clear()
