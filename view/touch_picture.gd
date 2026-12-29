class_name TouchPicture
extends ControlsPicture
## A small phone with the stick and the buttons where they really are: places and sizes from data/phone.json, names from `touch` in data/text.json.

const SCREEN := Vector2(560, 268)
const K := SCREEN.y / 720.0                        # the real screen counts as 720 high

var _round := {}                                   # button: [where, how big]
var _r := 0.0
var _rest := Vector2.ZERO
var _names := {}
var _set := {}


func _init(what: Array, set_up: Dictionary, simple: bool, names: Dictionary) -> void:
	super(what, Vector2(900, 378), Vector2(172, 45))
	_set = set_up
	_names = names
	var all: Dictionary = set_up.simple_buttons if simple else set_up.buttons
	for id: String in all:
		_round[id] = [SCREEN - Vector2(all[id][0], all[id][1]) * K, float(all[id][2]) * K]
	_r = float(set_up.stick.radius) * K
	_rest = Vector2(set_up.stick.rest[0], 720.0 - float(set_up.stick.rest[1])) * K


func _thing() -> void:
	_plate(Rect2(Vector2(-14, -12), SCREEN + Vector2(28, 24)), KNOB, RIM, 26, 3)
	_plate(Rect2(Vector2.ZERO, SCREEN), Color(0.16, 0.21, 0.31), Color(RIM, 0.4), 14, 1)
	draw_circle(_rest, _r, Color(Style.INK, 0.6), true, -1.0, true)
	draw_arc(_rest, _r, 0, TAU, 40, RIM, 2.0, true)
	draw_arc(_rest, _r * float(_set.stick.sprint), 0, TAU, 48, Color(Style.PAPER, 0.35), 1.5, true)
	draw_circle(_rest, 12.0, Style.PAPER, true, -1.0, true)
	for id: String in _round:
		var at: Vector2 = _round[id][0]
		var r: float = _round[id][1]
		draw_circle(at, r, Color(Style.INK, 0.75), true, -1.0, true)
		draw_arc(at, r, 0, TAU, 40, Style.PAPER, 1.5, true)
		_write(at, _names.have[id], maxi(int(r * 0.5), 9), Style.PAPER)
	for k in 2:                                      # your lines, and how they defend
		_plate(Rect2(10, 32 + k * 11, 66, 8), Color(Style.INK, 0.8), Color(RIM, 0.6), 2, 1)
	_plate(Rect2(89, 33, 68, 17), Color(Style.INK, 0.8), Color(RIM, 0.6), 2, 1)
	_write(Vector2(123, 41.5), "DEF", 11, Style.PAPER)
	var p := Vector2(SCREEN.x - 44 * K, 44 * K)
	draw_circle(p, 10.0, Style.INK, true, -1.0, true)
	for s: float in [-3.0, 3.0]:
		draw_line(p + Vector2(s, -4), p + Vector2(s, 4), Style.PAPER, 2.5)


func _way(id: String) -> Array:
	var w := SCREEN.x
	var h := SCREEN.y
	match id:
		"change": return [PackedVector2Array([Vector2(12, 41), Vector2(-24, 41), Vector2(-32, 41)]), -1]
		"stick": return [PackedVector2Array([_rest + Vector2(-12, 0), Vector2(-24, _rest.y), Vector2(-32, _rest.y)]), -1]
		"defence": return [PackedVector2Array([Vector2(123, 34), Vector2(123, -20)]), 0]
		"pause": return [PackedVector2Array([Vector2(w - 44 * K, 44 * K - 10), Vector2(w - 44 * K, -20)]), 0]
	var at: Vector2 = _round[id][0]
	var r: float = _round[id][1]
	match id:
		"kick", "shoot":
			var y := at.y - 28.0 if id == "kick" else at.y + 4.0
			return [PackedVector2Array([at + Vector2(r, 0), Vector2(w + 24, at.y), Vector2(w + 32, y)]), 1]
		"pass": return [PackedVector2Array([at + Vector2(0, r), Vector2(at.x, h + 20)]), 0]
		"low": return [PackedVector2Array([at + Vector2(0, r), Vector2(at.x, h + 20)]), -1]
	return [PackedVector2Array([at + Vector2(-r * 0.7, -r * 0.7), at + Vector2(-r * 0.7 - 20, -r * 0.7 - 20 - (42.0 if id == "flip" else 0.0)), Vector2(at.x - r * 0.7 - 34, at.y - r * 0.7 - 20 - (42.0 if id == "flip" else 0.0))]), -1]
