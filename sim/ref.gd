class_name Ref
extends RefCounted
## One of the two referees. They follow the play along the boards and one of them drops the ball. Nothing they do changes the game
## and the ball goes past them, but they're really there, so somebody can hit one. That's never a good idea.

static var SIDE := 10.7:               # how far out they skate, near the boards
	get: return Rink.HALF_WID - 1.8
const FAST := 6.2
const STATE := {"pos": "p", "vel": "v", "down_t": "z", "fall_a": "a", "still": "b"}

var idx := 0
var pos := Vector2.ZERO
var vel := Vector2.ZERO
var down_t := 0.0                      # knocked over: seconds until they're back up
var fall_a := 0.0                      # which way they fell
var still := false                     # making the call: they stand where they are until play goes on


func wants(w: Sim) -> Vector2:
	var side := 1.0 if idx == 0 else -1.0
	var m := w.m
	if m.phase == Match.Ph.DRAW:
		if m.dropper == idx:                        # across from the camera, so nobody hides the ball
			return m.spot + Vector2(0, -0.74 * m.cam)
		return Vector2(clampf(m.spot.x - signf(m.spot.x + 0.01) * 9.0, 3.0 - Rink.GOAL_X, Rink.GOAL_X - 3.0), side * SIDE)
	if m.fight.on:                                  # behind them, one on either side, letting them get it over with
		return m.fight.mid - Vector2.from_angle(m.fight.look).rotated(0.8 if idx == 0 else -0.8) * 3.0
	var b := w.ball2()
	var way := float(m.ref_way)
	var x := b.x + (3.5 if way == side else -8.0) * way                  # one ahead of the play, one behind
	var at := Vector2(clampf(x, 0.6 - Rink.GOAL_X, Rink.GOAL_X - 0.6), side * SIDE)
	if absf(b.y - at.y) < 3.2 and absf(b.x - at.x) < 3.5:                # play is coming along the boards: get out of the way
		at.x = b.x - way * 4.5
	var over := Rink.edge(at) + 1.0
	if over > 0.0:
		at -= Rink.edge_normal(at) * over
	return at


func place(w: Sim) -> void:
	pos = wants(w)
	vel = Vector2.ZERO
	down_t = 0.0
	still = false


func step(w: Sim) -> void:
	var dt := Sim.DT
	if down_t > 0.0:
		down_t -= dt
		vel = vel.move_toward(Vector2.ZERO, 6.0 * dt)
		pos += vel * dt
		_boards(0.8)
		return
	var drops: bool = w.m.dropper == idx
	var at := pos
	var go := wants(w) - at
	if drops and w.m.phase == Match.Ph.PLAY:                              # back out of the face-off
		go = Vector2(0, -float(w.m.cam)) * 3.0
	var push := Vector2.ZERO
	for p: Runner in w.runners:
		if not p.out and not drops and not (p.hit_t > 0.0 and p.hit_on == idx + 3):      # they didn't see that one coming
			var away := at - p.pos
			if away.length() < 1.3:
				push += away.normalized() * (1.3 - away.length()) * 9.0
	var v := (go * 1.6).limit_length(FAST) if go.length() > 0.35 else Vector2.ZERO
	if still:
		v = Vector2.ZERO
	vel = vel.move_toward(v + push, dt * 9.0)
	pos += vel * dt
	var pushed := pos
	if not drops:
		for p: Runner in w.runners:                                       # nobody runs through the ref
			var gap := pos - p.pos
			if not p.out and gap.length() < 0.6:
				pos += (gap.normalized() if gap.length() > 0.01 else Vector2.UP) * (0.6 - gap.length())
	_boards(0.5)
	if pos != pushed:
		vel = vel.limit_length((pos - at).length() / dt)


func _boards(room: float) -> void:
	var over := Rink.edge(pos) + room
	if over > 0.0:
		var wall := Rink.edge_normal(pos)
		pos -= wall * over
		vel -= wall * maxf(vel.dot(wall), 0.0)      # the boards stop you: only go along them


func floor_them(w: Sim, dir: Vector2, power: float) -> void:
	down_t = w.n("ref_down_time") + w.n("up_time")
	fall_a = dir.angle()
	vel = dir * clampf(power * 0.45, 1.5, 3.5)
