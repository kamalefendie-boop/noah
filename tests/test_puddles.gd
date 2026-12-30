extends GutTest

const Basins = preload("res://weather/basins.gd")
const Front = preload("res://weather/front.gd")


func before_each() -> void:
	TestKit.reset()


func test_ground_holds_water_after_rain_before_drying() -> void:
	var site := Basins.new()
	site.bed = Image.create_empty(12,12,false,Image.FORMAT_R8)
	site.bed.fill(Color(.81,0.,0.))
	for y: int in 12:
		for x: int in 6:
			site.bed.set_pixel(x,y,Color(.64,0.,0.))
	var shallow := Vector3(.4,0,.4)
	var deep := Vector3(1.6,0,.4)
	assert_eq(site.level(deep),0.)
	site.wet = 1.
	assert_gt(site.level(shallow),.8)
	assert_gt(site.level(deep),.95)
	assert_eq(site.level(Vector3(-1.,0.,.4)),0.)
	site.wet = .62
	assert_eq(site.level(shallow),0.)
	assert_gt(site.level(deep),.75)
	var sky := Front.sky(672.+222.)
	assert_eq(sky.y,0.)
	site.wet = sky.z
	assert_gt(site.level(deep),.9)
	site.wet = Front.sky(672.+334.).z
	assert_eq(site.level(deep),0.)


func test_mud_stays_on_the_leg_that_made_contact() -> void:
	var fingerprint := WorldState.fingerprint()
	var soil := Basins.new()
	var model := Node3D.new()
	add_child_autofree(model)
	model.set_meta(&"field_material",ShaderMaterial.new())
	var pose := {"at":Vector3.ZERO,"pivot":false,"speed":2.6,"side":1,"dir":Vector3.RIGHT}
	soil.wet = .76
	soil.contact(model,model,pose,"film",false)
	var mud: Vector3 = model.get_meta(&"boot_mud")
	assert_gt(mud.y,0.)
	assert_eq(mud.x,0.)
	pose.pivot = true
	soil.contact(model,model,pose,"film",false)
	assert_eq(model.get_meta(&"boot_mud"),mud)
	soil.wet = 0.
	soil.coat(model,1.)
	var dry: Vector3 = model.get_meta(&"boot_mud")
	assert_gt(dry.y,0.)
	assert_lt(dry.y,mud.y)
	soil.coat(model,300.)
	assert_false(model.has_meta(&"boot_mud"))
	assert_eq(Basins.dirt(0.,0.,1.,5.),0.)
	assert_eq(Basins.dirt(.99,1.,1.,5.),1.)
	assert_eq(WorldState.fingerprint(),fingerprint)


func test_shower_subdues_fire_and_soaked_logs_stay_dark_until_dry() -> void:
	assert_eq(Basins.flame(0.,0.,false),1.)
	assert_gt(Basins.flame(.1,.38,false),.7)
	assert_lt(Basins.flame(.54,.6,true),Basins.flame(.54,.6,false))
	assert_eq(Basins.flame(1.,.9,false),0.)
	assert_eq(Basins.flame(1.,0.,false),0.)
	assert_eq(Basins.flame(1.,0.,true),0.)
	var drench := Front.sky(672.+163.)
	assert_eq(Basins.flame(drench.z,drench.y,false),0.)


func test_extinguished_hearth_does_not_crackle() -> void:
	Sfx.reload()
	var sound := FireSound.new()
	add_child_autofree(sound)
	var coal := Node3D.new()
	add_child_autofree(coal)
	coal.add_to_group(FireSound.GROUP)
	assert_eq(sound.wanted(coal.global_position),1.)
	coal.set_meta(&"fire_crackle",0.)
	assert_eq(sound.wanted(coal.global_position),0.)
	coal.set_meta(&"fire_crackle",.3)
	assert_almost_eq(sound.wanted(coal.global_position),.3,.001)

const Waterline := preload("res://wash/underfoot.gd")


func test_foot_pressure_drops_before_swing() -> void:
	assert_eq(Waterline.support(.061),1.)
	assert_eq(Waterline.support(.074),1.)
	assert_gt(Waterline.support(.092),Waterline.support(.128))
	assert_eq(Waterline.support(.161),0.)


func test_spill_uses_rotated_growing_pool_and_reuses_contact_nodes() -> void:
	var holder:=Node3D.new()
	add_child_autofree(holder)
	var feet:=Waterline.new()
	var pool:=MeshInstance3D.new()
	holder.add_child(pool)
	pool.position=Vector3(5.,0.,2.)
	pool.rotation.y=PI*.5
	feet.marks.append(pool)
	var inside:=pool.position+Vector3.BACK*.41
	assert_eq(feet._nearest(inside),pool)
	assert_null(feet._nearest(pool.position+Vector3.RIGHT*.41))
	pool.scale.x=.42
	assert_null(feet._nearest(inside))
	var left:=feet._borrow(holder)
	var right:=feet._borrow(holder)
	assert_ne(left,right)
	assert_eq(left.mesh,right.mesh)
	assert_ne(left.material_override,right.material_override)
	feet.begin(holder,false)
	feet.finish()
	assert_false(left.visible)
	assert_false(right.visible)
	assert_eq(feet._borrow(holder),left)
	assert_true(left.visible)
	feet.reset()
	assert_true(feet.sheets.is_empty())
	assert_true(left.is_queued_for_deletion())


class RainScene extends Node3D:
	var basins := Basins.new()
	var age := .71
	var night := false


func test_idle_feet_contact_separately_and_disappear_on_dry_ground() -> void:
	var parent:=RainScene.new()
	add_child_autofree(parent)
	parent.basins.bed=Image.create_empty(12,12,false,Image.FORMAT_R8)
	parent.basins.bed.fill(Color(.87,0.,0.))
	parent.basins.size=Vector2(2.,2.)
	parent.basins.wet=1.
	var rig:=Skeleton3D.new()
	parent.add_child(rig)
	rig.position=Vector3(1.,0.,1.)
	rig.add_bone("LeftFoot")
	rig.add_bone("RightFoot")
	rig.set_bone_pose_position(0,Vector3(-.14,.063,0.))
	rig.set_bone_pose_position(1,Vector3(.14,.07,0.))
	var step:=Waterline.Stride.new()
	assert_true(step.sample(rig,rig,.03,.5,false).is_empty())
	var line:=Waterline.new()
	line.active=true
	line.follow(parent,rig,rig,step)
	assert_eq(line.used,2)
	assert_almost_eq(line.sheets[0].global_position.x,.86,.001)
	line.used=0
	rig.set_bone_pose_position(0,Vector3(-.14,.194,0.))
	line.follow(parent,rig,rig,step)
	line.finish()
	assert_eq(line.used,1)
	assert_false(line.sheets[1].visible)
	parent.basins.wet=0.
	line.used=0
	line.follow(parent,rig,rig,step)
	line.finish()
	assert_false(line.sheets[0].visible)
	line.reset()


func test_adjacent_oil_shares_edge_until_one_cell_burns() -> void:
	var holder:=Node3D.new()
	add_child_autofree(holder)
	var line:=Waterline.new()
	var areas:Dictionary={}
	for index: int in 3:
		var pool:=Waterline.Mark.new()
		holder.add_child(pool)
		pool.position=Vector3(.75*index,.0,.04*index)
		pool.impression=InkFx.new()
		pool.add_child(pool.impression)
		pool.impression._decal=Decal.new()
		pool.impression.add_child(pool.impression._decal)
		pool.impression._decal.size=Vector3(1.18,.085,1.18)
		pool.coat=ShaderMaterial.new()
		pool.coat.shader=preload("res://wash/surface.gdshader")
		areas["oil/%d/2/0"%index]=pool
		pool.set_process(false)
		pool.impression.set_process(false)
	line.join_oil(areas,.75)
	var center:Variant=areas["oil/1/2/0"].coat
	assert_eq(center.get_shader_parameter("count"),2)
	assert_almost_eq(center.get_shader_parameter("nearby")[1].y,.04/.75,.0001)
	line.marks.assign(areas.values())
	var oil:Variant=areas["oil/1/2/0"]
	var other:Variant=areas["oil/0/2/0"]
	var step:=Vector3(.36,0.,.14)
	line.stir(step,0,.7)
	line.stir(step+Vector3(.12,0.,.14),1,.83)
	oil._process(.15)
	other._process(.15)
	assert_eq(oil.left,other.left)
	assert_eq(oil.left.x,step.x)
	assert_gt(oil.right.w,oil.left.w)
	assert_true(oil.is_processing())
	oil._process(.61)
	assert_false(oil.is_processing())
	assert_eq(center.get_shader_parameter("wake_left"),Vector4.ZERO)
	assert_eq(center.get_shader_parameter("wake_right"),Vector4.ZERO)
	assert_false(oil.is_queued_for_deletion())
	areas.erase("oil/0/2/0")
	line.join_oil(areas,.75)
	assert_eq(center.get_shader_parameter("count"),1)
	assert_eq(center.get_shader_parameter("nearby")[0].x,1.)


func test_wet_banks_keep_a_dry_core_and_an_irregular_soft_shoulder() -> void:
	var field:=Image.create_empty(54,54,false,Image.FORMAT_R8)
	field.fill(Color(.79,0.,0.))
	var wall:=Image.create_empty(9,9,false,Image.FORMAT_R8)
	wall.fill_rect(Rect2i(3,3,3,3),Color.WHITE)
	Basins.cut_banks(field,wall)
	assert_eq(field.get_pixel(26,26).r,0.)
	assert_gt(field.get_pixel(2,2).r,.78)
	var band:=false
	for x:int in range(11,22):
		var value:=field.get_pixel(x,26).r
		if value>.04 and value<.74: band=true
	assert_true(band)


func test_water_takes_shorter_diagonals_without_crossing_dry_corners() -> void:
	var site:=Basins.new()
	site.wet=1.
	site.size=Vector2(12.,12.)
	site.bed=Image.create_empty(72,72,false,Image.FORMAT_R8)
	site.bed.fill(Color.WHITE)
	var point:=Vector3(30.5,0.,30.5)/Basins.SCALE
	var inlet:=PackedVector3Array([Vector3(point.x,point.z,.085)])
	var fall:=preload("res://wash/cask_fall.gd")
	var path:=fall.water_paths(site,point,inlet)
	var middle:=path.get_width()>>1
	assert_almost_eq(path.get_pixel(middle+5,middle+5).r,7./12.,.005)
	site.bed.fill(Color.BLACK)
	site.bed.set_pixel(30,30,Color.WHITE)
	site.bed.set_pixel(31,31,Color.WHITE)
	var closed:=fall.water_paths(site,point,inlet)
	assert_eq(closed.get_pixel(middle+1,middle+1).r,1.)


func test_shared_sheet_receives_both_feet_and_forgets_them() -> void:
	var line:=Waterline.new()
	var film:=ShaderMaterial.new()
	film.shader=preload("res://wash/spill.gdshader")
	line.surfaces[film]=true
	line.time=2.
	line.stir(Vector3(.3,0.,.5),0,.9)
	line.stir(Vector3(.6,0.,.4),1,.7)
	line.pressed.append(Vector4(.3,.5,0.,1.))
	line.pressed.append(Vector4(.6,.4,.1,.8))
	line.time=2.22
	line.finish()
	assert_eq(film.get_shader_parameter("feet_count"),2)
	assert_almost_eq(film.get_shader_parameter("wake_left").z,.33333,.001)
	assert_almost_eq(film.get_shader_parameter("wake_right").w,.7,.001)
	line.pressed.clear()
	line.time=3.
	line.finish()
	assert_eq(film.get_shader_parameter("feet_count"),0)
	assert_eq(film.get_shader_parameter("wake_left"),Vector4.ZERO)
	assert_eq(film.get_shader_parameter("wake_right"),Vector4.ZERO)

func test_finished_barrel_does_not_take_over_a_later_throw() -> void:
	TestKit.reset(12345,true)
	var fall:=preload("res://wash/cask_fall.gd")
	var cell:=Vector2i(14,16)
	var at:=CombatGrid.from_world(cell)+Vector2i.RIGHT
	WorldState.combat={"oil":[[at.x,at.y]],"oil_tip":[at.x,at.y],"oil_field":[]}
	var wash:=fall.Wash.new()
	add_child_autofree(wash)
	wash.set_process(false)
	wash.sync(WorldState.combat)
	var thing:=fall.Painted.new()
	add_child_autofree(thing)
	thing.setup("wine_cask")
	var cask:=fall.new()
	thing.add_child(cask)
	cask.setup(thing,wash,cell,false,Combat.ARENA_CASK)
	assert_null(cask.sheet)
	var face:MeshInstance3D=wash.areas.values().front()
	assert_false(face.has_meta(&"oil_skins"))
	assert_false(cask.is_processing())
	TestKit.reset()

func test_held_death_keeps_old_world_and_clears_both_wakes() -> void:
	var wash:=preload("res://wash/effects.gd").new()
	var stage:=WorldView.new()
	autofree(stage)
	add_child_autofree(wash)
	wash.set_process(false)
	wash.view=stage
	var skin:=ShaderMaterial.new()
	skin.shader=preload("res://wash/spill.gdshader")
	wash.footing.surfaces[skin]=true
	wash.footing.stir(Vector3.ONE,0,1.)
	wash.footing.stir(Vector3.ONE,1,1.)
	wash.footing.pressed.append(Vector4.ONE)
	wash.footing.finish()
	var mark:=Waterline.Mark.new()
	wash.add_child(mark)
	wash.pools.append(mark)
	wash.cinders.battle="previous"
	wash.echo.last_step=WorldState.step+5
	stage.held=true
	wash._clear_presentation({})
	wash._process(.04)
	wash.sync({"id":"new","oil":[[3,4]],"embers":[[8,1,3]]})
	assert_eq(wash.cinders.battle,"previous")
	assert_true(wash.areas.is_empty())
	assert_false(mark.is_queued_for_deletion())
	assert_eq(skin.get_shader_parameter("feet_count"),0)
	assert_eq(skin.get_shader_parameter("wake_left"),Vector4.ZERO)
	assert_eq(skin.get_shader_parameter("wake_right"),Vector4.ZERO)
	stage.held=false
	wash._clear_presentation({})
	assert_true(mark.is_queued_for_deletion())
	assert_true(wash.cinders.battle.is_empty())
	assert_true(wash.pools.is_empty())


func test_thrown_patch_follows_one_bank_until_the_middle_drains() -> void:
	var wash:=preload("res://wash/effects.gd").new()
	add_child_autofree(wash)
	wash.set_process(false)
	var c:Dictionary={"oil":[[1,2],[2,2],[3,2],[7,7]]}
	wash.sync(c)
	var one:ShaderMaterial=wash.areas["oil/1/2/0"].material_override
	var two:ShaderMaterial=wash.areas["oil/3/2/0"].material_override
	var pond:ShaderMaterial=wash.areas["oil/7/7/0"].material_override
	assert_eq(one.get_shader_parameter("sheet_bounds"),two.get_shader_parameter("sheet_bounds"))
	assert_ne(one.get_shader_parameter("sheet_bounds"),pond.get_shader_parameter("sheet_bounds"))
	c.oil.remove_at(1)
	wash.sync(c)
	assert_ne(one.get_shader_parameter("sheet_bounds"),two.get_shader_parameter("sheet_bounds"))
