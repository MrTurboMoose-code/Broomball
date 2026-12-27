extends SceneTree
## How hard everyone runs, and whether speed beats a standing start. godot --headless --path . -s tests/effort.gd -- [seed]
func _init() -> void:
	var a := OS.get_cmdline_user_args(); var sd := int(a[0]) if a.size() > 0 else 1
	var bal := Sim.load_balance()
	# --- one player: how long to get going, how long to stop
	for sprint: bool in [false, true]:
		var g := Sim.new(bal, 1); g.bpos = Vector3(-20, 0.073, 8); g.rpos = Vector2(-22, 0)
		var i := SimInput.new(); i.move = Vector2(1, 0); i.sprint = sprint
		var line := ""; var at := {}
		for k in 420:
			g.step(i)
			for v: float in [2.0, 4.0, 5.0, 6.0, 6.8]:
				if g.rvel.length() >= v and not at.has(v): at[v] = k / 60.0; line += "  %.1f m/s at %.2f s" % [v, k / 60.0]
			if k == 180: line += "  (3 s: %.1f m/s)" % g.rvel.length()
			if g.rpos.x > 18.0: break
		print("GET GOING %s:%s" % ["sprint" if sprint else "jog", line])
	# --- running full speed past someone standing still: how far ahead 2 s later
	var gaps := []
	for side: float in [1.2, 2.0]:
		var g := Sim.new(bal, 1); g.bpos = Vector3(-20, 0.073, 8)
		var q := Runner.new(); q.idx = 1; q.team = 1; q.att = -1.0; q.pos = Vector2(0, side); g.runners.append(q)
		g.rpos = Vector2(-0.2, 0); g.rvel = Vector2(6.8, 0)
		var run := SimInput.new(); run.move = Vector2(1, 0); run.sprint = true
		for k in 120:
			var i2 := SimInput.new(); i2.move = (g.rpos + Vector2(0.5, 0) - q.pos).normalized(); i2.sprint = true
			g.runners[0].step_body(g, run); q.step_body(g, i2)
		gaps.append(g.rpos.x - q.pos.x)
	print("PAST A STANDING DEFENDER, 2 s later: ahead by %.1f m and %.1f m" % gaps)
	# --- a computer game: share of time at each effort
	var teams := Teams.load_all(); var sk := Brain.load_skills(); var r := Match.load_rules(); r.real_minutes_per_half = 2
	var w := Match.create(bal, r, teams[sd % 8], teams[(sd + 3) % 8], sd * 77); w.human_team = []; w.ctrl0 = -1
	var br := Brain.new(sk.medium, sk.medium, sd); var n := 0.0; var spr := 0.0; var fast := 0.0; var mid := 0.0; var slow := 0.0; var tired := 0.0; var v := 0.0
	var over := 0; var lazy := 0; var calls := 0
	while w.m.phase != Match.Ph.OVER and w.tick < 60 * 300:
		var ins := br.think(w); w.step([], ins)
		for e in w.events: calls += int(e.type == "offside")
		if not w.m.live() or w.dead_t > 0.0: continue
		for p: Runner in w.runners:                  # offside: over the line ahead of our own ball carrier, or not heading out on a delayed one
			if p.out or p.has_ball: continue
			var px := p.pos.x * p.att; var bx := w.ball2().x * p.att
			if w.carrier >= 0 and w.runners[w.carrier].team == p.team and bx < -0.2 and bx > -9.0 and px > 0.4 and p.vel.x * p.att > -1.0: over += 1
			if w.m.offs[p.team] and px > 0.4 and p.vel.x * p.att > -1.0: lazy += 1
		for p: Runner in w.runners:
			if p.out: continue
			var s := p.vel.length(); n += 1; v += s
			spr += float(ins[p.idx].sprint and ins[p.idx].move.length() > 0.5); fast += float(s > 5.3); mid += float(s > 2.5 and s <= 5.3); slow += float(s <= 2.5); tired += float(p.stamina < 0.2)
	print("COMPUTER PLAYERS: holding sprint %.0f%%, moving over 5.3 m/s %.0f%%, jogging %.0f%%, slow or standing %.0f%%, out of breath %.0f%%, average %.1f m/s" % [spr * 100 / n, fast * 100 / n, mid * 100 / n, slow * 100 / n, tired * 100 / n, v / n])
	print("OFFSIDE: called %d times in 4 minutes. Ahead of their own carrier and not heading back: %.1f s. Staying in on a delayed offside: %.1f s" % [calls, over / 60.0, lazy / 60.0])
	quit()
