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
