shader_type spatial;
render_mode unshaded, cull_disabled, blend_mix, depth_draw_never;

uniform vec4 base_tint : source_color = vec4(0.72, 0.91, 0.97, 0.85);
uniform vec4 foam_tint : source_color = vec4(0.97, 0.99, 1.0, 0.96);
uniform float intensity : hint_range(0.0, 1.5) = 0.0;
uniform float scroll_speed : hint_range(0.5, 8.0) = 3.8;

float hash21(vec2 p) {
	p = fract(p * vec2(127.1, 311.7));
	p += dot(p, p + 34.5);
	return fract(p.x * p.y);
}

float noise2(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	float a = hash21(i);
	float b = hash21(i + vec2(1.0, 0.0));
	float c = hash21(i + vec2(0.0, 1.0));
	float d = hash21(i + vec2(1.0, 1.0));
	return mix(mix(a, b, f.x), mix(c, d, f.x), f.y);
}

void fragment() {
	// UV.x = along fan sweep (0 = leading edge at tire, 1 = trailing outer tail)
	// UV.y = radial distance outward from tire (0 = tire contact patch, 1 = outer spray crest)
	vec2 uv = UV;
	float t = TIME * scroll_speed;

	// Flowing outward streaks & lacy Ghibli water break-up toward the outer crest.
	float n1 = noise2(vec2(uv.x * 7.5 - t * 0.35, uv.y * 5.0 - t * 1.45));
	float n2 = noise2(vec2(uv.x * 14.0 + 3.1, uv.y * 9.0 - t * 2.35));
	float streak = n1 * 0.62 + n2 * 0.38;

	// Soft feathering at base, leading/trailing edges, and ragged splash crest at UV.y -> 1.
	float edge_x = smoothstep(0.0, 0.14, uv.x) * smoothstep(1.0, 0.62, uv.x);
	float base_in = smoothstep(0.0, 0.12, uv.y);
	float crest_cut = smoothstep(1.02 - streak * 0.42, 0.45 - streak * 0.25, uv.y);

	// Crisp stylized 2-tone anime foam band near the outer rim + bright streaks inside.
	float foam_mask = smoothstep(0.46, 0.66, streak + uv.y * 0.32);
	vec3 col = mix(base_tint.rgb, foam_tint.rgb, foam_mask);

	float alpha = edge_x * base_in * crest_cut * smoothstep(0.18, 0.48, streak + (1.0 - uv.y) * 0.45);
	alpha *= clamp(intensity, 0.0, 1.0) * 0.88;

	ALBEDO = col;
	ALPHA = alpha;
}
