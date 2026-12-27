class_name Banner
extends Control
## The strip across the bottom for a goal, a penalty or a break, like on TV: team colour and crest, what happened, who.
## Nothing else pops up over the play.

const W := 500.0
const H := 74.0
var d := {}                              # {title, name, colour, team}
var line := Callable()                   # gives the small line, read as it's drawn so the score is right online too
var _t := 0.0
var _in := 0.0
var _crest: Logo


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_crest = Logo.new()
	_crest.size = Vector2(66, 66)
	add_child(_crest)


func show_it(title: String, who: String, team: Dictionary, colour: Color, small: Callable, seconds: float) -> void:
	d = {"title": title, "name": who, "colour": colour}
	line = small
	_t = seconds
	_in = 0.0
	_crest.visible = not team.is_empty()
	if not team.is_empty():
		_crest.show_logo(Wardrobe.team(team).logo, team.short)


func clear() -> void:
	_t = 0.0
	_in = 0.0
	queue_redraw()


func showing() -> bool:
	return _t > 0.0


func _process(dt: float) -> void:
	_t -= dt
	_in = move_toward(_in, 1.0 if _t > 0.0 else 0.0, dt * 4.0)
	visible = _in > 0.0
	if visible:
		queue_redraw()


func _draw() -> void:
	if d.is_empty() or _in <= 0.0:
		return
	var e := 1.0 - pow(1.0 - _in, 3.0)                       # quick at first, then settles
	var w := W * e
	var x := -W * 0.5
	var c: Color = d.colour
	draw_colored_polygon(_slant(x + 3, 5, w, H), Color(0, 0, 0, 0.35))
	draw_colored_polygon(_slant(x, 0, w, H), Color(Style.INK, 0.95))
	draw_colored_polygon(_slant(x, 0, minf(94.0, w), H), c)
	draw_colored_polygon(_slant(x, H, w, 5), Style.HOT)
	_crest.position = Vector2(x + 18, 4)
	_crest.modulate.a = clampf(e * 2.0 - 1.0, 0.0, 1.0)
	var a := clampf(e * 3.0 - 2.0, 0.0, 1.0)
	var big := Style.font("big")
	var tw := big.get_string_size(d.title, HORIZONTAL_ALIGNMENT_LEFT, -1, 30).x + 44.0
	draw_colored_polygon(_slant(x + 104, -34, tw * e, 34), Style.HOT)
	if a > 0.0:
		draw_string(big, Vector2(x + 126, -7), d.title, HORIZONTAL_ALIGNMENT_LEFT, -1, 30, Color(Style.INK, a))
		draw_string(Style.font("bold"), Vector2(x + 116, 38), d.name, HORIZONTAL_ALIGNMENT_LEFT, W - 130, Style.fit(Style.font("bold"), d.name, 33, W - 134.0), Color(1, 1, 1, a))
		draw_string(Style.font("medium"), Vector2(x + 114, 62), line.call() if line.is_valid() else "", HORIZONTAL_ALIGNMENT_LEFT, W - 130, 19, Color(Style.DIM, a))


func _slant(x: float, y: float, w: float, h: float) -> PackedVector2Array:
	var s := h * 0.17
	return PackedVector2Array([Vector2(x + s, y), Vector2(x + w + s, y), Vector2(x + w, y + h), Vector2(x, y + h)])
