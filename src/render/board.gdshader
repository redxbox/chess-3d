shader_type spatial;
// The 64 squares as one polished slab. The checker, the stone figure and the
// mirror of the pieces are all evaluated here, so the whole grid is one draw.
render_mode blend_mix, depth_draw_opaque, cull_back, diffuse_burley, specular_schlick_ggx;

uniform vec3 light_square : source_color = vec3(0.86, 0.84, 0.79);
uniform vec3 dark_square : source_color = vec3(0.20, 0.24, 0.30);
uniform float square_size = 1.0;
uniform float figure_amount : hint_range(0.0, 1.0) = 0.35;
uniform float roughness_value : hint_range(0.0, 1.0) = 0.12;
uniform float reflection_strength : hint_range(0.0, 1.0) = 0.42;
uniform float reflection_enabled = 0.0;
uniform sampler2D reflection_tex : source_color, filter_linear, repeat_disable;
uniform mat4 reflection_matrix;
uniform float board_top = 0.07;
uniform float grain_amount : hint_range(0.0, 1.0) = 0.0;
// Real wood veneer: each square takes its own window of a scanned texture.
uniform bool use_wood = false;
uniform sampler2D light_tex : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D dark_tex : source_color, filter_linear_mipmap, repeat_enable;
uniform float wood_gain = 1.0;
uniform vec3 light_mul = vec3(1.0);
uniform vec3 dark_mul = vec3(1.0);

varying vec3 world_pos;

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

float fbm(vec2 p) {
	float s = 0.0;
	float a = 0.5;
	for (int i = 0; i < 4; i++) {
		s += a * noise2(p);
		p = p * 2.03 + vec2(17.1, 9.2);
		a *= 0.5;
	}
	return s;
}

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 g = world_pos.xz / square_size + 4.0;
	vec2 cell = floor(g);
	// Square A1 (file 0, rank 7 in board space) is dark, as on a real board.
	float is_light = mod(cell.x + cell.y, 2.0) < 0.5 ? 1.0 : 0.0;
	// Crisp, anti-aliased edges between squares.
	vec2 fw = max(fwidth(g), vec2(0.0001));
	vec2 edge = abs(fract(g) - 0.5);
	vec2 aa = smoothstep(vec2(0.5) - fw, vec2(0.5), edge);
	float seam = max(aa.x, aa.y);
	// Stone figure, faded out where a square is only a few pixels wide.
	float detail = 1.0 - smoothstep(0.02, 0.08, max(fw.x, fw.y));
	vec2 q = g * 1.7 + cell * 3.17;
	float cloud = fbm(q * 0.9);
	float veins = smoothstep(0.62, 0.70, fbm(q * 2.4 + cloud * 2.0)) * 0.5;
	vec3 base = mix(dark_square, light_square, is_light);
	base *= 1.0 - figure_amount * detail * (cloud * 0.22 + veins * (is_light > 0.5 ? 0.18 : -0.25));
	if (grain_amount > 0.0) {
		// Parquet: the grain turns a quarter between neighbouring squares.
		vec2 local = is_light > 0.5 ? g : g.yx;
		float warp = fbm(vec2(local.x * 0.9, local.y * 5.0) + cell * 5.3) * 9.0;
		float lines = 0.5 + 0.5 * sin(local.y * 38.0 + warp + sin(local.x * 3.0 + cell.x) * 1.5);
		lines = pow(lines, 3.0) * (0.6 + 0.6 * noise2(local * vec2(1.5, 9.0) + cell * 3.1));
		float fibre = noise2(vec2(local.x * 2.0, local.y * 180.0) + cell * 11.0);
		float gr = (lines * 0.75 + fibre * 0.35) * mix(0.35, 1.0, detail);
		base *= 1.0 - grain_amount * gr * (is_light > 0.5 ? 0.30 : 0.22);
	}
	if (use_wood) {
		vec2 offset = vec2(hash21(cell), hash21(cell + 7.3));
		vec2 uv = fract(g) * 0.5 + offset;
		vec3 wood = is_light > 0.5 ? texture(light_tex, uv).rgb : texture(dark_tex, uv).rgb;
		base = wood * wood_gain * mix(dark_mul, light_mul, is_light);
	}
	base = mix(base, base * 0.70, seam * 0.7);
	ALBEDO = base;
	ROUGHNESS = roughness_value + seam * 0.3;
	SPECULAR = mix(0.5, 0.25, grain_amount);
	float ndv = clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	float fresnel = 0.10 + 0.90 * pow(1.0 - ndv, 4.0);
	vec3 refl = vec3(0.0);
	if (reflection_enabled > 0.5) {
		vec4 clip = reflection_matrix * vec4(world_pos.x, board_top, world_pos.z, 1.0);
		vec2 ruv = clip.xy / clip.w * 0.5 + 0.5;
		ruv.y = 1.0 - ruv.y;
		vec2 px = vec2(0.0015, 0.0025);
		vec4 s = texture(reflection_tex, ruv) * 0.4;
		s += texture(reflection_tex, ruv + px) * 0.15;
		s += texture(reflection_tex, ruv - px) * 0.15;
		s += texture(reflection_tex, ruv + vec2(px.x, -px.y)) * 0.15;
		s += texture(reflection_tex, ruv + vec2(-px.x, px.y)) * 0.15;
		refl = s.rgb * s.a;
		// Light squares mirror less than the dark lacquered ones, as in the original.
		refl *= mix(1.0, 0.55, is_light) * (1.0 - seam * 0.7);
		ALBEDO *= 1.0 - s.a * reflection_strength * mix(0.6, 0.25, is_light);
	}
	EMISSION = refl * reflection_strength * (0.55 + fresnel);
}
