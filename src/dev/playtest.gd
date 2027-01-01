extends Node
## Plays the game through real touch events, the way a finger would: it taps
## the home screen, opens and closes menus mid-game, and makes moves by
## tapping squares. Every check prints PASS or FAIL and the app quits with the
## number of failures. Main adds it only in debug builds started with
## `--playtest` (tests/ui_playtest.gd on desktop, the emulator job in CI).

var main: Node
var failures := 0


func start(game: Node) -> void:
	main = game
	process_mode = Node.PROCESS_MODE_ALWAYS
	_run.call_deferred()


func step(what: String) -> void:
	print("STEP  " + what)


func check(ok: bool, what: String) -> void:
	print(("PASS  " if ok else "FAIL  ") + what)
	if not ok:
		failures += 1


func wait(seconds: float) -> void:
	await get_tree().create_timer(seconds, true, false, true).timeout


func touch(canvas_pos: Vector2, index := 0) -> void:
	# Events enter at window pixels; the stretch transform maps them to canvas units.
	var pos := get_viewport().get_final_transform() * canvas_pos
	var down := InputEventScreenTouch.new()
	down.index = index
	down.position = pos
	down.pressed = true
	Input.parse_input_event(down)
	await get_tree().process_frame
	await get_tree().process_frame
	var up := InputEventScreenTouch.new()
	up.index = index
	up.position = pos
	up.pressed = false
	Input.parse_input_event(up)
	await get_tree().process_frame
	await get_tree().process_frame


## A finger that goes down at one point, slides through `path` and lifts.
func swipe(points: Array, index := 0) -> void:
	var t := get_viewport().get_final_transform()
	var down := InputEventScreenTouch.new()
	down.index = index
	down.position = t * Vector2(points[0])
	down.pressed = true
	Input.parse_input_event(down)
	await get_tree().process_frame
	var last: Vector2 = down.position
	for i in range(1, points.size()):
		var drag := InputEventScreenDrag.new()
		drag.index = index
		drag.position = t * Vector2(points[i])
		drag.relative = drag.position - last
		last = drag.position
		Input.parse_input_event(drag)
		await get_tree().process_frame
	var up := InputEventScreenTouch.new()
	up.index = index
	up.position = last
	up.pressed = false
	Input.parse_input_event(up)
	await get_tree().process_frame
	await get_tree().process_frame


func center_of(control: Control) -> Vector2:
	var xf := control.get_global_transform_with_canvas()
	return xf.origin + control.size * xf.get_scale() * 0.5


func square_point(name: String) -> Vector2:
	var file := name.unicode_at(0) - "a".unicode_at(0)
	var rank := int(name.substr(1, 1)) - 1
	var square: Vector2i = main.game._parse_square(name)
	var world: Vector3 = main.board.to_global(main._square_position(square.x, square.y))
	return main.camera.unproject_position(world)


func tap_square(name: String) -> void:
	await touch(square_point(name))


## Waits until `condition` is true or `timeout` seconds pass; slow devices
## (the CI emulator renders in software) get the time they need.
func wait_until(condition: Callable, timeout := 20.0) -> bool:
	var left := timeout
	while left > 0.0:
		if condition.call():
			return true
		await wait(0.25)
		left -= 0.25
	return condition.call()


## Waits for the camera to finish swinging between the home view and play.
func camera_settled() -> void:
	await wait_until(func() -> bool: return main._menu_tween == null or not main._menu_tween.is_running(), 15.0)
	await wait(0.3)
	print("CAM pos=%s rot=%s h=%.2f yaw=%.2f e2=%s" % [main.camera.global_position, main.camera.rotation_degrees, main.camera.h_offset, main.camera_rig.rotation.y, square_point("e2")])


func moves() -> int:
	return main.game.move_notation.size()


func _run() -> void:
	await wait(1.0)
	var ui = main.app_ui
	check(ui.menu.visible, "home screen is shown at start")
	check(not main.clock_enabled, "chess clock is off by default")
	check(main.board_theme == "tournament" and main.piece_theme == "boxwood", "new look is the default")

	step("open match setup")
	# Home -> Play the computer -> Start (as White, easy).
	await touch(center_of(ui.menu._buttons.ai))
	await wait(0.5)
	var setup = ui.setup_screen
	check(setup.visible, "match setup opens from the home screen")
	if not setup.visible:
		ui.open_match_setup()
		await wait(0.5)
	# Picking a theme switches the board and its own set together.
	await touch(center_of(setup._theme_cards["lapis"]))
	await wait(0.8)
	check(main.board_theme == "lapis" and main.piece_theme == "lapis", "a theme card switches board and pieces together")
	await touch(center_of(setup._theme_cards["tournament"]))
	await wait(0.8)
	await touch(center_of(setup._level_cards["easy"]))
	await touch(center_of(setup._color_tokens["white"]))
	check(setup.level == "easy" and setup.color == "white", "difficulty and side can be tapped")
	check(setup.time_control == "off", "time control starts off")
	await touch(center_of(setup.start_button))
	await wait(0.6)
	check(not ui.menu.visible and ui.hud.visible, "game starts and the HUD shows")

	await camera_settled()
	step("first move")
	# A long drag across empty squares must not spin the board.
	var yaw_before: float = main.camera_rig.rotation.y
	var a := square_point("c5")
	await swipe([a, a + Vector2(40, 0), a + Vector2(120, 6), a + Vector2(220, 10)])
	await wait(0.3)
	check(absf(main.camera_rig.rotation.y - yaw_before) < 0.001, "dragging the board does not turn it")
	# First move by tapping; the first tap wobbles a little, like a real finger.
	var e2 := square_point("e2")
	await swipe([e2, e2 + Vector2(4, 2), e2 + Vector2(7, 3)])
	await wait(0.2)
	await tap_square("e4")
	check(await wait_until(func() -> bool: return moves() >= 1, 5.0), "tapping e2 then e4 plays a move")
	check(await wait_until(func() -> bool: return moves() >= 2 and not main.ai_thinking and not main.animating_move), "the computer answers")

	step("menu rounds")
	# Open the game menu, resume, and make sure pieces still respond.
	for round in 3:
		await touch(center_of(ui.hud._buttons.menu))
		await wait(0.4)
		var pause = ui._sheets.get("pause")
		check(pause != null and pause.visible, "game menu opens (round %d)" % round)
		await touch(center_of(pause.content.get_child(0)))
		await wait(0.4)
		check(not pause.visible, "resume closes the game menu (round %d)" % round)
	var before := moves()
	await tap_square("d2")
	await tap_square("d4")
	await wait(0.4)
	check(await wait_until(func() -> bool: return moves() >= before + 1, 5.0), "pieces still move after opening the menu three times")
	await wait_until(func() -> bool: return moves() >= before + 2 and not main.ai_thinking and not main.animating_move)

	step("settings")
	# Settings sheet from the game menu, closed with the X.
	await touch(center_of(ui.hud._buttons.menu))
	await wait(0.4)
	var pause2 = ui._sheets.get("pause")
	for child in pause2.content.get_children():
		if child is Button and child.text == ui.Strings.t("settings"):
			await touch(center_of(child))
	await wait(0.5)
	var settings = ui._sheets.get("settings")
	check(settings != null and settings.visible, "settings open from the game menu")
	await touch(Vector2(30, 30))
	await wait(0.4)
	check(not settings.visible, "tapping outside closes settings")
	before = moves()
	await tap_square("g1")
	await tap_square("f3")
	await wait(0.4)
	check(await wait_until(func() -> bool: return moves() >= before + 1, 5.0), "pieces still move after settings")
	await wait_until(func() -> bool: return moves() >= before + 2 and not main.ai_thinking and not main.animating_move)

	step("moves and hint")
	# Moves list and hint buttons.
	await touch(center_of(ui.hud._buttons.moves))
	await wait(0.4)
	check(ui.hud._moves_open, "moves list slides in")
	await touch(center_of(ui.hud._buttons.moves))
	await wait(0.4)
	before = moves()
	await touch(center_of(ui.hud._buttons.hint))
	check(await wait_until(func() -> bool: return not main._hint_move.is_empty(), 15.0), "hint suggests a move")
	check(moves() == before, "tapping hint does not play a move by itself")

	step("restyle")
	# Live style change from the home screen keeps the game.
	main.request_main_menu()
	await wait(0.5)
	before = moves()
	main.apply_styles("marble", "ivory")
	await wait(0.5)
	check(main.board_theme == "marble" and main.piece_theme == "ivory", "changing the style restyles the board")
	main.apply_styles("tournament", "boxwood")
	await wait(0.5)
	check(moves() == before, "restyling keeps the game")
	await touch(center_of(ui.menu._buttons.continue))
	await wait(0.6)
	check(ui.hud.visible, "continue returns to the game")
	await camera_settled()
	# A restyle compiles fresh materials; on the software-rendered emulator the
	# first frames after it take seconds, so give the board time to settle.
	await wait_until(func() -> bool: return not main.ai_thinking and not main.animating_move, 20.0)
	await wait(2.0)
	await tap_square("f1")
	await wait(0.5)
	await tap_square("e2")
	var moved := await wait_until(func() -> bool: return moves() >= before + 1, 20.0)
	if not moved:
		print("restyle: first tap missed (selected=%s), tapping again" % str(main.get("selected_square")))
		await tap_square("f1")
		await wait(0.5)
		await tap_square("e2")
		moved = await wait_until(func() -> bool: return moves() >= before + 1, 20.0)
	check(moved, "pieces move after a restyle")

	step("long engine searches on worker threads")
	# Positions full of checks drive the deepest recursion; a long search here
	# overflowed the worker-thread stack on phones.
	var done := [0]
	for fen in ["r1b1k2r/ppppqppp/2n5/4P3/1bB5/2N2Q2/PPP3PP/R1B1K2R w KQkq - 0 1", "6k1/5ppp/8/8/8/2q5/5PPP/1Q4K1 w - - 0 1", "r3k2r/pb1nqppp/1p2pn2/2p5/2PP4/P1N1PN2/1BQ2PPP/R3KB1R w KQkq - 0 1"]:
		main._run_task(func() -> void:
			main.OfflineAI.suggest_move(fen, [])
			main.OfflineAI.evaluate_position(fen, 2500, [])
			done[0] += 1)
	check(await wait_until(func() -> bool: return done[0] == 3, 60.0), "deep searches finish without crashing")

	step("capture leaves nothing behind")
	await wait_until(func() -> bool: return not main.ai_thinking and not main.animating_move, 20.0)
	main.play_vs_ai = false
	main.game.load_fen("4k3/8/8/8/8/8/6b1/4K1R1 w - - 0 1")
	main.last_move = {}
	main._create_pieces()
	main._update_status()
	main._draw_highlights()
	await wait(0.5)
	await tap_square("g1")
	await tap_square("g2")
	await wait(2.5)
	var live := 0
	var on_g2 := 0
	for piece in main.pieces_root.get_children():
		if piece.is_queued_for_deletion() or piece.get_meta("captured", false):
			continue
		live += 1
		if piece.get_meta("square", Vector2i(-1, -1)) == Vector2i(6, 6):
			on_g2 += 1
	check(live == 3 and on_g2 == 1, "a taken piece leaves the board (%d pieces, %d on g2)" % [live, on_g2])

	step("end of game")
	await wait_until(func() -> bool: return not main.animating_move, 10.0)
	await wait(1.5)  # let the local-turn camera flip finish
	main.game.load_fen("6k1/5ppp/8/8/8/8/5PPP/3R2K1 w - - 0 1")
	main.last_move = {}
	main._create_pieces()
	main._update_status()
	main.camera_rig.rotation.y = 0.0
	await wait(1.0)
	await tap_square("d1")
	await tap_square("d8")
	check(await wait_until(func() -> bool: return ui.result_card.visible, 8.0), "checkmate shows the result card")
	await wait(2.0)
	for piece in main.pieces_root.get_children():
		if String(piece.get_meta("code", "")) == "k":
			print("KING rot=%s pos=%s" % [piece.rotation, piece.position])
			check(absf(piece.rotation.x) > 1.2, "the beaten king lies down")
	get_viewport().get_texture().get_image().save_png(OS.get_user_data_dir() + "/result.png")

	# Frame rate over ten seconds of an idle board, for the record.
	var frames := Engine.get_frames_drawn()
	await wait(10.0)
	print("PERF fps=%.1f quality=%s" % [(Engine.get_frames_drawn() - frames) / 10.0, main._effective_graphics_quality()])
	print("PLAYTEST: %d failure(s)" % failures)
	get_tree().quit(failures)
