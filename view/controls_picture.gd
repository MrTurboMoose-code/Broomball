class_name ControlsPicture
extends Control
## The controls as a picture on the pause screen: what you're holding, and from every button a line to what it does.
## What the three pictures share. The words are in data/text.json: actions, pad_always and keys_always, and for the phone touch_picture and simple_picture.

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


var _placed: Array = []                            # [the line, [[where, arrows, how wide those are, what, colour]]]
var reach := Vector2(-1000.0, 1000.0)              # how high and how low the words on the left and the right may go


func _draw() -> void:
	if _placed.is_empty():
		plan()
	draw_set_transform(mid)
	_thing()
	var f := Style.font("medium")
	for p: Array in _placed:
		var line: PackedVector2Array = p[0]
		if line.size() > 1:
			draw_polyline(line, LINE, 1.5, true)
			draw_circle(line[0], 3.0, Style.PAPER, true, -1.0, true)
		for r: Array in p[1]:
			_arrows(r[1], r[0], r[4])
			draw_string(f, r[0] + Vector2(r[2], FONT * 0.36), r[3], HORIZONTAL_ALIGNMENT_LEFT, -1, FONT, r[4])


## Where all the words go. On the left and the right they move up or down until none is over another.
func plan() -> void:
	boxes.clear()
	_placed.clear()
	var ways := {}
	var sides := {-1: [], 1: []}
	for w: Array in words:
		var way := _way(w[0])
		ways[w[0]] = way
		var line: PackedVector2Array = way[0]
		if way[1] != 0 and absf(line[-2].x - line[-1].x) > 1.0:
			(sides[way[1]] as Array).append({"id": w[0], "y": line[-1].y, "tall": (w[1] as Array).size() * ROW, "from": way[2] if way.size() > 2 else line[-1].y})
	for s: int in sides:
		var all: Array = sides[s]
		all.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.from < b.from)
		var top := reach.x
		for a: Dictionary in all:
			a.y = maxf(a.y, top + a.tall * 0.5)
			top = a.y + a.tall * 0.5
		var low := reach.y
		for k in range(all.size() - 1, -1, -1):
			all[k].y = minf(all[k].y, low - all[k].tall * 0.5)
			low = all[k].y - all[k].tall * 0.5
			var line: PackedVector2Array = ways[all[k].id][0]      # (this is a copy)
			line[-1].y = all[k].y
			ways[all[k].id][0] = line
	for w: Array in words:
		_label(ways[w[0]], w[1])


## Is there room for all of it?
func fits() -> bool:
	plan()
	for k in boxes.size():
		if not Rect2(Vector2.ZERO, custom_minimum_size).encloses(boxes[k]):
			return false
		for j in k:
			if boxes[k].grow(-1.0).intersects(boxes[j]):
				return false
	return true


## The picture for your own keys or buttons, or null if they can't be drawn.
static func yours(text: Dictionary, pad: bool) -> ControlsPicture:
	var pic: ControlsPicture = PadPicture.new(PadPicture.words_for(text)) if pad else KeysPicture.new(KeysPicture.words_for(text))
	if pic.fits():
		return pic
	pic.free()
	return null


## The same as a list: [button, what it does].
static func list(text: Dictionary, pad: bool) -> Array:
	var out := [[text.button_names.sticks[0] if pad else Controls.filled("{up} {left} {down} {right}", false), text.actions.move.name]]
	for id: String in text.actions:
		if (Controls.pads if pad else Controls.keys).has(id):
			out.append([pad_words(id) if pad else Controls.name_of(id, false), text.actions[id].name])
		elif pad and text.actions[id].has("stick"):
			out.append([text.button_names.sticks[1], text.actions[id].name])
	return out


static func pad_words(id: String) -> String:
	return Controls.filled("{shield} + {knee}" if id == "knee" else "{%s}" % id, true)


## The gamepad, the keyboard or the phone.
func _thing() -> void:
	pass


## Where the line of this one starts and bends, and last where its words are. Second: which side of that the words go, -1 left, 1 right, 0 in the middle. Third, if it matters: how high the line comes out, so that lines stay in order.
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


func _label(way: Array, rows: Array) -> void:
	var line: PackedVector2Array = way[0]
	var side: int = way[1]
	var to := line[-1]
	var f := Style.font("medium")
	var out := []
	for k in rows.size():
		var row: Array = rows[k]
		var lead := (row[0] as String).length() * 17.0 + (5.0 if row[0] != "" else 0.0)
		var w := f.get_string_size(row[1], HORIZONTAL_ALIGNMENT_LEFT, -1, FONT).x
		var y := to.y + (k - (rows.size() - 1) * 0.5) * ROW
		if line.size() > 1 and absf(line[-2].x - to.x) < 1.0:      # the line comes from above or below: the words end or start at it
			y = to.y + (-(rows.size() - k) + 0.4 if line[-2].y > to.y else k + 0.6) * ROW
		var at := Vector2(to.x + 8.0 if side > 0 else (to.x - 8.0 - w - lead if side < 0 else to.x - (w + lead) * 0.5), y)
		out.append([at, row[0], lead, row[1], Style.HOT if row[2] == "without" else Style.PAPER])
		boxes.append(Rect2(mid + at + Vector2(0, -ROW * 0.5), Vector2(lead + w, ROW)))
	_placed.append([line, out])
