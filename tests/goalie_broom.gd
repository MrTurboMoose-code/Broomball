extends SceneTree
## The goalie's broom, step by step: a low shot to each side, a loose ball swept off, somebody's ball poked, out for a far one.
## X="--fixed-fps 60" tests/g.sh goalie_broom.gd     Saves shots/goalie_broom.png, 8 steps a row.
var main: Node3D
func _initialize() -> void:
	main = (load("res://view/main.tscn") as PackedScene).instantiate(); root.add_child(main); _go.call_deferred()

func _go() -> void:
	for k in 5: await process_frame
	main.menu.close(); main.set_process(false); main.set_physics_process(false); main.hud.visible = false
	for a: Actor in main.actors + main.keepers: a.visible = false
	main.officials.visible = false
	var sheet := Image.create(8 * 300, 5 * 300, false, Image.FORMAT_RGB8); var row := 0
	for what: Array in [["save", 0.75], ["save", -0.45], ["sweep", 0.4], ["poke", -0.3], ["out", 1.0]]:
		var w := Match.create(Sim.load_balance().duplicate(true), Match.load_rules(), main.teams[row], main.teams[row + 1], 12 + row); w.human_team = []; w.m.phase = Match.Ph.PLAY; w.m.drawn = true; w.m.since_drop = 5.0; w.dead_t = 0.0; w.touches = 5
		w.m.close = [{"broom": 9.0}, {"broom": 9.0}]; w.t["goalie_swing"] = 1.0; w.t["goalie_poke"] = 9.0
		for p: Runner in w.runners: if not p.out: p.pos = Vector2(-10.0 - p.idx, 9.0) * w.goalies[1].side
		var g := w.goalies[1]; var s := g.side; var t: Dictionary = main.teams[row]; w.m._zone = s
		var a := Actor.new(Color(t.shirt as String), Color(t.trim as String), 30, true); main.add_child(a); a.fig.wear(t, w.m.teams[g.team].goalie if w.m.teams[g.team].has("goalie") else {}, [Color(t.shirt as String), Color(t.trim as String)])
		var c := w.runners[0]; var got: Array[Image] = []; var from := 0
		w.bpos = Vector3(s * (18.5 if what[0] == "save" else 24.6 if what[0] != "out" else 21.0), 0.073, what[1]); w.bvel = Vector3.ZERO
		for k in 260:
			if k < 25: w.bpos = Vector3(w.bpos.x, 0.073, what[1]); w.bvel = Vector3.ZERO; if what[0] != "out": w.dead_t = 0.1
			if k == 25:
				w.dead_t = 0.0
				if what[0] == "save": c.pos = w.ball2() - Vector2(0.8 * s, 0); c.lost_t = 2.0; w.touch(c, "broom"); w.shot_away(c); w.bvel = w.velocity_to(w.bpos, Vector3(27.0 * s, 0.1, what[1]), 19.0)
				elif what[0] == "sweep": c.pos = Vector2(22.4 * s, 0.6)
				elif what[0] == "poke": c.pos = Vector2(23.75 * s, -0.3); c.face = 0.0 if s > 0 else PI; c._gain(w, "broom")
				else: c.pos = Vector2(3.0 * s, 0.0)
			a.remember_goalie(g)
			var i: Array[SimInput] = []; for p: Runner in w.runners: i.append(SimInput.new())
			w.step([], i); a.saves(w.events, g, w.bpos); a.show_goalie(g, w.bpos, 1.0, 1.0 / 60.0); main.ball.global_position = w.bpos; main.ball.visible = true
			if g.swing != 0 and from == 0: from = k; print(what[0], " starts at ", k)
			if from > 0 and got.size() < 8 and (k - from) % (3 if what[0] == "save" else 4) == 0:
				var at := Vector3(g.pos.x, 0.8, g.pos.y); main.cam.fov = 40; main.cam.look_at_from_position(at + Vector3(-3.6 * s, 0.9, 1.6), at + Vector3(-0.2 * s, -0.1, 0))
				await process_frame; await RenderingServer.frame_post_draw
				var im := root.get_texture().get_image(); im.convert(Image.FORMAT_RGB8); var z := im.get_height(); im = im.get_region(Rect2i((im.get_width() - z) / 2, 0, z, z)); im.resize(300, 300, Image.INTERPOLATE_LANCZOS); got.append(im)
			if got.size() == 8: break
		for k in got.size(): sheet.blit_rect(got[k], Rect2i(0, 0, 300, 300), Vector2i(k * 300, row * 300))
		a.visible = false; row += 1
	sheet.save_png("res://shots/goalie_broom.png"); quit()
