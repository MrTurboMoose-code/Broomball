extends SceneTree
## Mashes every button, menu and setting through whole games and looks for trouble. godot --headless --fixed-fps 60 --path . -s tests/mash.gd -- --no-settings [couch] ticks seed. couch = only games with two people on this PC
var main: Node3D
var fails := 0
var said := {}
func _initialize() -> void:
	main = (load("res://view/main.tscn") as PackedScene).instantiate(); root.add_child(main); _go.call_deferred()
func bad(what: String) -> void:
	if said.has(what): return
	said[what] = true; fails += 1; print("FAIL  ", what)
func _go() -> void:
	main.save_settings = false; main.season = null; main.cup = null
	var sd := int(OS.get_cmdline_user_args()[-1]); seed(sd); var rng := RandomNumberGenerator.new(); rng.seed = sd
	for k in 5: await process_frame
	var couch := "couch" in OS.get_cmdline_user_args()
	main.fake_pads.assign([0, 1])
	var box := {"i": SimInput.new(), "mv": Vector2.ZERO}
	main.scripted = func(g: Sim) -> SimInput:
		var i := SimInput.new(); i.move = box.mv; i.aim = box.mv.rotated(rng.randf_range(-1, 1))
		i.sprint = rng.randf() < 0.6; i.shield = rng.randf() < 0.1
		if rng.randf() < 0.03: i.wrist = true
		if rng.randf() < 0.03: i.pass_power = rng.randf()
		if rng.randf() < 0.01: i.flip_power = rng.randf()
		if rng.randf() < 0.02: i.poke = true
		if rng.randf() < 0.01: i.kick = true
		if rng.randf() < 0.01: i.knee = true
		if rng.randf() < 0.01: i.dive = true
		if rng.randf() < 0.02: i.swap = true
		if rng.randf() < 0.002: i.change = true
		if rng.randf() < 0.002: i.pull = true
		if rng.randf() < 0.004: i.tactic = true
		i.windup = fmod(g.tick / 60.0, 5.0) < 0.6; i.release_shot = absf(fmod(g.tick / 60.0, 5.0) - 0.6) < 0.01
		return i
	main.scripted2 = main.scripted
	var ended := 0; var games := 0; var goals := 0; var shots := 0; var fouls := 0; var stuck := 0; var waited := 0; var last := ""; var longest := {}; var reel := 0; var reels := 0; var skips := 0
	for t in (int(OS.get_cmdline_user_args()[-2]) if OS.get_cmdline_user_args()[-2].is_valid_int() else 9000):
		if main.mode != "game" or main.sim == null or main.menu.visible:
			games += 1; main.opt.minutes = 2; main.opt.contact = ["big", "book", "none"][rng.randi() % 3]; main.opt.ice = ["warm", "cold", "freezing", "humid", "snowy"][rng.randi() % 5]; main.opt.place = ["arena", "old", "lake"][rng.randi() % 3]; main.opt.stay = rng.randi_range(-1, 4); main.opt.replay = rng.randf() < 0.7
			main.opt.skill = ["easy", "medium", "hard"][rng.randi() % 3]; main.opt.camera = ["close", "normal", "far"][rng.randi() % 3]
			match 3 if couch else rng.randi() % 3:
				3: main.fake_pads.assign([0, 1, 2]); main.opt.hand_a = "keys"; main.opt.hand_b = "pad1"; main.opt.hand_c = ["off", "pad2"][games % 3 % 2]; main.opt.hand_d = "pad3" if games % 3 == 1 else "off"; main.opt.side_a = 0; main.opt.side_b = games % 2; main.opt.side_c = rng.randi() % 2; main.opt.side_d = rng.randi() % 2; main.start_couch()
				0: main.start_game()
				1:
					if main.season == null or main.season.foe() == "": main.new_season()
					if main.season.foe() == "": main.season.play_round()
					main.start_season_game()
				2:
					if main.cup == null or main.cup.foe() == "": main.new_season("cup")
					main.start_season_game("cup")
			main.sim.m.clock = rng.randf_range(10, 150)
			if rng.randf() < 0.6: main.sim.m.half = 2
		if main.scene and rng.randf() < 0.01:                            # with --scenes: some are watched, some aren't
			var e := InputEventKey.new(); e.physical_keycode = [KEY_SPACE, KEY_ESCAPE, KEY_ENTER][rng.randi() % 3]; e.pressed = true; root.push_input(e)
		if main.scene: waited += 1
		else: waited = 0
		if waited > 900: bad("a scene goes on for ever"); break
		if t % 12 == 0: box.mv = Vector2.from_angle(rng.randf() * TAU) if rng.randf() < 0.4 else (main.sim.ball2() - main.sim.runners[maxi(main.sim.ctrl0, 0)].pos).limit_length(1.0)
		if rng.randf() < 0.002: main.hud.toggle_pause(); await process_frame; await process_frame; main.hud.toggle_pause()
		if rng.randf() < 0.0004: main.show_menu(); main.menu.open(["home", "quick", "season", "cup", "settings", "create", "couch", "controls"][rng.randi() % 8]); await process_frame; continue
		if rng.randf() < 0.0006 and main.sim.m.live(): main.sim.m.foul(main.sim, main.sim.runners[5], "tripping", main.sim.runners[1]); main.sim.m.next = "shot"
		if rng.randf() < 0.001: main.set_quality(["high", "medium", "low"][rng.randi() % 3])
		if rng.randf() < 0.0006 and main.sim.m.live():                  # fouls, goals and broken balls are rare on their own
			var g: Sim = main.sim; var p: Runner = g.runners[rng.randi() % 10]
			if not p.out: g.m.foul(g, p, ["tripping", "interference", "from_behind", "roughing"][rng.randi() % 4], g.runners[(p.idx + 5) % 10])
		if rng.randf() < 0.002 and main.sim.m.live():
			main.sim.free_ball(null); main.sim.bpos = Vector3(25.5 * (1 if rng.randf() < 0.5 else -1), 0.3, 0); main.sim.bvel = Vector3(signf(main.sim.bpos.x) * 25, 0, rng.randf_range(-2, 2)); main.sim.last_touch = "broom"; main.sim.last_team = 0 if main.sim.att(0) * main.sim.bpos.x > 0 else 1
		await physics_frame
		var g: Sim = main.sim
		if g == null or g.m == null: continue
		for e: Dictionary in g.events:
			goals += int(e.type == "goal"); fouls += int(e.type == "foul_seen"); shots += int(e.type == "penalty_shot")
		if g.m.phase == Match.Ph.OVER and (main.scene or main._scene_wait > 0.0): continue
		if g.m.phase == Match.Ph.OVER and main.reel_on():               # with --best: some watch the best plays, some press Skip
			reels += int(reel == 0); reel += 1
			if reel > 3000: bad("the best plays go on for ever"); break
			if reel == 60 and (reels + sd) % 2 == 0: main.hud._skip.pressed.emit(); skips += 1
			continue
		reel = 0
		if g.m.phase == Match.Ph.OVER:
			ended += 1
			await process_frame
			if not main.hud._end.visible: bad("a finished game has no end screen")
			if main.playing != "": bad("a season game wasn't counted")
			(main.hud._again_bt if rng.randf() < 0.6 else main.hud._again_bt).pressed.emit(); await process_frame
			if main.hud._end.visible and main.menu.visible: bad("the end screen stays up over the menu")
			continue
		var now := "%d %d %.1f" % [g.m.phase, g.m.half, main._replay]
		stuck = stuck + 1 if g.m.phase != Match.Ph.PLAY and main._replay < 0.0 and main.scene == null else 0
		if stuck > (900 if g.m.why != "fighting" else 1500): bad("play stopped for %d seconds: phase %d why %s next %s dead %.1f" % [stuck / 60, g.m.phase, g.m.why, g.m.next, g.dead_t]); break
		var on := [0, 0]
		for p: Runner in g.runners:
			if p.out: continue
			on[p.team] += 1
			if not p.pos.is_finite() or Rink.edge(p.pos) > (0.1 if p.over == 0.0 else 0.7): bad("someone's off the ice")   # over the boards after a big hit is fine (R46)
			var f: Figure = main.actors[p.idx].fig
			for b: String in ["head", "hand_l", "hand_r", "foot_l"]:
				if not f._now[f._id[b]].origin.is_finite(): bad("a broken pose: " + b)
			if not f._drape.is_finite(): bad("broken cloth")
			if main.actors[p.idx].cheer > 0.0 and g.m.phase == Match.Ph.PLAY: bad("still celebrating during play")
		if g.m.live() and mini(on[0], on[1]) < (2 if g.m.half >= 3 else 3) and g.m.ps < 0: bad("only %s on the ice in half %d" % [on, g.m.half])
		if on[0] > 6 or on[1] > 6: bad("too many on the ice %s" % [on])
		if not main.cam.position.is_finite() or main.cam.position.y < 0.3: bad("the camera is under the ice")
		if not main.ball.position.is_finite(): bad("broken ball")
	print("MASH: %d games, %d finished, %d goals, %d fouls, %d penalty shots, %d best plays after a game (%d skipped): %s" % [games, ended, goals, fouls, shots, reels, skips, "ALL PASSED" if fails == 0 else "%d FAILED" % fails]); quit(int(fails > 0))
