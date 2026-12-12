shader_type canvas_item;

// Subtle cold-air mountain frost vignette along screen borders in Snow Mode.
uniform float intensity : hint_range(0.0, 1.0) = 0.0;

void fragment() {
	vec2 centered = (UV - vec2(0.5)) * 2.0;
	float edge = length(centered);
	float vig = smoothstep(0.76, 1.48, edge);
	float sparkle = sin(UV.x * 90.0 + UV.y * 65.0) * 0.5 + 0.5;
	float alpha = vig * intensity * (0.20 + sparkle * 0.06);
	COLOR = vec4(0.84, 0.93, 1.0, clamp(alpha, 0.0, 0.32));
}
