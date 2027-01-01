extends Node3D
## Android-first 3D chess presentation and touch controller.

const ChessRules = preload("res://src/chess/chess_game.gd")
const OfflineAI = preload("res://src/ai/offline_ai.gd")
const Diagnostics = preload("res://src/storage/diagnostics.gd")
const ArchiveStore = preload("res://src/storage/game_archive.gd")
const AMBIENT_MUSIC = preload("res://assets/audio/ambient.wav")
const SOUND_STREAMS := {
	"select": preload("res://assets/audio/select.wav"),
	"move": preload("res://assets/audio/move.wav"),
	"capture": preload("res://assets/audio/capture.wav"),
	"check": preload("res://assets/audio/check.wav"),
	"castle": preload("res://assets/audio/castle.wav"),
	"game_over": preload("res://assets/audio/game_over.wav"),
	"win": preload("res://assets/audio/win.wav"),
	"lose": preload("res://assets/audio/lose.wav")
}
## The set, the board and the frame are all generated procedurally; see
## src/render/titan_set.gd. No model files ship with the game.
const TitanSet = preload("res://src/render/titan_set.gd")
const SculptedSet = preload("res://src/render/sculpted_set.gd")
const AppUi = preload("res://src/ui/app_ui.gd")
const Strings = preload("res://src/ui/strings.gd")
const UiKit = preload("res://src/ui/ui_kit.gd")
const PlanarReflection = preload("res://src/render/planar_reflection.gd")
const ChessClock3D = preload("res://src/render/chess_clock_3d.gd")
## Where the chess clock stands on the table, seen from White's side, turned
## to face the player's camera: on wide phone screens beside the right capture
## tray, level with the far half of the board; on narrower screens, where that
## spot falls outside the picture, behind the board's far right corner.
const CHESS_CLOCK_SIDE := [Vector3(7.45, -0.30, -1.5), -30.0]
const CHESS_CLOCK_FAR := [Vector3(5.3, -0.30, -5.4), -20.0]
## Screens at least this much wider than tall get the spot beside the tray.
const CHESS_CLOCK_WIDE_ASPECT := 2.0
const BOARD_SIZE := 8
## Where the camera rests: a low, close three-quarter view, looking at the
## centre of the board along its own axis (zoom slides along that axis).
const CAMERA_HOME := Vector3(0, 9.75, 8.18)
const SQUARE_SIZE := 1.0
## Single source of truth for the in-game version label. project.godot carries
## the same value in application/config/version, and export_presets.cfg carries
## the matching version/name, so the UI, the About window and the store build
## can never drift apart again.
const APP_VERSION_FALLBACK := "0.17.0-beta.7"
const APP_BUILD := "22.72"
const PIECE_KINDS := {"p": "pawn", "r": "rook", "n": "knight", "b": "bishop", "q": "queen", "k": "king"}

## ---------------------------------------------------------------------------
## User-selectable themes
##
## The board and the pieces are chosen independently, the way a real set is
## chosen: any of the four boards can be played with any of the four sets of
## pieces. Both lists are plain data, and every colour, roughness and tile
## pattern the renderer uses is read from them, so adding a fifth theme is a
## dictionary entry and nothing else.
##
## The colour values are not free choices. They were calibrated against this
## scene's ACES tonemapping: the pale square is the single albedo closest to the
## clip point, and anything above about 0.75 renders as flat #ffffff with no
## shading left on it. Every light square below is under that, and every piece
## albedo is a shade off white, for the same reason.
## ---------------------------------------------------------------------------
const BOARD_THEME_ORDER := ["tournament", "marble", "lapis"]
const PIECE_THEME_ORDER := ["boxwood", "ivory", "lapis"]
## What a fresh install wears.
const DEFAULT_PIECE_THEME := "boxwood"
const DEFAULT_BOARD_THEME := "tournament"

## Three looks, each a board and a set made for each other (they can still be
## mixed). Every surface is a real material: scanned walnut and maple veneers,
## or polished stone. "light_tex"/"dark_tex" name textures in assets/wood and
## "light_mul"/"dark_mul" tint them; all values stay below the tonemapper's
## clip point so the stone keeps its figure.
const BOARD_THEMES := {
	# Club tournament: figured walnut and maple, brass inlay, leather desk.
	"tournament": {
		"label": "WALNUT & MAPLE",
		"trim": Color(0.66, 0.50, 0.22),
		"label_color": Color(0.86, 0.72, 0.44),
		"swatch_light": Color(0.88, 0.76, 0.56),
		"swatch_dark": Color(0.36, 0.20, 0.10),
	},
	# White Calacatta and black Nero Marquina in an ebony frame with a gold rule.
	"marble": {
		"label": "MARBLE & GOLD",
		"trim": Color(0.74, 0.56, 0.22),
		"label_color": Color(0.92, 0.78, 0.46),
		"swatch_light": Color(0.88, 0.86, 0.82),
		"swatch_dark": Color(0.08, 0.08, 0.08),
	},
	# Lapis lazuli and travertine in walnut with a gold rule.
	"lapis": {
		"label": "LAPIS & TRAVERTINE",
		"trim": Color(0.70, 0.54, 0.22),
		"label_color": Color(0.90, 0.76, 0.46),
		"swatch_light": Color(0.90, 0.85, 0.74),
		"swatch_dark": Color(0.13, 0.22, 0.58),
	},
}

const BOARD_LOOKS := {
	"tournament": {"light": Color(0.60, 0.50, 0.36), "dark": Color(0.25, 0.15, 0.085), "felt": Color(0.03, 0.075, 0.05),
		"light_tex": "maple", "dark_tex": "walnut", "light_mul": Color(0.84, 0.83, 0.79), "dark_mul": Color(0.62, 0.64, 0.68),
		"figure": 0.0, "grain": 0.0, "rough": 0.30, "mirror": 0.0,
		"frame": Color(0.19, 0.10, 0.055), "frame_grain": Color(0.12, 0.06, 0.03), "frame_grain_amount": 0.0, "frame_tex": true,
		"table": Color(0.30, 0.22, 0.17), "table_tex": "leather", "table_tint": Color(0.42, 0.38, 0.36), "background": Color(0.085, 0.085, 0.095)},
	"marble": {"light": Color(0.68, 0.67, 0.64), "dark": Color(0.05, 0.05, 0.05), "felt": Color(0.035, 0.035, 0.04),
		"light_tex": "marble_white", "dark_tex": "marble_black", "light_mul": Color(0.70, 0.69, 0.67), "dark_mul": Color(0.80, 0.80, 0.80),
		"figure": 0.0, "grain": 0.0, "rough": 0.14, "mirror": 0.0,
		"frame": Color(0.045, 0.04, 0.038), "frame_grain": Color(0.02, 0.02, 0.02), "frame_grain_amount": 0.0, "frame_tex": false,
		"table": Color(0.30, 0.29, 0.28), "table_tex": "marble_black", "table_tint": Color(0.32, 0.32, 0.33), "background": Color(0.07, 0.07, 0.075)},
	"lapis": {"light": Color(0.70, 0.66, 0.57), "dark": Color(0.10, 0.17, 0.46), "felt": Color(0.035, 0.05, 0.11),
		"light_tex": "travertine", "dark_tex": "lapis", "light_mul": Color(0.66, 0.64, 0.61), "dark_mul": Color(0.40, 0.42, 0.48),
		"figure": 0.0, "grain": 0.0, "rough": 0.20, "mirror": 0.0,
		"frame": Color(0.22, 0.12, 0.065), "frame_grain": Color(0.12, 0.06, 0.03), "frame_grain_amount": 0.0, "frame_tex": true,
		"table": Color(0.30, 0.22, 0.17), "table_tex": "frame", "table_tint": Color(0.36, 0.32, 0.30), "background": Color(0.08, 0.08, 0.09)},
}

## Each board look comes with the set made for it.
const THEME_PIECES := {"tournament": "boxwood", "marble": "ivory", "lapis": "lapis"}

const PIECE_THEMES := {
	"boxwood": {"label": "BOXWOOD & EBONY", "swatch_light": Color(0.90, 0.72, 0.46), "swatch_dark": Color(0.12, 0.10, 0.09)},
	"ivory": {"label": "IVORY & GOLD", "swatch_light": Color(0.92, 0.89, 0.82), "swatch_dark": Color(0.08, 0.08, 0.08)},
	"lapis": {"label": "TRAVERTINE & LAPIS", "swatch_light": Color(0.90, 0.85, 0.74), "swatch_dark": Color(0.13, 0.22, 0.58)},
}

@onready var board: Node3D = $Board
@onready var camera_rig: Node3D = $CameraRig
@onready var camera: Camera3D = $CameraRig/Camera3D

var game := ChessRules.new()
var archive := ArchiveStore.new()
var pieces_root := Node3D.new()
var highlights_root := Node3D.new()
var decor_root := Node3D.new()
var coordinates_root := Node3D.new()
var captured_root := Node3D.new()
var _mesh_cache: Dictionary = {}
var selected := Vector2i(-1, -1)
var selected_moves: Array[Dictionary] = []
var last_move: Dictionary = {}
var play_vs_ai := true
var human_color := ChessRules.WHITE
var ai_difficulty := "medium"
var language := "en"
var ai_thinking := false
var ai_generation := 0
var animating_move := false
var _dragging := false
var _pointer_moved := false
var _last_pointer := Vector2.ZERO
var _touches: Dictionary = {}
var _pinch_distance := 0.0
var _drag_piece_from := Vector2i(-1, -1)
var _drag_piece_active := false
var haptics_enabled := true
var graphics_quality := "auto"
var _auto_quality_override := ""
var _low_fps_seconds := 0
var _fps_accumulator := 0.0
var capture_effects_enabled := true
var high_contrast_enabled := false
var reduced_motion_enabled := false
var coordinates_enabled := true
var colorblind_enabled := false
var large_text_enabled := false
## Dragging empty board space turns the camera only when the player asks for
## it in Settings: on a phone a finger resting on the board kept spinning it.
var board_rotate_enabled := false
var _press_position := Vector2.ZERO
## How far a finger must travel before a touch counts as a drag, in pixels
## (about 4% of the screen height, so the same on every phone).
func _drag_slop() -> float:
	return maxf(18.0, get_viewport().get_visible_rect().size.y * 0.04)
var sound_enabled := true
var sound_volume := 0.75
var music_enabled := true
var music_volume := 0.28
var _sound_players: Dictionary = {}
var _music_player: AudioStreamPlayer
var _game_over_dialog: AcceptDialog
var _resign_dialog: ConfirmationDialog
var _archive_window: Window
var _archive_list: VBoxContainer
var _ui_theme := Theme.new()
var _archived_current_game := false
var _has_resumable_game := false
## Time controls offered on the New game screen: base minutes per side and
## seconds added to the mover's clock after every move. "off" plays untimed.
const TIME_CONTROLS := {"off": [0, 0], "3+2": [3, 2], "5+0": [5, 0], "10+0": [10, 0], "15+10": [15, 10]}
## The time control of the game on the board, and the one the New game screen
## remembers for the next game (first install: off).
var time_control := "off"
var time_choice := "off"
var time_base := 0.0
var time_increment := 0.0
## True while the game on the board is timed; derived from time_control.
var clock_enabled := false
var white_time := 600.0
var black_time := 600.0
## Both clocks as they stood before each move of this game, so Undo can put
## the time back along with the move.
var _clock_history: Array = []
var _chess_clock: Node3D
var _autosave_accumulator := 0.0
const AUTOSAVE_PATH := "user://autosave.json"
const PIECE_THEME_PATH := "user://piece_theme.txt"
const BOARD_THEME_PATH := "user://board_theme.txt"
var piece_theme := DEFAULT_PIECE_THEME
var board_theme := DEFAULT_BOARD_THEME
## Guards the pending move animation so a scene rebuild can never leave
## animating_move stuck on true (which would freeze all board input).
var _move_tween: Tween
var _move_finished_callback: Callable
var _promotion_popup: PopupPanel
## Promotions change the piece kind, so the whole board is rebuilt for that move.
var _needs_full_piece_rebuild := false
var _app_version := APP_VERSION_FALLBACK
var _hint_move: Dictionary = {}
var _hint_fen := ""
var _hint_busy := false
var _analysis_dialog: AcceptDialog
var _analysis_busy := false
var app_ui: AppUi
var show_fps := false
var _hud_touches := {}
## Engine searches running on the worker pool; the scene waits for them before
## it is freed so no task ever calls back into a deleted node.
var _tasks: Array[int] = []
var _board_parts: Array[Node] = []
var _playtest := false


func _ready() -> void:
	# Seed the global RNG. Without this, every "random" AI choice and every
	# archive id is identical on each launch.
	randomize()
	var configured_version := str(ProjectSettings.get_setting("application/config/version", ""))
	_app_version = configured_version if configured_version != "" else APP_VERSION_FALLBACK
	Diagnostics.start(_app_version)
	_load_piece_theme()
	_load_board_theme()
	if not FileAccess.file_exists(LOOK_V2_PATH):
		var flag := FileAccess.open(LOOK_V2_PATH, FileAccess.WRITE)
		if flag: flag.store_string("1")
	_setup_environment()
	_setup_piece_materials()
	decor_root.name = "EnvironmentDetails"
	coordinates_root.name = "BoardCoordinates"
	board.add_child(decor_root)
	board.add_child(coordinates_root)
	_build_board_parts()
	pieces_root.name = "Pieces"
	highlights_root.name = "Highlights"
	board.add_child(highlights_root)
	board.add_child(pieces_root)
	captured_root.name = "CapturedPieces"
	board.add_child(captured_root)
	_chess_clock = ChessClock3D.new()
	_chess_clock.name = "ChessClock"
	_chess_clock.visible = false
	board.add_child(_chess_clock)
	_has_resumable_game = _load_autosave()
	if not _has_resumable_game:
		game.reset()
	_create_pieces()
	_create_ui()
	_create_audio()
	_apply_graphics_quality()
	_apply_accessibility()
	get_viewport().size_changed.connect(_apply_safe_area)
	_apply_safe_area()
	_update_status()
	# CI's emulator job starts debug builds with --playtest to drive the game.
	var playtest_flag := FileAccess.file_exists("user://playtest.flag")
	if playtest_flag:
		DirAccess.remove_absolute(ProjectSettings.globalize_path("user://playtest.flag"))
	if OS.is_debug_build() and (playtest_flag or "--playtest" in OS.get_cmdline_user_args() + OS.get_cmdline_args()):
		var flag := FileAccess.open("user://style_chosen.txt", FileAccess.WRITE)
		if flag: flag.store_string("1")
		_playtest = true
	_show_main_menu()
	if _playtest:
		var tester: Node = load("res://src/dev/playtest.gd").new()
		add_child(tester)
		tester.start(self)


func _process(delta: float) -> void:
	_fps_accumulator += delta
	if _fps_accumulator >= 1.0:
		_fps_accumulator = 0.0
		_monitor_performance()
	var clock_expired := false
	if clock_enabled and game.result == "":
		if game.turn == ChessRules.WHITE:
			white_time = maxf(0.0, white_time - delta)
			if white_time <= 0.0:
				game.result = "Black wins on time"
		else:
			black_time = maxf(0.0, black_time - delta)
			if black_time <= 0.0:
				game.result = "White wins on time"
		clock_expired = game.result != ""
	if clock_expired:
		# Runs exactly once, on the frame the clock ran out.
		_update_status()
		_show_game_over_if_needed()
		_save_autosave()
	_update_clock_label()
	_autosave_accumulator += delta
	if _autosave_accumulator >= 5.0:
		_autosave_accumulator = 0.0
		_save_autosave()


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_PAUSED or what == NOTIFICATION_WM_CLOSE_REQUEST:
		_save_autosave()
		Diagnostics.set_state("paused")
		if is_instance_valid(_music_player): _music_player.stream_paused = true
	elif what == NOTIFICATION_APPLICATION_RESUMED:
		Diagnostics.set_state("running")
		if is_instance_valid(_music_player) and music_enabled: _music_player.stream_paused = false


func _setup_environment() -> void:
	# A soft studio: one warm key light with soft shadows, a gentle fill from the
	# other side and a neutral ambient, so both colours keep their form. The
	# backdrop colour is set per board theme in _create_board().
	var environment := Environment.new()
	environment.background_mode = Environment.BG_COLOR
	environment.background_color = Color("141a26")
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color(0.64, 0.62, 0.60)
	environment.ambient_light_energy = 0.24
	environment.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED
	environment.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	environment.tonemap_exposure = 1.0
	environment.tonemap_white = 6.0
	environment.glow_enabled = false
	environment.adjustment_enabled = true
	environment.adjustment_contrast = 1.16
	environment.adjustment_saturation = 0.90
	$KeyLight.light_energy = 1.22
	$KeyLight.light_color = Color(1.0, 0.89, 0.74)
	$KeyLight.rotation_degrees = Vector3(-52, -38, 0)
	$KeyLight.shadow_enabled = true
	$KeyLight.shadow_opacity = 0.9
	$KeyLight.shadow_bias = 0.04
	$KeyLight.shadow_normal_bias = 1.6
	$KeyLight.shadow_blur = 2.2
	$KeyLight.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	$KeyLight.directional_shadow_max_distance = 26.0
	$FillLight.light_energy = 0.16
	$FillLight.light_color = Color(0.85, 0.88, 1.0)
	$FillLight.rotation_degrees = Vector3(-35, 140, 0)
	$FillLight.shadow_enabled = false
	$RimLight.light_energy = 1.0
	$RimLight.light_color = Color(1.0, 0.92, 0.82)
	$RimLight.rotation_degrees = Vector3(-20, 175, 0)
	$RimLight.shadow_enabled = false
	$BounceLight.light_energy = 0.0
	$BounceLight.visible = false
	$WorldEnvironment.environment = environment


## ---------------------------------------------------------------------------
## Board and pieces
##
## Everything visible on the table is built by src/render/titan_set.gd: turned
## pieces with a carved knight, one polished slab for the 64 squares with a live
## mirror of the pieces, and a lacquered frame. This file only decides where
## things go and which theme they wear.
## ---------------------------------------------------------------------------

const BOARD_TOP := 0.07
var _board_material: ShaderMaterial
var _reflection: Node


func _setup_piece_materials() -> void:
	SculptedSet.clear_cache()


func _create_board() -> void:
	var palette: Dictionary = BOARD_THEMES.get(board_theme, BOARD_THEMES[DEFAULT_BOARD_THEME])
	var look: Dictionary = BOARD_LOOKS.get(board_theme, BOARD_LOOKS[DEFAULT_BOARD_THEME])
	# The playing surface: one slab, its top face exactly at BOARD_TOP, which is
	# the plane _screen_to_square() picks against.
	_board_material = TitanSet.board_material(look.light, look.dark, look.figure, look.grain, look.rough, look.mirror)
	if look.has("light_tex"):
		TitanSet.set_board_textures(_board_material, look.light_tex, look.dark_tex, look.light_mul, look.dark_mul)
	var slab := MeshInstance3D.new()
	slab.name = "Squares"
	var slab_mesh := BoxMesh.new()
	slab_mesh.size = Vector3(8.0 * SQUARE_SIZE, 0.14, 8.0 * SQUARE_SIZE)
	slab.mesh = slab_mesh
	slab.position.y = BOARD_TOP - 0.07
	slab.material_override = _board_material
	slab.layers = TitanSet.LAYER_BOARD
	slab.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	board.add_child(slab)
	# The frame: a thin inlay lip, a broad flat band for the coordinates, a
	# rounded outer edge and a deep apron. Repeated points are hard edges.
	var frame_profile := [
		Vector2(0.0, -0.06), Vector2(0.0, BOARD_TOP + 0.012), Vector2(0.0, BOARD_TOP + 0.012),
		Vector2(0.012, BOARD_TOP + 0.024), Vector2(0.03, BOARD_TOP + 0.028), Vector2(0.03, BOARD_TOP + 0.028),
		Vector2(0.62, BOARD_TOP + 0.028), Vector2(0.62, BOARD_TOP + 0.028),
		Vector2(0.66, BOARD_TOP + 0.020), Vector2(0.69, BOARD_TOP - 0.005), Vector2(0.70, BOARD_TOP - 0.04),
		Vector2(0.70, -0.30), Vector2(0.70, -0.30), Vector2(0.0, -0.30),
	]
	var frame := MeshInstance3D.new()
	frame.name = "Frame"
	frame.mesh = TitanSet.frame_mesh(4.0 * SQUARE_SIZE, frame_profile)
	frame.material_override = TitanSet.frame_material(look.frame, look.frame_grain, look.frame_grain_amount, look.get("frame_tex", false))
	frame.layers = TitanSet.LAYER_BOARD
	board.add_child(frame)
	# A gold inlay line just inside the coordinate band.
	var inlay_profile := [
		Vector2(0.055, BOARD_TOP + 0.0285), Vector2(0.075, BOARD_TOP + 0.0285),
	]
	var inlay := MeshInstance3D.new()
	inlay.name = "Inlay"
	inlay.mesh = TitanSet.frame_mesh(4.0 * SQUARE_SIZE, inlay_profile)
	var inlay_material := StandardMaterial3D.new()
	inlay_material.albedo_color = palette.trim.lightened(0.25)
	inlay_material.metallic = 0.85
	inlay_material.roughness = 0.28
	inlay.material_override = inlay_material
	inlay.layers = TitanSet.LAYER_BOARD
	inlay.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	board.add_child(inlay)
	# A dark table far below catches the board's shadow and grounds it.
	var table := MeshInstance3D.new()
	table.name = "Table"
	var table_mesh := PlaneMesh.new()
	table_mesh.size = Vector2(60, 60)
	table.mesh = table_mesh
	table.position.y = -0.30
	var table_material := StandardMaterial3D.new()
	table_material.albedo_color = look.table
	table_material.roughness = 1.0
	table_material.metallic_specular = 0.0
	if look.has("table_tex"):
		table_material.albedo_texture = TitanSet.wood_texture(look.table_tex)
		table_material.albedo_color = look.get("table_tint", Color(0.42, 0.38, 0.36))
		table_material.uv1_scale = Vector3(14, 14, 1)
		table_material.roughness = 0.62
		table_material.metallic_specular = 0.3
	table.material_override = table_material
	table.layers = TitanSet.LAYER_BOARD
	board.add_child(table)
	_add_board_coordinates()
	_add_capture_trays(look)
	var environment: Environment = $WorldEnvironment.environment
	if environment:
		environment.background_color = look.background
	if float(look.mirror) > 0.0:
		_setup_reflection()


## Two felt-lined trays beside the board, where captured pieces are stood up.
func _add_capture_trays(look: Dictionary) -> void:
	var felt := StandardMaterial3D.new()
	felt.albedo_color = look.get("felt", Color(look.table).lerp(Color(0.10, 0.10, 0.11), 0.4))
	felt.roughness = 1.0
	felt.metallic_specular = 0.1
	var rim := TitanSet.frame_material(look.frame, look.frame_grain, look.frame_grain_amount, look.get("frame_tex", false))
	for side in [-1.0, 1.0]:
		var tray := MeshInstance3D.new()
		tray.name = "CaptureTray"
		var tray_mesh := BoxMesh.new()
		tray_mesh.size = Vector3(1.5, 0.10, 8.6)
		tray.mesh = tray_mesh
		tray.material_override = rim
		tray.position = Vector3(side * 5.75, -0.18, 0)
		tray.layers = TitanSet.LAYER_BOARD
		board.add_child(tray)
		var bed := MeshInstance3D.new()
		var bed_mesh := BoxMesh.new()
		bed_mesh.size = Vector3(1.34, 0.02, 8.44)
		bed.mesh = bed_mesh
		bed.material_override = felt
		bed.position = Vector3(side * 5.75, -0.12, 0)
		bed.layers = TitanSet.LAYER_BOARD
		board.add_child(bed)


func _rebuild_captured_display() -> void:
	for child in captured_root.get_children():
		child.queue_free()
	# White's captures (black pieces) stand on the right of White, Black's on
	# the left, ordered by value so the material balance reads at a glance.
	var order := "qrbnp"
	for data in [[game.captured_by_white, 1.0], [game.captured_by_black, -1.0]]:
		var pieces: Array = data[0].duplicate()
		pieces.sort_custom(func(a, b): return order.find(String(a).to_lower()) < order.find(String(b).to_lower()))
		for i in pieces.size():
			var code := String(pieces[i])
			var holder := Node3D.new()
			var column := i % 2
			var row := i / 2
			var side: float = data[1]
			holder.position = Vector3(side * (5.45 + column * 0.6), -0.11, side * (-3.1 + row * 0.95) * -1.0)
			holder.scale = Vector3.ONE * 0.72
			var model := MeshInstance3D.new()
			var captured_kind := _kind_for_code(code)
			model.mesh = SculptedSet.piece_mesh(captured_kind)
			model.material_override = _sculpted_material(code, captured_kind)
			model.scale = Vector3.ONE * SculptedSet.SCALE
			model.rotation.y = PI * 0.5 * side
			holder.add_child(model)
			captured_root.add_child(holder)


func _setup_reflection() -> void:
	if is_instance_valid(_reflection):
		_reflection.queue_free()
	_reflection = PlanarReflection.new()
	_reflection.name = "BoardReflection"
	add_child(_reflection)
	_reflection.setup(camera, _board_material, BOARD_TOP, 0.5)


func _add_board_coordinates() -> void:
	var label_color: Color = BOARD_THEMES.get(board_theme, BOARD_THEMES[DEFAULT_BOARD_THEME]).label_color
	var label_y := BOARD_TOP + 0.031
	var offset := 4.0 * SQUARE_SIZE + 0.33
	for index in BOARD_SIZE:
		for data in [
			["abcdefgh"[index], Vector3((index - 3.5) * SQUARE_SIZE, label_y, offset)],
			[str(8 - index), Vector3(-offset, label_y, (index - 3.5) * SQUARE_SIZE)]
		]:
			var label := Label3D.new()
			label.text = data[0]
			label.font_size = 40
			label.modulate = label_color
			label.shaded = false
			label.outline_size = 0
			label.position = data[1]
			label.rotation_degrees.x = -90.0
			label.pixel_size = 0.0040
			label.layers = TitanSet.LAYER_BOARD
			label.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			coordinates_root.add_child(label)


func _create_pieces() -> void:
	for child in pieces_root.get_children():
		child.queue_free()
	for rank in BOARD_SIZE:
		for file in BOARD_SIZE:
			var code: String = game.board[rank][file]
			if code != "":
				_add_piece(_kind_for_code(code), code, file, rank, null, null)


## Reconciles the piece nodes with the current board without rebuilding all
## thirty-two pieces after every move. Nodes that stay on the same square with
## the same piece kind are reused; only the moved, captured and promoted pieces
## are touched. _create_pieces() is still used for resets and quality changes.
func _sync_pieces() -> void:
	# One node per occupied square. Anything else - a captured piece whose
	# animation never finished, a node already on its way out, a duplicate left
	# by an interrupted move - is removed here, so a taken piece can never stay
	# standing inside the piece that took it.
	var existing: Dictionary = {}
	for piece in pieces_root.get_children():
		if piece.is_queued_for_deletion() or piece.get_meta("captured", false):
			continue  # a taken piece finishes its fall and frees itself
		var square: Vector2i = piece.get_meta("square", Vector2i(-1, -1))
		if square.x < 0 or square.x >= BOARD_SIZE or square.y < 0 or square.y >= BOARD_SIZE:
			piece.queue_free()
			continue
		if existing.has(square):
			var code_here: String = game.board[square.y][square.x]
			var keep: Node3D = existing[square]
			if String(keep.get_meta("code", "")) != code_here and String(piece.get_meta("code", "")) == code_here:
				keep.queue_free()
				existing[square] = piece
			else:
				piece.queue_free()
			continue
		existing[square] = piece
	for rank in BOARD_SIZE:
		for file in BOARD_SIZE:
			var square := Vector2i(file, rank)
			var code: String = game.board[rank][file]
			if not existing.has(square):
				if code != "":
					_add_piece(_kind_for_code(code), code, file, rank, null, null)
				continue
			var node: Node3D = existing[square]
			if code == "":
				node.queue_free()
				continue
			var kind := _kind_for_code(code)
			if String(node.get_meta("kind", "")) != kind or String(node.get_meta("code", "")) != code:
				node.queue_free()
				_add_piece(kind, code, file, rank, null, null)
			else:
				node.name = _piece_node_name(kind, file, rank)
				node.set_meta("square", square)
				node.position = _square_position(file, rank)
				node.rotation = Vector3.ZERO
				node.scale = Vector3.ONE


func _square_position(file: int, rank: int) -> Vector3:
	return Vector3((file - 3.5) * SQUARE_SIZE, BOARD_TOP, (rank - 3.5) * SQUARE_SIZE)


func _kind_for_code(code: String) -> String:
	return String(PIECE_KINDS.get(code.to_lower(), "pawn"))


func _sculpted_material(code: String, kind: String) -> Material:
	return SculptedSet.piece_material(piece_theme, code == code.to_upper(), kind, _effective_graphics_quality() != "low")


func _piece_node_name(kind: String, file: int, rank: int) -> String:
	return "%s_%d_%d" % [kind.capitalize(), file, rank]


func _add_piece(kind: String, code: String, file: int, rank: int, _body: Material = null, _accent: Material = null) -> void:
	var is_white := code == code.to_upper()
	var piece := Node3D.new()
	piece.name = _piece_node_name(kind, file, rank)
	piece.position = _square_position(file, rank)
	piece.set_meta("square", Vector2i(file, rank))
	piece.set_meta("kind", kind)
	piece.set_meta("code", code)
	pieces_root.add_child(piece)
	var model := MeshInstance3D.new()
	model.name = "Body"
	model.mesh = SculptedSet.piece_mesh(kind)
	model.material_override = _sculpted_material(code, kind)
	model.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	model.scale = Vector3.ONE * SculptedSet.SCALE
	# Every piece is modelled facing +Z. White sits on ranks 1-2 (positive Z in
	# board space) and faces the far side, so it is turned half a revolution.
	model.rotation.y = PI if is_white else 0.0
	piece.add_child(model)
	piece.add_child(TitanSet.contact_shadow())


func _create_ui() -> void:
	Strings.lang = language
	app_ui = AppUi.new()
	$UI.add_child(app_ui)
	app_ui.setup(self)
	app_ui.menu.set_version("v" + _version_label())
	app_ui.hud.fps_label.visible = show_fps
	_create_game_panels()
	app_ui.apply_language()


func _create_game_panels() -> void:
	_game_over_dialog = AcceptDialog.new()
	_game_over_dialog.title = "GAME OVER"
	_game_over_dialog.min_size = Vector2i(460, 240)
	_game_over_dialog.confirmed.connect(_show_main_menu)
	_game_over_dialog.add_button("ANALYZE", true, "analyze")
	_game_over_dialog.custom_action.connect(func(action: StringName) -> void:
		if action == &"analyze":
			_game_over_dialog.hide()
			_analyze_game()
	)
	$UI.add_child(_game_over_dialog)
	_analysis_dialog = AcceptDialog.new()
	_analysis_dialog.title = "GAME ANALYSIS"
	_analysis_dialog.min_size = Vector2i(620, 460)
	var analysis_text := RichTextLabel.new()
	analysis_text.name = "Report"
	analysis_text.bbcode_enabled = true
	analysis_text.fit_content = false
	analysis_text.custom_minimum_size = Vector2(580, 380)
	_analysis_dialog.add_child(analysis_text)
	$UI.add_child(_analysis_dialog)

	_resign_dialog = ConfirmationDialog.new()
	_resign_dialog.title = "RESIGN GAME"
	_resign_dialog.dialog_text = "Are you sure you want to resign?"
	_resign_dialog.min_size = Vector2i(440, 210)
	_resign_dialog.confirmed.connect(_confirm_resign)
	$UI.add_child(_resign_dialog)

	_archive_window = Window.new()
	_archive_window.title = "GAME ARCHIVE"
	_archive_window.size = Vector2i(720, 620)
	_archive_window.process_mode = Node.PROCESS_MODE_WHEN_PAUSED
	_archive_window.close_requested.connect(_archive_window.hide)
	var scroll := ScrollContainer.new()
	_archive_window.add_child(scroll)
	scroll.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_archive_list = VBoxContainer.new()
	_archive_list.custom_minimum_size = Vector2(680, 0)
	_archive_list.add_theme_constant_override("separation", 10)
	scroll.add_child(_archive_list)
	$UI.add_child(_archive_window)

	_apply_language()
	_apply_accessibility()


func _text(key: String) -> String:
	var fa := {
		"continue": "ادامه بازی", "new_ai": "بازی جدید با هوش مصنوعی", "local": "بازی دونفره محلی",
		"close": "بستن منو", "white": "سفید", "black": "سیاه", "play_as": "بازی با مهره‌های: ",
		"analyzing": "در حال تحلیل بازی…", "level": "سطح هوش مصنوعی: ", "easy": "آسان", "medium": "متوسط", "hard": "سخت", "professional": "حرفه‌ای",
		"white_turn": "نوبت سفید", "black_turn": "نوبت سیاه", "check": " — کیش", "thinking": "هوش مصنوعی در حال فکر کردن...",
		"moves": "حرکت‌ها", "white_captured": "گرفته‌های سفید: ", "black_captured": "گرفته‌های سیاه: ",
		"language": "زبان: فارسی", "game_over": "پایان بازی", "resign_confirm": "آیا مطمئن هستید که می‌خواهید تسلیم شوید؟",
		"saved_automatically": "\n\nبازی به‌صورت خودکار ذخیره شد.",
		"style": "تم و استایل", "select_style": "انتخاب استایل", "style_subtitle": "تخته و مهره‌ها را جدا از هم انتخاب کنید",
		"board_theme": "تخته", "piece_theme": "مهره‌ها", "apply_style": "اعمال استایل", "back": "بازگشت",
		"style_preview": "تخته: %s  •  مهره‌ها: %s"
	}
	var en := {
		"continue": "CONTINUE GAME", "new_ai": "NEW GAME VS AI", "local": "LOCAL TWO PLAYERS",
		"close": "CLOSE MENU", "white": "WHITE", "black": "BLACK", "play_as": "PLAY AS: ",
		"level": "AI LEVEL: ", "easy": "EASY", "medium": "MEDIUM", "hard": "HARD", "professional": "PROFESSIONAL",
		"white_turn": "White to move", "black_turn": "Black to move", "check": " — CHECK", "thinking": "Computer thinking...",
		"moves": "MOVES", "white_captured": "White captured: ", "black_captured": "Black captured: ",
		"language": "LANGUAGE: ENGLISH", "game_over": "GAME OVER", "resign_confirm": "Are you sure you want to resign?",
		"saved_automatically": "\n\nThe game was saved automatically.",
		"style": "STYLE / THEME", "select_style": "SELECT STYLE", "style_subtitle": "Pick the board and the pieces separately",
		"board_theme": "BOARD", "piece_theme": "PIECE SET", "apply_style": "APPLY", "back": "BACK",
		"style_preview": "Board: %s  •  Pieces: %s"
	}
	return fa.get(key, key) if language == "fa" else en.get(key, key)


## Version 2 of the look: every install starts once on the tournament board
## and the boxwood set, whatever was chosen before.
const LOOK_V2_PATH := "user://look_v2.txt"


func _load_piece_theme() -> void:
	if FileAccess.file_exists(PIECE_THEME_PATH) and FileAccess.file_exists(LOOK_V2_PATH):
		var file := FileAccess.open(PIECE_THEME_PATH, FileAccess.READ)
		if file: piece_theme = file.get_as_text().strip_edges()
	# Any theme that is no longer shipped falls back to the default rather than
	# rendering with an empty palette: the two lists are the only source of truth.
	if piece_theme not in PIECE_THEME_ORDER: piece_theme = DEFAULT_PIECE_THEME


func _load_board_theme() -> void:
	if FileAccess.file_exists(BOARD_THEME_PATH) and FileAccess.file_exists(LOOK_V2_PATH):
		var file := FileAccess.open(BOARD_THEME_PATH, FileAccess.READ)
		if file: board_theme = file.get_as_text().strip_edges()
	if board_theme not in BOARD_THEME_ORDER: board_theme = DEFAULT_BOARD_THEME
	# A look is one choice now: the board decides the set.
	piece_theme = THEME_PIECES.get(board_theme, DEFAULT_PIECE_THEME)


## Saves both choices and rebuilds the board and the pieces in place, so a
## swipe in the style carousels shows on the live board straight away.
## Switches to one of the three looks: its board and its matching set.
func apply_theme(theme_id: String) -> void:
	Diagnostics.note("theme " + theme_id)
	apply_styles(theme_id, THEME_PIECES.get(theme_id, DEFAULT_PIECE_THEME))


func apply_styles(board_id: String, piece_id: String) -> void:
	if board_id == board_theme and piece_id == piece_theme:
		return
	var board_changed := board_id != board_theme
	var board_file := FileAccess.open(BOARD_THEME_PATH, FileAccess.WRITE)
	if board_file: board_file.store_string(board_id)
	var piece_file := FileAccess.open(PIECE_THEME_PATH, FileAccess.WRITE)
	if piece_file: piece_file.store_string(piece_id)
	board_theme = board_id
	piece_theme = piece_id
	_cancel_move_animation()
	if board_changed:
		_build_board_parts()
	SculptedSet.clear_cache()
	_create_pieces()
	_rebuild_captured_display()
	_apply_accessibility()
	_apply_graphics_quality()


## Builds (or rebuilds) everything _create_board() adds: slab, frame, inlay,
## table, coordinates, trays and the board mirror.
func _build_board_parts() -> void:
	for node in _board_parts:
		if is_instance_valid(node):
			node.queue_free()
	_board_parts.clear()
	for label in coordinates_root.get_children():
		label.queue_free()
	if is_instance_valid(_reflection):
		_reflection.queue_free()
		_reflection = null
	var before := board.get_children()
	_create_board()
	for child in board.get_children():
		if child not in before:
			_board_parts.append(child)


func _apply_language() -> void:
	Strings.lang = language
	if is_instance_valid(app_ui): app_ui.apply_language()
	if is_instance_valid(_game_over_dialog):
		_game_over_dialog.title = _text("game_over")
		_game_over_dialog.ok_button_text = Strings.t("main_menu")
		for child in _game_over_dialog.get_children(true):
			pass
	if is_instance_valid(_resign_dialog): _resign_dialog.dialog_text = _text("resign_confirm")
	_update_status()
	_update_move_history()
	_update_captured_pieces()


func _update_move_history() -> void:
	if is_instance_valid(app_ui):
		app_ui.hud.set_moves(game.move_notation)
		_request_eval()


func _update_captured_pieces() -> void:
	var captured_count: int = game.captured_by_white.size() + game.captured_by_black.size()
	if captured_count != captured_root.get_child_count() or captured_count == 0:
		_rebuild_captured_display()
	_update_player_cards()


func _request_resign() -> void:
	if game.result == "" and not ai_thinking and not animating_move:
		_resign_dialog.popup_centered()


func _confirm_resign() -> void:
	var resigning_color := human_color if play_vs_ai else game.turn
	game.result = "Black wins by resignation" if resigning_color == ChessRules.WHITE else "White wins by resignation"
	_update_status()
	_save_autosave()
	_show_game_over_if_needed()


func _show_game_over_if_needed() -> void:
	if game.result == "" or not is_instance_valid(_game_over_dialog):
		return
	_archive_completed_game()
	_celebrate_result()


var _result_shown := false
var _result_tweens: Array = []


## The end of a game, played as a short scene rather than a dialog: the beaten
## king tips over, the camera eases in, the light warms for a win or cools for
## a loss, a chime plays, and a quiet result card fades in.
func _celebrate_result() -> void:
	var outcome := "draw"
	if game.result.begins_with("White wins") or game.result.begins_with("Black wins"):
		var white_won := game.result.begins_with("White wins")
		outcome = "win" if (not play_vs_ai or white_won == (human_color == ChessRules.WHITE)) else "loss"
	var winner_white := game.result.begins_with("White wins")
	if _result_shown:
		app_ui.show_result(outcome, _result_title(outcome, winner_white), _translate_result(game.result), game.move_notation.size())
		return
	_result_shown = true
	_haptic(60)
	var animate := not reduced_motion_enabled
	if outcome != "draw":
		var loser_code := "k" if winner_white else "K"
		for piece in pieces_root.get_children():
			if String(piece.get_meta("code", "")) == loser_code and not piece.get_meta("captured", false):
				var fall := create_tween()
				_result_tweens.append(fall)
				fall.tween_interval(0.35)
				var dir := 1.0 if winner_white else -1.0
				fall.tween_property(piece, "rotation:x", dir * 1.42, 0.75 if animate else 0.01).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
				fall.parallel().tween_property(piece, "position:y", piece.position.y + 0.1, 0.75 if animate else 0.01)
				fall.tween_callback(func() -> void: _play_sound("capture"))
				fall.tween_property(piece, "rotation:x", dir * 1.36, 0.12).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
				fall.tween_property(piece, "rotation:x", dir * 1.42, 0.14).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	var mood := create_tween().set_parallel(true)
	_result_tweens.append(mood)
	mood.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	var environment: Environment = $WorldEnvironment.environment
	if outcome == "win":
		mood.tween_property($KeyLight, "light_energy", 1.6, 1.6)
		mood.tween_property($KeyLight, "light_color", Color(1.0, 0.88, 0.72), 1.6)
	elif outcome == "loss":
		mood.tween_property($KeyLight, "light_energy", 0.95, 1.6)
		if environment: mood.tween_property(environment, "adjustment_saturation", 0.55, 1.6)
	if animate and play_vs_ai:
		mood.tween_property(camera, "position", CAMERA_HOME * 0.86, 3.0)
		mood.tween_property(camera_rig, "rotation:y", camera_rig.rotation.y + 0.22, 3.0)
	get_tree().create_timer(0.9 if outcome != "draw" else 0.4).timeout.connect(func() -> void:
		_play_sound("win" if outcome == "win" else ("lose" if outcome == "loss" else "game_over")))
	get_tree().create_timer(1.5 if animate else 0.1).timeout.connect(func() -> void:
		if game.result != "" and is_instance_valid(app_ui):
			app_ui.show_result(outcome, _result_title(outcome, winner_white), _translate_result(game.result), game.move_notation.size()))


func _result_title(outcome: String, winner_white: bool) -> String:
	if outcome == "draw":
		return Strings.t("res_draw")
	if not play_vs_ai:
		return Strings.t("res_white" if winner_white else "res_black")
	return Strings.t("res_win" if outcome == "win" else "res_loss")


## Undoes the end-of-game scene when the game goes on (undo) or a new one starts.
func _reset_result_mood() -> void:
	if not _result_shown:
		return
	_result_shown = false
	for t in _result_tweens:
		if t is Tween and t.is_valid(): t.kill()
	_result_tweens.clear()
	$KeyLight.light_energy = 1.22
	$KeyLight.light_color = Color(1.0, 0.89, 0.74)
	var environment: Environment = $WorldEnvironment.environment
	if environment: environment.adjustment_saturation = 0.90
	if is_instance_valid(app_ui): app_ui.hide_result()
	_sync_pieces()


func _toggle_accessibility(setting: String) -> void:
	match setting:
		"contrast": high_contrast_enabled = not high_contrast_enabled
		"colorblind": colorblind_enabled = not colorblind_enabled
		"motion": reduced_motion_enabled = not reduced_motion_enabled
		"coordinates": coordinates_enabled = not coordinates_enabled
		"text": large_text_enabled = not large_text_enabled
	_apply_accessibility()
	_save_autosave()


func _apply_accessibility() -> void:
	# This runs at the end of _ready(), so these are the albedoes the board
	# actually renders with; they have to track _create_board() or the two
	# disagree. The neutral path leaves the theme's own colours alone.
	if is_instance_valid(_board_material):
		var look: Dictionary = BOARD_LOOKS.get(board_theme, BOARD_LOOKS[DEFAULT_BOARD_THEME])
		var light_square: Color = Color(0.95, 0.94, 0.90) if high_contrast_enabled else look.light
		var dark_square: Color = Color("263654") if colorblind_enabled else (Color("4a5a78") if high_contrast_enabled else look.dark)
		_board_material.set_shader_parameter("light_square", light_square)
		_board_material.set_shader_parameter("dark_square", dark_square)
	coordinates_root.visible = coordinates_enabled
	_ui_theme = UiKit.build_theme(1.25 if large_text_enabled else 1.0)
	for node in [_game_over_dialog, _analysis_dialog, _resign_dialog, _archive_window, _promotion_popup]:
		if is_instance_valid(node):
			node.theme = _ui_theme
	if is_instance_valid(app_ui):
		app_ui.set_text_scale(1.25 if large_text_enabled else 1.0)
	_draw_highlights()


func _version_label() -> String:
	return "%s Beta %s" % [_app_version, APP_BUILD]


func _show_archive() -> void:
	_refresh_archive_list()
	_archive_window.popup_centered()


func _refresh_archive_list() -> void:
	if not is_instance_valid(_archive_list):
		return
	for child in _archive_list.get_children():
		child.queue_free()
	var heading := Label.new()
	heading.text = "Saved games (%d/%d)" % [archive.games.size(), ArchiveStore.MAX_GAMES]
	heading.add_theme_font_size_override("font_size", 24)
	_archive_list.add_child(heading)
	if archive.games.is_empty():
		var empty := Label.new()
		empty.text = "No archived games yet. Completed games are saved automatically."
		_archive_list.add_child(empty)
		return
	for entry in archive.games:
		var row := HBoxContainer.new()
		var info := Label.new()
		info.text = "%s  •  %s  •  %s" % [entry.date, entry.result, entry.mode.to_upper()]
		info.custom_minimum_size = Vector2(390, 50)
		row.add_child(info)
		var load_button := Button.new()
		load_button.text = "LOAD"
		load_button.pressed.connect(_load_archived_game.bind(entry))
		row.add_child(load_button)
		var copy_button := Button.new()
		copy_button.text = "COPY PGN"
		copy_button.pressed.connect(_copy_archived_pgn.bind(entry.pgn))
		row.add_child(copy_button)
		var delete_button := Button.new()
		delete_button.text = "DELETE"
		delete_button.pressed.connect(_delete_archived_game.bind(entry.id))
		row.add_child(delete_button)
		_archive_list.add_child(row)
	_apply_accessibility()


func _load_archived_game(entry: Dictionary) -> void:
	var response := game.load_pgn(entry.pgn)
	if not response.ok:
		return
	_apply_time_control(String(entry.get("time_control", "off")))
	white_time = float(entry.get("white_time", 600.0))
	black_time = float(entry.get("black_time", 600.0))
	play_vs_ai = entry.get("mode", "ai") == "ai"
	ai_difficulty = entry.get("difficulty", "medium")
	# Remember which side the player controlled, otherwise loading a game played
	# as Black would leave the engine waiting for a move that never comes.
	human_color = int(entry.get("human_color", ChessRules.WHITE))
	_archived_current_game = true
	_has_resumable_game = true
	_archive_window.hide()
	if is_instance_valid(app_ui): app_ui.hide_menu()
	get_tree().paused = false
	_cancel_move_animation()
	ai_generation += 1
	ai_thinking = false
	_create_pieces()
	_draw_highlights()
	_update_status()
	_update_move_history()
	_update_captured_pieces()
	_save_autosave()
	if game.result == "" and play_vs_ai and game.turn != human_color:
		ai_thinking = true
		_update_status()
		get_tree().create_timer(0.35).timeout.connect(_play_ai_move)
	elif game.result != "":
		_show_game_over_if_needed()


func _copy_archived_pgn(pgn: String) -> void:
	DisplayServer.clipboard_set(pgn)


func _delete_archived_game(id: String) -> void:
	archive.remove_game(id)
	_refresh_archive_list()


func _archive_completed_game() -> void:
	if _archived_current_game or game.result == "":
		return
	archive.add_game(game.to_pgn({"White": "Player", "Black": "Offline AI"}), game.result, {
		"white_time": white_time, "black_time": black_time, "time_control": time_control,
		"mode": "ai" if play_vs_ai else "local", "difficulty": ai_difficulty,
		"human_color": human_color
	})
	_archived_current_game = true


func _show_main_menu() -> void:
	if not is_instance_valid(app_ui):
		return
	_hide_secondary_windows()
	app_ui.show_menu(_has_resumable_game or not game.move_notation.is_empty())
	get_tree().paused = true


func _hide_secondary_windows() -> void:
	for window in [_archive_window]:
		if is_instance_valid(window):
			window.hide()


func _continue_game() -> void:
	_hide_secondary_windows()
	if is_instance_valid(app_ui): app_ui.hide_menu()
	get_tree().paused = false
	# A finished game restored from the autosave or the archive would otherwise
	# never surface its game-over dialog again.
	if game.result != "":
		_show_game_over_if_needed()


func _start_ai_game() -> void:
	play_vs_ai = true
	_new_game()
	camera_rig.rotation.y = 0.0 if human_color == ChessRules.WHITE else PI
	_has_resumable_game = true
	_continue_game()
	if game.turn != human_color:
		ai_thinking = true
		_update_status()
		get_tree().create_timer(0.35).timeout.connect(_play_ai_move)


func _start_local_game() -> void:
	play_vs_ai = false
	_new_game()
	_has_resumable_game = true
	_continue_game()


func _select_square(square: Vector2i) -> void:
	if is_instance_valid(_promotion_popup):
		return
	if ai_thinking or animating_move or game.result != "":
		return
	var previous_selected := selected
	var destination_moves: Array[Dictionary] = []
	for move in selected_moves:
		if move.to == square:
			destination_moves.append(move)
	if destination_moves.size() > 1 and destination_moves[0].has("promotion"):
		_show_promotion_picker(destination_moves)
		return
	elif destination_moves.size() == 1:
		_play_move(destination_moves[0])
		return
	var piece: String = game.board[square.y][square.x]
	if piece != "" and game.color_of(piece) == game.turn:
		if previous_selected != square:
			_set_piece_selected(previous_selected, false)
		selected = square
		selected_moves = game.legal_moves(square)
		_set_piece_selected(selected, true)
		_haptic(18)
		_play_sound("select")
	else:
		_set_piece_selected(previous_selected, false)
		selected = Vector2i(-1, -1)
		selected_moves.clear()
	_draw_highlights()


func _set_piece_selected(square: Vector2i, lifted: bool) -> void:
	if square.x < 0:
		return
	for piece in pieces_root.get_children():
		if piece.get_meta("square", Vector2i(-1, -1)) == square:
			var tween := create_tween().set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
			var duration := 0.01 if reduced_motion_enabled else 0.14
			tween.tween_property(piece, "position:y", 0.30 if lifted else 0.12, duration)
			return


func _show_promotion_picker(moves: Array[Dictionary]) -> void:
	# A previous picker must never linger: PopupPanel is modal, so a leaked popup
	# would swallow every later board tap.
	if is_instance_valid(_promotion_popup):
		_promotion_popup.queue_free()
		_promotion_popup = null
	var popup := PopupPanel.new()
	popup.name = "PromotionPicker"
	var layout := VBoxContainer.new()
	layout.custom_minimum_size = Vector2(320, 250)
	var title := Label.new()
	title.text = "CHOOSE PROMOTION"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 22)
	layout.add_child(title)
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	layout.add_child(row)
	var labels := {"Q": "QUEEN", "R": "ROOK", "B": "BISHOP", "N": "KNIGHT"}
	for move in moves:
		var button := Button.new()
		button.text = labels[str(move.promotion).to_upper()]
		button.custom_minimum_size = Vector2(72, 150)
		button.pressed.connect(_choose_promotion.bind(move, popup))
		row.add_child(button)
	popup.add_child(layout)
	$UI.add_child(popup)
	popup.popup_hide.connect(_on_promotion_popup_hidden.bind(popup))
	_promotion_popup = popup
	popup.popup_centered(Vector2i(420, 260))
	_apply_accessibility()


func _choose_promotion(move: Dictionary, popup: PopupPanel) -> void:
	if _promotion_popup == popup:
		_promotion_popup = null
	popup.queue_free()
	_play_move(move)


## Fired when the player dismisses the picker by tapping outside it.
func _on_promotion_popup_hidden(popup: PopupPanel) -> void:
	if _promotion_popup == popup:
		_promotion_popup = null
	popup.queue_free()


func _play_move(move: Dictionary) -> void:
	Diagnostics.note("you %s  %s" % [_move_label(move), game.to_fen()])
	var mover := game.turn
	if not game.play(move):
		return
	_press_clock(mover)
	_needs_full_piece_rebuild = move.has("promotion")
	last_move = move.duplicate(true)
	_haptic(35 if move.captured != "" else 22)
	_landing_sound = "castle" if move.has("castle") else ("capture" if move.captured != "" else "move")
	_landing_check = game.is_in_check(game.turn)
	selected = Vector2i(-1, -1)
	selected_moves.clear()
	_draw_highlights()
	_animate_board_move(move, _finish_player_move)


func _finish_player_move() -> void:
	animating_move = false
	_refresh_pieces_after_move()
	_draw_highlights()
	_update_status()
	_update_move_history()
	_update_captured_pieces()
	_show_game_over_if_needed()
	_save_autosave()
	if play_vs_ai and game.turn != human_color and game.result == "":
		ai_thinking = true
		_update_status()
		get_tree().create_timer(0.45).timeout.connect(_play_ai_move)
	elif not play_vs_ai and game.result == "":
		_flip_camera_for_local_turn()


## FENs of every earlier position of this game, oldest first, so the engine
## can see repetitions that happened before the position it is given.
func _history_fens() -> Array:
	var replay := ChessRules.new()
	var fens: Array = []
	for snapshot in game.history:
		replay._restore(snapshot)
		fens.append(replay.to_fen())
	return fens


## Hint: the strongest move for the side to play, shown in green on the board
## until a move is made.
func _request_hint() -> void:
	Diagnostics.note("hint")
	if game.result != "" or ai_thinking or animating_move or _hint_busy:
		return
	if play_vs_ai and game.turn != human_color:
		return
	_hint_busy = true
	var fen := game.to_fen()
	var history := _history_fens()
	_run_task(func() -> void:
		var suggestion := OfflineAI.suggest_move(fen, history)
		call_deferred("_show_hint", suggestion, fen)
	)


func _show_hint(suggestion: Dictionary, fen: String) -> void:
	_hint_busy = false
	if suggestion.is_empty() or fen != game.to_fen():
		return
	_hint_move = suggestion
	_hint_fen = fen
	_play_sound("select")
	_draw_highlights()


## Post-game review: every position of the game is scored by the engine, and
## each move is graded by how much it lost for the side that played it.
func _analyze_game() -> void:
	Diagnostics.note("analyze")
	if _analysis_busy or game.history.is_empty():
		return
	_analysis_busy = true
	var replay := ChessRules.new()
	var fens: Array[String] = []
	for snapshot in game.history:
		replay._restore(snapshot)
		fens.append(replay.to_fen())
	fens.append(game.to_fen())
	var notation: Array[String] = game.move_notation.duplicate()
	var report: RichTextLabel = _analysis_dialog.get_node("Report")
	report.text = _text("analyzing") if language == "fa" else "Analyzing %d moves…" % notation.size()
	_analysis_dialog.popup_centered()
	_run_task(func() -> void:
		var scores: Array[int] = []
		for fen in fens:
			scores.append(OfflineAI.evaluate_position(fen, 220))
		call_deferred("_show_analysis", scores, notation)
	)


func _show_analysis(scores: Array[int], notation: Array[String]) -> void:
	_analysis_busy = false
	var report: RichTextLabel = _analysis_dialog.get_node("Report")
	var counts := {"white": {"blunder": 0, "mistake": 0, "inaccuracy": 0, "loss": 0}, "black": {"blunder": 0, "mistake": 0, "inaccuracy": 0, "loss": 0}}
	var worst: Array = []
	for i in mini(notation.size(), scores.size() - 1):
		var before := clampi(scores[i], -1500, 1500)
		var after := clampi(scores[i + 1], -1500, 1500)
		var white_moved := i % 2 == 0 if game.start_fen.split(" ")[1] == "w" else i % 2 == 1
		var loss := (before - after) if white_moved else (after - before)
		loss = maxi(0, loss)
		var side := "white" if white_moved else "black"
		counts[side].loss += loss
		var grade := ""
		if loss >= 300: grade = "blunder"
		elif loss >= 150: grade = "mistake"
		elif loss >= 70: grade = "inaccuracy"
		if grade != "":
			counts[side][grade] += 1
			worst.append({"loss": loss, "move": "%d%s %s" % [i / 2 + 1, "." if white_moved else "...", notation[i]], "grade": grade})
	worst.sort_custom(func(a, b): return a.loss > b.loss)
	var fa := language == "fa"
	var names := {"blunder": "اشتباه بزرگ" if fa else "Blunders", "mistake": "اشتباه" if fa else "Mistakes", "inaccuracy": "بی‌دقتی" if fa else "Inaccuracies"}
	var text := ""
	for side in ["white", "black"]:
		var moves := maxi(1, (notation.size() + (1 if side == "white" else 0)) / 2)
		var average: float = float(counts[side].loss) / moves
		var accuracy := clampf(100.0 * exp(-average / 250.0), 0.0, 100.0)
		text += "[b]%s[/b]  %s %d%%\n" % [(_text("white") if fa else "WHITE") if side == "white" else (_text("black") if fa else "BLACK"), "دقت" if fa else "accuracy", int(round(accuracy))]
		text += "   %s: %d   %s: %d   %s: %d\n\n" % [names.blunder, counts[side].blunder, names.mistake, counts[side].mistake, names.inaccuracy, counts[side].inaccuracy]
	if not worst.is_empty():
		text += "[b]%s[/b]\n" % ("بدترین حرکت‌ها" if fa else "Turning points")
		for entry in worst.slice(0, 5):
			var colour := "#e05a4a" if entry.grade == "blunder" else ("#e0a040" if entry.grade == "mistake" else "#d8c870")
			text += "[color=%s]%s[/color]  −%.1f\n" % [colour, entry.move, entry.loss / 100.0]
	var final_score: int = scores[scores.size() - 1]
	text += "\n%s %+.1f" % ["ارزیابی پایانی:" if fa else "Final evaluation:", clampf(final_score / 100.0, -99.0, 99.0)]
	report.text = text


func _play_ai_move() -> void:
	if game.result != "" or game.turn == human_color:
		ai_thinking = false
		_update_status()
		return
	ai_generation += 1
	var request_generation := ai_generation
	var fen := game.to_fen()
	var difficulty := ai_difficulty
	var history := _history_fens()
	_run_task(func() -> void:
		var chosen := OfflineAI.choose_move(fen, difficulty, history)
		call_deferred("_apply_ai_choice", chosen, request_generation)
	)


func _apply_ai_choice(chosen: Dictionary, request_generation: int) -> void:
	Diagnostics.note("ai %s gen %d/%d" % [_move_label(chosen), request_generation, ai_generation])
	if request_generation != ai_generation or not ai_thinking:
		return
	var mover := game.turn
	if chosen.is_empty() or not game.play(chosen):
		ai_thinking = false
		_update_status()
		return
	_press_clock(mover)
	_needs_full_piece_rebuild = chosen.has("promotion")
	last_move = chosen.duplicate(true)
	_landing_sound = "castle" if chosen.has("castle") else ("capture" if chosen.captured != "" else "move")
	_landing_check = game.is_in_check(game.turn)
	_animate_board_move(chosen, _finish_ai_move)


func _finish_ai_move() -> void:
	animating_move = false
	ai_thinking = false
	_refresh_pieces_after_move()
	_draw_highlights()
	_update_status()
	_update_move_history()
	_update_captured_pieces()
	_show_game_over_if_needed()
	_save_autosave()


func _refresh_pieces_after_move() -> void:
	if _needs_full_piece_rebuild:
		_needs_full_piece_rebuild = false
		_create_pieces()
	else:
		_sync_pieces()


var _landing_sound := ""
var _landing_check := false


## A move the way a hand makes it: the piece lifts, travels on a soft arc
## (higher for a knight, which jumps), leans a touch into the direction of
## travel and settles onto its square, and the click is heard on landing. A
## captured piece is knocked over as the attacker arrives and slides off
## toward its tray.
func _animate_board_move(move: Dictionary, finished: Callable) -> void:
	animating_move = true
	var moving_piece: Node3D
	var captured_piece: Node3D
	var captured_square: Vector2i = move.to
	if move.get("en_passant", false):
		captured_square = Vector2i(move.to.x, move.from.y)
	for piece in pieces_root.get_children():
		if piece.is_queued_for_deletion() or piece.get_meta("captured", false):
			continue
		var square: Vector2i = piece.get_meta("square", Vector2i(-1, -1))
		if square == move.from and moving_piece == null:
			moving_piece = piece
		elif square == captured_square and captured_piece == null:
			captured_piece = piece
	if not is_instance_valid(moving_piece):
		animating_move = false
		_play_landing_sound()
		finished.call()
		return
	moving_piece.set_meta("square", move.to)
	moving_piece.name = _piece_node_name(String(moving_piece.get_meta("kind", "pawn")), move.to.x, move.to.y)
	if is_instance_valid(captured_piece):
		# Tagged at once, so nothing can mistake it for a live piece again.
		captured_piece.set_meta("captured", true)
		captured_piece.set_meta("square", Vector2i(-1, -1))
	var start := moving_piece.position
	var target := _square_position(move.to.x, move.to.y)
	var distance := Vector2(target.x - start.x, target.z - start.z).length()
	var is_knight := String(moving_piece.get_meta("kind", "")) == "knight"
	var lift := 0.55 if is_knight else clampf(0.18 + distance * 0.06, 0.2, 0.42)
	var duration := 0.01 if reduced_motion_enabled else clampf(0.30 + distance * 0.035, 0.32, 0.52)
	var heading := Vector2(target.x - start.x, target.z - start.z).normalized() if distance > 0.01 else Vector2.ZERO
	var tween := create_tween()
	tween.tween_method(func(t: float) -> void:
		if not is_instance_valid(moving_piece):
			return
		# Smootherstep along the ground, a sine arc in the air.
		var e := t * t * t * (t * (t * 6.0 - 15.0) + 10.0)
		var p := start.lerp(target, e)
		p.y = start.y + sin(PI * t) * lift
		moving_piece.position = p
		# Lean into the travel while accelerating, straighten while braking.
		var lean := sin(PI * t) * 0.10 * (1.0 - 2.0 * t)
		moving_piece.rotation = Vector3(heading.y * lean, 0.0, -heading.x * lean), 0.0, 1.0, duration)
	# A short settle on landing.
	if not reduced_motion_enabled:
		tween.tween_callback(_play_landing_sound)
		tween.tween_property(moving_piece, "scale", Vector3(1.03, 0.96, 1.03), 0.05).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
		tween.tween_property(moving_piece, "scale", Vector3.ONE, 0.09).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	else:
		tween.tween_callback(_play_landing_sound)
	if is_instance_valid(captured_piece):
		_animate_capture(captured_piece, start, target, duration)
	_move_tween = tween
	_move_finished_callback = finished
	tween.finished.connect(_on_move_animation_finished)


func _play_landing_sound() -> void:
	if _landing_sound != "":
		_play_sound(_landing_sound)
		_haptic(35 if _landing_sound == "capture" else 18)
	if _landing_check:
		_play_sound("check")
	_landing_sound = ""
	_landing_check = false


## The taken piece is struck just before the attacker lands: it tips over,
## away from the attacker, slides toward its side of the table and sinks out
## of sight; the tray then shows it standing.
func _animate_capture(piece: Node3D, attacker_from: Vector3, attacker_to: Vector3, attacker_time: float) -> void:
	var push := Vector2(attacker_to.x - attacker_from.x, attacker_to.z - attacker_from.z)
	push = push.normalized() if push.length() > 0.01 else Vector2(0, 1)
	var tray_side := 1.0 if String(piece.get_meta("code", "p")) == String(piece.get_meta("code", "p")).to_lower() else -1.0
	var origin := piece.position
	var away := Vector3(push.x * 0.35 + tray_side * 0.25, 0.0, push.y * 0.35)
	var tip_axis := Vector3(push.y, 0.0, -push.x).normalized()
	if reduced_motion_enabled:
		piece.queue_free()
		return
	var ref: WeakRef = weakref(piece)
	get_tree().create_timer(2.0).timeout.connect(func() -> void:
		var node: Object = ref.get_ref()
		if node is Node: (node as Node).queue_free())
	var tween := create_tween()
	tween.tween_interval(attacker_time * 0.72)
	tween.tween_callback(func() -> void:
		if is_instance_valid(piece): _spawn_capture_effect(origin, String(piece.get_meta("code", "p"))))
	tween.tween_method(func(t: float) -> void:
		if not is_instance_valid(piece):
			return
		var e := 1.0 - pow(1.0 - t, 3.0)
		piece.position = origin + away * e + Vector3(0, -0.02 * t, 0)
		piece.basis = Basis(tip_axis, -1.35 * minf(1.0, t * 1.6)) if tip_axis.length() > 0.5 else Basis()
		, 0.0, 1.0, 0.34)
	tween.tween_property(piece, "position:y", origin.y - 0.6, 0.22).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tween.parallel().tween_property(piece, "scale", Vector3.ONE * 0.6, 0.22)
	tween.tween_callback(piece.queue_free)


## Single funnel for the animation callback. A tween that is killed before it
## finishes never emits finished, so the callback is always cleared here to keep
## animating_move from staying stuck on true.
func _on_move_animation_finished() -> void:
	var callback := _move_finished_callback
	_move_tween = null
	_move_finished_callback = Callable()
	if callback.is_valid():
		callback.call()


## Abandons an in-flight move animation. Used whenever the scene is about to be
## rebuilt or reset, where the tweened node would otherwise be destroyed and the
## game would freeze with animating_move stuck on true.
func _cancel_move_animation() -> void:
	animating_move = false
	_move_finished_callback = Callable()
	if _move_tween != null:
		_move_tween.kill()
		_move_tween = null


func _spawn_capture_effect(position: Vector3, captured_code: String) -> void:
	if not capture_effects_enabled or reduced_motion_enabled:
		return
	var particles := CPUParticles3D.new()
	particles.amount = 14
	particles.lifetime = 0.55
	particles.one_shot = true
	particles.explosiveness = 0.95
	particles.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	particles.emission_sphere_radius = 0.16
	particles.direction = Vector3(0, 1, 0)
	particles.spread = 70.0
	particles.initial_velocity_min = 1.0
	particles.initial_velocity_max = 2.2
	particles.gravity = Vector3(0, -4.2, 0)
	particles.scale_amount_min = 0.45
	particles.scale_amount_max = 1.0
	var spark := SphereMesh.new()
	spark.radius = 0.035
	spark.height = 0.07
	spark.radial_segments = 8
	spark.rings = 4
	var spark_material := StandardMaterial3D.new()
	var spark_color := Color("d6bd82") if captured_code == captured_code.to_upper() else Color("b72a55")
	spark_material.albedo_color = spark_color
	spark_material.emission_enabled = true
	spark_material.emission = spark_color
	spark_material.emission_energy_multiplier = 1.8
	spark.material = spark_material
	particles.mesh = spark
	particles.position = position + Vector3(0, 0.45, 0)
	board.add_child(particles)
	particles.emitting = true
	get_tree().create_timer(1.0).timeout.connect(particles.queue_free)


func _draw_highlights() -> void:
	for child in highlights_root.get_children():
		child.queue_free()
	# Markers have to read on busy stone as well as on plain wood, so each one
	# is a bright shape with a dark rim rather than a faint tint.
	if not last_move.is_empty():
		_add_highlight(last_move.from, Color(0.98, 0.80, 0.30, 0.30), 0.46)
		_add_highlight(last_move.to, Color(0.98, 0.80, 0.30, 0.45), 0.46)
	var check_color := Color(0.95, 0.46, 0.10, 0.80) if colorblind_enabled else Color(0.90, 0.14, 0.10, 0.75)
	var move_color := Color(0.30, 0.70, 1.0, 0.95) if colorblind_enabled else Color(1.0, 0.90, 0.55, 0.95)
	if game.result == "" and game.is_in_check(game.turn):
		var king_code := "K" if game.turn == ChessRules.WHITE else "k"
		for rank in BOARD_SIZE:
			for file in BOARD_SIZE:
				if game.board[rank][file] == king_code:
					_add_highlight(Vector2i(file, rank), check_color, 0.47)
					_add_ring(Vector2i(file, rank), Color(1.0, 0.25, 0.15, 0.95), 0.40, 0.47)
	if not _hint_move.is_empty() and _hint_fen == game.to_fen():
		_add_highlight(_hint_move.from, Color(0.25, 0.85, 0.45, 0.45), 0.45)
		_add_ring(_hint_move.from, Color(0.30, 1.0, 0.50, 0.95), 0.38, 0.46)
		_add_highlight(_hint_move.to, Color(0.25, 0.85, 0.45, 0.60), 0.45)
		_add_ring(_hint_move.to, Color(0.30, 1.0, 0.50, 0.95), 0.38, 0.46)
	if selected.x >= 0:
		_add_highlight(selected, Color(1.0, 0.78, 0.20, 0.40), 0.47)
		_add_ring(selected, Color(1.0, 0.82, 0.30, 1.0), 0.39, 0.47)
	for move in selected_moves:
		if move.captured == "":
			_add_highlight(move.to, Color(0.0, 0.0, 0.0, 0.55), 0.17)
			_add_highlight(move.to, move_color, 0.125, 0.11)
		else:
			_add_ring(move.to, Color(0.0, 0.0, 0.0, 0.5), 0.36, 0.48)
			_add_ring(move.to, move_color, 0.38, 0.46, 0.11)


func _add_ring(square: Vector2i, color: Color, inner: float, outer: float, y := 0.1) -> void:
	var key := "ring:%s:%s" % [inner, outer]
	if not _mesh_cache.has(key):
		var mesh := TorusMesh.new()
		mesh.inner_radius = inner
		mesh.outer_radius = outer
		mesh.rings = 40
		mesh.ring_segments = 6
		_mesh_cache[key] = mesh
	var marker := MeshInstance3D.new()
	marker.mesh = _mesh_cache[key]
	marker.scale = Vector3(1.0, 0.12, 1.0)
	marker.material_override = _highlight_material(color)
	marker.layers = TitanSet.LAYER_BOARD
	marker.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	marker.position = Vector3((square.x - 3.5) * SQUARE_SIZE, y, (square.y - 3.5) * SQUARE_SIZE)
	highlights_root.add_child(marker)


func _add_highlight(square: Vector2i, color: Color, radius: float, y := 0.1) -> void:
	var marker := MeshInstance3D.new()
	# The disc geometry and the material are shared between every marker, so a
	# full highlight redraw allocates nothing but the markers themselves.
	marker.mesh = _highlight_mesh(radius)
	marker.material_override = _highlight_material(color)
	marker.layers = TitanSet.LAYER_BOARD
	marker.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	marker.position = Vector3((square.x - 3.5) * SQUARE_SIZE, y, (square.y - 3.5) * SQUARE_SIZE)
	highlights_root.add_child(marker)


func _highlight_mesh(radius: float) -> CylinderMesh:
	var key := "highlight:%s" % radius
	if not _mesh_cache.has(key):
		var mesh := CylinderMesh.new()
		mesh.top_radius = radius
		mesh.bottom_radius = radius
		mesh.height = 0.025
		mesh.radial_segments = 32
		_mesh_cache[key] = mesh
	return _mesh_cache[key] as CylinderMesh


func _highlight_material(color: Color) -> StandardMaterial3D:
	var key := "highlight_material:%s" % color.to_html(true)
	if not _mesh_cache.has(key):
		var material := StandardMaterial3D.new()
		material.albedo_color = color
		material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_mesh_cache[key] = material
	return _mesh_cache[key] as StandardMaterial3D


func _screen_to_square(screen_position: Vector2) -> Vector2i:
	var origin := camera.project_ray_origin(screen_position)
	var direction := camera.project_ray_normal(screen_position)
	# Sample the top face of the board squares (BoxMesh is 0.14 tall and centred
	# on y = 0), not a plane floating above them, so a tap lands on the square the
	# player actually sees instead of one biased towards the camera.
	var plane := Plane(Vector3.UP, 0.07)
	var hit = plane.intersects_ray(origin, direction)
	if hit == null:
		return Vector2i(-1, -1)
	var local: Vector3 = board.to_local(hit)
	var file := floori(local.x / SQUARE_SIZE + 4.0)
	var rank := floori(local.z / SQUARE_SIZE + 4.0)
	return Vector2i(file, rank) if file in range(8) and rank in range(8) else Vector2i(-1, -1)


func _translate_result(value: String) -> String:
	if language != "fa": return value
	var replacements := {
		"White wins by checkmate": "سفید با کیش‌مات برنده شد", "Black wins by checkmate": "سیاه با کیش‌مات برنده شد",
		"White wins on time": "سفید با پایان زمان حریف برنده شد", "Black wins on time": "سیاه با پایان زمان حریف برنده شد",
		"White wins by resignation": "سفید با تسلیم حریف برنده شد", "Black wins by resignation": "سیاه با تسلیم حریف برنده شد",
		"Draw by stalemate": "مساوی با پات", "Draw by threefold repetition": "مساوی با تکرار سه‌باره",
		"Draw by fifty-move rule": "مساوی با قانون پنجاه حرکت", "Draw by insufficient material": "مساوی به‌دلیل کمبود مهره"
	}
	return replacements.get(value, value)


func _update_status() -> void:
	if not is_instance_valid(app_ui):
		return
	if game.result == "" and _result_shown:
		_reset_result_mood()
	var alert := false
	var text := ""
	if game.result != "":
		text = _translate_result(game.result)
	elif ai_thinking:
		text = Strings.t("status_thinking")
	elif game.is_in_check(game.turn):
		text = Strings.t("status_check")
		alert = true
	elif play_vs_ai and game.turn == human_color:
		text = Strings.t("status_your_move")
	else:
		text = Strings.t("status_white" if game.turn == ChessRules.WHITE else "status_black")
	app_ui.hud.set_status(text, alert)
	app_ui.hud.set_hint_enabled(game.result == "" and not ai_thinking and (not play_vs_ai or game.turn == human_color))
	_update_player_cards()


## Material each side is up, from the pieces it has taken (pawn 1 ... queen 9).
func _material_lead() -> int:
	var values := {"p": 1, "n": 3, "b": 3, "r": 5, "q": 9}
	var lead := 0
	for piece in game.captured_by_white: lead += int(values.get(String(piece).to_lower(), 0))
	for piece in game.captured_by_black: lead -= int(values.get(String(piece).to_lower(), 0))
	return lead


func _update_player_cards() -> void:
	if not is_instance_valid(app_ui):
		return
	var lead := _material_lead()
	var running := game.result == ""
	var white_name := Strings.t("player_white")
	var black_name := Strings.t("player_black")
	if play_vs_ai:
		white_name = Strings.t("you") if human_color == ChessRules.WHITE else Strings.t("computer")
		black_name = Strings.t("you") if human_color == ChessRules.BLACK else Strings.t("computer")
	var white_to_move := running and game.turn == ChessRules.WHITE
	var black_to_move := running and game.turn == ChessRules.BLACK
	app_ui.hud.set_flipped(play_vs_ai and human_color == ChessRules.BLACK)
	app_ui.hud.white_card.set_state(white_name, true, _format_time(white_time), clock_enabled, maxi(lead, 0), white_to_move,
		white_to_move and ai_thinking, clock_enabled and white_time < 30.0)
	app_ui.hud.black_card.set_state(black_name, false, _format_time(black_time), clock_enabled, maxi(-lead, 0), black_to_move,
		black_to_move and ai_thinking, clock_enabled and black_time < 30.0)
	_update_chess_clock()


func _update_clock_label() -> void:
	_update_player_cards()


## Sets up both clocks for a fresh game from a time control id.
func _apply_time_control(id: String) -> void:
	if not TIME_CONTROLS.has(id):
		id = "off"
	time_control = id
	var spec: Array = TIME_CONTROLS[id]
	time_base = float(spec[0]) * 60.0
	time_increment = float(spec[1])
	clock_enabled = id != "off"
	white_time = time_base if clock_enabled else 600.0
	black_time = white_time
	_clock_history.clear()


## Called the moment a move is played: remembers both clocks for Undo, then
## adds the increment to the side that just moved.
func _press_clock(mover: int) -> void:
	_clock_history.append([white_time, black_time])
	if clock_enabled:
		if mover == ChessRules.WHITE:
			white_time += time_increment
		else:
			black_time += time_increment


## Keeps the clock on the table in step with the game; it stands there only
## while a timed game is on the board.
func _update_chess_clock() -> void:
	if not is_instance_valid(_chess_clock):
		return
	_chess_clock.visible = clock_enabled
	if not clock_enabled:
		return
	# The clock stands to the right of the player at the bottom of the screen,
	# facing them; that player's time is on its left display.
	var bottom_black := play_vs_ai and human_color == ChessRules.BLACK
	var yaw := PI if bottom_black else 0.0
	var view := get_viewport().get_visible_rect().size
	var wide := view.x >= view.y * CHESS_CLOCK_WIDE_ASPECT
	var key := "%s/%s" % [bottom_black, wide]
	if _chess_clock.get_meta("placed", "") != key:
		_chess_clock.set_meta("placed", key)
		var spot: Array = CHESS_CLOCK_SIDE if wide else CHESS_CLOCK_FAR
		var base := Transform3D(Basis(Vector3.UP, deg_to_rad(spot[1])), spot[0])
		_chess_clock.transform = Transform3D(Basis(Vector3.UP, yaw), Vector3.ZERO) * base
		_chess_clock.set_white_index(1 if bottom_black else 0)
	var turn := -1
	if game.result == "":
		turn = 0 if game.turn == ChessRules.WHITE else 1
	_chess_clock.show_times(_format_time(white_time), _format_time(black_time), turn,
		white_time < 30.0, black_time < 30.0)


func _format_time(seconds: float) -> String:
	var total := maxi(0, ceili(seconds))
	return "%02d:%02d" % [total / 60, total % 60]


func _create_audio() -> void:
	for sound_name in SOUND_STREAMS:
		var player := AudioStreamPlayer.new()
		player.name = "Sound_" + sound_name.capitalize()
		player.stream = SOUND_STREAMS[sound_name]
		player.volume_db = linear_to_db(sound_volume)
		add_child(player)
		_sound_players[sound_name] = player
	_music_player = AudioStreamPlayer.new()
	_music_player.name = "AmbientMusic"
	# Untyped on purpose: Resource.duplicate() is statically a Resource, and the
	# loop helper narrows it to AudioStreamWAV at runtime.
	var music_stream = AMBIENT_MUSIC.duplicate()
	_configure_music_loop(music_stream)
	_music_player.stream = music_stream
	_music_player.volume_db = linear_to_db(music_volume)
	add_child(_music_player)
	if music_enabled: _music_player.play()


## loop_end is measured in sample frames, so the byte size has to be divided by
## the frame size of the actual format. The old hard-coded /2 only happened to
## be right for this mono 16-bit file.
func _configure_music_loop(stream: AudioStream) -> void:
	if not (stream is AudioStreamWAV):
		return
	var wav := stream as AudioStreamWAV
	var bytes_per_frame := 0
	match wav.format:
		AudioStreamWAV.FORMAT_8_BITS:
			bytes_per_frame = 2 if wav.stereo else 1
		AudioStreamWAV.FORMAT_16_BITS:
			bytes_per_frame = 4 if wav.stereo else 2
		_:
			bytes_per_frame = 0
	if bytes_per_frame <= 0 or wav.data.is_empty():
		return
	wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
	wav.loop_begin = 0
	wav.loop_end = wav.data.size() / bytes_per_frame


func _play_sound(sound_name: String) -> void:
	if not sound_enabled or not _sound_players.has(sound_name):
		return
	var player: AudioStreamPlayer = _sound_players[sound_name]
	player.stop()
	player.play()


func _monitor_performance() -> void:
	var fps := Engine.get_frames_per_second()
	if is_instance_valid(app_ui) and show_fps:
		app_ui.hud.fps_label.text = "%d FPS • %s" % [fps, _effective_graphics_quality().to_upper()]
	if graphics_quality != "auto":
		_low_fps_seconds = 0
		return
	# Aim for a steady 45+ on a 60 Hz screen: four seconds below 40 steps the
	# quality down one notch.
	if fps > 0 and fps < 40:
		_low_fps_seconds += 1
	else:
		_low_fps_seconds = maxi(0, _low_fps_seconds - 1)
	if _low_fps_seconds >= 4:
		# Never replace piece nodes while a move tween or AI handoff owns them.
		if animating_move or ai_thinking:
			return
		var current := _effective_graphics_quality()
		# One step at a time, and it can now reach LOW. LOW used to be a broken
		# board - it turned the shadows off entirely - but LOW now keeps the key
		# light's shadow and buys its frame time from the 3D render scale instead,
		# so it is a legitimate last resort on a phone that is still struggling at
		# MEDIUM rather than a trap the player falls into.
		match current:
			"high": _auto_quality_override = "medium"
			"medium": _auto_quality_override = "low"
			_: _auto_quality_override = "low"
		_low_fps_seconds = 0
		# Apply renderer settings now. Piece LOD refreshes after the next completed
		# move, avoiding node replacement during Android touch/tween dispatch.
		_apply_graphics_quality()
		_mesh_cache.clear()
		_needs_full_piece_rebuild = true


func _effective_graphics_quality() -> String:
	if graphics_quality != "auto":
		return graphics_quality
	if _auto_quality_override != "":
		return _auto_quality_override
	var cores := OS.get_processor_count()
	# The starting point for AUTO. It is a guess about the phone, refined within
	# a few seconds by the frame-rate watchdog above; four-thread devices start
	# at LOW outright rather than spending their first minute dropping frames.
	if cores <= 4:
		return "low"
	if cores <= 6:
		return "medium"
	return "high"


func _apply_graphics_quality() -> void:
	var quality := _effective_graphics_quality()
	capture_effects_enabled = quality != "low"
	decor_root.visible = quality != "low"
	# Shadows and MSAA are never traded away. AUTO used to fall all the way to
	# LOW, which switched both off and left the pieces floating on the board with
	# jagged edges; the drop now bottoms out at MEDIUM, and even a manually
	# selected LOW keeps 2x MSAA and the key light's shadows.
	$KeyLight.shadow_enabled = true
	$FillLight.shadow_enabled = false
	# The board mirror is a second, half resolution pass of the pieces only.
	if is_instance_valid(_reflection):
		_reflection.set_enabled(quality == "high")
	# On Android the Compatibility renderer leaks driver memory every frame when
	# 3D MSAA is combined with a render scale below 1.0 or Environment
	# adjustments (godotengine/godot#126228, fixed in 4.8), which killed the app
	# a few minutes into a game. Phones get FXAA instead of MSAA until then.
	var on_phone := OS.has_feature("mobile")
	if on_phone:
		get_viewport().msaa_3d = Viewport.MSAA_DISABLED
	else:
		get_viewport().msaa_3d = Viewport.MSAA_4X if quality == "high" else Viewport.MSAA_2X
	# The 3D render scale is the cheapest lever this renderer has, and it is the
	# one that actually matters on a weak phone: this is a forward+compatibility
	# renderer with four directional lights, a shadowed key light and a
	# sky-generated environment, i.e. it is fill-rate bound long before it is
	# vertex bound. Dropping the 3D buffer to 0.85 or 0.70 costs a little
	# sharpness on the pieces and gives back roughly a third or half of the
	# frame time, while the UI - which is drawn on a separate canvas at full
	# resolution - stays crisp. That is a much better trade than turning the
	# shadows off, which makes the pieces float.
	var render_scale := 1.0
	var edge_aa := Viewport.SCREEN_SPACE_AA_FXAA if on_phone else Viewport.SCREEN_SPACE_AA_DISABLED
	match quality:
		"high":
			# MSAA already smooths the edges; FXAA on top only softens textures.
			get_viewport().screen_space_aa = edge_aa
			render_scale = 1.0
		"medium":
			get_viewport().screen_space_aa = edge_aa
			render_scale = 0.85
		_:
			get_viewport().screen_space_aa = edge_aa
			render_scale = 0.70
	get_viewport().scaling_3d_scale = render_scale
	# The key light's shadow reach costs more the further it has to cover, and
	# the ranks past the board edge never cast anything worth seeing.
	$KeyLight.directional_shadow_max_distance = 26.0


func _apply_safe_area() -> void:
	if not is_instance_valid(app_ui):
		return
	var window_size := Vector2(DisplayServer.window_get_size())
	var viewport_size := get_viewport().get_visible_rect().size
	var safe := DisplayServer.get_display_safe_area()
	if safe.size.x <= 0 or safe.size.y <= 0:
		app_ui.set_safe_area(Rect2())
		return
	var scale_x := viewport_size.x / maxf(window_size.x, 1.0)
	var scale_y := viewport_size.y / maxf(window_size.y, 1.0)
	# position = left/top insets, size = right/bottom insets.
	var margins := Rect2(
		maxf(0.0, safe.position.x * scale_x), maxf(0.0, safe.position.y * scale_y),
		maxf(0.0, (window_size.x - safe.end.x) * scale_x), maxf(0.0, (window_size.y - safe.end.y) * scale_y))
	app_ui.set_safe_area(margins)


func _save_autosave() -> void:
	if not is_inside_tree():
		return
	var data := {
		"version": 1,
		"pgn": game.to_pgn({"White": "Player", "Black": "Offline AI"}),
		"fen": game.to_fen(),
		"result": game.result,
		"white_time": white_time,
		"black_time": black_time,
		"clock_enabled": clock_enabled,
		"time_control": time_control,
		"time_base": time_base,
		"increment": time_increment,
		"time_choice": time_choice,
		"clock_history": _clock_history,
		"haptics_enabled": haptics_enabled,
		"graphics_quality": graphics_quality,
		"sound_enabled": sound_enabled,
		"sound_volume": sound_volume,
		"music_enabled": music_enabled,
		"music_volume": music_volume,
		"high_contrast": high_contrast_enabled,
		"reduced_motion": reduced_motion_enabled,
		"coordinates": coordinates_enabled,
		"colorblind": colorblind_enabled,
		"large_text": large_text_enabled,
		"board_rotate": board_rotate_enabled,
		"camera_yaw": camera_rig.rotation.y,
		"camera_distance": camera.position.length(),
		"camera_composition_version": 2,
		"play_vs_ai": play_vs_ai,
		"human_color": human_color,
		"ai_difficulty": ai_difficulty,
		"language": language,
		"saved_at": Time.get_unix_time_from_system()
	}
	var file := FileAccess.open(AUTOSAVE_PATH, FileAccess.WRITE)
	if file:
		file.store_string(JSON.stringify(data))


func _load_autosave() -> bool:
	if not FileAccess.file_exists(AUTOSAVE_PATH):
		return false
	var file := FileAccess.open(AUTOSAVE_PATH, FileAccess.READ)
	if not file:
		return false
	var parsed = JSON.parse_string(file.get_as_text())
	if not (parsed is Dictionary) or int(parsed.get("version", 0)) != 1:
		return false
	var loaded := false
	var pgn: String = parsed.get("pgn", "")
	if pgn != "":
		loaded = game.load_pgn(pgn).ok
	if not loaded:
		loaded = game.load_fen(parsed.get("fen", ""))
	if not loaded or not game.is_valid_position():
		game.reset()
		DirAccess.remove_absolute(ProjectSettings.globalize_path(AUTOSAVE_PATH))
		return false
	# Saves from before time controls only had a 10-minute clock switch.
	var legacy_clock := bool(parsed.get("clock_enabled", false))
	var saved_control := String(parsed.get("time_control", "10+0" if legacy_clock else "off"))
	_apply_time_control(saved_control)
	if not TIME_CONTROLS.has(saved_control) and legacy_clock:
		# An unknown id from a newer build: keep the game timed with its own numbers.
		time_control = "custom"
		clock_enabled = true
		time_base = maxf(0.0, float(parsed.get("time_base", 600.0)))
		time_increment = maxf(0.0, float(parsed.get("increment", 0.0)))
	time_choice = String(parsed.get("time_choice", time_control))
	if not TIME_CONTROLS.has(time_choice):
		time_choice = "off"
	white_time = maxf(0.0, float(parsed.get("white_time", 600.0)))
	black_time = maxf(0.0, float(parsed.get("black_time", 600.0)))
	var history = parsed.get("clock_history", [])
	_clock_history.clear()
	if history is Array:
		for entry in history:
			if entry is Array and entry.size() == 2:
				_clock_history.append([float(entry[0]), float(entry[1])])
	# History that does not match the moves (older save) cannot be trusted.
	if _clock_history.size() != game.move_notation.size():
		_clock_history.clear()
	haptics_enabled = bool(parsed.get("haptics_enabled", true))
	graphics_quality = parsed.get("graphics_quality", "auto")
	if graphics_quality not in ["auto", "low", "medium", "high"]:
		graphics_quality = "auto"
	sound_enabled = bool(parsed.get("sound_enabled", true))
	sound_volume = clampf(float(parsed.get("sound_volume", 0.75)), 0.0, 1.0)
	music_enabled = bool(parsed.get("music_enabled", true))
	music_volume = clampf(float(parsed.get("music_volume", 0.28)), 0.0, 1.0)
	high_contrast_enabled = bool(parsed.get("high_contrast", false))
	reduced_motion_enabled = bool(parsed.get("reduced_motion", false))
	coordinates_enabled = bool(parsed.get("coordinates", true))
	colorblind_enabled = bool(parsed.get("colorblind", false))
	large_text_enabled = bool(parsed.get("large_text", false))
	board_rotate_enabled = bool(parsed.get("board_rotate", false))
	play_vs_ai = bool(parsed.get("play_vs_ai", true))
	human_color = int(parsed.get("human_color", ChessRules.WHITE))
	ai_difficulty = parsed.get("ai_difficulty", "medium")
	if ai_difficulty not in ["easy", "medium", "hard", "professional"]:
		ai_difficulty = "medium"
	language = parsed.get("language", "en")
	if language not in ["en", "fa"]: language = "en"
	game.result = parsed.get("result", game.result)
	# The camera always starts square to the board from the player's own side;
	# restoring an orbit left the board tilted at the next launch.
	camera_rig.rotation.y = PI if play_vs_ai and human_color == ChessRules.BLACK else 0.0
	return true


func _undo() -> void:
	Diagnostics.note("undo")
	if ai_thinking or animating_move:
		return
	last_move.clear()
	# Taking moves back un-finishes a game, so it becomes archivable again.
	_archived_current_game = false
	if is_instance_valid(_game_over_dialog) and _game_over_dialog.visible:
		_game_over_dialog.hide()
	if game.undo():
		_restore_clock()
		if play_vs_ai and game.turn != human_color and game.undo():
			_restore_clock()
	selected = Vector2i(-1, -1)
	selected_moves.clear()
	_draw_highlights()
	_create_pieces()
	_update_status()
	_update_move_history()
	_update_captured_pieces()
	_save_autosave()


## Puts both clocks back to where they stood before the move just taken back.
func _restore_clock() -> void:
	if _clock_history.is_empty():
		return
	var times: Array = _clock_history.pop_back()
	if clock_enabled:
		white_time = float(times[0])
		black_time = float(times[1])


func _new_game() -> void:
	# Abandon any in-flight move animation first: _create_pieces() would destroy
	# the tweened node and leave animating_move stuck on, freezing all input.
	_cancel_move_animation()
	game.reset()
	_archived_current_game = false
	_needs_full_piece_rebuild = false
	last_move.clear()
	camera_rig.rotation.y = 0.0
	_apply_time_control(time_choice)
	ai_generation += 1
	ai_thinking = false
	selected = Vector2i(-1, -1)
	selected_moves.clear()
	if is_instance_valid(_game_over_dialog) and _game_over_dialog.visible:
		_game_over_dialog.hide()
	_draw_highlights()
	_create_pieces()
	_update_status()
	_update_move_history()
	_update_captured_pieces()
	_save_autosave()


## True while a modal layer owns the screen: the setup menu, the promotion
## picker, or one of the information windows.
func _modal_ui_is_open() -> bool:
	if is_instance_valid(app_ui) and app_ui.any_modal_open():
		return true
	if is_instance_valid(_promotion_popup):
		return true
	for window in [_archive_window, _game_over_dialog, _analysis_dialog, _resign_dialog]:
		if is_instance_valid(window) and window.visible:
			return true
	return false


func _unhandled_input(event: InputEvent) -> void:
	# Android delivers the hardware back button as ui_cancel (Escape) because
	# project.godot sets application/config/quit_on_go_back=false.
	if event.is_action_pressed("ui_cancel"):
		_handle_back_request()
		get_viewport().set_input_as_handled()
		return
	# input_devices/pointing/emulate_mouse_from_touch must stay enabled, because
	# builtin Control nodes only react to mouse events on a touch screen. It does
	# mean every tap also produces a synthetic mouse event, which carries
	# device == -1. Dropping those here is what keeps a single touch from being
	# handled twice: without it the camera spun twice as fast on a drag, and
	# dragging a piece also orbited the board.
	var pointer := event as InputEventMouse
	if pointer != null and pointer.device == -1:
		return
	# A tap on a HUD button or a dialog button must not also reach the board
	# underneath it. While a modal layer is up the scene is paused, so this is
	# belt-and-braces; it also covers a raw touch that a Control consumed.
	# Finger bookkeeping comes first: a release must always clear its finger,
	# even when a menu opened while it was down. A finger left behind made the
	# next tap count as the second finger of a pinch, so pieces stopped
	# responding after a menu had been opened and closed.
	if event is InputEventScreenTouch and not event.pressed:
		if _hud_touches.has(event.index) or _modal_ui_is_open() or not _touches.has(event.index):
			_hud_touches.erase(event.index)
			_touches.erase(event.index)
			_reset_pointer_state()
			return
	if (event is InputEventScreenTouch or event is InputEventScreenDrag) and _modal_ui_is_open():
		_touches.clear()
		_reset_pointer_state()
		return
	# A touch that starts on a HUD button belongs to that button, not the board.
	if event is InputEventScreenTouch and event.pressed and is_instance_valid(app_ui) and app_ui.hud.hit(event.position):
		_hud_touches[event.index] = true
		return
	if event is InputEventScreenDrag and (_hud_touches.has(event.index) or not _touches.has(event.index)):
		return
	if event is InputEventScreenTouch:
		if event.pressed:
			_touches[event.index] = event.position
			_dragging = true
			_pointer_moved = _touches.size() > 1
			_last_pointer = event.position
			if _touches.size() == 1:
				_press_position = event.position
			if _touches.size() == 1:
				var pressed_square := _screen_to_square(event.position)
				if pressed_square.x >= 0:
					var pressed_piece: String = game.board[pressed_square.y][pressed_square.x]
					if pressed_piece != "" and game.color_of(pressed_piece) == game.turn:
						_drag_piece_from = pressed_square
						_select_square(pressed_square)
			if _touches.size() == 2:
				_drag_piece_from = Vector2i(-1, -1)
				_drag_piece_active = false
				_pinch_distance = _current_pinch_distance()
		else:
			var was_single_touch := _touches.size() == 1
			_touches.erase(event.index)
			var released_square := _screen_to_square(event.position)
			if _drag_piece_active:
				_snap_dragged_piece()
			if was_single_touch and _drag_piece_active and released_square.x >= 0:
				_select_square(released_square)
			elif was_single_touch and not _pointer_moved and released_square.x >= 0:
				_select_square(released_square)
			_drag_piece_from = Vector2i(-1, -1)
			_drag_piece_active = false
			_dragging = not _touches.is_empty()
			if _touches.size() < 2:
				_pinch_distance = 0.0
	elif event is InputEventScreenDrag:
		_touches[event.index] = event.position
		if _touches.size() >= 2:
			var new_distance := _current_pinch_distance()
			if _pinch_distance > 0.0 and new_distance > 10.0:
				_zoom_camera(_pinch_distance / new_distance)
			_pinch_distance = new_distance
			_pointer_moved = true
		elif _pointer_moved or event.position.distance_to(_press_position) > _drag_slop():
			# Small wobbles while tapping are ignored: only a deliberate drag
			# moves a piece or (when allowed) turns the board.
			_pointer_moved = true
			if _drag_piece_from.x >= 0:
				_drag_piece_active = true
				_update_drag_marker(event.position)
			elif board_rotate_enabled:
				_rotate_camera(event.relative)
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
			_dragging = true
			_pointer_moved = false
			_last_pointer = event.position
		else:
			if not _pointer_moved:
				var square := _screen_to_square(event.position)
				if square.x >= 0:
					_select_square(square)
			_dragging = false
	elif event is InputEventMouseMotion and _dragging:
		if event.relative.length() > 3.0:
			_pointer_moved = true
			if board_rotate_enabled:
				_rotate_camera(event.relative)
	elif event is InputEventMouseButton and event.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN] and event.pressed:
		_zoom_camera(0.9 if event.button_index == MOUSE_BUTTON_WHEEL_UP else 1.1)


func _reset_pointer_state() -> void:
	if _drag_piece_active:
		_snap_dragged_piece()
	_drag_piece_from = Vector2i(-1, -1)
	_drag_piece_active = false
	_dragging = not _touches.is_empty()
	if _touches.size() < 2:
		_pinch_distance = 0.0


func _update_drag_marker(screen_position: Vector2) -> void:
	var origin := camera.project_ray_origin(screen_position)
	var direction := camera.project_ray_normal(screen_position)
	var hit = Plane(Vector3.UP, 0.55).intersects_ray(origin, direction)
	if hit == null:
		return
	var local_hit: Vector3 = board.to_local(hit)
	for piece in pieces_root.get_children():
		if piece.get_meta("square", Vector2i(-1, -1)) == _drag_piece_from:
			piece.position = Vector3(local_hit.x, 0.55, local_hit.z)
			return


func _snap_dragged_piece() -> void:
	for piece in pieces_root.get_children():
		if piece.get_meta("square", Vector2i(-1, -1)) == _drag_piece_from:
			piece.position = Vector3((_drag_piece_from.x - 3.5) * SQUARE_SIZE, 0.30, (_drag_piece_from.y - 3.5) * SQUARE_SIZE)
			return


func _current_pinch_distance() -> float:
	var positions := _touches.values()
	return positions[0].distance_to(positions[1]) if positions.size() >= 2 else 0.0


func _zoom_camera(factor: float) -> void:
	_set_camera_distance(camera.position.length() * factor)


func _set_camera_distance(distance: float) -> void:
	var target_distance := clampf(distance, 8.5, 16.0)
	camera.position = camera.position.normalized() * target_distance


func _rotate_camera(relative: Vector2) -> void:
	camera_rig.rotate_y(-relative.x * 0.0035)
	camera_rig.rotation.y = wrapf(camera_rig.rotation.y, -PI, PI)


func _flip_camera_for_local_turn() -> void:
	var target_yaw := 0.0 if game.turn == ChessRules.WHITE else PI
	var tween := create_tween()
	tween.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	tween.tween_property(camera_rig, "rotation:y", target_yaw, 0.01 if reduced_motion_enabled else 0.55)


var _menu_view := false
var _menu_tween: Tween


## The home screen looks at the board from a low three-quarter angle with the
## board pushed to the right of the screen, clear of the menu panel; play
## returns to the square, readable view from the player's side.
func set_menu_view(on: bool) -> void:
	if on == _menu_view:
		return
	_menu_view = on
	if _menu_tween != null:
		_menu_tween.kill()
	_menu_tween = create_tween().set_parallel(true)
	_menu_tween.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	_menu_tween.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	var duration := 0.01 if reduced_motion_enabled else (0.9 if on else 0.5)
	if on:
		_menu_tween.tween_property(camera, "rotation_degrees:x", -26.0, duration)
		_menu_tween.tween_property(camera, "position", Vector3(0, 6.9, 13.7), duration)
		_menu_tween.tween_property(camera, "h_offset", -3.1, duration)
		_menu_tween.tween_property(camera_rig, "rotation:y", 1.05, duration)
	else:
		var yaw := PI if play_vs_ai and human_color == ChessRules.BLACK else 0.0
		_menu_tween.tween_property(camera, "rotation_degrees:x", -50.0, duration)
		_menu_tween.tween_property(camera, "position", CAMERA_HOME, duration)
		_menu_tween.tween_property(camera, "h_offset", 0.0, duration)
		_menu_tween.tween_property(camera_rig, "rotation:y", yaw, duration)


func _reset_camera() -> void:
	var tween := create_tween().set_parallel(true)
	tween.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	var duration := 0.01 if reduced_motion_enabled else 0.35
	tween.tween_property(camera_rig, "rotation:y", 0.0, duration)
	tween.tween_property(camera, "position", CAMERA_HOME, duration)
	_haptic(20)


func _haptic(duration_ms: int) -> void:
	if haptics_enabled:
		Input.vibrate_handheld(duration_ms)


## Walks out of the topmost thing on screen: promotion picker, then secondary
## windows, then the setup menu, and finally pauses back into the menu.
func _handle_back_request() -> void:
	if is_instance_valid(_promotion_popup):
		_promotion_popup.hide()
		return
	for window in [_archive_window, _analysis_dialog]:
		if is_instance_valid(window) and window.visible:
			window.hide()
			return
	if is_instance_valid(app_ui) and app_ui.back():
		return
	if is_instance_valid(app_ui) and app_ui.menu.visible:
		if _has_resumable_game or not game.move_notation.is_empty():
			_continue_game()
		return
	_show_main_menu()




# ---------------------------------------------------------------------------
# Interface API: the calls the screens in src/ui/ make on the game.
# ---------------------------------------------------------------------------

func get_setting(key: String) -> Variant:
	match key:
		"sound": return sound_enabled
		"music": return music_enabled
		"vibration": return haptics_enabled
		"clock": return clock_enabled
		"time_control": return time_choice
		"graphics": return graphics_quality
		"show_fps": return show_fps
		"language": return language
		"contrast": return high_contrast_enabled
		"colorblind": return colorblind_enabled
		"motion": return reduced_motion_enabled
		"coordinates": return coordinates_enabled
		"large_text": return large_text_enabled
		"board_rotate": return board_rotate_enabled
	return null


func set_setting(key: String, value: Variant) -> void:
	match key:
		"sound":
			sound_enabled = bool(value)
			if sound_enabled: _play_sound("select")
		"music":
			music_enabled = bool(value)
			if is_instance_valid(_music_player):
				if music_enabled:
					_music_player.stream_paused = false
					if not _music_player.playing: _music_player.play()
				else:
					_music_player.stream_paused = true
		"vibration":
			haptics_enabled = bool(value)
			_haptic(25)
		"clock":
			# The clock now follows the time control picked for each game on
			# the New game screen; this old switch has nothing left to change.
			return
		"time_control":
			time_choice = String(value) if TIME_CONTROLS.has(String(value)) else "off"
		"graphics":
			graphics_quality = String(value)
			_auto_quality_override = ""
			_mesh_cache.clear()
			_cancel_move_animation()
			_needs_full_piece_rebuild = false
			_apply_graphics_quality()
			_create_pieces()
		"board_rotate":
			board_rotate_enabled = bool(value)
			if not board_rotate_enabled:
				request_view_reset()
		"show_fps":
			show_fps = bool(value)
			if is_instance_valid(app_ui): app_ui.hud.fps_label.visible = show_fps
		"language":
			language = String(value)
			_apply_language()
		"contrast", "colorblind", "motion", "coordinates", "large_text":
			_toggle_accessibility({"large_text": "text"}.get(key, key))
			return
	_save_autosave()


func start_ai_game_with(level: String, color: int, control := "") -> void:
	if control != "":
		time_choice = control if TIME_CONTROLS.has(control) else "off"
	ai_difficulty = level
	human_color = color
	_start_ai_game()


func start_local_game() -> void:
	_start_local_game()


func continue_game() -> void:
	_continue_game()


func show_archive() -> void:
	_show_archive()


func request_undo() -> void:
	_undo()


func request_hint() -> void:
	_request_hint()


func request_view_reset() -> void:
	_reset_camera()


func request_analysis() -> void:
	_analyze_game()


func request_resign() -> void:
	_request_resign()


func request_main_menu() -> void:
	_show_main_menu()


func request_new_game() -> void:
	if play_vs_ai:
		_start_ai_game()
	else:
		_start_local_game()


func learn_text(page: String) -> String:
	var fa := language == "fa"
	if page == "about":
		if fa:
			return "[b]شطرنج سه‌بعدی • نسخه " + _version_label() + "[/b]\n\nیک بازی شطرنج سه‌بعدی کاملاً آفلاین، ساخته‌شده با Godot. بدون حساب کاربری، تبلیغ، ردیابی یا اینترنت.\n\n[b]موتور[/b]\nGodot Engine تحت مجوز MIT.\n\n[b]مهره‌ها[/b]\nست شطرنج «Chess Set» از Poly Haven، ساخته Rico Cilliers، با مجوز CC0.\n\n[b]فونت[/b]\nوزیرمتن، ساخته صابر راستی‌کردار، با مجوز SIL OFL 1.1.\n\n[b]محتوای بازی[/b]\nکد، صفحه، رابط کاربری و صداها متعلق به همین پروژه هستند."
		return "[b]Chess 3D • Version " + _version_label() + "[/b]\n\nA fully offline 3D chess game made with Godot. No account, ads, tracking or network connection.\n\n[b]Engine[/b]\nGodot Engine, MIT License. © 2014-present Godot Engine contributors; © 2007-2014 Juan Linietsky, Ariel Manzur.\n\n[b]Pieces[/b]\n\"Chess Set\" by Rico Cilliers, Poly Haven, CC0.\n\n[b]Font[/b]\nVazirmatn by Saber Rastikerdar, SIL Open Font License 1.1.\n\n[b]Game content[/b]\nCode, board, interface and audio are original to this project."
	if fa:
		return "[b]شروع سریع[/b]\n\n۱. روی یکی از مهره‌هایتان بزنید؛ خانه‌های مجاز روشن می‌شوند.\n۲. روی خانه روشن بزنید یا مهره را بکشید.\n۳. از شاه محافظت کنید؛ خانه قرمز یعنی کیش. مات، پات، تکرار و قانون ۵۰ حرکت خودکار تشخیص داده می‌شوند.\n۴. با دو انگشت بزرگ‌نمایی کنید و با کشیدن روی فضای خالی دوربین را بچرخانید. دکمه «دید» دوربین را برمی‌گرداند.\n۵. «راهنما» بهترین حرکت را سبز نشان می‌دهد و «برگشت» حرکت را پس می‌گیرد.\n۶. بعد از بازی، «تحلیل بازی» دقت و اشتباه‌ها را نشان می‌دهد."
	return "[b]Quick start[/b]\n\n1. Tap one of your pieces; its legal squares light up.\n2. Tap a lit square, or drag the piece there.\n3. Protect your king: a red square means check. Checkmate, stalemate, repetition and the 50-move rule are detected automatically.\n4. Pinch to zoom. Turning the board by dragging can be switched on in Settings; View puts the camera back.\n5. Hint shows the best move in green; Undo takes a move back.\n6. After a game, Analyze shows each side's accuracy and the turning points."


var _eval_generation := 0


## Scores the position on a worker thread for the evaluation bar.
func _request_eval() -> void:
	if not is_instance_valid(app_ui):
		return
	_eval_generation += 1
	var generation := _eval_generation
	if game.result != "":
		var score := 0
		if game.result == "1-0": score = 100000
		elif game.result == "0-1": score = -100000
		app_ui.hud.set_eval(score)
		return
	var fen := game.to_fen()
	var history := _history_fens()
	_run_task(func() -> void:
		var score := OfflineAI.evaluate_position(fen, 120, history)
		call_deferred("_apply_eval", generation, score))


func _apply_eval(generation: int, score: int) -> void:
	if generation == _eval_generation and is_instance_valid(app_ui):
		app_ui.hud.set_eval(score)


func _move_label(move: Dictionary) -> String:
	if move.is_empty() or not move.has("from"):
		return "-"
	var f: Vector2i = move.from
	var t: Vector2i = move.to
	return "%s%d%s%d" % [char(97 + f.x), 8 - f.y, char(97 + t.x), 8 - t.y]


func copy_diagnostics() -> void:
	DisplayServer.clipboard_set(Diagnostics.report())


func crashed_last_time() -> bool:
	# Debug builds are CI's emulator runs, which kill the app between checks.
	return Diagnostics.crashed_last_time and not OS.is_debug_build()


func _run_task(work: Callable) -> void:
	_tasks = _tasks.filter(func(id: int) -> bool:
		if WorkerThreadPool.is_task_completed(id):
			WorkerThreadPool.wait_for_task_completion(id)
			return false
		return true)
	_tasks.append(WorkerThreadPool.add_task(work))


func _exit_tree() -> void:
	ai_generation += 1
	for id in _tasks:
		WorkerThreadPool.wait_for_task_completion(id)
	_tasks.clear()
