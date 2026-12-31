shader_type canvas_item;

uniform vec3 target_color : source_color = vec3(0.78, 0.03, 0.05);
uniform vec3 accent_color : source_color = vec3(1.0, 0.76, 0.12);
uniform float paint_strength : hint_range(0.0, 1.0) = 0.0;
uniform int body_kit_tier = 0;
uniform float glow_time = 0.0;

void fragment() {
	vec4 tex = texture(TEXTURE, UV);
	vec3 col = tex.rgb;
	float luma = dot(col, vec3(0.299, 0.587, 0.114));
	float cmax = max(col.r, max(col.g, col.b));
	float cmin = min(col.r, min(col.g, col.b));
	float sat = (cmax > 0.001) ? ((cmax - cmin) / cmax) : 0.0;

	// Smart car-body silhouette mask (above floor line, inside studio framing)
	float sx = smoothstep(0.11, 0.18, UV.x) * (1.0 - smoothstep(0.82, 0.89, UV.x));
	float sy = smoothstep(0.22, 0.30, UV.y) * (1.0 - smoothstep(0.68, 0.74, UV.y));
	float body_zone = sx * sy;

	// Preserve deep blacks (studio backdrop, tires, vents, dark glass) & pure white LED/speculars
	float dark_keep = smoothstep(0.11, 0.21, luma);
	float spec_keep = 1.0 - smoothstep(0.84, 0.96, luma) * (1.0 - smoothstep(0.05, 0.18, sat));
	float paint_mask = clamp(body_zone * dark_keep * spec_keep * (1.0 + sat * 0.50), 0.0, 1.0) * paint_strength;

	if (paint_mask > 0.001) {
		float t_luma = dot(target_color, vec3(0.299, 0.587, 0.114));
		float t_max = max(target_color.r, max(target_color.g, target_color.b));
		float t_min = min(target_color.r, min(target_color.g, target_color.b));
		float t_sat = (t_max > 0.001) ? ((t_max - t_min) / t_max) : 0.0;

		float curve = pow(clamp(luma, 0.0, 1.0), 0.88);
		float spec = pow(clamp((luma - 0.54) / 0.46, 0.0, 1.0), 2.1) * 0.48;
		vec3 painted = target_color * (0.24 + 1.48 * curve) + vec3(spec);

		if (t_luma < 0.16 && t_sat < 0.30) {
			// Stealth Obsidian Black: deep satin/gloss black preserving curved studio reflections
			painted = target_color * (0.14 + 0.85 * curve) + vec3(spec * 0.72);
		} else if (t_luma > 0.74 && t_sat < 0.18) {
			// Pearl White / GT Silver: crisp bright metallic bodywork
			painted = target_color * (0.36 + 0.84 * curve) + vec3(spec * 0.36);
		}
		col = mix(col, clamp(painted, 0.0, 1.0), paint_mask);
	}

	// Subtle painted reflection tint on glossy turntable floor directly beneath the car
	if (paint_strength > 0.01) {
		float fx = smoothstep(0.18, 0.30, UV.x) * (1.0 - smoothstep(0.70, 0.82, UV.x));
		float fy = smoothstep(0.72, 0.76, UV.y) * (1.0 - smoothstep(0.82, 0.89, UV.y));
		float floor_mask = fx * fy * smoothstep(0.12, 0.28, luma);
		col = mix(col, col * (0.76 + 0.48 * target_color), floor_mask * paint_strength * 0.36);
	}

	// Live Body Kit studio visual accents (Tiers 1..3)
	float pulse = 0.88 + 0.12 * sin(glow_time * 3.2);
	if (body_kit_tier == 1) {
		// Tier 1: CARBON GT AERO — crisp amber ground-effect splitter glow under front bumper
		float ax = smoothstep(0.16, 0.24, UV.x) * (1.0 - smoothstep(0.68, 0.82, UV.x));
		float ay = smoothstep(0.685, 0.715, UV.y) * (1.0 - smoothstep(0.725, 0.765, UV.y));
		vec3 amber = vec3(1.0, 0.56, 0.12);
		col += amber * ax * ay * 0.46 * pulse;
	} else if (body_kit_tier == 2) {
		// Tier 2: WIDEBODY TWIN-TURBO — sleek cyan neon underglow reflection on turntable floor
		vec2 d = (UV - vec2(0.49, 0.755)) / vec2(0.35, 0.075);
		float ug = exp(-dot(d, d) * 1.45);
		float floor_cut = smoothstep(0.68, 0.72, UV.y);
		vec3 cyan = vec3(0.08, 0.84, 1.0);
		col += cyan * ug * floor_cut * 0.44 * pulse;
		// Crisp lower widebody aero edge highlight
		float edge_y = smoothstep(0.66, 0.70, UV.y) * (1.0 - smoothstep(0.70, 0.73, UV.y));
		col += cyan * sx * edge_y * 0.24 * pulse;
	} else if (body_kit_tier >= 3) {
		// Tier 3: PRO TRACK AERO — dual-tone gold/red pro track racing underglow + boosted LED headlights
		vec2 d = (UV - vec2(0.49, 0.755)) / vec2(0.37, 0.082);
		float ug = exp(-dot(d, d) * 1.35);
		float floor_cut = smoothstep(0.68, 0.72, UV.y);
		vec3 pro_col = mix(vec3(1.0, 0.16, 0.08), vec3(1.0, 0.78, 0.14), clamp((UV.x - 0.18) / 0.64, 0.0, 1.0));
		col += pro_col * ug * floor_cut * 0.50 * pulse;
		// Crisp front splitter laser line
		float line_y = smoothstep(0.69, 0.71, UV.y) * (1.0 - smoothstep(0.715, 0.74, UV.y));
		col += pro_col * sx * line_y * 0.36 * pulse;
		// Boosted LED headlight glow intensity
		float hl_zone = smoothstep(0.16, 0.22, UV.x) * (1.0 - smoothstep(0.54, 0.62, UV.x))
			* smoothstep(0.42, 0.46, UV.y) * (1.0 - smoothstep(0.56, 0.61, UV.y));
		float hl_bright = smoothstep(0.76, 0.94, luma);
		col += vec3(0.72, 0.88, 1.0) * hl_zone * hl_bright * 0.45 * pulse;
	}

	COLOR = vec4(clamp(col, 0.0, 1.0), tex.a) * COLOR;
}
