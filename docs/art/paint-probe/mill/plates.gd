extends "res://docs/art/paint-probe/plaza/plaza_capture.gd"
## Неподвижные части каждой постройки, отдельно четыре оси и земля до стыка с площадью.
const AXES: Array[Vector2] = [Vector2(400,512),Vector2(1130,230),Vector2(995,805),Vector2(1330,805)]

func _aim(offset: Vector2) -> void:
	cam.position = CENTER+cam.basis.z*55.+(cam.basis.x*offset.x-cam.basis.y*offset.y)/160.

func _capture() -> void:
	var camp: Node3D = _setup()
	var objects: Dictionary = camp.get("objects")
	camp.call("set_phase",0.)
	var mill: Node3D = objects.mill
	var kitchen: Node3D = objects.kitchen
	var wheel: Node3D = objects.mill_wheel
	var parts: Array[Node3D] = [wheel.get("rotor"),mill.get("gear"),mill.get("pinion"),mill.get("runner")]
	for id: String in objects:
		objects[id].hide()
	var floor_nodes: Array[Node3D] = []
	for child: Node in camp.get_node("Floor").get_children():
		if child is GeometryInstance3D and child.visible:
			floor_nodes.append(child)
			child.hide()
	var env: Environment = camp.get_node("Light").environment
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("849792")
	root.msaa_3d = Viewport.MSAA_4X
	_aim(Vector2.ZERO)
	for i: int in parts.size():
		var node: Node3D = parts[i]
		node.reparent(camp)
		var p: Vector2 = AXES[i]-Vector2(768,512)
		node.global_position = CENTER+(cam.basis.x*p.x-cam.basis.y*p.y)/160.
	for mat: ShaderMaterial in wheel.get("surfaces"):
		mat.set_shader_parameter("river_wheel",false)
	await _shot("mill_drive")
	for node: Node3D in parts:
		node.hide()
	mill.show()
	for inside: bool in [false,true]:
		for mat: ShaderMaterial in mill.get("surfaces"):
			mat.set_shader_parameter("inside",float(inside))
		for j: int in 3:
			for i: int in 2:
				_aim(Vector2(768+1344*i-4144,512+768*j-1848))
				await _shot(("inside" if inside else "shell")+"%d%d"%[i,j])
	mill.hide()
	kitchen.show()
	root.size = Vector2i(1728,1152)
	cam.size = 7.2
	_aim(Vector2(-1744,288))
	await _shot("kitchen_shell")
	for mat: ShaderMaterial in kitchen.get("surfaces"):
		mat.set_shader_parameter("inside",1.)
	await _shot("kitchen_inside")
	kitchen.hide()
	root.size = Vector2i(1536,1024)
	cam.size = 6.4
	for node: Node3D in floor_nodes:
		node.show()
	camp.get_node("Floor/Water").hide()
	for j: int in 3:
		for i: int in 2:
			_aim(Vector2(-3456+1152*i,-768+768*j))
			await _shot("bank%d%d"%[i,j])
	quit()
