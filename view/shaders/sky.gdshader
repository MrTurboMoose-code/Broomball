shader_type spatial;
render_mode unshaded, cull_front, shadows_disabled, fog_disabled;
// The far shore and the sky. How high up goes from 4 degrees below level to straight up; the lowest 28 degrees get 70% of the picture (tools/gen_places_art.py).
uniform sampler2D view : source_color, filter_linear, repeat_enable;
uniform float level = 1.0;
varying vec3 at;
void vertex() { at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	vec3 d = normalize(at - vec3(0.0, 4.0, 0.0));
	float up = degrees(asin(clamp(d.y, -1.0, 1.0)));
	float t = up < 24.0 ? max(up + 4.0, 0.0) / 28.0 * 0.7 : 0.7 + (up - 24.0) / 66.0 * 0.3;
	ALBEDO = textureLod(view, vec2(atan(d.x, -d.z) / TAU + 0.5, clamp(1.0 - t, 0.001, 0.999)), 0.0).rgb * level;
}
