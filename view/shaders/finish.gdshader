shader_type canvas_item;
// The last touch on Ultra: a little sharper, a little more punch, slightly darker corners. No tint: the ice stays white (playtest, R51). Under the score and the menus.
uniform sampler2D screen : hint_screen_texture, repeat_disable, filter_linear;
uniform float sharp = 0.25;
uniform float colour = 1.08;
uniform float punch = 0.25;
uniform float corners = 0.25;
void fragment() {
	vec2 px = SCREEN_PIXEL_SIZE;
	vec3 c = texture(screen, SCREEN_UV).rgb;
	vec3 around = (texture(screen, SCREEN_UV + vec2(px.x, 0.0)).rgb + texture(screen, SCREEN_UV - vec2(px.x, 0.0)).rgb + texture(screen, SCREEN_UV + vec2(0.0, px.y)).rgb + texture(screen, SCREEN_UV - vec2(0.0, px.y)).rgb) * 0.25;
	c = clamp(c + (c - around) * sharp, 0.0, 1.0);
	c = clamp(mix(vec3(dot(c, vec3(0.2126, 0.7152, 0.0722))), c, colour), 0.0, 1.0);
	c = mix(c, c * c * (3.0 - 2.0 * c), punch);
	vec2 q = SCREEN_UV - 0.5;
	COLOR = vec4(c * (1.0 - smoothstep(0.25, 0.85, dot(q, q) * 1.8) * corners), 1.0);
}
