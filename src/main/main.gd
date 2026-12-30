extends Node3D
## Android-first 3D chess presentation and touch controller.

const ChessRules = preload("res://src/chess/chess_game.gd")
const OfflineAI = preload("res://src/ai/offline_ai.gd")
const ArchiveStore = preload("res://src/storage/game_archive.gd")
const AMBIENT_MUSIC = preload("res://assets/audio/ambient.wav")
const SOUND_STREAMS := {
	"select": preload("res://assets/audio/select.wav"),
	"move": preload("res://assets/audio/move.wav"),
	"capture": preload("res://assets/audio/capture.wav"),
	"check": preload("res://assets/audio/check.wav"),
	"castle": preload("res://assets/audio/castle.wav"),
	"game_over": preload("res://assets/audio/game_over.wav")
}
## The set, the board and the frame are all generated procedurally; see
## src/render/titan_set.gd. No model files ship with the game.
const TitanSet = preload("res://src/render/titan_set.gd")
const PlanarReflection = preload("res://src/render/planar_reflection.gd")
const BOARD_SIZE := 8
## Where the camera rests: a low, close three-quarter view, looking at the
## centre of the board along its own axis (zoom slides along that axis).
const CAMERA_HOME := Vector3(0, 9.75, 8.18)
const SQUARE_SIZE := 1.0
## Single source of truth for the in-game version label. project.godot carries
## the same value in application/config/version, and export_presets.cfg carries
## the matching version/name, so the UI, the About window and the store build
## can never drift apart again.
const APP_VERSION_FALLBACK := "0.16.0"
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
const BOARD_THEME_ORDER := ["walnut", "classic", "royal_wood", "jade", "royal_blue"]
const PIECE_THEME_ORDER := ["wood", "classic", "royal_wood", "glass", "marble", "baroque"]
## What a fresh install wears. The hand-sculpted set is the one that reads best
## on a phone: a carved pawn is legible at the size a phone actually shows it,
## where a turned one is a silhouette.
const DEFAULT_PIECE_THEME := "wood"
const DEFAULT_BOARD_THEME := "walnut"

const BOARD_THEMES := {
	"walnut": {
		"label": "ASH & WENGE",
		"light_square": Color(0.76, 0.66, 0.51),
		"dark_square": Color(0.20, 0.18, 0.17),
		"apron": Color(0.62, 0.50, 0.36),
		"trim": Color(0.62, 0.48, 0.20),
		"label_color": Color(0.30, 0.22, 0.14),
		"swatch_light": Color(0.80, 0.70, 0.55),
		"swatch_dark": Color(0.20, 0.18, 0.17),
	},
	"classic": {
		"model_set": "staunton",
		"label": "MARBLE & SLATE",
		"light_square": Color(0.745, 0.725, 0.685),
		"dark_square": Color(0.22, 0.25, 0.30),
		"square_roughness": 0.26,
		"apron": Color(0.25, 0.27, 0.32),
		"apron_roughness": 0.25,
		"apron_metallic": 0.15,
		"trim": Color(0.42, 0.41, 0.39),
		"trim_roughness": 0.42,
		"table": Color(0.27, 0.23, 0.31),
		"apron_map": "marble",
		"label_color": Color(0.85, 0.84, 0.81),
		"swatch_light": Color(0.93, 0.91, 0.86),
		"swatch_dark": Color(0.22, 0.25, 0.30),
	},
	"royal_wood": {
		"model_set": "staunton",
		"label": "MAPLE & MAHOGANY",
		"light_square": Color(0.69, 0.575, 0.405),
		"dark_square": Color(0.34, 0.16, 0.09),
		"square_roughness": 0.30,
		"apron": Color(0.42, 0.22, 0.12),
		"apron_roughness": 0.28,
		"apron_metallic": 0.05,
		"trim": Color(0.58, 0.44, 0.15),
		"trim_roughness": 0.40,
		"table": Color(0.24, 0.13, 0.08),
		"apron_map": "rosewood",
		"label_color": Color(0.91, 0.77, 0.42),
		"swatch_light": Color(0.76, 0.63, 0.45),
		"swatch_dark": Color(0.34, 0.16, 0.09),
	},
	# Jade: pale celadon against deep nephrite, with a dark bronze frame and a
	# brass inlay. The green pair is the one combination that stays readable for
	# every kind of colour vision, because the two squares differ in lightness by
	# about a factor of three as well as in hue.
	"jade": {
		"label": "JADE & BRONZE",
		# Celadon is a desaturated green, not mint. The first render ran the light
		# square at 0.60 / 0.72 / 0.61 and the key light pushed it to a bright
		# mint that read as a different material from the rest of the set.
		"light_square": Color(0.525, 0.645, 0.545),
		"dark_square": Color(0.115, 0.255, 0.195),
		"square_roughness": 0.22,
		# 0.24 at metallic 0.35 still rendered as a black edge: a metalness that
		# high leaves almost no diffuse for the fill and ambient to reach, so the
		# frame is lifted and the metalness halved. It reads as patinated bronze
		# now, which is what the name of the theme promises.
		"apron": Color(0.30, 0.375, 0.325),
		"apron_roughness": 0.34,
		"apron_metallic": 0.18,
		"trim": Color(0.52, 0.44, 0.24),
		"trim_roughness": 0.38,
		"table": Color(0.10, 0.16, 0.15),
		"apron_map": "marble",
		"label_color": Color(0.80, 0.85, 0.66),
		"swatch_light": Color(0.60, 0.71, 0.61),
		"swatch_dark": Color(0.10, 0.24, 0.18),
	},
	# Royal blue: the tournament pairing. Ivory on a saturated blue, gold inlay,
	# near-black frame.
	"royal_blue": {
		"label": "IVORY & ROYAL BLUE",
		"light_square": Color(0.738, 0.712, 0.655),
		"dark_square": Color(0.13, 0.22, 0.42),
		"square_roughness": 0.24,
		# 0.11 rendered as an unlit black edge - the same failure the classic frame
		# had at 0.14 - so the frame is dark navy rather than near-black.
		"apron": Color(0.225, 0.255, 0.345),
		"apron_roughness": 0.26,
		"apron_metallic": 0.20,
		"trim": Color(0.55, 0.45, 0.20),
		"trim_roughness": 0.38,
		"table": Color(0.09, 0.10, 0.15),
		"apron_map": "marble",
		"label_color": Color(0.88, 0.80, 0.52),
		"swatch_light": Color(0.90, 0.87, 0.80),
		"swatch_dark": Color(0.13, 0.22, 0.42),
	},
}

## How each board theme is rendered by the polished board shader and the frame.
const BOARD_LOOKS := {
	"walnut": {"light": Color(0.68, 0.58, 0.45), "dark": Color(0.19, 0.165, 0.15), "figure": 0.0, "grain": 0.8, "rough": 0.5, "mirror": 0.0,
		"frame": Color(0.56, 0.44, 0.31), "frame_grain": Color(0.38, 0.27, 0.17), "frame_grain_amount": 0.9, "table": Color(0.16, 0.14, 0.13), "background": Color(0.52, 0.46, 0.39)},
	"classic": {"light": Color(0.56, 0.54, 0.50), "dark": Color(0.14, 0.16, 0.20), "figure": 0.35, "grain": 0.0, "rough": 0.14, "mirror": 0.42,
		"frame": Color(0.10, 0.10, 0.12), "frame_grain": Color(0.04, 0.04, 0.05), "frame_grain_amount": 0.25, "table": Color(0.03, 0.035, 0.045), "background": Color(0.16, 0.17, 0.20)},
	"royal_wood": {"light": Color(0.70, 0.55, 0.37), "dark": Color(0.30, 0.14, 0.07), "figure": 0.0, "grain": 0.9, "rough": 0.24, "mirror": 0.25,
		"frame": Color(0.28, 0.12, 0.06), "frame_grain": Color(0.13, 0.05, 0.02), "frame_grain_amount": 1.0, "table": Color(0.10, 0.07, 0.05), "background": Color(0.20, 0.14, 0.11)},
	"jade": {"light": Color(0.50, 0.55, 0.48), "dark": Color(0.11, 0.21, 0.17), "figure": 0.40, "grain": 0.0, "rough": 0.16, "mirror": 0.35,
		"frame": Color(0.06, 0.12, 0.10), "frame_grain": Color(0.02, 0.06, 0.05), "frame_grain_amount": 0.3, "table": Color(0.04, 0.06, 0.06), "background": Color(0.13, 0.17, 0.16)},
	"royal_blue": {"light": Color(0.58, 0.56, 0.52), "dark": Color(0.15, 0.18, 0.26), "figure": 0.35, "grain": 0.0, "rough": 0.16, "mirror": 0.38,
		"frame": Color(0.07, 0.09, 0.16), "frame_grain": Color(0.03, 0.04, 0.08), "frame_grain_amount": 0.25, "table": Color(0.04, 0.05, 0.08), "background": Color(0.14, 0.15, 0.20)},
}

const PIECE_THEMES := {
	"wood": {
		"label": "ASH & EBONY",
		"light": Color(0.84, 0.74, 0.60),
		"dark": Color(0.27, 0.235, 0.21),
		"accent": Color(0.92, 0.70, 0.30),
		"swatch_light": Color(0.86, 0.77, 0.63),
		"swatch_dark": Color(0.30, 0.26, 0.23),
	},
	# The hand-sculpted set, painted the way a carved boxwood set is: warm ivory
	# against dark walnut, with antique gold in the two rules at the base. Both
	# albedos are held above the values where a phone turns a dark piece into a
	# flat hole - see the note on the classic set below.
	"glass": {
		"label": "CRYSTAL & AMETHYST",
		"light": Color(0.80, 0.88, 0.92),
		"dark": Color(0.10, 0.06, 0.10),
		"accent": Color(0.82, 0.84, 0.88),
		"swatch_light": Color(0.82, 0.90, 0.95),
		"swatch_dark": Color(0.22, 0.12, 0.24),
	},
	"classic": {
		"label": "ALABASTER & OBSIDIAN",
		"light": Color(0.82, 0.78, 0.70),
		# The black set used to be 0.20 / 0.21 / 0.24 at roughness 0.22, which on a
		# phone is below the point where a dark albedo can show any shading at
		# all: the pieces read as holes cut out of the board with a white
		# highlight stuck on top of the crown. 0.285 at 0.30 is still unmistakably
		# "the black pieces" - the board's dark squares are 0.22 - but the form,
		# the fluting and the gold inlays are all visible now.
		"dark": Color(0.285, 0.30, 0.335),
		"accent": Color(0.62, 0.61, 0.57),
		"light_roughness": 0.24,
		"dark_roughness": 0.30,
		"accent_roughness": 0.50,
		"accent_metallic": 0.26,
		"trim_variant": "classic",
		"swatch_light": Color(0.87, 0.83, 0.75),
		"swatch_dark": Color(0.285, 0.30, 0.335),
	},
	"royal_wood": {
		"label": "BOXWOOD & ROSEWOOD",
		"light": Color(0.86, 0.76, 0.60),
		"dark": Color(0.355, 0.225, 0.155),
		"accent": Color(0.72, 0.56, 0.20),
		"light_roughness": 0.24,
		"dark_roughness": 0.30,
		"accent_roughness": 0.48,
		"accent_metallic": 0.26,
		"trim_variant": "royal_wood",
		"swatch_light": Color(0.91, 0.81, 0.64),
		"swatch_dark": Color(0.355, 0.225, 0.155),
	},
	# Marble: the same six bodies, polished harder and colder. The pale set is
	# Carrara - a hair cooler and greyer than alabaster - and the dark set is
	# nero, which is a touch bluer than obsidian. Polished stone takes a tighter
	# specular lobe than satin wood, which is the whole difference in the finish.
	"marble": {
		"model_set": "staunton",
		"label": "CARRARA & NERO",
		# Carrara is greyer and rougher than alabaster, and the first render made
		# the point the hard way: at 0.80 with a 0.12 roughness the marble bodies
		# came back as flat white plaster with the carving polished out of them.
		# Polished stone is a tighter lobe, not a brighter albedo, so the sheen
		# is carried by the roughness and the albedo stays under the clip point.
		"light": Color(0.76, 0.765, 0.77),
		"dark": Color(0.245, 0.26, 0.295),
		"accent": Color(0.66, 0.68, 0.70),
		"light_roughness": 0.18,
		"dark_roughness": 0.26,
		"accent_roughness": 0.44,
		"accent_metallic": 0.30,
		"trim_variant": "marble",
		"swatch_light": Color(0.86, 0.86, 0.85),
		"swatch_dark": Color(0.245, 0.26, 0.295),
	},
	# Baroque: jet against antique bronze, with the heaviest gold of the four -
	# an extra pair of inlay rings on the stem and a wider collar. It is the one
	# theme that deliberately adds silhouette, not just colour.
	"baroque": {
		"model_set": "staunton",
		"label": "BRONZE & JET",
		"light": Color(0.62, 0.50, 0.34),
		"dark": Color(0.195, 0.20, 0.225),
		"accent": Color(0.83, 0.64, 0.22),
		"light_roughness": 0.30,
		"dark_roughness": 0.28,
		"accent_roughness": 0.44,
		"accent_metallic": 0.30,
		"trim_variant": "baroque",
		"swatch_light": Color(0.71, 0.58, 0.40),
		"swatch_dark": Color(0.195, 0.20, 0.225),
	},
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
var _piece_ivory_material: Material
var _piece_obsidian_material: Material
var _piece_accent_material: Material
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
var _fps_label: Label
var capture_effects_enabled := true
var high_contrast_enabled := false
var reduced_motion_enabled := false
var coordinates_enabled := true
var colorblind_enabled := false
var large_text_enabled := false
var sound_enabled := true
var sound_volume := 0.75
var music_enabled := true
var music_volume := 0.28
var _sound_players: Dictionary = {}
var _music_player: AudioStreamPlayer
var _status_label: Label
var _graphics_button: Button
var _sound_button: Button
var _music_button: Button
var _clock_label: Label
var _top_panel: HBoxContainer
var _mode_button: Button
var _menu_overlay: ColorRect
var _continue_button: Button
var _color_button: Button
var _difficulty_button: Button
var _language_button: Button
var _ai_start_button: Button
var _local_start_button: Button
var _close_menu_button: Button
var _history_label: RichTextLabel
var _captured_label: Label
var _game_over_dialog: AcceptDialog
var _resign_dialog: ConfirmationDialog
var _archive_window: Window
var _archive_list: VBoxContainer
var _accessibility_window: Window
var _accessibility_buttons: Dictionary = {}
var _tutorial_window: Window
var _about_window: Window
var _ui_theme := Theme.new()
var _archived_current_game := false
var _has_resumable_game := false
var clock_enabled := true
var white_time := 600.0
var black_time := 600.0
var _autosave_accumulator := 0.0
const AUTOSAVE_PATH := "user://autosave.json"
const PIECE_THEME_PATH := "user://piece_theme.txt"
const BOARD_THEME_PATH := "user://board_theme.txt"
var piece_theme := DEFAULT_PIECE_THEME
var board_theme := DEFAULT_BOARD_THEME
var _style_button: Button
## The style picker is built once, the first time it is opened, and then only
## relabelled: it holds 8 cards with ~20 child nodes each and rebuilding that on
## every open would be the most expensive thing the menu does.
var _theme_overlay: ColorRect
var _theme_board_cards: Dictionary = {}
var _theme_piece_cards: Dictionary = {}
var _theme_apply_button: Button
var _theme_preview_label: Label
## Chosen but not yet applied. Nothing is written and the scene is not reloaded
## until the player presses Apply, so they can browse all eight options first.
var _theme_pick_board := DEFAULT_BOARD_THEME
var _theme_pick_piece := DEFAULT_PIECE_THEME
## Guards the pending move animation so a scene rebuild can never leave
## animating_move stuck on true (which would freeze all board input).
var _move_tween: Tween
var _move_finished_callback: Callable
var _promotion_popup: PopupPanel
## Promotions change the piece kind, so the whole board is rebuilt for that move.
var _needs_full_piece_rebuild := false
## Left-hand HUD column, kept inset from notches and gesture bars.
var _left_column_nodes: Array[Control] = []
var _left_column_base: Dictionary = {}
var _app_version := APP_VERSION_FALLBACK
var _hint_move: Dictionary = {}
var _hint_fen := ""
var _hint_busy := false
var _analysis_dialog: AcceptDialog
var _analysis_busy := false


func _ready() -> void:
	# Seed the global RNG. Without this, every "random" AI choice and every
	# archive id is identical on each launch.
	randomize()
	var configured_version := str(ProjectSettings.get_setting("application/config/version", ""))
	_app_version = configured_version if configured_version != "" else APP_VERSION_FALLBACK
	_load_piece_theme()
	_load_board_theme()
	_setup_environment()
	_setup_piece_materials()
	decor_root.name = "EnvironmentDetails"
	coordinates_root.name = "BoardCoordinates"
	board.add_child(decor_root)
	board.add_child(coordinates_root)
	_create_board()
	pieces_root.name = "Pieces"
	highlights_root.name = "Highlights"
	board.add_child(highlights_root)
	board.add_child(pieces_root)
	captured_root.name = "CapturedPieces"
	board.add_child(captured_root)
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
	_show_main_menu()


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
		if is_instance_valid(_music_player): _music_player.stream_paused = true
	elif what == NOTIFICATION_APPLICATION_RESUMED:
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
	environment.ambient_light_energy = 0.48
	environment.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED
	environment.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	environment.tonemap_exposure = 1.0
	environment.tonemap_white = 6.0
	environment.glow_enabled = false
	environment.adjustment_enabled = true
	environment.adjustment_contrast = 1.05
	environment.adjustment_saturation = 1.0
	$KeyLight.light_energy = 1.1
	$KeyLight.light_color = Color(1.0, 0.95, 0.88)
	$KeyLight.rotation_degrees = Vector3(-55, -30, 0)
	$KeyLight.shadow_enabled = true
	$KeyLight.shadow_opacity = 0.9
	$KeyLight.shadow_bias = 0.04
	$KeyLight.shadow_normal_bias = 1.6
	$KeyLight.shadow_blur = 2.2
	$KeyLight.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	$KeyLight.directional_shadow_max_distance = 26.0
	$FillLight.light_energy = 0.30
	$FillLight.light_color = Color(0.85, 0.88, 1.0)
	$FillLight.rotation_degrees = Vector3(-35, 140, 0)
	$FillLight.shadow_enabled = false
	$RimLight.light_energy = 0.45
	$RimLight.light_color = Color(0.85, 0.90, 1.0)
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
	_piece_ivory_material = TitanSet.piece_material(piece_theme, true)
	_piece_obsidian_material = TitanSet.piece_material(piece_theme, false)
	_piece_accent_material = TitanSet.accent_material(piece_theme)


func _create_board() -> void:
	var palette: Dictionary = BOARD_THEMES.get(board_theme, BOARD_THEMES[DEFAULT_BOARD_THEME])
	var look: Dictionary = BOARD_LOOKS.get(board_theme, BOARD_LOOKS[DEFAULT_BOARD_THEME])
	# The playing surface: one slab, its top face exactly at BOARD_TOP, which is
	# the plane _screen_to_square() picks against.
	_board_material = TitanSet.board_material(look.light, look.dark, look.figure, look.grain, look.rough, look.mirror)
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
	frame.material_override = TitanSet.frame_material(look.frame, look.frame_grain, look.frame_grain_amount)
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
	felt.albedo_color = Color(look.table).lerp(Color(0.10, 0.10, 0.11), 0.4)
	felt.roughness = 1.0
	felt.metallic_specular = 0.1
	var rim := TitanSet.frame_material(look.frame, look.frame_grain, look.frame_grain_amount)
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
			model.mesh = TitanSet.piece_mesh(_kind_for_code(code), 24)
			model.set_surface_override_material(0, _body_material(code))
			if model.mesh.get_surface_count() > 1:
				model.set_surface_override_material(1, _piece_accent_material)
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
				_add_piece(_kind_for_code(code), code, file, rank, _body_material(code), null)


## Reconciles the piece nodes with the current board without rebuilding all
## thirty-two pieces after every move. Nodes that stay on the same square with
## the same piece kind are reused; only the moved, captured and promoted pieces
## are touched. _create_pieces() is still used for resets and quality changes.
func _sync_pieces() -> void:
	var existing: Dictionary = {}
	for piece in pieces_root.get_children():
		existing[piece.get_meta("square", Vector2i(-1, -1))] = piece
	for rank in BOARD_SIZE:
		for file in BOARD_SIZE:
			var square := Vector2i(file, rank)
			var code: String = game.board[rank][file]
			if not existing.has(square):
				if code != "":
					_add_piece(_kind_for_code(code), code, file, rank, _body_material(code), null)
				continue
			var node: Node3D = existing[square]
			if code == "":
				node.queue_free()
				continue
			var kind := _kind_for_code(code)
			if String(node.get_meta("kind", "")) != kind or String(node.get_meta("code", "")) != code:
				node.queue_free()
				_add_piece(kind, code, file, rank, _body_material(code), null)
			else:
				node.name = _piece_node_name(kind, file, rank)
				node.set_meta("square", square)
				node.position = _square_position(file, rank)


func _square_position(file: int, rank: int) -> Vector3:
	return Vector3((file - 3.5) * SQUARE_SIZE, BOARD_TOP, (rank - 3.5) * SQUARE_SIZE)


func _kind_for_code(code: String) -> String:
	return String(PIECE_KINDS.get(code.to_lower(), "pawn"))


func _body_material(code: String) -> Material:
	return _piece_ivory_material if code == code.to_upper() else _piece_obsidian_material


func _piece_node_name(kind: String, file: int, rank: int) -> String:
	return "%s_%d_%d" % [kind.capitalize(), file, rank]


func _radial_segments() -> int:
	match _effective_graphics_quality():
		"low": return 24
		"medium": return 36
	return 48


func _add_piece(kind: String, code: String, file: int, rank: int, body: Material, _accent: Material) -> void:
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
	model.mesh = TitanSet.piece_mesh(kind, _radial_segments())
	model.set_surface_override_material(0, body)
	if model.mesh.get_surface_count() > 1:
		model.set_surface_override_material(1, _piece_accent_material)
	model.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	model.scale = Vector3.ONE * 1.12
	# Every piece is modelled facing +Z. White sits on ranks 1-2 (positive Z in
	# board space) and faces the far side, so it is turned half a revolution.
	model.rotation.y = PI if is_white else 0.0
	# The bishop's mitre slit is turned toward its own player, a little to the
	# side, so it reads from the playing position.
	if kind == "bishop":
		model.rotation.y = 0.6 if is_white else PI + 0.6
	piece.add_child(model)
	piece.add_child(TitanSet.contact_shadow())


func _create_ui() -> void:
	# A single restrained sidebar groups secondary controls without competing
	# with the board. It is inserted behind the scene title and all HUD controls.
	var sidebar := PanelContainer.new()
	sidebar.position = Vector2(14, 14)
	sidebar.size = Vector2(208, 572)
	sidebar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	sidebar.add_theme_stylebox_override("panel", _glass_stylebox(14, Color(0.05, 0.06, 0.09, 0.62), Color(0.62, 0.55, 0.42, 0.30)))
	$UI.add_child(sidebar)
	$UI.move_child(sidebar, 0)
	_register_left_column(sidebar)

	_top_panel = HBoxContainer.new()
	var panel := _top_panel
	panel.add_theme_constant_override("separation", 6)
	$UI.add_child(panel)
	panel.set_anchors_preset(Control.PRESET_TOP_RIGHT)

	_status_label = Label.new()
	_status_label.custom_minimum_size = Vector2(196, 44)
	_status_label.add_theme_font_size_override("font_size", 20)
	_status_label.add_theme_color_override("font_color", Color("e8c56a"))
	panel.add_child(_status_label)

	_clock_label = Label.new()
	_clock_label.custom_minimum_size = Vector2(146, 44)
	_clock_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_clock_label.add_theme_font_size_override("font_size", 20)
	_clock_label.add_theme_color_override("font_color", Color(0.90, 0.90, 0.92, 0.94))
	panel.add_child(_clock_label)

	_mode_button = Button.new()
	_mode_button.text = "VS AI" if play_vs_ai else "LOCAL"
	_mode_button.custom_minimum_size = Vector2(76, 42)
	_mode_button.pressed.connect(_toggle_game_mode)
	panel.add_child(_mode_button)

	var clock_button := Button.new()
	clock_button.text = "CLOCK"
	clock_button.custom_minimum_size = Vector2(78, 42)
	clock_button.pressed.connect(_toggle_clock)
	panel.add_child(clock_button)

	var camera_button := Button.new()
	camera_button.text = "VIEW"
	camera_button.custom_minimum_size = Vector2(72, 42)
	camera_button.pressed.connect(_reset_camera)
	panel.add_child(camera_button)

	var haptic_button := Button.new()
	haptic_button.text = "VIBE" if haptics_enabled else "VIBE OFF"
	haptic_button.custom_minimum_size = Vector2(68, 42)
	haptic_button.pressed.connect(_toggle_haptics.bind(haptic_button))
	panel.add_child(haptic_button)

	var undo_button := Button.new()
	undo_button.text = "UNDO"
	undo_button.custom_minimum_size = Vector2(78, 42)
	undo_button.pressed.connect(_undo)
	panel.add_child(undo_button)

	var hint_button := Button.new()
	hint_button.text = "HINT"
	hint_button.custom_minimum_size = Vector2(72, 42)
	hint_button.pressed.connect(_request_hint)
	panel.add_child(hint_button)

	var new_button := Button.new()
	new_button.text = "NEW"
	new_button.custom_minimum_size = Vector2(78, 42)
	new_button.pressed.connect(_new_game)
	panel.add_child(new_button)

	var menu_button := Button.new()
	menu_button.text = "MENU"
	menu_button.custom_minimum_size = Vector2(76, 42)
	menu_button.pressed.connect(_show_main_menu)
	panel.add_child(menu_button)

	_graphics_button = Button.new()
	_graphics_button.position = Vector2(28, 66)
	_graphics_button.size = Vector2(112, 36)
	_graphics_button.pressed.connect(_cycle_graphics_quality)
	$UI.add_child(_graphics_button)
	_register_left_column(_graphics_button)
	_update_graphics_button()

	_sound_button = Button.new()
	_sound_button.position = Vector2(28, 108)
	_sound_button.size = Vector2(112, 36)
	_sound_button.pressed.connect(_toggle_sound)
	$UI.add_child(_sound_button)
	_register_left_column(_sound_button)
	_update_sound_button()

	_music_button = Button.new()
	_music_button.position = Vector2(28, 150)
	_music_button.size = Vector2(112, 36)
	_music_button.pressed.connect(_toggle_music)
	$UI.add_child(_music_button)
	_register_left_column(_music_button)
	_update_music_button()

	for child in panel.get_children():
		if child is Button:
			_style_hud_button(child)
	for button in [_graphics_button, _sound_button, _music_button]:
		_style_hud_button(button)

	_fps_label = Label.new()
	_fps_label.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	_fps_label.offset_left = -145.0
	_fps_label.offset_top = -48.0
	_fps_label.offset_right = -20.0
	_fps_label.offset_bottom = -18.0
	_fps_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_fps_label.add_theme_color_override("font_color", Color(0.68, 0.74, 0.82, 0.90))
	_fps_label.add_theme_font_size_override("font_size", 15)
	# Named so the automated capture harness can hide it: on the software
	# renderer CI uses, the very first frames land about a second apart, so the
	# readout froze on "1 FPS" and that is what ended up in the screenshot.
	_fps_label.name = "PerformanceReadout"
	$UI.add_child(_fps_label)
	_create_main_menu()
	_create_game_panels()


func _style_hud_button(button: Button) -> void:
	# Glassmorphic: a translucent dark fill, a hairline border that catches the
	# warm key light, and a gold accent on hover and press. Without the explicit
	# styleboxes a themed Button falls back to the default project theme, which
	# is opaque and ignores these colours entirely.
	var normal := _glass_stylebox(8, Color(0.07, 0.08, 0.11, 0.60), Color(0.58, 0.60, 0.68, 0.42))
	var active := _glass_stylebox(8, Color(0.17, 0.13, 0.09, 0.78), Color("d4af37"))
	button.add_theme_stylebox_override("normal", normal)
	button.add_theme_stylebox_override("hover", active)
	button.add_theme_stylebox_override("pressed", active)
	button.add_theme_stylebox_override("focus", active)
	button.add_theme_stylebox_override("disabled", normal)
	button.add_theme_color_override("font_color", Color(0.93, 0.92, 0.88, 0.96))
	button.add_theme_color_override("font_hover_color", Color("f6e7c4"))
	button.add_theme_color_override("font_pressed_color", Color("f6e7c4"))
	button.add_theme_color_override("font_focus_color", Color("f6e7c4"))
	button.add_theme_color_override("font_disabled_color", Color(0.55, 0.56, 0.60, 0.7))


## One translucent panel used by the sidebar, the HUD buttons and the move
## history, so the whole overlay reads as one glass layer over the board.
func _glass_stylebox(radius: int, fill: Color, border: Color) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = fill
	style.border_color = border
	style.set_border_width_all(1)
	style.set_corner_radius_all(radius)
	# A light top edge and a dark bottom edge fake the specular streak a real
	# glass bevel would give, which is most of what sells the material.
	style.shadow_color = Color(0, 0, 0, 0.35)
	style.shadow_size = 6
	return style


func _create_main_menu() -> void:
	_menu_overlay = ColorRect.new()
	_menu_overlay.color = Color(0.025, 0.035, 0.055, 0.94)
	$UI.add_child(_menu_overlay)
	_menu_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_menu_overlay.mouse_filter = Control.MOUSE_FILTER_STOP

	var center := CenterContainer.new()
	_menu_overlay.add_child(center)
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(620, 680)
	var panel_style := StyleBoxFlat.new()
	panel_style.bg_color = Color(0.045, 0.052, 0.07, 0.98)
	panel_style.border_color = Color(0.55, 0.39, 0.2, 0.85)
	panel_style.set_border_width_all(2)
	panel_style.set_corner_radius_all(18)
	panel_style.content_margin_left = 34
	panel_style.content_margin_right = 34
	panel_style.content_margin_top = 24
	panel_style.content_margin_bottom = 20
	panel.add_theme_stylebox_override("panel", panel_style)
	center.add_child(panel)
	var content := VBoxContainer.new()
	content.add_theme_constant_override("separation", 10)
	panel.add_child(content)

	var title := Label.new()
	title.text = "♜  CHESS 3D  ♖"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 40)
	title.add_theme_color_override("font_color", Color("e6cb8c"))
	content.add_child(title)
	var subtitle := Label.new()
	subtitle.text = "THE CLASSIC GAME • REIMAGINED"
	subtitle.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	subtitle.add_theme_font_size_override("font_size", 14)
	subtitle.add_theme_color_override("font_color", Color(0.66, 0.7, 0.78))
	content.add_child(subtitle)
	var rule := HSeparator.new()
	rule.add_theme_constant_override("separation", 8)
	content.add_child(rule)

	var settings_title := Label.new()
	settings_title.text = "MATCH SETUP"
	settings_title.add_theme_font_size_override("font_size", 14)
	settings_title.add_theme_color_override("font_color", Color("c5a96b"))
	content.add_child(settings_title)
	var settings := GridContainer.new()
	settings.columns = 4
	settings.add_theme_constant_override("h_separation", 10)
	content.add_child(settings)
	_color_button = _menu_button("PLAY AS: " + ("WHITE" if human_color == ChessRules.WHITE else "BLACK"), _cycle_player_color, Vector2(130, 50))
	settings.add_child(_color_button)
	_difficulty_button = _menu_button("AI: " + ai_difficulty.to_upper(), _cycle_ai_difficulty, Vector2(130, 50))
	settings.add_child(_difficulty_button)
	_language_button = _menu_button("ENGLISH", _cycle_language, Vector2(130, 50))
	settings.add_child(_language_button)
	_style_button = _menu_button(_text("style"), _open_theme_picker, Vector2(130, 50))
	settings.add_child(_style_button)

	var play_title := Label.new()
	play_title.text = "PLAY"
	play_title.add_theme_font_size_override("font_size", 14)
	play_title.add_theme_color_override("font_color", Color("c5a96b"))
	content.add_child(play_title)
	_continue_button = _menu_button("▶  CONTINUE MATCH", _continue_game)
	content.add_child(_continue_button)
	_ai_start_button = _menu_button("♟  NEW MATCH VS COMPUTER", _start_ai_game)
	content.add_child(_ai_start_button)
	_local_start_button = _menu_button("♙  LOCAL TWO PLAYERS", _start_local_game)
	content.add_child(_local_start_button)

	var tools := HBoxContainer.new()
	tools.add_theme_constant_override("separation", 10)
	tools.alignment = BoxContainer.ALIGNMENT_CENTER
	content.add_child(tools)
	tools.add_child(_menu_button("ARCHIVE", _show_archive, Vector2(170, 48)))
	tools.add_child(_menu_button("ACCESSIBILITY", _show_accessibility, Vector2(190, 48)))
	_close_menu_button = _menu_button("RETURN TO BOARD", _continue_game, Vector2(190, 48))
	tools.add_child(_close_menu_button)

	var version := Label.new()
	version.text = "ANDROID • OFFLINE • " + _version_label()
	version.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	version.add_theme_font_size_override("font_size", 13)
	version.add_theme_color_override("font_color", Color(0.48, 0.52, 0.61, 1))
	content.add_child(version)
	_apply_language()
	_menu_overlay.hide()


func _create_game_panels() -> void:
	var history_panel := PanelContainer.new()
	history_panel.position = Vector2(24, 198)
	history_panel.size = Vector2(188, 240)
	history_panel.add_theme_stylebox_override("panel", _glass_stylebox(12, Color(0.05, 0.06, 0.09, 0.58), Color(0.55, 0.58, 0.66, 0.34)))
	$UI.add_child(history_panel)
	_register_left_column(history_panel)
	_history_label = RichTextLabel.new()
	_history_label.bbcode_enabled = true
	_history_label.fit_content = false
	_history_label.scroll_following = true
	_history_label.add_theme_font_size_override("normal_font_size", 16)
	history_panel.add_child(_history_label)
	_update_move_history()

	_captured_label = Label.new()
	_captured_label.position = Vector2(24, 448)
	_captured_label.size = Vector2(190, 66)
	_captured_label.add_theme_font_size_override("font_size", 17)
	$UI.add_child(_captured_label)
	_register_left_column(_captured_label)
	_update_captured_pieces()

	var resign_button := Button.new()
	resign_button.text = "RESIGN"
	resign_button.position = Vector2(24, 526)
	resign_button.size = Vector2(104, 38)
	_style_hud_button(resign_button)
	resign_button.pressed.connect(_request_resign)
	$UI.add_child(resign_button)
	_register_left_column(resign_button)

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

	_accessibility_window = Window.new()
	_accessibility_window.title = "ACCESSIBILITY"
	_accessibility_window.size = Vector2i(560, 650)
	_accessibility_window.process_mode = Node.PROCESS_MODE_WHEN_PAUSED
	_accessibility_window.close_requested.connect(_accessibility_window.hide)
	var accessibility_list := VBoxContainer.new()
	accessibility_list.add_theme_constant_override("separation", 14)
	_accessibility_window.add_child(accessibility_list)
	accessibility_list.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for setting in ["contrast", "colorblind", "motion", "coordinates", "text"]:
		var button := Button.new()
		button.custom_minimum_size = Vector2(500, 68)
		button.pressed.connect(_toggle_accessibility.bind(setting))
		accessibility_list.add_child(button)
		_accessibility_buttons[setting] = button
	var tutorial_button := Button.new()
	tutorial_button.text = "HOW TO PLAY"
	tutorial_button.custom_minimum_size = Vector2(500, 68)
	tutorial_button.pressed.connect(_show_tutorial)
	accessibility_list.add_child(tutorial_button)
	var about_button := Button.new()
	about_button.text = "ABOUT & LICENSES"
	about_button.custom_minimum_size = Vector2(500, 68)
	about_button.pressed.connect(_show_about)
	accessibility_list.add_child(about_button)
	$UI.add_child(_accessibility_window)
	_create_information_windows()
	_update_accessibility_buttons()
	_apply_language()
	_apply_accessibility()


func _menu_button(text: String, callback: Callable, minimum_size := Vector2(540, 58)) -> Button:
	var button := Button.new()
	button.text = text
	button.custom_minimum_size = minimum_size
	button.add_theme_font_size_override("font_size", 17)
	var normal := StyleBoxFlat.new()
	normal.bg_color = Color(0.085, 0.095, 0.12, 0.96)
	normal.border_color = Color(0.26, 0.28, 0.34, 1)
	normal.set_border_width_all(1)
	normal.set_corner_radius_all(8)
	button.add_theme_stylebox_override("normal", normal)
	var hover := normal.duplicate()
	hover.bg_color = Color(0.18, 0.14, 0.11, 1)
	hover.border_color = Color("d1ae68")
	button.add_theme_stylebox_override("hover", hover)
	button.add_theme_stylebox_override("pressed", hover)
	button.pressed.connect(callback)
	return button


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


func _load_piece_theme() -> void:
	if FileAccess.file_exists(PIECE_THEME_PATH):
		var file := FileAccess.open(PIECE_THEME_PATH, FileAccess.READ)
		if file: piece_theme = file.get_as_text().strip_edges()
	# Any theme that is no longer shipped falls back to the default rather than
	# rendering with an empty palette: the two lists are the only source of truth.
	if piece_theme not in PIECE_THEME_ORDER: piece_theme = DEFAULT_PIECE_THEME


func _load_board_theme() -> void:
	if FileAccess.file_exists(BOARD_THEME_PATH):
		var file := FileAccess.open(BOARD_THEME_PATH, FileAccess.READ)
		if file: board_theme = file.get_as_text().strip_edges()
	if board_theme not in BOARD_THEME_ORDER: board_theme = DEFAULT_BOARD_THEME


## Opens the style screen. The board and the piece set are chosen
## independently, on separate rows of thumbnails, the way a shop shows a set:
## four boards, four sets of pieces, any combination of the two.
func _open_theme_picker() -> void:
	if not is_instance_valid(_theme_overlay):
		_build_theme_picker()
	_theme_pick_board = board_theme
	_theme_pick_piece = piece_theme
	_refresh_theme_picker()
	_theme_overlay.show()
	# The menu pauses the tree, and this screen is opened from the menu, so it has
	# to keep processing while paused or its buttons would not react.
	_theme_overlay.process_mode = Node.PROCESS_MODE_WHEN_PAUSED


func _build_theme_picker() -> void:
	_theme_overlay = ColorRect.new()
	_theme_overlay.color = Color(0.02, 0.028, 0.045, 0.97)
	$UI.add_child(_theme_overlay)
	_theme_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_theme_overlay.mouse_filter = Control.MOUSE_FILTER_STOP

	var center := CenterContainer.new()
	_theme_overlay.add_child(center)
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var panel := PanelContainer.new()
	# Sized from the wider of the two rows rather than from a fixed number: five
	# piece sets and four boards, and the piece row is the wider of the two.
	var cards := maxi(BOARD_THEME_ORDER.size(), PIECE_THEME_ORDER.size())
	panel.custom_minimum_size = Vector2(190.0 + 218.0 * float(cards), 0)
	var panel_style := StyleBoxFlat.new()
	panel_style.bg_color = Color(0.04, 0.048, 0.066, 0.99)
	panel_style.border_color = Color(0.55, 0.39, 0.2, 0.85)
	panel_style.set_border_width_all(2)
	panel_style.set_corner_radius_all(18)
	panel_style.content_margin_left = 30
	panel_style.content_margin_right = 30
	panel_style.content_margin_top = 22
	panel_style.content_margin_bottom = 20
	panel.add_theme_stylebox_override("panel", panel_style)
	center.add_child(panel)
	var content := VBoxContainer.new()
	content.add_theme_constant_override("separation", 8)
	panel.add_child(content)

	var title := Label.new()
	title.name = "Title"
	title.text = _text("select_style")
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 34)
	title.add_theme_color_override("font_color", Color("e6cb8c"))
	content.add_child(title)
	var subtitle := Label.new()
	subtitle.name = "Subtitle"
	subtitle.text = _text("style_subtitle")
	subtitle.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	subtitle.add_theme_font_size_override("font_size", 14)
	subtitle.add_theme_color_override("font_color", Color(0.66, 0.7, 0.78))
	content.add_child(subtitle)
	var rule := HSeparator.new()
	rule.add_theme_constant_override("separation", 10)
	content.add_child(rule)

	var board_header := Label.new()
	board_header.name = "BoardHeader"
	board_header.text = _text("board_theme")
	board_header.add_theme_font_size_override("font_size", 14)
	board_header.add_theme_color_override("font_color", Color("c5a96b"))
	content.add_child(board_header)
	var board_row := GridContainer.new()
	board_row.name = "BoardRow"
	board_row.columns = BOARD_THEME_ORDER.size()
	board_row.add_theme_constant_override("h_separation", 12)
	content.add_child(board_row)
	for id in BOARD_THEME_ORDER:
		var card := _theme_board_card(id)
		board_row.add_child(card)
		_theme_board_cards[id] = card

	var piece_header := Label.new()
	piece_header.name = "PieceHeader"
	piece_header.text = _text("piece_theme")
	piece_header.add_theme_font_size_override("font_size", 14)
	piece_header.add_theme_color_override("font_color", Color("c5a96b"))
	content.add_child(piece_header)
	var piece_row := GridContainer.new()
	piece_row.name = "PieceRow"
	piece_row.columns = PIECE_THEME_ORDER.size()
	piece_row.add_theme_constant_override("h_separation", 12)
	content.add_child(piece_row)
	for id in PIECE_THEME_ORDER:
		var card := _theme_piece_card(id)
		piece_row.add_child(card)
		_theme_piece_cards[id] = card

	_theme_preview_label = Label.new()
	_theme_preview_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_theme_preview_label.add_theme_font_size_override("font_size", 13)
	_theme_preview_label.add_theme_color_override("font_color", Color(0.62, 0.66, 0.74))
	content.add_child(_theme_preview_label)

	var footer := HBoxContainer.new()
	footer.add_theme_constant_override("separation", 12)
	footer.alignment = BoxContainer.ALIGNMENT_CENTER
	content.add_child(footer)
	var back := _menu_button(_text("back"), _close_theme_picker, Vector2(190, 52))
	back.name = "Back"
	footer.add_child(back)
	_theme_apply_button = _menu_button(_text("apply_style"), _apply_theme_selection, Vector2(250, 52))
	footer.add_child(_theme_apply_button)
	_theme_overlay.hide()


## One board thumbnail: a miniature 4x4 of the theme's own two squares inside a
## frame drawn in that theme's apron colour, with the inlay metal as the border.
## It is built from the live palette rather than a baked image, so a board theme
## can never show a swatch that does not match what the scene renders.
func _theme_board_card(id: String) -> Button:
	var data: Dictionary = BOARD_THEMES[id]
	var card := Button.new()
	card.custom_minimum_size = Vector2(205, 168)
	card.focus_mode = Control.FOCUS_NONE
	card.pressed.connect(_on_board_card_pressed.bind(id))
	var box := VBoxContainer.new()
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	box.offset_left = 10
	box.offset_top = 10
	box.offset_right = -10
	box.offset_bottom = -8
	box.add_theme_constant_override("separation", 6)
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	card.add_child(box)
	var frame := PanelContainer.new()
	frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	frame.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	var frame_style := StyleBoxFlat.new()
	frame_style.bg_color = data.apron
	frame_style.border_color = data.trim
	frame_style.set_border_width_all(3)
	frame_style.set_corner_radius_all(4)
	frame_style.set_content_margin_all(4)
	frame.add_theme_stylebox_override("panel", frame_style)
	box.add_child(frame)
	var grid := GridContainer.new()
	grid.columns = 4
	grid.mouse_filter = Control.MOUSE_FILTER_IGNORE
	frame.add_child(grid)
	for row in 4:
		for column in 4:
			var square := ColorRect.new()
			square.color = data.light_square if (row + column) % 2 == 0 else data.dark_square
			square.custom_minimum_size = Vector2(22, 22)
			square.mouse_filter = Control.MOUSE_FILTER_IGNORE
			grid.add_child(square)
	var name := Label.new()
	name.name = "Name"
	name.text = String(data.label)
	name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	name.add_theme_font_size_override("font_size", 12)
	name.add_theme_color_override("font_color", Color(0.84, 0.86, 0.9))
	box.add_child(name)
	return card


## One piece thumbnail: the two armies side by side, with the trim metal as the
## rule underneath them. Named after the materials, not "style 2", because the
## point of the row is that these are four different sets of pieces.
func _theme_piece_card(id: String) -> Button:
	var data: Dictionary = PIECE_THEMES[id]
	var card := Button.new()
	card.custom_minimum_size = Vector2(205, 148)
	card.focus_mode = Control.FOCUS_NONE
	card.pressed.connect(_on_piece_card_pressed.bind(id))
	var box := VBoxContainer.new()
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	box.offset_left = 10
	box.offset_top = 10
	box.offset_right = -10
	box.offset_bottom = -8
	box.add_theme_constant_override("separation", 6)
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	card.add_child(box)
	var armies := HBoxContainer.new()
	armies.mouse_filter = Control.MOUSE_FILTER_IGNORE
	armies.alignment = BoxContainer.ALIGNMENT_CENTER
	armies.add_theme_constant_override("separation", 0)
	box.add_child(armies)
	# Two tall rectangles read as the two armies at thumbnail size, and the
	# rounded top edge is what makes them read as pieces rather than as swatches.
	for colour in [data.light, data.dark]:
		var swatch := PanelContainer.new()
		swatch.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var swatch_style := StyleBoxFlat.new()
		swatch_style.bg_color = colour
		swatch_style.set_corner_radius_all(9)
		swatch_style.corner_radius_top_left = 22
		swatch_style.corner_radius_top_right = 22
		swatch_style.set_border_width_all(1)
		swatch_style.border_color = Color(0, 0, 0, 0.25)
		swatch.add_theme_stylebox_override("panel", swatch_style)
		swatch.custom_minimum_size = Vector2(46, 62)
		armies.add_child(swatch)
	var inlay := ColorRect.new()
	inlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	inlay.color = data.accent
	inlay.custom_minimum_size = Vector2(92, 7)
	inlay.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	box.add_child(inlay)
	var name := Label.new()
	name.name = "Name"
	name.text = String(data.label)
	name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	name.add_theme_font_size_override("font_size", 12)
	name.add_theme_color_override("font_color", Color(0.84, 0.86, 0.9))
	box.add_child(name)
	return card


func _on_board_card_pressed(id: String) -> void:
	_theme_pick_board = id
	_refresh_theme_picker()


func _on_piece_card_pressed(id: String) -> void:
	_theme_pick_piece = id
	_refresh_theme_picker()


## Paints the current picks. A selected card gets a two-pixel gold border and a
## lighter fill, which is the only state the screen has: there is no separate
## hover state, because on a phone the hover never shows.
func _refresh_theme_picker() -> void:
	if not is_instance_valid(_theme_overlay):
		return
	for id in _theme_board_cards:
		_style_theme_card(_theme_board_cards[id], id == _theme_pick_board, BOARD_THEMES[id].apron)
	for id in _theme_piece_cards:
		_style_theme_card(_theme_piece_cards[id], id == _theme_pick_piece, Color(0.075, 0.085, 0.11))
	if is_instance_valid(_theme_preview_label):
		_theme_preview_label.text = _text("style_preview") % [
			String(BOARD_THEMES[_theme_pick_board].label),
			String(PIECE_THEMES[_theme_pick_piece].label),
		]
	if is_instance_valid(_theme_apply_button):
		var changed := _theme_pick_board != board_theme or _theme_pick_piece != piece_theme
		_theme_apply_button.disabled = not changed


func _style_theme_card(card: Button, selected: bool, fill: Color) -> void:
	var normal := StyleBoxFlat.new()
	normal.bg_color = fill.lightened(0.05) if selected else Color(0.055, 0.063, 0.082)
	normal.border_color = Color("e0bd71") if selected else Color(0.28, 0.32, 0.38, 0.7)
	normal.set_border_width_all(2 if selected else 1)
	normal.set_corner_radius_all(12)
	normal.set_content_margin_all(4)
	var hover := normal.duplicate() as StyleBoxFlat
	hover.bg_color = fill.lightened(0.10) if selected else Color(0.08, 0.09, 0.115)
	card.add_theme_stylebox_override("normal", normal)
	card.add_theme_stylebox_override("hover", hover)
	card.add_theme_stylebox_override("pressed", hover)
	card.add_theme_stylebox_override("focus", StyleBoxEmpty.new())


func _close_theme_picker() -> void:
	if is_instance_valid(_theme_overlay):
		_theme_overlay.hide()


## Writes both choices and rebuilds the scene, which is the only way the board
## meshes and the piece materials pick up a new palette - they are built once in
## _create_board() / _setup_piece_materials(). The game is saved first, because
## the autosave runs on a timer and up to five seconds of moves would otherwise
## be lost when the fresh scene reads it back.
func _apply_theme_selection() -> void:
	var board_file := FileAccess.open(BOARD_THEME_PATH, FileAccess.WRITE)
	if board_file: board_file.store_string(_theme_pick_board)
	var piece_file := FileAccess.open(PIECE_THEME_PATH, FileAccess.WRITE)
	if piece_file: piece_file.store_string(_theme_pick_piece)
	board_theme = _theme_pick_board
	piece_theme = _theme_pick_piece
	_save_autosave()
	_cancel_move_animation()
	get_tree().reload_current_scene()


func _cycle_language() -> void:
	language = "fa" if language == "en" else "en"
	_apply_language()
	_save_autosave()


func _apply_language() -> void:
	if is_instance_valid(_menu_overlay):
		_menu_overlay.layout_direction = Control.LAYOUT_DIRECTION_RTL if language == "fa" else Control.LAYOUT_DIRECTION_LTR
	if is_instance_valid(_language_button): _language_button.text = _text("language")
	if is_instance_valid(_style_button): _style_button.text = _text("style")
	if is_instance_valid(_continue_button): _continue_button.text = _text("continue")
	if is_instance_valid(_ai_start_button): _ai_start_button.text = _text("new_ai")
	if is_instance_valid(_local_start_button): _local_start_button.text = _text("local")
	if is_instance_valid(_close_menu_button): _close_menu_button.text = _text("close")
	if is_instance_valid(_color_button): _color_button.text = _text("play_as") + _text("white" if human_color == ChessRules.WHITE else "black")
	if is_instance_valid(_difficulty_button): _difficulty_button.text = _text("level") + _text(ai_difficulty)
	if is_instance_valid(_game_over_dialog): _game_over_dialog.title = _text("game_over")
	if is_instance_valid(_resign_dialog): _resign_dialog.dialog_text = _text("resign_confirm")
	_update_status()
	_update_move_history()
	_update_captured_pieces()


func _cycle_player_color() -> void:
	human_color = ChessRules.BLACK if human_color == ChessRules.WHITE else ChessRules.WHITE
	_color_button.text = _text("play_as") + _text("white" if human_color == ChessRules.WHITE else "black")


func _cycle_ai_difficulty() -> void:
	var levels := ["easy", "medium", "hard", "professional"]
	ai_difficulty = levels[(levels.find(ai_difficulty) + 1) % levels.size()]
	_difficulty_button.text = _text("level") + _text(ai_difficulty)


func _update_move_history() -> void:
	if not is_instance_valid(_history_label):
		return
	var text := "[color=#d8bd82][font_size=20]%s[/font_size][/color]\n\n" % _text("moves")
	for index in game.move_notation.size():
		if index % 2 == 0:
			text += "%d. " % (index / 2 + 1)
		text += game.move_notation[index] + ("\n" if index % 2 == 1 else "    ")
	_history_label.text = text
	_history_label.scroll_to_line(maxi(0, game.move_notation.size() / 2 - 1))


func _update_captured_pieces() -> void:
	var captured_count: int = game.captured_by_white.size() + game.captured_by_black.size()
	if captured_count != captured_root.get_child_count() or captured_count == 0:
		_rebuild_captured_display()
	if not is_instance_valid(_captured_label):
		return
	var symbols := {"p": "♟", "n": "♞", "b": "♝", "r": "♜", "q": "♛", "P": "♙", "N": "♘", "B": "♗", "R": "♖", "Q": "♕"}
	var white_captures := ""
	var black_captures := ""
	for piece in game.captured_by_white:
		white_captures += symbols.get(piece, piece) + " "
	for piece in game.captured_by_black:
		black_captures += symbols.get(piece, piece) + " "
	_captured_label.text = _text("white_captured") + (white_captures if white_captures != "" else "—") + "\n" + _text("black_captured") + (black_captures if black_captures != "" else "—")
	_captured_label.layout_direction = Control.LAYOUT_DIRECTION_RTL if language == "fa" else Control.LAYOUT_DIRECTION_LTR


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
	_game_over_dialog.dialog_text = _translate_result(game.result) + _text("saved_automatically")
	_game_over_dialog.popup_centered()
	_play_sound("game_over")
	_haptic(80)


func _create_information_windows() -> void:
	_tutorial_window = _information_window("HOW TO PLAY", "[font_size=24][b]QUICK START[/b][/font_size]\n\n1. Tap one of your pieces. Legal destinations light up.\n\n2. Tap a highlighted square to move. Dragging also works.\n\n3. Protect your king: orange/red means check. The game detects checkmate, stalemate, repetition and draw rules automatically.\n\n4. Pinch to zoom, drag empty space to orbit, and use FLIP or RESET for the camera.\n\n5. Open MENU to choose AI strength, clocks, graphics, archive, sound and accessibility.")
	_about_window = _information_window("ABOUT & LICENSES", "[font_size=24][b]Chess 3D  •  Version " + _version_label() + "[/b][/font_size]\n\nAn offline-first 3D chess game made with Godot. No account, advertising, analytics or network connection is required.\n\n[b]ENGINE[/b]\nGodot Engine is available under the MIT License. Copyright © 2014-present Godot Engine contributors; copyright © 2007-2014 Juan Linietsky, Ariel Manzur.\n\n[b]GAME CONTENT[/b]\nCode, procedural models, interface and generated local audio in this repository are original project assets. Chess rules are public domain.\n\nOpen-source license text is distributed with the source repository.")


func _information_window(title: String, content: String) -> Window:
	var window := Window.new()
	window.title = title
	window.size = Vector2i(720, 620)
	window.process_mode = Node.PROCESS_MODE_WHEN_PAUSED
	window.close_requested.connect(window.hide)
	var layout := VBoxContainer.new()
	layout.add_theme_constant_override("separation", 12)
	layout.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	layout.offset_left = 24
	layout.offset_top = 20
	layout.offset_right = -24
	layout.offset_bottom = -20
	window.add_child(layout)
	var text := RichTextLabel.new()
	text.bbcode_enabled = true
	text.fit_content = false
	text.text = content
	text.size_flags_vertical = Control.SIZE_EXPAND_FILL
	text.add_theme_font_size_override("normal_font_size", 20)
	layout.add_child(text)
	var close_button := Button.new()
	close_button.text = "CLOSE"
	close_button.custom_minimum_size = Vector2(0, 58)
	close_button.pressed.connect(window.hide)
	layout.add_child(close_button)
	$UI.add_child(window)
	return window


func _show_tutorial() -> void:
	_accessibility_window.hide()
	_tutorial_window.popup_centered()


func _show_about() -> void:
	_accessibility_window.hide()
	_about_window.popup_centered()


func _show_accessibility() -> void:
	_update_accessibility_buttons()
	_accessibility_window.popup_centered()


func _toggle_accessibility(setting: String) -> void:
	match setting:
		"contrast": high_contrast_enabled = not high_contrast_enabled
		"colorblind": colorblind_enabled = not colorblind_enabled
		"motion": reduced_motion_enabled = not reduced_motion_enabled
		"coordinates": coordinates_enabled = not coordinates_enabled
		"text": large_text_enabled = not large_text_enabled
	_apply_accessibility()
	_update_accessibility_buttons()
	_save_autosave()


func _update_accessibility_buttons() -> void:
	if _accessibility_buttons.is_empty(): return
	_accessibility_buttons.contrast.text = "HIGH CONTRAST: " + ("ON" if high_contrast_enabled else "OFF")
	_accessibility_buttons.colorblind.text = "COLORBLIND PALETTE: " + ("ON" if colorblind_enabled else "OFF")
	_accessibility_buttons.motion.text = "REDUCED MOTION: " + ("ON" if reduced_motion_enabled else "OFF")
	_accessibility_buttons.coordinates.text = "BOARD COORDINATES: " + ("ON" if coordinates_enabled else "OFF")
	_accessibility_buttons.text.text = "LARGE TEXT: " + ("ON" if large_text_enabled else "OFF")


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
	_ui_theme.default_font_size = 21 if large_text_enabled else 16
	_apply_theme_recursive($UI)
	_draw_highlights()


## Walks the whole UI tree so late-created controls (archive rows, the promotion
## picker) inherit the shared theme and the large-text scale as well.
func _apply_theme_recursive(node: Node) -> void:
	if node is Control:
		var control := node as Control
		# Capture the base font size before the shared theme is attached,
		# otherwise repeated passes would compound the scale.
		_apply_text_scale(control)
		control.theme = _ui_theme
	for child in node.get_children():
		_apply_theme_recursive(child)


func _apply_text_scale(control: Control) -> void:
	if not (control is Label or control is Button or control is RichTextLabel):
		return
	var font_key := "normal_font_size" if control is RichTextLabel else "font_size"
	if not control.has_meta("_base_font_size"):
		control.set_meta("_base_font_size", control.get_theme_font_size(font_key))
	var base_size: int = control.get_meta("_base_font_size")
	var scale := 1.3 if large_text_enabled else 1.0
	control.add_theme_font_size_override(font_key, maxi(10, int(round(base_size * scale))))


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
	_menu_overlay.hide()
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
		"white_time": white_time, "black_time": black_time,
		"mode": "ai" if play_vs_ai else "local", "difficulty": ai_difficulty,
		"human_color": human_color
	})
	_archived_current_game = true


func _show_main_menu() -> void:
	if not is_instance_valid(_menu_overlay):
		return
	_hide_secondary_windows()
	_continue_button.disabled = not _has_resumable_game and game.move_notation.is_empty()
	_menu_overlay.show()
	get_tree().paused = true
	_menu_overlay.process_mode = Node.PROCESS_MODE_WHEN_PAUSED


func _hide_secondary_windows() -> void:
	for window in [_archive_window, _accessibility_window, _tutorial_window, _about_window]:
		if is_instance_valid(window):
			window.hide()


func _continue_game() -> void:
	_hide_secondary_windows()
	if is_instance_valid(_theme_overlay):
		_theme_overlay.hide()
	_menu_overlay.hide()
	get_tree().paused = false
	# A finished game restored from the autosave or the archive would otherwise
	# never surface its game-over dialog again.
	if game.result != "":
		_show_game_over_if_needed()


func _start_ai_game() -> void:
	play_vs_ai = true
	_mode_button.text = "VS AI"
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
	_mode_button.text = "LOCAL"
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
	if not game.play(move):
		return
	_needs_full_piece_rebuild = move.has("promotion")
	last_move = move.duplicate(true)
	_haptic(35 if move.captured != "" else 22)
	if move.has("castle"):
		_play_sound("castle")
	elif move.captured != "":
		_play_sound("capture")
	else:
		_play_sound("move")
	if game.is_in_check(game.turn):
		_play_sound("check")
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


## Hint: the strongest move for the side to play, shown in green on the board
## until a move is made.
func _request_hint() -> void:
	if game.result != "" or ai_thinking or animating_move or _hint_busy:
		return
	if play_vs_ai and game.turn != human_color:
		return
	_hint_busy = true
	var fen := game.to_fen()
	WorkerThreadPool.add_task(func() -> void:
		var suggestion := OfflineAI.suggest_move(fen)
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
	WorkerThreadPool.add_task(func() -> void:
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
	WorkerThreadPool.add_task(func() -> void:
		var chosen := OfflineAI.choose_move(fen, difficulty)
		call_deferred("_apply_ai_choice", chosen, request_generation)
	)


func _apply_ai_choice(chosen: Dictionary, request_generation: int) -> void:
	if request_generation != ai_generation or not ai_thinking:
		return
	if chosen.is_empty() or not game.play(chosen):
		ai_thinking = false
		_update_status()
		return
	_needs_full_piece_rebuild = chosen.has("promotion")
	last_move = chosen.duplicate(true)
	if chosen.has("castle"):
		_play_sound("castle")
	elif chosen.captured != "":
		_play_sound("capture")
	else:
		_play_sound("move")
	if game.is_in_check(game.turn):
		_play_sound("check")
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


func _animate_board_move(move: Dictionary, finished: Callable) -> void:
	animating_move = true
	var moving_piece: Node3D
	var captured_piece: Node3D
	var captured_square: Vector2i = move.to
	if move.get("en_passant", false):
		captured_square = Vector2i(move.to.x, move.from.y)
	for piece in pieces_root.get_children():
		var square: Vector2i = piece.get_meta("square", Vector2i(-1, -1))
		if square == move.from:
			moving_piece = piece
		elif square == captured_square:
			captured_piece = piece
	if not is_instance_valid(moving_piece):
		animating_move = false
		finished.call()
		return
	# The rules engine already applied the move, so re-tag the node to its new
	# square right away. The piece sync below can then reuse this node instead of
	# rebuilding all thirty-two pieces after every single move.
	moving_piece.set_meta("square", move.to)
	moving_piece.name = _piece_node_name(String(moving_piece.get_meta("kind", "pawn")), move.to.x, move.to.y)
	var target := Vector3((move.to.x - 3.5) * SQUARE_SIZE, 0.12, (move.to.y - 3.5) * SQUARE_SIZE)
	var midpoint := (moving_piece.position + target) * 0.5
	midpoint.y = 0.75
	var tween := create_tween()
	tween.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN_OUT)
	var first_duration := 0.01 if reduced_motion_enabled else 0.13
	var second_duration := 0.01 if reduced_motion_enabled else 0.15
	tween.tween_property(moving_piece, "position", midpoint, first_duration)
	tween.tween_property(moving_piece, "position", target, second_duration)
	if is_instance_valid(captured_piece):
		_spawn_capture_effect(captured_piece.position, move.captured)
		var capture_tween := create_tween().set_parallel(true)
		var capture_duration := 0.01 if reduced_motion_enabled else 0.2
		capture_tween.tween_property(captured_piece, "scale", Vector3.ZERO, capture_duration)
		capture_tween.tween_property(captured_piece, "position:y", -0.25, capture_duration)
	_move_tween = tween
	_move_finished_callback = finished
	tween.finished.connect(_on_move_animation_finished)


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
	if not last_move.is_empty():
		_add_highlight(last_move.from, Color(0.22, 0.52, 0.9, 0.32), 0.44)
		_add_highlight(last_move.to, Color(0.22, 0.52, 0.9, 0.48), 0.44)
	var check_color := Color(0.95, 0.46, 0.10, 0.70) if colorblind_enabled else Color(0.82, 0.16, 0.12, 0.64)
	var move_color := Color(0.20, 0.56, 0.85, 0.66) if colorblind_enabled else Color(0.72, 0.56, 0.25, 0.58)
	if game.result == "" and game.is_in_check(game.turn):
		var king_code := "K" if game.turn == ChessRules.WHITE else "k"
		for rank in BOARD_SIZE:
			for file in BOARD_SIZE:
				if game.board[rank][file] == king_code:
					_add_highlight(Vector2i(file, rank), check_color, 0.46)
	if not _hint_move.is_empty() and _hint_fen == game.to_fen():
		_add_highlight(_hint_move.from, Color(0.25, 0.85, 0.45, 0.55), 0.45)
		_add_highlight(_hint_move.to, Color(0.25, 0.85, 0.45, 0.75), 0.45)
	if selected.x >= 0:
		_add_highlight(selected, Color(1.0, 0.72, 0.05, 0.78 if high_contrast_enabled else 0.62), 0.47)
	for move in selected_moves:
		_add_highlight(move.to, move_color, 0.18 if move.captured == "" else 0.38)


func _add_highlight(square: Vector2i, color: Color, radius: float) -> void:
	var marker := MeshInstance3D.new()
	# The disc geometry and the material are shared between every marker, so a
	# full highlight redraw allocates nothing but the markers themselves.
	marker.mesh = _highlight_mesh(radius)
	marker.material_override = _highlight_material(color)
	marker.layers = TitanSet.LAYER_BOARD
	marker.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	marker.position = Vector3((square.x - 3.5) * SQUARE_SIZE, 0.1, (square.y - 3.5) * SQUARE_SIZE)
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
	if game.result != "":
		_status_label.text = _translate_result(game.result)
	elif ai_thinking:
		_status_label.text = _text("thinking")
	else:
		_status_label.text = _text("white_turn" if game.turn == ChessRules.WHITE else "black_turn") + (_text("check") if game.is_in_check(game.turn) else "")
	_update_clock_label()


func _update_clock_label() -> void:
	if not is_instance_valid(_clock_label):
		return
	var text := "Clock: OFF"
	if clock_enabled:
		text = "W %s  •  B %s" % [_format_time(white_time), _format_time(black_time)]
	if text == _clock_label.text:
		return
	_clock_label.text = text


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


func _toggle_sound() -> void:
	sound_enabled = not sound_enabled
	_update_sound_button()
	if sound_enabled: _play_sound("select")
	_save_autosave()


func _update_sound_button() -> void:
	if is_instance_valid(_sound_button):
		_sound_button.text = "SOUND: ON" if sound_enabled else "SOUND: OFF"


func _toggle_music() -> void:
	music_enabled = not music_enabled
	if is_instance_valid(_music_player):
		if music_enabled:
			_music_player.stream_paused = false
			if not _music_player.playing: _music_player.play()
		else:
			_music_player.stream_paused = true
	_update_music_button()
	_save_autosave()


func _update_music_button() -> void:
	if is_instance_valid(_music_button):
		_music_button.text = "MUSIC: ON" if music_enabled else "MUSIC: OFF"


func _monitor_performance() -> void:
	var fps := Engine.get_frames_per_second()
	if is_instance_valid(_fps_label):
		_fps_label.text = "%d FPS • %s" % [fps, _effective_graphics_quality().to_upper()]
	if graphics_quality != "auto":
		_low_fps_seconds = 0
		return
	if fps > 0 and fps < 28:
		_low_fps_seconds += 1
	else:
		_low_fps_seconds = maxi(0, _low_fps_seconds - 1)
	if _low_fps_seconds >= 5:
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
	get_viewport().msaa_3d = Viewport.MSAA_4X if quality == "high" and not OS.has_feature("mobile") else Viewport.MSAA_2X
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
	match quality:
		"high":
			get_viewport().screen_space_aa = Viewport.SCREEN_SPACE_AA_FXAA
			render_scale = 1.0
		"medium":
			get_viewport().screen_space_aa = Viewport.SCREEN_SPACE_AA_FXAA
			render_scale = 0.85
		_:
			get_viewport().screen_space_aa = Viewport.SCREEN_SPACE_AA_DISABLED
			render_scale = 0.70
	get_viewport().scaling_3d_scale = render_scale
	# The key light's shadow reach costs more the further it has to cover, and
	# the ranks past the board edge never cast anything worth seeing.
	$KeyLight.directional_shadow_max_distance = 26.0
	_update_graphics_button()


func _cycle_graphics_quality() -> void:
	var levels := ["auto", "low", "medium", "high"]
	var index := levels.find(graphics_quality)
	graphics_quality = levels[(index + 1) % levels.size()]
	_auto_quality_override = ""
	_mesh_cache.clear()
	# Abandon any in-flight animation first: _create_pieces() destroys the very
	# node the tween is targeting, which would leave animating_move stuck on.
	_cancel_move_animation()
	_needs_full_piece_rebuild = false
	_apply_graphics_quality()
	_create_pieces()
	_save_autosave()


func _update_graphics_button() -> void:
	if is_instance_valid(_graphics_button):
		_graphics_button.text = "GFX: " + graphics_quality.to_upper()


func _apply_safe_area() -> void:
	if not is_instance_valid(_top_panel):
		return
	var window_size := Vector2(DisplayServer.window_get_size())
	var viewport_size := get_viewport().get_visible_rect().size
	var safe := DisplayServer.get_display_safe_area()
	var scale_x := viewport_size.x / maxf(window_size.x, 1.0)
	var scale_y := viewport_size.y / maxf(window_size.y, 1.0)
	var right_inset := maxf(20.0, (window_size.x - safe.end.x) * scale_x + 20.0)
	var top_inset := maxf(20.0, safe.position.y * scale_y + 20.0)
	_top_panel.offset_left = -1060.0 - right_inset
	_top_panel.offset_top = top_inset
	_top_panel.offset_right = -right_inset
	_top_panel.offset_bottom = top_inset + 64.0
	_apply_left_column_safe_area(safe, scale_x, scale_y, viewport_size)


## Records a left-hand HUD control so it can be inset from display cutouts.
func _register_left_column(control: Control) -> void:
	if control == null or _left_column_base.has(control):
		return
	_left_column_base[control] = control.position
	_left_column_nodes.append(control)


## Keeps the whole sidebar column clear of notches and gesture bars. The entire
## column is shifted as one block so the background panel and the controls it
## hosts stay aligned.
func _apply_left_column_safe_area(safe: Rect2i, scale_x: float, scale_y: float, viewport_size: Vector2) -> void:
	if _left_column_nodes.is_empty():
		return
	var window_size := Vector2(DisplayServer.window_get_size())
	var left_inset := maxf(0.0, safe.position.x * scale_x)
	var top_inset := maxf(0.0, safe.position.y * scale_y)
	var bottom_inset := maxf(0.0, (window_size.y - safe.end.y) * scale_y)
	var group_bottom := 0.0
	for node in _left_column_nodes:
		var base: Vector2 = _left_column_base.get(node, node.position)
		group_bottom = maxf(group_bottom, base.y + node.size.y)
	var shift_y := minf(top_inset, maxf(0.0, viewport_size.y - bottom_inset - group_bottom))
	for node in _left_column_nodes:
		var base: Vector2 = _left_column_base.get(node, node.position)
		node.position = Vector2(base.x + left_inset, base.y + shift_y)


func _toggle_game_mode() -> void:
	play_vs_ai = not play_vs_ai
	_mode_button.text = "VS AI" if play_vs_ai else "LOCAL"
	_new_game()


func _toggle_clock() -> void:
	clock_enabled = not clock_enabled
	_update_clock_label()
	_save_autosave()


func _toggle_haptics(button: Button) -> void:
	haptics_enabled = not haptics_enabled
	button.text = "VIBE" if haptics_enabled else "VIBE OFF"
	_haptic(25)
	_save_autosave()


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
	white_time = maxf(0.0, float(parsed.get("white_time", 600.0)))
	black_time = maxf(0.0, float(parsed.get("black_time", 600.0)))
	clock_enabled = bool(parsed.get("clock_enabled", true))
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
	camera_rig.rotation.y = float(parsed.get("camera_yaw", 0.0))
	# Beta 19 changes both lens and viewing angle. Do not apply a distance saved
	# for the old 42-degree lens, because it would recreate the old distortion.
	if int(parsed.get("camera_composition_version", 1)) >= 2:
		_set_camera_distance(float(parsed.get("camera_distance", camera.position.length())))
	play_vs_ai = bool(parsed.get("play_vs_ai", true))
	human_color = int(parsed.get("human_color", ChessRules.WHITE))
	ai_difficulty = parsed.get("ai_difficulty", "medium")
	if ai_difficulty not in ["easy", "medium", "hard", "professional"]:
		ai_difficulty = "medium"
	language = parsed.get("language", "en")
	if language not in ["en", "fa"]: language = "en"
	game.result = parsed.get("result", game.result)
	return true


func _undo() -> void:
	if ai_thinking or animating_move:
		return
	last_move.clear()
	# Taking moves back un-finishes a game, so it becomes archivable again.
	_archived_current_game = false
	if is_instance_valid(_game_over_dialog) and _game_over_dialog.visible:
		_game_over_dialog.hide()
	if game.undo() and play_vs_ai and game.turn != human_color:
		game.undo()
	selected = Vector2i(-1, -1)
	selected_moves.clear()
	_draw_highlights()
	_create_pieces()
	_update_status()
	_update_move_history()
	_update_captured_pieces()
	_save_autosave()


func _new_game() -> void:
	# Abandon any in-flight move animation first: _create_pieces() would destroy
	# the tweened node and leave animating_move stuck on, freezing all input.
	_cancel_move_animation()
	game.reset()
	_archived_current_game = false
	_needs_full_piece_rebuild = false
	last_move.clear()
	camera_rig.rotation.y = 0.0
	white_time = 600.0
	black_time = 600.0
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


func _luxury_piece_material(color: Color, roughness: float, metallic: float, emissive := false, glossy := false, sheen := 0.30, figure: Texture2D = null, normal: Texture2D = null, bump_scale := 0.7, clearcoat := 0.40, clearcoat_roughness := 0.20) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = roughness
	material.metallic = metallic
	material.metallic_specular = sheen
	# No clearcoat on any piece. The clearcoat lobe is a second specular sitting on
	# top of the first, and on a dark body under a grazing rim light it is what
	# turned the rook's crown and the pawns' collars into bright white hoops.
	material.clearcoat_enabled = false
	material.clearcoat = 0.0
	material.clearcoat_roughness = 0.0
	# Explicit rather than left to the default: an emitting pale albedo is the
	# other way a white piece ends up as a glowing white silhouette.
	material.emission_enabled = emissive
	if figure != null:
		material.albedo_texture = figure
		# The same map drives roughness, so veining and grain also vary the
		# polish instead of only the colour.
		material.roughness_texture = figure
		material.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	if normal != null:
		material.normal_texture = normal
		material.normal_scale = bump_scale
	if emissive:
		material.emission_enabled = true
		material.emission = color * 0.32
		material.emission_energy_multiplier = 0.65
	return material


func _matte_material(color: Color, roughness: float, figure: Texture2D = null, normal: Texture2D = null, sheen := 0.04) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = roughness
	material.metallic = 0.0
	# Board furniture is a surround, not a mirror. metallic_specular at its 0.5
	# default adds the direct specular lobe and the sky reflection on top of the
	# diffuse term, which is what pushed the pale squares and the ivory pieces
	# past 1.0 and clipped them to flat white under ACES.
	material.metallic_specular = sheen
	if figure != null:
		material.albedo_texture = figure
		material.roughness_texture = figure
		material.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	if normal != null:
		material.normal_texture = normal
		material.normal_scale = 0.7
	return material


func _material(color: Color, roughness: float, metallic: float, glossy := false, sheen := 0.10, figure: Texture2D = null, normal: Texture2D = null) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = roughness
	material.metallic = metallic
	material.metallic_specular = sheen
	material.clearcoat_enabled = glossy
	material.clearcoat_roughness = minf(0.65, roughness + 0.12)
	if figure != null:
		material.albedo_texture = figure
		material.roughness_texture = figure
		material.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	if normal != null:
		material.normal_texture = normal
		material.normal_scale = 0.7
	return material


## True while a modal layer owns the screen: the setup menu, the promotion
## picker, or one of the information windows.
func _modal_ui_is_open() -> bool:
	# The style screen sits on top of the setup menu, so it has to be checked
	# first: it owns the board input and the back button while it is open.
	if is_instance_valid(_theme_overlay) and _theme_overlay.visible:
		return true
	if is_instance_valid(_menu_overlay) and _menu_overlay.visible:
		return true
	if is_instance_valid(_promotion_popup):
		return true
	for window in [_archive_window, _accessibility_window, _tutorial_window, _about_window]:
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
	if (event is InputEventScreenTouch or event is InputEventScreenDrag) and _modal_ui_is_open():
		return
	if event is InputEventScreenTouch:
		if event.pressed:
			_touches[event.index] = event.position
			_dragging = true
			_pointer_moved = _touches.size() > 1
			_last_pointer = event.position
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
		elif event.relative.length() > 3.0:
			_pointer_moved = true
			if _drag_piece_from.x >= 0:
				_drag_piece_active = true
				_update_drag_marker(event.position)
			else:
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
			_rotate_camera(event.relative)
	elif event is InputEventMouseButton and event.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN] and event.pressed:
		_zoom_camera(0.9 if event.button_index == MOUSE_BUTTON_WHEEL_UP else 1.1)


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
	camera_rig.rotate_y(-relative.x * 0.006)
	camera_rig.rotation.y = wrapf(camera_rig.rotation.y, -PI, PI)


func _flip_camera_for_local_turn() -> void:
	var target_yaw := 0.0 if game.turn == ChessRules.WHITE else PI
	var tween := create_tween()
	tween.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	tween.tween_property(camera_rig, "rotation:y", target_yaw, 0.01 if reduced_motion_enabled else 0.55)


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
	# Back closes the style screen without applying it, which is what "back"
	# means there - the picks are only written on Apply.
	if is_instance_valid(_theme_overlay) and _theme_overlay.visible:
		_theme_overlay.hide()
		return
	if is_instance_valid(_promotion_popup):
		_promotion_popup.hide()
		return
	for window in [_archive_window, _accessibility_window, _tutorial_window, _about_window]:
		if is_instance_valid(window) and window.visible:
			window.hide()
			return
	if is_instance_valid(_menu_overlay) and _menu_overlay.visible:
		_continue_game()
		return
	if game.result == "":
		_show_main_menu()
