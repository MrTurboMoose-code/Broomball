class_name KeysPicture
extends ControlsPicture
## The left half of a keyboard, whatever else you use beside it, and a mouse. Lines run between the rows of keys, so they never go over one.

const KEY := 36.0
const STEP := Vector2(40, 48)
const ROWS := [[["ESC", 44]], [["TAB", 50], ["Q", 36], ["W", 36], ["E", 36], ["R", 36], ["T", 36]], [["CAPS", 60], ["A", 36], ["S", 36], ["D", 36], ["F", 36], ["G", 36]],
	[["SHIFT", 80], ["Z", 36], ["X", 36], ["C", 36], ["V", 36]], [["CTRL", 50], ["", 36], ["ALT", 36], ["SPACE", 176]]]
const L_AT := 292.0
const LEFT := -20.0                                # where the words start on both sides
const RIGHT := 350.0
const MOUSE_AT := Rect2(552, 58, 88, 138)

# [from which part of the key, the gap between rows it runs through, how high the words are, side]. No gap: straight out
const WAYS := {
	"ESC": ["l", null, 18.0, -1], "Q": ["t", 42.0, 44.0, -1], "SHIFT": ["l", null, 156.0, -1], "X": ["b", 186.0, 184.0, -1], "CTRL": ["l", null, 212.0, -1],
	"TAB": ["l", null, 66.0, -1], "CAPS": ["l", null, 114.0, -1], "Z": ["b", 186.0, 186.0, -1], "ALT": ["b", 234.0, 234.0, -1], "R": ["t", 42.0, 46.0, 1], "T": ["t", 42.0, 48.0, 1],      # these do nothing until you say so
	"E": ["t", 42.0, 42.0, 1], "F": ["t", 90.0, 84.0, 1], "L": ["r", null, 110.0, 1], "G": ["b", 138.0, 135.0, 1], "V": ["r", null, 160.0, 1], "C": ["b", 186.0, 185.0, 1], "SPACE": ["r", null, 217.0, 1]}

var _keys := {}                                    # name: where
var _far := []                                     # the ones that aren't on this half of the keyboard: beside it, like L
var MOUSE := MOUSE_AT                              # a bit to the left when there are long words on its right
var _odd := false                                  # can't be drawn


## What everything does, with your own keys.
static func words_for(text: Dictionary) -> Array:
	var on := {}
	for w: Array in text.keys_always:
		on[w[0]] = (w[1] as Array).duplicate()
	for id: String in text.actions:
		if not Controls.keys.has(id):
			continue
		var code: int = Controls.keys[id]
		var at := "CAPS" if code == KEY_CAPSLOCK else Controls.called(code, false).to_upper()
		if code < 0:
			at = {-MOUSE_BUTTON_LEFT: "left", -MOUSE_BUTTON_RIGHT: "right"}.get(code, "mouse")
		if not on.has(at):
			on[at] = []
		for row: Array in text.actions[id].keys:
			(on[at] as Array).append([row[0], "%s: %s" % [Controls.called(code, false), row[1]] if at == "mouse" else row[1], row[2]])
	return on.keys().map(func(k: String) -> Array: return [k, on[k]])


func _init(what: Array) -> void:
	var under := 0
	for w: Array in what:
		if w[0] == "mouse":
			under = (w[1] as Array).size() - 1
		elif w[0] == "right":
			for row: Array in w[1]:
				MOUSE.position.x = minf(MOUSE.position.x, maxf(896.0 - 172.0 - 74.0 - Style.font("medium").get_string_size(row[1], HORIZONTAL_ALIGNMENT_LEFT, -1, FONT).x, 502.0))
	reach = Vector2(8, 243)
	super(what, Vector2(900, 306 + under * ROW), Vector2(172, 62))
	for y in ROWS.size():
		var x := 0.0
		for k: Array in ROWS[y]:
			if k[0] != "":
				_keys[k[0]] = Rect2(x, y * STEP.y, k[1], KEY)
			x += float(k[1]) + STEP.x - KEY
	var free := [2, 1, 0, 3]
	for w: Array in what:
		if not _keys.has(w[0]) and not w[0] in ["left", "right", "mouse"]:
			_far.append(w[0])
			if free.is_empty() or (w[0] as String).length() > 6:
				_odd = true
			else:
				_keys[w[0]] = Rect2(L_AT, int(free.pop_front()) * STEP.y, KEY if (w[0] as String).length() == 1 else KEY + 8.0, KEY)
	for id: String in ["up", "left", "down", "right"]:
		_odd = _odd or Controls.keys[id] != Controls.KEYS[id]


func fits() -> bool:
	return not _odd and super()


func _thing() -> void:
	var used := words.map(func(w: Array) -> String: return w[0])
	for k: String in _keys:
		var move := k in ["W", "A", "S", "D"]
		var on := move or k in used
		var r: Rect2 = _keys[k]
		_plate(r, Color(0.20, 0.30, 0.48) if move else (SHELL.lightened(0.08) if on else Color(SHELL, 0.45)), RIM if on else Color(RIM, 0.25))
		_write(r.get_center(), k, 18 if k.length() == 1 else (13 if k.length() < 6 or not k in _far else 11), Style.PAPER if on else Color(Style.DIM, 0.35))
	_plate(MOUSE, SHELL, RIM, 40)
	var c := MOUSE.get_center().x
	var y := MOUSE.position.y + 56.0
	draw_line(Vector2(MOUSE.position.x + 1, y), Vector2(MOUSE.end.x - 1, y), RIM, 2.0, true)
	draw_line(Vector2(c, MOUSE.position.y + 1), Vector2(c, y), RIM, 2.0, true)
	_plate(Rect2(c - 5, MOUSE.position.y + 16, 10, 24), KNOB, RIM, 5)
	var m := Vector2(c, y + 40.0)                    # moving it: four little arrows
	for w: Vector2 in [Vector2.UP, Vector2.DOWN, Vector2.LEFT, Vector2.RIGHT]:
		draw_line(m + w * 3.0, m + w * 11.0, Style.PAPER, 2.0, true)
		draw_colored_polygon(PackedVector2Array([m + w * 17.0, m + w * 10.0 + w.orthogonal() * 4.5, m + w * 10.0 - w.orthogonal() * 4.5]), Style.PAPER)


func _way(id: String) -> Array:
	var c := MOUSE.get_center().x
	match id:
		"W": return [PackedVector2Array([Vector2(_keys.W.get_center().x, STEP.y), Vector2(_keys.W.get_center().x, 24)]), 0]
		"left": return [PackedVector2Array([Vector2(c - 22, MOUSE.position.y + 26), Vector2(c - 22, 20)]), -1]
		"right": return [PackedVector2Array([Vector2(c + 22, MOUSE.position.y + 26), Vector2(c + 22, 20)]), 1]
		"mouse": return [PackedVector2Array([Vector2(c, MOUSE.end.y - 14), Vector2(c, MOUSE.end.y + 12)]), 0]
	if not _keys.has(id):
		return [PackedVector2Array([Vector2.ZERO, Vector2(RIGHT, 0)]), 1]
	var r: Rect2 = _keys[id]
	var w: Array = WAYS[id] if not id in _far or id == "L" and r.position.y == 2 * STEP.y else ["r", null, r.get_center().y, 1]
	var out := LEFT if w[3] < 0 else RIGHT
	var near := out - 14.0 * float(w[3])
	if w[1] == null:
		var from := Vector2(r.position.x if w[0] == "l" else r.end.x, r.get_center().y)
		return [PackedVector2Array([from, Vector2(near, from.y), Vector2(out, w[2])]), w[3], from.y]
	var from := Vector2(r.get_center().x, r.position.y if w[0] == "t" else r.end.y)
	var lane := _lane(id, w)
	return [PackedVector2Array([from, Vector2(from.x, lane), Vector2(near, lane), Vector2(out, w[2])]), w[3], lane]


## Lines that share a gap run beside each other, in the order that keeps them from crossing.
func _lane(id: String, w: Array) -> float:
	var same := []
	for o: Array in words:
		if WAYS.has(o[0]) and WAYS[o[0]][0] == w[0] and WAYS[o[0]][1] == w[1] and WAYS[o[0]][3] == w[3]:
			same.append(o[0])
	var way: float = float(w[3]) * (1.0 if w[0] == "t" else -1.0)      # the one with furthest to go is highest for keys below the gap, lowest for keys above it
	same.sort_custom(func(a: String, b: String) -> bool: return _keys[a].position.x * way < _keys[b].position.x * way)
	return float(w[1]) + (same.find(id) - (same.size() - 1) * 0.5) * 4.0
