extends Node
## Camera size is the orthographic height in world units. Keep the original close up.
const KEYS := ["noah","sivy","knight","goblin_archer"]
var part: MeshInstance3D
var actor: Node3D
var key: String
var original: ArrayMesh
var level := -1
var player: AnimationPlayer
var debt := 0.
var manual := false
var camera: Camera3D
var ticks := 0

func setup(owner3d: Node3D, body: MeshInstance3D, model: String, mixer: AnimationPlayer, lens: Camera3D) -> void:
	if not model in KEYS or not body.mesh.has_meta(&"woodcut_ready"): return
	actor=owner3d
	part=body
	key=model
	player=mixer
	camera=lens
	original=part.get_meta(&"folio_source",part.mesh) as ArrayMesh
	process_priority=-5
	actor.add_child(self)
	rescale()

func rescale() -> void:
	var size:=camera.size
	var desired:=-1 if size<5.2 else (1 if size>10.0 else 0)
	if level==desired:return
	if absf(size-5.2)<.18 and level!=1:return
	if absf(size-10.)<.25 and level!=-1:return
	var target:=original
	if desired<0 and part.has_meta(&"folio_source"):
		if preload("res://engraving/editions.gd").apply_to(part,1):level=-1
		return
	if desired>=0:
		var path:="res://lean80/"+key+str(desired)+".res"
		if part.get_meta(&"print_shape_changed",false):
			if not has_meta(&"print84_levels"):
				if level>=0:return
				set_meta(&"print84_levels",preload("res://auto84/geometry.gd").levels(part.mesh))
			var levels:Array=get_meta(&"print84_levels")
			target=levels[desired]
		else:
			if not ResourceLoader.exists(path):return
			target=load(path)
		if target==null or target.get_meta(&"original_points",0)!=original.surface_get_array_len(0) or target.get_surface_count()!=original.get_surface_count():return
	var overrides:Array[Material]=[]
	for i:int in original.get_surface_count():
		overrides.append(part.get_active_material(i))
	part.mesh=target
	for i:int in overrides.size():
		part.set_surface_override_material(i,overrides[i])
	level=desired

func restore() -> void:
	if manual and is_instance_valid(player):
		player.callback_mode_process=AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_IDLE
	manual=false
	debt=0.

func _exit_tree() -> void:
	restore()

func _process(delta:float) -> void:
	if not is_instance_valid(camera) or not is_instance_valid(part) or not is_instance_valid(player):
		restore()
		return
	rescale()
	if key=="noah" or level<0 or not player.active or not player.is_playing() or not actor.is_visible_in_tree() or player.current_animation not in ["idle","walk"] or not WorldState.combat.is_empty():
		restore()
		return
	if not manual:
		if player.callback_mode_process!=AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_IDLE:return
		player.callback_mode_process=AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
		manual=true
	debt+=delta
	if debt+.000001>=1./30.:
		player.advance(debt)
		ticks+=1
		debt=0.

static func light(sun:DirectionalLight3D, lens:Camera3D) -> void:
	if not sun.shadow_enabled:return
	sun.directional_shadow_max_distance=minf(sun.directional_shadow_max_distance,maxf(32.,lens.size*3.8))
	sun.directional_shadow_mode=DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	sun.directional_shadow_split_1=.52
	RenderingServer.directional_shadow_atlas_set_size(2048,true)
