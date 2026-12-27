class_name Logo
extends Control
## A team crest: a badge shape, a sign on it, and the team's letters if wanted. Drawn from {badge, sign, letters, a, b, c}.
## Or somebody's own picture instead of the sign (see picture.gd).
## a = the sign, b = the badge, c = the small extra colour. Used on jerseys, in menus and in the team creator.

const R := 158.0                       # everything is drawn in a circle this big, then scaled
const BADGES := 8
const SIGNS := 28

var logo := {}
var short := ""
var _word: Label


func show_logo(what: Dictionary, letters: String) -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	logo = what
	short = letters
	_letter()
	queue_redraw()


## The team's letters sit on top as a label of their own.
func _letter() -> void:
	if _word == null:
		_word = Label.new()
		_word.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_word.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		_word.add_theme_font_override("font", load("res://assets/fonts/Graduate-Regular.ttf"))
		add_child(_word)
		resized.connect(_letter)
	_word.visible = not logo.is_empty() and logo.letters and short != "" and not has_pic(logo)
	if not _word.visible:
		return
	var k := minf(size.x, size.y) / (R * 2.0)
	var a := Color(logo.a as String)
	var b := Color(logo.b as String)
	_word.text = short
	_word.add_theme_font_size_override("font_size", maxi(roundi((96 if short.length() > 2 else 116) * k), 1))
	_word.add_theme_constant_override("outline_size", maxi(roundi(30 * k), 1))
	_word.add_theme_color_override("font_color", a if absf(a.get_luminance() - b.get_luminance()) > 0.12 else Style.on(b))
	_word.add_theme_color_override("font_outline_color", b)
	_word.size = size
	_word.position = Vector2(0, -26.0 * k if int(logo.badge) == 5 else 0.0)


func _draw() -> void:
	if logo.is_empty():
		return
	var k := minf(size.x, size.y) / (R * 2.0)
	paint(self, size * 0.5, k, logo)


static func has_pic(g: Dictionary) -> bool:
	return g.get("pic", "") != "" and Picture.texture(g) != null


## Something short that's different for every logo.
static func key(g: Dictionary) -> String:
	var rest := g.duplicate()
	rest.erase("pic")
	return str(rest) + (Picture.key(g) if g.has("pic") else "")


static func paint(on: CanvasItem, at: Vector2, k: float, g: Dictionary) -> void:
	var a := Color(g.a as String)
	var b := Color(g.b as String)
	var c := Color(g.c as String)
	on.draw_set_transform(at, 0.0, Vector2(k, k))
	var shape := _badge(int(g.badge))
	if not shape.is_empty():
		on.draw_colored_polygon(shape, b)
		on.draw_colored_polygon(_grow(shape, 0.93), a)
		on.draw_colored_polygon(_grow(shape, 0.84), b)
	var s: float = [0.74, 0.70, 0.60, 0.72, 0.72, 0.52, 0.76, 0.98][int(g.badge)]      # how much room each shape leaves
	if has_pic(g):
		var t := Picture.texture(g)
		var room := t.get_size() * (R * 2.0 * minf(s * 1.02, 1.0) / maxf(t.get_size().x, t.get_size().y))
		on.draw_texture_rect(t, Rect2(-room * 0.5 + Vector2(0, -18 if int(g.badge) in [1, 5] else 0), room), false)
		on.draw_set_transform(Vector2.ZERO)
		return
	var lift := Vector2(0, -26 if int(g.badge) == 5 else 0)
	if int(g.sign) >= 16:
		LocalCrests.paint(on, at + lift * k, k * s, g)
	else:
		_sign(on, int(g.sign), at + lift * k, k, s, a, c, b)
	on.draw_set_transform(Vector2.ZERO)


static func _grow(p: PackedVector2Array, k: float) -> PackedVector2Array:
	var out := PackedVector2Array()
	for v in p:
		out.append(v * k)
	return out


static func _ring(n: int, r: float, turn := 0.0, r2 := -1.0) -> PackedVector2Array:
	var out := PackedVector2Array()
	for i in n:
		out.append(Vector2.from_angle(TAU * i / n + turn) * (r if r2 < 0.0 or i % 2 == 0 else r2))
	return out


static func _badge(k: int) -> PackedVector2Array:
	match k:
		0: return _ring(64, R)
		1:                                       # shield
			var p := PackedVector2Array([Vector2(-130, -140), Vector2(-60, -128), Vector2(0, -152), Vector2(60, -128), Vector2(130, -140)])
			for i in 13:
				var t := i / 12.0
				p.append(Vector2(130, -60).bezier_interpolate(Vector2(134, 60), Vector2(70, 120), Vector2(0, 158), t))
			for i in range(1, 13):
				var t := i / 12.0
				p.append(Vector2(0, 158).bezier_interpolate(Vector2(-70, 120), Vector2(-134, 60), Vector2(-130, -60), t))
			return p
		2: return PackedVector2Array([Vector2(0, -R), Vector2(R, 0), Vector2(0, R), Vector2(-R, 0)])
		3: return _ring(6, R, PI / 6.0)
		4: return _ring(16, R, PI / 16.0, R * 0.86)      # cog
		5: return PackedVector2Array([Vector2(-150, -118), Vector2(150, -118), Vector2(118, 0), Vector2(0, 156), Vector2(-118, 0)])
		6: return PackedVector2Array([Vector2(-132, -112), Vector2(-112, -132), Vector2(112, -132), Vector2(132, -112), Vector2(132, 112), Vector2(112, 132), Vector2(-112, 132), Vector2(-132, 112)])
	return PackedVector2Array()                      # 7: no badge


## a = main colour, c = extra colour, b = what's behind.
static func _sign(on: CanvasItem, k: int, at: Vector2, z: float, s: float, a: Color, c: Color, b: Color) -> void:
	var spin := func(turn: float, off := Vector2.ZERO) -> void:
		on.draw_set_transform(at + off * z * s, turn, Vector2(z, z) * s)
	spin.call(0.0)
	match k:
		0:                                           # crossed brooms
			for d: float in [-1.0, 1.0]:
				spin.call(d * 0.75)
				on.draw_rect(Rect2(-8, -150, 16, 220), a)
				on.draw_colored_polygon(PackedVector2Array([Vector2(-13, 62), Vector2(13, 62), Vector2(44, 118), Vector2(36, 146), Vector2(-36, 146), Vector2(-44, 118)]), c)
		1: on.draw_colored_polygon(_ring(10, 150, -PI / 2.0, 62), c)
		2:                                           # snowflake
			for i in 6:
				spin.call(TAU * i / 6.0)
				on.draw_rect(Rect2(-7, -148, 14, 148), a)
				for d: float in [-1.0, 1.0]:
					on.draw_line(Vector2(0, -78), Vector2(d * 38, -116), a, 12, true)
					on.draw_line(Vector2(0, -44), Vector2(d * 24, -68), a, 10, true)
		3:                                           # wheat
			for d: float in [-0.42, 0.0, 0.42]:
				spin.call(d, Vector2(0, 20))
				on.draw_line(Vector2(0, 122), Vector2(0, -100), c, 9, true)
				for i in 6:
					for e: float in [-1.0, 1.0]:
						var y := -120.0 + i * 26.0
						on.draw_colored_polygon(PackedVector2Array([Vector2(0, y + 24), Vector2(e * 20, y + 8), Vector2(e * 24, y - 18), Vector2(e * 5, y)]), c)
		4: on.draw_colored_polygon(PackedVector2Array([Vector2(28, -152), Vector2(-74, 22), Vector2(-10, 22), Vector2(-34, 152), Vector2(78, -38), Vector2(12, -38), Vector2(62, -152)]), c)
		5:                                           # flame
			on.draw_colored_polygon(PackedVector2Array([Vector2(8, -156), Vector2(34, -92), Vector2(78, -50), Vector2(98, 24), Vector2(74, 98), Vector2(20, 142), Vector2(-36, 138), Vector2(-84, 92), Vector2(-98, 22), Vector2(-72, -46), Vector2(-46, -14), Vector2(-22, -76)]), c)
			on.draw_colored_polygon(PackedVector2Array([Vector2(4, -48), Vector2(30, 4), Vector2(50, 54), Vector2(26, 108), Vector2(-22, 110), Vector2(-46, 62), Vector2(-26, 22)]), a)
		6:                                           # maple leaf
			var half: Array[Vector2] = [Vector2(0, -150), Vector2(28, -96), Vector2(56, -110), Vector2(44, -36), Vector2(84, -76), Vector2(94, -54), Vector2(134, -60), Vector2(118, -16), Vector2(142, 2), Vector2(72, 60), Vector2(82, 88), Vector2(8, 76), Vector2(12, 148)]
			var p := PackedVector2Array(half)
			for i in range(half.size() - 1, 0, -1):
				p.append(Vector2(-half[i].x, half[i].y))
			on.draw_colored_polygon(p, c)
		7:                                           # paw
			on.draw_colored_polygon(PackedVector2Array([Vector2(0, -20), Vector2(46, 14), Vector2(84, 62), Vector2(74, 112), Vector2(32, 118), Vector2(0, 104), Vector2(-32, 118), Vector2(-74, 112), Vector2(-84, 62), Vector2(-46, 14)]), c)
			for t: Array in [[-104, -20, 27], [-46, -84, 31], [46, -84, 31], [104, -20, 27]]:
				on.draw_circle(Vector2(t[0], t[1]), t[2], c)
		8:                                           # bison, head on
			for e: float in [-1.0, 1.0]:
				on.draw_colored_polygon(PackedVector2Array([Vector2(e * 52, -56), Vector2(e * 108, -58), Vector2(e * 126, -122), Vector2(e * 150, -66), Vector2(e * 128, -14), Vector2(e * 62, -8)]), a)
			on.draw_colored_polygon(PackedVector2Array([Vector2(-66, -92), Vector2(0, -122), Vector2(66, -92), Vector2(82, -10), Vector2(54, 74), Vector2(34, 128), Vector2(0, 150), Vector2(-34, 128), Vector2(-54, 74), Vector2(-82, -10)]), c)
			for e: float in [-1.0, 1.0]:
				on.draw_circle(Vector2(e * 38, 4), 11, b)
				on.draw_circle(Vector2(e * 16, 112), 8, b)
		9:                                           # grain elevator
			on.draw_colored_polygon(PackedVector2Array([Vector2(-62, 140), Vector2(-62, -40), Vector2(-34, -96), Vector2(-34, -150), Vector2(34, -150), Vector2(34, -96), Vector2(62, -40), Vector2(62, 140)]), c)
			on.draw_colored_polygon(PackedVector2Array([Vector2(62, 140), Vector2(62, 30), Vector2(130, 62), Vector2(130, 140)]), c.darkened(0.25))
			on.draw_rect(Rect2(-20, 70, 40, 70), b)
			on.draw_rect(Rect2(-12, -132, 24, 24), b)
		10:                                          # sun
			for i in 12:
				spin.call(TAU * i / 12.0)
				on.draw_colored_polygon(PackedVector2Array([Vector2(-17, -88), Vector2(17, -88), Vector2(0, -152)]), c)
			spin.call(0.0)
			on.draw_circle(Vector2.ZERO, 74, c)
		11:                                          # waves
			for r in 3:
				var p := PackedVector2Array()
				for i in 41:
					var x := -140.0 + i * 7.0
					p.append(Vector2(x, -66.0 + r * 62.0 + sin(x * 0.045 + r) * 22.0))
				on.draw_polyline(p, [a, c, a][r], 26, true)
		12:                                          # crown
			on.draw_colored_polygon(PackedVector2Array([Vector2(-126, 94), Vector2(-140, -70), Vector2(-66, 6), Vector2(0, -122), Vector2(66, 6), Vector2(140, -70), Vector2(126, 94)]), c)
			on.draw_rect(Rect2(-126, 104, 252, 24), a)
		13:                                          # a ball with speed lines
			for r in 3:
				on.draw_line(Vector2(-150 + r * 22, -44 + r * 46), Vector2(-34, -44 + r * 46), a, 18, true)
			on.draw_circle(Vector2(48, 2), 92, c)
			on.draw_arc(Vector2(48, 2), 62, -1.9, -0.7, 16, c.lightened(0.45), 12, true)
		14:                                          # fox
			on.draw_colored_polygon(PackedVector2Array([Vector2(-126, -128), Vector2(-52, -66), Vector2(52, -66), Vector2(126, -128), Vector2(116, 16), Vector2(0, 142), Vector2(-116, 16)]), c)
			for e: float in [-1.0, 1.0]:
				on.draw_colored_polygon(PackedVector2Array([Vector2(e * 112, 14), Vector2(e * 26, 50), Vector2(0, 142)]), a)
				on.draw_colored_polygon(PackedVector2Array([Vector2(e * 76, -10), Vector2(e * 30, 12), Vector2(e * 62, 20)]), b)
			on.draw_circle(Vector2(0, 126), 14, b)
		15:                                          # spruce
			for r in 3:
				on.draw_colored_polygon(PackedVector2Array([Vector2(0, -152 + r * 62), Vector2(62 + r * 24, -34 + r * 62), Vector2(-62 - r * 24, -34 + r * 62)]), c if r % 2 == 0 else c.darkened(0.18))
			on.draw_rect(Rect2(-14, 90, 28, 56), a)
