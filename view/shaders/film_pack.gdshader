shader_type canvas_item;
render_mode blend_disabled, unshaded;
// The game's picture turned into what a phone's video maker wants (NV12): brightness for every dot, then colour for every four, four bytes to a pixel. view/phone_film.gd reads it.
uniform sampler2D screen : filter_linear, repeat_disable;
uniform vec2 size = vec2(1280.0, 720.0);        // of the video
vec3 at(vec2 p) { return texture(screen, p / size).rgb; }
float bright(vec3 c) { return (16.0 + 219.0 * dot(c, vec3(0.2126, 0.7152, 0.0722))) / 255.0; }
vec2 tint(vec3 c) { float y = dot(c, vec3(0.2126, 0.7152, 0.0722)); return (128.0 + 224.0 * vec2((c.b - y) / 1.8556, (c.r - y) / 1.5748)) / 255.0; }
void fragment() {
	vec2 p = floor(UV * vec2(size.x * 0.25, size.y * 1.5));
	if (p.y < size.y) {
		vec2 q = vec2(p.x * 4.0 + 0.5, p.y + 0.5);
		COLOR = vec4(bright(at(q)), bright(at(q + vec2(1.0, 0.0))), bright(at(q + vec2(2.0, 0.0))), bright(at(q + vec2(3.0, 0.0))));
	} else {
		vec2 q = vec2(p.x * 4.0 + 1.0, (p.y - size.y) * 2.0 + 1.0);
		COLOR = vec4(tint(at(q)), tint(at(q + vec2(2.0, 0.0))));
	}
}
