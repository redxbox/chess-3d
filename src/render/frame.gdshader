shader_type spatial;
// Lacquered frame: wood grain or polished stone, under a clear gloss coat.
render_mode blend_mix, depth_draw_opaque, cull_back, diffuse_burley, specular_schlick_ggx;

uniform vec3 base_color : source_color = vec3(0.30, 0.15, 0.08);
uniform vec3 grain_color : source_color = vec3(0.16, 0.07, 0.035);
uniform float grain_amount : hint_range(0.0, 1.0) = 1.0;
uniform float roughness_value : hint_range(0.0, 1.0) = 0.18;
uniform float gloss : hint_range(0.0, 2.0) = 0.6;
uniform bool use_tex = false;
uniform sampler2D frame_tex : source_color, filter_linear_mipmap, repeat_enable;

varying vec3 world_pos;
varying vec3 world_normal;

float hash21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

float noise2(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash21(i), hash21(i + vec2(1, 0)), f.x), mix(hash21(i + vec2(0, 1)), hash21(i + vec2(1, 1)), f.x), f.y);
}

vec3 studio(vec3 r) {
	float up = clamp(r.y, -1.0, 1.0);
	vec3 col = mix(vec3(0.04, 0.045, 0.06), vec3(0.18, 0.20, 0.24), smoothstep(-0.2, 0.6, up));
	col += vec3(1.0, 0.97, 0.92) * 1.2 * smoothstep(0.82, 0.95, up);
	return col;
}

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	world_normal = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	// Grain runs along each side of the frame.
	vec2 p = abs(world_pos.x) > abs(world_pos.z) ? vec2(world_pos.z, world_pos.x) : vec2(world_pos.x, world_pos.z);
	float n = noise2(vec2(p.x * 0.6, p.y * 9.0)) * 0.6 + noise2(vec2(p.x * 2.0, p.y * 30.0)) * 0.4;
	float stripes = 0.5 + 0.5 * sin(p.y * 38.0 + n * 9.0 + world_pos.y * 20.0);
	float g = pow(stripes, 3.0) * grain_amount;
	ALBEDO = mix(base_color, grain_color, g * 0.85);
	if (use_tex) {
		ALBEDO = texture(frame_tex, vec2(p.x * 0.18, p.y * 0.18 + world_pos.y * 0.3)).rgb * base_color / vec3(0.25, 0.13, 0.07);
	}
	ROUGHNESS = roughness_value;
	SPECULAR = 0.5;
	vec3 nw = normalize((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz);
	vec3 v = normalize((INV_VIEW_MATRIX * vec4(VIEW, 0.0)).xyz);
	float ndv = clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	float fresnel = 0.04 + 0.96 * pow(1.0 - ndv, 5.0);
	EMISSION = studio(reflect(-v, nw)) * fresnel * gloss;
}
