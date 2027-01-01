extends SceneTree
## Stickhandling and the ball between the feet online: a second copy that gets the game sent over in the middle of either one has all of it.
## tests/h.sh pack_moves.gd
func _init() -> void:
	var bal := Sim.load_balance(); var rules := Match.load_rules(); var teams := Teams.load_all(); var sk := Brain.load_skills(); var bad := 0
	var n := {"weave": 0, "legs": 0}; var size := 0; var lists := {}
	for s in 4:
		var w := Match.create(bal, rules, teams[s], teams[s + 3], s * 31 + 2); w.human_team.assign([0]); var br := Brain.new(sk.mates, sk.medium, s); var turn := 0.0; var after := 0
		for k in 60 * 100:
			var i := SimInput.new()
			if w.ctrl0 >= 0 and w.runners[w.ctrl0].has_ball:      # walks about and turns right round now and then
				if after <= 0: turn += PI; after = 80
				after -= 1; i.move = Vector2.from_angle(turn) * 0.45; i.aim = Vector2.from_angle(turn)
			w.step([i], br.think(w))
			if w.carrier < 0 or w.m.phase != Match.Ph.PLAY: continue
			var p: Runner = w.runners[w.carrier]; var what := "legs" if p.legs_t > 0.1 else "weave" if p.weave_len > 0.0 else ""
			if what == "" or what == "weave" and k % 40 > 0: continue
			var b := StreamPeerBuffer.new(); Pack.put_game(b, w); size = maxi(size, b.get_size())
			var one := Match.create(bal, rules, teams[s], teams[s + 3], s * 31 + 2); one.human_team.assign([0])
			b.seek(0); Pack.take_game(b, one)
			if b.get_position() != b.get_size(): bad += 1
			var q: Runner = one.runners[p.idx]
			for v: String in ["weave_t", "weave_len", "weave_to", "legs_t", "legs_by", "legs_rest", "moved_t", "ran_t"]:
				if absf(float(q.get(v)) - float(p.get(v))) > 0.01: lists[v] = lists.get(v, 0) + 1
			if q.legs_sent != p.legs_sent or absf(angle_difference(q.legs_way, p.legs_way)) > 0.01: lists["legs_way"] = lists.get("legs_way", 0) + 1
			n[what] += 1
	for v: String in lists: print("FAIL  ", v, " comes over wrong ", lists[v], " times"); bad += 1
	for what: String in n: print("ok    " if n[what] > 5 else "FAIL  ", what, " sent over in the middle ", n[what], " times"); bad += int(n[what] <= 5)
	print("ok    everything read back, at most ", size, " bytes" if bad == 0 else " bytes, but not all of it")
	print("PACK MOVES: ", "ALL PASSED" if bad == 0 else "%d FAILED" % bad); quit(int(bad > 0))
