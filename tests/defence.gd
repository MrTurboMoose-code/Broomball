extends SceneTree
## Do the ways of defending look different? Six computer games of 100 seconds each way, side by side. godot --headless --path . -s tests/defence.gd
const GAMES := 6
var teams := Teams.load_all()
var bal := Sim.load_balance()
var found := []


func _initialize() -> void:
	found.resize(GAMES * 2); Match.load_rules(); Brain.load_skills()
	var job := WorkerThreadPool.add_group_task(_one, GAMES * 2, 4); WorkerThreadPool.wait_for_group_task_completion(job)
	var sum := {"man": [0.0, 0.0, 0.0, 0.0], "house": [0.0, 0.0, 0.0, 0.0]}
	for k in found.size():
		for i in 4: sum[["man", "house"][k % 2]][i] += found[k][i]
	var marked := {}; var back := {}
	for s: String in sum: marked[s] = sum[s][0] / maxf(sum[s][1], 1.0); back[s] = sum[s][2] / maxf(sum[s][3], 1.0)
	var ok: bool = marked.man > marked.house + 0.05 and back.house > back.man + 0.05
	print("%s  man on man sticks to people, the house stays in front of the net   marked %.2f and %.2f, in front of the net %.2f and %.2f, %d looks" % ["ok  " if ok else "FAIL", marked.man, marked.house, back.man, back.house, sum.man[1]])
	print("DEFENCE: ", "ALL PASSED" if ok else "1 FAILED"); quit(0 if ok else 1)


## [opponents with somebody on them, opponents looked at, defenders in front of the net, defenders looked at]
func _one(k: int) -> void:
	var sd := k / 2; var out := [0.0, 0.0, 0.0, 0.0]
	var w := Match.create(bal.duplicate(true), Match.load_rules(), teams[sd % 7].duplicate(true), teams[sd % 7 + 1].duplicate(true), sd); w.human_team = []; w.ctrl0 = -1; w.m.set_defence(0, ["man", "house"][k % 2])
	var br := Brain.new(Brain.load_skills().medium, Brain.load_skills().medium, sd)
	for t in 60 * 100:
		w.step([], br.think(w))
		if t % 4 > 0 or not w.m.live() or w.carrier < 5 or w.runners[w.carrier].team != 1 or w.bpos.x * w.m.att[0] > -9.0: continue
		for p: Runner in w.runners:
			if p.out: continue
			if p.team == 0: out[2] += float(p.pos.distance_to(Vector2(-Rink.GOAL_X * w.m.att[0], 0)) < 12.5); out[3] += 1.0; continue
			out[1] += 1.0; var d := 99.0
			for q: Runner in w.runners:
				if q.team == 0 and not q.out: d = minf(d, q.pos.distance_to(p.pos))
			out[0] += float(d < 3.2)
	found[k] = out
