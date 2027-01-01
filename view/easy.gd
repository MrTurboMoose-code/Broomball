class_name Easy
extends RefCounted
## Simple controls: presses some buttons for you, the way a person would. Only adds presses to a SimInput, so the game and online play don't know the difference.

static var set_up: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/simple.json"))

var hands_full := false          # Shoot is down: they're after a hit, so don't poke the ball away first
var did := {}                    # what it pressed last, for the tests
var _wait := {}                  # thing: seconds until it may do that again
var _been := {}                  # thing: how long there's been a reason to
var _who := -1


## Before the buttons are read: which side the ball should be on.
func side(w: Sim, at: int, dt: float, was: float) -> float:
	for k: String in _wait:
		_wait[k] = maxf(_wait[k] - dt, 0.0)
	if at != _who:
		_who = at
		_been.clear()
	did.clear()
	if at < 0 or _wait.get("side", 0.0) > 0.0:
		return was
	var p := w.runners[at]
	var foe := _foe(w, p)
	if not p.has_ball or foe == null or foe.pos.distance_to(p.pos) > float(set_up.side_from):
		if _long("back", p.has_ball and was < 0.0 and not hands_full and p.windup_t <= 0.0 and p.swing_kind == "", dt) > float(set_up.side_back):      # no button for it here: back to the forehand when there's time
			_been.back = 0.0
			did.side = true
			return 1.0
		return was
	_been.back = 0.0
	var over := (foe.pos - p.pos).dot(p.right())
	if absf(over) < 0.35:                                # straight ahead or behind: either side will do
		return was
	var want := -signf(over) * p.hand                    # side_pref counts from their forehand
	if want != was:
		_wait.side = float(set_up.side_again)
		did.side = true
	return want


## After they're read: the rest. `game`: a real game, not practice.
func help(i: SimInput, w: Sim, at: int, dt: float, game: bool) -> void:
	if at < 0 or w.held() or w.dead_t > 0.0 or game and (w.m.phase == Match.Ph.DRAW or not w.m.drawn):      # a face-off is all yours: no jumping at the ball in the ref's hand
		return
	var p := w.runners[at]
	if p.out:
		return
	if p.st != Sim.St.RUN:
		_been.erase("poke")
		if game and p.lying() and not p.dive_hold:       # no use lying there
			_change(i, w, p, dt)
		return
	if p.has_ball:
		var foe := _foe(w, p)
		if foe and i.move.length() < float(set_up.shield_stick) and foe.pos.distance_to(p.pos) < float(set_up.shield_from) and not i.windup and not i.release_shot and i.pass_power < 0.0 and i.flip_power < 0.0:
			i.shield = true
			did.shield = true
		return
	if _wait.get("jump", 0.0) <= 0.0 and not i.kick and _high_one(w, p):
		i.kick = true
		_wait.jump = float(set_up.jump_again)
		did.jump = true
		return
	if not game:
		return
	var theirs := w.carrier >= 0 and w.runners[w.carrier].team != p.team
	if _long("poke", theirs and p.in_reach(w, w.n("poke_reach")) and p.poke_cool <= 0.0, dt) > float(set_up.poke_after) and _wait.get("poke", 0.0) <= 0.0 and not hands_full:
		i.poke = true
		_wait.poke = float(set_up.poke_again)
		did.poke = true
	_change(i, w, p, dt)


func _change(i: SimInput, w: Sim, p: Runner, dt: float) -> void:
	var busy := i.wrist or i.windup or i.dive or i.poke or i.swap or p.hit_t > 0.0 or p.windup_t > 0.0 or p.hop_t > 0.0
	var ours := w.carrier >= 0 and w.runners[w.carrier].team == p.team or w.pass_for >= 0 and w.runners[w.pass_for].team == p.team
	if _long("switch", not busy and not ours and _better(w, p), dt) > float(set_up.switch_after) and _wait.get("switch", 0.0) <= 0.0:
		i.swap = true
		_wait.switch = float(set_up.switch_again)
		did.switch = true


func _long(what: String, so: bool, dt: float) -> float:
	_been[what] = float(_been.get(what, 0.0)) + dt if so else 0.0
	return _been[what]


func _foe(w: Sim, p: Runner) -> Runner:
	var best: Runner = null
	for q: Runner in w.runners:
		if q.team != p.team and not q.out and not q.lying() and (best == null or q.pos.distance_squared_to(p.pos) < best.pos.distance_squared_to(p.pos)):
			best = q
	return best


## A loose ball in the air that a hand gets to, now or with a jump. Not our own shot, and not a pass over somebody to somebody else.
func _high_one(w: Sim, p: Runner) -> bool:
	if w.carrier >= 0 or w.last_by == p.idx or w.bpos.y < 0.9 or w.shot_live and w.last_team == p.team or w.pass_for >= 0 and w.pass_for != p.idx and w.runners[w.pass_for].team == p.team:
		return false
	if w.bpos.y < 2.3 and w.ball2().distance_to(p.pos) < 1.25:
		return true
	return p.would_jump(w)


## Somebody on your team is clearly better placed: the one a press would give you.
func _better(w: Sim, p: Runner) -> bool:
	if w.m == null or w.m.ps >= 0 or int(w.m.r.get("stay", -1)) >= 0:
		return false
	var b := w.ball2() + w.ballv2() * 0.4
	var mine := p.pos.distance_to(b)
	return w.runners.any(func(q: Runner) -> bool: return q.team == p.team and q != p and not q.out and not q.lying() and q.on_t <= 0.0 and not w.person(q.idx) and q.pos.distance_to(b) < mine - float(set_up.switch_closer))
