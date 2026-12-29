extends SceneTree
## Two to four people on this PC, with real key presses and made-up gamepads. With a window it saves pictures.
## -s tests/couch.gd -- --no-settings [page|against|together|four1|four2|four3|keys]   Without a part it does all of them.
var main: Node3D
var bad := 0
var seen := {}                          # share of the time each of the two was in the picture
var look := DisplayServer.get_name() != "headless"


func _initialize() -> void:
	DirAccess.make_dir_absolute("res://shots")
	main = (load("res://view/main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	_go.call_deferred()


func check(what: String, ok: bool, more := "") -> void:
	print("%s  %s  %s" % ["ok  " if ok else "FAIL", what, more])
	bad += int(not ok)


func ticks(n: int) -> void:
	for k in n: await physics_frame


func until(what: Callable, most := 900) -> int:
	for k in most:
		if what.call(): return k
		await physics_frame
	return -1


func btn(dev: int, b: int, down: bool) -> void:
	var e := InputEventJoypadButton.new()
	e.device = dev; e.button_index = b as JoyButton; e.pressed = down
	Input.parse_input_event(e)


func axis(dev: int, a: int, v: float) -> void:
	var e := InputEventJoypadMotion.new()
	e.device = dev; e.axis = a as JoyAxis; e.axis_value = v
	Input.parse_input_event(e)


func key(c: int, down: bool) -> void:
	var e := InputEventKey.new()
	e.physical_keycode = c as Key; e.keycode = c as Key; e.pressed = down
	Input.parse_input_event(e)


func snap(nm: String) -> void:
	if look:
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("res://shots/couch_%s.png" % nm)


func play_on() -> void:
	await until(func() -> bool: return main.sim.m.live() and main.sim.m.phase == Match.Ph.PLAY, 1500)


## Which way they went on the screen, in pixels, while something was held.
func went(h: int, n := 25) -> Vector2:
	var g: Sim = main.sim
	var who: int = main.ctrl_of(h)
	var from: Vector2 = g.runners[who].pos
	await ticks(n)
	var by: Vector2 = g.runners[who].pos - from
	var c: Vector2 = from
	return main.cam.unproject_position(Vector3(c.x + by.x, 0, c.y + by.y)) - main.cam.unproject_position(Vector3(c.x, 0, c.y))


## Both hands off, both players in open ice, the ball far away and still. Then nobody is changed for them.
func clear() -> void:
	await play_on()
	var g: Sim = main.sim
	g.free_ball(null)
	g.bpos = Vector3(0, 0.073, 0); g.bvel = Vector3.ZERO
	for q: Runner in g.runners:                 # everyone else too far away to pick up the ball, or it changes players by itself
		if not q.out:
			q.pos = Vector2(-26.0 if q.team == 0 else 26.0, -8.0 + (q.idx % 5) * 4.0); q.vel = Vector2.ZERO
	for h in 2:
		var p := g.runners[main.ctrl_of(h)]
		p.pos = Vector2(-4.0 + h * 8.0, 6.0 if h == 0 else -6.0); p.vel = Vector2.ZERO; p.st = Sim.St.RUN


func _go() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("seed="): seed(int(a.get_slice("=", 1)))
	await ticks(5)
	# ---- the page
	main.menu.open("couch")
	await ticks(2)
	var start := main.menu._col.find_child("Go", true, false) as Button
	check("without a gamepad it can't start", start != null and start.disabled)
	await snap("page_none")
	main.fake_pads.assign([0, 1])
	main.menu.pads_changed()
	await ticks(2)
	check("two gamepads: one each", main.opt.hand_a == "pad1" and main.opt.hand_b == "pad2", str([main.opt.hand_a, main.opt.hand_b]))
	await snap("page")
	print("real gamepads here: ", Input.get_connected_joypads().map(func(d: int) -> String: return Input.get_joy_name(d)))
	var only := OS.get_cmdline_user_args()[-1]
	var every := only not in ["page", "against", "together", "four", "four1", "four2", "four3", "keys"]
	if every or only == "page": await _page()
	for way: String in ["against", "together"]:
		if every or only == way: await _side(way)
	if every or only in ["four", "four1"]: await _four([0, 1, 0, 1], "2 on 2")
	if every or only in ["four", "four2"]: await _four([0, 0, 0, 1], "3 on 1")
	if every or only in ["four", "four3"]: await _four([1, 1, 1, 1], "all on team 2")
	if every or only == "keys": await _keys_and_pad()
	print("COUCH: %s" % ("ALL PASSED" if bad == 0 else "%d FAILED" % bad))
	quit(int(bad > 0))


func hands() -> Array:
	return main.HANDS.map(func(k: String) -> String: return main.opt[k])


## The row of one person: [what they play with, <, >, which team].
func row(k: int) -> Array:
	var r: Node = main.menu._names_of[k].get_parent()
	var b := r.get_children().filter(func(n: Node) -> bool: return n is Button)
	return [b[1], b[0], b[2], b[3]]


func press(b: Button) -> void:
	b.pressed.emit()
	await process_frame; await process_frame


## The page where everybody gets a gamepad or the keyboard.
func _page() -> void:
	print("\n-- the page")
	main.fake_pads.clear(); main._pads_were = 0; main._own_hands = false
	main.opt.hand_a = "keys"; main.opt.hand_b = "pad1"; main.opt.hand_c = "off"; main.opt.hand_d = "off"
	for n in range(1, 6):                       # one more plugged in at a time, with the page open
		main.fake_pads.append(n - 1); main.menu.pads_changed(); await ticks(2)
		var want: Array = [["keys", "pad1", "off", "off"], ["pad1", "pad2", "off", "off"], ["pad1", "pad2", "pad3", "off"], ["pad1", "pad2", "pad3", "pad4"], ["pad1", "pad2", "pad3", "pad4"]][n - 1]
		check("%d gamepads: everybody who can gets one" % n, hands() == want, str(hands()))
		check("  and the page shows it", range(4).all(func(k: int) -> bool: return row(k)[0].text == {"keys": main.text.menu.keys, "off": main.text.menu.player_off}.get(want[k], "Gamepad " + (want[k] as String).right(1))), str(range(4).map(func(k: int) -> String: return row(k)[0].text)))
		await snap("page_%d" % n)
	main.fake_pads.assign([0, 1, 2]); main.menu.pads_changed(); await ticks(2)
	check("one pulled out: that place is off", hands() == ["pad1", "pad2", "pad3", "off"], str(hands()))
	await press(row(0)[1])                      # P1 goes back one: the keyboard
	check("P1 picks the keyboard", hands() == ["keys", "pad2", "pad3", "off"], str(hands()))
	main.menu.open("home"); main.menu.open("couch"); await ticks(2)
	check("  and keeps it after leaving the page", hands() == ["keys", "pad2", "pad3", "off"], str(hands()))
	await press(row(1)[2])
	check("P2 picks P3's gamepad: they swap", hands() == ["keys", "pad3", "pad2", "off"], str(hands()))
	await press(row(3)[2]); await press(row(3)[2])
	check("P4 joins, never two on one gamepad", hands()[3] != "off" and hands().all(func(w: String) -> bool: return w == "off" or hands().count(w) == 1) and hands()[0] != "off" and hands()[1] != "off", str(hands()))
	while main.opt.hand_c != "off": await press(row(2)[1])
	check("P3 off: nobody is P4 without a P3", main.opt.hand_d == "off" or main.opt.hand_c != "off", str(hands()))
	check("P4 can't be picked before P3", main.opt.hand_c != "off" or row(3)[0].disabled)
	for k in 40:                                # any clicking about
		var r := row(randi() % 4)
		var b: Button = r[randi() % 4]
		if not b.disabled: await press(b)
		var on := hands().filter(func(w: String) -> bool: return w != "off")
		if on.size() < 2 or on.any(func(w: String) -> bool: return on.count(w) > 1) or hands()[0] == "off" or hands()[1] == "off" or (hands()[2] == "off" and hands()[3] != "off"):
			check("clicking about", false, str(hands())); break
	main.opt.hand_a = "keys"; main.opt.hand_b = "pad1"; main.opt.hand_c = "pad2"; main.opt.hand_d = "off"
	main.menu._couch_again(); await ticks(2)
	main.fake_pads.append(3); main.menu.pads_changed(); await ticks(2)
	check("after picking by hand, a new gamepad takes the free place", hands() == ["keys", "pad1", "pad2", "pad4"], str(hands()))
	var was: int = main.opt.side_c
	await press(row(2)[3])
	check("changing team", main.opt.side_c == 1 - was and row(2)[3].text == "Team %d" % (2 - was), row(2)[3].text)
	btn(1, JOY_BUTTON_X, true); await process_frame; await process_frame
	check("a press on gamepad 2 lights up its player", main.menu._lit[2] > 0.0 and main.menu._lit[0] <= 0.0 and main.menu._lit[1] <= 0.0, str(main.menu._lit))
	await snap("page_lit")
	btn(1, JOY_BUTTON_X, false); await ticks(60)
	check("  and only for a moment", main.menu._lit[2] <= 0.0)
	main.fake_pads.assign([4, 7]); main.opt.hand_a = "pad2"; main.opt.hand_b = "pad1"; main.opt.hand_c = "off"; main.opt.hand_d = "off"
	main.start_couch()
	check("gamepads with odd numbers go to the right people", main.controls.pad == 7 and main.second.pad == 4)
	main.show_menu()


## Four people, a gamepad each.
func _four(sides: Array, what: String) -> void:
	print("\n-- four: ", what)
	main.fake_pads.assign([0, 1, 2, 3])
	for k in 4:
		main.opt[main.HANDS[k]] = "pad%d" % (k + 1); main.opt[main.SIDES[k]] = sides[k]
	main.opt.contact = "none"; main.opt.minutes = 5
	main.start_couch()
	var g: Sim = main.sim
	g.m.r.injuries = false; g.m.r.break_chance = 0.0
	check("who's on which team", g.human_team == Array(sides, TYPE_INT, "", null) and main.others.size() == 3 and main.beside() == (0 in sides and 1 in sides), str(g.human_team))
	await ticks(50); await snap("four_%s_draw" % what)
	for h in 4:
		await play_on(); await ticks(5)
		var who := range(4).map(func(k: int) -> int: return main.ctrl_of(k))
		check("gamepad %d: four different players" % (h + 1), who.all(func(k: int) -> bool: return k >= 0 and who.count(k) == 1) and range(4).all(func(k: int) -> bool: return g.runners[who[k]].team == sides[k]), str(who))
		g.free_ball(null); g.bpos = Vector3(0, 0.073, 0); g.bvel = Vector3.ZERO
		for q: Runner in g.runners:
			if not q.out: q.pos = Vector2(-26.0 if q.team == 0 else 26.0, -8.0 + (q.idx % 5) * 4.0); q.vel = Vector2.ZERO
		for k in 4:
			var p := g.runners[who[k]]
			p.pos = Vector2(-7.5 + k * 5.0, 6.0 if k % 2 == 0 else -6.0); p.vel = Vector2.ZERO; p.st = Sim.St.RUN
		axis(h, JOY_AXIS_LEFT_X, 1.0); await ticks(10)
		var by := await went(h, 15)
		var others := range(4).filter(func(k: int) -> bool: return k != h and g.runners[main.ctrl_of(k)].vel.length() > 1.0)
		axis(h, JOY_AXIS_LEFT_X, 0.0)
		check("  right on the stick: only theirs runs right", by.normalized().dot(Vector2.RIGHT) > 0.8 and others.is_empty(), "%s, others %s" % [by.round(), others])
		btn(h, JOY_BUTTON_START, true); await process_frame; await process_frame
		btn(h, JOY_BUTTON_START, false); await process_frame
		check("  Start pauses", paused); main.pause_game(); await process_frame
	main.fake_pads.assign([0, 1, 3]); main._pads_changed(2, false)
	check("gamepad 3 unplugged: paused", paused)
	main.fake_pads.assign([0, 1, 3, 5]); main._pads_changed(5, true)
	check("back under another number: still theirs, nobody else's changed", main.everyone().map(func(c: Controls) -> int: return c.pad) == [0, 1, 5, 3], str(main.everyone().map(func(c: Controls) -> int: return c.pad)))
	main.pause_game()
	# the computer plays all four for a while: is the ball in the picture, and who isn't?
	var b := Brain.new(main.skills.medium, main.skills.medium, 5)
	b.everyone = true
	var got := {"t": -1, "all": []}
	main.scripted_all = func(h: int, w: Sim) -> SimInput:
		if got.t != w.tick:
			got.t = w.tick; got.all = b.think(w)
		return got.all[w.ctrl_of(h)] if w.ctrl_of(h) >= 0 else SimInput.new()
	var n := 0; var ball := 0; var ins := [0, 0, 0, 0]; var area := main.get_viewport().get_visible_rect(); var wide := 0.0
	for k in 60 * 20:
		await physics_frame
		if k % 300 == 150: await snap("four_%s_%d" % [what, k / 300])
		if g.m.phase != Match.Ph.PLAY or main._replay >= 0.0 or g.dead_t > 0.0: continue
		n += 1; wide += main.cam.fov
		ball += int(area.has_point(main.cam.unproject_position(Vector3(g.bpos.x, 0.1, g.bpos.z))))
		for h in 4:
			var c: int = main.ctrl_of(h)
			ins[h] += int(c >= 0 and area.has_point(main.cam.unproject_position(main.actors[c].fig.global_position + Vector3(0, 0.9, 0))))
	main.scripted_all = Callable()
	check("the ball stays in the picture", n > 200 and ball > n * 0.97, "ball %d%%, the four %s%%, zoom %.0f" % [ball * 100 / maxi(n, 1), ins.map(func(v: int) -> int: return v * 100 / maxi(n, 1)), wide / maxi(n, 1)])
	g.m.won_by = sides[0]; main.hud.game_over(g, main._my_team())
	check("who won", main.hud._end_title.text == ("TEAM %d WINS!" % (sides[0] + 1) if main.beside() else "YOU WIN!"), main.hud._end_title.text)
	main._again()
	check("again: the same four", main.others.size() == 3 and main.sim.human_team == Array(sides, TYPE_INT, "", null))
	main.show_menu()


func _side(way: String) -> void:
	print("\n-- ", way)
	main.opt.hand_a = "pad1"; main.opt.hand_b = "pad2"; main.opt.hand_c = "off"; main.opt.hand_d = "off"
	main.opt.side_a = 0; main.opt.side_b = 1 if way == "against" else 0
	main.opt.contact = "none"; main.opt.minutes = 5
	main.start_couch()
	var g: Sim = main.sim
	g.m.r.injuries = false; g.m.r.break_chance = 0.0
	check("who's on which team", g.human_team == ([0, 1] if way == "against" else [0, 0]) and main.beside() == (way == "against"), str(g.human_team))
	await ticks(50)
	await snap(way + "_draw")
	var turn := 0
	for d: Array in [[0, JOY_AXIS_LEFT_X, 1.0, Vector2.RIGHT, "right"], [0, JOY_AXIS_LEFT_Y, -1.0, Vector2.UP, "up"], [1, JOY_AXIS_LEFT_X, -1.0, Vector2.LEFT, "left"], [1, JOY_AXIS_LEFT_Y, 1.0, Vector2.DOWN, "down"]]:
		await clear()
		var other: int = main.ctrl_of(1 - d[0])
		axis(d[0], d[1], d[2])
		await ticks(10)
		var mine := await went(d[0])
		var still: float = g.runners[other].vel.length()
		axis(d[0], d[1], 0.0)
		check("gamepad %d, stick %s: their player goes %s on the screen" % [d[0] + 1, d[4], d[4]], mine.normalized().dot(d[3]) > 0.8, str(mine.round()))
		check("  and the other one doesn't", still < 1.0, "%.1f m/s" % still)
		turn += 1
	# each changes their own
	for h in 2:
		await clear()
		var was := [g.ctrl0, g.ctrl1]
		btn(h, JOY_BUTTON_LEFT_STICK, true)
		await ticks(3)
		btn(h, JOY_BUTTON_LEFT_STICK, false)
		await ticks(2)
		var now := [g.ctrl0, g.ctrl1]
		check("gamepad %d changes only their own player" % (h + 1), now[h] != was[h] and now[1 - h] == was[1 - h] and now[0] != now[1], "%s to %s" % [was, now])
	# either can stop it, either can carry on
	for d: Array in [[1, 0], [0, 1]]:
		btn(d[0], JOY_BUTTON_START, true); await process_frame; await process_frame
		btn(d[0], JOY_BUTTON_START, false); await process_frame
		var stopped: bool = paused and main.hud.pause.visible
		await snap(way + "_paused")
		btn(d[1], JOY_BUTTON_START, true); await process_frame; await process_frame
		btn(d[1], JOY_BUTTON_START, false); await process_frame
		check("gamepad %d pauses, gamepad %d carries on" % [d[0] + 1, d[1] + 1], stopped and not paused)
	# a gamepad comes unplugged
	main._pads_changed(1, false)
	check("unplugging a gamepad pauses", paused and main.hud._pause_title.text == main.text.pad_gone)
	# both gone for a moment, and they come back one at a time
	for back: Array in [[0, 1], [1, 0]]:
		main.fake_pads.assign([back[0]]); main._pads_changed(back[0], true)
		main.fake_pads.assign([0, 1]); main._pads_changed(back[1], true)
		check("both come back, gamepad %d first: still one each" % (back[0] + 1), main.controls.pad == 0 and main.second.pad == 1, str([main.controls.pad, main.second.pad]))
	main.pause_game()
	# the flip: held far too long it hits the roof
	await play_on()
	g.free_ball(null)
	var p := g.runners[g.ctrl1]
	p.pos = Vector2(-10, 0); p.vel = Vector2.ZERO; p.face = 0.0; p.st = Sim.St.RUN
	for q: Runner in g.runners:
		if q != p and not q.out: q.pos = Vector2(26.0 - q.idx % 5, 11.0 if q.idx % 2 else -11.0); q.vel = Vector2.ZERO
	g.bpos = Vector3(p.pos.x + 0.8 * cos(p.face), 0.073, 0.3)
	await ticks(12)
	var had: bool = p.has_ball
	btn(1, JOY_BUTTON_RIGHT_SHOULDER, true)
	for k in 105:
		await physics_frame
		for q: Runner in g.runners:                  # nobody comes near while it's held
			if q != p and not q.out and q.pos.distance_to(p.pos) < 12.0: q.pos = Vector2(26.0 - q.idx % 5, 11.0 if q.idx % 2 else -11.0)
	btn(1, JOY_BUTTON_RIGHT_SHOULDER, false)
	var roof := await until(func() -> bool: return g.events.any(func(e: Dictionary) -> bool: return e.type == "roof"), 200)
	check("holding the flip too long: off the roof and whistled", roof >= 0, "had the ball: %s, still has it: %s" % [had, p.has_ball])
	await ticks(15)
	await snap(way + "_roof")
	await _watch(way)


## The computer plays both of them for a while: are they both in the picture?
func _watch(way: String) -> void:
	var g: Sim = main.sim
	var b := Brain.new(main.skills.medium, main.skills.medium, 5)
	b.everyone = true
	var got := {"t": -1, "all": []}
	var ask := func(h: int, w: Sim) -> SimInput:
		if got.t != w.tick:
			got.t = w.tick; got.all = b.think(w)
		return got.all[w.ctrl0 if h == 0 else w.ctrl1]
	main.scripted = func(w: Sim) -> SimInput: return ask.call(0, w)
	main.scripted2 = func(w: Sim) -> SimInput: return ask.call(1, w)
	var n := 0; var ins := [0, 0]; var ball := 0; var missed := 0; var far := 0; var near := 0
	var area := main.get_viewport().get_visible_rect()
	for k in 60 * 25:
		await physics_frame
		if k % 300 == 150: await snap("%s_play%d" % [way, k / 300])
		if g.m.phase != Match.Ph.PLAY or main._replay >= 0.0 or g.ctrl0 < 0 or g.ctrl1 < 0 or g.dead_t > 0.0: continue
		n += 1
		for h in 2:
			var at: Vector3 = main.actors[main.ctrl_of(h)].fig.global_position + Vector3(0, 0.9, 0)
			ins[h] += int(area.has_point(main.cam.unproject_position(at)) and not main.cam.is_position_behind(at))
		var bp := Vector3(g.bpos.x, 0.1, g.bpos.z)
		var xs := [g.bpos.x, g.runners[g.ctrl0].pos.x, g.runners[g.ctrl1].pos.x]
		var apart: bool = xs.max() - xs.min() > 24.0             # too far apart for any picture you could still play in
		far += int(apart)
		if k % 8 == 0 and "why" in OS.get_cmdline_user_args():
			for h in 3:
				var v: Vector3 = bp if h == 2 else main.actors[main.ctrl_of(h)].fig.global_position + Vector3(0, 0.9, 0)
				if not area.has_point(main.cam.unproject_position(v)):
					print("OUT %d: %s at %s  screen %s  ball %s  others %s %s  cam %s fov %.0f t %.1f" % [k, ["one", "two", "ball"][h], v.snappedf(0.1), main.cam.unproject_position(v).round(), g.bpos.snappedf(0.1), g.runners[g.ctrl0].pos.round(), g.runners[g.ctrl1].pos.round(), main.cam.position.round(), main.cam.fov, main._play_t])
		var b_in: bool = area.has_point(main.cam.unproject_position(bp)) and not main.cam.is_position_behind(bp)
		ball += int(b_in)
		if not apart:
			near += 1
			for h in 2:
				var at: Vector3 = main.actors[main.ctrl_of(h)].fig.global_position + Vector3(0, 0.9, 0)
				b_in = b_in and area.has_point(main.cam.unproject_position(at))
			missed += int(not b_in)
			if g.bpos.z > 11.0 and g.ctrl1 >= 0 and look and not seen.has("near") and k > 60:
				seen.near = true; await snap(way + "_near_boards")
	main.scripted = Callable(); main.scripted2 = Callable()
	check("both of them and the ball stay in the picture", near > 200 and missed < near * 0.05, "missed %d of %d ticks, not counting %d with more than 24 m between them. All in all: %d%%, %d%%, ball %d%%" % [missed, near, far, ins[0] * 100 / maxi(n, 1), ins[1] * 100 / maxi(n, 1), ball * 100 / maxi(n, 1)])


func _keys_and_pad() -> void:
	print("\n-- keyboard and a gamepad")
	main.fake_pads.assign([0])
	main.opt.hand_a = "keys"; main.opt.hand_b = "pad1"; main.opt.hand_c = "off"; main.opt.hand_d = "off"; main.opt.side_a = 0; main.opt.side_b = 1
	main.start_couch()
	var g: Sim = main.sim
	await clear()
	key(KEY_D, true)
	await ticks(10)
	var mine := await went(0)
	var still: float = g.runners[g.ctrl1].vel.length()
	key(KEY_D, false)
	check("D runs right on the screen, and the gamepad's player doesn't", mine.normalized().dot(Vector2.RIGHT) > 0.8 and still < 1.0, str(mine.round()))
	await clear()
	axis(0, JOY_AXIS_LEFT_X, -1.0)
	await ticks(10)
	mine = await went(1)
	still = g.runners[g.ctrl0].vel.length()
	axis(0, JOY_AXIS_LEFT_X, 0.0)
	check("the stick runs left, and the keyboard's player doesn't", mine.normalized().dot(Vector2.LEFT) > 0.8 and still < 1.0, str(mine.round()))
	g.m.score = [0, 1]; g.m.won_by = 1
	main.hud.game_over(g, 0)
	check("the winner is named", main.hud._end_title.text == "PLAYER 2 WINS!", main.hud._end_title.text)
	await snap("end")
	main._again()
	check("again starts the same kind of game", main.second != null and main.sim.human_team == [0, 1])
	main.show_menu()
	check("and it's all let go in the menu", main.second == null and main.controls.only == "")
	main.start_game()
	key(KEY_W, true); await ticks(5); key(KEY_W, false)
	check("a game alone is as it was", main.sim.human_team == [0] and not main.beside() and main.flip == main.sim.att(0))
