class_name Goalie
extends RefCounted
## A computer goalie. `side` is +1 for the net at the far end (+x), -1 for the near one.
## On their feet they shuffle and come out to cut the angle. Low shots bring them to their knees, wide ones make them dive,
## and a loose ball gets smothered. Up close they drop and spread out to block, and with the ball beside or behind the net they
## go down on one knee against the post. Being down costs time: that's when they can be beaten.
## What the ball hits comes from GoalieBody, and the picture uses the same numbers (keep() below).

enum { UP, DOWN, DIVE, COVER, RISE, POST, STACK }      # STACK: sliding in feet first, one leg on top of the other
enum Swing { NONE, SAVE, SWEEP, POKE, PLAY }      # what the broom is doing: at a shot, at a loose ball, at somebody's ball, or sending a ball on after coming out for it
enum { IN, LEAVING, OFF, WANTED, RETURNING }      # in net, running to the bench, on it, waiting for the extra player to get off, running back

const STATE := {"side": "f", "pos": "p", "vel": "v", "limb": "f2", "hold": "f", "smother": "f", "st": "i", "st_t": "f", "way": "f", "off": "i",
	"knees": "u", "kick": "f", "lie": "f", "cover": "u", "post": "f", "wide": "u", "alert": "u", "turn": "f", "near_t": "u", "flat_t": "z", "busy": "z",
	"kept": "z", "swing": "i", "swing_t": "z", "swing_at": "f2", "swing_way": "f", "swing_up": "u", "swing_rest": "z", "gone": "b", "air": "z", "air_v": "z"}

var side := 1.0
var team := 1
var pos := Vector2(Rink.GOAL_X - 1.1, 0)
var vel := Vector2.ZERO
var limb := Vector2.ZERO               # reach from the chest: x = across, y = up
var hold := 0.0
var smother := 0.0
var st := UP
var st_t := 0.0                        # how long they've been doing it
var way := 0.0                         # which way across the ice a leg goes out or a dive goes

var off := IN

# how far into each pose they are. Sides are across the ice: + is +z
var knees := 0.0
var kick := 0.0                        # a leg out to that side
var lie := 0.0                         # stretched out along the ice in a dive
var cover := 0.0
var post := 0.0                        # one knee down against that post
var wide := 0.0                        # arms and broom spread
var alert := 0.0                       # 0 = the ball is far off
var turn := 0.0                        # turned toward the ball, radians from straight out
var near_t := 0.0                      # how long somebody has been about to shoot from close in
var flat_t := 0.0                      # knocked over by somebody: seconds until they start getting up
var busy := 0.0                        # counts down after a save: another shot in that time is one they're ready for
var kept := 0.0                        # how long they've had the ball in their hands
var swing: int = Swing.NONE
var swing_t := 0.0
var swing_at := Vector2.ZERO           # where the broom's head goes: metres out in front of them, and across the ice
var swing_up := 0.0                    # how high off the ice
var swing_way := 0.0                   # which way across it comes through. 0 = straight at it
var swing_rest := 0.0                  # not again for this long
var gone := false                      # out of the crease after a loose ball
var air := 0.0                         # jumping for a high one: how far off the ice (metres), and how fast up or down
var air_v := 0.0
var hand := 1.0                        # -1: broom in the left hand
var tall := 0.96                       # next to the model
var fat := 0.0                         # rounder than usual (metres)
var light := 0.0                       # 1 = skinny, -1 = heavy


func reset() -> void:
	pos = Vector2((Rink.GOAL_X - 1.1) * side, 0)
	vel = Vector2.ZERO
	limb = Vector2.ZERO
	hold = 0.0
	smother = 0.0
	flat_t = 0.0
	busy = 0.0
	kept = 0.0
	swing = Swing.NONE
	swing_t = 0.0
	swing_rest = 0.0
	gone = false
	air = 0.0
	air_v = 0.0
	for k: String in ["knees", "kick", "lie", "cover", "post", "wide", "turn", "near_t"]:
		set(k, 0.0)
	_go(UP)


## How big they are. Heavy ones fill the net, skinny ones have to be quick (playtest, R37).
func build(info: Dictionary) -> void:
	tall = float(info.get("height", 178.0)) / GoalieBody.TALL
	hand = -1.0 if info.get("shoots", "R") == "L" else 1.0
	fat = Teams.roundness(info)
	light = clampf(-Teams.over_usual(info) / 6.0, -1.0, 1.0)


## How fast they get about, next to somebody in between.
func _quick(w: Sim) -> float:
	return 1.0 + w.n("goalie_light") * maxf(light, 0.0) - w.n("goalie_heavy") * maxf(-light, 0.0)


func _dash(w: Sim) -> float:
	return w.n("goalie_dash") * _quick(w)


func _go(what: int, which := 0.0) -> void:
	st = what
	st_t = 0.0
	way = which


## Ease into and out of every pose. The picture follows these.
func _settle(w: Sim) -> void:
	var dt := Sim.DT
	var down := st == DOWN or st == COVER
	knees = move_toward(knees, 1.0 if down else 0.0, dt / w.n("goalie_drop_time" if down else "goalie_rise_time"))
	var flat := st == DIVE or st == STACK
	kick = move_toward(kick, way if st == DOWN or st == STACK else 0.0, dt * (8.0 if st == DOWN else 14.0 if st == STACK else 3.0 if lie == 0.0 else 1.0 / w.n("goalie_rise_time")))
	lie = move_toward(lie, way if flat else 0.0, dt / w.n("goalie_dive_time" if flat else "goalie_rise_time"))
	cover = move_toward(cover, 1.0 if st == COVER else 0.0, dt * (5.0 if st == COVER else 2.8))
	post = move_toward(post, way if st == POST else 0.0, dt / w.n("goalie_post_time"))
	var b := w.bpos
	var to := Vector2(b.x, b.z) - pos
	alert = lerpf(alert, 1.0 - smoothstep(9.0, 24.0, to.length()), 1.0 - exp(-dt * 4.0))
	var out := PI if side > 0.0 else 0.0
	var want := 0.0
	if off != IN:
		want = wrapf(vel.angle() - out, -PI, PI) if vel.length() > 0.5 else 0.0
	elif gone and st == UP:
		want = clampf(wrapf(to.angle() - out, -PI, PI), -1.3, 1.3)
	elif w.m and w.m.fight.on:
		want = clampf(wrapf((w.m.fight.mid - pos).angle() - out, -PI, PI), -1.3, 1.3)
	elif st == COVER or hold > 0.0:                # down on it: they stay the way they are
		want = clampf(turn, -1.0, 1.0)
	elif st in [UP, POST, DOWN] and to.length() > 0.5:
		want = _faces(w, wrapf(to.angle() - out, -PI, PI), to.length())
	var quick := w.n("goalie_turn_fast") if not flat else 16.0      # a dive goes straight across, so they're round again at once
	turn += clampf((want - turn) * (1.0 - exp(-dt * quick)), -dt * quick, dt * quick)
	# arms out when somebody's about to shoot
	var threat := 0.0
	if w.dead_t <= 0.0 and hold <= 0.0:
		if w.shot_live and w.bvel.x * side > 4.0 and to.length() < 12.0:
			threat = 0.6
		elif w.carrier >= 0 and w.runners[w.carrier].team != team and to.x * side < 0.6:
			var c: Runner = w.runners[w.carrier]
			threat = clampf((9.5 - to.length()) / 5.0, 0.0, 0.75)
			if c.windup_t > 0.05 or c.swing_kind != "":
				threat = maxf(threat, clampf((15.0 - to.length()) / 5.0, 0.0, 1.0))
	wide = move_toward(wide, threat, dt * 4.5)


## How far round they stand: toward the ball, up to a bit past sideways when it's beside or behind the net (playtest, R42). `at` = where it is, 0 = straight out.
func _faces(w: Sim, at: float, far: float) -> float:
	if w.shot_live and w.bvel.x * side > 4.0 and absf(at) < PI * 0.5:      # on its way: no turning now
		return clampf(turn, -1.0, 1.0)
	if absf(at) > 2.6 and absf(turn) > 0.3:        # right behind them: over the same shoulder until it's really on the other side
		at = absf(at) * signf(turn)
	var most := w.n("goalie_turn") if st == UP else w.n("goalie_turn_post") if st == POST else w.n("goalie_turn_down")
	if st == UP:                                   # right up against the goal there is no room: the broom would be in the net
		most = lerpf(minf(most, w.n("goalie_turn_post")), most, smoothstep(0.5, 1.2, Rink.GOAL_X - pos.x * side))
	return clampf(at * lerpf(1.0, 0.6, smoothstep(6.0, 12.0, far)), -most, most)


## Arms are worked out across the ice. This is where that is as they see it, now that they may have turned.
func arm() -> Vector2:
	return Vector2(-limb.x * side * cos(turn), limb.y)


## A ball coming in high: off both feet, so they're at the top as it gets there.
func _may_jump(w: Sim, p: Vector3, v: Vector3) -> void:
	if st != UP or air > 0.0 or w.dead_t > 0.0 or w.carrier >= 0 or v.x * side < 1.5:
		return
	if w.shot_live and fposmod(w.shot_read.x * 43.0 + w.shot_read.y * 29.0, 1.0) > w.n("goalie_jump_often"):
		return
	var time := (pos.x * side - 0.25 - p.x * side) / (v.x * side)
	var g := w.n("gravity")
	if time < 0.05 or time > 0.6 or absf(p.z + v.z * time - pos.y) > w.n("goalie_jump_near"):
		return
	var y := p.y + v.y * time - 0.5 * g * time * time + (w.shot_read.y if w.shot_live else 0.0)
	if y < w.n("goalie_jump_from") or y > w.n("goalie_jump_to") + w.n("goalie_jump"):
		return
	var up := sqrt(2.0 * g * clampf(y - w.n("goalie_jump_from") + 0.12, 0.12, w.n("goalie_jump")) * tall)
	if time > up / g + Sim.DT:                     # not yet
		return
	air_v = up
	w.say("goalie_jump", 0.6)


func _flies(w: Sim) -> void:
	if air <= 0.0 and air_v <= 0.0:
		air_v = 0.0
		return
	air_v -= w.n("gravity") * Sim.DT
	air += air_v * Sim.DT
	if air <= 0.0:
		air = 0.0
		air_v = 0.0
		w.say("goalie_lands", 0.5)


## What the picture needs to stand them the same way. Sides are seen from the goalie here, + to their right.
func keep() -> Dictionary:
	var ahead := swing_at.rotated(-turn * side) if swing != Swing.NONE else Vector2.ZERO      # they may have turned a bit
	return {"swing": swing_t / _swing_long() if swing != Swing.NONE else 0.0, "swing_at": Vector2(ahead.x, -ahead.y * side), "swing_way": -swing_way * side, "swing_up": swing_up, "fat": fat,
		"st": st, "t": st_t, "way": -way * side, "knees": knees, "kick": -kick * side, "dive": -lie * side, "cover": cover, "post": -post * side, "wide": wide, "alert": alert, "air": air / tall}


func step(w: Sim) -> void:
	st_t += Sim.DT
	busy = maxf(busy - Sim.DT, 0.0)
	_settle(w)
	_swinging(w)
	_flies(w)
	if off != IN:
		_run(w)
		return
	if flat_t > 0.0:
		_lie(w)
		return
	if hold > 0.0:
		_holding(w)
		return
	if w.n("goalie_slip") > 0.0 and w.dead_t <= 0.0 and vel.length() > 0.35 and w.rnd() < w.n("goalie_slip") * Sim.DT:      # Classic: shoes on wet ice
		flatten(w, vel.normalized(), vel.length() * 2.5)
		return
	gone = false
	var idx := mini(int((w.shot_react if w.shot_live else w.n("goalie_react")) / Sim.DT), w.seen.size() - 1)
	var p := w.seen[idx]
	var v := w.seen_v[idx]
	var px := p.x * side                           # worked out as if this net was the far one
	var vx := v.x * side
	var gx := pos.x * side
	var spot := _angle(w, Vector2(px, p.z))
	var speed := w.n("goalie_speed")
	var want := Vector2.ZERO
	var guess := _reads(w, gx)
	_may_jump(w, p, v)
	var kneels := _hand_pass(w)
	var easy := _easy(w, Vector3(px, p.y, p.z), Vector3(vx, v.y, v.z), gx) if kneels == null else Vector3.ZERO
	if kneels:                                     # before anything else: the ball jumps to their hand, and that's no shot to dive at
		spot = _goes_across(w, kneels, Vector2(px, p.z), gx)
		speed = _dash(w) * lerpf(w.n("goalie_hand_slow"), 1.0, _sees_hand(w, kneels))
	elif easy != Vector3.ZERO:                       # slow enough to do it properly: right behind it, legs shut
		var wide := w.n("goalie_easy_wide") if w.shot_live and w.shot_far >= 1.0 else 1.0      # from far out at an angle it crosses in front of them outside the post
		spot = Vector2(gx, clampf(easy.x, -wide, wide))
		speed = _dash(w)
		want = Vector2(easy.x - pos.y, easy.y - 0.9).limit_length(w.n("goalie_limb_reach"))
		if easy.z < w.n("goalie_easy_down"):
			if absf(easy.x - pos.y) > 0.75 and easy.y < 0.6 and easy.z < 0.3 and st in [UP, POST]:
				_dive(w, signf(easy.x - pos.y))
			elif easy.y < 0.6 and st in [UP, POST]:
				_go(DOWN)
			elif st == DOWN:
				st_t = minf(st_t, w.n("goalie_down_time"))      # and stay there until it arrives
				way = signf(easy.x - pos.y) if absf(easy.x - pos.y) > 0.35 else 0.0
	elif vx > 7.0 and px < gx and w.dead_t <= 0.0:   # a shot: get in front of it
		var time := (gx - px) / vx
		var z := p.z + v.z * time
		var y := maxf(p.y + v.y * time - 0.5 * w.n("gravity") * time * time, 0.07)
		if w.shot_live:
			z += w.shot_read.x
			y = maxf(y + w.shot_read.y, 0.07)
		if absf(z) < 1.9 and y < 2.0:
			# not right behind it: a bit to the side, so it's an arm or a leg that gets there
			var short := minf(absf(z - pos.y), w.n("goalie_arm_out") if y > 0.6 else w.n("goalie_leg_out"))
			if w.shot_live:                                        # a long one: time enough to get right behind it
				short *= 1.0 - w.shot_far
			spot = Vector2(gx, clampf(z - signf(z - pos.y) * short, -1.0, 1.0))
			speed = _dash(w)
			want = Vector2(z - pos.y, y - 0.9).limit_length(w.n("goalie_limb_reach"))
			if st == UP or st == POST or st == DOWN:
				_react(w, z - pos.y, y, time)
			_swing_at_shot(w, p, v, z)
	elif guess != Vector3.ZERO:                    # they see where it's going while it's being hit
		spot = Vector2(gx, clampf(guess.x, -1.0, 1.0))
		speed = _dash(w)
		want = Vector2(guess.x - pos.y, guess.y - 0.9).limit_length(w.n("goalie_limb_reach"))
		if st in [UP, POST, DOWN]:
			_react(w, guess.x - pos.y, guess.y, guess.z)
		if st == DOWN and absf(guess.x - pos.y) > 0.2:                      # already down: they throw themselves across
			vel.y = move_toward(vel.y, signf(guess.x - pos.y) * w.n("goalie_lunge"), w.n("goalie_lunge") * 14.0 * Sim.DT)
	elif w.dead_t <= 0.0 and _use_broom(w):
		pass
	elif w.dead_t <= 0.0 and _block(w, px, gx, p, v):
		var there := clampf(p.z, -0.75, 0.75)            # between the ball and the net, not right under it: then turning back leaves half the net open (playtest, R48)
		if w.carrier >= 0 and px < gx:
			there = lerpf(there, clampf(p.z * (Rink.GOAL_X - gx) / maxf(Rink.GOAL_X - px, 0.1), -0.75, 0.75), w.n("goalie_angle"))
		spot = Vector2(gx, there)
	elif w.dead_t <= 0.0 and _on_post(w, px, p.z):
		speed = _dash(w) if st == UP else w.n("goalie_slide")
	elif st == UP and w.dead_t <= 0.0:
		if w.carrier >= 0 and px > Rink.GOAL_X - 3.2 and px < gx + 0.2 and absf(p.z - pos.y) > 0.85 and absf(p.z) < 1.7 and v.z * signf(p.z - pos.y) > 1.8 and _bites(w):
			_dive(w, signf(p.z - pos.y))              # the ball's being carried past them: throw everything at it
			return
		var home := pos.distance_to(Vector2(Rink.GOAL_X * side, 0))
		if home > Rink.CREASE_R:                       # been out for a ball: hurry back
			speed = _dash(w) if home < w.n("goalie_roam") else w.n("goalie_out_speed")
		var loose := _loose(w)
		if loose != Vector2.ZERO:
			spot = loose
			speed = _dash(w)
		else:
			loose = _far_out(w)
			if loose != Vector2.ZERO:
				gone = true
				spot = loose
				speed = w.n("goalie_out_speed") * _quick(w)
	if air > 0.0 and w.bvel.x * side > 0.0:        # up there: the hands go to it
		var t := maxf((gx - 0.25 - px) / maxf(vx, 1.0), 0.0)
		want = Vector2(p.z + v.z * t - pos.y, p.y + v.y * t - 0.5 * w.n("gravity") * t * t - 0.9).limit_length(w.n("goalie_limb_reach") + air)
	_move(w, spot, speed)
	limb = limb.move_toward(want, w.n("goalie_limb_speed") * Sim.DT)
	_smother(w)


## A slow ball on its way in, or one from far out that comes in low. Where it will cross in front of them, how high, and in how many seconds.
## Zero if it isn't one, or if it's going wide.
func _easy(w: Sim, b: Vector3, v: Vector3, gx: float) -> Vector3:
	if w.dead_t > 0.0 or w.carrier >= 0 or v.x < 0.8 or b.x > gx + 0.1 or b.x < -Rink.GOAL_X:
		return Vector3.ZERO
	var sp := v.length()
	if sp > w.n("goalie_easy_far" if w.shot_live and w.shot_far >= 1.0 else "goalie_easy" if not w.shot_live or w.shot_far > 0.5 else "goalie_easy_close"):
		return Vector3.ZERO
	var z := b.z + v.z / v.x * (gx - b.x)
	if absf(b.z + v.z / v.x * (Rink.GOAL_X - b.x)) > Rink.GOAL_HALF + 0.25:
		return Vector3.ZERO
	var r := w.n("ball_radius")
	var h := 1.0 / 30.0
	var t := 0.0
	while b.x < gx and t < 4.0:                    # with its bounces, and slowing down
		v -= v * v.length() * w.n("ball_drag") * h
		if b.y <= r and absf(v.y) < 0.7:
			v = Vector3(v.x, 0.0, v.z).move_toward(Vector3.ZERO, w.n("roll_slow") * h)
		else:
			v.y -= w.n("gravity") * h
		b += v * h
		if b.y < r:
			b.y = r
			v.y *= -w.n("ice_bounce")
		if v.x < 0.3:                              # it won't get here
			return Vector3.ZERO
		t += h
	if b.y > (0.6 if w.shot_live and w.shot_far <= 0.5 else 2.0):      # lifted over them from close in: that's no easy one
		return Vector3.ZERO
	return Vector3(z, b.y, maxf(t, 0.01))


## A shot from close in, from the moment the broom comes forward until they've seen the ball itself: where it will cross in front of them, how high, and
## in how many seconds. Zero if they can't tell. The better the goalie, the more often they can.
func _reads(w: Sim, gx: float) -> Vector3:
	if w.dead_t > 0.0:
		return Vector3.ZERO
	var q: Runner = null
	if w.shot_live:
		q = w.runners[w.shot_by] if w.shot_by >= 0 else null
	else:
		for r: Runner in w.runners:
			if r.team != team and not r.out and r.swing_kind in Runner.SHOTS and r.in_reach(w, 0.35):
				q = r
	if q == null or q.team == team or q.pos.distance_to(pos) > w.n("goalie_read_from"):
		return Vector3.ZERO
	# the same answer for as long as this shot lasts, and another one for the next, also from the same spot at the same corner
	var nth := w.shot_nr(q.team)
	if fposmod(nth * 0.618034 + q.idx * 0.137 + q.swing_target.y * 7.3 + q.swing_target.z * 13.7, 1.0) > w.close_up(team, "read") * (1.0 if busy > 0.0 or q.st == Sim.St.KNEES else w.close_up(team, "first")):      # a hand pass takes so long that they are ready for it
		return Vector3.ZERO
	var to := Vector3(q.swing_target.x * side, q.swing_target.y, q.swing_target.z)
	var from := Vector3(w.bpos.x * side, w.bpos.y, w.bpos.z)
	if to.x < Rink.GOAL_X - 0.6 or absf(to.z) > 1.4 or from.x > gx - 0.1:
		return Vector3.ZERO
	var on := (gx - from.x) / maxf(to.x - from.x, 0.1)
	return Vector3(lerpf(from.z, to.z, on), lerpf(from.y, to.y, on), (gx - from.x) / 20.0 + (0.0 if w.shot_live else maxf(q.swing_t - q.swing_len, 0.0) + Runner.swing_delay(q.swing_kind)))


## Somebody of theirs on their knees with the ball in their hand, about to push it across to the broom (playtest, R48: they stood there as if it was a loose ball).
func _hand_pass(w: Sim) -> Runner:
	for q: Runner in w.runners:
		if q.team != team and q.st == Sim.St.KNEES and not q.knee_struck and not q.out and w.dead_t <= 0.0 and q.pos.distance_to(pos) < w.n("goalie_hand_from"):
			return q
	return null


## How soon they see it's going across, 0 to 1: different every time, and better goalies see it sooner.
func _sees_hand(w: Sim, q: Runner) -> float:
	var luck := fposmod(w.touches * 0.618034 + q.idx * 0.137, 1.0) - 0.5
	return clampf(w.close_up(team, "hand") + luck * w.n("goalie_hand_vary"), 0.0, 1.0)


## Along with it to where the broom will take it. Once it's there: down, with a leg out.
func _goes_across(w: Sim, q: Runner, b: Vector2, gx: float) -> Vector2:
	var sees := _sees_hand(w, q)
	var end := q.pos + q.vel * 0.25 + q.fwd() * 0.52 + q.right() * q.knee_side * w.n("knee_reach")
	var at := b.lerp(Vector2(end.x * side, end.y), sees * smoothstep(0.0, w.n("knee_set_time") + w.n("knee_push_time") * 0.5, q.st_t))
	var spot := _angle(w, at)
	if st in [UP, POST] and q.st_t > w.n("knee_set_time") + w.n("knee_push_time") * (1.25 - 0.5 * sees) and at.x < gx + 0.1:
		_go(DOWN)
	if st == DOWN:
		st_t = minf(st_t, w.n("goalie_down_time"))
		way = signf(at.y - pos.y) if absf(at.y - pos.y) > 0.5 else 0.0
	return spot


## A rebound lying or flying about right in front, with one of theirs on it.
func _scramble(w: Sim, px: float, gx: float, b: Vector3) -> bool:
	if busy <= 0.0 or w.carrier >= 0 or w.shot_live or px > gx + 0.2 or b.y > 1.6 or Vector2(gx - px, b.z - pos.y).length() > w.n("goalie_scramble"):
		return false
	for q: Runner in w.runners:
		if q.team != team and not q.out and not q.lying() and q.pos.distance_to(Vector2(b.x, b.z)) < w.n("goalie_scramble_foe"):
			return true
	return false


## Somebody about to shoot from right in front: down on both knees, arms and broom spread, and along with them until it's over.
## A beat late on purpose, and the top corners are open.
func _block(w: Sim, px: float, gx: float, b: Vector3, v: Vector3) -> bool:
	var close := _scramble(w, px, gx, b)
	if w.carrier >= 0 and w.runners[w.carrier].team != team and px < gx + 0.1:
		var c: Runner = w.runners[w.carrier]
		var d := Vector2(gx - px, b.z - pos.y).length()
		close = d < w.n("goalie_block") * 0.6 or d < w.n("goalie_block") and (c.windup_t > 0.0 or c.swing_kind != "" or v.x > 2.5) \
				or st == DOWN and d < w.n("goalie_block_stay")      # no getting up with somebody that close: halfway up they can't do a thing
	near_t = minf(near_t + Sim.DT, 1.2) if close else 0.0
	if st == UP or st == POST or st == RISE and lie == 0.0 and close:      # getting up off their knees: straight back down
		if near_t < w.n("goalie_block_wait"):
			return false
		_go(DOWN)
	elif st != DOWN or not close:
		return false
	way = signf(b.z - pos.y) if absf(b.z - pos.y) > 0.5 else 0.0       # a leg out after it
	st_t = minf(st_t, w.n("goalie_down_time"))
	return true


## The ball's being carried past them. Do they throw themselves after it, or see that he can turn back? The same answer until the next shot, and better goalies fall for it less.
func _bites(w: Sim) -> bool:
	var nth := w.shot_nr(1 - team)
	return fposmod(nth * 0.618034 + w.carrier * 0.137 + 0.31, 1.0) < w.close_up(team, "bite")


## The ball is beside or behind the net: one knee down with a shoulder on the near post.
func _on_post(w: Sim, px: float, z: float) -> bool:
	var there := px > Rink.GOAL_X - (0.7 if st != POST else 1.1) and absf(z) > (0.5 if st != POST else 0.0) and absf(z) < 7.0
	if st == POST:
		if not there:
			_go(UP)
			return false
		if absf(z) > 0.6 and signf(z) != way:                              # round the other side: across to that post
			way = signf(z)
		return true
	if st != UP or not there or w.carrier < 0 or w.runners[w.carrier].team == team or absf(pos.y) < 0.45:
		return false
	_go(POST, signf(z))
	return true


## To the bench and back, for an extra player.
func _run(w: Sim) -> void:
	limb = Vector2.ZERO
	if off == OFF or off == WANTED:
		vel = Vector2.ZERO
		return
	var to := Match.door(team) if off == LEAVING else Vector2((Rink.GOAL_X - 1.3) * side, 0)
	vel = vel.move_toward((to - pos).normalized() * w.n("goalie_run"), 14.0 * Sim.DT)
	pos += vel * Sim.DT
	if pos.distance_to(to) < 0.9:
		if off == LEAVING:
			off = OFF
			pos = Vector2(to.x, Rink.HALF_WID + 0.9)
			vel = Vector2.ZERO
			w.m.extra_on(w, team)
		else:
			off = IN
	_go(UP)


## Where to stand: on the line from the ball to the net, further out when it's far away, tight to the post when it's beside or behind the net.
func _angle(w: Sim, b: Vector2) -> Vector2:
	var goal := Vector2(Rink.GOAL_X, 0)
	if b.x > Rink.GOAL_X - 0.6:
		return Vector2(Rink.GOAL_X - 0.38, clampf(b.y, -0.8, 0.8))
	var to := b - goal
	var out := lerpf(w.n("goalie_depth"), w.n("goalie_depth_out"), clampf((to.length() - 4.0) / 6.0, 0.0, 1.0))
	var spot := goal + to.normalized() * out
	spot.x = minf(spot.x, Rink.GOAL_X - 0.38)
	return spot


## A shot is coming: stay up, drop, or dive?
func _react(w: Sim, dz: float, y: float, time: float) -> void:
	if time > w.n("goalie_commit"):
		return
	var off := absf(dz)
	var get := _dash(w) * maxf(time - 0.06, 0.0)       # how far they can shuffle in the time left
	var showy := w.n("goalie_show") * (1.0 + w.n("goalie_light_show") * light)      # the skinny ones throw themselves about
	var show := fposmod(w.shot_read.x * 97.0, 1.0) if w.shot_live else 1.0      # some goalies' saves are bigger than they need to be
	if st != DOWN and y < 0.6 and off > w.n("goalie_show_from") and off < 1.5 and show < showy:
		if show < showy * w.n("goalie_show_feet"):
			_dive(w, signf(dz), clampf((off - 0.75) / maxf(time, 0.12), 0.6, 3.5), STACK)
		else:
			_dive(w, signf(dz), clampf((off - 0.25) / maxf(time, 0.12), 1.2, w.n("goalie_dive_speed")))
	elif off - get > (w.n("goalie_stretch") if y < 0.55 else w.n("goalie_stretch_high")) and y < 1.35 and off < 1.9:
		if st != DOWN:
			_dive(w, signf(dz))
		elif y < 0.6:
			way = signf(dz)
	elif y < w.n("goalie_knees_below") and time < 0.34:
		if st != DOWN:
			_go(DOWN, 0.0)
		if off > 0.3 and y < 0.6:
			way = signf(dz)


func _dive(w: Sim, which: float, fast := -1.0, how := DIVE) -> void:
	_go(how, which)
	vel = Vector2(0.0, which * (fast if fast > 0.0 else w.n("goalie_dive_speed")))
	w.say("goalie_dive", 0.6)


## A loose ball near the net that they'd reach well before anyone else.
func _loose(w: Sim) -> Vector2:
	if w.carrier >= 0 or w.bpos.y > 0.6 or w.bvel.length() > 5.0:
		return Vector2.ZERO
	var b := w.ball2()
	var out := (b - Vector2(Rink.GOAL_X * side, 0)).length()
	if b.x * side > Rink.GOAL_X - 0.2 or out > w.n("goalie_roam"):
		return Vector2.ZERO
	var d := pos.distance_to(b)
	if w.m and w.m.ice == 1 - team and out > w.n("goalie_home"):
		return Vector2.ZERO
	if out > w.n("goalie_home"):                   # out of the crease only with nobody around
		for q: Runner in w.runners:
			if q.team != team and not q.out and (q.pos + q.vel * 0.5).distance_to(b) < w.n("goalie_alone"):
				return Vector2.ZERO
	for q: Runner in w.runners:
		if q.team != team and not q.out and q.pos.distance_to(b) < d + 0.8:
			return Vector2.ZERO
	return Vector2(b.x * side, b.y)


## Further out than that, with everybody a long way off: out to meet it, and send it on with the broom (playtest, R37). Only if they're there well before anybody.
func _far_out(w: Sim) -> Vector2:
	if w.dead_t > 0.0 or w.carrier >= 0 or w.shot_live or w.bpos.y > 0.4 or w.bvel.length() > w.n("goalie_far_ball") or w.m == null or w.m.phase != Match.Ph.PLAY or w.m.ice == 1 - team:      # an icing: leave it alone
		return Vector2.ZERO
	var b := w.ball2() + w.ballv2() * 0.3
	var out := b.distance_to(Vector2(Rink.GOAL_X * side, 0))
	if out > w.n("goalie_far") or b.x * side > Rink.GOAL_X - 0.8 or Rink.edge(b) > -1.0:
		return Vector2.ZERO
	var time := pos.distance_to(b) / w.n("goalie_out_speed")
	for q: Runner in w.runners:
		if q.out:
			continue
		var far := (q.pos + q.vel * 0.3).distance_to(b)
		if q.team != team and (far < w.n("goalie_far_alone") or minf(far, q.pos.distance_to(b)) < (time * 2.0 + 0.5) * 7.0 * 0.7) or q.team == team and not q.lying() and far / 6.0 < time + 0.4:
			return Vector2.ZERO
	return Vector2(b.x * side, b.y)


# ---------------------------------------------------------------- the broom
## How long each of them takes, and when it gets there.
func _swing_long() -> float:
	return 0.34 if swing == Swing.SAVE else 0.50


func _swing_lands() -> float:
	return _swing_long() * GoalieBody.SWING_HITS


func _start_swing(w: Sim, what: int, at: Vector2, across: float) -> void:
	swing = what
	swing_t = 0.0
	swing_at = at
	swing_way = across
	swing_up = 0.0
	w.say("goalie_swing", 0.5 if what == Swing.SAVE else 0.35)


## A low shot: the broom comes across to meet it, and is there when the ball is. Where they think it is, that is.
func _swing_at_shot(w: Sim, seen: Vector3, v: Vector3, z: float) -> void:
	if swing != Swing.NONE or not w.shot_live or not st in [UP, DOWN, POST] or w.bvel.x * side < w.n("goalie_hold_speed"):
		return
	if fposmod(w.shot_read.x * 61.0 + w.shot_read.y * 37.0, 1.0) > w.n("goalie_swing"):
		return
	var ahead := 0.62 if st == DOWN else 0.72
	var time := (pos.x * side - ahead - w.bpos.x * side) / (w.bvel.x * side)
	var lands := 0.34 * GoalieBody.SWING_HITS
	if time > lands or time < lands * 0.35:
		return
	var y := w.bpos.y + w.bvel.y * time - 0.5 * w.n("gravity") * time * time
	var off := z - v.z / maxf(v.x * side, 1.0) * ahead - pos.y
	if y > w.n("goalie_swing_low") or absf(off) > w.n("goalie_swing_reach"):
		return
	_start_swing(w, Swing.SAVE, Vector2(ahead, off), signf(off) if absf(off) > 0.05 else (1.0 if seen.z > pos.y else -1.0))
	swing_t = lands - time
	swing_up = clampf(y - w.n("ball_radius"), 0.0, 0.7)


## A loose ball just out of reach with one of theirs coming for it, or somebody carrying it too close. True while the broom's busy with it.
func _use_broom(w: Sim) -> bool:
	if swing in [Swing.SWEEP, Swing.POKE, Swing.PLAY]:
		return swing != Swing.POKE and swing_t < _swing_lands()
	if swing != Swing.NONE or swing_rest > 0.0 or not st in [UP, DOWN, POST] or w.shot_live or w.bpos.y > 0.4 or w.held():
		return false
	var b := w.ball2()
	var vb := w.ballv2()
	var lands := 0.50 * GoalieBody.SWING_HITS
	var to := (b + vb * lands if w.carrier < 0 else b + vb * lands * 0.8) - pos
	var at := Vector2(-to.x * side, to.y)              # out in front, and across
	var far := at.length()
	if far > w.n("goalie_broom_reach") or far < 0.45 or at.x < -0.15 or absf(at.angle()) > 1.5:
		return false
	var foe := 99.0
	var ours := 99.0
	for q: Runner in w.runners:
		if q.out or q.lying():
			continue
		if q.team != team:
			foe = minf(foe, q.pos.distance_to(b))
		else:
			ours = minf(ours, q.pos.distance_to(b))
	if w.carrier >= 0:
		var c: Runner = w.runners[w.carrier]
		if c.team == team or c.swing_kind != "" or w.m == null and w.drill.is_empty():
			return false
		swing_rest = w.n("goalie_broom_rest")
		if w.rnd() < w.close_up(team, "broom") * w.n("goalie_poke"):
			_start_swing(w, Swing.POKE, at, 0.0)
		return false
	if foe > w.n("goalie_sweep_foe") or ours < foe - 0.6 or vb.length() > 7.0 or foe > 1.4 and b.distance_to(pos) < 0.95 and vb.length() < 3.5:
		return false
	swing_rest = w.n("goalie_broom_rest") * 0.5
	if w.rnd() > w.close_up(team, "broom"):
		return false
	_start_swing(w, Swing.SWEEP, at, _clear_way(w))
	return swing == Swing.SWEEP


## Which side to sweep it to: where there's nobody of theirs, and never across the front of the net.
func _clear_way(w: Sim) -> float:
	var b := w.ball2()
	if absf(b.y) > 0.9:
		return signf(b.y)
	var room := [99.0, 99.0]
	for q: Runner in w.runners:
		if q.team != team and not q.out:
			for k in 2:
				room[k] = minf(room[k], q.pos.distance_to(b + Vector2(-0.8 * side, 2.2 * (k * 2 - 1))))
	return 1.0 if room[1] > room[0] else -1.0


func _swinging(w: Sim) -> void:
	swing_rest = maxf(swing_rest - Sim.DT, 0.0)
	if swing == Swing.NONE:
		return
	if st in [DIVE, STACK, COVER] or hold > 0.0 or off != IN:
		swing = Swing.NONE
		swing_t = 0.0
		return
	var before := swing_t
	swing_t += Sim.DT
	if swing != Swing.SAVE and swing_t < _swing_lands():      # eyes on the ball until it lands
		var to := w.ball2() + w.ballv2() * (_swing_lands() - swing_t) - pos
		swing_at = swing_at.move_toward(Vector2(-to.x * side, to.y), w.n("goalie_broom_follow") * Sim.DT).limit_length(w.n("goalie_broom_reach") + 0.1)
	if swing != Swing.SAVE and before < _swing_lands() and swing_t >= _swing_lands() and w.dead_t <= 0.0:
		_broom_lands(w)
	if swing_t >= _swing_long():
		swing = Swing.NONE
		swing_t = 0.0


func _broom_lands(w: Sim) -> void:
	var tip := pos + Vector2(-swing_at.x * side, swing_at.y)
	if w.held() or w.bpos.y > 0.5 or w.ball2().distance_to(tip) > (0.55 if swing != Swing.POKE else w.n("goalie_poke_near")):
		return
	if swing == Swing.POKE:
		if w.carrier < 0 or w.runners[w.carrier].team == team:
			return
		var c: Runner = w.runners[w.carrier]
		var near := Geometry2D.get_closest_point_to_segment(c.pos, pos, w.ball2())
		if near.distance_to(c.pos) < 0.3:              # their body is in the way
			return
		w.free_ball(null)
		c.lost_t = 0.4
		var s := signf(w.ball2().y - c.pos.y + 0.001) if absf(w.ball2().y) < 0.8 else signf(w.ball2().y)
		w.bvel = Vector3(-side * 2.5, 0.3, s * 5.0)
		w.goalie_touch(self)
		w.say("tap", 1.0)
		w.say("goalie_poke", 1.0, c)
		return
	if w.carrier >= 0:
		return
	var to := Vector2(-side * 0.45, swing_way).normalized() * w.n("goalie_sweep_speed")
	if swing == Swing.PLAY:
		var there := w.goalie_outlet(self) - w.ball2()
		to = there.normalized() * clampf(there.length() * 1.1, 8.0, 13.0)
	w.bvel = Vector3(to.x, 0.4, to.y)
	w.goalie_touch(self)
	for r: Runner in w.runners:
		r.lost_t = minf(r.lost_t, 0.15)
	w.say("strike", 0.45)
	w.say("goalie_plays" if swing == Swing.PLAY else "sweep", 0.6)


func _move(w: Sim, spot: Vector2, speed: float) -> void:
	match st:
		UP, POST:
			var here := Vector2(pos.x * side, pos.y)
			var go := ((spot - here) * 9.0).limit_length(speed)
			vel = vel.move_toward(Vector2(go.x * side, go.y), w.n("goalie_accel") * Sim.DT)
		DOWN:                                  # on the knees they can only slide a little
			var go := clampf((spot.y - pos.y) * 5.0, -1.0, 1.0) * w.n("goalie_slide")
			vel = vel.move_toward(Vector2(0, go), w.n("goalie_accel") * 0.6 * Sim.DT)
			if st_t > w.n("goalie_down_time") and not (w.shot_live and w.bvel.x * side > 4.0 and w.bpos.x * side > Rink.GOAL_X - 9.0 and w.bpos.x * side < Rink.GOAL_X):
				_go(RISE, way)
		DIVE, STACK:
			vel = vel.move_toward(Vector2.ZERO, w.n("goalie_dive_slow") * Sim.DT)
			if st_t > w.n("goalie_dive_time") + w.n("goalie_down_time"):
				_go(RISE, way)
		COVER, RISE:
			vel = vel.move_toward(Vector2.ZERO, 12.0 * Sim.DT)
			if st == RISE and st_t > w.n("goalie_rise_time"):
				_go(UP)
			elif st == COVER and st_t > 0.5:
				_go(RISE)
	var was := pos
	pos += vel * Sim.DT * (0.5 if air > 0.0 else 1.0)      # nothing to push off up there
	_stay(w, was)


## Never far from the net, unless they're out for a ball or on the way back from one.
func _stay(w: Sim, was: Vector2) -> void:
	var across := maxf(1.9, w.n("goalie_far") if gone else absf(was.y))
	var out := maxf(w.n("goalie_roam") + 0.3, w.n("goalie_far") if gone else Rink.GOAL_X - was.x * side)
	pos.y = clampf(pos.y, -across, across)
	pos.x = clampf(pos.x * side, Rink.GOAL_X - out, Rink.GOAL_X - 0.35) * side


## Fall on a loose ball within reach, or pick it out of the air.
func _smother(w: Sim) -> void:
	if gone and swing == Swing.NONE and w.ball2().distance_to(pos) < 1.15:      # out here it's only for the broom
		var to := w.ball2() + w.ballv2() * 0.2 - pos
		_start_swing(w, Swing.PLAY, Vector2(-to.x * side, to.y), signf(w.goalie_outlet(self).y - pos.y))
	if gone or swing in [Swing.SWEEP, Swing.PLAY]:
		smother = 0.0
		return
	var low := w.bpos.y < 0.5 and w.bvel.length() < 3.5 and w.ball2().distance_to(pos) < 1.0
	var high := busy > 0.0 and w.bpos.y >= 0.5 and w.bvel.length() < w.n("goalie_catch_speed") and st in [UP, DOWN, POST] \
		and Vector3(pos.x - 0.3 * side, 1.15 if st != DOWN else 0.85, pos.y).distance_to(w.bpos) < w.n("goalie_catch")
	if w.dead_t <= 0.0 and w.carrier < 0 and (low or high):
		smother += Sim.DT
		if smother > (minf(w.close_up(team, "grab"), w.n("goalie_cover_time") * 2.0) if high or st == DOWN else w.n("goalie_cover_time")):
			_hold(w)
	else:
		smother = 0.0


func _hold(w: Sim) -> void:
	hold = w.n("goalie_hold_time")
	kept = 0.0
	smother = 0.0
	var low := w.bpos.y < 0.6
	if low or st != UP:
		_go(COVER, signf(w.bpos.z - pos.y))
	else:
		_go(UP)
	w.free_ball(null)
	w.shot_live = false
	w.goalie_touch(self)
	w.say("smother")
	if w.m:
		w.m.goalie_has_it(w, self)


## Run over. They fall on their side and slide, and hang on to the ball if they had it.
func flatten(w: Sim, dir: Vector2, power: float) -> void:
	_go(DIVE, signf(dir.y) if absf(dir.y) > 0.1 else (1.0 if pos.y <= 0.0 else -1.0))
	flat_t = w.n("goalie_flat_time")
	vel = dir * clampf(power * 0.4, 1.0, 3.0)
	smother = 0.0
	swing = Swing.NONE
	swing_t = 0.0
	w.say("fall", 1.0)


func _lie(w: Sim) -> void:
	flat_t -= Sim.DT
	vel = vel.move_toward(Vector2.ZERO, 7.0 * Sim.DT)
	var was := pos
	pos += vel * Sim.DT
	_stay(w, was)
	limb = limb.move_toward(Vector2.ZERO, 3.0 * Sim.DT)
	if hold > 0.0:
		w.bpos = Vector3(pos.x - 0.42 * side, 0.15, pos.y + way * 0.3)
		w.bvel = Vector3.ZERO
	if flat_t <= 0.0:
		flat_t = 0.0
		_go(RISE, way)


func _holding(w: Sim) -> void:
	hold -= Sim.DT
	kept += Sim.DT
	vel = vel.move_toward(Vector2.ZERO, 12.0 * Sim.DT)
	pos += vel * Sim.DT
	limb = limb.move_toward(Vector2.ZERO, 2.0 * Sim.DT)
	if st == COVER and hold < w.n("goalie_rise_time") + 0.05:
		_go(RISE)
	elif st == RISE and st_t > w.n("goalie_rise_time"):
		_go(UP)
	var up := 1.0 - maxf(knees, cover)             # under them on the ice, then in the hands as they get up
	w.bpos = Vector3(pos.x - lerpf(0.42, 0.34, up) * side, lerpf(0.09, 0.95, up), pos.y)
	w.bvel = Vector3.ZERO
	if hold <= 0.0:
		if w.m and w.m.phase != Match.Ph.PLAY:     # the whistle's gone: they keep it until everybody lines up
			hold = 0.001
			return
		if w.m and (w.m.wait_hold > 0.0 or kept < w.n("goalie_decide") and not w.m.outlet_safe(w, self)):
			hold = 0.001                           # nobody to give it to yet: hang on to it
			return
		if w.m and w.m.goalie_keeps(w, self):
			w.m.wait_hold = 0.3
			hold = 0.001
			return
		_release(w)


func _release(w: Sim) -> void:
	_go(UP)
	var to := w.goalie_outlet(self)
	var d := (to - pos).normalized() * 10.0
	w.bpos = Vector3(pos.x - 0.6 * side, 0.2, pos.y)
	w.bvel = Vector3(d.x, 0.5, d.y)
	w.goalie_touch(self)
	for r: Runner in w.runners:
		r.lost_t = 0.0
	w.say("strike", 0.3)
	w.say("goalie_throw", 0.3)


## Everything the ball can hit, in the rink: [from, to, radius, what].
func parts() -> Array:
	var out := (PI if side > 0.0 else 0.0) + turn
	var f := Vector2(cos(out), sin(out))
	var r := Vector2(-f.y, f.x) * hand
	var rel := (_eye - pos) / tall
	var k := keep()
	for n: String in ["kick", "dive", "post"]:
		k[n] = float(k[n]) * hand
	k.swing_at = Vector2(k.swing_at.x, k.swing_at.y * hand) / tall
	k.swing_way = float(k.swing_way) * hand
	k.see = Vector3(rel.dot(f), _eye_y / tall, rel.dot(r))
	k.limb = arm() * Vector2(hand, 1.0) / tall
	var all := GoalieBody.shapes(k)
	for c: Array in all:
		for n in 2:
			var v: Vector3 = c[n] * tall
			c[n] = Vector3(pos.x + v.x * f.x + v.z * r.x, v.y, pos.y + v.x * f.y + v.z * r.y)
		c[2] = c[2] * tall
	return all


var _eye := Vector2.ZERO               # where the ball was when the body was last worked out: once a tick is enough
var _eye_y := 0.0
var _parts: Array = []
var _parts_at := -1


func _body(w: Sim) -> Array:
	if _parts_at != w.tick or _parts.is_empty():
		_parts_at = w.tick
		_eye = w.ball2()
		_eye_y = w.bpos.y
		_parts = parts()
	return _parts


func ball(w: Sim, prev: Vector3) -> void:
	if off == OFF or off == WANTED or w.ball2().distance_squared_to(pos) > 7.0:
		return
	if st == UP and st_t < 0.4 and w.last_touch == "goalie" and w.bvel.x * side < 0.0:
		return                                     # their own throw goes past their own broom
	var r := w.n("ball_radius")
	var hits := _body(w)
	if w.carrier < 0 and not w.shot_live and w.bvel.length() < 3.5 and w.bpos.y < 0.5:      # a loose one lying there: they don't push it away with the broom, they cover it
		hits = hits.filter(func(c: Array) -> bool: return not c[3] in ["broom", "blocker"])
	if hold > 0.0 or off != IN or w.bvel.x * side <= 0.0 or prev.x * side > pos.x * side + 0.5:      # from behind, off the boards or on its way out: just a body to bounce off
		var vn := w.bounce_off(hits, vel, r)
		if vn < -0.5 and w.dead_t <= 0.0:
			w.goalie_touch(self)
			w.say("body", clampf(-vn / 15.0, 0.1, 1.0))
		return
	if w.dead_t > 0.0:
		return
	# the first thing it runs into on the way from where it was
	var at := 2.0
	var what := ""
	for c: Array in hits:
		var reach: float = c[2] + r
		var near := Geometry3D.get_closest_points_between_segments(prev, w.bpos, c[0], c[1])
		if near[0].distance_squared_to(near[1]) < reach * reach:
			var t := prev.distance_to(near[0]) / maxf(prev.distance_to(w.bpos), 0.0001)
			if t < at:
				at = t
				what = c[3]
	if what == "":
		return
	var z := w.bpos.z - pos.y
	var swung := swing == Swing.SAVE and what == "broom"      # met with the broom, on purpose
	if not swung and what in ["broom", "blocker"] and absf(z) < 0.32 and st != DIVE and st != STACK:      # held across the front, so they're right behind it
		what = "body"
	var body := what == "body"
	var sp := w.bvel.length()
	var shot := w.shot_live
	var easy := sp < w.n("goalie_hold_speed") and w.bpos.y < 0.6 and (not shot or w.shot_far > 0.5) and (st == DOWN or st == UP)      # nothing to it: they keep it
	if w.shot_live:
		w.count_shot(1 - team)
		w.shot_live = false
	w.set_meta("sb", what)
	w.say("save", clampf(sp / 25.0, 0.2, 1.0))
	if shot and w.m and w.shot_by >= 0 and w.runners[w.shot_by].team != team:      # how good it was: hard, from close in, and the goalie at full stretch
		var best := clampf(sp / 25.0, 0.0, 1.0) + 0.5 * (1.0 - w.shot_far) + (0.6 if st == DIVE or st == STACK else 0.3 * absf(kick)) + clampf(absf(limb.x), 0.0, 0.6) * 0.6
		if best > w.n("goalie_big_save"):
			w.say("big_save", best, w.runners[w.shot_by])
	w.goalie_touch(self)
	w.bpos = prev.lerp(w.bpos, clampf(at, 0.0, 1.0)) - Vector3(side * 0.04, 0, 0)
	if easy or sp < w.n("goalie_hold_speed") * (1.0 if body else 0.6) and sp > 4.0 and what != "broom":
		_hold(w)
		return
	var sure := w.close_up(team, "hold")
	var again := busy > 0.0
	busy = w.n("goalie_busy")
	if shot and what in ["body", "glove", "arm"] and w.rnd() < sure * (1.0 if again else w.close_up(team, "first")) * lerpf(1.1, 0.5, clampf((sp - 10.0) / 20.0, 0.0, 1.0)):      # squeezed against the chest, or in the glove
		_hold(w)
		return
	if swung:                                      # knocked away to the side, along the ice
		w.say("swat", clampf(sp / 25.0, 0.3, 1.0))
		w.bvel = Vector3(-side * (1.5 + sp * 0.10), 0.5 + w.rnd() * 0.6, (swing_way if absf(z) < 0.4 else signf(z)) * (3.5 + sp * 0.22))
		return
	var kick_z := signf(z) if absf(z) > 0.05 else (1.0 if w.rnd() > 0.5 else -1.0)
	var back := -w.bvel.x
	if body:
		w.bvel = Vector3(back * 0.28, maxf(w.bvel.y, 0.0) * 0.3 + 0.8 * (1.0 - sure), w.bvel.z * 0.3 + kick_z * sp * (0.12 + 0.16 * sure))
	else:                                          # the better they are, the lower and the further to the side it goes
		w.bvel = Vector3(back * 0.2, (1.5 + w.rnd() * 1.5) * (1.0 - 0.7 * sure), w.bvel.z * 0.4 + kick_z * sp * (0.3 + 0.12 * sure))
	if shot and sp > w.n("goalie_kick_from") and w.rnd() < w.n("goalie_kick"):      # it comes off them hard, past whoever is standing there (playtest, R30)
		w.bvel = Vector3(w.bvel.x * w.n("goalie_kick_power"), minf(w.bvel.y, 1.2), w.bvel.z * 1.3)
	w.bvel.x = minf(w.bvel.x * side, -1.0) * side
