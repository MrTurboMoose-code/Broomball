class_name Officials
extends Node3D
## The two referees. Where they are is up to the game (sim/ref.gd); this is how they look and what they do with their arms.
## One covers each end; whoever is closer drops the ball. Whistle in the right hand, red armband on the left.

var people: Array[Actor] = []
var _pos: Array[Vector2] = [Vector2(6, 10), Vector2(-6, -10)]
var _vel: Array[Vector2] = [Vector2.ZERO, Vector2.ZERO]
var _face: Array[float] = [-PI * 0.5, PI * 0.5]
var _across := 0.0                    # the game has the one dropping the ball on the other side from how it looks here
var _tick := -1
var _down: Array[bool] = [false, false]
var _fell: Array[int] = [0, 0]
var _signal := ""
var _signal_t := 0.0
var _signal_at := 0.0
var _signal_age := 0.0
var _caller := 0
var _up := ""                         # an arm that stays up until play stops: penalty, offside or icing
var _up_real := false                 # an offside with the ball in there already. Before that nobody has to wave anything off
var _up_who := -1                     # who the penalty is on
var _up_t := 0.0
var _up_ref := 0
var _washed := 0.0                    # it's been waved off
var _dropper := -1
var _let_go := 9.0                    # seconds since the ball was dropped
var _off := Vector3.ZERO              # from where the ball is to the hand holding it


func _ready() -> void:
	for k in 2:
		var a := Actor.new(Color.WHITE, Color.BLACK, k + 1)
		a.fig.role = "ref"
		a.fig.called = ["Ref One", "Ref Two"][k]
		add_child(a)
		people.append(a)


## Something was called. x is where they point, if they point.
func call_it(kind: String, x: float, seconds := 2.2) -> void:
	_signal = kind
	_signal_t = seconds
	_signal_age = 0.0
	_signal_at = x
	var b := Vector2(x, 0)
	_caller = 0 if _pos[0].distance_to(b) + (99.0 if _down[0] else 0.0) < _pos[1].distance_to(b) + (99.0 if _down[1] else 0.0) else 1


func snap(sim: Sim, flip: float) -> void:
	_signal = ""
	_up = ""
	_washed = 0.0
	_dropper = sim.m.dropper
	_across = 1.0 if float(sim.m.cam) != flip else 0.0
	for k in 2:
		_pos[k] = _where(sim, k, 1.0)
		_vel[k] = Vector2.ZERO


## a: how far the picture is between the last step of the game and this one.
func _where(sim: Sim, k: int, a: float) -> Vector2:
	var r := sim.refs[k]
	var at := r.pos - r.vel * Sim.DT * (1.0 - a)
	if k == _dropper and _across > 0.0:
		at.y = lerpf(at.y, 2.0 * sim.m.spot.y - at.y, smoothstep(0.0, 1.0, _across))
	return at


## Is a call waiting for the whistle? A penalty until the other side loses the ball, an offside until everyone's back over centre (also when their ball
## hasn't followed them in yet), and a
## long one down the ice until it's touched or crosses the line. The arm goes up and stays up.
static func waiting(sim: Sim) -> String:
	var g := sim.m
	if g.phase != Match.Ph.PLAY or sim.dead_t > 0.0:
		return ""
	if g.foul_who >= 0:
		return "penalty"
	if g.off_up >= 0:
		return "offside"
	if g.ice_up >= 0:
		return "icing"
	return ""


func _arms_up(sim: Sim, dt: float) -> void:
	_up_t += dt
	_washed -= dt
	var now := waiting(sim)
	if now == "offside" and (sim.m.offs[0] or sim.m.offs[1]):
		_up_real = true
	if now == _up:
		return
	if now == "" and (_up == "offside" and _up_real or _up == "icing") and sim.m.phase == Match.Ph.PLAY and sim.dead_t <= 0.0:
		_washed = 0.9                                         # nothing in it after all: both arms swept out flat
	if now != "":
		var b := sim.ball2()
		_up_ref = 0 if _pos[0].distance_to(b) < _pos[1].distance_to(b) else 1
		_up_t = 0.0
		_up_who = sim.m.foul_who
	_up = now
	_up_real = now == "offside" and (sim.m.offs[0] or sim.m.offs[1])


func update(sim: Sim, bp: Vector3, flip: float, dt: float) -> void:
	_signal_t -= dt
	if _signal_t > 0.0:
		_signal_age += dt
	_arms_up(sim, dt)
	_let_go = 0.0 if sim.m.phase == Match.Ph.DRAW else _let_go + dt
	if sim.m.dropper >= 0:
		_dropper = sim.m.dropper
	elif _across <= 0.0 or sim.m.phase != Match.Ph.PLAY:
		_dropper = -1
	if sim.m.phase == Match.Ph.DRAW:
		_across = 1.0 if float(sim.m.cam) != flip else 0.0
	else:
		_across = move_toward(_across, 0.0, dt / 1.5)
	for f: Ref in sim.refs:
		if f.still:
			_caller = f.idx
	var a := Engine.get_physics_interpolation_fraction()
	var going := sim.tick != _tick
	_tick = sim.tick
	for k in 2:
		var ref := sim.refs[k]
		var want := _where(sim, k, a if going else 1.0)
		_vel[k] = ref.vel if going else Vector2.ZERO
		_pos[k] += _vel[k] * dt
		if _pos[k].distance_to(want) > 1.5:                       # put somewhere else
			_pos[k] = want
		_pos[k] = _pos[k].lerp(want, 1.0 - exp(-dt * 14.0))
		if (ref.down_t > 0.0) != _down[k]:
			_down[k] = not _down[k]
			if _down[k]:
				_fell[k] = (_fell[k] + 1 + randi() % 5) % 6
		if _down[k]:
			people[k].show_person(_state(k, sim, bp), dt)
			continue
		var to := Vector2(bp.x, bp.z) - _pos[k]
		if _signal == "goal" and _signal_t > 0.0 and k == _caller:
			to = Vector2(_signal_at, 0) - _pos[k]
		var heading := to.angle()
		if _vel[k].length() > 2.6 and absf(wrapf(_vel[k].angle() - heading, -PI, PI)) < 2.0:
			heading = _vel[k].angle()
		_face[k] = lerp_angle(_face[k], heading, 1.0 - exp(-dt * 7.0))
		people[k].show_person(_state(k, sim, bp), dt)


## Both of them for the replay tape, moved on to the step of the game it's for. late: seconds since they were last drawn.
func at_step(late: float) -> Array:
	var out := []
	for k in 2:
		var d := people[k].last
		if not d.is_empty():
			d = d.duplicate()
			d.pos += _vel[k] * clampf(late, -0.05, 0.05)
		out.append(d)
	return out


func _state(k: int, sim: Sim, bp: Vector3) -> Dictionary:
	var f := Vector2(cos(_face[k]), sin(_face[k]))
	var r := Vector2(-f.y, f.x)
	var rel := Vector2(bp.x, bp.z) - _pos[k]
	var ball := Vector3(rel.dot(f), bp.y, rel.dot(r))
	var swing := sin(Time.get_ticks_msec() * 0.011) * minf(_vel[k].length() * 0.06, 0.28)
	var left := Vector3(0.21 + swing * 0.45, 0.93, -0.28)
	var right := Vector3(0.21 - swing * 0.45, 0.93, 0.28)
	if _vel[k].length() > 2.5:                               # running: elbows bent
		left = Vector3(0.36 + swing * 0.45, 1.08, -0.23)
		right = Vector3(0.36 - swing * 0.45, 1.08, 0.23)
	var bend := 0.06
	if k == _dropper:
		if sim.m.phase == Match.Ph.DRAW:                     # holding it out over the spot
			right = ball + Vector3(-0.09, 0.05, 0.02)
			left = Vector3(0.10, 0.92, -0.27)
		elif _let_go < 0.25:
			right = Vector3(0.6, 1.35, 0.1)
	elif _signal_t > 0.0:
		var t := _signal_t
		match _signal:
			"goal":
				left = Vector3(0.62, 1.12, -0.12)            # pointing at the net
				right = Vector3(0.22, 1.50, 0.05)
			"wash":                                          # no goal: both arms swept out flat
				var w := absf(sin(t * 4.0))
				left = Vector3(0.45 - w * 0.25, 1.25, -0.15 - w * 0.5)
				right = Vector3(0.45 - w * 0.25, 1.25, 0.15 + w * 0.5)
			"icing":                                         # arms folded across the chest
				left = Vector3(0.24, 1.28, 0.14)
				right = Vector3(0.27, 1.20, -0.14)
			_:                                               # whistle: arm up, whistle at the mouth. Then what it's for
				left = Vector3(0.02, 2.12, -0.24)
				right = Vector3(0.19, 1.50, 0.04)
				if _signal in SIGNS and _signal_age > 0.9:
					var hands := sign_for(_signal, _signal_age)
					left = hands[0]
					right = hands[1]
					if _signal == "tripping":
						bend = 0.30
	elif _up != "" and k == _up_ref:
		if _up == "penalty":                                 # the arm with the red band, open hand. The other one points at them, twice
			left = Vector3(0.02, 2.12, -0.24)
			if _up_who >= 0 and _up_who < sim.runners.size() and _up_t < 1.5:
				var at := sim.runners[_up_who].pos - _pos[k]
				var way := Vector2(at.dot(f), at.dot(r)).normalized()
				var out := 0.30 + 0.32 * absf(sin(_up_t * PI / 0.75))
				right = Vector3(maxf(way.x, 0.1) * out + 0.02, 1.38, 0.18 + maxf(way.y, -0.4) * out)
		else:                                                # the one with the whistle
			right = Vector3(0.02, 2.12, 0.24)
	elif _washed > 0.0 and k == _up_ref:
		var w := sin(clampf(1.0 - _washed / 0.9, 0.0, 1.0) * PI)
		left = Vector3(0.45 - w * 0.25, 1.25, -0.12 - w * 0.52)
		right = Vector3(0.45 - w * 0.25, 1.25, 0.12 + w * 0.52)
	var watch := ball
	var up := 0.0
	var ref := sim.refs[k]
	if _down[k]:
		up = clampf(1.0 - ref.down_t / sim.n("up_time"), 0.0, 1.0)
		left = Vector3(0.42, 0.95, -0.34)
		right = Vector3(0.42, 0.95, 0.34)
	return {"st": Sim.St.DOWN if _down[k] else 0, "fall": wrapf(ref.fall_a - _face[k], -PI, PI), "kind": _fell[k], "up": up, "rise": up > 0.0,
		"pos": _pos[k], "face": _face[k], "vel": _vel[k], "ball": null, "windup": 0.0, "golf": false, "swing": "", "age": 9.0, "delay": 0.0, "push": 0.0,
		"has": false, "side": 1.0, "hop": 0.0, "hit": false, "high": null, "limb": Vector2.ZERO, "look": watch, "hands": [left, right], "bend": 0.34 if k == _dropper and sim.m.phase == Match.Ph.DRAW else bend}


## The hand signals from the rule book, so you can tell the call without reading it. [left hand, right hand], ahead, up and to the right of them.
const SIGNS: Array[String] = ["tripping", "interference", "from_behind", "boarding", "roughing", "high_broom", "hand_pass", "hurt", "goalie_hit", "ref_hit", "delay_out", "delay_ice", "delay_hold"]

static func sign_for(kind: String, t: float) -> Array:
	var beat := absf(sin(t * 5.0))
	match kind:
		"tripping":                                          # strikes the side of the leg
			return [Vector3(0.20, 0.90, -0.30), Vector3(0.20 + 0.02 * beat, 0.70, 0.24 + 0.24 * beat)]
		"interference":                                      # arms crossed in front of the chest, held still
			return [Vector3(0.32, 1.32, 0.17), Vector3(0.36, 1.24, -0.17)]
		"from_behind", "goalie_hit":                                       # fists turning round each other
			var a := t * 8.0
			return [Vector3(0.36 + 0.09 * cos(a), 1.26 + 0.09 * sin(a), -0.05), Vector3(0.36 - 0.09 * cos(a), 1.26 - 0.09 * sin(a), 0.05)]
		"boarding":                                          # a fist into the open palm
			return [Vector3(0.38, 1.26, -0.07), Vector3(0.38, 1.26, 0.03 + 0.30 * beat)]
		"roughing", "ref_hit":                                          # a fist pushed out in front
			return [Vector3(0.21, 0.93, -0.28), Vector3(0.38 + 0.26 * beat, 1.40, 0.14)]
		"high_broom":                                        # fists one above the other by the forehead
			return [Vector3(0.27, 1.60, 0.0), Vector3(0.27, 1.74 + 0.03 * beat, 0.02)]
		"hand_pass":                                         # an open hand pushes forward
			return [Vector3(0.21, 0.93, -0.28), Vector3(0.30 + 0.32 * beat, 1.10, 0.22)]
		"delay_out", "delay_ice", "delay_hold":              # both hands tap the shoulders
			return [Vector3(0.12 + 0.10 * beat, 1.36 + 0.03 * beat, -0.20 - 0.05 * beat), Vector3(0.12 + 0.10 * beat, 1.36 + 0.03 * beat, 0.20 + 0.05 * beat)]
		"hurt":                                              # wrists crossed over the head: somebody come and help
			return [Vector3(0.10, 2.02, 0.08), Vector3(0.15, 2.04, -0.08)]
	return [Vector3(0.02, 2.12, -0.24), Vector3(0.19, 1.50, 0.04)]


## Where to draw the ball: in the hand until it's let go, then it falls from there.
func held_ball(sim: Sim, bp: Vector3, dt: float) -> Vector3:
	if sim.m.phase == Match.Ph.DRAW and _dropper >= 0:
		_off = people[_dropper].fig.palm() - bp
	else:
		_off *= exp(-dt * 16.0)
	return bp + _off
