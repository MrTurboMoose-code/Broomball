class_name Lab
extends ColorRect
## The hidden test menu: one thing to try at a time, with everybody else standing still. In practice, press the word "Paused" five times.
## It's a real game underneath (fights and referees need one), set up by hand. Everything in the list is in data/lab.json.

var main: Node3D
var set_up: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/lab.json"))
var on := ""                           # which test is running, or nothing
var dials := {}                        # id -> which option
var showing := ""                      # the fall you're looking at, for the corner of the screen
var _test := {}
var _t := 0.0                          # since something happened that starts it over
var _fall := 0
var _ko_set := false
var _keep := false                     # it's us who start this game
var _bts := {}
var _first: Button


func _ready() -> void:
	color = Color(0.02, 0.03, 0.06, 0.97)
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	visible = false
	var mid := CenterContainer.new()
	add_child(mid)
	mid.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var all := VBoxContainer.new()
	all.add_theme_constant_override("separation", 14)
	mid.add_child(all)
	var title := Label.new()
	title.text = set_up.title
	title.add_theme_font_size_override("font_size", 40)
	title.add_theme_font_override("font", Style.font("big"))
	all.add_child(title)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 40)
	all.add_child(row)
	var left := _column(row)
	for x: Dictionary in set_up.tests:
		var bt := _button(x.name, start.bind(x.id), left)
		if _first == null:
			_first = bt
	var right := _column(row)
	for d: Dictionary in set_up.dials:
		dials[d.id] = 0
		_bts[d.id] = _button("", _turn.bind(d), right)
		_name(d)
	_button(set_up.again, func() -> void: if on != "": start(on), right)
	_button(set_up.practice, func() -> void: main.hud.close_all(); main.start_practice(), right)
	_button(set_up.close, close, right)


func _column(into: Control) -> VBoxContainer:
	var c := VBoxContainer.new()
	c.add_theme_constant_override("separation", 8)
	into.add_child(c)
	return c


func _button(what: String, act: Callable, into: Control) -> Button:
	var bt: Button = main.hud._pause_button(what, act, into)
	bt.custom_minimum_size = Vector2(400, 50 if main.phone else 44)
	return bt


func open() -> void:
	visible = true
	_first.grab_focus()


func close() -> void:
	visible = false
	main.hud.pause.get_meta("first").grab_focus()


func now(id: String) -> Variant:
	for d: Dictionary in set_up.dials:
		if d.id == id:
			return d.opts[dials[id]][1]
	return null


func _name(d: Dictionary) -> void:
	_bts[d.id].text = "%s:  %s" % [d.name, d.opts[dials[d.id]][0]]


func _turn(d: Dictionary) -> void:
	dials[d.id] = (int(dials[d.id]) + 1) % (d.opts as Array).size()
	_name(d)
	if on != "" and d.id == "speed":
		Engine.time_scale = float(now("speed"))


## Any other game, or the menu: back to normal.
func stop() -> void:
	if _keep or on == "":
		return
	on = ""
	showing = ""
	Engine.time_scale = 1.0


func start(id: String) -> void:
	for x: Dictionary in set_up.tests:
		if x.id == id:
			_test = x
	visible = false
	main.hud.close_all()
	var r: Dictionary = main.rules.duplicate()
	r.merge({"rink": now("ice"), "place": "arena", "contact": "big", "fights": true, "hit_others": true, "injuries": false, "penalties": now("calls"), "penalty_shots": false,
		"stay": 0, "ref_limit": 999, "fight_chance": r.fight_chance if now("calls") else 0.0, "dirty_chance": r.dirty_chance if now("calls") else 0.0}, true)
	_keep = true
	main.begin(r, main.side(main.opt.team, true), main.side(main.opt.foe, false), [0], now("level"), randi() % 1000000)
	_keep = false
	on = id
	Engine.time_scale = float(now("speed"))
	_place()


func _at(p: Array) -> Vector2:
	return Vector2(p[0], p[1]) * Vector2(main.sim.m.att[0], 1.0)


func _place() -> void:
	var w: Sim = main.sim
	var g := w.m
	_t = 0.0
	_ko_set = false
	showing = ""
	g.clock_rate = 0.0                                 # it's never half time here
	g.att = [float(now("way")), -float(now("way"))] as Array[float]
	g._sides(w)
	g._setup_draw(w, _at(_test.draw) if _test.has("draw") else Vector2.ZERO)
	main._look_from()
	if _test.has("draw"):
		return
	g.phase = Match.Ph.PLAY
	g.drawn = true
	g.since_drop = 5.0
	for p: Runner in w.runners:                        # the rest wait by the far boards
		if not p.out:
			_stand(p, _at([-20.0 + p.idx * 1.6, -10.6]), PI * 0.5)
	var me := w.runners[0]
	var them := w.runners[5]
	w.set_ctrl(0, 0)
	var ahead := 0.0 if g.att[0] > 0.0 else PI
	_stand(me, _at(_test.me), ahead)
	if _test.has("them"):
		_stand(them, _at(_test.them), _their_face())
		me.face = (them.pos - me.pos).angle()
	if _test.has("ref"):
		w.refs[0].pos = _at(_test.ref)
	var has := them if _test.get("ball") is String and _test.ball == "them" else null
	if _test.has("holder"):
		has = w.runners[6]
		_stand(has, _at(_test.holder), PI if g.att[0] > 0.0 else 0.0)
	if has:
		w.bpos = Vector3(has.pos.x - g.att[0] * 0.7, w.n("ball_radius"), has.pos.y)
		w.carrier = has.idx
		has.has_ball = true
		w.touch(has, "broom")
	elif _test.ball is Array:
		var b := _at(_test.ball)
		w.bpos = Vector3(b.x, w.n("ball_radius"), b.y)
	else:
		w.goalies[1]._hold(w)
	w.bvel = Vector3.ZERO
	main._play_t = 9.0                                 # the camera is on you from the first picture, not on its way from centre ice
	main._camera(0.0, true)


func _stand(p: Runner, at: Vector2, face: float) -> void:
	p.pos = at
	p.vel = Vector2.ZERO
	p.face = face


func _their_face() -> float:
	var w: Sim = main.sim
	return (w.runners[0].pos - _at(_test.them)).angle() if _test.face == "them" else (0.0 if w.m.att[0] > 0.0 else PI)


## What everybody but you does this tick.
func think() -> Array[SimInput]:
	var w: Sim = main.sim
	if on == "draw":
		return main.brain.think(w)
	var out: Array[SimInput] = []
	for p in w.runners:
		out.append(SimInput.new())
	if w.m.fight.on:
		var smart: Array[SimInput] = main.brain.think(w)
		for k: int in [w.m.fight.a, w.m.fight.b]:
			out[k] = smart[k]
		return out
	if not _test.has("them") or w.m.phase != Match.Ph.PLAY:
		return out
	var them := w.runners[5]
	if _test.get("run", false):
		out[5].move = Vector2(-w.m.att[0] * float(set_up.run_speed), 0)
	elif them.st == Sim.St.RUN:                        # back to their spot after a hit
		var home := _at(_test.them) - them.pos
		if home.length() > 0.5:
			out[5].move = home.limit_length(1.0) * 0.6
		elif them.vel.length() < 1.0:
			them.face = rotate_toward(them.face, _their_face(), 5.0 * Sim.DT)
	return out


## After the game has taken a step.
func step() -> void:
	var w: Sim = main.sim
	var g := w.m
	if g.fight.on:
		if g.fight.ko < 0 and g.fight.ready(g.r) and now("ends") != "":
			var weak := g.fight.sides[g.fight.side_of(5) if now("ends") == "win" else g.fight.side_of(0)]
			weak.left = minf(weak.left, float(set_up.one_punch))
		if g.fight.ko >= 0 and not _ko_set:
			_ko_set = true
			if int(now("ko")) >= 0:
				g.fight.ko = int(now("ko"))
		return
	if on == "draw":
		_t += Sim.DT if g.drawn else 0.0
		if _t > float(set_up.rest.draw) or g.phase == Match.Ph.DRAW and g.spot.distance_to(_at(_test.draw)) > 1.0:
			_place()
		return
	if g.phase == Match.Ph.DRAW:                       # a whistle, and that's been dealt with
		start(on)
		return
	if g.phase != Match.Ph.PLAY:
		return
	if _test.get("fight", false):
		_t += Sim.DT
		if _t > 0.2:                                   # they have to be in the picture first
			g.fight.start(w, w.runners[0], w.runners[5])
			g._whistle(w, "fight", g._nearest_spot(w.ball2()))
	elif _test.get("falls", false):
		_next_fall(w)
	elif _test.get("ball") is String and _test.ball == "them":
		_t += Sim.DT if w.carrier != 5 else 0.0
		if _t > float(set_up.rest.lost) or _test.get("run", false) and w.runners[5].pos.x * g.att[0] < 1.5:
			_place()


## Down they go, over and over: what does it changes every time, and the name of the one you see is in the corner.
func _next_fall(w: Sim) -> void:
	var them := w.runners[5]
	if them.st != Sim.St.RUN:
		_t = 0.0
		var a: Actor = main.actors[5]
		if a.tumble != "":
			showing = a.tumble.replace("_", " ")
		return
	_t += Sim.DT
	if _t < float(set_up.rest.fall):
		return
	var kind: int = [Runner.Fell.TRIP, Runner.Fell.HIT, Runner.Fell.BIG, Runner.Fell.SLIP, Runner.Fell.BOARDS, Runner.Fell.FALL][_fall / 2 % 6]
	var down := _fall % 2 == 0                         # every other one is only a stumble
	_fall += 1
	them.knock(w, down, Vector2.from_angle(randf() * TAU) * 3.0, w.n("down_time") if down else w.n("hit_recover") * 1.5, kind)
