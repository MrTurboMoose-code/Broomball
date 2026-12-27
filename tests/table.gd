extends SceneTree
## Which made-up teams are too strong? Every pair plays; run several at once with different numbers. -- [part] [parts]
func _init() -> void:
	var a := OS.get_cmdline_user_args(); var part := int(a[0]); var parts := int(a[1])
	var teams := Teams.load_all(); var sk := Brain.load_skills(); var r := Match.load_rules(); r.real_minutes_per_half = 3; r.mercy = 99; r.ot_can_tie = true
	var n := 0
	for i in 8:
		for j in 8:
			if i == j: continue
			n += 1
			if n % parts != part: continue
			var w := Match.create(Sim.load_balance(), r, teams[i], teams[j], n * 31); w.human_team = []; w.ctrl0 = -1
			var br := Brain.new(sk.medium, sk.medium, n * 7); var ev := {}
			while w.m.phase != Match.Ph.OVER and w.tick < 60 * 600:
				w.step([], br.think(w))
				for e in w.events:
					ev[e.type] = ev.get(e.type, 0) + 1
				for p: Runner in w.runners:
					if p.swing_kind in ["full", "golf"] and p.swing_t == p.swing_len - Sim.DT:
						var k: String = p.swing_kind + ("_d" if p.idx % 5 >= 3 else "_f"); ev[k] = ev.get(k, 0) + 1
			print("GAME %s %s %d %d %d %d %d %d %d %d %d" % [teams[i].short, teams[j].short, w.m.score[0], w.m.score[1], w.m.shots[0], w.m.shots[1], ev.get("ball_broke", 0), ev.get("full_d", 0), ev.get("golf_d", 0), ev.get("full_f", 0), ev.get("golf_f", 0)])
	quit()
