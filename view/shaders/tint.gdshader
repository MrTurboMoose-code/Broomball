shader_type spatial;
// Three colours picked by the vertex colour: red -> a, green -> b, blue -> c, black -> base, white -> paint.
uniform vec3 base : source_color = vec3(0.03);
uniform vec3 a : source_color = vec3(0.8);
uniform vec3 b : source_color = vec3(0.6);
uniform vec3 c : source_color = vec3(0.12);
uniform vec3 paint : source_color = vec3(0.9);
uniform float rough = 0.6;
uniform float metal = 0.0;
uniform float bump = 0.4;
uniform float bump_scale = 6.0;
uniform float coat = 0.0;
uniform float crisp = 1.0;               // above 1: sharper edges between the colours
uniform sampler2D grain : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
varying vec3 at;
void vertex() { at = VERTEX; }
void fragment() {
	vec3 v = clamp((COLOR.rgb - 0.5) * crisp + 0.5, 0.0, 1.0); float w = min(v.r, min(v.g, v.b));
	vec3 k = base * (1.0 - max(v.r, max(v.g, v.b))) + paint * w + a * (v.r - w) + b * (v.g - w) + c * (v.b - w);
	ALBEDO = k; ROUGHNESS = rough; METALLIC = metal; SPECULAR = 0.5; CLEARCOAT = coat; CLEARCOAT_ROUGHNESS = 0.12;
	if (bump > 0.0) { vec3 n = texture(grain, at.xy * bump_scale + at.z * bump_scale).xyz * 2.0 - 1.0; NORMAL_MAP = normalize(vec3(n.xy * bump, 1.0)) * 0.5 + 0.5; }
}
