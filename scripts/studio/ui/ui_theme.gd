## UITheme — the single place that defines RakanWS visual language.
##
## Built in code (not a .tres) on purpose: it is diffable, testable, and lets the
## studio scale typography from one place. See docs/strategies/STUDIO_UI_STRATEGY.md
##
## Mobile rules encoded here:
##   - minimum touch target 48 px
##   - base font 18 px, generous line spacing
##   - high-contrast panels over a dark viewport
##   - Arabic-first: Cairo font, RTL layout for Arabic strings
class_name UITheme
extends RefCounted

const FONT_REGULAR := "res://resources/fonts/Cairo-Regular.ttf"
const FONT_BOLD := "res://resources/fonts/Cairo-Bold.ttf"

const BG_DEEP := Color("#0b0d10")
const BG_PANEL := Color("#141a20")
const BG_PANEL_2 := Color("#1b232b")
const BG_RAISED := Color("#232d37")
const STROKE := Color("#2e3b47")
const TEXT := Color("#e8eef5")
const TEXT_DIM := Color("#93a3b3")
const ACCENT := Color("#f4b942")
const ACCENT_2 := Color("#4ea1f7")
const DANGER := Color("#e5533d")
const OK := Color("#5cc98d")

const TOUCH_MIN := 48
const FONT_SIZE := 18
const FONT_SIZE_SMALL := 15
const FONT_SIZE_TITLE := 22

static var _cached: Theme = null


static func get_theme() -> Theme:
	if _cached != null:
		return _cached
	_cached = _build()
	return _cached


static func font_regular() -> FontFile:
	return _load_font(FONT_REGULAR)


static func font_bold() -> FontFile:
	return _load_font(FONT_BOLD)


static func _load_font(path: String) -> FontFile:
	if ResourceLoader.exists(path):
		var f = load(path)
		if f is FontFile:
			return f
	return null


static func _build() -> Theme:
	var theme := Theme.new()
	var regular := font_regular()
	if regular != null:
		theme.default_font = regular
	theme.default_font_size = FONT_SIZE

	# --- panels
	theme.set_stylebox("panel", "PanelContainer", _panel(BG_PANEL, 12))
	theme.set_stylebox("panel", "Panel", _panel(BG_PANEL, 12))

	# --- buttons (touch friendly)
	for type in ["Button", "OptionButton", "MenuButton", "CheckButton"]:
		theme.set_stylebox("normal", type, _panel(BG_RAISED, 10, STROKE))
		theme.set_stylebox("hover", type, _panel(BG_RAISED.lightened(0.08), 10, STROKE))
		theme.set_stylebox("pressed", type, _panel(ACCENT.darkened(0.55), 10, ACCENT))
		theme.set_stylebox("disabled", type, _panel(BG_PANEL_2, 10, STROKE))
		theme.set_stylebox("focus", type, _empty_box(STROKE))
		theme.set_color("font_color", type, TEXT)
		theme.set_color("font_hover_color", type, Color.WHITE)
		theme.set_color("font_pressed_color", type, ACCENT)
		theme.set_color("font_disabled_color", type, TEXT_DIM)
		theme.set_font_size("font_size", type, FONT_SIZE)
		theme.set_constant("h_separation", type, 10)

	# --- labels
	theme.set_color("font_color", "Label", TEXT)
	theme.set_font_size("font_size", "Label", FONT_SIZE)
	theme.set_color("font_color", "RichTextLabel", TEXT)
	theme.set_font_size("normal_font_size", "RichTextLabel", FONT_SIZE)

	# --- containers spacing
	for type in ["VBoxContainer", "HBoxContainer", "GridContainer"]:
		theme.set_constant("separation", type, 10)

	theme.set_constant("margin_left", "MarginContainer", 14)
	theme.set_constant("margin_right", "MarginContainer", 14)
	theme.set_constant("margin_top", "MarginContainer", 10)
	theme.set_constant("margin_bottom", "MarginContainer", 10)

	# --- scrollbars: wide enough to grab on touch
	var grabber := _panel(TEXT_DIM, 6)
	grabber.content_margin_left = 0
	grabber.content_margin_right = 0
	theme.set_stylebox("grabber", "VScrollBar", grabber)
	theme.set_stylebox("grabber_highlight", "VScrollBar", _panel(TEXT, 6))
	theme.set_constant("minimum_grab_thickness", "VScrollBar", 24)

	# --- line edit
	theme.set_stylebox("normal", "LineEdit", _panel(BG_DEEP, 8, STROKE))
	theme.set_stylebox("focus", "LineEdit", _panel(BG_DEEP, 8, ACCENT_2))
	theme.set_color("font_color", "LineEdit", TEXT)
	theme.set_font_size("font_size", "LineEdit", FONT_SIZE)

	# --- slider (touch: thick track + a grabber the thumb can actually hit)
	var track := _panel(BG_RAISED, 4)
	track.content_margin_top = 8
	track.content_margin_bottom = 8
	theme.set_stylebox("slider", "HSlider", track)
	theme.set_stylebox("grabber_area", "HSlider", _panel(ACCENT, 4))
	theme.set_stylebox("grabber_area_highlight", "HSlider", _panel(ACCENT, 4))
	theme.set_icon("grabber", "HSlider", _knob_texture())

	return theme


static func _panel(bg: Color, radius: int, border: Color = Color(0, 0, 0, 0)) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.corner_radius_top_left = radius
	sb.corner_radius_top_right = radius
	sb.corner_radius_bottom_left = radius
	sb.corner_radius_bottom_right = radius
	if border.a > 0.0:
		sb.border_color = border
		sb.set_border_width_all(1)
	sb.content_margin_left = 14
	sb.content_margin_right = 14
	sb.content_margin_top = 12
	sb.content_margin_bottom = 12
	return sb


## A 32×32 round knob for sliders, generated once so the thumb is touch-sized.
static func _knob_texture() -> ImageTexture:
	var size := 32
	var img := Image.create_empty(size, size, false, Image.FORMAT_RGBA8)
	var c := Vector2(size / 2.0, size / 2.0)
	var r := size / 2.0 - 1.0
	for y in size:
		for x in size:
			var d := Vector2(x + 0.5, y + 0.5).distance_to(c)
			if d <= r:
				img.set_pixel(x, y, Color(1, 1, 1, 1))
			elif d <= r + 1.0:
				img.set_pixel(x, y, Color(1, 1, 1, 0.5))
			else:
				img.set_pixel(x, y, Color(0, 0, 0, 0))
	return ImageTexture.create_from_image(img)


static func _empty_box(border: Color) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0, 0, 0, 0)
	sb.border_color = border
	sb.set_border_width_all(2)
	sb.corner_radius_top_left = 10
	sb.corner_radius_top_right = 10
	sb.corner_radius_bottom_left = 10
	sb.corner_radius_bottom_right = 10
	return sb


## Convenience: a labelled button sized for touch.
static func touch_button(text: String, min_width: int = TOUCH_MIN) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(min_width, TOUCH_MIN)
	b.clip_text = false
	return b


static func heading(text: String) -> Label:
	var l := Label.new()
	l.text = text
	var f := font_bold()
	if f != null:
		l.add_theme_font_override("font", f)
	l.add_theme_font_size_override("font_size", FONT_SIZE_TITLE)
	l.add_theme_color_override("font_color", TEXT)
	return l


static func dim(text: String) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_color_override("font_color", TEXT_DIM)
	l.add_theme_font_size_override("font_size", FONT_SIZE_SMALL)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return l
