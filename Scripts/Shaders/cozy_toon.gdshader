shader_type spatial;
render_mode cull_back, diffuse_toon;

// Cozy storybook low-poly shader:
// Soft 2-tone cel shading with lifted pastel shadows, zero plastic glare,
// subtle vertical gradient tint for plump rounded silhouettes, and clean
// support for directional sun/fill + point/spot lights (campfire, headlight).

uniform vec4 albedo_color : source_color = vec4(1.0, 1.0, 1.0, 1.0);
uniform sampler2D albedo_texture : source_color, filter_linear_mipmap;
uniform bool use_texture = false;
uniform vec3 shadow_tint : source_color = vec3(0.74, 0.77, 0.85);
uniform float shadow_softness : hint_range(0.02, 0.45) = 0.18;
uniform float shadow_threshold : hint_range(-0.3, 0.4) = 0.04;
uniform float rim_strength : hint_range(0.0, 0.6) = 0.14;
uniform vec3 rim_color : source_color = vec3(1.0, 0.96, 0.88);
uniform float top_gradient : hint_range(0.0, 0.35) = 0.08;

varying vec3 v_world_normal;

void vertex() {
	v_world_normal = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	vec3 base = albedo_color.rgb;
	if (use_texture) {
		base *= texture(albedo_texture, UV).rgb;
	}

	// Soft top-to-bottom painterly warmth (brighter crown, softer underside).
	float up_grad = clamp(v_world_normal.y * 0.5 + 0.5, 0.0, 1.0);
	base *= mix(1.0 - top_gradient, 1.0 + top_gradient * 0.65, up_grad);

	ALBEDO = base;
	ROUGHNESS = 0.96;
	METALLIC = 0.0;
	SPECULAR = 0.0;
}

void light() {
	float ndl = dot(NORMAL, LIGHT);
	float cel = smoothstep(shadow_threshold - shadow_softness, shadow_threshold + shadow_softness, ndl);
	if (LIGHT_IS_DIRECTIONAL) {
		float lit = cel * ATTENUATION;
		vec3 ramp = mix(shadow_tint * 0.48, vec3(1.0), lit);
		DIFFUSE_LIGHT += ALBEDO * LIGHT_COLOR * ramp * 0.56;
		float fresnel = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
		DIFFUSE_LIGHT += rim_color * fresnel * lit * rim_strength;
	} else {
		// Point & spot lights (campfire, tea lamp, bike headlight) attenuate cleanly to 0.
		DIFFUSE_LIGHT += ALBEDO * LIGHT_COLOR * (0.25 + 0.75 * cel) * ATTENUATION * 0.72;
	}
}
