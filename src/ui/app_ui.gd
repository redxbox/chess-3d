extends Control
## Owns every screen of the interface - the HUD, the home carousel, the style
## picker and the sheets - and talks to the game through a small set of calls
## on `game` (the Main node): get_setting/set_setting, start_ai_game_with,
## start_local_game, continue_game, request_*.

const UiKit = preload("res://src/ui/ui_kit.gd")
const Strings = preload("res://src/ui/strings.gd")
const UiSheet = preload("res://src/ui/ui_sheet.gd")
const UiSwitch = preload("res://src/ui/ui_switch.gd")
const UiSegmented = preload("res://src/ui/ui_segmented.gd")
const GameHud = preload("res://src/ui/game_hud.gd")
const MainMenu = preload("res://src/ui/main_menu.gd")
const ThemePicker = preload("res://src/ui/theme_picker.gd")
const UiResult = preload("res://src/ui/ui_result.gd")

var game: Node
var hud := GameHud.new()
var menu := MainMenu.new()
var picker := ThemePicker.new()
var result_card := UiResult.new()
var _sheets := {}
var _pending_level := "medium"
var _pending_color := "white"
var _safe := Rect2()


func setup(main: Node) -> void:
	game = main
	process_mode = Node.PROCESS_MODE_ALWAYS
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	theme = UiKit.build_theme()
	get_viewport().size_changed.connect(_fit_to_screen)
	_fit_to_screen()
	add_child(hud)
	add_child(menu)
	add_child(picker)
	add_child(result_card)
	result_card.chosen.connect(_on_result_choice)
	hud.undo_pressed.connect(func() -> void: game.request_undo())
	hud.hint_pressed.connect(func() -> void: game.request_hint())
	hud.view_pressed.connect(func() -> void: game.request_view_reset())
	hud.resign_pressed.connect(func() -> void: game.request_resign())
	hud.menu_pressed.connect(open_pause)
	menu.action.connect(_on_menu_action)
	menu.style_changed.connect(func(b: String, p: String) -> void: game.apply_styles(b, p))
	picker.applied.connect(func(b: String, p: String) -> void: game.apply_styles(b, p))
	picker.done.connect(func() -> void:
		var f := FileAccess.open(ONBOARDED_PATH, FileAccess.WRITE)
		if f: f.store_string("1")
		menu.set_styles(game.BOARD_THEME_ORDER, game.PIECE_THEME_ORDER, game.board_theme, game.piece_theme)
	)
	menu.hide()


## The project's canvas is 1080 units tall; the interface is laid out for a
## 700-unit-tall phone screen and scaled up, so every control and every line of
## text is a comfortable thumb size on a real device.
const UI_HEIGHT := 700.0


func _fit_to_screen() -> void:
	var view := get_viewport().get_visible_rect().size
	var k := maxf(1.0, view.y / UI_HEIGHT)
	scale = Vector2(k, k)
	position = Vector2.ZERO
	size = view / k


func set_safe_area(margins: Rect2) -> void:
	var k := scale.x if scale.x > 0.0 else 1.0
	margins = Rect2(margins.position / k, margins.size / k)
	_safe = margins
	hud.set_safe_area(margins)
	menu.set_safe_area(margins)
	picker.set_safe_area(margins)


func _on_result_choice(id: String) -> void:
	match id:
		"new_game": game.request_new_game()
		"review": game.request_analysis()
		"main_menu": game.request_main_menu()


func show_result(outcome: String, title: String, how: String, plies: int) -> void:
	result_card.show_card(outcome, title, how, plies)


func hide_result() -> void:
	result_card.hide_card()


func any_modal_open() -> bool:
	if menu.visible or picker.visible or result_card.visible:
		return true
	for key in _sheets:
		if is_instance_valid(_sheets[key]) and _sheets[key].visible:
			return true
	return false


## Closes the top-most screen; returns false when nothing was open (so the
## Android back button can fall through to the game's own handling).
func back() -> bool:
	for key in _sheets:
		var sheet: UiSheet = _sheets[key]
		if is_instance_valid(sheet) and sheet.visible:
			sheet.close()
			return true
	if picker.visible:
		picker.close()
		return true
	return false


const ONBOARDED_PATH := "user://style_chosen.txt"


func show_menu(can_continue: bool) -> void:
	menu.set_continue_available(can_continue)
	menu.set_styles(game.BOARD_THEME_ORDER, game.PIECE_THEME_ORDER, game.board_theme, game.piece_theme)
	menu.show()
	game.set_menu_view(true)
	hud.hide()
	menu.modulate.a = 0.0
	create_tween().tween_property(menu, "modulate:a", 1.0, 0.25)


func hide_menu() -> void:
	for key in _sheets:
		if is_instance_valid(_sheets[key]):
			_sheets[key].hide()
	picker.hide()
	if menu.visible:
		var tween := create_tween()
		tween.tween_property(menu, "modulate:a", 0.0, 0.18)
		tween.tween_callback(menu.hide)
		game.set_menu_view(false)
	hud.show()


func apply_language() -> void:
	# The root stays left-to-right (screens are laid out by hand); sheets and
	# their rows mirror themselves for Persian.
	layout_direction = Control.LAYOUT_DIRECTION_LTR
	hud.apply_language()
	menu.apply_language()
	for key in _sheets:
		if is_instance_valid(_sheets[key]):
			_sheets[key].queue_free()
	_sheets.clear()


func set_text_scale(scale: float) -> void:
	theme = UiKit.build_theme(scale)


func _on_menu_action(id: String) -> void:
	match id:
		"continue": game.continue_game()
		"ai": open_match_setup()
		"local": game.start_local_game()
		"themes": open_styles()
		"archive": game.show_archive()
		"settings": open_settings()
		"learn": open_learn()


func _sheet(key: String, title: String, width := 640.0) -> UiSheet:
	if _sheets.has(key) and is_instance_valid(_sheets[key]):
		_sheets[key].queue_free()
	var sheet := UiSheet.make(title, width)
	add_child(sheet)
	_sheets[key] = sheet
	return sheet


func open_styles() -> void:
	# The picker stands alone over the live board; the home screen waits.
	var menu_was_open := menu.visible
	menu.hide()
	if not picker.closed.is_connected(_after_styles):
		picker.closed.connect(_after_styles.bind(menu_was_open), CONNECT_ONE_SHOT)
	picker.open(game.BOARD_THEME_ORDER, game.PIECE_THEME_ORDER, game.board_theme, game.piece_theme)


func _after_styles(menu_was_open: bool) -> void:
	if menu_was_open:
		menu.set_styles(game.BOARD_THEME_ORDER, game.PIECE_THEME_ORDER, game.board_theme, game.piece_theme)
		menu.show()


# ---------------------------------------------------------------------------
# Match setup
# ---------------------------------------------------------------------------

func open_match_setup() -> void:
	var sheet := _sheet("setup", Strings.t("match_setup"), 620.0)
	_pending_level = game.ai_difficulty
	_pending_color = "white" if game.human_color == 0 else "black"
	sheet.content.add_child(UiSheet.section(Strings.t("difficulty")))
	var levels := UiSegmented.new()
	levels.set_options([["easy", Strings.t("easy")], ["medium", Strings.t("medium")], ["hard", Strings.t("hard")], ["professional", Strings.t("professional")]], _pending_level)
	sheet.content.add_child(levels)
	var level_hint := UiKit.label(Strings.t(_pending_level + "_hint"), 15, UiKit.INK_MUTED)
	level_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sheet.content.add_child(level_hint)
	levels.selected.connect(func(id: String) -> void:
		_pending_level = id
		level_hint.text = Strings.t(id + "_hint")
	)
	sheet.content.add_child(UiSheet.section(Strings.t("play_as")))
	var colors := UiSegmented.new()
	colors.set_options([["white", Strings.t("white")], ["black", Strings.t("black")], ["random", Strings.t("random")]], _pending_color)
	colors.selected.connect(func(id: String) -> void: _pending_color = id)
	sheet.content.add_child(colors)
	var spacer := Control.new()
	spacer.custom_minimum_size = Vector2(0, 6)
	sheet.content.add_child(spacer)
	var start := UiKit.button(Strings.t("start"), true, 21)
	start.custom_minimum_size = Vector2(0, 60)
	start.pressed.connect(func() -> void:
		var color := _pending_color
		if color == "random":
			color = "white" if randi() % 2 == 0 else "black"
		sheet.hide()
		game.start_ai_game_with(_pending_level, 0 if color == "white" else 1)
	)
	sheet.content.add_child(start)
	sheet.open()


# ---------------------------------------------------------------------------
# Settings
# ---------------------------------------------------------------------------

func _switch_row(sheet: UiSheet, key: String, title_key: String, hint_key := "") -> void:
	var sw := UiSwitch.new()
	sw.set_on(bool(game.get_setting(key)))
	sw.toggled.connect(func(on: bool) -> void: game.set_setting(key, on))
	sheet.content.add_child(UiSheet.row(Strings.t(title_key), Strings.t(hint_key) if hint_key != "" else "", sw))


func open_settings() -> void:
	var sheet := _sheet("settings", Strings.t("settings"), 660.0)
	sheet.content.add_child(UiSheet.section(Strings.t("general")))
	var lang := UiSegmented.new()
	lang.custom_minimum_size = Vector2(230, 0)
	lang.set_options([["en", "English"], ["fa", "فارسی"]], Strings.lang)
	lang.selected.connect(func(id: String) -> void:
		game.set_setting("language", id)
		open_settings()
	)
	sheet.content.add_child(UiSheet.row(Strings.t("language"), "", lang))
	var styles := UiKit.button(Strings.t("open"))
	styles.custom_minimum_size = Vector2(140, 46)
	styles.pressed.connect(func() -> void:
		sheet.hide()
		open_styles()
	)
	sheet.content.add_child(UiSheet.row(Strings.t("styles_row"), "", styles))
	_switch_row(sheet, "sound", "sound")
	_switch_row(sheet, "music", "music")
	_switch_row(sheet, "vibration", "vibration")
	_switch_row(sheet, "clock", "clock", "clock_hint")
	sheet.content.add_child(UiSheet.section(Strings.t("graphics")))
	var gfx := UiSegmented.new()
	gfx.custom_minimum_size = Vector2(340, 0)
	gfx.set_options([["auto", Strings.t("auto")], ["low", Strings.t("low")], ["medium", Strings.t("medium")], ["high", Strings.t("high")]], String(game.get_setting("graphics")))
	gfx.selected.connect(func(id: String) -> void: game.set_setting("graphics", id))
	sheet.content.add_child(UiSheet.row(Strings.t("graphics"), Strings.t("graphics_hint"), gfx))
	_switch_row(sheet, "show_fps", "show_fps")
	sheet.content.add_child(UiSheet.section(Strings.t("accessibility")))
	for key in ["contrast", "colorblind", "motion", "coordinates", "large_text"]:
		_switch_row(sheet, key, key)
	sheet.content.add_child(UiSheet.section(Strings.t("help")))
	var help := HBoxContainer.new()
	help.add_theme_constant_override("separation", 10)
	for spec in [["how_to_play", "tutorial"], ["about", "about"]]:
		var b := UiKit.button(Strings.t(spec[0]))
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.pressed.connect(open_learn.bind(spec[1]))
		help.add_child(b)
	sheet.content.add_child(help)
	sheet.open()


# ---------------------------------------------------------------------------
# Learn (tutorial and about)
# ---------------------------------------------------------------------------

func open_learn(page := "tutorial") -> void:
	var sheet := _sheet("learn", Strings.t("how_to_play") if page == "tutorial" else Strings.t("about"), 700.0)
	var text := RichTextLabel.new()
	text.bbcode_enabled = true
	text.fit_content = true
	text.add_theme_font_size_override("normal_font_size", 18)
	text.add_theme_font_size_override("bold_font_size", 18)
	text.text = game.learn_text(page)
	text.custom_minimum_size = Vector2(620, 0)
	sheet.content.add_child(text)
	var switch_page := UiKit.button(Strings.t("about") if page == "tutorial" else Strings.t("how_to_play"))
	switch_page.pressed.connect(open_learn.bind("about" if page == "tutorial" else "tutorial"))
	sheet.content.add_child(switch_page)
	sheet.open()


# ---------------------------------------------------------------------------
# In-game menu
# ---------------------------------------------------------------------------

func open_pause() -> void:
	var sheet := _sheet("pause", Strings.t("paused"), 520.0)
	var actions := [["resume", true], ["new_game", false], ["analyze", false], ["resign", false], ["settings", false], ["main_menu", false]]
	for spec in actions:
		var id: String = spec[0]
		if id == "resign" and String(game.game.result) != "":
			continue
		if id == "analyze" and game.game.move_notation.size() < 2:
			continue
		var b := UiKit.button(Strings.t(id), spec[1], 19)
		b.custom_minimum_size = Vector2(0, 56)
		if id == "resign":
			b.add_theme_color_override("font_color", UiKit.DANGER)
		b.pressed.connect(func() -> void:
			sheet.hide()
			match id:
				"resume": pass
				"new_game": game.request_new_game()
				"analyze": game.request_analysis()
				"resign": game.request_resign()
				"settings": open_settings()
				"main_menu": game.request_main_menu()
		)
		sheet.content.add_child(b)
	sheet.open()
