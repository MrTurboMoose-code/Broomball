class_name BrainMini
extends Brain
## The computer on the small rink (Mini): three a side and no lines to worry about, so where to be without the ball is a lot simpler.
## One goes for the ball, one looks after our net, one goes where there's room. What they do with the ball is the same as in a real game.


func _who_steps(_w: Sim, _team: int) -> void: pass
func _who_joins(_w: Sim, _team: int) -> void: pass
func _who_presses(_w: Sim, _team: int) -> void: pass
func _who_camps(_w: Sim, _team: int) -> void: pass


func _place(w: Sim, p: Runner, plan: Dictionary) -> void:
	var a := p.att
	var t := p.team
	var b := w.ball2()
	var bx := b.x * a
	var mine := w.carrier >= 0 and w.runners[w.carrier].team == t
	if w.carrier < 0:
		mine = _when[t] < _when[1 - t] - 0.1
	plan.shield = false
	plan.sprint = false
	plan.must = false
	plan.brisk = true
	if w.m.leaving(w, p) and p.idx != _first[t] and (mine or bx > 2.0):
		plan.to = Match.door(t)
		plan.sprint = true
		plan.must = true
		return
	if w.carrier < 0 and p.idx == _first[t]:
		plan.to = _meet[t]
		plan.sprint = _when[1 - t] < _when[t] + 0.7
		plan.must = plan.sprint
		return
	var goal := Vector2(-GOAL * a, 0)
	var at_it := w.carrier if mine else -1                   # who is busy with the ball on our side
	if not mine:
		at_it = _first[t]
		if w.carrier >= 0:
			var c := w.runners[w.carrier]
			at_it = _closest(w, t, c.pos + c.vel * 0.3)
			for h: int in w.ctrl:
				if h >= 0 and w.runners[h].team == t and not w.runners[h].out and w.runners[h].pos.distance_to(c.pos) < float(ways.person.press):
					at_it = h
			if p.idx == at_it:                                # between them and our net, and then at them
				var lead := c.pos + c.vel * clampf(p.pos.distance_to(c.pos) / 8.0, 0.0, 0.7)
				plan.to = lead + (goal - lead).normalized() * (0.7 + float(skill[t].gap) * 0.7)
				plan.sprint = (p.pos - c.pos).dot(goal - c.pos) < 0.0
				plan.must = plan.sprint
				return
	elif at_it < 0:
		at_it = _first[t]
	var deepest := true                                      # of the ones who aren't at the ball
	for q: Runner in w.runners:
		if q.team == t and q != p and not q.out and q.idx != at_it and (q.pos.x - p.pos.x) * a < (0.0 if q.idx > p.idx else -0.01):
			deepest = false
	var other := -1.0 if b.y > 0.0 else 1.0                  # the side the ball isn't on
	var drift := sin(w.tick * 0.012 + p.idx * 2.0)           # nobody stands like a post
	if mine:
		if deepest:
			plan.to = Vector2(clampf(bx - 4.5, 3.5 - GOAL, GOAL - 7.0) * a, other * (2.0 + drift))
		else:
			plan.to = Vector2(clampf(bx + 5.0, 2.0 - GOAL, GOAL - 2.6 + drift * 0.6) * a, other * (2.6 + drift * 1.4))
		return
	if deepest:                                               # in front of our net, on the ball's side of it
		plan.to = goal + (b - goal).normalized() * clampf(b.distance_to(goal) * 0.4, 1.8, 4.0)
		plan.sprint = p.pos.distance_to(plan.to) > 5.0
		return
	var who: Runner = null                                    # and somebody of theirs to keep an eye on
	for q: Runner in w.runners:
		if q.team != t and not q.out and q.idx != w.carrier and (who == null or q.pos.distance_to(goal) < who.pos.distance_to(goal)):
			who = q
	plan.to = who.pos + (goal - who.pos).normalized() * (1.0 + float(skill[t].loose)) if who else goal * 0.5
