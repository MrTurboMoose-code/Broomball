extends SceneTree
## Pictures of a penalty shot, the goalie going off, six on the ice, a line change and a penalty replay. tests/g.sh new_pics.gd -- --no-settings
var main: Node3D
func _initialize() -> void:
	main = (load("res://view/main.tscn") as PackedScene).instantiate(); root.add_child(main); _go.call_deferred()
func wait(n: int) -> void:
	for k in n: await physics_frame
func snap(nm: String) -> void:
	await process_frame; await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("res://shots/n_%s.png" % nm)
func react(g: Sim, what: Callable) -> void:
	g.events.clear(); what.call()
	for e: Dictionary in g.events.duplicate(): main._react(e.type, e.power, e.who)
	g.events.clear()
func _go() -> void:
	main.save_settings = false; seed(3)
	for k in 5: await process_frame
	main.begin(main.rules.duplicate(), main.teams[0], main.teams[2], [0], "medium", 12)
	var press := {"what": ""}; main.brain.everyone = true
	main.scripted = func(g: Sim) -> SimInput:
		var i: SimInput = main.brain.out[g.ctrl0].copy() if main.brain.out.size() > g.ctrl0 and g.ctrl0 >= 0 else SimInput.new()
		if press.what != "": i.set(press.what, true); press.what = ""
		return i
	var g: Sim = main.sim
	while not g.m.live(): await wait(1)
	await wait(60); press.what = "change"; await wait(45); await snap("change")
	while not g.m.live(): await wait(1)
	press.what = "pull"; await wait(70); await snap("goalie_runs")
	var c := Camera3D.new(); main.add_child(c); var gp: Vector2 = g.goalies[0].pos
	c.look_at_from_position(Vector3(gp.x + 2.6, 1.8, gp.y + 3.2), Vector3(gp.x, 0.9, gp.y)); c.fov = 40; c.make_current(); await wait(4); await snap("goalie_near"); main.cam.make_current()
	var t := 0
	while g.goalies[0].off != Goalie.OFF and t < 600: t += 1; await wait(1)
	await wait(90); await snap("six")
	if g.goalies[0].off == Goalie.OFF: press.what = "pull"
	t = 0
	while (g.goalies[0].off != Goalie.IN or not g.m.live()) and t < 1500: t += 1; await wait(1)
	var q := g.runners[1]; var p := g.runners[5]
	for o: Runner in g.runners: if not o.out and o != q: o.pos = Vector2(-4.0 - o.job, -8.0 + o.job * 4.0 + o.team)
	q.pos = Vector2(12, 0) * q.att; p.pos = Vector2(10.6, 0.2) * q.att; g.free_ball(null); g.bpos = Vector3(q.pos.x + 0.8 * q.att, 0.073, 0); q._gain(g, "broom"); q.since_ball = 0.0; g.m.foul_who = -1; g.m.ice = -1; p.vel = Vector2(6, 0) * q.att
	await wait(30)
	q.since_ball = 0.0
	react(g, func() -> void: q.knock(g, true, Vector2(3, 0) * q.att, 0.9); g.m.foul(g, p, "tripping", q))
	print("shot given: ", g.m.next); await wait(35); await snap("whistle")
	t = 0
	while main._replay < 0.0 and t < 300: t += 1; await wait(1)
	while main._replay >= 0.0 and main._replay < main._mark + 4.0: await wait(1)
	await snap("replay")
	t = 0
	while g.m.ps < 0 and t < 900: t += 1; await wait(1)
	await wait(50); await snap("shot"); 
	while g.m.ps >= 0 and g.runners[g.m.foul_on].pos.x * q.att < 20.0 and g.m.live(): await wait(1)
	await snap("shot_close"); print("done"); quit()
