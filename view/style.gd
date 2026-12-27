class_name Style
extends RefCounted
## One look for every button, label and panel.

const INK := Color(0.035, 0.05, 0.085)
const PANEL := Color(0.035, 0.05, 0.085, 0.86)
const PAPER := Color(0.95, 0.96, 0.98)
const HOT := Color(1.0, 0.42, 0.07)               # the ball's orange
const DIM := Color(0.68, 0.73, 0.82)

static var _ready := false


static func font(which := "bold") -> Font:
	return load("res://assets/fonts/BarlowCondensed-%s.ttf" % {"bold": "Bold", "medium": "Medium", "big": "ExtraBoldItalic"}[which])


static func plate(c: Color, slant := 0.0, round := 3, pad := Vector4(18, 6, 18, 6)) -> StyleBoxFlat:
	var b := StyleBoxFlat.new()
	b.bg_color = c
	b.skew = Vector2(slant, 0)
	b.set_corner_radius_all(round)
	b.content_margin_left = pad.x
	b.content_margin_top = pad.y
	b.content_margin_right = pad.z
	b.content_margin_bottom = pad.w
	b.anti_aliasing_size = 0.6
	return b


## Dress up Godot's own theme once, so everything uses it.
static func use() -> void:
	if _ready:
		return
	_ready = true
	var t := Theme.new()
	t.default_font = font("medium")
	ThemeDB.fallback_font = font("medium")
	for type: String in ["Label", "Button", "LineEdit"]:
		t.set_font("font", type, font("medium") if type == "Label" else font("bold"))
	t.set_color("font_color", "Label", PAPER)
	t.set_font_size("font_size", "Button", 22)
	t.set_font_size("font_size", "Label", 18)
	var quiet := plate(Color(0.10, 0.14, 0.22, 0.82), 0.12)
	quiet.border_width_left = 5
	quiet.border_color = Color(0.30, 0.38, 0.52)
	var over := plate(Color(0.17, 0.23, 0.34, 0.95), 0.12)
	over.border_width_left = 5
	over.border_color = HOT
	var off := plate(Color(0.10, 0.12, 0.16, 0.5), 0.12)
	t.set_stylebox("normal", "Button", quiet)
	t.set_stylebox("hover", "Button", over)
	t.set_stylebox("pressed", "Button", plate(HOT.darkened(0.2), 0.12))
	t.set_stylebox("disabled", "Button", off)
	t.set_stylebox("focus", "Button", plate(HOT, 0.12))
	t.set_color("font_color", "Button", PAPER)
	t.set_color("font_hover_color", "Button", Color.WHITE)
	t.set_color("font_focus_color", "Button", INK)
	t.set_color("font_pressed_color", "Button", INK)
	t.set_color("font_disabled_color", "Button", Color(0.5, 0.55, 0.62))
	var line := plate(Color(0.02, 0.03, 0.05, 0.9), 0.0, 3, Vector4(12, 4, 12, 4))
	line.set_border_width_all(2)
	line.border_color = Color(0.30, 0.38, 0.52)
	var on := line.duplicate()
	on.border_color = HOT
	t.set_stylebox("normal", "LineEdit", line)
	t.set_stylebox("focus", "LineEdit", on)
	ThemeDB.get_default_theme().merge_with(t)


## Black or white, whichever reads better on this colour.
static func on(c: Color) -> Color:
	return INK if c.get_luminance() > 0.38 else Color.WHITE


## The biggest size, up to this one, at which the words fit.
static func fit(f: Font, what: String, size: int, wide: float, least := 11) -> int:
	while size > least and f.get_string_size(what, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x > wide:
		size -= 1
	return size
