extends SceneTree
## A hat trick: do hats come down on the ice, wait there, and go away for the face-off? With a window it also saves shots/hats_<n>.png
## godot --headless --fixed-fps 60 --path . -s tests/hats.gd -- --no-settings     or  tests/g.sh hats.gd
var main: Node3D
var bad := 0


func _initialize() -> void:
	main = (load("res://view/main.tscn") as PackedScene).instantiate(); root.add_child(main); _go.call_deferred()


func check(what: String, ok: bool, more := "") -> void:
	print("%s  %s  %s" % ["ok  " if ok else "FAIL", what, more]); bad += int(not ok)


func pic(nm: String) -> void:
	if DisplayServer.get_name() == "headless": return
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("res://shots/hats_%s.png" % nm)


## Number n for this player. Gives how long it took from the goal to the face-off (without replays), and the most hats seen.
func score(before: int, replay: bool) -> Dictionary:
	main.opt.replay = replay
	main.scripted = func(_g: Sim) -> SimInput: return SimInput.new()
	main.begin(main.rules.duplicate(), main.teams[2], main.teams[1], [0], "medium", 7)
	var g: Sim = main.sim
	while not g.m.live(): await physics_frame
	for k in 60: await physics_frame
	var p: Runner = g.runners[1]
	for k in before: main.tally.add(0, p.who, "g")
	p.pos = Vector2(20.0 * g.m.att[0], 1.0); g.carrier = -1; g.touch(p, "broom"); g.goalies[1 if signf(g.goalies[0].side) != g.m.att[0] else 0].pos.y = 3.0
	g.bpos = Vector3(26.3 * g.m.att[0], 0.3, 0.7); g.bvel = Vector3(20.0 * g.m.att[0], 0, 0)
	var out := {"hats": 0, "ticks": 0, "over": -99.0, "hidden": true, "title": "", "wall": 0}
	var shots := {90: "a", 150: "b", 220: "c", 320: "d", 400: "e"}
	var goal := false
	for k in 3000:
		await physics_frame
		if not goal:
			goal = g.m.why == "goal"
			if not goal: continue
		if main._replay < 0.0:
			out.ticks += 1
			if before == 2 and shots.has(out.ticks): await pic(shots[out.ticks])
		elif main.hats.visible and out.ticks > 0 and main._replay > 2.0: out.hidden = false
		if g.m.phase == Match.Ph.DRAW: break
		out.hats = maxi(out.hats, main.hats._hats.size())
		out.title = main.hud._banner.d.get("title", out.title)
		out.wall = k
		for h: Dictionary in main.hats._hats:
			if main.hats.t > h.at + h.takes + 1.0: out.over = maxf(out.over, Rink.edge(main.hats._spot(h, 9.0)))
	if before == 2 and replay == false: await pic("draw")
	return out


func _go() -> void:
	await process_frame
	var second: Dictionary = await score(1, false)
	check("a second goal: no hats", second.hats == 0 and second.title == "GOAL", str(second))
	var third: Dictionary = await score(2, false)
	check("the third: hats, and the card says so", third.hats > 30 and third.title == "HAT TRICK", str(third))
	check("they all land on the ice", third.over < 0.0, "%.2f m" % third.over)
	check("the celebration goes on longer", absf(third.ticks - second.ticks - 180) < 12, "%.1f s more" % ((third.ticks - second.ticks) / 60.0))
	check("gone for the face-off", main.hats.t < 0.0 and not main.hats.visible)
	var again: Dictionary = await score(2, true)
	check("not in the replay of the goal", again.hats > 30 and again.hidden, str(again))
	print("HATS: ", "ALL PASSED" if bad == 0 else "%d FAILED" % bad)
	quit(int(bad > 0))
