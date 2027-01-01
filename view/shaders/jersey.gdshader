shader_type spatial;
// Team jersey. UV is metres across and up the body, UV2.x runs down the sleeve (-1 = collar), UV2.y is 1 on the back.
render_mode cull_disabled;
uniform vec3 shirt : source_color = vec3(0.1, 0.35, 0.75);
uniform vec3 trim : source_color = vec3(0.95);
uniform vec3 dark : source_color = vec3(0.03, 0.03, 0.04);      // the third colour: nearly black, unless the team has its own
uniform vec3 neck : source_color = vec3(0.95);
uniform sampler2D hem_words : source_color, filter_linear_mipmap_anisotropic, hint_default_transparent, repeat_disable;      // written low on the front, in the dark band of pattern 16
uniform float crest_size = 1.0;
uniform int style = 0;                 // stripe pattern
uniform bool referee = false;
uniform bool plain = false;              // a coach's jacket: one colour
uniform float base_z = 0.80;           // height of the hem
uniform float shoulder_z = 1.42;
uniform vec4 arm_line = vec4(0.17, 1.44, 0.36, 1.25);      // shoulder and elbow as the jersey was made: metres across, metres up
uniform float crest_up = 0.03;             // the crest sits this much higher: more for goalies, who are always bent over
uniform sampler2D print : source_color, filter_linear_mipmap_anisotropic, hint_default_transparent;   // top half: name and number for the back, bottom half: crest for the front
uniform sampler2D folds : filter_linear_mipmap_anisotropic, repeat_disable;       // where the cloth creases, made by tools/gen_folds.py: red and green lean, blue is how deep
uniform sampler2D knit : filter_linear_mipmap_anisotropic, repeat_enable;          // the cloth itself, close up
uniform float turned = 1.0;            // -1 = the creases the other way round, so people don't all have the same ones
uniform float creased = 1.0;
float band(float x, float a, float b) { float w = fwidth(x) * 0.7 + 1e-5; return smoothstep(a - w, a + w, x) * (1.0 - smoothstep(b - w, b + w, x)); }
uniform vec3 spine_a = vec3(0.0, 0.9, 0.0);      // the hips and the top of the back, model space
uniform vec3 spine_b = vec3(0.0, 1.4, 0.0);
uniform float bulk = 0.0;               // heavier or lighter build: clothes sit this much further out (metres)
uniform vec3 drape = vec3(0.0);         // how far the loose cloth hangs away from the body right now (metres, model space)
uniform vec2 flap = vec2(0.0);          // x = running clock, y = how much it flaps (metres)
// Folds hanging down the body, deeper toward the hem. They shift as the cloth swings.
float fold(vec2 p, vec3 dr) { return p.x * 31.0 + 2.4 * sin(p.y * 5.5 + dr.x * 9.0) + 1.5 * sin(p.x * 12.0 + dr.z * 14.0) + (dr.x + dr.z) * 22.0; }
// A thin line, never thinner than a dot on the screen but fainter instead.
float line(float d, float w) { float f = fwidth(d) + 1e-6; return (1.0 - smoothstep(w, w + f, abs(d))) * clamp(w * 2.5 / f, 0.0, 1.0); }
uniform float hem = 0.42;                // how much of that at the hem: more for goalies, it lies over their pads
uniform float bent = 0.0;               // bent over: the cloth on the back is this much longer than it was made (share of its length)
varying float grown;                      // and round the body it's this many times wider. The print is sewn on, so it doesn't grow with it
varying float square_on;                  // 1 where the creases' picture is seen straight, 0 down the sides where it's stretched
void vertex() {
	square_on = smoothstep(0.10, 0.60, abs(NORMAL.z));
	vec3 axis = spine_b - spine_a, away = VERTEX - spine_a;
	away -= axis * clamp(dot(away, axis) / dot(axis, axis), -1.0, 1.0);
	vec3 round_it = normalize(away + vec3(1e-5));
	vec3 outward = normalize(mix(NORMAL, round_it, (1.0 - smoothstep(0.03, 0.12, UV.y - base_z)) * (1.0 - step(0.02, UV2.x))));      // at the hem the cloth is folded in: its two sides move together, or it tears
	float tall = (UV.y - base_z) / (shoulder_z - base_z);           // 0 at the hem, 1 at the shoulders
	float size = mix(mix(hem, 1.05, smoothstep(0.0, 0.36, tall)), 0.50, smoothstep(0.50, 1.05, tall));      // heavier: the belly most, then the chest, and shoulders and arms too. The hem stays in, or it's a skirt
	grown = 1.0 + bulk * (bulk > 0.0 ? size : 1.0 - smoothstep(shoulder_z - 0.16, shoulder_z, UV.y)) / 0.26;
	if (bulk > 0.0) {
		float belly = smoothstep(0.05, 0.36, tall) * (1.0 - smoothstep(0.5, 0.9, tall));
		float body = size * mix(1.0, mix(0.80, 1.40, smoothstep(-0.4, 0.8, round_it.z)), belly);      // out in front more than behind
		vec3 way = normalize(mix(round_it, NORMAL, max(smoothstep(0.45, 0.75, tall), smoothstep(0.0, 0.3, UV2.x))));      // the belly is full of folds: same there
		VERTEX += way * bulk * mix(body, 0.52 * (1.0 - smoothstep(0.9, 1.9, UV2.x)), smoothstep(0.0, 0.45, UV2.x)) * smoothstep(-0.7, 0.0, UV2.x);
	}
	else {                                      // slim: drawn in evenly toward the spine. Along the normals it would tear at every fold
		vec3 along = spine_b - spine_a, off = VERTEX - spine_a;
		off -= along * clamp(dot(off, along) / dot(along, along), 0.0, 1.0);
		VERTEX += normalize(off) * bulk * (1.0 - smoothstep(shoulder_z - 0.16, shoulder_z, UV.y)) * (1.0 - smoothstep(0.0, 0.4, UV2.x));
	}
	float s = UV2.x, arm = step(0.02, s);
	float down = clamp((shoulder_z - 0.06 - UV.y) / (shoulder_z - 0.06 - base_z), 0.0, 1.0);        // loosest at the hem
	float loose = (1.0 - arm) * down * down + arm * 0.55 * smoothstep(0.25, 1.0, s) * (1.0 - smoothstep(1.45, 1.85, s));      // and at the elbows, tight at the cuffs
	float wave = sin(UV.x * 19.0 + UV.y * 13.0 - flap.x * 13.0) + 0.6 * sin(UV.x * 31.0 - UV.y * 9.0 + flap.x * 17.0);
	vec3 d = drape * loose;
	float into = min(dot(d, outward), 0.0);      // both sides of the hem by the same amount, or the inside comes through the front (R48)
	VERTEX += d - outward * into * 0.85 + outward * ((wave + 0.8) * flap.y * loose + (sin(fold(UV, drape)) + 0.6) * 0.0045 * (1.0 - arm) * down);              // cloth lies against the body on one side and hangs off it on the other
	NORMAL = normalize(NORMAL + drape * loose * 2.0);
}
void fragment() {
	float h = UV.y - base_z, s = UV2.x, back = step(0.5, UV2.y);
	float arm = step(0.02, s);
	vec3 c = shirt;
	float sewn = 0.0; vec2 edge_n = vec2(0.0);            // the crest and numbers: thicker cloth sewn on top
	if (referee) {
		float k = arm > 0.5 ? UV.x * 0.8 + UV.y * 0.55 : UV.x;
		float w = fwidth(k) * 10.0 + 1e-4, p = abs(fract(k * 10.0 + 0.25) - 0.5) - 0.25;
		c = mix(vec3(0.015), vec3(0.93), clamp(p / w + 0.5, 0.0, 1.0));
		if (UV.x > 0.0) c = mix(c, vec3(0.75, 0.02, 0.02), band(s, 1.62, 1.86) * arm);
	} else if (plain) {
		c = mix(c, trim, max(band(s, 1.9, 3.0) * arm, band(h, -1.0, 0.03) * (1.0 - arm)));
		if (back < 0.5) c = mix(c, vec3(0.02), band(UV.x, -0.006, 0.006) * (1.0 - arm));
	} else {
		float t = 0.0, d = 0.0;
		if (style == 0) { t = band(h, 0.05, 0.10) + band(h, 0.13, 0.15); t = max(t * (1.0 - arm), arm * (band(s, 1.35, 1.62) )); d = arm * band(s, 1.43, 1.54); }
		else if (style == 1) { float k = abs(UV.x) - (0.085 + 0.44 * (shoulder_z + 0.04 - UV.y)), w = fwidth(k) + 1e-5; if (arm < 0.5 && UV.y < shoulder_z - 0.21) k = -1.0; /* it ends under the arm, or wide hips touch it again */ t = smoothstep(-w, w, k); d = max(band(h, -1.0, 0.045), arm * band(s, 1.72, 3.0)); d = max(d, band(k, -0.009, 0.003)); }
		else if (style == 2) { t = band(h, 0.24, 0.36) * (1.0 - arm) + arm * band(s, 0.75, 1.15); d = (band(h, 0.215, 0.24) + band(h, 0.36, 0.385)) * (1.0 - arm) + arm * (band(s, 0.69, 0.75) + band(s, 1.15, 1.21)); }
		else if (style == 4) { float k = UV.x + (UV.y - shoulder_z) * 0.62 + 0.17; t = band(k, -0.055, 0.055) * (1.0 - arm) + arm * band(s, 1.5, 3.0); d = (band(k, -0.072, -0.055) + band(k, 0.055, 0.072)) * (1.0 - arm) + arm * band(s, 1.43, 1.5); }
		else if (style == 5) { d = 0.0; t = band(h, -1.0, 0.02) * (1.0 - arm) + arm * band(s, 1.86, 3.0); }
		else if (style == 6) {                       // the sleeves fade into the third colour, then a wide band
			c = mix(c, dark, arm * smoothstep(0.45, 1.25, s) * 0.92); c = mix(c, shirt, arm * band(s, 1.27, 1.62));
			t = arm * band(s, 1.34, 1.54) + (1.0 - arm) * band(h, 0.05, 0.085) * step(0.13, abs(UV.x)); d = arm * band(s, 1.62, 3.0) + (1.0 - arm) * band(h, -1.0, 0.03);
		}
		else if (style == 7) { t = band(h, 0.045, 0.125) * (1.0 - arm) + arm * band(s, 0.86, 1.30); d = (band(h, 0.02, 0.045) + band(h, 0.125, 0.15)) * (1.0 - arm) + arm * (band(s, 0.76, 0.86) + band(s, 1.30, 1.40)); }
		else if (style == 8) { t = 0.0; }              // plain
		else if (style == 9) {                         // the shoulders in the second colour, edged in the third
			float k = UV.y - (shoulder_z + 0.056 - 0.12 * abs(UV.x) - 2.6 * max(abs(UV.x) - 0.125, 0.0));
			t = (1.0 - arm) * step(0.0, k) + arm * (1.0 - smoothstep(0.60, 0.61, s)); d = (1.0 - arm) * band(k, -0.016, 0.0) + arm * band(s, 0.61, 0.68);
			t += (1.0 - arm) * band(h, 0.095, 0.125) + arm * (band(s, 1.22, 1.36) + band(s, 1.66, 3.0)); d += (1.0 - arm) * (band(h, 0.065, 0.085) + band(h, 0.135, 0.155)) + arm * (band(s, 1.10, 1.20) + band(s, 1.38, 1.48));
		}
		else if (style == 10) { t = arm * (band(s, 0.92, 1.08) + band(s, 1.34, 1.50)); d = arm * band(s, 1.13, 1.29); }      // three bands on the sleeves, nothing else
		else if (style == 11) {                        // light shoulders and arms edged in the third colour, dark from the elbows
			float k = UV.y - (shoulder_z + 0.060 - 0.10 * abs(UV.x) - 2.6 * max(abs(UV.x) - 0.125, 0.0));
			t = (1.0 - arm) * step(0.0, k) + arm; d = (1.0 - arm) * band(k, -0.024, 0.0) + arm * step(1.02, s) * (1.0 - band(s, 1.12, 1.19) - band(s, 1.26, 1.33));
		}
		else if (style == 12) {                        // torn edges: shoulder caps, forearms and hem in the second colour
			float jag = abs(fract((arm > 0.5 ? (UV.x * (UV.x < 0.0 ? -1.0 : 1.0) * 0.6 - UV.y) : UV.x) * 13.0) - 0.5) * 0.16;
			float cap = arm > 0.5 ? 0.17 + jag * 0.6 - s : min(abs(UV.x) - 0.095 - jag * 0.12, UV.y - shoulder_z - 0.012 + 0.35 * max(abs(UV.x) - 0.12, 0.0) - jag * 0.12) * 5.0;
			t = max(step(0.0, cap), max(arm * step(1.30 + jag, s), (1.0 - arm) * (1.0 - step(0.022 + jag * 0.16, h))));
			d = max(band(cap, -0.07, 0.0), max(arm * band(s - jag, 1.20, 1.30), (1.0 - arm) * band(h - jag * 0.16, 0.022, 0.034)));
		}
		else if (style == 13) {                        // light, black, third, black, light
			float x = arm > 0.5 ? (s - 0.98) / 0.62 : (0.185 - h) / 0.185;
			c = mix(c, trim, band(x, 0.0, 1.01)); c = mix(c, vec3(0.012), band(x, 0.16, 0.72)); c = mix(c, dark, band(x, 0.29, 0.59));
		}
		else if (style == 14 || style == 19) {         // the shoulders, and one band edged in the third colour. 14 has dark cuffs, 19 a line under the shoulders
			float k = UV.y - (shoulder_z + 0.038 - 0.05 * abs(UV.x) - 1.6 * max(abs(UV.x) - 0.125, 0.0));
			t = (1.0 - arm) * (step(0.0, k) + band(h, 0.065, 0.135)) + arm * (1.0 - smoothstep(0.42, 0.43, s) + band(s, 1.16, 1.44)); d = (1.0 - arm) * (band(h, 0.04, 0.065) + band(h, 0.135, 0.16)) + arm * (band(s, 1.07, 1.16) + band(s, 1.44, 1.53));
			if (style == 14) t += arm * step(1.80, s); else d += (1.0 - arm) * band(k, -0.014, 0.0) + arm * band(s, 0.43, 0.48);
		}
		else if (style == 15) { t = band(h, 0.062, 0.128) * (1.0 - arm) + arm * band(s, 0.98, 1.30); d = (band(h, 0.030, 0.050) + band(h, 0.140, 0.160)) * (1.0 - arm) + arm * (band(s, 0.84, 0.93) + band(s, 1.35, 1.44)); }
		else if (style == 16) {                        // second, third, black with words, third, white, and the rest in the second colour. Low in the middle, up to the sides. Higher in front, where the shirt folds when they bend (not on goalies: hem)
			float x = arm > 0.5 ? (s - 1.05) / 0.50 : (mix(hem > 0.6 ? 0.225 : 0.300, 0.232, back) + mix(0.10, 0.30, back) * (sqrt(UV.x * UV.x + 0.0009) - 0.03) - h) / 0.138;
			c = mix(c, vec3(0.90), arm * band(x, -0.07, 0.0)); c = mix(c, trim, step(0.0, x)); c = mix(c, dark, band(x, 0.17, 0.29) + band(x, 0.70, 0.82)); c = mix(c, vec3(0.012), band(x, 0.29, 0.70)); c = mix(c, vec3(0.90), band(x, 0.82, 0.97));
			vec4 said = texture(hem_words, vec2(0.5 + UV.x / 0.42, clamp((x - 0.29) / 0.41, 0.0, 1.0)));
			c = mix(c, said.rgb, said.a * (1.0 - arm) * (1.0 - back) * step(abs(UV.x), 0.20));
		}
		else if (style == 17) {                        // shoulders and forearms in the second colour, dark lines between
			float k = UV.y - (shoulder_z + 0.056 - 0.12 * abs(UV.x) - 2.6 * max(abs(UV.x) - 0.125, 0.0));
			t = (1.0 - arm) * (step(0.0, k) + band(h, -1.0, 0.055)) + arm * (1.0 - smoothstep(0.52, 0.53, s) + step(1.42, s)); d = (1.0 - arm) * (band(k, -0.030, -0.014) + band(h, 0.085, 0.130)) + arm * (band(s, 0.60, 0.68) + band(s, 1.12, 1.32));
		}
		else if (style == 18) { t = band(h, 0.095, 0.155) * (1.0 - arm) + arm * band(s, 1.14, 1.36); }      // one band
		else { t = band(h, -1.0, 0.085) * (1.0 - arm) + arm * band(s, 1.5, 3.0); d = band(h, 0.085, 0.105) * (1.0 - arm) + arm * band(s, 1.42, 1.5); }
		c = mix(c, trim, clamp(t, 0.0, 1.0)); c = mix(c, dark, clamp(d, 0.0, 1.0));
	}
	float band_in = smoothstep(-fwidth(s), fwidth(s), s + 0.5);
	// creases: one picture each for the front and back of the body and the sleeves
	vec2 fq, across = vec2(1.0, 0.0), up = vec2(0.0, 1.0);
	vec2 off = vec2(drape.x, drape.y) * 0.22 * clamp((shoulder_z - UV.y) * 2.0, 0.0, 1.0);             // they shift as the cloth swings
	float sg = UV.x < 0.0 ? -1.0 : 1.0;
	vec2 e = normalize(arm_line.zw - arm_line.xy);
	if (arm > 0.5) {
		vec2 p = vec2(abs(UV.x), UV.y) - arm_line.xy;
		fq = vec2(s / 2.1, 0.5 - dot(p, vec2(-e.y, e.x)) / 0.24);
		across = vec2(e.x * sg, e.y); up = vec2(-e.y * sg, e.x);
	} else {
		fq = vec2(0.5 + turned * (UV.x + off.x) / 0.64, 1.0 - ((UV.y - base_z) * 0.62 / (shoulder_z - base_z) + 0.04 + off.y) / 0.74);
		across.x = turned;
	}
	vec2 per = arm > 0.5 ? vec2(0.27 * 2.1, 0.24) : vec2(0.64, 0.74);
	vec2 gx = vec2(length(dFdx(UV))) / per * 0.5, gy = vec2(length(dFdy(UV))) / per * 0.5;
	vec3 f = textureGrad(folds, (clamp(fq, 0.012, 0.988) + vec2(back, arm)) * 0.5, vec2(gx.x, 0.0), vec2(0.0, gy.y)).rgb;
	float strong = creased * band_in * mix(0.15, 1.0, square_on);
	vec2 lean = (f.rg * 2.0 - 1.0) * strong;
	vec2 n = across * lean.x + up * lean.y;
	float deep = (f.b - 0.5) * strong;
	if (arm < 0.5 && s > -0.5 && !plain && !referee) {
		float past = max(abs(UV.x) * max(grown, 1.0) - 0.095, 0.0);
		float x = UV.x * max(grown, 0.95) + sg * past * past * 14.0;                    // measured round the body, as the cloth lies: further than straight across once it curves away
		vec2 q = back > 0.5 ? vec2(0.5 - x / 0.42, 0.5 * (shoulder_z + 0.015 - UV.y) * (1.0 + bent) / 0.42) : vec2(0.5 + x / (0.40 * crest_size), 0.5 + 0.5 * (shoulder_z + crest_up - UV.y) * (1.0 - 0.5 * bent) / (0.40 * crest_size));
		vec2 soft = (textureLod(folds, (clamp(fq, 0.012, 0.988) + vec2(back, arm)) * 0.5, 3.0).rg * 2.0 - 1.0) * creased * square_on;      // only the big ones, or its edge frays
		q += vec2(across.x * soft.x * (back > 0.5 ? 1.0 : -1.0), soft.y * 0.5) * 0.016;                  // and it goes in and out of the creases with it
		bool on = q.x > 0.0 && q.x < 1.0 && (back > 0.5 ? (q.y > 0.0 && q.y < 0.5) : (q.y > 0.5 && q.y < 1.0));
		vec4 p = textureGrad(print, q, dFdx(q), dFdy(q));
		if (on) {
			float w = 0.0042, high = textureGrad(print, q - vec2(0.0, w), dFdx(q), dFdy(q)).a, low = textureGrad(print, q + vec2(0.0, w), dFdx(q), dFdy(q)).a;
			float l = textureGrad(print, q - vec2(w * 2.0, 0.0), dFdx(q), dFdy(q)).a, r = textureGrad(print, q + vec2(w * 2.0, 0.0), dFdx(q), dFdy(q)).a;
			c *= 1.0 - 0.45 * high * (1.0 - p.a);                 // its shadow on the jersey just below
			c = mix(c, p.rgb * (0.93 + 0.07 * low), p.a);
			edge_n = vec2((l - r) * (back > 0.5 ? -1.0 : 1.0), (high - low)) * -0.55;
			sewn = p.a;
		}
	}
	c = mix(referee ? vec3(0.02) : neck, c, band_in);       // the band round the neck
	c *= 1.0 + (deep < 0.0 ? deep * 1.05 : deep * 0.22);
	// shade in the armpit, down the side of the body and on the inside of the sleeve
	float under = smoothstep(shoulder_z - 0.03, shoulder_z - 0.12, UV.y) * step(-0.5, s);
	float side = smoothstep(arm_line.x - 0.115, arm_line.x - 0.035, abs(UV.x)) * smoothstep(shoulder_z - 0.50, shoulder_z - 0.22, UV.y) * (1.0 - arm);
	float along = arm_line.y + (abs(UV.x) - arm_line.x) * (arm_line.w - arm_line.y) / (arm_line.z - arm_line.x);
	float inner = arm * smoothstep(-0.005, 0.05, along - UV.y) * (1.0 - smoothstep(0.6, 1.4, s));
	c *= 1.0 - 0.62 * max(under * side, inner);
	// seams: where the sleeve is sewn on, two rows of stitching along the hem and cuffs, and the edge of the neck band
	float hole = abs(UV.x) - (arm_line.x + 0.012 - 0.25 * max(0.0, shoulder_z - 0.02 - UV.y));
	float seam = line(hole, 0.0018) * step(shoulder_z - 0.15, UV.y) * step(-0.5, s);
	float cuff = (s - 1.90) * 0.27;
	float row = arm > 0.5 ? min(abs(cuff), abs(cuff - 0.006)) : min(abs(h - 0.020), abs(h - 0.026));
	float run = arm > 0.5 ? dot(UV, vec2(-e.y * sg, e.x)) : UV.x;
	float thread = 0.5 + 0.5 * clamp(sin(run * 1500.0) * 2.0, -1.0, 1.0) * (1.0 - smoothstep(0.0008, 0.0022, fwidth(run)));
	seam = max(seam, line(row, 0.0009) * thread * 0.8 * step(-0.4, s));
	seam = max(seam, line((s + 0.5) / 9.0, 0.0011) * 0.9);
	c *= 1.0 - 0.50 * seam;
	n.y += (s < -0.45 ? 0.0 : 1.0) * line(row - 0.002, 0.0016) * 0.35;
	// the knit
	vec3 k = texture(knit, UV / 0.036).rgb;
	float cloth = (1.0 - 0.55 * sewn) * (1.0 - smoothstep(0.0005, 0.0013, length(fwidth(UV)))) * smoothstep(0.05, 0.4, square_on);      // gone before it can shimmer
	c *= mix(1.0, k.b * 1.09, cloth * 0.9);
	n += (k.rg * 2.0 - 1.0) * 0.55 * cloth * vec2(1.0, 1.0);
	float grey = dot(c, vec3(0.2126, 0.7152, 0.0722));
	c = mix(vec3(grey), c, 0.90) * 0.74;                       // dyed cloth, not paint
	if (!FRONT_FACING) c *= 0.35;
	ALBEDO = c;
	ROUGHNESS = mix(0.74, 0.60, sewn); SPECULAR = 0.22;
	AO = clamp(1.0 + deep * 1.3, 0.25, 1.0) * (1.0 - 0.4 * max(under * side, inner)); AO_LIGHT_AFFECT = 0.45;
	NORMAL_MAP = normalize(vec3(n.x * 1.15 + edge_n.x, -n.y * 1.15 + edge_n.y, 1.0)) * 0.5 + 0.5;
}
