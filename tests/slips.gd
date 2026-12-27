extends SceneTree
## Slipping (playtest, R30): only on slippery ice, only in a hard turn at more than a jog. godot --headless --path . -s tests/slips.gd
var bad := 0
func check(what: String, ok: bool, info := "") -> void:
	bad += int(not ok); print("%s  %s  %s" % ["ok  " if ok else "FAIL", what, info])

## How often one turn ends in a slip, and how far they go on before they're running the new way
func turn(ice: String, sprint: bool, degrees: float, n := 300) -> Dictionary:
	var rules := Match.load_rules(); rules.rink = ice; var teams := Teams.load_all(); var slips := 0; var falls := 0; var on := 0.0
	var w := Match.create(Sim.load_balance(), rules, teams[0], teams[1], 5); w.m = null; w.human_team.assign([0])
	for q in range(1, w.runners.size()): w.runners[q].out = true
	var p: Runner = w.runners[0]
	for s in n:
		w.rng_state = s * 7919 + 13; p.st = Sim.St.RUN; p.pos = Vector2(-8, 0); p.vel = Vector2(7.0 if sprint else 5.3, 0); p.face = 0.0; p.stamina = 1.0; p.winded = false; w.bpos = Vector3(20, 0.073, 9); w.bvel = Vector3.ZERO; w.dead_t = 0.0
		var i := SimInput.new(); i.sprint = sprint; i.move = Vector2.from_angle(deg_to_rad(degrees)); var most := 0.0
		for k in 90:
			w.step(i); most = maxf(most, p.pos.x + 8.0)
			if w.events.any(func(e: Dictionary) -> bool: return e.type == "slip"): slips += 1; falls += int(p.st == Sim.St.DOWN); break
		on += most / n
	return {"slip": slips * 100.0 / n, "fall": falls * 100.0 / n, "on": on}

func _init() -> void:
	for ice: String in ["cold", "warm", "snowy", "humid"]:
		var a := turn(ice, true, 90); var b := turn(ice, true, 180); var c := turn(ice, false, 180); var d := turn(ice, true, 35)
		print("      %-6s sprinting, a quarter turn: slips %.0f%%, falls %.0f%%   right round: %.0f%%, %.0f%%, goes on %.1f m   gentle bend: %.0f%%   jogging right round: %.0f%%" % [ice, a.slip, a.fall, b.slip, b.fall, b.on, d.slip, c.slip])
		if ice in ["cold", "warm"]: check(ice + " ice: nobody slips", a.slip + b.slip + c.slip + d.slip == 0.0)
		else:
			check(ice + " ice: now and then in a hard turn", a.slip >= 3.0 and a.slip < 25.0 and b.slip >= 6.0 and b.slip < 35.0)
			check(ice + " ice: never at a jog or in a gentle bend", c.slip + d.slip == 0.0)
	print("SLIPS: ", "ALL PASSED" if bad == 0 else "%d FAILED" % bad); quit(int(bad > 0))
