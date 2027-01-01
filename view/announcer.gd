class_name Announcer
extends Node
## The announcer (D209, D210). Hears what the game says happened, watches the ball, and picks what's worth saying.
## What he says and when: data/announcer.json. The sounds: assets/voice, made by tools/gen_voice.py. Only listens: the game never waits for him.

static var book: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/announcer.json"))

const AT := "res://assets/voice/%s.ogg"
const PENALTIES: Array[String] = ["tripping", "interference", "from_behind", "boarding", "roughing", "high_broom", "goalie_hit", "ref_hit", "delay_out", "delay_ice", "delay_hold"]
const PLAIN := {"\u00e9": "e", "\u00e8": "e", "\u00ea": "e", "\u00eb": "e", "\u00e0": "a", "\u00e2": "a", "\u00f4": "o", "\u00f6": "o", "\u00ee": "i", "\u00ef": "i", "\u00e7": "c", "\u00fb": "u", "\u00fc": "u", "\u00f9": "u"}

var main: Node3D
var how := "all"                        # all, big (only big moments) or off
var said: Array[Dictionary] = []        # for the tests: everything he said this game, and when
var logging := false
var own := {}                           # names made on this PC: name of the sound -> sound

var _t := 0.0                           # his own clock: stops while the game is paused
var _players: Array[AudioStreamPlayer] = []
var _on := 0                            # which of the two is talking (the other one is fading out)
var _parts: Array[Dictionary] = []      # what's left of what he's saying: {id, gap, pri}
var _pri := 0                           # how much what he's saying right now matters
var _until := 0.0                       # when the sound that's on is over
var _next_at := 0.0
var _quiet_since := 0.0
var _wait := {}                         # the one thing waiting for its turn: {parts, pri, till}
var _heard: Array[Dictionary] = []      # what has come up since the last step: only the most important is used
var _bags := {}                         # lines not used yet, for each moment
var _lately := {}                       # the half of them he used last
var _said_at := {}                      # when each moment was last talked about

# watching the game
var _fresh := true                      # nothing said yet this game
var _started := false
var _had := -1                          # who had the ball last, and which part of the rink it was in
var _had_team := -1
var _zone := ""
var _alone := false
var _shot := {}
var _save_soon := -1.0
var _end := 0
var _end_t := 0.0
var _loose_t := 0.0
var _last_minute := 0
var _late := 0
var _half := 0
var _over := false
var _calm_try := 0.0                   # when he last thought of filling a quiet moment


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_PAUSABLE
	for k in 2:
		var p := AudioStreamPlayer.new()
		add_child(p)
		_players.append(p)


## Names made on this PC (tools/gen_voice.py name ...), in the announcer folder beside the settings.
func own_names(folder: String) -> void:
	for nm in DirAccess.get_files_at(folder) if DirAccess.dir_exists_absolute(folder) else PackedStringArray():
		if nm.get_extension().to_lower() == "ogg":
			var s := AudioStreamOggVorbis.load_from_file(folder + "/" + nm)
			if s:
				own[nm.get_basename()] = s


func set_how(what: String) -> void:
	how = what
	if how == "off":
		stop()


## A new game.
func start() -> void:
	stop()
	_said_at.clear()
	said.clear()
	_fresh = true
	_started = false
	_had = -1
	_had_team = -1
	_zone = ""
	_alone = false
	_shot = {}
	_save_soon = -1.0
	_end_t = 0.0
	_loose_t = 0.0
	_last_minute = 0
	_late = 0
	_half = 1
	_over = false
	_calm_try = 0.0


func stop() -> void:
	_parts.clear()
	_wait = {}
	_heard.clear()
	_until = 0.0
	_pri = 0
	_quiet_since = _t
	for p in _players:
		p.stop()


func talking() -> bool:
	return _t < _until or not _parts.is_empty()


# ---------------------------------------------------------------- what to say
func _num(k: String) -> float:
	return float(book.timing[k])


## Something came up. more: sounds to say right after it, [[name of the sound, quiet before it], ...]. who: whose he or she it is.
func _up(moment: String, who := -1, more: Array = [], first: Array = []) -> void:
	var m: Dictionary = book.moments[moment]
	if how == "off" or how == "big" and not bool(m.big):
		return
	if _t - float(_said_at.get(moment, -999.0)) < float(m.again) or randf() > float(m.chance):
		return
	_heard.append({"moment": moment, "who": who, "more": more, "first": first, "pri": int(m.pri), "till": _t + float(m.fresh)})


## A sound on its own: a name in the run of play.
func _up_sound(id: String, pri: int, fresh: float) -> void:
	if how == "all" and id != "":
		_heard.append({"moment": "", "id": id, "pri": pri, "till": _t + fresh})


## The next line for this moment: none comes back until they've all been used, and then the ones he said last come last.
func _line(moment: String, who: int) -> String:
	var lines: Array = book.moments[moment].lines
	var bag: Array = _bags.get(moment, [])
	var outside: bool = moment != "lake" and str(main.sim.m.r.get("place", "")) == "lake"
	if bag.is_empty():
		var lately: Array = _lately.get(moment, [])
		bag = range(lines.size()).filter(func(k: int) -> bool: return k not in lately)
		bag.shuffle()
		lately = lately.duplicate()
		lately.shuffle()
		bag = lately + bag                               # taken from the back
		_bags[moment] = bag
	while not bag.is_empty():
		var n: int = bag.pop_back()
		if outside and (book.indoors as Array).any(func(x: String) -> bool: return (lines[n] as String).contains(x)):
			continue                                     # no roof out on the lake
		var id := "%s_%d" % [moment, n]
		if "{" in (lines[n] as String):
			id += "_" + _body(who)
		if _has(id):
			var lately: Array = _lately.get_or_add(moment, [])
			lately.append(n)
			if lately.size() > lines.size() / 2:
				lately.pop_front()
			return id
	return ""


func _has(id: String) -> bool:
	return own.has(id) or ResourceLoader.exists(AT % id)


func _sound(id: String) -> AudioStream:
	return own[id] if own.has(id) else load(AT % id)


func _body(who: int) -> String:
	if who >= 0:
		return Teams.body(_info(who))
	return "f" if main.sim.m and str(main.sim.m.r.get("league", "")) == "women" else "m"


func _info(who: int) -> Dictionary:
	var p: Runner = main.sim.runners[who]
	return main.sim.m.teams[p.team].players[p.who]


static func slug(s: String) -> String:
	var out := ""
	for c in s.to_lower():
		c = PLAIN.get(c, c)
		if c >= "a" and c <= "z" or c >= "0" and c <= "9":
			out += c
	return out


## The sound of somebody's name: the last name, or another part of it. Nobody has recorded it: the number, or nothing.
## mood: q = in the run of play, g = shouted.
func _name_of(info: Dictionary, mood: String, number := true) -> String:
	var parts := (info.get("name", "") as String).split(" ", false)
	var tries: Array[String] = [slug(info.get("name", ""))]
	for k in range(parts.size() - 1, -1, -1):
		tries.append(slug("".join(parts.slice(k))))
		tries.append(slug(parts[k]))
	for t in tries:
		if t != "" and _has("name_%s_%s" % [t, mood]):
			return "name_%s_%s" % [t, mood]
	var id := "num_%d_%s" % [int(info.get("number", 0)), mood]
	return id if number and _has(id) else ""


func _name(who: int, mood: String, number := true) -> String:
	return _name_of(_info(who), mood, number) if who >= 0 else ""


## The line with the team's name in it, if it's one of the clubs.
func _club(what: String, team: int) -> String:
	var called: String = book.clubs.names.get(main.sim.m.teams[team].name, "")
	var id := "club_%s_%s" % [what, slug(called)]
	return id if called != "" and _has(id) else ""


func _score() -> String:
	var s: Array = main.sim.m.score
	var id := "score_%d_%d" % [maxi(s[0], s[1]), mini(s[0], s[1])]
	return id if _has(id) else ""


func _add(more: Array, id: String, gap: float) -> void:
	if id != "":
		more.append([id, gap])


## A real game, and he's wanted. Not in practice, behind the menu, or in the test menu.
func _here() -> bool:
	return how != "off" and main.mode == "game" and main.sim != null and main.sim.m != null and main.lab.on == ""


# ---------------------------------------------------------------- hearing
## Everything the game says happened. who: which player, or -1.
func hear(type: String, power: float, who: int) -> void:
	if not _here():
		return
	var w: Sim = main.sim
	var g := w.m
	match type:
		"lineup": _lineup(g)
		"draw_won": _up("draw_won", who, [], _maybe(_name(who, "q", false)))
		"windup": _up("windup", who, [], _maybe(_name(who, "q", false)))
		"strike": _struck(w, who, power)
		"one_timer": _up("one_timer", who)
		"backhand": if w.shot_live: _up("backhand", who)
		"shot_speed": if power >= _num("hard_shot"): _up("hard_shot", who)
		"save", "swat":
			if not _shot.is_empty() or power > 0.4:
				_up("save", who)
			_shot = {}
		"big_save":                                  # who = whoever shot it
			_shot = {}
			var keeper: Dictionary = g.teams[1 - w.runners[who].team].get("goalie", {}) if who >= 0 else {}
			var more := []
			if randf() < _num("name") and not keeper.is_empty():
				_add(more, _name_of(keeper, "g", false), 0.25)
			_up("big_save", who, more)
		"post":
			if power > 0.2 and w.shot_by >= 0:
				_shot = {}
				_up("post", w.shot_by)
		"blocked":
			_shot = {}
			_up("blocked", who)
		"tip": if w.shot_live: _up("tip", who)
		"poked": _up("steal", who)
		"dive_got": _up("dive", who)
		"hit":
			if power >= _num("big_from"):
				_up("huge_hit", who)
			elif power >= _num("hit_from"):
				_up("hit", who)
		"over_boards": _up("over_boards", who)
		"boards_hit": if power >= _num("hit_from"): _up("boards_hit", who)
		"hurt_seen": if power > 0.8: _up("huge_hit", who)
		"slip": _up("slip", who)
		"goalie_plays": _up("goalie_out")
		"goalie_throw": _up("goalie_throw")
		"delayed_offside": _up("arm_offside")
		"delayed_penalty": _up("arm_penalty", who)
		"icing_off": _up("icing_off")
		"penalty_over": if g.pens.is_empty(): _up("even", who)
		"line_change": _up("line_change")
		"goalie_off": _up("goalie_pulled")
		"offside", "icing", "hand_pass", "frozen", "out", "roof", "ball_broke", "net_off", "shot_over", "fight", "knockout", "fight_over": _up(type, who)
		"no_goal_kick", "no_goal_crease": _up("no_goal")
		"punch": _up("punch", who)
		"hurt": _up("hurt", who, _maybe_after(_name(who, "q"), 0.35))
		"fighting":
			var paid := int(g.fight.threw(g.fight.a)) + int(g.fight.threw(g.fight.b))
			if paid > 0:
				_up("pen_fighting" if paid == 2 else "pen_fighting_one")
		"goal": _goal(g, who)
		"half_time": _up("half_time", -1, _after_score())
		"overtime": if g.phase == Match.Ph.BREAK: _up("overtime")
		"final", "game_over": _final(g)
		_:
			if type in PENALTIES and who >= 0:
				var more := []
				_add(more, _name(who, "q"), 0.3)
				if g.next == "shot":
					_add(more, _line("penalty_shot", who), 0.6)
				elif how == "all" and randf() < 0.6:
					var ours := w.runners[who].team
					if g._count_out(w, 1 - ours) == 0:
						var club := _club("power_play", 1 - ours) if randf() < 0.6 else ""
						_add(more, club if club != "" else _line("power_play", who), 0.6)
				_up("pen_" + type, who, more)


func _maybe(id: String) -> Array:
	return [[id, 0.0]] if id != "" and randf() < _num("name") else []


func _maybe_after(id: String, gap: float) -> Array:
	return [[id, gap]] if id != "" else []


func _after_score() -> Array:
	return _maybe_after(_score(), 0.5)


func _lineup(g: Match) -> void:
	_had = -1
	_had_team = -1
	_zone = ""
	_shot = {}
	_end_t = 0.0
	_loose_t = 0.0
	if not _started:
		return                                       # the opening one is said when the game really starts
	if g.half != _half:
		_half = g.half
		_up("second_half" if g.half == 2 else "ot_start")
	elif absf(g.spot.x) > 15.0 and g.ps < 0:
		_up("draw_own" if randf() < 0.5 else "draw")
	elif g.ps < 0:
		_up("draw")


func _struck(w: Sim, who: int, power: float) -> void:
	if who < 0 or w.m.since_drop < 0.35:
		return
	var v := w.bvel
	var flat := Vector2(v.x, v.z).length()
	if w.rim:
		_up("boards", who, [], _maybe(_name(who, "q", false)))
	elif w.pass_for >= 0:
		return
	elif w.shot_live and w.shot_by == who:
		_shot = {"by": who, "t": _t}
		var far := w.ball2().distance_to(Vector2(Rink.GOAL_X * w.att(w.runners[who].team), 0))
		_up("shot", who, [], _maybe(_name(who, "g", false)) if far > _num("far_shot") else [])
	elif v.y > 3.5 and flat * v.y * 2.0 / w.n("gravity") > _num("lob_from"):
		_up("lob", who, [], _maybe(_name(who, "q", false)))
	elif power > 0.55 and absf(v.x) > absf(v.z) and w.runners[who].pos.x * w.att(w.runners[who].team) < -8.0:
		_up("boards" if Rink.edge(w.ball2()) > -2.5 else "own_end", who)


func _goal(g: Match, who: int) -> void:
	_shot = {}
	if g.won_by not in [0, 1]:
		return
	var by := g.won_by
	var lead := g.score[by] - g.score[1 - by]
	var more := []
	if who >= 0:
		_add(more, _name(who, "g"), 0.3)
	var n: int = main.tally.of(by, main.sim.runners[who].who).g if who >= 0 and main.tally else 0
	if g.half >= 3:
		_up("ot_goal" if who >= 0 else "own_goal", who, more)
		return
	var next := ""
	if n > 0 and n % 3 == 0:
		next = _line("hat_trick", who)
	elif lead == 0:
		next = _club("tie_it", by) if randf() < 0.5 else ""
		next = next if next != "" else _line("tie_it", who)
	elif lead == 1 and g.score[1 - by] > 0:
		next = _club("lead", by) if randf() < 0.5 else ""
		next = next if next != "" else _line("lead", who)
	elif lead == 1:
		next = _line("first_goal", who)
	elif lead == -1:
		next = _line("close_gap", who)
	elif lead >= 4:
		next = _line("blowout", who)
	elif n == 2:
		next = _line("second", who)
	else:
		next = _club("goal", by)
	_add(more, next, 0.75)
	if lead != 0:
		_add(more, _score(), 0.6)
	_up("goal" if who >= 0 else "own_goal", who, more)


func _final(g: Match) -> void:
	if _over:
		return
	_over = true
	var end := g.result()
	var by := absi(end[0] - end[1])
	if g.half >= 3 and by > 0 and g.forfeit() < 0:       # he has only just shouted that they won it
		return
	var winner := 0 if end[0] > end[1] else 1
	var more := _after_score() if g.forfeit() < 0 and by > 0 else []
	if by > 0 and by < 4 and _club("win", winner) != "":
		more.push_front([_club("win", winner), 0.5])
	_up("final_tie" if by == 0 else ("final_close" if by == 1 else ("final_big" if by >= 4 else "final_win")), -1, more)


## A scene has started: before the first face-off, or after the last buzzer.
func scene(kind: String) -> void:
	if not _here():
		return
	if kind == "start" and _fresh:
		_welcome()
	elif kind == "end":
		_up("goodnight")


func _welcome() -> void:
	_fresh = false
	var r: Dictionary = main.sim.m.r
	var more := []
	var where := "lake" if r.get("place", "") == "lake" else ("old_rink" if r.get("place", "") == "old" else ("slick" if (r.get("slick", {}) as Dictionary).has(r.get("rink", "")) else ""))
	if where != "" and how == "all":
		_add(more, _line(where, -1), 0.6)
	_up("welcome", -1, more)


## view: the same numbers as main._replay_cam.
func replay(view: int) -> void:
	if main.mode != "game":
		return
	if view < 3:
		_up("replay_goal")
	elif view == 8:
		_up("replay_save")
	elif view == 5:
		_up("replay_hit")
	elif view in [3, 10, 11]:
		_up("replay_call")


func best_plays() -> void:
	if main.mode == "game":
		_up("best_plays")


# ---------------------------------------------------------------- watching
## Once a step of the game, after everything that happened in it.
func watch(dt: float) -> void:
	if not _here():
		return
	var w: Sim = main.sim
	var g := w.m
	if not _started:
		_started = true
		if _fresh:
			_welcome()
		else:
			_up("first_draw")
	if g.phase == Match.Ph.STOP and g.why != "goal" and _t - _quiet_since > 1.2 and not talking() and _t - _calm_try > 2.5:
		_calm_try = _t
		_chat(g)
	if g.phase != Match.Ph.PLAY or w.dead_t > 0.0 or g.fight.on:
		return
	_clock(g)
	_watch_shot(w)
	_watch_ball(w, dt)


## Something to fill a quiet moment: about how the game's going, half the time.
func _chat(g: Match) -> void:
	for k: String in ["chat", "chat_nil", "chat_tied", "chat_close", "chat_big"]:
		if _t - float(_said_at.get(k, -999.0)) < _num("chat_every"):
			return
	var apart := absi(g.score[0] - g.score[1])
	var about := "chat_big" if apart > 2 else "chat_close" if apart == 1 else "" if apart == 2 else "chat_tied" if g.score[0] > 0 else "chat_nil"
	if about == "chat_nil" and g.half == 1 and g.clock > 0.6 * float(g.r.half_minutes) * 60.0:
		about = ""
	_up(about if about != "" and randf() < _num("chat_game") else "chat")


## Somebody hits the boards with the broom on the way to the box: another two minutes.
func smacks(who: int) -> void:
	_up("smack", who)


func _clock(g: Match) -> void:
	if g.half != 2:
		return
	var apart := absi(g.score[0] - g.score[1])
	if g.clock <= 60.0 and _last_minute < 2:
		_last_minute = 2
		_up("one_minute")
	elif g.clock <= _num("late") and _late < 2 and apart < 2:
		_late = 2
		_up("late_tied" if apart == 0 else "late_close")


func _watch_shot(w: Sim) -> void:
	if _shot.is_empty():
		return
	if absf(w.bpos.x) > Rink.GOAL_X + 0.05:
		if w.m.phase == Match.Ph.PLAY and (absf(w.bpos.z) > Rink.GOAL_HALF or w.bpos.y > Rink.GOAL_H):
			_up("wide", int(_shot.by))
		_shot = {}
	elif _t - float(_shot.t) > 2.5:
		_shot = {}


func _watch_ball(w: Sim, dt: float) -> void:
	var c := w.carrier
	# stuck in one end
	var side := int(signf(w.bpos.x)) if absf(w.bpos.x) > 3.0 else 0
	if side != 0 and side == _end:
		_end_t += dt
		if _end_t > _num("pinned") and _had_team >= 0 and w.att(_had_team) == float(side):
			_up("pinned")
			_end_t = _num("pinned") * 0.4
	elif side != 0:
		_end = side
		_end_t = 0.0
	if c < 0:
		_alone = false
		_loose_t = _loose_t + dt if not w.held() and w.pass_for < 0 and w.ballv2().length() < 7.0 and w.bpos.y < 0.6 else 0.0
		if _loose_t > 0.8:
			_loose_t = -4.0
			_up("loose")
		return
	_loose_t = 0.0
	var p := w.runners[c]
	var x := p.pos.x * p.att
	var zone := "own_end" if x < -10.0 else ("middle" if x < 3.0 else "attack")
	if c != _had:
		_alone = false
		var mate := _had_team == p.team and _had >= 0
		if randf() < _num("pass_name") or not mate:
			_up_sound(_name(c, "q", false), 2 if mate else 3, 0.45)
		elif mate:
			_up("pass", c)
		_had = c
		_had_team = p.team
		_zone = zone
	elif zone != _zone:
		_zone = zone
		_up(zone, c, [], _maybe(_name(c, "q", false)))
	elif not talking() and _t - _quiet_since > _num("calm_after") and _t - _calm_try > 2.0:
		_calm_try = _t
		if randf() < 0.7:
			_up(zone, c)
		else:
			_chat(w.m)
	if not _alone and w.m.ps < 0 and x > 2.0 and x < 19.0 and p.vel.x * p.att > 3.0 and absf(p.pos.y) < 9.0 and _nobody_back(w, p):
		_alone = true
		_up("breakaway", c, [], _maybe(_name(c, "g", false)))


func _nobody_back(w: Sim, p: Runner) -> bool:
	var goal := Vector2(Rink.GOAL_X * p.att, 0)
	var far := p.pos.distance_to(goal) + 0.6
	for o: Runner in w.runners:
		if o.team != p.team and not o.out and o.pos.distance_to(goal) < far:
			return false
	return true


# ---------------------------------------------------------------- talking
func _process(dt: float) -> void:
	_t += dt
	if not _heard.is_empty():
		_choose()
	if _t < _until:
		return
	if not _parts.is_empty():
		if _t >= _next_at:
			_play(_parts.pop_front())
		return
	if _pri > 0:                                         # just finished
		_pri = 0
		_quiet_since = _t
	if not _wait.is_empty():
		if _t > float(_wait.till):
			_wait = {}
		elif _t - _quiet_since >= _num("breath") or int(_wait.pri) >= 6:
			var it := _wait
			_wait = {}
			_say(it)


## Of all that came up at once, the most important. It may cut in, wait, or be dropped.
func _choose() -> void:
	var last_five: bool = main.sim.m.clock < 5.6 and main.sim.m.phase == Match.Ph.PLAY      # the crowd counts down: only what really matters
	if last_five:
		_heard = _heard.filter(func(h: Dictionary) -> bool: return int(h.pri) >= 5)
		if _heard.is_empty():
			return
	var it: Dictionary = _heard[0]
	for h in _heard:
		if int(h.pri) > int(it.pri):
			it = h
	_heard.clear()
	if talking():
		if int(it.pri) >= _pri + int(_num("cut")):
			_say(it)
			return
	elif _t - _quiet_since >= _num("breath") or int(it.pri) >= 6:
		_say(it)
		return
	if _wait.is_empty() or int(it.pri) >= int(_wait.pri):
		_wait = it


func _say(it: Dictionary) -> void:
	var parts: Array[Dictionary] = []
	if it.moment == "":
		parts.append({"id": it.id, "gap": 0.0, "pri": int(it.pri)})
	else:
		var id := _line(it.moment, int(it.who))
		if id == "":
			return
		_said_at[it.moment] = _t
		var gap := 0.0
		for f: Array in it.first:
			parts.append({"id": f[0], "gap": 0.0, "pri": int(it.pri)})
			gap = _num("name_gap")
		parts.append({"id": id, "gap": gap, "pri": int(it.pri)})
		for f: Array in it.more:                             # what comes after it matters a bit less
			parts.append({"id": f[0], "gap": f[1], "pri": maxi(int(it.pri) - 2, 1)})
	var cut := _t < _until
	if cut:
		var old := _players[_on]
		var out := create_tween()
		out.tween_property(old, "volume_db", -60.0, _num("fade"))
		out.tween_callback(old.stop)
	_on = 1 - _on
	_players[_on].stop()
	_parts = parts
	if cut and logging and not said.is_empty():
		said.back().cut = true
	_play(_parts.pop_front())


func _play(part: Dictionary) -> void:
	var s := _sound(part.id)
	_pri = part.pri
	_until = _t + s.get_length()
	var p := _players[_on]
	p.stream = s
	p.volume_db = _num("loud")
	p.play()
	_next_at = _until + (float(_parts[0].gap) if not _parts.is_empty() else 0.0)
	if logging:
		said.append({"t": _t, "id": part.id, "secs": s.get_length(), "pri": part.pri, "clock": main.sim.m.clock if main.sim.m else 0.0, "half": main.sim.m.half if main.sim.m else 0})


## What a sound says, for the tests.
static func words(id: String) -> String:
	var at := id.rsplit("_", true, 1)
	if id.begins_with("name_") or id.begins_with("num_"):
		return "[" + at[0] + "]"
	if id.begins_with("score_"):
		return book.scores[id.trim_prefix("score_")]
	if id.begins_with("club_"):
		return "<" + id + ">"
	if at[1] in ["m", "f"]:
		at = at[0].rsplit("_", true, 1)
	return book.moments[at[0]].lines[int(at[1])]
