extends SceneTree
## The ball is on the backhand and nobody has touched the side button (it says forehand): a shot or pass goes from the backhand anyway (playtest, R48, a second time).
## The ball gets there the way it does in play: they turn, a pass comes in there, or it's just picked up there. tests/h.sh backhand_play.gd [n=40]
func _init() -> void:
	var bal := Sim.load_balance(); var bad := 0; var n := 40
	for a in OS.get_cmdline_user_args(): if a.begins_with("n="): n = int(a.substr(2))
	var hold := {"wrist": 0, "pass": 0, "flip": 0, "half": 14, "full": 34, "golf": 56}
	for how: String in ["picked up", "after a turn", "a pass"]:
		for kind: String in hold:
			var hit := 0; var crossed := 0; var most := 0.0; var weak := 0; var skipped := 0
			for s in n:
				var g := Sim.new(bal, s * 13 + 5); g.goalies.clear(); var p: Runner = g.runners[0]; var hand := -1.0 if s % 2 else 1.0
				p.hand = hand; p.side = 0.75 * hand; p.golf_style = kind == "golf"; p.pos = Vector2(-8, 0); p.face = 0.0; var press := -1; var began := 0.0; var runs := s % 4 > 1
				match how:
					"picked up": g.bpos = Vector3(-7.2, 0.073, -0.4 * hand); p._gain(g, "broom")
					"after a turn": g.bpos = Vector3(-7.2, 0.073, 0.3 * hand); p._gain(g, "broom")
					"a pass": g.bpos = Vector3(2.0, 0.073, -0.5 * hand); g.bvel = Vector3(-10.0, 0, 0)
				for k in 160:
					var at := (g.ball2() - p.pos).dot(p.right()) * hand
					if press < 0 and (how == "picked up" or how == "after a turn" and k > 12 and at < -0.25 or how == "a pass" and p.has_ball and at < -0.2): press = k; began = at
					if press < 0 and k > 140: break
					var i := SimInput.new(); i.side = hand; i.has_point = true; i.point = Vector3(27, 0.3, 0)
					if how == "after a turn" and press < 0: i.aim = Vector2.from_angle(clampf((k - 5) * 0.06, 0.0, 1.5) * hand); i.move = i.aim * 0.5; i.has_point = false
					elif runs: i.move = Vector2(1, 0)
					var since := k - press
					if press >= 0:
						match kind:
							"wrist": i.wrist = since == 0
							"pass": i.pass_power = 0.6 if since == 0 else -1.0
							"flip": i.flip_power = 0.6 if since == 0 else -1.0
							_: i.windup = since < hold[kind]; i.release_shot = since == hold[kind]
					g.events.clear(); g.step(i)
					if press >= 0 and since >= hold[kind] and g.events.any(func(e: Dictionary) -> bool: return e.type in ["strike", "wrist", "pass", "flip", "golf"] or e.type == "backhand"):
						pass
					if press >= 0 and since >= hold[kind] and p.swing_kind == "" and not p.has_ball:
						hit += 1; crossed += int(at > 0.05); most = maxf(most, at); weak += int(g.events.any(func(e: Dictionary) -> bool: return e.type == "backhand")); break
				if press < 0: skipped += 1
			var tries := n - skipped; var ok := tries < 5 or hit >= tries * 0.9 and crossed <= tries * 0.05
			bad += int(not ok); print("%s  %-13s %-5s  %d of %d hit, %d from the forehand (furthest %.2f)" % ["ok  " if ok else "FAIL", how, kind, hit, tries, crossed, most])
	print("BACKHAND PLAY: ", "ALL PASSED" if bad == 0 else "%d FAILED" % bad); quit(int(bad > 0))
