shader_type canvas_item;
// Rounds the corners of a picture drawn across its whole rect (UV 0..1).
uniform float aspect = 1.44;
uniform float radius = 0.09;

void fragment() {
	vec2 p = (UV - 0.5) * vec2(aspect, 1.0);
	vec2 b = vec2(aspect, 1.0) * 0.5 - radius;
	float d = length(max(abs(p) - b, 0.0)) - radius;
	vec4 c = texture(TEXTURE, UV);
	c.a *= 1.0 - smoothstep(-0.003, 0.003, d);
	COLOR = c * COLOR;
}
