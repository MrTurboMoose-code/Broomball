extends SceneTree
## A whole evening with one of the secret modes, picture and all: goals, a penalty, a pause, half time, the end, again, the menu, then a normal game and practice.
## tests/h.sh silly_play.gd mini   (with X="--fixed-fps 60" it goes as fast as it can)
var main: Node3D
var id := "mini"
var bad := 0


func ok(yes: bool, what: String) -> void:
	if not yes:
		bad += 1
		print("  WRONG: ", what)


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if not a.begins_with("--"):
			id = a
	main = (load("res://view/main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	_go.call_deferred()


func wait(ticks: int) -> void:
	for n in ticks:
		await physics_frame


func _until(what: Callable, most: int) -> bool:
	for n in most:
		if what.call():
			return true
		await physics_frame
	return false


func _go() -> void:
	await wait(5)
	var m := Silly.find(id)
	ok(not m.is_empty(), "no such mode")
	main.start_silly(id)
	main.brain.everyone = true
	ok(main.sim.m.r.silly.id == id and main.arena.place == m.place, "that isn't the mode that was picked")
	ok(Rink.small() == m.has("rink") and main.arena.small == Rink.small(), "the wrong size")
	ok(main.arena.dome == float(m.rules.get("dome", 0.0)), "the wrong dome")
	await wait(500)
	var goals := 0
	for way: float in [1.0, -1.0]:                                        # a goal at each end
		ok(await _until(func() -> bool: return main.sim.m.phase == Match.Ph.PLAY and main.sim.dead_t <= 0.0, 2500), "play never started")
		var w: Sim = main.sim
		w.free_ball(null)
		w.goalies[0].hold = 0.0
		w.goalies[1].hold = 0.0
		w.touch(w.runners[0 if w.m.att[0] == way else 5], "strike")
		w.bpos = Vector3(way * (Rink.GOAL_X + 0.45), 0.5, 0.2)
		w.bvel = Vector3(way, 0, 0)
		await wait(4)
		goals = w.m.score[0] + w.m.score[1]
		ok(w.m.why == "goal", "that should have been a goal, not %s" % w.m.why)
		await wait(700)
	ok(goals == 2 or main.sim.m.score[0] + main.sim.m.score[1] >= 2, "the goals didn't count")
	if await _until(func() -> bool: return main.sim.m.phase == Match.Ph.PLAY and main.sim.dead_t <= 0.0, 2500):
		main.sim.m.foul(main.sim, main.sim.runners[5], "tripping", main.sim.runners[0])
		await wait(900)
		var n: int = main.sim.runners.filter(func(p: Runner) -> bool: return p.team == 1 and not p.out).size()
		ok(main.sim.m.pens.is_empty() or n < int(main.sim.m.r.get("skaters", 5)), "a penalty, and still %d of them" % n)
		ok(main.sim.m.r.penalties or main.sim.m.pens.is_empty(), "a penalty in a mode without them")
	main.hud.toggle_pause()
	await wait(20)
	main.hud.toggle_pause()
	for k in 2:                                                           # to the end
		await _until(func() -> bool: return main.sim.m.phase == Match.Ph.PLAY and main.sim.dead_t <= 0.0, 2500)
		main.sim.m.score[0] = 5
		main.sim.m.clock = 0.5
		await wait(900)
		if main.sim.m.phase == Match.Ph.BREAK or main.replay_on():
			main.skip_replay()
	ok(await _until(func() -> bool: return main.sim.m.phase == Match.Ph.OVER, 4000), "it never ended")
	await wait(100)
	main._again()
	ok(main.sim.m.r.get("silly", {}).get("id", "") == id and main.sim.m.phase != Match.Ph.OVER, "Again wasn't the same mode")
	await wait(60)
	main.show_menu()
	ok(not Rink.small() and main.arena.dome == 0.0 and not main.arena.small and main.film_look == null and Figure.brooms == "", "the menu still has the silly rink")
	await wait(60)
	main.start_game()
	ok(not main.sim.m.r.has("silly") and main.sim.n("accel") <= main.balance.accel and not Rink.small() and main.sim.dome == 0.0 and not main.brain is BrainMini, "a normal game isn't normal")
	await wait(60)
	main.start_silly(id)
	await wait(30)
	main.start_practice()
	ok(not Rink.small() and main.arena.place == "arena" and not main.arena.small and main.sim.dome == 0.0, "practice isn't normal")
	await wait(60)
	print("silly_play %s: %s" % [id, "ok" if bad == 0 else "%d WRONG" % bad])
	quit(1 if bad else 0)
