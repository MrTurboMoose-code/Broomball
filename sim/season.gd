class_name Season
extends RefCounted
## A season: everyone plays everyone once, then the top four play off for the cup. Only names and numbers, so it saves as a plain file.
## A weekend tournament is the same thing, smaller: two pools of four, then the top two of each cross over (d.pools is there only for those).
## You play your own games. The rest are worked out from how good the teams are. Numbers are in data/season.json.

var d := {}                                 # everything that gets saved
var book: Dictionary = {}                   # name -> team, as they are now
var num: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/season.json"))


## `list` = the teams in it. `mine` = the name of yours.
## `own` = a copy of your team if you made it yourself, so the season survives you changing or deleting it.
static func start(list: Array, mine: String, seed_value: int, own := {}, weekend := false, league_is := "mixed") -> Season:
	var s := Season.new()
	var names := list.map(func(t: Dictionary) -> String: return t.name)
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	for k in range(names.size() - 1, 0, -1):                   # a different order every season
		var j := rng.randi_range(0, k)
		var x: Variant = names[k]; names[k] = names[j]; names[j] = x
	s.d = {"_about": "Your season. Delete this file to start over.", "mine": mine, "teams": names, "seed": seed_value, "rounds": _rounds(names), "round": 0, "results": [], "people": {}, "champion": "", "own": own, "league": league_is}
	if weekend:
		s.d._about = "Your tournament. Delete this file to start over."
		s.d.pools = [names.slice(0, 4), names.slice(4, 8)]
		var a := _rounds(s.d.pools[0])
		var b := _rounds(s.d.pools[1])
		s.d.rounds = range(3).map(func(k: int) -> Array: return a[k] + b[k])
	s.use(list)
	return s


## Everyone against everyone, a round at a time. With an odd number of teams one sits out each round.
static func _rounds(names: Array) -> Array:
	var ring := names.duplicate()
	if ring.size() % 2 == 1:
		ring.append("")
	var out := []
	for r in ring.size() - 1:
		var games := []
		for k in ring.size() / 2:
			var a: String = ring[k]
			var b: String = ring[ring.size() - 1 - k]
			if a != "" and b != "":
				games.append([a, b] if (r + k) % 2 == 0 else [b, a])
		out.append(games)
		ring.insert(1, ring.pop_back())
	return out


## From a saved file. Null if it's broken or one of its teams is gone.
static func from(raw: Variant, list: Array) -> Season:
	if not raw is Dictionary:
		return null
	for k: Array in [["mine", TYPE_STRING], ["teams", TYPE_ARRAY], ["seed", TYPE_FLOAT], ["rounds", TYPE_ARRAY], ["round", TYPE_FLOAT], ["results", TYPE_ARRAY], ["people", TYPE_DICTIONARY], ["champion", TYPE_STRING]]:
		if typeof(raw.get(k[0])) != k[1] and not (k[1] == TYPE_FLOAT and raw.get(k[0]) is int):
			return null
	var s := Season.new()
	s.d = raw.duplicate(true)
	s.d.round = int(raw.round)
	s.d.seed = int(raw.seed)
	if s.d.get("own") is Dictionary and s.d.own.get("name", "") == s.d.mine:
		var kept := Teams.clean_team(s.d.own)
		Teams.finish(kept)
		list = list.filter(func(t: Dictionary) -> bool: return t.name != kept.name) + [kept]
	s.use(list)
	if not s.d.mine in s.d.teams or s.d.teams.size() < 4 or s.d.round < 0 or s.d.round > s.d.rounds.size():
		return null
	for n: Variant in s.d.teams:
		if not n is String or not s.book.has(n):
			return null
	if s.d.has("pools"):
		if not s.d.pools is Array or s.d.pools.size() != 2 or s.d.teams.size() != 8:
			return null
		for p: Variant in s.d.pools:
			if not p is Array or p.size() != 4 or not p.all(func(n: Variant) -> bool: return n in s.d.teams):
				return null
	for r: Variant in s.d.rounds:
		if not r is Array:
			return null
		for g: Variant in r:
			if not g is Array or g.size() != 2 or not g[0] in s.d.teams or not g[1] in s.d.teams:
				return null
	for g: Variant in s.d.results:
		if not g is Array or g.size() != 6 or not g[0] in s.d.teams or not g[1] in s.d.teams:
			return null
	for k: String in s.d.people:
		if not s.d.people[k] is Array or s.d.people[k].size() != 3:
			return null
	return s


func use(list: Array) -> void:
	book.clear()
	for t: Dictionary in list:
		book[t.name] = Teams.of_kind(t, d.get("league", ""))


## Men's, women's or mixed: the next game, or the season. "" = from before you could pick, so that one goes on the way it was.
func league(who := "") -> String:
	if not d.get("league", "") in Teams.KINDS:
		return ""
	if who == "":
		for n: String in d.teams:
			if n != d.mine:
				who = n
	return Teams.together(book[d.mine], book[who])


# ---------------------------------------------------------------- where things are
func normal_rounds() -> int:
	return 3 if weekend() else d.teams.size() - 1 + d.teams.size() % 2


func weekend() -> bool:
	return d.has("pools")


func in_playoffs() -> bool:
	return d.round >= normal_rounds()


func over() -> bool:
	return d.champion != ""


## Who you play next: "" if you sit this round out, or you're finished.
func foe() -> String:
	if over() or d.round >= d.rounds.size():
		return ""
	for g: Array in d.rounds[d.round]:
		if d.mine in g:
			return g[1] if g[0] == d.mine else g[0]
	return ""


## Whose rink the next game is in. A weekend tournament is all in one.
func home_of(who: String) -> String:
	if not weekend() and d.round < d.rounds.size():
		for g: Array in d.rounds[d.round]:
			if who in g:
				return g[0]
	return str(d.seed)


## Still in it?
func alive() -> bool:
	if over():
		return false
	return not in_playoffs() or foe() != ""


## Standings: [name, played, wins, losses, overtime losses, goals for, against, points], best first. For a tournament, one pool at a time.
func table(pool := -1) -> Array:
	var by := {}
	for n: String in (d.teams if pool < 0 else d.pools[pool]):
		by[n] = [n, 0, 0, 0, 0, 0, 0, 0]
	for g: Array in d.results:
		if int(g[5]) > 0:                              # playoff games don't count
			continue
		for k in 2:
			if not by.has(g[k]):
				continue
			var r: Array = by[g[k]]
			var us := int(g[2 + k])
			var them := int(g[3 - k])
			r[1] += 1
			r[5] += us
			r[6] += them
			if us > them:
				r[2] += 1
				r[7] += int(num.win)
			elif g[4]:
				r[4] += 1
				r[7] += int(num.overtime_loss)
			else:
				r[3] += 1
	var out := by.values()
	out.sort_custom(func(x: Array, y: Array) -> bool:
		if x[7] != y[7]: return x[7] > y[7]
		if x[2] != y[2]: return x[2] > y[2]
		if x[5] - x[6] != y[5] - y[6]: return x[5] - x[6] > y[5] - y[6]
		return x[0] < y[0])
	return out


## The scores from the round that was just played.
func last_round() -> Array:
	return d.results.slice(-(d.rounds[d.round - 1] as Array).size()) if d.round > 0 else []


## Top scorers: [name, team, goals, assists, points].
func leaders(most: int) -> Array:
	var out := []
	for k: String in d.people:
		var p: Array = d.people[k]
		out.append([k.get_slice("|", 1), k.get_slice("|", 0), int(p[1]), int(p[2]), int(p[1]) + int(p[2])])
	out.sort_custom(func(x: Array, y: Array) -> bool: return x[4] > y[4] or x[4] == y[4] and (x[2] > y[2] or x[2] == y[2] and x[0] < y[0]))
	return out.slice(0, most)


## Anything wrong with how it ended? For the tests.
func champion_ok() -> String:
	if not d.champion in d.teams: return "nobody won"
	var best := table().slice(0, 4) if not weekend() else table(0).slice(0, 2) + table(1).slice(0, 2)
	if not d.champion in best.map(func(r: Array) -> String: return r[0]): return "the champion wasn't in the playoffs"
	return ""


# ---------------------------------------------------------------- moving on
## Your game is done (tally counts your players and theirs), or you had the round off: everyone else plays too.
func play_round(mine := [], tally: Tally = null, line_up: Array = []) -> void:
	if over() or d.round >= d.rounds.size():
		return
	var stage: int = maxi(d.round - normal_rounds() + 1, 0)          # 0 = season, 1 = semi-finals, 2 = final
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([d.seed, d.round])
	for g: Array in d.rounds[d.round]:
		if d.mine in g and not mine.is_empty():
			var other: String = g[1] if g[0] == d.mine else g[0]
			d.results.append([d.mine, other, mine[0], mine[1], mine[2], stage])
			if tally:
				for team in 2:
					for who: int in tally.rows[team]:
						var c := tally.of(team, who)
						if c.g + c.a > 0:
							_credit(d.mine if team == 0 else other, line_up[team].players[who].name, c.g, c.a)
		else:
			_guess(g[0], g[1], stage, rng)
	d.round += 1
	if d.round == normal_rounds():
		var top := table() if not weekend() else [table(0)[0], table(1)[0], table(0)[1], table(1)[1]]      # first of one pool against second of the other
		d.rounds.append([[top[0][0], top[3][0]], [top[1][0], top[2][0]]])
	elif d.round == normal_rounds() + 1:
		d.rounds.append([[_winner(-2), _winner(-1)]])
	elif d.round == normal_rounds() + 2:
		d.champion = _winner(-1)


## You're out: see how it ends.
func finish() -> void:
	while not over() and foe() == "":
		play_round()


func _winner(k: int) -> String:
	var g: Array = d.results[d.results.size() + k]
	return g[0] if int(g[2]) > int(g[3]) else g[1]


func _credit(team: String, who: String, goals: int, helps: int) -> void:
	var key := team + "|" + who
	var p: Array = d.people.get(key, [0, 0, 0])
	d.people[key] = [int(p[0]) + 1, int(p[1]) + goals, int(p[2]) + helps]


## How good a team is, around 3.
func strength(t: Dictionary) -> float:
	var sum := 0.0
	for p: Dictionary in t.players:
		for k: String in Teams.RATINGS:
			sum += float(p[k])
	return sum / (t.players.size() * Teams.RATINGS.size())


func _guess(a: String, b: String, stage: int, rng: RandomNumberGenerator) -> void:
	var edge := (strength(book[a]) - strength(book[b])) * float(num.edge)
	var ga := _goals(float(num.goals) * exp(edge), rng)
	var gb := _goals(float(num.goals) * exp(-edge), rng)
	var extra := ga == gb
	if extra:
		if rng.randf() < 0.5 + edge * 0.5: ga += 1
		else: gb += 1
	d.results.append([a, b, ga, gb, extra, stage])
	for n: Array in [[a, ga], [b, gb]]:
		var got := {}
		for g: int in n[1]:
			var by := _scorer(book[n[0]], rng, -1, "shot")
			got[by] = got.get(by, Vector2i.ZERO) + Vector2i(1, 0)
			if rng.randf() < float(num.assists):
				var help := _scorer(book[n[0]], rng, by, "control")
				got[help] = got.get(help, Vector2i.ZERO) + Vector2i(0, 1)
		for k: int in got:
			_credit(n[0], book[n[0]].players[k].name, got[k].x, got[k].y)


func _goals(mean: float, rng: RandomNumberGenerator) -> int:
	var n := 0
	var p := rng.randf()
	while p > exp(-mean) and n < 12:
		n += 1
		p *= rng.randf()
	return n


func _scorer(t: Dictionary, rng: RandomNumberGenerator, but: int, by: String) -> int:
	var w := []
	var sum := 0.0
	for k: int in t.players.size():
		var p: Dictionary = t.players[k]
		var x := 0.0 if k == but else pow(float(p[by]), 2.0) * (1.0 if p.get("job", "C") in ["C", "LW", "RW"] else 0.4)
		w.append(x)
		sum += x
	var at := rng.randf() * sum
	for k in w.size():
		at -= w[k]
		if at <= 0.0 and w[k] > 0.0:
			return k
	return 0 if but != 0 else 1
