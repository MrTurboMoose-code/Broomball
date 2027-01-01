class_name Runner
extends RefCounted
## One player on the ice. `w` is the game they're in. Everything here is repeatable, so online play can rewind it.

## What gets sent and restored for online play: name -> how it's stored (see Pack).
const STATE := {
	"pos": "p", "vel": "v", "face": "a", "stamina": "u", "energy": "u", "st": "i", "st_t": "f", "side": "f", "has_ball": "b",
	"tap_t": "z", "lost_t": "z", "windup_t": "z", "swing_kind": "k", "swing_t": "f", "swing_len": "z", "swing_target": "3",
	"swing_power": "u", "swing_aim": "f2", "trap_t": "z", "poke_t": "z", "poke_cool": "z", "fed_t": "z", "dived": "b", "dive_hold": "b",
	"knee_side": "z", "knee_struck": "b", "knee_was": "b", "push_cool": "z", "boost_t": "z", "recover_t": "z", "hop_t": "z",
	"hit_t": "z", "hit_cool": "z", "hit_dir": "f2", "crease_early": "b", "was_in_crease": "b", "out": "b", "who": "i", "since_ball": "f",
	"winded": "b", "back_face": "a", "fall_a": "a", "on_t": "u", "hit_on": "i", "rest_t": "z", "hurried": "b", "nudge_t": "z", "fell": "i", "dive_try": "b", "dive_past": "b", "for_hit": "b", "go_t": "z", "go_at": "i", "over": "z",
	"weave_t": "f", "weave_len": "z", "weave_to": "z", "legs_t": "z", "legs_by": "z", "legs_way": "z", "legs_sent": "b", "legs_rest": "z", "moved_t": "u", "ran_t": "u"}
enum Fell { FALL, TRIP, HIT, BIG, SLIP, BOARDS, PUNCH }      # what put them down: it looks different (data/falls.json)
const SHOTS: Array[String] = ["wrist", "half", "full", "golf"]
const SWUNG: Array[String] = ["wrist", "half", "full", "golf", "pass", "flip"]
const HOP_TIME := 0.55
const EDGE := 0.32                     # as close as somebody on their feet gets to the boards
const HALF := 0.34                     # and how much room they need on both sides, lying down

var go_t := 0.0                        # somebody has just taken them over on their way into a hit: seconds they still go through with it
var go_at := 0                         # and on whom
var idx := 0
var team := 0
var job := 0                           # 0 centre, 1 and 2 wings, 3 and 4 defence, 5 = the extra player when the goalie is off
var att := 1.0                         # which way they attack: +1 or -1 along the ice
const KEEPER := -2
var sent_to := -1                      # who their last pass was for: that one comes to meet it. -1 = nobody, KEEPER = their own goalie
var who := 0                           # place on the team list
var struck := -1                       # which team hit them last, and when
var struck_at := -999
var over := 0.0                        # knocked over the boards, on the +1 or -1 side, until they've climbed back (playtest, R46)
var out := false                       # in the penalty box, or not used in overtime

var pos := Vector2(-3, 0)
var vel := Vector2.ZERO
var face := 0.0
var stamina := 1.0                     # sprint breath
var energy := 1.0                      # how fresh this shift is
var winded := false                    # ran the tank dry: no sprinting until some of it is back
var back_face := 0.0                   # which way they were facing a moment ago
var fall_a := 0.0                      # which way along the ice they went down
var st: int = Sim.St.RUN
var st_t := 0.0
var side := 0.6
var has_ball := false
var since_ball := 9.0
var tap_t := 0.0
var weave_t := 0.0                     # since the last tap across. Below 0: not now, and for how much longer
var weave_len := 0.0                   # and how long until the next one. 0 = not doing it
var weave_to := 0.0                    # how far to their right the ball is going
var legs_t := 0.0                      # turning right round with the ball between their own feet: how much longer
var legs_by := 0.0                     # how far they turn for it (radians, + = right)
var legs_way := 0.0                    # and which way they end up facing
var legs_sent := false                 # the ball is on its way through
var legs_rest := 0.0                   # until they can do it again
var moved_t := 1.2                     # since they last walked or ran
var ran_t := 1.2                       # since they last sprinted
var lost_t := 0.0
var windup_t := 0.0
var swing_kind := ""
var swing_t := 0.0
var swing_point := Vector2.INF         # only used the moment a pass is picked
var swing_target := Vector3.ZERO
var swing_len := 0.0
var swing_power := 0.0
var swing_aim := Vector2.ZERO
var rest_t := 0.0                      # until the broom is back from the last swing
var nudge_t := 0.0                     # until they can shove somebody again
var lean := Vector2.ZERO               # which way they want to go this tick
var hurried := false                   # this swing was asked for before it was
var trap_t := 0.0
var poke_t := 0.0
var fed_t := 0.0                       # just been passed to: hit it now and it's a one-timer
var poke_cool := 0.0
var skid := 0.0                        # sliding to a stop, 0 to 1. Only for the picture
var fell: int = Fell.FALL
var dive_try := false                  # had their go at somebody's ball in this dive
var dive_past := false                 # this one slides past their legs if it misses
var dived := false                     # this fall was a dive
var dive_hold := false                 # ball trapped on the broom while lying down
var knee_side := 1.0
var knee_struck := false
var knee_was := false
var push_cool := 0.0
var boost_t := 0.0
var recover_t := 0.0                   # finishing a golf swing, or a missed hit
var on_t := 0.0                        # still climbing over the boards to come on
var hop_t := 0.0                       # in the air, jumping for a ball
var hit_t := 0.0                       # lunging in for a hit
var hit_cool := 0.0
var backs := 0                         # which opponents had their back to them when they went for a hit, one bit each (only the host needs it)
var hit_on := 0                        # who a hit is meant for: 0 = another player, 1 and 2 a goalie, 3 and 4 a referee
var hit_dir := Vector2.RIGHT
var for_hit := false                   # Shoot is being held to hit somebody, not to wind up
var crease_early := false
var was_in_crease := false

# who they are (from the team list, not sent online)
var golf_style := false
var shooter: Dictionary = {"clean": 1.0, "high": 1.0, "wide": 1.0, "low": 1.0, "pull": 0.0, "power": 1.0}
var rate: Dictionary = {"speed": 3.0, "control": 3.0, "shot": 3.0, "aim": 3.0, "defend": 3.0, "check": 3.0}


## 1 = shoots right, -1 = shoots left.
var hand := 1.0
var tall := 1.0                        # next to the usual height


func back() -> bool:                   # plays defence
	return job == 3 or job == 4


## What the ball bounces off: [from, to, radius], in the rink. Two legs, a body and a head, wherever they are right now.
func parts() -> Array:
	var f := fwd()
	var at := func(ahead: float, y: float, across: float) -> Vector3:
		var q := pos + f * ahead + Vector2(-f.y, f.x) * across
		return Vector3(q.x, y, q.y)
	if st == Sim.St.DOWN or st == Sim.St.DIVE:         # flat on the ice
		f = Vector2.from_angle(fall_a)
		return [[at.call(0.0, 0.1, 0.0), at.call(0.8, 0.14, 0.0), 0.12], [at.call(0.85, 0.17, 0.0), at.call(1.3, 0.17, 0.0), 0.18], [at.call(1.62, 0.18, 0.0), at.call(1.62, 0.18, 0.0), 0.13]]
	if st == Sim.St.KNEES:
		return [[at.call(-0.45, 0.1, 0.0), at.call(0.05, 0.1, 0.0), 0.16], [at.call(0.0, 0.45, 0.0), at.call(0.15, 0.95, 0.0), 0.18], [at.call(0.2, 1.2, 0.0), at.call(0.2, 1.2, 0.0), 0.13]]
	var up := hop_y()
	return [[at.call(0.0, up + 0.05, -0.17), at.call(0.0, up + 0.8 * tall, -0.10), 0.075], [at.call(0.0, up + 0.05, 0.17), at.call(0.0, up + 0.8 * tall, 0.10), 0.075],
		[at.call(0.02, up + 0.92 * tall, 0.0), at.call(0.12, up + 1.36 * tall, 0.0), 0.2], [at.call(0.18, up + 1.62 * tall, 0.0), at.call(0.18, up + 1.66 * tall, 0.0), 0.13]]


## What their broom, shoes and size change (data/gear.json). 1 = nothing.
var kit := {}


func gear(key: String) -> float:
	return kit.get(key, 1.0)


## Ratings run 1 to 5 and 3 is average. `by` is how much each point changes things.
func skill(key: String, by: float) -> float:
	return 1.0 + (float(rate[key]) - 3.0) * by


func fwd() -> Vector2:
	return Vector2(cos(face), sin(face))


func right() -> Vector2:
	return Vector2(-sin(face), cos(face))


func hop_y() -> float:
	return sin(PI * clampf(hop_t / HOP_TIME, 0.0, 1.0)) * 0.5


## Getting up off the ice takes this long, and that's the last part of being down.
func up_time(w: Sim) -> float:
	return w.n("up_dive" if dived else "up_time")


## 0 = still lying there, 1 = back on their feet.
func getting_up(w: Sim) -> float:
	if st == Sim.St.KNEES:
		return clampf(st_t / w.n("knee_up_time"), 0.0, 1.0) if knee_struck else 0.0
	return clampf(1.0 - st_t / up_time(w), 0.0, 1.0) if st == Sim.St.DOWN else 0.0


func lying() -> bool:
	return st == Sim.St.DOWN or st == Sim.St.DIVE


## Hit, and on the way into the boards or up against them.
func flung() -> bool:
	return st == Sim.St.THROWN or st == Sim.St.PINNED


# ---------------------------------------------------------------- moving
func top_speed(w: Sim, i: SimInput) -> float:
	var top := w.n("jog_speed")
	if i.sprint and not winded and not i.shield:
		var full := w.n("sprint_speed") * (w.n("sprint_ball_mult") if has_ball else 1.0)
		top = lerpf(top, full, clampf(stamina / w.n("sprint_fade"), 0.0, 1.0))      # the last bit of the tank fades out
	top *= skill("speed", w.n("skill_speed")) * gear("speed")
	if i.shield:
		top *= w.n("shuffle_mult")
	if boost_t > 0.0:
		top *= w.n("push_boost")
	if recover_t > 0.0:
		top *= 0.4
	if windup_t > 0.0:
		top *= w.n("windup_full_mult") if windup_t >= w.n("full_windup_time") else w.n("windup_half_mult")
	return top


func step_body(w: Sim, i: SimInput) -> void:
	if on_t > 0.0:
		on_t = maxf(on_t - Sim.DT, 0.0) if st == Sim.St.RUN else 0.0
		lost_t = maxf(lost_t, on_t)
		vel = Vector2.ZERO
		if over != 0.0:
			if on_t <= 0.0:
				vel = Vector2(0, -over * 1.2)
				over = 0.0
			return
		if on_t <= 0.0 and pos.y < 0.0:            # through the penalty box door: they come out walking, no kick off the boards
			vel = Vector2(0, w.n("door_walk"))
			push_cool = maxf(push_cool, 0.6)
		return
	var mv := i.move.limit_length(1.0)
	push_cool = maxf(push_cool - Sim.DT, 0.0)
	boost_t = maxf(boost_t - Sim.DT, 0.0)
	recover_t = maxf(recover_t - Sim.DT, 0.0)
	hop_t = maxf(hop_t - Sim.DT, 0.0)
	hit_cool = maxf(hit_cool - Sim.DT, 0.0)
	skid = 0.0
	since_ball = 0.0 if has_ball else minf(since_ball + Sim.DT, 9.0)
	match st:
		Sim.St.DIVE:
			vel = vel.move_toward(Vector2.ZERO, 3.0 * Sim.DT)
			_dive_ball(w, i)
			st_t -= Sim.DT
			if st_t <= 0.0:
				st = Sim.St.DOWN
				st_t = w.n("dive_lie") + up_time(w)
		Sim.St.DOWN:
			vel = vel.move_toward(Vector2.ZERO, 6.0 * Sim.DT)
			if dived:
				_dive_ball(w, i)
			if st_t < up_time(w):          # feet come up under you, toward your hands
				pos += Vector2.from_angle(face if dived else fall_a) * (0.9 if dived else w.n("up_move")) * Sim.DT / up_time(w)
			st_t -= Sim.DT
			if st_t <= 0.0 and over != 0.0:
				_climb_back(w)
				return
			if st_t <= 0.0:
				st = Sim.St.RUN
				if dive_hold:
					_gain(w, "broom")
				dive_hold = false
				dived = false
		Sim.St.KNEES:
			_step_knees(w, i)
		Sim.St.THROWN:                     # _walls does the rest when they get there
			st_t -= Sim.DT
			if st_t <= 0.0:                # somebody was in the way
				_after_boards(w, vel * 0.3)
		Sim.St.PINNED:
			vel = vel.move_toward(Vector2.ZERO, 8.0 * Sim.DT)
			st_t -= Sim.DT
			if st_t <= 0.0:
				_after_boards(w, _off_boards())
		_:
			var scale := 1.0
			if st == Sim.St.STUMBLE:
				scale = 0.25
				st_t -= Sim.DT
				if st_t <= 0.0:
					st = Sim.St.RUN
			if hit_t > 0.0:
				_lunge(w)
			else:
				_push_off(w, mv)
				_legs(w, i, mv)
				_run(w, i, mv, scale)
				if i.dive and st == Sim.St.RUN and hop_t <= 0.0:
					_start_dive(w, mv)
	var sprinting := i.sprint and mv.length() > 0.5 and st == Sim.St.RUN and not i.shield
	sprinting = sprinting and not winded
	var rest := w.n("stamina_recover") * (0.4 + 0.6 * energy) * (w.n("ease_off") if vel.length() < 3.0 else 1.0)
	stamina = clampf(stamina + (-w.n("sprint_drain") if sprinting else rest) * Sim.DT, 0.0, 1.0)
	if stamina <= 0.0:
		winded = true
	elif stamina > w.n("winded_until"):
		winded = false
	back_face = lerp_angle(back_face, face, 5.0 * Sim.DT)
	energy = clampf(energy - w.n("shift_drain") * (1.0 if sprinting else 0.35) * Sim.DT, 0.0, 1.0)
	pos += vel * Sim.DT
	_walls(w)


## How well they can stop at this speed: the faster, the more the shoes slide.
static func grip_at(w: Sim, speed: float) -> float:
	return w.n("brake") * (1.0 - w.n("slide") * smoothness(w, speed))


static func smoothness(w: Sim, speed: float) -> float:
	return clampf((speed - w.n("slide_from")) / (w.n("sprint_speed") - w.n("slide_from")), 0.0, 1.1)


## Walking, or just out of a jog, and turning right round with the ball: it goes between their own feet, and they turn after it (playtest, R47).
func _legs(w: Sim, i: SimInput, mv: Vector2) -> void:
	moved_t = 0.0 if vel.length() > w.n("weave_from") else minf(moved_t + Sim.DT, 1.2)      # longer than that is all the same, and it goes online in one byte
	ran_t = 0.0 if i.sprint and vel.length() > w.n("legs_speed") else minf(ran_t + Sim.DT, 1.2)
	legs_rest = maxf(legs_rest - Sim.DT, 0.0)
	if legs_t > 0.0:
		legs_t = maxf(legs_t - Sim.DT, 0.0) if has_ball else 0.0
		return
	if not has_ball or w.m != null and w.n("legs_games") <= 0.0 or st != Sim.St.RUN or legs_rest > 0.0 or i.sprint or i.shield or i.windup or windup_t > 0.0 or swing_kind != "" or hop_t > 0.0 or w.bpos.y > 0.25:
		return
	if vel.length() > w.n("legs_speed") or moved_t > w.n("legs_since") or ran_t < w.n("legs_since") or mv.length() < 0.3:
		return
	var by := angle_difference(face, mv.angle())
	var at := w.ball2() - pos
	if absf(by) < deg_to_rad(w.n("legs_turn")) or at.dot(fwd()) < 0.35 or not in_reach(w):
		return
	if absf(by) > 2.9:                                 # right behind them: round the side their broom is on
		by = absf(by) * hand
	legs_by = by
	legs_way = wrapf(face + by, -PI, PI)                  # face goes on counting when they keep turning, and a big number is rounded online
	legs_t = w.n("legs_time")
	legs_rest = legs_t + w.n("legs_rest")
	legs_sent = false
	weave_len = 0.0


## The ball's part of that: a moment for the broom to get over it, and then back between their feet to where they'll be facing.
func _through_legs(w: Sim) -> void:
	if legs_t > w.n("legs_time") - w.n("legs_wait"):
		w.bvel = Vector3(vel.x, minf(w.bvel.y, 0.0), vel.y)
		return
	if legs_sent:
		return
	legs_sent = true
	var way := Vector2.from_angle(legs_way)
	var at := pos
	var v := vel
	for _n in int(legs_t / Sim.DT):
		v = v.move_toward(way * w.n("legs_walk"), w.n("brake") * Sim.DT)
		at += v * Sim.DT
	_send(w, at + way * w.n("tap_lead_stand") + way.orthogonal() * side * -w.n("weave_mid"), legs_t)
	tap_t = legs_t


func _run(w: Sim, i: SimInput, mv: Vector2, scale: float) -> void:
	if legs_t > 0.0 and has_ball:
		vel = vel.move_toward(Vector2.from_angle(legs_way) * w.n("legs_walk"), w.n("brake") * Sim.DT)
		face = wrapf(legs_way - legs_by * smoothstep(0.0, 1.0, legs_t / w.n("legs_time")), -PI, PI)
		return
	var speed := vel.length()
	var want := mv * top_speed(w, i)
	var dv := want - vel
	if hop_t > 0.0:
		scale *= 0.15                      # no pushing off thin air
	if speed < 0.4:
		vel += dv.limit_length(w.n("accel") * gear("accel") * scale * Sim.DT)
	else:
		var dir := vel / speed
		var along := dv.dot(dir)
		# easing round a bend is fine; stopping or turning back on yourself is a slide
		var sharp := smoothstep(0.0, 1.0, maxf(1.0 - mv.dot(dir) / maxf(mv.length(), 0.01), 1.0 - mv.length()))
		var lim := lerpf(w.n("brake"), grip_at(w, speed), sharp) * gear("brake")
		if along < -0.5 and speed > 2.0 and hop_t <= 0.0:
			skid = sharp * clampf((speed - 2.0) / 1.5, 0.0, 1.0)
		if along > 0.0:
			lim = w.n("accel") * gear("accel") * (1.0 - w.n("accel_falloff") * minf(speed / w.n("sprint_speed"), 1.0))
		var d_along := clampf(along, -lim * scale * Sim.DT, lim * scale * Sim.DT)
		vel += dir * d_along + (dv - dir * along).limit_length(w.n("side_grip") * gear("grip") * (1.0 - w.n("slide") * smoothness(w, speed) * maxf(-mv.dot(dir), 0.0)) * scale * Sim.DT)
		if speed > 3.0 and d_along < -lim * Sim.DT * 0.9 and w.tick % 9 == 0:
			w.say("squeak", speed / 7.0, self)
		_may_slip(w, mv, dir, speed)
	# turn to face where you run, unless shielding; when winding up, face the target
	var goal_face := face
	if windup_t > 0.0 or swing_kind != "":
		var tgt := aim_target(w, i, "half") if swing_kind == "" else swing_target
		goal_face = (Vector2(tgt.x, tgt.z) - pos).angle()
	elif w.m and w.m.fight.on and speed < 3.4:              # nobody looks anywhere else (playtest, R42)
		goal_face = (w.m.fight.mid - pos).angle()
	elif not has_ball and speed < 3.4 and not i.sprint and w.bpos.distance_to(Vector3(pos.x, 1.0, pos.y)) < (8.0 if w.m == null else 20.0) and w.dead_t <= 0.0:
		goal_face = (w.ball2() - pos).angle()             # shuffling into place: keep your eyes on the ball
	elif mv.length() > 0.15 and not i.shield:
		goal_face = mv.angle()
	var turn := lerpf(w.n("turn_rate_slow"), w.n("turn_rate_fast"), clampf(speed / 7.0, 0.0, 1.0)) * scale * (1.0 - w.n("slide_turn") * skid)
	face = rotate_toward(face, goal_face, turn * Sim.DT)


## Slippery ice only: turn hard at more than a jog and your feet can go out from under you.
func _may_slip(w: Sim, mv: Vector2, dir: Vector2, speed: float) -> void:
	if w.n("fall_any") > 0.0 and speed > 2.5 and st == Sim.St.RUN and hop_t <= 0.0 and on_t <= 0.0 and w.dead_t <= 0.0 and w.rnd() < w.n("fall_any") * Sim.DT:
		_slips(w)
		return
	var over := speed - w.n("slip_from")
	if w.n("slip") <= 0.0 or over <= 0.0 or mv.length() < 0.5 or hop_t > 0.0 or w.dead_t > 0.0:
		return
	var turn := rad_to_deg(absf(dir.angle_to(mv)))
	if turn < w.n("slip_turn"):
		return
	var hard := clampf((turn - w.n("slip_turn")) / (150.0 - w.n("slip_turn")), 0.25, 1.0) * clampf(over / (w.n("sprint_speed") - w.n("slip_from")), 0.3, 1.2)
	if w.rnd() > w.n("slip") * hard * Sim.DT:
		return
	_slips(w)


func _slips(w: Sim) -> void:
	w.say("slip", 1.0, self)
	var down := w.rnd() < w.n("slip_fall")
	knock(w, down, Vector2.ZERO, w.n("down_time" if down else "stumble_time"), Fell.SLIP)
	if down:                               # the feet go on ahead, so they land on their back or their side
		fall_a = _room_to_fall(vel.angle() + PI + (w.rnd() - 0.5) * 2.2)


## Beside the boards and heading away from them: kick off for a burst.
func _push_off(w: Sim, mv: Vector2) -> void:
	if push_cool > 0.0 or st != Sim.St.RUN or mv.length() < 0.5 or Rink.edge(pos) < -w.n("push_range"):
		return
	var dir := mv.normalized()
	if dir.dot(-Rink.edge_normal(pos)) < 0.35 or vel.dot(dir) > 3.5:
		return
	vel = dir * w.n("push_speed") * mv.length()
	push_cool = w.n("push_cool")
	boost_t = w.n("push_boost_time")
	tap_t = 0.0
	face = rotate_toward(face, dir.angle(), 1.2)
	w.say("push", 1.0, self)


## Knocked off your feet, or off balance.
func knock(w: Sim, down: bool, push: Vector2, time: float, by: int = Fell.FALL) -> void:
	fell = by
	drop_ball(w)
	windup_t = 0.0
	swing_kind = ""
	hit_t = 0.0
	dived = false
	dive_hold = false
	vel += push
	lost_t = 0.5
	fall_a = _room_to_fall((push + vel * 0.6).angle() if (push + vel * 0.6).length() > 0.4 else face)
	st = Sim.St.DOWN if down else Sim.St.STUMBLE
	st_t = time + (up_time(w) if down else 0.0)
	w.say("fall" if down else "stumble", 1.0 if down else 0.6, self)


## A hit with the boards right behind it: they fly into them first. hit_dir keeps which way, and its length whether they end up on the ice (1) or not (half).
func throw_at_boards(w: Sim, dir: Vector2, power: float, down: bool) -> void:
	knock(w, false, Vector2.ZERO, 0.0)
	st = Sim.St.THROWN
	fall_a = dir.angle()
	hit_dir = dir * (0.5 if not down else 1.5 if power > w.n("over_from") else 1.0)
	vel = (vel - dir * vel.dot(dir)) * 0.6 + dir * clampf(maxf(vel.dot(dir), 0.0) + power * w.n("boards_push"), w.n("boards_slam") + 0.5, 7.0)
	st_t = w.n("boards_throw") / vel.length() + 0.1


## Here come the boards: flat up against them for a moment.
func _slam(w: Sim, nrm: Vector2, hard: float) -> void:
	if st == Sim.St.THROWN and hit_dir.length() > 1.25 and w.no_glass(pos):
		_go_over(w, signf(pos.y))
		return
	if st != Sim.St.THROWN:                # only shoved, but fast enough: that puts you down too
		hit_dir = nrm
		if w.m:
			w.m.may_hurt(w, self, hard * w.n("hit_boards"))
	w.say("boards_hit", clampf(hard / 6.0, 0.4, 1.0) * (1.0 if hit_dir.length() > 0.75 else 0.7), self)
	st = Sim.St.PINNED
	st_t = w.n("boards_pin") * (1.0 if hit_dir.length() > 0.75 else 0.5)
	fall_a = nrm.angle()
	lost_t = 0.5
	vel *= 0.3


## Hit hard, and nothing there but the boards: over they go (playtest, R46). They lie there for a moment and climb back.
func _go_over(w: Sim, s: float) -> void:
	knock(w, true, Vector2.ZERO, w.n("over_lie"), Fell.BIG)
	over = s
	var along := vel.x if absf(vel.x) > 0.2 else cos(face)
	fall_a = Vector2(signf(along) if along != 0.0 else 1.0, s * 0.3).angle()
	vel = Vector2(clampf(vel.x, -1.5, 1.5), 0.0)
	w.say("over_boards", 1.0, self)
	if w.m:
		w.m.went_over(w, self)


## 0 to 1: through the air to the other side.
func over_k(w: Sim) -> float:
	return clampf((w.n("over_lie") + w.n("up_time") - st_t) / w.n("over_fly"), 0.0, 1.0)


func _climb_back(w: Sim) -> void:
	st = Sim.St.RUN
	st_t = 0.0
	on_t = w.n("over_climb")
	lost_t = on_t
	pos.y = over * w.n("over_in")
	face = -over * PI * 0.5
	back_face = face
	vel = Vector2.ZERO


## Which way they come off the boards: a little out, mostly along them.
func _off_boards() -> Vector2:
	var nrm := Rink.edge_normal(pos)
	var along := nrm.orthogonal()
	var way := vel.dot(along) if absf(vel.dot(along)) > 0.15 else fwd().dot(along)
	return along * (1.0 if way >= 0.0 else -1.0) * 0.8 - nrm * 0.55


func _after_boards(w: Sim, push: Vector2) -> void:
	var down := hit_dir.length() > 0.75
	knock(w, down, push, maxf(w.n("hit_down_time") - w.n("boards_pin"), 0.1) if down else w.n("stumble_time"), Fell.BOARDS)


## Which way there's room to land: the way they were going, or along the boards if those are in the way.
func _room_to_fall(want: float) -> float:
	for k in 7:
		for s: float in [1.0, -1.0]:
			var a := wrapf(want + s * k * PI / 7.0, -PI, PI)
			if Rink.edge(pos + Vector2.from_angle(a) * 1.75) < -HALF:
				return a
	return want


func drop_ball(w: Sim) -> void:
	if has_ball:
		has_ball = false
		if w.carrier == idx:
			w.carrier = -1


func _walls(w: Sim) -> void:
	if over != 0.0:
		pos = Vector2(clampf(pos.x, 10.0 - Rink.HALF_LEN, Rink.HALF_LEN - 10.0), over * lerpf(Rink.HALF_WID - EDGE, Rink.HALF_WID + w.n("over_out"), smoothstep(0.1, 0.95, over_k(w))))
		return
	var e := Rink.edge(pos)
	if e > -EDGE:
		var nrm := Rink.edge_normal(pos)
		pos -= nrm * (e + EDGE)
		var vn := vel.dot(nrm)
		if vn > 0.0:
			vel -= nrm * vn * 1.1
			if st == Sim.St.THROWN or st == Sim.St.STUMBLE and lost_t > 0.0 and vn > w.n("boards_slam"):      # hit or shoved into the boards
				_slam(w, nrm, vn)
			elif vn > 2.5:
				w.say("body_board", vn / (7.0 if vn > 5.0 else 12.0), self)
	if lying():                                      # stretched out: the far end stops at the boards too
		var tip := pos + Vector2.from_angle(fall_a) * lerpf(1.75, 0.35, getting_up(w))
		var over := Rink.edge(tip) + HALF * (1.0 - getting_up(w))
		if over > 0.0:
			var n2 := Rink.edge_normal(tip)
			pos -= n2 * minf(over, 0.09)
			vel -= n2 * maxf(vel.dot(n2), 0.0)
	# both nets
	if absf(pos.x) > Rink.GOAL_X - (2.0 if lying() else 0.6) and absf(pos.y) < (3.2 if lying() else 2.0):
		var sd := signf(pos.x)
		var c := Vector2(sd * (Rink.GOAL_X + Rink.GOAL_DEPTH * 0.5), 0)
		if w.m and w.m.net_off == sd:
			c += Vector2(w.m.net_x, w.m.net_y)
		var half := Vector2(Rink.GOAL_DEPTH * 0.5 + 0.03, Rink.GOAL_HALF + 0.06)
		var d := pos - c
		var near := Vector2(clampf(d.x, -half.x, half.x), clampf(d.y, -half.y, half.y))
		var off := d - near
		if off.length() < 0.3:
			if off.length() < 0.001:
				off = Vector2(-sd, 0) * 0.001
			var nn := off.normalized()
			pos = c + near + nn * 0.3
			var hard := -vel.dot(nn) * (1.0 if st == Sim.St.RUN else w.n("net_off_body"))      # a whole body sliding into it, or somebody who can still put a hand out
			if w.m and hard > w.n("net_off_from"):
				w.m.into_net(w, self, sd, near, -nn * hard)
			vel -= nn * minf(vel.dot(nn), 0.0)
		if lying():
			_body_at_net(w, sd, c, half)
	for g: Goalie in w.goalies:
		var g2 := pos - g.pos
		if g2.length_squared() < 0.62 * 0.62:
			var gn := g2.normalized() if g2.length() > 0.001 else Vector2(-g.side, 0)
			pos = g.pos + gn * 0.62
			vel -= gn * minf(vel.dot(gn), 0.0)


## Stretched out by a net: the rest of the body doesn't go through it either. It eases them off, like at the boards.
func _body_at_net(w: Sim, sd: float, c: Vector2, half: Vector2) -> void:
	var long := lerpf(1.6, 0.35, getting_up(w))
	for k: float in [0.5, 1.0]:
		var d := pos + Vector2.from_angle(fall_a) * long * k - c
		var deep := half + Vector2(0.15, 0.15) - d.abs()
		if deep.x <= 0.0 or deep.y <= 0.0:
			continue
		var out := Vector2(signf(d.x), 0) if deep.x < deep.y else Vector2(0, signf(d.y))
		var hard := -vel.dot(out) * w.n("net_off_body")
		if w.m and hard > w.n("net_off_from"):
			w.m.into_net(w, self, sd, d.clamp(-half, half), -out * hard)
		pos += out * minf(minf(deep.x, deep.y), 0.09)
		vel -= out * minf(vel.dot(out), 0.0)
		return


# ---------------------------------------------------------------- hitting
## The goalie or referee somebody is going straight for, or 0. Only for people: the computer knows better.
func _other(w: Sim, i: SimInput) -> int:
	if w.m == null or not w.m.r.hit_others or w.contact == "none" or not w.person(idx) or w.m.phase != Match.Ph.PLAY or w.dead_t > 0.0 or w.m.ps >= 0:
		return 0
	if st != Sim.St.RUN or has_ball or hit_t > 0.0 or hit_cool > 0.0 or recover_t > 0.0 or swing_kind != "" or on_t > 0.0:
		return 0
	var far := w.n("hit_other_seek")
	var dir := fwd()
	if i.has_point:
		dir = (Vector2(i.point.x, i.point.z) - pos).normalized()
	elif i.aim.length() > 0.3:
		dir = i.aim.normalized()
	var theirs := w.carrier >= 0 and w.runners[w.carrier].team != team
	var best := w.n("hit_other_cone")
	var pick := 0
	for k in 4:
		var at := Vector2.ZERO
		if k < 2:
			var g: Goalie = w.goalies[k]
			if g.team == team or g.off == Goalie.OFF or g.off == Goalie.WANTED or g.flat_t > 0.0:
				continue
			if g.hold > 0.0 and g.kept < w.n("hit_goalie_held"):
				continue                       # they've only just got it: that press was a shot
			if g.hold <= 0.0 and (w.ball2().distance_to(g.pos) < w.n("hit_goalie_ball") or not theirs and w.ball2().distance_to(pos) < w.n("hit_other_ball")):
				continue                       # the ball's around the net, whoever has it: that's a shot too (playtest, R37)
			at = g.pos
		else:
			var f: Ref = w.refs[k - 2]
			if f.down_t > 0.0 or not theirs and not w.held() and w.ball2().distance_to(pos) < w.n("hit_other_ball"):
				continue
			at = f.pos
		var to := at - pos
		var off := absf(dir.angle_to(to))
		if to.length() < far and off < best:
			best = off
			pick = k + 1
	if pick > 0:                               # a player in about the same place: it's them you're after
		for q: Runner in w.runners:
			if q.team != team and not q.out and not q.lying() and q.pos.distance_to(pos) < w.n("hit_seek") and absf(dir.angle_to(q.pos - pos)) < best + 0.3:
				return 0
	return pick


## Shoot, pressed while an opponent had the ball: that was to hit them, whatever has happened to the ball since (playtest, R43). It was going down the ice as a shot
## if the ball came loose, or was suddenly yours, just before the button came up. True = hit them now. A press that isn't a hit any more, but can't be meant as a shot either, does nothing.
func _press_for_hit(w: Sim, i: SimInput) -> bool:
	var foe := w.carrier >= 0 and w.runners[w.carrier].team != team
	if i.windup and windup_t == 0.0 and (foe or _had_it(w, w.n("hit_seek")) != null):
		for_hit = true
	if for_hit:
		if i.release_shot:
			i.release_shot = false
			i.wrist = true
		elif not i.windup or not foe and _had_it(w, 99.0) == null:      # let go, or it hasn't been theirs for a while: a real shot can begin
			for_hit = false
		i.windup = false
		if not i.wrist:
			return false
		for_hit = false
	if not i.wrist or foe:                     # they still have it: the usual way
		return false
	var q := _had_it(w, w.n("hit_seek"))
	if q == null:
		return false
	i.wrist = false
	return hit_cool <= 0.0 and recover_t <= 0.0 and w.contact != "none" and absf(_hit_way(i).angle_to(q.pos + q.vel * 0.18 - pos)) < 0.8


## The nearest opponent who had the ball a moment ago: too short for anybody to have seen it and pressed something else.
func _had_it(w: Sim, far: float) -> Runner:
	var best: Runner = null
	for q: Runner in w.runners:
		if q.team != team and not q.out and not q.lying() and q.since_ball < w.n("hit_means") and q.pos.distance_to(pos) < far:
			best = q
			far = q.pos.distance_to(pos)
	return best


## You've just been given this one. If they were about to run into whoever has the ball they finish that, or they'd pull up beside them while you find out
## who you are now (playtest, R44). Only when it was as good as sure, and never from behind: that would be your penalty.
func taken_over(w: Sim) -> void:
	go_t = 0.0
	if w.m == null or w.m.phase != Match.Ph.PLAY or w.dead_t > 0.0 or w.m.ps >= 0 or w.held() or w.contact == "none" or w.carrier < 0:
		return
	var q := w.runners[w.carrier]
	if q.team == team or out or st != Sim.St.RUN or hit_t > 0.0 or hit_cool > 0.0 or recover_t > 0.0 or on_t > 0.0 or q.on_t > 0.0 or vel.length() < w.n("go_speed"):
		return
	var to := q.pos - pos
	var rel := vel - q.vel
	if to.length() > w.n("go_far") or rel.dot(to.normalized()) < w.n("go_closing") or _at_back(q):
		return
	var when := to.dot(rel) / rel.length_squared()
	if when < w.n("go_time") and (to - rel * when).length() < w.n("go_miss"):
		go_t = w.n("go_time")
		go_at = q.idx


func _at_back(q: Runner) -> bool:
	return q.fwd().dot((q.pos - pos).normalized()) > 0.6


## What they do with it: on into the hit. Any shot, pass or dive of yours is what counts instead, and so is running the other way once you've had a moment.
func go_on(w: Sim, i: SimInput) -> SimInput:
	go_t = maxf(go_t - Sim.DT, 0.0)
	var q := w.runners[go_at]
	var to := q.pos + q.vel * 0.15 - pos
	var yours := i.wrist or i.windup or i.release_shot or i.pass_power >= 0.0 or i.flip_power >= 0.0 or i.dive or i.knee or i.shield
	var away := i.move.length() > 0.5 and absf(i.move.angle_to(to)) > 1.6 and go_t < w.n("go_time") - w.n("go_notice")
	if yours or away or st != Sim.St.RUN or hit_t > 0.0 or hit_cool > 0.0 or w.dead_t > 0.0 or w.held() or q.out or q.lying() or w.carrier != q.idx and (w.carrier >= 0 or q.since_ball > 0.3) or _at_back(q):
		go_t = 0.0
		return i
	var o := i.copy()
	o.move = to.normalized()
	o.aim = o.move
	o.has_point = true
	o.point = Vector3(pos.x + to.x, 0.1, pos.y + to.y)
	o.sprint = i.sprint or vel.length() > w.n("jog_speed")
	o.poke = false
	o.kick = false
	o.wrist = w.carrier == q.idx and to.length() < w.n("go_hit")
	return o


func _hit_way(i: SimInput) -> Vector2:
	if i.has_point:
		return (Vector2(i.point.x, i.point.z) - pos).normalized()
	return i.aim.normalized() if i.aim.length() > 0.3 else fwd()


func _start_hit(w: Sim, i: SimInput, on := 0) -> void:
	hit_on = on
	for_hit = false
	var dir := _hit_way(i)
	var best := w.n("hit_seek")
	if on > 0:
		var g: Goalie = w.goalies[on - 1] if on < 3 else null
		dir = ((g.pos + g.vel * 0.15 if g else w.refs[on - 3].pos + w.refs[on - 3].vel * 0.15) - pos).normalized()
	for q: Runner in w.runners:                # lean toward the opponent you're clearly going for
		if on > 0 or q.team == team or q.out or q.lying():
			continue
		var to := q.pos + q.vel * 0.18 - pos
		if to.length() < best and absf(dir.angle_to(to)) < 0.8:
			best = to.length()
			dir = to.normalized()
	note_backs(w)
	hit_dir = dir
	hit_t = w.n("hit_time")
	hit_cool = w.n("hit_cool")
	face = dir.angle()
	vel = dir * maxf(vel.dot(dir) + w.n("hit_step"), w.n("hit_speed"))
	windup_t = 0.0
	swing_kind = ""
	w.say("hit_go", 1.0, self)


func note_backs(w: Sim) -> void:
	backs = 0
	if w.m == null:
		return
	var square := float(w.m.r.behind_square) - 0.25
	for q: Runner in w.runners:
		var to := (q.pos - pos).normalized()
		if q.team != team and q.fwd().dot(to) > square and Vector2.from_angle(q.back_face).dot(to) > square:
			backs |= 1 << q.idx


func _lunge(w: Sim) -> void:
	hit_t -= Sim.DT
	vel = vel.move_toward(hit_dir * vel.length(), 6.0 * Sim.DT)
	if hit_t <= 0.0:                           # missed: you're out of the play for a moment
		recover_t = w.n("hit_recover")


# ---------------------------------------------------------------- diving and the trick shot
func _start_dive(w: Sim, mv: Vector2) -> void:
	var dir := mv.normalized() if mv.length() > 0.3 else fwd()
	var to := w.ball2() + w.ballv2() * 0.25 - pos          # go for the ball if it's roughly that way
	if to.length() < w.n("dive_seek" if w.carrier < 0 or w.runners[w.carrier].team == team else "dive_seek_held") and to.length() > 0.2 and absf(dir.angle_to(to)) < 0.9:
		dir = to.normalized()
	face = dir.angle()
	fall_a = face
	vel = dir * maxf(vel.dot(dir) + 1.0, w.n("dive_speed"))
	drop_ball(w)
	dived = true
	dive_hold = false
	dive_try = false
	dive_past = w.carrier >= 0 and w.runners[w.carrier].team != team and w.rnd() < w.n("dive_past")
	st = Sim.St.DIVE
	st_t = w.n("dive_time")
	windup_t = 0.0
	swing_kind = ""
	w.say("dive", 1.0, self)


## Lying down: trap a ball you can reach, keep it on the broom, or sweep it away.
func _dive_ball(w: Sim, i: SimInput) -> void:
	if w.held() or w.dead_t > 0.0:
		dive_hold = false
		return
	var up := 1.0 - getting_up(w)
	var spot := pos + fwd() * lerpf(1.2, 2.1, up)
	if w.carrier >= 0 and w.runners[w.carrier].team != team:
		_dive_at(w)
		return
	if not dive_hold and lost_t <= 0.0 and w.bpos.y < 0.7 and w.ball2().distance_to(pos + fwd() * w.n("dive_reach")) < w.n("dive_radius"):
		w.free_ball(self)
		dive_hold = true
		w.touch(self, "broom")
		w.shot_live = false
		w.say("tap", 1.0, self)
		w.say("dive_got", 1.0, self)
	if not dive_hold:
		return
	if w.carrier >= 0 or w.ball2().distance_to(spot) > 1.8:      # someone took it off you
		dive_hold = false
		return
	if i.pass_power >= 0.0 or i.wrist or i.kick or i.release_shot:
		var to := aim_target(w, i, "pass")
		var d := _wide_of_ours(w, (Vector2(to.x, to.z) - w.ball2()).normalized() * w.n("dive_sweep_speed"))
		w.bvel = Vector3(d.x, 0.4, d.y)
		dive_hold = false
		lost_t = 0.5
		w.touch(self, "broom")
		w.sent(self)
		w.say("strike", 0.45, self)
		return
	var v := _off_our_line(w, ((spot - w.ball2()) * 9.0 + vel).limit_length(vel.length() + 5.0))
	w.bvel = Vector3(v.x, minf(w.bvel.y, 0.0), v.y)


## Diving at somebody who has the ball: one go at it, not a sure thing. Mostly it's knocked loose, now and then the diver has it (playtest, R31).
func _dive_at(w: Sim) -> void:
	var c: Runner = w.runners[w.carrier]
	if dive_try or w.bpos.y > 0.7 or w.ball2().distance_to(pos + fwd() * w.n("dive_reach")) > w.n("dive_radius_held"):
		return
	dive_try = true
	if w.rnd() > w.n("dive_steal") * skill("defend", 0.08) / c.skill("control", 0.08) * (w.n("dive_shielded") if _shielded(w) else 1.0):
		w.say("whiff", 0.6, self)
		return
	w.free_ball(null)
	c.lost_t = 0.45
	if w.rnd() < w.n("dive_keep"):
		dive_hold = true
		w.touch(self, "broom")
		w.shot_live = false
		w.say("tap", 1.0, self)
		w.say("dive_got", 1.0, self)
		return
	lost_t = 0.5
	var v := _wide_of_ours(w, fwd().rotated((w.rnd() - 0.5) * 2.4) * w.n("dive_knock") + vel * 0.3)
	w.bvel = Vector3(v.x, 0.3, v.y)
	w.touch(self, "broom")
	w.say("tap", 1.0, self)
	w.say("poked", 1.0, self)


## Hand-pass trick shot: slide on your knees, push the ball by hand from one side right across to the broom on the other, and sweep it with the broom flat on the ice.
func _start_knees(w: Sim) -> void:
	w.free_ball(null)
	st = Sim.St.KNEES
	st_t = 0.0
	knee_side = hand                   # the broom goes out on its own side, the free hand has the other
	knee_struck = false
	windup_t = 0.0
	swing_kind = ""
	w.touch(self, "hand")
	w.say("knees", 1.0, self)
	w.say("hand", 0.6, self)


func _step_knees(w: Sim, i: SimInput) -> void:
	st_t += Sim.DT
	vel = vel.move_toward(Vector2.ZERO, w.n("knee_slide") * Sim.DT)
	if knee_struck:
		if st_t > w.n("knee_up_time"):
			st = Sim.St.RUN
		return
	if w.held() or w.dead_t > 0.0 or w.carrier >= 0 or w.ball2().distance_to(pos) > 2.9 or w.bpos.y > 0.7:
		knee_struck = true                 # ball's gone: just get up
		st_t = 0.0
		return
	var set_t := w.n("knee_set_time")                  # out beside the free hand first
	var k := smoothstep(0.0, 1.0, clampf((st_t - set_t) / w.n("knee_push_time"), 0.0, 1.0))
	var spot := pos + fwd() * (0.52 + 0.12 * sin(PI * k)) + right() * knee_side * lerpf(-w.n("knee_from"), w.n("knee_reach"), k)
	var over := Rink.edge(spot) + 0.12
	if over > 0.0:                         # no room there: as far as the boards
		spot -= Rink.edge_normal(spot) * over
	var v := ((spot - w.ball2()) * 22.0 + vel).limit_length(vel.length() + 10.0)
	w.bvel = Vector3(v.x, minf(w.bvel.y, 0.0), v.y)
	if st_t > set_t + w.n("knee_push_time") and (not i.knee or st_t > w.n("knee_hold_max")):
		swing_aim = i.aim
		swing_target = aim_target(w, i, "wrist")
		swing_target.y = minf(swing_target.y, 0.55)      # a flat broom can't lift it much
		_strike(w, "knee")
		knee_struck = true
		st_t = 0.0


# ---------------------------------------------------------------- broom, feet and hands on the ball
func can_play(w: Sim) -> bool:
	return st == Sim.St.RUN and not w.held() and w.dead_t <= 0.0 and hit_t <= 0.0


func in_reach(w: Sim, extra := 0.0, soon := 0.0) -> bool:
	var b := w.ball2() + (w.ballv2() - vel) * soon
	var r := w.n("reach") * gear("reach") + extra
	# out in front, or close by on any side (the broom can drag it round in a turn)
	return b.distance_squared_to(pos + fwd() * 0.6) < r * r or b.distance_squared_to(pos) < w.n("reach") * w.n("reach") * 1.44


func step_hands(w: Sim, i: SimInput) -> void:
	lost_t = maxf(lost_t - Sim.DT, 0.0)
	poke_cool = maxf(poke_cool - Sim.DT, 0.0)
	trap_t = maxf(trap_t - Sim.DT, 0.0)
	poke_t = maxf(poke_t - Sim.DT, 0.0)
	fed_t = maxf(fed_t - Sim.DT, 0.0)
	rest_t = maxf(rest_t - Sim.DT, 0.0)
	nudge_t = maxf(nudge_t - Sim.DT, 0.0)
	lean = i.move
	if windup_t > 0.0 or has_ball and swing_kind in SWUNG:
		side = move_toward(side, (signf(side) if side != 0.0 else hand) * 0.75, 5.0 * Sim.DT)      # the ball stays on the side it was on, also the backhand (playtest, R48)
	elif i.side != 0.0:
		side = move_toward(side, i.side * 0.75, 5.0 * Sim.DT)
	var knee_now := i.knee and not knee_was
	knee_was = i.knee
	if i.wrist:
		var other := _other(w, i)
		if other > 0:
			i.wrist = false
			_start_hit(w, i, other)
			return
	if not can_play(w):
		for_hit = false
		drop_ball(w)
		return
	if w.m and w.person(idx) and _press_for_hit(w, i):
		_start_hit(w, i)
		return
	var low := w.bpos.y < 0.45
	var free := w.carrier < 0 or w.carrier == idx
	if knee_now and low and free and in_reach(w, 0.3) and swing_kind == "":
		_start_knees(w)
		return
	if has_ball:
		_keep(w, i, low)
		return
	# no ball
	var foe := w.carrier >= 0 and w.runners[w.carrier].team != team
	if i.wrist and (foe or w.m and w.m.pays(w, self, i) or _clears(w, i)) and hit_cool <= 0.0 and w.contact != "none" and recover_t <= 0.0:
		i.wrist = false
		_start_hit(w, i)
		return
	if i.wrist and foe and w.contact == "none":             # no hitting in this game: go for the ball instead
		i.wrist = false
		i.poke = true
	if i.wrist and foe:                                     # just missed one: a swing now would only send their ball down the ice
		i.wrist = false
	if i.kick:
		trap_t = 0.25
		_maybe_jump(w)
	if i.poke and poke_cool <= 0.0:
		poke_t = w.n("poke_time")
		poke_cool = w.n("poke_cool")
		w.say("whiff", 0.4, self)
		_stick_check(w)
	if w.m and w.shot_live and w.last_team == team and w.last_by != idx:
		if _tip(w):
			return
		if w.ballv2().length() > 8.0 and pos.distance_to(Vector2(Rink.GOAL_X * att, 0)) < w.n("tip_range"):
			return                         # our own shot on its way in: don't stop it
	if lost_t > 0.0:
		return
	if poke_t > 0.0 and poke_t < w.n("poke_time") - w.n("poke_wait") and low and in_reach(w, w.n("poke_reach")) and not _shielded(w):
		_poke(w, i)
		return
	if trap_t > 0.0 and w.bpos.y < 2.35 + hop_y() and w.bpos.y > 0.3 and free and w.ball2().distance_to(pos) < 1.25:
		var to := vel + (pos + fwd() * 0.7 - w.ball2()) * 2.0
		if i.has_point and not w.person(idx):      # the computer, forgetting itself: batted over to a teammate. That's a hand pass
			to = (Vector2(i.point.x, i.point.z) - w.ball2()).limit_length(1.0) * w.n("bat_speed")
		to = _off_our_line(w, to)
		w.touch(self, "hand" if w.bpos.y > 0.9 else "kick")
		w.shot_live = false
		w.bvel = Vector3(to.x, minf(w.bvel.y, -3.0), to.y)
		trap_t = 0.0
		w.say("hand", 0.7, self)
		return
	if not low or not in_reach(w) or w.loose_t > 0.0 and w.last_by != idx:
		return
	if not free:                       # someone has it: only a ball that's got away from them is yours
		var c: Runner = w.runners[w.carrier]
		var theirs := w.ball2().distance_to(c.pos)
		if for_hit or c.team == team or theirs < w.n("steal_gap") or w.ball2().distance_to(pos) > theirs - 0.35:
			return
	var rel := w.ballv2() - vel
	if w.last_team != team and w.last_team >= 0 and rel.length() > w.n("cut_off_speed"):
		# someone else's pass or shot: you only stop it if it's really coming at your broom
		if not _at_broom(w, w.ball2(), rel):
			return
	var ours := w.last_team == team and w.last_by != idx and w.last_by >= 0 and not w.shot_live
	if rel.length() < w.n("pass_trap" if ours else "trap_speed"):
		var v := _off_our_line(w, vel + rel * w.n("trap_soften"))
		var fed := w.last_team == team and w.last_by != idx and w.last_by >= 0 and rel.length() > 3.5
		w.bvel = Vector3(v.x, minf(w.bvel.y, 0.0), v.y)
		_gain(w, "broom")
		fed_t = w.n("one_timer_time") if fed else 0.0
	else:                              # too hot to handle: it bobbles away
		var b := _wide_of_ours(w, vel + rel.rotated(w.spread() * 0.6) * 0.35)
		w.bvel = Vector3(b.x, 1.6, b.y)
		w.touch(self, "broom")
		lost_t = 0.25
		w.say("strike", 0.35, self)


## A ball going by this fast: does it really come at the broom?
func _at_broom(w: Sim, b: Vector2, rel: Vector2) -> bool:
	var mid := pos + fwd() * 0.55 - b
	return mid.dot(rel) >= 0.0 and absf(rel.normalized().cross(mid)) <= w.n("cut_off_reach") * _ready_for(w)


## How soon (seconds) this one gets a broom on the loose ball if both keep going like this, or -1. Only the picture asks: so the broom is there in time.
func meets_in(w: Sim) -> float:
	if not can_play(w) or w.carrier == idx or w.ball2().distance_squared_to(pos) > 100.0:
		return -1.0
	var c: Runner = w.runners[w.carrier] if w.carrier >= 0 else null
	if c and c.team == team:
		return -1.0
	if w.shot_live and w.last_team == team and w.last_by != idx and w.ballv2().length() > 8.0:
		return -1.0                        # our own shot: leave it
	var wait := maxf(lost_t, w.loose_t if w.last_by != idx else 0.0)
	var rel := w.ballv2() - vel
	for k in 13:
		var t := k * 0.03
		var y := w.bpos.y + w.bvel.y * t - 0.5 * w.n("gravity") * t * t
		if t < wait or y > 0.45 or not in_reach(w, 0.0, t):
			continue
		if c:                              # somebody has it: only once it's got away from them
			var b := w.ball2() + w.ballv2() * t
			var theirs := b.distance_to(c.pos + c.vel * t)
			if theirs < w.n("steal_gap") or b.distance_to(pos + vel * t) > theirs - 0.35:
				continue
		if w.last_team != team and w.last_team >= 0 and rel.length() > w.n("cut_off_speed") and not _at_broom(w, w.ball2() + rel * t, rel):
			return -1.0
		return t
	return -1.0


## Would a ball going this way end up at their own net? From further out than `far` it doesn't matter.
func at_ours(w: Sim, v: Vector2, far: float) -> bool:
	var b := w.ball2()
	var gap := b.x * att + Rink.GOAL_X                 # how far out from their own goal line
	return gap >= 0.0 and gap < far and v.x * att < -0.5 and absf(b.y + v.y / absf(v.x) * gap) <= w.n("block_wide")


## A ball they only got a piece of, or hit the wrong way: it goes wide of their own net, not on into it.
func _wide_of_ours(w: Sim, v: Vector2) -> Vector2:
	if not at_ours(w, v, 99.0):
		return v
	var b := w.ball2()
	var gap := b.x * att + Rink.GOAL_X
	var at := b.y + v.y / absf(v.x) * gap              # where it would get to
	var wide := w.n("block_wide")
	var way := signf(at if gap > 3.0 or absf(b.y) < 0.05 else b.y)
	return Vector2(-gap * att, (way if way != 0.0 else 1.0) * wide - b.y).normalized() * v.length()


## Playing the ball right in front of their own net: it never goes over the line off their own broom.
func _off_our_line(w: Sim, v: Vector2) -> Vector2:
	var b := w.ball2()
	var gap := b.x * att + Rink.GOAL_X
	if gap < -w.n("ball_radius") or gap > 2.5 or v.x * att >= 0.0:
		return v
	var at := b.y + v.y * minf(gap / maxf(absf(v.x), 0.1), 0.5)
	if minf(absf(at), absf(b.y)) > Rink.GOAL_HALF + 0.15:
		return v
	return Vector2(maxf(v.x * att, -maxf(gap - 0.3, 0.0) * 4.0) * att, v.y)


## Nobody can get a broom to a pass the moment it's hit from right beside them. 1 = they've had time to see it.
func _ready_for(w: Sim) -> float:
	if w.pass_for < 0:
		return 1.0
	return lerpf(w.n("cut_off_sudden"), 1.0, clampf(w.pass_age / w.n("cut_off_react"), 0.0, 1.0))


## Dribbling: the ball is loose between touches.
func _keep(w: Sim, i: SimInput, low: bool) -> void:
	if w.ball2().distance_to(pos) > w.n("keep_range") or w.bpos.y > 0.9:
		drop_ball(w)
		w.say("lost", 1.0, self)
		return
	if legs_t > 0.0:
		_through_legs(w)
		return
	# the ball goes round you, and only through your legs when you mean it
	var off := w.ball2() - pos
	if off.length() < w.n("ball_body_gap") and w.bpos.y < 0.9:
		var pushed := pos + (off.normalized() if off.length() > 0.01 else fwd()) * w.n("ball_body_gap")
		var to := Vector3(pushed.x, w.bpos.y, pushed.y)
		if not w.through_net(w.bpos, to):           # not through the side of the net
			w.bpos = to
	tap_t -= Sim.DT
	if windup_t > w.n("windup_settle") or swing_kind in ["half", "full", "golf"]:
		_roll_along(w, i)
		return
	# at a jog you touch the ball round with you; at a sprint it's too far ahead
	var speed := vel.length()
	if speed > 0.8 and speed < w.n("jog_speed") + 0.3 and i.move.length() > 0.3 and absf(i.move.angle_to(vel)) > 0.5:
		tap_t = minf(tap_t, 0.05)
	# setting up a drive or shielding: reach out and settle the ball first
	# at a sprint the ball runs further out, so the lunge for the next tap is longer too
	var extra := w.n("sprint_tap_reach") * clampf((speed - w.n("jog_speed")) / 1.2, 0.0, 1.0)
	if windup_t > 0.0 or i.shield:
		extra = 0.9
	# about to roll out of reach: get a touch on it now
	if low and in_reach(w, extra) and not in_reach(w, extra, w.n("tap_foresight")):
		tap_t = 0.0
	if _weaves(w, i, low):
		_weave(w, i)
		return
	weave_len = 0.0
	if tap_t <= 0.0 and low and in_reach(w, extra):
		_tap(w, i)
	elif low and not (i.sprint and not winded) and _getting_away(w):
		_gather(w, i)


## Walking or running along with it, with nothing else going on: tapping it from side to side.
func _weaves(w: Sim, i: SimInput, low: bool) -> bool:
	weave_t = minf(weave_t + Sim.DT, 9.0)
	var speed := vel.length()
	return weave_t >= 0.0 and (w.m == null or w.n("weave_games") > 0.0) and low and windup_t <= 0.0 and swing_kind == "" and not i.shield and not i.windup \
		and speed > w.n("weave_from") and speed < w.n("jog_speed") + 0.3 and not (i.sprint and not winded) and in_reach(w)


func _weave(w: Sim, i: SimInput) -> void:
	var run := clampf((vel.length() - 2.0) / (w.n("jog_speed") - 2.0), 0.0, 1.0)
	var lead := lerpf(w.n("tap_lead_stand"), w.n("tap_lead_jog"), run)
	var mid := side * w.n("weave_mid")
	var going := vel.lerp(i.move.limit_length(1.0) * maxf(vel.length(), 1.0), 0.35)
	var left := weave_len - weave_t
	if weave_len > 0.0:                                # still coming to where the broom waits for it?
		var there := w.ball2() + w.ballv2() * maxf(left, 0.0) - pos - going * maxf(left, 0.0)
		if Vector2(there.dot(fwd()) - lead, there.dot(right()) - weave_to).length() > w.n("weave_slack"):
			weave_len = 0.0
			weave_t = -w.n("weave_rest")
			tap_t = 0.0
			_tap(w, i)
			return
	tap_t = maxf(left, 0.0)
	if weave_len > 0.0 and left > 0.0:
		return
	var at := (w.ball2() - pos).dot(right())
	weave_len = lerpf(w.n("weave_time"), w.n("weave_time_run"), run)
	weave_t = 0.0
	weave_to = mid - signf(at - mid + 0.001) * lerpf(w.n("weave_wide"), w.n("weave_wide_run"), run)
	_send(w, pos + going * weave_len + fwd() * lead + right() * weave_to, weave_len)


## The broom is up behind them for a big swing, so nothing touches the ball: it just rolls along to where the swing comes down.
func _roll_along(w: Sim, i: SimInput) -> void:
	var way := _shot_way(w, i)
	var target := pos + way * w.n("windup_lead") + Vector2(-way.y, way.x) * side * w.n("windup_across")
	var over := Rink.edge(target) + 0.12
	if over > 0.0:
		target -= Rink.edge_normal(target) * over
	var to := _off_our_line(w, vel + (target - w.ball2()) * w.n("windup_roll"))
	to = w.ballv2().move_toward(to, w.n("windup_push") * Sim.DT)
	w.bvel = Vector3(to.x, w.bvel.y, to.y)


## Your ball is a long step away and not coming back to you, with nobody else closer to it.
func _getting_away(w: Sim) -> bool:
	var off := w.ball2() - pos
	var gap := off.length()
	if gap < w.n("gather_from") or gap > w.n("gather_reach") or off.dot(fwd()) < -w.n("gather_back") or (w.ballv2() - vel).dot(off) < -gap * w.n("gather_slow"):
		return false
	for q: Runner in w.runners:
		if q.team != team and not q.out and not q.lying() and w.ball2().distance_to(q.pos) < gap - 0.35:
			return false
	return true


## Off a sprint or out of a turn: stretch out and draw it back in to where you can play it.
func _gather(w: Sim, i: SimInput) -> void:
	var time := w.n("gather_time")
	var to := pos + vel.lerp(i.move.limit_length(1.0) * maxf(vel.length(), 1.0), 0.35) * time + fwd() * w.n("tap_lead_jog") + right() * side * 0.4
	var v := _off_our_line(w, ((to - w.ball2()) / time).limit_length(vel.length() + 6.0))
	w.bvel = Vector3(v.x, 0.0, v.y)
	w.touch(self, "broom")
	tap_t = time * 0.7
	w.say("tap", 0.5, self)


## E on a ball that's up out of reach: jump for it. A person always jumps (playtest, R48), unless there's a ball to knock down or at their feet.
func _maybe_jump(w: Sim) -> void:
	var there := w.carrier < 0 and (w.bpos.y > 0.3 and w.bpos.y < 2.35 and w.ball2().distance_to(pos) < 1.25 or w.bpos.y < 1.5 and in_reach(w, 0.3))
	if would_jump(w) or w.person(idx) and hop_t <= 0.0 and not there:
		hop_t = HOP_TIME
		trap_t = HOP_TIME
		w.say("jump", 1.0, self)


func would_jump(w: Sim) -> bool:
	if hop_t > 0.0 or w.ball2().distance_to(pos) > 3.2:
		return false
	for k in 9:                        # will it pass overhead, too high to reach standing?
		var tt := k * 0.05
		var y := w.bpos.y + w.bvel.y * tt - 4.9 * tt * tt
		var b := w.ball2() + w.ballv2() * tt
		if b.distance_to(pos + vel * tt) < 1.2 and y > 2.2 and y < 3.0:
			return true
	return false


## The ball's loose and somebody's waiting to hit it: knock their broom away, and the next swing comes late and weak (playtest, R30).
func _stick_check(w: Sim) -> void:
	if w.carrier >= 0 or w.m == null or w.m.phase != Match.Ph.PLAY:
		return
	var tip := pos + fwd() * 0.7
	var best := w.n("stick_reach")
	var who: Runner = null
	for q: Runner in w.runners:
		if q.team == team or q.out or q.st != Sim.St.RUN or q.pos.distance_to(w.ball2()) > w.n("stick_ball"):
			continue
		var d := tip.distance_to(Geometry2D.get_closest_point_to_segment(tip, q.pos + q.fwd() * 0.3, q.pos + q.fwd() * 0.9))
		if d < best:
			best = d
			who = q
	if who:
		who.rest_t = maxf(who.rest_t, w.n("stick_off"))
		who.swing_kind = ""
		who.windup_t = 0.0
		w.say("tap", 1.0, self)
		w.say("stick", 1.0, self)


## In front of their own net a loose ball is enough to hit somebody who's going for it.
func _clears(w: Sim, i: SimInput) -> bool:
	if w.m == null or w.carrier >= 0 or pos.distance_to(Vector2(-Rink.GOAL_X * att, 0)) > w.n("clear_net") or in_reach(w, 0.5):
		return false
	var way := Vector2(i.point.x, i.point.z) - pos if i.has_point else i.aim
	for q: Runner in w.runners:
		if q.team != team and not q.out and not q.lying() and q.pos.distance_to(pos) < 2.4 and q.pos.distance_to(w.ball2()) < w.n("stick_ball") and way.length() > 0.3 and absf(way.angle_to(q.pos - pos)) < 0.5:
			return true
	return false


## Is the carrier's body between me and the ball?
func _shielded(w: Sim) -> bool:
	if w.carrier < 0 or w.runners[w.carrier].team == team:
		return false
	var c: Runner = w.runners[w.carrier]
	var near := Geometry2D.get_closest_point_to_segment(c.pos, pos, w.ball2())
	return near.distance_to(c.pos) < 0.3


func _poke(w: Sim, i: SimInput) -> void:
	poke_t = 0.0
	if w.carrier < 0:                  # loose ball: drag it in
		var back := _off_our_line(w, (pos + fwd() * 0.7 - w.ball2()) * 3.0 + vel)
		w.bvel = Vector3(back.x, 0.0, back.y)
		_gain(w, "broom")
		return
	var c: Runner = w.runners[w.carrier]
	if c.team == team:
		return
	w.free_ball(null)
	c.lost_t = 0.45
	var dir := i.move.normalized() if i.move.length() > 0.3 else fwd()
	var v := _wide_of_ours(w, (dir + Vector2(w.spread(), w.spread()) * 0.5).normalized() * 4.5 + vel * 0.4)
	w.bvel = Vector3(v.x, 0.3, v.y)
	w.touch(self, "broom")
	w.say("tap", 1.0, self)
	w.say("poked", 1.0, self)


## A teammate's shot going by in front of their net: get the broom on it and change its direction.
## The computer does it by skill. A person who presses poke as it goes by always gets it.
func _tip(w: Sim) -> bool:
	if w.last_team != team or w.last_by == idx or w.tip_try == idx or w.bpos.y > w.n("tip_high") or lying():
		return false
	var net := Vector2(Rink.GOAL_X * att, 0)
	var v := w.ballv2()
	if v.length() < 8.0 or pos.distance_to(net) > w.n("tip_range") or v.x * att < 3.0 or w.ball2().x * att > Rink.GOAL_X - 0.8:
		return false
	var broom := pos + fwd() * 0.7
	if w.ball2().distance_to(broom) > w.n("tip_reach"):
		return false
	var mine := w.person(idx)
	if not (mine and poke_t > 0.0):
		if mine and (broom - w.ball2()).dot(v) > 0.0:      # still coming: leave the person time to press
			return false
		w.tip_try = idx
		if w.rnd() > w.n("tip_chance") * skill("control", 0.12):
			return false
	w.tip_try = idx
	var to := Vector2(net.x, (w.rnd() * 2.0 - 1.0) * w.n("tip_spread")) - w.ball2()
	var turn := clampf(v.angle_to(to), -w.n("tip_turn"), w.n("tip_turn"))
	v = v.rotated(turn) * w.n("tip_keep")
	w.bvel = Vector3(v.x, w.rnd() * w.n("tip_lift"), v.y)
	w.touch(self, "broom")
	w.shot_away(self)
	w.say("tip", 0.8, self)
	return true


func _gain(w: Sim, how: String) -> void:
	w.free_ball(null)
	has_ball = true
	w.carrier = idx
	tap_t = 0.1
	weave_len = 0.0
	weave_t = -w.n("weave_rest")
	var at := (w.ball2() - pos).dot(right())
	if absf(at) > w.n("gain_side"):                     # it starts on the side it came in on
		side = signf(at) * clampf(absf(at) / w.n("tap_across"), 0.2, 0.75)
	w.touch(self, how)
	w.shot_live = false
	w.say("tap", 0.8, self)


func _tap(w: Sim, i: SimInput) -> void:
	var speed := vel.length()
	var jog := w.n("jog_speed")
	var time := w.n("tap_time_jog")
	var lead := lerpf(w.n("tap_lead_stand"), w.n("tap_lead_jog"), clampf(speed / jog, 0.0, 1.0))
	if speed > jog:
		var k := clampf((speed - jog) / maxf(w.n("sprint_speed") * w.n("sprint_ball_mult") - jog, 0.1), 0.0, 1.0)
		time = lerpf(time, w.n("tap_time_sprint"), k)
		lead = lerpf(lead, w.n("tap_lead_sprint"), k)
	var across := w.n("tap_across")
	if windup_t > 0.0:                                 # out where a full swing comes down, clear of your feet
		time = 0.13
		lead = w.n("windup_lead")
		across = w.n("windup_across")
	elif i.shield:
		time = 0.13
		lead = 0.6
	var going := vel.lerp(i.move.limit_length(1.0) * maxf(speed, 1.0), 0.35)     # lead it into the turn
	var way := _shot_way(w, i) if windup_t > 0.0 else fwd()
	var target := pos + going * time + way * lead + Vector2(-way.y, way.x) * side * across
	target += Vector2(w.spread(), w.spread()) * w.n("tap_noise") * clampf(speed / jog, 0.0, 1.5) * skill("control", -0.15) / gear("control")
	_send(w, target, time)


## A tap that has the ball there in that many seconds.
func _send(w: Sim, target: Vector2, time: float) -> void:
	var speed := vel.length()
	var over := Rink.edge(target) + 0.12               # beside the boards: next to them, not into them, or it rattles to and fro
	if over > 0.0:
		target -= Rink.edge_normal(target) * over
	var v := (target - w.ball2()) / time
	v += v.normalized() * w.n("roll_slow") * time * 0.5
	v = _off_our_line(w, v.limit_length(speed + 6.0))
	var strength := (v - w.ballv2()).length()
	w.bvel = Vector3(v.x, 0.35 if speed > 3.0 else 0.0, v.y)
	w.touch(self, "broom")
	tap_t = time
	if strength > 1.2:
		w.say("tap", clampf(strength / 8.0, 0.2, 1.0), self)


# ---------------------------------------------------------------- shots and passes
func aim_target(w: Sim, i: SimInput, kind: String) -> Vector3:
	if kind in SHOTS and w.m and w.person(idx) and maxf(pos.x * att, w.bpos.x * att) > w.n("shot_zone") and pos.x * att < Rink.GOAL_X - 0.3:
		return _at_their_net(w, i)
	if i.has_point:
		return i.point
	var a := i.aim if i.aim.length() > 0.2 else Vector2.ZERO
	var shot := kind in ["wrist", "half", "full", "golf"]
	var up := a.x * att                         # + is toward the net you're attacking
	if shot and pos.x * att < Rink.GOAL_X - 0.3 and (a == Vector2.ZERO or up / a.length() > -0.35):
		return Vector3(Rink.GOAL_X * att, clampf(0.45 + up * 0.8, 0.12, 1.3), clampf(a.y * 1.15, -0.88, 0.88))
	var d := a.normalized() if a != Vector2.ZERO else fwd()
	return Vector3(pos.x + d.x * 15.0, 0.3 if shot else 0.08, pos.y + d.y * 15.0)


## A person's shot past the other team's blue line goes at their net, whatever the stick, the mouse or a thumb says. That only picks the spot in it (playtest, R46).
func _at_their_net(w: Sim, i: SimInput) -> Vector3:
	var gx := Rink.GOAL_X * att
	if not i.has_point:
		var a := i.aim if i.aim.length() > 0.2 else Vector2.ZERO
		return Vector3(gx, clampf(0.45 + a.x * att * 0.8, 0.12, 1.3), clampf(a.y * 1.15, -0.88, 0.88))
	if absf(i.point.x - gx) < 0.5 and absf(i.point.z) < 1.0:           # a spot in the net already
		return i.point
	var to := Vector2(i.point.x, i.point.z) - w.ball2()
	var z := w.bpos.z + to.y / maxf(to.x * att, 0.01) * (gx - w.bpos.x) * att if to.x * att > 0.5 else i.point.z * 0.3      # where it would cross the goal line
	return Vector3(gx, 0.3, clampf(z, -0.88, 0.88))


## Where they face once they've turned to where the swing goes. They're still on their way there when the ball has to know.
func _shot_way(w: Sim, i: SimInput) -> Vector2:
	var to := aim_target(w, i, "half") if swing_kind == "" else swing_target
	return (Vector2(to.x, to.z) - pos).normalized()


## Which side of them the ball is on, or comes in on, once they face where they're shooting. Not the way they were running: somebody cutting across to
## their backhand has it a metre out there when they've turned to the net, and it used to roll all the way round to the other side (playtest, R48).
func _side_now(w: Sim, to: Vector3) -> void:
	var way := (Vector2(to.x, to.z) - pos).normalized()
	var at := (w.ball2() - pos).dot(Vector2(-way.y, way.x))
	if in_reach(w, 0.6) and absf(at) > w.n("swing_side"):
		side = signf(at) * clampf(absf(at) / w.n("windup_across"), 0.2, 0.75)


func step_swing(w: Sim, i: SimInput) -> void:
	if not can_play(w):
		windup_t = 0.0
		swing_kind = ""
		return
	if swing_kind == "":
		var kind := ""
		if i.release_shot:
			kind = "full" if windup_t >= w.n("full_windup_time") else "half"
			if golf_style and windup_t >= w.n("golf_windup_time") and side * hand >= 0.0:      # nobody swings right round on their backhand
				kind = "golf"
		elif i.wrist:
			kind = "wrist"
		elif i.pass_power >= 0.0:
			kind = "pass"
			swing_power = i.pass_power
		elif i.flip_power >= 0.0 and (has_ball or in_reach(w, 0.2)):
			kind = "flip"
			swing_power = i.flip_power
		elif i.kick and has_ball:
			kind = "kick"
		if kind in SHOTS and w.n("full_now") > 0.0:      # Chaos: no winding up, everything is as hard as it gets
			kind = "golf" if golf_style and side * hand >= 0.0 else "full"
		if kind != "":
			swing_kind = kind
			swing_t = w.n("swing_window") + swing_delay(kind)
			if w.bpos.y > 0.35:              # timing a ball in the air: a little more forgiving
				swing_t = w.n("air_window") + swing_delay(kind)
			swing_len = swing_t
			hurried = rest_t > 0.0 and kind != "kick"
			if hurried:                      # the broom comes back first
				swing_t += rest_t
			swing_target = aim_target(w, i, kind)
			swing_aim = i.aim
			if kind in SHOTS:
				swing_power = 1.0 if has_ball else 0.0      # (a shot has no other use for it) did they have the ball when they pressed?
			if i.has_point and i.point.x * att > Rink.GOAL_X - 1.0:
				swing_aim = Vector2(att, i.point.z)
			sent_to = -1
			if kind == "pass" or kind == "kick":
				swing_point = Vector2(i.point.x, i.point.z) if i.has_point else Vector2.INF
				_find_mate(w)
			if windup_t == 0.0 and kind in SWUNG:
				_side_now(w, swing_target)
			windup_t = 0.0
		elif i.windup and recover_t <= 0.0:
			if windup_t == 0.0:
				w.say("windup", 1.0, self)
				tap_t = 0.0
			if windup_t == 0.0 or not has_ball:
				_side_now(w, aim_target(w, i, "half"))
			windup_t += Sim.DT
		else:
			windup_t = 0.0
	if swing_kind != "":
		swing_t -= Sim.DT
		_step_to_it(w)
		# a short delay so the swing can be seen, then the first moment the ball is there
		var bat := swing_kind != "flip" and swing_kind != "kick"
		var mine := w.carrier < 0 or w.carrier == idx or not _shielded(w)
		var ready := swing_t < swing_len - swing_delay(swing_kind) and mine and _at_the_broom(w)
		if ready and swing_kind in SHOTS and (w.carrier >= 0 and w.runners[w.carrier].team != team or swing_power == 0.0 and _not_a_shot(w)):      # their ball: knock it loose, never a shot with it
			swing_kind = ""
			_poke(w, i)
		elif ready and w.bpos.y < (w.n("shoulder") if bat else 0.75):
			_strike(w, swing_kind)
			if swing_kind == "golf":
				recover_t = w.n("golf_recover")
			rest_t = w.n("swing_rest")
			swing_kind = ""
		elif swing_t <= 0.0:
			w.say("whiff", 1.0, self)
			rest_t = w.n("swing_rest")
			if swing_kind == "golf":           # a big miss spins you round
				recover_t = w.n("golf_recover") * 1.6
			if bat and not w.on_net() and in_reach(w, 0.2) and w.bpos.y >= w.n("shoulder") and w.bpos.y < w.n("high_broom_top"):
				w.high_broom(self)
			swing_kind = ""


## Is it time to hit it? Not the moment it comes near but once it's at the broom, or the last chance before it's past (playtest, R46: hits from half a metre away).
func _at_the_broom(w: Sim) -> bool:
	var spare := w.n("swing_spare")
	if not in_reach(w, spare):
		return false
	if has_ball or in_reach(w, -w.n("swing_wait")):
		return true
	return swing_t <= Sim.DT * 1.5 or broom_gap(w, Sim.DT * 2.0) >= broom_gap(w, 0.0) - 0.01


## A loose ball just too far away: they step into the swing.
func _step_to_it(w: Sim) -> void:
	if has_ball or w.carrier >= 0 or w.bpos.y > w.n("shoulder") or hurried and swing_t > swing_len or not in_reach(w, w.n("swing_step_from")) or in_reach(w, -w.n("swing_wait")):
		return
	vel += (w.ball2() + w.ballv2() * 0.05 - pos - fwd() * 0.6).normalized() * w.n("swing_step") * Sim.DT


## How far the ball will be from where the broom is easiest to get, in a moment.
func broom_gap(w: Sim, soon: float) -> float:
	return (w.ball2() + (w.ballv2() - vel) * soon).distance_to(pos + fwd() * 0.6)


## Shoot is also the button for a hit and for winning the ball. Pressed without the ball, chasing somebody back toward their own net,
## it means "get it off them": take it or knock it loose, never a shot at their own goalie.
func _not_a_shot(w: Sim) -> bool:
	return w.bpos.y < 0.45 and (w.ballv2() - vel).length() < w.n("trap_speed") and at_ours(w, Vector2(swing_target.x, swing_target.z) - w.ball2(), w.n("own_net_far"))


## Passing: pick out the teammate you mean and put it where they'll be, on the side nobody's covering.
func _find_mate(w: Sim) -> void:
	sent_to = -1
	var from := pos if not has_ball else w.ball2()
	if back_to_goalie(w, Vector2(swing_target.x, swing_target.z) - from, swing_point):
		sent_to = KEEPER
		var at := w.goalies[team].pos
		swing_target = Vector3(at.x, 0.08, at.y)
		return
	var who_to := mate_for(w, Vector2(swing_target.x, swing_target.z) - from, swing_point)
	if who_to < 0:
		return
	sent_to = who_to
	var q := w.runners[who_to]
	var hit := q.pos
	for n in 2:                                       # the further it goes, the more they've moved by then
		hit = q.pos + q.vel * clampf((hit - from).length() / w.n("pass_flies"), 0.0, 1.2) * w.n("pass_lead")
	var foe: Runner = null
	for f: Runner in w.runners:
		if f.team != team and not f.out and not f.lying() and (foe == null or f.pos.distance_squared_to(hit) < foe.pos.distance_squared_to(hit)):
			foe = f
	if foe and foe.pos.distance_to(hit) < 2.5:
		var across := (hit - from).normalized().orthogonal()
		hit -= across * signf(across.dot(foe.pos - hit)) * w.n("pass_away")
	var over := Rink.edge(hit)
	if over > -0.5:
		hit -= Rink.edge_normal(hit) * (over + 0.5)
	hit -= from
	swing_target = Vector3(from.x + hit.x, 0.08, from.y + hit.y)
	var need := (w.n("pass_base") + hit.length() * w.n("pass_per_metre") - w.n("pass_speed_min")) / (w.n("pass_speed_max") - w.n("pass_speed_min"))
	swing_power = clampf(maxf(need, 0.0) + swing_power * w.n("pass_held"), 0.0, 1.15)


## A person who means their own goalie (playtest, R46): nobody else that way is closer to where they aim.
func back_to_goalie(w: Sim, aim: Vector2, point := Vector2.INF) -> bool:
	if w.m == null or not w.person(idx) or w.goalies.size() <= team:
		return false
	var g := w.goalies[team]
	var from := pos if not has_ball else w.ball2()
	var to := g.pos - from
	if g.off != Goalie.IN or g.flat_t > 0.0 or to.length() < 2.0 or to.length() > w.n("to_goalie_far") or from.x * att < -Rink.GOAL_X + 0.6:
		return false
	var off := absf(aim.angle_to(to))
	var near := point.is_finite() and point.distance_to(g.pos) < w.n("to_goalie_point")
	if off > w.n("to_goalie_cone") and not near:
		return false
	for q: Runner in w.runners:
		if q.team == team and q != self and not q.out and not q.lying():
			if near and point.distance_to(q.pos) < point.distance_to(g.pos) or not near and absf(aim.angle_to(q.pos - from)) < off + 0.05 and q.pos.distance_to(from) > 1.5:
				return false
	return true


## The teammate you mean, or -1. Straight at somebody is always them. Otherwise it's the best mix of near your aim, near where you
## pointed (point, Vector2.INF if nowhere), and somebody it can actually reach.
func mate_for(w: Sim, aim: Vector2, point := Vector2.INF) -> int:
	var from := pos if not has_ball else w.ball2()
	var best := 1e9
	var pick := -1
	var bx := from.x * att
	for q: Runner in w.runners:
		if q.team != team or q == self or q.out or q.lying():
			continue
		var to := q.pos - from
		var d := to.length()
		if d < 1.5 or d > 34.0:
			continue
		var off := absf(aim.angle_to(to))
		var by := point.distance_to(q.pos) if point.is_finite() else 99.0
		if off > w.n("pass_cone") and by > 3.0:
			continue
		var bad := off + d * 0.004 - clampf(1.0 - by / 4.0, 0.0, 1.0) * w.n("pass_point")
		var sure := maxf(1.0 - smoothstep(0.08, 0.3, off), 1.0 - smoothstep(0.6, 1.8, by))      # no question who they mean
		var shut := clampf(0.6 - _pass_gap(w, from, q.pos + q.vel * 0.4), 0.0, 1.5) * w.n("pass_covered")
		if w.m and bx < 0.2 and q.pos.x * att > 0.4:      # offside
			shut += 0.4
		if d < 3.5:
			shut += 0.15
		if at_ours(w, to, w.n("own_net_far")):          # miss it, and it's in our own net
			shut += 0.6
		bad += shut * (1.0 - sure)
		if bad < best:
			best = bad
			pick = q.idx
	return pick


## Metres to spare between a pass from a to b and the closest opponent, who gets a little time to step in.
func _pass_gap(w: Sim, a: Vector2, b: Vector2) -> float:
	var best := 3.0
	for q: Runner in w.runners:
		if q.team == team or q.out or q.lying():
			continue
		var c := Geometry2D.get_closest_point_to_segment(q.pos + q.vel * 0.2, a, b)
		var time := c.distance_to(a) / w.n("pass_flies")
		if time > 0.03:
			best = minf(best, c.distance_to(q.pos + q.vel * 0.2) - 0.9 - maxf(time - 0.3, 0.0) * 2.0)
	return best


static func swing_delay(kind: String) -> float:
	match kind:
		"golf": return 0.14
		"full": return 0.1
		"half": return 0.07
		"flip": return 0.09
		"wrist", "pass": return 0.06
	return 0.035


func _strike(w: Sim, kind: String) -> void:
	var to := swing_target
	var flat := Vector2(to.x, to.z) - w.ball2()
	var dist := maxf(flat.length(), 0.5)
	var dir := flat / dist
	var v := Vector3.ZERO
	var air := w.bpos.y > 0.4
	var round_boards := Vector2.ZERO
	if air:
		w.say("air_hit", 1.0, self)
	if w.m and (kind in SHOTS or kind == "pass" and sent_to == -1) and dir.x * att < 0.0 and w.ball2().x * att < -w.n("clear_from") and w.ball2().x * att > -Rink.GOAL_X:
		to = _up_the_boards(w)                         # nobody means to send it at their own end: it's a clear
		dir = (Vector2(to.x, to.z) - w.ball2()).normalized()
	match kind:
		"pass":
			var sp := lerpf(w.n("pass_speed_min"), w.n("pass_speed_max"), swing_power)
			v = Vector3(dir.x * sp, 0.4, dir.y * sp)
			if sent_to == KEEPER:                         # soft and flat: easy to cover
				sp = lerpf(w.n("to_goalie_slow"), w.n("to_goalie_fast"), clampf(dist / 15.0, 0.0, 1.0))
				v = Vector3(dir.x * sp, 0.0, dir.y * sp)
		"kick":
			v = Vector3(dir.x * w.n("kick_speed"), 0.8, dir.y * w.n("kick_speed"))
		"flip":
			var over := clampf((swing_power - 1.0) / 0.25, 0.0, 1.0)       # held far too long
			var land := lerpf(w.n("flip_dist_min"), w.n("flip_dist_max"), minf(swing_power, 1.0))
			var h := w.n("ball_radius")
			var up := lerpf(w.n("flip_angle_short"), w.n("flip_angle_long"), minf(swing_power, 1.0))
			var net := Vector2(Rink.GOAL_X * att, clampf(swing_aim.y * 1.1, -0.8, 0.8)) - w.ball2()
			if over == 0.0 and net.length() < 7.0 and net.x * att > 0.5 and dir.dot(net.normalized()) > 0.8:
				land = net.length()    # close in: lift it over the goalie, under the bar
				dir = net.normalized()
				h = 1.25
				up = clampf(1.0 - land * 0.06, 0.62, 0.95)
				w.shot_away(self)
			var sp := w.speed_for(land, h - w.bpos.y, up) * lerpf(1.0, w.n("flip_over_speed"), over)
			up = lerpf(up, w.n("flip_over_angle"), over)
			v = Vector3(dir.x * cos(up) * sp, sin(up) * sp, dir.y * cos(up) * sp)
		_:
			var sp := (w.n(kind + "_speed") + maxf(vel.dot(dir), 0.0) * 0.3) * (1.0 if kind in ["wrist", "knee"] else float(shooter.power))
			sp *= skill("shot", w.n("skill_shot")) * gear("shot")
			if air:
				sp *= w.n("air_power")
			if hurried:
				sp *= w.n("hurry_power")
			v = w.velocity_to(w.bpos, to, sp)
			round_boards = _rim(w)
			if round_boards != Vector2.ZERO:           # from behind their own net: round the boards and out
				v = Vector3(round_boards.x, 0.0, round_boards.y) * clampf(sp * w.n("rim_power"), w.n("rim_from"), w.n("rim_to"))
			if w.m and (fed_t > 0.0 or w.last_team == team and w.last_by != idx and w.last_by >= 0 and w.ballv2().length() > 4.0 and not w.shot_live):
				fed_t = 0.0
				v *= w.n("one_timer_power")
				w.say("one_timer", 1.0, self)
			w.last_shot_kmh = sp * 3.6
			if absf(to.x - Rink.GOAL_X * att) < 0.6 and absf(to.z) < 3.0:
				w.shot_away(self)
			w.say("shot_speed", w.last_shot_kmh, self)
	var weak := kind in ["wrist", "half", "full", "golf", "pass"] and (w.ball2() - pos).dot(right()) * hand < -0.12
	if weak and round_boards == Vector2.ZERO:         # on the backhand
		var less := w.n("backhand_power" if kind in ["wrist", "pass"] else "backhand_big")
		v = Vector3(v.x * less, v.y, v.z * less)
		w.say("backhand", 1.0, self)
	var off := w.n(kind + "_noise") + w.n("run_noise") * clampf(vel.length() / 7.0, 0.0, 1.0) * (0.4 if kind == "pass" else 1.0)
	if air:
		off += w.n("air_noise")
	if hurried:
		off += w.n("hurry_noise")
	off *= skill("aim", -0.12) / gear("aim") * (w.n("backhand_noise") if weak else 1.0)
	v = v.rotated(Vector3.UP, w.spread() * off)
	if kind != "pass" and kind != "flip":
		v.y += w.spread() * off * v.length() * 0.6
	if round_boards != Vector2.ZERO:
		v.y = 0.0
	elif kind in ["half", "full", "golf"]:
		v = _mishit(w, v, kind, air, weak)
	if kind in SHOTS and w.n("shot_low") > 0.0 and w.rnd() < w.n("shot_low"):      # Classic: a corn broom doesn't lift it
		v.y = minf(v.y, 0.0)
	if sent_to != KEEPER and (kind != "pass" or sent_to < 0):      # only a pass to somebody standing there goes that way
		var clear := _wide_of_ours(w, Vector2(v.x, v.z))
		v = Vector3(clear.x, v.y, clear.y)
	w.free_ball(null)
	w.bvel = v
	w.touch(self, "kick" if kind == "kick" else "broom")
	w.sent(self)
	w.rim = round_boards != Vector2.ZERO
	w.pass_for = maxi(sent_to, -1) if kind == "pass" or kind == "kick" else -1
	w.pass_age = 0.0
	lost_t = 0.4
	w.say("kick" if kind == "kick" else "strike", clampf(v.length() / 27.0, 0.2, 1.0), self)
	if w.m:
		w.m.hard_hit(w, v.length() / (float(shooter.power) if kind in ["half", "full", "golf"] else 1.0))      # what splits it is the swing, not whose it is


## Out of their own end along the nearer boards.
func _up_the_boards(w: Sim) -> Vector3:
	var b := w.ball2()
	return Vector3(b.x + att * 14.0, 0.3, (signf(b.y) if absf(b.y) > 1.0 else signf(fwd().y + 0.01)) * (Rink.HALF_WID - 1.5))


## Shooting from behind their own goal line, close to the boards: which way it goes to run along them, or ZERO if they aren't there.
## The way they aim or face; straight up the ice means the near side.
func _rim(w: Sim) -> Vector2:
	var b := w.ball2()
	if minf(b.x * att, pos.x * att) > -Rink.GOAL_X or maxf(Rink.edge(b), Rink.edge(pos)) < -w.n("rim_near") or w.bpos.y > 0.6:
		return Vector2.ZERO
	var nrm := Rink.edge_normal(b)
	var along := Vector2(-nrm.y, nrm.x)
	var way := swing_aim.normalized() if swing_aim.length() > 0.2 else fwd()
	var near := Vector2(att * 0.2, signf(b.y) if absf(b.y) > 0.05 else signf(fwd().y)) * 0.35      # toward their own side of the net
	if along.dot(way + near) < 0.0:
		along = -along
	var past_net := absf(b.y) < 4.0 and along.y * b.y < 0.0      # behind the net to the other side: straight to the boards first
	return (along * (1.3 if past_net else 3.0) + nrm * maxf(-Rink.edge(b) - w.n("ball_radius"), 0.0)).normalized()


## Big swings don't always come off, and everyone has their own way of missing.
func _mishit(w: Sim, v: Vector3, kind: String, air: bool, weak := false) -> Vector3:
	var bad := (1.0 - float(shooter.clean)) * w.n("mishit_" + kind)
	if vel.length() > w.n("jog_speed"):
		bad += w.n("mishit_running")
	if air:
		bad += w.n("mishit_air")
	if weak:
		bad += w.n("mishit_backhand")
	if shooter.clean >= 1.0 or w.rnd() > bad:
		return v
	var pick := w.rnd() * (float(shooter.high) + float(shooter.wide) + float(shooter.low))
	var sp := v.length()
	if pick < float(shooter.high):
		w.say("mishit_high", 1.0, self)
		v = v * 0.88
		v.y += sp * (w.n("mishit_up") + w.rnd() * w.n("mishit_up_vary"))
	elif pick < float(shooter.high) + float(shooter.wide):
		w.say("mishit_wide", 1.0, self)
		var way := float(shooter.pull)
		if way == 0.0:
			way = 1.0 if w.rnd() > 0.5 else -1.0
		v = v.rotated(Vector3.UP, -way * hand * (0.12 + w.rnd() * 0.16))      # + is to a right-hander's right
	else:
		w.say("mishit_low", 1.0, self)
		v = v * w.n("mishit_low_power")
		v.y = -0.5
	return v


func step_crease(w: Sim) -> void:
	var inside := pos.x * att > Rink.GOAL_X - 7.0 and Rink.in_crease(pos)
	if inside and not was_in_crease:                           # carrying it in or being knocked in is fine
		var knocked := (st == Sim.St.DOWN or st == Sim.St.STUMBLE) and not dived
		crease_early = not (Rink.in_crease(w.ball2()) or has_ball or knocked)
	elif not inside:
		crease_early = false
	was_in_crease = inside
