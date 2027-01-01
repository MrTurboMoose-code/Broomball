extends SceneTree
## Scooping it over somebody and getting it back yourself (playtest, R47): how high is it where they stand, and how soon do you have it again? tests/h.sh flip_over.gd
var bad := 0
func check(what: String, ok: bool, more := "") -> void:
	print("%s  %s  %s" % ["ok  " if ok else "FAIL", what, more]); bad += int(not ok)
func _init() -> void:
	var teams := Teams.load_all(); var idle: Array[SimInput] = []
	for k in 12: idle.append(SimInput.new())
	for speed: float in [0.4, 1.0]:
		for power: float in [0.0, 0.15, 0.3, 0.6]:
			var r := Match.load_rules(); r.fights = false; r.injuries = false; var w := Match.create(Sim.load_balance(), r, teams[0], teams[1], 5); w.human_team = [0]; w.ctrl0 = 0; w.m.phase = Match.Ph.PLAY; w.m.drawn = true; w.m.since_drop = 9.0
			for p: Runner in w.runners: p.pos = Vector2(-20 + p.idx * 1.5, 11.0)
			var p: Runner = w.runners[0]; p.att = 1.0; p.pos = Vector2(-10, 0); w.bpos = Vector3(-9.2, 0.073, 0.3); w.bvel = Vector3.ZERO; w.carrier = -1; var foe: Runner = w.runners[6]; var top := 0.0; var over := -1.0; var back := -1; var hit := false; var where := 0.0; var land := 0.0; var went := -1
			for n in 260:
				var i := SimInput.new(); i.aim = Vector2(1, 0); i.move = Vector2(speed, 0.0)
				if n == 90: i.flip_power = power; foe.pos = p.pos + Vector2(2.6, 0.2); i.point = Vector3(p.pos.x + 9.0, 0, 0)
				if n < 90: foe.pos = Vector2(15, 11)
				elif n > 90 and n < 130: i.move = Vector2(speed, 0.55 * speed) if n < 112 else Vector2(speed, -0.45 * speed)      # round them
				var fp := foe.pos; w.step([i], idle); if n >= 90: foe.pos = fp; foe.vel = Vector2.ZERO
				if n > 90:
					if went < 0 and w.carrier < 0: went = n
					top = maxf(top, w.bpos.y)
					if w.bpos.x > fp.x and over < 0.0: over = w.bpos.y
					if went > 0 and w.bpos.y < 0.09 and land == 0.0: land = w.bpos.x - p.pos.x; where = w.bpos.x - fp.x
					if w.last_by == 6: hit = true
					if went > 0 and back < 0 and p.has_ball: back = n - went
			print("      stick %.1f, scoop %.2f: top %.1f m, %.1f m high at the opponent%s, comes down %.1f m past them (%.1f m from you), yours again after %s" % [speed, power, top, over, " (hits them)" if hit else "", where, land, "%.1f s" % (back / 60.0) if back > 0 else "never"])
			if speed == 1.0 and power == 0.0: check("a short one at a jog: over them and yours again", over > 1.2 and not hit and back > 0 and back < 120)
	print("FLIP OVER: ", "ALL PASSED" if bad == 0 else "%d FAILED" % bad); quit(int(bad > 0))
