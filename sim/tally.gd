class_name Tally
extends RefCounted
## Who did what in a game: goals, assists, shots, hits, blocks, penalties and face-offs. Fed once a tick, after the game has moved.

const COUNTS: Array[String] = ["g", "a", "s", "h", "b", "p", "f"]      # goals, assists, shots on net, hits, blocks, penalties, face-offs won

var rows: Array[Dictionary] = [{}, {}]     # for each team: place on the team list -> counts
var last_help: Array[int] = []             # who set up the last goal
var _chain: Array = [[], []]               # the last few to play the ball, newest last
var news: Array = []                       # online: what was counted since the friend was last told
var _touches := -1
var _shots: Array[int] = [0, 0]


func add(team: int, who: int, what: String) -> void:
	if not rows[team].has(who):
		rows[team][who] = {"g": 0, "a": 0, "s": 0, "h": 0, "b": 0, "p": 0, "f": 0}
	rows[team][who][what] += 1
	news.append([team, who, what])


## Online, the friend's side: the host does the counting.
func take(counted: Variant, help: Variant) -> void:
	if not counted is Array or not help is Array:
		return
	for c: Variant in counted:
		if c is Array and c.size() == 3 and c[0] in [0, 1] and c[1] is int and c[2] in COUNTS:
			add(c[0], c[1], c[2])
	last_help.assign(help.filter(func(k: Variant) -> bool: return k is int and k >= 0 and k < 10))
	news = []


func of(team: int, who: int) -> Dictionary:
	return rows[team].get(who, {"g": 0, "a": 0, "s": 0, "h": 0, "b": 0, "p": 0, "f": 0})


func total(team: int, what: String) -> int:
	var n := 0
	for k: int in rows[team]:
		n += rows[team][k][what]
	return n


func watch(w: Sim, events: Array) -> void:
	if w.m == null:
		return
	if w.touches != _touches:
		_touches = w.touches
		if w.last_by >= 0 and w.last_touch != "body":
			var p := w.runners[w.last_by]
			_chain[1 - p.team].clear()
			_chain[p.team].erase(p.who)
			_chain[p.team].append(p.who)
	for team in 2:                             # a shot on net counts for whoever took it
		if w.m.shots[team] > _shots[team]:
			_shots[team] = w.m.shots[team]
			if w.shot_by >= 0 and w.runners[w.shot_by].team == team:
				add(team, w.runners[w.shot_by].who, "s")
	for e: Dictionary in events:
		if e.type == "lineup":
			_chain = [[], []]
		if e.who < 0:
			continue
		var p := w.runners[e.who]
		match e.type:
			"goal":
				add(p.team, p.who, "g")
				last_help.clear()
				var line: Array = _chain[p.team].duplicate()
				line.erase(p.who)
				for k: int in line.slice(-2):
					add(p.team, k, "a")
					last_help.push_front(k)
			"hit": add(p.team, p.who, "h")
			"blocked": add(p.team, p.who, "b")
			"foul_seen", "fight_major": add(p.team, p.who, "p")
			"draw_won": add(p.team, p.who, "f")


## Everyone on a team who did something, best first.
func best(team: int) -> Array:
	var out := rows[team].keys()
	out.sort_custom(func(x: int, y: int) -> bool: return worth(team, x) > worth(team, y) or worth(team, x) == worth(team, y) and x < y)
	return out


func worth(team: int, who: int) -> float:
	var r := of(team, who)
	return r.g * 3.0 + r.a * 2.0 + r.s * 0.3 + r.h * 0.15 + r.b * 0.3 + r.f * 0.05 - r.p * 0.3


## The three stars: [team, who]. who = -1 is the goalie.
func stars(m: Match) -> Array:
	var all := []
	for team in 2:
		for k: int in rows[team]:
			all.append([worth(team, k) + (0.5 if m.score[team] > m.score[1 - team] else 0.0), team, k])
		var faced := m.shots[1 - team]
		if faced >= 8:
			all.append([(faced - m.score[1 - team]) * 0.28 - m.score[1 - team] * 0.9 + (1.0 if m.score[team] > m.score[1 - team] else 0.0), team, -1])
	all.sort_custom(func(x: Array, y: Array) -> bool: return x[0] > y[0])
	return all.slice(0, 3).map(func(x: Array) -> Array: return [x[1], x[2]])
