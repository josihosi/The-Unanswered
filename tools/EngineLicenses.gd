extends SceneTree
## Generate complete notices from the very engine used to produce the build.
func _initialize() -> void:
	var output := FileAccess.open(OS.get_cmdline_user_args()[0],FileAccess.WRITE)
	if not output:
		quit(1)
		return
	output.store_line("Godot Engine "+str(Engine.get_version_info().string))
	output.store_line("https://godotengine.org/license/\n")
	output.store_line(Engine.get_license_text())
	output.store_line("\nThird-party notices in this engine\n")
	for component in Engine.get_copyright_info():
		output.store_line(component.name)
		for part in component.parts:
			for line in part.copyright: output.store_line("  "+line)
			output.store_line("  License "+part.license)
			for line in part.files: output.store_line("  "+line)
		output.store_line("")
	var licenses := Engine.get_license_info()
	var names := licenses.keys()
	names.sort()
	for id in names:
		output.store_line("\n"+id+"\n")
		output.store_line(licenses[id])
	output.close()
	quit()
