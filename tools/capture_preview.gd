extends SceneTree

var output_path := "res://build/preview/theme-preview.png"


func _initialize() -> void:
	# CI chooses board and pieces independently, exactly like the setup menu.
	var piece_theme := OS.get_environment("CHESS_PIECE_THEME")
	var board_theme := OS.get_environment("CHESS_BOARD_THEME")
	if piece_theme == "": piece_theme = "boxwood"
	if board_theme == "": board_theme = "tournament"
	var output_name := OS.get_environment("CHESS_PREVIEW_NAME")
	if output_name == "": output_name = "%s-%s.png" % [board_theme, piece_theme]
	output_path = "res://build/preview/" + output_name
	for preference in [["user://piece_theme.txt", piece_theme], ["user://board_theme.txt", board_theme]]:
		var theme_file := FileAccess.open(preference[0], FileAccess.WRITE)
		if theme_file == null:
			push_error("Could not prepare theme preference: " + preference[0])
			quit(1)
			return
		theme_file.store_string(preference[1])
		theme_file.close()

	# The one-time style picker only appears when asked for.
	if OS.get_environment("CHESS_PREVIEW_SCREEN") == "onboarding":
		DirAccess.remove_absolute(ProjectSettings.globalize_path("user://style_chosen.txt"))
	else:
		var flag := FileAccess.open("user://style_chosen.txt", FileAccess.WRITE)
		if flag: flag.store_string("1")
	var packed_scene := load("res://src/main/main.tscn") as PackedScene
	if packed_scene == null:
		push_error("Could not load the startup scene")
		quit(1)
		return
	root.add_child(packed_scene.instantiate())
	capture_when_ready.call_deferred()


func capture_when_ready() -> void:
	# Main intentionally opens its setup menu at startup. Hide it only in this
	# capture harness so the automated image shows the board and materials.
	#
	# Fifteen frames rather than two before the menu comes down: the theme is
	# read from disk and the procedural maps, meshes and materials are all built
	# on the first frames after that, and two frames was not enough for any of
	# it to have happened.
	for frame in 15:
		await process_frame
	var main := root.get_child(0)
	# CHESS_PREVIEW_SCREEN picks what is captured: the board with its HUD (the
	# default), or one of the interface screens for reviewing it from CI.
	var screen := OS.get_environment("CHESS_PREVIEW_SCREEN")
	if OS.get_environment("CHESS_PREVIEW_LANG") == "fa":
		main.call("set_setting", "language", "fa")
	var ui = main.get("app_ui")
	# CHESS_PREVIEW_TIME picks a time control (3+2, 5+0, ...): the setup
	# screen shows it selected, and the board view starts a timed game.
	var time_control := OS.get_environment("CHESS_PREVIEW_TIME")
	if time_control != "":
		main.call("set_setting", "time_control", time_control)
	if screen != "menu" and screen != "onboarding" and screen != "menusetup":
		if time_control != "" and screen != "setup":
			main.call("start_ai_game_with", "medium", 0, time_control)
			main.set("white_time", 154.0)
			main.set("black_time", 171.0)
		main.call("continue_game")
	var fen := OS.get_environment("CHESS_PREVIEW_FEN")
	if fen == "empty":
		for rank in 8:
			for file in 8:
				main.game.board[rank][file] = ""
		main.call("_create_pieces")
	elif fen != "":
		main.game.load_fen(fen)
		main.call("_create_pieces")
	var sel := OS.get_environment("CHESS_PREVIEW_SELECT")
	if sel != "":
		main.call("_select_square", Vector2i(sel.unicode_at(0) - 97, 8 - int(sel.substr(1, 1))))
	if ui != null:
		match screen:
			"picker": ui.picker.open(main.BOARD_THEME_ORDER, main.PIECE_THEME_ORDER, main.board_theme, main.piece_theme)
			"settings": ui.open_settings()
			"setup": ui.open_match_setup()
			"menusetup":
				ui.show_menu(false)
				ui.open_match_setup()
			"pause": ui.open_pause()
			"learn": ui.open_learn()
			"bare": ui.hud.hide()
	# Pin the graphics preset rather than leaving it on AUTO. AUTO decides from
	# the processor count and then re-decides from the measured frame rate, and
	# on a software renderer the first frames land about a second apart while the
	# later ones do not, so whether the quality step-down had happened by the
	# time of the capture depended on how long startup took. That made the
	# published renders non-deterministic: the same commit could come back with
	# the fill light's shadows on or off, and that single bit moves the pale
	# squares from #fdf6e1 to #fffffe. HIGH is the state the accepted renders
	# were captured in, and it is also what an eight-core phone picks on its own,
	# so pinning it here keeps CI and the device saying the same thing.
	main.set("graphics_quality", "high")
	if main.has_method("_apply_graphics_quality"):
		main.call("_apply_graphics_quality")
	paused = false
	# A close-up of White's back rank, for reviewing the piece models.
	if OS.get_environment("CHESS_PREVIEW_CAPTURES") == "1":
		var preview_game = main.get("game")
		preview_game.captured_by_white.assign(["p", "n", "p", "b"])
		preview_game.captured_by_black.assign(["P", "Q", "R"])
		main.call("_update_captured_pieces")
	var close := OS.get_environment("CHESS_PREVIEW_CLOSE")
	var cam := main.get("camera") as Camera3D
	if close == "1" and is_instance_valid(cam):
		cam.global_position = Vector3(0.6, 2.1, 7.4)
		cam.look_at(Vector3(0.0, 0.45, 3.0))
	elif close == "3" and is_instance_valid(cam):
		# The c1 bishop and d1 queen from the player's side.
		cam.global_position = Vector3(-0.6, 1.5, 5.6)
		cam.look_at(Vector3(-1.0, 0.65, 3.5))
	elif close == "2" and is_instance_valid(cam):
		# The b1 knight from the side.
		cam.global_position = Vector3(-4.3, 1.7, 3.5)
		cam.look_at(Vector3(-2.5, 0.55, 3.5))

	# Allow procedural sky radiance, shaders, and UI layout to settle.
	for frame in 30:
		await process_frame
	await create_timer(2.0).timeout

	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://build/preview"))
	var image := root.get_texture().get_image()
	if image == null or image.is_empty():
		push_error("Godot returned an empty preview image")
		quit(1)
		return
	var error := image.save_png(output_path)
	if error != OK:
		push_error("Could not save preview PNG: %s" % error_string(error))
		quit(1)
		return
	print("Saved real Godot preview to ", output_path)
	quit()
