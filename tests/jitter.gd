extends SceneTree
## Does anybody "vibrate"? You stand still and everybody is watched as drawn: a head, hand, foot, broom or the whole body going back and forth many times a second while they stay where they are.
## godot --headless --fixed-fps 60 --path . -s tests/jitter.gd -- --no-settings [ball [every=40]] [mood=medium] [seed=1] [half=0] [say]      ball: you've got it, all the time
var main: Node3D
var bad := 0
const PARTS: Array[String] = ["head", "hand_l", "hand_r", "foot_l", "foot_r", "pelvis", "broom", "face"]
func _initialize() -> void:
	main = (load("res://view/main.tscn") as PackedScene).instantiate(); root.add_child(main); _go.call_deferred()
func _go() -> void:
	var args := OS.get_cmdline_user_args(); var mood := "medium"; var sd := 1; var secs := 100; var every := 40
	for a in args:
		if a.begins_with("mood="): mood = a.substr(5)
		if a.begins_with("seed="): sd = int(a.substr(5))
		if a.begins_with("secs="): secs = int(a.substr(5))
		if a.begins_with("every="): every = int(a.substr(6))
	for k in 5: await process_frame
	main.save_settings = false; main.opt.replay = false; main.scripted = func(_g: Sim) -> SimInput: return SimInput.new()
	seed(sd); main.begin(main.rules.duplicate(), main.teams[1], main.teams[2], [0], mood, sd)
	var g: Sim = main.sim; var hist := {}; var worst := {}; var all := 0; var shaky := 0; var spot := Vector2(8 - sd * 3, (sd % 5 - 2) * 4.5)
	for frame in 60 * secs:
		await process_frame
		if "ball" in args and g.m.live() and frame % every == 0 and g.carrier != g.ctrl0 and g.ctrl0 >= 0 and g.runners[g.ctrl0].st == Sim.St.RUN:
			var me := g.runners[g.ctrl0]
			if frame % 1200 == 0: me.pos = spot; spot = Vector2(-spot.x * 0.8 + 3.0, spot.y * 0.7 + 2.0)
			g.bpos = Vector3(me.pos.x + cos(me.face) * 0.6, 0.073, me.pos.y + sin(me.face) * 0.6); g.bvel = Vector3.ZERO
		for ac: Actor in main.actors + main.keepers:
			if not ac.visible or not ac.seen or ac.last.is_empty() or int(ac.last.st) != 0 and not ac.fig.is_goalie: hist.erase(ac); continue
			var f := ac.fig; var n_of: int = main.actors.find(ac)
			if not hist.has(ac): hist[ac] = {"n": 0, "at": f.position, "no": f.placed, "was": {}, "d": {}, "c": {}, "go": {}}; for b in PARTS: hist[ac].c[b] = 0; hist[ac].go[b] = 0.0; hist[ac].d[b] = Vector3.ZERO
			var h: Dictionary = hist[ac]
			if h.no != f.placed: hist.erase(ac); continue
			for b in PARTS:
				var p: Vector3
				if b == "face": p = Vector3(cos(f.rotation.y), 0, sin(f.rotation.y))
				elif b == "broom": p = f.transform * f._head.transform.origin if f._head else Vector3.ZERO
				else: p = f.transform * f._now[f._id[b]].origin
				if h.was.has(b):
					var d: Vector3 = p - h.was[b]
					if d.length() > 0.004:
						if d.dot(h.d[b]) < 0.0: h.c[b] += 1; h.go[b] = maxf(h.go[b], d.length())
						h.d[b] = d
				h.was[b] = p
			h.n += 1
			if h.n < 60: continue
			all += 1
			if f.position.distance_to(h.at) < 1.2:
				for b in PARTS:
					if h.c[b] >= (12 if b.begins_with("foot") else 9) and h.go[b] > 0.006:
						shaky += 1; var p := g.runners[n_of] if not f.is_goalie else null
						var key := "%s %s" % [b, "goalie" if f.is_goalie else ("you" if n_of == g.ctrl0 else ("mate" if p.team == 0 else "them"))]
						worst[key] = int(worst.get(key, 0)) + 1
						if "say" in args and worst[key] <= 3: print("      %s: %d times in the second to frame %d, up to %.1f cm. at %s speed %.2f, ball %.1f m away (carrier %d), live %s swing '%s' windup %.1f skid %.1f idx %d" % [key, h.c[b], frame, h.go[b] * 100, f.position.snappedf(0.1), (ac.last.vel as Vector2).length(), Vector2(f.position.x, f.position.z).distance_to(g.ball2()), g.carrier, g.m.live(), ac.last.swing, ac.last.windup, float(ac.last.get("skid", 0.0)), n_of if not f.is_goalie else -1])
			hist.erase(ac)
	var ks := worst.keys(); ks.sort_custom(func(a: String, b: String) -> bool: return worst[a] > worst[b])
	for k: String in ks: print("      ", worst[k], "  ", k)
	check("nobody shakes in place", shaky * 33 < all, "%d moments in %d seconds watched" % [shaky, all]); print("JITTER: ", "ALL PASSED" if bad == 0 else "FAILED"); quit(int(bad > 0))
func check(what: String, ok: bool, more := "") -> void:
	print("%s  %s  %s" % ["ok  " if ok else "FAIL", what, more]); bad += int(not ok)
