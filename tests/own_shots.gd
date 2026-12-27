extends SceneTree
## Every ball a team hits at its own net from further out than 3 m, in or not: who, how, and what they pressed.
## Computer against computer, or with somebody pretending to be a person on the home team who clicks to hit, poke, shoot and pass like people do.
## godot --headless --path . -s tests/own_shots.gd -- [games=2] [seed=1] [skill=medium] [person=none|mouse|stick] [say]

func _init() -> void:
	var o := {"games": "2", "seed": "1", "skill": "medium", "person": "none", "say": ""}
	for a in OS.get_cmdline_user_args():
		o[a.get_slice("=", 0)] = a.get_slice("=", 1) if "=" in a else "yes"
	var bal := Sim.load_balance()
	var rules := Match.load_rules()
	var skills := Brain.load_skills()
	var teams := Teams.load_all()
	var found := {}
	var goals := 0
	var own := {}
	var strikes := 0
	for g in int(o.games):
		var sd := int(o.seed) + g
		var rng := RandomNumberGenerator.new()
		rng.seed = sd
		var w := Match.create(bal, rules, teams[sd % 8], teams[(sd + 3) % 8], sd * 7919)
		var person: bool = o.person != "none"
		if not person:
			w.ctrl0 = -1
			w.human_team = []
		var br := Brain.new(skills[o.skill], skills[o.skill], sd)
		br.everyone = true
		var last := ""                          # the last ball hit at their own net, if nobody has touched it since
		var touched := -1
		var asked := {}                         # what each one pressed for the swing they're in
		while w.m.phase != Match.Ph.OVER and w.tick < 60 * 60 * 25:
			var out := br.think(w)
			var hands: Array = []
			if person and w.ctrl0 >= 0:
				hands.append(_person(w, out[w.ctrl0], rng, o.person == "mouse"))
			var before := w.m.score.duplicate()
			var had := w.carrier
			var kinds: Array = w.runners.map(func(p: Runner) -> String: return p.swing_kind)
			w.step(hands, out)
			for p: Runner in w.runners:
				if p.swing_kind != "" and p.swing_kind != kinds[p.idx]:
					asked[p.idx] = "%s aimed %s" % [p.swing_kind, "back" if (p.swing_target.x - p.pos.x) * p.att < 0.0 else "up the ice"]
			for e: Dictionary in w.events:
				if e.type not in ["strike", "kick"] or e.who < 0 or w.last_by != e.who:
					continue
				var p: Runner = w.runners[e.who]
				strikes += 1
				var gap := w.bpos.x * p.att + Rink.GOAL_X
				if gap < 3.0 or w.bvel.x * p.att > -3.0:
					continue
				var at := w.bpos.z + w.bvel.z / absf(w.bvel.x) * gap
				if absf(at) > Rink.GOAL_HALF + 0.2:
					continue
				var who := "person" if person and p.idx == w.ctrl0 else "computer"
				var k := "%s, %s, %s" % [who, asked.get(p.idx, "bobble"), "had it" if had == p.idx else ("theirs" if had >= 0 and w.runners[had].team != p.team else "loose")]
				found[k] = found.get(k, 0) + 1
				last = k
				touched = w.touches
				if o.say != "":
					print("  seed %d at %.1f: %d (%s) from %.1f m out, %.1f m/s, %s, pass for %d" % [sd, w.tick / 60.0, p.idx, "D" if p.back() else "F", gap, w.bvel.length(), k, w.pass_for])
			for t in 2:
				if w.m.score[t] > before[t]:
					goals += 1
					if w.last_team == 1 - t:
						var k := last if touched == w.touches else "other: " + w.last_touch
						own[k] = own.get(k, 0) + 1
						print("OWN seed %d at %.1f: %s" % [sd, w.tick / 60.0, k])
	print("RESULT games %d goals %d strikes %d AT_OWN_NET %s OWN_GOALS %s" % [int(o.games), goals, strikes, JSON.stringify(found), JSON.stringify(own)])
	quit()


## Runs about like the computer would, but presses like a person: clicks at whoever has the ball, holds on a little too long, and mostly points where they're going or at the ball.
func _person(w: Sim, i: SimInput, rng: RandomNumberGenerator, mouse: bool) -> SimInput:
	var p := w.runners[w.ctrl0]
	var o := SimInput.new()
	o.move = i.move
	o.sprint = i.sprint
	o.side = i.side
	o.aim = o.move
	var to := p.pos + o.move * 4.0
	var foe := w.carrier >= 0 and w.runners[w.carrier].team != p.team
	if p.has_ball:                                # with it, they do what the computer would
		if not mouse or i.has_point:
			to = Vector2(i.point.x, i.point.z) if i.has_point else p.pos + Vector2(p.att, 0) * 8.0
			o.aim = (to - p.pos).normalized() if i.has_point else o.move
		o.pass_power = i.pass_power
		o.flip_power = i.flip_power
		o.windup = i.windup
		o.release_shot = i.release_shot
		o.wrist = i.wrist
	else:
		if foe or w.carrier < 0:
			to = w.ball2()
		if w.ball2().distance_to(p.pos) < 3.0 and rng.randf() < 0.06:      # going for the check, or stabbing at a loose ball
			o.wrist = true
		if w.ball2().distance_to(p.pos) < 2.5 and rng.randf() < 0.03:
			o.poke = true
		o.swap = w.ball2().distance_to(p.pos) > 7.0 and rng.randf() < 0.05
	if mouse:
		o.has_point = true
		o.point = Vector3(to.x, 0.1, to.y)
	return o
