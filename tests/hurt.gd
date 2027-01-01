extends SceneTree
## Injuries, line changes and music. godot --headless --fixed-fps 60 --path . -s tests/hurt.gd -- --no-settings
var main: Node3D
var bad := 0
func _initialize() -> void:
	main = (load("res://view/main.tscn") as PackedScene).instantiate(); root.add_child(main); _go.call_deferred()
func check(what: String, ok: bool, more := "") -> void:
	print("%s  %s  %s" % ["ok  " if ok else "FAIL", what, more]); bad += int(not ok)
func live() -> void:
	var k := 0
	while not main.sim.m.live() and k < 1500: k += 1; await physics_frame
func game(hurts := true) -> Sim:
	var r: Dictionary = main.rules.duplicate(); r.injuries = hurts
	main.begin(r, main.teams[1], main.teams[2], [0], "medium", 8); main.opt.replay = false
	return main.sim
func _go() -> void:
	await process_frame
	main.save_settings = false; main.opt.music = 50; main.sounds.set_music(50)
	main.scripted = func(_g: Sim) -> SimInput: return SimInput.new()
	# --- somebody gets hurt
	var g := game(); await live()
	var p: Runner = g.runners[6]; var who := p.who
	g.m.r.hurt_chance = 9.0; seed(1)
	for k in 40:
		if g.m.hurt_who < 0: p.knock(g, true, Vector2.ZERO, 1.0); g.m.may_hurt(g, p, 30.0)
	check("a huge hit can hurt somebody", g.m.hurt_who == 6)
	check("play goes on for a moment first", g.m.live())
	var downs := 0; var t := 0
	while g.m.phase == Match.Ph.PLAY and t < 300: t += 1; downs += int(p.st == Sim.St.DOWN); await physics_frame
	check("then the whistle goes", g.m.why == "hurt" and t < 120, "%d ticks, %s" % [t, g.m.why])
	check("they stay down until it does", downs >= t - 1, "%d of %d" % [downs, t])
	await process_frame
	check("the banner says who", main.hud._banner.visible)
	for k in 40: await physics_frame
	check("music at the whistle", main.sounds.playing == "stop" and main.sounds.count.get("music_stop", 0) >= 1)
	await live()
	for k in 5: await process_frame
	check("music stops when the ball drops", main.sounds.playing == "")
	var on := {}
	for q: Runner in g.runners: if q.team == 1 and not q.out: on[q.who] = true
	check("they're off, and five others are on", not on.has(who) and on.size() == 5, "%s" % [on.keys()])
	check("play goes on without them for about 8 minutes", g.m.hurt[1][who] > 400.0, "%.0f s" % g.m.hurt[1][who])
	g.m.line[1] = 0 if who < 5 else 1
	check("their line has somebody else in the spot", not who in g.m.five(1, g) and g.m.five(1, g).size() == 5)
	g.m.hurt[1][who] = 0.01
	for k in 5: await physics_frame
	check("and they come back when it's over", who in g.m.five(1, g))
	# --- never short
	for k in 9: g.m.hurt[1][k] = 500.0
	g.m.hurt_who = -1; g.m.may_hurt(g, g.runners[7], 40.0)
	check("nobody else gets hurt when the bench is short", g.m.hurt_who < 0)
	# --- switched off
	g = game(false); await live(); g.m.r.hurt_chance = 9.0
	for k in 40: g.m.may_hurt(g, g.runners[6], 30.0)
	check("off means off", g.m.hurt_who < 0)
	# --- a change during play
	var was: int = g.m.line[0]; g.bpos = Vector3(20 * g.att(0), 0.1, 0)
	g.m.change(g, 0)
	check("the next line is sent on", g.m.line[0] != was)
	var climbs := 0; var worst := 0.0; var y := 0.0
	for k in 600:
		await process_frame
		for a: Actor in main.actors.slice(0, 5):
			if a.over_t > 0.0: climbs += 1; y = maxf(y, a.last.pos.y)
		if main.benches._leaving[0].hold.visible: worst = maxf(worst, main.benches._leaving[0].fig.position.z)
	check("they come over the boards", climbs > 60 and y > 12.5, "%d frames, from %.1f" % [climbs, y])
	check("and the tired ones go over the other way", worst > 12.4, "to %.1f" % worst)
	var fresh := 0
	for q: Runner in g.runners: fresh += int(q.team == 0 and not q.out and q.who / 5 == g.m.line[0])
	check("the new line is on", fresh >= 4, "%d of 5" % fresh)
	# --- a goal, half time, and the end
	await live(); g.m.clock = 0.1
	for k in 200: await physics_frame
	check("music at half time", g.m.phase == Match.Ph.BREAK and main.sounds.playing == "break", "%s" % main.sounds.playing)
	await live()
	main.sounds.set_music(0); main.sounds.music("stop")
	check("music can be turned off", main.sounds.playing == "")
	main.sounds.set_music(50); main.sounds.music("stop"); main.show_menu()
	for k in 5: await process_frame
	check("no arena music in the menus", main.sounds.playing in ["", "menu"])
	print("HURT: ", "ALL PASSED" if bad == 0 else "%d FAILED" % bad); quit(int(bad > 0))
