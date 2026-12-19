extends SceneTree
# Кадр стыка двух рисунков до правки земли под кухней.
func _initialize() -> void:
	var dir: String = OS.get_cmdline_user_args()[0]
	var join: Image = Image.create(1536,1024,false,Image.FORMAT_RGB8)
	var bank: Image = Image.create_from_data(2688,2560,false,Image.FORMAT_RGB8,FileAccess.get_file_as_bytes(dir.path_join("unpatched.rgb")))
	var plaza: Image = Image.load_from_file(ProjectSettings.globalize_path("res://assets/paint_probe/plaza.jpg"))
	plaza.convert(Image.FORMAT_RGB8)
	join.blit_rect(bank,Rect2i(1536,1152,1152,1024),Vector2i.ZERO)
	join.blit_rect(plaza,Rect2i(384,1152,384,1024),Vector2i(1152,0))
	join.save_png(dir.path_join("kitchenbase.png"))
	quit()
