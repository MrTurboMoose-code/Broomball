shader_type spatial;
render_mode unshaded, shadows_disabled;
// Spectators. INSTANCE_CUSTOM: coat colour, and a number that makes each one move in their own time. CUSTOM0: how far each point moves when they stand and cheer.
uniform float cheer = 0.0;
uniform float level = 0.85;
varying vec3 col;
varying vec3 nn;
void vertex() {
	float k = INSTANCE_CUSTOM.a;
	float up = smoothstep(k * 0.6, k * 0.6 + 0.4, cheer * 1.05) * step(k, 0.9);
	VERTEX += CUSTOM0.xyz * up;
	VERTEX.y += abs(sin(TIME * (5.0 + 3.0 * k) + k * 40.0)) * 0.13 * up;
	VERTEX.x += (sin(TIME * (0.5 + k) + k * 60.0) * 0.018 + sin(TIME * (6.0 + k * 3.0) + k * 9.0) * 0.05 * up) * VERTEX.y;
	VERTEX.z += sin(TIME * (0.4 + k * 0.7) + k * 23.0) * 0.012 * VERTEX.y;
	col = COLOR.a < 0.5 ? mix(vec3(dot(INSTANCE_CUSTOM.rgb, vec3(0.3, 0.6, 0.1))), INSTANCE_CUSTOM.rgb, 0.72) * COLOR.rgb * 2.6 : COLOR.rgb;
	nn = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}
void fragment() { ALBEDO = col * level * mix(vec3(0.40, 0.42, 0.46), vec3(1.0, 0.99, 0.96), nn.y * 0.5 + 0.5); }
