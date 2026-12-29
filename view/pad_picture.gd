class_name PadPicture
extends ControlsPicture
## The gamepad (Xbox), counted from its middle.

const EDGE := 226.0                                # how far out the words on both sides start

const FACES := {"y": [Vector2(112, -62), Color(0.98, 0.78, 0.16)], "b": [Vector2(142, -32), Color(0.93, 0.27, 0.23)], "a": [Vector2(112, -2), Color(0.42, 0.80, 0.30)], "x": [Vector2(82, -32), Color(0.25, 0.58, 0.95)]}

# where each line starts on the gamepad, and how high its words are. Side: -1 left, 1 right. The two small ones in the middle go straight up
const SPOTS := {
	"lt": [Vector2(-136, -122), -1, -132.0], "lb": [Vector2(-150, -92), -1, -84.0], "ls": [Vector2(-138, -32), -1, -28.0], "down": [Vector2(-58, 52), -1, 62.0],
	"rt": [Vector2(136, -122), 1, -140.0], "rb": [Vector2(150, -92), 1, -92.0], "y": [Vector2(125, -62), 1, -54.0], "b": [Vector2(155, -32), 1, -22.0], "a": [Vector2(125, -2), 1, 20.0], "rs": [Vector2(84, 36), 1, 100.0],
	"back": [Vector2(-26, -40), 0, -174.0], "start": [Vector2(26, -40), 0, -174.0]}

func _init(what: Array) -> void:
	super(what, Vector2(860, 372), Vector2(430, 198))


func _thing() -> void:
	_shoulders()
	_shell()
	_buttons()


static func _round(points: Array, closed := true) -> PackedVector2Array:
	var out := PackedVector2Array()
	var n := points.size()
	for k in n if closed else n - 1:
		var p: Array[Vector2] = []
		for j: int in [k - 1, k, k + 1, k + 2]:
			p.append(points[posmod(j, n)] if closed else points[clampi(j, 0, n - 1)])
		for s in 10:
			out.append(p[1].cubic_interpolate(p[2], p[0], p[3], s / 10.0))
	return out


func _shoulders() -> void:
	for s: float in [-1.0, 1.0]:
		var trigger := _round([Vector2(92 * s, -96), Vector2(96 * s, -128), Vector2(116 * s, -143), Vector2(142 * s, -136), Vector2(152 * s, -98)])
		_shape(trigger, SHELL.lightened(0.05), RIM)
		_write(Vector2(121 * s, -121), "LT" if s < 0.0 else "RT", 15, Style.PAPER)
		var bumper := _round([Vector2(56 * s, -84), Vector2(66 * s, -101), Vector2(116 * s, -106), Vector2(160 * s, -92), Vector2(172 * s, -66), Vector2(110 * s, -70)])
		_shape(bumper, SHELL.lightened(0.10), RIM)
		_write(Vector2(122 * s, -92), "LB" if s < 0.0 else "RB", 15, Style.PAPER)


func _shell() -> void:
	var half := [Vector2(0, -74), Vector2(52, -78), Vector2(112, -84), Vector2(160, -70), Vector2(186, -20), Vector2(205, 58), Vector2(208, 122), Vector2(184, 150), Vector2(152, 132), Vector2(118, 92), Vector2(70, 80)]
	var all := half.duplicate()
	all.append(Vector2(0, 80))
	for k in range(half.size() - 1, 0, -1):
		all.append(half[k] * Vector2(-1, 1))
	_shape(_round(all), SHELL, RIM, 2.5)


func _stick(at: Vector2) -> void:
	draw_circle(at, 31.0, KNOB, true, -1.0, true)
	draw_arc(at, 31.0, 0, TAU, 48, RIM, 2.0, true)
	draw_circle(at, 21.0, SHELL.lightened(0.12), true, -1.0, true)
	draw_arc(at, 21.0, 0, TAU, 40, RIM, 1.5, true)


func _buttons() -> void:
	_stick(Vector2(-112, -32))
	_stick(Vector2(58, 36))
	var c := Vector2(-58, 36)
	var cross := PackedVector2Array()
	for k in 4:
		for p: Vector2 in [Vector2(-9, -9), Vector2(-9, -27), Vector2(9, -27)]:
			cross.append(c + p.rotated(k * PI * 0.5))
	draw_circle(c, 33.0, KNOB, true, -1.0, true)
	_shape(cross, SHELL.lightened(0.14), RIM, 1.5)
	draw_colored_polygon(PackedVector2Array([c + Vector2(-5, 15), c + Vector2(5, 15), c + Vector2(0, 22)]), Style.PAPER)      # down is the one that does something
	for f: String in FACES:
		var at: Vector2 = FACES[f][0]
		draw_circle(at, 14.5, KNOB, true, -1.0, true)
		draw_arc(at, 14.5, 0, TAU, 32, FACES[f][1], 2.0, true)
		_write(at, f.to_upper(), 18, FACES[f][1])
	for s: float in [-1.0, 1.0]:
		var at := Vector2(26 * s, -32)
		draw_circle(at, 9.0, KNOB, true, -1.0, true)
		draw_arc(at, 9.0, 0, TAU, 24, RIM, 1.5, true)
		if s > 0.0:                                 # three little lines, and two little windows
			for y: float in [-3.0, 0.0, 3.0]:
				draw_line(at + Vector2(-4, y), at + Vector2(4, y), Style.PAPER, 1.2, true)
		else:
			draw_rect(Rect2(at + Vector2(-4, -4), Vector2(5, 5)), Style.PAPER, false, 1.2)
			draw_rect(Rect2(at + Vector2(-1, -1), Vector2(5, 5)), Style.PAPER, false, 1.2)


func _way(id: String) -> Array:
	var from: Vector2 = SPOTS[id][0]
	var side: int = SPOTS[id][1]
	var y: float = SPOTS[id][2]
	if side == 0:                                    # straight up
		return [PackedVector2Array([from, Vector2(from.x, y + 13.0)]), signi(int(from.x))]
	return [PackedVector2Array([from, Vector2(maxf(absf(from.x) + absf(from.y - y) * 0.6, EDGE - 26.0) * side, y), Vector2(EDGE * side, y)]), side]
