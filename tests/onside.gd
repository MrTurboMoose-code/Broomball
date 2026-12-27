extends SceneTree
## A person carries the ball up to centre, waits, goes in, and comes back out. Do the computer teammates stay onside?
## godot --headless --path . -s tests/onside.gd -- [seed]
func _init() -> void:
	var a := OS.get_cmdline_user_args(); var sd := int(a[0]) if a.size() > 0 else 1
	var teams := Teams.load_all(); var sk := Brain.load_skills(); var ahead := 0.0; var calls := 0; var enters := 0; var bad := 0; var stay := 0.0; var worst := 0.0; var own := 0.0
	var try := {}
	for x in a: if x.contains("="): try[x.get_slice("=", 0)] = float(x.get_slice("=", 1))
	for n in 12:
		var w := Match.create(Sim.load_balance(), Match.load_rules(), teams[(sd + n) % 8], teams[(sd + n + 3) % 8], sd * 77 + n)
		var br := Brain.new(sk.medium, sk.easy, sd + n); br.ways.person.merge(try, true)
		w.m.phase = Match.Ph.PLAY; w.m.drawn = true; w.m.since_drop = 5.0; w.m._zone = -1.0; w.touches = 5
		for p: Runner in w.runners:                                  # everyone spread out, the other team parked away from the carrier
			p.pos = Vector2(-p.att * (6.0 + p.idx % 5 * 3.0), -8.0 + p.idx % 5 * 4.0); p.lost_t = 0.0
		var me := w.runners[0]; me.pos = Vector2(-14, 0); me.face = 0.0; w.bpos = Vector3(-13.2, 0.073, 0); w.set_ctrl(0, 0); me._gain(w, "broom")
		var t := 0.0; var was := -1.0
		while t < 14.0:
			t += Sim.DT
			var to := -2.0                                             # wait at the line, go in, back out, wait, in again
			if t > 4.0 and t < 7.0: to = 9.0
			elif t >= 7.0 and t < 10.0: to = -5.0
			elif t >= 10.0: to = 9.0
			var i := SimInput.new(); i.move = (Vector2(to, 0) - w.runners[w.ctrl0].pos).limit_length(1.0)
			var ins := br.think(w)
			for p: Runner in w.runners:                                # the other team just watches
				if p.team == 1: ins[p.idx] = SimInput.new()
			w.step([i], ins)
			for e in w.events:
				if e.type == "offside" or e.type == "delayed_offside": calls += 1
			if w.dead_t > 0.0 or not w.m.live(): break
			if w.carrier < 0 or w.runners[w.carrier].team != 0: continue
			own += Sim.DT
			var bx := w.bpos.x
			if was < 0.0 and bx >= 0.0: enters += 1
			was = bx
			for k in 5:
				var p: Runner = w.runners[k]
				if p.has_ball or p.out: continue
				if bx < -0.3 and p.pos.x > 0.4:
					ahead += Sim.DT; worst = maxf(worst, p.pos.x)
					if p.vel.x > -0.8: stay += Sim.DT
	print("ONSIDE seed %d: went in %d times, offside called %d. A teammate over the line with the ball still outside: %.1f s of %.0f, not heading back for %.1f s, furthest %.1f m" % [sd, enters, calls, ahead, own, stay, worst])
	quit(1 if stay > 1.0 or calls > 1 else 0)
