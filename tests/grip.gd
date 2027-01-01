extends SceneTree
## The top hand stays at the end of the handle all through a swing (playtest, round 40). godot --headless --path . -s tests/grip.gd [show]
const MOST := 0.10      # metres of handle showing past the hand, over what's normal
func _initialize() -> void: _go.call_deferred()


func _go() -> void:
	await process_frame
	var bad := 0; var show := "show" in OS.get_cmdline_user_args()
	var hold := {"wrist": 0, "pass": 0, "flip": 0, "half": 14, "full": 34, "golf": 56}
	for bk: float in ([1.0, -1.0] as Array[float]): for what: String in hold: for left in [false, true]: for tall in [165, 180, 198]: for run in [false, true]:
		var g := Sim.new(Sim.load_balance(), 3); g.rpos = Vector2(4, 0); g.bpos = Vector3(4.8, 0.073, 0.3 * bk * (-1.0 if left else 1.0)); g.golf_style = what == "golf"
		var p: Runner = g.runners[0]; p.hand = -1.0 if left else 1.0; p.side = 0.6 * p.hand * bk
		var a := Actor.new(Color.BLUE, Color.WHITE, 8); a.fig.person = {"name": "A B", "number": 8, "shoots": "L" if left else "R", "height": tall, "weight": 84, "body": "m"}; a.fig.called = "A B"; root.add_child(a)
		var most := 0.0; var low := 0.0; var when := 0; var row := []
		for n in range(-70, 60):
			var i := SimInput.new(); i.aim = Vector2(1, 0); i.side = bk * p.hand
			if run: i.move = Vector2(0.9, 0)
			match what:
				"wrist": i.wrist = n == 0
				"pass": i.pass_power = 0.5 if n == 0 else -1.0
				"flip": i.flip_power = 0.7 if n == 0 else -1.0
				_: i.windup = n < 0 and n >= -int(hold[what]); i.release_shot = n == 0
			a.remember(p); g.step(i); a.tick(g, p, Sim.DT); a.show_runner(g, p, g.bpos, 1.0, Sim.DT)
			if n >= mini(4 - int(hold[what]), 0) and n < (34 if what in ["full", "golf"] else 22):      # before that the hands are still on their way there, after it they're picking the broom up again
				if n >= -4 and n < 24: row.append("%d" % roundi(a.fig.butt_out * 100.0))
				if what == "flip": low = maxf(low, a.fig.low_down)
				if a.fig.butt_out > most: most = a.fig.butt_out; when = n
		a.queue_free()
		var ok := most < MOST + (0.07 if what == "flip" else 0.05 if what in ["wrist", "pass"] else 0.0) and (what != "flip" or low > (0.38 if run else 0.41));      # quick ones start while the second hand is still taking hold; scooping, the low hand goes about half way down (playtest), a bit less at a run
		bad += int(not ok)
		if not ok or show: print("ok    " if ok else "FAIL  ", "%s%-5s %s %d cm %s: %2.0f cm of handle past the hand at %d | from -4: %s" % ["" if bk > 0.0 else "backhand ", what, "left " if left else "right", tall, "running" if run else "still  ", most * 100.0, when, " ".join(row)], "" if what != "flip" else "  low hand %.0f%% down" % (low * 100.0))
	print("GRIP: ", "ALL PASSED" if bad == 0 else "%d FAILED" % bad); quit(int(bad > 0))
