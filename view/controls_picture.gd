class_name ControlsPicture
extends Control
## The controls as a picture on the pause screen: what you're holding, and from every button a line to what it does.
## What the three pictures share. The words are in data/text.json: pad_picture, keys_picture, touch_picture and simple_picture.

const ROW := 21.0
const FONT := 18
const LINE := Color(0.68, 0.73, 0.82, 0.55)
const SHELL := Color(0.13, 0.17, 0.25)
const RIM := Color(0.42, 0.50, 0.64)
const KNOB := Color(0.05, 0.07, 0.11)

var words: Array = []                              # [button, [[arrows, what, with or without the ball]]]
var boxes: Array[Rect2] = []                       # where the words are, for the test
var mid := Vector2.ZERO                            # everything counts from here


func _init(what: Array, big: Vector2, from: Vector2) -> void:
	words = what
	mid = from
	custom_minimum_size = big
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _draw() -> void:
	boxes.clear()
	draw_set_transform(mid)
	_thing()
	for w: Array in words:
		_label(w[0], w[1])


## The gamepad, the keyboard or the phone.
func _thing() -> void:
	pass


## Where the line of this one starts and bends, and last where its words are. Second: which side of that the words go, -1 left, 1 right, 0 in the middle.
func _way(_id: String) -> Array:
	return [PackedVector2Array(), 1]


func _shape(points: PackedVector2Array, fill: Color, rim: Color, wide := 2.0) -> void:
	draw_colored_polygon(points, fill)
	var all := points.duplicate()
	all.append(points[0])
	draw_polyline(all, rim, wide, true)


func _plate(r: Rect2, fill: Color, rim: Color, round := 5, wide := 2) -> void:
	var b := StyleBoxFlat.new()
	b.bg_color = fill
	b.border_color = rim
	b.set_border_width_all(wide)
	b.set_corner_radius_all(round)
	b.anti_aliasing_size = 0.6
	draw_style_box(b, r)


func _write(at: Vector2, what: String, px: int, c: Color) -> void:
	draw_string(Style.font("bold"), at + Vector2(-60, px * 0.36), what, HORIZONTAL_ALIGNMENT_CENTER, 120, px, c)


## Little arrows: which way the stick goes.
func _arrows(ways: String, at: Vector2, c: Color) -> void:
	for k in ways.length():
		var way: Vector2 = {"u": Vector2.UP, "d": Vector2.DOWN, "l": Vector2.LEFT, "r": Vector2.RIGHT}[ways[k]]
		var m := at + Vector2(k * 17.0 + 7.0, 0)
		var out := way.orthogonal()
		draw_line(m - way * 7.0, m + way * 2.0, c, 2.4, true)
		draw_colored_polygon(PackedVector2Array([m + way * 8.0, m + way * 1.0 + out * 5.0, m + way * 1.0 - out * 5.0]), c)


func _label(id: String, rows: Array) -> void:
	var way := _way(id)
	var line: PackedVector2Array = way[0]
	var side: int = way[1]
	var to := line[-1]
	var f := Style.font("medium")
	if line.size() > 1:
		draw_polyline(line, LINE, 1.5, true)
		draw_circle(line[0], 3.0, Style.PAPER, true, -1.0, true)
	for k in rows.size():
		var row: Array = rows[k]
		var c := Style.HOT if row[2] == "without" else Style.PAPER
		var lead := (row[0] as String).length() * 17.0 + (5.0 if row[0] != "" else 0.0)
		var w := f.get_string_size(row[1], HORIZONTAL_ALIGNMENT_LEFT, -1, FONT).x
		var y := to.y + (k - (rows.size() - 1) * 0.5) * ROW
		if line.size() > 1 and absf(line[-2].x - to.x) < 1.0:      # the line comes from above or below: the words end or start at it
			y = to.y + (-(rows.size() - k) + 0.4 if line[-2].y > to.y else k + 0.6) * ROW
		var at := Vector2(to.x + 8.0 if side > 0 else (to.x - 8.0 - w - lead if side < 0 else to.x - (w + lead) * 0.5), y)
		_arrows(row[0], at, c)
		draw_string(f, at + Vector2(lead, FONT * 0.36), row[1], HORIZONTAL_ALIGNMENT_LEFT, -1, FONT, c)
		boxes.append(Rect2(mid + at + Vector2(0, -ROW * 0.5), Vector2(lead + w, ROW)))
