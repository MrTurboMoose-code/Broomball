shader_type spatial;
// Two-piece helmet. UV is which way that spot faces from the middle of the head (across, back), UV2 is (up, 1 on the padding inside). Same shapes as shell() in tools/blender/player.py
uniform vec3 paint : source_color = vec3(0.9);
uniform vec3 dark : source_color = vec3(0.015, 0.015, 0.018);
uniform vec3 mark : source_color = vec3(0.05);              // the numbers front and back
uniform sampler2D print : source_color, filter_linear_mipmap_anisotropic, hint_default_transparent;
uniform sampler2D grain : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform bool numbered = false;
float slot(vec3 d, float x, float a, float b, float wide) { float y = clamp(d.y, a, b); return wide - length(vec2(abs(d.x) - x - 0.05 * (1.0 - d.z), d.y - y)); }
float cover(float inside) { float f = fwidth(inside) + 1e-5; return smoothstep(-f, f, inside); }
void fragment() {
	vec3 d = normalize(vec3(UV, UV2.x));
	vec3 c = paint * 0.86;
	float hole = max(max(slot(d, 0.215, -0.56, -0.20, 0.034), slot(d, 0.215, 0.30, 0.62, 0.034)), max(slot(d, 0.46, -0.40, -0.06, 0.030), slot(d, 0.46, 0.30, 0.52, 0.030)));
	hole = d.z > 0.25 ? hole : -1.0;
	float seam = d.y - (0.10 + 0.20 * max(0.0, 0.75 - d.z));                              // where the front half lies over the back
	float shade = 1.0 - 0.55 * smoothstep(0.030, 0.0, seam) * step(0.0, seam) - 0.18 * smoothstep(0.05, 0.0, abs(hole)) * step(hole, 0.0);
	// a slider on either side, and the screws
	float screws = 9.0;
	for (int k = 0; k < 3; k++) { vec2 at = vec2[](vec2(-0.40, 0.17), vec2(0.02, 0.10), vec2(0.50, 0.14))[k]; screws = min(screws, length((d.yz - at) * vec2(1.0, 1.15))); }
	float side = step(0.55, abs(d.x));
	float screw = cover(0.030 - screws) * side, ring = cover(0.040 - screws) * side;
	if (numbered && abs(d.y) > 0.55) {
		vec2 q = vec2(d.x * (d.y < 0.0 ? 1.0 : -1.0) / 0.34, (0.30 - d.z) / 0.20);       // a sticker, front and back
		vec2 u = vec2(0.5 + q.x * 0.62, (92.0 + 145.0 + q.y * 150.0) / 768.0);
		if (abs(q.x) < 0.75 && abs(q.y) < 1.0) c = mix(c, mark, texture(print, u).a * 0.9);
	}
	c = mix(c * shade, dark, clamp(cover(hole) + UV2.y, 0.0, 1.0));
	c = mix(c, c * 0.45, ring - screw); c = mix(c, vec3(0.30), screw);
	ALBEDO = FRONT_FACING ? c : dark;
	ROUGHNESS = mix(0.46, 0.9, clamp(cover(hole) + UV2.y, 0.0, 1.0)); SPECULAR = 0.4; METALLIC = screw * 0.7;
	CLEARCOAT = 0.15 * (1.0 - UV2.y); CLEARCOAT_ROUGHNESS = 0.18;
	NORMAL_MAP = normalize(vec3((texture(grain, UV * 3.0).xy * 2.0 - 1.0) * 0.05, 1.0)) * 0.5 + 0.5;
}
