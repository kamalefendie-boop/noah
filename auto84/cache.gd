@tool
extends RefCounted

const Layout=preload("res://auto84/layout.gd")
const Maps=preload("res://pigment81/maps.gd")
const ROOT:="res://.godot/noah-print-1/"
const CHANGED:=&"print_shape_changed"
const REVISION:=&"print_revision"

static func approved(key:String) -> Dictionary:
	var all:Dictionary=JSON.parse_string(FileAccess.get_file_as_string("res://auto84/approved.json"))
	return all.get(key,{})

static func check(part:MeshInstance3D,key:String) -> String:
	var actual:=Layout.fingerprint(part)
	var original:=approved(key)
	var reason:=Layout.conflict(actual,original)
	if not reason.is_empty():return reason
	part.set_meta(CHANGED,actual.shape!=original.shape)
	return ""

static func prepare(part:MeshInstance3D,key:String) -> bool:
	Maps.prepare(part,key)
	for i:int in 2:
		var base:=part.mesh.surface_get_material(i) as BaseMaterial3D
		var t:=base.albedo_texture
		var limit:=1024 if i==0 else 512
		if t==null or maxi(t.get_width(),t.get_height())>limit:return false
		# У экспортёров меняется имя картинки, но назначение слота подтверждено выше.
		if i==0 and key=="noah":t.resource_name="Noah Color"
	return true

static func read_scene(file:String) -> PackedScene:
	if not FileAccess.file_exists(file):return null
	return ResourceLoader.load(file,"PackedScene",ResourceLoader.CACHE_MODE_IGNORE_DEEP) as PackedScene

static func save_variant(scene:Node,part:MeshInstance3D,key:String,revision:String) -> Error:
	var folder:=ProjectSettings.globalize_path(ROOT)
	var status:=DirAccess.make_dir_recursive_absolute(folder)
	if status!=OK:return status
	var file:=ROOT+key+".scn"
	var temp:=ROOT+key+"-pending.scn"
	var source:=part.mesh
	# Отдельные поверхности и материалы. В импортируемую сцену возвращается оригинал.
	var mesh:=source.duplicate() as ArrayMesh
	for i:int in mesh.get_surface_count():
		var base:=source.surface_get_material(i)
		mesh.surface_set_material(i,base.duplicate() if base else null)
	part.mesh=mesh
	var packed:=PackedScene.new()
	if prepare(part,key):
		packed.set_meta(REVISION,revision)
		status=packed.pack(scene)
		if status==OK:status=ResourceSaver.save(packed,temp)
	else:status=ERR_INVALID_DATA
	part.mesh=source
	if status!=OK:return status
	var verify:=read_scene(temp)
	if not verify or verify.get_meta(REVISION,"")!=revision:return ERR_FILE_CORRUPT
	var probe:=verify.instantiate()
	var model:=Layout.body(probe)
	var valid:bool=model!=null and model.mesh.surface_get_array_len(0)==source.surface_get_array_len(0)
	probe.free()
	if not valid:return ERR_FILE_CORRUPT
	return DirAccess.rename_absolute(ProjectSettings.globalize_path(temp),ProjectSettings.globalize_path(file))

static func imported_revision(path:String) -> String:
	# Используем уже посчитанную Godot контрольную сумму импортированной версии.
	var import_settings:=ConfigFile.new()
	if import_settings.load(path+".import")==OK:
		var file:String=import_settings.get_value("remap","path","")
		var file_md5:=file.get_basename()+".md5"
		if not file.is_empty() and FileAccess.file_exists(file_md5):
			var line:=FileAccess.get_file_as_string(file_md5).get_slice("\n",0)
			if line.begins_with("source_md5="):return line.get_slice("\"",1)
	return FileAccess.get_md5(path)

static func current(path:String,key:String) -> PackedScene:
	var file:=ROOT+key+".scn"
	if not FileAccess.file_exists(file) or not FileAccess.file_exists(path):return null
	var cooked:=read_scene(file)
	if cooked and cooked.has_meta(REVISION) and cooked.get_meta(REVISION)==imported_revision(path):return cooked
	return null
