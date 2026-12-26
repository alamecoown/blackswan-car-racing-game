shader_type spatial;
render_mode cull_disabled;

uniform vec3 deep_color : source_color = vec3(0.015, 0.28, 0.48);
uniform vec3 shallow_color : source_color = vec3(0.06, 0.62, 0.72);
uniform vec3 foam_color : source_color = vec3(0.92, 0.97, 1.0);
uniform float is_night = 0.0;

void fragment() {
	vec2 uv = UV * vec2(26.0, 260.0);
	float t = TIME * 0.85;
	float w1 = sin(uv.x * 1.8 + t * 1.4) * cos(uv.y * 1.1 - t * 0.9);
	float w2 = sin((uv.x * 3.1 - uv.y * 2.2) + t * 2.1) * 0.5;
	float wave = (w1 + w2) * 0.5 + 0.5;

	// Closer to right edge (UV.x -> 1.0) is coastal shoreline shallow turquoise + white foam!
	float shore = smoothstep(0.84, 0.99, UV.x);
	float foam_band = smoothstep(0.955, 0.992, UV.x + sin(uv.y * 1.5 + t * 1.8) * 0.012);

	vec3 col = mix(deep_color, shallow_color, clamp(shore * 0.9 + wave * 0.22, 0.0, 1.0));
	col = mix(col, foam_color, foam_band * 0.88);
	if (is_night > 0.5) {
		col *= 0.28;
	}

	// Specular sun sparkle highlights on wave crests
	float sparkle = pow(clamp(wave, 0.0, 1.0), 6.0) * (1.0 - is_night * 0.6);
	ALBEDO = col + vec3(0.45, 0.65, 0.80) * sparkle * 0.42;
	METALLIC = 0.55;
	ROUGHNESS = mix(0.10, 0.32, foam_band);
}
