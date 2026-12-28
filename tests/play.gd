extends SceneTree
## Plays the real screen with a bot in your place. Modes (last word on the command line):
##   pics     needs a window: saves pictures of the menus and a game to shots/
##   host / join   two copies play an online game with each other, no window needed. Add --lag=100 --loss=2 for bad internet.
##   side=together puts both on one team. secs=40 sets how long.
var main: Node3D
var mode := ""
var k := 0
var bot: Brain
var secs := 40
var side := "against"
var ok := true
var snaps := {}
var frames := 0
var slow := 0
var last_us := 0
var join_to := "127.0.0.1"
var code_file := "res://shots/code.txt"


func _initialize() -> void:
	var a := OS.get_cmdline_user_args()
	mode = a[-1]
	for x in a:
		if x.begins_with("secs="): secs = int(x.get_slice("=", 1))
		if x.begins_with("kind="): kind = x.get_slice("=", 1); league = "men" if kind == "mixed" else kind
		if x.begins_with("league="): league = x.get_slice("=", 1)
		if x.begins_with("leave="): leave = x.get_slice("=", 1)
		if x.begins_with("side="): side = x.get_slice("=", 1)
		if x.begins_with("--helper="): code_file = "res://shots/code%s.txt" % x.get_slice("=", 1)
		if x.begins_with("to="): join_to = x.get_slice("=", 1)
	DirAccess.make_dir_absolute("res://shots")
	main = (load("res://view/main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	physics_frame.connect(_tick)


func play_bot() -> void:
	bot = Brain.new(main.skills.hard, main.skills.hard, 5)
	bot.everyone = true
	main.scripted = func(g: Sim) -> SimInput:
		var c: int = main.my_ctrl()
		if g.m == null or c < 0: return SimInput.new()
		var i := bot.think(g)[c]
		if g.m.phase == Match.Ph.PLAY and not g.m.drawn: i.poke = g.m.since_drop > 0.2
		return i


func snap(nm: String) -> void:
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("res://shots/%s.png" % nm)
	print("snap ", nm)


func _tick() -> void:
	k += 1
	if mode == "pics": _pics()
	elif mode == "speed": _speed()
	elif mode == "listen": _listen()
	else: _online()


func _still(nm: String) -> void:        # freeze, take the picture, carry on
	await process_frame
	paused = true
	await process_frame
	await snap(nm)
	paused = false


func _pics() -> void:
	if k % 300 == 0: print("tick ", k, " at ", Time.get_ticks_msec() / 1000.0, " s, ", Engine.get_frames_per_second(), " fps, sim+screen ", snappedf(Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000, 0.1), " / ", snappedf(Performance.get_monitor(Performance.TIME_PROCESS) * 1000, 0.1), " ms, nodes ", Performance.get_monitor(Performance.OBJECT_NODE_COUNT))
	var g: Sim = main.sim
	match k:
		60: snap("m1_home")
		62: main.menu.open("settings")
		68: snap("m5_settings")
		70: main.menu.open("quick")
		80: snap("m2_quick")
		90: main.menu.open("online")
		100: snap("m3_online")
		104: main.net = null; main.menu.open("host")
		112: snap("m4_host")
		116:
			main.menu._go_home()
			main.opt.team = 2; main.opt.foe = 5; main.opt.minutes = 2
			play_bot(); main.start_game()
		117: main.opt.replay = true
		132: snap("g1_draw")
		230: snap("g2_drop")
		290: snap("g3_play")
	if k > 135 and main.mode == "game":
		for e: Dictionary in main.sim.events:
			var want: String = {"goal": "g_goal", "hit": "g_hit", "offside": "g_offside", "delayed_penalty": "g_penalty", "jump": "g_jump", "half_time": "g_half", "game_over": "g_end", "overtime": "g_ot"}.get(e.type, "")
			if want != "" and not snaps.has(want):
				snaps[want] = k + (6 if want in ["g_hit", "g_jump"] else 50)
		for s: String in snaps.keys():
			if snaps[s] == k: snap(s)
		if k in [330, 400, 600, 800, 1000, 1300, 1900]: snap("g_play%d" % k)
		if k == 1500: main.hud.toggle_pause()
		if snaps.has("g_end") and k > snaps["g_end"] + 10 or k > 60 * secs: quit()
	frames = frames + 1 if main._pass_to[0] >= 0 else 0
	if k > 340 and frames == 12 and not snaps.has("g_pass"): snaps["g_pass"] = k; _still("g_pass")
	if k == 1500: snap("g_pause")
	if k == 1510: main.hud.toggle_pause()
	var m: Match = main.sim.m
	if k == 1905 and m:                    # hurry things along to see every screen
		m.phase = Match.Ph.PLAY; m.drawn = true; m.half = 2; m.score[1] = 0; m.offs[0] = false; m.offs[1] = false; main.sim.dead_t = 0.0
		main.sim.touch(main.sim.runners[1], "broom"); main.sim.free_ball(null)
		main.sim.bpos = Vector3(26.2 * m.att[0], 0.3, 0.6); main.sim.bvel = Vector3(20 * m.att[0], 0, 0)
	if k in [2010, 2080, 2150, 2290, 2390]: snap("r%d" % k)
	if k == 2560 and m: m.phase = Match.Ph.PLAY; m.drawn = true; m.clock = 0.01; main.sim.dead_t = 0.0


## Records what really comes out of the speakers for half a minute (needs sound), and counts every sound: shots/heard.wav
var _rec: AudioEffectRecord
func _listen() -> void:
	if k == 5:
		play_bot(); main.start_game(); main.opt.replay = false
		_rec = AudioEffectRecord.new(); AudioServer.add_bus_effect(0, _rec)
	if k == 200: _rec.set_recording_active(true); main.sounds.count = {}
	if k == 2000:
		_rec.set_recording_active(false); _rec.get_recording().save_to_wav("res://shots/heard.wav")
		print("PLAYED in 30 s: ", main.sounds.count); quit()


## How fast it draws with the limit off, at each graphics setting, and the longest single frame. Also saves a picture of each.
var _q := -1
var _n := 0
var _worst := 0.0
var _t0 := 0
var _hitch := 0
func _speed() -> void:
	if k == 3: DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED); Engine.max_fps = 0; process_frame.connect(_frame)
	if k == 5: play_bot(); main.start_game()
	if k > 300 and (k - 300) % 300 == 0:
		if _q >= 0: print("%s: %d frames a second, slowest frame %.0f ms" % [["high", "medium", "low"][_q], _n * 1000000.0 / (Time.get_ticks_usec() - _t0), _worst])
		_q += 1
		if _q > 2: quit(); return
		main.set_quality(["high", "medium", "low"][_q])
	if k > 300 and (k - 300) % 300 == 60: snap("q_" + ["high", "medium", "low"][_q])
	if k > 300 and (k - 300) % 300 == 80: _n = 0; _worst = 0.0; _t0 = Time.get_ticks_usec()


func _frame() -> void:
	var now := Time.get_ticks_usec()
	_n += 1; _worst = maxf(_worst, (now - _hitch) / 1000.0); _hitch = now


# ---------------------------------------------------------------- two copies
var started := 0
var over := false
var leave := ""
var league := "men"                      # the division the host picks: that one decides about hitting (D233)
var kind := "mixed"                      # the teams they made themselves: kind=women = a women's game, with hitting


func _online() -> void:
	if k == 5:
		play_bot()
		# each brings a player and a team of their own
		var rule := Creator.load_rules()
		var mine := Teams.random_player(rule, main.menu.maker._names(), "RW" if mode == "host" else "LD", 0)
		mine.name = "Own " + mode; mine.gear.shoes = "hightop"; mine.team = "any"
		main.made = {"players": [mine], "teams": [Teams.random_team(rule, main.menu.maker._names(), "Team " + mode, kind)]}
		var im := Image.create(256, 256, false, Image.FORMAT_RGB8)            # a busy picture for a logo, so there's a lot to send
		for y in 256: for x in 256: im.set_pixel(x, y, Color(randf(), x / 256.0, y / 256.0))
		main.made.teams[0].look.logo.merge({"pic": Picture.from_bytes(im.save_png_to_buffer()), "cut": 0}, true)
		main.list_teams()
		if mode == "host":
			main.opt.side = side; main.opt.minutes = 2; main.opt.league = league; main.opt.team = 1; main.opt.foe = 6
			main.menu.open("host")
		else:
			main.menu.open("online")
	if mode == "join" and k > 60 and k % 60 == 1 and main.net == null and started == 0:
		if join_to == "code": join_to = FileAccess.get_file_as_string(code_file)
		main.menu._code.text = join_to; main.menu._join()
	if mode == "host" and main.net and main.net.code != "" and k % 30 == 0:
		var f := FileAccess.open(code_file, FileAccess.WRITE); f.store_string(main.net.code)
	if mode == "host" and main.net and main.net._friend and not main.net.playing:
		if main.guests.teams.size() == 1: main.opt.foe = main.teams.size() - 1      # the friend's own team
		main.net.start_match()
	if started > 0 and k == started + 30 and main.sim.m:
		var h: Dictionary = main.sim.m.teams[0]; var a: Dictionary = main.sim.m.teams[1]
		var right: bool = h.players[2].name == "Own host" and a.name == "Team join" and (a.players[3].name == "Own join" or side == "together") and h.players[2].gear.shoes == "hightop" and h.players[2].does.has("solid")
		if not (Logo.has_pic(Wardrobe.team(a).logo) and (a.look.logo.pic as String).length() > 20000): right = false; print("FAIL  the friend's picture logo didn't come across")
		if main.sim.contact != ("none" if league == "mixed" else "big"): right = false; print("FAIL  hitting is ", main.sim.contact, " in a ", league, " game")
		print("%s: both made players and the friend's team are in the game  %s" % [mode, "ok" if right else "FAIL"])
		if not right: quit(1)
	if main.net and main.net.playing and started == 0:
		started = k
	if leave != "" and started > 0:
		if k == started + 300 and leave == mode: main.show_menu()
		if k >= started + 420:
			var good: bool = main.mode == ("demo" if leave == mode or mode == "join" else "game") and main.net == null
			if not good and k < started + 1200: return        # the other copy may be running behind on a busy PC
			print("%s after %s left: %s, menu %s  %s" % [mode, leave, main.mode, main.menu.visible, "ok" if good else "FAIL"]); quit(0 if good else 1)
		return
	if started > 0 and k == started + 60 * secs:
		var n: Net = main.net
		if n == null: print(mode, ": CONNECTION LOST"); quit(1); return
		var w: Sim = main.sim
		print("%s: score %d-%d  half %d  ping %d ms  tick %d" % [mode, w.m.score[0], w.m.score[1], w.m.half, n.ping_ms, w.tick])
		if mode == "host": print("host: presses that came late or never %.1f%%, sent %.0f KB/s" % [n.late * 100.0 / w.tick, n.bytes_out / 1024.0 / secs])
		else: print("join: my own player moved by a correction: %.3f m on average, %.2f m at worst, %d corrections; slowest correction %.1f ms" % [n.fix_sum / maxi(n.fixes, 1), n.fix_max, n.fixes, n.resim_us / 1000.0])
	if started > 0 and k == started + 60 * secs + (90 if mode == "host" else 30): quit()
	if k > 60 * (secs + 40): print(mode, ": NEVER STARTED"); quit(1)
