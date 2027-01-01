extends SceneTree
func _initialize() -> void:
	var main = load("res://src/main/main.tscn").instantiate()
	root.add_child(main)
	_run.call_deferred(main)
func _run(main) -> void:
	for f in 5: await process_frame
	var ui = main.app_ui
	ui.menu.carousel.go_to(2)
	ui._on_menu_action("ai")
	await create_timer(0.3).timeout
	ui._on_menu_action("settings")
	await create_timer(0.3).timeout
	for key in ["sound","music","vibration","clock","show_fps","contrast","colorblind","motion","coordinates","large_text"]:
		main.set_setting(key, not main.get_setting(key))
		main.set_setting(key, not main.get_setting(key))
	main.set_setting("language", "fa")
	ui.open_settings()
	await create_timer(0.3).timeout
	main.set_setting("language", "en")
	ui._on_menu_action("learn")
	ui._on_menu_action("themes")
	await create_timer(0.3).timeout
	ui.picker._switch_tab("pieces")
	ui.picker._carousel.go_to(2)
	print("pick ", ui.picker.pick_board, " ", ui.picker.pick_piece)
	ui.picker.close()
	main.start_ai_game_with("easy", 0)
	await create_timer(0.5).timeout
	var g = main.game
	var mv = null
	for m in g.legal_moves(g._parse_square("e2")):
		if m.to == g._parse_square("e4"): mv = m
	main._play_move(mv)
	await create_timer(4.0).timeout
	print("moves ", g.move_notation)
	main.request_hint()
	await create_timer(2.0).timeout
	print("hint ", main._hint_move)
	ui.open_pause()
	await create_timer(0.3).timeout
	main.request_undo()
	main.request_view_reset()
	ui.hud.toggle_moves()
	main.request_analysis()
	await create_timer(3.0).timeout
	main.request_new_game()
	main.start_local_game()
	main.request_main_menu()
	await create_timer(0.5).timeout
	print("SMOKE DONE")
	quit()
