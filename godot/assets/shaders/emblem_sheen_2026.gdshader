shader_type canvas_item;

uniform float sweep_speed : hint_range(0.1, 2.0) = 0.52;
uniform float sweep_width : hint_range(0.05, 0.4) = 0.16;
uniform vec4 sheen_color : source_color = vec4(1.0, 0.92, 0.72, 0.62);

void fragment() {
	vec4 tex = texture(TEXTURE, UV);
	// Kinetic diagonal chrome light-sweep gliding across the letters every ~2.4s
	float phase = fract(TIME * sweep_speed) * 2.4 - 0.7;
	float diag = UV.x - UV.y * 0.35;
	float band = smoothstep(sweep_width, 0.0, abs(diag - phase));
	vec3 rgb = tex.rgb + sheen_color.rgb * band * sheen_color.a * tex.a;
	COLOR = vec4(rgb, tex.a) * COLOR;
}
