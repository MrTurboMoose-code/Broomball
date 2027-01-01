extends SceneTree
## Shooting on the backhand: the ball stays on the side it's on, no golf swing there, and it's a bit weaker and wilder (playtest, R48).
## tests/h.sh backhand.gd [n=80]
var bad := 0
func check(what: String, ok: bool, more := "") -> void: print("%s  %s  %s" % ["ok  " if ok else "FAIL", what, more]); bad += int(not ok)
func _init() -> void:
	var bal := Sim.load_balance(); var n := 80
	for a in OS.get_cmdline_user_args(): if a.begins_with("n="): n = int(a.substr(2))
	for kind: String in ["wrist", "half", "full", "golf"]:
		var speed := [0.0, 0.0]; var wide := [0.0, 0.0]; var hits := [0, 0]; var crossed := 0; var golfs := 0
		for back in 2:
			for s in n:
				var g := Sim.new(bal, s * 13 + 5); g.goalies.clear(); var p: Runner = g.runners[0]; var hand := -1.0 if s % 2 else 1.0; var bk := -1.0 if back else 1.0
				p.hand = hand; p.side = 0.75 * hand * bk; p.golf_style = kind == "golf"; p.pos = Vector2(-8, 0); p.face = 0.0
				g.bpos = Vector3(-7.15, 0.073, 0.4 * hand * bk); p._gain(g, "broom")
				var runs := s % 4 > 1; var hold := {"wrist": 0, "half": 14, "full": 34, "golf": 56}[kind] as int
				for k in 120:
					var i := SimInput.new(); i.side = hand * bk; i.has_point = true; i.point = Vector3(27, 0.3, 0)
					if runs: i.move = Vector2(1, 0)
					if kind == "wrist": i.wrist = k == 20
					else: i.windup = k >= 20 and k < 20 + hold; i.release_shot = k == 20 + hold
					var was := g.bpos
					g.step(i)
					golfs += int(back == 1 and p.swing_kind == "golf")
					if k >= 20 and g.sent_by != p.idx and (g.ball2() - p.pos).dot(p.right()) * hand * bk < 0.0: crossed += 1; break
					if k >= 20 and g.sent_by == p.idx:
						var v := g.ballv2(); hits[back] += 1; speed[back] += v.length(); wide[back] += absf(v.angle_to(Vector2(27, 0) - Vector2(was.x, was.z))); break
		var ratio: float = speed[1] / maxi(hits[1], 1) / (speed[0] / maxi(hits[0], 1)); var off: float = wide[1] / maxi(hits[1], 1) / maxf(wide[0] / maxi(hits[0], 1), 0.0001)
		check("%s: the ball stays on its side, and it gets hit" % kind, crossed == 0 and hits[0] == n and hits[1] == n, "%d crossed, %d and %d of %d hit" % [crossed, hits[0], hits[1], n])
		check("  a bit weaker, not much", ratio > (0.68 if kind != "golf" else 0.55) and ratio < 0.95, "%.0f%% of a forehand's speed" % (ratio * 100.0))
		check("  and a bit wilder", off > 1.05 and off < 2.6, "%.2f times as far off" % off)
		check("  no golf swing over there", golfs == 0)
	var met := 0; var over := 0                          # a pass that comes in on the backhand while they're already winding up
	for s in n:
		var g := Sim.new(bal, s * 7 + 3); g.goalies.clear(); var p: Runner = g.runners[0]; p.hand = -1.0 if s % 2 else 1.0; p.side = 0.75 * p.hand; p.pos = Vector2(-8, 0); p.face = 0.0
		var z := -0.55 * p.hand; g.bpos = Vector3(2.0, 0.073, z); g.bvel = Vector3(-9.0, 0, 0)
		for k in 150:
			var i := SimInput.new(); i.side = p.hand; i.has_point = true; i.point = Vector3(27, 0.3, 0)
			var near: bool = g.bpos.x < p.pos.x + 1.9 or p.has_ball
			i.windup = k > 5 and not near; i.release_shot = near and p.windup_t > 0.0
			g.step(i)
			if g.sent_by == p.idx: met += 1; over += int((g.ball2() - p.pos).dot(p.right()) * p.hand > 0.3); break
	check("a pass on the backhand gets hit there while winding up", met >= n * 0.7 and over <= n * 0.05, "%d of %d hit, %d on the other side" % [met, n, over])
	print("BACKHAND: ", "ALL PASSED" if bad == 0 else "%d FAILED" % bad); quit(int(bad > 0))
