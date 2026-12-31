shader_type spatial;
render_mode cull_disabled;
// Netting of a goal. It hangs from the frame, so it gives in the middle and not at the edges. Where it was hit comes from view/netting.gd.
uniform sampler2D string_tex : filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec3 paint : source_color = vec3(0.92, 0.93, 0.95);
uniform float squares = 11.0;
uniform vec3 at = vec3(0.0);             // where the ball hit it: x behind the goal line, y up, z across
uniform vec3 push = vec3(0.0);           // how far it bulges there right now
uniform float tight = 9.0;
uniform float tremble = 0.0;             // the rest of it shivers
uniform float since = 0.0;
void vertex() {
	vec3 p = VERTEX;
	float wall = smoothstep(0.0, 0.28, p.x) * smoothstep(0.0, 0.22, p.y) * smoothstep(0.0, 0.25, 1.53 - p.y) * smoothstep(0.0, 0.25, length(vec2(1.0 - 0.163 * p.y - p.x, 1.082 - abs(p.z))));      // tied to the posts in the corners too
	float roof = smoothstep(0.0, 0.16, p.x) * smoothstep(0.0, 0.16, 0.75 - p.x) * smoothstep(0.0, 0.20, 1.0 - abs(p.z));
	float loose = mix(wall, roof, step(0.6, abs(NORMAL.y)));
	float d = dot(p - at, p - at);
	VERTEX += push * loose * (0.72 * exp(-d * tight) + 0.28 * exp(-d * tight * 0.18));
	VERTEX += NORMAL * loose * tremble * sin(sqrt(d) * 15.0 - since * 34.0);
}
void fragment() {
	ALBEDO = paint;
	ALPHA = texture(string_tex, UV * squares).a;
	ROUGHNESS = 0.9;
}
