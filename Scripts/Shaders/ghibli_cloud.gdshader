shader_type spatial;
render_mode cull_back, unshaded, fog_disabled;

// Painted Studio Ghibli 3D cumulus puff shader:
// Crisp warm-cream sunlit tops, soft ivory midtones, powder-blue shaded undersides,
// and a subtle sunlit rim glow—matching the sky-dome cumulus banks seamlessly.

uniform vec3 lit_color : source_color = vec3(1.0, 0.99, 0.95);
uniform vec3 mid_color : source_color = vec3(0.91, 0.95, 0.99);
uniform vec3 shadow_color : source_color = vec3(0.62, 0.76, 0.94);
uniform vec3 rim_color : source_color = vec3(1.0, 0.97, 0.86);
uniform vec3 sun_direction = vec3(0.62, 0.48, -0.62);

varying vec3 v_world_pos;
varying vec3 v_world_normal;

float hash21(vec2 p) {
	p = fract(p * vec2(127.1, 311.7));
	p += dot(p, p + 19.19);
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
	v_world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_world_normal = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	vec3 n = normalize(v_world_normal);
	vec3 l = normalize(sun_direction);
	float brush = (vnoise(v_world_pos.xz * 0.065 + v_world_pos.y * 0.05) - 0.5) * 0.16;

	float ndl = dot(n, l) * 0.5 + 0.5;
	float up_factor = n.y * 0.5 + 0.5;
	float shade = clamp(ndl * 0.52 + up_factor * 0.58 + brush, 0.0, 1.0);

	// Crisp 3-tone Ghibli cumulus puff steps: powder-blue belly -> ivory mid -> warm cream crown.
	vec3 col = mix(shadow_color, mid_color, smoothstep(0.32, 0.52, shade));
	col = mix(col, lit_color, smoothstep(0.60, 0.78, shade));

	vec3 view_dir = normalize(CAMERA_POSITION_WORLD - v_world_pos);
	float fresnel = pow(1.0 - clamp(dot(n, view_dir), 0.0, 1.0), 2.4);
	float sun_rim = max(dot(-view_dir, l), 0.0);
	col += rim_color * fresnel * (0.12 + 0.24 * pow(sun_rim, 3.0)) * smoothstep(0.42, 0.75, shade);

	ALBEDO = col;
}
