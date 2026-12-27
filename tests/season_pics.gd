extends SceneTree
## Plays through a season on the real screens. With a window it saves pictures (tests/g.sh season_pics.gd), without one it just checks the flow.
var main: Node3D
var bad := 0


func _initialize() -> void:
	main = (load("res://view/main.tscn") as PackedScene).instantiate(); root.add_child(main); _go.call_deferred()


func snap(nm: String) -> void:
	if DisplayServer.get_name() == "headless": return
	for k in 14: await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("res://shots/%s.png" % nm)


func check(what: String, ok: bool) -> void:
	print("ok    " if ok else "FAIL  ", what); bad += int(not ok)


func button(at: Node, word: String) -> Button:
	for b: Button in at.find_children("*", "Button", true, false):
		if b.text == word and b.is_visible_in_tree(): return b
	return null


func _go() -> void:
	main.save_settings = false; main.season = null; main.cup = null; main.opt.team = 2; main.opt.minutes = 2; seed(4)
	for k in 5: await process_frame
	var w: Dictionary = main.text.season
	await snap("p_home")
	for ev: String in ["season", "cup"]:
		w = main.text.season if ev == "season" else main.text.season.merged(main.text.cup, true); main.show_menu()
		main.menu.open("home"); await process_frame
		button(main.menu, main.text.menu[ev]).pressed.emit(); await snap("p_" + ev + "_new")
		if button(main.menu, w.start) == null: check("a start button", false)
		button(main.menu, w.start).pressed.emit(); await process_frame
		check(ev + " starts", main.get(ev) != null and main.get(ev).foe() != "")
		await snap("p_" + ev + "_first")
		var steps := 0; var first := ev == "season"
		while not main.get(ev).over() and steps < 14:
			steps += 1
			var play := button(main.menu, w.play)
			if play == null:
				(button(main.menu, w.finish) if button(main.menu, w.finish) else button(main.menu, w.skip)).pressed.emit(); await process_frame; continue
			play.pressed.emit(); await process_frame
			var round: int = main.get(ev).d.round
			var g: Sim = main.sim
			if first:                                           # some real play, so the sheet has something on it
				main.scripted = func(_g: Sim) -> SimInput: return SimInput.new()
				main.brain.everyone = true
				main.set_physics_process(false)
				main.set_process(false)
				while g.m.phase != Match.Ph.OVER and g.tick < 60 * 500:
					g.step([], main.brain.think(g)); main.tally.watch(g, g.events)
				main.set_physics_process(true); main.set_process(true)
			else: g.m.score.assign([randi() % 5, 5] if randf() < 0.3 else [6, randi() % 5])
			if g.m.phase != Match.Ph.OVER: g.m._finish(g)
			g.events = [{"type": "game_over", "power": 1.0, "who": -1}] as Array[Dictionary]
			main.after_step(g.events); g.events.clear(); await process_frame
			if first: await snap("p_sheet")
			if main.get(ev).d.round != round + 1: check("the game counted once", false)
			button(main.hud, main.text.go_on).pressed.emit(); await process_frame
			if main.menu.page != ev: check("back on the season page", false)
			if first:
				await snap("p_" + ev + "_table"); main.menu.open("season_people"); await snap("p_" + ev + "_people"); main.menu.open("season_rules"); await snap("p_" + ev + "_rules"); main.menu.open(ev)
			first = false
		check("it ends with a champion", main.get(ev).over() and main.get(ev).champion_ok() == "")
		await snap("p_" + ev + "_end")
	main.menu.open("quick"); await snap("p_quick")
	main.start_game(); main.hud.game_over(main.sim, 0); check("an ordinary game still says play again", button(main.hud, main.text.again) != null)
	print("SEASON SCREENS: ", "ALL PASSED" if bad == 0 else "%d FAILED" % bad); quit(int(bad > 0))
