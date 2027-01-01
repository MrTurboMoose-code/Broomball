shader_type spatial;
render_mode ambient_light_disabled;
// Ice: baked light, soft shadows from the people, scratches, and the building mirrored in the right place.
uniform sampler2D light_map : filter_linear, repeat_disable;
uniform sampler2D paint : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D detail : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D around : filter_linear_mipmap, repeat_enable;
uniform float share = 0.38;        // how much of the light each shadow takes away
uniform float shadows = 2.0;
uniform float depth = 1.5;          // thin limbs lose some of their shadow, so make up for it
uniform float shine = 1.0;
uniform sampler2D soft_map : filter_linear, repeat_disable;      // the same light without its grain (tools/soft_light.py)
uniform float mood = 0.0;             // how much darker the dim spots get (0 = as it was worked out)
uniform float mid = 1.0;              // anything this bright stays as it is
uniform vec3 hall = vec3(42.0, 14.6, 24.0);
uniform float slope = 0.25;
uniform float wet = 0.0;             // humid: a film of water, everything mirrors more
uniform float snow = 0.0;            // left behind by the last game: patches and streaks of white
uniform float closer = 0.0;          // Mini: how much nearer the middle the nets are
uniform float net_shade = 0.0;       // lamps all over the roof: a net leaves a soft dim patch, not a sharp shadow
varying vec3 at;
varying vec3 lit;
void vertex() { at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
float lump(vec2 p) {                                              // soft bumps, 0 to 1
	vec2 i = floor(p), f = fract(p); f = f * f * (3.0 - 2.0 * f);
	vec4 h = fract(sin(vec4(dot(i, vec2(12.7, 31.1)), dot(i + vec2(1, 0), vec2(12.7, 31.1)), dot(i + vec2(0, 1), vec2(12.7, 31.1)), dot(i + vec2(1), vec2(12.7, 31.1)))) * 437.58);
	return mix(mix(h.x, h.y, f.x), mix(h.z, h.w, f.x), f.y);
}
vec3 mirror(vec3 r, float lod) {                                  // where this ray meets the walls or the roof
	r.y = max(r.y, 0.02);
	float s = r.z >= 0.0 ? 1.0 : -1.0;
	float t = (hall.y - slope * abs(at.z) * (at.z * s >= 0.0 ? 1.0 : -1.0)) / max(r.y + slope * abs(r.z), 0.001);
	t = min(t, (hall.x - at.x * sign(r.x)) / max(abs(r.x), 0.001));
	t = min(t, (hall.z - at.z * s) / max(abs(r.z), 0.001));
	vec3 d = normalize(at + r * t - vec3(0.0, 1.6, 0.0));
	return min(textureLod(around, vec2(atan(d.x, -d.z) / TAU + 0.5, acos(clamp(d.y, -1.0, 1.0)) / PI), lod).rgb, vec3(9.0));
}
void fragment() {
	vec3 l = texture(light_map, UV2).rgb; l = l * l * 4.0; vec3 soft = texture(soft_map, UV2).rgb; l *= pow(clamp(dot(soft * soft, vec3(1.3333)) / mid, 0.02, 1.0), mood); vec2 away = abs(at.xz) + vec2(closer, 0.0); l *= 1.0 - net_shade * smoothstep(26.45, 27.35, away.x) * (1.0 - smoothstep(27.75, 28.6, away.x)) * (1.0 - smoothstep(0.7, 1.55, away.y)); lit = l;
	vec3 d1 = texture(detail, at.xz * 0.31).rgb, d2 = texture(detail, at.zx * 0.083 + 0.37).rgb;
	float frost = clamp(d1.b * 0.7 + d2.b * 0.5 - 0.3, 0.0, 1.0);
	vec3 n = normalize(vec3((d1.r - 0.5) * 0.05 + (d2.r - 0.5) * 0.06, 1.0, (d1.g - 0.5) * 0.05 + (d2.g - 0.5) * 0.06));
	frost *= 1.0 - 0.75 * wet;
	n = normalize(mix(n, vec3(0.0, 1.0, 0.0), wet * 0.6));
	vec3 eye = normalize(at - CAMERA_POSITION_WORLD);
	float f = 0.025 + 0.75 * pow(1.0 - clamp(-eye.y, 0.0, 1.0), 4.0) + wet * 0.20;
	float lying = 0.0;
	if (snow > 0.0) {
		float big = lump(at.xz * vec2(0.22, 0.38) + 3.0) * 0.5 + lump(at.xz * vec2(0.9, 1.5)) * 0.28 + lump(at.xz * vec2(3.6, 5.0)) * 0.14 + lump(at.xz * 17.0) * 0.08;
		float ridge = 1.0 - smoothstep(0.0, 0.07, abs(fract(at.z / 1.9 + lump(at.xz * 0.35) * 0.12) - 0.5));      // what the scraper left along its edges
		lying = snow * clamp(smoothstep(0.46, 0.66, big) * 0.82 + ridge * smoothstep(0.38, 0.62, big) * 0.6, 0.0, 0.92);
		f *= 1.0 - 0.9 * lying;
	}
	vec3 r = reflect(eye, n);
	vec3 m = vec3(0.0);
	for (int k = 0; k < 5; k++) m += mirror(normalize(r + vec3(0.0, float(k - 2) * 0.045, 0.0)), 1.2 + frost * 2.5);   // ice smears reflections toward you
	m *= 0.2;
	vec3 base = texture(paint, UV).rgb;
	base = mix(base, vec3(0.90, 0.93, 0.96), frost * 0.16) * (1.0 - 0.10 * wet);
	base = mix(base, vec3(0.955, 0.965, 0.98) * (0.94 + 0.06 * d1.b), lying);
	ALBEDO = base;
	EMISSION = base * l * (1.0 - share * shadows) * (1.0 - f) + m * f * shine * (1.0 - frost * 0.45);
	ROUGHNESS = mix(0.12 + frost * 0.2, 0.9, lying); SPECULAR = 0.5; METALLIC = 0.0;
	NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);
}
void light() {
	if (LIGHT_IS_DIRECTIONAL) DIFFUSE_LIGHT += lit * share * max(1.0 - (1.0 - ATTENUATION) * depth, 0.0);
	else DIFFUSE_LIGHT += clamp(dot(NORMAL, LIGHT), 0.0, 1.0) * ATTENUATION * LIGHT_COLOR / PI;
}
