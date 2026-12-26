shader_type canvas_item;

uniform float intensity : hint_range(0.0, 1.0) = 0.0;

float hash(float n) { return fract(sin(n) * 43758.5453123); }

void fragment() {
	if (intensity <= 0.01) {
		discard;
	}
	vec2 uv = UV - vec2(0.5);
	float dist = length(uv);
	float angle = atan(uv.y, uv.x);
	float seg = floor((angle + 3.14159265) * 28.0);
	float rnd = hash(seg + floor(TIME * 24.0) * 0.13);
	float streak = smoothstep(0.68, 0.96, rnd) * smoothstep(0.28, 0.65, dist);
	vec3 col = mix(vec3(0.35, 0.88, 1.0), vec3(1.0, 0.72, 0.25), hash(seg * 3.1));
	COLOR = vec4(col, streak * intensity * 0.52);
}
