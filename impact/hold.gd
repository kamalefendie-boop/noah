extends RefCounted
## Локальная пауза двух клипов. Часы, камера, другие бойцы и летящие штрихи идут дальше.
const Burst = preload("res://impact/burst.gd")
var remaining := 0.0
var pending: Dictionary = {}
var paused_players: Array[Dictionary] = []

static func duration(weapon: String, result: String) -> float:
	if result not in ["armor","blunt","blood","wound"]: return 0.
	return float(Burst.cfg.hold.get(weapon, 0.))

# AnimationPlayer ещё не посчитал кости кадра касания. Дадим ему этот кадр.
func arm(seconds: float, source: AnimationPlayer, target: AnimationPlayer) -> void:
	clear()
	if not is_instance_valid(source): return
	pending = {"a":source, "b":target, "clip":source.assigned_animation, "seconds":seconds}

func start(seconds: float, source: AnimationPlayer, target: AnimationPlayer) -> void:
	clear()
	if seconds <= 0. or not is_instance_valid(source): return
	for player: AnimationPlayer in [source, target]:
		if not is_instance_valid(player) or not player.is_playing() or player.speed_scale == 0.: continue
		paused_players.append({"player":player,"speed":player.speed_scale,"key":player.assigned_animation})
		player.speed_scale = 0.
	if not paused_players.is_empty(): remaining = seconds

func clear() -> void:
	pending = {}
	for record: Dictionary in paused_players:
		var obj: Variant = record.player
		if is_instance_valid(obj) and obj.speed_scale == 0. and obj.assigned_animation == record.key:
			obj.speed_scale = record.speed
	paused_players.clear()
	remaining = 0.

func tick(delta: float) -> bool:
	if not pending.is_empty():
		var pair := pending
		pending = {}
		if is_instance_valid(pair.a) and pair.a.assigned_animation == pair.clip:
			start(pair.seconds,pair.a,pair.b if is_instance_valid(pair.b) else null)
		return remaining > 0.
	if remaining <= 0.: return false
	remaining -= delta
	if remaining > .00001: return true
	clear()
	return false
