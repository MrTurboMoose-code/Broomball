extends SceneTree
## How far somebody slides when they turn back on themselves, by how fast they were going. godot --headless --path . -s tests/slide.gd
func _init() -> void:
	var bal := Sim.load_balance(); var far := []; var bad := 0
	for from: Array in [["creeping", 1.2, false], ["slow", 2.6, false], ["jogging", 5.3, false], ["sprinting", 7.0, true]]:
		for turn: Array in [["straight back", 180.0], ["half back", 135.0], ["to the side", 90.0]]:
			var g := Sim.new(bal, 3); g.rpos = Vector2(-10, 0); g.bpos = Vector3(20, 0.073, 9)
			var p: Runner = g.runners[0]; p.vel = Vector2(from[1], 0); p.face = 0.0; p.stamina = 1.0
			var i := SimInput.new(); i.sprint = from[2]; i.move = Vector2.from_angle(deg_to_rad(turn[1]))
			var t := 0; var most := 0.0; var stopped := 0
			while t < 240 and not (p.vel.dot(i.move) > 3.0):
				g.step(i); t += 1; most = maxf(most, p.pos.x + 10.0)
				if stopped == 0 and p.vel.x < 0.3: stopped = t
			print("%-10s %-14s slides %.1f m on, stopped going that way after %.2f s, running the new way after %.2f s" % [from[0], turn[0], most, stopped / 60.0, t / 60.0])
			if turn[1] == 180.0: far.append(most)
	for k in 3: if far[k + 1] < far[k] * 1.5: bad += 1
	if far[0] > 0.25 or far[3] < 2.8: bad += 1
	print("SLIDE: ", "ALL PASSED" if bad == 0 else "%d FAILED" % bad); quit(1 if bad else 0)
