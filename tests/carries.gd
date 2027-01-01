extends SceneTree
## How often the ball gets lost while somebody carries it, in whole computer games. tests/h.sh carries.gd games=2 seed=1 [number=value]
func _init() -> void:
	var o := {"games": 1, "seed": 1}; var bal := Sim.load_balance(); var rules := Match.load_rules(); rules.half_minutes = 9; rules.ot_can_tie = true
	for a in OS.get_cmdline_user_args():
		var k := a.get_slice("=", 0)
		if o.has(k): o[k] = int(a.get_slice("=", 1))
		elif bal.has(k): bal[k] = float(a.get_slice("=", 1))
	var teams := Teams.load_all(); var sk := Brain.load_skills()
	for s in range(o.seed, o.seed + o.games):
		var w := Match.create(bal, rules, teams[s % 8], teams[(s + 3) % 8], s * 57 + 3); w.human_team = []; w.ctrl0 = -1; var br := Brain.new(sk.medium, sk.medium, s)
		var carry := 0; var weave := 0; var legs := 0; var poked := 0; var taken := 0; var had := -1
		while w.m.phase != Match.Ph.OVER and w.tick < 60 * 60 * 12:
			var was := w.carrier; var on := w.carrier >= 0 and w.runners[w.carrier].legs_t > 0.0
			w.step([], br.think(w))
			if w.m.phase != Match.Ph.PLAY: had = -1; continue
			for e: Dictionary in w.events: poked += int(e.type == "poked")
			if w.carrier < 0: continue
			var p: Runner = w.runners[w.carrier]; carry += 1; weave += int(p.weave_len > 0.0); legs += int(p.legs_t > 0.0 and not (on and was == p.idx))
			if had >= 0 and p.team != had: taken += 1
			had = p.team
		print("CARRIES ", carry / 60.0, " ", weave / 60.0, " ", legs, " ", poked, " ", taken, " ", w.m.score[0] + w.m.score[1], " ", w.m.shots[0] + w.m.shots[1])
	quit()
