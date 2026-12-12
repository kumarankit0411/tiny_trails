shader_type spatial;
render_mode cull_disabled;

uniform float chain_offset = 0.0;
uniform float links_per_meter = 54.0;
uniform vec4 plate_color : source_color = vec4(0.18, 0.19, 0.21, 1.0);
uniform vec4 gold_link_color : source_color = vec4(0.68, 0.56, 0.30, 1.0);
uniform vec4 pin_color : source_color = vec4(0.76, 0.78, 0.80, 1.0);
uniform vec4 gap_color : source_color = vec4(0.05, 0.05, 0.06, 1.0);

void fragment() {
	// UV.x = meters along the chain perimeter; UV.y = 0..1 across link height.
	float phase = (UV.x + chain_offset) * links_per_meter;
	float cell = fract(phase);
	float link_idx = floor(phase);
	float v = abs(UV.y - 0.5) * 2.0; // 0 = chain centerline, 1 = top/bottom edge

	// Classic figure-8 motorcycle roller-chain link silhouette + bright rivet pins!
	float pin_d = length(vec2((cell - 0.5) * 2.0, (UV.y - 0.5) * 2.1));
	float is_pin = 1.0 - smoothstep(0.24, 0.34, pin_d);

	// Alternate outer gold-tinted plates & inner dark steel plates for crisp visual motion!
	float is_outer = mod(link_idx, 2.0);
	float gap_mask = smoothstep(0.06, 0.14, cell) * smoothstep(0.94, 0.86, cell);
	float plate_h = mix(0.74, 0.90, is_outer);
	float inside_plate = gap_mask * (1.0 - smoothstep(plate_h - 0.08, plate_h + 0.04, v));

	// Dark roller slot visible between every link plate.
	vec3 base_plate = mix(plate_color.rgb, gold_link_color.rgb, is_outer * 0.65);
	vec3 col = mix(gap_color.rgb, base_plate, inside_plate);
	col = mix(col, pin_color.rgb, is_pin * 0.92);

	ALBEDO = col;
	ROUGHNESS = mix(0.55, 0.30, is_pin);
	METALLIC = 0.45;
}

void light() {
	if (LIGHT_IS_DIRECTIONAL) {
		float ndotl = dot(NORMAL, LIGHT);
		float band = smoothstep(-0.08, 0.18, ndotl);
		vec3 lit = mix(ALBEDO * 0.62, ALBEDO * 1.12, band);
		DIFFUSE_LIGHT += lit * LIGHT_COLOR * ATTENUATION;
	} else {
		float ndotl = max(dot(NORMAL, LIGHT), 0.0);
		DIFFUSE_LIGHT += ALBEDO * LIGHT_COLOR * ATTENUATION * ndotl;
	}
}
