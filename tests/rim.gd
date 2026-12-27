extends SceneTree
## Shoot from behind your own goal line, close to the boards: it goes round along them. Where does it get to, and does it ever end up in their own net?
## godot --headless --path . -s tests/rim.gd
var bad := 0


func check(what: String, ok: bool, more := "") -> void:
	print("%s  %s  %s" % ["ok  " if ok else "FAIL", what, more]); bad += int(not ok)


## One shot. from: as if they attack to the right. Everybody else is out of the way.
func one(kind: String, from: Vector2, aim: Vector2, sd: int, side: int) -> Dictionary:
	var w := Match.create(Sim.load_balance(), Match.load_rules(), Teams.load_all()[0], Teams.load_all()[3], sd)
	w.human_team = [0]
	var idle := []; for p: Runner in w.runners: idle.append(SimInput.new())
	for k in 200:
		if w.m.phase == Match.Ph.PLAY: break
		w.step([SimInput.new()], idle)
	w.m.drawn = true; w.m.early = [0.0, 0.0]
	var me: Runner = w.runners[w.ctrl0]; var a: float = me.att
	for p: Runner in w.runners:
		if p != me and not p.out: p.pos = Vector2(a * 16.0, p.idx * 0.8 - 4.0); p.vel = Vector2.ZERO
	me.pos = Vector2(from.x * a, from.y); me.vel = Vector2.ZERO; me.face = 0.0 if a > 0.0 else PI
	w.free_ball(null); w.bpos = Vector3(from.x * a + a * 0.6, 0.073, from.y + 0.25); w.bvel = Vector3.ZERO
	w.goalies[0].reset(); w.goalies[1].reset()
	var out := {"far": -30.0, "side": 0.0, "off": 0.0, "goal": false, "rim": false, "iced": false, "sent": false}
	var i := SimInput.new(); i.aim = Vector2(aim.x * a, aim.y)
	for k in 40: w.step([i], idle); if me.has_ball: break
	for k in 60 * 5:
		var j := i.copy()
		if not out.sent:
			if kind == "wrist": j.wrist = k == 5
			else: j.windup = k < 50; j.release_shot = k == 50
		w.step([j], idle)
		for e: Dictionary in w.events:
			if e.type == "strike" and e.who == me.idx and not out.sent: out.sent = true; out.rim = w.rim
			if e.type == "goal": out.goal = true
			if e.type == "icing": out.iced = true
		if not out.sent: continue
		if w.rim:
			if w.bpos.x * a > out.far: out.far = w.bpos.x * a; out.side = w.bpos.z
			if w.bpos.x * a > -20.0: out.off = maxf(out.off, -Rink.edge(w.ball2()))
	return out


func _init() -> void:
	for kind: String in ["wrist", "full"]:
		var round_n := 0; var up := 0; var goals := 0; var iced := 0; var n := 0; var off := 0.0; var wrong := 0; var far := []
		for s in 24:
			var y: float = [-9.0, -5.0, -2.5, 2.5, 5.0, 9.0][s % 6]
			var x := -28.6 if absf(y) < 8.0 else -27.6
			var way: float = 1.0 if s % 4 < 2 else -1.0                 # which side they aim for
			var o := one(kind, Vector2(x, y), Vector2(0, way), s + 1, s % 2)
			n += 1; round_n += int(o.rim); up += int(o.far > -12.0); goals += int(o.goal); iced += int(o.iced); far.append(snappedf(o.far, 0.1))
			if o.rim: off = maxf(off, o.off); wrong += int(o.far > -20.0 and signf(o.side) != way)
		print("      %s: got up to x = %s" % [kind, far])
		check("%s: goes round the boards" % kind, round_n == n and up >= n * 0.9, "%d of %d, %d past the hash marks" % [round_n, n, up])
		check("%s: stays on them and comes up the side they aimed for" % kind, off < 0.6 and wrong == 0, "at most %.2f m off, %d the wrong way" % [off, wrong])
		check("%s: never in their own net, never an icing" % kind, goals == 0 and iced == 0, "%d goals, %d icings" % [goals, iced])
	var no := one("wrist", Vector2(-24.0, 9.0), Vector2(0, 1), 3, 0)
	check("in front of the goal line it's an ordinary shot", no.sent and not no.rim)
	print("RIM: ", "ALL PASSED" if bad == 0 else "%d FAILED" % bad); quit(int(bad > 0))
