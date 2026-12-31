extends RefCounted
class_name WorldBuilder

static func get_road_x(z: float, seed_val: float, amp: float, style: int = 0) -> float:
	# First 260m is 100% DEAD STRAIGHT for an orderly, iconic 2x5 Motorsport Starting Grid!
	var d := maxf(0.0, -z - 260.0)
	if d <= 0.0:
		return 0.0
	var seg_len := 820.0
	var seg_idx := int(floor(d / seg_len))
	var local_d := fmod(d, seg_len)
	var x := 0.0
	for k in range(seg_idx):
		x += _sector_delta_x(k, seed_val, amp, style)
	if local_d > 300.0:
		var t := clampf((local_d - 300.0) / 520.0, 0.0, 1.0)
		var smooth := t * t * t * (t * (t * 6.0 - 15.0) + 10.0)
		x += _sector_delta_x(seg_idx, seed_val, amp, style) * smooth
	return x

static func _sector_delta_x(k: int, seed_val: float, amp: float, style: int) -> float:
	var h := sin(float(k + 1) * 1.91 + seed_val * 2.13 + float(style) * 1.17)
	var dir := 1.0 if h >= 0.0 else -1.0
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
	var is_night: bool = bool(biome.get("night", false))
	var is_showroom: bool = bool(biome.get("showroom", false))
	var is_ultra: bool = (quality == "ULTRA") and (not GameData.is_budget_android())

	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	var sky := Sky.new()
	# RADIANCE_SIZE_128 gives razor-sharp studio & sky reflections on clearcoat hypercar paint with minimal VRAM!
	sky.radiance_size = Sky.RADIANCE_SIZE_128 if (is_ultra or is_showroom) else Sky.RADIANCE_SIZE_64
	var sky_mat := PanoramaSkyMaterial.new()
	var hdr_path: String = biome.get("hdri", "res://assets/hdri/coastal_day_2026.jpg")
	if ResourceLoader.exists(hdr_path):
		sky_mat.panorama = load(hdr_path)
	sky_mat.energy_multiplier = float(biome.get("sky_energy", 1.20)) * (1.05 if is_showroom else 0.92)
	sky.sky_material = sky_mat
	env.sky = sky

	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	if is_showroom:
		env.ambient_light_energy = 0.85
	elif is_night:
		env.ambient_light_energy = 0.56
	else:
		env.ambient_light_energy = 0.68
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_exposure = 1.08 if is_showroom else (1.04 if not is_night else 1.06)
	env.tonemap_white = 5.2

	# Adaptive 2026 AAA Tier:
	# - Budget Android (<=3.5GB RAM / PowerVR like Infinix Hot 10i) or HIGH/MEDIUM: ZERO shadow FBOs, ZERO Glow/Adjustment FBOs!
	# - Modern 4GB+ Android / Desktop on ULTRA: Crisp single-cascade orthogonal shadows + subtle HDR LED bloom!
	env.adjustment_enabled = false
	if is_ultra:
		env.glow_enabled = true
		env.glow_hdr_threshold = 1.25
		env.glow_intensity = 0.40
		env.glow_bloom = 0.10
		env.glow_blend_mode = Environment.GLOW_BLEND_MODE_SOFTLIGHT
	else:
		env.glow_enabled = false

	env.fog_enabled = not is_showroom
	if env.fog_enabled:
		env.fog_light_color = biome.get("fog_color", Color(0.58, 0.79, 0.96))
		env.fog_density = float(biome.get("fog_density", 0.00055))
		env.fog_sky_affect = 0.25

	world_env.environment = env

	sun.light_color = biome.get("sun_color", Color(1.0, 0.97, 0.90))
	if is_showroom:
		sun.light_energy = 1.45
	elif is_night:
		sun.light_energy = 0.95
	else:
		sun.light_energy = minf(1.42, float(biome.get("sun_energy", 1.8)) * 0.76)
	sun.rotation_degrees = Vector3(float(biome.get("sun_pitch", -34.0)), float(biome.get("sun_yaw", 38.0)), 0.0)

	if is_ultra:
		sun.shadow_enabled = true
		sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
		sun.directional_shadow_max_distance = 75.0
		sun.shadow_opacity = 0.72
		sun.shadow_bias = 0.06
	else:
		sun.shadow_enabled = false
		sun.directional_shadow_max_distance = 0.0

static func build_race_track(parent: Node3D, level_cfg: Dictionary) -> void:
	var biome: Dictionary = level_cfg.biome
	var track_len: float = float(level_cfg.track_length)
	var seed_val: float = float(level_cfg.curve_seed)
	var amp: float = float(level_cfg.curve_amp)
	var style: int = int(level_cfg.get("curve_style", 0))
	var is_night: bool = bool(biome.get("night", false))
	var is_desert: bool = (biome.get("terrain_tex", "grass") == "sand")
	var road_half_w := 12.0

	# --- 1. Curved 2026 PBR Highway Asphalt Mesh (Albedo + Normal + Roughness!) ---
	var road_st := SurfaceTool.new()
	road_st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var seg_len := 16.0
	var num_segs := int((track_len + 360.0) / seg_len)
	for i in range(num_segs):
		var z0 := 80.0 - float(i) * seg_len
		var z1 := z0 - seg_len
		var x0 := get_road_x(z0, seed_val, amp, style)
		var x1 := get_road_x(z1, seed_val, amp, style)
		var v0 := float(i) * 0.85
		var v1 := float(i + 1) * 0.85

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
	if ResourceLoader.exists("res://assets/textures/asphalt_2026_diff.jpg"):
		road_mat.albedo_texture = load("res://assets/textures/asphalt_2026_diff.jpg")
	elif ResourceLoader.exists("res://assets/textures/asphalt_realistic_v83.png"):
		road_mat.albedo_texture = load("res://assets/textures/asphalt_realistic_v83.png")
	if ResourceLoader.exists("res://assets/textures/asphalt_2026_nor.jpg"):
		road_mat.normal_enabled = true
		road_mat.normal_texture = load("res://assets/textures/asphalt_2026_nor.jpg")
		road_mat.normal_scale = 0.95
	if ResourceLoader.exists("res://assets/textures/asphalt_2026_rough.jpg"):
		road_mat.roughness_texture = load("res://assets/textures/asphalt_2026_rough.jpg")
		road_mat.roughness = 0.72 if is_night else 0.92
	else:
		road_mat.roughness = 0.58 if is_night else 0.74
	road_mat.albedo_color = Color(0.88, 0.90, 0.96) if is_night else Color(0.98, 0.98, 1.0)
	road_mat.metallic = 0.14 if is_night else 0.06
	road_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	road_mesh.material_override = road_mat
	parent.add_child(road_mesh)

	# --- 2. Crisp Lane Dividers + Alternating Red/White FIA Racing Curbs + Concrete Barriers & Metallic Guardrails ---
	var lane_st := SurfaceTool.new(); lane_st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var curb_red_st := SurfaceTool.new(); curb_red_st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rail_st := SurfaceTool.new(); rail_st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var cap_st := SurfaceTool.new(); cap_st.begin(Mesh.PRIMITIVE_TRIANGLES)

	for i in range(num_segs):
		var z0 := 80.0 - float(i) * seg_len
		var z1 := z0 - seg_len
		var x0 := get_road_x(z0, seed_val, amp, style)
		var x1 := get_road_x(z1, seed_val, amp, style)

		# Crisp dashed lane lines
		if i % 2 == 0:
			for lx in [-4.0, 0.0, 4.0]:
				_add_quad(lane_st,
					Vector3(x0 + lx - 0.11, 0.04, z0), Vector3(x0 + lx + 0.11, 0.04, z0),
					Vector3(x1 + lx - 0.11, 0.04, z1), Vector3(x1 + lx + 0.11, 0.04, z1),
					Vector3.UP)

		for side in [-1.0, 1.0]:
			var s_f: float = float(side)
			# Solid white edge line
			var ex: float = s_f * (road_half_w - 1.15)
			_add_quad(lane_st,
				Vector3(x0 + ex - 0.10, 0.04, z0), Vector3(x0 + ex + 0.10, 0.04, z0),
				Vector3(x1 + ex - 0.10, 0.04, z1), Vector3(x1 + ex + 0.10, 0.04, z1),
				Vector3.UP)

			# Crisp alternating Red & White FIA Racing Curbs (2 sub-segments per 16m = crisp 8m blocks!)
			var cx: float = s_f * (road_half_w - 0.48)
			var xm := (x0 + x1) * 0.5
			var zm := (z0 + z1) * 0.5
			_add_quad(curb_red_st,
				Vector3(x0 + cx - 0.42, 0.055, z0), Vector3(x0 + cx + 0.42, 0.055, z0),
				Vector3(xm + cx - 0.42, 0.055, zm), Vector3(xm + cx + 0.42, 0.055, zm),
				Vector3.UP)
			_add_quad(lane_st,
				Vector3(xm + cx - 0.42, 0.055, zm), Vector3(xm + cx + 0.42, 0.055, zm),
				Vector3(x1 + cx - 0.42, 0.055, z1), Vector3(x1 + cx + 0.42, 0.055, z1),
				Vector3.UP)

			# Sleek Concrete FIA Safety Barrier
			var rx0: float = x0 + s_f * (road_half_w + 0.25)
			var rx1: float = x1 + s_f * (road_half_w + 0.25)
			_add_quad(rail_st,
				Vector3(rx0, 0.0, z0), Vector3(rx0, 1.15, z0),
				Vector3(rx1, 0.0, z1), Vector3(rx1, 1.15, z1),
				Vector3(-s_f, 0, 0))
			_add_quad(rail_st,
				Vector3(rx0 - 0.36, 1.15, z0), Vector3(rx0 + 0.36, 1.15, z0),
				Vector3(rx1 - 0.36, 1.15, z1), Vector3(rx1 + 0.36, 1.15, z1),
				Vector3.UP)
			_add_quad(rail_st,
				Vector3(rx0 + s_f * 0.36, -5.5, z0), Vector3(rx0 + s_f * 0.36, 1.15, z0),
				Vector3(rx1 + s_f * 0.36, -5.5, z1), Vector3(rx1 + s_f * 0.36, 1.15, z1),
				Vector3(s_f, 0, 0))
			# Metallic top guardrail strip
			_add_quad(cap_st,
				Vector3(rx0 - s_f * 0.04, 0.72, z0), Vector3(rx0 - s_f * 0.04, 0.96, z0),
				Vector3(rx1 - s_f * 0.04, 0.72, z1), Vector3(rx1 - s_f * 0.04, 0.96, z1),
				Vector3(-s_f, 0, 0))

	var lane_mesh := MeshInstance3D.new(); lane_mesh.mesh = lane_st.commit()
	var lane_mat := StandardMaterial3D.new()
	lane_mat.albedo_color = Color(0.96, 0.97, 1.0); lane_mat.roughness = 0.35; lane_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	if is_night:
		lane_mat.emission_enabled = true; lane_mat.emission = Color(0.55, 0.65, 0.85); lane_mat.emission_energy_multiplier = 0.35
	lane_mesh.material_override = lane_mat
	parent.add_child(lane_mesh)

	var curb_mesh := MeshInstance3D.new(); curb_mesh.mesh = curb_red_st.commit()
	var curb_mat := StandardMaterial3D.new()
	curb_mat.albedo_color = Color(0.90, 0.14, 0.10); curb_mat.roughness = 0.42; curb_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	curb_mesh.material_override = curb_mat
	parent.add_child(curb_mesh)

	var rail_mesh := MeshInstance3D.new(); rail_mesh.mesh = rail_st.commit()
	var rail_mat := StandardMaterial3D.new()
	rail_mat.albedo_color = Color(0.68, 0.71, 0.76); rail_mat.roughness = 0.68; rail_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	rail_mesh.material_override = rail_mat
	parent.add_child(rail_mesh)

	var cap_mesh := MeshInstance3D.new(); cap_mesh.mesh = cap_st.commit()
	var cap_mat := StandardMaterial3D.new()
	cap_mat.albedo_color = Color(0.75, 0.79, 0.85); cap_mat.metallic = 0.82; cap_mat.roughness = 0.28; cap_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	cap_mesh.material_override = cap_mat
	parent.add_child(cap_mesh)

	# --- 3. Animated Shimmering Turquoise Ocean (Left) + Sculpted 3D Undulating Coastal Cliffs ---
	var ocean_enabled: bool = bool(biome.get("ocean", true))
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
			smat.set_shader_parameter("is_night", 1.0 if is_night else 0.0)
			ocean.material_override = smat
		parent.add_child(ocean)
		_build_ocean_yachts(parent, track_len, seed_val, amp, style)

	_build_coastal_cliffs(parent, track_len, seed_val, amp, style, is_desert, 1.0)
	if not ocean_enabled:
		_build_coastal_cliffs(parent, track_len, seed_val, amp, style, is_desert, -1.0)

	# --- 4. 2026 Architectural Glass-Facade Skyscrapers ---
	if bool(biome.get("city", true)):
		_build_city_skyline(parent, track_len, is_night, seed_val, amp, style)

	# --- 5. Coastal Palm Trees, Broadleaf Foliage, Overhead Highway LED Gantries & Street Lamps ---
	_build_coastal_foliage_and_furniture(parent, track_len, seed_val, amp, style, is_desert, is_night)

	# --- 6. 2026 Tiered Stadium Grandstands Packed with Spectators, Catch-Fencing, International Flags & Checkered Grid ---
	_build_grandstand_complex(parent, -24.0, get_road_x(-24.0, seed_val, amp, style), "START — SUHAILA GRAND PRIX 2026", is_night, true)
	_build_grandstand_complex(parent, -92.0, get_road_x(-92.0, seed_val, amp, style), "SUHAILA CIRCUIT • BLACKSWAN 2026", is_night, true)
	_build_starting_grid_markings(parent)
	# Periodic trackside spectator grandstands along the course!
	var mid_z := -1100.0
	var mid_cnt := 0
	while mid_z > -track_len + 400.0 and mid_cnt < 5:
		_build_grandstand_complex(parent, mid_z, get_road_x(mid_z, seed_val, amp, style), "SUHAILA CIRCUIT • BLACKSWAN", is_night, false)
		mid_z -= 1200.0
		mid_cnt += 1
	_build_grandstand_complex(parent, -track_len, get_road_x(-track_len, seed_val, amp, style), "FINISH LINE — SUHAILA CHAMPION", is_night, true)

static func _add_quad(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3, n: Vector3) -> void:
	st.set_normal(n)
	st.add_vertex(a); st.add_vertex(c); st.add_vertex(b)
	st.add_vertex(b); st.add_vertex(c); st.add_vertex(d)

static func _build_coastal_cliffs(parent: Node3D, track_len: float, seed_val: float, amp: float, style: int, is_desert: bool, side_sign: float) -> void:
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
	if not is_desert and ResourceLoader.exists("res://assets/textures/terrain_grass_diff.jpg"):
		mat.albedo_texture = load("res://assets/textures/terrain_grass_diff.jpg")
		if ResourceLoader.exists("res://assets/textures/terrain_grass_nor.jpg"):
			mat.normal_enabled = true
			mat.normal_texture = load("res://assets/textures/terrain_grass_nor.jpg")
			mat.normal_scale = 0.85
	elif ResourceLoader.exists("res://assets/textures/terrain_sand_diff.jpg"):
		mat.albedo_texture = load("res://assets/textures/terrain_sand_diff.jpg")
		if ResourceLoader.exists("res://assets/textures/terrain_sand_nor.jpg"):
			mat.normal_enabled = true
			mat.normal_texture = load("res://assets/textures/terrain_sand_nor.jpg")
			mat.normal_scale = 0.85
	mat.roughness = 0.88
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	cliff.material_override = mat
	parent.add_child(cliff)

static func _cliff_h(dist: float, z: float) -> float:
	if dist < 0.0:
		return -4.4
	var base := pow(dist * 0.045, 1.08) * 7.5 - 2.4
	var ridge := sin(z * 0.011 + dist * 0.06) * (4.5 + dist * 0.08) + cos(z * 0.023 - dist * 0.04) * 3.2
	return maxf(-3.8, base + ridge)

static func _build_ocean_yachts(parent: Node3D, track_len: float, seed_val: float, amp: float, style: int) -> void:
	var count := 24
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	var hull := PrismMesh.new(); hull.size = Vector3(5.5, 3.2, 16.0)
	mm.mesh = hull
	mm.instance_count = count
	var rng := RandomNumberGenerator.new(); rng.seed = 8801
	for i in range(count):
		var z := -float(i) * (track_len / float(count)) - 120.0
		var min_rx := _min_road_x_in_band(z, 90.0, seed_val, amp, style)
		var pos := Vector3(min_rx - rng.randf_range(55.0, 145.0), -3.2, z)
		mm.set_instance_transform(i, Transform3D(Basis(Vector3.UP, rng.randf_range(-0.5, 0.5)), pos))
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.96, 0.97, 0.99); mat.roughness = 0.20; mat.metallic = 0.25; mat.clearcoat_enabled = true; mat.clearcoat = 0.8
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
	# 2026 Architectural Glass-Facade Skyscrapers + Tapered Crowns + Spires + Aviation Beacons (4 draw calls!)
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
		var z := -float(i) * z_step - 95.0
		for cl in range(4):
			var w := rng.randf_range(16.0, 30.0)
			var h := rng.randf_range(64.0, 196.0)
			var d := rng.randf_range(16.0, 30.0)
			var pz := z + rng.randf_range(-62.0, 62.0)
			var min_rx := _min_road_x_in_band(pz, 120.0, seed_val, amp, style)
			var px := min_rx - (w * 0.5) - rng.randf_range(64.0, 165.0)
			mm_base.set_instance_transform(idx, Transform3D(Basis.from_scale(Vector3(w, h * 0.78, d)), Vector3(px, h * 0.39 - 4.5, pz)))
			var ch := h * 0.24
			mm_crown.set_instance_transform(idx, Transform3D(Basis.from_scale(Vector3(w * 0.68, ch, d * 0.68)), Vector3(px, h * 0.78 + ch * 0.5 - 4.5, pz)))
			var top_y := h * 0.78 + ch - 4.5
			mm_spire.set_instance_transform(idx, Transform3D(Basis.IDENTITY, Vector3(px, top_y + 11.0, pz)))
			mm_beacon.set_instance_transform(idx, Transform3D(Basis.IDENTITY, Vector3(px, top_y + 22.4, pz)))
			idx += 1

	var glass_mat := StandardMaterial3D.new()
	var tex_path := "res://assets/textures/skyline_2026_night.jpg" if is_night else "res://assets/textures/skyline_2026_day.jpg"
	if ResourceLoader.exists(tex_path):
		var t = load(tex_path)
		glass_mat.albedo_texture = t
		if is_night:
			glass_mat.emission_enabled = true
			glass_mat.emission_texture = t
			glass_mat.emission_energy_multiplier = 1.15
	glass_mat.albedo_color = Color(0.88, 0.92, 0.98) if not is_night else Color(0.75, 0.80, 0.92)
	glass_mat.metallic = 0.68 if not is_night else 0.45
	glass_mat.roughness = 0.16 if not is_night else 0.22
	glass_mat.uv1_scale = Vector3(2.0, 3.0, 1.0)

	var base_mmi := MultiMeshInstance3D.new(); base_mmi.multimesh = mm_base; base_mmi.material_override = glass_mat
	var crown_mmi := MultiMeshInstance3D.new(); crown_mmi.multimesh = mm_crown; crown_mmi.material_override = glass_mat
	parent.add_child(base_mmi); parent.add_child(crown_mmi)

	var spire_mat := StandardMaterial3D.new()
	spire_mat.albedo_color = Color(0.72, 0.78, 0.86); spire_mat.metallic = 0.90; spire_mat.roughness = 0.22
	var spire_mmi := MultiMeshInstance3D.new(); spire_mmi.multimesh = mm_spire; spire_mmi.material_override = spire_mat
	parent.add_child(spire_mmi)

	var beacon_mat := StandardMaterial3D.new()
	beacon_mat.albedo_color = Color(1.0, 0.12, 0.10); beacon_mat.emission_enabled = true; beacon_mat.emission = Color(1.0, 0.15, 0.10); beacon_mat.emission_energy_multiplier = 4.0
	var beacon_mmi := MultiMeshInstance3D.new(); beacon_mmi.multimesh = mm_beacon; beacon_mmi.material_override = beacon_mat
	parent.add_child(beacon_mmi)

static func _build_coastal_foliage_and_furniture(parent: Node3D, track_len: float, seed_val: float, amp: float, style: int, is_desert: bool, is_night: bool) -> void:
	# 1. Lush Coastal Palm Trees (Right side + flanking Start Grid!)
	var palm_pos: Array[Vector3] = []
	var z := 20.0
	var idx := 0
	while z > -track_len - 100.0:
		var rx := get_road_x(z, seed_val, amp, style)
		palm_pos.append(Vector3(rx + 21.5 + float(idx % 3) * 2.4, -1.6, z))
		z -= 42.0
		idx += 1

	var p_trunk_mm := MultiMesh.new(); p_trunk_mm.transform_format = MultiMesh.TRANSFORM_3D
	var pt_mesh := CylinderMesh.new(); pt_mesh.top_radius = 0.18; pt_mesh.bottom_radius = 0.34; pt_mesh.height = 10.5; pt_mesh.radial_segments = 8
	p_trunk_mm.mesh = pt_mesh; p_trunk_mm.instance_count = palm_pos.size()

	var frond_mm := MultiMesh.new(); frond_mm.transform_format = MultiMesh.TRANSFORM_3D
	var fm := PlaneMesh.new(); fm.size = Vector2(2.4, 5.0)
	frond_mm.mesh = fm; frond_mm.instance_count = palm_pos.size() * 6

	for i in range(palm_pos.size()):
		var lean := Basis(Vector3.FORWARD, 0.14)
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
	bark_mat.albedo_color = Color(0.46, 0.34, 0.22); bark_mat.roughness = 0.88
	pt_mmi.material_override = bark_mat
	parent.add_child(pt_mmi)

	var fr_mmi := MultiMeshInstance3D.new(); fr_mmi.multimesh = frond_mm
	var fr_mat := StandardMaterial3D.new()
	if ResourceLoader.exists("res://assets/textures/palm_frond.png"):
		fr_mat.albedo_texture = load("res://assets/textures/palm_frond.png")
		fr_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
		fr_mat.alpha_scissor_threshold = 0.35
	fr_mat.albedo_color = Color(0.92, 1.0, 0.88)
	fr_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	fr_mat.roughness = 0.62
	fr_mmi.material_override = fr_mat
	parent.add_child(fr_mmi)

	# 2. Broadleaf Hillside Trees
	var tree_pos: Array[Vector3] = []
	z = -18.0; idx = 0
	while z > -track_len - 100.0:
		var rx := get_road_x(z, seed_val, amp, style)
		tree_pos.append(Vector3(rx + 25.0 + float(idx % 5) * 4.5, -1.2, z))
		z -= 58.0; idx += 1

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
	leaf_mat.albedo_color = Color(0.92, 0.84, 0.62) if is_desert else Color(0.92, 1.0, 0.90)
	leaf_mat.roughness = 0.72
	c_mmi.material_override = leaf_mat
	parent.add_child(c_mmi)

	# 3. Modern Overhead Highway LED Gantries + Sleek Streetlamps (Both sides at night!)
	var gantry_count := mini(42, int(track_len / 260.0))
	var g_pillar_mm := MultiMesh.new(); g_pillar_mm.transform_format = MultiMesh.TRANSFORM_3D
	var gpm := BoxMesh.new(); gpm.size = Vector3(0.75, 8.8, 0.75)
	g_pillar_mm.mesh = gpm; g_pillar_mm.instance_count = gantry_count * 2

	var g_beam_mm := MultiMesh.new(); g_beam_mm.transform_format = MultiMesh.TRANSFORM_3D
	var gbm := BoxMesh.new(); gbm.size = Vector3(26.4, 1.35, 0.75)
	g_beam_mm.mesh = gbm; g_beam_mm.instance_count = gantry_count

	for gi in range(gantry_count):
		var gz := -210.0 - float(gi) * 260.0
		var grx := get_road_x(gz, seed_val, amp, style)
		var gyaw := get_road_heading(gz, seed_val, amp, style)
		var gb := Basis(Vector3.UP, gyaw)
		var gpos := Vector3(grx, 0.0, gz)
		g_pillar_mm.set_instance_transform(gi * 2, Transform3D(gb, gpos + gb * Vector3(-12.6, 4.4, 0)))
		g_pillar_mm.set_instance_transform(gi * 2 + 1, Transform3D(gb, gpos + gb * Vector3(12.6, 4.4, 0)))
		g_beam_mm.set_instance_transform(gi, Transform3D(gb, gpos + Vector3(0, 8.5, 0)))

	var steel_m := StandardMaterial3D.new(); steel_m.albedo_color = Color(0.20, 0.24, 0.30); steel_m.metallic = 0.88; steel_m.roughness = 0.24
	var gp_mmi := MultiMeshInstance3D.new(); gp_mmi.multimesh = g_pillar_mm; gp_mmi.material_override = steel_m
	parent.add_child(gp_mmi)

	var sign_m := StandardMaterial3D.new()
	sign_m.albedo_color = Color(0.05, 0.14, 0.26)
	sign_m.metallic = 0.55; sign_m.roughness = 0.25
	sign_m.emission_enabled = true
	sign_m.emission = Color(0.08, 0.65, 1.0) if is_night else Color(0.10, 0.55, 0.35)
	sign_m.emission_energy_multiplier = 1.6 if is_night else 0.55
	var gb_mmi := MultiMeshInstance3D.new(); gb_mmi.multimesh = g_beam_mm; gb_mmi.material_override = sign_m
	parent.add_child(gb_mmi)

	var pole_count := mini(150, int(track_len / 68.0))
	var pole_mm := MultiMesh.new(); pole_mm.transform_format = MultiMesh.TRANSFORM_3D
	var pcyl := CylinderMesh.new(); pcyl.top_radius = 0.09; pcyl.bottom_radius = 0.15; pcyl.height = 8.6; pcyl.radial_segments = 6
	pole_mm.mesh = pcyl; pole_mm.instance_count = pole_count

	var lamp_mm := MultiMesh.new(); lamp_mm.transform_format = MultiMesh.TRANSFORM_3D
	var lbox := BoxMesh.new(); lbox.size = Vector3(1.6, 0.22, 0.44)
	lamp_mm.mesh = lbox; lamp_mm.instance_count = pole_count

	for pi in range(pole_count):
		var pz := 15.0 - float(pi) * 68.0
		var prx := get_road_x(pz, seed_val, amp, style)
		pole_mm.set_instance_transform(pi, Transform3D(Basis.IDENTITY, Vector3(prx + 12.6, 4.3, pz)))
		lamp_mm.set_instance_transform(pi, Transform3D(Basis.IDENTITY, Vector3(prx + 11.8, 8.55, pz)))

	var pole_mmi := MultiMeshInstance3D.new(); pole_mmi.multimesh = pole_mm; pole_mmi.material_override = steel_m
	parent.add_child(pole_mmi)

	var lamp_mmi := MultiMeshInstance3D.new(); lamp_mmi.multimesh = lamp_mm
	var lmat := StandardMaterial3D.new()
	lmat.albedo_color = Color(0.96, 0.98, 1.0); lmat.emission_enabled = true
	lmat.emission = Color(0.85, 0.94, 1.0) if is_night else Color(1.0, 0.94, 0.80)
	lmat.emission_energy_multiplier = 4.2 if is_night else 2.2
	lamp_mmi.material_override = lmat
	parent.add_child(lamp_mmi)

static func _build_grandstand_complex(parent: Node3D, z_pos: float, x_center: float, banner_text: String, is_night: bool = false, both_sides: bool = true) -> void:
	# 2026 Tiered Concrete Stadium Grandstands Packed with Spectators, Catch-Fencing, International Racing Flags & Floodlights!
	var grp := Node3D.new()
	grp.position = Vector3(x_center, 0.0, z_pos)
	parent.add_child(grp)

	var steel_mat := StandardMaterial3D.new()
	steel_mat.albedo_color = Color(0.16, 0.19, 0.25); steel_mat.metallic = 0.86; steel_mat.roughness = 0.26

	var concrete_mat := StandardMaterial3D.new()
	concrete_mat.albedo_color = Color(0.54, 0.56, 0.60); concrete_mat.roughness = 0.78

	var crowd_mat := StandardMaterial3D.new()
	if ResourceLoader.exists("res://assets/textures/grandstand_crowd_2026.jpg"):
		crowd_mat.albedo_texture = load("res://assets/textures/grandstand_crowd_2026.jpg")
		crowd_mat.uv1_scale = Vector3(2.5, 1.0, 1.0)
	crowd_mat.roughness = 0.72
	crowd_mat.cull_mode = BaseMaterial3D.CULL_DISABLED

	var fence_mat := StandardMaterial3D.new()
	if ResourceLoader.exists("res://assets/textures/catch_fence_2026.png"):
		fence_mat.albedo_texture = load("res://assets/textures/catch_fence_2026.png")
		fence_mat.uv1_scale = Vector3(18.0, 2.0, 1.0)
		fence_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
		fence_mat.alpha_scissor_threshold = 0.25
	fence_mat.metallic = 0.75; fence_mat.roughness = 0.30; fence_mat.cull_mode = BaseMaterial3D.CULL_DISABLED

	var flood_mat := StandardMaterial3D.new()
	flood_mat.albedo_color = Color(1.0, 0.98, 0.94); flood_mat.emission_enabled = true
	flood_mat.emission = Color(0.95, 0.97, 1.0); flood_mat.emission_energy_multiplier = 4.8 if is_night else 2.2

	# Overhead Motorsport Start/Circuit Arch Gantry
	for sx in [-12.8, 12.8]:
		var pillar := MeshInstance3D.new()
		var pm := BoxMesh.new(); pm.size = Vector3(1.1, 9.6, 1.2)
		pillar.mesh = pm; pillar.material_override = steel_mat; pillar.position = Vector3(sx, 4.8, 0)
		grp.add_child(pillar)

	var beam := MeshInstance3D.new()
	var bm := BoxMesh.new(); bm.size = Vector3(26.8, 2.1, 1.3)
	beam.mesh = bm
	var bmat := StandardMaterial3D.new()
	bmat.albedo_color = Color(0.06, 0.09, 0.16); bmat.metallic = 0.65; bmat.roughness = 0.25
	bmat.emission_enabled = true; bmat.emission = Color(0.98, 0.42, 0.06); bmat.emission_energy_multiplier = 0.55
	beam.material_override = bmat; beam.position = Vector3(0, 8.9, 0)
	grp.add_child(beam)

	var lbl := Label3D.new()
	lbl.text = banner_text; lbl.font_size = 72; lbl.modulate = Color(1.0, 0.94, 0.72); lbl.position = Vector3(0, 8.9, 0.72)
	grp.add_child(lbl)

	# International Racing Flag Colors (UAE, Pakistan, Italy, Japan, UK, USA, Germany, Checkered, Suhaila Gold)
	var flag_palette := [
		Color(0.92, 0.14, 0.14), Color(0.06, 0.52, 0.22), Color(0.96, 0.97, 0.99),
		Color(0.10, 0.36, 0.88), Color(0.98, 0.78, 0.10), Color(0.96, 0.42, 0.06),
		Color(0.12, 0.76, 0.88), Color(0.88, 0.16, 0.48)
	]

	var sides: Array = [1.0, -1.0] if both_sides else [1.0]
	for side_val in sides:
		var side_f: float = float(side_val)
		var stand_len := 64.0
		var stand_x := side_f * 18.8

		# 1. Concrete structural base wall
		var base := MeshInstance3D.new()
		var basem := BoxMesh.new(); basem.size = Vector3(9.5, 2.2, stand_len)
		base.mesh = basem; base.material_override = concrete_mat
		base.position = Vector3(stand_x + side_f * 2.0, 1.1, 0.0)
		grp.add_child(base)

		# 2. Sloped Tiered Spectator Seating Deck facing the track (packed with crowd texture!)
		var deck := MeshInstance3D.new()
		var dm := PlaneMesh.new(); dm.size = Vector2(stand_len, 11.5)
		deck.mesh = dm; deck.material_override = crowd_mat
		deck.position = Vector3(stand_x + side_f * 1.4, 5.2, 0.0)
		# Tilt seating slope toward the highway!
		deck.rotation_degrees = Vector3(0.0, 90.0 if side_f < 0.0 else -90.0, 0.0)
		deck.rotate_object_local(Vector3.RIGHT, deg_to_rad(52.0))
		grp.add_child(deck)

		# 3. Rear concrete backing wall
		var back := MeshInstance3D.new()
		var bkm := BoxMesh.new(); bkm.size = Vector3(0.9, 10.2, stand_len)
		back.mesh = bkm; back.material_override = concrete_mat
		back.position = Vector3(stand_x + side_f * 6.4, 5.1, 0.0)
		grp.add_child(back)

		# 4. Cantilevered Modern Stadium Roof Canopy + Glowing LED Fascia Strip
		var roof := MeshInstance3D.new()
		var rfm := BoxMesh.new(); rfm.size = Vector3(11.8, 0.55, stand_len + 2.0)
		roof.mesh = rfm; roof.material_override = steel_mat
		roof.position = Vector3(stand_x + side_f * 1.6, 11.2, 0.0)
		roof.rotation_degrees = Vector3(0, 0, side_f * 8.0)
		grp.add_child(roof)

		var fascia := MeshInstance3D.new()
		var fsm := BoxMesh.new(); fsm.size = Vector3(0.28, 0.52, stand_len + 2.0)
		fascia.mesh = fsm; fascia.material_override = flood_mat
		fascia.position = Vector3(stand_x - side_f * 4.2, 10.4, 0.0)
		grp.add_child(fascia)

		# 5. Trackside Metallic Catch-Fencing right behind the safety barrier!
		var fence := MeshInstance3D.new()
		var fnm := PlaneMesh.new(); fnm.size = Vector2(stand_len, 3.6)
		fence.mesh = fnm; fence.material_override = fence_mat
		fence.position = Vector3(side_f * 13.4, 2.8, 0.0)
		fence.rotation_degrees = Vector3(0.0, 90.0, 0.0)
		fence.rotate_object_local(Vector3.RIGHT, deg_to_rad(90.0))
		grp.add_child(fence)

		# 6. Tall Flagpoles along the top of the grandstand flying colorful International Racing Flags!
		for fi in range(8):
			var fz := -stand_len * 0.42 + float(fi) * (stand_len * 0.84 / 7.0)
			var pole := MeshInstance3D.new()
			var plm := CylinderMesh.new(); plm.top_radius = 0.06; plm.bottom_radius = 0.09; plm.height = 5.4; plm.radial_segments = 6
			pole.mesh = plm; pole.material_override = steel_mat
			pole.position = Vector3(stand_x + side_f * 5.8, 13.6, fz)
			grp.add_child(pole)

			var flag := MeshInstance3D.new()
			var flm := BoxMesh.new(); flm.size = Vector3(0.06, 1.35, 2.35)
			var flmat := StandardMaterial3D.new()
			flmat.albedo_color = flag_palette[(fi + (0 if side_f > 0.0 else 3)) % flag_palette.size()]
			flmat.roughness = 0.55
			flag.mesh = flm; flag.material_override = flmat
			flag.position = Vector3(stand_x + side_f * 5.8, 15.4, fz - 1.15)
			grp.add_child(flag)

static func _build_starting_grid_markings(parent: Node3D) -> void:
	# Crisp 2x5 White FIA Starting Grid Boxes + Alternating Black & White Checkered Starting Line!
	var white_st := SurfaceTool.new(); white_st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var black_st := SurfaceTool.new(); black_st.begin(Mesh.PRIMITIVE_TRIANGLES)

	for r in range(5):
		for c in range(2):
			var gx: float = -3.8 if c == 0 else 3.8
			var gz: float = -8.0 - float(r) * 8.5 - (2.8 if c == 1 else 0.0)
			_add_quad(white_st, Vector3(gx - 1.5, 0.065, gz - 2.6), Vector3(gx + 1.5, 0.065, gz - 2.6), Vector3(gx - 1.5, 0.065, gz - 2.2), Vector3(gx + 1.5, 0.065, gz - 2.2), Vector3.UP)
			_add_quad(white_st, Vector3(gx - 1.5, 0.065, gz - 2.6), Vector3(gx - 1.22, 0.065, gz - 2.6), Vector3(gx - 1.5, 0.065, gz - 0.5), Vector3(gx - 1.22, 0.065, gz - 0.5), Vector3.UP)
			_add_quad(white_st, Vector3(gx + 1.22, 0.065, gz - 2.6), Vector3(gx + 1.5, 0.065, gz - 2.6), Vector3(gx + 1.22, 0.065, gz - 0.5), Vector3(gx + 1.5, 0.065, gz - 0.5), Vector3.UP)

	# Crisp 2-row alternating Black & White Checkered Starting Line at z = -50m!
	var tile_w := 1.15
	for row_i in range(2):
		var tz0 := -51.4 + float(row_i) * 1.15
		var tz1 := tz0 + 1.15
		for col_i in range(20):
			var tx0 := -11.5 + float(col_i) * tile_w
			var tx1 := tx0 + tile_w
			var target := white_st if ((row_i + col_i) % 2 == 0) else black_st
			_add_quad(target, Vector3(tx0, 0.07, tz0), Vector3(tx1, 0.07, tz0), Vector3(tx0, 0.07, tz1), Vector3(tx1, 0.07, tz1), Vector3.UP)

	var wm := MeshInstance3D.new(); wm.mesh = white_st.commit()
	var wmat := StandardMaterial3D.new(); wmat.albedo_color = Color(0.97, 0.98, 1.0); wmat.roughness = 0.35; wmat.cull_mode = BaseMaterial3D.CULL_DISABLED
	wm.material_override = wmat; parent.add_child(wm)

	var bm_mesh := MeshInstance3D.new(); bm_mesh.mesh = black_st.commit()
	var bmat := StandardMaterial3D.new(); bmat.albedo_color = Color(0.06, 0.07, 0.09); bmat.roughness = 0.45; bmat.cull_mode = BaseMaterial3D.CULL_DISABLED
	bm_mesh.material_override = bmat; parent.add_child(bm_mesh)

	# Overhead FIA Start Lights Gantry (5 glowing red/amber/green lamps!)
	var gantry := Node3D.new(); gantry.name = "StartLightsGantry"; gantry.position = Vector3(0, 0, -56.0)
	var dark := StandardMaterial3D.new(); dark.albedo_color = Color(0.10, 0.12, 0.16); dark.metallic = 0.88; dark.roughness = 0.22
	for sx in [-12.6, 12.6]:
		var p := MeshInstance3D.new(); var pm := BoxMesh.new(); pm.size = Vector3(0.85, 8.8, 0.85)
		p.mesh = pm; p.material_override = dark; p.position = Vector3(sx, 4.4, 0); gantry.add_child(p)
	var beam := MeshInstance3D.new(); var bm := BoxMesh.new(); bm.size = Vector3(26.2, 1.35, 0.95)
	beam.mesh = bm; beam.material_override = dark; beam.position = Vector3(0, 8.4, 0); gantry.add_child(beam)
	for li in range(5):
		var lamp := MeshInstance3D.new(); var lm := SphereMesh.new(); lm.radius = 0.42; lm.height = 0.84; lm.radial_segments = 12; lm.rings = 6
		var lmat := StandardMaterial3D.new()
		lmat.albedo_color = Color(1.0, 0.16, 0.10); lmat.emission_enabled = true; lmat.emission = Color(1.0, 0.18, 0.08); lmat.emission_energy_multiplier = 3.8
		lamp.mesh = lm; lamp.material_override = lmat; lamp.position = Vector3(-4.0 + float(li) * 2.0, 7.6, 0.55)
		gantry.add_child(lamp)
	parent.add_child(gantry)

static func build_garage_workshop(parent: Node3D) -> Node3D:
	# 2026 LUXURY HYPERCAR MOTORSPORT SHOWROOM (Asphalt 9 / CSR2 Automotive Studio!)
	var showroom := Node3D.new()
	showroom.name = "GarageWorkshop"
	parent.add_child(showroom)

	# 1. Polished Dark Architectural Basalt Floor (reflective clearcoat sheen!)
	var floor_m := MeshInstance3D.new()
	var fm := PlaneMesh.new(); fm.size = Vector2(36.0, 36.0)
	floor_m.mesh = fm
	var flmat := StandardMaterial3D.new()
	if ResourceLoader.exists("res://assets/textures/showroom_floor_2026.jpg"):
		flmat.albedo_texture = load("res://assets/textures/showroom_floor_2026.jpg")
		flmat.uv1_scale = Vector3(9.0, 9.0, 1.0)
	flmat.albedo_color = Color(0.85, 0.88, 0.94)
	flmat.metallic = 0.36
	flmat.roughness = 0.18
	flmat.clearcoat_enabled = true
	flmat.clearcoat = 0.88
	flmat.clearcoat_roughness = 0.08
	floor_m.material_override = flmat
	showroom.add_child(floor_m)

	# 2. Sleek Carbon-Fiber & Brushed-Titanium Turntable Pedestal + Subtle Recessed Cyan-Gold LED Ring
	var tt_mat := StandardMaterial3D.new()
	if ResourceLoader.exists("res://assets/textures/carbon_weave_2026.jpg"):
		tt_mat.albedo_texture = load("res://assets/textures/carbon_weave_2026.jpg")
		tt_mat.uv1_scale = Vector3(8.0, 8.0, 1.0)
	tt_mat.albedo_color = Color(0.22, 0.25, 0.30)
	tt_mat.metallic = 0.55; tt_mat.roughness = 0.20; tt_mat.clearcoat_enabled = true; tt_mat.clearcoat = 0.90

	var turntable := MeshInstance3D.new()
	var ttm := CylinderMesh.new(); ttm.top_radius = 3.25; ttm.bottom_radius = 3.45; ttm.height = 0.14; ttm.radial_segments = 48
	turntable.mesh = ttm; turntable.material_override = tt_mat; turntable.position = Vector3(0, 0.07, 0)
	showroom.add_child(turntable)

	var ring_mat := StandardMaterial3D.new()
	ring_mat.albedo_color = Color(0.18, 0.82, 1.0); ring_mat.emission_enabled = true
	ring_mat.emission = Color(0.16, 0.78, 1.0); ring_mat.emission_energy_multiplier = 2.6
	var ring := MeshInstance3D.new()
	var rm := TorusMesh.new(); rm.inner_radius = 3.30; rm.outer_radius = 3.38; rm.rings = 48; rm.ring_segments = 8
	ring.mesh = rm; ring.material_override = ring_mat; ring.position = Vector3(0, 0.05, 0)
	showroom.add_child(ring)

	# 3. Architectural Dark Charcoal Showroom Walls + Brushed Titanium Pillars + Vertical Backlit Light Columns
	var wall_mat := StandardMaterial3D.new()
	wall_mat.albedo_color = Color(0.08, 0.10, 0.14); wall_mat.metallic = 0.32; wall_mat.roughness = 0.42

	var metal_mat := StandardMaterial3D.new()
	metal_mat.albedo_color = Color(0.32, 0.36, 0.44); metal_mat.metallic = 0.88; metal_mat.roughness = 0.22

	var accent_gold := StandardMaterial3D.new()
	accent_gold.albedo_color = Color(1.0, 0.62, 0.16); accent_gold.emission_enabled = true
	accent_gold.emission = Color(1.0, 0.52, 0.10); accent_gold.emission_energy_multiplier = 2.4

	var softbox_mat := StandardMaterial3D.new()
	softbox_mat.albedo_color = Color(0.96, 0.98, 1.0); softbox_mat.emission_enabled = true
	softbox_mat.emission = Color(0.92, 0.96, 1.0); softbox_mat.emission_energy_multiplier = 3.2

	# 360-Degree Enclosed Luxury Architectural Showroom Walls (Front, Back, Left, Right!)
	for wz in [-8.2, 8.2]:
		var wall := MeshInstance3D.new()
		var bwm := BoxMesh.new(); bwm.size = Vector3(26.0, 9.5, 0.4)
		wall.mesh = bwm; wall.material_override = wall_mat; wall.position = Vector3(0, 4.75, wz)
		showroom.add_child(wall)
	for px2 in [-7.2, -3.6, 0.0, 3.6, 7.2]:
		var pil2 := MeshInstance3D.new()
		var pm2 := BoxMesh.new(); pm2.size = Vector3(0.55, 9.2, 0.65)
		pil2.mesh = pm2; pil2.material_override = metal_mat; pil2.position = Vector3(px2, 4.6, 7.85)
		showroom.add_child(pil2)
		if absf(px2) > 0.1:
			var st2 := MeshInstance3D.new()
			var stm2 := BoxMesh.new(); stm2.size = Vector3(0.08, 7.6, 0.08)
			st2.mesh = stm2; st2.material_override = ring_mat if absf(px2) > 5.0 else accent_gold
			st2.position = Vector3(px2, 4.2, 7.50)
			showroom.add_child(st2)
	var marquee2 := Label3D.new()
	marquee2.text = "SUHAILA MOTORSPORT  •  BLACKSWAN 2026"
	marquee2.font_size = 54
	marquee2.modulate = Color(0.96, 0.88, 0.68)
	marquee2.position = Vector3(0, 4.1, 7.45)
	marquee2.rotation_degrees = Vector3(0, 180, 0)
	showroom.add_child(marquee2)

	for sx in [-10.5, 10.5]:
		var sw := MeshInstance3D.new()
		var swm := BoxMesh.new(); swm.size = Vector3(0.4, 9.5, 22.0)
		sw.mesh = swm; sw.material_override = wall_mat; sw.position = Vector3(sx, 4.75, 0.0)
		showroom.add_child(sw)

	# Sleek Architectural Pillars + Backlit Vertical LED Accent Strips along back wall
	for px in [-7.2, -3.6, 0.0, 3.6, 7.2]:
		var pil := MeshInstance3D.new()
		var pm := BoxMesh.new(); pm.size = Vector3(0.55, 9.2, 0.65)
		pil.mesh = pm; pil.material_override = metal_mat; pil.position = Vector3(px, 4.6, -7.85)
		showroom.add_child(pil)
		if absf(px) > 0.1:
			var strip := MeshInstance3D.new()
			var stm := BoxMesh.new(); stm.size = Vector3(0.08, 7.6, 0.08)
			strip.mesh = stm; strip.material_override = ring_mat if absf(px) > 5.0 else accent_gold
			strip.position = Vector3(px, 4.2, -7.50)
			showroom.add_child(strip)

	# 4. Overhead Automotive Studio Softbox Light Panels (5 sleek suspended ceiling light strips!)
	for si in range(-2, 3):
		var frame := MeshInstance3D.new()
		var frm := BoxMesh.new(); frm.size = Vector3(0.65, 0.12, 8.8)
		frame.mesh = frm; frame.material_override = metal_mat; frame.position = Vector3(float(si) * 2.1, 5.45, -0.4)
		showroom.add_child(frame)

		var panel := MeshInstance3D.new()
		var pnm := BoxMesh.new(); pnm.size = Vector3(0.48, 0.06, 8.4)
		panel.mesh = pnm; panel.material_override = softbox_mat; panel.position = Vector3(float(si) * 2.1, 5.36, -0.4)
		showroom.add_child(panel)

	# 5. Backlit Architectural Showroom Marquee
	var marquee := Label3D.new()
	marquee.text = "SUHAILA MOTORSPORT  •  BLACKSWAN 2026"
	marquee.font_size = 54
	marquee.modulate = Color(0.96, 0.88, 0.68)
	marquee.position = Vector3(0, 4.1, -7.45)
	showroom.add_child(marquee)

	# Keep hidden WrenchSparks node for upgrade feedback compatibility
	var sparks := Node3D.new()
	sparks.name = "WrenchSparks"
	sparks.visible = false
	showroom.add_child(sparks)

	return showroom
