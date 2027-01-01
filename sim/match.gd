class_name Match
extends RefCounted
## The rules of a real game: clock, halves, face-offs, offside, icing, penalties and lines. Numbers are in data/rules.json.

enum Ph { DRAW, PLAY, STOP, BREAK, OVER }

const STATE := {"phase": "i", "clock": "F", "half": "i", "spot": "p", "drop_t": "f", "since_drop": "f", "ice": "i", "why": "k",
	"next": "k", "foul_who": "i", "foul_kind": "k", "won_by": "i", "wait_hold": "f", "foul_on": "i", "ps": "i", "ps_t": "f", "def0": "k", "def1": "k", "off_up": "i", "kept": "i", "ice_up": "i", "dropper": "i", "let_go": "u", "ref_way": "i", "cam": "i", "hurt_who": "i", "net_off": "z", "net_x": "z", "net_y": "z", "net_turn": "z"}
static var SPOT_X := 21.0:                 # the face-off dots. Closer together in Mini
	get: return Rink.size.get("spot_x", 21.0)
static var SPOT_Z := 6.6:
	get: return Rink.size.get("spot_z", 6.6)
static var NEUTRAL_X := 7.35:
	get: return Rink.size.get("neutral_x", 7.35)
## Where the five stand for a face-off: metres behind the ball, and across. Centre, wings, defence.
const LINEUP: Array[Vector2] = [Vector2(0.95, 0), Vector2(1.5, -5.0), Vector2(1.5, 5.0), Vector2(6.0, -2.6), Vector2(6.0, 2.6), Vector2(3.6, 0.0)]

var r: Dictionary = {}                     # rules.json
var teams: Array = [{}, {}]                # who's playing (from teams.json)
var ease := [1.0, 1.0]                     # how much slower each goalie reads a shot (easy computer teams)
var close := [{}, {}]                      # how good each goalie is when it's busy in front: goalie_close of their level in ai.json, or nothing for the usual
var draw_skill: Array = [[0.13, 0.40], [0.13, 0.40]]      # how long after the drop each side's computer goes for it: from, to (s). `draw` in ai.json

var att: Array[float] = [1.0, -1.0]
var phase: int = Ph.DRAW
var hero := -1                          # who scored last, or -1
var clock := 1080.0
var half := 1                              # 1, 2, then 3 and up for overtime
var score: Array[int] = [0, 0]
var shots: Array[int] = [0, 0]
var hits: Array[int] = [0, 0]
var spot := Vector2.ZERO
var draws := 0                             # line-ups so far: whose turn it is to take one
var drop_t := 1.5
var since_drop := 9.0
var early: Array[float] = [0.0, 0.0]       # jumped the face-off: locked out for a moment. After a won one: how long mashed buttons still do nothing
var quick: Array[float] = [0.3, 0.3]       # when each computer centre will go
var drawn := false
var offs: Array[bool] = [false, false]     # delayed offside
var off_from: Array[int] = [0, 0]
var touch_x: Array[float] = [0.0, 0.0]     # how far up the ice each team last played it from (metres past centre, minus = own half)
var off_deep: Array[bool] = [false, false]  # that offside was a pass from behind their own blue line
var kicked := -1                           # whose kick or hand knocked it last, and since then it only bounced off the other team
var kept := -1                             # whose ball it really is: who last had it for a moment. Whacking at it doesn't make it yours
var kept_t := 0.0                          # how long the other team has had it
var ahead_t: Array[float] = [0.0, 0.0]     # how long somebody of theirs has been over the line, waiting for a ball that isn't
var def0 := "mixed"                        # how each team defends: a word from DEFENCES
var def1 := "mixed"
var ice := -1                              # team whose ball is on its way to an icing
var why := ""                              # reason for the last whistle, for the screen
var next := ""                             # what happens after this stoppage
var hurt_by := -1                          # who hit the one who's hurt, or -1
var ice_up := -1                           # an icing that will really happen, as far as anybody can tell: whose, or -1. The ref's arm is up
var auto_off: Array[bool] = [false, false] # goalie off by itself because of a penalty on the way (playtest, R39)
var off_up := -1                           # an offside: which team it's on, or -1. The ref's arm is up. With their ball still in their own half too (playtest, R44)
var foul_who := -1                         # delayed penalty
var foul_kind := ""
var mood := 0                              # how they take it on the way to the box: a place in MOODS. The last one costs them (playtest, R46)
var foul_on := -1                          # and who it was done to (for the replay)
var ps := -1                               # team taking a penalty shot, or -1. foul_on is the shooter
var ps_t := 0.0                            # how long it has been going
var call_t := 0.0                          # someone is calling for a pass
var pens: Array[Dictionary] = []           # {who, t}, and big = a major: a goal doesn't end it
var moved := {}                             # spots where somebody came out of the box who belongs in another one: no running off to the bench for that
var also: Array[Dictionary] = []           # penalties that start at the next line-up, besides foul_who's
var dropper := -1                          # which referee is dropping the ball, or -1
var let_go := 0.0                          # seconds since they let go of it (stops at 1)
var ref_way := 1                           # which end the referees are working toward
var cam := 1                               # which side the picture is seen from: the one dropping the ball stands across from it
var mad_at := -1                           # who hit the goalie, and who that was: the other team wants a word
var mad_who := -1
var mad_t := 0.0
var mad_fight := false                     # and they want more than a word
var mad_wait := 0.0                        # how long a stoppage has been held up for them to get there
var fight := Fight.new()
var line: Array[int] = [0, 0]
var fresh: Array = [[], []]                # energy of everyone on each list
var hurt: Array = [[], []]                 # game-clock seconds everyone on each list still has to sit out
const GONE := INF                          # in there: thrown out of the game
var ref_hits: Array[int] = [0, 0]          # how often each team has hit a referee
var hurt_who := -1                         # somebody is down hurt and play is about to stop
var hurt_t := 0.0
var won_by := -1
var wait_hold := 0.0
var clock_rate := 3.6
var quiet := false                          # online guest: guess the play, but leave the whistle to the host
var _zone := 0.0
var iced := -1                             # whose icing the last whistle was, until they've brought the ball out themselves
var sat: Array[float] = [0.0, 0.0]         # how long each goalie has been on the ball with nobody near
var net_off := 0.0                         # a net off its pegs: -1 or 1 = which end, 0 = none (playtest, R46)
var net_x := 0.0                           # how far it has slid, and turned
var net_y := 0.0
var net_turn := 0.0
var net_to := Vector3.ZERO                 # and where it's sliding to: x, y, turn
var net_t := 0.0                           # seconds until the whistle: their own fault, so a ball that goes in still counts
var net_was := Transform3D.IDENTITY


func _init(rules: Dictionary) -> void:
	r = rules


static func load_rules() -> Dictionary:
	return JSON.parse_string(FileAccess.get_file_as_string("res://data/rules.json"))


## Builds a full game: two teams of five and two goalies.
static func create(balance: Dictionary, rules: Dictionary, home: Dictionary, away: Dictionary, seed_value := 1) -> Sim:
	var ice: Dictionary = rules.slick.get(rules.rink, {})
	if not ice.is_empty():                     # slippery today
		balance = balance.duplicate()
		for k: String in ice:
			balance[k] = float(ice[k]) if k == "slip" else float(balance[k]) * float(ice[k])
	var silly: Dictionary = rules.get("silly", {})      # one of data/silly.json, or nothing
	if not silly.is_empty():
		balance = balance.duplicate()
		for k: String in silly.times:
			balance[k] *= float(silly.times[k])
		for k: String in silly.set:
			balance[k] = float(silly.set[k])
	var w := Sim.new(balance, seed_value)
	Rink.fit(silly.get("rink", Rink.FULL))
	w.dome = float(rules.get("dome", 0.0))
	var g := Match.new(rules)
	w.open_air = rules.places[rules.place].get("open", false)
	w.end_bounce = float(rules.places[rules.place].get("end_bounce", 1.0))
	w.m = g
	w.contact = rules.contact
	g.teams = [home, away]
	g.clock = float(rules.half_minutes) * 60.0
	g.clock_rate = float(rules.half_minutes) / float(rules.real_minutes_per_half)
	w.runners.clear()
	w.goalies.clear()
	for team in 2:
		g.fresh[team] = []
		g.hurt[team] = []
		for k in (g.teams[team].players as Array).size():
			g.fresh[team].append(1.0)
			g.hurt[team].append(0.0)
		for k in 5:
			var p := Runner.new()
			p.idx = team * 5 + k
			p.team = team
			p.job = k
			w.runners.append(p)
		var gl := Goalie.new()
		gl.team = team
		gl.build(g.teams[team].get("goalie", {}))
		w.goalies.append(gl)
	for team in 2:                             # one more each, for when the goalie comes off
		var p := Runner.new()
		p.idx = 10 + team
		p.team = team
		p.job = 5
		p.out = true
		p.pos = Vector2(door(team).x, Rink.HALF_WID + 0.9)
		w.runners.append(p)
	for k in 2:
		var f := Ref.new()
		f.idx = k
		w.refs.append(f)
	g._dress(w)
	g._sides(w)
	if int(rules.get("skaters", 5)) < 5:
		g._fill(w)
	g._setup_draw(w, Vector2.ZERO)
	return w


func frozen() -> bool:
	return phase == Ph.DRAW or phase == Ph.BREAK or phase == Ph.OVER


func live() -> bool:
	return phase == Ph.PLAY


# ---------------------------------------------------------------- setting up
func _sides(w: Sim) -> void:
	for p: Runner in w.runners:
		p.att = att[p.team]
	for g: Goalie in w.goalies:
		g.side = -att[g.team]
		g.reset()


## Put the right people in the right shirts.
func _dress(w: Sim) -> void:
	var up := [five(0, w), five(1, w)]
	moved.clear()
	for p: Runner in w.runners:
		if p.job == 5:
			p.who = _sixth(w, p.team)
		elif not p.out or not _boxed(p.idx):    # whoever is in the box stays in the box
			p.who = up[p.team][p.job]
		wear(p)
		p.energy = fresh[p.team][p.who]


## The five for this line. Anybody hurt, or waiting in the penalty box for their turn, is covered: the same job on another line first, then whoever's fit.
func five(team: int, w: Sim, which := -1) -> Array[int]:
	var size := (teams[team].players as Array).size()
	var at := (line[team] if which < 0 else which) * 5
	var out: Array[int] = []
	for job in 5:
		var p: Runner = w.runners[team * 5 + job]
		out.append(p.who if which < 0 and p.out and _boxed(p.idx) else (at + job) % size)      # an empty spot is whoever sits for it
	for job in 5:
		if hurt[team][out[job]] <= 0.0 and (not _sits(w, team, out[job]) or out[job] == w.runners[team * 5 + job].who and w.runners[team * 5 + job].out):
			continue
		var tries: Array[int] = []
		for k in range(5, size, 5):
			tries.append((at + job + k) % size)
		for k in size:
			tries.append(k)
		for k in tries:
			if hurt[team][k] <= 0.0 and not k in out and not _sits(w, team, k):
				out[job] = k
				break
	return out


## In the penalty box right now, or on their way there?
func _sits(w: Sim, team: int, who: int) -> bool:
	for o in pens:
		if _team_of(o.who) == team and man(w, o) == who:
			return true
	return false


## Whose penalty it is, as a place on the team list. A spot on the ice can be somebody else's by the time they start serving.
func man(w: Sim, o: Dictionary) -> int:
	return o.get("man", w.runners[o.who].who)


## Is this one on the ice, in any spot?
func _plays(w: Sim, team: int, who: int) -> Runner:
	for p: Runner in w.runners:
		if p.team == team and not p.out and p.who == who:
			return p
	return null


## Who should be in this spot, now that this line is up.
func _wanted(w: Sim, p: Runner) -> int:
	var up := five(p.team, w)
	var k := up[p.job]
	if p.who == k or moved.has(p.idx) and p.who in up:
		return p.who
	return p.who if _plays(w, p.team, k) else k          # already out there, as the extra player or out of the penalty box: this one stays on


func _boxed(idx: int) -> bool:
	for k in pens.size():
		if pens[k].who == idx and _serving(k):
			return true
	return false


## The best shot on the bench.
func _sixth(w: Sim, team: int) -> int:
	var list: Array = teams[team].players
	var best := -1
	var busy := {}
	for p: Runner in w.runners:
		if p.team == team and p.job < 5:
			busy[p.who] = true
	for k in list.size():
		if not busy.has(k) and hurt[team][k] <= 0.0 and not _sits(w, team, k) and (best < 0 or float(list[k].shot) + fresh[team][k] > float(list[best].shot) + fresh[team][best]):
			best = k
	return maxi(best, 0)


func wear(p: Runner) -> void:
	var info: Dictionary = teams[p.team].players[p.who]
	p.rate = info
	p.golf_style = info.swing == "golf"
	p.shooter = info.miss
	p.kit = info.get("does", {})
	p.hand = -1.0 if info.get("shoots", "R") == "L" else 1.0
	p.tall = float(info.get("height", 178.0)) / 178.0


func _setup_draw(w: Sim, at: Vector2) -> void:
	_goalies_settle(w, at)
	phase = Ph.DRAW
	spot = at
	net_off = 0.0
	net_x = 0.0
	net_y = 0.0
	net_turn = 0.0
	if why != "icing":
		iced = -1
	drop_t = r.draw_wait + w.rnd() * r.draw_vary
	since_drop = 0.0
	drawn = false
	ice = -1
	off_up = -1
	wait_hold = 0.0
	won_by = -1
	early = [0.0, 0.0]
	offs = [false, false]
	touch_x = [0.0, 0.0]
	kicked = -1
	kept = -1
	ahead_t = [0.0, 0.0]
	_zone = signf(at.x) if absf(at.x) > 1.0 else 0.0
	for k in 2:
		quick[k] = lerpf(draw_skill[k][0], draw_skill[k][1], w.rnd())
	w.dead_t = 0.0
	w.shot_live = false
	w.free_ball(null)
	w.bpos = Vector3(at.x, 1.2, at.y)
	w.bvel = Vector3.ZERO
	w.last_touch = ""
	w.last_by = -1
	w.last_team = -1
	w.last_of = [[-1, -1], [-1, -1]]
	for team in 2:
		var on := _on_ice(w, team)
		for k in on.size():
			_stand(on[k], _place(team, k, on.size()))
		_seat_for_draw(w, team, on)
	draws += 1
	place_refs(w)
	w.say("lineup")


func _on_ice(w: Sim, team: int) -> Array[Runner]:
	var on: Array[Runner] = []
	for p: Runner in w.runners:
		if p.team == team and not p.out:
			on.append(p)
	on.sort_custom(func(x: Runner, y: Runner) -> bool: return x.idx < y.idx)
	return on


## Where the k-th of a team lines up for the face-off at `spot`, with this many on the ice.
func _place(team: int, k: int, many: int) -> Vector2:
	# short a player: the centre and the defence stay, a wing goes first
	var seats := [0, 1, 2, 3, 4, 5]
	if many == 4: seats = [0, 1, 3, 4]
	elif many == 3: seats = [0, 3, 4]
	var a := att[team]
	var o: Vector2 = LINEUP[seats[k]]
	if Rink.small():
		o.x = minf(o.x, 3.4)
	var want := Vector2(spot.x - a * o.x, spot.y + o.y * a)
	want.x = clampf(want.x, 2.0 - Rink.GOAL_X, Rink.GOAL_X - 2.0)
	want.y = clampf(want.y, 1.1 - Rink.HALF_WID, Rink.HALF_WID - 1.1)
	var e := Rink.edge(want)
	if e > -0.7:
		want -= Rink.edge_normal(want) * (e + 0.7)
	return want


## Whoever you were, you take the draw. Two on a team: the second one is the first wing. With more they take turns at it, and the others stay who they were.
func _seat_for_draw(w: Sim, team: int, on: Array[Runner]) -> void:
	var people: Array[int] = []
	for h in w.human_team.size():
		if w.human_team[h] == team:
			people.append(h)
	if people.is_empty() or on.is_empty():
		return
	var free: Array[int] = []
	for p: Runner in on:
		free.append(p.idx)
	if people.size() < 3:
		for k in people.size():
			w.set_ctrl(people[k], free[k] if k < free.size() else -1)
		for p: Runner in on:                           # unless you asked to stay as one player
			if p.job == int(r.get("stay", -1)) and w.human_team.size() == 1:
				w.set_ctrl(people[0], p.idx)
		return
	var first := people[draws % people.size()]
	for k in people.size():                        # not somebody who's watching because theirs is in the box
		var h := people[(draws + k) % people.size()]
		if w.ctrl_of(h) in free:
			first = h
			break
	w.set_ctrl(first, free.pop_front())
	var lost: Array[int] = []
	for h in people:
		if h == first:
			continue
		var at := w.ctrl_of(h)
		if at in free:
			free.erase(at)
		else:
			w.set_ctrl(h, -1)
			lost.append(h)
	for h in lost:
		if not free.is_empty():
			w.set_ctrl(h, free.pop_front())


## Somebody who's watching gets a player as soon as there's one to have.
func _seat(w: Sim) -> void:
	if ps >= 0 or phase == Ph.OVER:
		return
	for h in w.human_team.size():
		var at := w.ctrl_of(h)
		if w.human_team[h] >= 0 and (at < 0 or w.runners[at].out):
			w.swap_to_ball(h)


## On their feet, facing up the ice, with nothing going on.
func _stand(p: Runner, at: Vector2) -> void:
	p.pos = at
	p.vel = Vector2.ZERO
	p.face = 0.0 if p.att > 0.0 else PI
	p.back_face = p.face
	p.side = p.hand * 0.6
	p.st = Sim.St.RUN
	p.st_t = 0.0
	p.dived = false
	p.dive_hold = false
	p.windup_t = 0.0
	p.swing_kind = ""
	p.hit_t = 0.0
	p.hop_t = 0.0
	p.recover_t = 0.0
	p.lost_t = 0.0
	p.poke_t = 0.0
	p.trap_t = 0.0
	p.crease_early = false
	p.was_in_crease = false
	p.on_t = 0.0
	p.over = 0.0


func centre(w: Sim, team: int) -> Runner:
	for p: Runner in w.runners:
		if p.team == team and not p.out:
			return p
	return null


# ---------------------------------------------------------------- every tick
func before(w: Sim, hands: Array) -> void:
	if phase == Ph.DRAW:
		_draw(w, hands)
		_only_draw(w, hands, _takers(w))
	elif phase == Ph.PLAY and not drawn:
		var takes := _takers(w)
		_contest(w, hands)
		_only_draw(w, hands, takes)
	elif phase == Ph.PLAY:
		_calm(w, hands)


func _pressed(i: SimInput) -> bool:
	return i.wrist or i.kick or i.poke or i.pass_power >= 0.0 or i.flip_power >= 0.0 or i.release_shot


## Each side's centre: a person's press, or the computer's moment. Returns the ticked-off input or null.
func _hand_for(w: Sim, team: int, hands: Array) -> SimInput:
	var c := centre(w, team)
	if c == null:
		return null
	var h := w.ctrl.find(c.idx)
	return hands[h] if h >= 0 and h < hands.size() else null


func _draw(w: Sim, hands: Array) -> void:
	drop_t -= Sim.DT
	w.bpos = Vector3(spot.x, 1.2, spot.y)
	w.bvel = Vector3.ZERO
	for team in 2:
		early[team] = maxf(early[team] - Sim.DT, 0.0)
		var i := _hand_for(w, team, hands)
		if i and _pressed(i):
			if early[team] <= 0.0:
				w.say("too_early", 1.0, centre(w, team))
				w.say("whiff", 0.6, centre(w, team))
			early[team] = r.draw_early
	if drop_t <= 0.0:
		phase = Ph.PLAY
		since_drop = 0.0
		w.say("drop")
		w.bvel = Vector3(0, -4.0, 0)
		for team in 2:
			var c := centre(w, team)
			if c:
				c.lost_t = 0.8


## The first moment after the drop: whoever goes first wins it.
func _contest(w: Sim, hands: Array) -> void:
	since_drop += Sim.DT
	var best := -1
	var dir := Vector2.ZERO
	for team in 2:
		early[team] = maxf(early[team] - Sim.DT, 0.0)
		if early[team] > 0.0:
			continue
		var i := _hand_for(w, team, hands)
		var went := _pressed(i) if i else since_drop >= quick[team]
		if went and (i or since_drop > 0.1) and (best < 0 or w.rnd() > 0.5):
			best = team
			dir = i.aim if i else Vector2.ZERO
	if best >= 0:
		drawn = true
		won_by = best
		var c := centre(w, best)
		var to := draw_to(w, best, dir)
		if to >= 0:
			dir = w.runners[to].pos + w.runners[to].vel * float(r.draw_lead) - spot
		elif dir.length() <= 0.3 or _at_our_net(best, dir):
			dir = Vector2(0, signf(spot.y + 0.01)) if _own_end(best) else Vector2(-att[best], 0)
		dir = dir.normalized().rotated(w.spread() * 0.05) * r.draw_speed
		w.bpos.y = 0.1
		w.bvel = Vector3(dir.x, 0.0, dir.y)
		w.touch(c, "broom")
		w.pass_for = to
		w.pass_age = 0.0
		early = [0.0, 0.0]
		if _hand_for(w, best, hands):
			early[best] = r.draw_calm
		for team in 2:
			centre(w, team).lost_t = 0.45 if team != best or to < 0 else float(r.draw_off)
			if team != best:                               # beaten to it: no swing at it right after either
				centre(w, team).swing_kind = ""
				centre(w, team).rest_t = r.draw_beaten
		w.say("strike", 0.4, c)
		w.say("draw_won", 1.0, c)
	elif since_drop > 0.9:
		drawn = true


## Has this person got a face-off to take right now?
func taking_draw(w: Sim, idx: int) -> bool:
	if ps >= 0 or idx < 0 or not (phase == Ph.DRAW or phase == Ph.PLAY and not drawn):
		return false
	var c := centre(w, w.runners[idx].team)
	return c != null and c.idx == idx


## Who a won face-off goes to: the teammate nearest the way that's held, or one of the defence if nothing is. There's always somebody: held forward it's the wing on that side,
## because a ball straight up the ice only ever went to the other team (playtest, R43). -1 = nobody at all.
func draw_to(w: Sim, team: int, held: Vector2) -> int:
	var c := centre(w, team)
	var way := held if held.length() > 0.3 else Vector2(-att[team], 0)
	var best := 9.0
	var pick := -1
	var said := held.length() > 0.3
	if _own_end(team) and not said:
		return _safe_mate(w, team, c)
	var on := _on_ice(w, team)
	for k in on.size():
		var p := on[k]
		if p == c:
			continue
		var at := _place(team, k, on.size()) - spot          # where they lined up, or it could turn into somebody else as they start running
		var off := absf(way.angle_to(at))
		if _at_our_net(team, at) and (not said or off > 1.3 or at.x * att[team] < -3.0):      # across the front is only for a wing, and only if they really hold that way
			continue
		if off < best - 0.02:
			best = off
			pick = p.idx
	return pick


## Taking a face-off close to our own net?
func _own_end(team: int) -> bool:
	return spot.x * att[team] < -float(r.draw_own_end)


## Would the ball go past our own net from the dot, or straight back toward the end boards?
func _at_our_net(team: int, dir: Vector2) -> bool:
	if not _own_end(team) or dir.x * att[team] >= 0.0:
		return false
	var net := Vector2(-Rink.GOAL_X * att[team], 0)
	return Geometry2D.get_closest_point_to_segment(net, spot, spot + dir.normalized() * 14.0).distance_to(net) < float(r.draw_net_room)


## In our own end, with nothing better asked for: the teammate on the side of the boards, away from the net, with nobody in the way (playtest, R31).
func _safe_mate(w: Sim, team: int, c: Runner) -> int:
	var best := -1.0e9
	var pick := -1
	for p: Runner in w.runners:
		if p.team != team or p == c or p.out:
			continue
		var to := p.pos - spot
		if _at_our_net(team, to):
			continue
		var near := 9.0
		for q: Runner in w.runners:
			if q.team != team and not q.out:
				near = minf(near, Geometry2D.get_closest_point_to_segment(q.pos, spot + to * 0.4, p.pos).distance_to(q.pos))
		var worth := minf(near, 2.5) + (1.0 if to.y * spot.y > 0.0 else 0.0) + to.x * att[team] * 0.15
		if worth > best:
			best = worth
			pick = p.idx
	return pick


## A press on a face-off is the draw and nothing else: the same press isn't a pass or a swing as well.
func _only_draw(w: Sim, hands: Array, takes: Array) -> void:
	for h in hands.size():
		if w.ctrl_of(h) in takes:
			hands[h] = _no_press(hands[h])


func _takers(w: Sim) -> Array:
	var out := []
	for team in 2:
		var c := centre(w, team)
		if c:
			out.append(c.idx)
	return out


func _no_press(from: SimInput) -> SimInput:
	var i := from.copy()
	i.wrist = false; i.windup = false; i.release_shot = false; i.pass_power = -1.0; i.flip_power = -1.0
	i.kick = false; i.poke = false; i.swap = false
	return i


## The draw's won and the ball is on its way back: presses left over from mashing would send it straight on again.
func _calm(w: Sim, hands: Array) -> void:
	for team in 2:
		if early[team] <= 0.0:
			continue
		since_drop += Sim.DT
		var c: Runner = w.runners[w.carrier] if w.carrier >= 0 else null
		if c and c.team != team or w.held() or c == null and since_drop > r.draw_calm:
			early[team] = 0.0
			continue
		var shoot := false
		if c:                                         # they have it: a moment longer, however much is pressed
			early[team] = minf(early[team], r.draw_calm_with) - Sim.DT
			shoot = c.pos.x * att[team] > 0.0 and early[team] <= float(r.draw_calm_with) - float(r.draw_calm_shot)      # up their end a shot is what you'd want
		for h in mini(hands.size(), w.human_team.size()):
			if w.human_team[h] == team:
				var i: SimInput = hands[h]
				hands[h] = _no_press(i)
				if shoot:
					hands[h].wrist = i.wrist
					hands[h].windup = i.windup
					hands[h].release_shot = i.release_shot


func after(w: Sim) -> void:
	_slide_net()
	_rest(w)
	_seat(w)
	call_t = maxf(call_t - Sim.DT, 0.0)
	if hurt_who >= 0:
		_stay_down(w)
	if not fight.on:
		_spark(w)
	_run_on()
	if w.held():
		kicked = -1
	if phase != Ph.PLAY:
		return
	if ps >= 0:
		_shot(w)
		return
	_changes(w)
	_coach(w)
	_sixth_on_delay(w)
	_cool_off(w)
	var tick := Sim.DT * (clock_rate if clock > float(r.last_real) else minf(clock_rate, 1.0))       # the last seconds go by for real: time to count them down
	if half < 3 or r.ot_minutes > 0.0:
		clock = maxf(clock - tick, 0.0)
	for team in 2:
		for k in (hurt[team] as Array).size():
			hurt[team][k] = maxf(hurt[team][k] - tick, 0.0)
	for k in pens.size():
		if _serving(k):
			pens[k].t -= tick
	for k in range(pens.size() - 1 if drawn else -1, -1, -1):      # nobody comes out during a face-off: they'd be the centre, and whoever is on the dot wouldn't (playtest, R47)
		if pens[k].t <= 0.0:
			_back_on(w, k)
	_follow_control(w)
	_goalie_wait(w)
	if w.dead_t <= 0.0:
		_sitting_on_it(w)
	if w.dead_t <= 0.0:
		_net_whistle(w)
	if w.carrier >= 0 and w.runners[w.carrier].team == iced and w.bpos.x * att[iced] > -Rink.BLUE:
		iced = -1
	if w.dead_t <= 0.0 and r.get("offside", true):
		_offside(w)
	if not r.get("icing", true):
		ice = -1
	if w.dead_t <= 0.0:
		_icing(w)
	if ice < 0 or w.dead_t > 0.0:
		ice_up = -1
	elif w.tick % 6 == 0:
		ice_up = ice if _will_ice(w) else -1
	if clock <= 0.0 and w.dead_t <= 0.0 and phase == Ph.PLAY:
		_period_over(w)


## Far enough ahead, the clock doesn't stop for whistles any more (playtest, R51; Art. 43 b). The last seconds of a half are still played.
func _run_on() -> void:
	if quiet or half >= 3 or ps >= 0 or not phase in [Ph.STOP, Ph.DRAW] or next == "over" or absi(score[0] - score[1]) < int(r.run_from):
		return
	clock = maxf(clock - Sim.DT * clock_rate, minf(clock, float(r.last_real)))


## People on the bench get their legs back.
func _rest(w: Sim) -> void:
	if w.tick % 30 != 0:
		return
	for team in 2:
		var on := {}
		for p: Runner in w.runners:
			if p.team == team and not (p.job == 5 and p.out):
				on[p.who] = true
				fresh[team][p.who] = p.energy
		for k in (fresh[team] as Array).size():
			if not on.has(k):
				fresh[team][k] = minf(fresh[team][k] + r.bench_rest * 0.5, 1.0)


## Your control goes to a teammate when they get the ball.
func _follow_control(w: Sim) -> void:
	if w.carrier < 0 or w.person(w.carrier):
		return
	var c := w.runners[w.carrier]
	var best := -1
	var near := 1e9
	for h in w.human_team.size():
		if w.human_team[h] != c.team:
			continue
		var mine := w.ctrl_of(h)
		if stays(w, h):
			return
		if mine < 0 or w.runners[mine].out:
			best = h
			break
		var d := w.runners[mine].pos.distance_to(c.pos)
		if d < near:
			near = d
			best = h
	if best >= 0:
		w.set_ctrl(best, w.carrier)


# ---------------------------------------------------------------- offside and icing (centre red line only)
func _offside(w: Sim) -> void:
	if w.held():
		kept = w.goalies[0].team if w.goalies[0].hold > 0.0 else w.goalies[1].team
	elif w.carrier >= 0:
		var c: Runner = w.runners[w.carrier]
		touch_x[c.team] = w.bpos.x * c.att
		kept_t = kept_t + Sim.DT if w.runners[w.carrier].team != kept else 0.0
		if kept < 0 or kept_t > float(r.off_kept):
			kept = w.runners[w.carrier].team
			kept_t = 0.0
	_watch_line(w)
	off_up = 0 if offs[0] else (1 if offs[1] else -1)
	for team in 2:
		ahead_t[team] = ahead_t[team] + Sim.DT if _ahead(w, team) else 0.0
		if off_up < 0 and ahead_t[team] > float(r.off_wait):
			off_up = team


## Their ball, still in their own half, and somebody of theirs is over the line already: offside the moment it follows them in. The arm goes up for that too (playtest, R44).
func _ahead(w: Sim, team: int) -> bool:
	var a := att[team]
	if kept != team or w.bpos.x * a > -0.1:
		return false
	for p: Runner in w.runners:
		if p.team == team and not p.out and p.on_t <= 0.0 and p.over == 0.0 and p.idx != w.carrier and p.pos.x * a > float(r.off_ahead):
			return true
	return false


func _watch_line(w: Sim) -> void:
	var x := w.bpos.x
	var was := _zone
	if absf(x) > 0.12:
		_zone = signf(x)
	for team in 2:
		var a := att[team]
		if _zone == a and was != a:                  # the ball has just gone into this team's attacking half
			var bounced: bool = w.last_team == 1 - team and kept == team      # off somebody of theirs on the way in, or their broom (Art. 62 B 2). Only bringing it in themselves makes it fine
			if bounced or w.last_team == team and not (w.last_touch == "body" and was == 0.0):
				var most: Runner = null                 # whoever is furthest past it
				for p: Runner in w.runners:
					if p.team == team and not p.out and p.idx != w.carrier and (p.idx != w.last_by or p.pos.distance_to(w.ball2()) > 2.0) and p.pos.x * a > 0.35 and (most == null or p.pos.x * a > most.pos.x * a):
						most = p
				if most:
					offs[team] = true
					off_deep[team] = w.last_team == team and touch_x[team] < -Rink.BLUE
					off_from[team] = w.touches
					w.say("offside_seen", 1.0, most)
					if w.carrier >= 0 and w.runners[w.carrier].team == team:
						_call_offside(w, team)
						return
					w.say("delayed_offside")
		elif _zone == -a and offs[team]:
			offs[team] = false
		if offs[team]:
			var clear := true
			for p: Runner in w.runners:
				if p.team == team and not p.out and p.pos.x * a > 0.3:
					clear = false
			if clear:
				offs[team] = false
			elif w.touches != off_from[team]:
				if w.last_team == team and w.last_touch != "body":
					_call_offside(w, team)
					return
				off_from[team] = w.touches


func _call_offside(w: Sim, team: int) -> void:
	offs[team] = false
	_whistle(w, "offside", Vector2(-att[team] * SPOT_X, _near_z(w.bpos.z)) if off_deep[team] else _back_out(w, team))      # passed from deep: all the way back (Art. 62 D)


func _icing(w: Sim) -> void:
	if ice < 0:
		return
	var a := att[ice]
	var x := w.bpos.x * a
	if x > Rink.GOAL_X - Rink.CREASE_R and Rink.in_crease(w.ball2()):
		ice = -1
	elif x > 0.0 and _out_of_crease(w, 1 - ice):   # once it's over centre, a goalie out of the crease waves it off (Art. 63 b 4 and 5)
		ice = -1
		w.say("icing_off")
	elif x > Rink.GOAL_X + 0.1:
		var team := ice
		ice = -1
		for p: Runner in w.runners:             # the other side could have played it
			if p.team != team and not p.out and p.pos.distance_to(w.ball2()) < 2.0:
				w.say("icing_off")
				return
		var at := Vector2(-att[team] * SPOT_X, _near_z(w.bpos.z))
		if iced == team and _delay(w, "delay_ice", w.last_by if w.last_team == team else -1, team, at):      # two in a row (Art. 101 b)
			return
		_whistle(w, "icing", at)
		iced = team


## Will the ball get over the goal line before anybody gets to it? Only then does the arm go up.
func _will_ice(w: Sim) -> bool:
	var a := att[ice]
	var p := w.bpos
	var v := w.bvel
	var t := 0.0
	if w.carrier >= 0 or p.x * a < 0.5 or v.x * a < 1.0:
		return false
	while t < 9.0:
		v -= v * v.length() * w.n("ball_drag") * 0.05
		if p.y > 0.2 or v.y > 0.3:
			v.y -= w.n("gravity") * 0.05
		else:
			var f := Vector2(v.x, v.z).move_toward(Vector2.ZERO, w.n("roll_slow") * 0.05)
			v = Vector3(f.x, 0, f.y)
		p += v * 0.05
		if p.y < 0.08:
			p.y = 0.08
			v.y = absf(v.y) * 0.4
		if absf(p.z) > Rink.HALF_WID - 0.1:
			p.z = signf(p.z) * (Rink.HALF_WID - 0.1)
			v.z *= -0.6
		t += 0.05
		if p.x * a > Rink.GOAL_X:
			return true
		if absf(v.x) < 0.5:
			return false
		if p.y < 1.9:
			var at := Vector2(p.x, p.z)
			for q: Runner in w.runners:
				if not q.out and q.pos.distance_to(at) < float(r.icing_reach) + float(r.icing_speed) * maxf(t - 0.3, 0.0):
					return false
	return false


func _out_of_crease(w: Sim, team: int) -> bool:
	for g: Goalie in w.goalies:
		if g.team == team:
			return g.off == Goalie.IN and g.pos.distance_to(Vector2(Rink.GOAL_X * g.side, 0)) > Rink.CREASE_R + 0.25
	return false


## Every time someone plays the ball.
func on_touch(w: Sim, p: Runner, how: String) -> void:
	if phase != Ph.PLAY or w.dead_t > 0.0:
		return
	if ps >= 0:
		if w.last_touch == "goalie":            # one shot, no rebounds
			ps_t = r.shot_seconds
		return
	var own_half := w.bpos.x * p.att < 0.0
	if w.last_touch == "hand" and w.last_team == p.team and w.last_by != p.idx and how != "body" and not own_half:
		w.say("hand_seen", 1.0, w.runners[w.last_by])
		_whistle(w, "hand_pass", _back_out(w, p.team))
		return
	if how != "body":
		touch_x[p.team] = w.bpos.x * p.att
	if how == "kick" or how == "hand":
		kicked = p.team
	elif how != "body" or p.team == kicked:
		kicked = -1
	ice = p.team if own_half and how != "body" and since_drop > 0.0 and drawn else -1
	if not drawn or w.last_by < 0 and w.touches == 0:
		ice = -1
	if foul_who >= 0 and w.runners[foul_who].team == p.team and how != "body":
		_whistle(w, foul_kind, _pen_spot(w.runners[foul_who]))


const DEFENCES: Array[String] = ["mixed", "man", "house"]

func defence(team: int) -> String:
	return def0 if team == 0 else def1


func set_defence(team: int, how: String) -> void:
	if how in DEFENCES:
		set("def%d" % team, how)


## Fewer of them on the ice than the other side because of penalties. Icing still counts for them (D140).
## An extra player for a pulled goalie doesn't count: that isn't a penalty.
func shorthanded(w: Sim, team: int) -> bool:
	var gone := [0, 0]
	for k in pens.size():
		if _serving(k):
			gone[_team_of(pens[k].who)] += 1
	return gone[team] > gone[1 - team]


# ---------------------------------------------------------------- goalies
func outlet(w: Sim, g: Goalie) -> Vector2:
	var o := _outlet(w, g)
	return Vector2(o.x, o.y)


## Is there somebody to give it to, with nobody in the way?
func outlet_safe(w: Sim, g: Goalie) -> bool:
	return _outlet(w, g).z > r.outlet_room


## Where the goalie should send it, and how much room it has on the way there (metres, under 0 = somebody gets to it).
func _outlet(w: Sim, g: Goalie) -> Vector3:
	var best := -99.0
	var to := Vector3.ZERO
	for p: Runner in w.runners:
		if p.team != g.team or p.out or p.lying() or p.pos.x * g.side <= 0.0:
			continue
		var at := p.pos + p.vel * 0.4
		var room := minf(_lane(w, g, at), _elbow_room(w, g, at, p.pos.distance_to(g.pos) / 9.0) - float(r.outlet_open))
		var good := minf(room, 1.5) * 4.0 - absf(p.pos.distance_to(g.pos) - 9.0) * 0.25
		if good > best:
			best = good
			to = Vector3(at.x, at.y, room)
	if to.z > 0.0:
		return to
	best = -99.0
	var wide := Rink.HALF_WID - 12.5
	for at0: Vector2 in [Vector2(23.0 - Rink.cut(), 11.0 + wide), Vector2(17.0 - Rink.cut(), 11.6 + wide), Vector2(10.0 - Rink.cut(), 11.6 + wide)]:      # nobody: along the boards, wherever our side gets to it first. Never across the front of the net
		for s: float in [-1.0, 1.0]:
			var at := Vector2(g.side * at0.x, at0.y * s)
			var ours := 99.0
			for p: Runner in w.runners:
				if p.team == g.team and not p.out and not p.lying():
					ours = minf(ours, (p.pos + p.vel * 0.4).distance_to(at))
			var room := _lane(w, g, at)
			var good := minf(room, 1.0) * 2.0 + clampf(_elbow_room(w, g, at, 1.0) - ours, -8.0, 8.0)
			if good > best:
				best = good
				to = Vector3(at.x, at.y, minf(room, 0.0))      # never as good as a teammate
	return to


## How far the nearest opponent is from there by the time the ball comes.
func _elbow_room(w: Sim, g: Goalie, at: Vector2, time: float) -> float:
	var near := 99.0
	for q: Runner in w.runners:
		if q.team != g.team and not q.out and not q.lying():
			near = minf(near, (q.pos + q.vel * minf(time, 0.6)).distance_to(at))
	return near


## Nobody to give it to, and opponents around: better to hang on for the whistle than to throw it up for grabs.
func goalie_keeps(w: Sim, g: Goalie) -> bool:
	if outlet_safe(w, g):
		return false
	for p: Runner in w.runners:
		if p.team != g.team and not p.out and p.pos.distance_to(g.pos) < float(r.outlet_wary):
			return true
	return false


## How close an opponent can get to the goalie's throw to this spot.
func _lane(w: Sim, g: Goalie, to: Vector2) -> float:
	var room := 9.0
	var far := g.pos.distance_to(to)
	for q: Runner in w.runners:
		if q.team == g.team or q.out or q.lying():
			continue
		for k in 9:
			var at := g.pos.lerp(to, k / 8.0)
			var time := far * k / 8.0 / 9.0
			room = minf(room, (q.pos + q.vel * minf(time, 0.4)).distance_to(at) - 0.8 - float(r.outlet_chase) * maxf(time - 0.25, 0.0))
	return room


## They can only sit on it with an opponent close by.
func goalie_has_it(w: Sim, g: Goalie) -> void:
	for p: Runner in w.runners:
		if p.team != g.team and not p.out and p.pos.distance_to(g.pos) < r.freeze_range:
			wait_hold = 0.5
			return


func _goalie_wait(w: Sim) -> void:
	if wait_hold <= 0.0:
		for g: Goalie in w.goalies:
			if g.hold > 0.0:                       # somebody may have come up since they got it
				goalie_has_it(w, g)
		return
	wait_hold -= Sim.DT
	if wait_hold <= 0.0:
		for g: Goalie in w.goalies:
			if g.hold > 0.0:
				_whistle(w, "frozen", Vector2(g.side * SPOT_X, _near_z(w.bpos.z + w.rnd() - 0.5)))


# ---------------------------------------------------------------- goals
func in_net(w: Sim, s: float) -> void:
	if phase != Ph.PLAY or quiet:
		return
	var team := 0 if att[0] == s else 1
	var mine := w.last_team == team
	if mine and (w.last_touch == "kick" or w.last_touch == "hand") or not mine and kicked == team:      # also in off one of theirs (Art. 52 B 4)
		_whistle(w, "no_goal_kick", _back_out(w, team))
		return
	for p: Runner in w.runners:
		if p.team == team and not p.out and p.crease_early and p.was_in_crease:
			_whistle(w, "no_goal_crease", _back_out(w, team), p)
			return
	if offs[team]:
		_call_offside(w, team)
		return
	score[team] += 1
	shots[team] += 1
	won_by = team
	var by: Runner = null
	if mine and w.shot_by >= 0 and w.runners[w.shot_by].team == team:
		by = w.runners[w.shot_by]
	elif mine and w.last_by >= 0:
		by = w.runners[w.last_by]
	elif not mine and w.last_of[team][0] >= 0:                   # in off the other team: it goes to the last of ours who touched it
		var p: Runner = w.runners[w.last_of[team][0]]
		by = p if p.who == w.last_of[team][1] and not p.out else null
	w.say("goal", 1.0, by)
	hero = w.events.back().who
	why = "goal"
	phase = Ph.STOP
	w.dead_t = r.goal_wait
	next = "centre"
	if foul_who >= 0 and w.runners[foul_who].team != team and not foul_kind in MAJORS:      # scoring wipes out a waiting penalty
		foul_who = -1
	for k in (pens.size() if ps < 0 else 0):                     # and lets one shorthanded player back on
		if _serving(k) and not pens[k].get("big", false) and w.runners[pens[k].who].team != team and _count_out(w, 1 - team) > _count_out(w, team):
			if pens[k].get("more", false) and pens[k].t > float(r.smack_minutes) * 60.0:      # two of them in a row: that was the first
				pens[k].t = float(r.smack_minutes) * 60.0
			else:
				_back_on(w, k)
			break
	if score[team] - score[1 - team] >= r.mercy or half >= 3:
		next = "over"


# ---------------------------------------------------------------- the referees
func place_refs(w: Sim) -> void:
	dropper = -1
	if phase == Ph.DRAW:
		dropper = 0 if w.refs[0].pos.distance_to(spot) < w.refs[1].pos.distance_to(spot) else 1
	for f: Ref in w.refs:
		f.place(w)


func step_refs(w: Sim) -> void:
	if absf(w.bpos.x) > 7.0:
		ref_way = 1 if w.bpos.x > 0.0 else -1
	let_go = 0.0 if phase == Ph.DRAW else minf(let_go + Sim.DT, 1.0)
	if phase != Ph.DRAW and not (phase == Ph.PLAY and let_go < 0.5):
		dropper = -1
	if w.dead_t <= 0.0 or fight.on:
		for f: Ref in w.refs:
			f.still = false
	elif not w.refs[0].still and not w.refs[1].still:                # whoever is closer makes the call
		caller(w).still = true
	for f: Ref in w.refs:
		f.step(w)


## The referee nearest the ball who's on their feet.
func caller(w: Sim) -> Ref:
	var a := w.refs[0]
	var b := w.refs[1]
	if (a.down_t > 0.0) != (b.down_t > 0.0):
		return b if a.down_t > 0.0 else a
	return a if a.pos.distance_to(w.ball2()) < b.pos.distance_to(w.ball2()) else b


# ---------------------------------------------------------------- penalties
const MAJORS: Array[String] = ["goalie_hit", "ref_hit", "fighting", "from_behind", "boarding"]
const MOODS: Array[String] = ["calm", "mad", "chirp", "smack"]

## By the clock, not by a throw of the dice: it's nearly only picture, and shouldn't change what the rest of the game does.
func _mood(w: Sim) -> int:
	var at := float(rand_from_seed(w.tick * 16 + foul_who + 1)[0] % 10007) / 10007.0
	for k in range(3, 0, -1):
		at -= float(r.moods[MOODS[k]])
		if at < 0.0:
			return k
	return 0


## What they get for this one, in seconds, with what they do on the way there.
func _sentence() -> float:
	return minutes(foul_kind) * 60.0 + (float(r.smack_minutes) * 60.0 if mood == 3 else 0.0)


func minutes(kind: String) -> int:
	return int(r.major_minutes if kind in MAJORS else r.minor_minutes)


## Somebody ran a goalie over. If they had the ball out of the crease it's no penalty: they hang on to it and the whistle goes. Their team is angry either way.
func hit_goalie(w: Sim, p: Runner, g: Goalie) -> void:
	hits[p.team] += 1
	if quiet or phase != Ph.PLAY or w.dead_t > 0.0:
		return
	_anger(w, p, float(r.fight_chance))
	if g.hold > 0.0 and r.penalties and g.pos.distance_to(Vector2(Rink.GOAL_X * g.side, 0)) < Rink.CREASE_R:      # in the crease it always costs you (playtest, R51; Art. 123 a)
		_make_room(p)
		foul(w, p, "goalie_hit")
		_whistle(w, "goalie_hit", _pen_spot(p))
		return
	if g.hold > 0.0:
		_whistle(w, "frozen", Vector2(g.side * SPOT_X, _near_z(w.bpos.z)))
		return
	_make_room(p)
	foul(w, p, "goalie_hit")


func _anger(w: Sim, p: Runner, fights: float) -> void:
	mad_at = p.idx
	mad_who = p.who
	mad_t = r.mad_time
	mad_wait = 0.0
	mad_fight = w.rnd() < fights


## Somebody who's after a person has got to them: brooms down. During a stoppage they get a moment to come over.
func _spark(w: Sim) -> void:
	if mad_at < 0 or not mad_fight or quiet or not r.fights or w.contact == "none" or ps >= 0 or hurt_who >= 0 or not w.person(mad_at):
		return
	if phase != Ph.PLAY and (phase != Ph.STOP or next != "draw" or w.dead_t <= 0.0):
		return
	var bad := w.runners[mad_at]
	if bad.out or bad.who != mad_who or bad.job == 5 or bad.st != Sim.St.RUN or bad.on_t > 0.0 or bad.has_ball:
		return
	var near := 9.0
	var by: Runner = null
	for q: Runner in w.runners:
		if q.team == bad.team or q.out or q.job == 5 or q.st != Sim.St.RUN or q.on_t > 0.0 or q.has_ball:
			continue
		if w.person(q.idx) and (q.hit_t <= 0.0 or q.hit_on != 0):       # a person has to go for it themselves
			continue
		var d := q.pos.distance_to(bad.pos)
		if d < near:
			near = d
			by = q
	if by == null:
		return
	if near > 1.25:
		if phase == Ph.STOP and mad_wait < 3.0 and w.dead_t < 0.9:
			mad_wait += Sim.DT
			w.dead_t = 0.9
		return
	if phase == Ph.PLAY:
		_whistle(w, foul_kind if foul_who >= 0 else "fight", _nearest_spot(w.ball2()))
	mad_at = -1
	fight.start(w, bad, by)


## It's over. Five minutes each, and whoever won gave their team a lift.
func fought(w: Sim, two: Array, won: int) -> void:
	why = "fighting"
	w.dead_t = r.stop_wait
	for p: Runner in two:
		if not fight.threw(p.idx):              # never threw one: nothing for them (playtest, R51)
			continue
		w.say("fight_major", 1.0, p)
		if r.penalties:
			also.append({"who": p.idx, "t": minutes("fighting") * 60.0, "big": true})
	w.say("fight_over", 1.0, two[won] if won >= 0 else null)
	w.say("fighting")
	if won < 0:
		return
	var team: int = two[won].team
	for k in (fresh[team] as Array).size():
		fresh[team][k] = minf(fresh[team][k] + float(r.fight.lift), 1.0)
	for p: Runner in w.runners:
		if p.team == team:
			p.energy = minf(p.energy + float(r.fight.lift), 1.0)


func hit_ref(w: Sim, p: Runner) -> void:
	if quiet or phase != Ph.PLAY or w.dead_t > 0.0:
		return
	_make_room(p)
	foul(w, p, "ref_hit")
	if foul_who == p.idx and foul_kind == "ref_hit":        # no waiting for this one
		_whistle(w, "ref_hit", _pen_spot(p))
		ref_hits[p.team] += 1
		if forfeit() == p.team:
			next = "over"


## Which team has been thrown out for hitting referees, or -1.
func forfeit() -> int:
	for team in 2:
		if ref_hits[team] >= int(r.ref_limit):
			return team
	return -1


func gone(team: int, who: int) -> bool:
	return hurt[team][who] == GONE


## The score as it goes in the books: a team that was thrown out can't have won.
func result() -> Array[int]:
	var out := forfeit()
	if out < 0 or score[1 - out] > score[out]:
		return score
	var books: Array[int] = [0, 0]
	books[1 - out] = int(r.forfeit_goals)
	return books


## Out for the rest of the game. Somebody else takes the spot, and sits out the five minutes for them.
func _throw_out(w: Sim, p: Runner) -> void:
	fresh[p.team][p.who] = p.energy
	hurt[p.team][p.who] = GONE
	p.who = _sixth(w, p.team) if p.job == 5 else five(p.team, w)[p.job]
	wear(p)
	p.energy = fresh[p.team][p.who]


## One penalty is on its way already. It's served too, so this one can be called.
func _make_room(p: Runner) -> void:
	if foul_who < 0 or not r.penalties:
		return
	if foul_who != p.idx or not foul_kind in MAJORS:
		also.append({"who": foul_who, "t": minutes(foul_kind) * 60.0, "big": foul_kind in MAJORS})
	foul_who = -1


## Is this one going after whoever hit their goalie?
func may_pay(p: Runner) -> bool:
	return mad_at >= 0 and _team_of(mad_at) != p.team


## Going straight for them, with the ball somewhere else.
func pays(w: Sim, p: Runner, i: SimInput) -> bool:
	if not may_pay(p) or w.ball2().distance_to(p.pos) < 2.5:
		return false
	var to := w.runners[mad_at].pos - p.pos
	var way := Vector2(i.point.x, i.point.z) - p.pos if i.has_point else i.aim
	return to.length() < 2.4 and way.length() > 0.3 and absf(way.angle_to(to)) < 0.5


func _cool_off(w: Sim) -> void:
	if mad_at < 0:
		return
	mad_t -= Sim.DT
	var p: Runner = w.runners[mad_at]
	if mad_t <= 0.0 or p.out or p.who != mad_who:           # in the box, or on the bench
		mad_at = -1


func judge_hit(w: Sim, p: Runner, q: Runner, dir: Vector2, power: float) -> void:
	hits[p.team] += 1
	if phase != Ph.PLAY or w.dead_t > 0.0:
		return
	if q.idx == mad_at and p.team != q.team:                 # that's for the goalie. The refs let one go
		mad_at = -1
		return
	var square: float = r.behind_square
	var behind := q.fwd().dot(dir) > square and Vector2.from_angle(q.back_face).dot(dir) > square - 0.25 and q.vel.dot(dir) > -1.0 and p.backs & (1 << q.idx) != 0      # and not if they only turned once you were on your way (playtest, R51)
	var boards := Rink.edge(q.pos + dir * 1.4) > -0.3
	if behind and power > (r.boarding_power if boards else r.behind_power):
		if mad_at < 0 and r.fights and not quiet and w.person(p.idx) and w.rnd() < float(r.dirty_chance):
			_anger(w, p, 1.0)
		foul(w, p, "boarding" if boards else "from_behind", q)
	elif power > w.n("hit_stumble") and q.since_ball > r.late_hit and w.carrier != q.idx and w.ball2().distance_to(q.pos) > 2.5:      # a bump that does nothing to them is let go (playtest, R48)
		foul(w, p, "interference", q)
	elif w.contact == "book" and power > w.n("hit_down") * 1.35:
		foul(w, p, "roughing", q)


func foul(w: Sim, p: Runner, kind: String, on: Runner = null) -> void:
	if quiet or phase != Ph.PLAY or foul_who >= 0 or ps >= 0 or w.dead_t > 0.0 or not r.penalties:
		return
	foul_who = p.idx
	foul_kind = kind
	foul_on = on.idx if on else -1
	w.say("foul_seen", 1.0, p)
	if r.penalty_shots and on and _alone(w, p, on):
		_whistle(w, kind, _pen_spot(p))
		next = "shot"
		return
	w.say("delayed_penalty", 1.0, p)
	if w.last_team == p.team:                 # their ball: blow it now
		_whistle(w, kind, _pen_spot(p))


## Delay of game (playtest, R46), the way the rule book has it. who = -1: a teammate sits it out, for the goalie. False = it isn't one, so the usual whistle goes.
func _delay(w: Sim, kind: String, who: int, team: int, at: Vector2) -> bool:
	if quiet or not r.penalties or ps >= 0 or phase != Ph.PLAY or w.dead_t > 0.0:
		return false
	if who < 0 or w.runners[who].out:
		for job: int in [2, 1, 4, 3, 0]:
			if not w.runners[team * 5 + job].out:
				who = team * 5 + job
				break
	if who < 0 or who == foul_who:
		return false
	if foul_who >= 0:                              # there was one on its way already: both go
		also.append({"who": who, "t": minutes(kind) * 60.0, "big": false})
		_whistle(w, foul_kind, at)
		return true
	foul_who = who
	foul_kind = kind
	foul_on = -1
	if kind == "delay_out":
		w.say("foul_seen", 1.0, w.runners[who])
	_whistle(w, kind, at)
	return true


## Swung at behind their own blue line and out behind it too, with nothing in between. Not into the benches (Art. 101 c).
func _sent_out(w: Sim) -> bool:
	if w.sent_by < 0:
		return false
	var a := w.runners[w.sent_by].att
	return w.sent_x * a < -Rink.BLUE and w.bpos.x * a <= -Rink.BLUE and not (w.bpos.z > 0.0 and absf(w.bpos.x) < float(r.bench_to))


## A goalie on the ball, and nobody of theirs around: they have to play it (Art. 99 b).
func _sitting_on_it(w: Sim) -> void:
	for g: Goalie in w.goalies:
		var near := g.hold <= 0.0 or g.flat_t > 0.0
		for p: Runner in w.runners:
			near = near or p.team != g.team and not p.out and p.pos.distance_to(g.pos) < float(r.sit_near)
		sat[g.team] = 0.0 if near else sat[g.team] + Sim.DT
		if sat[g.team] > float(r.sit_most):
			sat[g.team] = 0.0
			_delay(w, "delay_hold", -1, g.team, Vector2(g.side * SPOT_X, _near_z(w.bpos.z)))
			return


# ---------------------------------------------------------------- a net off its pegs
## Somebody goes into it hard. `at` from the middle of the net, going = how fast and which way.
func into_net(w: Sim, p: Runner, side: float, at: Vector2, going: Vector2) -> void:
	if quiet or phase != Ph.PLAY or w.dead_t > 0.0 or ps >= 0 or net_off != 0.0:
		return
	if w.rnd() > float(r.net_off_chance) * minf(going.length() / w.n("net_off_from") - 0.5, 1.5):
		return
	net_off = side
	net_was = Transform3D.IDENTITY
	var far := going.limit_length(8.0) * float(r.net_off_slide)
	net_to = Vector3(far.x, far.y, clampf(at.cross(going) * 0.14, -0.5, 0.5))
	var by := p.team
	if p.st in [Sim.St.THROWN, Sim.St.STUMBLE, Sim.St.PINNED, Sim.St.DOWN] and p.struck >= 0 and w.tick - p.struck_at < 120:      # put in there by somebody else
		by = p.struck
	var theirs := by if att[by] != side else -1      # the team whose net it is did it themselves
	net_t = float(r.net_off_goal) if theirs >= 0 and w.bpos.x * side > 0.0 else 0.0
	w.say("net_loose", clampf(going.length() / 8.0, 0.4, 1.0), p)
	spot = Vector2(side * SPOT_X, _near_z(w.bpos.z)) if theirs >= 0 else _back_out(w, by)
	if net_t <= 0.0:
		_whistle(w, "net_off", spot)


func _net_whistle(w: Sim) -> void:
	if net_off == 0.0:
		return
	net_t -= Sim.DT
	if net_t <= 0.0:
		_whistle(w, "net_off", spot)


func _slide_net() -> void:
	if net_off == 0.0 or quiet:
		return
	var k := 1.0 - exp(-Sim.DT * 9.0)
	net_x = lerpf(net_x, net_to.x, k)
	net_y = lerpf(net_y, net_to.y, k)
	net_turn = lerpf(net_turn, net_to.z, k)


## From where the net belongs to where it is.
func net_place() -> Transform3D:
	var c := Vector3(net_off * Rink.GOAL_X, 0, 0)
	return Transform3D(Basis(Vector3.UP, -net_turn), c + Vector3(net_x, 0, net_y)) * Transform3D(Basis.IDENTITY, -c)


func high_broom(w: Sim, p: Runner) -> void:
	if phase != Ph.PLAY or quiet:
		return
	if r.penalties and foul_who < 0:           # one already on its way stands
		foul_who = p.idx
		foul_kind = "high_broom"
		foul_on = -1
		w.say("foul_seen", 1.0, p)
	_whistle(w, "high_broom", _pen_spot(p))


func _pen_spot(p: Runner) -> Vector2:
	return Vector2(-p.att * SPOT_X, _near_z(p.pos.y))


func _count_out(w: Sim, team: int) -> int:
	var c := 0
	for k in pens.size():
		if _team_of(pens[k].who) == team and _serving(k) and w.runners[pens[k].who].out:
			c += 1
	return c


func _serving(k: int) -> bool:                 # at most two a side at once, a third waits their turn in the box. And somebody with two does one after the other
	var ahead: Array[Dictionary] = []
	for j in k:
		if _team_of(pens[j].who) != _team_of(pens[k].who):
			continue
		if _same(pens[j], pens[k]):
			return false
		if not ahead.any(_same.bind(pens[j])):
			ahead.append(pens[j])
	return ahead.size() < 2


## Two penalties for the same one?
func _same(a: Dictionary, b: Dictionary) -> bool:
	return a.man == b.man if a.has("man") and b.has("man") else a.who == b.who


## Somebody is waiting for their turn: whoever's penalty ends now doesn't come back on, there'd be too many (playtest, R47).
func next_in_line(team: int) -> bool:
	for k in pens.size():
		if _team_of(pens[k].who) == team and not _serving(k):
			return true
	return false


func _team_of(idx: int) -> int:
	return idx / 5 if idx < 10 else idx - 10


func _back_on(w: Sim, k: int) -> void:
	if quiet:
		return
	_name_them(w)
	var over := pens[k]
	var p: Runner = w.runners[over.who]
	var busy: Array[Dictionary] = []
	for j in pens.size():
		if _serving(j):
			busy.append(pens[j])
	pens.remove_at(k)
	for j in pens.size():
		var o := pens[j]
		if _team_of(o.who) != p.team or not _serving(j) or busy.any(func(q: Dictionary) -> bool: return is_same(q, o)):
			continue
		if _same(o, over):                         # their next one starts
			o.who = over.who                       # on the spot they left empty, which can be another one than when they got it (R48)
			return
		var on := _plays(w, p.team, o.man)
		if on and on.job < 5:                      # nobody to play for them, so they were still out there: they go now, and this one comes back
			o.who = on.idx
		elif not stays_out(w, p):                  # they were in the box already, with somebody playing for them. That goes on: this one's spot stays empty instead
			_wears(w, p, o.man)
			o.who = p.idx
			moved[p.idx] = true
			return
		else:                                      # the one position somebody plays all game comes back on, so another spot is empty
			var q: Runner = w.runners[o.who]
			for job in 5:
				if q.out:
					q = w.runners[p.team * 5 + job]
			_send_off(w, q)
			_wears(w, q, o.man)
			o.who = q.idx
			moved[q.idx] = true
	w.say("penalty_over", 1.0, p)
	_fill(w)


## The spot a person has for the whole game, and it's this one?
func stays_out(w: Sim, p: Runner) -> bool:
	return w.human_team == [p.team] and p.job == int(r.get("stay", -1))


func _wears(w: Sim, p: Runner, who: int) -> void:
	fresh[p.team][p.who] = p.energy
	p.who = who
	wear(p)
	p.energy = fresh[p.team][who]


## The extra player got one: somebody else sits, the goalie is coming back anyway.
func _for_extra(w: Sim, idx: int) -> int:
	var team := _team_of(idx)
	for job: int in [2, 1, 4, 3, 0]:
		var p: Runner = w.runners[team * 5 + job]
		if not p.out and not _sits(w, team, p.who):
			return p.idx
	return team * 5


func _name_them(w: Sim) -> void:
	for o in pens:
		if not o.has("man"):
			o.man = w.runners[o.who].who


## Who's on the ice: five a side (three in overtime), less anyone in the box, but never fewer than three (two in overtime).
func _fill(w: Sim) -> void:
	_name_them(w)
	var full: int = 3 if half >= 3 else int(r.get("skaters", 5))      # every overtime, not only the first (playtest, R35)
	for team in 2:
		var box: Array[int] = []
		for k in pens.size():
			if _team_of(pens[k].who) == team and _serving(k) and not int(pens[k].who) in box:
				box.append(int(pens[k].who))
		var room := maxi(full - box.size(), 2 if full == 3 else 3)
		for job: int in [0, 1, 3, 2, 4]:
			var p: Runner = w.runners[team * 5 + job]
			var on := room > 0 and not p.idx in box
			if on:
				room -= 1
			if on and p.out:
				p.out = false
				p.pos = Rink.box_door(team)                # out through the door of the penalty box
				p.on_t = r.door
				for q: Runner in w.runners:                # two at once: one behind the other
					if q != p and not q.out and q.on_t > 0.0 and q.pos.distance_to(p.pos) < 0.5:
						p.on_t = 1.2
				p.lost_t = p.on_t
				p.face = PI * 0.5
				p.back_face = p.face
				p.vel = Vector2.ZERO
				p.st = Sim.St.RUN
				if stays_out(w, p):                # you're back
					w.set_ctrl(0, p.idx)
			elif not on and not p.out:
				_send_off(w, p)


func _send_off(w: Sim, p: Runner) -> void:
	if p.out:
		return
	p.out = true
	p.pos = Vector2(-p.att * (2.0 + p.job), Rink.HALF_WID + 0.9)
	p.vel = Vector2.ZERO
	p.has_ball = false
	for h in w.human_team.size():
		if w.ctrl_of(h) == p.idx:
			w.swap_to_ball(h)


# ---------------------------------------------------------------- stopping and starting
func _near_z(z: float) -> float:
	return SPOT_Z if z >= 0.0 else -SPOT_Z


func _nearest_spot(at: Vector2) -> Vector2:
	var best := Vector2.ZERO
	var near := at.length() + 3.0
	for x: float in [-SPOT_X, -NEUTRAL_X, NEUTRAL_X, SPOT_X]:
		for z: float in [-SPOT_Z, SPOT_Z]:
			var d := at.distance_to(Vector2(x, z))
			if d < near:
				near = d
				best = Vector2(x, z)
	return best


## The ball left the ice, or hit the roof: the nearest dot. But whoever put it out there gets nothing for it: out of their attacking end the face-off
## is on their own side of the red line, the dot just past it (playtest, R50; Art. 61 a and 69 a). Off the goal frame it counts as the goalie's (69 b). Not for a ball lying on the net: that stays in that end (D232).
func _out_spot(w: Sim, faulty := true) -> Vector2:
	var at := _nearest_spot(Vector2(clampf(w.bpos.x, -SPOT_X, SPOT_X), w.bpos.z))
	if faulty and w.last_team >= 0 and w.off_frame == 0 and w.bpos.x * att[w.last_team] > 0.0:
		return _back_out(w, w.last_team)
	return at


## A team did something wrong in the attack: the dot on their own side of the red line, on the side of the rink where the ball is (playtest, R50 and R51; Art. 61 a).
func _back_out(w: Sim, team: int) -> Vector2:
	return Vector2(-att[team] * NEUTRAL_X, _near_z(w.bpos.z))


func _whistle(w: Sim, reason: String, at: Vector2, by: Runner = null) -> void:
	if phase != Ph.PLAY or quiet:
		return
	w.say("whistle")
	w.say(reason, 1.0, w.runners[foul_who] if foul_who >= 0 and reason == foul_kind else (w.runners[hurt_who] if reason == "hurt" else by))
	why = reason
	spot = at
	next = "draw"
	phase = Ph.STOP
	mood = _mood(w) if foul_who >= 0 and foul_who < 10 and foul_kind != "ref_hit" else 0
	w.dead_t = r.stop_wait
	w.free_ball(null)


# ---------------------------------------------------------------- getting hurt
## Knocked flat by something hard. Once in a while they don't get up, and play is stopped for them.
func may_hurt(w: Sim, p: Runner, power: float, by := -1) -> void:
	var over := power - float(r.hurt_from)
	if quiet or not r.injuries or phase != Ph.PLAY or w.dead_t > 0.0 or ps >= 0 or hurt_who >= 0 or p.job == 5 or over <= 0.0:
		return
	if w.rnd() < minf(over * float(r.hurt_chance), 0.5) and _fit(p.team) > 6:
		hurt_who = p.idx
		hurt_by = by
		hurt_t = r.hurt_wait
		w.say("hurt_seen", 1.0 if power >= float(r.hurt_huge) else 0.5, p)
		for h in w.human_team.size():              # nobody wants to play somebody who's lying there
			if w.ctrl_of(h) == p.idx and not stays(w, h):
				w.swap_to_ball(h)


## Over the boards: whoever is playing them gets a teammate until they're back.
func went_over(w: Sim, p: Runner) -> void:
	for h in w.human_team.size():
		if w.ctrl_of(h) == p.idx and not stays(w, h):
			w.swap_to_ball(h)


func _fit(team: int) -> int:
	return (hurt[team] as Array).filter(func(t: float) -> bool: return t <= 0.0).size()


func _stay_down(w: Sim) -> void:
	var p := w.runners[hurt_who]
	if p.st == Sim.St.DOWN:
		p.st_t = maxf(p.st_t, p.up_time(w) + 0.3)
	if phase != Ph.PLAY or w.dead_t > 0.0:
		return
	hurt_t -= Sim.DT
	if hurt_t <= 0.0 and (hurt_t <= -float(r.hurt_most) or _safe_to_stop(w)):
		if foul_who >= 0:                          # the penalty for it, or for something else, is called at the same time
			_whistle(w, foul_kind, _nearest_spot(w.ball2()))
		else:
			_whistle(w, "hurt", _nearest_spot(w.ball2()))


## For somebody who's hurt: right away between the blue lines. In an end, once the team defending it has the ball, so nobody loses a chance (playtest, R37).
func _safe_to_stop(w: Sim) -> bool:
	if absf(w.bpos.x) <= float(r.hurt_zone):
		return true
	var there := 0 if att[0] * w.bpos.x < 0.0 else 1      # whose end it is
	if w.held():
		return true
	return w.carrier >= 0 and w.runners[w.carrier].team == there


## Broomballs go hard in the cold, and a big enough swing can split one. A new ball comes in at the nearest dot.
func hard_hit(w: Sim, speed: float) -> void:
	var over := (speed - float(r.break_speed)) / 10.0
	if phase != Ph.PLAY or over <= 0.0:
		return
	if w.rnd() < over * float(r.break_chance) * float(r.rinks.get(r.rink, 1.0)) and not quiet:
		w.shot_live = false
		_whistle(w, "ball_broke", _nearest_spot(w.ball2()))
		w.bvel *= 0.2


## The simulation asks to stop play (ball over the glass). False = ignore it.
func on_stop(w: Sim, reason: String) -> bool:
	if phase == Ph.PLAY:
		var at := _out_spot(w, reason in ["out", "roof"])
		if reason == "out" and _sent_out(w) and _delay(w, "delay_out", w.sent_by, _team_of(w.sent_by), at):
			return false
		_whistle(w, reason, at)
	return false


func after_stop(w: Sim) -> void:
	if phase == Ph.OVER:
		return
	if quiet:
		w.dead_t = 0.03                            # wait for the host's line-up
		return
	if ps >= 0:                                    # the shot's over: everyone back on
		ps = -1
		for p: Runner in w.runners:
			p.out = p.job == 5
		_fill(w)
	if hurt_who >= 0:                              # helped off: somebody else takes the spot
		var hp := w.runners[hurt_who]
		hurt[hp.team][hp.who] = float(r.hurt_minutes) * 60.0
		hurt_who = -1
	if foul_who >= 0 and foul_kind == "ref_hit":
		_throw_out(w, w.runners[foul_who])
	if foul_who >= 0 and next == "shot":
		foul_who = -1
		_start_shot(w)
		return
	if foul_who >= 10:
		foul_who = _for_extra(w, foul_who)
	if foul_who >= 0:
		pens.append({"who": foul_who, "t": _sentence(), "big": foul_kind in MAJORS, "more": mood == 3})
		foul_who = -1
		mood = 0
		_fill(w)
	if not also.is_empty():
		for o in also:
			if o.who >= 10:
				o.who = _for_extra(w, o.who)
			pens.append(o)
			_name_them(w)
		also.clear()
		_fill(w)
	if next == "over":
		_finish(w)
		return
	if next == "half":
		half += 1
		clock = float(r.half_minutes if half < 3 else r.ot_minutes) * 60.0
		if half < 3:                               # no changing ends for overtime (playtest; Art. 43 c)
			att = [-att[0], -att[1]]
		_sides(w)
		if half == 3:
			pens.clear()
		for g: Goalie in w.goalies:
			g.off = Goalie.IN
		_fill(w)
	if next == "centre":
		for g: Goalie in w.goalies:
			g.off = Goalie.IN
	_lines(w)
	_setup_draw(w, Vector2.ZERO if next in ["centre", "half"] else spot)


## Lines change at the whistle: tired ones sit.
func _lines(w: Sim) -> void:
	_rest_now(w)
	for team in 2:
		var size: int = (teams[team].players as Array).size() / 5
		var sum := 0.0
		for k in 5:
			sum += fresh[team][line[team] * 5 + k]
		if size > 1 and sum / 5.0 < r.change_below:
			line[team] = (line[team] + 1) % size
			w.say("line_change", 1.0, w.runners[team * 5])
	_dress(w)


func _rest_now(w: Sim) -> void:
	for p: Runner in w.runners:
		if p.job < 5 or not p.out:
			fresh[p.team][p.who] = p.energy


func _period_over(w: Sim) -> void:
	if quiet:
		return
	w.say("buzzer")
	phase = Ph.BREAK
	w.free_ball(null)
	w.dead_t = r.break_wait
	if half == 1:
		why = "half_time"
		next = "half"
	elif score[0] != score[1]:
		next = "over"
		why = "final"
	elif half == 2 or not r.ot_can_tie:
		why = "overtime"
		next = "half"
	else:
		next = "over"
		why = "final"
	w.say(why)


func _finish(w: Sim) -> void:
	phase = Ph.OVER
	var end := result()
	won_by = -1 if end[0] == end[1] else (0 if end[0] > end[1] else 1)
	why = "final"
	w.dead_t = 0.0
	w.say("game_over")


# ---------------------------------------------------------------- staying as one player
## True while this person is playing one position all game (and isn't in the box).
func stays(w: Sim, h: int) -> bool:
	var at := w.ctrl_of(h)
	return int(r.get("stay", -1)) >= 0 and w.human_team.size() == 1 and at >= 0 and not w.runners[at].out


# ---------------------------------------------------------------- changing during play
## The gate in the boards at each team's bench.
static func door(team: int) -> Vector2:
	return Vector2(-4.0 if team == 0 else 4.0, Rink.HALF_WID - 1.2)


## Send the next line on. Each one swaps at the bench, and anybody who doesn't get there changes at the whistle.
func change(w: Sim, team: int) -> void:
	var size: int = (teams[team].players as Array).size() / 5
	if quiet or size < 2 or ps >= 0 or phase == Ph.OVER:
		return
	for p: Runner in w.runners:
		if p.team == team and p.job < 5 and not p.out and p.who != _wanted(w, p):
			return                                 # still busy with the last one
	line[team] = (line[team] + 1) % size
	w.say("change", 1.0, w.runners[team * 5])


static var ON_Z := 12.0:
	get: return Rink.HALF_WID - 0.5


## Over the boards. They're no use to anybody until both feet are down.
func _climb_on(p: Runner) -> void:
	p.on_t = r.climb
	p.lost_t = r.climb
	p.pos.y = ON_Z
	p.vel = Vector2.ZERO
	p.face = -PI * 0.5
	p.back_face = p.face
	p.st = Sim.St.RUN


## Is this one on their way off?
func leaving(w: Sim, p: Runner) -> bool:
	if quiet or p.out or p.has_ball:
		return false
	return w.goalies[p.team].off == Goalie.WANTED if p.job == 5 else p.who != _wanted(w, p)


func _at_door(p: Runner) -> bool:
	return p.pos.y > Rink.HALF_WID - 2.2 and absf(p.pos.x - door(p.team).x) < 5.0


func _changes(w: Sim) -> void:
	for p: Runner in w.runners:
		if not leaving(w, p) or not _at_door(p):
			continue
		if p.job == 5:
			var g := w.goalies[p.team]
			fresh[p.team][p.who] = p.energy
			_send_off(w, p)
			g.off = Goalie.RETURNING
			g.pos = door(p.team)
			w.say("goalie_back", 1.0, w.runners[p.team * 5])
		else:
			fresh[p.team][p.who] = p.energy
			p.who = _wanted(w, p)
			wear(p)
			p.energy = fresh[p.team][p.who]
			p.stamina = 1.0
			p.winded = false
			_climb_on(p)
			w.say("sub", 1.0, p)


# ---------------------------------------------------------------- the goalie off for an extra player
func empty_net(w: Sim, team: int) -> bool:
	return w.goalies[team].off != Goalie.IN


func pull(w: Sim, team: int) -> void:
	var g := w.goalies[team]
	if ps >= 0 or g.hold > 0.0 or phase == Ph.OVER:
		return
	if half >= 3 and g.off == Goalie.IN and not (foul_who >= 0 and _team_of(foul_who) != team):      # not in overtime, unless the other team has a penalty coming: then nobody can score on them (playtest)
		return
	g.off = [Goalie.LEAVING, Goalie.RETURNING, Goalie.WANTED, Goalie.OFF, Goalie.LEAVING][g.off]
	if g.off == Goalie.LEAVING:
		w.say("goalie_off", 1.0, w.runners[team * 5])
	elif g.off == Goalie.WANTED:
		for h in w.human_team.size():
			if w.ctrl_of(h) == 10 + team:
				w.swap_to_ball(h)


## A penalty is on its way: as soon as the guilty team has the ball it's blown, so the goalie isn't needed. Off for an extra attacker, by itself, for people too.
func _sixth_on_delay(w: Sim) -> void:
	if quiet:
		return
	for team in 2:
		var g := w.goalies[team]
		var mine := foul_who >= 0 and _team_of(foul_who) != team and foul_kind != "ref_hit"
		if mine and not auto_off[team] and g.off == Goalie.IN and g.flat_t <= 0.0 and g.st != Goalie.DIVE and w.last_team == team and w.bpos.x * att[team] > float(r.delay_pull_from):
			pull(w, team)
			auto_off[team] = g.off == Goalie.LEAVING
		elif not mine and auto_off[team]:
			auto_off[team] = false
			if g.off in [Goalie.LEAVING, Goalie.OFF]:
				pull(w, team)


func extra_on(w: Sim, team: int) -> void:
	var p := w.runners[10 + team]
	p.who = _sixth(w, team)
	wear(p)
	p.energy = fresh[team][p.who]
	p.stamina = 1.0
	p.out = false
	p.att = att[team]
	_stand(p, door(team))
	w.say("sub", 1.0, p)


## At a whistle everybody has time to get where they're going.
func _goalies_settle(w: Sim, at: Vector2) -> void:
	for g: Goalie in w.goalies:
		if auto_off[g.team]:                       # that was only until the whistle
			auto_off[g.team] = false
			g.off = Goalie.IN
		if half >= 3 and not quiet:
			g.off = Goalie.IN
		if g.off != Goalie.IN and not quiet and not g.team in w.human_team and at.x * att[g.team] < -NEUTRAL_X - 0.1:      # a face-off in their own end: the computer wants its goalie there (playtest)
			g.off = Goalie.IN
		if g.off == Goalie.LEAVING:
			g.off = Goalie.OFF
		elif g.off != Goalie.OFF:
			g.off = Goalie.IN
		g.reset()
		var p := w.runners[10 + g.team]
		if g.off == Goalie.OFF:
			g.pos = Vector2(door(g.team).x, Rink.HALF_WID + 0.9)
			if p.out:
				extra_on(w, g.team)
		elif not p.out:
			_send_off(w, p)


## What a computer team's bench decides. People run their own.
func _coach(w: Sim) -> void:
	if quiet or w.tick % 30 != 0:
		return
	for team in 2:
		if team in w.human_team:
			continue
		var x := w.bpos.x * att[team]
		var down := score[1 - team] - score[team]
		var g := w.goalies[team]
		if g.off == Goalie.IN and half == 2 and (down == 1 or down == 2) and clock < float(r.pull_left) * down and x > float(r.pull_from) and w.last_team == team and foul_who < 0:
			pull(w, team)
		elif g.off == Goalie.LEAVING and not auto_off[team] and x < 0.0 and w.last_team != team:      # lost it before the goalie was at the bench: back in net
			pull(w, team)
		elif g.off in [Goalie.LEAVING, Goalie.OFF] and down <= 0 and not auto_off[team]:
			pull(w, team)
		if x > 9.0 and w.last_team == team:
			var sum := 0.0
			for k in 5:
				sum += w.runners[team * 5 + k].energy
			if sum / 5.0 < r.change_flying:
				change(w, team)


# ---------------------------------------------------------------- penalty shots
## Fouled from behind on the way in, with nobody but the goalie left.
func _alone(w: Sim, p: Runner, q: Runner) -> bool:
	if q.since_ball > 0.6 or q.pos.x * q.att < r.shot_from or q.pos.x * q.att > Rink.GOAL_X or empty_net(w, p.team):
		return false
	var goal := Vector2(Rink.GOAL_X * q.att, 0)
	var far := q.pos.distance_to(goal)
	for o: Runner in w.runners:
		if o.team != q.team and not o.out and o.pos.distance_to(goal) < far - (0.2 if o == p else -0.3):
			return false
	return true


func _start_shot(w: Sim) -> void:
	var s := w.runners[foul_on]
	ps = s.team
	ps_t = 0.0
	for g: Goalie in w.goalies:
		g.off = Goalie.IN
		g.reset()
	for p: Runner in w.runners:
		if p != s:
			p.out = true
			p.has_ball = false
			p.pos = Vector2(-p.att * (2.0 + p.job), Rink.HALF_WID + 0.9)
			p.vel = Vector2.ZERO
	w.free_ball(null)
	_stand(s, Vector2(-s.att * 1.6, 0))
	s.stamina = 1.0
	s.winded = false
	phase = Ph.PLAY
	drawn = true
	since_drop = 5.0
	offs = [false, false]
	ice = -1
	off_up = -1
	wait_hold = 0.0
	spot = Vector2.ZERO
	w.dead_t = 0.0
	w.shot_live = false
	w.bpos = Vector3(-s.att * 0.8, w.n("ball_radius"), 0)
	w.bvel = Vector3.ZERO
	w.last_touch = ""
	w.last_by = -1
	w.last_team = -1
	w.last_of = [[-1, -1], [-1, -1]]
	if not w.person(s.idx):                        # if nobody is them already, somebody on their team is
		var h := w.human_team.find(ps)
		if h >= 0:
			w.set_ctrl(h, s.idx)
	place_refs(w)
	w.say("lineup")
	w.say("penalty_shot", 1.0, s)


func _shot(w: Sim) -> void:
	ps_t += Sim.DT
	if quiet or w.dead_t > 0.0:
		return
	var a := att[ps]
	var most: float = r.shot_seconds
	if w.last_touch == "goalie" or w.carrier < 0 and w.bvel.x * a < -1.5:      # stopped, or coming back: a moment to see where it goes
		ps_t = maxf(ps_t, most - 0.6)
	if ps_t >= most or w.goalies[1 - ps].hold > 0.0 or w.bpos.x * a > Rink.GOAL_X + 0.1:
		_whistle(w, "shot_over", Vector2(a * SPOT_X, _near_z(w.bpos.z)))
