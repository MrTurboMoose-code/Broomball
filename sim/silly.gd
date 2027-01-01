class_name Silly
extends RefCounted
## The modes behind the secret button on the main menu. What each one changes is in data/silly.json; Match.create does the changing.

static var modes: Array = JSON.parse_string(FileAccess.get_file_as_string("res://data/silly.json")).modes


static func find(id: String) -> Dictionary:
	for m: Dictionary in modes:
		if m.id == id:
			return m
	return {}


## These rules (rules.json, a copy of it) for that mode.
static func rules_for(r: Dictionary, id: String) -> Dictionary:
	var m := find(id)
	if m.is_empty():
		return r
	r.place = m.place
	r.rink = m.ice
	for k: String in m.rules:
		r[k] = m.rules[k]
	r.silly = m
	return r


## What's different in the picture in this game: film, broom, ball.
static func look(w: Sim, what: String, usual: Variant) -> Variant:
	return (w.m.r.get("silly", {}) as Dictionary).get("look", {}).get(what, usual) if w and w.m else usual


static func brain(home: Dictionary, away: Dictionary, seed_value := 1) -> Brain:
	return BrainMini.new(home, away, seed_value) if Rink.small() else Brain.new(home, away, seed_value)
