shader_type canvas_item;

uniform vec3 target_color : source_color = vec3(0.78, 0.03, 0.05);
uniform vec3 accent_color : source_color = vec3(1.0, 0.76, 0.12);
uniform float paint_strength : hint_range(0.0, 1.0) = 0.0;
uniform int body_kit_tier = 0;
uniform float glow_time = 0.0;

// Signed distance to a rounded box in UV space
float sd_box(vec2 p, vec2 b) {
	vec2 d = abs(p) - b;
	return length(max(d, 0.0)) + min(max(d.x, d.y), 0.0);
}

// Signed distance to a line segment in UV space
float sd_seg(vec2 p, vec2 a, vec2 b) {
	vec2 pa = p - a;
	vec2 ba = b - a;
	float h = clamp(dot(pa, ba) / max(dot(ba, ba), 1e-6), 0.0, 1.0);
	return length(pa - ba * h);
}

// Perspective wheel/tire & rim upgrade helper (elliptical wheel in 3/4 studio view)
void apply_wheel_kit(inout vec3 col, vec2 uv, vec2 center, vec2 radii, int tier, float pulse) {
	vec2 d = (uv - center) / radii;
	float r = length(d);
	float ang = atan(d.y, d.x);

	// 1) Progressive wider/larger low-profile sport tire sidewall ring (r ~ 0.88 .. 1.18)
	float expand = (tier == 1) ? 1.06 : ((tier == 2) ? 1.12 : 1.18);
	float tire_outer = smoothstep(expand + 0.06, expand - 0.04, r) * smoothstep(0.76, 0.88, r);
	vec3 dark_rubber = vec3(0.045, 0.048, 0.055);
	col = mix(col, dark_rubber, tire_outer * (0.48 + float(tier) * 0.12));

	// 2) Tire sidewall racing stripe (Tier 1: red, Tier 2: gold, Tier 3: cyan-white)
	float stripe_r = (tier == 1) ? 0.86 : ((tier == 2) ? 0.90 : 0.94);
	float stripe = exp(-pow((r - stripe_r) / 0.032, 2.0));
	vec3 stripe_col = (tier == 1) ? vec3(0.95, 0.18, 0.12) : ((tier == 2) ? vec3(0.98, 0.76, 0.18) : vec3(0.14, 0.88, 1.0));
	col = mix(col, stripe_col, stripe * (0.42 + float(tier) * 0.12));

	// 3) Forged metallic rim lip & multi-spoke sheen (r ~ 0.25 .. 0.76)
	float rim_lip = exp(-pow((r - (0.72 + float(tier) * 0.035)) / 0.035, 2.0));
	float spokes = pow(0.5 + 0.5 * cos(ang * (tier == 1 ? 5.0 : (tier == 2 ? 7.0 : 10.0))), 3.5);
	float rim_zone = smoothstep(0.78, 0.62, r) * smoothstep(0.14, 0.26, r);
	vec3 rim_metal = (tier == 1) ? vec3(0.76, 0.80, 0.86) : ((tier == 2) ? vec3(0.88, 0.68, 0.26) : vec3(0.86, 0.92, 1.0));
	col = mix(col, rim_metal * (0.55 + 0.45 * spokes), rim_lip * 0.65);
	col += rim_metal * spokes * rim_zone * (0.14 + float(tier) * 0.05);

	// 4) Glowing Brembo brake caliper inside right-upper quadrant of wheel
	vec2 cal_d = (d - vec2(0.32, -0.06)) / vec2(0.18, 0.34);
	float cal = smoothstep(1.15, 0.55, length(cal_d)) * smoothstep(0.28, 0.42, r) * smoothstep(0.74, 0.60, r);
	vec3 cal_col = (tier == 1) ? vec3(0.95, 0.12, 0.10) : ((tier == 2) ? vec3(1.0, 0.76, 0.08) : vec3(0.08, 0.86, 1.0));
	col = mix(col, cal_col * (0.9 + 0.1 * pulse), cal * 0.72);
}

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
			painted = target_color * (0.14 + 0.85 * curve) + vec3(spec * 0.72);
		} else if (t_luma > 0.74 && t_sat < 0.18) {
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

	// =========================================================================
	// v10.5.0 BODY KIT HARDWARE UPGRADES (ZERO CAR SCALING!)
	// Transforms: 1) Windshield/Side Glass Tint, 2) Tires & Rims, 3) Roof Scoop & Rear GT Spoiler
	// =========================================================================
	float pulse = 0.88 + 0.12 * sin(glow_time * 3.0);
	if (body_kit_tier >= 1) {
		// --- 1. GLASS / WINDOWS TINT (Windshield + Side Cabin Glass) ---
		// Elliptical cabin glass zone aligned to 3/4 studio framing
		vec2 gd_ws = (UV - vec2(0.49, 0.365)) / vec2(0.145, 0.068);
		vec2 gd_side = (UV - vec2(0.635, 0.365)) / vec2(0.062, 0.048);
		float g_shape = max(smoothstep(1.15, 0.65, length(gd_ws)), smoothstep(1.15, 0.65, length(gd_side)));
		// Target dark/low-saturation glass pixels inside cabin (skip bright metallic roof/pillars)
		float g_pix = (1.0 - smoothstep(0.32, 0.56, luma)) * (1.0 - smoothstep(0.28, 0.55, sat));
		float glass_mask = clamp(g_shape * g_pix, 0.0, 1.0);
		float sheen = smoothstep(-0.3, 0.6, sin((UV.x * 16.0 - UV.y * 12.0) + 0.8));

		if (body_kit_tier == 1) {
			// Stage 1: Dark Smoked Charcoal Privacy Tint
			vec3 tint1 = vec3(0.04, 0.06, 0.10) + vec3(0.08, 0.13, 0.20) * sheen * 0.45;
			col = mix(col, tint1, glass_mask * 0.72);
		} else if (body_kit_tier == 2) {
			// Stage 2: Deep Stealth Bronze-Gold Motorsport Tint
			vec3 tint2 = vec3(0.06, 0.04, 0.02) + vec3(0.34, 0.22, 0.07) * sheen * 0.65;
			col = mix(col, tint2, glass_mask * 0.82);
		} else {
			// Stage 3: Mirror-Iridium Stealth Racing Visor Tint (Cyan-Violet Reflection)
			vec3 tint3 = vec3(0.02, 0.05, 0.09) + mix(vec3(0.05, 0.52, 0.78), vec3(0.32, 0.14, 0.62), clamp((UV.x - 0.36) * 3.0, 0.0, 1.0)) * (0.35 + 0.55 * sheen);
			col = mix(col, tint3, glass_mask * 0.88);
		}

		// --- 2. TIRES & RIMS SIZE / FORGED WHEELS + BREMBO CALIPERS ---
		apply_wheel_kit(col, UV, vec2(0.572, 0.585), vec2(0.054, 0.135), body_kit_tier, pulse);
		apply_wheel_kit(col, UV, vec2(0.806, 0.535), vec2(0.036, 0.102), body_kit_tier, pulse);

		// --- 3. ROOF AIR SCOOP & REAR CARBON-FIBER GT SPOILER ---
		vec3 carbon = vec3(0.075, 0.082, 0.095) + vec3(0.025) * step(0.5, fract((UV.x + UV.y) * 90.0));
		vec3 carbon_hi = vec3(0.28, 0.31, 0.36);

		// 3A. Roof Scoop (Stage 1: sleek shark fin; Stage 2: carbon roof intake; Stage 3: wide twin-duct pro roof scoop)
		float sc_w = (body_kit_tier == 1) ? 0.028 : ((body_kit_tier == 2) ? 0.048 : 0.068);
		float sc_h = (body_kit_tier == 1) ? 0.008 : ((body_kit_tier == 2) ? 0.015 : 0.022);
		vec2 sc_pos = vec2(0.525, 0.306 - sc_h * 0.35);
		// Slight aerodynamic taper toward front-left
		float d_scoop = sd_box(UV - sc_pos, vec2(sc_w, sc_h));
		float scoop_mask = 1.0 - smoothstep(-0.003, 0.003, d_scoop);
		// Intake mouth dark opening on front edge of scoop
		float d_mouth = sd_box(UV - (sc_pos + vec2(-sc_w * 0.72, 0.002)), vec2(sc_w * 0.28, sc_h * 0.65));
		float mouth_mask = 1.0 - smoothstep(-0.002, 0.002, d_mouth);
		float scoop_top_hi = smoothstep(sc_pos.y + sc_h * 0.2, sc_pos.y - sc_h, UV.y);
		vec3 scoop_col = mix(carbon, carbon_hi, scoop_top_hi * 0.55);
		if (body_kit_tier == 3) {
			// Accent racing pinstripe along roof scoop
			float pin = exp(-pow((UV.y - (sc_pos.y - sc_h * 0.35)) / 0.0035, 2.0));
			scoop_col = mix(scoop_col, accent_color, pin * 0.65);
		}
		col = mix(col, scoop_col, scoop_mask * 0.94);
		col = mix(col, vec3(0.015, 0.018, 0.025), mouth_mask * scoop_mask * 0.92);

		// 3B. Rear Carbon GT Spoiler / Wing (Stage 1: carbon lip; Stage 2: elevated GT wing; Stage 3: tall wide Pro Track Swan-Neck GT Wing)
		if (body_kit_tier == 1) {
			// Stage 1: Sleek Carbon Rear Lip Spoiler
			float d_lip = sd_seg(UV, vec2(0.71, 0.352), vec2(0.845, 0.340)) - 0.009;
			float lip_m = 1.0 - smoothstep(-0.003, 0.003, d_lip);
			col = mix(col, mix(carbon, carbon_hi, 0.35), lip_m * 0.94);
		} else {
			float wing_y_l = (body_kit_tier == 2) ? 0.324 : 0.306;
			float wing_y_r = (body_kit_tier == 2) ? 0.312 : 0.292;
			float wing_x_l = (body_kit_tier == 2) ? 0.685 : 0.660;
			float wing_x_r = (body_kit_tier == 2) ? 0.865 : 0.885;
			float wing_thick = (body_kit_tier == 2) ? 0.011 : 0.014;

			// Twin carbon struts connecting rear deck to wing blade
			float d_st1 = sd_seg(UV, vec2(0.735, 0.355), vec2(0.745, wing_y_l + 0.006)) - 0.0055;
			float d_st2 = sd_seg(UV, vec2(0.805, 0.352), vec2(0.818, wing_y_r + 0.006)) - 0.0055;
			float strut_m = 1.0 - smoothstep(-0.002, 0.002, min(d_st1, d_st2));
			col = mix(col, carbon * 0.85, strut_m * 0.95);

			// Main carbon-fiber airfoil blade
			float d_blade = sd_seg(UV, vec2(wing_x_l, wing_y_l), vec2(wing_x_r, wing_y_r)) - wing_thick;
			float blade_m = 1.0 - smoothstep(-0.003, 0.003, d_blade);
			float blade_hi = smoothstep(wing_y_l + 0.012, wing_y_r - 0.012, UV.y);
			vec3 blade_col = mix(carbon, carbon_hi, blade_hi * 0.55);
			col = mix(col, blade_col, blade_m * 0.97);

			// Aerodynamic angled endplates on left & right wing tips
			float ep_h = (body_kit_tier == 2) ? 0.022 : 0.030;
			float d_ep1 = sd_box(UV - vec2(wing_x_l - 0.004, wing_y_l + 0.004), vec2(0.007, ep_h));
			float d_ep2 = sd_box(UV - vec2(wing_x_r + 0.004, wing_y_r + 0.004), vec2(0.008, ep_h));
			float ep_m = 1.0 - smoothstep(-0.002, 0.002, min(d_ep1, d_ep2));
			vec3 ep_col = (body_kit_tier == 3) ? mix(carbon, accent_color, 0.55) : mix(carbon, vec3(0.82, 0.86, 0.92), 0.35);
			col = mix(col, ep_col, ep_m * 0.96);
		}

		// 3C. Subtle lower front carbon splitter accent strip (zero floor distortion)
		float ax = smoothstep(0.15, 0.22, UV.x) * (1.0 - smoothstep(0.50, 0.56, UV.x));
		float ay = smoothstep(0.688, 0.706, UV.y) * (1.0 - smoothstep(0.712, 0.730, UV.y));
		vec3 sp_col = (body_kit_tier == 1) ? vec3(0.95, 0.48, 0.10) : ((body_kit_tier == 2) ? vec3(0.10, 0.82, 1.0) : vec3(1.0, 0.20, 0.12));
		col += sp_col * ax * ay * (0.35 + float(body_kit_tier) * 0.10) * pulse;
	}

	COLOR = vec4(clamp(col, 0.0, 1.0), tex.a);
}
