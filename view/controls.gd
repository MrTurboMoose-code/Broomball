class_name Controls
extends RefCounted
## Turns gamepad, keyboard and mouse into a SimInput.

const OVER_WAIT := 0.35          # how long a full flip can be held before it starts going too high
const OVER_TIME := 0.6

## What does what, and what people can change in Settings > Controls. Keyboard: a key's code, or a mouse button as a minus number. Gamepad: a button, or a trigger as 100 + its axis.
const KEYS := {"up": KEY_W, "left": KEY_A, "down": KEY_S, "right": KEY_D, "shoot": -MOUSE_BUTTON_LEFT, "pass": -MOUSE_BUTTON_RIGHT, "flip": KEY_SPACE, "kick": KEY_E, "knee": KEY_C, "shield": KEY_CTRL,
	"sprint": KEY_SHIFT, "dive": KEY_F, "side": KEY_Q, "swap": KEY_X, "change": KEY_L, "tactic": KEY_V, "pull": KEY_G}
const PADS := {"pass": TRIGGER + JOY_AXIS_TRIGGER_RIGHT, "flip": JOY_BUTTON_RIGHT_SHOULDER, "kick": JOY_BUTTON_A, "knee": JOY_BUTTON_X, "shield": TRIGGER + JOY_AXIS_TRIGGER_LEFT,
	"sprint": JOY_BUTTON_LEFT_SHOULDER, "dive": JOY_BUTTON_B, "swap": JOY_BUTTON_LEFT_STICK, "change": JOY_BUTTON_Y, "tactic": JOY_BUTTON_DPAD_DOWN, "pull": JOY_BUTTON_BACK}
const TRIGGER := 100
const TAKEN := [KEY_ESCAPE, KEY_TAB, KEY_F11, KEY_META, KEY_PRINT, KEY_NONE, KEY_UNKNOWN]      # the game or Windows needs these
const NOT_IN_PRACTICE := ["swap", "change", "tactic", "pull"]
static var keys := KEYS.duplicate()
static var pads := PADS.duplicate()
static var names := {}            # what the buttons are called: button_names in data/text.json


## The bottom button picks something in a menu and the right one goes back. The engine only does that for the keyboard since 4.7 (playtest, R46).
static func menu_buttons() -> void:
	for a: Array in [["ui_accept", JOY_BUTTON_A], ["ui_cancel", JOY_BUTTON_B]]:
		var e := InputEventJoypadButton.new()
		e.button_index = a[1]
		e.device = -1
		if not InputMap.action_has_event(a[0], e):
			InputMap.action_add_event(a[0], e)


## Can this be used for anything?
static func allowed(code: int, for_pad: bool) -> bool:
	if for_pad:
		return code in [TRIGGER + JOY_AXIS_TRIGGER_LEFT, TRIGGER + JOY_AXIS_TRIGGER_RIGHT] or code >= 0 and code <= JOY_BUTTON_DPAD_RIGHT and not code in [JOY_BUTTON_START, JOY_BUTTON_GUIDE]
	return -code in [MOUSE_BUTTON_LEFT, MOUSE_BUTTON_RIGHT, MOUSE_BUTTON_MIDDLE, MOUSE_BUTTON_XBUTTON1, MOUSE_BUTTON_XBUTTON2] if code < 0 else not code in TAKEN and OS.get_keycode_string(code) != ""


## Something else for this one. If that did something already, the two change places, so nothing is ever left without a button.
static func bind(id: String, code: int, for_pad: bool) -> bool:
	var all := pads if for_pad else keys
	if not all.has(id) or not allowed(code, for_pad):
		return false
	var other: Variant = all.find_key(code)
	if other != null:
		all[other] = all[id]
	all[id] = code
	return true


## Only what's different from the start, for the settings.
static func changed(for_pad: bool) -> Dictionary:
	var out := {}
	var all := pads if for_pad else keys
	var start := PADS if for_pad else KEYS
	for id: String in start:
		if all[id] != start[id]:
			out[id] = all[id]
	return out


## From the settings. The file can be edited or broken by hand: anything that can't be, and it's back to the start.
static func use(raw: Dictionary, for_pad: bool) -> void:
	var start := PADS if for_pad else KEYS
	var all := start.duplicate()
	for id: Variant in raw:
		if start.has(id) and (raw[id] is float or raw[id] is int) and allowed(int(raw[id]), for_pad):
			all[id] = int(raw[id])
	var seen := {}
	for id: String in all:
		seen[all[id]] = true
	if seen.size() < all.size():
		all = start.duplicate()
	if for_pad:
		pads = all
	else:
		keys = all


## Used for something in practice, so it can't be New Ball or one of those as well.
static func busy(code: int, for_pad: bool) -> bool:
	var id: Variant = (pads if for_pad else keys).find_key(code)
	return id != null and not id in NOT_IN_PRACTICE


static func name_of(id: String, for_pad: bool) -> String:
	return called((pads if for_pad else keys)[id], for_pad)


static func called(code: int, for_pad: bool) -> String:
	if for_pad:
		return names.pad[str(code)]
	return names.mouse[str(-code)] if code < 0 else OS.get_keycode_string(code)


## Words with buttons in them, like "{down} / {dive}".
static func filled(words: String, for_pad: bool) -> String:
	for id: String in pads if for_pad else keys:
		words = words.replace("{%s}" % id, name_of(id, for_pad))
	return words


var only := ""                    # two people on one PC: "keys" or "pad", and this one listens to nothing else
var side_on := false             # the camera is beside the rink, so up on the stick is across the ice
var had := -1                    # who they were playing a moment ago
var touch: Touch                 # a phone's stick and buttons, or null
var using_pad := false
var pad := 0
var mouse_blocked := false       # mouse is over the slider panel
var easy: Easy                  # simple controls, or null
var side_pref := 1.0             # +1 = the ball on your forehand, -1 = on your backhand
var without := 9.0               # how long they haven't had the ball (s)
var ball_at := 0.0               # how far to the right of them the ball is right now (m), 0 = not theirs

var _prev := {}
var _hold := {}
var _back := false
var _back_gone := 9.0
var _rs_ready := true
var _lmb := 0.0
var _eaten := {"pass": false, "flip": false, "kick": false}      # held presses that already did something else


var _way := Vector2.ZERO                 # the stick or the keys as they are: right and down
var _went := false                       # some button went down this tick
var at_draw := false                     # taking a face-off, last tick
var draw_way := Vector2.ZERO             # the way picked for a won face-off. It stays when they let go (playtest, R43)
var _way_now := Vector2.ZERO             # what's held right now, and for how long
var _way_t := 0.0
var _way_was := Vector2.ZERO             # what was held just before that, without letting go in between
var _way_was_t := 0.0

const WAY_SLIP := 0.1                    # two keys never come up at once: the last bit of one of them isn't a new direction
const WAY_LEFT_OVER := 0.4               # still holding a way from before the whistle: it only counts as picked after this long


## Every tick of a face-off, before draw_press: the way they picked, held or not. Picking another way changes it.
func draw_pick(i: SimInput, dt: float, first: bool) -> void:
	var held := i.aim if i.aim.length() > 0.3 else Vector2.ZERO
	if first:
		draw_way = Vector2.ZERO; _way_now = held; _way_was = Vector2.ZERO; _way_was_t = 0.0
		_way_t = -WAY_LEFT_OVER if held != Vector2.ZERO else 0.0
	elif held == Vector2.ZERO:
		_way_now = Vector2.ZERO; _way_was = Vector2.ZERO; _way_t = 0.0; _way_was_t = 0.0
	elif _way_now != Vector2.ZERO and absf(_way_now.angle_to(held)) < 0.4:
		_way_now = held; _way_t += dt
	else:
		if not _slip():                              # what they had until now, unless it was only a slip itself
			_way_was = _way_now; _way_was_t = _way_t
		_way_now = held; _way_t = minf(_way_t, 0.0) + dt
	if held != Vector2.ZERO:
		var way := _way_was if _slip() else _way_now
		if _way_t >= 0.0:
			draw_way = way
		i.aim = way
	else:
		i.aim = draw_way


func _slip() -> bool:
	return _way_was != Vector2.ZERO and _way_t < WAY_SLIP and _way_t < _way_was_t


## On a face-off it counts when a button goes down, not when it comes up again, and that press is then used up.
func draw_press(i: SimInput) -> void:
	i.wrist = false; i.windup = false; i.release_shot = false; i.pass_power = -1.0; i.flip_power = -1.0
	i.kick = false; i.poke = false; i.swap = false; i.knee = false; i.dive = false
	if not _went:
		return
	i.pass_power = 0.0
	forget()
	_lmb = -99.0


## In a fight any shot, pass or scoop button is a punch the moment it goes down. Down, or the shield or dive button, is a duck; to a side is a dodge.
func fight_press(i: SimInput) -> void:
	var to := _way
	i.wrist = _went or i.wrist
	i.shield = i.shield or to.y > 0.55 or _on("dive") or _finger("duck")
	i.poke = _pressed("fight_side", absf(to.x) > 0.6 and to.y < 0.55 or _finger("dodge"))
	i.windup = false; i.release_shot = false; i.pass_power = -1.0; i.flip_power = -1.0; i.kick = false; i.knee = false; i.dive = false
	i.swap = false; i.change = false; i.pull = false; i.tactic = false; i.move = Vector2.ZERO; i.sprint = false
	forget()
	_lmb = -99.0 if _shoot_down() or _finger("shoot") else 0.0


## The game stopped with something held down: that shot or pass is off, or it would go by itself when the game goes on.
func forget() -> void:
	_lmb = 0.0
	_hold.clear()
	_back = false
	_eaten = {"pass": true, "flip": true, "kick": true}
	_prev.dive = _prev.get("dive", false) or _on("dive")             # the button that closed the pause screen


func note_event(e: InputEvent) -> void:
	if only != "":
		using_pad = only == "pad"
		return
	if e is InputEventJoypadButton:
		using_pad = true
		pad = e.device
	elif e is InputEventJoypadMotion and absf(e.axis_value) > 0.5:
		using_pad = true
		pad = e.device
	elif e is InputEventKey or e is InputEventMouseButton:
		using_pad = false


func _axis(a: int) -> float:
	return 0.0 if only == "keys" else Input.get_joy_axis(pad, a)


func _btn(b: int) -> bool:
	return only != "keys" and Input.is_joy_button_pressed(pad, b)


func _key(k: int) -> bool:
	return only != "pad" and Input.is_physical_key_pressed(k)


## Fingers are playing, and nothing else is.
func by_touch() -> bool:
	return touch != null and touch.on and only != "pad"


func _finger(id: String) -> bool:
	return by_touch() and touch.is_down(id)


func _mouse(b: int) -> bool:
	return not by_touch() and only != "pad" and Input.is_mouse_button_pressed(b)


## Whatever does this is down, on the keyboard, the mouse or the gamepad.
func _on(id: String) -> bool:
	var k: int = keys[id]
	if _mouse(-k) and not mouse_blocked if k < 0 else _key(k):
		return true
	var p: int = pads.get(id, -1)
	return p >= 0 and (_axis(p - TRIGGER) > 0.35 if p >= TRIGGER else _btn(p))


func _pad_on(id: String) -> bool:
	var p: int = pads[id]
	return (_axis(p - TRIGGER) > 0.35 if p >= TRIGGER else _btn(p)) and not (_mouse(-keys[id]) if keys[id] < 0 else _key(keys[id]))


func _shoot_down() -> bool:
	return _mouse(-keys.shoot) if keys.shoot < 0 else _key(keys.shoot)


func _stick(ax: int, ay: int) -> Vector2:
	var v := Vector2(_axis(ax), _axis(ay))
	var l := v.length()
	if l < 0.2:
		return Vector2.ZERO
	return v / l * clampf((l - 0.2) / 0.75, 0.0, 1.0)


## True only on the tick it goes down.
func _pressed(id: String, down: bool) -> bool:
	var was: bool = _prev.get(id, false)
	_prev[id] = down
	return down and not was


## -1 until let go, then 0..1 for how long it was held. over: held on well past full, it creeps up to 1.25.
func _held(id: String, down: bool, full: float, dt: float, over := false) -> float:
	var h: float = _hold.get(id, 0.0)
	if down:
		_hold[id] = h + dt
		return -1.0
	_hold[id] = 0.0
	return _full(h, full, over) if h > 0.0 else -1.0


func _full(h: float, full: float, over: bool) -> float:
	var more := clampf((h - 0.08 - full - OVER_WAIT) / OVER_TIME, 0.0, 1.0) * 0.25 if over else 0.0
	return clampf((h - 0.08) / full, 0.0, 1.0) + more


## hand: +1 if the player shoots right, -1 left. flip: +1 when you attack away from the camera's usual end, -1 when it's turned round. has: you have the ball (or it's a loose one at your feet).
func read(dt: float, mouse_point: Vector3, flip := 1.0, has := true, game := false, hand := 1.0) -> SimInput:
	var i := SimInput.new()
	var ls := _stick(JOY_AXIS_LEFT_X, JOY_AXIS_LEFT_Y)
	var kb := Vector2(float(_on("right")) - float(_on("left")), float(_on("up")) - float(_on("down")))
	if by_touch():
		ls = touch.stick
	_way = ls if ls != Vector2.ZERO else Vector2(kb.x, -kb.y)
	if ls != Vector2.ZERO:
		i.move = Vector2(-ls.y, ls.x)
	else:
		i.move = Vector2(kb.y, kb.x).limit_length(1.0)
	if side_on:
		i.move = Vector2(i.move.y, -i.move.x)
	i.move *= flip
	i.aim = i.move
	i.sprint = _on("sprint") or by_touch() and touch.sprint
	i.shield = _on("shield") or _finger("shield")
	i.kick = _pressed("kick", _on("kick"))
	i.dive = _pressed("dive", _on("dive") or _finger("dive"))
	i.knee = _on("knee") and (i.shield or not _pad_on("knee"))       # on a gamepad together with the shield
	if by_touch():
		_kick_button(i, dt, has)
	var pass_down: bool = _on("pass") or _finger("pass")
	var flip_down: bool = _on("flip") or _finger("flip")
	if _pressed("pass_edge", pass_down) and game and not has:       # no ball: change player
		i.swap = true
		_eaten.pass = true
	if _pressed("switch", _on("swap") or _finger("switch")) and game:      # always changes, even with a loose ball at your feet
		i.swap = true
	if _pressed("flip_edge", flip_down) and not has:                # no ball: poke at it
		i.poke = true
		_eaten.flip = true
	i.pass_power = _held("pass", pass_down and not _eaten.pass, 0.45, dt)
	i.flip_power = _held("flip", flip_down and not _eaten.flip, 0.6, dt, true)
	_eaten.pass = _eaten.pass and pass_down
	_eaten.flip = _eaten.flip and flip_down
	if _pressed("swap", _on("side") or _finger("side")):
		side_pref = -side_pref
	if _pressed("change", _on("change") or _finger("change")) and game:
		i.change = true
	if _pressed("pull", _on("pull") or _finger("pull")) and game:
		i.pull = true
	if _pressed("tactic", _on("tactic") or _finger("defence")) and game:
		i.tactic = true
	_right_stick(i, dt, hand)
	_went = _pressed("draw_pass", pass_down) or i.wrist or i.kick
	_went = _pressed("draw_flip", flip_down) or _went
	_went = _pressed("draw_shot", _on("shoot") or _finger("shoot")) or _went
	_mouse_shot(i, dt)
	i.side = side_pref * hand
	if absf(ball_at) > 0.15 and (_lmb > 0.0 or float(_hold.get("pass", 0.0)) > 0.0 or float(_hold.get("flip", 0.0)) > 0.0):      # the button is down: it stays where it is until it's hit
		i.side = signf(ball_at)
	if by_touch():
		if touch.skip:
			i.wrist = true
			touch.skip = false
		touch.fill("shoot", clampf((_lmb - 0.13) / 0.45, 0.0, 1.0))
		touch.fill("pass", clampf((float(_hold.get("pass", 0.0)) - 0.08) / 0.45, 0.0, 1.0))
		touch.fill("flip", _full(float(_hold.get("flip", 0.0)), 0.6, true))
		if touch.aiming and not side_on and (i.wrist or i.windup or i.release_shot):      # dragged while shooting: a spot in the net
			i.has_point = true
			i.point = Vector3(Rink.GOAL_X * flip, clampf(0.55 - touch.drag.y * 0.7, 0.1, 1.35), touch.drag.x * 0.95 * flip)
			if i.release_shot or i.wrist:
				touch.aiming = false
	elif not using_pad:
		i.has_point = true
		i.point = mouse_point
	return i


## A phone's Kick button: a tap is a kick pass. Held, it's the hand-pass trick shot, and letting go sweeps it. Without the ball it jumps at once.
func _kick_button(i: SimInput, dt: float, has: bool) -> void:
	var down := _finger("kick")
	if _pressed("kick_edge", down) and not has:
		i.kick = true
		_eaten.kick = true
	if _eaten.kick:
		_eaten.kick = down
		return
	var h: float = _hold.get("kick", 0.0)
	_hold.kick = h + dt if down else 0.0
	if down:
		i.knee = i.knee or h + dt > float(touch.set_up.hand_pass_after)
	elif h > 0.0 and h <= float(touch.set_up.hand_pass_after):
		i.kick = true


func _right_stick(i: SimInput, dt: float, hand: float) -> void:
	var rs := _stick(JOY_AXIS_RIGHT_X, JOY_AXIS_RIGHT_Y)
	if rs.y > 0.5:
		_back = true
		_back_gone = 0.0
		i.windup = true
		_rs_ready = true
		return
	if _back:
		_back_gone += dt
		if rs.y < -0.4:
			i.release_shot = true
			_back = false
			_rs_ready = false
		elif _back_gone > 0.22:
			_back = false            # let go without swinging: cancelled
		else:
			i.windup = true
		return
	if rs.y < -0.6 and _rs_ready:
		i.wrist = true
		_rs_ready = false
	elif rs.length() < 0.3:
		_rs_ready = true
	if absf(rs.x) > 0.45 and absf(rs.y) < 0.5:
		side_pref = signf(rs.x) * hand


func _mouse_shot(i: SimInput, dt: float) -> void:
	var down := _shoot_down() or _finger("shoot")
	if down and (_lmb > 0.0 or not mouse_blocked or keys.shoot > 0):
		_lmb += dt
		if _lmb > 0.13:
			i.windup = true
	elif _lmb > 0.0:
		if _lmb > 0.13:
			i.release_shot = true
		else:
			i.wrist = true
		_lmb = 0.0
	else:
		_lmb = 0.0


## The Shoot button, from the moment it goes down.
func shoot_down() -> bool:
	return _lmb > 0.0


func new_ball() -> bool:
	return _pressed("new", _key(KEY_R) and not busy(KEY_R, false) or _finger("new") or _btn(JOY_BUTTON_BACK) and not busy(JOY_BUTTON_BACK, true))


func high_ball() -> bool:
	return _pressed("high", _key(KEY_T) and not busy(KEY_T, false) or _finger("high") or _btn(JOY_BUTTON_DPAD_UP) and not busy(JOY_BUTTON_DPAD_UP, true))


func rumble(weak: float, strong: float, time: float) -> void:
	if using_pad:
		Input.start_joy_vibration(pad, weak, strong, time)
	elif by_touch():
		Input.vibrate_handheld(int(time * float(touch.set_up.buzz) * 1000.0), clampf(maxf(weak, strong), 0.1, 1.0))
