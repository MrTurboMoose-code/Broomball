shader_type spatial;
render_mode depth_draw_never, shadows_disabled;
// The boards where they're see-through: solid at the edge of that, a thin layer in the middle.
uniform sampler2D light_map : filter_linear, repeat_disable;
uniform sampler2D tex : source_color, hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec3 tint : source_color = vec3(1.0);
uniform vec2 scale = vec2(1.0);
uniform float rough = 0.7;
uniform float spec = 0.4;
uniform float left = 0.2;             // how solid that layer is
uniform float level = 1.0;
uniform float mood = 0.0;
uniform float mid = 1.0;
uniform vec3 knock = vec3(0.0);
uniform vec3 shove = vec3(0.0);
#include "res://view/shaders/see.gdshaderinc"
void vertex() {
	vec3 w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float near = exp(-dot(w.xz - knock.xz, w.xz - knock.xz) * 0.16);
	VERTEX += inverse(mat3(MODEL_MATRIX)) * shove * near * clamp(w.y * 0.6, 0.0, 0.6);
	see_from = w;
}
void fragment() {
	float much = see_much(CAMERA_POSITION_WORLD);
	if (much <= 0.0) { discard; }
	vec3 l = texture(light_map, UV2).rgb;
	l = l * l * 4.0;
	l *= pow(clamp(dot(l, vec3(0.3333)) / mid, 0.02, 1.0), mood);
	ALBEDO = vec3(0.0);
	EMISSION = texture(tex, UV * scale).rgb * tint * l * level;
	ROUGHNESS = rough; SPECULAR = spec; METALLIC = 0.0;
	ALPHA = mix(1.0, left, much);
}
void light() {}
