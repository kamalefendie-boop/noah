@tool
extends EditorScenePostImport
const Cache=preload("res://auto84/cache.gd")

func _post_import(scene:Node) -> Object:
	var path:=get_source_file()
	var key:=path.get_base_dir().get_file()
	if not Cache.Maps.cast.has(key) or path!="res://assets/characters/%s/%s_rigged.glb"%[key,key]:
		push_error("PRINT84 unexpected path "+path)
		return scene
	var body:=Cache.Layout.body(scene)
	var problem:=Cache.check(body,key)
	if not problem.is_empty():
		push_error("PRINT84 incompatible "+key+" "+problem+" — проверьте скелет, UV и веса ткани. Последняя игровая копия сохранена.")
		# Редактору отдаём исходник для исправления. В профиль он не попадёт.
		scene.set_meta(&"print_rejected",problem)
		return scene
	var error:=Cache.save_variant(scene,body,key,FileAccess.get_md5(path))
	if error!=OK:
		push_error("PRINT84 "+key+" "+error_string(error))
		return scene
	print("PRINT84 READY ",key," geometry=",body.get_meta(Cache.CHANGED))
	return scene
