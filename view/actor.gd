class_name Actor
extends Node3D
## One player on screen: a figure, a shadow, a ring if someone is controlling them, and smooth movement between ticks.

var fig: Figure
var ring: MeshInstance3D
var swing := ""
var backhand := false                  # this swing, or the one they are winding up for
var age := 9.0
var push_t := 0.0
var was_pos := Vector2.ZERO
var was_face := 0.0
var was_vel := Vector2.ZERO
var off := Vector2.ZERO                # online: how far the picture still is from the truth
var off_face := 0.0
var cheer := 0.0                       # 1 while celebrating a goal
var party := ""                        # how: see data/celebrations.json
var party_t := 0.0
var empty := false                      # their broom is on the ice, after a fight
var glum := false                      # the other team just scored
static var fun: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/celebrations.json"))
var fell := 0                          # which kind of fall this one is, never the same twice running
var tumble := ""                       # how they're falling, or keeping on their feet: data/falls.json
var spin := 1.0
var _st_len := 0.5
var _was_down := false
var _was_st := 0
var _rules_fight := {}
var _pace := 1.0                       # slower than usual for a moment: the end of a fight
const BY: Array[String] = ["fall", "trip", "hit", "big", "slip", "boards", "boards"]
var seen := true                       # on screen? People who aren't are posed less often
var _owed := 0.0
static var eyes: Variant = null        # everybody watches this spot (a Vector3) instead of the ball: a fight
var last := {}                         # what was last drawn, kept for replays

var pull_t := -1.0                     # went too early on a face-off: seconds into pulling at a ball that isn't there, or -1
var draw_t := -1.0                     # won a face-off: seconds since, or -1
var draw_way := Vector2.ZERO           # and which way it went
var draw_face := 0.0
var _won := -1
var lunge := Vector2.ZERO              # stretching for a ball while they swing at it
var lunge_turn := 0.0
var over_t := 0.0                      # coming over the boards
const BACK := 0.44                      # how far behind the boards a climb starts, and how far past them it ends
const PAST := 0.5
const STRETCH_FROM := 1.25              # a swing at a ball further away than this: the body goes after it, this far at most
const STRETCH := 0.36
const OVER_UP := 0.92                   # how high somebody flies who gets knocked over the boards
var _shadow: MeshInstance3D


func _init(shirt: Color, trim: Color, number: int, goalie := false) -> void:
	fig = Figure.new()
	fig.shirt = shirt
	fig.trim = trim
	fig.number = number
	fig.is_goalie = goalie
	add_child(fig)
	_shadow = Shapes.blob(self, 1.25, 0.5)
	ring = Shapes.add(self, Shapes.disc(0.42, 0.52), Shapes.mat(Color(1, 1, 1, 0.9), 1.0, true))
	ring.visible = false


func remember(p: Runner) -> void:
	was_pos = p.pos
	was_face = p.face
	was_vel = p.vel if p.on_t <= 0.0 or p.pos.y > 0.0 else Vector2(0, 2.1)      # out of the penalty box they arrive walking


## After each game tick: keep track of where the swing is up to.
var ache_t := 0.0                      # hurt: seconds since they went down

## Nobody of theirs near: they run with one hand on the broom, like in the filmed game (R40).
func _alone(w: Sim, p: Runner) -> bool:
	var room: float = Teams.gear().broom.alone
	for q: Runner in w.runners:
		if q.team != p.team and not q.out and q.pos.distance_to(p.pos) < room:
			return false
	return true


## Too early on a face-off: the broom goes in and pulls back nothing. Mashing doesn't start it over, it does the whole thing and then again (playtest, R44).
func _pull(w: Sim, p: Runner, dt: float) -> void:
	var on: bool = w.m != null and not w.m.drawn and w.m.early[p.team] > 0.0 and (w.m.phase == Match.Ph.DRAW or w.m.phase == Match.Ph.PLAY) and w.m.centre(w, p.team) == p
	if pull_t < 0.0:
		pull_t = 0.0 if on else -1.0
		return
	pull_t += dt
	if w.m == null or w.m.drawn or p.st != Sim.St.RUN:
		pull_t = -1.0
	elif pull_t >= float(w.m.r.draw_pull):
		pull_t = 0.0 if on else -1.0


## Won a face-off: the broom takes the ball the way it goes (playtest's own ways, R47). The ball's already off: this is only the picture.
func _won_draw(w: Sim, p: Runner, dt: float) -> void:
	if w.m == null:
		return
	if draw_t >= 0.0:
		draw_t += dt
		if draw_t > float(w.m.r.draw_show) or p.st != Sim.St.RUN or p.swing_kind != "" or p.has_ball or w.m.phase != Match.Ph.PLAY:
			draw_t = -1.0
	if w.m.won_by != _won:
		if _won < 0 and w.m.won_by == p.team and w.m.phase == Match.Ph.PLAY and p.st == Sim.St.RUN and w.m.centre(w, p.team) == p and p.pos.distance_to(w.m.spot) < 1.6:
			draw_t = 0.0
			draw_face = was_face
			draw_way = w.ballv2().normalized() if w.ballv2().length() > 1.0 else -p.fwd()
		_won = w.m.won_by


## Lined up over the dot, waiting for it to drop?
func _takes_draw(w: Sim, p: Runner) -> bool:
	return w.m != null and p.st == Sim.St.RUN and not w.m.drawn and w.m.won_by < 0 and w.m.phase in [Match.Ph.DRAW, Match.Ph.PLAY] and w.m.centre(w, p.team) == p and p.pos.distance_to(w.m.spot) < 1.6


func tick(w: Sim, p: Runner, dt: float) -> void:
	ache_t = ache_t + dt if w.m and w.m.hurt_who == p.idx and p.lying() else 0.0
	_pull(w, p, dt)
	_won_draw(w, p, dt)
	age += dt
	push_t = maxf(push_t - dt, 0.0)
	if cheer > 0.0:
		party_t += dt
	var beside := (w.ball2() - p.pos).dot(p.right()) * p.hand      # + is on their broom's side
	if p.windup_t > 0.0:
		backhand = p.side * p.hand < 0.0
	if p.swing_kind != "" and (swing == "" or age > p.swing_len):
		if w.ball2().distance_to(p.pos) < 2.4 and (absf(beside) > 0.12 or not p.swing_kind in ["half", "full", "golf"]):
			backhand = beside < -0.12
		swing = p.swing_kind
		if swing != "kick" and swing != "flip" and swing != "golf" and w.bpos.y > 0.4 and w.bpos.y < 2.0 and w.ball2().distance_to(p.pos) < 3.0:
			swing = "air"
		age = 0.0
	if swing != "":                                  # the picture waits at the ball until the hit really happens
		var delay := p.swing_delay(swing)
		if p.swing_kind != "":
			age = minf(age, delay - 0.002)
		else:
			age = maxf(age, delay)
	if p.swing_kind == "" and age > (0.38 if p.has_ball or not swing in ["full", "golf"] else 0.60):      # a full one goes all the way round (the filmed game, R40)
		swing = ""
	var far := w.ball2() - p.pos
	var stretch := Vector2.ZERO
	if p.swing_kind != "" and p.st == Sim.St.RUN and w.bpos.y < 1.4 and far.length() < 2.1 and p.fwd().dot(far) > 0.0:
		stretch = far.normalized() * clampf(far.length() - STRETCH_FROM, 0.0, STRETCH)
	var turn := 0.0
	if p.swing_kind != "" and p.st == Sim.St.RUN and far.length() < 2.1 and far.length() > 0.9 and w.bpos.y < 1.4:      # and turns to one out to the side
		var to := p.fwd().angle_to(far)
		turn = signf(to) * clampf(absf(to) - 0.5, 0.0, 0.7)
	lunge_turn = lerpf(lunge_turn, turn, 1.0 - exp(-dt * (45.0 if turn != 0.0 else 7.0)))
	lunge = lunge.lerp(stretch, 1.0 - exp(-dt * (45.0 if stretch != Vector2.ZERO else 6.0)))
	if p.st == Sim.St.KNEES and p.knee_struck and swing == "":
		age = p.st_t


func show_runner(w: Sim, p: Runner, bp: Vector3, a: float, dt: float) -> void:
	if not visible and not p.out:
		fig.start_over()                       # back from the box: not still leaning the way they were when they left
	visible = not p.out
	_pace = 1.0
	if p.out:
		return
	off *= exp(-dt * 9.0)
	off_face *= exp(-dt * 9.0)
	last = picture(w, p, bp, a)
	_pose(dt * _pace)
	_cast()
	ring.position = Vector3(last.pos.x, 0.016, last.pos.y)


## Everything needed to draw them, a of the way from the last step of the game (0) to this one (1). Replays keep these at exactly 1.
func picture(w: Sim, p: Runner, bp: Vector3, a: float) -> Dictionary:
	var rp := (was_pos.lerp(p.pos, a) if was_pos.distance_to(p.pos) < 1.0 else p.pos) + off + lunge
	var rf := lerp_angle(was_face, p.face, a) + off_face + lunge_turn
	if draw_t >= 0.0:                                # they take it first and turn after it
		rf = lerp_angle(draw_face, rf, smoothstep(0.22, 0.52, draw_t + (a - 1.0) * Sim.DT))
	var f := Vector2(cos(rf), sin(rf))
	var rel := Vector2(bp.x, bp.z) - rp
	var local := Vector3(rel.dot(f), bp.y, rel.dot(Vector2(-f.y, f.x)))
	var lying := p.lying()
	var near := 2.7 if lying or p.st == Sim.St.KNEES else 2.2 if p.poke_t > 0.0 or swing != "" else 1.75
	var mine := w.carrier < 0 or w.carrier == p.idx          # nobody else's broom sticks to it
	var ball: Variant = null
	var meets := p.poke_t > 0.0
	if rel.length() < near and bp.y < 1.5 and local.x > -0.5 and not (lying and not p.dive_hold) and (mine or swing != "" or p.poke_t > 0.0):
		ball = local
	var soon := p.meets_in(w)
	if soon >= 0.0:                                  # it's on its way: the broom goes to where they'll get it, and is there in time
		var then := rel + (w.ballv2() - p.vel) * soon
		ball = Vector3(then.dot(f), clampf(bp.y + w.bvel.y * soon, 0.073, 0.45), then.dot(Vector2(-f.y, f.x)))
		meets = true
	elif p.has_ball and rel.length() < near and bp.y < 1.5:      # their own ball, left behind in a turn
		ball = local
	if w.m and w.m.phase == Match.Ph.DRAW:              # brooms down on the ice until it drops
		ball = null
	var draws := draw_t >= 0.0 or _takes_draw(w, p)
	if pull_t >= 0.0 or draws:
		ball = null
	var high: Variant = null
	if (p.trap_t > 0.0 or p.hop_t > 0.0) and rel.length() < 2.4 and bp.y > 0.8:
		high = Vector3(clampf(local.x, -0.1, 0.6), minf(bp.y, 2.35 + p.hop_y()), clampf(local.z, -0.6, 0.6))
	if (lying or p.st == Sim.St.STUMBLE or p.flung()) != _was_down:
		_was_down = not _was_down
		if _was_down:
			fell = (fell + 1 + randi() % 5) % 6
	if p.st != _was_st:                              # another way each time
		if p.st in [Sim.St.DOWN, Sim.St.STUMBLE] and not (p.st == Sim.St.DOWN and p.dived):
			_pick_fall(p)
		_was_st = p.st
	over_t = p.on_t
	var over := {}
	if over_t > 0.0:                                 # over the boards from the bench
		off = Vector2.ZERO
		var takes := w.n("over_climb") if p.over != 0.0 else float(w.m.r.climb if p.pos.y > 0.0 else w.m.r.door)
		var k := clampf(1.0 - (over_t - a * Sim.DT) / takes, 0.0, 1.0)
		over = climb(p.pos.x, k, -1.0, p.hand) if p.pos.y > 0.0 else through_door(p.pos, k, takes)
		if p.over < 0.0:                             # the same on the other side
			over = climb(p.pos.x, k, -1.0, -p.hand)
			over.pos.y = -over.pos.y
			over.face = -over.face
			over.vault.turn = -over.vault.turn
		rp = over.pos
		rf = over.face
		local = Vector3(3.0, 0.6, 0.0)
		ball = null
		high = null
	var d := {"pos": rp, "face": rf, "vel": was_vel.lerp(p.vel, a) if was_vel.distance_to(p.vel) < 2.5 else p.vel, "st": p.st, "fall": wrapf(p.fall_a - rf, -PI, PI) if p.st != Sim.St.DIVE and not p.dived else 0.0, "kind": fell, "dive": p.st == Sim.St.DIVE or p.dived and lying, "ball": ball, "windup": p.windup_t, "golf": p.golf_style and not backhand, "back": backhand and (swing != "" or p.windup_t > 0.0), "swing": swing,
		"age": age, "delay": p.swing_delay(swing), "push": push_t, "has": p.has_ball or p.dive_hold, "side": p.knee_side, "limb": Vector2.ZERO,
		"hop": p.hop_y(), "hit": p.hit_t > 0.0, "nudge": clampf((p.nudge_t - w.n("nudge_every") + w.n("nudge_show")) / w.n("nudge_show") * 2.0, 0.0, 1.0), "high": high,
		"look": _sees(local, rp, rf), "cheer": cheer, "skid": p.skid, "meets": meets and ball != null, "jab": p.poke_t > 0.0 and ball != null,
		"tumble": tumble if p.st == Sim.St.DOWN and not p.dived else "", "trips": tumble if p.st == Sim.St.STUMBLE else "", "trip_k": clampf(1.0 - (p.st_t - a * Sim.DT) / _st_len, 0.0, 1.0), "spin": spin,
		"alone": ball != null and p.has_ball and _alone(w, p),
		"rise": p.getting_up(w) > 0.0 or p.st == Sim.St.KNEES and p.knee_struck, "up": _risen(w, p, a)}
	if p.over != 0.0 and p.st == Sim.St.DOWN:        # knocked over the boards: up, across, and down behind them
		d.floor = OVER_UP * sin(PI * smoothstep(0.0, 1.0, minf(p.over_k(w) + a * Sim.DT / w.n("over_fly"), 1.0)))
		d.tumble = "over"
		d.over = true
	if pull_t >= 0.0:
		d.pull = clampf((pull_t + (a - 1.0) * Sim.DT) / float(w.m.r.draw_pull), 0.0, 1.0)
		d.pull_to = p.hand
	if draws:
		var dot := w.m.spot - rp
		d.draw = -1.0 if draw_t < 0.0 else maxf(draw_t + (a - 1.0) * Sim.DT, 0.0)
		d.draw_at = Vector3(dot.dot(f), 0.0, dot.dot(Vector2(-f.y, f.x)))
		d.draw_way = Vector3(draw_way.dot(f), 0.0, draw_way.dot(Vector2(-f.y, f.x)))
	if ball != null and p.has_ball and p.weave_len > 0.0 and p.windup_t <= 0.0 and swing == "":      # tapping it from side to side: how far along, and to where
		d.weave = clampf((p.weave_t + (a - 1.0) * Sim.DT) / p.weave_len, 0.0, 1.0)
		d.weave_to = p.weave_to
		d.weave_mid = p.side * w.n("weave_mid")
	if ball != null and p.has_ball and p.legs_t > 0.0 and swing == "":      # between their own feet: how far along
		d.legs = clampf(1.0 - (p.legs_t + (1.0 - a) * Sim.DT) / w.n("legs_time"), 0.0, 1.0)
		d.legs_go = w.n("legs_wait") / w.n("legs_time")
	if over.has("vault"):
		d.vault = over.vault
	elif not over.is_empty():
		d.merge({"vel": over.vel, "gate": true, "floor": over.floor}, true)
	if not over.is_empty() and not over.has("vault") or cheer <= 0.0 and p.st == Sim.St.RUN and swing == "" and ball == null and p.vel.length() < 3.5 and w.m and w.m.phase == Match.Ph.STOP:
		d.slack = true                                # play has stopped: nobody walks round ready to swing
	_pace = 1.0
	if w.m and w.m.fight.side_of(p.idx) >= 0:
		_rules_fight = w.m.r.fight
		if w.m.fight.ko >= 0:
			_pace = clampf((Fight.slow(w.m.fight.ko_t + 0.05, _rules_fight) - Fight.slow(w.m.fight.ko_t, _rules_fight)) / 0.05, 0.03, 1.0)      # never quite nothing: poses divide by it
		_box(d, w.m.fight, w.m.fight.side_of(p.idx), a)
	elif empty or ache_t > 0.0:
		d.hands = [Vector3(0.10, 0.90, -0.27), Vector3(0.10, 0.90, 0.27)]
		d.out = p.st == Sim.St.DOWN and p.fell == Runner.Fell.PUNCH and p.getting_up(w) <= 0.0
		if ache_t > 0.0:
			d.ache = ache_t + a * Sim.DT
	if cheer > 0.0:
		_celebrate(d, p, party_t - (1.0 - a) * Sim.DT)
	elif glum:
		d.look = Vector3(1.1, 0.0, 0.1)
		d.glum = true
	return d


## Where their head turns: the ball, or the fight.
func _sees(ball: Vector3, at: Vector2, face: float) -> Vector3:
	if eyes == null:
		return ball
	var to := Vector2(eyes.x, eyes.z) - at
	return Vector3(to.dot(Vector2.from_angle(face)), eyes.y, to.dot(Vector2.from_angle(face + PI * 0.5)))


## How far up they are, smooth in between two steps of the game. Without that an arm twitched back and forth on screens faster than 60 pictures a second (playtest, R42).
func _risen(w: Sim, p: Runner, a: float) -> float:
	var up := p.getting_up(w)
	if up <= 0.0 or up >= 1.0:
		return up
	return maxf(up - (1.0 - a) * Sim.DT / (w.n("knee_up_time") if p.st == Sim.St.KNEES else p.up_time(w)), 0.001)


## Which way they go down this time, by what did it.
func _pick_fall(p: Runner) -> void:
	_st_len = maxf(p.st_t, 0.1)
	spin = 1.0 if randf() < 0.5 else -1.0
	var from: Array = Figure.falls["by" if p.st == Sim.St.DOWN else "stumbles"][BY[clampi(p.fell, 0, BY.size() - 1)]]
	var others := from.filter(func(x: String) -> bool: return x != tumble)
	tumble = (others if not others.is_empty() else from).pick_random()
	if p.st == Sim.St.DOWN and p.fell in [Runner.Fell.HIT, Runner.Fell.BIG] and fell % 3 == 1:      # a real hit doesn't sit them down
		fell += 1


## Fists up, circling. A punch is drawn back, thrown and brought back again, and the whole body goes into it. Four kinds: straight, over the top, a hook and an uppercut.
func _box(d: Dictionary, f: Fight, k: int, a: float) -> void:
	var s := f.sides[k]
	var on := s.do_t + a * Sim.DT
	var up := smoothstep(0.3, 0.8, f.t)
	var beat := f.t * 5.2 + k * 1.9
	var ahead := Vector2.from_angle(d.face)
	var tired := smoothstep(0.35, 0.05, s.left)                                  # nearly done: the hands come down and they sway
	var guard: Array[Vector3] = [Vector3(0.30, 1.40 - 0.16 * tired + sin(beat) * 0.018, -0.13), Vector3(0.20, 1.36 - 0.20 * tired + cos(beat * 0.9) * 0.018, 0.14)]
	var low := 0.0
	var twist := 0.10                                                          # left side a little ahead
	var sway := Vector2(0.05 + sin(beat * 0.5) * 0.03, sin(beat * 0.42 + 1.0) * (0.05 + 0.10 * tired))
	var snap := Vector2.ZERO
	var drive := 0.0
	d.pos += ahead * sin(beat * 0.5) * 0.035
	match s.do:
		Fight.Do.PUNCH:
			var p := _throw(guard[s.fist], s.fist, s.n % 4, on, 0.13, 0.30)
			guard[s.fist] = p.hand
			twist = p.twist
			drive = p.out
			low = p.low
			sway += Vector2(0.20 * p.out, 0.0)
			d.pos += ahead * 0.24 * p.out
		Fight.Do.DUCK:
			low = 1.0
			sway += Vector2(0.10, 0.22 * (1.0 if k == 0 else -1.0) * sin(minf(on * 7.0, PI)))
			guard[0] += Vector3(-0.06, -0.42, 0.0)
			guard[1] += Vector3(-0.02, -0.42, 0.0)
		Fight.Do.DODGE:
			var over := sin(PI * clampf(on / 0.36, 0.0, 1.0))
			var way := 1.0 if s.fist == 0 else -1.0
			d.pos += ahead.orthogonal() * -0.32 * over * way - ahead * 0.14 * over
			sway += Vector2(-0.16, 0.34 * way) * over
			low = 0.30 * over
	if s.hurt_t > 0.0 and s.do != Fight.Do.PUNCH or s.hurt_t > 0.12:            # rocked: the head goes first
		var hit := pow(clampf(s.hurt_t / 0.34, 0.0, 1.0), 1.3)
		var kind := s.by / 2 % 4
		var side := 1.0 if s.by % 2 == 1 else -1.0                             # which way it turns them: + is to their right
		snap = {0: Vector2(-0.15 * side, 0.45), 1: Vector2(-0.35 * side, -0.35), 2: Vector2(-0.95 * side, 0.10), 3: Vector2(0.0, 0.75)}[kind] * hit
		twist -= (0.75 if kind == 2 else 0.35) * side * hit
		sway += Vector2(-0.34 if kind != 1 else 0.12, 0.22 * side * float(kind == 2)) * hit
		d.pos -= ahead * 0.17 * hit
		guard[0] += Vector3(-0.08, -0.10, -0.12) * hit
		guard[1] += Vector3(-0.08, -0.10, 0.12) * hit
	var rest := [Vector3(0.12, 0.95, -0.28), Vector3(0.12, 0.95, 0.28)]
	d.merge({"hands": [(rest[0] as Vector3).lerp(guard[0], up), (rest[1] as Vector3).lerp(guard[1], up)], "ball": null, "high": null, "slack": false, "windup": 0.0, "hit": false, "push": 0.0,
		"box": 0.24 + 0.66 * low, "look": Vector3(1.0, 1.55 - 0.5 * low, 0.0), "vel": Vector2.ZERO, "twist": twist, "sway": sway * up, "snap": snap, "drive": drive, "strain": 0.9 if s.do == Fight.Do.PUNCH or s.hurt_t > 0.0 else 0.45}, true)
	if f.ko >= 0:
		_last_punch(d, f, k, a, guard)


## One punch, `on` seconds into it: where the hand is, how far the shoulders are round, and how much it's out (0 to 1).
func _throw(from: Vector3, fist: int, kind: int, on: float, lands: float, ends: float) -> Dictionary:
	var sg := -1.0 if fist == 0 else 1.0
	var back: Vector3 = [from + Vector3(-0.14, -0.04, 0.03 * sg), from + Vector3(-0.16, 0.16, 0.10 * sg), Vector3(0.06, 1.34, 0.46 * sg), Vector3(0.10, 0.94, 0.20 * sg)][kind]
	var by: Vector3 = [from.lerp(Vector3(0.9, 1.54, 0.0), 0.5), Vector3(0.50, 1.86, 0.20 * sg), Vector3(0.72, 1.48, 0.50 * sg), Vector3(0.62, 0.98, 0.12 * sg)][kind]
	var to: Vector3 = [Vector3(0.94, 1.54, 0.02 * sg), Vector3(0.88, 1.52, -0.02 * sg), Vector3(0.80, 1.54, -0.14 * sg), Vector3(0.74, 1.66, 0.0)][kind]
	var load := smoothstep(0.0, lands * 0.42, on)
	var go := pow(clampf((on - lands * 0.38) / (lands * 0.62), 0.0, 1.0), 1.5)
	var home := smoothstep(lands + (ends - lands) * 0.25, ends, on)
	var hand := from.lerp(back, load).bezier_interpolate(back.lerp(by, 0.6), by, to, go) if go > 0.0 else from.lerp(back, load)
	return {"hand": hand.lerp(from, home), "twist": lerpf(lerpf(0.10, -0.50 * sg, load), 0.85 * sg, go) * (1.0 - home) + 0.10 * home, "out": go * (1.0 - home), "low": (0.42 if kind == 3 else 0.10) * load * (1.0 - go)}


## The one that ends it. Everything here runs on Fight.slow, so it hangs for a moment as it lands.
func _last_punch(d: Dictionary, f: Fight, k: int, a: float, guard: Array[Vector3]) -> void:
	var how: Dictionary = Figure.falls.ko[clampi(f.ko, 0, (Figure.falls.ko as Array).size() - 1)]
	var on := Fight.slow(f.ko_t + a * Sim.DT, _rules_fight)
	if k != f.won:
		d.merge({"tumble": how.way, "kind": int(how.kind), "spin": 1.0 if f.a % 2 == 0 else -1.0, "out": f.ko_t > 0.3, "sway": Vector2.ZERO, "twist": 0.0, "snap": Vector2(0.0, 0.5) * exp(-on * 6.0), "look": Vector3(1.0, 1.6, 0.0)}, true)
		d.erase("box")
		return
	var fist := f.sides[k].fist
	var p := _throw(guard[fist], fist, int(how.punch), 0.13 + maxf(on - 0.10, 0.0) * 0.45, 0.13, 0.36)      # right through and beyond
	guard[fist] = p.hand
	d.pos += Vector2.from_angle(d.face) * 0.30 * p.out
	var stands := smoothstep(0.75, 1.3, on)                                    # looks down at them, then both arms go up
	var wins := smoothstep(1.55, 1.95, on)
	var pump := absf(sin(on * 5.5)) * 0.10
	var hang: Array[Vector3] = [Vector3(0.12, 0.92, -0.33), Vector3(0.12, 0.92, 0.33)]
	var high: Array[Vector3] = [Vector3(0.06, 1.98 + pump, -0.36), Vector3(0.06, 1.98 + pump, 0.36)]
	d.merge({"hands": [guard[0].lerp(hang[0], stands).lerp(high[0], wins), guard[1].lerp(hang[1], stands).lerp(high[1], wins)], "box": lerpf(0.30, 0.06, stands), "twist": p.twist * (1.0 - stands), "drive": p.out,
		"sway": Vector2(0.24 * p.out, 0.0), "joy": wins, "strain": 1.0 - stands, "look": Vector3(1.0, 1.4, 0.0).lerp(Vector3(1.7, 0.2, 0.0), stands * (1.0 - wins))}, true)
	if stands > 0.5:
		d.erase("box")


## Only the picture: the game itself doesn't know about any of this.
func _celebrate(d: Dictionary, p: Runner, on: float) -> void:
	d.party = party
	d.party_t = on
	if p.st != Sim.St.RUN:
		return
	var down := on > float(fun.down_after)
	match party:
		"knees":
			if down: d.st = Sim.St.KNEES
		"slide":
			if down:
				d.merge({"st": Sim.St.DOWN, "fall": 0.0, "kind": 0, "dive": true}, true)
		"jump":
			if p.vel.length() < 3.5: d.hop = absf(sin(on * 6.5)) * 0.20


## Climbing the boards by the benches. k: 0 to 1. way: -1 onto the ice, 1 off it. The figure turns side-on, so the boards run along beside them.
static func climb(x: float, k: float, way: float, hand: float) -> Dictionary:
	var d := lerpf(-BACK, PAST, smoothstep(0.14, 0.9, k))
	var turn := 0.95 * hand * smoothstep(0.0, 0.25, k) * (1.0 - smoothstep(0.72, 1.0, k))
	return {"pos": Vector2(x, Rink.HALF_WID + d * way), "face": way * PI * 0.5 + turn, "vault": {"k": k, "rail": -d, "turn": turn}}


## Out of the penalty box, from where Benches had them waiting to `to` on the ice, over the step.
static func through_door(to: Vector2, k: float, seconds: float) -> Dictionary:
	var s := signf(to.x)
	var from := Vector2(s * Benches.WAIT_X, Benches.LANE - 0.05)
	var by := Vector2(to.x - s * 0.42, from.y)                     # round behind the open door, then straight ahead through the hole
	var hole := Vector2(to.x, to.y - 0.75)
	var pos := from.bezier_interpolate(by, hole, to, k)
	var way := from.bezier_derivative(by, hole, to, k)
	return {"pos": pos, "vel": way / seconds, "face": lerp_angle(PI * 0.5, way.angle(), sin(PI * k) * 0.45), "floor": Benches.step_up(pos.y)}


func start_party(how: String) -> void:
	cheer = 1.0
	party = how
	party_t = 0.0


func calm() -> void:
	saved_t = 9.0
	cheer = 0.0
	slump = 0.0
	glum = false
	party = ""


## Goalies: 1 = just let one in.
var slump := 0.0


## Goalies: a shot has just been stopped. Remembers where, for what they do next.
var saved_t := 9.0
var saved_at := Vector2.ZERO
var saved_no := 0


func saves(events: Array, g: Goalie, b: Vector3) -> void:
	saved_t += Sim.DT
	if saved_t < 3.0 and (g.st != saved_st and g.st in [Goalie.DOWN, Goalie.DIVE, Goalie.STACK] or saved_t > 0.25 and g.limb.length() > 0.2):      # busy with the next one
		saved_t = 9.0
	saved_st = g.st
	for e: Dictionary in events:
		if e.type == "save" and absf(b.x - g.pos.x) < 2.0 and e.power > 0.35:
			saved_t = 0.0
			saved_at = Vector2(-(b.z - g.pos.y) * g.side, b.y)
			saved_no += 1

var saved_st := 0


func show_goalie(g: Goalie, bp: Vector3, a: float, dt: float) -> void:
	visible = g.off != Goalie.OFF and g.off != Goalie.WANTED
	push_t += dt                                        # for goalies: since they threw it out
	last = picture_goalie(g, bp, a)
	_pose(dt)
	_shadow.position = Vector3(last.pos.x, 0.01, last.pos.y)


func picture_goalie(g: Goalie, bp: Vector3, a: float) -> Dictionary:
	var gp := was_pos.lerp(g.pos, a) if was_pos.distance_to(g.pos) < 1.0 else g.pos
	var face := (PI if g.side > 0.0 else 0.0) + lerp_angle(was_face, g.turn, a)      # toward the ball: the game decides, so the ball hits what you see
	var rel := (Vector2(bp.x, bp.z) - gp).rotated(-face)
	var d := {"pos": gp, "face": face, "vel": was_vel.lerp(g.vel, a) if g.st == Goalie.UP else Vector2.ZERO, "st": 0, "ball": null, "windup": 0.0, "golf": false, "swing": "",
		"age": 9.0, "delay": 0.0, "push": 0.0, "has": false, "side": 1.0, "rise": false, "hop": 0.0, "hit": false, "high": null,
		"look": _sees(Vector3(rel.x, bp.y, rel.y), gp, face), "cheer": cheer, "limb": g.arm(), "keep": g.keep()}
	d.keep.merge({"saved": saved_t - (1.0 - a) * Sim.DT if saved_t < 9.0 else 9.0, "save_at": saved_at, "save_no": saved_no})
	d.keep.merge({"grab": Vector3(rel.x, bp.y, rel.y) if g.hold > 0.0 else null, "throw": push_t, "slump": slump})
	return d


func remember_goalie(g: Goalie) -> void:
	was_pos = g.pos
	was_face = g.turn
	was_vel = g.vel


## Someone who isn't in the game's rules, like a referee.
func show_person(d: Dictionary, dt: float) -> void:
	last = d
	_pose(dt)
	_shadow.position = Vector3(d.pos.x, 0.01, d.pos.y)


const UNSEEN := 0.06                    # seconds between poses for people off the screen

func _pose(dt: float) -> void:
	_owed += dt
	if seen or _owed > UNSEEN:
		fig.pose(last, _owed)
		_owed = 0.0
	else:
		fig.stepped = false
		fig.landed = false
		fig.go_along(last)


## The soft shadow goes under the whole body, not under the feet.
func _cast() -> void:
	var g := fig.ground()
	var long := clampf(float(g[2]) - 0.35, 0.0, 1.4)
	_shadow.position = Vector3(g[0].x, 0.01, g[0].y).lerp(Vector3(last.pos.x, 0.01, last.pos.y), 0.0 if long > 0.0 else 0.5)
	_shadow.rotation.y = -float(g[1])
	_shadow.scale = Vector3(1.0 + long * 0.55, 1.0, 1.0 - long * 0.12)


## In between two moments on the tape. Things that start over (a new swing, somebody put somewhere else) don't glide.
const GLIDES: Array[String] = ["vel", "limb", "windup", "hop", "skid", "push", "cheer", "side", "bend", "up"]
const GLIDES_ON: Array[String] = ["age", "weave", "legs", "party_t", "ache"]
const GLIDES_IF: Array[String] = ["ball", "look", "high"]

static func between(one: Dictionary, two: Dictionary, a: float) -> Dictionary:
	if two.is_empty() or (one.pos as Vector2).distance_to(two.pos) > 1.0:
		return one
	var d := one.duplicate()
	d.pos = (one.pos as Vector2).lerp(two.pos, a)
	d.face = lerp_angle(one.face, two.face, a)
	for k in GLIDES:
		if one.has(k) and two.has(k):
			d[k] = lerp(one[k], two[k], a)
	for k in GLIDES_ON:
		if one.has(k) and two.has(k) and two[k] > one[k]:
			d[k] = lerpf(one[k], two[k], a)
	for k in GLIDES_IF:
		if one.get(k) != null and two.get(k) != null and (one[k] as Vector3).distance_to(two[k]) < 1.5:
			d[k] = (one[k] as Vector3).lerp(two[k], a)
	if one.has("hands") and two.has("hands"):
		d.hands = [(one.hands[0] as Vector3).lerp(two.hands[0], a), (one.hands[1] as Vector3).lerp(two.hands[1], a)]
	if one.has("vault") and two.has("vault"):
		d.vault = (one.vault as Dictionary).duplicate()
		for k: String in one.vault:
			d.vault[k] = lerpf(one.vault[k], two.vault[k], a)
	if one.has("keep") and two.has("keep"):
		var k: Dictionary = (one.keep as Dictionary).duplicate()
		for n: String in ["knees", "kick", "dive", "cover", "post", "wide", "alert", "slump", "air"]:
			if k.has(n) and two.keep.has(n):
				k[n] = lerpf(k[n], two.keep[n], a)
		for n: String in ["saved", "t", "swing"]:
			if k.has(n) and two.keep.has(n) and two.keep[n] > one.keep[n]:
				k[n] = lerpf(one.keep[n], two.keep[n], a)
		if two.keep.throw > one.keep.throw:
			k.throw = lerpf(one.keep.throw, two.keep.throw, a)
		if one.keep.get("grab") != null and two.keep.get("grab") != null:
			k.grab = (one.keep.grab as Vector3).lerp(two.keep.grab, a)
		d.keep = k
	return d


func replay(d: Dictionary, dt: float) -> void:
	last = d
	fig.pose(d, dt)
	_cast()
