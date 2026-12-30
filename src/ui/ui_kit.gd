extends RefCounted
## The design system: fonts, colours, panels and the vector icon set shared by
## every screen. Nothing here owns state except the font cache.

const FONT_DIR := "res://assets/fonts/"

const INK := Color(0.965, 0.945, 0.905)
const INK_MUTED := Color(0.78, 0.74, 0.68)
const INK_FAINT := Color(0.60, 0.57, 0.52)
const GOLD := Color(0.894, 0.722, 0.392)
const GOLD_DEEP := Color(0.70, 0.52, 0.24)
const GLASS := Color(0.075, 0.068, 0.062, 0.74)
const GLASS_LIGHT := Color(0.16, 0.145, 0.13, 0.82)
const GLASS_EDGE := Color(1.0, 0.92, 0.78, 0.16)
const SCRIM := Color(0.03, 0.025, 0.02, 0.62)
const DANGER := Color(0.90, 0.38, 0.32)
const GOOD := Color(0.40, 0.84, 0.54)

static var _fonts := {}


static func font(weight := "Regular") -> Font:
	if _fonts.has(weight):
		return _fonts[weight]
	var bytes := FileAccess.get_file_as_bytes(FONT_DIR + "Vazirmatn-%s.fontdata" % weight)
	var f := FontFile.new()
	if bytes.is_empty():
		_fonts[weight] = ThemeDB.fallback_font
		return ThemeDB.fallback_font
	f.data = bytes
	f.antialiasing = TextServer.FONT_ANTIALIASING_GRAY
	f.hinting = TextServer.HINTING_LIGHT
	f.subpixel_positioning = TextServer.SUBPIXEL_POSITIONING_AUTO
	f.multichannel_signed_distance_field = false
	f.allow_system_fallback = true
	_fonts[weight] = f
	return f


static func panel(radius := 22, fill := GLASS, border := GLASS_EDGE, shadow := 18) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = fill
	style.border_color = border
	style.set_border_width_all(1)
	style.set_corner_radius_all(radius)
	style.corner_detail = 10
	style.shadow_color = Color(0, 0, 0, 0.38)
	style.shadow_size = shadow
	style.shadow_offset = Vector2(0, 6)
	style.anti_aliasing = true
	return style


static func pill(fill: Color, border := Color(0, 0, 0, 0), radius := 999) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = fill
	style.border_color = border
	style.set_border_width_all(1 if border.a > 0.0 else 0)
	style.set_corner_radius_all(radius)
	style.corner_detail = 10
	style.content_margin_left = 22
	style.content_margin_right = 22
	style.content_margin_top = 10
	style.content_margin_bottom = 10
	style.anti_aliasing = true
	return style


static func label(text: String, size := 18, color := INK, weight := "Regular") -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_override("font", font(weight))
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	return l


## A primary (gold) or secondary (glass) pill button.
static func button(text: String, primary := false, size := 19) -> Button:
	var b := Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_NONE
	b.add_theme_font_override("font", font("Bold" if primary else "Medium"))
	b.add_theme_font_size_override("font_size", size)
	var fill := GOLD if primary else Color(1, 1, 1, 0.08)
	var ink := Color(0.13, 0.09, 0.04) if primary else INK
	b.add_theme_stylebox_override("normal", pill(fill, Color(0, 0, 0, 0) if primary else GLASS_EDGE))
	b.add_theme_stylebox_override("hover", pill(fill.lightened(0.08), Color(0, 0, 0, 0) if primary else GOLD))
	b.add_theme_stylebox_override("pressed", pill(fill.darkened(0.12), Color(0, 0, 0, 0) if primary else GOLD))
	b.add_theme_stylebox_override("disabled", pill(Color(1, 1, 1, 0.05)))
	b.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	for key in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_hover_pressed_color"]:
		b.add_theme_color_override(key, ink)
	b.add_theme_color_override("font_disabled_color", INK_FAINT)
	b.custom_minimum_size = Vector2(0, 56)
	return b


## The theme every legacy dialog and window inherits, so nothing in the app
## falls back to Godot's default grey look.
static func build_theme(text_scale := 1.0) -> Theme:
	var t := Theme.new()
	t.default_font = font("Regular")
	t.default_font_size = int(18 * text_scale)
	t.set_font("font", "Button", font("Medium"))
	var normal := pill(Color(1, 1, 1, 0.08), GLASS_EDGE, 16)
	var hot := pill(Color(1, 1, 1, 0.14), GOLD, 16)
	for state in ["normal", "disabled"]:
		t.set_stylebox(state, "Button", normal)
	for state in ["hover", "pressed"]:
		t.set_stylebox(state, "Button", hot)
	t.set_stylebox("focus", "Button", StyleBoxEmpty.new())
	for key in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		t.set_color(key, "Button", INK)
	t.set_color("font_color", "Label", INK)
	t.set_color("default_color", "RichTextLabel", INK)
	t.set_font("normal_font", "RichTextLabel", font("Regular"))
	t.set_font("bold_font", "RichTextLabel", font("Bold"))
	var window_panel := panel(26, Color(0.10, 0.09, 0.082, 0.97), GLASS_EDGE, 30)
	window_panel.set_content_margin_all(26)
	t.set_stylebox("panel", "AcceptDialog", window_panel)
	t.set_stylebox("panel", "ConfirmationDialog", window_panel)
	t.set_stylebox("panel", "PopupPanel", window_panel)
	t.set_stylebox("panel", "PanelContainer", panel())
	var frame := panel(26, Color(0.10, 0.09, 0.082, 0.98), GLASS_EDGE, 30)
	frame.expand_margin_top = 44
	frame.expand_margin_left = 8
	frame.expand_margin_right = 8
	frame.expand_margin_bottom = 8
	t.set_stylebox("embedded_border", "Window", frame)
	t.set_stylebox("embedded_unfocused_border", "Window", frame)
	t.set_font("title_font", "Window", font("Bold"))
	t.set_color("title_color", "Window", GOLD)
	t.set_font_size("title_font_size", "Window", 20)
	t.set_constant("title_height", "Window", 40)
	var grabber := StyleBoxFlat.new()
	grabber.bg_color = Color(1, 1, 1, 0.22)
	grabber.set_corner_radius_all(4)
	t.set_stylebox("grabber", "VScrollBar", grabber)
	t.set_stylebox("grabber_highlight", "VScrollBar", grabber)
	t.set_stylebox("grabber_pressed", "VScrollBar", grabber)
	t.set_stylebox("scroll", "VScrollBar", StyleBoxEmpty.new())
	return t


# ---------------------------------------------------------------------------
# Icons: drawn as strokes so they stay crisp at any size and cost no assets.
# Every icon is designed on a 24 x 24 grid and scaled into `rect`.
# ---------------------------------------------------------------------------

static func draw_icon(canvas: CanvasItem, name: String, rect: Rect2, color: Color, width := 2.0) -> void:
	var s := rect.size.x / 24.0
	var o := rect.position
	var p := func(x: float, y: float) -> Vector2: return o + Vector2(x, y) * s
	var w := width * s
	match name:
		"undo":
			canvas.draw_arc(p.call(13, 13), 7.0 * s, -PI * 0.95, PI * 0.55, 24, color, w, true)
			canvas.draw_polyline(PackedVector2Array([p.call(3.5, 7.5), p.call(6.2, 12.6), p.call(10.8, 9.6)]), color, w, true)
		"hint":
			canvas.draw_arc(p.call(12, 10), 6.0 * s, PI * 0.78, PI * 2.22, 24, color, w, true)
			canvas.draw_line(p.call(9.2, 15.2), p.call(9.2, 17.4), color, w, true)
			canvas.draw_line(p.call(14.8, 15.2), p.call(14.8, 17.4), color, w, true)
			canvas.draw_line(p.call(9.2, 17.6), p.call(14.8, 17.6), color, w, true)
			canvas.draw_line(p.call(10.2, 20.6), p.call(13.8, 20.6), color, w, true)
		"menu":
			for y in [7.0, 12.0, 17.0]:
				canvas.draw_line(p.call(5, y), p.call(19, y), color, w, true)
		"view", "camera":
			canvas.draw_arc(p.call(12, 12), 7.5 * s, -PI * 0.15, PI * 1.05, 24, color, w, true)
			canvas.draw_arc(p.call(12, 12), 7.5 * s, PI * 0.85, PI * 2.05, 24, color, w, true)
			canvas.draw_polyline(PackedVector2Array([p.call(16.6, 3.8), p.call(19.4, 6.6), p.call(16.0, 8.2)]), color, w, true)
			canvas.draw_circle(p.call(12, 12), 2.2 * s, color)
		"moves":
			for y in [7.0, 12.0, 17.0]:
				canvas.draw_circle(p.call(5.5, y), 1.3 * s, color)
				canvas.draw_line(p.call(9, y), p.call(19, y), color, w, true)
		"flag":
			canvas.draw_line(p.call(6, 3.5), p.call(6, 21), color, w, true)
			canvas.draw_polyline(PackedVector2Array([p.call(6, 4.5), p.call(18.5, 4.5), p.call(15.5, 9), p.call(18.5, 13.5), p.call(6, 13.5)]), color, w, true)
		"gear":
			canvas.draw_arc(p.call(12, 12), 3.2 * s, 0, TAU, 20, color, w, true)
			canvas.draw_arc(p.call(12, 12), 7.2 * s, 0, TAU, 32, color, w, true)
			for i in 8:
				var a := TAU * i / 8.0
				canvas.draw_line(p.call(12, 12) + Vector2(cos(a), sin(a)) * 7.2 * s, p.call(12, 12) + Vector2(cos(a), sin(a)) * 9.6 * s, color, w * 1.25, true)
		"home":
			canvas.draw_polyline(PackedVector2Array([p.call(3.5, 11.5), p.call(12, 4), p.call(20.5, 11.5)]), color, w, true)
			canvas.draw_polyline(PackedVector2Array([p.call(6, 10), p.call(6, 20), p.call(18, 20), p.call(18, 10)]), color, w, true)
		"close":
			canvas.draw_line(p.call(6, 6), p.call(18, 18), color, w, true)
			canvas.draw_line(p.call(18, 6), p.call(6, 18), color, w, true)
		"back":
			canvas.draw_polyline(PackedVector2Array([p.call(15, 5), p.call(8, 12), p.call(15, 19)]), color, w, true)
		"play":
			canvas.draw_colored_polygon(PackedVector2Array([p.call(8, 5), p.call(19, 12), p.call(8, 19)]), color)
		"analysis":
			canvas.draw_polyline(PackedVector2Array([p.call(3.5, 17), p.call(8.5, 11), p.call(12.5, 14), p.call(19.5, 6)]), color, w, true)
			canvas.draw_line(p.call(3.5, 20.5), p.call(20.5, 20.5), color, w, true)
		"sound":
			canvas.draw_colored_polygon(PackedVector2Array([p.call(4, 9), p.call(8, 9), p.call(13, 5), p.call(13, 19), p.call(8, 15), p.call(4, 15)]), color)
			canvas.draw_arc(p.call(13, 12), 4.5 * s, -PI * 0.3, PI * 0.3, 10, color, w, true)
			canvas.draw_arc(p.call(13, 12), 7.5 * s, -PI * 0.3, PI * 0.3, 12, color, w, true)
		"new":
			canvas.draw_line(p.call(12, 5), p.call(12, 19), color, w, true)
			canvas.draw_line(p.call(5, 12), p.call(19, 12), color, w, true)
		"crown":
			canvas.draw_polyline(PackedVector2Array([p.call(4, 18), p.call(3, 8), p.call(8.5, 12), p.call(12, 5), p.call(15.5, 12), p.call(21, 8), p.call(20, 18), p.call(4, 18)]), color, w, true)
		"person":
			canvas.draw_arc(p.call(12, 8), 3.8 * s, 0, TAU, 20, color, w, true)
			canvas.draw_arc(p.call(12, 21), 7.5 * s, PI * 1.12, PI * 1.88, 20, color, w, true)
		"chip":
			canvas.draw_rect(Rect2(p.call(7, 7), Vector2(10, 10) * s), color, false, w)
			for i in 3:
				var t := 9.0 + i * 3.0
				canvas.draw_line(p.call(t, 3.5), p.call(t, 7), color, w * 0.8, true)
				canvas.draw_line(p.call(t, 17), p.call(t, 20.5), color, w * 0.8, true)
				canvas.draw_line(p.call(3.5, t), p.call(7, t), color, w * 0.8, true)
				canvas.draw_line(p.call(17, t), p.call(20.5, t), color, w * 0.8, true)
		_:
			canvas.draw_circle(p.call(12, 12), 3.0 * s, color)


static var _art := {}


## Card pictures shipped as JPEG bytes (assets/ui/*.jpgdata), decoded on demand.
static func art(name: String) -> Texture2D:
	if _art.has(name):
		return _art[name]
	var bytes := FileAccess.get_file_as_bytes("res://assets/ui/%s.jpgdata" % name)
	var image := Image.new()
	var texture: Texture2D = null
	if not bytes.is_empty() and image.load_jpg_from_buffer(bytes) == OK:
		image.generate_mipmaps()
		texture = ImageTexture.create_from_image(image)
	else:
		var fallback := Image.create(8, 8, false, Image.FORMAT_RGB8)
		fallback.fill(Color(0.18, 0.15, 0.12))
		texture = ImageTexture.create_from_image(fallback)
	_art[name] = texture
	return texture
