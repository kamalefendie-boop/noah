extends Node
## Показывает только наблюдаемые изменения. Цель наведения и её материал остаются у WorldView.
const Props = preload("res://scenes/levels/camp_utensils.gd")
const Painted = preload("res://scenes/levels/camp_objects.gd")
## Что меняется → событие звука (data/sounds.json).
const EVENTS: Dictionary[String, String] = {"butt": "pour_water", "cask": "empty_cask", "pots": "pots_fall",
		"flap": "tent_flap"}
var _bodies: Dictionary[String, MeshInstance3D] = {}
var _kinds: Dictionary[String, String] = {}
var _shown: Dictionary[String, String] = {}
var _lights: Array[String] = []
var _time: float = 0.0
var _sound: Dictionary[String, AudioStreamWAV] = {}


static func kind_of(item: Dictionary) -> String:
	var states: Array = item.get("states", [])
	if item.has("closes"):
		return "flap"
	if "knocked" in states:
		return "pots"
	if "out" in states and "lit" in states:
		return "fire" if item.get("kind") == "fire" else "lantern"
	if "full" in states and "empty" in states:
		return "butt" if item.get("visual") == "water" else "cask"
	if "sawn" in states:
		return "lance"
	return ""


static func visible_state(kind: String, state: String, near: bool) -> String:
	match kind:
		"cask": return "empty" if state == "empty" else "full"
		"lance": return "sawn" if near and state == "sawn" else "ok"
	return state


func bind(view: WorldView) -> void:
	for item: Dictionary in ArcData.objects():
		var id: String = item.id
		var kind: String = kind_of(item)
		if kind.is_empty() or not view._object_bodies.has(id):
			continue
		var body: MeshInstance3D = view._object_bodies[id]
		_kinds[id] = kind
		_bodies[id] = body
		if kind in ["fire", "lantern"]:
			_lights.append(id)
		if kind == "fire":
			_lift_cauldron(view, body)
		if kind not in ["cask", "butt", "lance"] or not body.has_node("Appearance"):
			body.layers = 0
			body.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			if body.has_node("Appearance"):
				body.get_node("Appearance").hide()
	_sync(false)


## В учебной сцене котёл и очаг занимают одну клетку. Ставим котёл над огнём.
func _lift_cauldron(view: WorldView, body: MeshInstance3D) -> void:
	for node: Node in view.get_children():
		if not node is MeshInstance3D or not node.mesh is CylinderMesh:
			continue
		if not is_equal_approx(node.mesh.height, .7) or not node.position.is_equal_approx(body.position - Vector3.UP * .1):
			continue
		node.position.y = .99
		var legs := Props.new()
		body.add_child(legs)
		for i: int in 3:
			var dir := Vector3.RIGHT.rotated(Vector3.UP, TAU * i / 3.0)
			legs._vessel(legs, dir * .34 - Vector3.UP * .11, .04, .035, .68, Props.IRON)
		return


func _process(delta: float) -> void:
	_time += delta
	_sync(not RunState.building and not RunState.simulating and not Replay.skipping_path())
	for id: String in _lights:
		var model: Node3D = _bodies[id].get_node("State")
		var flame: Node3D = model.get_node_or_null("Flame")
		if flame != null:
			flame.scale.y = flame.scale.x * (1.0 + .13 * sin(13.0 * _time) + .09 * sin(21.0 * _time))
		var smoke: Node3D = model.get_node_or_null("Smoke")
		if smoke != null:
			for puff: MeshInstance3D in smoke.get_children():
				var t: float = fposmod(_time * .46 + puff.get_index() / 4.0, 1.0)
				# Дым огибает край котла, затем его уносит вправо по экрану.
				var drift: float = .24 + .62 * t + .05 * sin(10.0 * t)
				puff.position = Vector3(drift, t * 1.66, -drift + .06 * cos(8.0 * t))
				puff.scale = Vector3.ONE * (.45 + 1.25 * t)
				puff.transparency = 1.0 - .58 * sin(PI * t)


func _sync(feedback: bool) -> void:
	for id: String in _bodies:
		var kind: String = _kinds[id]
		if not Actions.object_cells.has(id):
			continue
		var near: bool = kind == "lance" and Rules.dist(WorldState.noah_cell(), Actions.object_cells[id]) <= Actions.NEAR
		var state: String = visible_state(kind, str(WorldState.objects.get(id, "")), near)
		if _shown.get(id) == state:
			continue
		var body: MeshInstance3D = _bodies[id]
		var old: Node3D = body.get_node_or_null("State")
		if old != null:
			body.remove_child(old)
			old.queue_free()
		var model := Props.new()
		model.name = "State"
		model.position.y = -.45
		body.add_child(model)
		_build(model, kind, state, body.get_node_or_null("Appearance"))
		if feedback and _shown.has(id) and kind != "lance" and body.is_visible_in_tree():
			_respond(model, kind, state)
		_shown[id] = state


func _build(model: Props, kind: String, state: String, original: Node3D) -> void:
	match kind:
		"fire", "lantern":
			_hearth(model, kind == "lantern", state == "out")
		"pots":
			for i: int in 4:
				var pot := model._put(model, "cook_pot", Vector3.UP * i * .12, 0., Vector3.ONE * (1.05 - .05 * i))
				pot.rotation.y = i * 1.3
				if state == "knocked":
					var angle: float = i * 2.4
					pot.position = Vector3(.38 * cos(angle), .03, .38 * sin(angle))
					pot.rotation = Vector3(.16 + .87 * (i % 2), angle, .24)
		"flap":
			for side: int in [-1, 1]:
				model._box(Vector3(side * .56, .8, 0), Vector3(.06, 1.6, .06), Props.OAK)
			model._box(Vector3.UP * 1.55, Vector3(1.25, .08, .08), Props.RIM)
			var h: float = 1.45 if state == "closed" else .18
			for i: int in 7:
				model._box(Vector3((i - 3) * .15, 1.5 - h * .5, (i % 2) * .045),
						Vector3(.16, h, .065), "906048" if i % 2 == 0 else "70442e")
		"butt":
			if original is Painted:
				(original as Painted).show_low(state == "empty")
			else:
				model._vessel(model, Vector3.UP * .33, .40, .45, .66, Props.OAK)
				model._vessel(model, Vector3.UP * .67, .41, .41, .02, "211816" if state == "empty" else "3f5a66")
		"cask":
			if original is Painted:
				(original as Painted).show_full(state != "empty")
				return
			if original != null:
				original.visible = state != "empty"
			if original == null or state == "empty":
				model._vessel(model, Vector3.UP * .41, .32, .36, .82, Props.OAK)
				for y: float in [.1, .7, .82]:
					model._vessel(model, Vector3.UP * y, .37, .37, .05, Props.IRON)
				model._vessel(model, Vector3.UP * .85, .33, .33, .02, "211816" if state == "empty" else Props.RIM)
				if state == "empty":
					model._vessel(model, Vector3(.51, .04, 0), .3, .3, .05, Props.RIM)
		"lance":
			if original == null:
				model._vessel(model, Vector3.UP * .87, .04, .035, 1.74, Props.OAK)
				model._vessel(model, Vector3.UP * 1.86, .09, 0., .26, "b0a18a")
			if state == "sawn":
				model._vessel(model, Vector3.UP * .66, .05, .05, .04, "e3bf92")
			if original != null:
				model.rotation = original.rotation


func _hearth(model: Props, lantern: bool, out: bool) -> void:
	if lantern:
		model._put(model, "lantern_post_out" if out else "lantern_post")
	else:
		if not out:
			model.add_to_group(FireSound.GROUP)  # погас — модель меняется, и огонь смолкает
		model._vessel(model, Vector3.UP * .055, .46, .42, .1, "29211e")
		for i: int in 9:
			var dir := Vector3.RIGHT.rotated(Vector3.UP, TAU * i / 9.0)
			model._vessel(model, dir * .43 + Vector3.UP * .09, .153, .113, .16, "615853")
			model._vessel(model, dir * (.12 + (i % 3) * .075) + Vector3.UP * .14,
					.074, .054, .075, "bc5326" if i % 2 == 0 else "4a2d24")
	var plume := Node3D.new()
	plume.name = "Smoke" if out else "Flame"
	model.add_child(plume)
	plume.position.y = .18
	if lantern:
		plume.position = Vector3(.24, 1.27, 0)
		plume.scale = Vector3.ONE * .16
	if out:
		for i: int in 4:
			var puff := SphereMesh.new()
			puff.radius = .17
			puff.height = .32
			puff.radial_segments = 8
			puff.rings = 4
			var part: MeshInstance3D = model._piece(plume, puff, Vector3.ZERO, "d3cdc2")
			(part.material_override as StandardMaterial3D).shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			part.transparency = 1.0
		return
	for i: int in 3:
		var flame := CylinderMesh.new()
		flame.top_radius = 0.0
		flame.bottom_radius = .14
		flame.height = .55 if i == 1 else .32
		flame.radial_segments = 6
		var part: MeshInstance3D = model._piece(plume, flame,
				Vector3((i - 1) * .14, flame.height * .5, 0), "ffd287" if i == 1 else "e17329")
		(part.material_override as StandardMaterial3D).shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func _respond(model: Node3D, kind: String, state: String) -> void:
	if kind == "flap":
		model.position.y += .4 if state == "closed" else -.2
		model.create_tween().tween_property(model, "position:y", -.45, .22).set_trans(Tween.TRANS_SINE)
	elif kind == "pots":
		model.scale = Vector3(.43, 1.4, .43)
		model.create_tween().tween_property(model, "scale", Vector3.ONE, .24).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	# Записанный звук — от самого предмета (#538); нет файла — короткий собранный кодом, как раньше.
	if Sfx.files.has(EVENTS.get(kind, "")):
		Sfx.play_at(EVENTS[kind], (model.get_parent() as Node3D).global_position)
		return
	if not _sound.has(kind):
		_sound[kind] = _cue(kind)
	var audio := AudioStreamPlayer.new()
	audio.stream = _sound[kind]
	audio.bus = &"Effects" if AudioServer.get_bus_index(&"Effects") >= 0 else &"Master"
	audio.volume_db = -13
	add_child(audio)
	audio.finished.connect(audio.queue_free)
	audio.play()


## Короткие эффекты без внешних записей и без обращения к генератору мира.
static func _cue(kind: String) -> AudioStreamWAV:
	const RATE: int = 22050
	var frames := PackedByteArray()
	frames.resize(RATE)
	for i: int in (RATE >> 1):
		var t: float = float(i) / RATE
		var hiss: float = fposmod(sin(i * 12.9898) * 43758.5453, 1.0) - .5
		var v: float = hiss * exp(-6.0 * t)
		if kind == "pots":
			v = 0.
			for j: int in 3:
				var age: float = t - j * .091
				if age >= 0.0:
					v += .36 * exp(-17.0 * age) * (sin(age * (5360 + 421 * j)) + sin(age * 9371))
		elif kind == "flap":
			v = .28 * v + .26 * sin(t * (2110. - t * 1790.)) * sin(PI * t * 2.)
		frames.encode_s16(i * 2, int(clampf(v, -.99, .99) * 32767 * minf(1., (0.5 - t) * 50.)))
	var wave := AudioStreamWAV.new()
	wave.format = AudioStreamWAV.FORMAT_16_BITS
	wave.mix_rate = RATE
	wave.data = frames
	return wave
