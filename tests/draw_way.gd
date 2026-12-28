extends SceneTree
## Does a won face-off go where you hold? Every direction, at every dot, on both sides: who the green line shows, and who really gets it.
## tests/h.sh draw_way.gd at=centre|theirs|own [n=24] [after=0.2]     One spot at a time: run the three side by side. after = seconds between the drop and the press
var bad := 0


func check(what: String, ok: bool, more := "") -> void:
	print("%s  %s  %s" % ["ok  " if ok else "FAIL", what, more]); bad += int(not ok)


func _init() -> void:
	var many := 24; var only := ""; var after := 0.2; var tried := {}
	for a in OS.get_cmdline_user_args():
		if a.begins_with("n="): many = int(a.get_slice("=", 1))
		if a.begins_with("at="): only = a.get_slice("=", 1)
		if a.begins_with("after="): after = float(a.get_slice("=", 1))
		if a.begins_with("draw_"): tried[a.get_slice("=", 0)] = float(a.get_slice("=", 1))
	var bal := Sim.load_balance(); var rules := Match.load_rules(); rules.merge(tried, true); var skills := Brain.load_skills(); var teams := Teams.load_all()
	var names := ["up", "up-right", "right", "back-right", "back", "back-left", "left", "up-left", "nothing"]
	var spots := {"centre": Vector2.ZERO, "theirs": Vector2(20, 7), "own": Vector2(-20, 7)}
	var all := 0; var right := 0; var mates := 0; var away := 0
	for at: String in spots:
		if only != "" and at != only: continue
		for d in 9:
			var won := 0; var to_him := 0; var ours := 0; var off_sum := 0.0; var line_off := 0.0; var none := 0; var who := {}; var straight := 0
			for n in many:
				var w := Match.create(bal, rules, teams[n % 8], teams[(n + 3) % 8], n * 7919 + 1)
				w.human_team = [0]
				w.m.draw_skill[1] = float(skills["medium"].draw)
				var a := w.m.att[0]
				w.m._setup_draw(w, Vector2(spots[at].x * a, spots[at].y * (1 if n % 2 else -1)))
				var br := Brain.new(skills["mates"], skills["medium"], n + 1)
				var held := Vector2(a, 0).rotated(d * PI / 4 * a) if d < 8 else Vector2.ZERO
				var drop := -1.0; var t := 0.0; var win := -1; var shown := -1; var got := -1; var start := Vector2.ZERO; var dir := Vector2.ZERO
				for k in 60 * 5:
					var i := SimInput.new(); i.move = held; i.aim = held
					if drop >= 0.0 and win < 0 and t - drop > after and t - drop < after + 0.02: i.pass_power = 0.0
					if win < 0: shown = w.m.draw_to(w, 0, held)
					w.step([i], br.think(w)); t += Sim.DT
					for e: Dictionary in w.events:
						if e.type == "drop": drop = t
						if e.type == "draw_won" and win < 0:
							win = w.runners[e.who].team; start = w.m.spot; dir = w.ballv2()
					if win >= 0 and w.carrier >= 0: got = w.carrier; break
					if win >= 0 and win != 0: break
				if win != 0: continue
				won += 1
				if shown < 0: none += 1
				else:
					who[w.runners[shown].job] = who.get(w.runners[shown].job, 0) + 1
					if d < 8: line_off += absf(rad_to_deg(held.angle_to(LINE(w, shown))))
				to_him += int(got == shown and got >= 0); ours += int(got >= 0 and w.runners[got].team == 0)
				if d < 8:
					off_sum += absf(rad_to_deg(held.angle_to(dir)))
			all += won; right += to_him; mates += ours; away += none
			print("%-10s %-11s won %3d%%  shown gets it %3d%%  ours %3d%%  sent %3.0f deg from held  nobody shown %d%%  shown jobs %s" % [at, names[d], won * 100 / many, to_him * 100 / maxi(won, 1), ours * 100 / maxi(won, 1), off_sum / maxi(won, 1), none * 100 / maxi(won, 1), who])
	check("%s: there's always a teammate picked, whichever way is held" % only, away == 0)
	check("%s: the one the green line shows gets it" % only, right * 100 >= all * (95 if after < 0.3 else 70), "%d%% of %d" % [right * 100 / maxi(all, 1), all])
	check("%s: and nearly always it's still ours" % only, mates * 100 >= all * (95 if after < 0.3 else 78), "%d%%" % (mates * 100 / maxi(all, 1)))
	print("DRAW WAY: ", "ALL PASSED" if bad == 0 else "%d FAILED" % bad)
	quit(int(bad > 0))


func LINE(w: Sim, idx: int) -> Vector2:
	return w.runners[idx].pos - w.m.spot
