shader_type spatial;
render_mode cull_disabled, diffuse_toon;

// Unified BRO Himalayan road-junction apron shader:
// Covers Y-junction & T-junction merge zones with ONE seamless, unbroken surface
// (eliminating crossing edge stripes, diagonal ribbon seams, and ghost alpha gaps).
// Vertex COLOR encodes:
//   COLOR.r = tarmac weight (1.0 = BRO asphalt, 0.0 = compacted gravel flare)
//   COLOR.g = outer shoulder dust blend (0 = clean road surface, 1 = dusty verge)
//   COLOR.b = white edge/give-way paint mask
//   COLOR.a = smooth feathered outer edge alpha

uniform vec3 tarmac_color : source_color = vec3(0.22, 0.24, 0.28);
uniform vec3 dust_color : source_color = vec3(0.68, 0.59, 0.45);
uniform vec3 gravel_color : source_color = vec3(0.75, 0.63, 0.45);
uniform vec3 gravel_rut_color : source_color = vec3(0.62, 0.50, 0.34);
uniform vec3 shadow_tint : source_color = vec3(0.50, 0.64, 0.86);
uniform float snow_cover : hint_range(0.0, 1.0) = 0.0;
uniform vec3 snow_color : source_color = vec3(0.94, 0.96, 1.0);

varying vec3 v_world_pos;
varying vec4 v_mask;

float hash21(vec2 p) {
	p = fract(p * vec2(127.1, 311.7));
	p += dot(p, p + 34.23);
	return fract(p.x * p.y);
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(
		mix(hash21(i), hash21(i + vec2(1.0, 0.0)), f.x),
		mix(hash21(i + vec2(0.0, 1.0)), hash21(i + vec2(1.0, 1.0)), f.x),
		f.y
	);
}

float fbm(vec2 p) {
	float v = 0.0;
	float a = 0.54;
	for (int i = 0; i < 3; i++) {
		v += a * vnoise(p);
		p = p * 2.08 + vec2(9.1, 4.3);
		a *= 0.48;
	}
	return v;
}

void vertex() {
	v_world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_mask = COLOR;
}

void fragment() {
	vec2 wp = v_world_pos.xz;
	float brush = fbm(wp * 0.14);
	float grit = vnoise(wp * 1.45);
	float edge_n = (fbm(wp * 0.28) - 0.5) * 0.18;

	// Solid earth-anchored dusty shoulder plunging into ground + soft outer feather!
	float alpha = smoothstep(0.02, 0.38, v_mask.a + edge_n * (1.0 - v_mask.a));
	if (alpha < 0.04) {
		discard;
	}

	// Match ghibli_road.gdshader asphalt & gravel tones 1:1 so junction melts invisibly into roads!
	vec3 asphalt = tarmac_color * 0.96 * (0.94 + brush * 0.12 + (grit - 0.5) * 0.06);
	vec3 gravel = mix(gravel_rut_color, gravel_color, 0.48 + 0.42 * brush) * (0.94 + grit * 0.12);

	bool is_yellow = (v_mask.b > 0.5 && v_mask.r < 0.2 && v_mask.g > 0.8);
	float tarmac_w = is_yellow ? 1.0 : smoothstep(0.20, 0.80, v_mask.r + (brush - 0.5) * 0.25);
	vec3 col = mix(gravel, asphalt, tarmac_w);

	// Soft ochre dust along outer junction verge (skip on yellow centerline dashes)
	float dust_w = is_yellow ? 0.0 : clamp(v_mask.g + (brush - 0.5) * 0.14, 0.0, 1.0);
	col = mix(col, dust_color, dust_w * 0.85);

	// Crisp weathered BRO white edge/give-way markings AND continuous yellow centerline dashes!
	if (v_mask.b > 0.02) {
		float wear = smoothstep(0.18, 0.62, brush + 0.24);
		vec3 paint_rgb = is_yellow ? vec3(0.96, 0.79, 0.22) : vec3(0.94, 0.92, 0.86);
		col = mix(col, paint_rgb, clamp(v_mask.b * wear * 0.92, 0.0, 0.94));
	}

	if (snow_cover > 0.005) {
		float sw = clamp(snow_cover * 0.68 + (brush - 0.5) * 0.22 * snow_cover, 0.0, 1.0);
		col = mix(col, snow_color, sw);
	}

	ALBEDO = col;
	ALPHA = alpha;
	ROUGHNESS = 0.96;
	METALLIC = 0.0;
	SPECULAR = 0.0;
}

void light() {
	float ndl = dot(NORMAL, LIGHT);
	float cel = smoothstep(-0.08, 0.16, ndl);
	if (LIGHT_IS_DIRECTIONAL) {
		float lit = cel * ATTENUATION;
		vec3 ramp = mix(shadow_tint * 0.58, vec3(1.02, 1.01, 0.98), lit);
		DIFFUSE_LIGHT += ALBEDO * LIGHT_COLOR * ramp * 0.58;
	} else {
		DIFFUSE_LIGHT += ALBEDO * LIGHT_COLOR * (0.28 + 0.72 * cel) * ATTENUATION * 0.76;
	}
}
