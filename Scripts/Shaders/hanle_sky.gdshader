shader_type sky;

// Studio Ghibli-inspired high-altitude Himalayan sky shader:
// Vivid azure-to-cyan gradient, billowing painted cumulus cloud towers along the
// horizon with sunlit cream tops & powder-blue undersides, subtle high cirrus wisps,
// warm sun halo, and the Hanle Dark Sky Reserve Milky Way & starfield at night.

uniform vec3 sky_top_color : source_color = vec3(0.14, 0.46, 0.88);
uniform vec3 sky_mid_color : source_color = vec3(0.34, 0.70, 0.96);
uniform vec3 sky_horizon_color : source_color = vec3(0.86, 0.94, 0.96);
uniform vec3 ground_bottom_color : source_color = vec3(0.42, 0.44, 0.46);
uniform vec3 ground_horizon_color : source_color = vec3(0.76, 0.86, 0.92);
uniform vec3 sun_halo_color : source_color = vec3(1.0, 0.95, 0.82);
uniform float sun_halo_strength : hint_range(0.0, 2.0) = 0.80;
uniform float star_intensity : hint_range(0.0, 1.0) = 0.0;

uniform vec3 cloud_lit_color : source_color = vec3(1.0, 0.99, 0.95);
uniform vec3 cloud_mid_color : source_color = vec3(0.90, 0.94, 0.99);
uniform vec3 cloud_shadow_color : source_color = vec3(0.62, 0.76, 0.94);
uniform float cloud_opacity : hint_range(0.0, 1.0) = 0.95;

float hash21(vec2 p) {
	p = fract(p * vec2(234.34, 435.345));
	p += dot(p, p + 34.23);
	return fract(p.x * p.y);
}

float hash31(vec3 p) {
	p = fract(p * vec3(443.897, 441.423, 437.195));
	p += dot(p, p.yzx + 19.19);
	return fract((p.x + p.y) * p.z);
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	float a = hash21(i);
	float b = hash21(i + vec2(1.0, 0.0));
	float c = hash21(i + vec2(0.0, 1.0));
	float d = hash21(i + vec2(1.0, 1.0));
	return mix(mix(a, b, f.x), mix(c, d, f.x), f.y);
}

// Billowing rounded puff FBM (uses inverted abs ridges for crisp cauliflower cloud domes!).
float puff_fbm(vec2 p) {
	float v = 0.0;
	float a = 0.54;
	mat2 rot = mat2(vec2(0.80, 0.60), vec2(-0.60, 0.80));
	for (int i = 0; i < 4; i++) {
		float n = vnoise(p);
		// Rounded puff lobes instead of wispy static.
		float lobe = 1.0 - abs(n * 2.0 - 1.0);
		v += a * mix(n, lobe * lobe, 0.45);
		p = rot * p * 2.06 + vec2(13.7, 7.3);
		a *= 0.48;
	}
	return v;
}

float soft_fbm(vec2 p) {
	float v = 0.0;
	float a = 0.5;
	for (int i = 0; i < 3; i++) {
		v += a * vnoise(p);
		p = p * 2.15 + vec2(9.2, 5.4);
		a *= 0.5;
	}
	return v;
}

void sky() {
	vec3 dir = normalize(EYEDIR);
	float up = dir.y;

	// 1. Rich 3-stop Studio Ghibli azure-to-luminous-horizon gradient.
	vec3 col;
	if (up >= 0.0) {
		float t_mid = smoothstep(0.0, 0.36, up);
		float t_top = smoothstep(0.24, 0.92, up);
		col = mix(sky_horizon_color, sky_mid_color, pow(t_mid, 0.78));
		col = mix(col, sky_top_color, pow(t_top, 0.85));
	} else {
		float g = pow(clamp(-up, 0.0, 1.0), 0.38);
		col = mix(ground_horizon_color, ground_bottom_color, g);
	}

	vec3 sun_dir = LIGHT0_ENABLED ? normalize(LIGHT0_DIRECTION) : normalize(vec3(0.6, 0.45, -0.6));
	float sun_dot = max(dot(dir, sun_dir), 0.0);

	// 2. Soft sunlit atmosphere glow behind clouds.
	if (LIGHT0_ENABLED) {
		float wide_glow = pow(sun_dot, 5.0) * 0.22 * sun_halo_strength;
		float tight_halo = pow(sun_dot, 22.0) * 0.36 * sun_halo_strength;
		float disc = smoothstep(0.9980, 0.9994, sun_dot) * 1.45 * sun_halo_strength;
		col += sun_halo_color * (wide_glow + tight_halo + disc) * smoothstep(-0.06, 0.08, up);
	}

	// 3. Billowing painted Ghibli cumulus cloud towers along the horizon + high puffs!
	if (cloud_opacity > 0.01 && up > -0.01) {
		float az = atan(dir.x, dir.z);
		float drift = TIME * 0.0045;

		// Periodic horizontal coordinate around the 360-deg horizon (no seam!).
		vec2 cyl = vec2(sin(az + drift), cos(az + drift));
		vec2 tower_uv = vec2(cyl.x * 2.35 + cyl.y * 1.45, up * 4.8);
		vec2 tower_uv2 = vec2(cyl.y * 2.55 - cyl.x * 1.35, up * 4.2);

		// Sculpt tall cauliflower cumulus towers rising from the valley horizon.
		float base_bank = puff_fbm(tower_uv * 1.45 + vec2(3.1, 0.0)) * 0.62
		                + puff_fbm(tower_uv2 * 1.85 + vec2(8.4, 1.2)) * 0.38;
		float detail_puff = puff_fbm(tower_uv * 3.4 - vec2(0.0, up * 3.2));

		// Height profile: billowing cotton-candy Ghibli cumulus towers rising proudly above the peaks!
		float tower_h = 0.16 + smoothstep(0.30, 0.76, base_bank) * 0.36;
		float shape = (tower_h - up) * 4.2 + (detail_puff - 0.45) * 1.25;
		float horizon_mask = smoothstep(-0.005, 0.050, up);
		// Crisp painterly brush silhouette edge (not blurry smoke!).
		float cumulus_alpha = smoothstep(0.08, 0.22, shape) * horizon_mask;

		if (cumulus_alpha > 0.005) {
			// Painterly 3-tone Ghibli shading:
			// Bright warm-cream sunlit tops -> ivory midtone -> distinct powder-blue belly!
			float top_sample = puff_fbm((tower_uv + vec2(0.0, 0.15)) * 3.2);
			float lit_height = clamp((up - 0.05) / max(tower_h, 0.14), 0.0, 1.0);
			float puff_shade = lit_height * 0.62 + (detail_puff - top_sample) * 1.45 + 0.22 + sun_dot * 0.22;

			// Crisp anime cel steps between shadow belly, mid puff, and bright sunlit crown.
			float step_mid = smoothstep(0.36, 0.50, puff_shade);
			float step_lit = smoothstep(0.60, 0.74, puff_shade);
			vec3 c_col = mix(cloud_shadow_color, cloud_mid_color, step_mid);
			c_col = mix(c_col, cloud_lit_color, step_lit);
			// Warm silver-gold rim toward the sun.
			float rim = pow(sun_dot, 4.0) * smoothstep(0.45, 0.85, lit_height) * 0.22;
			c_col += sun_halo_color * rim;

			// Soft aerial merge right at the very lowest horizon edge.
			c_col = mix(sky_horizon_color, c_col, smoothstep(0.0, 0.075, up));
			col = mix(col, c_col, cumulus_alpha * cloud_opacity * 0.96);
		}

		// High-altitude soft painterly scattered clouds across the upper azure dome.
		if (up > 0.10) {
			vec2 sky_uv = dir.xz / (up + 0.26) * 0.65 + vec2(TIME * 0.006, TIME * 0.0025);
			float hi = puff_fbm(sky_uv) * 0.72 + soft_fbm(sky_uv * 2.4) * 0.28;
			float hi_mask = smoothstep(0.57, 0.70, hi) * smoothstep(0.10, 0.28, up) * smoothstep(0.95, 0.45, up);
			if (hi_mask > 0.005) {
				float hi_lit = smoothstep(0.60, 0.74, hi + sun_dot * 0.12);
				vec3 hi_col = mix(cloud_mid_color, cloud_lit_color, hi_lit);
				col = mix(col, hi_col, hi_mask * cloud_opacity * 0.62);
			}
		}
	}

	// 4. Procedural Hanle Dark Sky Reserve starfield + soft Milky Way ribbon at night.
	if (star_intensity > 0.005 && up > -0.02) {
		float horizon_fade = smoothstep(0.0, 0.20, up);

		vec3 mw_axis = normalize(vec3(0.45, 0.35, 0.82));
		float band_dist = abs(dot(dir, mw_axis));
		float mw_band = exp(-band_dist * band_dist * 14.0);
		float mw_dust = hash31(floor(dir * 28.0)) * 0.5 + 0.5;
		col += vec3(0.14, 0.17, 0.30) * mw_band * (0.55 + 0.45 * mw_dust) * star_intensity * horizon_fade;

		vec3 p_a = dir * 165.0;
		vec3 cell_a = floor(p_a);
		float rnd_a = hash31(cell_a);
		if (rnd_a > 0.9935) {
			float d_a = length(fract(p_a) - vec3(0.5));
			float dot_a = smoothstep(0.34, 0.06, d_a);
			float twinkle = 0.72 + 0.28 * sin(TIME * 2.4 + rnd_a * 120.0);
			vec3 star_tint = mix(vec3(0.84, 0.90, 1.0), vec3(1.0, 0.92, 0.78), fract(rnd_a * 37.0));
			float b = smoothstep(0.9935, 0.9995, rnd_a) * 1.85 * twinkle * dot_a;
			col += star_tint * b * star_intensity * horizon_fade;
		}

		vec3 p_b = dir * 290.0;
		vec3 cell_b = floor(p_b);
		float rnd_b = hash31(cell_b);
		if (rnd_b > 0.9955) {
			float d_b = length(fract(p_b) - vec3(0.5));
			float dot_b = smoothstep(0.36, 0.08, d_b);
			float b2 = smoothstep(0.9955, 0.9998, rnd_b) * (0.80 + 0.85 * mw_band) * dot_b;
			col += vec3(0.88, 0.92, 1.0) * b2 * star_intensity * horizon_fade;
		}
	}

	COLOR = col;
}
