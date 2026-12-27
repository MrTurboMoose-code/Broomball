class_name Touch
extends Control
## The on-screen stick and buttons on a phone. Only knows what the fingers do: Controls turns it into play, the same way as a gamepad.
## Left side: a stick that comes up under your thumb; push past the ring to sprint. Right side: buttons, whose names follow what you can do.

var main: Node3D
var words: Dictionary                    # text.json "touch"
var set_up: Dictionary                   # data/phone.json
var on := false                          # fingers are being used, not a gamepad
var stick := Vector2.ZERO                # right and down, up to 1
var sprint := false
var drag := Vector2.ZERO                 # how far the shooting finger has moved, -1..1 each way: aims inside the net
var aiming := false
var skip := false                        # touched the picture during a break
var inset := Vector4.ZERO                # camera hole and round corners: left, top, right, bottom

var _base := Vector2.ZERO
var _thumb := Vector2.ZERO
var _stick_f := -1                       # which finger
var _fingers := {}                       # finger: [button, where it came down]
var _tapped := {}                        # pressed since the game last looked, even if it's already let go
var _held := {}                          # what the game sees this tick
var _state := "none"                     # have, near or none: what the ball's doing
var _charge := {}                        # button: 0..1.25, how full
var _spots := {}
var _simple := false                     # three big buttons, and the game does the rest


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_up = JSON.parse_string(FileAccess.get_file_as_string("res://data/phone.json"))
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	resized.connect(_place)
	_place()


func _place() -> void:
	var win := Vector2(DisplayServer.window_get_size())
	if main and main.phone and win.x > 0.0 and OS.has_feature("mobile"):
		var safe := Rect2(DisplayServer.get_display_safe_area())
		var k := size.y / win.y
		inset = Vector4(maxf(safe.position.x, 0.0), maxf(safe.position.y, 0.0), maxf(win.x - safe.end.x, 0.0), maxf(win.y - safe.end.y, 0.0)) * k
	_spots.clear()
	_simple = main != null and main.opt.easy
	var round_ones: Dictionary = set_up.simple_buttons if _simple else set_up.buttons
	for id: String in round_ones:
		var b: Array = round_ones[id]
		_spots[id] = [Vector2(size.x - inset.z - b[0], size.y - inset.w - b[1]), float(b[2])]
	_spots.pause = [Vector2(size.x - inset.z - 44.0, inset.y + 44.0), 30.0]
	_spots.change = [Vector2(inset.x + 130.0, inset.y + 112.0), 0.0]
	_spots.defence = [Vector2(inset.x + 330.0, inset.y + 112.0), 0.0]
	_spots.pull = [Vector2(inset.x + 116.0, inset.y + 178.0), 0.0]
	_spots.new = [Vector2(size.x - inset.z - 170.0, inset.y + 44.0), 0.0]
	_spots.high = [Vector2(size.x - inset.z - 330.0, inset.y + 44.0), 0.0]


## Wide ones are plates, the rest are round.
func _box(id: String) -> Rect2:
	var wide := Vector2(210, 60) if id == "change" else (Vector2(180, 44) if id == "defence" else Vector2(150, 48))
	return Rect2(_spots[id][0] - wide * 0.5, wide)


## A face-off to take: one button, and it says when. "" the rest of the time.
func _draw_now() -> String:
	return main.draw_state(main.my_ctrl())


func _fight() -> bool:
	return main.fights(main.my_ctrl())


func _shown(id: String) -> bool:
	if _spots[id][1] > 0.0 and id != "shoot" and id != "pause" and _draw_now() != "":
		return false
	if _fight():
		return id in ["shoot", "pass", "flip", "pause"]
	var game: bool = main.mode == "game"
	match id:
		"side": return _state != "none"
		"change", "defence": return game
		"pull": return game and _pull_time()
		"new": return not game or main.lab.on != ""
		"high": return not game
	return true


## Near the end and behind: that's when you'd want the goalie off. And whenever the goalie's off, to get them back.
func _pull_time() -> bool:
	var g: Match = main.sim.m
	var mine: int = main._my_team()
	return main.sim.goalies[mine].off != Goalie.IN or g.half >= 2 and g.clock < 180.0 and g.score[mine] < g.score[1 - mine]


func _what(at: Vector2) -> String:
	for id: String in _spots:
		if not _shown(id):
			continue
		if _spots[id][1] <= 0.0:
			if _box(id).grow(8).has_point(at):
				return id
		elif at.distance_to(_spots[id][0]) < _spots[id][1] + 10.0:
			return id
	return ""


## What a button does depends on the ball. It's settled when the finger comes down, so it can't change under your thumb.
func _means(id: String) -> String:
	if _fight():
		return {"pass": "duck", "flip": "dodge"}.get(id, id)
	match id:
		"low": return "shield" if _state == "have" else "dive"
		"side": return "side" if _state == "have" else "switch"
		"flip": return "dive" if _simple and _state == "none" else "flip"
	return id


func let_go() -> void:
	_fingers.clear()
	_tapped.clear()
	_held.clear()
	_stick_f = -1
	stick = Vector2.ZERO
	sprint = false
	aiming = false
	skip = false


func playing() -> bool:
	return on and main.sim != null and main.scene == null and main.mode in ["game", "practice"] and not main.menu.visible and not main.hud.pause.visible and not main.hud.over()


func _input(e: InputEvent) -> void:
	if e is InputEventJoypadButton or e is InputEventJoypadMotion and absf(e.axis_value) > 0.5:
		if on:
			on = false
			let_go()
		return
	if not (e is InputEventScreenTouch or e is InputEventScreenDrag):
		return
	on = true
	if not playing():
		return
	if e is InputEventScreenTouch:
		if e.pressed:
			_down(e.index, e.position)
		else:
			_up(e.index)
	else:
		_moved(e.index, e.position)
	get_viewport().set_input_as_handled()


func _down(f: int, at: Vector2) -> void:
	if main.replay_on():                             # only its own button stops a replay
		if main.hud.on_skip(at):
			main.skip_replay()
		return
	if main.sim.dead_t > 0.0:
		skip = true
	var id := _what(at)
	if id == "" and at.x > size.x * 0.5 and (_draw_now() != "" or _fight()):      # a face-off: anywhere on that side is the button
		id = "shoot"
	if id == "pause":
		let_go()
		main.pause_game()
	elif id != "":
		var does := _means(id)
		_fingers[f] = [does, at]
		_tapped[does] = true
		if does == "shoot":
			drag = Vector2.ZERO
			aiming = false
	elif at.x < size.x * float(set_up.stick.area) and _stick_f < 0:
		_stick_f = f
		var r: float = set_up.stick.radius
		_base = Vector2(clampf(at.x, inset.x + r + 14.0, size.x), clampf(at.y, r + 14.0, size.y - r - 14.0))
		_thumb = at
		_bend()


func _up(f: int) -> void:
	if f == _stick_f:
		_stick_f = -1
		stick = Vector2.ZERO
		sprint = false
	_fingers.erase(f)


func _moved(f: int, at: Vector2) -> void:
	if f == _stick_f:
		_thumb = at
		_bend()
	elif _fingers.has(f) and _fingers[f][0] == "shoot":
		var d: Vector2 = (at - _fingers[f][1]) / float(set_up.aim_drag)
		if d.length() > 0.25:
			aiming = true
		drag = d.clampf(-1.0, 1.0)


func _bend() -> void:
	var r: float = set_up.stick.radius
	var d := _thumb - _base
	var far := d.length() / r
	var most := float(set_up.stick.sprint) + 0.35
	if far > most:                                   # the stick comes along, so turning round is always quick
		_base = _thumb - d / far * most
		d = _thumb - _base
		far = most
	sprint = far > float(set_up.stick.sprint) - (0.2 if sprint else 0.0)
	stick = Vector2.ZERO if far < 0.16 else d.normalized() * clampf((far - 0.1) / 0.75, 0.0, 1.0)


## Once a tick, before the buttons are read. A quick tap between two ticks still counts for one.
func look(state: String) -> void:
	_state = state
	_held.clear()
	for f: int in _fingers:
		_held[_fingers[f][0]] = true
	for id: String in _tapped:
		_held[id] = true
	_tapped.clear()


func is_down(id: String) -> bool:
	return _held.has(id)


## For the ring round a button that's being held.
func fill(id: String, much: float) -> void:
	_charge[id] = much


func _process(_dt: float) -> void:
	visible = playing()
	if main.opt.easy != _simple:
		_place()
	if visible:
		queue_redraw()
	elif not _fingers.is_empty() or _stick_f >= 0:
		let_go()


func _draw() -> void:
	if main._replay >= 0.0:
		return
	var f := Style.font("bold")
	var r: float = set_up.stick.radius
	var idle := _stick_f < 0
	var c := Vector2(inset.x + set_up.stick.rest[0], size.y - inset.w - set_up.stick.rest[1]) if idle else _base
	var dim := 0.45 if idle else 1.0
	draw_circle(c, r, Color(Style.INK, 0.30 * dim))
	draw_arc(c, r, 0, TAU, 48, Color(1, 1, 1, 0.55 * dim), 3.0, true)
	draw_arc(c, r * float(set_up.stick.sprint), 0, TAU, 56, Color(Style.HOT, 0.95) if sprint else Color(1, 1, 1, 0.20 * dim), 5.0 if sprint else 2.0, true)
	var knob := c + (Vector2.ZERO if idle else (_thumb - _base).limit_length(r * float(set_up.stick.sprint)))
	draw_circle(knob, 32.0, Color(Style.HOT if sprint else Color.WHITE, 0.75 * dim))
	for id: String in _spots:
		if not _shown(id):
			continue
		if id == "kick" and aiming and _busy("shoot"):       # the picture of the net goes there
			continue
		if id == "pause":
			var p: Vector2 = _spots.pause[0]
			draw_circle(p, 27.0, Style.PANEL)
			for s: float in [-6.0, 6.0]:
				draw_rect(Rect2(p + Vector2(s - 3.5, -10), Vector2(7, 20)), Style.PAPER)
		elif _spots[id][1] > 0.0:
			_round(id, f)
		elif id == "change":                        # the lines are drawn there already; it only lights up when it's time
			pass
		else:
			var b := _box(id)
			draw_style_box(Style.plate(Style.HOT if _busy(id) else Style.PANEL, 0.12), b)
			var g: Match = main.sim.m
			var say: String = words[id] if id != "defence" else (main.text.defence_row as String).format({"how": (main.text.defences["house" if g.shorthanded(main.sim, main._my_team()) else g.defence(main._my_team())] as String).to_upper()})
			if id == "new" and main.lab.on != "":
				say = main.lab.set_up.again_short
			if id == "pull" and main.sim.goalies[main._my_team()].off != Goalie.IN:
				say = words.pull_back
			draw_string(f, b.position + Vector2(0, 31), say, HORIZONTAL_ALIGNMENT_CENTER, b.size.x, 20, Style.PAPER)


func _busy(does: String) -> bool:
	return _fingers.values().any(func(v: Array) -> bool: return v[0] == does)


func _round(id: String, f: Font) -> void:
	var p: Vector2 = _spots[id][0]
	var r: float = _spots[id][1]
	var does := _means(id)
	var down := _busy(does)
	var how := _draw_now()
	if how != "":                                    # the ball over the broom, and then it drops
		var lit: Color = main.DRAW_COLOURS[how]
		r *= 1.12
		if how == "now":
			draw_circle(p, r + 16.0, Color(lit, 0.30))
		draw_circle(p, r, Color(lit.darkened(0.25), 0.85) if how != "wait" else Color(Style.INK, 0.62))
		draw_arc(p, r, 0, TAU, 48, Color(lit, 1.0) if how == "wait" else Color.WHITE, 5.0, true)
		draw_line(p + Vector2(r * 0.42, -r * 0.55), p + Vector2(r * 0.02, r * 0.30), Color.WHITE, 6.0, true)
		draw_colored_polygon(PackedVector2Array([p + Vector2(r * 0.10, r * 0.24), p + Vector2(-r * 0.06, r * 0.18), p + Vector2(-r * 0.36, r * 0.50), p + Vector2(-r * 0.06, r * 0.62)]), Color.WHITE)
		draw_circle(p + Vector2(-r * 0.42, -r * 0.42 if how == "wait" else r * 0.30), r * 0.17, Style.HOT)
		return
	draw_circle(p, r, Color(Style.HOT.darkened(0.15), 0.80) if down else Color(Style.INK, 0.52))
	draw_arc(p, r, 0, TAU, 48, Color(1, 1, 1, 0.75 if down else 0.45), 3.0, true)
	var much: float = _charge.get(id, 0.0)
	if down and much > 0.02:
		draw_arc(p, r + 7.0, -PI * 0.5, -PI * 0.5 + TAU * minf(much, 1.0), 48, Color(0.95, 0.15, 0.12) if much > 1.0 else Style.PAPER, 6.0, true)
	var say: String = words.fight[id] if _fight() else (words[_state][id] if does != "dive" else words.none.low)
	if id == "shoot" and _state == "none" and main.sim.contact == "none" and not _fight():
		say = words.none.flip                        # nobody to hit: it goes for the ball
	var px := int(r * (0.42 if say.length() < 6 else 0.36))
	draw_string(f, p + Vector2(-r, px * 0.36), say, HORIZONTAL_ALIGNMENT_CENTER, r * 2.0, px, Color.WHITE)
	if id == "shoot" and down and aiming:            # where in the net
		var net := Rect2(p + Vector2(-52, -r - 78), Vector2(104, 60))
		draw_rect(net, Color(Style.INK, 0.7))
		draw_rect(net, Color(0.95, 0.2, 0.15), false, 4.0)
		draw_circle(net.get_center() + drag * net.size * 0.42, 7.0, Style.HOT)
