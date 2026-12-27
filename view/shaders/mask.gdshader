shader_type spatial;
// A goalie's mask. UV and UV2.x say where a spot is from the middle of the head (across, back, up; 1 = 20 cm), UV2.y is 1 on the padding inside. Shape: tools/blender/player.py
uniform vec3 paint : source_color = vec3(0.9);
uniform vec3 shirt : source_color = vec3(0.7, 0.05, 0.05);
uniform vec3 trim : source_color = vec3(0.9);
uniform vec3 dark : source_color = vec3(0.015, 0.015, 0.018);
uniform vec3 mark : source_color = vec3(0.05);              // the number at the back
uniform int kind = 0;                                       // how it's painted, in the order of mask_kinds in data/looks.json
uniform sampler2D print : source_color, filter_linear_mipmap_anisotropic, hint_default_transparent;
uniform sampler2D grain : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
float cover(float inside) { float f = fwidth(inside) + 1e-5; return smoothstep(-f, f, inside); }
float hash(vec2 q) { q = fract(q * vec2(0.1031, 0.1130)); q += dot(q, q.yx + 33.33); return fract((q.x + q.y) * q.x); }
float noise(vec2 q) { vec2 i = floor(q), f = fract(q); f = f * f * (3.0 - 2.0 * f); return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y); }
float saw(float x) { return abs(fract(x) - 0.5) * 2.0; }     // 1 at the ends, 0 in the middle
float oval(vec2 q, vec2 r) { return (1.0 - length(q / r)) * min(r.x, r.y); }
float spike(vec2 q, float wide, float high) { return min(min(q.y, (1.0 - q.y / high) * wide - abs(q.x)), high - q.y); }      // base at 0, point up
float cracks(vec2 q) {                                       // how far from the edge between two cells
	vec2 i = floor(q), f = fract(q); float d1 = 9.0, d2 = 9.0;
	for (int y = -1; y <= 1; y++) for (int x = -1; x <= 1; x++) {
		vec2 g = vec2(float(x), float(y)); vec2 r = g + vec2(hash(i + g), hash(i + g + 7.7)) - f; float d = length(r);
		if (d < d1) { d2 = d1; d1 = d; } else if (d < d2) d2 = d;
	}
	return d2 - d1;
}
float flake(vec2 q, float r) {                               // a snowflake
	float l = length(q); if (l > r * 1.1) return -1.0;
	float a = mod(atan(q.y, q.x), PI / 3.0) - PI / 6.0; vec2 h = l * vec2(cos(a), abs(sin(a)));
	float d = max(0.06 * r - h.y, -1.0);
	for (int k = 1; k <= 2; k++) { float at = r * (0.32 * float(k)); vec2 b = h - vec2(at, 0.0); float along = dot(b, vec2(0.5, 0.866)); d = max(d, min(0.05 * r - abs(dot(b, vec2(-0.866, 0.5))), min(along, r * 0.34 - along))); }
	return min(d, r - l);
}
// The edge of the opening in front, the same shape as in player.py: 0 on it, and metres outward from there
float from_open(float ax, float z) {
	float h = z > 0.010 ? 0.066 + 0.010 * smoothstep(0.0, 0.030, 0.040 - z) : 0.076 - 0.040 * pow(clamp((0.010 - z) / 0.096, 0.0, 1.0), 1.15);
	return (pow(pow(ax / h, 7.0) + pow(abs(z + 0.023) / 0.063, 7.0), 1.0 / 7.0) - 1.0) * 0.066;
}
// x: across from the middle of the face, always outward. s: the same, along the shell. z: up. front: 1 on the face side
vec3 painted(vec3 c, float x, float s, float z, float y, float one_side) {
	vec2 q = vec2(s, z);
	float gap = y < -0.02 ? from_open(x, z) : 0.2;
	float round_ = atan(z + 0.023, x);                       // which way from the middle of the opening
	vec2 eye = vec2(x - 0.044, z - 0.080);                   // the air holes over the forehead make good pupils
	float face = y < -0.05 ? 1.0 : 0.0;
	vec3 white = vec3(0.92), black = vec3(0.012);
	float bits = noise(q * vec2(900.0, 160.0));
	if (kind == 3) {                                         // rattlesnake
		c = shirt * 0.75;
		float row = floor(z / 0.0085); vec2 g = vec2(fract(s / 0.015 + 0.5 * mod(row, 2.0)) - 0.5, fract(z / 0.0085));
		float sc = length(vec2(g.x * 1.25, g.y - 0.95)); c *= 0.62 + 0.55 * (1.0 - smoothstep(0.55, 0.95, sc));
		c = mix(c, black, 0.75 * smoothstep(0.80, 0.98, sc));
		vec2 d = vec2((1.0 - saw(s / 0.062 + 0.18)) * 0.031, abs(z - 0.022)); c = mix(c, vec3(0.86, 0.66, 0.30) * (1.0 - 0.6 * smoothstep(0.80, 0.98, sc)), cover(0.025 - d.x - d.y) * (1.0 - cover(0.014 - d.x - d.y)) * step(0.092, s));
		vec3 belly = vec3(0.85, 0.74, 0.50) * (0.62 + 0.38 * smoothstep(0.0, 0.25, fract(z / 0.011)));
		c = mix(c, belly, cover(-0.088 - z + (0.05 - s) * 0.25) * step(y, 0.0));
		c = mix(c, vec3(0.35, 0.01, 0.02), cover(0.0095 - gap));
		c = mix(c, black, face * cover(oval(eye * mat2(vec2(0.94, -0.34), vec2(0.34, 0.94)), vec2(0.0235, 0.0150))));
		c = mix(c, vec3(1.0, 0.72, 0.03), face * cover(oval(eye * mat2(vec2(0.94, -0.34), vec2(0.34, 0.94)), vec2(0.0200, 0.0115))));
		float f = max(spike(vec2(x - 0.030, 0.064 - z), 0.0085, 0.028), spike(vec2(x - 0.022, z + 0.118), 0.0070, 0.032)); 
		c = mix(c, black, face * cover(f + 0.0016)); c = mix(c, white, face * cover(f));
	} else if (kind == 4) {                                  // blizzard
		c = mix(vec3(0.05, 0.17, 0.42), vec3(0.30, 0.62, 0.95), smoothstep(-0.13, 0.02, z)); c = mix(c, vec3(0.62, 0.85, 1.0), smoothstep(0.0, 0.10, z));
		float k = cracks(q * 26.0 + 3.0); c = mix(c, vec3(0.85, 0.96, 1.0), 0.65 * (1.0 - smoothstep(0.02, 0.07, k)));
		c *= 0.86 + 0.28 * hash(floor(q * 26.0) * 0.0 + step(0.3, noise(q * 40.0)));
		float drip = 0.082 - 0.058 * pow(1.0 - saw(s / 0.021), 2.2) * (0.35 + 0.65 * hash(vec2(floor(s / 0.021), 4.0)));      // icicles
		c = mix(c, vec3(0.10, 0.30, 0.60), cover(z - drip + 0.0022)); c = mix(c, white, cover(z - drip));
		float fl = max(max(flake(q - vec2(0.150, -0.020), 0.034), flake(q - vec2(0.108, -0.088), 0.018)), flake(q - vec2(0.205, 0.030), 0.016));
		fl = max(fl, flake(vec2(x, z + 0.122), 0.017) * face); c = mix(c, white, cover(fl));
	} else if (kind == 5) {                                  // wheat and saw blades
		c = mix(vec3(0.030, 0.020, 0.012), vec3(0.16, 0.07, 0.015), smoothstep(-0.10, 0.10, z + 0.3 * noise(q * 20.0) * 0.1));
		vec3 gold = mix(vec3(0.80, 0.44, 0.03), vec3(1.0, 0.80, 0.22), noise(q * 260.0));
		for (int k = 0; k < 3; k++) {                          // three ears, sweeping back from the jaw
			float n = float(k); vec2 o = q - vec2(0.078 + 0.012 * n, -0.088 + 0.052 * n); float bend = 0.55 - 0.10 * n; vec2 on = normalize(vec2(1.0, bend)); vec2 e = vec2(dot(o, on), dot(o, vec2(-on.y, on.x)) - 2.2 * dot(o, on) * dot(o, on) * 0.6);
			float cell = 0.0125; float i = floor(e.x / cell); vec2 g = vec2(e.x - (i + 0.5) * cell, abs(e.y) - 0.0062); g = vec2(dot(g, vec2(0.86, 0.5)), dot(g, vec2(-0.5, 0.86)));
			float in_ear = step(0.028, e.x) * step(e.x, 0.115); c = mix(c, gold * 0.8, cover(0.0011 - abs(e.y)) * step(0.0, e.x) * step(e.x, 0.115));
			c = mix(c, gold * 0.8, cover(0.0006 - abs(abs(e.y) - 0.0085 - 0.25 * max(fract(e.x / cell) - 0.3, 0.0) * 0.03)) * in_ear);
			c = mix(c, gold, cover(oval(g, vec2(0.0082, 0.0040))) * in_ear);
		}
		float t = 0.016 * (1.0 - fract(round_ * 5.2 + 0.2)); c = mix(c, black, cover(t + 0.008 - gap)); c = mix(c, vec3(0.62, 0.64, 0.67) * (0.7 + 0.5 * bits), cover(t + 0.0055 - gap));
		c = mix(c, gold, cover(0.010 - x) * step(0.052, z)); c = mix(c, gold, cover(0.0030 - abs(x - 0.0165)) * step(0.052, z));
	} else if (kind == 6) {                                  // steel plates and a furnace
		c = vec3(0.30, 0.33, 0.37) * (0.72 + 0.45 * noise(vec2(s * 60.0, z * 900.0)));
		vec2 g = vec2(mod(s + 0.012, 0.062), mod(z + 0.030, 0.050)); vec2 e = min(g, vec2(0.062, 0.050) - g);
		c = mix(c, black, cover(0.0011 - min(e.x, e.y))); c = mix(c, vec3(0.62, 0.65, 0.70), cover(0.0008 - abs(min(e.x, e.y) - 0.0024)) * 0.7);
		float rv = length(e - 0.0085); c = mix(c, black, cover(0.0038 - rv)); c = mix(c, vec3(0.75), cover(0.0029 - length(e - 0.0085 - vec2(0.0003))));
		float lick = pow(1.0 - saw(s / 0.040 + 0.35 * sin(z * 55.0)), 1.7) * (0.55 + 0.45 * hash(vec2(floor(s / 0.040 + 0.35 * sin(z * 55.0)), 2.0)));
		float h = -0.085 + 0.095 * lick + 0.10 * smoothstep(0.05, 0.22, s); float in_f = h - z;
		c = mix(c, black, cover(in_f + 0.0028)); c = mix(c, vec3(0.78, 0.05, 0.01), cover(in_f)); c = mix(c, vec3(1.0, 0.30, 0.01), cover(in_f - 0.012)); c = mix(c, vec3(1.0, 0.72, 0.08), cover(in_f - 0.027));
		c = mix(c, vec3(1.0, 0.95, 0.55), cover(in_f - 0.048));
	} else if (kind == 7) {                                  // big waves
		c = mix(vec3(1.0, 0.62, 0.22), vec3(0.98, 0.88, 0.66), smoothstep(0.02, 0.12, z));
		float sun = length(vec2(x, z - 0.062)); c = mix(c, vec3(0.92, 0.16, 0.04), cover(0.033 - sun) * face);
		for (int k = 0; k < 4; k++) {
			float n = float(k); float at = s * (17.0 - n) + n * 0.37; float up = fract(at); float hump = pow(sin(up * PI * 0.5 + 0.15), 3.0) * (1.0 - smoothstep(0.86, 1.0, up));
			float top_ = 0.040 - 0.044 * n + (0.034 - 0.003 * n) * hump + 0.05 * smoothstep(0.05, 0.25, s); float w = top_ - z;
			vec3 deep = mix(shirt * 1.25, trim * 0.9, n / 3.0); c = mix(c, trim * 0.5, cover(w + 0.0014)); c = mix(c, white, cover(w));
			float foam = 0.0050 + 0.0045 * sin(s * 420.0 + n) * hump + 0.006 * hump; c = mix(c, deep, cover(w - foam)); c = mix(c, deep * 1.7 + 0.03, cover(0.0010 - abs(w - foam - 0.009)));
		}
	} else if (kind == 8) {                                  // buffalo
		float hair = noise(vec2(s * 420.0 + 5.0 * sin(z * 60.0), z * 45.0)); c = mix(vec3(0.075, 0.030, 0.012), vec3(0.32, 0.15, 0.055), hair) * (0.75 + 2.4 * clamp(z + 0.08, 0.0, 0.2));
		float curl = noise(q * vec2(120.0, 95.0)); c *= 0.75 + 0.5 * curl;
		vec2 o = q - vec2(0.137, 0.088); float a = atan(o.y, o.x); a -= a > 1.0 ? TAU : 0.0; float run = clamp((a + 4.3) / 3.6, 0.0, 1.0); float horn = 0.0175 * sqrt(run) - abs(length(o) - 0.046); horn = min(horn, min(-0.5 - a, a + 4.3) * 0.05);
		c = mix(c, black, cover(horn + 0.0022)); c = mix(c, mix(vec3(0.16, 0.12, 0.09), vec3(0.93, 0.87, 0.72), smoothstep(0.05, 0.55, run)) * (0.8 + 0.25 * sin(a * 40.0) * step(0.6, run)), cover(horn));
		vec2 e = eye * mat2(vec2(0.92, -0.39), vec2(0.39, 0.92)); float lid = 0.0055 - e.y; c = mix(c, black, face * cover(oval(e, vec2(0.0200, 0.0150)))); c = mix(c, vec3(0.95, 0.12, 0.02), face * cover(min(oval(e, vec2(0.0165, 0.0115)), lid)));
		c = mix(c, vec3(0.030, 0.020, 0.018), cover(-0.090 - z + 0.02 * x) * step(y, -0.01) * step(x, 0.055)); c = mix(c, black, cover(oval(vec2(x - 0.018, z + 0.104), vec2(0.0085, 0.0060)))); 
		float ring = 0.0022 - abs(length(vec2(x, z + 0.118)) - 0.0125); c = mix(c, vec3(1.0, 0.72, 0.18), cover(ring) * step(z, -0.108) * face);
	} else if (kind == 9) {                                  // northern lights
		c = mix(vec3(0.010, 0.012, 0.050), vec3(0.030, 0.015, 0.11), smoothstep(-0.10, 0.12, z));
		vec2 g = floor(q / 0.011); vec2 at = (g + 0.25 + 0.5 * vec2(hash(g), hash(g + 3.1))) * 0.011; float big = hash(g + 9.4); c += vec3(0.9, 0.95, 1.0) * cover(0.0011 * big - length(q - at)) * step(0.55, big);
		for (int k = 0; k < 3; k++) {
			float n = float(k); float low = -0.055 + 0.047 * n + 0.020 * sin(s * 34.0 + n * 2.1) + 0.009 * sin(s * 81.0 + n); float up = z - low; float ray = 0.45 + 0.55 * noise(vec2(s * 260.0 + n * 9.0, n));
			float glow = smoothstep(0.0, 0.004, up) * exp(-max(up, 0.0) * (30.0 + 22.0 * ray)) * ray; c += mix(vec3(0.10, 1.0, 0.32), vec3(0.62, 0.10, 0.95), clamp(up * 19.0 + 0.12 * n, 0.0, 1.0)) * glow * 1.15;
		}
		float cell = 0.024; float id = floor(s / cell); float tall = 0.030 + 0.026 * hash(vec2(id, 1.0)); float up = z + 0.128; float layer = fract(up / 0.0095); float w = (1.0 - up / tall) * 0.0125 * (1.15 - 0.55 * layer);
		c = mix(c, vec3(0.004, 0.012, 0.010), max(cover(min(w - abs(mod(s, cell) - cell * 0.5), tall - up)), cover(-0.112 - z)));
	} else if (kind == 10) {                                 // gopher
		float hair = noise(vec2(s * 520.0 + 4.0 * sin(z * 70.0), z * 70.0)); c = mix(vec3(0.24, 0.115, 0.035), vec3(0.52, 0.29, 0.10), hair);
		c = mix(c, vec3(0.80, 0.62, 0.36) * (0.8 + 0.25 * hair), cover(0.020 + 0.004 * hair - gap));
		vec2 ear = q - vec2(0.150, 0.088); c = mix(c, black, cover(0.0245 - length(ear))); c = mix(c, vec3(0.42, 0.21, 0.07), cover(0.0225 - length(ear))); c = mix(c, vec3(0.85, 0.42, 0.36), cover(0.0140 - length(ear - vec2(0.0, 0.002))));
		c = mix(c, black, face * cover(0.0215 - length(eye * vec2(1.0, 0.9)))); c = mix(c, white, face * cover(0.0190 - length(eye * vec2(1.0, 0.9))));  c = mix(c, vec3(0.16, 0.07, 0.02), face * cover(0.0115 - length(eye - vec2(-0.002, -0.002))));
		for (int k = 0; k < 3; k++) { float n = float(k) - 1.0; vec2 o = vec2(s - 0.095, z + 0.050); float on = o.x; c = mix(c, black, cover(0.0009 - abs(o.y - n * 0.011 - on * n * 0.22)) * step(0.0, on) * step(on, 0.075)); }
		vec2 th = vec2(x - 0.0118, z + 0.109); vec2 bx = abs(th) - vec2(0.0088, 0.0175); float tooth = -(length(max(bx, vec2(0.0))) + min(max(bx.x, bx.y), 0.0) - 0.0022);
		c = mix(c, black, cover(tooth + 0.0018) * step(y, -0.03)); c = mix(c, vec3(0.97, 0.95, 0.86), cover(tooth) * step(y, -0.03));
	} else if (kind == 11) {                                 // shark
		float edge = -0.030 + 0.012 * sin(s * 40.0); c = mix(vec3(0.90, 0.93, 0.95), vec3(0.11, 0.20, 0.29) * (0.85 + 0.35 * noise(q * 55.0)), cover(z - edge));
		for (int k = 0; k < 4; k++) { float n = float(k); vec2 o = vec2(s - 0.142 - 0.013 * n - (z + 0.02) * 0.25, z + 0.018); c = mix(c, black, cover(min(0.0018 * (1.0 - abs(o.y) / 0.034), 0.034 - abs(o.y)) - abs(o.x))); }
		c = mix(c, vec3(0.45, 0.01, 0.02), cover(0.021 - gap)); float t = 0.020 * (1.0 - saw(round_ * 4.6)); c = mix(c, black, cover(0.0225 - t - gap) * 0.0); c = mix(c, white, cover(t - gap) + 0.0); c = mix(c, black, cover(0.0010 - abs(gap - 0.022)));
		vec2 e = eye * mat2(vec2(0.95, -0.31), vec2(0.31, 0.95)); c = mix(c, black, face * cover(oval(e, vec2(0.0195, 0.0130)))); c = mix(c, white, face * cover(min(oval(e, vec2(0.0160, 0.0098)), 0.0040 - e.y)));
	} else {                                                 // skull
		c = vec3(0.86, 0.80, 0.66) * (0.78 + 0.28 * noise(q * 45.0)); float k = cracks(q * 13.0 + 1.7); c = mix(c, vec3(0.16, 0.10, 0.06), (1.0 - smoothstep(0.004, 0.022, k)) * step(0.45, noise(q * 17.0 + 4.0)));
		c = mix(c, black, 0.92 * cover(oval(q - vec2(0.128, -0.030), vec2(0.026, 0.034)) + 0.004 * noise(q * 130.0)));
		c = mix(c, black, face * cover(0.0215 - length(eye * vec2(0.92, 1.0)) + 0.002 * noise(q * 200.0))); c = mix(c, shirt * 1.6 + 0.08, face * cover(0.0105 - length(eye)));
		float row = z + 0.104; c = mix(c, black, cover(0.0165 - abs(row)) * step(y, -0.01) * step(x, 0.070)); vec2 g = vec2(abs(fract(x / 0.0135) - 0.5) * 0.0135, abs(abs(row) - 0.0077)); c = mix(c, vec3(0.95, 0.90, 0.78), cover(min(0.0057 - g.x, 0.0066 - g.y)) * step(y, -0.01) * step(x, 0.0675));
	}
	return c;
}
void fragment() {
	vec3 p = vec3(UV, UV2.x) * 0.2;                          // metres
	float ax = abs(p.x);
	vec3 c = paint * 0.9;
	float side = p.y + 0.10;                                 // how far back from the cage
	float a, b;
	if (kind == 0) {                                        // two sweeps back from the cage
		a = 0.019 - abs(p.z - 0.004 - side * 0.42); b = 0.007 - abs(p.z + 0.030 - side * 0.42);
	} else if (kind == 1) {                                 // the chin and a band over the top
		a = max(-0.050 - p.z + side * 0.25, 0.017 - ax - step(p.z, 0.04)); b = 0.006 - abs(p.z + 0.044 - side * 0.25);
	} else {                                                 // points down the cheeks
		a = p.z - 0.060 + side * 0.55 + 0.020 * sin(side * 70.0); b = 0.006 - abs(a + 0.012);
	}
	if (kind < 3) { c = mix(c, shirt, cover(a)); c = mix(c, trim, cover(b)); }
	else c = painted(c, ax, atan(ax, -p.y) * 0.105, p.z, p.y, sign(p.x));
	float seam = p.y - 0.022 - 0.36 * p.z;                   // the plate at the back is its own piece
	c = mix(c, paint * 0.9, step(0.006, seam));
	// air holes: round, a pair over the forehead, one by the temple, the ear and the jaw
	float hole = p.y < -0.05 ? 0.0066 - length(vec2(ax - 0.044, p.z - 0.080)) : -1.0;
	if (ax > 0.045 && seam < 0.0) {
		hole = max(hole, 0.0066 - length(p.yz - vec2(-0.022, 0.066)));
		hole = max(hole, 0.0085 - length(p.yz - vec2(-0.010, -0.012)));
		hole = max(hole, 0.0060 - length(p.yz - vec2(-0.046, -0.082)));
	}
	hole = max(hole, seam > 0.0 && ax > 0.03 ? 0.0060 - length(p.yz - vec2(0.075, 0.060)) : -1.0);
	if (p.y > 0.06) {                                        // the number, on the plate
		vec2 q = vec2(-p.x / 0.036, (0.040 - p.z) / 0.030);
		vec2 u = vec2(0.5 + q.x * 0.62, (92.0 + 145.0 + q.y * 150.0) / 768.0);
		if (abs(q.x) < 0.75 && abs(q.y) < 1.0) c = mix(c, mark, texture(print, u).a * 0.9);
	}
	float pad = clamp(cover(hole) + UV2.y, 0.0, 1.0);
	c = mix(c, dark, pad);
	ALBEDO = FRONT_FACING ? c : dark;
	ROUGHNESS = mix(0.34, 0.9, pad); SPECULAR = 0.45;
	CLEARCOAT = 0.35 * (1.0 - pad); CLEARCOAT_ROUGHNESS = 0.12;
	NORMAL_MAP = normalize(vec3((texture(grain, UV * 3.0).xy * 2.0 - 1.0) * 0.04, 1.0)) * 0.5 + 0.5;
}
