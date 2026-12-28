extends SceneTree
## A ball lying on top of the net: the whistle goes, face-off in that end, and a swing at it is no high broom (playtest, R42).
## tests/h.sh on_net.gd
var bad := 0
func check(what: String, ok: bool, more := "") -> void: print("%s  %s  %s" % ["ok  " if ok else "FAIL", what, more]); bad += int(not ok)
func _initialize() -> void:
	var all := Teams.load_all(); var frozen := 0; var why := {}; var longest := 0.0; var ends := 0; var tried := 0
	for n in 40:
		var s := 1.0 if n % 2 == 0 else -1.0; var w := Match.create(Sim.load_balance(), Match.load_rules(), all[0], all[1], n + 5)
		w.human_team.assign([0]); w.ctrl0 = 0; w.m.phase = Match.Ph.PLAY; w.m.drawn = true; w.m.since_drop = 5.0; w.dead_t = 0.0; w.free_ball(null)
		w.bpos = Vector3(s * (27.0 + 0.1 + 0.4 * (n % 5) / 5.0), 2.0, -0.8 + 0.2 * (n % 9)); w.bvel = Vector3(0.0, 0.0, 0.2)
		var me := w.runners[0]; me.pos = Vector2(s * 26.3, w.bpos.z); me.vel = Vector2.ZERO; me.face = 0.0 if s > 0.0 else PI; w.last_team = 0; w.last_by = 0
		var on := 0.0; var end := ""
		for k in 300:
			var i := SimInput.new(); i.aim = Vector2(s, 0.0); i.windup = k % 60 < 30; i.release_shot = k % 60 == 30; i.wrist = k % 60 == 50      # swinging at it all the time
			var ai: Array[SimInput] = []
			for p: Runner in w.runners: ai.append(SimInput.new())
			w.step([i], ai)
			if w.on_net(): on += Sim.DT
			if w.m.phase == Match.Ph.STOP: end = w.m.why; break
		tried += int(on > 0.5); longest = maxf(longest, on)
		if on > 0.5: why[end] = why.get(end, 0) + 1; frozen += int(end == "frozen"); ends += int(end == "frozen" and w.m.spot.x * s > 15.0)
	check("a ball that stays on the net is whistled", tried > 15 and frozen == tried, "%d of %d, %s, %.1f s at most" % [frozen, tried, why, longest])
	check("and the face-off is in that end", ends == frozen, str(ends))
	var w := Match.create(Sim.load_balance(), Match.load_rules(), all[0], all[1], 3); w.m.phase = Match.Ph.PLAY; w.m.drawn = true; w.dead_t = 0.0
	w.bpos = Vector3(27.3, 0.8, 0.0); check("in the net isn't on it", not w.on_net()); w.bpos = Vector3(20.0, 1.6, 0.0); check("nor in the air out front", not w.on_net())
	print("ON NET: ", "ALL PASSED" if bad == 0 else "%d FAILED" % bad); quit(int(bad > 0))
