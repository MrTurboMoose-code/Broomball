class_name Teams
extends RefCounted
## Loads the team list, and tidies up teams and players people have made (their own, or a friend's sent over the internet).
## Fills in what the game needs to play: shooter type, and what each player's broom and shoes do for them.

const RATINGS := ["speed", "control", "shot", "aim", "defend", "check"]
const JOBS := ["C", "LW", "RW", "LD", "RD"]
const GEAR := ["head", "shaft", "shoes", "face"]

static var _masks: Array = []
static var _gear := {}
static var _shooters := {}


static func gear() -> Dictionary:
	if _gear.is_empty():
		_gear = JSON.parse_string(FileAccess.get_file_as_string("res://data/gear.json"))
	return _gear


## The designs a goalie's mask can have.
static func masks() -> Array:
	if _masks.is_empty():
		_masks = JSON.parse_string(FileAccess.get_file_as_string("res://data/looks.json")).mask_kinds
	return _masks


static func shooters() -> Dictionary:
	if _shooters.is_empty():
		_shooters = JSON.parse_string(FileAccess.get_file_as_string("res://data/shooters.json"))
	return _shooters


## One that's there. Players made before 0.42.0 can have one that's gone: they get the nearest.
static func shooter_id(v: Variant) -> String:
	var all := shooters()
	var id: String = all._was.get(v, v) if v is String else "steady"
	return id if all.has(id) and not id.begins_with("_") else "steady"


static func load_all() -> Array:
	var raw: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/teams.json"))
	for t: Dictionary in raw.teams:
		for k: String in ["men", "women"]:
			if not t.has(k):
				continue
			var all: Array = t[k]
			for p: Dictionary in all:
				p.body = "m" if k == "men" else "f"
			t[k] = {"players": all.slice(0, 10), "goalie": all[10]}
			finish(t[k])
		var from := func(at: int) -> Dictionary: return t["men" if (t.mixed as String)[at] == "M" else "women"]
		t.players = range(10).map(func(at: int) -> Dictionary: return from.call(at).players[at])
		t.goalie = from.call(10).goalie
	return raw.teams


# ---------------------------------------------------------------- men's, women's and mixed
const KINDS: Array[String] = ["men", "women", "mixed"]
static var _women := []

## The club's men's, women's or mixed team. A team somebody made has only the one, and so do a few clubs (only).
static func of_kind(t: Dictionary, kind: String) -> Dictionary:
	if not t.has("women"):
		return t
	kind = t.get("only", kind)
	var out := t.duplicate()
	for k: String in KINDS:
		out.erase(k)
	return out.merged(t[kind], true) if kind in ["men", "women"] else out


## Is this team in that division? A team somebody made says which one it's for; without that it's in all of them (playtest, R42).
static func fits(t: Dictionary, division: String) -> bool:
	return str(t.get("only", "")) in ["", division]


## What a team is, by who's on it. Goalies don't count: you can't see who's in there.
static func kind(t: Dictionary) -> String:
	var women: int = t.players.filter(func(p: Dictionary) -> bool: return body(p) == "f").size()
	return "men" if women == 0 else "women" if women == t.players.size() else "mixed"


## What a game between these two is.
static func together(a: Dictionary, b: Dictionary) -> String:
	return kind(a) if kind(a) == kind(b) else "mixed"


static func body(p: Dictionary) -> String:
	return p.body if p.has("body") else body_by_name(p.get("name", ""))


static func body_by_name(whole: String) -> String:
	if _women.is_empty():
		_women = JSON.parse_string(FileAccess.get_file_as_string("res://data/looks.json")).women
	return "f" if whole.get_slice(" ", 0) in _women else "m"


## Body mass index over or under what's usual. Same for the picture and for how much net a goalie fills.
static func over_usual(p: Dictionary, usual := 26.0) -> float:
	return float(p.weight) / pow(float(p.height) / 100.0, 2.0) - usual if p.has("weight") and p.has("height") else 0.0


## How much bigger or smaller round than usual for their height, in metres.
static func roundness(p: Dictionary, usual := 26.0) -> float:
	return clampf(over_usual(p, usual) * 0.0062, -0.024, 0.060)


## "5' 11"   190 lb"
static func size_words(p: Dictionary, words: Dictionary) -> String:
	var inches := roundi(float(p.get("height", gear().size.height)) / 2.54)
	var tall := (words.feet as String).format({"ft": inches / 12, "in": inches % 12})
	return tall + "   " + (words.pounds as String).format({"n": roundi(float(p.get("weight", gear().size.weight)) / 0.4536)})


static func finish(t: Dictionary) -> void:
	for p: Dictionary in t.players:
		finish_player(p)
	finish_player(t.goalie)


static func finish_player(p: Dictionary) -> void:
	p.miss = shooters()[shooter_id(p.get("shooter"))]
	if not p.get("gear") is Dictionary:
		p.gear = {}
	var h := absi(("%s%d" % [p.name, int(p.number)]).hash())
	var does := {}
	for k: String in GEAR:
		if not gear()[k].has(p.gear.get(k, "")):
			p.gear[k] = _usual(k, h)
		h = h / 97 + 13
		for d: String in gear()[k][p.gear[k]].get("does", {}):
			does[d] = does.get(d, 1.0) * float(gear()[k][p.gear[k]].does[d])
	var z: Dictionary = gear().size
	if not p.has("shoots"):                          # nobody said: always the same answer for the same person
		p.shoots = "L" if absi(("%s%d" % [p.name, int(p.number)]).hash()) % 100 < 60 else "R"
	for k: String in ["height", "weight"]:
		if not p.has(k):
			p[k] = int(z[k])
		for d: String in z["by_" + k]:
			does[d] = does.get(d, 1.0) * pow(float(p[k]) / float(z[k]), float(z["by_" + k][d]))
	p.does = does


## What someone who hasn't chosen wears: always the same for the same person, spread out by the "share" numbers.
static func _usual(kind: String, h: int) -> String:
	var all := 0
	for id: String in gear()[kind]:
		all += int(gear()[kind][id].share)
	var at := h % all
	for id: String in gear()[kind]:
		at -= int(gear()[kind][id].share)
		if at < 0:
			return id
	return gear()[kind].keys()[0]


const NAME_MOST := 40
const SMALL_WORDS := ["van", "von", "der", "den", "de", "du", "del", "della", "di", "da", "dos", "la", "le", "st", "st.", "ste", "ste.", "mac", "mc", "ter", "ten", "el", "al", "bin"]

## What goes on the back of the jersey: the last name, with its small words (Van der Berg, St. Germain).
static func last_name(whole: String) -> String:
	var w := whole.split(" ", false)
	if w.is_empty():
		return ""
	var from := w.size() - 1
	while from > 1 and w[from - 1].to_lower() in SMALL_WORDS:
		from -= 1
	return " ".join(w.slice(from))


# ---------------------------------------------------------------- made by people: check everything
static func _word(v: Variant, most: int, other: String) -> String:
	var s := (v as String).strip_edges().strip_escapes().left(most) if v is String else ""
	return s if s != "" else other


static func _num(v: Variant, lo: float, hi: float, other: float) -> float:
	return clampf(float(v), lo, hi) if (v is float or v is int) and is_finite(float(v)) else other


static func _colour(v: Variant, other: String) -> String:
	return "#" + Color(v as String).to_html(false) if v is String and Color.html_is_valid(v) else other


static func clean_player(raw: Variant, job := "C") -> Dictionary:
	var d: Dictionary = raw if raw is Dictionary else {}
	var p := {"name": _word(d.get("name"), NAME_MOST, "Player"), "number": int(_num(d.get("number"), 0, 99, 10)), "job": d.job if d.get("job") in JOBS else job,
		"swing": "golf" if d.get("swing") is String and d.swing == "golf" else "drive", "shooter": shooter_id(d.get("shooter"))}
	for k: String in RATINGS:
		p[k] = snappedf(_num(d.get(k), 1.0, 5.0, 3.0), 0.1)
	var g: Dictionary = d.gear if d.get("gear") is Dictionary else {}
	p.gear = {}
	for k: String in GEAR:
		if g.get(k) is String and gear()[k].has(g[k]):
			p.gear[k] = g[k]
	if g.get("mask") is String and masks().has(g.mask):
		p.gear.mask = g.mask
	for k: String in ["head_c", "shaft_c", "tape_c", "shoe_c", "trim_c", "sole_c", "lid_c"]:
		if g.has(k):
			p.gear[k] = _colour(g[k], "#202226")
	if d.get("body") is String and d.body in ["m", "f"]:
		p.body = d.body
	if d.get("shoots") is String and d.shoots in ["L", "R"]:
		p.shoots = d.shoots
	var z: Dictionary = gear().size
	if d.has("height"):
		p.height = int(_num(d.height, z.shortest, z.tallest, z.height))
	if d.has("weight"):
		p.weight = int(_num(d.weight, z.lightest, z.heaviest, z.weight))
	for k: String in ["skin", "hair"]:
		if d.has(k):
			p[k] = int(_num(d[k], 0, 9, 0))
	var photo := _photo(d.get("photo"))
	if not photo.is_empty():
		p.photo = photo
	if d.get("team") is String:
		p.team = (d.team as String).left(28)
	finish_player(p)
	return p


## A face from a photo (view/photo_face.gd). Only passed along here; whether it's really a small picture is checked before it's opened.
static func _photo(raw: Variant) -> Dictionary:
	var d: Dictionary = raw if raw is Dictionary else {}
	var pic: String = _pic(d).get("pic", "")
	return {"pic": pic, "tone": _colour(d.get("tone"), "#c89680"), "hair": _colour(d.get("hair"), "#33251c"), "long": _num(d.get("long"), -0.6, 1.0, 0.0), "square": _num(d.get("square"), -0.6, 1.2, 0.3), "eyes": "blue" if d.get("eyes") is String and d.eyes == "blue" else "brown"} if pic != "" else {}


## The same people without their photos: those stay on this PC or phone.
static func without_photos(x: Dictionary) -> Dictionary:
	var out := x.duplicate(true)
	out.erase("photo")
	for p: Dictionary in out.get("players", []) + ([out.goalie] if out.get("goalie") is Dictionary else []):
		p.erase("photo")
	return out


const PIC_MOST := 60000                 # letters: a logo made from a picture, as text

## A picture logo, if there is one: only the right kind of letters, and not too many.
static func _pic(g: Dictionary) -> Dictionary:
	var p: String = g.pic if g.get("pic") is String else ""
	if p == "" or p.length() > PIC_MOST:
		return {}
	var kind := RegEx.create_from_string("^[A-Za-z0-9+/]+={0,2}$")
	return {"pic": p, "cut": int(_num(g.get("cut"), 0, 2, 0))} if kind.search(p) else {}


static func clean_team(raw: Variant) -> Dictionary:
	var d: Dictionary = raw if raw is Dictionary else {}
	var t := {"name": _word(d.get("name"), 26, "New Team"), "short": _word(d.get("short"), 3, "NEW").to_upper(), "shirt": _colour(d.get("shirt"), "#1f5fbf"),
		"trim": _colour(d.get("trim"), "#f2f3f5"), "style": _word(d.get("style"), 22, "custom"), "made": true,
		"defence": d.defence if d.get("defence") is String and d.defence in Match.DEFENCES else "mixed"}
	var l: Dictionary = d.look if d.get("look") is Dictionary else {}
	var g: Dictionary = l.logo if l.get("logo") is Dictionary else {}
	t.look = {"stripes": int(_num(l.get("stripes"), 0, 19, 0)), "helmet": _colour(l.get("helmet"), "#eceef1"), "pants": _colour(l.get("pants"), "#0b0d12"),
		"logo": {"badge": int(_num(g.get("badge"), 0, 7, 0)), "sign": int(_num(g.get("sign"), 0, 27, 0)), "letters": g.get("letters", true) == true,
			"a": _colour(g.get("a"), t.trim), "b": _colour(g.get("b"), "#0b0d12"), "c": _colour(g.get("c"), "#e85a14")}}
	t.look.logo.merge(_pic(g))
	for k: String in ["third", "neck"]:
		if l.get(k) is String:
			t.look[k] = _colour(l[k], t.trim)
	if g.get("under") is String and g.under != "":         # the letters across some chests
		t.look.logo.under = _word(g.under, 12, "").to_upper()
	if l.has("crest_size"):                                # a real club's crest has its own size and height
		t.look.crest_size = _num(l.crest_size, 0.5, 1.0, 1.0)
		t.look.crest_up = _num(l.get("crest_up"), -0.15, 0.03, 0.03)
	if l.get("hem") is String and l.hem == "mcc_hem":
		t.look.hem = "mcc_hem"
	if d.get("only") is String and d.only in KINDS:
		t.only = d.only
	t.players = []
	var list: Array = d.players if d.get("players") is Array else []
	for k in 10:
		t.players.append(clean_player(list[k] if k < list.size() else null, JOBS[k % 5]))
		t.players[k].job = JOBS[k % 5]
	t.goalie = clean_player(d.get("goalie"), "G")
	return t


static func total(p: Dictionary) -> float:
	var all := 0.0
	for k: String in RATINGS:
		all += float(p[k])
	return all


## Nobody gets more rating points than the rules allow, whatever their file says.
static func fair(p: Dictionary, budget: float) -> void:
	var over := total(p) - RATINGS.size()
	if over > budget - RATINGS.size():
		for k: String in RATINGS:
			p[k] = floorf((1.0 + (float(p[k]) - 1.0) * (budget - RATINGS.size()) / over) * 10.0 + 0.001) / 10.0


## Someone new. `rule` is data/creator.json, `names` is {m, f, last}, line is 0 or 1, body is m, f or either.
static func random_player(rule: Dictionary, names: Dictionary, job: String, line: int, body_is := "") -> Dictionary:
	var r: Dictionary = rule.random
	if body_is == "":
		body_is = "f" if randf() < 0.4 else "m"
	var p := {"name": "%s %s" % [names[body_is].pick_random(), names.last.pick_random()], "number": randi_range(2, 98), "job": job, "swing": "golf" if randf() < 0.33 else "drive",
		"shooter": ["steady", "steady", "medium", "medium", "hard", "wild"].pick_random(), "body": body_is, "skin": randi() % 4, "hair": randi() % 5, "shoots": "L" if randf() < 0.6 else "R"}
	p.height = roundi((178.0 if p.body == "m" else 166.0) + randf_range(-9.0, 9.0) + (3.0 if job in ["LD", "RD"] else 0.0))
	p.weight = roundi((82.0 if p.body == "m" else 67.0) * pow(p.height / (178.0 if p.body == "m" else 166.0), 2.0) * [randf_range(0.78, 0.88), randf_range(0.92, 1.06), randf_range(0.92, 1.06), randf_range(1.12, 1.24), randf_range(1.3, 1.48)].pick_random())
	if job == "G":                                 # big ones who fill the net, and now and then a skinny quick one
		p.weight = roundi((26.0 if p.body == "m" else 23.8) * pow(p.height / 100.0, 2.0) * (randf_range(0.76, 0.84) if randf() < 0.3 else randf_range(1.14, 1.40)))
	for k: String in RATINGS:
		p[k] = float(r.base if line == 0 else r.second_line) + float((r[job] as Dictionary).get(k, 0.0)) + randf_range(-r.spread, r.spread)
	p = clean_player(p, job)
	fair(p, rule.budget)
	return p


static func random_team(rule: Dictionary, names: Dictionary, called: String, kind_is := "mixed") -> Dictionary:
	var pick := func() -> String: return (rule.colours as Array).pick_random()
	var t := {"name": called, "short": called.left(3), "shirt": pick.call(), "trim": pick.call(), "players": []}
	while absf(Color(t.trim as String).get_luminance() - Color(t.shirt as String).get_luminance()) < 0.25:
		t.trim = pick.call()
	t.look = {"stripes": randi() % int(rule.stripes), "helmet": ["#f4f4f0", "#0f1014", t.shirt, t.trim].pick_random(), "pants": "#0f1014",
		"logo": {"badge": randi() % (int(rule.badges) - 1), "sign": randi() % int(rule.signs), "letters": false, "a": "#f4f4f0", "b": "#0f1014", "c": t.trim if Color(t.trim as String).get_luminance() > 0.12 else "#f08a1a"}}
	var used := []
	var bodies := range(11).map(func(k: int) -> String: return "m" if kind_is == "men" or kind_is == "mixed" and k % 2 == 0 else "f")      # mixed: six and five
	if kind_is == "mixed":
		bodies.shuffle()
	for k in 11:
		var p := random_player(rule, names, JOBS[k % 5] if k < 10 else "G", 0 if k < 5 else 1, bodies[k])
		while p.number in used:
			p.number = randi_range(2, 98)
		used.append(p.number)
		if k < 10:
			t.players.append(p)
		else:
			t.goalie = p
	return clean_team(t)


## In a list, with whose it is if it came from a friend.
static func called(t: Dictionary) -> String:
	return "%s (%s)" % [t.name, t.from] if t.has("from") else t.name


## The team with people's own players put in: each takes the first free spot for their position, first line first.
## If a teammate already has the number, the teammate changes.
static func with(t: Dictionary, own: Array) -> Dictionary:
	var out := t.duplicate(true)
	var taken := []
	var nums := []
	for p: Dictionary in own:
		var at := JOBS.find(p.job)
		if at >= 0 and at in taken:
			at += 5
		if at < 0 or at in taken:
			continue
		taken.append(at)
		out.players[at] = p.duplicate(true)
		nums.append(int(p.number))
	for k in 11:
		var q: Dictionary = out.players[k] if k < 10 else out.goalie
		if k in taken:
			continue
		while int(q.number) in nums:
			q.number = int(q.number) % 98 + 1
		nums.append(int(q.number))
	finish(out)
	return out
