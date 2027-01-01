shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;
// A glass dome: thin seams, and a bit of the building in it where you look along it. Only the far side shows, so it's never between you and the game.
uniform sampler2D around : filter_linear_mipmap, repeat_enable;
uniform float top = 3.2;
varying vec3 at;
void vertex() { at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	vec3 eye = normalize(at - CAMERA_POSITION_WORLD);
	vec3 n = normalize(cross(dFdx(at), dFdy(at)));
	vec3 mid = vec3(clamp(at.x, -12.0, 12.0), 0.0, 0.0);
	if (dot(n, at - mid) < 0.0) n = -n;                  // outward
	if (dot(eye, n) < 0.02) discard;                     // the near side
	float c = abs(dot(eye, n));
	vec3 d = reflect(eye, n);
	vec3 m = min(textureLod(around, vec2(atan(d.x, -d.z) / TAU + 0.5, acos(clamp(d.y, -1.0, 1.0)) / PI), 2.5).rgb, vec3(2.0));
	float u = abs(fract(UV.x / 6.0 + 0.5) - 0.5) * 6.0, v = abs(fract(UV.y * 4.0 + 0.5) - 0.5);
	float seam = max(1.0 - smoothstep(0.04, 0.04 + fwidth(UV.x) * 1.5, u), 1.0 - smoothstep(0.010, 0.010 + fwidth(UV.y * 4.0) * 1.5, v)) * step(top - 0.02, at.y);
	ALBEDO = mix(m + vec3(0.02, 0.05, 0.06), vec3(0.62, 0.74, 0.80), seam);
	ALPHA = clamp((0.08 + 0.40 * pow(1.0 - c, 3.0)) * smoothstep(1.1, 3.4, at.y) + seam * 0.62, 0.0, 0.75);
}
