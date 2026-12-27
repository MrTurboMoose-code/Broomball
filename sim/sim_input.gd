class_name SimInput
extends RefCounted
## One tick of one player's intentions. x = up the rink, y = across it (screen right).

var move := Vector2.ZERO
var aim := Vector2.ZERO
var has_point := false        ## mouse: an exact place to aim at
var point := Vector3.ZERO
var side := 0.0               ## -1 / +1 moves the ball to that side, 0 = leave it
var sprint := false
var shield := false
var wrist := false
var windup := false
var release_shot := false
var pass_power := -1.0        ## 0..1 on the tick the button is let go, otherwise -1
var flip_power := -1.0
var kick := false
var dive := false
var knee := false             ## held: hand-pass trick shot, let go to sweep
var poke := false             ## the tick it's pressed, without the ball
var swap := false             ## change to the teammate nearest the ball
var change := false           ## send the next line on
var tactic := false           ## the next way of defending
var pull := false             ## goalie off for an extra player, or back in


func copy() -> SimInput:
	var o := SimInput.new()
	o.move = move; o.aim = aim; o.has_point = has_point; o.point = point; o.side = side; o.sprint = sprint; o.shield = shield
	o.wrist = wrist; o.windup = windup; o.release_shot = release_shot; o.pass_power = pass_power; o.flip_power = flip_power
	o.kick = kick; o.dive = dive; o.knee = knee; o.poke = poke; o.swap = swap; o.change = change; o.pull = pull; o.tactic = tactic
	return o


## Same held buttons, but none of the one-off presses. Used when a tick has to be guessed.
func held_only() -> SimInput:
	var o := copy()
	o.wrist = false; o.release_shot = false; o.pass_power = -1.0; o.flip_power = -1.0
	o.kick = false; o.dive = false; o.poke = false; o.swap = false; o.change = false; o.pull = false; o.tactic = false
	return o
