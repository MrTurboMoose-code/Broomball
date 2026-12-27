extends SceneTree
## How fast is a pass, and can anybody outrun it? godot --headless --path . -s tests/pass_speed.gd
func _init() -> void:
	var bad := 0
	for far: float in [5.0, 10.0, 16.0, 22.0]:
		for power: float in [0.0, 1.0]:
			var teams := Teams.load_all()
			var w := Match.create(Sim.load_balance(), Match.load_rules(), teams[0], teams[1], 5)
			w.human_team = [0]; w.ctrl0 = 0
			w.m.phase = Match.Ph.PLAY
			for q: Runner in w.runners: q.pos = Vector2(-20 + q.idx, 12.0); q.vel = Vector2.ZERO
			var p := w.runners[0]; var mate := w.runners[1]
			p.pos = Vector2(-11, 0); p.face = 0.0; mate.pos = Vector2(-11 + far, 0); mate.face = PI
			w.bpos = Vector3(-10.2, w.n("ball_radius"), 0); w.bvel = Vector3.ZERO
			p.swing_target = Vector3(mate.pos.x, 0.08, 0); p.swing_power = power; p.has_ball = true
			p._find_mate(w); p._strike(w, "pass")
			var v0 := w.ballv2().length(); var t := 0.0; var from := w.bpos.x; var vend := v0
			while w.bpos.x < mate.pos.x - 0.8 and t < 5.0: w._step_ball(Sim.DT); t += Sim.DT; vend = w.ballv2().length()
			var mean := (w.bpos.x - from) / t; var top := w.n("sprint_speed")
			var ok := mean > top * 1.5
			if not ok: bad += 1
			print("%s  %2.0f m %s: leaves at %.1f m/s, arrives at %.1f, takes %.2f s. %.1f times a sprint" % ["ok  " if ok else "FAIL", far, "held" if power > 0 else "tap ", v0, vend, t, mean / top])
	print("PASSES: ", "ALL PASSED" if bad == 0 else "%d TOO SLOW" % bad); quit(1 if bad else 0)
