extends SceneTree
## Real hits into the boards in the real game, as drawn: does anybody shake, jump, or go into the boards, while they fly, are pinned, fall, lie there and get up? The one who hits is watched too.
## godot --headless --fixed-fps 120 --path . -s tests/boards_shake.gd -- --no-settings [quality=low] [hits=24] [seed=1] [say]      A window makes pictures: tests/g.sh boards_shake.gd film=3 (saves shots/boards_shake_3.png)
var main: Node3D
var bad := 0
const PARTS: Array[String] = ["pelvis", "head", "hand_l", "hand_r", "foot_l", "foot_r"]
const THICK := {"pelvis": 0.12, "head": 0.10, "hand_l": 0.03, "hand_r": 0.03, "foot_l": 0.04, "foot_r": 0.04}
var args := OS.get_cmdline_user_args()
func arg(nm: String, or_else: String) -> String:
	for a in args: if a.begins_with(nm + "="): return a.substr(nm.length() + 1)
	return or_else
func _initialize() -> void:
	main = (load("res://view/main.tscn") as PackedScene).instantiate(); root.add_child(main); _go.call_deferred()
func check(what: String, ok: bool, more := "") -> void:
	print("%s  %s  %s" % ["ok  " if ok else "FAIL", what, more]); bad += int(not ok)
func _go() -> void:
	var hits := int(arg("hits", "24")); var sd := int(arg("seed", "1")); var film := int(arg("film", "-1")); var say := "say" in args
	for k in 5: await process_frame
	main.save_settings = false; main.opt.replay = false; main.opt.scenes = false; main.opt.auto = false; main.scripted = func(_g: Sim) -> SimInput: return SimInput.new(); seed(sd)
	main.set_quality(arg("quality", "high"))
	var r: Dictionary = main.rules.duplicate(); r.penalties = false; r.injuries = false
	main.begin(r, main.teams[1], main.teams[2], [0], "medium", sd); var g: Sim = main.sim
	var t := 0
	while not g.m.live() and t < 3000: t += 1; await process_frame
	var turns := {}; var into := -9.0; var into_at := ""; var leap := 0.0; var leap_at := ""; var frames := 0; var nans := 0; var shaken := 0; var gone := 0; var unseen := 0
	for n in ([film] if film >= 0 else [int(arg("only", "0"))] if int(arg("only", "99")) < 90 else range(hits)):
		var spot: Vector2 = [Vector2(4, -11.5), Vector2(-17, 11.6), Vector2(27.2, -9.4), Vector2(-29.0, 4.5), Vector2(18, 11.6), Vector2(-26.2, -9.8), Vector2(-14, -11.6), Vector2(28.8, 5.5)][n % 8]
		var nrm := Rink.edge_normal(spot); spot -= nrm * (Rink.edge(spot) + [0.36, 0.8, 1.3][n % 3])
		var p: Runner = g.runners[6 + n % 3]; var q: Runner = g.runners[g.ctrl0 if n % 2 == 0 else 1 + n % 3]
		for o: Runner in g.runners: if not o.out: o.st = Sim.St.RUN; o.st_t = 0.0; o.vel = Vector2.ZERO; o.lost_t = 0.0; if o != p and o != q: o.pos = Vector2(o.idx * 1.6 - 8.0, 0.0) - Vector2(signf(spot.x) * 8.0, 0)
		var dir := nrm.rotated(((n / 3) % 5 - 2) * 0.35)
		p.on_t = 0.0; q.on_t = 0.0; p.pos = spot; p.face = nrm.angle() + n * 0.7; q.pos = spot - dir * 1.5; q.face = dir.angle(); q.hit_cool = 0.0
		g.free_ball(null); g.bpos = Vector3(p.pos.x, 0.073, p.pos.y) + Vector3(cos(p.face), 0, sin(p.face)) * 0.6; g.bvel = Vector3.ZERO
		for k in 12: await process_frame
		p.on_t = 0.0; q.on_t = 0.0; p.pos = spot; q.pos = spot - dir * 1.3; q.vel = dir * 5.0; q.hit_dir = dir; q.hit_t = 0.4; q.face = dir.angle()
		var was := {}; var d := {}; var many := {}; var notes := {}; var sheet := Image.create(6 * 400, 5 * 300, false, Image.FORMAT_RGB8); var shot := 0; var st_was := -1
		for k in int(2.7 * (Engine.max_fps if Engine.max_fps > 0 else int(arg('fps', '120')))):
			g.bpos = Vector3(p.pos.x - nrm.x * 5.0, 0.073, p.pos.y - nrm.y * 5.0); g.bvel = Vector3.ZERO
			for o: Runner in g.runners: if o != p: o.lost_t = 1.0
			await process_frame
			if film >= 0:
				if k >= int(arg("from", "0")) and (k - int(arg("from", "0"))) % int(arg("every", "1")) == 0 and shot < 30:
					await RenderingServer.frame_post_draw
					var i := root.get_texture().get_image(); i.convert(Image.FORMAT_RGB8); var c: Vector2 = main.cam.unproject_position(Vector3(p.pos.x, 0.9, p.pos.y)) * (i.get_size().x / main.get_viewport().get_visible_rect().size.x); var box := Vector2i(400, 300)
					i = i.get_region(Rect2i(Vector2i(c) - box / 2, box)); sheet.blit_rect(i, Rect2i(Vector2i.ZERO, box), Vector2i(shot % 6 * 400, shot / 6 * 300)); shot += 1
				if shot >= 30: break
			frames += 1
			for ac: Actor in [main.actors[p.idx], main.actors[q.idx]]:
				var who := "hit" if ac == main.actors[p.idx] else "hitter"; var o: Runner = p if who == "hit" else q; var f := ac.fig
				if not ac.visible: gone += 1; continue
				if not main.on_screen(f.position) or ac.last.has('vault') or o.on_t > 0.0: was.clear(); d.clear(); unseen += 1; continue
				if d.get(who, f.placed) != f.placed: was.clear(); d.clear()
				d[who] = f.placed
				for b in PARTS:
					var at: Vector3 = f.transform * (f._now[f._id[b]] as Transform3D).origin
					if not at.is_finite(): nans += 1; continue
					var e := Rink.edge(Vector2(at.x, at.z)) + float(THICK[b]); var key := who + " " + b
					if e > into and k > 6: into = e; into_at = "%s, hit %d frame %d st %d" % [key, n, k, o.st]
					if was.has(key):
						var go: Vector3 = at - was[key]
						if say and b == 'pelvis' and go.length() > 0.12 and k > 8 and o.st > 0: print('   leap: hit %d %s frame %d st %d fall %.2f %.1f cm  fig %s was %s shift %s vel %s  tumble %s pos %s ' % [n, who, k, o.st, f._fall, go.length() * 100, f.position.snappedf(0.01), d.get(who + 'pos'), f._shift, ac.last.vel, ac.tumble, o.pos])
						if b == "pelvis" and go.length() > leap and k > 8 and o.st > 0: leap = go.length(); leap_at = "%s, hit %d frame %d st %d" % [key, n, k, o.st]
						if (who == 'hit' and o.st > 0) and go.length() > 0.012 and d.has(key) and go.dot(d[key]) < 0.0 and (d[key] as Vector3).length() > 0.012: many[key] = int(many.get(key, 0)) + 1; notes.get_or_add(key, []).append('%d/%d %s f%.2f %.1fcm o%.1f' % [k, o.st, 'up' if o.getting_up(g) > 0.0 else '', f._fall, go.length() * 100, f._on[1 if b.ends_with('r') else 0]])
						d[key] = go
					was[key] = at
				d[who + 'pos'] = f.position.snappedf(0.01)
				if say and arg("trace", "") == "%d" % n and who == "hit" and f._fall > 0.0: print("t %d f%.3f hand %s near %s on %.2f shift %s elbow %s fig %s rot %.2f" % [k, f._fall, was.get(who + " hand_l"), f._near[0].snappedf(0.01), f._on[0], f._shift.snappedf(0.001), f._elbow[0].snappedf(0.01), f.position.snappedf(0.01), f.rotation.y])
				if say and who == "hit" and k < 300 and n == int(arg("only", "0")): print("%3d st %d hand %s fall %.2f walls %s free %s swing '%s' ball %s edge %.2f fig %s shift %s face %.2f seen %s" % [k, p.st, (f.transform * (f._now[f._id[arg('part', 'hand_r')]] as Transform3D).origin).snappedf(0.01), f._fall, f._walls, f._way, ac.swing, ac.last.ball != null, Rink.edge(p.pos), Vector2(f.position.x, f.position.z).snappedf(0.01), f._shift.snappedf(0.01), p.face, main.on_screen(f.position)])
		if film >= 0: sheet.save_png("res://shots/boards_shake_%d.png" % film)
		for key: String in many: turns[key] = maxi(turns.get(key, 0), many[key]); if many[key] > 17: shaken += 1; if say: print("   shakes: hit %d %s %d  tumble %s hand %d: %s" % [n, key, many[key], main.actors[p.idx].tumble, p.hand, " | ".join(notes[key].slice(0, 60))])
	print("      most turns back and forth in one hit: ", turns, "   frames ", frames, " not drawn ", gone, " off the screen ", unseen)
	check("nobody shakes", shaken == 0, "%d" % shaken)
	check("nobody's body is somewhere impossible", nans == 0, "%d" % nans)
	check("nobody goes into the boards", into < 0.10, "%.1f cm, %s" % [into * 100, into_at])
	check("nobody jumps", leap < 18.0 / float(arg('fps', '120')), "%.1f cm in a frame, %s" % [leap * 100, leap_at])
	print("BOARDS SHAKE: ", "ALL PASSED" if bad == 0 else "FAILED"); quit(int(bad > 0))
