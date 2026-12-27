extends SceneTree
## Round 40: fresh legs go after the one with the ball, tired ones give room, and right by the net everybody goes. godot --headless --path . -s tests/legs.gd
func _init() -> void:
	var teams := Teams.load_all(); var sk := Brain.load_skills(); var bad := 0; var got := {}
	for k: String in ["fresh", "tired", "tired by the net"]:
		var w := Match.create(Sim.load_balance(), Match.load_rules(), teams[0], teams[1], 5); w.human_team = []; w.ctrl0 = -1
		var br := Brain.new(sk.medium, sk.medium, 3); br.think(w); var p := w.runners[1]; var c := w.runners[6]; var go := 0; var room := 0.0; var gave := 0
		p.energy = 1.0 if k == "fresh" else 0.5; p.stamina = 1.0 if k == "fresh" else 0.3; c.pos = Vector2((-22.0 if k == "tired by the net" else 0.0) * p.att, 2.0)
		for n in 400:
			w.tick += 200; var r: float = br._room(w, p, c); go += int(r == 0.0); room += r; gave += int(r > 0.0)
		got[k] = go / 4.0; print("%-18s goes %d%% of the time, otherwise %.1f m of room" % [k, got[k], room / maxf(gave, 1)])
	for c: Array in [["fresh ones mostly go", got.fresh > 70 and got.fresh < 98], ["tired ones mostly don't, but sometimes", got.tired > 4 and got.tired < 40], ["by our net everybody does", got["tired by the net"] == 100]]:
		print("ok    " if c[1] else "FAIL  ", c[0]); bad += int(not c[1])
	print("LEGS: ", "ALL PASSED" if bad == 0 else "%d FAILED" % bad); quit(int(bad > 0))
