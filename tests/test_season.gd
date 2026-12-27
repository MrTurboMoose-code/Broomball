extends SceneTree
## Seasons, playoffs, saving, and counting who did what. godot --headless --path . -s tests/test_season.gd
var fails := 0


func check(what: String, ok: bool, more := "") -> void:
	if not ok: fails += 1
	print("%s  %s%s" % ["ok  " if ok else "FAIL", what, "" if more == "" else "   (" + more + ")"])


func _init() -> void:
	var teams := Teams.load_all().slice(0, 8)      # a league of eight, as in the game
	var nine := teams.duplicate(); var own: Dictionary = teams[0].duplicate(true); own.name = "My Own Team"; nine.append(own)
	var args := OS.get_cmdline_user_args(); var some := func(part: String) -> bool: return args.is_empty() or "part=" + part in args      # part=a seasons, part=b tournaments, part=c a real game (c0, c1, c2 one each)
	var champs := {}; var goals := 0; var games := 0; var bad := ""; var mine_in := 0; var extra := 0
	if some.call("a"):
		for list: Array in [teams, nine]:
			var s := Season.start(list, list[-1].name, 11)
			var met := {}; var often := {}
			for r: Array in s.d.rounds:
				var seen := {}
				for g: Array in r:
					var k := [g[0], g[1]]; k.sort(); met[k] = met.get(k, 0) + 1
					for n: String in g: seen[n] = seen.get(n, 0) + 1; often[n] = often.get(n, 0) + 1
				if seen.values().max() > 1: met["twice"] = 9
			check("%d teams: everyone plays everyone once" % list.size(), met.size() == list.size() * (list.size() - 1) / 2 and met.values().max() == 1)
		for sd in 200:
			var s := Season.start(nine if sd % 2 else teams, nine[8 if sd % 2 else sd % 8].name, sd)
			var steps := 0
			while not s.over() and steps < 30:
				steps += 1
				if s.foe() == "":
					if s.in_playoffs(): s.finish()
					else: s.play_round()
				else: s.play_round([sd % 4, 2 if sd % 4 != 2 else 1, false])
				var back := Season.from(JSON.parse_string(JSON.stringify(s.d)), nine)      # saved and loaded after every step
				if back == null: bad = "did not load again"; break
				s = back
			if s.champion_ok() != "": bad = s.champion_ok()
			champs[s.d.champion] = champs.get(s.d.champion, 0) + 1
			for g: Array in s.d.results:
				games += 1; goals += int(g[2]) + int(g[3]); extra += int(g[4])
				if int(g[2]) == int(g[3]): bad = "a tie"
			var t := s.table()
			for r: Array in t:
				if r[1] != s.d.teams.size() - 1: bad = "%s played %d" % [r[0], r[1]]
				if r[2] + r[3] + r[4] != r[1]: bad = "wins and losses don't add up"
			if t.slice(0, 4).any(func(r: Array) -> bool: return r[0] == s.d.mine): mine_in += 1
		check("200 seasons all end with a champion", bad == "", bad)
		print("      goals a game %.1f   overtime %d%%   your team in the playoffs %d%%   champions %s" % [float(goals) / games, extra * 100 / games, mine_in / 2, champs])
		check("different teams win", champs.size() >= 6)
	if some.call("b"):
		bad = ""; champs = {}
		for sd in 200:                                     # weekend tournaments
			var s := Season.start(teams, teams[sd % 8].name, sd, {}, true); var steps := 0; var played := 0
			while not s.over() and steps < 12:
				steps += 1
				if s.foe() == "":
					if not s.in_playoffs(): bad = "a round off in the pools"
					s.finish()
				else: s.play_round([sd % 4, 2 if sd % 4 != 2 else 1, false]); played += 1
				var back := Season.from(JSON.parse_string(JSON.stringify(s.d)), teams)
				if back == null or not back.weekend(): bad = "did not load again"; break
				s = back
			if s.champion_ok() != "": bad = s.champion_ok()
			if played < 3 or played > 5 or s.d.results.size() != 15: bad = "%d games for you, %d in all" % [played, s.d.results.size()]
			for k in 2:
				for r: Array in s.table(k):
					if r[1] != 3: bad = "%s played %d" % [r[0], r[1]]
			for g: Array in s.d.rounds[3]: if (g[0] in s.d.pools[0]) == (g[1] in s.d.pools[0]): bad = "a semi-final inside one pool"
			champs[s.d.champion] = champs.get(s.d.champion, 0) + 1
		check("200 tournaments: three pool games each, then crossover semi-finals and a final", bad == "" and champs.size() >= 6, bad)
		for raw: Variant in [null, 5, {}, {"mine": 3}, {"mine": "x", "teams": ["x"], "seed": 1.0, "rounds": [], "round": 0.0, "results": [], "people": {}, "champion": ""}]:
			check("a broken file is ignored", Season.from(raw, teams) == null)
		var s2 := Season.start(nine, "My Own Team", 3)
		check("a season with a deleted team isn't loaded", Season.from(s2.d, teams) == null)
	if some.call("c") or some.call("c0") or some.call("c1") or some.call("c2"):
		var sk := Brain.load_skills(); var sum := 0; var helped := 0; var wrong := ""
		for sd in 3:
			if not some.call("c") and not some.call("c%d" % sd): continue
			var r := Match.load_rules(); r.real_minutes_per_half = 2
			var w := Match.create(Sim.load_balance(), r, teams[sd], teams[sd + 1], sd + 1); w.human_team = []; w.ctrl0 = -1
			var b := Brain.new(sk.medium, sk.medium, sd); var t := Tally.new(); var lone := [0, 0]
			while w.m.phase != Match.Ph.OVER and w.tick < 60 * 700:
				w.step([], b.think(w)); t.watch(w, w.events)
				for e in w.events: if e.type == "goal" and e.who < 0: lone[0] += 1
			for team in 2:
				if t.total(team, "g") + lone[0] < w.m.score[team] or t.total(team, "g") > w.m.score[team]: wrong = "goals %d but score %d" % [t.total(team, "g"), w.m.score[team]]
				if t.total(team, "s") > w.m.shots[team] or t.total(team, "s") < w.m.shots[team] - 3: wrong = "shots %d but %d" % [t.total(team, "s"), w.m.shots[team]]
				if t.total(team, "h") != w.m.hits[team]: wrong = "hits %d but %d" % [t.total(team, "h"), w.m.hits[team]]
				sum += t.total(team, "g"); helped += t.total(team, "a")
			print("      %d-%d  stars %s" % [w.m.score[0], w.m.score[1], t.stars(w.m)])
		check("goals, shots and hits add up to the scoreboard", wrong == "", wrong if wrong != "" else "%d goals, %d assists" % [sum, helped])
	print("SEASON: ", "ALL PASSED" if fails == 0 else "%d FAILED" % fails)
	quit(int(fails > 0))
