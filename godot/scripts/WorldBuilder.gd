extends RefCounted
class_name WorldBuilder

static func get_road_x(z: float, seed_val: float, amp: float, style: int = 0) -> float:
	# First 260m is 100% DEAD STRAIGHT for an orderly, iconic 2x5 Motorsport Starting Grid!
	var d := maxf(0.0, -z - 260.0)
	if d <= 0.0:
		return 0.0
	# Realistic Grand Prix / Highway Turn Segments:
	# Each 820m macro-sector = ~340m fast straightaway + ~480m smooth sweeping corner (~10-14 memorable turns per 10km race!)
	var seg_len := 820.0
	var seg_idx := int(floor(d / seg_len))
	var local_d := fmod(d, seg_len)
	var x := 0.0
	# Accumulate smooth lateral offset from completed sectors (deterministic per level!)
	for k in range(seg_idx):
		x += _sector_delta_x(k, seed_val, amp, style)
	# Within current sector: first 300m is straight, next 520m eases smoothly via C2 quintic smoothstep!
	if local_d > 300.0:
		var t := clampf((local_d - 300.0) / 520.0, 0.0, 1.0)
		var smooth := t * t * t * (t * (t * 6.0 - 15.0) + 10.0)
		x += _sector_delta_x(seg_idx, seed_val, amp, style) * smooth
	return x

static func _sector_delta_x(k: int, seed_val: float, amp: float, style: int) -> float:
	# Deterministic, natural left/right highway bend sequence per level (bounded nicely so road stays scenic!)
	var h := sin(float(k + 1) * 1.91 + seed_val * 2.13 + float(style) * 1.17)
	var dir := 1.0 if h >= 0.0 else -1.0
	# Gentle alternating bias so track never drifts infinitely off-map
	if k % 3 == 2:
		dir = -dir
	var mag := (0.48 + 0.42 * absf(cos(float(k) * 1.37 + seed_val))) * minf(amp, 95.0)
	return dir * mag

static func get_road_heading(z: float, seed_val: float, amp: float, style: int = 0) -> float:
	var x0 := get_road_x(z, seed_val, amp, style)
	var x1 := get_road_x(z - 12.0, seed_val, amp, style)
	return atan2(x0 - x1, 12.0)

static func get_road_curvature(z: float, seed_val: float, amp: float, style: int = 0) -> float:
	var xm := get_road_x(z + 10.0, seed_val, amp, style)
	var x0 := get_road_x(z, seed_val, amp, style)
	var xp := get_road_x(z - 10.0, seed_val, amp, style)
	return (xp - 2.0 * x0 + xm) / 100.0

static func setup_environment(world_env: WorldEnvironment, sun: DirectionalLight3D, biome: Dictionary, quality: String) -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	var sky := Sky.new()
	sky.radiance_size = Sky.RADIANCE_SIZE_64
	var sky_mat := PanoramaSkyMaterial.new()
	var hdr_path: String = biome.get("hdri", "res://assets/hdri/alpine_day.jpg")
	if ResourceLoader.exists(hdr_path):
		sky_mat.panorama = load(hdr_path)
	sky_mat.energy_multiplier = float(biome.get("sky_energy", 1.15)) * 0.72
	sky.sky_material = sky_mat
	env.sky = sky

	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_energy = 0.48 if not biome.get("night", false) else 0.28
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_exposure = 0.90
	env.tonemap_white = 4.5

	# Console-grade vibrant color grading
	env.adjustment_enabled = (quality == "ULTRA")
	env.adjustment_brightness = 0.95
	env.adjustment_contrast = 1.12
	env.adjustment_saturation = 1.08

	env.glow_enabled = (quality == "ULTRA")
	env.glow_intensity = 0.24
	env.glow_strength = 0.72
	env.glow_bloom = 0.08
	env.glow_blend_mode = Environment.GLOW_BLEND_MODE_SOFTLIGHT

	# Atmospheric sunlit horizon haze (aerial perspective!)
	env.fog_enabled = true
	env.fog_light_color = biome.get("fog_color", Color(0.58, 0.79, 0.96))
	env.fog_density = float(biome.get("fog_density", 0.0011))
	env.fog_sky_affect = 0.32

	world_env.environment = env

	sun.light_color = biome.get("sun_color", Color(1.0, 0.96, 0.88))
	sun.light_energy = minf(1.08, float(biome.get("sun_energy", 1.8)) * 0.56)
	sun.rotation_degrees = Vector3(float(biome.get("sun_pitch", -32.0)), float(biome.get("sun_yaw", 38.0)), 0.0)
	sun.shadow_enabled = (quality == "ULTRA")
	sun.directional_shadow_max_distance = 110.0 if quality == "ULTRA" else 55.0

static func build_race_track(parent: Node3D, level_cfg: Dictionary) -> void:
	var biome: Dictionary = level_cfg.biome
	var track_len: float = float(level_cfg.track_length)
	var seed_val: float = float(level_cfg.curve_seed)
	var amp: float = float(level_cfg.curve_amp)
	var style: int = int(level_cfg.get("curve_style", 0))
	var road_half_w := 12.0

	# --- 1. Curved PBR Sunlit Asphalt Highway Mesh ---
	var road_st := SurfaceTool.new()
	road_st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var seg_len := 16.0
	var num_segs := int((track_len + 360.0) / seg_len)
	for i in range(num_segs):
		var z0 := 80.0 - float(i) * seg_len
		var z1 := z0 - seg_len
		var x0 := get_road_x(z0, seed_val, amp, style)
		var x1 := get_road_x(z1, seed_val, amp, style)
		var v0 := float(i) * 0.7
		var v1 := float(i + 1) * 0.7

		var p00 := Vector3(x0 - road_half_w, 0.0, z0)
		var p10 := Vector3(x0 + road_half_w, 0.0, z0)
		var p01 := Vector3(x1 - road_half_w, 0.0, z1)
		var p11 := Vector3(x1 + road_half_w, 0.0, z1)

		road_st.set_normal(Vector3.UP)
		road_st.set_uv(Vector2(0, v0)); road_st.add_vertex(p00)
		road_st.set_uv(Vector2(0, v1)); road_st.add_vertex(p01)
		road_st.set_uv(Vector2(3, v0)); road_st.add_vertex(p10)

		road_st.set_uv(Vector2(3, v0)); road_st.add_vertex(p10)
		road_st.set_uv(Vector2(0, v1)); road_st.add_vertex(p01)
		road_st.set_uv(Vector2(3, v1)); road_st.add_vertex(p11)

	var road_mesh := MeshInstance3D.new()
	road_mesh.name = "HighwayRoad"
	road_mesh.mesh = road_st.commit()
	var road_mat := StandardMaterial3D.new()
	if ResourceLoader.exists("res://assets/textures/asphalt_realistic_v83.png"):
		road_mat.albedo_texture = load("res://assets/textures/asphalt_realistic_v83.png")
	elif ResourceLoader.exists("res://assets/textures/asphalt_diff.jpg"):
		road_mat.albedo_texture = load("res://assets/textures/asphalt_diff.jpg")
	if ResourceLoader.exists("res://assets/textures/asphalt_nor.jpg"):
		road_mat.normal_enabled = true
		road_mat.normal_texture = load("res://assets/textures/asphalt_nor.jpg")
		road_mat.normal_scale = 0.85
	road_mat.albedo_color = Color(0.94, 0.95, 0.98) # Realistic weathered sunlit medium-grey highway tarmac (NOT black!)
	road_mat.roughness = 0.72
	road_mat.metallic = 0.06
	road_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	road_mesh.material_override = road_mat
	parent.add_child(road_mesh)

	# --- 2. Lane Lines + Red/White Racing Rumble Curbs + Concrete Viaduct Guardrails ---
	var lane_st := SurfaceTool.new(); lane_st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var curb_red_st := SurfaceTool.new(); curb_red_st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rail_st := SurfaceTool.new(); rail_st.begin(Mesh.PRIMITIVE_TRIANGLES)

	for i in range(num_segs):
		var z0 := 80.0 - float(i) * seg_len
		var z1 := z0 - seg_len
		var x0 := get_road_x(z0, seed_val, amp, style)
		var x1 := get_road_x(z1, seed_val, amp, style)

		if i % 2 == 0:
			for lx in [-4.0, 0.0, 4.0]:
				_add_quad(lane_st,
					Vector3(x0 + lx - 0.13, 0.05, z0), Vector3(x0 + lx + 0.13, 0.05, z0),
					Vector3(x1 + lx - 0.13, 0.05, z1), Vector3(x1 + lx + 0.13, 0.05, z1),
					Vector3.UP)

		for side in [-1.0, 1.0]:
			var s_f: float = float(side)
			var cx: float = s_f * (road_half_w - 0.55)
			var target_curb := curb_red_st if (i % 2 == 0) else lane_st
			_add_quad(target_curb,
				Vector3(x0 + cx - 0.35, 0.06, z0), Vector3(x0 + cx + 0.35, 0.06, z0),
				Vector3(x1 + cx - 0.35, 0.06, z1), Vector3(x1 + cx + 0.35, 0.06, z1),
				Vector3.UP)

			var rx0: float = x0 + s_f * (road_half_w + 0.25)
			var rx1: float = x1 + s_f * (road_half_w + 0.25)
			_add_quad(rail_st,
				Vector3(rx0, 0.0, z0), Vector3(rx0, 1.18, z0),
				Vector3(rx1, 0.0, z1), Vector3(rx1, 1.18, z1),
				Vector3(-s_f, 0, 0))
			_add_quad(rail_st,
				Vector3(rx0 - 0.38, 1.18, z0), Vector3(rx0 + 0.38, 1.18, z0),
				Vector3(rx1 - 0.38, 1.18, z1), Vector3(rx1 + 0.38, 1.18, z1),
				Vector3.UP)
			_add_quad(rail_st,
				Vector3(rx0 + s_f * 0.38, -5.5, z0), Vector3(rx0 + s_f * 0.38, 1.18, z0),
				Vector3(rx1 + s_f * 0.38, -5.5, z1), Vector3(rx1 + s_f * 0.38, 1.18, z1),
				Vector3(s_f, 0, 0))

	var lane_mesh := MeshInstance3D.new(); lane_mesh.mesh = lane_st.commit()
	var lane_mat := StandardMaterial3D.new()
	lane_mat.albedo_color = Color(0.97, 0.98, 1.0); lane_mat.roughness = 0.35; lane_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	lane_mesh.material_override = lane_mat
	parent.add_child(lane_mesh)

	var curb_mesh := MeshInstance3D.new(); curb_mesh.mesh = curb_red_st.commit()
	var curb_mat := StandardMaterial3D.new()
	curb_mat.albedo_color = Color(0.92, 0.16, 0.10); curb_mat.roughness = 0.42; curb_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	curb_mesh.material_override = curb_mat
	parent.add_child(curb_mesh)

	var rail_mesh := MeshInstance3D.new(); rail_mesh.mesh = rail_st.commit()
	var rail_mat := StandardMaterial3D.new()
	rail_mat.albedo_color = Color(0.76, 0.78, 0.82); rail_mat.roughness = 0.72; rail_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	rail_mesh.material_override = rail_mat
	parent.add_child(rail_mesh)

	# --- 3. Animated Shimmering Turquoise Ocean (Left) + Sculpted 3D Undulating Coastal Cliffs (Right!) ---
	var ocean_enabled: bool = bool(biome.get("ocean", true))
	var max_curve_offset := amp * 1.6 + road_half_w + 5.0

	if ocean_enabled:
		var ocean := MeshInstance3D.new()
		ocean.name = "CoastalOcean"
		var om := PlaneMesh.new()
		om.size = Vector2(3200.0, track_len + 2000.0)
		ocean.mesh = om
		ocean.position = Vector3(-1350.0, -4.5, -track_len * 0.5)
		if ResourceLoader.exists("res://assets/shaders/ocean_water.gdshader"):
			var smat := ShaderMaterial.new()
			smat.shader = load("res://assets/shaders/ocean_water.gdshader")
			smat.set_shader_parameter("is_night", 1.0 if bool(biome.get("night", false)) else 0.0)
			ocean.material_override = smat
		parent.add_child(ocean)
		_build_ocean_yachts(parent, track_len, seed_val, amp, style)

	# Sculpted Undulating 3D Coastal Cliffs & Ridges (replaces flat slope!)
	_build_coastal_cliffs(parent, track_len, seed_val, amp, style, biome.get("terrain_tex", "grass") == "sand", 1.0)
	if not ocean_enabled:
		_build_coastal_cliffs(parent, track_len, seed_val, amp, style, biome.get("terrain_tex", "grass") == "sand", -1.0)

	# --- 4. Architectural Multi-Style Luxury Glass City Skyline (Left across Bay) ---
	if bool(biome.get("city", true)):
		_build_city_skyline(parent, track_len, bool(biome.get("night", false)), seed_val, amp, style)

	# --- 5. Dense Multi-Species Coastal Foliage (Palms + Broadleaf Trees) + Overhead Highway Gantries + Street Lamps ---
	_build_coastal_foliage_and_furniture(parent, track_len, seed_val, amp, style, biome.get("terrain_tex", "grass") == "sand")

	# --- 6. Start & Finish Cheering Crowd Grandstands + Stylized Female Models ---
	_build_grandstand_complex(parent, 0.0, get_road_x(0.0, seed_val, amp, style), "START — SUHAILA RACING")
	_build_starting_grid_markings(parent)
	_build_grandstand_complex(parent, -track_len, get_road_x(-track_len, seed_val, amp, style), "FINISH LINE — SUHAILA CHAMPION")

static func _add_quad(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3, n: Vector3) -> void:
	st.set_normal(n)
	st.add_vertex(a); st.add_vertex(c); st.add_vertex(b)
	st.add_vertex(b); st.add_vertex(c); st.add_vertex(d)

static func _build_coastal_cliffs(parent: Node3D, track_len: float, seed_val: float, amp: float, style: int, is_desert: bool, side_sign: float) -> void:
	# Multi-strip undulating 3D rocky coastal cliff terrain ArrayMesh (1 draw call!)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var z_step := 32.0
	var edge_offset := 15.0
	var z_rows := int((track_len + 600.0) / z_step)
	var x_offsets := [-14.0, 2.0, 22.0, 52.0, 95.0, 155.0]

	for r in range(z_rows):
		var z0 := 140.0 - float(r) * z_step
		var z1 := z0 - z_step
		var rx0 := get_road_x(z0, seed_val, amp, style)
		var rx1 := get_road_x(z1, seed_val, amp, style)
		for c in range(x_offsets.size() - 1):
			var d0: float = x_offsets[c]
			var d1: float = x_offsets[c + 1]
			var p00 := Vector3(rx0 + side_sign * (edge_offset + d0), _cliff_h(d0, z0), z0)
			var p10 := Vector3(rx0 + side_sign * (edge_offset + d1), _cliff_h(d1, z0), z0)
			var p01 := Vector3(rx1 + side_sign * (edge_offset + d0), _cliff_h(d0, z1), z1)
			var p11 := Vector3(rx1 + side_sign * (edge_offset + d1), _cliff_h(d1, z1), z1)

			var u0 := float(c) * 1.4; var u1 := float(c + 1) * 1.4
			var v0 := float(r) * 1.2; var v1 := float(r + 1) * 1.2
			st.set_uv(Vector2(u0, v0)); st.add_vertex(p00)
			st.set_uv(Vector2(u0, v1)); st.add_vertex(p01)
			st.set_uv(Vector2(u1, v0)); st.add_vertex(p10)
			st.set_uv(Vector2(u1, v0)); st.add_vertex(p10)
			st.set_uv(Vector2(u0, v1)); st.add_vertex(p01)
			st.set_uv(Vector2(u1, v1)); st.add_vertex(p11)

	st.generate_normals()
	var cliff := MeshInstance3D.new()
	cliff.name = "SculptedCoastalCliffs"
	cliff.mesh = st.commit()
	var mat := StandardMaterial3D.new()
	if not is_desert and ResourceLoader.exists("res://assets/textures/cliff_rock_grass.png"):
		mat.albedo_texture = load("res://assets/textures/cliff_rock_grass.png")
	elif ResourceLoader.exists("res://assets/textures/terrain_sand_diff.jpg"):
		mat.albedo_texture = load("res://assets/textures/terrain_sand_diff.jpg")
	mat.roughness = 0.88
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	cliff.material_override = mat
	parent.add_child(cliff)

static func _cliff_h(dist: float, z: float) -> float:
	if dist < 0.0:
		return -4.4 # Safely beneath highway deck
	var base := pow(dist * 0.045, 1.08) * 7.5 - 2.4
	var ridge := sin(z * 0.011 + dist * 0.06) * (4.5 + dist * 0.08) + cos(z * 0.023 - dist * 0.04) * 3.2
	return maxf(-3.8, base + ridge)

static func _build_ocean_yachts(parent: Node3D, track_len: float, seed_val: float, amp: float, style: int) -> void:
	var count := 26
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	var hull := PrismMesh.new(); hull.size = Vector3(5.5, 3.2, 16.0)
	mm.mesh = hull
	mm.instance_count = count
	var rng := RandomNumberGenerator.new(); rng.seed = 8801
	for i in range(count):
		var z := -float(i) * (track_len / float(count)) - 120.0
		var min_rx := _min_road_x_in_band(z, 90.0, seed_val, amp, style)
		var pos := Vector3(min_rx - rng.randf_range(52.0, 145.0), -3.2, z)
		mm.set_instance_transform(i, Transform3D(Basis(Vector3.UP, rng.randf_range(-0.5, 0.5)), pos))
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.96, 0.97, 0.99); mat.roughness = 0.25; mat.metallic = 0.2
	mmi.material_override = mat
	parent.add_child(mmi)

static func _min_road_x_in_band(z_center: float, half_band: float, seed_val: float, amp: float, style: int) -> float:
	var min_x := get_road_x(z_center, seed_val, amp, style)
	var sz := z_center - half_band
	while sz <= z_center + half_band:
		var rx := get_road_x(sz, seed_val, amp, style)
		if rx < min_x:
			min_x = rx
		sz += 10.0
	return min_x

static func _build_city_skyline(parent: Node3D, track_len: float, is_night: bool, seed_val: float, amp: float, style: int) -> void:
	# Multi-Style Stepped Glass Skyscrapers + Penthouse Crowns + Spires + Blinking Aviation Beacons (4 batched draw calls total!)
	var rng := RandomNumberGenerator.new()
	rng.seed = 4047
	var z_step := 210.0
	var groups := mini(46, int(track_len / z_step) + 10)
	var total := groups * 4

	var mm_base := MultiMesh.new(); mm_base.transform_format = MultiMesh.TRANSFORM_3D
	var ub := BoxMesh.new(); ub.size = Vector3(1, 1, 1)
	mm_base.mesh = ub; mm_base.instance_count = total

	var mm_crown := MultiMesh.new(); mm_crown.transform_format = MultiMesh.TRANSFORM_3D
	mm_crown.mesh = ub; mm_crown.instance_count = total

	var mm_spire := MultiMesh.new(); mm_spire.transform_format = MultiMesh.TRANSFORM_3D
	var scyl := CylinderMesh.new(); scyl.top_radius = 0.16; scyl.bottom_radius = 0.9; scyl.height = 22.0; scyl.radial_segments = 6
	mm_spire.mesh = scyl; mm_spire.instance_count = total

	var mm_beacon := MultiMesh.new(); mm_beacon.transform_format = MultiMesh.TRANSFORM_3D
	var bsph := SphereMesh.new(); bsph.radius = 0.85; bsph.height = 1.7; bsph.radial_segments = 8; bsph.rings = 4
	mm_beacon.mesh = bsph; mm_beacon.instance_count = total

	var idx := 0
	for i in range(groups):
		var z := -float(i) * z_step - 85.0
		for cl in range(4):
			var w := rng.randf_range(16.0, 30.0)
			var h := rng.randf_range(58.0, 188.0)
			var d := rng.randf_range(16.0, 30.0)
			var pz := z + rng.randf_range(-62.0, 62.0)
			# Guarantee EVERY skyscraper sits strictly outside the curved highway (min clearance >= 58m from road centerline across +-120m Z!)
			var min_rx := _min_road_x_in_band(pz, 120.0, seed_val, amp, style)
			var px := min_rx - (w * 0.5) - rng.randf_range(58.0, 155.0)
			# Lower main glass tower
			mm_base.set_instance_transform(idx, Transform3D(Basis.from_scale(Vector3(w, h * 0.78, d)), Vector3(px, h * 0.39 - 4.5, pz)))
			# Stepped tapered luxury penthouse crown!
			var ch := h * 0.24
			mm_crown.set_instance_transform(idx, Transform3D(Basis.from_scale(Vector3(w * 0.68, ch, d * 0.68)), Vector3(px, h * 0.78 + ch * 0.5 - 4.5, pz)))
			# Rooftop metallic spire
			var top_y := h * 0.78 + ch - 4.5
			mm_spire.set_instance_transform(idx, Transform3D(Basis.IDENTITY, Vector3(px, top_y + 10.5, pz)))
			# Red aviation beacon at spire tip
			mm_beacon.set_instance_transform(idx, Transform3D(Basis.IDENTITY, Vector3(px, top_y + 21.8, pz)))
			idx += 1

	var gm := StandardMaterial3D.new()
	var fac_p := "res://assets/textures/skyline_facade_v8.png" if ResourceLoader.exists("res://assets/textures/skyline_facade_v8.png") else "res://assets/textures/skyline_facade.png"
	if ResourceLoader.exists(fac_p):
		gm.albedo_texture = load(fac_p)
		gm.uv1_scale = Vector3(1.0, 2.2, 1.0)
	gm.albedo_color = Color(0.95, 0.98, 1.0) if not is_night else Color(0.45, 0.58, 0.85)
	gm.metallic = 0.78; gm.roughness = 0.14
	if is_night:
		gm.emission_enabled = true; gm.emission_texture = gm.albedo_texture
		gm.emission = Color(0.28, 0.58, 1.0); gm.emission_energy_multiplier = 0.95

	var b_idx := 0
	for mm_item in [mm_base, mm_crown]:
		var mmi := MultiMeshInstance3D.new()
		mmi.name = "CitySkylineBase" if b_idx == 0 else "CitySkylineCrown"
		mmi.multimesh = mm_item; mmi.material_override = gm
		parent.add_child(mmi)
		b_idx += 1

	var sp_mmi := MultiMeshInstance3D.new()
	sp_mmi.multimesh = mm_spire
	var sp_mat := StandardMaterial3D.new(); sp_mat.albedo_color = Color(0.80, 0.85, 0.92); sp_mat.metallic = 0.92; sp_mat.roughness = 0.18
	sp_mmi.material_override = sp_mat
	parent.add_child(sp_mmi)

	var bc_mmi := MultiMeshInstance3D.new()
	bc_mmi.multimesh = mm_beacon
	var bc_mat := StandardMaterial3D.new()
	bc_mat.albedo_color = Color(1.0, 0.12, 0.08); bc_mat.emission_enabled = true; bc_mat.emission = Color(1.0, 0.12, 0.08); bc_mat.emission_energy_multiplier = 5.0
	bc_mmi.material_override = bc_mat
	parent.add_child(bc_mmi)

static func _build_coastal_foliage_and_furniture(parent: Node3D, track_len: float, seed_val: float, amp: float, style: int, is_desert: bool) -> void:
	# 1. Coastal Palm Trees (Leaning Trunks + 6 Arching Alpha-Cutout Palm Fronds — 2 draw calls!)
	var palm_pos: Array[Vector3] = []
	var z := 10.0
	var idx := 0
	while z > -track_len - 100.0:
		var rx := get_road_x(z, seed_val, amp, style)
		palm_pos.append(Vector3(rx + 18.5 + float(idx % 3) * 2.4, -1.8, z))
		z -= 44.0
		idx += 1

	var p_trunk_mm := MultiMesh.new(); p_trunk_mm.transform_format = MultiMesh.TRANSFORM_3D
	var pt_mesh := CylinderMesh.new(); pt_mesh.top_radius = 0.18; pt_mesh.bottom_radius = 0.34; pt_mesh.height = 10.5; pt_mesh.radial_segments = 8
	p_trunk_mm.mesh = pt_mesh; p_trunk_mm.instance_count = palm_pos.size()

	var frond_mm := MultiMesh.new(); frond_mm.transform_format = MultiMesh.TRANSFORM_3D
	var fm := PlaneMesh.new(); fm.size = Vector2(2.3, 4.8)
	frond_mm.mesh = fm; frond_mm.instance_count = palm_pos.size() * 6

	for i in range(palm_pos.size()):
		var lean := Basis(Vector3.FORWARD, 0.14) # Lean gracefully toward the coastal highway!
		p_trunk_mm.set_instance_transform(i, Transform3D(lean, palm_pos[i] + Vector3(-0.6, 5.2, 0)))
		var crown_top := palm_pos[i] + Vector3(-1.35, 10.2, 0)
		for f_i in range(6):
			var ang := float(f_i) * (TAU / 6.0) + float(i) * 0.4
			var fb := Basis(Vector3.UP, ang) * Basis(Vector3.RIGHT, 0.42)
			var offset := fb * Vector3(0, 0, -2.1)
			frond_mm.set_instance_transform(i * 6 + f_i, Transform3D(fb, crown_top + offset))

	var pt_mmi := MultiMeshInstance3D.new(); pt_mmi.multimesh = p_trunk_mm
	var bark_mat := StandardMaterial3D.new()
	if ResourceLoader.exists("res://assets/textures/bark_diff.jpg"):
		bark_mat.albedo_texture = load("res://assets/textures/bark_diff.jpg")
	bark_mat.albedo_color = Color(0.46, 0.34, 0.22); bark_mat.roughness = 0.9
	pt_mmi.material_override = bark_mat
	parent.add_child(pt_mmi)

	var fr_mmi := MultiMeshInstance3D.new(); fr_mmi.multimesh = frond_mm
	var fr_mat := StandardMaterial3D.new()
	if ResourceLoader.exists("res://assets/textures/palm_frond.png"):
		fr_mat.albedo_texture = load("res://assets/textures/palm_frond.png")
		fr_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
		fr_mat.alpha_scissor_threshold = 0.35
	fr_mat.albedo_color = Color(0.95, 1.0, 0.90)
	fr_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	fr_mat.roughness = 0.65
	fr_mmi.material_override = fr_mat
	parent.add_child(fr_mmi)

	# 2. Lush Broadleaf Hillside Trees (Batched MultiMesh — 2 draw calls!)
	var tree_pos: Array[Vector3] = []
	z = -18.0; idx = 0
	while z > -track_len - 100.0:
		var rx := get_road_x(z, seed_val, amp, style)
		tree_pos.append(Vector3(rx + 22.0 + float(idx % 5) * 4.2, -1.2, z))
		z -= 56.0; idx += 1

	var crown_mesh := SphereMesh.new(); crown_mesh.radius = 2.6; crown_mesh.height = 3.4; crown_mesh.radial_segments = 10; crown_mesh.rings = 6
	var c_mm := MultiMesh.new(); c_mm.transform_format = MultiMesh.TRANSFORM_3D
	c_mm.mesh = crown_mesh; c_mm.instance_count = tree_pos.size() * 2
	for i in range(tree_pos.size()):
		c_mm.set_instance_transform(i * 2, Transform3D(Basis.IDENTITY, tree_pos[i] + Vector3(0, 5.8, 0)))
		c_mm.set_instance_transform(i * 2 + 1, Transform3D(Basis.from_scale(Vector3(0.76, 0.76, 0.76)), tree_pos[i] + Vector3(1.5, 4.7, 0.8)))
	var c_mmi := MultiMeshInstance3D.new(); c_mmi.multimesh = c_mm
	var leaf_mat := StandardMaterial3D.new()
	if ResourceLoader.exists("res://assets/textures/foliage_leaf.png"):
		leaf_mat.albedo_texture = load("res://assets/textures/foliage_leaf.png")
		leaf_mat.uv1_scale = Vector3(2.0, 2.0, 1.0)
	leaf_mat.albedo_color = Color(0.92, 0.84, 0.62) if is_desert else Color(0.94, 1.0, 0.92)
	leaf_mat.roughness = 0.72
	c_mmi.material_override = leaf_mat
	parent.add_child(c_mmi)

	# 3. Overhead Highway Steel Gantry Arches every ~240m + Street Light Poles & Glowing LED Heads (3 draw calls!)
	var gantry_count := mini(42, int(track_len / 240.0))
	var g_pillar_mm := MultiMesh.new(); g_pillar_mm.transform_format = MultiMesh.TRANSFORM_3D
	var gpm := BoxMesh.new(); gpm.size = Vector3(0.85, 8.8, 0.85)
	g_pillar_mm.mesh = gpm; g_pillar_mm.instance_count = gantry_count * 2

	var g_beam_mm := MultiMesh.new(); g_beam_mm.transform_format = MultiMesh.TRANSFORM_3D
	var gbm := BoxMesh.new(); gbm.size = Vector3(26.4, 1.45, 0.85)
	g_beam_mm.mesh = gbm; g_beam_mm.instance_count = gantry_count

	for gi in range(gantry_count):
		var gz := -180.0 - float(gi) * 240.0
		var grx := get_road_x(gz, seed_val, amp, style)
		var gyaw := get_road_heading(gz, seed_val, amp, style)
		var gb := Basis(Vector3.UP, gyaw)
		var gpos := Vector3(grx, 0.0, gz)
		g_pillar_mm.set_instance_transform(gi * 2, Transform3D(gb, gpos + gb * Vector3(-12.6, 4.4, 0)))
		g_pillar_mm.set_instance_transform(gi * 2 + 1, Transform3D(gb, gpos + gb * Vector3(12.6, 4.4, 0)))
		g_beam_mm.set_instance_transform(gi, Transform3D(gb, gpos + Vector3(0, 8.5, 0)))

	var steel_m := StandardMaterial3D.new(); steel_m.albedo_color = Color(0.24, 0.28, 0.34); steel_m.metallic = 0.86; steel_m.roughness = 0.26
	var gp_mmi := MultiMeshInstance3D.new(); gp_mmi.multimesh = g_pillar_mm; gp_mmi.material_override = steel_m
	parent.add_child(gp_mmi)

	var sign_m := StandardMaterial3D.new()
	sign_m.albedo_color = Color(0.06, 0.38, 0.22); sign_m.metallic = 0.35; sign_m.roughness = 0.35
	sign_m.emission_enabled = true; sign_m.emission = Color(0.05, 0.45, 0.28); sign_m.emission_energy_multiplier = 0.5
	var gb_mmi := MultiMeshInstance3D.new(); gb_mmi.multimesh = g_beam_mm; gb_mmi.material_override = sign_m
	parent.add_child(gb_mmi)

	# Highway Street Light Poles + Glowing LED Lamp Heads
	var pole_count := mini(150, int(track_len / 68.0))
	var pole_mm := MultiMesh.new(); pole_mm.transform_format = MultiMesh.TRANSFORM_3D
	var pcyl := CylinderMesh.new(); pcyl.top_radius = 0.09; pcyl.bottom_radius = 0.16; pcyl.height = 8.4; pcyl.radial_segments = 6
	pole_mm.mesh = pcyl; pole_mm.instance_count = pole_count

	var lamp_mm := MultiMesh.new(); lamp_mm.transform_format = MultiMesh.TRANSFORM_3D
	var lbox := BoxMesh.new(); lbox.size = Vector3(1.5, 0.22, 0.42)
	lamp_mm.mesh = lbox; lamp_mm.instance_count = pole_count

	for pi in range(pole_count):
		var pz := 15.0 - float(pi) * 68.0
		var prx := get_road_x(pz, seed_val, amp, style)
		pole_mm.set_instance_transform(pi, Transform3D(Basis.IDENTITY, Vector3(prx + 12.6, 4.2, pz)))
		lamp_mm.set_instance_transform(pi, Transform3D(Basis.IDENTITY, Vector3(prx + 11.9, 8.35, pz)))

	var pole_mmi := MultiMeshInstance3D.new(); pole_mmi.multimesh = pole_mm; pole_mmi.material_override = steel_m
	parent.add_child(pole_mmi)

	var lamp_mmi := MultiMeshInstance3D.new(); lamp_mmi.multimesh = lamp_mm
	var lmat := StandardMaterial3D.new()
	lmat.albedo_color = Color(1.0, 0.96, 0.85); lmat.emission_enabled = true; lmat.emission = Color(1.0, 0.92, 0.72); lmat.emission_energy_multiplier = 3.5
	lamp_mmi.material_override = lmat
	parent.add_child(lamp_mmi)

static func _build_grandstand_complex(parent: Node3D, z_pos: float, x_center: float, banner_text: String) -> void:
	var grp := Node3D.new()
	grp.position = Vector3(x_center, 0.0, z_pos)
	parent.add_child(grp)

	var steel_mat := StandardMaterial3D.new()
	steel_mat.albedo_color = Color(0.18, 0.22, 0.28); steel_mat.metallic = 0.85; steel_mat.roughness = 0.28

	for sx in [-12.8, 12.8]:
		var pillar := MeshInstance3D.new()
		var pm := BoxMesh.new(); pm.size = Vector3(1.2, 9.5, 1.4)
		pillar.mesh = pm; pillar.material_override = steel_mat; pillar.position = Vector3(sx, 4.75, 0)
		grp.add_child(pillar)

	var beam := MeshInstance3D.new()
	var bm := BoxMesh.new(); bm.size = Vector3(26.8, 2.2, 1.4)
	beam.mesh = bm
	var bmat := StandardMaterial3D.new()
	bmat.albedo_color = Color(0.08, 0.12, 0.22); bmat.emission_enabled = true; bmat.emission = Color(0.98, 0.42, 0.05); bmat.emission_energy_multiplier = 0.45
	beam.material_override = bmat; beam.position = Vector3(0, 8.8, 0)
	grp.add_child(beam)

	var lbl := Label3D.new()
	lbl.text = banner_text; lbl.font_size = 76; lbl.modulate = Color(1.0, 0.92, 0.65); lbl.position = Vector3(0, 8.8, 0.78)
	grp.add_child(lbl)

	var stand := MeshInstance3D.new()
	var sm := BoxMesh.new(); sm.size = Vector3(8.5, 5.5, 24.0)
	stand.mesh = sm; stand.material_override = steel_mat; stand.position = Vector3(17.8, 2.75, 0)
	grp.add_child(stand)

	var crowd_colors := [Color(1, 0.3, 0.2), Color(0.2, 0.7, 1), Color(1, 0.85, 0.1), Color(0.95, 0.95, 0.98), Color(0.3, 0.9, 0.4)]
	for r in range(3):
		for c in range(10):
			var fan := MeshInstance3D.new()
			var fm := CapsuleMesh.new(); fm.radius = 0.26; fm.height = 1.25
			fan.mesh = fm
			var fmat := StandardMaterial3D.new(); fmat.albedo_color = crowd_colors[(r * 10 + c) % crowd_colors.size()]
			fan.material_override = fmat
			fan.position = Vector3(14.8 + float(r) * 1.8, 2.1 + float(r) * 1.4, -10.0 + float(c) * 2.2)
			grp.add_child(fan)

	var model := build_female_race_model()
	model.position = Vector3(9.2, 0.0, 2.5); model.rotation_degrees = Vector3(0, -35, 0)
	grp.add_child(model)

static func build_female_race_model() -> Node3D:
	var girl := Node3D.new(); girl.name = "RaceModel"
	var skin_mat := StandardMaterial3D.new(); skin_mat.albedo_color = Color(0.92, 0.75, 0.62); skin_mat.roughness = 0.55
	var suit_mat := StandardMaterial3D.new(); suit_mat.albedo_color = Color(1.0, 0.38, 0.05); suit_mat.metallic = 0.25; suit_mat.roughness = 0.35
	var hair_mat := StandardMaterial3D.new(); hair_mat.albedo_color = Color(0.10, 0.07, 0.05); hair_mat.roughness = 0.45

	for sx in [-0.14, 0.14]:
		var leg := MeshInstance3D.new(); var lm := CapsuleMesh.new(); lm.radius = 0.085; lm.height = 0.92
		leg.mesh = lm; leg.material_override = skin_mat; leg.position = Vector3(sx, 0.46, 0); girl.add_child(leg)
	var torso := MeshInstance3D.new(); var tm := CapsuleMesh.new(); tm.radius = 0.18; tm.height = 0.72
	torso.mesh = tm; torso.material_override = suit_mat; torso.position = Vector3(0, 1.15, 0); girl.add_child(torso)
	var head := MeshInstance3D.new(); var hm := SphereMesh.new(); hm.radius = 0.15; hm.height = 0.30; hm.radial_segments = 10; hm.rings = 6
	head.mesh = hm; head.material_override = skin_mat; head.position = Vector3(0, 1.66, 0); girl.add_child(head)
	var hair := MeshInstance3D.new(); var hrm := SphereMesh.new(); hrm.radius = 0.17; hrm.height = 0.38; hrm.radial_segments = 10; hrm.rings = 6
	hair.mesh = hrm; hair.material_override = hair_mat; hair.position = Vector3(0, 1.68, 0.05); girl.add_child(hair)
	var arm := MeshInstance3D.new(); var am := CapsuleMesh.new(); am.radius = 0.055; am.height = 0.62
	arm.mesh = am; arm.material_override = skin_mat; arm.position = Vector3(-0.28, 1.48, 0); arm.rotation_degrees = Vector3(0, 0, 35); girl.add_child(arm)
	var pole := MeshInstance3D.new(); var pm := CylinderMesh.new(); pm.top_radius = 0.02; pm.bottom_radius = 0.02; pm.height = 1.4
	pole.mesh = pm; pole.position = Vector3(-0.48, 2.05, 0); girl.add_child(pole)
	var flag := MeshInstance3D.new(); var flm := BoxMesh.new(); flm.size = Vector3(0.68, 0.44, 0.04)
	flag.mesh = flm; flag.position = Vector3(-0.82, 2.48, 0); girl.add_child(flag)
	return girl

# ==============================================================================
# v8.0 ULTIMATE PACKED LUXURY SUPERCAR TUNING GARAGE WORKSHOP (ZERO EMPTY SPACE!)
# ==============================================================================
static func build_garage_workshop(parent: Node3D) -> Node3D:
	var garage := Node3D.new()
	garage.name = "MechanicGarage"
	parent.add_child(garage)

	# 1. Glossy Epoxy Showroom Floor with Yellow/Black Safety Bay Borders
	var floor_m := MeshInstance3D.new()
	var fm := PlaneMesh.new(); fm.size = Vector2(22.0, 22.0)
	floor_m.mesh = fm
	var fmat := StandardMaterial3D.new()
	if ResourceLoader.exists("res://assets/textures/garage_floor_epoxy.png"):
		fmat.albedo_texture = load("res://assets/textures/garage_floor_epoxy.png")
		fmat.uv1_scale = Vector3(2.0, 2.0, 1.0)
	fmat.albedo_color = Color(0.75, 0.78, 0.84)
	fmat.metallic = 0.55; fmat.roughness = 0.14
	floor_m.material_override = fmat
	garage.add_child(floor_m)

	# 2. Architectural Concrete & Carbon Back + Side Walls (enclosing the bay cleanly!)
	var wall_mat := StandardMaterial3D.new()
	if ResourceLoader.exists("res://assets/textures/garage_wall_concrete.png"):
		wall_mat.albedo_texture = load("res://assets/textures/garage_wall_concrete.png")
		wall_mat.uv1_scale = Vector3(3.0, 1.0, 1.0)
	wall_mat.roughness = 0.55; wall_mat.metallic = 0.25

	for wcfg in [
		[Vector3(20.0, 6.8, 0.4), Vector3(0, 3.4, -6.2), Vector3.ZERO],
		[Vector3(0.4, 6.8, 16.0), Vector3(-8.2, 3.4, 0.0), Vector3.ZERO],
		[Vector3(0.4, 6.8, 16.0), Vector3(8.2, 3.4, 0.0), Vector3.ZERO]
	]:
		var w := MeshInstance3D.new()
		var wm := BoxMesh.new(); wm.size = wcfg[0]
		w.mesh = wm; w.material_override = wall_mat; w.position = wcfg[1]
		garage.add_child(w)

	var sign_lbl := Label3D.new()
	sign_lbl.text = "SUHAILA MOTORSPORT TUNING BAY"
	sign_lbl.font_size = 64
	sign_lbl.modulate = Color(1.0, 0.62, 0.14)
	sign_lbl.outline_size = 14
	sign_lbl.position = Vector3(0, 5.25, -5.92)
	garage.add_child(sign_lbl)

	# 3. ICONIC GLOWING LED HEX-GRID CEILING LIGHT ARRAY!
	var hex_mat := StandardMaterial3D.new()
	hex_mat.albedo_color = Color(0.95, 0.99, 1.0)
	hex_mat.emission_enabled = true; hex_mat.emission = Color(0.82, 0.95, 1.0); hex_mat.emission_energy_multiplier = 4.2
	for hx in [-3.2, 0.0, 3.2]:
		for hz in [-2.6, 0.6]:
			var hex := MeshInstance3D.new()
			var hm := TorusMesh.new(); hm.inner_radius = 1.15; hm.outer_radius = 1.28; hm.rings = 6; hm.ring_segments = 6
			hex.mesh = hm; hex.material_override = hex_mat; hex.position = Vector3(hx, 5.65, hz)
			garage.add_child(hex)

	# 4. Glowing Showroom Turntable
	var turntable := MeshInstance3D.new()
	var ttm := CylinderMesh.new(); ttm.top_radius = 3.25; ttm.bottom_radius = 3.45; ttm.height = 0.14
	turntable.mesh = ttm
	var ttmat := StandardMaterial3D.new(); ttmat.albedo_color = Color(0.14, 0.16, 0.22); ttmat.metallic = 0.85; ttmat.roughness = 0.18
	turntable.material_override = ttmat; turntable.position = Vector3(0, 0.07, 0)
	garage.add_child(turntable)

	var led_ring := MeshInstance3D.new()
	var lrm := TorusMesh.new(); lrm.inner_radius = 3.26; lrm.outer_radius = 3.40
	led_ring.mesh = lrm
	var lrmat := StandardMaterial3D.new()
	lrmat.albedo_color = Color(1.0, 0.45, 0.05); lrmat.emission_enabled = true; lrmat.emission = Color(1.0, 0.42, 0.05); lrmat.emission_energy_multiplier = 3.8
	led_ring.material_override = lrmat; led_ring.position = Vector3(0, 0.08, 0)
	garage.add_child(led_ring)

	# Shared Workshop Materials
	var red_steel := StandardMaterial3D.new(); red_steel.albedo_color = Color(0.84, 0.10, 0.08); red_steel.metallic = 0.78; red_steel.roughness = 0.24
	var chrome_mat := StandardMaterial3D.new(); chrome_mat.albedo_color = Color(0.88, 0.90, 0.94); chrome_mat.metallic = 0.95; chrome_mat.roughness = 0.12
	var dark_steel := StandardMaterial3D.new(); dark_steel.albedo_color = Color(0.14, 0.16, 0.20); dark_steel.metallic = 0.72; dark_steel.roughness = 0.35
	var nos_blue := StandardMaterial3D.new(); nos_blue.albedo_color = Color(0.06, 0.42, 0.95); nos_blue.metallic = 0.82; nos_blue.roughness = 0.18
	var gold_oil := StandardMaterial3D.new(); gold_oil.albedo_color = Color(0.92, 0.68, 0.08); gold_oil.metallic = 0.78; gold_oil.roughness = 0.22
	var rubber_mat := StandardMaterial3D.new(); rubber_mat.albedo_color = Color(0.08, 0.08, 0.09); rubber_mat.roughness = 0.85

	# 5. Heavy-Duty 2-Post Red Hydraulic Car Lift + Swinging Lift Arms + Control Box
	for sx in [-3.75, 3.75]:
		var post := MeshInstance3D.new(); var pm := BoxMesh.new(); pm.size = Vector3(0.42, 4.5, 0.42)
		post.mesh = pm; post.material_override = red_steel; post.position = Vector3(sx, 2.25, -0.3)
		garage.add_child(post)
		# Swinging steel lift arm
		var arm := MeshInstance3D.new(); var am := BoxMesh.new(); am.size = Vector3(1.1, 0.14, 0.22)
		arm.mesh = am; arm.material_override = dark_steel; arm.position = Vector3(sx * 0.82, 0.35, -0.3)
		garage.add_child(arm)
	var top_bar := MeshInstance3D.new(); var tbm := BoxMesh.new(); tbm.size = Vector3(7.95, 0.32, 0.38)
	top_bar.mesh = tbm; top_bar.material_override = red_steel; top_bar.position = Vector3(0, 4.45, -0.3)
	garage.add_child(top_bar)

	# 6. LEFT & REAR-LEFT ZONE: Multi-Drawer Red/Chrome Tool Roll-Cabs + Workbench + Illuminated Pegboard + Blue Air Compressor + Air Hose!
	var chest_mat := StandardMaterial3D.new()
	if ResourceLoader.exists("res://assets/textures/garage_tools.png"):
		chest_mat.albedo_texture = load("res://assets/textures/garage_tools.png")
	chest_mat.metallic = 0.68; chest_mat.roughness = 0.22

	for tx in [-4.8, -3.15, -1.5]:
		var chest := MeshInstance3D.new(); var cm := BoxMesh.new(); cm.size = Vector3(1.5, 1.42, 0.85)
		chest.mesh = cm; chest.material_override = chest_mat; chest.position = Vector3(tx, 0.71, -5.35)
		garage.add_child(chest)

	# Steel Workbench Countertop + 3D Vise
	var bench := MeshInstance3D.new(); var bnm := BoxMesh.new(); bnm.size = Vector3(4.9, 0.10, 0.95)
	bench.mesh = bnm; bench.material_override = chrome_mat; bench.position = Vector3(-3.15, 1.46, -5.35)
	garage.add_child(bench)
	var vise := MeshInstance3D.new(); var vm := BoxMesh.new(); vm.size = Vector3(0.32, 0.26, 0.38)
	vise.mesh = vm; vise.material_override = nos_blue; vise.position = Vector3(-4.6, 1.64, -5.15)
	garage.add_child(vise)

	# Large Illuminated Wall Wrench Pegboard
	var peg := MeshInstance3D.new(); var pegm := BoxMesh.new(); pegm.size = Vector3(4.4, 1.95, 0.12)
	peg.mesh = pegm
	var peg_mat := StandardMaterial3D.new()
	if ResourceLoader.exists("res://assets/textures/garage_pegboard.png"):
		peg_mat.albedo_texture = load("res://assets/textures/garage_pegboard.png")
	peg_mat.metallic = 0.55; peg_mat.roughness = 0.32
	peg.material_override = peg_mat; peg.position = Vector3(-3.15, 2.85, -5.92)
	garage.add_child(peg)

	# Blue Industrial Air Compressor Tank + Coiled Yellow Air Hose Reel
	var comp := MeshInstance3D.new(); var cpm := CylinderMesh.new(); cpm.top_radius = 0.42; cpm.bottom_radius = 0.42; cpm.height = 1.45
	comp.mesh = cpm; comp.material_override = nos_blue; comp.rotation_degrees = Vector3(0, 0, 90); comp.position = Vector3(-6.2, 0.52, -4.6)
	garage.add_child(comp)
	var hose := MeshInstance3D.new(); var hsm := TorusMesh.new(); hsm.inner_radius = 0.22; hsm.outer_radius = 0.34
	hose.mesh = hsm; hose.material_override = gold_oil; hose.rotation_degrees = Vector3(90, 0, 0); hose.position = Vector3(-5.8, 2.4, -5.85)
	garage.add_child(hose)

	# 7. RIGHT & REAR-RIGHT ZONE: Dual-Screen ECU & Dyno Telemetry Cart + 2-Tier Forged Alloy Tire Rack + NOS Bottles + Oil Drums + Floor Jack!
	var dyno_cart := MeshInstance3D.new(); var dcm := BoxMesh.new(); dcm.size = Vector3(1.55, 1.25, 0.75)
	dyno_cart.mesh = dcm; dyno_cart.material_override = dark_steel; dyno_cart.position = Vector3(1.65, 0.63, -5.0)
	garage.add_child(dyno_cart)

	var dyno_scr := MeshInstance3D.new(); var dsm := BoxMesh.new(); dsm.size = Vector3(1.65, 1.12, 0.08)
	dyno_scr.mesh = dsm
	var ds_mat := StandardMaterial3D.new()
	if ResourceLoader.exists("res://assets/textures/garage_dyno_screen.png"):
		ds_mat.albedo_texture = load("res://assets/textures/garage_dyno_screen.png")
		ds_mat.emission_texture = ds_mat.albedo_texture
	ds_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	ds_mat.albedo_color = Color(0.96, 0.99, 1.0)
	dyno_scr.material_override = ds_mat; dyno_scr.position = Vector3(1.65, 1.92, -4.95)
	garage.add_child(dyno_scr)

	# 2-Tier Steel Tire & Forged Alloy Rim Storage Rack (visible right behind car!)
	for rx in [3.2, 5.4]:
		var rp := MeshInstance3D.new(); var rpm := BoxMesh.new(); rpm.size = Vector3(0.12, 2.8, 0.65)
		rp.mesh = rpm; rp.material_override = dark_steel; rp.position = Vector3(rx, 1.4, -5.35)
		garage.add_child(rp)
	for ry in [0.55, 1.75]:
		for ti in range(4):
			var tx := 3.55 + float(ti) * 0.48
			var tr := MeshInstance3D.new(); var trm := TorusMesh.new(); trm.inner_radius = 0.22; trm.outer_radius = 0.46
			tr.mesh = trm; tr.material_override = rubber_mat; tr.rotation_degrees = Vector3(0, 0, 90); tr.position = Vector3(tx, ry, -5.35)
			garage.add_child(tr)
			var rim := MeshInstance3D.new(); var rmm := CylinderMesh.new(); rmm.top_radius = 0.23; rmm.bottom_radius = 0.23; rmm.height = 0.24
			rim.mesh = rmm; rim.material_override = gold_oil if (ti % 2 == 0) else chrome_mat; rim.rotation_degrees = Vector3(0, 0, 90); rim.position = Vector3(tx, ry, -5.35)
			garage.add_child(rim)

	# Glossy Blue Nitrous Oxide (NOS) Cylinders + Gold/Black Oil Drums
	for ni in range(3):
		var nos := MeshInstance3D.new(); var nm := CylinderMesh.new(); nm.top_radius = 0.16; nm.bottom_radius = 0.16; nm.height = 1.05
		nos.mesh = nm; nos.material_override = nos_blue; nos.position = Vector3(0.1 + float(ni) * 0.40, 0.52, -5.45)
		garage.add_child(nos)
		var valve := MeshInstance3D.new(); var vlm := CylinderMesh.new(); vlm.top_radius = 0.06; vlm.bottom_radius = 0.08; vlm.height = 0.18
		valve.mesh = vlm; valve.material_override = gold_oil; valve.position = Vector3(0.1 + float(ni) * 0.40, 1.12, -5.45)
		garage.add_child(valve)

	for di in range(2):
		var drum := MeshInstance3D.new(); var dm := CylinderMesh.new(); dm.top_radius = 0.36; dm.bottom_radius = 0.36; dm.height = 1.08
		drum.mesh = dm; drum.material_override = gold_oil if di == 0 else dark_steel; drum.position = Vector3(2.85 + float(di) * 0.84, 0.54, -4.75)
		garage.add_child(drum)

	# Red Hydraulic Floor Jack + Orange Safety Cones right beside the turntable!
	var jack := MeshInstance3D.new(); var jkm := BoxMesh.new(); jkm.size = Vector3(0.45, 0.18, 0.92)
	jack.mesh = jkm; jack.material_override = red_steel; jack.position = Vector3(-2.85, 0.10, 2.35); jack.rotation_degrees = Vector3(0, 28, 0)
	garage.add_child(jack)
	var jhandle := MeshInstance3D.new(); var jhm := CylinderMesh.new(); jhm.top_radius = 0.025; jhm.bottom_radius = 0.025; jhm.height = 1.15
	jhandle.mesh = jhm; jhandle.material_override = chrome_mat; jhandle.position = Vector3(-3.15, 0.62, 2.75); jhandle.rotation_degrees = Vector3(38, 28, 0)
	garage.add_child(jhandle)

	# Wall-Mounted Spare Carbon GT Wing + Red Fire Extinguisher
	var sp_wing := MeshInstance3D.new(); var swm := BoxMesh.new(); swm.size = Vector3(2.1, 0.10, 0.42)
	sp_wing.mesh = swm; sp_wing.material_override = dark_steel; sp_wing.position = Vector3(4.3, 3.65, -5.85)
	garage.add_child(sp_wing)

	var ext := MeshInstance3D.new(); var exm := CylinderMesh.new(); exm.top_radius = 0.11; exm.bottom_radius = 0.11; exm.height = 0.65
	ext.mesh = exm; ext.material_override = red_steel; ext.position = Vector3(-6.8, 1.35, -5.85)
	garage.add_child(ext)

	# 8. Dramatic 3-Point Studio Spotlights (Warm Key + Cool Electric-Cyan Rim!)
	var key_spot := SpotLight3D.new()
	key_spot.position = Vector3(0.5, 6.0, 2.5); key_spot.rotation_degrees = Vector3(-68.0, 0.0, 0.0)
	key_spot.light_color = Color(1.0, 0.96, 0.90); key_spot.light_energy = 3.2; key_spot.spot_range = 18.0; key_spot.spot_angle = 52.0
	garage.add_child(key_spot)

	var rim_spot := SpotLight3D.new()
	rim_spot.position = Vector3(-5.5, 4.2, -3.5); rim_spot.rotation_degrees = Vector3(-38.0, -52.0, 0.0)
	rim_spot.light_color = Color(0.28, 0.78, 1.0); rim_spot.light_energy = 2.4; rim_spot.spot_range = 16.0; rim_spot.spot_angle = 48.0
	garage.add_child(rim_spot)

	return garage

static func _build_starting_grid_markings(parent: Node3D) -> void:
	# Clean white F1/GT 2x5 Starting Grid boxes on the asphalt + Start Lights Gantry at z=-56m!
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for row in range(5):
		var gz := -4.0 - float(row) * 10.0
		for gx in [-3.8, 3.8]:
			# Front chalk bar + 2 side chalk ticks for each car's starting slot
			_add_quad(st, Vector3(gx - 1.5, 0.07, gz - 2.6), Vector3(gx + 1.5, 0.07, gz - 2.6), Vector3(gx - 1.5, 0.07, gz - 2.2), Vector3(gx + 1.5, 0.07, gz - 2.2), Vector3.UP)
			_add_quad(st, Vector3(gx - 1.5, 0.07, gz - 2.6), Vector3(gx - 1.2, 0.07, gz - 2.6), Vector3(gx - 1.5, 0.07, gz - 0.6), Vector3(gx - 1.2, 0.07, gz - 0.6), Vector3.UP)
			_add_quad(st, Vector3(gx + 1.2, 0.07, gz - 2.6), Vector3(gx + 1.5, 0.07, gz - 2.6), Vector3(gx + 1.2, 0.07, gz - 0.6), Vector3(gx + 1.5, 0.07, gz - 0.6), Vector3.UP)
	# Crisp checkered start line right ahead of Row 1 at z=-50m
	_add_quad(st, Vector3(-11.4, 0.07, -50.8), Vector3(11.4, 0.07, -50.8), Vector3(-11.4, 0.07, -49.6), Vector3(11.4, 0.07, -49.6), Vector3.UP)
	var m := MeshInstance3D.new(); m.mesh = st.commit()
	var mat := StandardMaterial3D.new(); mat.albedo_color = Color(0.96, 0.98, 1.0); mat.roughness = 0.4; mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.material_override = mat
	parent.add_child(m)

	# Overhead Motorsport Start Lights Gantry (5 glowing red/amber/green lamps!)
	var gantry := Node3D.new(); gantry.name = "StartLightsGantry"; gantry.position = Vector3(0, 0, -56.0)
	var dark := StandardMaterial3D.new(); dark.albedo_color = Color(0.12, 0.14, 0.18); dark.metallic = 0.85; dark.roughness = 0.25
	for sx in [-12.6, 12.6]:
		var p := MeshInstance3D.new(); var pm := BoxMesh.new(); pm.size = Vector3(0.9, 8.8, 0.9)
		p.mesh = pm; p.material_override = dark; p.position = Vector3(sx, 4.4, 0); gantry.add_child(p)
	var beam := MeshInstance3D.new(); var bm := BoxMesh.new(); bm.size = Vector3(26.2, 1.35, 1.0)
	beam.mesh = bm; beam.material_override = dark; beam.position = Vector3(0, 8.4, 0); gantry.add_child(beam)
	for li in range(5):
		var lamp := MeshInstance3D.new(); var lm := SphereMesh.new(); lm.radius = 0.42; lm.height = 0.84; lm.radial_segments = 12; lm.rings = 6
		var lmat := StandardMaterial3D.new()
		lmat.albedo_color = Color(1.0, 0.18, 0.12); lmat.emission_enabled = true; lmat.emission = Color(1.0, 0.20, 0.10); lmat.emission_energy_multiplier = 3.2
		lamp.mesh = lm; lamp.material_override = lmat; lamp.position = Vector3(-4.0 + float(li) * 2.0, 7.6, 0.55)
		gantry.add_child(lamp)
	parent.add_child(gantry)
