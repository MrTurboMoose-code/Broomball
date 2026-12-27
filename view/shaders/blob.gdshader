shader_type spatial;
render_mode unshaded, shadows_disabled, depth_draw_never;
uniform float dark = 0.4;
void fragment() { float r = length(UV - 0.5) * 2.0; ALBEDO = vec3(0.03, 0.05, 0.10); ALPHA = dark * pow(clamp(1.0 - r * r, 0.0, 1.0), 2.0); }
