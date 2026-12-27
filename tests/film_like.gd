extends SceneTree
## Where everybody is, twice a second, in a whole computer game: to compare with a filmed one (tools/video). -- [seed=1] [skill=medium]
## Lines: FL {"t","live","b":[x,y,height],"c":carrier,"att":[..],"p":[[team,x,y,speed,out],..],"g":[[team,x,y],..],"s":[speed of each shot since the last line, how far from the net]}
func _init() -> void:
	var o := {"seed": "1", "skill": "medium"}
	for a in OS.get_cmdline_user_args(): if a.get_slice("=", 0) in o: o[a.get_slice("=", 0)] = a.get_slice("=", 1)
	var sd := int(o.seed); var teams := Teams.load_all(); var sk := Brain.load_skills()
	var w := Match.create(Sim.load_balance(), Match.load_rules(), teams[sd % 8], teams[(sd + 3) % 8], sd * 77); w.human_team = []; w.ctrl0 = -1
	var br := Brain.new(sk[o.skill], sk[o.skill], sd); var shots: Array = []; var r := func(x: float) -> float: return snappedf(x, 0.01)
	while w.m.phase != Match.Ph.OVER and w.tick < 60 * 60 * 25:
		w.step([], br.think(w))
		for e in w.events:
			if e.type == "shot_speed": shots.append([r.call(e.power), r.call(Vector2(w.bpos.x - w.m.att[w.runners[e.who].team] * 27.0, w.bpos.z).length())])
		if w.tick % 30 == 0:
			print("FL ", JSON.stringify({"t": w.tick / 60.0, "live": w.m.live(), "b": [r.call(w.bpos.x), r.call(w.bpos.z), r.call(w.bpos.y)], "c": w.carrier, "att": w.m.att, "s": shots,
				"p": w.runners.map(func(p: Runner) -> Array: return [p.team, r.call(p.pos.x), r.call(p.pos.y), r.call(p.vel.length()), int(p.out)]), "g": w.goalies.map(func(g: Goalie) -> Array: return [g.team, r.call(g.pos.x), r.call(g.pos.y)])}))
			shots = []
	quit()
