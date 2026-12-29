class_name KeysPicture
extends ControlsPicture
## The left half of a keyboard, L beside it, and a mouse. Lines run between the rows of keys, so they never go over one.

const KEY := 36.0
const STEP := Vector2(40, 48)
const ROWS := [[["ESC", 44]], [["TAB", 50], ["Q", 36], ["W", 36], ["E", 36], ["R", 36], ["T", 36]], [["CAPS", 60], ["A", 36], ["S", 36], ["D", 36], ["F", 36], ["G", 36]],
	[["SHIFT", 80], ["Z", 36], ["X", 36], ["C", 36], ["V", 36]], [["CTRL", 50], ["", 36], ["ALT", 36], ["SPACE", 176]]]
const L_AT := 292.0
const LEFT := -20.0                                # where the words start on both sides
const RIGHT := 350.0
const MOUSE := Rect2(552, 58, 88, 138)

# [from which part of the key, the gap between rows it runs through, how high the words are, side]. No gap: straight out
const WAYS := {
	"ESC": ["l", null, 18.0, -1], "Q": ["t", 42.0, 44.0, -1], "SHIFT": ["l", null, 156.0, -1], "X": ["b", 186.0, 184.0, -1], "CTRL": ["l", null, 212.0, -1],
	"E": ["t", 42.0, 42.0, 1], "F": ["t", 90.0, 84.0, 1], "L": ["r", null, 110.0, 1], "G": ["b", 138.0, 135.0, 1], "V": ["r", null, 160.0, 1], "C": ["b", 186.0, 185.0, 1], "SPACE": ["r", null, 217.0, 1]}

var _keys := {}                                    # name: where


func _init(what: Array) -> void:
	super(what, Vector2(900, 306), Vector2(172, 62))
	for y in ROWS.size():
		var x := 0.0
		for k: Array in ROWS[y]:
			if k[0] != "":
				_keys[k[0]] = Rect2(x, y * STEP.y, k[1], KEY)
			x += float(k[1]) + STEP.x - KEY
	_keys.L = Rect2(L_AT, 2 * STEP.y, KEY, KEY)


func _thing() -> void:
	var used := words.map(func(w: Array) -> String: return w[0])
	for k: String in _keys:
		var move := k in ["W", "A", "S", "D"]
		var on := move or k in used
		var r: Rect2 = _keys[k]
		_plate(r, Color(0.20, 0.30, 0.48) if move else (SHELL.lightened(0.08) if on else Color(SHELL, 0.45)), RIM if on else Color(RIM, 0.25))
		_write(r.get_center(), k, 18 if k.length() == 1 else 13, Style.PAPER if on else Color(Style.DIM, 0.35))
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
	var w: Array = WAYS[id]
	var r: Rect2 = _keys[id]
	var out := LEFT if w[3] < 0 else RIGHT
	var near := out - 14.0 * float(w[3])
	if w[1] == null:
		var from := Vector2(r.position.x if w[0] == "l" else r.end.x, r.get_center().y)
		return [PackedVector2Array([from, Vector2(near, from.y), Vector2(out, w[2])]), w[3]]
	var from := Vector2(r.get_center().x, r.position.y if w[0] == "t" else r.end.y)
	return [PackedVector2Array([from, Vector2(from.x, w[1]), Vector2(near, w[1]), Vector2(out, w[2])]), w[3]]
