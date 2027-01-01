extends SceneTree
## Through the whole game with a real button: running across or at the net and shooting, the ball never goes round to the other side of them, seen from where they
## shoot (playtest, R48: "it's being magically moving to my fronthand to shoot"). tests/h.sh backhand_run.gd [--phone] [show]
var main: Node3D
var _spot := Vector2.ZERO
func _initialize() -> void: main = (load("res://view/main.tscn") as PackedScene).instantiate(); root.add_child(main); _go.call_deferred()
func button(down: bool) -> void:
	if main.phone:
		var e := InputEventScreenTouch.new(); e.index = 3; e.position = root.get_final_transform() * _spot; e.pressed = down; Input.parse_input_event(e)
	else:
		var e := InputEventMouseButton.new(); e.button_index = MOUSE_BUTTON_LEFT; e.position = Vector2(700, 300); e.pressed = down; Input.parse_input_event(e)
func _go() -> void:
	await process_frame
	var bad := 0; var show := "show" in OS.get_cmdline_user_args(); main.start_practice()
	for k in 20: await physics_frame
	for easy: bool in ([true, false] if main.phone else [false]):
		main.opt.easy = easy
		for hand: float in [1.0, -1.0]: for ball: float in [-0.4, 0.4]: for held: int in [4, 22, 46]: for run: Vector2 in [Vector2.ZERO, Vector2(1, 0), Vector2(0, 1), Vector2(0, -1)]:
			var g: Sim = main.sim; var p: Runner = g.runners[0]; button(false)
			for k in 3: await physics_frame
			p.hand = hand; p.side = 0.6 * hand; p.st = Sim.St.RUN; p.pos = Vector2(10, 0); p.face = run.angle() if run != Vector2.ZERO else 0.0; p.vel = run * 3.5; p.windup_t = 0.0; p.swing_kind = ""; p.recover_t = 0.0; p.rest_t = 0.0; p.lost_t = 0.0
			var b := p.pos + p.fwd() * 0.75 + p.right() * ball; g.bpos = Vector3(b.x, 0.073, b.y); g.bvel = Vector3(p.vel.x, 0, p.vel.y); p._gain(g, "broom"); main.controls.without = 9.0; main.controls.side_pref = 1.0
			for k in [0, 14][int(held == 22)]:
				p.vel = run * 3.5; await physics_frame      # and some have carried it for a moment first
			var first := 0.0; var log := ""; var went := false; var turned := 0.0
			if main.phone: _spot = at("shoot")
			button(true)
			for k in 90:
				if k == held: button(false)
				p.vel = run * 3.5                                  # they keep running
				await physics_frame
				if g.sent_by == p.idx and not p.has_ball and k > held: went = true; break
				var net := (Vector2(Rink.GOAL_X, 0) - p.pos).normalized(); var at := (g.ball2() - p.pos).dot(Vector2(-net.y, net.x))
				if k == 1: first = at
				if k > 1: turned = maxf(turned, -at * signf(first))
				if k % 5 == 0: log += " %+.2f" % at
			var ok := went and turned < 0.1
			bad += int(not ok)
			if not ok or show: print("%s  %s hand %+.0f ball %+.1f held %d run %s: %s" % ["ok  " if ok else "FAIL", "simple" if easy else "all", hand, ball, held, run, log + (" SHOT" if went else " no shot")])
	print("BACKHAND RUN: ", "ALL PASSED" if bad == 0 else "%d FAILED" % bad); quit(int(bad > 0))

func at(id: String) -> Vector2:
	return main.hud.touch._spots[id][0]
