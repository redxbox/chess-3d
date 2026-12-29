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
	vec3 n = normalize((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz);
	vec3 v = normalize((INV_VIEW_MATRIX * vec4(VIEW, 0.0)).xyz);
	float ndv = clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	// Body colour deepens toward the core and the foot, like light travelling
	// through a thick glass or a polished stone.
	float depth_mix = clamp(ndv * 1.15, 0.0, 1.0);
	vec3 albedo = mix(deep_color, body_color, mix(1.0, depth_mix, translucency));
	if (grain_amount > 0.0) {
		float rings = sin((length(local_pos.xz) * 70.0 + noise3(local_pos * 9.0) * 6.0 + local_pos.y * 4.0));
		albedo *= 1.0 - grain_amount * (0.5 + 0.5 * rings) * 0.22;
	}
	albedo *= mix(0.82, 1.0, smoothstep(0.0, 0.12, local_pos.y));
	ALBEDO = albedo;
	ROUGHNESS = roughness_value;
	SPECULAR = specular_value;
	METALLIC = 0.0;
	vec3 r = reflect(-v, n);
	float fresnel = 0.05 + 0.95 * pow(1.0 - ndv, 4.0);
	vec3 env = studio(r);
	// Light that enters the body and leaves on the far side: a soft glow along the
	// silhouette that keeps even the darkest set reading as a solid shape.
	float wrap = pow(1.0 - ndv, 2.0) * translucency;
	EMISSION = env * fresnel * reflection_strength + glow_color * wrap * 0.10 * (0.6 + 0.4 * n.y) + vec3(1.0, 0.8, 0.25) * highlight * 0.35;
}
