shader_type spatial;
render_mode cull_front, unshaded, depth_draw_opaque;

// Thin warm-charcoal ink silhouette outline (inverted hull next_pass).
// Scale-invariant and distance-adapted so outlines stay delicate up close
// and melt cleanly into the pastel mountain mist in the distance.

uniform vec3 outline_color : source_color = vec3(0.16, 0.13, 0.12);
uniform float outline_width : hint_range(0.002, 0.06) = 0.014;
uniform float fade_start : hint_range(20.0, 200.0) = 55.0;
uniform float fade_end : hint_range(40.0, 350.0) = 145.0;

void vertex() {
	vec3 world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float cam_dist = length(CAMERA_POSITION_WORLD - world_pos);
	float dist_scale = clamp(cam_dist * 0.055, 0.55, 1.85);
	float dist_fade = 1.0 - smoothstep(fade_start, fade_end, cam_dist);

	// Compensate for non-uniform or Blender-scaled node transforms.
	vec3 obj_scale = vec3(
		max(length(MODEL_MATRIX[0].xyz), 0.001),
		max(length(MODEL_MATRIX[1].xyz), 0.001),
		max(length(MODEL_MATRIX[2].xyz), 0.001)
	);
	vec3 offset = (normalize(NORMAL) / obj_scale) * (outline_width * dist_scale * dist_fade);
	VERTEX += offset;
}

void fragment() {
	ALBEDO = outline_color;
}
