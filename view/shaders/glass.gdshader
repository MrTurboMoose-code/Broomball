shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;
uniform sampler2D detail : filter_linear_mipmap, repeat_enable;
uniform sampler2D around : filter_linear_mipmap, repeat_enable;
varying vec3 at;
varying vec3 n;
uniform vec3 knock = vec3(0.0);          // where somebody was just put into the boards
uniform vec3 shove = vec3(0.0);          // and how far that has them moving right now
#include "res://view/shaders/see.gdshaderinc"
void vertex() {
	vec3 w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float near = exp(-dot(w.xz - knock.xz, w.xz - knock.xz) * 0.16);
	VERTEX += inverse(mat3(MODEL_MATRIX)) * shove * near * clamp(w.y * 0.6, 0.0, 1.8);
	at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; n = NORMAL; see_from = at;
}
void fragment() {
	vec3 eye = normalize(at - CAMERA_POSITION_WORLD); vec3 nn = normalize(n); float c = abs(dot(eye, nn));
	float f = 0.04 + 0.6 * pow(1.0 - c, 4.0);
	vec3 d = reflect(eye, nn);
	vec3 m = min(textureLod(around, vec2(atan(d.x, -d.z) / TAU + 0.5, acos(clamp(d.y, -1.0, 1.0)) / PI), 2.0).rgb, vec3(3.0));
	float mark = smoothstep(0.35, 0.9, texture(detail, vec2(UV.x * 0.4, at.y * 0.35)).b) * 0.10 * (1.0 - smoothstep(1.1, 2.6, at.y));
	float seam = 1.0 - smoothstep(0.0, 0.012, min(fract(UV.x * 0.5), 1.0 - fract(UV.x * 0.5)));
	float top = smoothstep(3.17, 3.195, at.y);
	ALBEDO = mix(m, vec3(0.75, 0.9, 0.88), clamp(mark * 3.0 + top, 0.0, 1.0));
	ALPHA = clamp(f + mark + seam * 0.2 + top * 0.5, 0.0, 0.8) * (1.0 - 0.8 * see_much(CAMERA_POSITION_WORLD));
}
