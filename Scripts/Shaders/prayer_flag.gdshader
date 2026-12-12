shader_type spatial;
render_mode cull_disabled, diffuse_burley;

// Brisk Himalayan mountain wind flutter for Ladakhi prayer flags.
// Top edge (UV.y == 0.0) stays pinned to the rope; bottom billows freely.

uniform vec3 flag_color : source_color = vec3(0.15, 0.45, 0.85);
uniform float wind_speed : hint_range(0.5, 12.0) = 5.4;
uniform float wind_strength : hint_range(0.0, 0.45) = 0.14;
uniform float phase_offset = 0.0;

void vertex() {
	float pin = clamp(UV.y, 0.0, 1.0);
	float t = TIME * wind_speed + phase_offset;
	float wave_primary = sin(t + UV.x * 4.5 + UV.y * 2.2);
	float wave_gust = sin(t * 0.43 + phase_offset * 1.7) * 0.5 + 0.5;
	float wave_ripple = sin(t * 2.1 + UV.x * 8.0) * 0.25;

	float flutter = (wave_primary + wave_ripple) * wind_strength * pin * (0.55 + 0.65 * wave_gust);
	VERTEX.z += flutter;
	VERTEX.x += sin(t * 0.7 + UV.y * 2.0) * wind_strength * 0.35 * pin;
	VERTEX.y += abs(flutter) * 0.18 * pin;
}

void fragment() {
	// Subtle sun-warmed cloth weave & slight translucent glow in sunlight.
	float stripe = sin(UV.y * 22.0) * 0.025;
	vec3 col = flag_color * (0.96 + stripe);
	ALBEDO = col;
	ROUGHNESS = 0.88;
	SPECULAR = 0.06;
	BACKLIGHT = flag_color * 0.35;
}
