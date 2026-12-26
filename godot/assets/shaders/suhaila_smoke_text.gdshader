shader_type canvas_item;

uniform vec4 base_gold : source_color = vec4(1.0, 0.72, 0.16, 1.0);
uniform vec4 hot_orange : source_color = vec4(1.0, 0.34, 0.04, 1.0);
uniform vec4 smoke_tint : source_color = vec4(0.88, 0.93, 1.0, 1.0);

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453123);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(
		mix(hash(i + vec2(0.0, 0.0)), hash(i + vec2(1.0, 0.0)), u.x),
		mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), u.x),
		u.y
	);
}

float fbm(vec2 p) {
	float v = 0.0;
	float a = 0.52;
	for (int i = 0; i < 4; i++) {
		v += a * noise(p);
		p *= 2.05;
		a *= 0.5;
	}
	return v;
}

void fragment() {
	vec4 tex = texture(TEXTURE, UV);
	if (tex.a < 0.05) {
		discard;
	}
	// Swirling volumetric smoke flowing INSIDE the SUHAILA letters!
	float t = TIME * 0.75;
	vec2 q = vec2(fbm(UV * vec2(5.5, 2.8) + vec2(-t * 0.65, t * 0.25)),
	              fbm(UV * vec2(5.5, 2.8) + vec2(t * 0.4, -t * 0.5) + 4.2));
	float smoke = fbm(UV * vec2(7.0, 3.6) + q * 1.9 + vec2(-t * 0.9, -t * 0.35));

	// Metallic vertical gradient + swirling smoke wisps + moving chrome sheen sweep
	vec3 metal = mix(hot_orange.rgb, base_gold.rgb, clamp(1.0 - UV.y * 0.85, 0.0, 1.0));
	vec3 col = mix(metal * 0.55, smoke_tint.rgb, smoothstep(0.36, 0.82, smoke));
	// Fiery glowing ember veins inside the smoke
	float embers = smoothstep(0.62, 0.88, q.x * smoke * 1.85);
	col += vec3(1.0, 0.48, 0.08) * embers * 0.95;

	// Sweeping left-to-right metallic sheen across the letters
	float sheen_pos = fract(TIME * 0.38) * 1.6 - 0.3;
	float sheen = exp(-pow((UV.x - sheen_pos) * 7.5, 2.0)) * 0.65;
	col += vec3(1.0, 0.96, 0.88) * sheen;

	// Crisp dark-gold edge bevel from texture luminance
	col *= mix(0.65, 1.22, tex.r);
	COLOR = vec4(col, tex.a);
}
