extends SceneTree

func _init():
	var out=FileAccess.open("res://build/Godot-LICENSE.txt",FileAccess.WRITE)
	out.store_line(Engine.get_license_text())
	for item in Engine.get_copyright_info():
		out.store_line(item.name)
		for part in item.parts:
			for c in part.copyright:
				out.store_line(c)
			out.store_line(part.license)
	var licenses=Engine.get_license_info()
	for k in licenses:
		out.store_line(k)
		out.store_line(licenses[k])
	out.close()
	quit()
