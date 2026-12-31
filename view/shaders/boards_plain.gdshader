shader_type spatial;
// Boards on the lower picture settings: baked.gdshader, and they can turn see-through. The light was worked out in Blender and is stored as the root of light / 4.
uniform sampler2D light_map : filter_linear, repeat_disable;
uniform sampler2D tex : source_color, hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D grain : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec3 tint : source_color = vec3(1.0);
uniform vec2 scale = vec2(1.0);
uniform float rough = 0.7;
uniform float spec = 0.4;
uniform float bump = 0.0;
uniform float grain_scale = 1.0;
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
	EMISSION = texture(tex, UV * scale).rgb * tint * l * level;
	ROUGHNESS = rough; SPECULAR = spec; METALLIC = 0.0;
	if (bump > 0.0) { NORMAL_MAP = texture(grain, UV * grain_scale).xyz; NORMAL_MAP_DEPTH = bump; }
}
