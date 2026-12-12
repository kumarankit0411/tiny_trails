shader_type spatial;
render_mode cull_disabled, diffuse_toon;

// Studio Ghibli multi-surface Himalayan highway & dirt-track shader:
// Driven per-vertex by real route surface profiles via COLOR:
//   COLOR.r = tarmac mask (0 = gravel/dirt track, 1 = BRO Project Himank blacktop)
//   COLOR.g = bad-patch / broken-road wear (0 = fresh/smooth, 1 = cracked scree/potholes)
//   COLOR.b = wet ford crossing sheen (0 = dry, 1 = wet darkened bed)
// Organic feathered shoulders, twin tire ruts, weathered BRO yellow dashes,
// Snow Mode integration, and matched cel lighting with terrain_stylized.gdshader.

uniform vec3 crown_color : source_color = vec3(0.86, 0.76, 0.56);
uniform vec3 bed_color : source_color = vec3(0.75, 0.63, 0.45);
uniform vec3 rut_color : source_color = vec3(0.62, 0.50, 0.34);
uniform vec3 edge_color : source_color = vec3(0.79, 0.70, 0.52);
uniform vec3 shadow_tint : source_color = vec3(0.50, 0.64, 0.86);
uniform float snow_cover : hint_range(0.0, 1.0) = 0.0;
uniform vec3 snow_color : source_color = vec3(0.94, 0.96, 1.0);
uniform bool is_tarmac = false;
uniform vec3 tarmac_color : source_color = vec3(0.22, 0.24, 0.28);
uniform vec3 tarmac_dust_color : source_color = vec3(0.68, 0.59, 0.45);
uniform vec3 stripe_color : source_color = vec3(0.96, 0.79, 0.22);
uniform float fade_dash_start : hint_range(0.0, 40.0) = 0.0;

varying vec3 v_world_pos;
varying vec2 v_road_uv;
varying vec4 v_surf_mask;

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
	// UV.x in [-1.0 .. +1.0] across road width; UV.y = world meters along road!
	v_road_uv = UV;
	v_surf_mask = COLOR;
}

void fragment() {
	vec2 wp = v_world_pos.xz;
	float edge_noise = (fbm(wp * 0.24) - 0.5) * 0.24 + (vnoise(wp * 0.85) - 0.5) * 0.10;
	float brush = fbm(wp * 0.14);
	float grit = vnoise(wp * 1.45);
	float pebbles = smoothstep(0.72, 0.90, vnoise(wp * 2.8));
	float patch_noise = fbm(wp * 0.28 + vec2(3.1, 7.4));

	float abs_u = abs(v_road_uv.x);
	// Solid earth-anchored dusty verge plunging into ground + organic feathered outer edge & junction end-cap fade!
	float alpha = (1.0 - smoothstep(0.84, 0.99, abs_u + edge_noise * 0.28)) * clamp(v_surf_mask.a, 0.0, 1.0);
	if (alpha < 0.02) {
		discard;
	}

	// Per-vertex surface masks (fallback cleanly to is_tarmac uniform if vertex color unset).
	float tarmac_w = clamp(max(v_surf_mask.r, is_tarmac ? 1.0 : 0.0), 0.0, 1.0);
	float bad_w = clamp(v_surf_mask.g, 0.0, 1.0);
	float wet_w = clamp(v_surf_mask.b, 0.0, 1.0);

	// --- 1. Gravel / Changthang Dirt Track Layer ---
	float rut_center = 0.34 + (vnoise(vec2(v_road_uv.y * 0.045, 1.7)) - 0.5) * 0.06;
	float gravel_rut = exp(-pow((abs_u - rut_center) / 0.14, 2.0));
	float crown_mask = exp(-pow(abs_u / 0.22, 2.0));
	float shoulder_mask = smoothstep(0.50, 0.86, abs_u + edge_noise * 0.5);

	vec3 gravel_col = bed_color;
	gravel_col = mix(gravel_col, crown_color, crown_mask * (0.55 + 0.45 * brush));
	gravel_col = mix(gravel_col, rut_color, gravel_rut * (0.68 + 0.24 * (1.0 - brush)));
	gravel_col = mix(gravel_col, edge_color, shoulder_mask * 0.72);
	gravel_col *= 0.93 + brush * 0.14 + (grit - 0.5) * 0.08;
	// Bad gravel patches show coarser slate scree & dusty washboard streaks!
	vec3 scree_col = vec3(0.52, 0.48, 0.44);
	float scree_flecks = smoothstep(0.56, 0.84, patch_noise) * bad_w;
	gravel_col = mix(gravel_col, scree_col, scree_flecks * 0.55);
	gravel_col = mix(gravel_col, gravel_col * 1.18, pebbles * (0.35 + 0.45 * bad_w));

	// --- 2. BRO Project Himank Blacktop Tarmac Layer ---
	float tarmac_wear = exp(-pow((abs_u - 0.28) / 0.16, 2.0));
	float dust_shoulder = smoothstep(0.50, 0.84, abs_u + edge_noise * 0.55);
	vec3 tarmac_col = mix(tarmac_color * 0.94, tarmac_color * 1.14, tarmac_wear * 0.65);
	tarmac_col *= 0.94 + brush * 0.12 + (grit - 0.5) * 0.06;

	// Crisp weathered BRO yellow dashed centerline + subtle white edge lines (fade smoothly at Y-junctions!).
	float junc_dash_fade = fade_dash_start > 0.5 ? smoothstep(fade_dash_start * 0.45, fade_dash_start, v_road_uv.y) : 1.0;
	float dash = smoothstep(0.42, 0.52, fract(v_road_uv.y * 0.14));
	float center_line = (1.0 - smoothstep(0.016, 0.030, abs_u)) * dash * junc_dash_fade;
	float line_wear = smoothstep(0.22, 0.68, brush + 0.20) * (1.0 - bad_w * 0.75);
	tarmac_col = mix(tarmac_col, stripe_color, center_line * line_wear * 0.88);
	float edge_paint = (1.0 - smoothstep(0.012, 0.024, abs(abs_u - 0.52))) * 0.34 * line_wear * junc_dash_fade;
	tarmac_col = mix(tarmac_col, vec3(0.92, 0.90, 0.84), edge_paint);
	tarmac_col = mix(tarmac_col, tarmac_dust_color, dust_shoulder * 0.88);

	// Broken tarmac / snowmelt bad patches break away asphalt to expose rocky gravel!
	float break_mask = smoothstep(0.32, 0.68, patch_noise + bad_w * 0.45 - 0.25) * bad_w;
	tarmac_col = mix(tarmac_col, gravel_col, clamp(break_mask * 0.92, 0.0, 0.95));

	// Organic transition between tarmac and gravel segments!
	float t_blend = smoothstep(0.25, 0.75, tarmac_w + (patch_noise - 0.5) * 0.28);
	vec3 col = mix(gravel_col, tarmac_col, t_blend);
	float rut_mask = mix(gravel_rut, tarmac_wear, t_blend);

	// Wet river-ford darkening & subtle sheen.
	if (wet_w > 0.01) {
		col = mix(col, col * vec3(0.62, 0.66, 0.70), wet_w * 0.75);
	}

	// Snow Mode: soft snow collects on shoulders & crown while tire ruts stay readable!
	if (snow_cover > 0.005) {
		float snow_w = snow_cover * mix(0.88, 0.44, rut_mask);
		snow_w = clamp(snow_w + (brush - 0.5) * 0.24 * snow_cover, 0.0, 1.0);
		col = mix(col, snow_color, snow_w);
	}

	ALBEDO = col;
	ALPHA = alpha;
	ROUGHNESS = mix(0.96, 0.35, wet_w);
	METALLIC = 0.0;
	SPECULAR = mix(0.0, 0.45, wet_w);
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
