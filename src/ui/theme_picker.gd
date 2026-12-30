extends Control
## Boards and piece sets, one swipeable fan of rendered previews per tab. The
## board and the set are chosen separately and applied together.

signal applied(board_id: String, piece_id: String)
signal closed
signal done

const UiKit = preload("res://src/ui/ui_kit.gd")
const Strings = preload("res://src/ui/strings.gd")
const UiCarousel = preload("res://src/ui/ui_carousel.gd")
const UiIconButton = preload("res://src/ui/ui_icon_button.gd")
const UiSegmented = preload("res://src/ui/ui_segmented.gd")

const NAMES := {
	"tournament": ["Walnut & Maple", "گردو و افرا"], "boxwood": ["Boxwood & Ebony", "شمشاد و آبنوس"],
	"walnut": ["Ash & Wenge", "زبان‌گنجشک و ونگه"], "classic": ["Marble & Slate", "مرمر و سنگ لوح"],
	"royal_wood": ["Royal Rosewood", "رزوود سلطنتی"], "jade": ["Imperial Jade", "یشم امپراتوری"],
	"royal_blue": ["Midnight Blue", "آبی نیمه‌شب"],
	"wood": ["Ash & Ebony", "چوب روشن و آبنوس"], "glass": ["Crystal & Amethyst", "کریستال و آمتیست"],
	"marble": ["Carrara Marble", "مرمر کارارا"], "baroque": ["Gold & Silver", "طلا و نقره"],
}

var board_ids: Array = []
var piece_ids: Array = []
var current_board := ""
var current_piece := ""
var pick_board := ""
var pick_piece := ""
var _tab := "boards"
var _carousel := UiCarousel.new()
var _tabs := UiSegmented.new()
var _title: Label
var _name: Label
var _summary: Label
var _apply: Button
var _back := UiIconButton.make("back", "", 52.0)
var _safe := Rect2()
var _debounce := Timer.new()


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var bg := ColorRect.new()
	bg.color = Color(0.05, 0.042, 0.035, 0.55)
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bg)
	_back.pressed.connect(close)
	add_child(_back)
	_title = UiKit.label("", 30, UiKit.INK, "Bold")
	add_child(_title)
	_tabs.custom_minimum_size = Vector2(320, 0)
	_tabs.selected.connect(_switch_tab)
	add_child(_tabs)
	_carousel.changed.connect(_on_changed)
	_carousel.activated.connect(func(_id: String) -> void: _confirm_current())
	add_child(_carousel)
	_name = UiKit.label("", 26, UiKit.INK, "Bold")
	_name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	add_child(_name)
	_summary = UiKit.label("", 15, UiKit.INK_MUTED)
	_summary.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	add_child(_summary)
	_apply = UiKit.button("", true, 20)
	_apply.custom_minimum_size = Vector2(240, 58)
	_apply.pressed.connect(func() -> void:
		_debounce.stop()
		applied.emit(pick_board, pick_piece)
		done.emit()
		close()
	)
	add_child(_apply)
	_debounce.one_shot = true
	_debounce.wait_time = 0.45
	_debounce.timeout.connect(func() -> void: applied.emit(pick_board, pick_piece))
	add_child(_debounce)
	resized.connect(_layout)
	hide()


func set_safe_area(margins: Rect2) -> void:
	_safe = margins
	_layout()


func open(boards: Array, pieces: Array, board_now: String, piece_now: String) -> void:
	board_ids = boards
	piece_ids = pieces
	current_board = board_now
	current_piece = piece_now
	pick_board = board_now
	pick_piece = piece_now
	_tabs.set_options([["boards", Strings.t("boards")], ["pieces", Strings.t("pieces")]], "boards")
	_title.text = Strings.t("choose_style")
	_apply.text = Strings.t("done")
	_switch_tab("boards")
	show()
	modulate.a = 0.0
	create_tween().tween_property(self, "modulate:a", 1.0, 0.2)


func close() -> void:
	var tween := create_tween()
	tween.tween_property(self, "modulate:a", 0.0, 0.15)
	tween.tween_callback(func() -> void:
		hide()
		closed.emit()
	)


func _display_name(id: String) -> String:
	var pair: Array = NAMES.get(id, [id.capitalize(), id])
	return String(pair[1] if Strings.rtl() else pair[0])


func _switch_tab(tab: String) -> void:
	_tab = tab
	_tabs.set_value(tab)
	var ids := board_ids if tab == "boards" else piece_ids
	var items := []
	for id in ids:
		items.append({"id": id, "title": _display_name(id), "subtitle": "",
			"texture": UiKit.art(("board_" if tab == "boards" else "piece_") + id),
			"badge": id == (pick_board if tab == "boards" else pick_piece)})
	_carousel.set_items(items, maxi(0, ids.find(pick_board if tab == "boards" else pick_piece)))
	_layout()


func _on_changed(_index: int, id: String) -> void:
	_name.text = _display_name(id)
	_refresh_summary()


## Tapping the focused card marks it as the pick for this tab.
func _confirm_current() -> void:
	var id := _carousel.current_id()
	if _tab == "boards":
		pick_board = id
	else:
		pick_piece = id
	_carousel.set_badge(id, true)
	_refresh_summary()


func _refresh_summary() -> void:
	# Swiping alone already chooses: the focused card is the pick for its tab.
	var id := _carousel.current_id()
	if id != "":
		if _tab == "boards":
			pick_board = id
		else:
			pick_piece = id
		_carousel.set_badge(id, true)
	_summary.text = "%s  +  %s" % [_display_name(pick_board), _display_name(pick_piece)]
	# The live board behind the picker follows every swipe.
	if visible:
		_debounce.start()


func _layout() -> void:
	var l := 28.0 + _safe.position.x
	var t := 20.0 + _safe.position.y
	_back.position = Vector2(l, t)
	_title.position = Vector2(l + 68, t + 6)
	_tabs.reset_size()
	_tabs.position = Vector2(size.x - _tabs.size.x - 28.0 - _safe.size.x, t + 2)
	var h := size.y
	var card_h := clampf(h * 0.46, 180.0, 330.0)
	var k := card_h / 280.0
	_carousel.card_size = Vector2(420, 280) * k
	_carousel.spacing = 300.0 * k
	_carousel.position = Vector2(0, t + 76)
	_carousel.size = Vector2(size.x, card_h + 40)
	for c in _carousel.get_children():
		c.size = _carousel.card_size
		c.pivot_offset = _carousel.card_size * 0.5
	_carousel._layout()
	var y := _carousel.position.y + _carousel.size.y + 4
	_name.position = Vector2(0, y)
	_name.size = Vector2(size.x, 36)
	_summary.position = Vector2(0, y + 38)
	_summary.size = Vector2(size.x, 22)
	_apply.reset_size()
	_apply.position = Vector2((size.x - _apply.size.x) * 0.5, minf(y + 70, h - _apply.size.y - 16 - _safe.size.y))
