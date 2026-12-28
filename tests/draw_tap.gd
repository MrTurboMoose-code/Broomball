extends SceneTree
## A face-off the way playtest takes it: tap a direction, let go, and press only when the ball drops. The real game with real keys, all eight ways and none.
## tests/h.sh draw_tap.gd [at=centre|theirs|own] [after=0.2]     It needs X="--fixed-fps 60" in front to go quickly
var main: Node3D
var spots := {"centre": Vector2.ZERO, "theirs": Vector2(20, 7), "own": Vector2(-20, 7)}
var at := "centre"
var after := 0.2
var ways := [[KEY_W], [KEY_W, KEY_D], [KEY_D], [KEY_S, KEY_D], [KEY_S], [KEY_S, KEY_A], [KEY_A], [KEY_W, KEY_A], []]
var bad := 0


func check(what: String, ok: bool, more := "") -> void:
	print("%s  %s  %s" % ["ok  " if ok else "FAIL", what, more]); bad += int(not ok)


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("at="): at = a.get_slice("=", 1)
		if a.begins_with("from="): ways = ways.slice(int(a.get_slice("=", 1)))
		if a.begins_with("after="): after = float(a.get_slice("=", 1))
	main = (load("res://view/main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	_go.call_deferred()


func key(k: int, on: bool) -> void:
	var e := InputEventKey.new(); e.keycode = k; e.physical_keycode = k; e.pressed = on; Input.parse_input_event(e)


func click(on: bool) -> void:
	var m := InputEventMouseButton.new(); m.button_index = MOUSE_BUTTON_LEFT; m.pressed = on; m.position = Vector2(900, 300); Input.parse_input_event(m)


func ticks(n: int) -> void:
	for k in n: await physics_frame


func named(way: Array) -> String:
	return "+".join(way.map(func(k: int) -> String: return OS.get_keycode_string(k))) if way else "nothing"


## One face-off. tapped = let go before the drop. Returns who the line showed while it was held, after letting go, and who got the ball.
func one(way: Array, tapped: bool, leftover := false) -> Dictionary:
	for n in 1200:                                       # a goal or a whistle from the last one: let it finish
		if not main.scene and main._replay < 0.0 and main._goal_who < 0: break
		await physics_frame
	var g: Sim = main.sim
	if leftover:
		for k: int in way: key(k, true)
		await ticks(5)
	g.dead_t = 0.0; g.m.ps = -1
	g.m._setup_draw(g, Vector2(spots[at].x * g.m.att[g.human_team[0]], spots[at].y)); g.m.quick = [9.0, 9.0]; g.m.drop_t = 1.4
	await ticks(6 if leftover else 20)
	if not leftover:
		for k: int in way: key(k, true)
		await ticks(12)
	var out := {"held": main._pass_to[main.me], "won": false, "got": -1, "sent": -1}
	if tapped:
		for k: int in way:                               # one key comes up a moment before the other
			key(k, false); await ticks(2)
	await ticks(20)
	out.shown = main._pass_to[main.me]
	for n in 200:
		if g.m.phase == Match.Ph.PLAY: break
		await physics_frame
	await ticks(roundi(after * 60.0))
	click(true)
	var saw := []
	for n in 90:
		await physics_frame
		for e: Dictionary in g.events: saw.append(e.type)
		if n == 6: click(false)
		if g.m.drawn and not out.won and g.m.won_by == g.human_team[0]: out.won = true; out.sent = g.pass_for
		if g.m.drawn and g.carrier >= 0: out.got = g.carrier; break
	click(false)
	for k: int in way: key(k, false)
	await ticks(3)
	out.saw = saw; out.more = "phase %d scene %s replay %.1f ball %s" % [g.m.phase, main.scene != null, main._replay, g.bpos]
	return out


func _go() -> void:
	main.start_game()
	for n in 3000:
		await physics_frame
		if main.mode == "game" and main.sim and not main.scene and main.sim.m.phase == Match.Ph.DRAW: break
	var people := {}; var got_it := 0
	for way: Array in ways:
		var o: Dictionary = await one(way, true)
		var g: Sim = main.sim
		var who := func(x: int) -> String: return "nobody" if x < 0 else "%s of team %d" % [["C","LW","RW","LD","RD"][g.runners[x].job], g.runners[x].team]
		people[o.held] = true; got_it += int(o.got == o.held)
		check("%s, %s tapped: the line stays, and that's who it's sent to" % [at, named(way)], o.won and o.shown == o.held and o.sent == o.held, "held %s, let go %s, got it: %s%s" % [who.call(o.held), who.call(o.shown), who.call(o.got), "" if o.won else "  NOT WON"]+("" if o.got == o.held else " %s %s" % [o.saw, o.more]))
	check("it isn't always the same one", people.size() >= mini(3, ways.size() - 1), "%d different" % people.size())
	check("and nearly always they get it", got_it >= ways.size() * 2 / 3, "%d of %d" % [got_it, ways.size()])      # across our own net it can be picked off
	var usual: Dictionary = await one([], true)
	var run: Dictionary = await one([KEY_W], true, true)
	check("a key still down from the play before isn't a choice once it's up", run.shown == usual.shown)
	print("DRAW TAP: ", "ALL PASSED" if bad == 0 else "%d FAILED" % bad)
	quit(int(bad > 0))
