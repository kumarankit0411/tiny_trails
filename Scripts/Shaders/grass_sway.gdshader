shader_type spatial;
render_mode cull_disabled, diffuse_toon;

// Studio Ghibli wind-rippled grass, golden Himalayan barley & alpine wildflower shader:
// Traveling wind waves with sunlit crest shimmer, lush root-to-tip color gradients,
// cool teal-blue cel shadow valleys (Image 2), warm backlighting, and Snow Mode frost.

uniform float wind_speed : hint_range(0.2, 6.0) = 2.0;
uniform float wind_strength : hint_range(0.0, 0.65) = 0.22;
uniform vec3 root_tint : source_color = vec3(0.42, 0.58, 0.48);
uniform vec3 tip_tint : source_color = vec3(1.26, 1.24, 0.86);
uniform vec3 crest_glow : source_color = vec3(1.08, 1.04, 0.72);
uniform vec3 shadow_tint : source_color = vec3(0.32, 0.54, 0.72);
uniform float snow_cover : hint_range(0.0, 1.0) = 0.0;
uniform vec3 snow_color : source_color = vec3(0.95, 0.97, 1.0);
uniform bool is_flower_clump = false;
uniform vec3 stem_color : source_color = vec3(0.34, 0.56, 0.24);

varying vec4 v_col;
varying vec2 v_uv;
varying float v_gust;
varying vec3 v_world_pos;

void vertex() {
	v_col = COLOR;
	v_uv = UV;
	vec3 world_origin = (MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
	// UV.y is 0.0 at root and 1.0 at arched blade tip!
	float h = clamp(UV.y, 0.0, 1.0);
	float sway_w = h * h;

	// Broad traveling Ghibli meadow wind wave + subtle local flutter.
	float wave_phase = world_origin.x * 0.095 + world_origin.z * 0.068;
	float local_phase = world_origin.x * 0.43 - world_origin.z * 0.37;
	float gust = sin(TIME * wind_speed + wave_phase) * 0.72
	           + sin(TIME * wind_speed * 1.9 + local_phase) * 0.28;
	v_gust = gust * 0.5 + 0.5;

	// Bend blades cleanly in world wind direction (+X/+Z diagonal breeze) with gentle tip dip.
	vec3 local_disp = vec3(gust * wind_strength * sway_w, -abs(gust) * wind_strength * 0.22 * sway_w, gust * wind_strength * 0.48 * sway_w);
	VERTEX += local_disp;
	v_world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;

	// Upward-biased painterly normal prevents ugly dark thin-blade backface artifacts!
	NORMAL = normalize(mix(NORMAL, vec3(0.0, 1.0, 0.0), 0.76));
}

void fragment() {
	float h = clamp(v_uv.y, 0.0, 1.0);
	vec3 col;
	if (is_flower_clump) {
		// UV.x < 0.5 is green swaying stem; UV.x >= 0.5 is colorful alpine blossom!
		vec3 petal = v_col.rgb * mix(0.86, 1.18, smoothstep(0.6, 1.0, h));
		vec3 stem = stem_color * mix(0.65, 1.12, h);
		col = mix(stem, petal, step(0.5, v_uv.x));
	} else {
		vec3 grad = mix(root_tint, tip_tint, smoothstep(0.0, 0.92, h));
		col = v_col.rgb * grad;
		// Subtle sunlit crest highlight when a rolling wind wave sweeps past!
		float shimmer = smoothstep(0.58, 0.96, v_gust) * smoothstep(0.42, 1.0, h);
		col = mix(col, col * crest_glow, shimmer * 0.36);
	}

	// Frosty tip dusting in Snow Mode.
	if (snow_cover > 0.005) {
		float frost = smoothstep(0.32, 0.92, h) * snow_cover * 0.78;
		col = mix(col, snow_color, frost);
	}

	ALBEDO = col;
	ROUGHNESS = 0.94;
	METALLIC = 0.0;
	SPECULAR = 0.0;
}

void light() {
	float ndl = dot(NORMAL, LIGHT);
	float cel = smoothstep(-0.18, 0.22, ndl);
	float h = clamp(v_uv.y, 0.0, 1.0);
	if (LIGHT_IS_DIRECTIONAL) {
		float lit = cel * ATTENUATION;
		// Deep cool teal-blue shadow valleys at grass roots vs warm sunlit golden-lime tips!
		float tip_lift = smoothstep(0.25, 1.0, h);
		vec3 shaded = mix(shadow_tint * 0.54, shadow_tint * 0.78, tip_lift);
		vec3 sunlit = mix(vec3(0.92, 0.96, 0.88), vec3(1.12, 1.09, 0.94), tip_lift);
		vec3 ramp = mix(shaded, sunlit, lit);
		DIFFUSE_LIGHT += ALBEDO * LIGHT_COLOR * ramp * 0.60;

		// Soft golden sun-through-blades translucency when looking toward the sun.
		float back_sun = pow(clamp(dot(-VIEW, LIGHT), 0.0, 1.0), 3.0);
		DIFFUSE_LIGHT += ALBEDO * LIGHT_COLOR * back_sun * tip_lift * ATTENUATION * 0.22;
	} else {
		// Campfire, tea stall lamp & bike headlight light up nearby grass warmly.
		DIFFUSE_LIGHT += ALBEDO * LIGHT_COLOR * (0.32 + 0.68 * cel) * ATTENUATION * 0.80;
	}
}
