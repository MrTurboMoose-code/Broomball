class_name Wardrobe
extends RefCounted
## What teams and players look like: fills in anything that wasn't chosen, from data/looks.json.


## stripes, helmet, pants, logo for a team.
static func team(t: Dictionary) -> Dictionary:
	if t.get("look") is Dictionary:
		return t.look
	var l := Figure.looks()
	var id: String = t.get("short", "")
	var shirt := str(t.get("shirt", "#1f5fbf"))
	var trim := str(t.get("trim", "#f2f3f5"))
	var lid: String = {"black": "#17181b", "shirt": shirt, "trim": trim}.get(str(l.helmets.get(id, "white")), "#edeff2")
	var g: Dictionary = l.logos.get(id, {"badge": 0, "sign": 0, "letters": true})
	var ink := trim
	if absf(Color(trim).get_luminance() - Color(shirt).get_luminance()) < 0.2:
		ink = "#f7f7f2" if Color(shirt).get_luminance() < 0.5 else "#0b0d14"
	var more: Dictionary = l.more.get(id, {})
	var out := {"stripes": int(l.stripes.get(id, 0)), "helmet": lid, "pants": more.get("pants", l.pants), "logo": {"badge": g.badge, "sign": g.sign, "letters": g.letters, "a": g.get("a", ink),
		"b": g.get("b", "#0d1018" if Color(ink).get_luminance() > 0.3 else "#f5f5f2"), "c": g.get("c", "#e85a14")}}
	for k: String in ["third", "neck", "hem", "crest_size", "crest_up"]:
		if more.has(k):
			out[k] = more[k]
	for k: String in ["over", "under"]:
		if g.has(k):
			out.logo[k] = g[k]
	return out


## Every colour a player's gear needs. What they didn't pick goes by their number.
static func gear(p: Dictionary, shirt: Color, trim: Color, lid: Color) -> Dictionary:
	var l := Figure.looks()
	var g: Dictionary = p.get("gear", {})
	var n := int(p.get("number", 0))
	var bright := trim if trim.get_luminance() > 0.12 else shirt
	var shaft: String = g.get("shaft", "aluminum")
	var bare: Array = l.shafts[shaft]
	var shoes: Array = l.shoe_sets[(n * 7 + str(p.get("name", "")).length()) % (l.shoe_sets as Array).size()]
	var real: Dictionary = Teams.gear().shoes.get(g.get("shoes", "gripper"), {})      # the colours that model comes in
	var pick := func(key: String, other: Variant) -> Color:
		return Color(g[key] as String) if g.has(key) else (other if other is Color else Color(other as String))
	return {"head": g.get("head", "teardrop"), "shaft": shaft, "shoes": g.get("shoes", "gripper"), "face": g.get("face", "visor"),
		"head_c": pick.call("head_c", l.heads[n % (l.heads as Array).size()]), "shaft_c": pick.call("shaft_c", bare[n % bare.size()]), "tape_c": pick.call("tape_c", "#e4e4de" if n % 4 < 2 else "#0c0c0e"),
		"band": shirt if shaft != "wood" else bright, "shoe_c": pick.call("shoe_c", shoes[0]), "trim_c": pick.call("trim_c", bright if shoes[1] == "team" else Color((real.get("trim", "#9a9ea5") if shoes[1] == "own" else shoes[1]) as String)), "sole_c": pick.call("sole_c", real.get("sole", shoes[2])),
		"lid_c": pick.call("lid_c", lid)}


## How a goalie's mask is painted, as a number for the shader.
static func mask(p: Dictionary, short: String) -> int:
	var l := Figure.looks()
	var wild: Array = l.mask_wild
	var own: String = (p.get("gear", {}) as Dictionary).get("mask", l.masks.get(short, wild[int(p.get("number", 0)) % wild.size()]))
	return maxi((l.mask_kinds as Array).find(own), 0)


## Everything about a team written out, ready to send to a friend.
static func full(t: Dictionary) -> Dictionary:
	var out := t.duplicate(true)
	out.look = team(t)
	for p: Dictionary in out.players + [out.goalie]:
		p.erase("miss")
		p.erase("does")
	return out
