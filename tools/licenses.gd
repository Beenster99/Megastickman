extends SceneTree
## Prints the licence notices that must ship with the game.


func _init() -> void:
	var out := "MegaStickMan is built with Godot Engine, https://godotengine.org\n\n" + Engine.get_license_text()
	out += "\n\n==== Third-party components in Godot Engine ====\n"
	for c: Dictionary in Engine.get_copyright_info():
		out += "\n" + c.name + "\n"
		for p: Dictionary in c.parts:
			out += "  (c) " + "\n  (c) ".join(p.copyright) + "\n  License: " + p.license + "\n"
	var texts := Engine.get_license_info()
	for id: String in texts:
		out += "\n---- " + id + " ----\n" + texts[id] + "\n"
	for font in ["Bangers", "LilitaOne"]:
		out += "\n==== Font: %s ====\n" % font + FileAccess.get_file_as_string("res://fonts/%s-OFL.txt" % font)
	var f := FileAccess.open(OS.get_cmdline_user_args()[0], FileAccess.WRITE)
	f.store_string(out)
	quit()
