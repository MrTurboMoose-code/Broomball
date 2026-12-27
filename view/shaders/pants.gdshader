shader_type spatial;
render_mode cull_disabled;
uniform vec3 cloth : source_color = vec3(0.02, 0.022, 0.03);
uniform vec3 stripe : source_color = vec3(0.8);
uniform bool plain = false;
uniform sampler2D weave : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D wrinkle : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform float bulk = 0.0;               // heavier or lighter build: clothes sit this much further out (metres)
uniform float hip_z = 0.95;
void vertex() { VERTEX += NORMAL * bulk * mix(1.0, bulk > 0.0 ? 0.38 : 1.0, smoothstep(hip_z - 0.34, hip_z - 0.14, UV.y)); }      // the thighs, and less on the hips: the jersey's hem lies over them
void fragment() {
	float a = abs(UV2.x), w = fwidth(UV2.x) + 1e-4;
	vec3 c = cloth;
	if (!plain) { c = mix(c, stripe, 1.0 - smoothstep(0.085 - w, 0.085 + w, a)); c = mix(c, cloth, 1.0 - smoothstep(0.03 - w, 0.03 + w, a)); }
	ALBEDO = FRONT_FACING ? c : c * 0.3;
	ROUGHNESS = 0.62; SPECULAR = 0.4;
	vec3 n = texture(weave, UV * 26.0).xyz * 2.0 - 1.0, b = texture(wrinkle, UV * vec2(2.3, 1.5)).xyz * 2.0 - 1.0;
	NORMAL_MAP = normalize(vec3(n.xy * 0.3 + b.xy * 1.2, 1.0)) * 0.5 + 0.5;
}
