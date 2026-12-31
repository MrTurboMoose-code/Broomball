shader_type spatial;
// Boards on the higher picture settings: like baked.gdshader, people throw their shadow on them, and they can turn see-through. The light was worked out in Blender and is stored as the root of light / 4.
uniform sampler2D light_map : filter_linear, repeat_disable;
uniform sampler2D tex : source_color, hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D grain : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec3 tint : source_color = vec3(1.0);
uniform vec2 scale = vec2(1.0);
uniform float rough = 0.7;
uniform float spec = 0.4;
uniform float bump = 0.0;
uniform float grain_scale = 1.0;
uniform float share = 0.3;            // how much of the light each shadow takes away
uniform float shadows = 2.0;
varying vec3 lit;
uniform float level = 1.0;
uniform float mood = 0.0;             // how much darker the dim spots get (0 = as it was worked out)
uniform float mid = 1.0;              // anything this bright stays as it is
uniform vec3 knock = vec3(0.0);          // where somebody was just put into the boards
uniform vec3 shove = vec3(0.0);          // and how far that has them moving right now
#include "res://view/shaders/see.gdshaderinc"
void vertex() {
	vec3 w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float near = exp(-dot(w.xz - knock.xz, w.xz - knock.xz) * 0.16);
	VERTEX += inverse(mat3(MODEL_MATRIX)) * shove * near * clamp(w.y * 0.6, 0.0, 0.6);
	see_from = w;
}
void fragment() {
	if (see_much(CAMERA_POSITION_WORLD) > 0.0) { discard; }            // boards_clear.gdshader draws those
	vec3 l = texture(light_map, UV2).rgb;
	l = l * l * 4.0;
	l *= pow(clamp(dot(l, vec3(0.3333)) / mid, 0.02, 1.0), mood);
	ALBEDO = vec3(0.0);
	lit = texture(tex, UV * scale).rgb * tint * l * level;
	EMISSION = lit * (1.0 - share * shadows);
	ROUGHNESS = rough; SPECULAR = spec; METALLIC = 0.0;
	if (bump > 0.0) { NORMAL_MAP = texture(grain, UV * grain_scale).xyz; NORMAL_MAP_DEPTH = bump; }
}
void light() {
	if (LIGHT_IS_DIRECTIONAL) {
		float faces = smoothstep(0.0, 0.12, dot(NORMAL, LIGHT));            // the side turned away has no shadow to catch
		SPECULAR_LIGHT += lit * share * mix(1.0, ATTENUATION, faces);
		SPECULAR_LIGHT += SPECULAR_AMOUNT * LIGHT_COLOR * ATTENUATION * pow(max(dot(NORMAL, normalize(LIGHT + VIEW)), 0.0), mix(160.0, 8.0, ROUGHNESS)) * (1.0 - ROUGHNESS) * 0.4;
	}
}
