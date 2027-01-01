extends SceneTree
## Jump always jumps for a person, also with no ball there (playtest, R48). It still knocks down a ball that's in reach without a jump, a ball at your feet isn't
## hopped over, and the computer only jumps for a ball. tests/h.sh jump.gd
func _init() -> void:
	var bad := 0
	# what: [where the ball is, how it goes, a person presses, somebody else has it] -> jumps?
	var ways := {
		"nothing near": [Vector3(20, 0.073, 5), Vector3.ZERO, true, true],
		"over their head": [Vector3(-7.0, 2.4, 0), Vector3(-2.0, 1.0, 0), true, true],
		"in reach of a hand": [Vector3(-7.4, 1.4, 0), Vector3.ZERO, true, false],
		"loose at their feet": [Vector3(-7.3, 0.073, 0), Vector3.ZERO, true, false],
		"computer, nothing near": [Vector3(20, 0.073, 5), Vector3.ZERO, false, false],
		"computer, over their head": [Vector3(-7.0, 2.4, 0), Vector3(-2.0, 1.0, 0), false, true]}
	for how: String in ways:
		var g := Sim.new(Sim.load_balance(), 4); g.goalies.clear(); var p: Runner = g.runners[0]; p.pos = Vector2(-8, 0); p.face = 0.0
		if not ways[how][2]: g.ctrl[0] = -1
		g.bpos = ways[how][0]; g.bvel = ways[how][1]
		var top := 0.0; var hops := 0; var was := 0.0
		for k in 90:
			var i := SimInput.new(); i.kick = k in [0, 8]                 # a second press in the air does nothing
			if ways[how][2]: g.step(i)
			else: _alone(g, i)
			hops += int(p.hop_t > was + 0.1); was = p.hop_t; top = maxf(top, p.hop_y())
		var ok := (hops == 1 and top > 0.4) if ways[how][3] else hops == 0
		ok = ok and p.hop_t == 0.0 and p.st == Sim.St.RUN
		bad += int(not ok); print("%s  %-26s %d jump(s), %.2f m high" % ["ok  " if ok else "FAIL", how, hops, top])
	print("JUMP: ", "ALL PASSED" if bad == 0 else "%d FAILED" % bad); quit(int(bad > 0))


## The computer plays them: the same press, but as its plan.
func _alone(g: Sim, i: SimInput) -> void:
	var none: Array = []; var plans: Array[SimInput] = [i]
	g.step(none, plans)
