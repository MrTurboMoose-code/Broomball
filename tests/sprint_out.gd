extends SceneTree
## Coming out of a sprint with the ball: how often does it get away, and how far from you does it get?
## godot --headless --path . -s tests/sprint_out.gd
func _init() -> void:
	var bad := 0
	for how: String in ["to a jog", "to a jog, winded", "let go of everything", "turn 45", "turn 90", "turn 180", "stop then go", "shield", "sprint on"]:
		var lost := 0; var worst := 0.0; var gap := 0.0; var n := 0
		for sd in 60:
			var w := Sim.new(Sim.load_balance(), sd + 1); var p := w.runners[0]
			w.goalies[0].pos = Vector2(26, 0); p.pos = Vector2(-22, (sd % 7) - 3.0); p.face = 0.0; w.bpos = Vector3(p.pos.x + 0.9, 0.073, p.pos.y); p._gain(w, "broom")
			var i := SimInput.new(); i.move = Vector2(1, 0); i.sprint = true
			if how == "to a jog, winded": p.stamina = 0.32
			var from := 100 + sd % 23; var got := true; var far := 0.0
			for t in from + 80:
				if t == from:
					match how:
						"to a jog", "to a jog, winded": i.sprint = false
						"let go of everything", "stop then go": i.sprint = false; i.move = Vector2.ZERO
						"turn 45": i.sprint = false; i.move = Vector2.from_angle(PI / 4)
						"turn 90": i.sprint = false; i.move = Vector2(0, 1)
						"turn 180": i.sprint = false; i.move = Vector2(-1, 0)
						"shield": i.sprint = false; i.shield = true
				if how == "stop then go" and t == from + 25: i.move = Vector2(1, 0)
				w.step(i)
				if t < from and not p.has_ball: break
				if t >= from:
					if not p.has_ball: got = false
					var d := w.ball2().distance_to(p.pos); far = maxf(far, d); gap += d; n += 1
			lost += int(not got); worst = maxf(worst, far)
		bad += int(lost > 2)
		print("%s  %-22s lost %2d of 60   furthest %.2f m   average %.2f m" % ["ok  " if lost <= 2 else "FAIL", how, lost, worst, gap / maxi(n, 1)])
	print("SPRINT OUT: ", "ALL PASSED" if bad == 0 else "%d FAILED" % bad); quit(int(bad > 0))
