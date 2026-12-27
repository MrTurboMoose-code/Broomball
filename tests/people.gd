extends SceneTree
## Up to ten people in one game: nobody shares a player, nobody is on the wrong team, and nobody watches while there's a player free.
## godot --headless --path . -s tests/people.gd [-- set=0]      set = only one of the five ways of sharing people out, so they can run side by side
const SETS := [[0, 1, 0], [0, 1, 0, 1, 0], [0, 0, 0, 0, 0], [0, 1, 1, 1, 1, 1], [0, 0, 0, 0, 0, 1, 1, 1, 1, 1]]
var bad := 0
var teams := Teams.load_all()


func check(what: String, ok: bool, more := "") -> void:
	print("%s  %s  %s" % ["ok  " if ok else "FAIL", what, more]); bad += int(not ok)


func game(humans: Array, seed_value: int) -> Sim:
	var r := Match.load_rules(); r.real_minutes_per_half = 1.0
	var w := Match.create(Sim.load_balance(), r, teams[seed_value % 8], teams[(seed_value + 3) % 8], seed_value * 77)
	w.human_team.assign(humans); w.ctrl = []
	w.m._setup_draw(w, Vector2.ZERO)
	return w


func _init() -> void:
	var skills: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/ai.json"))
	var hard: Dictionary = skills.hard if skills.has("hard") else skills.skills.hard
	var only := -1
	for a in OS.get_cmdline_user_args():
		if a.begins_with("set="): only = int(a.get_slice("=", 1))
	for set_up: Array in SETS if only < 0 else [SETS[only]]:
		var rng := RandomNumberGenerator.new(); rng.seed = 5 + set_up.size()
		var twice := 0; var wrong := 0; var idle := 0; var watched := 0; var goals := 0; var biggest := 0; var off := 0
		var took := {}                                  # who took how many face-offs
		for n in 3:
			var w := game(set_up, 11 + n + set_up.size())
			var brain := Brain.new(hard, hard, n); brain.everyone = true
			var copy := game(set_up, 11 + n + set_up.size())
			var gone := -1
			for k in 9000:
				var ai: Array[SimInput] = brain.think(w)
				var hands := []
				for h in set_up.size():
					var i: SimInput = ai[w.ctrl_of(h)].copy() if w.ctrl_of(h) >= 0 else SimInput.new()
					if rng.randf() < 0.01: i.swap = true
					if rng.randf() < 0.002: i.change = true
					if rng.randf() < 0.001: i.pull = true
					if rng.randf() < 0.004: i.kick = true
					hands.append(i)
				if k % 1500 == 700 and w.m.live():        # penalties, two in a row on one team
					var who := rng.randi() % 10
					w.m.foul(w, w.runners[who], "tripping", w.runners[(who + 5) % 10])
				if k == 3100 and n == 2 and set_up.size() > 2: gone = 1; w.drop_person(1)
				w.step(hands, ai)
				for e in w.events:
					if e.type == "goal": goals += 1
					if e.type == "drop":
						for t in 2:
							var c := w.m.centre(w, t); var h := w.ctrl.find(c.idx)
							if h >= 0: took[h] = took.get(h, 0) + 1
							elif t in w.human_team and set_up.count(t) > 0 and w.m.ps < 0 and not (gone >= 0 and k < 3400): wrong += 1      # (their centre just left: the computer has that one)
				if w.m.ps >= 0 or w.m.phase == Match.Ph.OVER: continue
				var free := [0, 0]
				for p: Runner in w.runners:
					if not p.out and not w.person(p.idx): free[p.team] += 1
				for h in set_up.size():
					var at := w.ctrl_of(h)
					if h == gone:
						off += int(at >= 0); continue
					if at < 0 or w.runners[at].out:
						watched += 1
						if free[set_up[h]] > 0: idle += 1
					elif w.runners[at].team != set_up[h]: wrong += 1
					if at >= 0 and w.ctrl.count(at) > 1: twice += 1
				if k % 50 == 0:                            # over the line and back
					var b := StreamPeerBuffer.new(); Pack.put_game(b, w); biggest = maxi(biggest, b.data_array.size() + 1 + 36 + 1)
					b.seek(0); Pack.take_game(b, copy)
					if copy.ctrl != w.ctrl or copy.human_team != w.human_team: wrong += 1; print("packed wrong ", w.ctrl, copy.ctrl)
		var nm := "%d against %d" % [set_up.count(0), set_up.count(1)]
		check(nm + ": never two on one player", twice == 0, str(twice))
		check(nm + ": always on their own team, and a person takes the face-offs", wrong == 0, str(wrong))
		check(nm + ": nobody watches while somebody is free", idle <= 30, "%d ticks of %d watching" % [idle, watched])
		check(nm + ": who left stays gone", off == 0)
		check(nm + ": it fits in one packet", biggest < 1200, "%d bytes" % biggest)
		var turns: Array = range(set_up.size()).filter(func(h: int) -> bool: return set_up.count(set_up[h]) >= 3).map(func(h: int) -> int: return took.get(h, 0))
		if not turns.is_empty(): check(nm + ": they take turns at face-offs", turns.min() > 0, str(turns))
		print("      %d goals in 3 games" % goals)
	print("PEOPLE: %s" % ("ALL PASSED" if bad == 0 else "%d FAILED" % bad))
	quit(mini(bad, 1))
