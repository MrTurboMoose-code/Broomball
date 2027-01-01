class_name Pack
extends RefCounted
## Squeezes the game's state into a few hundred bytes and back, using the STATE lists in the sim files.

## Words that get sent as a number. Add new ones at the end.
const WORDS: Array[String] = ["", "wrist", "half", "full", "golf", "pass", "flip", "kick", "knee", "broom", "hand", "body", "goalie",
	"offside", "icing", "frozen", "hand_pass", "high_broom", "no_goal_kick", "no_goal_crease", "out", "tripping", "interference", "from_behind",
	"boarding", "roughing", "goal", "centre", "draw", "over", "half_time", "overtime", "final", "ball_broke", "shot", "shot_over", "hurt", "roof",
	"mixed", "man", "house", "goalie_hit", "ref_hit", "fight", "fighting", "delay_out", "delay_ice", "delay_hold", "net_off"]


static func put(b: StreamPeerBuffer, o: Object, list: Dictionary) -> void:
	var bits := 0                          # yes or no for each "b", and whether each "z" is anything but nothing
	var n := 0
	for k: String in list:
		if list[k] in ["b", "z"]:
			bits |= int(o.get(k) != 0.0 if list[k] == "z" else o.get(k)) << n
			n += 1
	if n > 32:
		b.put_u32(bits & 0xffffffff)
		b.put_u16(bits >> 32)
	elif n > 16:
		b.put_u32(bits)
	elif n > 0:
		b.put_u16(bits)
	for k: String in list:
		var v: Variant = o.get(k)
		match list[k]:
			"z":
				if v != 0.0:
					b.put_half(v)
			"p": _i16(b, v.x * 800.0); _i16(b, v.y * 800.0)
			"v": _i16(b, v.x * 600.0); _i16(b, v.y * 600.0)
			"a": _i16(b, wrapf(v, -PI, PI) * 10000.0)
			"f": b.put_half(v)
			"f2": b.put_half(v.x); b.put_half(v.y)
			"3": _i16(b, v.x * 700.0); _i16(b, v.y * 700.0); _i16(b, v.z * 700.0)
			"3v": _i16(b, v.x * 600.0); _i16(b, v.y * 600.0); _i16(b, v.z * 600.0)
			"u": b.put_u8(clampi(roundi(v * 200.0), 0, 255))
			"i": b.put_8(v)
			"I": b.put_u32(v)
			"F": b.put_float(v)
			"k": b.put_u8(maxi(WORDS.find(v), 0))


static func take(b: StreamPeerBuffer, o: Object, list: Dictionary) -> void:
	var n := list.values().count("b") + list.values().count("z")
	var bits := b.get_u32() if n > 16 else b.get_u16() if n > 0 else 0
	if n > 32:
		bits |= b.get_u16() << 32
	n = 0
	for k: String in list:
		match list[k]:
			"b":
				o.set(k, (bits >> n) & 1 == 1)
				n += 1
			"z":
				o.set(k, b.get_half() if (bits >> n) & 1 else 0.0)
				n += 1
			"p": o.set(k, Vector2(b.get_16(), b.get_16()) / 800.0)
			"v": o.set(k, Vector2(b.get_16(), b.get_16()) / 600.0)
			"a": o.set(k, b.get_16() / 10000.0)
			"f": o.set(k, b.get_half())
			"f2": o.set(k, Vector2(b.get_half(), b.get_half()))
			"3": o.set(k, Vector3(b.get_16(), b.get_16(), b.get_16()) / 700.0)
			"3v": o.set(k, Vector3(b.get_16(), b.get_16(), b.get_16()) / 600.0)
			"u": o.set(k, b.get_u8() / 200.0)
			"i": o.set(k, b.get_8())
			"I": o.set(k, b.get_u32())
			"F": o.set(k, b.get_float())
			"k": o.set(k, WORDS[mini(b.get_u8(), WORDS.size() - 1)])


static func _i16(b: StreamPeerBuffer, v: float) -> void:
	b.put_16(clampi(roundi(v), -32767, 32767))


# ---------------------------------------------------------------- the whole game
static func put_game(b: StreamPeerBuffer, w: Sim) -> void:
	put(b, w, Sim.STATE)
	b.put_u8(w.human_team.size())          # who everybody has: -1 = watching, -2 = they've left
	for h in w.human_team.size():
		b.put_8(w.ctrl_of(h) if w.human_team[h] >= 0 else -2)
	for p: Runner in w.runners:
		put(b, p, Runner.STATE)
	for g: Goalie in w.goalies:
		put(b, g, Goalie.STATE)
	for f: Ref in w.refs:
		put(b, f, Ref.STATE)
	var m := w.m
	put(b, m, Match.STATE)
	b.put_u8((1 if m.att[0] > 0.0 else 0) | (2 if m.offs[0] else 0) | (4 if m.offs[1] else 0) | (8 if m.drawn else 0))
	b.put_8(int(m._zone))
	for k in 2:
		b.put_u8(m.score[k])
		b.put_u8(mini(m.shots[k], 255))
		b.put_u8(mini(m.hits[k], 255))
		b.put_half(m.early[k])
		b.put_half(m.quick[k])
		b.put_u32(m.off_from[k])
	put(b, m.fight, Fight.STATE)
	if m.fight.on:
		for s in m.fight.sides:
			put(b, s, Fight.Boxer.STATE)
	b.put_u8(m.pens.size())
	for p: Dictionary in m.pens:
		b.put_u8(p.who)
		b.put_u8(m.man(w, p))
		b.put_float(p.t)
	for k in 2:                            # the lines: who's on, how much they have left, who's hurt
		b.put_u8(m.line[k] | mini(m.ref_hits[k], 15) << 4)
		b.put_u8((m.fresh[k] as Array).size())
		for n in (m.fresh[k] as Array).size():
			b.put_u8(255 if m.gone(k, n) else int(clampf(m.fresh[k][n], 0.0, 1.0) * 100.0) | (128 if m.hurt[k][n] > 0.0 else 0))


static func take_game(b: StreamPeerBuffer, w: Sim) -> void:
	take(b, w, Sim.STATE)
	for h in b.get_u8():
		var at := b.get_8()
		w.set_ctrl(h, clampi(at, -1, w.runners.size() - 1))
		if at < -1 and h < w.human_team.size():
			w.human_team[h] = -1
	w.carrier = -1
	var m := w.m
	for p: Runner in w.runners:
		var was := p.who
		take(b, p, Runner.STATE)
		if p.has_ball:
			w.carrier = p.idx
		if p.who != was:
			m.wear(p)
	for g: Goalie in w.goalies:
		take(b, g, Goalie.STATE)
	for f: Ref in w.refs:
		take(b, f, Ref.STATE)
	take(b, m, Match.STATE)
	var f := b.get_u8()
	m.att[0] = 1.0 if f & 1 else -1.0
	m.att[1] = -m.att[0]
	m.offs[0] = f & 2 != 0
	m.offs[1] = f & 4 != 0
	m.drawn = f & 8 != 0
	m._zone = b.get_8()
	for p: Runner in w.runners:
		p.att = m.att[p.team]
	for k in 2:
		m.score[k] = b.get_u8()
		m.shots[k] = b.get_u8()
		m.hits[k] = b.get_u8()
		m.early[k] = b.get_half()
		m.quick[k] = b.get_half()
		m.off_from[k] = b.get_u32()
	take(b, m.fight, Fight.STATE)
	if m.fight.on:
		for s in m.fight.sides:
			take(b, s, Fight.Boxer.STATE)
	m.pens.clear()
	for k in b.get_u8():
		m.pens.append({"who": b.get_u8(), "man": b.get_u8(), "t": b.get_float()})
	for k in 2:
		var on := b.get_u8()
		m.line[k] = on & 15
		m.ref_hits[k] = on >> 4
		for n in b.get_u8():
			var v := b.get_u8()
			if n < (m.fresh[k] as Array).size():
				m.fresh[k][n] = minf((v & 127) / 100.0, 1.0)
				m.hurt[k][n] = Match.GONE if v == 255 else (1.0 if v & 128 else 0.0)


# ---------------------------------------------------------------- what someone pressed
const FLAGS: Array[String] = ["sprint", "shield", "wrist", "windup", "release_shot", "kick", "dive", "knee", "poke", "swap", "has_point", "change", "pull", "tactic"]


static func put_input(b: StreamPeerBuffer, i: SimInput) -> void:
	var bits := 0
	for n in FLAGS.size():
		bits |= int(i.get(FLAGS[n])) << n
	b.put_u16(bits)
	for v: float in [i.move.x, i.move.y, i.aim.x, i.aim.y, i.side]:
		b.put_8(clampi(roundi(v * 100.0), -127, 127))
	b.put_u8(255 if i.pass_power < 0.0 else roundi(minf(i.pass_power, 1.0) * 200.0))
	b.put_u8(255 if i.flip_power < 0.0 else roundi(minf(i.flip_power, 1.25) * 200.0))
	if i.has_point:
		b.put_half(i.point.x)
		b.put_half(i.point.y)
		b.put_half(i.point.z)


static func take_input(b: StreamPeerBuffer) -> SimInput:
	var i := SimInput.new()
	var bits := b.get_u16()
	for n in FLAGS.size():
		i.set(FLAGS[n], (bits >> n) & 1 == 1)
	i.move = Vector2(b.get_8(), b.get_8()) / 100.0
	i.aim = Vector2(b.get_8(), b.get_8()) / 100.0
	i.side = b.get_8() / 100.0
	var pw := b.get_u8()
	var fl := b.get_u8()
	i.pass_power = -1.0 if pw == 255 else pw / 200.0
	i.flip_power = -1.0 if fl == 255 else fl / 200.0
	if i.has_point:
		i.point = Vector3(b.get_half(), b.get_half(), b.get_half())
	return i


## Rounded exactly the way the other PC will see it, so both play the same press.
static func same(i: SimInput) -> SimInput:
	var b := StreamPeerBuffer.new()
	put_input(b, i)
	b.seek(0)
	return take_input(b)
