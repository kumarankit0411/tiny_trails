shader_type spatial;
render_mode cull_disabled, blend_mix, diffuse_toon, specular_schlick_ggx;

// Studio Ghibli luminous Himalayan glacial river shader:
// Softly stepped turquoise-emerald shallows -> deep glacial teal center,
// crisp hand-painted shoreline foam ribbons, sleek downstream current streaks,
// Fresnel sky shimmer, and reactive wheel bow-wake ripples while fording.

uniform vec3 shallow_color : source_color = vec3(0.30, 0.80, 0.78);
uniform vec3 mid_color : source_color = vec3(0.14, 0.58, 0.68);
uniform vec3 deep_color : source_color = vec3(0.08, 0.36, 0.54);
uniform vec3 foam_color : source_color = vec3(0.95, 0.98, 1.0);
uniform vec3 sky_glint_color : source_color = vec3(0.62, 0.90, 0.98);
uniform float flow_speed : hint_range(0.1, 4.0) = 0.95;
uniform vec3 wake_pos = vec3(0.0, -999.0, 0.0);
uniform float wake_strength : hint_range(0.0, 1.0) = 0.0;

varying vec3 v_world_pos;

float hash21(vec2 p) {
	p = fract(p * vec2(127.1, 311.7));
	p += dot(p, p + 34.12);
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

void vertex() {
	vec3 wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float wave = sin(wp.z * 0.42 - TIME * 2.1 + wp.x * 0.65) * 0.025;
	VERTEX.y += wave;
	v_world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	// UV.x runs 0..1 across river width; center is 0.5.
	float edge_dist = min(UV.x, 1.0 - UV.x) * 2.0;
	vec2 flow_uv = vec2(v_world_pos.x * 0.24, v_world_pos.z * 0.16 - TIME * flow_speed);
	float n_broad = vnoise(flow_uv * 1.1);
	// Elongated downstream current streaks (painterly anime river lines).
	float n_streak = vnoise(vec2(UV.x * 9.5 + n_broad * 1.1, v_world_pos.z * 0.09 - TIME * flow_speed * 1.35));
	float n_sparkle = vnoise(flow_uv * 3.8 + vec2(4.1, -TIME * flow_speed * 0.8));

	// Softly stepped 3-band turquoise glacial water palette (Image 2 style!).
	float band1 = smoothstep(0.08, 0.34, edge_dist + (n_broad - 0.5) * 0.14);
	float band2 = smoothstep(0.42, 0.78, edge_dist + (n_broad - 0.5) * 0.16);
	vec3 col = mix(shallow_color, mid_color, band1);
	col = mix(col, deep_color, band2);

	// Fresnel sky-reflection sheen across the water surface.
	float fresnel = pow(1.0 - clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0), 2.4);
	col = mix(col, sky_glint_color, fresnel * 0.44);

	// Crisp hand-painted shoreline foam ribbon + sleek current highlights.
	float bank_wobble = (n_broad - 0.5) * 0.11;
	float bank_foam = smoothstep(0.17, 0.04, edge_dist + bank_wobble);
	float inner_foam = smoothstep(0.26, 0.19, edge_dist + bank_wobble) * smoothstep(0.12, 0.18, edge_dist + bank_wobble) * 0.45;
	float current_foam = smoothstep(0.76, 0.88, n_streak) * smoothstep(0.14, 0.45, edge_dist) * 0.48;
	float glint = smoothstep(0.86, 0.96, n_sparkle) * 0.34;

	// Reactive wheel bow-wake ripples & frothy splash ring while fording.
	float wake_foam = 0.0;
	if (wake_strength > 0.01) {
		float d_wake = length(v_world_pos.xz - wake_pos.xz);
		float falloff = smoothstep(4.8, 0.35, d_wake);
		float ring = sin(d_wake * 5.2 - TIME * 9.5) * 0.5 + 0.5;
		float rings = smoothstep(0.56, 0.92, ring) * falloff * 0.74;
		float core = smoothstep(1.35, 0.25, d_wake) * 0.88;
		wake_foam = clamp((rings + core) * wake_strength, 0.0, 0.94);
	}

	float total_foam = clamp(bank_foam * 0.85 + inner_foam + current_foam + wake_foam, 0.0, 0.96);
	col = mix(col, foam_color, total_foam);
	col += vec3(1.0, 0.98, 0.90) * glint;

	float nx = (n_broad - 0.5) * 0.18;
	float nz = (n_streak - 0.5) * 0.16;
	NORMAL = normalize(NORMAL + vec3(nx, 0.0, nz));

	ALBEDO = col;
	ROUGHNESS = mix(0.12, 0.48, total_foam);
	METALLIC = 0.04;
	SPECULAR = 0.65;
	ALPHA = clamp(mix(0.52, 0.90, smoothstep(0.0, 0.26, edge_dist)) + total_foam * 0.22, 0.0, 0.96);
}
