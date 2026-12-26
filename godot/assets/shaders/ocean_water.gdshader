shader_type spatial;
render_mode cull_disabled;

uniform vec3 deep_color : source_color = vec3(0.008, 0.12, 0.30);
uniform vec3 shallow_color : source_color = vec3(0.02, 0.28, 0.44);
uniform vec3 foam_color : source_color = vec3(0.74, 0.84, 0.90);
uniform float is_night = 0.0;

void fragment() {
	vec2 uv = UV * vec2(26.0, 260.0);
	float t = TIME * 0.85;
	float w1 = sin(uv.x * 1.8 + t * 1.4) * cos(uv.y * 1.1 - t * 0.9);
	float w2 = sin((uv.x * 3.1 - uv.y * 2.2) + t * 2.1) * 0.5;
	float wave = (w1 + w2) * 0.5 + 0.5;

	float shore = smoothstep(0.86, 0.99, UV.x);
	float foam_band = smoothstep(0.96, 0.994, UV.x + sin(uv.y * 1.5 + t * 1.8) * 0.012);

	vec3 col = mix(deep_color, shallow_color, clamp(shore * 0.85 + wave * 0.20, 0.0, 1.0));
	col = mix(col, foam_color, foam_band * 0.78);
	if (is_night > 0.5) {
		col *= 0.25;
	}

	float sparkle = pow(clamp(wave, 0.0, 1.0), 7.0) * (1.0 - is_night * 0.6);
	ALBEDO = col + vec3(0.28, 0.48, 0.64) * sparkle * 0.24;
	METALLIC = 0.30;
	ROUGHNESS = mix(0.22, 0.38, foam_band);
}
