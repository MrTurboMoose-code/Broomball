class_name LocalCrests
extends RefCounted
## The crests of the local clubs: pictures in assets/crests, cleaned up from photos of their jerseys by tools/crests.py. Two clubs only have letters going down
## across the chest: those are written here. Same as the other signs in logo.gd: a = light, b = dark. under: the letters.

const FONT := "res://assets/fonts/Graduate-Regular.ttf"
const WHOSE := {16: "stc", 17: "ode", 18: "est", 20: "ten", 21: "ngt", 22: "rmr", 23: "hay", 24: "gld", 25: "mcc", 26: "man", 27: "gln"}
const HALF := 166.0

static var _pics := {}      # kept: a drawing only remembers a picture as long as somebody holds on to it


static func paint(on: CanvasItem, at: Vector2, k: float, g: Dictionary) -> void:
	if int(g.sign) == 19:
		_stairs(on, at, k, g.get("under", ""), Color(g.a as String), Color(g.b as String))
	elif WHOSE.has(int(g.sign)):
		on.draw_set_transform(Vector2.ZERO)
		var id: String = WHOSE[int(g.sign)]
		if not _pics.has(id):
			_pics[id] = load("res://assets/crests/%s.png" % id)
		on.draw_texture_rect(_pics[id] as Texture2D, Rect2(at - Vector2(HALF, HALF) * k, Vector2(HALF, HALF) * 2.0 * k), false)
	on.draw_set_transform(Vector2.ZERO)


static func _letter(on: CanvasItem, at: Vector2, turn: float, what: String, px: int, ink: Color, edge: Color, wide: int) -> void:
	var f: Font = load(FONT)
	var size := f.get_string_size(what, HORIZONTAL_ALIGNMENT_LEFT, -1, px)
	var from := Vector2(-size.x * 0.5, (f.get_ascent(px) - f.get_descent(px)) * 0.5)
	on.draw_set_transform(at, turn, Vector2.ONE)
	if wide > 0:
		on.draw_string_outline(f, from, what, HORIZONTAL_ALIGNMENT_LEFT, -1, px, wide, edge)
	on.draw_string(f, from, what, HORIZONTAL_ALIGNMENT_LEFT, -1, px, ink)


## One letter lower than the last, across the whole chest.
static func _stairs(on: CanvasItem, at: Vector2, k: float, what: String, a: Color, b: Color) -> void:
	var n := maxi(what.length(), 1)
	var px := maxi(roundi(minf(92.0, 480.0 / n) * k), 1)
	for i in what.length():
		var t := (i - (n - 1) * 0.5) / maxf(n - 1, 1.0)
		_letter(on, at + Vector2(t * 262.0, t * 176.0) * k, 0.0, what[i], px, b, a, maxi(roundi(14 * k), 1))
