extends Node
const Leaf = preload("res://scenes/afterlife/leaf.gd")
var pending: Dictionary = {}
var card: Control
var ghost: Node3D
var left := 0.
var remaining := 0.
var minute := -1
var last := -100000
var warned := {}
var snd := AudioStreamPlayer.new()
var recent: Array[String] = []
var last_sound := -100000
var apparition := Vector2i.ZERO
var witness := ""
var clip: Tween


func _ready() -> void:
	snd.bus = &"Effects"
	add_child(snd)
	LoopManager.death_presenting.connect(_remember)
	Sfx.effect_heard.connect(_listen)


# Не запоминаем интерфейс, эхо самой смерти и звуки других сцен.
func _listen(event: String, stream: AudioStream) -> void:
	if Replay.active or Sfx.hidden() or event.begins_with("death") or event.begins_with("ui"):
		return
	var path := stream.resource_path
	if not path.begins_with("res://assets/sound/effects/") or stream.get_length() > 5.:
		return
	if WorldState.step-last_sound > 4*Clock.STEPS_PER_MINUTE:
		recent.clear()
	last_sound = WorldState.step
	recent.append(path.get_file())
	if recent.size() > 2:
		recent.pop_front()


func _remember(_info: Dictionary) -> void:
	var d := Head.last_death()
	if d.has("leaf") and not recent.is_empty() and WorldState.step-last_sound <= 4*Clock.STEPS_PER_MINUTE:
		d.leaf.sounds = recent.duplicate()
	restart("presenting")


func _play(name_in_bank: String) -> void:
	if name_in_bank.get_file() != name_in_bank or name_in_bank.get_extension() not in ["ogg","wav","mp3"]:
		return
	var path := "res://assets/sound/effects/" + name_in_bank
	if ResourceLoader.exists(path):
		snd.stream = load(path)
		snd.pitch_scale = .78
		snd.volume_db = -8.
		snd.play()


func _stop() -> void:
	if clip != null and clip.is_valid():
		clip.kill()
	snd.stop()


func restart(reason: String) -> void:
	minute = -1
	last = -100000
	warned.clear()
	recent.clear()
	last_sound = -100000
	_stop()
	if is_instance_valid(card):
		card.queue_free()
		card = null
	if is_instance_valid(ghost):
		ghost.queue_free()
		ghost = null
	pending = Head.last_death() if reason == "death" else {}


func advance(view: WorldView, hud: Hud, dt: float, busy: bool) -> void:
	var blocked := busy or not DeathTrace.echo_allowed() or Replay.active or World.skipping or Body.asleep() or Dialogues.is_open() or not WorldState.combat.is_empty()
	if is_instance_valid(ghost):
		left -= dt
		if left <= 0. or blocked or not InkRecord.visible_cell(apparition) or not Perception.can_see("noah", witness):
			ghost.queue_free()
			ghost = null
	if is_instance_valid(card):
		card.visible = not blocked
		if not blocked:
			remaining -= dt
			if remaining <= 0.:
				card.queue_free()
				card = null
	if blocked:
		_stop()
		return
	if not pending.is_empty():
		if pending.has("leaf"):
			card = Leaf.new()
			hud.add_child(card)
			card.set_anchors_and_offsets_preset(Control.PRESET_CENTER_RIGHT)
			var w := minf(395., hud.get_viewport().get_visible_rect().size.x*.35)
			card.offset_left = -w-18
			card.offset_right = -18
			card.offset_top = -w*.265
			card.offset_bottom = w*.265
			card.setup(pending)
			remaining = float(InkRecord.cfg.card_seconds)
		pending = {}
	var s := WorldState.step
	var m := floori(float(s-1)/Clock.STEPS_PER_MINUTE)
	if minute == m or Head.life < 2 or WorldState.noah_frozen():
		return
	minute = m
	var here := WorldState.noah_cell()
	var d := InkRecord.near_death(here, warned.merged({here:true}))
	if not d.is_empty():
		warned[Vector2i(d.x,d.y)] = true
		last = m
		Head.noah_thought.emit("foreknown", InkRecord.thought(d))
		var sounds: Array = d.get("leaf",{}).get("sounds",[])
		if sounds.is_empty():
			sounds = ["body_fall_02.ogg" if d.get("heavy", false) else "body_fall_01.ogg"]
		_stop()
		clip = create_tween()
		for sound: String in sounds:
			clip.tween_callback(_play.bind(sound))
			clip.tween_interval(float(InkRecord.cfg.echo_seconds)/sounds.size())
		clip.tween_callback(snd.stop)
		return
	if Settings.calm_flashback or m-last < int(InkRecord.cfg.rest_minutes):
		return
	var echo := InkRecord.vision(s)
	if echo.is_empty():
		return
	var camera := view.get_viewport().get_camera_3d()
	if camera != null and not camera.is_position_in_frustum(WorldView.cell_center(echo.cell) + Vector3.UP):
		return
	apparition = echo.cell
	witness = echo.who
	last = m
	var figures := UnseenGhosts.new()
	view.add_child(figures)
	ghost = figures
	var target: Vector2i = echo.cell
	var who: String = echo.who
	var node := figures.build(str(PersonFigure.table().get(who,who)), 1)
	node.position = WorldView.cell_center(target)
	var from := WorldView.cell_center(WorldState.person_cell(who))
	if from != node.position:
		node.look_at(node.global_position + node.position - from,Vector3.UP,true)
	left = float(InkRecord.cfg.vision_seconds)
	Head.noah_thought.emit("foreknown", str(InkRecord.cfg.phrases.warn))
