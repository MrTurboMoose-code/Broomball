class_name Mimic
extends RefCounted
## A face that's alive: it blinks, the eyes get to things before the head does, and it shows effort, joy, tiredness and a lost goal.
## Only the picture: nothing in the game depends on it. Shapes come from tools/blender/faces.py, numbers from "faces" in data/looks.json.

const SHOWN := ["smile", "effort", "pant", "upset"]
var _on: Array = []                      # [mesh, {shape: number in that mesh}]
var _had := {}
var _now := {"smile": 0.0, "effort": 0.0, "pant": 0.0, "upset": 0.0}
var _teeth: MeshInstance3D
var _puff := 0.0                         # out of breath, 0 to 1
var _t := randf() * 10.0
var _blink_in := randf_range(0.3, 4.0)
var _blink := 0.0                        # seconds left of this one
var _dart := Vector2.ZERO                # eyes never rest on one spot for long
var _dart_in := 0.0
var _eyes := Vector2.ZERO
var _n: Dictionary
var _who := ""


## fat: -1 thin to 1 heavy, seen in the cheeks, chin and neck. who: which face they were born with. kin: "", "kin_a" or "kin_b", to go with their skin.
func _init(skeleton: Node, who: String, kin: String, before: Mimic = null, fat := 0.0, own := {}) -> void:
	_who = who
	if before and before._who == who:        # the same person in other gear: the face goes on with what it was doing
		for k: String in ["_now", "_puff", "_t", "_blink_in", "_blink", "_dart", "_dart_in", "_eyes"]:
			set(k, before.get(k))
	_n = Figure.looks().faces
	for nm: String in ["Head", "Eyes", "Brows", "Lashes", "Teeth", "Strap", "ChinStrap", "NeckGuard"]:
		var mi := skeleton.find_child(nm, true, false) as MeshInstance3D
		if mi == null or mi.mesh == null:
			continue
		var has := {}
		for k in mi.get_blend_shape_count():
			has[str((mi.mesh as ArrayMesh).get_blend_shape_name(k))] = k
		_on.append([mi, has])
		if nm == "Teeth":
			_teeth = mi
			mi.visible = false
	var h := absi(hash(who))
	_shape("kin_a", 0.0)
	_shape("kin_b", 0.0)
	_shape("square", lerpf(_n.square[0], _n.square[1], (h % 101) / 100.0))
	_shape("long", lerpf(_n.long[0], _n.long[1], (h / 101 % 101) / 100.0))
	if not own.is_empty():                   # a face from a photo
		_shape("square", own.square)
		_shape("long", own.long)
	if kin != "":
		_shape(kin, 1.0)
	_shape("heavy", clampf(fat, 0.0, 1.0) * float(_n.heavy))
	_shape("slim", clampf(-fat, 0.0, 1.0) * float(_n.slim))


func _shape(shape: String, w: float) -> void:
	if absf(float(_had.get(shape, 0.0)) - w) < 0.004 and (w != 0.0 or float(_had.get(shape, 0.0)) == 0.0) and _had.has(shape):
		return
	_had[shape] = w
	for o: Array in _on:
		if (o[1] as Dictionary).has(shape):
			(o[0] as MeshInstance3D).set_blend_shape_value(o[1][shape], w)


## aim: how much further the eyes have to turn than the head has (left and up, radians). near: false = too far away to bother.
func step(d: Dictionary, dt: float, speed: float, aim: Vector2, joy: float, sad: float, near: bool) -> void:
	_puff = clampf(_puff + dt * (_n.tire if speed > 4.5 else -_n.rest), 0.0, 1.0)
	if not near:
		return
	_t += dt
	var hard := 0.0
	if d.windup > 0.0 or d.hit:
		hard = 0.9
	elif d.swing != "" and d.age < 0.45:
		hard = 1.0
	elif d.get("out", false):                # knocked out: nothing at all
		hard = 0.0
	elif d.get("ache", 0.0) > 0.0:           # hurt
		hard = 0.85 + 0.15 * sin(_t * 5.0)
	elif d.st in [1, 2, 3, 5, 6]:
		hard = 0.75
	elif speed > 6.0:
		hard = 0.35
	hard = maxf(hard, float(d.get("strain", 0.0))) * (1.0 - joy)
	var want := {"smile": joy * _n.joy, "effort": hard, "upset": sad * (1.0 - joy), "pant": _puff * (0.55 + 0.25 * sin(_t * 7.0)) * (1.0 - joy) * (1.0 - hard * 0.7)}
	for s: String in SHOWN:
		_now[s] = lerpf(_now[s], want[s], 1.0 - exp(-dt * (16.0 if s == "effort" else 7.0)))
		_shape(s, _now[s])
	if _teeth:
		_teeth.visible = maxf(_now.smile, maxf(_now.effort, _now.pant)) > 0.10
	# eyes: quick little jumps, and they lead the head
	_dart_in -= dt
	if _dart_in <= 0.0:
		_dart_in = randf_range(_n.dart_every[0], _n.dart_every[1])
		_dart = Vector2(randfn(0.0, 1.0), randfn(0.0, 0.5)).limit_length(1.6) * float(_n.dart)
	var to := (aim + _dart).clamp(Vector2(-0.42, -0.30), Vector2(0.42, 0.26))
	_eyes = _eyes.lerp(to, 1.0 - exp(-dt * 38.0))
	_shape("look_x", _eyes.x / 0.40)
	_shape("look_y", _eyes.y / 0.40)
	# blinking, and the lids go down with the eyes
	_blink_in -= dt
	if _blink_in <= 0.0:
		_blink = _n.blink
		_blink_in = 0.25 if randf() < 0.12 else randf_range(_n.blink_every[0], _n.blink_every[1])
	_blink = maxf(_blink - dt, 0.0)
	var shut := smoothstep(0.0, 0.45, sin(PI * _blink / float(_n.blink)))
	if d.get("out", false):
		shut = 1.0
	elif d.get("ache", 0.0) > 0.0:
		shut = maxf(shut, 0.55 + 0.45 * sin(_t * 1.7))
	shut = maxf(shut, clampf((-_eyes.y - 0.05) * 1.0, 0.0, 0.24))
	_shape("blink", shut * (1.0 - 0.32 * maxf(_now.effort, _now.smile)))
