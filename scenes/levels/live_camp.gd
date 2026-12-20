extends "res://scenes/exploration/exploration.gd"
## Самостоятельный игровой полигон. Запускается вместо меню, не трогает сюжетное прохождение.
const Layout = preload("res://scenes/levels/camp_grid.gd")
const CampWorld = preload("res://scenes/levels/camp_world.gd")
const Session = preload("res://tools/camp_session.gd")
var session := Session.new()
var layout: Layout = session.layout
var profile := "user://live_camp/"
var destination := ""


func _ready() -> void:
	session.prepare(profile)
	_zoom = 7.0
	_prepare_scene()
	_camera.rotation_degrees = preload("res://scenes/levels/forest/atlas.gd").VIEW
	session.start()
	_start_play()
	_show_service("Костёр — еда · Стойка — бой")


func _setup_environment() -> void:
	super()
	for child: Node in get_children():
		if child is WorldEnvironment:
			child.environment.ambient_light_color = Color(1, .94, .86)
			child.environment.ambient_light_energy = .59
		if child is DirectionalLight3D:
			child.look_at(Vector3(1., -1.25, -.11), Vector3.UP)
			child.light_energy = 2.1
			child.light_cull_mask = 1
			child.shadow_bias = .02
			child.shadow_normal_bias = .4
			child.directional_shadow_max_distance = 68.


func _make_view() -> WorldView:
	destination = ""
	var camp := CampWorld.new()
	camp.layout = layout
	camp.cam = _camera
	return camp


func _click_hit(hit: FigurePick, run: bool, part: String) -> void:
	destination = ""
	if WorldState.combat.is_empty() and part == "body" and hit.fallen < 0 and hit.person.is_empty():
		var id := str(layout.footprint.get(hit.cell, ""))
		if id != "":
			if Actions.can_start(id):
				_submit("action:" + id)
				return
			var approach := layout.approach(id, WorldState.noah_cell())
			if approach.x < 0 or approach == WorldState.noah_cell():
				_show_service("Сейчас недоступно")
				return
			if _confirm_move():
				_submit("move:%d,%d%s" % [approach.x, approach.y, ",run" if run else ""])
				destination = id
			return
	super(hit, run, part)


func _on_ticked() -> void:
	super()
	if not destination.is_empty() and WorldState.path.is_empty():
		var id := destination
		destination = ""
		if Actions.can_start(id):
			_submit("action:" + id)


func _update_look() -> void:
	# Пока мышь осталась на стойке, Ной смотрит на набегающих, а не за спину.
	if not WorldState.combat.is_empty() and not _view._battle_hover:
		return
	super()
