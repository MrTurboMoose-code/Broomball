extends SceneTree
## Somebody's hurt: when does the whistle go? (playtest, R37)      godot --headless --path . -s tests/hurt_where.gd
var bad := 0
func check(what: String, ok: bool, more := "") -> void:
	print("%s  %s  %s" % ["ok  " if ok else "FAIL", what, more]); bad += int(not ok)

## The ball at x (toward the end team 1 defends = +), who has it: a runner's number, -1 nobody. After `turn` ticks runner `then` has it. Gives [seconds to the whistle, why, who the person plays].
func one(x: float, who: int, turn := 9999, then := -1, stay := false) -> Array:
	var rules := Match.load_rules(); rules.hurt_chance = 99.0; if stay: rules.stay = 0
	var w := Match.create(Sim.load_balance(), rules, Teams.load_all()[0], Teams.load_all()[1], 9); w.human_team = [0]; w.set_ctrl(0, 1); w.m.phase = Match.Ph.PLAY; w.m.drawn = true; w.m.since_drop = 5.0; w.dead_t = 0.0; w.touches = 5
	for g: Goalie in w.goalies: g.pos.x = 26.0 * g.side
	var a: float = w.m.att[0]; w.m._zone = signf(x) * a
	for p: Runner in w.runners: if not p.out: p.pos = Vector2(-3.0 * a, p.idx * 1.5 - 7.0) if p.idx != who and p.idx != then else Vector2(x * a, 3.0); p.vel = Vector2.ZERO
	var h: Runner = w.runners[1]; h.knock(w, true, Vector2.ZERO, w.n("hit_down_time"), Runner.Fell.BIG); w.m.may_hurt(w, h, 12.0, 6); var now := w.ctrl_of(0)
	for k in 60 * 30:
		var has := then if k >= turn else who
		w.free_ball(null); w.bpos = Vector3(x * a, 0.073, 4.0); w.bvel = Vector3.ZERO; w.m.ice = -1; w.m.offs = [false, false] as Array[bool]; w.shot_live = false
		for p: Runner in w.runners: p.lost_t = 0.3; if p.idx != 1 and not p.out: p.vel = Vector2.ZERO
		if has >= 0: var p: Runner = w.runners[has]; p.pos = Vector2((x - 0.7) * a, 4.0); p.face = 0.0 if a > 0 else PI; p.lost_t = 0.0; w.last_team = p.team; w.last_by = has; w.last_touch = "broom"; w.carrier = has; p.has_ball = true
		var ai: Array[SimInput] = []; for p: Runner in w.runners: ai.append(SimInput.new())
		w.step([SimInput.new()], ai)
		if h.st != Sim.St.DOWN: return [k / 60.0, "got up", now]
		if w.m.phase != Match.Ph.PLAY: return [k / 60.0, w.m.why, now]
	return [99.0, "", now]

func _init() -> void:
	var r := Match.load_rules(); var wait: float = r.hurt_wait; var most: float = wait + float(r.hurt_most)
	for x: float in [0.0, 6.0, -8.0]:
		for who in [-1, 2, 7]:
			var o := one(x, who); check("between the blue lines (%.0f), %s: right away" % [x, "loose" if who < 0 else "team %d has it" % (who / 5)], o[1] == "hurt" and absf(o[0] - wait) < 0.1, "%.1f s, %s" % [o[0], o[1]])
	var o := one(15.0, 7); check("in the end of the team that has it: right away", o[1] == "hurt" and absf(o[0] - wait) < 0.1, "%.1f s, %s" % [o[0], o[1]])
	o = one(-15.0, 2); check("  the other end too", o[1] == "hurt" and absf(o[0] - wait) < 0.1, "%.1f s, %s" % [o[0], o[1]])
	o = one(15.0, 2, 300, 7); check("somebody attacking has it: only once the defence gets it", o[1] == "hurt" and absf(o[0] - 5.0) < 0.1, "%.1f s, %s" % [o[0], o[1]])
	o = one(-15.0, 7, 240, 2); check("  the other way round too", o[1] == "hurt" and absf(o[0] - 4.0) < 0.1, "%.1f s, %s" % [o[0], o[1]])
	o = one(15.0, 2); check("they never lose it: not forever", o[1] == "hurt" and absf(o[0] - most) < 0.2, "%.1f s, %s" % [o[0], o[1]])
	check("whoever played the one who's hurt gets a teammate", o[2] >= 0 and o[2] != 1 and o[2] < 5, str(o[2]))
	print("HURT WHERE: ", "ALL PASSED" if bad == 0 else "%d FAILED" % bad); quit(int(bad > 0))
