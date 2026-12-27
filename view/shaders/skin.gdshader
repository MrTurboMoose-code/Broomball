shader_type spatial;
// A face. The red vertex colour says where short hair grows: sideburns, round the ears and down the back.
uniform sampler2D skin : source_color, filter_linear_mipmap_anisotropic;
uniform sampler2D grain : hint_normal, filter_linear_mipmap, repeat_enable;
uniform vec3 tone : source_color = vec3(0.86, 0.80, 0.78);
uniform vec3 hair : source_color = vec3(0.1, 0.06, 0.04);
// a photo laid over the front of it (view/photo_face.gd). face_map: where this bit of skin is on the photo, and how much of it shows
uniform float face_on = 0.0;
uniform float face_flip = 0.0;
uniform float face_bright = 1.0;
uniform vec4 face_part = vec4(0.0, 0.0, 1.0, 1.0);
uniform sampler2D face_pic : source_color, filter_linear_mipmap, repeat_disable;
uniform sampler2D face_map : filter_linear, repeat_disable;
void fragment() {
	vec3 s = texture(skin, UV).rgb * tone;
	float strands = texture(grain, UV * vec2(46.0, 13.0)).x + texture(grain, UV * vec2(17.0, 61.0)).y - 1.0;
	float h = smoothstep(0.30, 0.62, COLOR.r + strands * 0.45);
	if (face_on > 0.5) {
		vec2 at = (UV - face_part.xy) / face_part.zw;
		if (at.x > 0.0 && at.y > 0.0 && at.x < 1.0 && at.y < 1.0) {
			vec4 m = texture(face_map, at);
			vec4 p = texture(face_pic, vec2(mix(m.x, 1.0 - m.x, face_flip), m.y));
			float on = m.z * p.a;
			s = mix(s, p.rgb * face_bright, on);
			h *= 1.0 - on;
		}
	}
	ALBEDO = mix(s, hair * (0.85 + strands * 0.9), h * 0.92);
	ROUGHNESS = mix(0.56, 0.72, h);
	SPECULAR = mix(0.36, 0.25, h);
	RIM = 0.12 * (1.0 - h); RIM_TINT = 0.6;
}
