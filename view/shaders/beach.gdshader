shader_type spatial;
// A beach ball: six panels, white round the ends.
varying vec3 on;
void vertex() { on = normalize(VERTEX); }
void fragment() {
	int k = int(floor((atan(on.x, on.z) / TAU + 0.5) * 6.0)) % 6;
	vec3 c = vec3[](vec3(0.85, 0.05, 0.05), vec3(0.92), vec3(0.04, 0.22, 0.80), vec3(0.92), vec3(0.95, 0.62, 0.02), vec3(0.92))[k];
	ALBEDO = mix(c, vec3(0.92), smoothstep(0.945, 0.955, abs(on.y)));
	EMISSION = ALBEDO * 0.25; ROUGHNESS = 0.25; SPECULAR = 0.5;
}
