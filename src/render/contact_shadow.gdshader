shader_type spatial;
// Soft ambient-occlusion pool under a piece. It grounds the piece on the board
// even where the sun shadow falls away from the camera.
render_mode blend_mix, depth_draw_never, cull_disabled, unshaded, shadows_disabled;

uniform float strength : hint_range(0.0, 1.0) = 0.55;

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float d = length(p);
	float a = 1.0 - smoothstep(0.25, 1.0, d);
	ALBEDO = vec3(0.0);
	ALPHA = a * a * strength;
}
