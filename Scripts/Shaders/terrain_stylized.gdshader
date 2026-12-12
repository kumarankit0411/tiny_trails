shader_type spatial;
render_mode cull_disabled, diffuse_toon;

// Studio Ghibli painterly terrain shader:
// Hand-painted gouache brushstroke variation on valley floors & meadows,
// triplanar stratified sandstone/limestone cliff banding + chiseled rock crevices
// on steep slopes, crisp 2-tone cel lighting with cool cerulean-blue shadows,
// and seamless Snow Mode accumulation.

uniform float grain_strength : hint_range(0.0, 0.35) = 0.11;
uniform float snow_cover : hint_range(0.0, 1.0) = 0.0;
uniform vec3 snow_color : source_color = vec3(0.96, 0.98, 1.0);
uniform vec3 shadow_tint : source_color = vec3(0.50, 0.64, 0.86);
uniform vec3 cliff_lit_color : source_color = vec3(0.78, 0.66, 0.50);
uniform vec3 cliff_crevice_color : source_color = vec3(0.42, 0.44, 0.54);

varying vec3 v_world_pos;
varying vec3 v_world_normal;
varying vec4 v_vert_col;

float hash21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

float value_noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	float a = hash21(i);
	float b = hash21(i + vec2(1.0, 0.0));
	float c = hash21(i + vec2(0.0, 1.0));
	float d = hash21(i + vec2(1.0, 1.0));
	return mix(mix(a, b, f.x), mix(c, d, f.x), f.y);
}

float fbm3(vec2 p) {
	float v = 0.0;
	float a = 0.54;
	mat2 rot = mat2(vec2(0.80, 0.60), vec2(-0.60, 0.80));
	for (int i = 0; i < 3; i++) {
		v += a * value_noise(p);
		p = rot * p * 2.07 + vec2(11.3, 5.7);
		a *= 0.48;
	}
	return v;
}

// Painterly Ghibli rock strata & vertical cliff-buttress shading (zero spaghetti isolines!).
float cliff_buttress(vec2 uv) {
	// Broad vertical weathered cliff planes + subtle horizontal sandstone ledges.
	float v_planes = fbm3(vec2(uv.x * 0.055, uv.y * 0.012));
	float h_ledges = fbm3(vec2(uv.x * 0.018, uv.y * 0.095));
	float step_v = smoothstep(0.32, 0.68, v_planes);
	float step_h = smoothstep(0.35, 0.70, h_ledges);
	return clamp(step_v * 0.58 + step_h * 0.42, 0.0, 1.0);
}

void vertex() {
	v_vert_col = COLOR;
	v_world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_world_normal = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	vec2 p = v_world_pos.xz;
	vec3 wn = normalize(v_world_normal);

	// 1. Rich multi-scale hand-painted Ghibli gouache brushwork + crisp close-up earth/meadow detail!
	float broad = fbm3(p * 0.036);
	float mid_patch = fbm3(p * 0.14 + vec2(4.2, 9.7));
	float dab = value_noise(vec2(p.x * 0.34 + p.y * 0.16, p.y * 0.28 - p.x * 0.12));
	float fine_pebble = value_noise(p * 1.85);
	float crisp_tuft = value_noise(vec2(p.x * 0.85, p.y * 0.85) + vec2(broad * 2.1, mid_patch * 1.8));

	// Softly quantized painterly gouache value bands (Image 1 & 2 sunlit vs cool meadow/sandstone dabs!).
	float paint_step = smoothstep(0.30, 0.70, broad * 0.52 + mid_patch * 0.48);
	float dab_step = smoothstep(0.35, 0.68, dab * 0.65 + crisp_tuft * 0.35);

	vec3 col = v_vert_col.rgb;
	// Detect lush village oasis meadow vs arid golden Changthang earth per-pixel!
	float is_meadow = smoothstep(0.02, 0.14, col.g - col.r * 0.82);

	vec3 warm_shift = mix(col * vec3(1.10, 1.05, 0.90), col * vec3(1.14, 1.12, 0.84), is_meadow);
	vec3 cool_shift = mix(col * vec3(0.86, 0.90, 1.02), col * vec3(0.76, 0.92, 0.88), is_meadow);
	col = mix(cool_shift, warm_shift, paint_step);
	// Hand-painted foreground gouache strokes & subtle sunlit grit/pebble texture!
	col *= mix(0.92, 1.09, dab_step);
	col *= 1.0 + (fine_pebble - 0.5) * (0.14 + grain_strength * 0.55);
	// Scattered crisp sunlit limestone pebbles on dry desert earth!
	float pebble_dot = smoothstep(0.84, 0.94, value_noise(p * 3.1)) * (1.0 - is_meadow);
	col = mix(col, col * 1.24, pebble_dot * 0.42);

	// 2. Stratified painterly rock cliffs on steeper hillside slopes (Mt. Saraswati, Gompa crag, canyon walls).
	float steep = 1.0 - clamp(wn.y, 0.0, 1.0);
	float cliff_mask = smoothstep(0.14, 0.42, steep);
	if (cliff_mask > 0.005) {
		// Triplanar horizontal projection avoids texture stretching on steep vertical faces!
		vec2 cliff_uv = abs(wn.x) > abs(wn.z) ? vec2(v_world_pos.z, v_world_pos.y) : vec2(v_world_pos.x, v_world_pos.y);
		float strata_warp = fbm3(cliff_uv * 0.025) * 3.8;
		float strata_wave = sin(v_world_pos.y * 0.34 + strata_warp) * 0.5 + 0.5;
		float strata_step = smoothstep(0.28, 0.72, strata_wave);
		float buttress = cliff_buttress(cliff_uv + vec2(strata_warp * 1.2, 0.0));

		vec3 rock_base = mix(cliff_crevice_color, cliff_lit_color, 0.36 + 0.64 * strata_step);
		// Harmonize cliff rock with local biome tint (keeps high-altitude snow ridges snowy!).
		rock_base = mix(rock_base, col * 0.96, 0.46);
		// Soft painted rock plane contrast (Image 2 cliff walls!).
		rock_base = mix(rock_base * 0.84, rock_base * 1.08, buttress);
		col = mix(col, rock_base, cliff_mask * 0.74);
	}

	// 3. Optional snow cover (for Snow Mode & high passes, with crisp painterly drift edges).
	if (snow_cover > 0.005) {
		float snow_mask = smoothstep(0.28, 0.68, wn.y) * snow_cover;
		snow_mask = smoothstep(0.18, 0.58, snow_mask + (broad - 0.46) * 0.34 * snow_cover);
		col = mix(col, snow_color, clamp(snow_mask, 0.0, 1.0));
	}

	ALBEDO = col;
	ROUGHNESS = 0.97;
	METALLIC = 0.0;
	SPECULAR = 0.0;
}

void light() {
	float ndl = dot(NORMAL, LIGHT);
	// Crisp yet soft-edged Studio Ghibli 2-tone cel lighting!
	float cel = smoothstep(-0.08, 0.16, ndl);
	if (LIGHT_IS_DIRECTIONAL) {
		float lit = cel * ATTENUATION;
		// Cool cerulean-slate shadows vs warm sunlit ground planes (matches Image 1 & 2!).
		vec3 ramp = mix(shadow_tint * 0.58, vec3(1.02, 1.01, 0.98), lit);
		DIFFUSE_LIGHT += ALBEDO * LIGHT_COLOR * ramp * 0.58;
	} else {
		// Point & spot lights (campfire, tea lantern, bike headlight) attenuate cleanly to 0.
		DIFFUSE_LIGHT += ALBEDO * LIGHT_COLOR * (0.28 + 0.72 * cel) * ATTENUATION * 0.76;
	}
}
