class_name Highlights
extends RefCounted
## The best plays of a game: keeps a few seconds of tape of every goal, the best saves and the biggest hits, picks the best ones,
## and keeps the ones you ask for in files so they can be watched again. Main plays them (play_reel). Numbers: best_plays in data/goals.json.

const MARK := 0x42504c59                # how one of our files starts
const FORMAT := 1                       # goes up when an old file can't be shown any more
static var num: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/goals.json")).best_plays

const ALL := 6                          # a goal has angles 0 to 5, and this: three of them after each other

var main: Node3D
var clips: Array[Dictionary] = []       # of this game, oldest first
var _picked: Variant = null             # kept highlight -> the angle picked for it
var _open: Array[Dictionary] = []       # happened just now: the rest of the tape is still to come


func _init(from: Node3D) -> void:
	main = from


## Something worth keeping has just happened. kind: goal, save or hit.
func note(kind: String, who: int, power: float) -> void:
	var w: Sim = main.sim
	var g := w.m
	var c := {"kind": kind, "who": who, "on": -1, "power": power, "n": main._taped - main._ago, "tick": w.tick - main._ago, "half": g.half, "clock": g.clock, "score": g.score.duplicate(),
		"x": w.bpos.x, "team": 0, "keeper": 0, "way": randi(), "whos": w.runners.map(func(p: Runner) -> int: return p.who)}
	match kind:
		"goal":
			c.team = 0 if g.att[0] == signf(w.bpos.x) else 1
			if g.won_by in [0, 1]:
				c.team = g.won_by
		"save":                              # who is whoever shot it
			c.team = 1 - w.runners[who].team
			c.x = Rink.GOAL_X * g.att[w.runners[who].team]
			for k in w.goalies.size():
				if w.goalies[k].team == c.team:
					c.keeper = k
		"hit":
			c.team = w.runners[who].team
			var near := 2.5
			for q: Runner in w.runners:
				if q.team != c.team and not q.out and q.pos.distance_to(w.runners[who].pos) < near:
					near = q.pos.distance_to(w.runners[who].pos)
					c.on = q.idx
			if c.on < 0:
				return
	_open.append(c)


## Once a tick, after the tape has grown.
func step() -> void:
	for c: Dictionary in _open.duplicate():
		if main._taped - int(c.n) >= int(float(num.tail) * 60.0):
			_close(c)


## The tape is about to be used for something else: take what there is.
func hurry() -> void:
	for c: Dictionary in _open.duplicate():
		_close(c)


func _close(c: Dictionary) -> void:
	_open.erase(c)
	var since: int = main._taped - int(c.n)
	var tape: Array = main._tape.slice(maxi(main._tape.size() - since - int(float(num.lead) * 60.0), 0))
	if since < 12 or tape.size() - since < 30:
		return
	c.at = tape.size() - since
	c.tape = tape
	c.job = WorkerThreadPool.add_task(_pack.bind(c))          # 11 MB as it is, 0.2 packed
	clips.append(c)
	for kind: String in ["save", "hit"]:                      # goals all stay, of the rest only the best
		var some := clips.filter(func(x: Dictionary) -> bool: return x.kind == kind)
		if some.size() > int(num.most_others):
			some.sort_custom(func(x: Dictionary, y: Dictionary) -> bool: return x.power < y.power)
			_unpacked(some[0])
			clips.erase(some[0])


static func _pack(c: Dictionary) -> void:
	var raw := var_to_bytes(c.tape)
	c.packed = [raw.size(), raw.compress(FileAccess.COMPRESSION_ZSTD)]


## Wait for the packing, and let go of the big one.
static func _unpacked(c: Dictionary) -> void:
	if c.has("job"):
		WorkerThreadPool.wait_for_task_completion(c.job)
		c.erase("job")
		c.erase("tape")


static func tape_of(c: Dictionary) -> Array:
	_unpacked(c)
	var t: Variant = bytes_to_var((c.packed[1] as PackedByteArray).decompress(int(c.packed[0]), FileAccess.COMPRESSION_ZSTD))
	return t if t is Array else []


func clear() -> void:
	for c: Dictionary in clips:
		_unpacked(c)
	clips.clear()
	_open.clear()


# ---------------------------------------------------------------- which ones
## How good it was. Goals first: the ones that tied it, put a team ahead, came late or won it count for more.
func worth(c: Dictionary) -> float:
	var v: float = num.worth[c.kind] + float(c.power) * float(num.power[c.kind])
	var late: bool = int(c.half) >= 2 and float(c.clock) < float(num.late_seconds)
	if c.kind == "goal":
		var gap: int = c.score[c.team] - c.score[1 - int(c.team)]
		if gap == 0 or gap == 1:
			v += num.big_goal
		var g: Match = main.sim.m
		if g.phase == Match.Ph.OVER and g.won_by == c.team and c.score[c.team] == g.score[1 - int(c.team)] + 1:
			v += num.winner
	if late:
		v += num.late
	return v


## The best of this half, or of the whole game, the very best one last.
func pick(whole: bool) -> Array[Dictionary]:
	var all := clips.filter(func(c: Dictionary) -> bool: return whole or c.half == main.sim.m.half)
	all.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return worth(a) > worth(b))
	var out: Array[Dictionary] = []
	var hits := 0
	for c: Dictionary in all:
		if c.kind != "goal" and out.any(func(x: Dictionary) -> bool: return absi(int(x.tick) - int(c.tick)) < int(float(num.apart) * 60.0)):
			continue                              # the same play as a better one
		if c.kind == "hit":
			hits += 1
			if hits > (2 if whole else 1):
				continue
		out.append(c)
		if out.size() >= int(num.game if whole else num.half):
			break
	out.reverse()
	return out


## Every goal, and the others that made the best plays, in the order they happened.
func listed() -> Array[Dictionary]:
	var best := pick(true)
	return clips.filter(func(c: Dictionary) -> bool: return c.kind == "goal" or c in best)


# ---------------------------------------------------------------- words
## [title, name, small line, team, colour] for the strip at the bottom and the lists.
func words(c: Dictionary) -> Dictionary:
	if c.has("words"):
		return c.words
	var g: Match = main.sim.m
	var t: Dictionary = g.teams[c.team]
	var x: Dictionary = main.text.best
	var nm: String = (t.name as String).to_upper()
	if c.kind == "save":
		nm = "#%d  %s" % [int(t.goalie.number), (t.goalie.name as String).to_upper()]
	elif c.who >= 0 and main.sim.runners[c.who].team == c.team:
		var p: Dictionary = t.players[c.whos[c.who]]
		nm = "#%d  %s" % [int(p.number), (p.name as String).to_upper()]
	var left := ceili(c.clock)
	var when := (x.when as String).format({"half": main.text.halves[mini(c.half, 3) - 1], "time": "%d:%02d" % [left / 60, left % 60]})
	var line := "%s     %s     %s %d - %d %s" % [x[c.kind], when, g.teams[0].short, c.score[0], c.score[1], g.teams[1].short]
	c.words = {"name": nm, "line": line}
	return c.words


# ---------------------------------------------------------------- keeping them
func folder() -> String:
	return main.folder() + "/highlights"


## Puts it in a file, with everything needed to show it again in any game. True if that worked.
func keep(c: Dictionary) -> bool:
	if not main.save_settings:
		return false
	_unpacked(c)
	var g: Match = main.sim.m
	var w := words(c)
	DirAccess.make_dir_recursive_absolute(folder())
	var nm := "%d_%d.clip" % [int(Time.get_unix_time_from_system()), int(c.tick)]
	var f := FileAccess.open(folder() + "/" + nm, FileAccess.WRITE)
	if f == null:
		return false
	var date := Time.get_date_string_from_system()
	f.store_32(MARK)
	f.store_var({"v": FORMAT, "name": w.name, "line": w.line, "date": date, "goal": c.kind == "goal", "colour": main._shirts_on()[c.team][0]})
	f.store_var({"clip": c, "home": g.teams[0], "away": g.teams[1], "final": g.score, "place": g.r.place, "rink": g.r.rink, "silly": g.r.get("silly", {}).get("id", "")})
	var ok := f.get_error() == OK
	f.close()
	if ok:
		c.kept = nm
	return ok


## [{file, name, line, date, colour}], newest first.
func kept() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for nm: String in DirAccess.get_files_at(folder()) if DirAccess.dir_exists_absolute(folder()) else PackedStringArray():
		var f := FileAccess.open(folder() + "/" + nm, FileAccess.READ) if nm.ends_with(".clip") else null
		var head: Variant = f.get_var() if f and f.get_32() == MARK else null
		if head is Dictionary and head.get("v") == FORMAT:
			head.file = nm
			if not head.has("goal"):          # kept before 0.43.1
				head.goal = (head.line as String).begins_with(main.text.best.goal + "  ")
			out.append(head)
	out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.file.naturalnocasecmp_to(b.file) > 0)
	return out


## The whole thing, or {} if the file is no good.
func load_kept(nm: String) -> Dictionary:
	var f := FileAccess.open(folder() + "/" + nm.get_file(), FileAccess.READ)
	if f == null or f.get_32() != MARK:
		return {}
	var head: Variant = f.get_var()
	var d: Variant = f.get_var()
	if not head is Dictionary or head.get("v") != FORMAT or not d is Dictionary or not d.has_all(["clip", "home", "away", "final"]):
		return {}
	return d


# ---------------------------------------------------------------- from where
## Which side of the rink it's seen from. Belongs to the play, so it looks the same every time.
static func side_of(c: Dictionary) -> float:
	var side: float = c.get("side", 1.0 if int(c.way) / 100 % 2 == 0 else -1.0)
	return -side if int(c.get("angle", 0)) in [3, 4, 5] else side


## The cameras for a goal, one after the other. 0 is how the game showed it, 1 and 2 the other sets, 3 to 5 the same from across.
static func cameras(c: Dictionary) -> Array:
	var sets: Array = num.goal
	var own := int(c.way) % 100
	if int(c.get("angle", 0)) == ALL:
		var out := []
		for k in sets.size():
			out.append_array(sets[(own + k) % sets.size()])
		return out
	return sets[(own + int(c.get("angle", 0)) % 3) % sets.size()]


func angle_of(nm: String) -> int:
	if _picked == null:
		_picked = main._read("highlights/angles.json")
		if not _picked is Dictionary:
			_picked = {}
	var n: Variant = _picked.get(nm)
	return clampi(int(n), 0, ALL) if n is float or n is int else 0


func next_angle(nm: String) -> void:
	var n := (angle_of(nm) + 1) % (ALL + 1)      # this also reads the file, the first time
	_picked[nm] = n
	if main.save_settings:
		main._write("highlights/angles.json", _picked)


func forget(nm: String) -> void:
	angle_of(nm)
	if _picked.erase(nm) and main.save_settings:
		main._write("highlights/angles.json", _picked)
	DirAccess.remove_absolute(folder() + "/" + nm.get_file())
