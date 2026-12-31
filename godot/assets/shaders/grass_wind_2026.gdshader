shader_type spatial;
render_mode cull_disabled, depth_draw_opaque;

uniform sampler2D albedo_tex : source_color, filter_linear_mipmap;
uniform vec4 tint_color : source_color = vec4(0.68, 0.78, 0.56, 1.0);
uniform vec4 root_blend : source_color = vec4(0.14, 0.24, 0.09, 1.0);
uniform float wind_strength : hint_range(0.0, 0.4) = 0.11;
uniform float wind_speed : hint_range(0.5, 5.0) = 2.3;

varying float v_height;

void vertex() {
	// UV.y = 1.0 at bottom root, 0.0 at top blade tip
	float h = clamp(1.0 - UV.y, 0.0, 1.0);
	v_height = h;
	vec3 world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float sway = sin(TIME * wind_speed + world_pos.x * 0.45 + world_pos.z * 0.35) * wind_strength * (h * h);
	float sway_z = cos(TIME * (wind_speed * 0.78) + world_pos.z * 0.40) * (wind_strength * 0.55) * (h * h);
	VERTEX.x += sway;
	VERTEX.z += sway_z;
	// Subtle upward normal bias so grass catches sunlight cleanly without dark backfaces
	NORMAL = normalize(mix(NORMAL, vec3(0.0, 1.0, 0.0), 0.65));
}

void fragment() {
	vec4 tex = texture(albedo_tex, UV);
	if (tex.a < 0.38) {
		discard;
	}
	vec3 col = mix(root_blend.rgb, tex.rgb * tint_color.rgb, smoothstep(0.0, 0.38, v_height));
	ALBEDO = col;
	ROUGHNESS = 0.74;
	METALLIC = 0.0;
}
