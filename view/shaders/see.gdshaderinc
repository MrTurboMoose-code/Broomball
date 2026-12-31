// The boards between the camera and the ball turn see-through (playtest, R46). Arena.see_through sets these.
uniform vec4 see = vec4(0.0);         // where the ball is (x, z), and where the look at it goes over the boards (x, z)
uniform float see_on = 0.0;           // how much of this there is right now
varying vec3 see_from;
const float SEE_ALL = 3.0;            // this close to that spot it's clear, and from the second on it isn't at all (m)
const float SEE_NONE = 5.4;

float see_much(vec3 eye) {
	if (see_on <= 0.0) { return 0.0; }
	float between = smoothstep(-0.05, 0.15, dot(see_from.xz - see.xy, normalize(eye.xz - see.xy)));      // only what's on the camera's side of the ball
	return see_on * between * (1.0 - smoothstep(SEE_ALL, SEE_NONE, distance(see_from.xz, see.zw)));
}
