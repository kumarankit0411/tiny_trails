shader_type spatial;
render_mode cull_back, unshaded, fog_disabled;

// Studio Ghibli / anime layered painted mountain panorama shader:
// Crisp 3-tone cel-stepped mountain planes transitioning from warm sunlit foothills
// into vivid painted cerulean & cobalt Himalayan ridges with luminous cream snow crests
// and soft pale-cyan valley mist at their bases (zero muddy grey fog washout!).

uniform vec3 near_lit_color : source_color = vec3(0.86, 0.75, 0.56);
uniform vec3 near_shadow_color : source_color = vec3(0.40, 0.56, 0.78);
uniform vec3 far_lit_color : source_color = vec3(0.64, 0.84, 0.95);
uniform vec3 far_mid_color : source_color = vec3(0.36, 0.65, 0.89);
uniform vec3 far_shadow_color : source_color = vec3(0.20, 0.47, 0.80);
uniform vec3 snow_lit_color : source_color = vec3(0.98, 0.98, 0.96);
uniform vec3 snow_shadow_color : source_color = vec3(0.56, 0.77, 0.94);
uniform vec3 valley_mist_color : source_color = vec3(0.82, 0.93, 0.97);
uniform float valley_mist_height : hint_range(-100.0, 400.0) = 95.0;
uniform vec3 sun_direction = vec3(0.62, 0.48, -0.62);

varying vec3 v_world_pos;
varying vec3 v_world_normal;
varying float v_depth;
varying float v_snow;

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
	v_depth = UV.x;
	v_snow = UV.y;
}

void fragment() {
	vec3 n = normalize(v_world_normal);
	vec3 l = normalize(sun_direction);

	// Broad painterly gouache brushstroke texture so big mountain walls feel hand-painted.
	float stroke_a = vnoise(v_world_pos.xz * 0.0020 + vec2(v_world_pos.y * 0.0032, 0.0));
	float stroke_b = vnoise(v_world_pos.xz * 0.0062 - vec2(0.0, v_world_pos.y * 0.0052));
	float painter = (stroke_a * 0.65 + stroke_b * 0.35 - 0.5) * 0.22;

	float ndl = dot(n, l) + painter * 0.72;

	// Crisp 3-tone anime cel bands (deep cobalt shadow -> cerulean midtone -> sunlit ridge!).
	float band_mid = smoothstep(-0.08, 0.08, ndl);
	float band_lit = smoothstep(0.24, 0.42, ndl);

	float depth_t = smoothstep(0.05, 0.78, v_depth);
	vec3 rock_shad = mix(near_shadow_color, far_shadow_color, depth_t);
	vec3 rock_mid = mix(mix(near_shadow_color, near_lit_color, 0.48), far_mid_color, depth_t);
	vec3 rock_lit = mix(near_lit_color, far_lit_color, depth_t);

	vec3 rock_col = mix(rock_shad, rock_mid, band_mid);
	rock_col = mix(rock_col, rock_lit, band_lit);

	// Crisp hand-painted snow crests on upper summits & sharp ridges (bright cream lit / sky-blue shadow).
	float snow_slope = smoothstep(0.38, 0.72, n.y);
	float snow_w = smoothstep(0.42, 0.64, v_snow + painter * 0.75 + snow_slope * 0.08);
	vec3 snow_col = mix(snow_shadow_color, snow_lit_color, smoothstep(-0.04, 0.22, ndl));
	vec3 col = mix(rock_col, snow_col, snow_w);

	// Subtle pale-cyan valley mist right at the low mountain bases (leaves blue peaks super crisp!).
	float mist = smoothstep(valley_mist_height + 180.0, valley_mist_height - 55.0, v_world_pos.y);
	mist *= mix(0.14, 0.34, depth_t);
	col = mix(col, valley_mist_color, clamp(mist, 0.0, 0.38));

	ALBEDO = col;
}
