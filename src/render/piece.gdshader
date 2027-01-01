shader_type spatial;
// Chess Titans style piece: a polished, slightly translucent body that mirrors
// a soft studio. The studio is evaluated analytically in the shader so the look
// is identical on every renderer and costs no reflection probe.
render_mode blend_mix, depth_draw_opaque, cull_back, diffuse_burley, specular_schlick_ggx;

uniform vec3 body_color : source_color = vec3(0.92, 0.90, 0.86);
uniform vec3 deep_color : source_color = vec3(0.70, 0.66, 0.60);
uniform float roughness_value : hint_range(0.0, 1.0) = 0.16;
uniform float specular_value : hint_range(0.0, 1.0) = 0.55;
uniform float reflection_strength : hint_range(0.0, 2.0) = 0.55;
uniform float translucency : hint_range(0.0, 1.0) = 0.35;
uniform vec3 glow_color : source_color = vec3(1.0, 0.95, 0.85);
uniform float grain_amount : hint_range(0.0, 1.0) = 0.0;
uniform float highlight : hint_range(0.0, 1.0) = 0.0;
uniform float metal : hint_range(0.0, 1.0) = 0.0;
uniform float edge_darken : hint_range(0.0, 1.0) = 0.0;
// A soft light along the silhouette, so a dark piece stands out on a dark square.
uniform float rim_amount : hint_range(0.0, 2.0) = 0.0;
uniform vec3 rim_color : source_color = vec3(1.0, 0.92, 0.80);
// Sculpted set: the scanned paint as a detail layer, its normal and AO maps.
uniform bool use_maps = false;
uniform sampler2D detail_map : source_color, filter_linear_mipmap;
uniform sampler2D normal_tex : hint_normal, filter_linear_mipmap;
uniform sampler2D arm_tex : filter_linear_mipmap;
uniform float detail_mean = 0.8;
uniform float detail_strength : hint_range(0.0, 1.0) = 0.6;
// Metal crown: everything above accent_height (in piece space) is gilded.
uniform float accent_height = 99.0;
// A gilded collar between these heights, for pieces with no crown to gild.
uniform float band_low = 99.0;
uniform float band_high = 99.0;
uniform vec3 accent_color : source_color = vec3(0.92, 0.70, 0.30);
// Stone sets: a real stone texture wrapped round the piece.
uniform bool use_pattern = false;
uniform sampler2D pattern_tex : source_color, filter_linear_mipmap, repeat_enable;
uniform float pattern_mix = 0.0;
uniform float pattern_gain = 1.0;

varying vec3 local_pos;
varying vec3 world_normal;
varying vec3 world_pos;

float hash31(vec3 p) {
	p = fract(p * 0.1031);
	p += dot(p, p.yzx + 33.33);
	return fract((p.x + p.y) * p.z);
}

float noise3(vec3 p) {
	vec3 i = floor(p);
	vec3 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	float n000 = hash31(i);
	float n100 = hash31(i + vec3(1, 0, 0));
	float n010 = hash31(i + vec3(0, 1, 0));
	float n110 = hash31(i + vec3(1, 1, 0));
	float n001 = hash31(i + vec3(0, 0, 1));
	float n101 = hash31(i + vec3(1, 0, 1));
	float n011 = hash31(i + vec3(0, 1, 1));
	float n111 = hash31(i + vec3(1, 1, 1));
	return mix(mix(mix(n000, n100, f.x), mix(n010, n110, f.x), f.y),
		mix(mix(n001, n101, f.x), mix(n011, n111, f.x), f.y), f.z);
}

// A dark studio with a large overhead softbox, a warm key box to the left and
// a cool strip behind: the three shapes the eye reads as "polished".
vec3 studio(vec3 r) {
	float up = clamp(r.y, -1.0, 1.0);
	vec3 col = mix(vec3(0.05, 0.055, 0.07), vec3(0.20, 0.22, 0.26), smoothstep(-0.25, 0.55, up));
	col += vec3(1.0, 0.97, 0.92) * 1.6 * smoothstep(0.80, 0.93, up);
	vec3 key_dir = normalize(vec3(-0.55, 0.65, 0.52));
	col += vec3(1.0, 0.92, 0.80) * 1.3 * smoothstep(0.90, 0.975, dot(r, key_dir));
	vec3 rim_dir = normalize(vec3(0.35, 0.35, -0.87));
	col += vec3(0.75, 0.85, 1.0) * 0.8 * smoothstep(0.92, 0.985, dot(r, rim_dir));
	// The board below reflects back as a faint warm floor.
	col += vec3(0.16, 0.12, 0.09) * smoothstep(0.0, -0.5, up);
	return col;
}

void vertex() {
	local_pos = VERTEX;
	world_normal = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec3 view_n = NORMAL;
	float ao = 1.0;
	float detail = 1.0;
	if (use_maps) {
		vec3 nm = texture(normal_tex, UV).xyz * 2.0 - 1.0;
		view_n = normalize(TANGENT * nm.x + BINORMAL * nm.y + NORMAL * nm.z);
		NORMAL_MAP = texture(normal_tex, UV).xyz;
		ao = texture(arm_tex, UV).r;
		vec3 d = texture(detail_map, UV).rgb;
		detail = clamp(dot(d, vec3(0.3333)) / detail_mean, 0.55, 1.35);
	}
	vec3 n = normalize((INV_VIEW_MATRIX * vec4(view_n, 0.0)).xyz);
	vec3 v = normalize((INV_VIEW_MATRIX * vec4(VIEW, 0.0)).xyz);
	float ndv = clamp(dot(view_n, VIEW), 0.0, 1.0);
	float gild = smoothstep(accent_height - 0.004, accent_height + 0.004, local_pos.y);
	gild = max(gild, smoothstep(band_low - 0.004, band_low + 0.004, local_pos.y) * (1.0 - smoothstep(band_high - 0.004, band_high + 0.004, local_pos.y)));
	// Body colour deepens toward the core and the foot, like light travelling
	// through a thick glass or a polished stone.
	float depth_mix = clamp(ndv * 1.15, 0.0, 1.0);
	vec3 albedo = mix(deep_color, body_color, mix(1.0, depth_mix, translucency));
	if (grain_amount > 0.0) {
		// Long grain running up the piece, warped like a real billet of wood,
		// with finer fibres between the growth lines.
		vec3 q = local_pos * vec3(1.0, 0.25, 1.0);
		float warp = noise3(local_pos * vec3(6.0, 1.5, 6.0)) * 2.0 + noise3(local_pos * 18.0) * 0.4;
		float lines = 0.5 + 0.5 * sin((q.x * 0.8 + q.z * 0.6) * 95.0 + warp * 6.0);
		lines = pow(lines, 3.0);
		float fibre = noise3(local_pos * vec3(140.0, 12.0, 140.0));
		float g = clamp(lines * 0.8 + fibre * 0.35, 0.0, 1.0);
		albedo = mix(albedo, deep_color, g * grain_amount * 0.55);
	}
	if (use_pattern) {
		vec2 puv = vec2(atan(local_pos.x, local_pos.z) * 0.3183 + 0.5, local_pos.y * 0.9);
		vec3 stone = texture(pattern_tex, puv).rgb * pattern_gain;
		albedo = mix(albedo, stone * mix(1.0, depth_mix, 0.4), pattern_mix);
	}
	// Darken toward the silhouette so a pale piece stays legible on a pale square.
	albedo *= mix(1.0, smoothstep(-0.1, 0.75, ndv), edge_darken);
	albedo *= mix(0.78, 1.0, smoothstep(0.0, 0.12, local_pos.y));
	albedo *= mix(1.0, detail, detail_strength) * mix(1.0, ao, 0.85);
	float metal_mix = max(metal, gild);
	vec3 tint = mix(body_color, accent_color, gild);
	albedo = mix(albedo, accent_color * ao, gild);
	ALBEDO = albedo;
	ROUGHNESS = mix(roughness_value, 0.22, gild);
	AO = ao;
	SPECULAR = specular_value;
	METALLIC = 0.0;
	vec3 r = reflect(-v, n);
	float fresnel = mix(0.05, 0.65, metal_mix) + (1.0 - mix(0.05, 0.65, metal_mix)) * pow(1.0 - ndv, 4.0);
	vec3 env = studio(r) * mix(vec3(1.0), tint * 1.5, metal_mix) * mix(1.0, ao, 0.7);
	if (metal_mix > 0.0) {
		ALBEDO = albedo * (1.0 - metal_mix * 0.6);
	}
	// Light that enters the body and leaves on the far side: a soft glow along the
	// silhouette that keeps even the darkest set reading as a solid shape.
	float wrap = pow(1.0 - ndv, 2.0) * translucency;
	EMISSION = env * fresnel * mix(reflection_strength, 1.1, gild) + glow_color * wrap * 0.10 * (0.6 + 0.4 * n.y) + vec3(1.0, 0.8, 0.25) * highlight * 0.35
		+ rim_color * pow(1.0 - ndv, 2.5) * rim_amount * (0.45 + 0.55 * clamp(n.y + 0.5, 0.0, 1.0)) * (1.0 - gild);
}
