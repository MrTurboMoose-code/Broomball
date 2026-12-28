extends SceneTree
## During a fight everybody watches the two of them, wherever the ball is, and at a penalty the goalies stay in their nets (playtest, R42).
## godot --headless --fixed-fps 60 --path . -s tests/watching.gd -- --no-settings --scenes      A window saves shots/watching.png
var main: Node3D
var bad := 0
func _initialize() -> void:
	main = (load("res://view/main.tscn") as PackedScene).instantiate(); root.add_child(main); _go.call_deferred()
func check(what: String, ok: bool, more := "") -> void:
	print("%s  %s  %s" % ["ok  " if ok else "FAIL", what, more]); bad += int(not ok)
func snap(nm: String) -> void:
	if DisplayServer.get_name() == "headless": return
	await RenderingServer.frame_post_draw; root.get_texture().get_image().save_png("res://shots/%s.png" % nm)
func _go() -> void:
	for k in 5: await process_frame
	seed(3); main.save_settings = false; main.opt.scenes = true; main.opt.replay = false; main.scripted = func(_g: Sim) -> SimInput: return SimInput.new()
	var r: Dictionary = main.rules.duplicate(); r.penalty_shots = false
	main.begin(r, main.teams[1], main.teams[2], [0], "medium", 8); var g: Sim = main.sim
	var t := 0
	while (not g.m.live() or g.m.let_go < 1.0 or main.scene) and t < 4000: t += 1; await physics_frame
	g.ctrl0 = 1; g.free_ball(null); g.runners[1].pos = Vector2(-6, 2); g.runners[6].pos = Vector2(-5, 2.3); g.bpos = Vector3(24, 0.07, 4); g.bvel = Vector3.ZERO; g.m._anger(g, g.runners[1], 1.0)
	for k in 150: await physics_frame
	check("they're fighting", g.m.fight.on)
	var most := 0.0; var who := ""; var seen := 0; var body := 0.0
	for a: Actor in main.actors + main.keepers + main.officials.people:
		if not a.visible or a in [main.actors[g.m.fight.a], main.actors[g.m.fight.b]]: continue
		var to: Vector2 = g.m.fight.mid - Vector2(a.last.pos); var look: Vector3 = a.last.look; var eyes: float = float(a.last.face) + Vector2(look.x, look.z).angle()
		var off := absf(wrapf(eyes - to.angle(), -PI, PI)); seen += 1; var b_off := absf(wrapf(float(a.last.face) - to.angle(), -PI, PI)); body = maxf(body, b_off if Vector2(a.last.vel).length() < 2.5 else 0.0)      # whoever is still running there looks where they go
		if b_off > 0.6 and Vector2(a.last.vel).length() < 2.5: print('   ', a.fig.role, a.fig.is_goalie, ' ', a.last.pos, ' vel ', a.last.vel, ' off ', b_off)
		if off > most: most = off; who = a.fig.role + (" goalie" if a.fig.is_goalie else "")
	check("everybody's eyes are on it", most < 0.15 and seen >= 11, "%d people, worst %.0f degrees off (%s)" % [seen, rad_to_deg(most), who]); check("and so are their bodies, more or less", body < 0.6, "%.0f degrees" % rad_to_deg(body))
	if DisplayServer.get_name() != "headless":
		main.set_process(false); main.cam.fov = 60.0; main.cam.look_at_from_position(Vector3(-5.5, 7.0, 13.0), Vector3(-5.5, 0.5, 1.0))
	await snap("watching"); main.set_process(true)
	main.begin(r, main.teams[1], main.teams[2], [0], "medium", 8); g = main.sim; main._fight_cam = 0.0; t = 0
	while (not g.m.live() or g.m.let_go < 1.0 or main.scene) and t < 4000: t += 1; await physics_frame
	g.ctrl0 = 1
	await physics_frame; g.events.clear(); g.touch(g.runners[7], "broom"); g.m.foul(g, g.runners[7], "tripping", g.runners[2]); var ev := g.events.duplicate(); g.events.clear(); main.after_step(ev)
	t = 0
	while main.scene == null and t < 1500: t += 1; await process_frame
	check("the penalty scene comes", main.scene != null); if main.scene == null: quit(1); return
	var near := 99.0; t = 0; var shown := -1
	while main.scene and t < 900:
		t += 1; await process_frame
		if main.scene == null: break
		for a: Actor in main.keepers: near = minf(near, a.fig.position.distance_to(Vector3(signf(a.fig.position.x) * 26.1, 0, 0)) * -1.0 + 5.0)
		if main.scene.shot != shown and main.scene.t > 1.3: shown = main.scene.shot; await snap("watching_call_%d" % shown)
	check("the goalies stay in their nets all through it", near > 4.5, "%.1f" % near)
	print("WATCHING: ", "ALL PASSED" if bad == 0 else "%d FAILED" % bad); quit(int(bad > 0))
