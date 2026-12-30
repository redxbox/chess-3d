extends SceneTree
## Desktop runner for src/dev/playtest.gd:
##   xvfb-run godot --path . --script res://tests/ui_playtest.gd


func _initialize() -> void:
	var flag := FileAccess.open("user://style_chosen.txt", FileAccess.WRITE)
	if flag: flag.store_string("1")
	DirAccess.remove_absolute(ProjectSettings.globalize_path("user://autosave.json"))
	var main: Node = load("res://src/main/main.tscn").instantiate()
	root.add_child(main)
	var tester: Node = load("res://src/dev/playtest.gd").new()
	root.add_child(tester)
	tester.start(main)
