shader_type canvas_item;
// An old film: faded, a bit brown, with grain, dark corners and now and then a scratch. Under the score and the menus.
uniform sampler2D screen : hint_screen_texture, repeat_disable, filter_linear;
uniform float much = 1.0;
float dice(vec2 p) { return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453); }
void fragment() {
	float beat = floor(TIME * 14.0);
	vec2 uv = SCREEN_UV + vec2(0.0, (dice(vec2(beat, 3.0)) - 0.5) * 0.0012 * much);
	vec3 c = texture(screen, uv).rgb;
	float g = dot(c, vec3(0.30, 0.59, 0.11));
	vec3 old = mix(vec3(0.07, 0.045, 0.025), vec3(1.0, 0.94, 0.80), smoothstep(0.0, 1.0, g * 1.02));
	c = mix(c, old, 0.58 * much);
	c += (dice(floor(FRAGCOORD.xy / 2.0) + beat * 7.0) - 0.5) * 0.075 * much;
	vec2 q = SCREEN_UV - 0.5;
	c *= 1.0 - smoothstep(0.22, 0.62, dot(q, q) * 1.5) * 0.62 * much;
	c *= 1.0 + (dice(vec2(beat, 9.0)) - 0.5) * 0.035 * much;
	float line = dice(vec2(floor(TIME * 3.0), 5.0));
	if (dice(vec2(floor(TIME * 3.0), 6.0)) > 0.72) c += (1.0 - smoothstep(0.0, 0.0008, abs(SCREEN_UV.x - line))) * 0.14 * much;
	COLOR = vec4(c, 1.0);
}
