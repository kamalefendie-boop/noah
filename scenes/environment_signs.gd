extends Node
## Показывает только наблюдаемые изменения. Цель наведения и её материал остаются у WorldView.
const Props = preload("res://scenes/levels/camp_utensils.gd")
const Painted = preload("res://scenes/levels/camp_objects.gd")
const CaskFall = preload("res://wash/cask_fall.gd")
const SPEAR: PackedScene = preload("res://assets/weapons/spear.glb")
## Что меняется → событие звука (data/sounds.json).
const EVENTS: Dictionary[String, String] = {"butt": "pour_water", "cask": "empty_cask", "pots": "pots_fall",
		"flap": "tent_flap"}
## Языки костра: X, Z от середины и высота.
const FLAMES: Array[Vector3] = [Vector3(-.12, -.06, .5), Vector3(.13, -.02, .42), Vector3(0, .07, .72)]
const SMOKE := Color("d8cbb5d6")
var _bodies: Dictionary[String, MeshInstance3D] = {}
var _kinds: Dictionary[String, String] = {}
var _shown: Dictionary[String, String] = {}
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
		legs._put(legs, "pot_stand", Vector3.DOWN * .45, 0., Vector3(1.4, .68, 1.4))
		return


func _process(_delta: float) -> void:
	_sync(not RunState.building and not RunState.simulating and not Replay.skipping_path())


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
		var live := feedback and _shown.has(id) and body.is_visible_in_tree()
		var original := body.get_node_or_null("Appearance") as Node3D
		if kind == "cask":
			var cask := _painted(model, original, "wine_cask")
			cask.show_full(state != "empty")
			var view := get_parent() as WorldView
			if state == "empty" and view != null and view.wash != null:
				var fall := CaskFall.new()
				model.add_child(fall)
				fall.setup(cask, view.wash, Actions.object_cells[id], live)
		else:
			_build(model, kind, state, original)
		if live and kind != "lance":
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
			model._put(model, "flap_closed" if state == "closed" else "flap_open")
		"butt":
			_painted(model, original, "water_butt").show_low(state == "empty")
		"lance":
			if original == null:
				var spear: Node3D = SPEAR.instantiate()
				model.add_child(spear)
				spear.position.y = .85
			else:
				model.rotation = original.rotation
			if state == "sawn":
				model._put(model, "saw_cut")


## Бочка сюжета уже стоит; на площадке для проверок систем её ставим здесь.
func _painted(model: Props, original: Node3D, kind: String) -> Painted:
	if original is Painted:
		return original as Painted
	var made := Painted.new()
	model.add_child(made)
	made.setup(kind)
	return made


func _hearth(model: Props, lantern: bool, out: bool) -> void:
	if lantern:
		model._put(model, "lantern_post_out" if out else "lantern_post")
	else:
		var pit := model._put(model, "campfire")
		if out:
			pit.get_node("Hot").hide()
		else:
			model.add_to_group(FireSound.GROUP)  # погас — модель меняется, и огонь смолкает
	var plume := Node3D.new()
	plume.name = "Smoke" if out else "Flame"
	model.add_child(plume)
	plume.position = Vector3(.24, 1.25, 0) if lantern else Vector3.UP * .12
	if out:
		_ink(plume, "smoke_loop", Vector3.UP * .45, .5 if lantern else 1.1, SMOKE, 0)
	elif lantern:
		_ink(plume, "fire_loop", Vector3.ZERO, .2, Color.WHITE, 0)
	else:
		for i: int in FLAMES.size():
			var f: Vector3 = FLAMES[i]
			_ink(plume, "fire_loop", Vector3(f.x, f.z * .342, f.y), f.z, Color.WHITE, i * 3)
		var glow := OmniLight3D.new()
		glow.light_color = Color("ff9a48")
		glow.light_energy = 1.5
		glow.omni_range = 3.4
		glow.position.y = .6
		plume.add_child(glow)


## Рисованные кадры огня и дыма — те же, что у больших костров лагеря.
func _ink(parent: Node3D, id: String, at: Vector3, size: float, tint: Color, phase: int) -> void:
	if not parent.is_inside_tree():
		return
	var fx := InkFx.fly(parent, id, parent.global_position + at, Vector3.ZERO, id)
	if fx != null:
		fx.dress(size, tint, phase)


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
